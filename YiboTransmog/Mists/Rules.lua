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
