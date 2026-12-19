local _, Addon = ...
local T = Addon.Text

-- Shared display state: the main window, the hover preview, the Tooltip and
-- the HandyNotes plugin all read names, beasts and statuses from here.

local mapNames = {}

-- In-game teaching evidence, keyed by pet spell ID and creature NPC ID.
local verifiedTeachers = {
    [1265899] = { [2322] = true }, -- Dust Cloud Rank 1, Foreststrider
}

local function ClientLocale()
    local locale = GetLocale and GetLocale() or "enUS"
    return (locale == "zhCN" or locale == "zhTW") and locale or "enUS"
end

local function Locale()
    local core = Addon.core
    if core and core.Locale and core.Locale:GetLanguage() == "en" then return "enUS" end
    return ClientLocale() == "zhTW" and "zhTW" or "zhCN"
end

local function PickName(names)
    if type(names) ~= "table" then return nil end
    local locale = Locale()
    return names[locale] or (locale == "zhTW" and names.zhCN) or names.enUS or names.zhCN or names.zhTW
end

-- Unit names read in game are in the client language. Only names that differ
-- from the packaged catalog are kept (db.liveNames[clientLocale][npcID]) so the
-- next data generation can be corrected.
function Addon.ObserveBeastName(npcID, name)
    local beast = Addon.Beast(npcID)
    if not (beast and type(name) == "string" and name ~= "") then return end
    local locale = ClientLocale()
    local names = Addon.db.liveNames
    if type(names) ~= "table" then names = {}; Addon.db.liveNames = names end
    if beast.names[locale] == name then
        if names[locale] then names[locale][npcID] = nil end
        return
    end
    names[locale] = names[locale] or {}
    names[locale][npcID] = name
end

local function LiveName(npcID)
    local names = Addon.db and Addon.db.liveNames
    local locale = Locale()
    if locale ~= ClientLocale() then return nil end
    return type(names) == "table" and type(names[locale]) == "table" and names[locale][npcID] or nil
end

function Addon.RankLabel(id)
    local rank = Addon.Rank(id)
    if not rank then return tostring(id) end
    return T("rankLabel", Addon.AbilityName(rank.ability), rank.rank)
end

-- A name read from the live unit wins over the packaged pfQuest name.
function Addon.BeastName(npcID)
    local live = LiveName(npcID)
    if live then return live end
    local beast = Addon.Beast(npcID)
    return beast and PickName(beast.names) or T("beastUnnamed", npcID)
end

function Addon.FamilyName(key)
    local family = key and Addon.Family(key)
    return family and PickName(family.names) or key
end

