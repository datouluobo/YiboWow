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
    if type(_G.issecretvalue) == "function" and _G.issecretvalue(guid) then return nil end
    if not unit and data and type(_G.UnitGUID) == "function" then
        local mouseGUID = UnitGUID("mouseover")
        if not (_G.issecretvalue and issecretvalue(mouseGUID)) and mouseGUID
            and (not guid or mouseGUID == guid) then unit = "mouseover" end
    end
    if guid == nil then
        if not unit or type(_G.UnitGUID) ~= "function" then return nil end
        guid = _G.UnitGUID(unit)
    end
    if type(guid) ~= "string"
        or (type(_G.issecretvalue) == "function" and _G.issecretvalue(guid)) then return nil end
    local kind, npcID = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind ~= "Creature" and kind ~= "Pet" then return nil end
    npcID = tonumber(npcID)
    if not npcID or npcID <= 0 then return nil end
    local evidence = { npcID = npcID }
    if unit and type(_G.UnitCreatureFamily) == "function" and type(_G.UnitGUID) == "function" then
        local id = UnitGUID(unit)
        if not (_G.issecretvalue and issecretvalue(id)) and id == guid then
            local family = UnitCreatureFamily(unit)
            if not (_G.issecretvalue and issecretvalue(family)) and type(family) == "string" and family ~= "" then
                evidence.family = family
            end
        end
    end
    return evidence
end
