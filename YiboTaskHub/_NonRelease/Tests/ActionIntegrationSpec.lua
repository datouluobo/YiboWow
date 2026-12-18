-- Action Center integration regression (TaskHub 1.0). The 0.x action.todo
-- envelope consumer (Snapshot/Contracts/AccountPage/HUD) was removed by the
-- rewrite; this fixture now covers:
--   * Core's unified item menu (UI/ItemActionsMenu.lua + BusinessItemActions)
--     reaching TaskHub's action.demands v1.1 (Common/Needs.lua);
--   * the real Todo action.todo sources (cloth cooldown + Nomi), asserted
--     on their own Query results.
-- It is also the Todo/Core fixture for _NonRelease/PerformanceAudit20261028.
-- Run from workspace root with Lua 5.1. Actual Core contracts and Todo model;
-- the game directory/profession domain and frame geometry are controlled inputs.
local clock, hour, minute, checks = 100000, 6, 59, 0
GetServerTime = function() return clock end
time, date = GetServerTime, os.date
GetGameTime = function() return hour, minute end
STANDARD_TEXT_FONT = "font"
SlashCmdList = {}
local function Frame(parent)
    local frame = { parent = parent, width = 1040, height = 420, scripts = {}, shown = true }
    function frame:SetSize(w, h) self.width, self.height = w, h end
    function frame:SetWidth(w) self.width = w end
    function frame:SetHeight(h) self.height = h end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:GetParent() return self.parent end
    function frame:SetPoint(...) self.point = { ... } end
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    function frame:GetScript(event) return self.scripts[event] end
    function frame:HookScript(event, callback) self.scripts[event] = callback end
    function frame:SetText(text) self.text = text end
    function frame:SetTexture(texture) self.texturePath = texture end
    function frame:SetShown(shown) self.shown = shown end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:SetEnabled(enabled) self.enabled = enabled end
    function frame:SetBackdrop(value) self.backdrop = value end
    function frame:CreateFontString() return Frame(self) end
    function frame:CreateTexture() return Frame(self) end
    return setmetatable(frame, { __index = function(_, key)
        if key:match("^[A-Z]") then return function() end end
    end })