function Addon.FamiliesText(id)
    local rank = Addon.Rank(id)
    if not rank or rank.families == true then return T("allFamilies") end
    local names = {}
    for _, key in ipairs(rank.families or {}) do names[#names + 1] = Addon.FamilyName(key) end
    return table.concat(names, T("listSeparator"))
end

function Addon.MapName(mapID)
    if not mapID then return nil end
    if mapNames[mapID] == nil then
        local info = Addon.SafeRead(C_Map and C_Map.GetMapInfo, mapID)
        mapNames[mapID] = type(info) == "table" and type(info.name) == "string" and info.name or false
    end
    return mapNames[mapID] or nil
end

function Addon.CurrentMapID()
    local id = Addon.SafeRead(C_Map and C_Map.GetBestMapForUnit, "player")
    return type(id) == "number" and id or nil
end

function Addon.LevelText(beast)
    if not (beast and beast.minLevel) then return T("unknownValue") end
    if beast.maxLevel and beast.maxLevel ~= beast.minLevel then
        return T("beastLevel", beast.minLevel .. "-" .. beast.maxLevel)
    end
    return T("beastLevel", tostring(beast.minLevel))
end

-- Every teaching beast of a rank, sorted by level (default) or by zone.
function Addon.SortedBeasts(id, mode)
    local rank = Addon.Rank(id)
    local verified = verifiedTeachers[id]
    local list, here = {}, Addon.CurrentMapID()
    for _, npcID in ipairs(rank and rank.teachers or {}) do
        local beast = Addon.Beast(npcID) or { id = npcID, names = {}, coords = {} }
        local entry = { id = npcID, beast = beast, name = Addon.BeastName(npcID), zone = Addon.MapName(beast.mapID),
            here = here ~= nil and beast.mapID == here }
        if verified and verified[npcID] then
            entry.verifiedTeaching = T("beastVerifiedTeaching", Addon.RankLabel(id))
        end
        list[#list + 1] = entry
    end
    local function Level(entry) return entry.beast.minLevel or math.huge end
    table.sort(list, function(a, b)
        if mode == "zone" then
            local left, right = a.zone or "\255", b.zone or "\255"
            if left ~= right then return left < right end
        end
        if Level(a) ~= Level(b) then return Level(a) < Level(b) end
        return a.id < b.id
    end)
    return list
end

function Addon.BeastClassText(beast)
    local class = beast and beast.classification
    if type(class) ~= "string" or class == "" then return nil end
    return T("beast" .. class:sub(1, 1):upper() .. class:sub(2))
end

function Addon.BeastLine(entry)
    local beast = entry.beast
    local parts = { entry.name }
    if beast.family then parts[#parts + 1] = Addon.FamilyName(beast.family) end
    parts[#parts + 1] = Addon.LevelText(beast)
    local where = entry.zone or T("beastUnknownZone")
    local coords = beast.coords or {}
    if coords[1] and coords[2] then where = where .. " " .. T("beastCoords", coords[1], coords[2]) end
    parts[#parts + 1] = where
    local text = table.concat(parts, " · ")
    local class = Addon.BeastClassText(beast)
    if class then text = text .. " · " .. class end
    if entry.here then text = text .. " · " .. T("beastHere") end
    return text
end

-- Status presentation shared by the table, hover and settings preview.
local hunterKeys = { known = "known", unlearned = "unlearned", unknown = "unknown" }
function Addon.HunterText(state) return T(hunterKeys[state] or "unknown") end

function Addon.HunterColor(state)
    local colors = Addon.core.UITheme.Colors
    if state == "known" then return colors.success end
    if state == "unlearned" then return colors.text end
    return colors.muted
end

local petKeys = {
    known = "petKnown", trainable = "petTrainable", needHunter = "petNeedHunter", hunterUnknown = "petHunterUnknown",
    family = "petFamily", blocked = "petBlocked", unknown = "petUnknown", empty = "petEmpty", unread = "petUnread",
}
function Addon.PetText(state, detail)
    if state == "level" then return T("petLevel", detail) end
    if state == "points" then return T("petPoints", detail) end
    return T(petKeys[state] or "petUnknown")
end

function Addon.PetColor(state)
    local colors = Addon.core.UITheme.Colors
    if state == "known" then return colors.success end
    if state == "trainable" then return colors.accent end
    if state == "level" or state == "points" or state == "blocked" then return colors.warning end
    if state == "needHunter" then return colors.text end
    return colors.muted
end

function Addon.PetDisplayName(pet)
    if not pet then return nil end
    return pet.name or T("petFallbackName", tostring(pet.petNumber))
end

function Addon.StepText(step, detail)
    if step == "hunterLearn" then return T(detail == "unknown" and "stepHunterUnknown" or "stepHunterLearn") end
    if step == "level" then return T("stepLevel", detail) end
    if step == "points" then return T("stepPoints", detail) end
    local keys = { done = "stepDone", summon = "stepSummon", teach = "stepTeach", blocked = "stepBlocked",
        unknown = "stepUnknown", petMissing = "stepPetMissing" }
    return T(keys[step] or "stepUnknown")
end

function Addon.StepColor(step)
    local colors = Addon.core.UITheme.Colors
    if step == "done" then return colors.success end
    if step == "teach" or step == "summon" then return colors.accent end
    if step == "level" or step == "points" or step == "blocked" then return colors.warning end
    return colors.text
end

-- Filters -----------------------------------------------------------------

Addon.FILTER_DEFAULTS = { search = "", source = "all", hunter = "all", pet = "all", status = "all",
    level = "all", tracked = false, beastSort = "level" }

function Addon.Filters()
    local filters = Addon.db.settings.filters
    for key, value in pairs(Addon.FILTER_DEFAULTS) do
        if type(filters[key]) ~= type(value) then filters[key] = value end
    end
    return filters
end

function Addon.ClearFilters()
    local filters = Addon.Filters()
    for key, value in pairs(Addon.FILTER_DEFAULTS) do
        if key ~= "beastSort" then filters[key] = value end
    end
end

function Addon.FiltersActive()
    local filters = Addon.Filters()
    for key, value in pairs(Addon.FILTER_DEFAULTS) do
        if key ~= "beastSort" and filters[key] ~= value then return true end
    end
    return false
end

local function SearchText(id)
    local rank = Addon.Rank(id)
    local parts = { Addon.AbilityName(rank.ability), Addon.RankLabel(id), rank.ability }
    for _, npcID in ipairs(rank.teachers) do
        local beast = Addon.Beast(npcID)
        parts[#parts + 1] = Addon.BeastName(npcID)
        if beast then
            for _, name in pairs(beast.names) do parts[#parts + 1] = name end
            parts[#parts + 1] = Addon.MapName(beast.mapID)
        end
    end
    return table.concat(parts, "\n"):lower()
end

local function PetsFor(record, filters)
    if filters.pet == "all" then
        local list = {}
        for _, slot in ipairs(Addon.PET_SLOTS) do
            local pet = Addon.PetInSlot(record, slot)
            if pet then list[#list + 1] = pet end
        end
        return list
    end
    local pet = Addon.PetInSlot(record, filters.pet)
    return pet and { pet } or {}
end

local statusMatch = {
    trainable = { trainable = true },
    blocked = { level = true, points = true },
    known = { known = true },
}

-- Returns the visible rank IDs, and when empty the key of the filter that emptied it.
function Addon.FilterRanks(record, characterID)
    local filters = Addon.Filters()
    local query = filters.search:lower():gsub("^%s+", ""):gsub("%s+$", "")
    local pets = PetsFor(record, filters)
    local levelCap
    if filters.level == "pet" then
        for _, pet in ipairs(pets) do
            if type(pet.level) == "number" then levelCap = math.max(levelCap or 0, pet.level) end
        end
    end
    local steps = {
        { "emptyTracked", filters.tracked, function(id) return record and record.tracked[id] ~= nil end },
        { "emptySearch", query ~= "", function(id) return SearchText(id):find(query, 1, true) ~= nil end },
        { "emptySource", filters.source ~= "all", function(id) return Addon.Rank(id).source == filters.source end },
        { "emptyHunter", filters.hunter ~= "all", function(id)
            local state = Addon.HunterState(record, id)
            if filters.hunter == "known" then return state == "known" end
            return state ~= "known"
        end },
        { "emptyPet", filters.pet ~= "all", function(id)
            return pets[1] ~= nil and Addon.FamilyCanLearn(pets[1].family, id)
        end },
        { "emptyPetStatus", filters.status ~= "all", function(id)
            for _, pet in ipairs(pets) do
                if statusMatch[filters.status][Addon.PetStatus(record, pet, id, characterID, true)] then return true end
            end
            return false
        end },
        { "emptyPetLevel", filters.level == "pet", function(id)
            local level = Addon.Requirement(record, id)
            return levelCap ~= nil and (type(level) ~= "number" or level <= levelCap)
        end },
    }
    local ids = {}
    for _, id in Addon.EachRank() do ids[#ids + 1] = id end
    for _, step in ipairs(steps) do
        if step[2] then
            local kept = {}
            for _, id in ipairs(ids) do if step[3](id) then kept[#kept + 1] = id end end
            if #kept == 0 then return kept, step[1] end
            ids = kept
        end
    end
    return ids
end
