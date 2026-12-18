-- `task.boss-targets` v1 (Mists only). YiboAltoBoss (Mists/PlannedTargets.lua)
-- still resolves this service to show which bosses a character plans to
-- farm. In 1.0 boss targets are ordinary needs whose source is
-- YiboAltoBoss:targets with targetType "boss" (redo plan §4.4); this file
-- only projects those needs into the v1 Query shape. Editing happens
-- through action.demands (the unified item menu) and the needs store.
local Addon = _G.YiboTaskHub
local Targets = { PROVIDER = "YiboAltoBoss:targets" }
Addon.BossTargets = Targets

local function Core() return Addon.Core end
local function Copy(value) return Core().Defaults:Copy(value) end

local function IDs(request)
    local ids = type(request) == "table" and type(request.scope) == "table" and request.scope.characterIDs
    if type(ids) ~= "table" then return nil end
    local count = 0
    for key, id in pairs(ids) do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 or type(id) ~= "string" or id == "" then return nil end
        count = count + 1
    end
    if count ~= #ids then return nil end
    local result, seen = {}, {}
    for _, id in ipairs(ids) do if not seen[id] then result[#result + 1], seen[id] = id, true end end
    return result
end

-- Builds { [characterID] = { target, ... } } from boss needs (cached per needs revision).
function Targets:View()
    local revision = Addon.db.needs.revision
    if self.view and self.viewRevision == revision then return self.view end
    local view = {}
    for _, need in ipairs(Addon.Needs:List({ providerID = self.PROVIDER })) do
        local intent = need.intent
        if intent.targetType == "boss" and intent.scope.mode == "character" and type(intent.conditions) == "table"
            and need.state ~= "completed" then
            local target = Copy(intent.conditions)
            target.id, target.active = need.id, need.state == "active"
            target.title = type(target.title) == "string" and target.title or need.title
            target.catalogID = target.catalogID or (type(intent.objectID) == "string" and intent.objectID or nil)
            target.encounterIDs = type(target.encounterIDs) == "table" and target.encounterIDs or {}
            if type(target.catalogID) == "string" then
                local characterID = intent.scope.characterID
                view[characterID] = view[characterID] or {}
                table.insert(view[characterID], target)
            end
        end
    end
    self.view, self.viewRevision = view, revision
    return view
end

function Targets:Query(request)
    local ids = IDs(request)
    if not ids then return nil, "invalid-request" end
    local view = self:View()
    local result = { targets = {}, characterIDs = ids, sourceEpoch = Addon.db.sourceEpoch, revision = Addon.db.needs.revision,
        autoDisplay = Addon.db.settings.bossTargetsAutoDisplay ~= false }
    for _, id in ipairs(ids) do result.targets[id] = Copy(view[id] or {}) end
    return result
end

function Targets:NeedsChanged(providerID)
    if providerID and providerID ~= self.PROVIDER then return end
    self.view = nil
    if self.ref then
        Core().Contracts:NotifyChanged(Addon.NAME, self.ref, { sourceEpoch = Addon.db.sourceEpoch, revision = Addon.db.needs.revision })
    end
end

function Targets:Initialize()
    if self.ref then return true end
    self.definition = self.definition or { kind = "service", name = "task.boss-targets", providerID = Addon.NAME .. ":boss-targets",
        version = { major = 1, minor = 0 }, methods = { Query = function(request) return Targets:Query(request) end } }
    local err
    self.ref, err = Core().Contracts:Register(Addon.NAME, self.definition)
    return self.ref ~= nil, err
end

function Targets:Shutdown()
    if self.ref then Core().Contracts:Unregister(Addon.NAME, self.ref); self.ref = nil end
    self.view = nil
end