end
CreateFrame = function(_, _, parent) return Frame(parent) end
UIParent = Frame()
local function Equal(a, b, label)
    checks = checks + 1
    assert(a == b, (label or "value") .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end
dofile("YiboCore/Bootstrap.lua")
dofile("YiboCore/Util/Defaults.lua")
dofile("YiboCore/Runtime/Capabilities.lua")
dofile("YiboCore/_NonRelease/Tests/LoadLocale.lua")
dofile("YiboCore/Runtime/Events.lua")
dofile("YiboCore/Runtime/Registry.lua")
dofile("YiboCore/Runtime/Contracts.lua")
dofile("YiboCore/UI/Theme.lua")
InCombatLockdown = InCombatLockdown or function() return false end
dofile("_NonRelease/CoreIdentityDomainsR1/LoadClient.lua")
dofile("YiboCore/Runtime/ItemResolver.lua")
local Core = YiboCore
Core.IsInitialized = function() return true end
local notices = 0
Core.Print = function() end
local characters = { { id = "C", name = "星河", realm = "测试" }, { id = "D", name = "暮光", realm = "测试" },
    { id = "F", name = "云帆", realm = "测试" }, { id = "U", name = "未知", realm = "测试" } }
local currentID = "C"
-- Real Core character naming (FormatName/DisplayName/...); only the data
-- accessors are replaced with the fixture roster.
dofile("YiboCore/Data/Characters.lua")
Core.Characters.GetAll = function() return Core.Defaults:Copy(characters) end
Core.Characters.GetAllCached = function() return Core.Defaults:Copy(characters) end
Core.Characters.GetCurrent = function() for _, c in ipairs(characters) do if c.id == currentID then return Core.Defaults:Copy(c) end end end
Core.Characters.Get = function(_, id) for _, c in ipairs(characters) do if c.id == id then return Core.Defaults:Copy(c) end end end
local domains = {
    C = { state = "known", data = { primaryProfessions = { { id = 197, skillLevel = 600, name = "裁缝" } } } },
    D = { state = "known", data = { primaryProfessions = { { id = 197, skillLevel = 600, name = "裁缝" } } } },
    F = { state = "known", data = { primaryProfessions = { { id = 171, skillLevel = 600, name = "炼金" } } } },
}
Core.DataDomains = { Get = function(_, id) return Core.Defaults:Copy(domains[id]) end }
local pages, entries, refreshes = {}, {}, 0
Core.AccountView = {
    SetPageScope = function() end,
    RegisterPage = function(_, _, page) pages[page.id] = page; return page end,
    NotifyPageChanged = function() refreshes = refreshes + 1 end,
    ShowPage = function(_, id) Core.lastPage = id end,
    GetVisibleCharacters = function() return Core.Defaults:Copy(characters) end,
}
Core.Entry = { RegisterBusinessEntry = function(_, _, definition) entries[definition.id] = definition; return definition end }
Core.Capabilities:Register("account-view", 2)
Core.Capabilities:Register("character-name-format", 1)
Core.Capabilities:Register("character-identity", 1)
Core.Capabilities:Register("account-character-admission", 1)
Core.Capabilities:Register("account-surface-realm-scope", 2)
Core.Capabilities:Register("account-surface-budget", 1)
Core.Capabilities:Register("account-entry", 2)
Core.Capabilities:Register("builtin-entry-bar", 1)

Core.Database = { GetDB = function() return { settings = {} } end }
dofile("YiboCore/UI/ItemActionsMenu.lua")
dofile("YiboCore/UI/BusinessItemActions.lua")

---------------------------------------------------------------------------
-- TaskHub 1.0 needs store behind Core's "加入行动中心" operation.
---------------------------------------------------------------------------
assert(loadfile("YiboTaskHub/Namespace.lua"))("YiboTaskHub", {})
dofile("YiboTaskHub/Locales/zh.lua")
dofile("YiboTaskHub/Locales/en.lua")
for _, file in ipairs({ "Database", "Common/Needs" }) do dofile("YiboTaskHub/" .. file .. ".lua") end
local Hub = YiboTaskHub
Hub.Core = Core
Core.Locale.previewLanguage = "en"
Equal(Hub:T("CHAT.PREFIX"), "Action Hub: ", "Core session language selects TaskHub English resource")
Equal(Hub:T("STATUS.LINE", 1, 2, 3, 4), "1 needs, 2 notes, 3 opportunity sources, 4 current opportunities.", "localized format parameters are applied")
Core.Locale.previewLanguage = nil
Equal(Hub.Database:Initialize("YiboTaskHubDB"), nil, "the 0.x store name is refused")
Equal(_G.YiboTaskHubDB, nil, "the 0.x store is never created")
assert(Hub.Database:Initialize("YiboTaskHubMistsDB"))
assert(Core:RegisterAddon("YiboTaskHub", { requiredAPI = 16 }))
local baselineSubscriptions = #(Core.Events._listeners.BUSINESS_CONTRACT_CHANGED or {})
assert(Hub.Needs:Initialize())
assert(Hub.Needs:Initialize())
Equal(#Core.Events._listeners.BUSINESS_CONTRACT_CHANGED, baselineSubscriptions + 1, "idempotent subscriptions")
local demands = Core.Contracts:Resolve("action.demands", { major = 1, minMinor = 1 })
Equal(demands and demands.providerID, "YiboTaskHub:demands", "action.demands v1.1 provided by TaskHub")

assert(Core:RegisterAddon("Fixture", { requiredAPI = 11 }))
assert(Core.Contracts:Register("Fixture", { name = "action.targets", kind = "provider", providerID = "Fixture:items", version = { major = 1, minor = 1 },
    methods = {
        Normalize = function(r)
            local intent = r.intent
            if not (intent.scope and intent.scope.characterID) then return { needsConfiguration = true, fields = { "character" } } end
            return { intent = { providerID = "Fixture:items", objectID = intent.objectID, targetType = "item",
                scope = { mode = "character", characterID = intent.scope.characterID }, conditions = {}, repeatPolicy = "once" },
                identity = "Fixture:" .. intent.objectID .. ":" .. intent.scope.characterID, title = "物品 " .. intent.objectID }
        end,
        Evaluate = function(r)
            local evaluations = {}
            for _, goal in ipairs(r.goals) do evaluations[goal.id] = { task = { state = "active", freshness = { state = "known" } } } end
            return { sourceEpoch = "fixture", evaluations = evaluations }
        end } }))
local printed = {}
Core.Print = function(_, message) printed[#printed + 1] = message end
local control = Frame(UIParent)
local intent = { providerID = "Fixture:items", objectID = 72988, scope = { mode = "character", characterID = "C" } }
assert(Core.BusinessItemActions:Bind(control, { owner = "Fixture", GetIntent = function() return intent end }))
local added = assert(Core.BusinessItemActions:Invoke(control))
Equal(added.existing, nil, "menu Invoke adds a need")
Equal(#Hub.Needs:List(), 1)
Equal(Hub.Needs:List()[1].title, "物品 72988", "source-normalized title stored")
Equal(printed[#printed], "已加入行动中心：物品 72988", "Core confirms the add with the item name from TaskHub")
local again = assert(Core.BusinessItemActions:Invoke(control))
Equal(again.existing, true, "second Invoke finds the existing need")
Equal(#Hub.Needs:List(), 1, "no duplicate need")
local lookup = Core.Contracts:Call("Fixture", demands, "Lookup", { intent = intent })
Equal(lookup and lookup.id, added.id, "Lookup over the contract")
local partialControl = Frame(UIParent)
assert(Core.BusinessItemActions:Bind(partialControl, { owner = "Fixture", GetIntent = function() return { providerID = "Fixture:items", objectID = 5 } end }))
local partial = assert(Core.BusinessItemActions:Invoke(partialControl, { keepOpen = true }))
Equal(partial.needsConfiguration, true, "missing parameters reported to Core")
Equal(#Hub.Needs:List(), 1, "incomplete intent not stored")
Equal(Core.BusinessItemActions.bindings[partialControl].needsConfiguration, true, "Core marks the binding as needing details")
local items = Core.Contracts:Call("Fixture", demands, "LookupItems", { intents = { intent, { providerID = "Fixture:items", objectID = 1 } } })
Equal(items.items[1].active, 1, "LookupItems marks the added item")
Equal(items.items[2].count, 0)
Equal(_G.YiboTaskHubMistsDB.needs.byID[added.id].intent.objectID, 72988, "need persisted in the target store")
Core.Print = function() end

---------------------------------------------------------------------------
-- Real Todo action.todo sources: facts asserted on the source's own Query.
---------------------------------------------------------------------------
dofile("YiboTodo/Namespace.lua")
dofile("YiboTodo/Locale.lua")
for _, file in ipairs({ "Database", "Catalog/ActivityCatalog", "Catalog/CooldownGroupCatalog", "Catalog/CooldownCatalog_MoP",
    "Catalog/Ruleset_50504", "Catalog/DailyActivityCatalog_MoP", "Catalog/Validator", "Model/Schedule", "Model/State", "Providers/Registry", "Providers/DailyQuest", "Model/Snapshot", "ActionTodo", "ActionNomi", "ActionContracts" }) do
    dofile("YiboTodo/" .. file .. ".lua")
end
local Todo = YiboTodo
Todo.Core = Core
Todo.Database:Initialize()
Todo:ValidateCatalog()
local monitored, nomiMonitored = true, false
Todo.Settings = { IsMonitoringGroupEnabled = function() return false end,
    IsMonitoringItemEnabled = function(_, _, groupID)
        return (monitored and groupID == Todo.ActionTodo.GROUP) or (nomiMonitored and groupID == Todo.ActionNomi.GROUP)
    end }
local function Observe(id, readyAt, learned, craftable)
    local record = Todo.Database:GetProvider(id, "profession-cooldown", true)
    record.lastSuccessAt, record.state = clock, "known"
    record.observations[Todo.ActionTodo.GROUP] = { sourceState = "known", observedAt = clock,
        recipes = { [143011] = { learned = learned ~= false, craftable = craftable ~= false, cooldownKnown = true, readyAt = readyAt } } }
end
Observe("C", 0)
Observe("D", clock + 600)
Core.Events:Register("BUSINESS_CONTRACT_CHANGED", "test-observer", function(_, descriptor)
    if descriptor.name == "action.todo" then notices = notices + 1 end
end)
assert(Core:RegisterAddon("YiboTodo", { requiredAPI = 10 }))
assert(Todo.ActionContracts:Initialize())
local function Sources() return #Core.Contracts:List("action.todo", { major = 1 }) end
Equal(Sources(), 2, "both Todo sources registered")
local all = { scope = { characterIDs = { "C", "D", "F", "U" } } }
local function Task(source, id)
    for _, task in ipairs(source:Query({ scope = { characterIDs = { id } } }).data.tasks) do
        -- Same composite the 0.x consumer used: source ref + item + cycle.
        local ref, parts = task.businessRef, {}
        for _, value in ipairs({ ref.capability, ref.providerID, ref.sourceEpoch, task.itemKey, task.temporal.cycleKey or "" }) do
            parts[#parts + 1] = #value .. ":" .. value
        end
        task.identity = table.concat(parts, "|")
        return task
    end
end
local request = { scope = { characterIDs = { "C", "C", "U", "F" } } }
local result = Todo.ActionTodo:Query(request)
Equal(#result.data.tasks, 1, "explicit scope and repeated role dedup")
Equal(result.data.tasks[1].readiness, "preparation", "zero cooldown does not prove materials")
Equal(result.data.tasks[1].quantity, nil, "no invented output count")
Equal(result.coverage.F.state, "known-empty")
Equal(result.coverage.U.state, "not-yet-scanned", "unknown professions retained in coverage")
local offline = Task(Todo.ActionTodo, "D")
Equal(offline.readiness, "blocked", "offline cooldown remains waiting")
Equal(offline.sourceState, Todo.Snapshot:GetCharacter("D").activities[Todo.ActionTodo.GROUP].state, "source view agreement")
Equal(Todo.ActionTodo:Query({}), nil, "scope required")
Equal(#Todo.ActionTodo:Query({ scope = { characterIDs = {} } }).data.tasks, 0, "empty scope stays empty")
local epoch, revision, identity = result.sourceEpoch, result.revision, Task(Todo.ActionTodo, "C").identity
result.data.tasks[1].title = "tampered"
Equal(Todo.ActionTodo:Query(request).data.tasks[1].title, "神纹布", "public snapshot copied")
Equal(Todo.ActionTodo:Query(request).revision, revision, "query without change is stable")
Todo.ActionTodo.value = nil
Equal(Todo.ActionTodo:Query(request).sourceEpoch, epoch, "projection reload keeps epoch")
Equal(Todo.ActionTodo:Query(request).revision, revision, "projection reload keeps revision")
Observe("C", clock + 1000)
Todo.AccountPage = { RefreshProjectIcon = function() return true end }
Todo:NotifyChanged(true, {})
Todo.AccountPage = nil
Equal(notices, 1, "source change emitted before fast UI return")
Equal(Task(Todo.ActionTodo, "C").readiness, "blocked", "completion observation reaches the source query")
Equal(Todo.ActionTodo:Query(request).revision > revision, true)
Equal(Task(Todo.ActionTodo, "C").identity, identity, "same cycle stable identity")
Todo:NotifyChanged(); Equal(notices, 1, "unchanged facts do not re-broadcast")

clock, hour, minute = clock + 120, 7, 1
local expired = Task(Todo.ActionTodo, "C")
Equal(expired.readiness, "preparation", "source reset projects estimated preparation")
Equal(expired.freshness.state, "known")
Equal(expired.identity ~= identity, true, "source owns new daily cycle")
Equal(expired.freshness.observedAt, 100000, "query does not refresh observation time")
monitored = false; Todo:NotifyChanged()
Equal(#Todo.ActionTodo:Query(all).data.tasks, 0, "monitoring off removes task")
monitored = true
Todo.Database:GetProvider("C", "profession-cooldown", false).observations[Todo.ActionTodo.GROUP] = nil
Todo:NotifyChanged()
local unobserved = Task(Todo.ActionTodo, "C")
Equal(unobserved.freshness.observedAt, nil, "other recipe scan not inherited")
Equal(unobserved.readiness, "unknown")
Observe("C", 0, false); Todo:NotifyChanged()
Equal(Todo.ActionTodo:Query(request).data.tasks[1].reason, "配方未学习", "unlearned reason retained")
Observe("C", 0); domains.C.data.primaryProfessions[1].skillLevel = 481; Todo:NotifyChanged()
Equal(Todo.ActionTodo:Query(request).data.tasks[1].reason, "专业技能不足")
domains.C.data.primaryProfessions[1].skillLevel = 600

-- Coalesce source changes: a query committing a new revision before the
-- deferred notification must still notify once.
local timers = {}
C_Timer = { After = function(delay, callback) timers[#timers + 1] = { at = clock + delay, callback = callback } end }
local function FlushDue()
    local pending = timers; timers = {}
    for _, timer in ipairs(pending) do
        if timer.at <= clock then timer.callback() else timers[#timers + 1] = timer end
    end
end
local beforeNotices = notices
Observe("C", 0); Todo:NotifyChanged(); Todo:NotifyChanged()
Todo.ActionTodo:Query(request)
FlushDue()
Equal(notices, beforeNotices + 1, "query before deferred commit still notifies")
FlushDue()
C_Timer = nil

-- Migrate only the owner's records, then query against new Core IDs.
local migrated = Todo.Database:MoveCharacterData("C", "C-new")
Equal(migrated, true, "source identity migration")
characters[1].id, domains["C-new"], domains.C = "C-new", domains.C, nil
currentID = "C-new"
Todo:NotifyChanged()
Core.Events:Fire("CHARACTER_ID_CHANGED", "C", "C-new")
local migratedTask = Task(Todo.ActionTodo, "C-new")
Equal(migratedTask and migratedTask.execution.characterID, "C-new")
Equal(Task(Todo.ActionTodo, "C"), nil, "old role removed from source projection")
Todo.Database:MoveCharacterData("C-new", "C")
characters[1].id, domains.C, domains["C-new"], currentID = "C", domains["C-new"], nil, "C"
Todo:NotifyChanged()

-- Second real source: the Nomi daily provider. Qualification is never fabricated.
local log = {}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index)
    local entry = log[index]
    return entry and entry.label, 90, nil, false, false, entry and entry.complete or false, 1, entry and entry.id
end
local nomiProvider = assert(Todo.Providers.Registry:Get("daily-quest"))
local clothMeta = Todo.ActionTodo:GetMetadata()
local clothEpoch, clothRevision = clothMeta.sourceEpoch, clothMeta.revision
assert(Todo.ActionContracts:Initialize())
Equal(Sources(), 2, "repeat initialization does not duplicate either source")
nomiMonitored = true; Todo:NotifyChanged()
for _, id in ipairs({ "C", "D", "F", "U" }) do
    local task = assert(Task(Todo.ActionNomi, id))
    Equal(task.readiness, "unknown", "unconfirmed Nomi eligibility " .. id)
    Equal(task.freshness.observedAt, nil, "no fabricated observation " .. id)
    Equal(task.quantity, nil, "Nomi has no manufactured quantity " .. id)
end
Equal(#Todo.ActionNomi:Query(all).data.tasks + #Todo.ActionTodo:Query(all).data.tasks, 6, "cloth and Nomi coexist")
local nomiRequest = { scope = { characterIDs = { "F", "F", "absent" } } }
local nomiResult = Todo.ActionNomi:Query(nomiRequest)
Equal(#nomiResult.data.tasks, 1, "Nomi explicit scope and role dedup")
Equal(nomiResult.coverage.absent.state, "not-yet-scanned")
Equal(Todo.ActionNomi:Query({}), nil, "Nomi requires scope")
Equal(#Todo.ActionNomi:Query({ scope = { characterIDs = {} } }).data.tasks, 0)
nomiResult.data.tasks[1].title = "tampered"
Equal(Todo.ActionNomi:Query(nomiRequest).data.tasks[1].title, "诺米", "Nomi result copied")
Equal(Todo.ActionNomi:Query({ scope = { characterIDs = { [2] = "F" } } }), nil, "Nomi rejects sparse scope")
assert(nomiProvider:Observe("U"))
Equal(Todo.ActionNomi:Query({ scope = { characterIDs = { "U" } } }).coverage.U.state, "partial", "empty quest scan does not prove eligibility")
Equal(Task(Todo.ActionNomi, "U").readiness, "unknown")
local registryGet = Todo.Providers.Registry.Get
Todo.Providers.Registry.Get = function(self, id) if id ~= "daily-quest" then return registryGet(self, id) end end
Todo:NotifyChanged()
Equal(Todo.ActionNomi:Query(nomiRequest).coverage.F.state, "unavailable", "missing daily source is not known empty")
Equal(#Todo.ActionTodo:Query(all).data.tasks, 2, "missing Nomi leaves healthy cloth source")
Todo.Providers.Registry.Get = registryGet
Todo:NotifyChanged()

log = { { id = 31333, label = "第2课", complete = false } }
local beforeNomiNotices = notices
assert(nomiProvider:Observe("F"))
Equal(notices, beforeNomiNotices + 1, "Nomi-only change notifies one source")
local fNomi = assert(Task(Todo.ActionNomi, "F"))
Equal(fNomi.readiness, "actionable", "Nomi needs no tailoring qualification")
Equal(fNomi.reason, "可处理")
Equal(fNomi.sourceState, Todo.Snapshot:GetCharacter("F").nomiProjects[1].state, "Nomi source state agreement")
Equal(Todo.ActionNomi:Query(nomiRequest).sourceTitle, "诺米日常", "source title distinguishes real sources")
Equal(fNomi.title, "诺米·第2课：方便面", "known lesson shown compactly")
local nomiIdentity, observationAt = fNomi.identity, fNomi.freshness.observedAt
log = { { id = 31334, label = "第3课", complete = true } }
assert(nomiProvider:Observe("F"))
fNomi = assert(Task(Todo.ActionNomi, "F"))
Equal(fNomi.identity, nomiIdentity, "lesson update retains daily task identity")
Equal(fNomi.sourceState, "in-progress")
Equal(fNomi.reason, "待交付", "objective completion is not hand-in")
Equal(fNomi.state, "active")
assert(nomiProvider:RecordTurnIn("F", 31334))
Equal(Todo.ActionNomi:Query({ scope = { characterIDs = { "F" } } }).data.tasks[1].state, "completed", "source retains completed fact")
assert(nomiProvider:Observe("F"))
Equal(Task(Todo.ActionNomi, "F").state, "completed", "stale quest log cannot undo hand-in")
Equal(Todo.ActionTodo:GetMetadata().sourceEpoch, clothEpoch, "second source preserves first epoch")
Equal(Todo.ActionTodo:GetMetadata().revision, clothRevision, "Nomi-only updates do not revise cloth")
local nomiEpoch, nomiRevision = Todo.ActionNomi:GetMetadata().sourceEpoch, Todo.ActionNomi:GetMetadata().revision
Todo.ActionNomi.value = nil
Equal(Todo.ActionNomi:Query(nomiRequest).sourceEpoch, nomiEpoch, "Nomi reload preserves epoch")
Equal(Todo.ActionNomi:Query(nomiRequest).revision, nomiRevision, "Nomi reload preserves revision")
assert(nomiProvider:RecordTurnIn("U", 31820))
Equal(nomiProvider:GetEligibility("U"), nil, "graduation alone is not ongoing eligibility")
-- Source daily rollover restores only proven repeatable eligibility.
clock = clock + 86400
fNomi = assert(Task(Todo.ActionNomi, "F"))
Equal(fNomi.reason, "可接取", "offline proven eligibility resets to offered work")
Equal(fNomi.readiness, "actionable")
Equal(fNomi.questID, nil, "do not invent the next rotating lesson")
Equal(fNomi.freshness.observedAt, observationAt, "historical qualification timestamp retained")
Equal(fNomi.freshness.state, "known", "source ongoing eligibility is not an expired daily observation")
Equal(fNomi.identity ~= nomiIdentity, true, "new source cycle creates a new task identity")
Equal(Task(Todo.ActionNomi, "U").readiness, "unknown", "graduation does not grant tomorrow's qualification")
Equal(fNomi.sourceState, Todo.Snapshot:GetCharacter("F").nomiProjects[1].state)
-- Settle cloth's own day rollover first (the 0.x consumer queried every source here).
Todo.ActionTodo:Query(all)
local clothBeforeDisable = Todo.ActionTodo:GetMetadata().revision
nomiMonitored = false; Todo:NotifyChanged()
Equal(Todo.ActionNomi:Query(nomiRequest).coverage.F.state, "known-empty")
Equal(Todo.ActionTodo:GetMetadata().revision, clothBeforeDisable, "Nomi monitoring does not invalidate first source revision")
-- Delayed callbacks from a retired lifecycle cannot notify a new registration.
local retiredTimers = {}
C_Timer = { After = function(_, callback) retiredTimers[#retiredTimers + 1] = callback end }
nomiMonitored = true; Todo:NotifyChanged()
Todo.ActionContracts:Shutdown()
Equal(Sources(), 0, "both real sources removed")
assert(Todo.ActionContracts:Initialize())
Equal(Sources(), 2, "both real sources re-registered")
local noticesAfterRestart = notices
for _, callback in ipairs(retiredTimers) do callback() end
Equal(notices, noticesAfterRestart, "retired deferred notification ignored")
C_Timer = nil
nomiMonitored = false; Todo:NotifyChanged()
local checkAPI = Core.CheckAPIVersion
Todo.ActionContracts:Shutdown()
Core.CheckAPIVersion = function(_, minimum) return minimum < 11 end
Equal(Todo.ActionContracts:Initialize(), nil, "old Core stops new source integration")
Core.CheckAPIVersion = checkAPI
-- End state matches the 0.x fixture: Todo contracts shut down, so dependent
-- specs (PerformanceAudit20261028) observe only Todo's own UI timers.
Equal(_G.YiboTaskHubMistsDB.tasks, nil, "source tasks not persisted by TaskHub")
Equal(_G.YiboTaskHubDB, nil, "the 0.x store was never touched")
print("ActionIntegrationSpec: " .. checks .. " checks passed")
