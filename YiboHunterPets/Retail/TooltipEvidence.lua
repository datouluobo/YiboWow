local _, ns = ...
if not ns.YBP_TARGET_OK then return end

-- Retail evidence for the wild-target "owned" line (DEV-018).
-- Only the NPC ID from UnitGUID is used: it is compared with the stable
-- list's `creatureID`, so the claim is "same species", never "same
-- appearance". No displayID is offered: PlayerModel:SetUnit requires a
-- declassified unit identity and loads asynchronously, and no client sample
-- yet shows that a wild unit's model display equals the stable displayID.
-- Secret or missing GUIDs (identity-restricted units) yield no evidence.
function ns.ReadTooltipTargetEvidence(unit, data)
    local guid = data and data.guid
    if type(_G.issecretvalue) == "function" and _G.issecretvalue(guid) then return nil, "restricted-data" end
    if guid == nil and unit and type(_G.UnitGUID) == "function" then
        guid = UnitGUID(unit)
        if _G.issecretvalue and issecretvalue(guid) then return nil, "restricted-unit" end
        if not guid then unit = nil end
    end
    if not unit and data and type(_G.UnitGUID) == "function" then
        local mouseGUID = UnitGUID("mouseover")
        if not (_G.issecretvalue and issecretvalue(mouseGUID)) and mouseGUID
            and (not guid or mouseGUID == guid) then unit = "mouseover" end
    end
    if guid == nil then
        if not unit or type(_G.UnitGUID) ~= "function" then return nil, "no-unit" end
        guid = _G.UnitGUID(unit)
    end
    if type(guid) ~= "string"
        or (type(_G.issecretvalue) == "function" and _G.issecretvalue(guid)) then return nil, "unreadable" end
    -- Rideable beasts can use the Vehicle GUID layout. The NPC ID still
    -- needs an exact roster match before we report ownership.
    local kind, npcID = guid:match("^(%a+)%-[^%-]+%-[^%-]+%-[^%-]+%-[^%-]+%-(%d+)%-")
    if not kind then return nil, "guid-format" end
    if kind ~= "Creature" and kind ~= "Pet" and kind ~= "Vehicle" then
        return nil, "not-beast-unit", kind
    end
    npcID = tonumber(npcID)
    if not npcID or npcID <= 0 then return nil end
    local evidence = { npcID = npcID, kind = kind }
    -- Family data can be unavailable during the initial unit update.
    -- Never discard an exact NPC match when this optional query fails.
    if unit and type(_G.UnitCreatureFamily) == "function" and type(_G.UnitGUID) == "function" then
        local ok, id = pcall(UnitGUID, unit)
        if ok and not (_G.issecretvalue and issecretvalue(id)) and id == guid then
            local readable, family = pcall(UnitCreatureFamily, unit)
            if readable and not (_G.issecretvalue and issecretvalue(family)) and type(family) == "string" and family ~= "" then
                evidence.family = family
            end
        end
    end
    return evidence
end

local function readable(value)
    return not (_G.issecretvalue and issecretvalue(value))
end

function ns.DisplayedPetUnit(tip)
    local utility = _G.TooltipUtil and TooltipUtil.GetDisplayedUnit
    if type(utility) == "function" then
        local ok, _, token = pcall(utility, tip)
        if ok and readable(token) and type(token) == "string" and token ~= "" then return token end
    end
    local ok, _, token = pcall(tip.GetUnit, tip)
    if ok and readable(token) and type(token) == "string" and token ~= "" then return token end
end

-- nil means the frame cannot be inspected, so don't append a duplicate.
function ns.HasPetTooltipLine(tip, line)
    if tip ~= _G.GameTooltip then return nil end
    local ok, count = pcall(tip.NumLines, tip)
    if not ok or not readable(count) or type(count) ~= "number" or count < 1 then return nil end
    local inspected = false
    for i = count, 1, -1 do
        local font = _G["GameTooltipTextLeft" .. i]
        if font and font.GetText then
            local success, value = pcall(font.GetText, font)
            if success and readable(value) and type(value) == "string" then
                inspected = true
                if value:find(line, 1, true) then return true end
            end
        end
    end
    if inspected then return false end
end
