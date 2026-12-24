local _, Addon = ...

-- SavedVariables owner for the target declared in Target.lua. Native
-- collection state is never saved as authority; the store keeps only:
--   journal   derived acquisition history (SOURCE_ADDED), revocable. Only
--             the newest MAX_JOURNAL entries stay detailed; trimmed
--             permanent entries are rolled into journal.daily[dayStart] =
--             { n = new appearances, s = sources } (optional, at most
--             MAX_DAILY_DAYS days) and older days into journal.older =
--             { n, s } (optional). 0.1.4 saves may still carry the legacy
--             journal.trimmed counter; it is accepted and dropped on load.
--   usage     per-character usable counts from that character's own scan
--   indexMeta derived index signature (build + category list lengths)
--   ownedVisuals sorted list of visual IDs owned at the last index build
--             (optional, at most MAX_OWNED_VISUALS; lets the next session
--             notice appearances gained while the addon could not see them)
--   diag      optional, last MAX_DIAG collection chat lines with what the
--             native API reported for them (0.1.2 diagnostics)
--   settings  business settings: tooltip / sellHint / merchantBadge /
--             questSummary booleans (absent = on, Common/Settings.lua)
local Store = {}
Addon.Store = Store

Store.SCHEMA = 1
Store.MAX_JOURNAL = 2000
Store.MAX_DAILY_DAYS = 400
Store.MAX_OWNED_VISUALS = 100000
Store.MAX_DIAG = 30

-- Ordered upgrade steps: MIGRATIONS[n] upgrades schema n to n + 1 in place
-- and returns true. Empty while schema 1 is the only released shape.
Store.MIGRATIONS = {}

local MAX_STAMP = 9007199254740991

-- Saved data is plain Lua data; secret values never reach the store (the
-- adapter filters them), so validation is type-only.
local function Integer(value, minimum, maximum)
    return type(value) == "number" and value >= minimum and value <= maximum and value % 1 == 0
end
local function ID(value) return Integer(value, 1, 2147483647) end
local function Stamp(value) return Integer(value, 0, MAX_STAMP) end
local function OptionalID(value) return value == nil or ID(value) end
local function OptionalInteger(value) return value == nil or Integer(value, -MAX_STAMP, MAX_STAMP) end
local function OptionalString(value) return value == nil or type(value) == "string" end
local function OptionalBoolean(value) return value == nil or type(value) == "boolean" end
-- Rolled-up journal totals { n = new appearances, s = sources }, n <= s.
local function ValidBucket(bucket)
    if type(bucket) ~= "table" then return false end
    for key in pairs(bucket) do if key ~= "n" and key ~= "s" then return false end end
    return Integer(bucket.n, 0, MAX_STAMP) and Integer(bucket.s, 0, MAX_STAMP) and bucket.n <= bucket.s
end
Store.ValidBucket = ValidBucket
-- Journal entry write paths (optional `via`, absent before 0.1.2).
local VIA = { event = true, diff = true, login = true, chat = true }
Store.Integer, Store.ID, Store.Stamp = Integer, ID, Stamp

function Store:NewDB()
    return {
        schema = self.SCHEMA,
        clientScope = { target = Addon.Target.id, projectID = Addon.Target:GetProjectID() },
        settings = {},
        journal = { entries = {}, nextID = 1 },
        usage = {},
        indexMeta = {},
        ownedVisuals = {},
    }
end

function Store:ValidEntry(entry)
    return type(entry) == "table" and ID(entry.id) and ID(entry.sourceID) and OptionalID(entry.visualID)
        and OptionalID(entry.categoryID) and OptionalID(entry.itemID) and OptionalInteger(entry.sourceType)
        and OptionalInteger(entry.armorSubclass) and Stamp(entry.at) and OptionalString(entry.characterID)
        and (entry.newAppearance == nil or type(entry.newAppearance) == "boolean")
        and (entry.temporary == nil or entry.temporary == true)
        and (entry.detected == nil or type(entry.detected) == "boolean")
        and (entry.via == nil or VIA[entry.via] == true)
end

-- Optional field (absent before 0.1.2): at most MAX_DIAG diagnostic records.
-- kind "unmatched" keeps a collection-like system line no rule
-- matched: text is the raw line cut to MAX_DIAG_TEXT characters with every
-- | escaped as || (so at most twice that long, never a lone |).
Store.MAX_DIAG_TEXT = 200
local DIAG_KINDS = { added = true, removed = true, unmatched = true }
local function DiagText(value)
    return value == nil or (type(value) == "string" and #value <= 2 * Store.MAX_DIAG_TEXT
        and not string.gsub(value, "||", ""):find("|", 1, true))
