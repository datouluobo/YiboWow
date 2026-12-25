local _, ns = ...
if not ns.YBP_TARGET_OK then return end

-- Candidate bounds depend on the native UI and may be modified by other UI
-- addons. An observation is never treated as complete without new evidence.
local function Read(activeOnly)
    if not ns.IsExpectedClient() then
        return nil, "wrong-target"
    end
    local a, slots, pages = _G.NUM_PET_ACTIVE_SLOTS, _G.NUM_PET_STABLE_SLOTS, _G.NUM_PET_STABLE_PAGES
    if activeOnly then slots, pages = 1, 1 end
    if type(_G.GetStablePetInfo) ~= "function" or type(a) ~= "number" or type(slots) ~= "number"
        or type(pages) ~= "number" or a < 1 or a > 20 or slots < 1 or pages < 1
        or a % 1 ~= 0 or slots % 1 ~= 0 or pages % 1 ~= 0 or slots * pages > 1000 then
        return nil, "unavailable"
    end
    local api = _G.C_StableInfo or {}
    if type(api.GetNumActivePets) ~= "function" or (not activeOnly and type(api.GetNumStablePets) ~= "function") then
        return nil, "unavailable"
    end
    local okA, beforeA = pcall(api.GetNumActivePets)
    local okS, beforeS = true, 0
    if not activeOnly then okS, beforeS = pcall(api.GetNumStablePets) end
    if not (okA and okS) or type(beforeA) ~= "number" or type(beforeS) ~= "number" then
        return nil, "unavailable"
    end
    local result = { active = {}, stable = {}, completeness = "unverified", coverage = "mists-slot-candidate" }
    for i = 1, activeOnly and a or a + slots * pages do
        local ok, icon, name, level, family = pcall(_G.GetStablePetInfo, i)
        if not ok then return nil, "unavailable" end
        -- Recorded MoP nil slots can report level 0 with no icon/name/family;
        -- this is only a candidate omission, never proof of an empty slot.
        if icon ~= nil or name ~= nil or (level ~= nil and level ~= 0) or family ~= nil then
            if (type(icon) ~= "number" and type(icon) ~= "string") or type(name) ~= "string"
                or type(level) ~= "number" or type(family) ~= "string" then return nil, "unavailable" end
            local group = i <= a and result.active or result.stable
            local displayID
            local getDisplay = _G.C_PlayerInfo and _G.C_PlayerInfo.GetPetStableCreatureDisplayInfoID
            if type(getDisplay) == "function" then
                local okDisplay, value = pcall(getDisplay, i)
                if okDisplay and type(value) == "number" and value > 0 and value < math.huge
                    and value % 1 == 0 then displayID = value end
            end
            group[#group + 1] = { slotID = i, icon = icon, name = name, level = level, family = family,
                displayID = displayID }
        end
    end
    local okAfterA, afterA = pcall(api.GetNumActivePets)
    local okAfterS, afterS = true, 0
    if not activeOnly then okAfterS, afterS = pcall(api.GetNumStablePets) end
    if not (okAfterA and okAfterS) or afterA ~= beforeA or afterS ~= beforeS
        or #result.active ~= afterA or (not activeOnly and #result.stable ~= afterS) then return nil, "unavailable" end
    local version, build = GetBuildInfo()
    result.sourceBuild = tostring(version) .. "/" .. tostring(build)
    result.evidence = { activeCount = beforeA, stableCount = beforeS,
        activeSlots = a, stableSlots = slots * pages }
    if activeOnly then result.coverage = "mists-active" end
    return result, "unverified"
end

function ns.ReadOfflinePets() return Read(false) end
function ns.ReadActivePets() return Read(true) end

-- A display can be shared by several NPCs. Observed pairs are hints only.
-- 2026-12-25: 59139 tame, stable delta 45171 (Valley of the Four Winds).
local sources = {
    [45171] = { npc = 59139, map = 376 },
    [40106] = { npc = 58910, map = 376 }, -- Plains Hawk, observed in Valley of the Four Winds
}
function ns.PetSourceHint(pet)
    if not pet.creatureID then return sources[pet.displayID] end
end

local function npcOf(guid)
    if type(guid) ~= "string" then return end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

