local Addon = _G.YiboTaskHub
local Database = { SCHEMA = 1 }
Addon.Database = Database

-- Opens the target's own store (YiboTaskHubMistsDB / YiboTaskHubForeverDB).
-- The 0.x store YiboTaskHubDB is never listed, read or written (redo plan §9).
-- Only explicit player data persists: needs, notes, interest overrides, the
-- ignore/snooze layers and one-time notices. Opportunities stay in memory.
function Database:Initialize(savedVariable)
    Addon.db = nil
    if type(savedVariable) ~= "string" or savedVariable == "YiboTaskHubDB" then return nil, "invalid-store" end
    local db = _G[savedVariable]
    if type(db) ~= "table" then db = {}; _G[savedVariable] = db end
    local schema = tonumber(db.schemaVersion)
    if schema and schema > self.SCHEMA then return nil, Addon:T("DB.NEWER_SCHEMA") end
    local function Table(parent, key) if type(parent[key]) ~= "table" then parent[key] = {} end; return parent[key] end
    local function Store(key)
        local store = Table(db, key)
        Table(store, "byID")
        store.revision = tonumber(store.revision) or 0
        store.nextID = tonumber(store.nextID) or 0
        return store
    end
    Store("needs"); Store("notes")
    Table(db, "interests")
    local snooze = Table(db, "snooze")
    Table(snooze, "ignored"); Table(snooze, "snoozed"); Table(snooze, "zonesBlocked")
    Table(db, "resets")
    Table(db, "notices")
    local settings = Table(db, "settings")
    if type(settings.bossTargetsAutoDisplay) ~= "boolean" then settings.bossTargetsAutoDisplay = true end
    if Addon.Settings then Addon.Settings:ApplyDefaults(settings) end
    db.sourceEpoch = type(db.sourceEpoch) == "string" and db.sourceEpoch
        or ("taskhub:" .. tostring(Addon:Now()) .. ":" .. tostring(math.random(100000, 999999)))
    db.schemaVersion = self.SCHEMA
    Addon.db = db
    return db
end
