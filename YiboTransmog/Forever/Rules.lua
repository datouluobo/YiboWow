local _, Addon = ...

-- Forever unlock and use rules (多版本幻化规则与分层设计.md §2). Answers only
-- "will this unlock" and "why can't this character use it". For the current
-- character the native isUsable / isCollected flags stay authoritative; these
-- rules only explain an account-owned appearance the native flags reject.
local Rules = {}
Addon.Rules = Rules

-- Below this level an appearance above the character's level is unusable;
-- from this level on the level restriction is lifted (official + T6).
Rules.LEVEL_UNRESTRICTED = 60

-- Highest armor subclass a class can wear (1 cloth … 4 plate) and the level at
-- which it is raised. T6 confirmed paladin 8 → mail and druid → leather only;
-- the level-40 upgrades follow the classic proficiency rule and are not yet
-- probed on Forever, so they only shape explanation labels.
local ARMOR_PROFICIENCY = {
    WARRIOR = { base = 3, upgrade = 4, at = 40 },
    PALADIN = { base = 3, upgrade = 4, at = 40 },
    HUNTER  = { base = 2, upgrade = 3, at = 40 },
    SHAMAN  = { base = 2, upgrade = 3, at = 40 },
    ROGUE   = { base = 2 },
    DRUID   = { base = 2 },
    MAGE    = { base = 1 },
    PRIEST  = { base = 1 },
    WARLOCK = { base = 1 },
}
Rules.ARMOR_PROFICIENCY_EVIDENCE = "T6-partial"

function Rules:GetClasses()
    local classes = {}
    for class in pairs(ARMOR_PROFICIENCY) do classes[#classes + 1] = class end
    table.sort(classes)
    return classes
end

-- Highest wearable armor subclass, or nil when the class is unknown.
function Rules:GetMaxArmorSubclass(classFile, level)
    local rule = ARMOR_PROFICIENCY[classFile]
    if not rule then return nil end
    if rule.upgrade and type(level) == "number" and level >= rule.at then return rule.upgrade end
    return rule.base
end

function Rules:IsLevelRestricted(level)
    return type(level) ~= "number" or level < self.LEVEL_UNRESTRICTED
end

-- Reason an account-owned appearance is not usable by a character:
-- "weapon" | "armor" | "level" | "other".
-- kind is the Catalog kind; armorSubclass may be nil (unknown).
function Rules:UnusableReason(kind, armorSubclass, character)
    if kind == "oneHand" or kind == "twoHand" or kind == "ranged" or kind == "offHand" then return "weapon" end
    local level = type(character) == "table" and character.level or nil
    if kind == "armorTyped" then
        local maximum = type(character) == "table" and self:GetMaxArmorSubclass(character.class, level) or nil
        if maximum and type(armorSubclass) == "number" and armorSubclass >= 1 and armorSubclass <= 4 then
            if armorSubclass > maximum then return "armor" end
            if self:IsLevelRestricted(level) then return "level" end
            return "other"
        end
    end
    if kind == "common" and self:IsLevelRestricted(level) then return "level" end
    return "other"
end

-- When an item's appearance unlocks on Forever:
-- "loot" (grey/white: on loot, T2), "questTurnIn" (all quest choices, T3),
-- "binder" (raid epic: final binder), "lootEligible" (dungeon BoP green/blue:
-- every eligible looter), "bind" otherwise, "unknown" without facts.
function Rules:GetUnlockTrigger(facts)
    if type(facts) ~= "table" then return "unknown" end
    if facts.context == "questReward" then return "questTurnIn" end
    local quality = facts.quality
    if type(quality) ~= "number" then return "unknown" end
    if quality <= 1 then return "loot" end
    if facts.context == "raid" and quality >= 4 then return "binder" end
    if facts.context == "dungeon" and (quality == 2 or quality == 3) then return "lootEligible" end
    return "bind"
end

-- Forever unlocks every choice of a quest reward (T3).
function Rules:QuestChoicesAllUnlock() return Addon.Target:Has("questChoicesAllUnlock") end

-- Item hints (Common/Hints.lua) ---------------------------------------------
-- Any class collects any armor on Forever (official + T3/T6): no rule makes
-- an item uncollectable for the current character.
function Rules:CanCollect() return nil end

-- Grey and white equipment unlocks its appearance on loot (T2).
function Rules:UnlocksOnLoot(quality)
    return Addon.Target:Has("unlockOnLoot") and type(quality) == "number" and quality <= 1
end

-- No bind-dependent note: Forever unlock triggers depend on loot context
-- (dungeon / raid), which a tooltip cannot see.
function Rules:LearnNoteKey() return nil end

-- Selling keeps the appearance only when it is already permanently in the
-- collection. Temporary or unknown states are never safe.
function Rules:IsSafeToSell(state)
    local S = Addon.Model.STATE
    return state == S.SOURCE_OWNED or state == S.SAME_APPEARANCE
end
