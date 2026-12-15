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
