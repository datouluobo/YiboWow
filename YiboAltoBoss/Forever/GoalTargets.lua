if not _G.YAB.CoreReady then return end
-- Forever action.targets provider "YiboAltoBoss:targets" (same providerID as
-- Mists; the two targets never load together). Forever data differs from
-- Mists: no native lockouts and no verified reset cycle, only observed
-- normal-dungeon runs (Forever/InstanceRuns.lua). The goal is therefore
-- "clear the whole dungeon once in a run that starts after the goal was
-- added", and only for dungeons whose full boss list is verified on this
-- client (YAB.ForeverVerifiedDungeons; currently the Stockade). Recurring
-- goals, specific bosses, other difficulties, unverified dungeons and custom
-- NPC marks are not offered. An unobserved run never counts as complete.
local YAB, Core = _G.YAB, _G.YiboCore
local Store = YAB.Store
local Targets = { PROVIDER = "YiboAltoBoss:targets", PREFIX = "forever-dungeon:" }
YAB.GoalTargets = Targets
local Text = YAB.Text
local function Now() return GetServerTime and GetServerTime() or time() end

local function MapID(catalogID)
    return type(catalogID) == "string" and tonumber(catalogID:match("^forever%-dungeon:(%d+)$")) or nil
end
local function Definition(mapID)
    local bosses = mapID and YAB.ForeverVerifiedDungeons and YAB.ForeverVerifiedDungeons[mapID]
    if not bosses then return nil end
    local key = mapID .. ":" .. YAB.ForeverNormalDifficulty
    local instance = Store.db.instances[key]
    local name = instance and instance.name or (YAB.ForeverDungeonCatalog[mapID] and Text("FOREVER.DUNGEON_" .. mapID)) or Text("FOREVER.DUNGEON_ID", mapID)
    return { id = Targets.PREFIX .. mapID, mapID = mapID, key = key, name = name, bosses = bosses,
        difficulties = { { id = YAB.ForeverNormalDifficulty, name = Text("UI.NORMAL") } } }
end
-- Column adapter for Common/LockoutsPage.lua (columns are { key = "map:1" }).
function Targets:ColumnDefinition(column)
    local mapID, difficulty = tostring(column.key or ""):match("^(%d+):(%d+)$")
    if tonumber(difficulty) ~= YAB.ForeverNormalDifficulty then return nil end
    return Definition(tonumber(mapID))
end

local function DB()
    local db = Store.db
    db.goalSource = db.goalSource or { sourceEpoch = "altoboss-forever:" .. Now() .. ":" .. math.random(100000, 999999), revision = 0 }
    return db.goalSource
end

function Targets:Normalize(r)
    local intent = r.intent
    if type(intent) ~= "table" or type(intent.conditions) ~= "table" then return nil, Text("UI.SELECT_A_BOSS_TARGET") end
    local raw, scope = intent.conditions, intent.scope or {}
    local definition = Definition(MapID(raw.catalogID))
    if not definition then return nil, Text("FOREVER.GOAL_UNSUPPORTED") end
    local fields = {
        { id = "difficultyID", label = Text("UI.INSTANCE_DIFFICULTY"), kind = "select", default = YAB.ForeverNormalDifficulty,
            options = { { value = YAB.ForeverNormalDifficulty, label = Text("UI.NORMAL") } } },
        { id = "scope", label = Text("GOAL.BOSS_SCOPE"), kind = "select", default = "all",
            options = { { value = "all", label = Text("GOAL.WHOLE_INSTANCE") } } },
        { id = "repeatPolicy", label = Text("UI.COMPLETION_POLICY"), kind = "select", default = "once",
            description = Text("FOREVER.GOAL_ONCE_HELP"), options = { { value = "once", label = Text("UI.COMPLETE_ONCE") } } },
    }
    local policy = raw.repeatPolicy or intent.repeatPolicy
    if not scope.characterID or not raw.difficultyID or not raw.scope or not policy then
        return { needsConfiguration = true, fields = fields, needsCharacter = not scope.characterID, title = definition.name }
    end
    if raw.difficultyID ~= YAB.ForeverNormalDifficulty or raw.scope ~= "all" or policy ~= "once" then
        return nil, Text("FOREVER.GOAL_UNSUPPORTED")
    end
    if not Core.Characters:Get(scope.characterID, { identityOnly = true }) then return nil, Text("UI.CHARACTER_NOT_FOUND") end
    local since = tonumber(raw.since)
    if r.restart or not since then since = Now() end
    local conditions = { catalogID = definition.id, kind = "instance", difficultyID = YAB.ForeverNormalDifficulty,
        scope = "all", encounterIDs = {}, repeatPolicy = "once", since = since }
    local title = definition.name .. " · " .. Text("UI.NORMAL") .. Text("UI.WHOLE_INSTANCE")
    return { intent = { providerID = self.PROVIDER, objectID = definition.id, targetType = "boss", conditions = conditions,
            scope = { mode = "character", characterID = scope.characterID }, repeatPolicy = "once" },
        title = title, fields = fields,
        identity = self.PROVIDER .. ":" .. scope.characterID .. ":" .. definition.id .. ":" .. YAB.ForeverNormalDifficulty .. ":all::once" }
