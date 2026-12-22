local Core = _G.YiboCore
if Core.NPCLocations then return end

-- `npc-locations:1` / service `npc.locations` v1: where an NPC stands, as a
-- business-neutral account fact. Core records the player's map position when
-- an NPC interaction window opens (self-collected), and accepts static data
-- groups per uiMapID that load on first use. Self-collected points take
-- priority. Consumers read copies only; nothing here knows business addons.
local NPCLocations = { _static = {}, _loaded = {}, _pending = {}, _revision = 0 }
Core.NPCLocations = NPCLocations

NPCLocations.MAX_POINTS = 5
NPCLocations.MERGE_DISTANCE = 0.02
NPCLocations.SERVICE = "npc.locations"
NPCLocations.PROVIDER_ID = "YiboCore:npc-locations"
NPCLocations.EVENTS = { MERCHANT_SHOW = "vendor", TRAINER_SHOW = "trainer", BANKFRAME_OPENED = "banker",
    TAXIMAP_OPENED = "taxi", GOSSIP_SHOW = "gossip" }
-- A gossip window usually precedes the specific one for the same NPC; never
-- let it replace a more specific kind.
local GENERIC_KIND = "gossip"

local function Integer(value)
    value = tonumber(value)
    if value and value > 0 and value % 1 == 0 and value < 2147483648 then return value end
end
local function Round(value) return math.floor(value * 10000 + 0.5) / 10000 end
local function Copy(value) return Core.Defaults:Copy(value) end
local function Now() return (GetServerTime and GetServerTime()) or time() end

-- Creature-0-<server>-<instance>-<zone>-<npcID>-<spawn>; players, pets,
-- vehicles and game objects are not NPC locations.
function NPCLocations.ParseNPCID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, npcID = guid:match("^(%a+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)%-")
    if kind ~= "Creature" then return nil end
    return Integer(npcID)
end

local function Store()
    local db = Core.Database and Core.Database:GetDB()
    if type(db) ~= "table" then return nil end
    if type(db.npcLocations) ~= "table" or type(db.npcLocations.byNPC) ~= "table" then
        Core.Migrations.NormalizeNPCLocations(db)
    end
    return db.npcLocations
end

local function Specific(previous, kind)
    if kind == GENERIC_KIND and type(previous) == "string" and previous ~= GENERIC_KIND then return previous end
    return kind
end

-- Same map and within MERGE_DISTANCE: the newest observation replaces the
-- nearest stored point; otherwise it is appended and the oldest beyond
-- MAX_POINTS is dropped.
local function Merge(byNPC, observation)
    local entry = byNPC[observation.npcID]
    if type(entry) ~= "table" then
        entry = { points = {} }
        byNPC[observation.npcID] = entry
    end
    entry.points = type(entry.points) == "table" and entry.points or {}
    if observation.name then entry.name = observation.name end
    entry.kind = Specific(entry.kind, observation.kind)
    local nearest, nearestDistance
    for _, point in ipairs(entry.points) do
        if point.uiMapID == observation.uiMapID then
            local dx, dy = point.x - observation.x, point.y - observation.y
            local distance = math.sqrt(dx * dx + dy * dy)
            if distance <= NPCLocations.MERGE_DISTANCE and (not nearestDistance or distance < nearestDistance) then
                nearest, nearestDistance = point, distance
            end
        end
    end
    if nearest then
        nearest.x, nearest.y, nearest.observedAt = observation.x, observation.y, observation.observedAt
        nearest.kind = Specific(nearest.kind, observation.kind)
    else
        table.insert(entry.points, { uiMapID = observation.uiMapID, x = observation.x, y = observation.y,
            observedAt = observation.observedAt, kind = observation.kind })
    end
    table.sort(entry.points, function(left, right) return (left.observedAt or 0) > (right.observedAt or 0) end)
    for index = #entry.points, NPCLocations.MAX_POINTS + 1, -1 do entry.points[index] = nil end
end

local function Notify(npcIDs, uiMapIDs)
    NPCLocations._revision = NPCLocations._revision + 1
    local ref = NPCLocations._registrationRef
    if ref then
        Core.Contracts:NotifyChanged(Core.NAME, ref, { npcIDs = npcIDs, uiMapIDs = uiMapIDs, revision = NPCLocations._revision })
    end
end

