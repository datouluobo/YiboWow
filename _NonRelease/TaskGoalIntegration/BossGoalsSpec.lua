-- AltoBoss boss needs against the TaskHub 1.0 needs store (Mists).
-- Real AltoBoss catalog / PlannedTargets / GoalTargets (action.targets) with
-- controlled Encounter Journal, saved-instance and quest-flag inputs; real
-- TaskHub Needs and the task.boss-targets v1 projection that AltoBoss reads
-- back for its automatic display.
-- Run from workspace root with Lua 5.1: lua _NonRelease/TaskGoalIntegration/BossGoalsSpec.lua
local F = dofile("_NonRelease/TaskGoalIntegration/Fixture.lua")
local Core, Hub, Needs, Actions, Menu, Equal = F.Core, F.Hub, F.Needs, F.Actions, F.Menu, F.Equal
local now = F.clock
F.characters = { { id = "A", name = "星河", realm = "甲", level = 90 }, { id = "B", name = "星河", realm = "乙", level = 90 },
    { id = "C", name = "暮光", realm = "甲", level = 90 }, { id = "D", name = "新角色", realm = "甲", level = 20 } }
F.currentID = "A"
Core.Characters.ResolveLegacyKey = function(_, key) return ({ ["星河-甲"] = "A", ["星河-乙"] = "B", ["暮光-甲"] = "C", ["新角色-甲"] = "D" })[key] end
local weekly = now + 5000
local daily = now + 3000
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return weekly - now end }
GetQuestResetTime = function() return daily - now end
local flags = {}
C_QuestLog = { IsQuestFlaggedCompleted = function(id) return flags[id] == true end }
local saved = {}
GetNumSavedInstances = function() return #saved end
GetSavedInstanceInfo = function(index)
    local item = saved[index]
    return item.name, 999, item.reset or weekly - now, item.difficultyID, true, item.extended, 0, true, 10, item.difficultyName or "10人普通", 2, 0, false, item.mapID
end
GetSavedInstanceEncounterInfo = function(index, i)
    local boss = saved[index].bosses[i]
    if boss then return boss.name, 0, boss.killed, false end
end
GetDifficultyInfo = function(id) return ({ [1] = "普通", [3] = "10人普通", [4] = "25人普通", [5] = "10人英雄" })[id] end
local selectedInstance, selectedDifficulty = 777, 4
EJ_GetNumTiers = function() return 1 end
EJ_GetCurrentTier = function() return 1 end
EJ_SelectTier = function() end
EJ_GetTierInfo = function() return "巫妖王之怒" end
EJ_GetInstanceByIndex = function(i, raid) if i == 1 and raid then return 123 end end
EJ_GetInstanceInfo = function() return "冰冠堡垒", nil, nil, nil, nil, nil, 99999, nil, true, 9631 end
EJ_SelectInstance = function(id) selectedInstance = id end
EJ_GetCurrentInstance = function() return selectedInstance end
EJ_SetDifficulty = function(id) selectedDifficulty = id end
EJ_GetDifficulty = function() return selectedDifficulty end
EJ_IsValidInstanceDifficulty = function(id) return id == 3 or id == 4 or id == 5 end
EJ_GetEncounterInfoByIndex = function(i)
    if i <= 2 then return ({ "玛洛加尔领主", "巫妖王" })[i], "description", 10000 + i, 0, nil, 123, 900 + i end
