-- Business action.targets sources against the TaskHub 1.0 needs store.
-- Each plugin's GoalTargets is loaded for real (Normalize / Evaluate / Bind);
-- its observed facts are controlled inputs. Needs are added directly or via
-- the Core item menu, evaluated through action.targets, and `once` needs
-- move to completed only on fresh, known completion evidence.
-- Run from workspace root with Lua 5.1: lua _NonRelease/TaskGoalIntegration/GoalSourcesSpec.lua
local F = dofile("_NonRelease/TaskGoalIntegration/Fixture.lua")
local Core, Needs, Actions, Menu, Equal = F.Core, F.Needs, F.Actions, F.Menu, F.Equal
local Frame = F.Frame
local function State(id) return Needs:Get(id).state end
assert(Actions:SetOptions({ mode = "middle" }))

-- Todo: profession cooldown + farm (recurring activities).
F.Register("YiboTodo")
dofile("YiboTodo/Namespace.lua")
dofile("YiboTodo/Locale.lua")
for _, file in ipairs({ "Database", "Catalog/ActivityCatalog", "Catalog/CooldownGroupCatalog", "Catalog/CooldownCatalog_MoP", "Catalog/Ruleset_50504",
    "Catalog/DailyActivityCatalog_MoP", "Catalog/Validator", "Model/Schedule", "Model/State", "Providers/Registry", "Providers/DailyQuest",
    "Model/Snapshot", "ActionTodo", "ActionNomi", "ActionActivities", "GoalTargets" }) do dofile("YiboTodo/" .. file .. ".lua") end
local Todo = YiboTodo; Todo.Core = Core; Todo.Database:Initialize(); Todo:ValidateCatalog()
Todo.Settings = { IsMonitoringItemEnabled = function() return false end, IsMonitoringGroupEnabled = function() return false end }
local record = Todo.Database:GetProvider("C", "profession-cooldown", true)
record.state, record.lastSuccessAt = "known", F.clock
record.observations[Todo.ActionTodo.GROUP] = { sourceState = "known", observedAt = F.clock, recipes = { [143011] = { learned = true, craftable = true, cooldownKnown = true, readyAt = 0 } } }
assert(Todo.GoalTargets:Initialize())
local todoIntent = Todo.GoalTargets:Intent({ groupID = Todo.ActionTodo.GROUP }, "C")
local todoControl = CreateFrame("Button")
Actions:Bind(todoControl, { owner = Todo.NAME, GetIntent = function() return todoIntent end })
Actions:Handle(todoControl, "MiddleButton"); F.MenuClick(F.ADD)
local todoNeed = assert(Needs:Lookup(todoIntent), "Todo cooldown added via the menu")
Equal(F.Task(todoNeed.id).readiness, "preparation", "Todo hidden monitoring evaluated exactly")
local oldBuild = Todo.Snapshot.Build; Todo.Snapshot.Build = function() error("full scan forbidden") end
Equal(F.Task(todoNeed.id, Todo.GoalTargets.PROVIDER).state, "active", "Todo does not call account Build")
record.observations[Todo.ActionTodo.GROUP].recipes[143011].readyAt = F.clock + 600
Equal(F.Task(todoNeed.id, Todo.GoalTargets.PROVIDER).state, "completed", "confirmed cooldown completes this cycle")
Equal(State(todoNeed.id), "active", "recurring Todo need stays active")
Todo.Snapshot.Build = oldBuild
Actions:Unbind(todoControl)
dofile("YiboTodo/Catalog/FarmOperationCatalog.lua")
dofile("YiboTodo/Providers/FarmOperationObservation.lua")
local farmIntent = Todo.GoalTargets:Intent({ groupID = "mop.farm.operation-observed" }, "C")
local farmNeed = assert(Needs:Add(farmIntent))
Equal(Needs:Lookup(farmIntent).id, farmNeed.id, "farm can be added and looked up")
local function FarmTask()
    return Todo.GoalTargets:Evaluate({ goals = { { id = farmNeed.id, intent = farmIntent } } }).evaluations[farmNeed.id].task