end

-- Progress of the newest observed run that started at or after `since`.
function Targets:Progress(characterID, definition, since)
    local snapshot = Store.db.instanceSnapshots[characterID]
    local run = snapshot and snapshot.runs and snapshot.runs[definition.key]
    local total = #definition.bosses
    if not run or not run.enteredAt or run.enteredAt < since then return { killed = 0, total = total, observed = false } end
    local wanted, killed = {}, 0
    for _, id in ipairs(definition.bosses) do wanted[id] = true end
    for _, boss in ipairs(run.bosses or {}) do
        if wanted[boss.encounterID] and boss.killed then killed, wanted[boss.encounterID] = killed + 1, nil end
    end
    return { killed = killed, total = total, observed = true, observedAt = run.observedAt, done = killed >= total }
end

function Targets:Evaluate(r)
    local meta = DB()
    local result = { sourceEpoch = meta.sourceEpoch, revision = meta.revision, sourceTitle = Text("UI.BOSSES_AND_INSTANCES"), evaluations = {} }
    local currentID = Core.Characters:GetCurrentID()
    for _, goal in ipairs(r.goals or {}) do
        local clean, err = self:Normalize({ intent = goal.intent })
        if clean and not clean.needsConfiguration then
            local intent, id = clean.intent, clean.intent.scope.characterID
            local definition = Definition(MapID(intent.objectID))
            local p = self:Progress(id, definition, intent.conditions.since)
            -- Completion needs an observed run. Without one, only the logged-in
            -- character's state is known (no run yet); offline is unknown.
            local known = p.done or id == currentID
            local reason = p.observed and Text("UI.D_D_BOSSES", p.killed, p.total) or Text("FOREVER.GOAL_PENDING")
            result.evaluations[goal.id] = { task = { title = clean.title, summary = reason, reason = reason,
                state = p.done and "completed" or "active",
                readiness = p.done and "not-applicable" or (known and "actionable" or "unknown"),
                execution = { mode = "self", characterID = id }, beneficiary = { mode = "character", characterID = id },
                temporal = { kind = "persistent" },
                freshness = { state = known and "known" or "partial", observedAt = p.observedAt },
                progress = { current = p.killed, total = p.total },
                nextAction = { kind = "open-page", pageID = "alto-lockouts" } } }
        else result.evaluations[goal.id] = { reason = err or (clean and clean.title) or Text("UI.TARGET_PARAMETERS_UNCONFIRMED") } end
    end
    return result
end

-- Optional: Core API16 with business-item-actions:5 and business-providers:1.
-- The AltoBoss Forever minimum (API14) is unchanged; below the gate only the
-- Action Center entry stops, with one upgrade line.
function Targets:Initialize()
    if self.ref then return true end
    if not (Core:CheckAPIVersion(16) and Core:HasCapability("business-item-actions", 5) and Core:HasCapability("business-providers", 1)
        and Core.Contracts and Core.BusinessItemActions) then
        if not self.upgradeShown then self.upgradeShown = true; Core:Print(Text("FOREVER.GOAL_UPGRADE")) end
        return
    end
    DB()
    self.ref = Core.Contracts:Register("YiboAltoBoss", { name = "action.targets", kind = "provider", providerID = self.PROVIDER,
        version = { major = 1, minor = 1 }, methods = {
            GetEntry = function() return { title = Text("GOAL.SOURCE"), pageID = "alto-lockouts", targetType = "boss" } end,
            Normalize = function(r) return Targets:Normalize(r) end,
            Evaluate = function(r) return Targets:Evaluate(r) end } })
    return self.ref ~= nil
end

function Targets:NotifyChanged(characterID)
    if not self.ref then return end
    local meta = DB()
    meta.revision = meta.revision + 1
    Core.Contracts:NotifyChanged("YiboAltoBoss", self.ref, { reason = "instance-run-observed", characterID = characterID })
end

-- Lockouts page cell (Common/LockoutsPage.lua). Forever character keys are
-- Core character IDs. The intent leaves difficulty and policy to the
-- source defaults (one-click add).
function Targets:Bind(control, key, target, original, compactTooltip)
    if not self.ref then return end
    local id = Core.Characters:Get(key, { identityOnly = true }) and key
    if not id then Core.BusinessItemActions:Unbind(control); return end
    local intent = { providerID = self.PROVIDER, objectID = target.catalogID, targetType = "boss",
        scope = { mode = "character", characterID = id }, conditions = { catalogID = target.catalogID, scope = "all", encounterIDs = {} } }
    Core.BusinessItemActions:Bind(control, { owner = "YiboAltoBoss", GetIntent = function() return intent end, ctrlLeftSafe = true,
        reservedButtons = { LeftButton = true }, compactTooltip = compactTooltip == true })
    control:RegisterForClicks("AnyUp")
    control:SetScript("OnClick", function(self, button)
        if Core.BusinessItemActions:Handle(self, button) then return end
        if original and button == "LeftButton" then original(self, button) end
    end)
end
