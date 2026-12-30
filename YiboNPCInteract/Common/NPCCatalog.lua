local YQB = _G.YNI
local Core = _G.YiboCore

-- Account-wide NPC quest catalog (product plan §3.2, user decision
-- 2026-12-02).  YiboNPCInteract owns this data; it lives in the target's own
-- SavedVariables:
--   db.npcCatalog[npcKey] = { name, npcID, kind, seenAt,
--       quests = { [questID] = { title, firstSeen, lastSeen, repeatable } } }
--   db.characterData[characterID].completed[questID] = time()
-- Quests are only added or refreshed, never removed because the current menu
-- does not list them; the size caps drop the least recently seen entries.
-- Completion of repeatable quests is never stored: their status comes from
-- the live client and the separate session-only daily index.
-- Catalog rows are display data for the NPC panel; automation reads the live
-- menus only (Common/AutoQuest.lua).
local Catalog = {}
YQB.NPCCatalog = Catalog

-- Tests may lower these caps.
Catalog.limits = { quests = 200, npcs = 3000 }

local KINDS = { Creature = "npc", Vehicle = "npc", GameObject = "obj" }

local function ValidID(id)
    id = tonumber(id)
    return id and id > 0 and id or nil
end

local function Now()
    return type(time) == "function" and time() or 0
end

-- Creature, vehicle and game object GUIDs carry their ID in the sixth field:
-- Kind-0-[server]-[instance]-[zone]-[id]-[spawn].  Players (item-started
-- quests) and other kinds have no persistent key.
function Catalog.ParseGUID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    local prefix = KINDS[kind]
    id = ValidID(id)
    if prefix and id then return prefix, id end
end

-- npcKey ("npc:<id>" / "obj:<id>"), kind, id.
function Catalog.KeyForGUID(guid)
    local kind, id = Catalog.ParseGUID(guid)
    if kind then return kind .. ":" .. id, kind, id end
end

local function Store()
    local db = YQB.GetDatabase()
    if type(db.npcCatalog) ~= "table" then db.npcCatalog = {} end
    return db.npcCatalog
end

