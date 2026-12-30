local _, Addon = ...

local Rules = {}
Addon.Rules = Rules

local armor = {
    WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4,
    HUNTER = 3, SHAMAN = 3,
    ROGUE = 2, DRUID = 2, MONK = 2,
    MAGE = 1, PRIEST = 1, WARLOCK = 1,
}

function Rules:GetClasses()
    local classes = {}
    for class in pairs(armor) do classes[#classes + 1] = class end
    table.sort(classes)
    return classes
end

function Rules:GetMaxArmorSubclass(classFile, level)
    local maximum = armor[classFile]
    if maximum and maximum >= 3 and level and level < 40 then return maximum - 1 end
    return maximum
end

function Rules:UnusableReason(kind, subclass, character)
    if kind == "armorTyped" then
        local maximum = self:GetMaxArmorSubclass(character.class, character.level)
        if maximum and subclass and subclass >= 1 and subclass <= 4 and subclass ~= maximum then return "armor" end
    elseif kind == "oneHand" or kind == "twoHand" or kind == "ranged" or kind == "offHand" then
        return "weapon"
    end
    return "other"
end

-- Item hints (Common/Hints.lua) ---------------------------------------------
-- Mists collects armor only of the class's main (highest wearable) armor
-- type (user test, 多版本幻化规则与分层设计.md §2). facts = { kind,
-- armorSubclass, class, level }. Returns false when the rule rejects the
-- item, true when it allows it, nil when it cannot judge (weapons, cloaks,
-- unknown class or subclass).
-- Mists wardrobe eligibility applies to the item, not the viewing character.
function Rules:SupportsQuality(quality)
    if type(quality) ~= "number" or quality < 0 then return nil end
    return quality > 1
end

Rules.checkCharacterArmor = true
function Rules:CanCollect(facts)
    if type(facts) ~= "table" or facts.kind ~= "armorTyped" then return nil end
    local subclass = facts.armorSubclass
    if type(subclass) ~= "number" or subclass < 1 or subclass > 4 then return nil end
    local maximum = self:GetMaxArmorSubclass(facts.class, facts.level)
    if not maximum then return nil end
    return subclass == maximum
end

-- Mists keeps loot-only unlocks out: equipment unlocks once bound.
function Rules:UnlocksOnLoot() return false end

-- Only the chosen reward unlocks (user test).
function Rules:QuestChoicesAllUnlock() return false end

-- Bind on equip (bindType 2): the appearance is collected once the item binds.
function Rules:LearnNoteKey(bindType, restricted)
    if bindType == 2 and restricted then return "HINT.BIND_ALT" end
    if bindType == 2 then return "HINT.LEARN_ON_BIND" end
    return nil
end

function Rules:IsSafeToSell(state)
    local S = Addon.Model.STATE
    return state == S.SOURCE_OWNED or state == S.SAME_APPEARANCE
end