local tame
ns.TameEvents = { "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }

-- A channel can finish before the stable list is populated. Space attempts
-- farther apart than the debounce and the two-read verification window.
local batch
function ns.CancelTame()
    tame, batch = nil, nil
end

function ns.RefreshAfterPetChange(refresh)
    if not refresh or not C_Timer then return end
    local ticket = {}
    batch = ticket
    for _, delay in ipairs({ 2.5, 6 }) do
        C_Timer.After(delay, function()
            if batch == ticket then refresh() end
        end)
    end
end

function ns.TameEvent(event, unit, cast, spell, refresh)
    if unit ~= "player" or spell ~= 1515 then return end
    if event == "UNIT_SPELLCAST_CHANNEL_STOP" or event == "UNIT_SPELLCAST_SUCCEEDED" then
        if refresh then refresh(); ns.RefreshAfterPetChange(refresh) end
        return
    end
    if event ~= "UNIT_SPELLCAST_CHANNEL_START" then
        if tame and tame.cast == cast then ns.CancelTame() end
        return
    end
    ns.CancelTame()
    local npc = npcOf(UnitGUID("target"))
    if not npc then return end
    local before = ns.ReadActivePets()
    if not before then return end
    local slots = {}
    for _, pet in ipairs(before.active) do slots[pet.slotID] = pet end
    tame = { npc = npc, cast = cast, slots = slots, count = #before.active,
        family = UnitCreatureFamily("target"), map = C_Map and C_Map.GetBestMapForUnit("player"),
        expires = GetTime() + 32 }
    if refresh and C_Timer then
        local started = tame
        for _, delay in ipairs({ 12, 22 }) do
            C_Timer.After(delay, function()
                if started == tame then refresh() end
            end)
        end
    end
end

-- Called only after both reads agree, on the private storage copy.
function ns.AttachPetOrigins(value, record)
    local previous = record and record.observation
    local recent = record and record.activeObservation
    local byDisplay, counts = {}, {}
    local function index(items)
        for _, pet in ipairs(items or {}) do
            local id = pet.displayID
            if id then byDisplay[id] = byDisplay[id] == nil and pet or false end
        end
    end
    index(recent and recent.active or previous and previous.active)
    index(previous and previous.stable)
    for _, group in ipairs({ value.active, value.stable }) do
        for _, pet in ipairs(group) do
            local id = pet.displayID
            if id then counts[id] = (counts[id] or 0) + 1 end
        end
    end
    for _, group in ipairs({ value.active, value.stable }) do
        for _, pet in ipairs(group) do
            local old = byDisplay[pet.displayID]
            if old and old.creatureID and counts[pet.displayID] == 1 and pet.family == old.family then
                pet.creatureID, pet.tameMapID = old.creatureID, old.tameMapID
            end
        end
    end
    if not tame then return end
    if GetTime() > tame.expires then tame = nil; return end
    if #value.active ~= tame.count + 1 then return end
    local added
    for _, pet in ipairs(value.active) do
        local before = tame.slots[pet.slotID]
        if not before then
            if added then return end
            added = pet
        elseif before.family ~= pet.family or before.name ~= pet.name then return end
    end
    if added and (not tame.family or added.family == tame.family) then
        added.creatureID, added.tameMapID = tame.npc, tame.map
        ns.CancelTame()
    end
end

-- Stable snapshots identify appearances, not wild NPCs.
function ns.ReadTooltipTargetEvidence(unit, data)
    if ns.IsExpectedClient() and unit and not UnitIsPlayer(unit) and data then
        if UnitIsUnit and UnitIsUnit(unit, "pet") then return { activePet = true } end
        return { displayID = data.displayID, reference = data.reference, npcID = npcOf(UnitGUID(unit)) }
    end
end

local function beast(unit)
    local family = UnitCreatureFamily(unit)
    if type(family) == "string" and family ~= "" then return true end
    if UnitCreatureType then
        local name, id = UnitCreatureType(unit)
        return id == 1 or (name and (name == _G.BEAST or name == "野兽" or name == "野獸" or name == "Beast"))
    end
end

local function friendly(unit)
    local reaction = UnitReaction and UnitReaction("player", unit)
    if type(reaction) == "number" then return reaction >= 5 end
    return UnitIsFriend and UnitIsFriend("player", unit)
end

function ns.AppearanceComparison(unit, evidence, entries, text)
    if not IsShiftKeyDown or not IsShiftKeyDown() then return end
    local ids, seen, count = {}, {}, 0
    local family = UnitCreatureFamily(unit)
    for _, entry in ipairs(entries) do
        local id = entry.pet.displayID
        if ns.OfflinePetAccount.ValidID(id) then
            count = count + 1
            if family and entry.pet.family == family and not seen[id] then
                seen[id] = true
                ids[#ids + 1] = id
            end
        end
    end
    table.sort(ids)
    local list = #ids > 0 and table.concat(ids, ",", 1, math.min(6, #ids)) or "-"
    if #ids > 6 then list = list .. "…" end
    return text(evidence.reference and "TOOLTIP_COMPARE_REFERENCE" or "TOOLTIP_COMPARE_UNIT",
        evidence.displayID or "-", count, #entries, family or "?", list)
end

function ns.InstallAppearanceTooltip(enabled, getLine, addLine)
    local tip = _G.GameTooltip
    if not tip or not tip.HookScript or not tip.GetUnit then return false end
    local model, generation, written = nil, 0, nil
    local function display()
        local ok, id = pcall(model.GetDisplayInfo, model)
        if ok and ns.OfflinePetAccount.ValidID(id) then return id end
    end
    local function clear()
        generation, written = generation + 1, nil
        if model then model:ClearModel() end
    end
    local function update(owner)
        if owner.IsForbidden and owner:IsForbidden() then return end
        local _, unit = owner:GetUnit()
        if not unit or not enabled() or UnitIsPlayer(unit) or not beast(unit) then return end
        local guid = UnitGUID(unit)
        if not guid or written == guid then return end
        clear()
        if UnitIsUnit and UnitIsUnit(unit, "pet") then
            local line = getLine(unit)
            if line then written = guid; addLine(owner, line) end
            return
        end
        if friendly(unit) then return end
        if not model then
            model = CreateFrame("DressUpModel", nil, UIParent)
            model:SetSize(1, 1)
            model:SetPoint("TOPRIGHT", UIParent, "BOTTOMRIGHT", 0, -1)
        end
        local current = generation
        local npc = npcOf(guid)
        local reference, alternate = false, nil
        local readable = pcall(model.SetUnit, model, unit) and model.GetDisplayInfo
        local function read(attempt)
            if current ~= generation or (owner.IsForbidden and owner:IsForbidden()) then return end
            local _, token = owner:GetUnit()
            if not token or UnitGUID(token) ~= guid or friendly(token) then return end
            if alternate and not reference and UnitGUID(alternate) ~= guid then readable = false end
            local id = readable and display() or nil
            if not id and readable and attempt < 3 and C_Timer then
                C_Timer.After(0.06, function() read(attempt + 1) end)
                return
            end
            -- The selected target can be available even when the hover token failed.
            if not id and not reference and not alternate then
                alternate = unit == "target" and "mouseover" or "target"
                if UnitGUID(alternate) == guid and UnitIsUnit and UnitIsUnit(unit, alternate) then
                    model:ClearModel()
                    readable = pcall(model.SetUnit, model, alternate) and model.GetDisplayInfo
                    return read(0)
                end
            end
            -- A creature template can differ from the individual in front of us.
            if not id and not reference and npc and npc > 0 and model.SetCreature then
                reference = true
                model:ClearModel()
                pcall(model.SetDisplayInfo, model, 0)
                pcall(model.SetUnit, model, "none")
                readable = pcall(model.SetCreature, model, npc) and model.GetDisplayInfo
                return read(0)
            end
            local ok, line, comparison, matched = pcall(getLine, token, id, reference)
            -- A reused model can still return the previous display on the first frame.
            if id and not reference and attempt == 0 and not matched and C_Timer then
                C_Timer.After(0.06, function() read(1) end)
                return
            end
            model:ClearModel()
            if ok and line then
                written = guid
                addLine(owner, line)
                if comparison then addLine(owner, comparison) end
                if (reference or alternate or attempt > 0) and owner:IsShown() then owner:Show() end
            end
        end
        read(0)
    end
    if not pcall(tip.HookScript, tip, "OnTooltipSetUnit", update) then return false end
    tip:HookScript("OnTooltipCleared", clear)
    tip:HookScript("OnHide", clear)
    return true
end
