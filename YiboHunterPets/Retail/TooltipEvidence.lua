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
    if guid == nil then
        if not unit or type(_G.UnitGUID) ~= "function" then return nil end
        guid = _G.UnitGUID(unit)
    end
    if type(guid) ~= "string"
        or (type(_G.issecretvalue) == "function" and _G.issecretvalue(guid)) then return nil end
    local kind, npcID = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind ~= "Creature" then return nil end
    npcID = tonumber(npcID)
    if not npcID or npcID <= 0 then return nil end
    return { npcID = npcID }
end
