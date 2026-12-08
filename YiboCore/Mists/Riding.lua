local Core = _G.YiboCore

local ridingRanks = {
    [75] = { spell = 33388, title = "CORE.RIDING_APPRENTICE" },
    [150] = { spell = 33391, title = "CORE.RIDING_JOURNEYMAN" },
    [225] = { spell = 34090, title = "CORE.RIDING_EXPERT" },
    [300] = { spell = 34091, title = "CORE.RIDING_ARTISAN" },
    [375] = { spell = 90265, title = "CORE.RIDING_MASTER" },
}

function Core._private.GetArchiveRidingRankName(rank, abbreviated)
    local tier = ridingRanks[rank]
    if not tier then return end
    if abbreviated then return Core:Text(tier.title) end
    local getName = C_Spell and C_Spell.GetSpellName or GetSpellInfo
    return getName and getName(tier.spell)
end

local function ReadRidingSkill()
    if not (GetNumSkillLines and GetSkillLineInfo and C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName) then return end
    local ridingName = C_TradeSkillUI.GetTradeSkillDisplayName(762)
    if not ridingName or ridingName == "" then return end
    for index = 1, GetNumSkillLines() do
        local name, header, _, rank, temporary = GetSkillLineInfo(index)
        if not header and name == ridingName and type(rank) == "number" and rank >= 0 then
            return rank + (temporary or 0)
        end
    end
end

local permits = {
    { key = "northrend", spell = 54197, minLevel = 68, label = "CORE.RIDING_NORTHREND" },
    { key = "oldWorld", spell = 90267, minLevel = 60, label = "CORE.RIDING_OLD_WORLD" },
    { key = "pandaria", spell = 115913, minLevel = 85, label = "CORE.RIDING_PANDARIA" },
    { key = "cloudSerpent", spell = 130487, minLevel = 85, label = "CORE.RIDING_CLOUD_SERPENT" },
}
local spellByKey = {}
for _, permit in ipairs(permits) do spellByKey[permit.key] = permit.spell end
Core._private.RegisterRidingDomain(ReadRidingSkill, 375, spellByKey)

local function HasTome(itemID)
    local count = C_Item and C_Item.GetItemCount or GetItemCount
    return count and count(itemID, false) > 0
end

local function SerpentQuestReady()
    local index = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(30188)
    if index and index > 0 and GetQuestLogTitle then
        local _, _, _, _, _, complete = GetQuestLogTitle(index)
        return complete == true or complete == 1
    end
end

local function PermitStatus(permit, level, data, current)
    if data[permit.key] == true then return "learned" end
    if data[permit.key] == nil or not level then return "unknown" end
    if level < permit.minLevel then return "blocked" end
    if permit.key == "cloudSerpent" then
        if current and (SerpentQuestReady() or (data.pandaria and HasTome(247497))) then return "available" end
        return "unknown"
    end
    if not data.skillRank then return "unknown" end
    if data.skillRank < 225 then return "blocked" end
    if permit.key == "pandaria" and level < 90 then
        return current and HasTome(245963) and "available" or "unknown"
    end
    return "available"
end

function Core._private.ReadArchiveFlightPermits(character, data)
    local current = character.id == Core.Characters:GetCurrentID()
    local getTexture = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
    local slots = {}
    for index, permit in ipairs(permits) do
        local status = PermitStatus(permit, character.level, data or {}, current)
        if (status == "learned" or status == "available") and not permit.texture and getTexture then
            permit.texture = getTexture(permit.spell)
        end
        slots[index] = { status = status, texture = permit.texture, label = permit.label }
    end
    return slots
end
