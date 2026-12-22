local _, Addon = ...
-- Forever data adapter: SavedVariables shape and validation, reading existing
-- characters from the Core directory and Core data domains, and the target
-- data needed for that (skill-line and race-file mappings). Everything here is
-- read-only towards Core; the plan store is owned by this addon.
local Model = Addon.Model
local Data = {}
Addon.Data = Data

Data.SCHEMA = 1

-- Forever primary/gathering skill lines -> catalog root profession. Core's
-- profession profile reports the parent skill line (for example 165 for
-- leatherworking, confirmed by the YiboLegacy evidence); the 29xx IDs are the
-- Legacy challenge ladders of the same professions and are accepted too.
Data.SKILL_LINES = {
    [171] = "alchemy", [2937] = "alchemy",
    [164] = "blacksmithing", [2938] = "blacksmithing",
    [333] = "enchanting", [2940] = "enchanting",
    [202] = "engineering", [2941] = "engineering",
    [165] = "leatherworking", [2945] = "leatherworking",
    [197] = "tailoring", [2948] = "tailoring",
    [182] = "herbalism", [186] = "mining", [393] = "skinning",
}

-- UnitRace raceFile -> catalog race ID. The Skyborne sub-race tokens are not
-- observed on the client yet (catalog clientRaceFileVerified = false); the
-- shared token is resolved by faction, the specific tokens directly.
Data.RACE_FILES = {
    Human = "HUMAN", Dwarf = "DWARF", NightElf = "NIGHTELF", Gnome = "GNOME",
    Orc = "ORC", Tauren = "TAUREN", Troll = "TROLL", Scourge = "SCOURGE",
    Highborne = "HIGHBORNE", Windshaper = "WINDSHAPER",
}
Data.SKYBORNE_BY_FACTION = { Alliance = "HIGHBORNE", Horde = "WINDSHAPER" }

local function Catalog() return Addon.Catalogs.Forever end
local function Index() return Model.IndexCatalog(Catalog()) end

-------------------------------------------------------------------------------
-- Store
-------------------------------------------------------------------------------

-- previewColumns: entry-hover columns chosen in Core 字段与悬停 (optional
-- table added within schema 1; a missing table means the default columns).
local SETTING_TABLES = { "soloOverrides", "currentBuilds", "currentBranches", "previewColumns" }

-- Returns the store table, or nil when the saved data is not a schema 1 store.
-- A bad store is never repaired or replaced; the caller stops instead.
function Data.OpenStore(saved)
    if saved == nil then
        return { schema = Data.SCHEMA, plans = {}, settings = { soloOverrides = {}, currentBuilds = {}, currentBranches = {},
            previewColumns = {} } }
    end
    if type(saved) ~= "table" or saved.schema ~= Data.SCHEMA or type(saved.plans) ~= "table" then return nil end
    if saved.settings ~= nil and type(saved.settings) ~= "table" then return nil end
    if saved.current ~= nil and type(saved.current) ~= "string" then return nil end
    for id, entry in pairs(saved.plans) do
        if type(id) ~= "string" or type(entry) ~= "table" or type(entry.plan) ~= "table" then return nil end
    end
    for _, key in ipairs(SETTING_TABLES) do
        local value = saved.settings and saved.settings[key]
        if value ~= nil and type(value) ~= "table" then return nil end
    end
    saved.settings = saved.settings or {}
    for _, key in ipairs(SETTING_TABLES) do saved.settings[key] = saved.settings[key] or {} end
    return saved
end

function Data.CountPlans(store)
    local count = 0
    for _ in pairs(store.plans) do count = count + 1 end
    return count
end

-- Number of a "plan:<n>" ID, or nil.
local function PlanNumber(id)
    return tonumber(string.match(tostring(id), "^plan:(%d+)$"))
end