end
Equal(FarmTask(), nil, "farm without observation stays unverified")
local farmRecord = Todo.Database:GetProvider("C", "farm-operation-observation", true)
local serverDay = Todo.Model.Schedule:ServerDay(F.clock, 7)
farmRecord.days = { [serverDay] = { observedAt = F.clock, nextResetAt = F.clock + 60, operations = { { kind = "plant" } } } }
Equal(FarmTask().state, "completed", "farm uses source planting projection")
Equal(FarmTask().freshness.state, "known", "farm observation has completion evidence")
F.clock = F.clock + 61; F.hour, F.minute = 7, 1
Equal(FarmTask().readiness, "actionable", "farm reset restores harvest work")
farmIntent.scope.characterID = "D"
Equal(FarmTask(), nil, "farm observation does not cross characters")
farmIntent.scope.characterID = "C"
assert(Needs:Remove(farmNeed.id))
local coreVersion, todoRef = Core.API_VERSION, Todo.GoalTargets.ref
Core.API_VERSION = 11; Todo.GoalTargets.ref = nil
Equal(Todo.GoalTargets:Initialize(), nil, "old Core stops new enhancement")
Core.API_VERSION, Todo.GoalTargets.ref = coreVersion, todoRef

-- Vault: inventory evaluator behind its authoritative query boundary.
F.Register("YiboVault")
local quantity, covered = 3, true
YiboVault = { NAME = "YiboVault", Core = Core, db = {}, Copy = function(v) return Core.Defaults:Copy(v) end, Now = function() return F.clock end, Print = function() end }
YiboVault.T = function(_, key, ...) return Core.Locale:Get("YiboVault", key, ...) end
dofile("YiboVault/Locales/zh.lua")
dofile("YiboVault/Locales/en.lua")
YiboVault.Items = { GetRevision = function() return 1 end, Query = function(_, options)
    local coverage = {}; for _, source in ipairs(options.sources) do coverage[source] = {}; for _, id in ipairs(options.scope.characterIDs) do local locations = {}
        if covered then
            if source == "bags" then for bagID = 0, 4 do locations[tostring(bagID)] = { status = "known", observedAt = F.clock, completedScan = true } end
            else locations[source == "mail" and "inbox" or source] = { status = "known", observedAt = F.clock, completedScan = true } end
        end
        coverage[source][id] = { locations = locations } end end
    return { coverage = coverage, totals = { totalQuantity = quantity } }
end }
dofile("YiboVault/GoalTargets.lua"); local Vault = YiboVault.GoalTargets; assert(Vault:Initialize())
-- One-click add: the menu add completes with the source defaults
-- (keep in stock what the character holds now, personal storage, this
-- character) and never opens Configure.
local vaultCell = CreateFrame("Button")
Vault:Bind(vaultCell, { itemID = 123, characterID = "C" })
F.configuring = nil
vaultCell.scripts.OnClick(vaultCell, "MiddleButton"); F.MenuClick(F.ADD)
local vaultDefault = Needs:List({ providerID = Vault.PROVIDER })[1]
Equal(F.configuring, nil, "Vault menu add opens no form")
Equal(vaultDefault and vaultDefault.intent.conditions.quantity, 3, "Vault default quantity = held now")
Equal(vaultDefault.intent.conditions.storage .. "/" .. vaultDefault.intent.conditions.mode .. "/" .. vaultDefault.intent.conditions.scopeMode,
    "personal/maintain/character", "Vault default storage, mode and scope")
