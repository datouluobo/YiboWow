local _, Addon = ...

-- Forever static catalog. Category IDs follow Enum.TransmogCollectionType
-- (1 head … 29 paired weapons, matching the probe's T0/T6 samples). Names are
-- always plugin locale keys: GetCategoryInfo returns nil for armor slots and
-- for weapons the current class cannot use (T0, T6).
local Catalog = {}
Addon.Catalog = Catalog

-- group: "armor" | "weapon"; kind: "armorTyped" (heatmap row × armor type),
-- "common" (back/shirt/tabard, one span row), or a weapon family.
local CATEGORIES = {
    { id = 1,  key = "HEAD",       group = "armor",  kind = "armorTyped", row = "head" },
    { id = 2,  key = "SHOULDER",   group = "armor",  kind = "armorTyped", row = "shoulder" },
    { id = 3,  key = "BACK",       group = "armor",  kind = "common",     row = "back" },
    { id = 4,  key = "CHEST",      group = "armor",  kind = "armorTyped", row = "chest" },
    { id = 5,  key = "SHIRT",      group = "armor",  kind = "common",     row = "shirt" },
    { id = 6,  key = "TABARD",     group = "armor",  kind = "common",     row = "tabard" },
    { id = 7,  key = "WRIST",      group = "armor",  kind = "armorTyped", row = "wrist" },
    { id = 8,  key = "HANDS",      group = "armor",  kind = "armorTyped", row = "hands" },
    { id = 9,  key = "WAIST",      group = "armor",  kind = "armorTyped", row = "waist" },
    { id = 10, key = "LEGS",       group = "armor",  kind = "armorTyped", row = "legs" },
    { id = 11, key = "FEET",       group = "armor",  kind = "armorTyped", row = "feet" },
    { id = 12, key = "WAND",       group = "weapon", kind = "ranged" },
    { id = 13, key = "AXE_1H",     group = "weapon", kind = "oneHand" },
    { id = 14, key = "SWORD_1H",   group = "weapon", kind = "oneHand" },
    { id = 15, key = "MACE_1H",    group = "weapon", kind = "oneHand" },
    { id = 16, key = "DAGGER",     group = "weapon", kind = "oneHand" },
    { id = 17, key = "FIST",       group = "weapon", kind = "oneHand" },
    { id = 18, key = "SHIELD",     group = "weapon", kind = "offHand" },
    { id = 19, key = "HOLDABLE",   group = "weapon", kind = "offHand" },
    { id = 20, key = "AXE_2H",     group = "weapon", kind = "twoHand" },
    { id = 21, key = "SWORD_2H",   group = "weapon", kind = "twoHand" },
    { id = 22, key = "MACE_2H",    group = "weapon", kind = "twoHand" },
    { id = 23, key = "STAFF",      group = "weapon", kind = "twoHand" },
    { id = 24, key = "POLEARM",    group = "weapon", kind = "twoHand" },
    { id = 25, key = "BOW",        group = "weapon", kind = "ranged" },
    { id = 26, key = "GUN",        group = "weapon", kind = "ranged" },
    { id = 27, key = "CROSSBOW",   group = "weapon", kind = "ranged" },
    { id = 28, key = "WARGLAIVES", group = "weapon", kind = "oneHand" },
    { id = 29, key = "PAIRED",     group = "weapon", kind = "oneHand" },
}

local BY_ID = {}
for order, entry in ipairs(CATEGORIES) do
    entry.order = order
    entry.labelKey = "CATEGORY." .. entry.key
    BY_ID[entry.id] = entry
end

-- Heatmap rows, top to bottom. Armor-typed rows have one cell per armor
-- column; common rows are a single span cell (all classes can use them).
local ROWS = {
    { id = "head",     categoryID = 1,  span = false },
    { id = "shoulder", categoryID = 2,  span = false },
    { id = "chest",    categoryID = 4,  span = false },
    { id = "wrist",    categoryID = 7,  span = false },
    { id = "hands",    categoryID = 8,  span = false },
    { id = "waist",    categoryID = 9,  span = false },
    { id = "legs",     categoryID = 10, span = false },
    { id = "feet",     categoryID = 11, span = false },
    { id = "back",     categoryID = 3,  span = true, kind = "common" },
    { id = "shirt",    categoryID = 5,  span = true, kind = "common" },
    { id = "tabard",   categoryID = 6,  span = true, kind = "common" },
}
for _, row in ipairs(ROWS) do row.labelKey = BY_ID[row.categoryID].labelKey end

-- Armor columns keyed by Enum.ItemArmorSubclass (1 cloth … 4 plate). Any other
-- subclass in an armor-typed slot is reported under "other".
local ARMOR_COLUMNS = {
    { id = "cloth",   subclass = 1, labelKey = "ARMOR.CLOTH" },
    { id = "leather", subclass = 2, labelKey = "ARMOR.LEATHER" },
    { id = "mail",    subclass = 3, labelKey = "ARMOR.MAIL" },
    { id = "plate",   subclass = 4, labelKey = "ARMOR.PLATE" },
}
local ARMOR_BY_SUBCLASS = {}
for _, column in ipairs(ARMOR_COLUMNS) do ARMOR_BY_SUBCLASS[column.subclass] = column.id end

local WEAPON_GROUPS = {
    { id = "oneHand", labelKey = "WEAPON_GROUP.ONE_HAND" },
    { id = "twoHand", labelKey = "WEAPON_GROUP.TWO_HAND" },
    { id = "ranged",  labelKey = "WEAPON_GROUP.RANGED" },
    { id = "offHand", labelKey = "WEAPON_GROUP.OFF_HAND" },
}

-- Enum TransmogSource (product doc): 1 boss drop … 10 trading post.
local SOURCE_TYPES = {
    [1] = "BOSS", [2] = "QUEST", [3] = "VENDOR", [4] = "WORLD_DROP", [5] = "HIDDEN_UNTIL_COLLECTED",
    [6] = "NOT_COLLECTABLE", [7] = "ACHIEVEMENT", [8] = "PROFESSION", [9] = "INVALID", [10] = "TRADING_POST",
}

local function CopyEntry(entry)
    local copy = {}
    for key, value in pairs(entry) do copy[key] = value end
    return copy
end

-- Unknown IDs (an enum value this catalog does not list) get a stable
-- fallback so they still count and render; group "other".
function Catalog:Get(categoryID)
    local entry = BY_ID[categoryID]
    if entry then return CopyEntry(entry) end
    if type(categoryID) ~= "number" then return nil end
    return { id = categoryID, key = "UNKNOWN", group = "other", kind = "other", order = 1000 + categoryID,
        labelKey = "CATEGORY.UNKNOWN" }
end

function Catalog:IsKnown(categoryID) return BY_ID[categoryID] ~= nil end
function Catalog:GetGroup(categoryID) local e = BY_ID[categoryID]; return e and e.group or "other" end
function Catalog:GetKind(categoryID) local e = BY_ID[categoryID]; return e and e.kind or "other" end
function Catalog:IsArmorTyped(categoryID) return self:GetKind(categoryID) == "armorTyped" end

function Catalog:GetDefaultCategoryIDs()
    local ids = {}
    for _, entry in ipairs(CATEGORIES) do ids[#ids + 1] = entry.id end
    return ids
end

function Catalog:GetCategories()
    local list = {}
    for _, entry in ipairs(CATEGORIES) do list[#list + 1] = CopyEntry(entry) end
    return list
end

function Catalog:GetCategoriesByGroup(group)
    local list = {}
    for _, entry in ipairs(CATEGORIES) do
        if entry.group == group then list[#list + 1] = CopyEntry(entry) end
    end
    return list
end

function Catalog:GetHeatmapRows()
    local list = {}
    for _, row in ipairs(ROWS) do list[#list + 1] = CopyEntry(row) end
    return list
end

function Catalog:GetArmorColumns()
    local list = {}
    for _, column in ipairs(ARMOR_COLUMNS) do list[#list + 1] = CopyEntry(column) end
    return list
end

-- "cloth" | "leather" | "mail" | "plate" | "other" | nil (unknown subclass).
function Catalog:GetArmorColumn(subclass)
    if type(subclass) ~= "number" then return nil end
    return ARMOR_BY_SUBCLASS[subclass] or "other"
end

function Catalog:GetWeaponGroups()
    local list = {}
    for _, group in ipairs(WEAPON_GROUPS) do list[#list + 1] = CopyEntry(group) end
    return list
end

function Catalog:GetSourceTypeLabelKey(sourceType)
    local key = SOURCE_TYPES[sourceType]
    return key and ("SOURCE." .. key) or "SOURCE.UNKNOWN"
end

function Catalog:ResolveSourceType(sourceType, itemID)
    -- Forever can report CantCollect for collected recipe products.
    -- Preserve explicit acquisition types and unknown non-recipe items.
    if (sourceType == nil or sourceType == 0 or sourceType == 6) and Addon.CraftedItems[itemID] then
        return 8
    end
    return sourceType
end

function Catalog:GetSourceTypes()
    local list = {}
    for id = 1, 10 do list[#list + 1] = { id = id, labelKey = "SOURCE." .. SOURCE_TYPES[id] } end
    return list
end
