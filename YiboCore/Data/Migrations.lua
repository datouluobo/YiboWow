local Core = _G.YiboCore

local Migrations = {}
Core.Migrations = Migrations

Migrations.CURRENT_SCHEMA = 13
Migrations._steps = Migrations._steps or {}

function Migrations:Register(version, callback)
    version = tonumber(version)
    if not version or version < 1 or type(callback) ~= "function" then
        error("YiboCore.Migrations:Register requires a positive version and callback.")
    end
    self._steps[version] = callback
end

function Migrations:Run(db)
    local current = tonumber(db.schemaVersion) or 0
    if current > self.CURRENT_SCHEMA then
        return false, Core:Text("CORE.YIBOCORE_DATA_IS_NEWER_THAN_THIS_ADDON")
    end

    for version = current + 1, self.CURRENT_SCHEMA do
        local step = self._steps[version]
        if not step then
            return false, Core:Text("CORE.MISSING_DATABASE_MIGRATION_STEP_V") .. version .. Core:Text("FORMAT.PERIOD")
        end
        step(db)
        db.schemaVersion = version
        db.migrationHistory = db.migrationHistory or {}
        db.migrationHistory[version] = (GetServerTime and GetServerTime()) or time()
    end
    return true
end

Migrations:Register(1, function(db)
    db.characters = db.characters or {}
    db.characters.byID = db.characters.byID or {}
    db.characters.aliases = db.characters.aliases or {}
    db.characters.seenOrder = db.characters.seenOrder or {}
    db.settings = db.settings or {}
end)

Migrations:Register(2, function(db)
    db.settings = db.settings or {}
    db.settings.accountView = db.settings.accountView or {}
    db.settings.accountView.pages = db.settings.accountView.pages or {}
    db.settings.accountView.fields = db.settings.accountView.fields or {}
    db.settings.accountView.hiddenCharacters = db.settings.accountView.hiddenCharacters or {}
end)

Migrations:Register(3, function(db)
    db.settings = db.settings or {}
    db.settings.accountView = db.settings.accountView or {}
    local view = db.settings.accountView
    view.width = tonumber(view.width) or 1120
    view.height = tonumber(view.height) or 650
    view.entry = view.entry or {}
    view.entry.minimap = view.entry.minimap or { show = true, angle = 225 }
    view.entry.broker = view.entry.broker or { show = true }
    view.entry.pageModes = view.entry.pageModes or {}
    view.characterSort = view.characterSort or "seen"
end)

Migrations:Register(4, function(db)
    db.settings = db.settings or {}
    db.settings.accountView = db.settings.accountView or {}
    local entry = db.settings.accountView.entry or {}
    db.settings.accountView.entry = entry
    entry.pageModes = entry.pageModes or {}
    entry.pagePositions = entry.pagePositions or {}
end)