-- Drops the least recently seen entries (by field) until the table holds at
-- most limit entries.  Entries touched by the current recording go last, so
-- they are only dropped when they alone exceed the limit.
local function Evict(entries, limit, field, keep)
    local count = 0
    for _ in pairs(entries) do count = count + 1 end
    if count <= limit then return end
    local keys = {}
    for key, value in pairs(entries) do
        keys[#keys + 1] = { key = key, kept = keep[key] == true, at = type(value) == "table" and tonumber(value[field]) or 0 }
    end
    table.sort(keys, function(a, b)
        if a.kept ~= b.kept then return not a.kept end
        if a.at ~= b.at then return a.at < b.at end
        return tostring(a.key) < tostring(b.key)
    end)
    for index = 1, count - math.max(0, limit) do entries[keys[index].key] = nil end
end

-- npc = { key, name, kind, id }; quests = list of { id, title, repeatable }.
-- NPCs without quests are not stored.
function Catalog.Record(npc, quests)
    if type(npc) ~= "table" or type(npc.key) ~= "string" or type(quests) ~= "table" or #quests == 0 then return false end
    local store, now = Store(), Now()
    local entry = store[npc.key]
    if type(entry) ~= "table" then
        entry = {}
        store[npc.key] = entry
    end
    if type(entry.quests) ~= "table" then entry.quests = {} end
    if type(npc.name) == "string" and npc.name ~= "" then entry.name = npc.name end
    entry.npcID, entry.kind, entry.seenAt = npc.id or entry.npcID, npc.kind or entry.kind, now
    local touched = {}
    for _, quest in ipairs(quests) do
        local id = ValidID(quest.id)
        if id then
            local record = entry.quests[id]
            if type(record) ~= "table" then
                record = { firstSeen = now }
                entry.quests[id] = record
            end
            if type(quest.title) == "string" and quest.title ~= "" then record.title = quest.title end
            record.lastSeen = now
            if quest.repeatable then record.repeatable = true end
            touched[id] = true
        end
    end
    Evict(entry.quests, Catalog.limits.quests, "lastSeen", touched)
    Evict(store, Catalog.limits.npcs, "seenAt", { [npc.key] = true })
    YQB.PersistDB()
    return true
end

function Catalog.Get(key)
    local entry = type(key) == "string" and Store()[key] or nil
    if type(entry) == "table" and type(entry.quests) == "table" then return entry end
end

-- Repeatable when any catalog entry says so, or the client reports it now.
function Catalog.IsRepeatable(id, key)
    id = ValidID(id)
    if not id then return false end
    local entry = Catalog.Get(key)
    local record = entry and entry.quests[id]
    if type(record) == "table" and record.repeatable then return true end
    for _, other in pairs(Store()) do
        local quest = type(other) == "table" and type(other.quests) == "table" and other.quests[id]
        if type(quest) == "table" and quest.repeatable then return true end
    end
    if YQB.IsQuestRecurring then
        local ok, recurring = pcall(YQB.IsQuestRecurring, id)
        if ok and recurring then return true end
    end
    return false
end

-- The client's own completion flag for the current character (guarded).
function Catalog.IsFlaggedCompleted(id)
    local api = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    if type(api) == "function" then
        local ok, done = pcall(api, id)
        if ok and done ~= nil then return done == true end
    end
    if type(IsQuestFlaggedCompleted) == "function" then
        local ok, done = pcall(IsQuestFlaggedCompleted, id)
        if ok then return done == true or done == 1 end
    end
    return false
end

-- QUEST_TURNED_IN: non-repeatable quests are recorded for the current
-- character only.
function Catalog.RecordCompletion(id, repeatable)
    id = ValidID(id)
    if not id or repeatable then return false end
    local db, characterID = YQB.GetDatabase(), YQB.GetCurrentCharacterID()
    local data = characterID and db.characterData[characterID]
    if type(data) ~= "table" then return false end
    if type(data.completed) ~= "table" then data.completed = {} end
    data.completed[id] = Now()
    YQB.PersistDB()
    return true
end

-- done: the current character completed it (client flag or record);
-- others: IDs of other characters with a completion record.
function Catalog.GetCompletion(id, repeatable)
    local db, current = YQB.GetDatabase(), YQB.GetCurrentCharacterID()
    local others = {}
    if repeatable then return Catalog.IsFlaggedCompleted(id), others end
    local data = db.characterData[current]
    local done = type(data) == "table" and type(data.completed) == "table" and data.completed[id] ~= nil
    if not done then done = Catalog.IsFlaggedCompleted(id) end
    for characterID, other in pairs(db.characterData) do
        if characterID ~= current and type(other) == "table" and type(other.completed) == "table" and other.completed[id] then
            others[#others + 1] = characterID
        end
    end
    return done, others
end

-- Core display names of the given characters; unknown characters are left out.
function Catalog.FormatCharacters(ids)
    local names = {}
    for _, characterID in ipairs(ids or {}) do
        local character = Core.Characters:Get(characterID, { identityOnly = true })
        local name = character and (Core.Characters:FormatName(character, { nameMode = "short" }) or character.name)
        if type(name) == "string" and name ~= "" then names[#names + 1] = name end
    end
    table.sort(names)
    return names
end

function Catalog.CountCompleted(data)
    local count = 0
    for _ in pairs(type(data) == "table" and type(data.completed) == "table" and data.completed or {}) do count = count + 1 end
    return count
end

-- Data & cache: wipes the catalog and every character's completion records.
-- Block rules are kept.
function Catalog.Clear()
    local db = YQB.GetDatabase()
    db.npcCatalog = {}
    YQB.NPCInteraction.ClearDaily()
    for _, data in pairs(db.characterData) do
        if type(data) == "table" then data.completed = nil end
    end
    YQB.PersistDB()
    YQB.NotifyCorePageChanged()
    return true
end