local function SortedKeys(set)
    local list = {}
    for key in pairs(set) do list[#list + 1] = key end
    table.sort(list)
    return list
end

function NPCLocations:Flush()
    local pending = self._pending
    self._pending, self._scheduled = {}, nil
    local store = Store()
    if not store or #pending == 0 then return false end
    local npcIDs, uiMapIDs = {}, {}
    for _, observation in ipairs(pending) do
        Merge(store.byNPC, observation)
        npcIDs[observation.npcID], uiMapIDs[observation.uiMapID] = true, true
    end
    Notify(SortedKeys(npcIDs), SortedKeys(uiMapIDs))
    return true
end

-- Writes are coalesced to the next frame: several interaction events in one
-- frame (gossip, then merchant) commit once with one change notification.
function NPCLocations:Observe(kind)
    if not Core:IsInitialized() or type(kind) ~= "string" then return false end
    local row = Core.Client:ReadInteractionNPC()
    local npcID = row and self.ParseNPCID(row.guid)
    if not npcID then return false end
    self._pending[#self._pending + 1] = { npcID = npcID, name = row.name, kind = kind, uiMapID = row.uiMapID,
        x = Round(row.x), y = Round(row.y), observedAt = row.observedAt or Now() }
    if not self._scheduled then
        self._scheduled = true
        if C_Timer and C_Timer.After then C_Timer.After(0, function() NPCLocations:Flush() end) else self:Flush() end
    end
    return true
end

function NPCLocations:Clear()
    self._pending, self._scheduled = {}, nil
    local store = Store()
    if not store then return false end
    local npcIDs, uiMapIDs = {}, {}
    for npcID, entry in pairs(store.byNPC) do
        npcIDs[npcID] = true
        for _, point in ipairs(type(entry) == "table" and type(entry.points) == "table" and entry.points or {}) do
            uiMapIDs[point.uiMapID] = true
        end
    end
    store.byNPC = {}
    if next(npcIDs) then Notify(SortedKeys(npcIDs), SortedKeys(uiMapIDs)) end
    return true
end

function NPCLocations:CountSelfCollected()
    local store, count = Store(), 0
    for _ in pairs(store and store.byNPC or {}) do count = count + 1 end
    return count
end

---------------------------------------------------------------------------
-- Static data: loader() returns { [npcID] = { kind?, points = { {x=,y=} | {x,y} } } }
-- for one uiMapID. Loaded on first query of that map; P0 ships no groups.
---------------------------------------------------------------------------
function NPCLocations:RegisterStaticGroup(uiMapID, loader)
    uiMapID = Integer(uiMapID)
    if not uiMapID or type(loader) ~= "function" then return nil, "invalid-static-group" end
    if self._static[uiMapID] and self._static[uiMapID] ~= loader then return nil, "static-group-conflict" end
    self._static[uiMapID] = loader
    return true
end

local function LoadStatic(uiMapID)
    local loaded = NPCLocations._loaded[uiMapID]
    if loaded then return loaded end
    local loader = NPCLocations._static[uiMapID]
    if not loader then return nil end
    loaded = {}
    NPCLocations._loaded[uiMapID] = loaded
    local ok, data = pcall(loader)
    if not ok or type(data) ~= "table" then return loaded end
    for rawID, entry in pairs(data) do
        local npcID = Integer(rawID)
        if npcID and type(entry) == "table" and type(entry.points) == "table" then
            local points = {}
            for _, point in ipairs(entry.points) do
                local x = type(point) == "table" and tonumber(point.x or point[1])
                local y = type(point) == "table" and tonumber(point.y or point[2])
                if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                    points[#points + 1] = { uiMapID = uiMapID, x = Round(x), y = Round(y), source = "static",
                        kind = type(entry.kind) == "string" and entry.kind or nil }
                end
            end
            if #points > 0 then loaded[npcID] = { kind = type(entry.kind) == "string" and entry.kind or nil, points = points } end
        end
    end
    return loaded
end

local function Near(point, list)
    for _, other in ipairs(list) do
        if other.uiMapID == point.uiMapID then
            local dx, dy = other.x - point.x, other.y - point.y
            if dx * dx + dy * dy <= NPCLocations.MERGE_DISTANCE * NPCLocations.MERGE_DISTANCE then return true end
        end
    end
end

-- Self-collected points first; static points close to one of them are dropped.
local function Describe(npcID, onMap)
    local store = Store()
    local own = store and store.byNPC[npcID]
    local result, points = { points = {} }, {}
    if type(own) == "table" then
        result.name, result.kind = own.name, own.kind
        for _, point in ipairs(own.points or {}) do
            if not onMap or point.uiMapID == onMap then
                points[#points + 1] = { uiMapID = point.uiMapID, x = point.x, y = point.y, source = "self",
                    observedAt = point.observedAt, kind = point.kind or own.kind }
            end
        end
    end
    local maps = {}
    if onMap then maps[1] = onMap else
        for uiMapID in pairs(NPCLocations._loaded) do maps[#maps + 1] = uiMapID end
        table.sort(maps)
    end
    local own = {}
    for index = 1, #points do own[index] = points[index] end
    for _, uiMapID in ipairs(maps) do
        local group = LoadStatic(uiMapID)
        local entry = group and group[npcID]
        if entry then
            result.kind = result.kind or entry.kind
            for _, point in ipairs(entry.points) do
                if not Near(point, own) then points[#points + 1] = Copy(point) end
            end
        end
    end
    if #points == 0 then return nil end
    result.points = points
    return result
end

local function IDList(values)
    local list, seen = {}, {}
    if type(values) ~= "table" then return list end
    for _, value in ipairs(values) do
        local id = Integer(value)
        if id and not seen[id] then seen[id] = true; list[#list + 1] = id end
    end
    return list
end

-- Get({ npcIDs, uiMapIDs? }): uiMapIDs only asks for those static groups to load.
function NPCLocations:Get(request)
    request = type(request) == "table" and request or {}
    for _, uiMapID in ipairs(IDList(request.uiMapIDs)) do LoadStatic(uiMapID) end
    local result = {}
    for _, npcID in ipairs(IDList(request.npcIDs)) do result[npcID] = Describe(npcID) end
    return result
end

-- FindOnMap({ uiMapID, npcIDs?, kinds? }): sorted list of { npcID, name, kind, points }.
function NPCLocations:FindOnMap(request)
    request = type(request) == "table" and request or {}
    local uiMapID = Integer(request.uiMapID)
    if not uiMapID then return nil, "invalid-map" end
    local kinds
    if type(request.kinds) == "table" then
        kinds = {}
        for _, kind in ipairs(request.kinds) do if type(kind) == "string" then kinds[kind] = true end end
    end
    local candidates
    if type(request.npcIDs) == "table" then
        candidates = IDList(request.npcIDs)
    else
        local set, store = {}, Store()
        for npcID in pairs(store and store.byNPC or {}) do if Integer(npcID) then set[npcID] = true end end
        for npcID in pairs(LoadStatic(uiMapID) or {}) do set[npcID] = true end
        candidates = SortedKeys(set)
    end
    table.sort(candidates)
    local list = {}
    for _, npcID in ipairs(candidates) do
        local entry = Describe(npcID, uiMapID)
        if entry and kinds then
            local kept = {}
            for _, point in ipairs(entry.points) do if kinds[point.kind or entry.kind] then kept[#kept + 1] = point end end
            entry.points = kept
        end
        if entry and #entry.points > 0 then
            list[#list + 1] = { npcID = npcID, name = entry.name, kind = entry.kind, points = entry.points }
        end
    end
    return list
end

function NPCLocations:GetRevision()
    return self._revision
end

---------------------------------------------------------------------------
-- Service registration (owner YiboCore is registered during Core:Initialize).
---------------------------------------------------------------------------
local METHODS = {
    Get = function(request) return NPCLocations:Get(request) end,
    FindOnMap = function(request) return NPCLocations:FindOnMap(request) end,
    GetRevision = function() return { revision = NPCLocations:GetRevision() } end,
}

function NPCLocations:RegisterService()
    local ref, code = Core.Contracts:Register(Core.NAME, { kind = "service", name = self.SERVICE,
        providerID = self.PROVIDER_ID, version = { major = 1, minor = 0 }, methods = METHODS })
    if ref then self._registrationRef = ref end
    return ref, code
end

local frame = CreateFrame("Frame")
NPCLocations._frame = frame
for event in pairs(NPCLocations.EVENTS) do pcall(frame.RegisterEvent, frame, event) end
frame:SetScript("OnEvent", function(_, event)
    local kind = NPCLocations.EVENTS[event]
    if kind then NPCLocations:Observe(kind) end
end)

Core.Events:Register("CORE_READY", NPCLocations, function(owner) owner:RegisterService() end)
if Core:IsInitialized() then NPCLocations:RegisterService() end

Core.Capabilities:Register("npc-locations", 1)