Migrations:Register(5, function(db)
    db.settings = db.settings or {}
    db.settings.accountView = db.settings.accountView or {}
    local view = db.settings.accountView
    local previous = view.characterSort

    view.pageCharacterSorts = type(view.pageCharacterSorts) == "table" and view.pageCharacterSorts or {}
    view.customCharacterOrder = type(view.customCharacterOrder) == "table" and view.customCharacterOrder or {}

    if type(previous) == "string" then
        if previous == "seen" then
            local characters = {}
            for _, character in pairs(db.characters and db.characters.byID or {}) do
                characters[#characters + 1] = character
            end
            table.sort(characters, function(left, right)
                local leftOrder, rightOrder = tonumber(left.seenOrder), tonumber(right.seenOrder)
                if leftOrder ~= rightOrder then
                    if leftOrder == nil then return false end
                    if rightOrder == nil then return true end
                    return leftOrder < rightOrder
                end
                return tostring(left.id or "") < tostring(right.id or "")
            end)
            local seen = {}
            for _, character in ipairs(characters) do
                if type(character.id) == "string" and character.id ~= "" and not seen[character.id] then
                    seen[character.id] = true
                    view.customCharacterOrder[#view.customCharacterOrder + 1] = character.id
                end
            end
            view.characterSort = { mode = "custom", direction = "desc", pinCurrent = false }
        elseif previous == "name" then
            view.characterSort = { mode = "name", direction = "asc", pinCurrent = false }
        elseif previous == "level" then
            view.characterSort = { mode = "level", direction = "desc", pinCurrent = false }
        else
            view.characterSort = { mode = "recent", direction = "desc", pinCurrent = false }
        end
    elseif type(previous) ~= "table" then
        view.characterSort = { mode = "recent", direction = "desc", pinCurrent = false }
    end
end)

Migrations:Register(6, function(db)
    db.characterDeletionHistory = type(db.characterDeletionHistory) == "table" and db.characterDeletionHistory or {}
end)

Migrations:Register(7, function(db)
    db.characters = db.characters or {}
    db.characters.byID = db.characters.byID or {}
    for _, character in pairs(db.characters.byID) do
        character.domains = type(character.domains) == "table" and character.domains or {}
    end
end)

Migrations:Register(8, function(db)
    -- Display preferences are deliberately separate from identity records:
    -- a player nickname must never become a cache key or an imported fact.
    db.characterDisplay = type(db.characterDisplay) == "table" and db.characterDisplay or {}
end)

Migrations:Register(9, function(db)
    db.settings = db.settings or {}
    db.settings.accountView = db.settings.accountView or {}
    local view = db.settings.accountView
    view.entry = type(view.entry) == "table" and view.entry or {}
    local entry = view.entry
    entry.minimap = type(entry.minimap) == "table" and entry.minimap or { show = true, angle = 225 }
    entry.broker = type(entry.broker) == "table" and entry.broker or { show = true }

    local validModes = { none = true, broker = true, minimap = true, both = true }
    if not validModes[entry.coreMode] then
        local hasBroker = entry.broker.show ~= false
        local hasMinimap = entry.minimap.show ~= false
        if hasBroker and hasMinimap then
            entry.coreMode = "both"
        elseif hasBroker then
            entry.coreMode = "broker"
        elseif hasMinimap then
            entry.coreMode = "minimap"
        else
            entry.coreMode = "none"
        end
    end
end)

Migrations:Register(10, function(db)
    db.settings = db.settings or {}
    db.settings.accountView = db.settings.accountView or {}
    local view = db.settings.accountView
    view.entry = type(view.entry) == "table" and view.entry or {}
    if view.entry.showPreviewWhileMainWindowOpen == nil then
        -- Preserve the pre-v10 behavior for existing installations.
        view.entry.showPreviewWhileMainWindowOpen = false
    else
        view.entry.showPreviewWhileMainWindowOpen = view.entry.showPreviewWhileMainWindowOpen == true
    end
end)

Core.Capabilities:Register("migrations", 1)

Migrations:Register(11, function(db)
    local view = db.settings.accountView
    view.entry = Core.EntryConfig:Normalize(view.entry)
end)

-- Schema 12: unified character order (character-order:1).
-- pageCharacterSorts[pageID] is nil (follow system) or { mode, direction }
-- ({ mode = "custom" } without direction).  Pages never own pinCurrent.
-- Overrides equal to the current system mode+direction become "follow" so
-- they track later system changes.  Values are never copied from the system.
-- Pure table work and idempotent: running it again changes nothing.
local ORDER_MODES = { recent = true, name = true, level = true, custom = true }
local CORE_PAGES = { overview = true, characters = true, settings = true, about = true, help = true }
local function OrderDirection(mode, direction)
    if direction == "asc" or direction == "desc" then return direction end
    return mode == "name" and "asc" or "desc"
end

function Migrations.CleanPageCharacterSorts(view)
    if type(view) ~= "table" then return 0 end
    if type(view.pageCharacterSorts) ~= "table" then
        local changed = view.pageCharacterSorts ~= nil and 1 or 0
        view.pageCharacterSorts = {}
        return changed
    end
    local system = type(view.characterSort) == "table" and view.characterSort
        or { mode = type(view.characterSort) == "string" and view.characterSort or nil }
    local systemMode = system.mode == "seen" and "custom" or system.mode
    if not ORDER_MODES[systemMode] then systemMode = "recent" end
    local systemDirection = OrderDirection(systemMode, system.direction)
    local records, keys, changed = view.pageCharacterSorts, {}, 0
    for key in pairs(records) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do
        local stored, cleaned = records[key], nil
        local mode = type(stored) == "table" and (stored.mode == "seen" and "custom" or stored.mode) or nil
        if type(key) == "string" and key ~= "" and key ~= "*" and not CORE_PAGES[key] and ORDER_MODES[mode] then
            cleaned = mode == "custom" and { mode = "custom" } or { mode = mode, direction = OrderDirection(mode, stored.direction) }
            if cleaned.mode == systemMode and (mode == "custom" or cleaned.direction == systemDirection) then cleaned = nil end
        end
        local same = type(stored) == "table" and cleaned ~= nil
        if same then
            for field, value in pairs(stored) do if cleaned[field] ~= value then same = false end end
            for field, value in pairs(cleaned) do if stored[field] ~= value then same = false end end
        end
        if not same and not (stored == nil and cleaned == nil) then
            records[key] = cleaned
            changed = changed + 1
        end
    end
    return changed
end

Migrations:Register(12, function(db)
    db.settings = type(db.settings) == "table" and db.settings or {}
    db.settings.accountView = type(db.settings.accountView) == "table" and db.settings.accountView or {}
    Migrations.CleanPageCharacterSorts(db.settings.accountView)
end)

-- Schema 13: floating display settings and the account-level NPC location
-- cache (npc-locations:1).  Normalizers only do type sanity: malformed
-- entries are dropped, valid ones kept.  Frame contents are validated by the
-- floating display runtime.  Both run on every load and are idempotent.
local function Positive(value) return type(value) == "number" and value > 0 and value % 1 == 0 and value < math.huge end
local function Ratio(value) return type(value) == "number" and value == value and value >= 0 and value <= 1 end
Migrations.NPC_LOCATION_MAX_POINTS = 5

function Migrations.NormalizeFloatingDisplay(settings)
    if type(settings) ~= "table" then return nil end
    local display = type(settings.floatingDisplay) == "table" and settings.floatingDisplay or {}
    settings.floatingDisplay = display
    if not Positive(display.version) then display.version = 1 end
    if type(display.enabled) ~= "boolean" then display.enabled = true end
    display.frames = type(display.frames) == "table" and display.frames or {}
    display.defaults = type(display.defaults) == "table" and display.defaults or {}
    local keys = {}
    for id in pairs(display.frames) do keys[#keys + 1] = id end
    for _, id in ipairs(keys) do
        if type(id) ~= "string" or id == "" or type(display.frames[id]) ~= "table" then display.frames[id] = nil end
    end
    local order, seen = {}, {}
    for _, id in ipairs(type(display.frameOrder) == "table" and display.frameOrder or {}) do
        if type(id) == "string" and display.frames[id] and not seen[id] then seen[id] = true; order[#order + 1] = id end
    end
    display.frameOrder = order
    return display
end

function Migrations.NormalizeNPCLocations(db)
    if type(db) ~= "table" then return nil end
    local store = type(db.npcLocations) == "table" and db.npcLocations or {}
    db.npcLocations = store
    if not Positive(store.version) then store.version = 1 end
    local byNPC = type(store.byNPC) == "table" and store.byNPC or {}
    store.byNPC = byNPC
    local keys = {}
    for npcID in pairs(byNPC) do keys[#keys + 1] = npcID end
    for _, npcID in ipairs(keys) do
        local entry, points = byNPC[npcID], {}
        if Positive(npcID) and type(entry) == "table" and type(entry.points) == "table" then
            for _, point in ipairs(entry.points) do
                if type(point) == "table" and Positive(point.uiMapID) and Ratio(point.x) and Ratio(point.y) then
                    if type(point.observedAt) ~= "number" then point.observedAt = 0 end
                    if point.kind ~= nil and type(point.kind) ~= "string" then point.kind = nil end
                    points[#points + 1] = point
                end
            end
        end
        if #points == 0 then
            byNPC[npcID] = nil
        else
            table.sort(points, function(left, right) return left.observedAt > right.observedAt end)
            for index = #points, Migrations.NPC_LOCATION_MAX_POINTS + 1, -1 do points[index] = nil end
            entry.points = points
            if entry.name ~= nil and type(entry.name) ~= "string" then entry.name = nil end
            if entry.kind ~= nil and type(entry.kind) ~= "string" then entry.kind = nil end
        end
    end
    return store
end

Migrations:Register(13, function(db)
    db.settings = type(db.settings) == "table" and db.settings or {}
    Migrations.NormalizeFloatingDisplay(db.settings)
    Migrations.NormalizeNPCLocations(db)
end)
