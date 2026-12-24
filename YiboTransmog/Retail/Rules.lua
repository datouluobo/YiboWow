local _, Addon = ...

local Rules = {}
Addon.Rules = Rules

-- Primary armor for the class label; native flags decide if a visual is usable.
local ARMOR = {
    DEATHKNIGHT = 4, PALADIN = 4, WARRIOR = 4,
    EVOKER = 3, HUNTER = 3, SHAMAN = 3,
    DEMONHUNTER = 2, DRUID = 2, MONK = 2, ROGUE = 2,
    MAGE = 1, PRIEST = 1, WARLOCK = 1,
}

function Rules:GetClasses()
    local classes = {}
    for class in pairs(ARMOR) do classes[#classes + 1] = class end
    table.sort(classes)
    return classes
end

function Rules:GetMaxArmorSubclass(class)
    return ARMOR[class]
end

function Rules:UnusableReason()
    return "other"
end

-- Item hints (Common/Hints.lua) ---------------------------------------------
-- Retail decides collectability natively (armor type and class rules change
-- by patch): facts.nativeCanCollect comes from PlayerCanCollectSource.
function Rules:CanCollect(facts)
    if type(facts) ~= "table" then return nil end
    return facts.nativeCanCollect
end

function Rules:UnlocksOnLoot() return false end

-- Every quest choice unlocks on turn-in (official).
function Rules:QuestChoicesAllUnlock() return true end

-- Bind on equip items are learned once they bind (equip, use or sell).
function Rules:LearnNoteKey(bindType)
    if bindType == 2 then return "HINT.LEARN_ON_BIND" end
    return nil
end

function Rules:IsSafeToSell(state)
    local S = Addon.Model.STATE
    return state == S.SOURCE_OWNED or state == S.SAME_APPEARANCE
end
