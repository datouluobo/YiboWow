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

-- Stable snapshots identify appearances, not wild NPCs.
function ns.ReadTooltipTargetEvidence(unit, data)
    if ns.IsExpectedClient() and unit and not UnitIsPlayer(unit) and data then
        return { displayID = data.displayID }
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

function ns.InstallAppearanceTooltip(enabled, getLine, addLine)
    local tip = _G.GameTooltip
    if not tip or not tip.HookScript or not tip.GetUnit then return false end
    local model, generation, written = nil, 0, nil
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
        if not model then
            model = CreateFrame("PlayerModel", nil, UIParent)
            model:SetSize(1, 1)
            model:SetAlpha(0)
        end
        clear()
        local current = generation
        local okSet, result = pcall(model.SetUnit, model, unit)
        local readable = okSet and result ~= false and model.GetDisplayInfo
        local function read(attempt)
            if current ~= generation or (owner.IsForbidden and owner:IsForbidden()) then return end
            local _, token = owner:GetUnit()
            if not token or UnitGUID(token) ~= guid then return end
            local id
            if readable then
                local ok, value = pcall(model.GetDisplayInfo, model)
                if ok and ns.OfflinePetAccount.ValidID(value) then id = value end
            end
            if not id and readable and attempt < 3 and C_Timer then
                C_Timer.After(0.06, function() read(attempt + 1) end)
                return
            end
            model:ClearModel()
            local ok, line = pcall(getLine, token, id)
            if ok and line then
                written = guid
                addLine(owner, line)
                if attempt > 0 and owner:IsShown() then owner:Show() end
            end
        end
        read(0)
    end
    if not pcall(tip.HookScript, tip, "OnTooltipSetUnit", update) then return false end
    tip:HookScript("OnTooltipCleared", clear)
    tip:HookScript("OnHide", clear)
    return true
end