-- Next free plan ID and its number (B-004). Numbers only grow within the
-- store: a deleted plan's number is never handed out again, so a new plan
-- can never look like the plan it replaced. nameFor(n) (optional) gives the
-- default name for n; numbers whose default name is already used by a saved
-- plan (for example after a rename) are skipped as well. The high-water mark
-- lastPlanNumber is an optional schema-1 field; a missing or malformed value
-- falls back to the highest saved number.
function Data.NewPlanID(store, nameFor)
    local n = tonumber(store.lastPlanNumber) or 0
    local names = {}
    for id, entry in pairs(store.plans) do
        n = math.max(n, PlanNumber(id) or 0)
        if type(entry.name) == "string" then names[entry.name] = true end
    end
    repeat
        n = n + 1
    until not store.plans["plan:" .. n] and not (nameFor and names[nameFor(n)])
    store.lastPlanNumber = n
    return "plan:" .. n, n
end

-- Saved plans sorted by most recent update.
function Data.ListPlans(store)
    local list = {}
    for id, entry in pairs(store.plans) do list[#list + 1] = { id = id, entry = entry } end
    table.sort(list, function(a, b)
        local ta, tb = tonumber(a.entry.updatedAt) or 0, tonumber(b.entry.updatedAt) or 0
        if ta ~= tb then return ta > tb end
        return a.id < b.id
    end)
    return list
end

-- Target value of a plan cell, in the page's display precedence: the shown
-- result row, else the cell value, else the character's current value. The
-- page (Session.DisplayValue) and the entry hover both read through this.
function Data.TargetValue(plan, viewPlan, key, field)
    local row = viewPlan and viewPlan.characters and viewPlan.characters[key]
    if row then return row[field] end
    local char = plan and Model.GetCharacter(plan, key)
    if not char then return nil end
    if char.missing then return char.current and char.current[field] end
    local value = char.fields and char.fields[field]
    if value == nil and char.current then value = char.current[field] end
    return value
end

function Data.References(store, characterID)
    for _, entry in pairs(store.plans) do
        for _, char in ipairs(type(entry.plan.characters) == "table" and entry.plan.characters or {}) do
            if char.key == characterID then return true end
        end
    end
    return store.settings.currentBuilds[characterID] ~= nil or store.settings.currentBranches[characterID] ~= nil
end

-- Character deletion: saved rows are marked, never dropped.
function Data.MarkMissing(plan, character)
    local changed = false
    for _, char in ipairs(type(plan) == "table" and type(plan.characters) == "table" and plan.characters or {}) do
        if char.key == character.id and char.existing then
            char.missing = true
            char.missingName = char.missingName or character.name
            changed = true
        end
    end
    return changed
end

function Data.MarkDeleted(store, character)
    for _, entry in pairs(store.plans) do Data.MarkMissing(entry.plan, character) end
    store.settings.currentBuilds[character.id] = nil
    store.settings.currentBranches[character.id] = nil
end

-------------------------------------------------------------------------------
-- Roster
-------------------------------------------------------------------------------

function Data.RaceID(raceFile, faction)
    if type(raceFile) ~= "string" then return nil end
    local id = Data.RACE_FILES[raceFile]
    if not id and raceFile == "Skyborne" then id = Data.SKYBORNE_BY_FACTION[faction] end
    return id and Index().races[id] and id or nil
end

local function DomainData(characterID, domainID)
    local domain = Addon.core.DataDomains:Get(characterID, domainID)
    return domain and type(domain.data) == "table" and domain.data or nil, domain and domain.state
end

-- Reads one Core character into a roster entry:
-- { id, class, race, faction, build, profs = {node...}, profKnown, eligible, character }
-- Missing or never-scanned data stays unknown; it is never read as "none".
function Data.ReadCharacter(character)
    local index, settings = Index(), Addon.db.settings
    local info = { id = character.id, class = character.class, faction = character.faction, character = character, profs = {} }
    local identity = DomainData(character.id, "identity")
    if identity then
        info.faction = info.faction or identity.faction
        info.race = Data.RaceID(identity.raceFile, info.faction)
    end
    if not index.classes[info.class or ""] then info.class = nil end
    local profile = DomainData(character.id, "professions")
    if profile and type(profile.primaryProfessions) == "table" then
        info.profKnown = true
        local branches = settings.currentBranches[character.id] or {}
        for slot = 1, Addon.professionSlots do
            local row = profile.primaryProfessions[slot]
            local root = type(row) == "table" and Data.SKILL_LINES[row.id]
            if row ~= nil and not root then info.profKnown = false end
            if root then
                local branch = branches[root]
                info.profs[#info.profs + 1] = (branch and Model.IsUnder(index, branch, root)) and branch or root
            end
        end
    end
    local build = settings.currentBuilds[character.id]
    local buildInfo = build and index.builds[build]
    if buildInfo and buildInfo.class == info.class then info.build = build end
    info.eligible = info.class ~= nil and info.race ~= nil and index.factions[info.faction or ""] == true
    return info
end

function Data.DefaultFaction(roster)
    local counts, best = {}, nil
    local current = Addon.core.Characters.GetCurrentID and Addon.core.Characters:GetCurrentID()
    for _, info in ipairs(roster) do
        if info.eligible then
            counts[info.faction] = (counts[info.faction] or 0) + (info.id == current and 0.5 or 1)
            if not best or counts[info.faction] > counts[best] then best = info.faction end
        end
    end
    return best or Catalog().factions[1]
end

function Data.AddExisting(plan, info)
    local fields = { key = info.id, race = info.race, class = info.class, build = info.build }
    for slot = 1, Addon.professionSlots do fields["prof" .. slot] = info.profs[slot] end
    local char = Model.AddExisting(plan, fields)
    char.profUnknown = not info.profKnown or nil
    return char
end

-- Existing characters first in roster order, then new ones by number.
function Data.SortCharacters(plan, rosterByID)
    local function Rank(char)
        if char.existing then
            local info = rosterByID and rosterByID[char.key]
            return 0, info and info.order or math.huge, char.key
        end
        return 1, tonumber(string.match(char.key, "^new:(%d+)$")) or 0, char.key
    end
    table.sort(plan.characters, function(a, b)
        local ga, oa, ka = Rank(a)
        local gb, ob, kb = Rank(b)
        if ga ~= gb then return ga < gb end
        if oa ~= ob then return oa < ob end
        return ka < kb
    end)
end

function Data.NewPlan(roster, faction)
    local plan = Model.NewPlan(Catalog().target, faction, { keepExisting = false })
    for _, info in ipairs(roster) do
        if info.eligible and info.faction == faction then Data.AddExisting(plan, info) end
    end
    plan.preferences = { "fewerChanges", "coverage" }
    return plan
end

local function SameSet(a, b, fields)
    local left, right = {}, {}
    for _, field in ipairs(fields) do
        if a[field] then left[#left + 1] = a[field] end
        if b[field] then right[#right + 1] = b[field] end
    end
    table.sort(left); table.sort(right)
    return table.concat(left, "+") == table.concat(right, "+")
end

-- Refreshes the "current" snapshot of existing characters from Core. Cells
-- the player locked or marked keep their values. Returns true on a change.
function Data.SyncPlan(plan, rosterByID)
    local changed = false
    local fields = Model.ProfFields(Addon.professionSlots)
    for _, char in ipairs(plan.characters) do
        local info = char.existing and rosterByID[char.key]
        if info then
            if char.missing then char.missing, char.missingName, changed = nil, nil, true end
            char.current = char.current or {}
            if info.race and char.current.race ~= info.race then char.current.race, changed = info.race, true end
            if info.class and char.current.class ~= info.class then char.current.class, changed = info.class, true end
            if info.build and char.current.build ~= info.build then
                char.current.build, changed = info.build, true
                local state = plan.state[char.key] and plan.state[char.key].build
                if state ~= "must" then char.fields.build = info.build end
            end
            if info.profKnown then
                local fresh = {}
                for slot, field in ipairs(fields) do fresh[field] = info.profs[slot] end
                if char.profUnknown or not SameSet(char.current, fresh, fields) then
                    for _, field in ipairs(fields) do
                        char.current[field] = fresh[field]
                        local state = plan.state[char.key] and plan.state[char.key][field]
                        if state == nil then char.fields[field] = fresh[field] end
                    end
                    char.profUnknown, changed = nil, true
                end
            end
        elseif char.existing and not char.missing and not Addon.core.Characters:Get(char.key, { identityOnly = true }) then
            char.missing, changed = true, true
        end
    end
    return changed
end