end
GetRealZoneText = function(mapID) if mapID == 9631 then return "冰冠堡垒" end end
YAB = {
    GetCurrentCharKey = function() return "星河-甲" end,
    GetCurrentRealm = function() return "甲" end,
    PersistDB = function() end,
    NotifyCorePageChanged = function() if YAB.PlannedTargets then YAB.PlannedTargets:ScheduleChange() end end,
    GetAllBossList = function() return { { key = "galleon", name = "炮舰" }, { key = "sha_of_anger", name = "怒之煞" },
        { key = "ordos", name = "斡耳朵斯" }, { key = "celestials", name = "四天神" }, { key = "nalak", name = "纳拉克" }, { key = "oondasta", name = "乌达斯塔" } } end,
    GetBossList = function() return { { key = "sha_of_anger", name = "怒之煞" } } end,
    GetAccountCharacterKeys = function()
        local keys = {}; for key in pairs(YiboAltoBossDB.knownChars) do keys[#keys + 1] = key end; return keys
    end,
}
YiboAltoBossDB = { settings = { lockoutColumns = {} }, knownChars = { ["星河-甲"] = {}, ["星河-乙"] = {}, ["暮光-甲"] = {}, ["新角色-甲"] = {} },
    characters = { ["星河-甲"] = {}, ["星河-乙"] = {}, ["暮光-甲"] = {}, ["新角色-甲"] = {} } }
dofile("YiboAltoBoss/Common/Locale.lua")
dofile("YiboCore/_NonRelease/Tests/LoadCalendar.lua")
dofile("YiboAltoBoss/Mists/HolidayBoss.lua")
dofile("YiboAltoBoss/Common/LockoutLocale.lua")
dofile("YiboAltoBoss/Mists/DungeonBossCatalog.lua")
dofile("YiboAltoBoss/Mists/DungeonRuns.lua")
dofile("YiboAltoBoss/Common/InstanceProgress.lua")
dofile("YiboAltoBoss/Mists/InstanceLockouts.lua")
dofile("YiboAltoBoss/Mists/RaidCatalog.lua")
dofile("YiboAltoBoss/Mists/TargetCatalogRuntime.lua")
dofile("YiboAltoBoss/Mists/TargetCatalog.lua")
dofile("YiboAltoBoss/Mists/PlannedTargets.lua")
dofile("YiboAltoBoss/Mists/RaidProgress.lua")
dofile("YiboAltoBoss/Mists/RaidEvents.lua")
dofile("YiboAltoBoss/Mists/GoalTargets.lua")
dofile("YiboAltoBoss/Mists/TargetProjection.lua")
F.Register("YiboAltoBoss", 13)
local Plans, Source = YAB.PlannedTargets, YAB.GoalTargets
local originalAPI = Core.API_VERSION
Core.API_VERSION = 10; Equal(Plans:Initialize(), nil, "low API stops optional integration"); Core.API_VERSION = originalAPI
assert(Plans:Initialize())
F.FlushTimers()
Equal(Source.ref ~= nil, true, "AltoBoss registers its action.targets source")
Equal(#Needs:List(), 0, "source registration does not create needs")

local function Boss() return { catalogID = "world:galleon", scope = "all" } end
local function Dungeon(encounters, difficulty) return { catalogID = "journal:123", difficultyID = difficulty or 3, scope = "boss", encounterIDs = encounters or { 901 } } end
local function Intent(id, conditions, policy)
    return { providerID = Source.PROVIDER, objectID = conditions.catalogID, targetType = "boss", scope = { mode = "character", characterID = id },
        conditions = conditions, repeatPolicy = policy or "recurring" }
end
-- Add through the real cell binding and the Core menu.
assert(Actions:SetOptions({ mode = "middle" }))
local cell, clicks = CreateFrame("Button"), 0
Source:Bind(cell, "星河-甲", Boss(), function() clicks = clicks + 1 end)
cell.scripts.OnClick(cell, "MiddleButton")
Equal(Menu:IsShown(), true, "boss cell gesture opens the item menu")
Equal(#Needs:List(), 0, "gesture alone adds nothing")
F.MenuClick(F.ADD)
local galleon = assert(Needs:Lookup(Intent("A", Boss())), "menu adds the world boss need")
Equal(Needs:Get(galleon.id).intent.targetType, "boss", "boss need normalized by AltoBoss")
Equal(clicks, 0, "adding preserves the original cell action")
cell.scripts.OnClick(cell, "MiddleButton")
Equal(#Needs:List(), 1, "second gesture keeps the need")
F.MenuClick(F.VIEW); Equal(F.located, galleon.id, "added boss offers view / Locate")
cell.scripts.OnClick(cell, "LeftButton"); Equal(clicks, 1, "plain left keeps the original mark operation")
F.FlushTimers()
Equal(cell.yiboGoalMarkerH.shown, true, "LookupItems marks the boss cell")
Actions:Unbind(cell)
-- Dungeon need: duplicate encounter IDs collapse; invalid input is refused.
local dungeon = assert(Needs:Add(Intent("A", Dungeon({ 901, 901 }))))
Equal(#Needs:Get(dungeon.id).intent.conditions.encounterIDs, 1, "duplicate encounter IDs collapse")
Equal(Needs:Add(Intent("A", Dungeon({ 901 }))).existing, true, "normalized duplicate dungeon need")
local journal = Needs:Add(Intent("A", Dungeon({ 10001 })))
Equal(journal.needsConfiguration, true, "journal ID as encounter ID needs configuration")
local difficulty = Needs:Add(Intent("A", Dungeon({ 901 }, 1)))
Equal(difficulty.needsConfiguration, true, "untrackable difficulty needs configuration")
Equal(#Needs:List(), 2, "refused intents store nothing")
-- One-click add: an instance cell without a difficulty gets the source
-- default (first trackable difficulty); a menu add needs no form.
local instanceDefault = Needs:Add(Intent("A", { catalogID = "journal:123", scope = "all" }))
Equal(instanceDefault.needsConfiguration, nil, "instance without difficulty is added with the default difficulty")
Equal(Needs:Get(instanceDefault.id).intent.conditions.difficultyID, 3, "default difficulty = first trackable")
assert(Needs:Remove(instanceDefault.id))
local spec = Source:Normalize({ intent = Intent("A", { catalogID = "journal:123", scope = "all" }) })
for _, field in ipairs(spec.fields) do
    if field.id == "difficultyID" or field.id == "scope" or field.id == "repeatPolicy" then Equal(field.default ~= nil, true, "boss field " .. field.id .. " has a default") end
end
F.configuring = nil
Needs:Configure(Intent("A", { catalogID = "journal:123", scope = "all" }))
Equal(F.configuring and F.configuring.objectID, "journal:123", "Configure forwards the boss intent")
-- Evaluation.
Plans:Observe()
Equal(F.Task(galleon.id).readiness, "actionable", "world boss evaluates actionable")
Equal(F.Task(dungeon.id).temporal.kind, "weekly", "raid instance need uses the weekly cycle")
-- task.boss-targets: AltoBoss automatic display reads the same needs.
assert(Needs:Add(Intent("B", Boss()))); assert(Needs:Add(Intent("B", Dungeon({ 901 }))))
Equal(#Needs:List(), 4)
local config = Plans:Configuration({ "A", "B" })
Equal(config ~= nil and #config.targets.A, 2, "public automatic display reads the same needs")
Equal(#config.targets.B, 2)
Equal(Plans:IsPlanned("星河-甲", "galleon"), true, "planned boss marked for its character")
Equal(Plans:IsPlanned("暮光-甲", "galleon"), false, "unplanned character does not inherit another character's need")
assert(Needs:Pause(galleon.id))
local paused = false
for _, target in ipairs(Plans:Configuration({ "A" }).targets.A) do if target.id == galleon.id then paused = target.active == false end end
Equal(paused, true, "pause updates the shared projection")
Equal(Plans:IsPlanned("星河-甲", "galleon"), false, "paused need is not planned")
assert(Needs:Resume(galleon.id))
-- Source observation notifies Needs; recurring completion keeps the need.
local targetChanges = 0
Core.Events:Register("BUSINESS_CONTRACT_CHANGED", "goal-sync-spec", function(_, descriptor)
    if descriptor.name == "action.targets" and descriptor.providerID == Source.PROVIDER then targetChanges = targetChanges + 1 end
end)
Needs:Evaluate()
flags[32098] = true; Plans:Observe(); F.FlushTimers()
Equal(targetChanges > 0, true, "boss observation notifies the action.targets source")
Equal(Needs.cache[Source.PROVIDER], nil, "notification invalidates the Needs cache")
local task = F.Task(galleon.id)
Equal(task.state, "completed", "source completion evaluated")
Equal(task.temporal.cycleKey ~= nil, true, "completion bound to the weekly cycle")
Equal(Needs:Get(galleon.id).state, "active", "recurring boss need stays active")
-- once and recurring for the same boss are separate needs.
local once = assert(Needs:Add(Intent("D", Boss(), "once")))
local recurringD = assert(Needs:Add(Intent("D", Boss(), "recurring")))
Equal(once.id ~= recurringD.id, true, "once and recurring boss needs stay separate")
Equal(Needs:Get(once.id).intent.repeatPolicy, "once")
-- Removing the source keeps the player's needs.
local count = #Needs:List()
Plans:Shutdown()
Equal(Core.Contracts:List("action.targets", { major = 1 })[1], nil, "source unregister cleanup")
Equal(#Needs:List(), count, "source removal retains needs")
local _, evaluation = F.Task(galleon.id, Source.PROVIDER)
Equal(evaluation.unavailable, true, "missing source leaves the need unverified")
assert(Plans:Initialize()); F.FlushTimers()
Equal(F.Task(galleon.id, Source.PROVIDER) ~= nil, true, "late source resumes evaluation")
F.Done("BossGoalsSpec")