Equal(Actions.bindings[vaultCell].needsConfiguration, nil, "binding not marked as needing details")
assert(Needs:Remove(vaultDefault.id))
local vi = { providerID = Vault.PROVIDER, objectID = 123, scope = { mode = "character", characterID = "C" }, conditions = { quantity = 5, storage = "bags", mode = "maintain", scopeMode = "character" } }
local vg = assert(Needs:Add(vi))
F.FlushTimers()
Equal(vaultCell.yiboGoalMarkerH.shown, true, "LookupItems marks the Vault cell once a need exists")
Equal(F.Task(vg.id).readiness, "actionable", "confirmed shortage")
covered = false; Equal(F.Task(vg.id, Vault.PROVIDER).readiness, "unknown", "partial coverage not zero")
covered, quantity = true, 5; Equal(F.Task(vg.id, Vault.PROVIDER).state, "completed", "maintain enough satisfied")
Equal(State(vg.id), "active", "maintain need stays active")
quantity = 1; Equal(F.Task(vg.id, Vault.PROVIDER).readiness, "actionable", "maintain drop reopens work")
vaultCell.scripts.OnClick(vaultCell, "MiddleButton")
Equal(#Needs:List({ providerID = Vault.PROVIDER }), 1, "second gesture keeps the Vault need")
Menu:Hide(); Actions:Unbind(vaultCell)
vi.scope = { mode = "character", characterID = "C" }; vi.conditions.scopeMode = "account"
local normalized = assert(Vault:Normalize({ intent = vi })); Equal(normalized.intent.scope.mode, "account"); Equal(#normalized.intent.scope.characterIDs, 4, "account saved explicit roster")
local vaultPending = Vault:Normalize({ intent = { objectID = 123, conditions = {}, scope = { mode = "character", characterID = "C" } } })
Equal(vaultPending.needsConfiguration, true)
for _, field in ipairs(vaultPending.fields) do Equal(field.default ~= nil, true, "Vault field " .. field.id .. " has a default") end

-- Reputation: owns interpretation of Core's reputation snapshots.
F.Register("YiboReputation")
YiboReputation = { db = {}, EnsureDB = function(self) return self.db end, GetFactionName = function(_, id) return "Faction " .. id end,
    GetFactionData = function(_, snapshot, id) return snapshot and snapshot.data.factions[id] end, GetFriendship = function(_, data) return data.friendship end,
    FormatReputation = function(_, data) return tostring(data.standingID) end }
local repRank, repState = 6, "known"
local domainGet = Core.DataDomains.Get
Core.DataDomains.Get = function(_, id, domain) if domain == "reputation" then return { schemaVersion = 5, state = repState, updatedAt = F.clock, data = { contractVersion = 1, factions = { [1] = { standingID = repRank } } } } end; return domainGet(nil, id, domain) end
F.Localize("YiboReputation", { "Interface" })
YiboReputation.GetSnapshot = function(_, id) return Core.DataDomains:Get(id, "reputation") end
dofile("YiboReputation/Common/GoalTargets.lua"); local Rep = YiboReputation.GoalTargets; assert(Rep:Initialize())
local repSpec = Rep:Normalize({ intent = Rep:Intent({ factionID = 1 }, { id = "C" }) })
local rankField = repSpec.fields[1]
Equal(rankField.kind, "select", "reputation level is a dropdown")
Equal(#rankField.options, 8, "eight standing levels offered")
Equal(rankField.options[7].label, Core.Locale:Get("YiboReputation", "STANDING.7"), "levels use localized standing names")
Equal(rankField.default, 7, "default = next level above the current standing (6 -> 7)")
local repCell = CreateFrame("Button")
Actions:Bind(repCell, { owner = "YiboReputation", GetIntent = function() return Rep:Intent({ factionID = 1 }, { id = "C" }) end })
F.configuring = nil
repCell.scripts.OnClick = function(self, button) Actions:Handle(self, button) end
repCell.scripts.OnClick(repCell, "MiddleButton"); F.MenuClick(F.ADD)
local repInstant = Needs:Lookup(Rep:Intent({ factionID = 1 }, { id = "C" }))
Equal(F.configuring, nil, "reputation menu add opens no form")
Equal(repInstant and Needs:Get(repInstant.id).intent.conditions.rank, 7, "one-click reputation need targets the next level")
Equal(Needs:Get(repInstant.id).intent.repeatPolicy, "once", "reputation need completes once")
Equal(Needs:Get(repInstant.id).title, "Faction 1 · " .. Core.Locale:Get("YiboReputation", "STANDING.7"), "title names the level")
Menu:Hide(); Actions:Unbind(repCell); assert(Needs:Remove(repInstant.id))
local friendData = { friendship = { rank = 3, maxRank = 6 } }
local repGetData = YiboReputation.GetFactionData
YiboReputation.GetFactionData = function() return friendData end
local friendField = Rep:Normalize({ intent = Rep:Intent({ factionID = 1 }, { id = "C" }) }).fields[1]
Equal(#friendField.options .. ":" .. friendField.default, "6:4", "friendship offers its own ranks, default next rank")
YiboReputation.GetFactionData = repGetData
local rg = assert(Needs:Add({ providerID = Rep.PROVIDER, objectID = 1, scope = { characterID = "C" }, conditions = { rank = 8 } }))
Equal(F.Task(rg.id).readiness, "actionable")
repRank, repState = 8, "stale"; Equal(F.Task(rg.id, Rep.PROVIDER).readiness, "unknown", "stale exalted cannot complete")
Equal(State(rg.id), "active")
repState = "known"; Equal(F.Task(rg.id, Rep.PROVIDER).state, "completed"); Equal(State(rg.id), "completed", "fresh exalted completes the need")
Equal(Needs:LookupItems({ { providerID = Rep.PROVIDER, objectID = 1 } }).items[1].completed, 1, "completed reputation counted by LookupItems")

-- Crafting: cast facts are separate from inventory changes.
for _, id in ipairs({ "C", "D" }) do F.domains[id].data.professions = { { id = 197 } } end
F.Register("YiboCrafting")
YiboCrafting = { NAME = "YiboCrafting", RecipeCatalog = { professions = { [197] = { [100] = { outputItemIDs = { 123 } } } } },
    Store = { db = {}, GetRecipeState = function() return "learned" end } }
dofile("YiboCrafting/Locales/Targets.lua")
dofile("YiboCrafting/Common/GoalTargets.lua"); local Craft = YiboCrafting.GoalTargets; assert(Craft:Initialize())
local ci = { providerID = Craft.PROVIDER, objectID = 100, scope = { characterID = "C" }, conditions = { professionID = 197, outputItemID = 123, mode = "craft-times", quantity = 2 } }
local cg = assert(Needs:Add(ci))
Equal(F.Task(cg.id).readiness, "preparation")
quantity = 100; Equal(F.Task(cg.id, Craft.PROVIDER).state, "active"); Equal(State(cg.id), "active", "stock cannot prove manufacturing")
Craft.frame.scripts.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast1", 100)
Equal(F.Task(cg.id).state, "active", "one of two crafts (source change re-evaluates)")
Craft.frame.scripts.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast2", 100)
Equal(F.Task(cg.id).state, "completed", "actual two crafts complete")
Equal(State(cg.id), "completed", "craft need moves to completed")
-- Reopen = explicit re-run: Normalize gets restart = true, the craft source
-- takes a new cast baseline, so the reopened need waits for two new casts.
assert(Needs:Resume(cg.id))
Equal(State(cg.id), "active", "completed craft need reopened")
Equal(Needs:Get(cg.id).intent.conditions.startCount, 2, "reopen moves the baseline to the current cast count")
Equal(F.Task(cg.id, Craft.PROVIDER).state, "active", "reopened craft need does not complete from old casts")
Equal(State(cg.id), "active", "reopened craft need stays active")
Craft.frame.scripts.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast3", 100)
Craft.frame.scripts.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast4", 100)
Equal(F.Task(cg.id).state, "completed", "two new casts complete the reopened need")
-- Shared profession needs project to every eligible character but never sum casts.
local sharedIntent = Core.Defaults:Copy(ci)
sharedIntent.scope = { mode = "account" }; sharedIntent.conditions.executorMode = "any"; sharedIntent.conditions.realmScope = "all"
sharedIntent.conditions.quantity = 3
local sharedNormalized = assert(Craft:Normalize({ intent = sharedIntent }))
Equal(#sharedNormalized.intent.scope.characterIDs, 2, "only confirmed profession characters")
Equal(sharedNormalized.managesExecutionScope, true, "provider owns execution selector")
Equal(sharedNormalized.needsCharacter, false, "shared need requires no fixed character")
local sharedNeed = assert(Needs:Add(sharedIntent))
Equal(Needs:Get(sharedNeed.id).intent.scope.mode, "account", "shared need stored with account scope")
local craftCounts = YiboCrafting.Store.db.goalCraftCounts
craftCounts.C[100] = craftCounts.C[100] + 2; craftCounts.D = { [100] = 2 }
local task = F.Task(sharedNeed.id, Craft.PROVIDER)
Equal(task.state, "active", "two plus two does not satisfy three")
Equal(task.execution.mode, "account", "one need shared across characters")
local marks = Needs:LookupItems({ { providerID = Craft.PROVIDER, objectID = 100, scope = { characterID = "D" } },
    { providerID = Craft.PROVIDER, objectID = 100, scope = { characterID = "F" } } })
Equal(marks.items[1].active, 1, "shared need marks an eligible character's cell")
Equal(marks.items[2].count, 0, "non-profession character not marked")
craftCounts.D[100] = 3
Equal(F.Task(sharedNeed.id, Craft.PROVIDER).state, "completed", "one character independently completes the shared need")
Equal(State(sharedNeed.id), "completed", "shared completion persisted once")
-- Holding queries each character independently through the public inventory provider.
local vaultEvaluate = YiboVault.GoalTargets.Evaluate
local stock = { C = 2, D = 2 }
YiboVault.GoalTargets.Evaluate = function(_, request)
    local goal = request.goals[1]; local n = stock[goal.intent.scope.characterID] or 0
    return { evaluations = { [goal.id] = { task = { state = n >= 3 and "completed" or "active",
        freshness = { state = "known", observedAt = F.clock }, item = { quantity = n } } } } }
end
local holdingIntent = Core.Defaults:Copy(sharedIntent); holdingIntent.conditions.mode = "holding"
local holdingNeed = assert(Needs:Add(holdingIntent))
Equal(holdingNeed.existing, nil, "holding is a different need from craft-times")
Equal(F.Task(holdingNeed.id).state, "active", "inventory is not summed across profession characters")
local expiredEvaluate = function(_, request)
    return { evaluations = { [request.goals[1].id] = { task = { state = "completed",
        freshness = { state = "known", observedAt = F.clock - 10, validUntil = F.clock - 1 }, item = { quantity = 3 } } } } }
end
YiboVault.GoalTargets.Evaluate = expiredEvaluate
task = F.Task(holdingNeed.id, Craft.PROVIDER)
Equal(task.state, "active", "expired inventory evidence cannot complete a crafting product need")
Equal(task.readiness, "unknown", "expired public source evidence stays unknown")
YiboVault.GoalTargets.Evaluate = function(_, request)
    local goal = request.goals[1]; local n = stock[goal.intent.scope.characterID] or 0
    return { evaluations = { [goal.id] = { task = { state = n >= 3 and "completed" or "active",
        freshness = { state = "known", observedAt = F.clock }, item = { quantity = n } } } } }
end
stock.D = 3; Equal(F.Task(holdingNeed.id, Craft.PROVIDER).state, "completed", "one character's inventory completes the product need")
Equal(State(holdingNeed.id), "completed")
YiboVault.GoalTargets.Evaluate = vaultEvaluate
-- Matrix cells: learned-only binding and default intents.
local recipeState = YiboCrafting.Store.GetRecipeState
YiboCrafting.Store.GetRecipeState = function() return "unlearned" end
local cell = Frame()
Craft:Bind(cell, { id = 100, professionID = 197, name = "测试配方", outputItemID = 123 }, "C")
Equal(Actions.bindings[cell], nil, "unlearned matrix cell cannot add")
YiboCrafting.Store.GetRecipeState = function() return "unknown" end
Craft:Bind(cell, { id = 100, professionID = 197, name = "测试配方", outputItemID = 123 }, "C")
Equal(Actions.bindings[cell], nil, "unknown matrix cell cannot add")
YiboCrafting.Store.GetRecipeState = recipeState
Craft:Bind(cell, { id = 100, professionID = 197, name = "测试配方", outputItemID = 123 }, "C")
Equal(Actions.bindings[cell].GetIntent().conditions.executorMode, "character", "learned cell targets chosen character")
Craft:Bind(cell, { id = 100, professionID = 197, name = "测试配方", outputItemID = 123 }, nil, nil, true, true)
Equal(Actions.bindings[cell].GetIntent().conditions.mode, "holding", "product icon creates holding intent")
Equal(Actions.bindings[cell].GetIntent().conditions.executorMode, "any", "product defaults to shared profession scope")
Equal(Actions.bindings[cell].GetIntent().conditions.quantity, 1, "product defaults to one item")
local defaultIntent = Core.Defaults:Copy(Actions.bindings[cell].GetIntent())
local defaultNormalized = assert(Craft:Normalize({ intent = defaultIntent, isNewGoal = true }))
Equal(defaultNormalized.needsConfiguration, true, "new shared product asks for a server scope")
local realmField = defaultNormalized.fields[#defaultNormalized.fields]
Equal(realmField.id, "realmScope", "server scope field offered")
Equal(realmField.default, "realm:" .. Core.Characters:GetCurrent().realm, "server scope defaults to current realm")
defaultIntent.conditions.realmScope = "all"
defaultNormalized = assert(Craft:Normalize({ intent = defaultIntent }))
Equal(defaultNormalized.needsConfiguration, nil, "explicit all-server scope saves")
Equal(defaultNormalized.intent.conditions.realmScope, "all", "shared product persists chosen all-server scope")
defaultIntent.conditions.realmScope = "realm:" .. F.characters[1].realm
defaultNormalized = assert(Craft:Normalize({ intent = defaultIntent }))
Equal(defaultNormalized.needsConfiguration, nil, "single-output product keeps an explicit server scope")
-- One-click add of a shared product: the server scope defaults to the
-- current realm (holding 1), no form.
YiboCrafting.RecipeCatalog.professions[197][101] = { outputItemIDs = { 123 } }
Craft:Bind(cell, { id = 101, professionID = 197, name = "测试配方", outputItemID = 123 }, nil, nil, true, true)
local needsBefore = #Needs:List()
F.configuring = nil
cell.scripts.OnClick(cell, "MiddleButton")
Equal(#Needs:List(), needsBefore, "middle click only opens the menu")
Equal(Menu:IsShown(), true, "middle click opens the item operations menu")
F.MenuClick(F.ADD)
Equal(#Needs:List(), needsBefore + 1, "menu add saves the shared product with defaults")
Equal(F.configuring, nil, "menu add opens no form")
local productNeed = Needs:Lookup(Actions.bindings[cell].GetIntent())
Equal(productNeed and Needs:Get(productNeed.id).intent.conditions.realmScope, "realm:" .. Core.Characters:GetCurrent().realm, "shared product defaults to the current realm")
Equal(Needs:Get(productNeed.id).intent.conditions.quantity .. ":" .. Needs:Get(productNeed.id).intent.conditions.mode, "1:holding", "product default: hold 1")
assert(Needs:Remove(productNeed.id))
Menu:Hide()
Craft:Bind(cell, { id = 100, professionID = 197, name = "测试配方", outputItemID = 123 }, "C")
local castDefault = assert(Craft:Normalize({ intent = Actions.bindings[cell].GetIntent() }))
Equal(castDefault.intent.conditions.quantity, 1, "learned cell defaults to one craft")
Equal(castDefault.intent.scope.characterID, "C", "default craft preserves selected character")
local minAPI = Core.CheckAPIVersion
Core.CheckAPIVersion = function() return false end
local existingRef = Craft.ref; Craft.ref = nil
Equal(Craft:Initialize(), nil, "old Core stops localized source initialization")
Craft.ref, Core.CheckAPIVersion = existingRef, minAPI
local oldLanguage = Core.Locale.previewLanguage
Core.Locale.previewLanguage = "en"
local english = assert(Craft:Normalize({ intent = Actions.bindings[cell].GetIntent() }))
Equal(english.fields[1].label, "Execution scope", "source controls use owner English resources")
Equal(english.title:find("Craft 1", 1, true) ~= nil, true, "English need title formatting")
Core.Locale.previewLanguage = "zh"
local chinese = assert(Craft:Normalize({ intent = Actions.bindings[cell].GetIntent() }))
Equal(chinese.fields[1].label, "执行范围", "source controls use owner Chinese resources")
Core.Locale.previewLanguage = oldLanguage
YiboCrafting.RecipeCatalog.professions[197][102] = { outputItemIDs = { 123, 124 } }
Craft:Bind(cell, { id = 102, professionID = 197, name = "多产物配方" }, nil)
F.configuring = nil
cell.scripts.OnClick(cell, "MiddleButton")
Equal(F.configuring and F.configuring.objectID, 102, "ambiguous product opens Configure immediately")
Actions:Unbind(cell)

-- Builds: only the same concrete equipment instance completes.
F.Register("YiboBuilds")
local equip = { itemID = 555, instanceKey = "instance:A", gems = { { itemID = 123, state = "uninstalled" } } }
YiboBuilds = { NAME = "YiboBuilds", Core = Core, db = {}, Now = function() return F.clock end, Print = function() end,
    HasCompatibleCore = function() return true end,
    EnsureDB = function(self) return self.db end, EnchantCatalog = {}, AccountPage = { IsGoalTargetApplicable = function() return true end },
    Snapshot = { GetCharacter = function() return { slots = { primary = { observedEquipment = { capturedAt = F.clock, slots = { ["1"] = equip } } } } } end } }
F.Localize("YiboBuilds", { "zhCN", "enUS" })
dofile("YiboBuilds/GoalTargets.lua"); local Builds = YiboBuilds.GoalTargets; assert(Builds:Initialize())
local bi = { providerID = Builds.PROVIDER, scope = { characterID = "C" }, conditions = { buildSlot = "primary", slotID = 1, itemID = 555, instanceKey = "instance:A", kind = "gem", enhancementID = 123, socketIndex = 1 } }
local bg = assert(Needs:Add(bi)); Equal(F.Task(bg.id).readiness, "actionable", "owned gem not applied")
equip.gems[1].state = "installed"; Equal(F.Task(bg.id, Builds.PROVIDER).state, "completed"); Equal(State(bg.id), "completed")
bi.conditions.enhancementID = 124; local swapped = assert(Needs:Add(bi)); equip.instanceKey = "instance:B"
local _, swappedEvaluation = F.Task(swapped.id, Builds.PROVIDER)
Equal(swappedEvaluation.invalid, true, "equipment replacement marks the need invalid")
Equal(swappedEvaluation.task.readiness, "unknown", "replaced equipment is not actionable")
Equal(State(swapped.id), "active", "invalid evaluation never completes the need")
bi.conditions.enhancementID, bi.conditions.instanceKey = 125, nil; local unknown = assert(Needs:Add(bi))
Equal(F.Task(unknown.id).readiness, "unknown", "unknown instance not inferred")

-- Currency: maintained money threshold.
F.Register("YiboCurrency")
local balance, balanceState = 3, "known"
YiboCurrency = { NAME = "YiboCurrency", Core = Core, Store = { db = {} },
    GetCatalog = function() return { { id = "money", title = "金币", source = "money" } } end,
    GetValue = function() return { quantity = balance }, balanceState end }
F.Localize("YiboCurrency", { "zhCN", "enUS" })
dofile("YiboCurrency/Common/GoalTargets.lua"); local Currency = YiboCurrency.GoalTargets; assert(Currency:Initialize())
local moneyCell = CreateFrame("Button")
Currency:Bind(moneyCell, "money", "C")
F.configuring = nil
moneyCell.scripts.OnClick(moneyCell, "MiddleButton"); F.MenuClick(F.ADD)
local moneyDefault = Needs:List({ providerID = Currency.PROVIDER })[1]
Equal(F.configuring, nil, "currency menu add opens no form")
Equal(moneyDefault and moneyDefault.intent.conditions.quantity, 10000000, "gold default = next 1,000-gold step")
Equal(moneyDefault.intent.conditions.mode, "once", "currency default mode = reach once")
Menu:Hide(); Actions:Unbind(moneyCell); assert(Needs:Remove(moneyDefault.id))
local catalog = YiboCurrency.GetCatalog
YiboCurrency.GetCatalog = function() return { { id = "c:396", title = "勇气", source = "currency" } } end
local valueFn = YiboCurrency.GetValue
YiboCurrency.GetValue = function() return { quantity = 1200, maxQuantity = 3000 }, "known" end
Equal(Currency:Normalize({ intent = { objectID = "c:396", scope = { characterID = "C" }, conditions = {} } }).fields[1].default, 3000, "currency with a cap defaults to the cap")
YiboCurrency.GetValue = function() return { quantity = 40 }, "known" end
Equal(Currency:Normalize({ intent = { objectID = "c:396", scope = { characterID = "C" }, conditions = {} } }).fields[1].default, 41, "uncapped currency defaults to one more")
YiboCurrency.GetCatalog, YiboCurrency.GetValue = catalog, valueFn
local money = assert(Needs:Add({ providerID = Currency.PROVIDER, objectID = "money", scope = { characterID = "C" }, conditions = { quantity = 5, mode = "maintain" } }))
Equal(F.Task(money.id).readiness, "actionable"); balanceState = "stale"; balance = 10
Equal(F.Task(money.id, Currency.PROVIDER).readiness, "unknown", "stale money cannot satisfy")
balanceState = "known"; Equal(F.Task(money.id, Currency.PROVIDER).state, "completed"); Equal(State(money.id), "active", "maintain need stays active")
balance = 2; Equal(F.Task(money.id, Currency.PROVIDER).state, "active", "money falls below maintained threshold")

-- Legendary: projection is not completion evidence.
F.Register("YiboLegendary")
local legendaryState = { status = "completed", acquired = true, evidence = { source = "projection", updatedAt = F.clock } }
YiboLegendary = { NAME = "YiboLegendary", Core = Core, db = { byCharacter = { C = { snapshot = { targets = { cloak = legendaryState } } } } },
    GetTimestamp = function() return F.clock end, Catalog = { GetTarget = function(_, id) if id == "cloak" then return { id = id, title = "披风" } end end } }
F.Localize("YiboLegendary", { "Interface" })
dofile("YiboLegendary/Mists/Weekly.lua")
dofile("YiboLegendary/GoalTargets.lua"); local Legendary = YiboLegendary.GoalTargets; assert(Legendary:Initialize())
local legendaryCell, legendaryClicks = CreateFrame("Button"), 0
Legendary:Bind(legendaryCell, "cloak", "C", function() legendaryClicks = legendaryClicks + 1 end)
legendaryCell.scripts.OnClick(legendaryCell, "MiddleButton"); F.MenuClick(F.ADD)
local lg = assert(Needs:Lookup({ providerID = Legendary.PROVIDER, objectID = "cloak", scope = { characterID = "C" } }), "legendary added via the menu")
Equal(legendaryClicks, 0, "menu add preserves original click")
legendaryCell.scripts.OnClick(legendaryCell, "MiddleButton")
Equal(F.HasRow(F.VIEW), true, "second gesture offers view")
F.MenuClick(F.VIEW); Equal(F.located, lg.id, "view locates the legendary need")
legendaryCell.scripts.OnClick(legendaryCell, "LeftButton"); Equal(legendaryClicks, 1, "plain left keeps the original operation")
Actions:Unbind(legendaryCell)
Equal(F.Task(lg.id).readiness, "unknown", "projection is not completion evidence")
legendaryState.evidence.source = "real"; Equal(F.Task(lg.id, Legendary.PROVIDER).state, "completed"); Equal(State(lg.id), "completed")

-- Mail: an unobserved mailbox is not empty.
F.Register("YiboMail", 15)
local mailKnown = false
YiboMail = { NAME = "YiboMail", Core = Core, db = {}, REQUIRED_CORE_API = 15, Now = function() return F.clock end, Print = function() end, ActionTodo = {
    Metadata = function() return { revision = 1 } end, Query = function() return { coverage = { C = { state = mailKnown and "known-empty" or "not-yet-scanned" } }, data = { tasks = {} } } end } }
F.Localize("YiboMail", { "zh", "en" })
dofile("YiboMail/GoalTargets.lua"); local Mail = YiboMail.GoalTargets; assert(Mail:Initialize())
local mg = assert(Needs:Add(Mail:Intent("view-mailbox", "C")))
Equal(F.Task(mg.id).readiness, "unknown", "unobserved mailbox is not empty")
mailKnown = true; Equal(F.Task(mg.id, Mail.PROVIDER).state, "completed"); Equal(State(mg.id), "completed")

-- Vault Items resolver: personal explicit scopes need lightweight identity only.
local previousItems, oldGet, oldAll = YiboVault.Items, Core.Characters.Get, Core.Characters.GetAll
local identityReads = 0
Core.Characters.Get = function(self, id, options) Equal(options.identityOnly, true); identityReads = identityReads + 1; return oldGet(self, id) end
Core.Characters.GetAll = function() error("must not enumerate full character domains") end
dofile("YiboVault/Items.lua")
local resolved = YiboVault.Items._ResolveCharacters({ mode = "characters", characterIDs = { "C", "D", "C" } }, true)
Equal(#resolved, 2); Equal(identityReads, 2, "explicit duplicate IDs read once")
Core.Characters.Get, Core.Characters.GetAll, YiboVault.Items = oldGet, oldAll, previousItems
F.Done("GoalSourcesSpec")