end
local DIAG_FIELDS = {
    at = Stamp, itemID = OptionalID, sourceID = OptionalID, visualID = OptionalID, categoryID = OptionalID,
    kind = function(value) return DIAG_KINDS[value] == true end,
    result = function(value) return type(value) == "string" end,
    reason = OptionalString, via = OptionalString, pattern = OptionalString,
    before = OptionalString, after = OptionalString, text = DiagText,
    inIndex = OptionalBoolean, hasNow = OptionalBoolean, hasLater = OptionalBoolean, listed = OptionalBoolean,
}
function Store:ValidDiagRecord(record)
    if type(record) ~= "table" then return false end
    for key, value in pairs(record) do
        local check = DIAG_FIELDS[key]
        if not check or not check(value) then return false end
    end
    return Stamp(record.at) and DIAG_KINDS[record.kind] == true and type(record.result) == "string"
end

function Store:ValidDiag(list)
    if list == nil then return true end
    if type(list) ~= "table" then return false end
    local count = 0
    for _ in pairs(list) do count = count + 1 end
    if count ~= #list or count > self.MAX_DIAG then return false end
    for index = 1, count do
        if not self:ValidDiagRecord(list[index]) then return false end
    end
    return true
end

function Store:ValidJournal(journal)
    if type(journal) ~= "table" or type(journal.entries) ~= "table" or not ID(journal.nextID) then return false end
    if journal.baseline ~= nil then
        local b = journal.baseline
        if type(b) ~= "table" or not Stamp(b.at) or not Integer(b.appearances, 0, MAX_STAMP)
            or not OptionalString(b.build) or not OptionalID(b.nextID)
            or (b.unknown ~= nil and not Integer(b.unknown, 0, MAX_STAMP)) then return false end
    end
    -- Legacy (before the daily rollup): accepted, Journal:Compact drops it.
    if journal.trimmed ~= nil and not Integer(journal.trimmed, 0, MAX_STAMP) then return false end
    if journal.trimmedDated ~= nil and not Integer(journal.trimmedDated, 0, MAX_STAMP) then return false end
    if journal.older ~= nil and not ValidBucket(journal.older) then return false end
    if journal.daily ~= nil then
        if type(journal.daily) ~= "table" then return false end
        local days = 0
        for day, bucket in pairs(journal.daily) do
            days = days + 1
            if not Stamp(day) or not ValidBucket(bucket) or days > self.MAX_DAILY_DAYS then return false end
        end
    end
    local count = 0
    for index, entry in pairs(journal.entries) do
        count = count + 1
        if not Integer(index, 1, #journal.entries) or not self:ValidEntry(entry) or entry.id >= journal.nextID then
            return false
        end
    end
    return count == #journal.entries
end

function Store:ValidUsageRow(row)
    if type(row) ~= "table" or not Stamp(row.observedAt) or not Integer(row.usable, 0, MAX_STAMP)
        or not Integer(row.owned, 0, MAX_STAMP) or type(row.categories) ~= "table"
        or not OptionalString(row.class) or not OptionalInteger(row.level) or not OptionalString(row.build)
        or not OptionalBoolean(row.accountWide)
        or (row.partial ~= nil and row.partial ~= true) then
        return false
    end
    for categoryID, cell in pairs(row.categories) do
        if not ID(categoryID) or type(cell) ~= "table" or not Integer(cell.usable, 0, MAX_STAMP)
            or not Integer(cell.owned, 0, MAX_STAMP) or type(cell.unusable) ~= "table" then return false end
        for reason, count in pairs(cell.unusable) do
            if type(reason) ~= "string" or not Integer(count, 0, MAX_STAMP) then return false end
        end
    end
    return true
end

-- Optional field (absent in 0.1.0 saves): strictly ascending visual IDs, at
-- most MAX_OWNED_VISUALS.
function Store:ValidOwnedVisuals(list)
    if list == nil then return true end
    if type(list) ~= "table" then return false end
    local count, previous = 0, 0
    for _ in pairs(list) do count = count + 1 end
    if count ~= #list or count > self.MAX_OWNED_VISUALS then return false end
    for index = 1, #list do
        local id = list[index]
        if not ID(id) or id <= previous then return false end
        previous = id
    end
    return true
end

function Store:ValidIndexMeta(meta)
    if type(meta) ~= "table" then return false end
    if meta.build ~= nil and type(meta.build) ~= "string" then return false end
    if meta.builtAt ~= nil and not Stamp(meta.builtAt) then return false end
    if meta.signature ~= nil then
        if type(meta.signature) ~= "table" then return false end
        for categoryID, length in pairs(meta.signature) do
            if not ID(categoryID) or not Integer(length, 0, MAX_STAMP) then return false end
        end
    end
    return true
end

-- Validates a schema-current db. Returns true or false, reason.
function Store:Validate(db)
    if type(db) ~= "table" or db.schema ~= self.SCHEMA then return false, "schema" end
    local scope = db.clientScope
    if type(scope) ~= "table" or scope.target ~= Addon.Target.id or scope.projectID == nil
        or scope.projectID ~= Addon.Target:GetProjectID() then
        return false, "scope"
    end
    if type(db.settings) ~= "table" then return false, "settings" end
    if not self:ValidJournal(db.journal) then return false, "journal" end
    if type(db.usage) ~= "table" then return false, "usage" end
    for characterID, row in pairs(db.usage) do
        if type(characterID) ~= "string" or characterID == "" or not self:ValidUsageRow(row) then return false, "usage" end
    end
    if not self:ValidIndexMeta(db.indexMeta) then return false, "indexMeta" end
    if not self:ValidOwnedVisuals(db.ownedVisuals) then return false, "ownedVisuals" end
    if not self:ValidDiag(db.diag) then return false, "diag" end
    return true
end

-- Runs pending migrations in place on the table it is given (Initialize
-- passes a copy). Each step must succeed; otherwise returns false, reason.
function Store:Migrate(db)
    if not Integer(db.schema, 1, MAX_STAMP) then return false, "schema" end
    if db.schema > self.SCHEMA then return false, "newer" end
    while db.schema < self.SCHEMA do
        local step = self.MIGRATIONS[db.schema]
        if type(step) ~= "function" then return false, "no-migration" end
        local ok, result = pcall(step, db)
        if not ok or result ~= true then return false, "migration-failed" end
        db.schema = db.schema + 1
    end
    return true
end

-- Opens the target save. Any mismatch leaves the data untouched and returns
-- false, reason (Bootstrap then stops before writing). Migrations run on a
-- deep copy that replaces the save only after it validates.
function Store:Initialize()
    if self.db then return true end
    local db = _G[Addon.Target.savedVariable]
    if db == nil then
        db = self:NewDB()
    else
        if type(db) ~= "table" then return false, "shape" end
        if not Integer(db.schema, 1, MAX_STAMP) then return false, "schema" end
        if db.schema > self.SCHEMA then return false, "newer" end
        if db.schema < self.SCHEMA then
            local working = self:Copy(db)
            local ok, reason = self:Migrate(working)
            if not ok then return false, reason end
            db = working
        end
    end
    local valid, reason = self:Validate(db)
    if not valid then return false, reason end
    self.db = db
    _G[Addon.Target.savedVariable] = db
    return true
end

function Store:IsReady() return self.db ~= nil end
function Store:GetJournal() return self.db and self.db.journal end
function Store:GetUsage() return self.db and self.db.usage end
function Store:GetIndexMeta() return self.db and self.db.indexMeta end
-- Saved owned-visual list (internal table, do not mutate) or nil when no
-- session has saved one yet.
function Store:GetOwnedVisuals() return self.db and self.db.ownedVisuals end

-- ids: list of visual IDs (any order). Stored sorted and de-duplicated; past
-- MAX_OWNED_VISUALS only the lowest IDs are kept (the list must validate on
-- the next load). Callers skip the call when the set is unchanged
-- (Bootstrap:SaveOwnedSnapshot), so the saved table is replaced only then;
-- ownedVisualsRevision counts the rewrites.
Store.ownedVisualsRevision = 0
function Store:SetOwnedVisuals(ids)
    if not self.db or type(ids) ~= "table" then return false end
    local list = {}
    for _, id in ipairs(ids) do if ID(id) then list[#list + 1] = id end end
    table.sort(list)
    local compact = {}
    for index, id in ipairs(list) do
        if #compact >= self.MAX_OWNED_VISUALS then break end
        if index == 1 or id ~= list[index - 1] then compact[#compact + 1] = id end
    end
    self.db.ownedVisuals = compact
    self.ownedVisualsRevision = self.ownedVisualsRevision + 1
    return true
end

-- Appends a diagnostic record (keeps the last MAX_DIAG). Returns the stored
-- table so a delayed check can complete it, or nil when invalid.
function Store:AddDiag(record)
    if not self.db or not self:ValidDiagRecord(record) then return nil end
    local list = self.db.diag or {}
    list[#list + 1] = record
    while #list > self.MAX_DIAG do table.remove(list, 1) end
    self.db.diag = list
    return record
end

-- Copy of the newest diagnostic record (of kind, when given), or nil.
function Store:GetLastDiag(kind)
    local list = self.db and self.db.diag
    if not list then return nil end
    for index = #list, 1, -1 do
        local record = list[index]
        if not kind or (kind == "matched" and record.kind ~= "unmatched") or record.kind == kind then
            return self:Copy(record)
        end
    end
    return nil
end

function Store:SetIndexMeta(build, signature, stamp)
    if not self.db then return false end
    local copy = {}
    for categoryID, length in pairs(signature or {}) do
        if ID(categoryID) and Integer(length, 0, MAX_STAMP) then copy[categoryID] = length end
    end
    self.db.indexMeta = { build = type(build) == "string" and build or nil, signature = copy,
        builtAt = Stamp(stamp) and stamp or nil }
    return true
end

-- Deep copy for read APIs: consumers never receive internal tables.
function Store:Copy(value)
    if type(value) ~= "table" then return value end
    local core = Addon.Core
    if core and core.Defaults and core.Defaults.Copy then return core.Defaults:Copy(value) end
    local copy = {}
    for key, item in pairs(value) do copy[key] = self:Copy(item) end
    return copy
end
