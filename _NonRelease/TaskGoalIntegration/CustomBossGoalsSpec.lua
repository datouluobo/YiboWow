-- AltoBoss custom NPC boss needs against the TaskHub 1.0 needs store.
-- Reuses BossGoalsSpec as the fixture, then loads the actual AltoBoss Core
-- custom-NPC CRUD / kill rules. Checks counted here exclude the fixture's.
-- Run from workspace root with Lua 5.1: lua _NonRelease/TaskGoalIntegration/CustomBossGoalsSpec.lua
dofile("_NonRelease/TaskGoalIntegration/BossGoalsSpec.lua")
local Core, Hub = YiboCore, YiboTaskHub
local Needs, Actions, Menu = Hub.Needs, Core.BusinessItemActions, Core.ItemActionsMenu
local checks = 0
local function Equal(a, b, label) checks = checks + 1; if a ~= b then error(label .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2) end end
local clock = GetServerTime()
GetServerTime = function() return clock end
C_Timer = nil
UnitName = function() return "星河" end
GetRealmName = function() return "甲" end
UnitLevel = function() return 90 end
UnitClass = function() return "法师", "MAGE" end
wipe = function(t) for k in pairs(t) do t[k] = nil end end
dofile("YiboAltoBoss/Common/CustomTargets.lua")
dofile("YiboAltoBoss/Mists/Core.lua")
YAB.PersistDB()
assert(YAB.PlannedTargets:Initialize())
local Source = YAB.GoalTargets
local function Task(id, invalidate)
    if invalidate then Needs:InvalidateSource(Source.PROVIDER) end
    Needs:Evaluate()
    local evaluation = Needs:GetEvaluation(id)
    return evaluation and evaluation.task, evaluation
end
local function MenuClick(text)
    local row = assert(Menu:FindRow(text, 1), "menu row: " .. text)
    row.scripts.OnClick(row)
end
local ADD, VIEW = Core:Text("ITEM_ACTIONS.ADD_TO_ACTION_CENTER"), Core:Text("ITEM_ACTIONS.VIEW_IN_ACTION_CENTER")

Equal(YAB.TargetCatalog:Get("custom:999001"), nil, "custom target initially absent")
assert(YAB.AddCustomTarget(999001, "测试稀有"))
local entry = assert(YAB.TargetCatalog:Get("custom:999001"))
Equal(entry.kind, "custom", "custom NPC appears in public catalog")
Equal(entry.reset, "respawn", "custom retains owner reset rule")
local target = { catalogID = entry.id, scope = "all", encounterIDs = {} }
local intent = { providerID = Source.PROVIDER, objectID = entry.id, targetType = "boss", scope = { mode = "character", characterID = "A" },
    conditions = target, repeatPolicy = "recurring" }
local cell, clicks = CreateFrame("Button"), 0
Source:Bind(cell, "星河-甲", target, function() clicks = clicks + 1; YAB.ToggleBossKill("星河-甲", entry.bossKey) end)
assert(Actions:SetOptions({ mode = "middle" }))
cell.scripts.OnClick(cell, "MiddleButton")
Equal(Needs:Lookup(intent), nil, "middle click only opens the item operations menu")
MenuClick(ADD)
local need = assert(Needs:Lookup(intent), "menu adds the custom boss need")
Equal(Task(need.id).readiness, "actionable", "custom need evaluates actionable")
Equal(clicks, 0, "adding preserves original business action")
local config = YAB.PlannedTargets:Configuration({ "A" })
Equal(config ~= nil and config.targets.A ~= nil, true, "task.boss-targets projection accepts custom kind")
cell.scripts.OnClick(cell, "MiddleButton")
Equal(Needs:Lookup(intent) ~= nil, true, "second middle click keeps the need")
Equal(Menu:FindRow(VIEW, 1) ~= nil, true, "second middle click offers view")
Menu:Hide()
assert(Needs:Remove(need.id))
Equal(Needs:Lookup(intent), nil, "removal happens in the store")
assert(Actions:SetOptions({ mode = "ctrlLeft" }))
IsControlKeyDown = function() return true end
cell.scripts.OnClick(cell, "LeftButton")
MenuClick(ADD)
need = assert(Needs:Lookup(intent), "Ctrl+left menu adds the custom need")
Equal(clicks, 0, "Ctrl-left consumes only the menu action")
IsControlKeyDown = function() return false end
cell.scripts.OnClick(cell, "LeftButton")
Equal(clicks, 1, "plain left retains original mark operation")
local task = Task(need.id, true)
Equal(task.state, "completed", "actual manual kill completes the custom need's cycle")
Equal(Needs:Get(need.id).state, "active", "recurring custom need stays active")
local info = assert(YAB.GetKillInfo("星河-甲", entry.bossKey))
Equal(info.expiresAt, clock + 86400, "actual owner supplies 24-hour expiry")
Equal(task.freshness.validUntil, info.expiresAt, "evaluation uses owner expiry")
local other = assert(Needs:Add({ providerID = Source.PROVIDER, objectID = entry.id, targetType = "boss",
    scope = { mode = "character", characterID = "B" }, conditions = target, repeatPolicy = "recurring" }))
Equal(Task(other.id).readiness, "actionable", "kill does not leak across characters")
clock = info.expiresAt + 1
Equal(Task(need.id, true).readiness, "actionable", "custom recurring need returns after source expiry")
assert(YAB.UpdateCustomTargetName(999001, "重命名稀有"))
YAB.NotifyCorePageChanged()
Equal(YAB.TargetCatalog:Get(entry.id).name, "重命名稀有", "rename refreshes source catalog")
Equal(Task(need.id, true).title, "重命名稀有", "renamed custom need refreshes its evaluation")
-- once needs use the same owner completion evidence and move to completed.
local onceIntent = Core.Defaults:Copy(intent); onceIntent.repeatPolicy = "once"
local once = assert(Needs:Add(onceIntent))
Equal(once.id ~= need.id, true, "once is a separate need")
cell.scripts.OnClick(cell, "LeftButton")
Task(once.id, true)
Equal(Needs:Get(once.id).state, "completed", "once custom need completes")
clock = clock + 86401
Task(once.id, true)
Equal(Needs:Get(once.id).state, "completed", "once need stays completed after expiry")
assert(YAB.RemoveCustomTarget(999001))
Equal(YAB.TargetCatalog:Get(entry.id), nil, "removal refreshes source catalog")
local _, evaluation = Task(need.id, true)
Equal(evaluation.task, nil, "removed NPC leaves the saved need unverified")
Equal(Needs:Get(need.id).state, "active", "NPC removal preserves the player's need")
Actions:Unbind(cell)
print("CustomBossGoalsSpec: " .. checks .. " checks passed")
