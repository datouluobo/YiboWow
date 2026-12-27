-- From workspace root: lua _NonRelease/TaskGoalIntegration/LegendaryWeeklySpec.lua
local F = dofile("_NonRelease/TaskGoalIntegration/Fixture.lua")
local core, eq = F.Core, F.Equal
local reset, inventory, saved = 105000, {}, {}
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return reset - F.clock end }
GetItemCount = function(id) return inventory[id] or 0 end
GetInstanceInfo = function() return "World", "none" end
GetNumSavedInstances = function() return #saved end
GetSavedInstanceInfo = function(i)
    local row = saved[i]
    return "raid", i, row.reset or reset - F.clock, row.mode, true, false, 0, true, 25, "raid", #row, 0, false, row.map
end
GetSavedInstanceEncounterInfo = function(i, j)
    local b = saved[i][j]
    if b then return b[1], 0, b[2], false end
end
F.characters[1].level, F.characters[1].class = 90, "WARRIOR"
F.characters[2].level, F.characters[2].class = 90, "PALADIN"
core.Characters.ResolveLegacyKey = function(_, key) return key end
F.Register("YiboLegendary")
dofile("YiboLegendary/Bootstrap.lua")
local a = YiboLegendary
a.Core, a.db = core, { byCharacter = {}, settings = {} }
F.Localize(a.NAME, { "Interface" })
a.Data = { definitions = {}, BuildSnapshot = function() return { completed = true } end }
for _, file in ipairs({ "Catalog", "Model", "Mists/Weekly", "GoalTargets", "UI" }) do dofile("YiboLegendary/" .. file .. ".lua") end
local w = a.Weekly
local function scan(id, items)
    inventory = items
    local store = a.db.byCharacter[id] or {}
    a.db.byCharacter[id] = store
    store.snapshot = a.Model:BuildSnapshot(core.Characters:Get(id), store)
    if w.ready then w:Refresh(id) end
    return store
end
local c = scan("C", { [32837] = 2 })
local d = scan("D", { [18564] = 1 })
local function state(id, target) return w:State(a.db.byCharacter[id].snapshot, target or "THUNDERFURY") end
w:Initialize()
eq(state("C").weekly, "UNKNOWN", "missing provider")
eq(state("D").nextAction:find(a.Catalog:GetTarget("THUNDERFURY").nodes[1].boss, 1, true) ~= nil, true)
eq(state("D", "WARGLAIVES").status, "ineligible")
eq(state("C", "WARGLAIVES").acquired, false, "duplicate main hands")
eq(state("C", "WARGLAIVES").progressText, a:T("WEEK.OFF"))
eq(state("C", "SHADOWMOURNE").weekly, "PREREQ")
F.Register("YiboAltoBoss", 13)
local bad = assert(core.Contracts:Register("YiboAltoBoss", { kind="service", name="boss.raid-evidence", providerID="YiboAltoBoss:old",
    version={ major=2, minor=0 }, methods={ Query=function() error("incompatible") end } }))
F.FlushTimers(); eq(state("C").weekly, "UNKNOWN", "major mismatch")
core.Contracts:Unregister("YiboAltoBoss", bad)
YAB = { GetCurrentCharKey=function() return F.currentID end, GetAllBossList=function() return {} end }
YiboAltoBossDB = { knownChars={ C={}, D={} }, characters={ C={}, D={} }, settings={} }
local create, lockoutFrame = CreateFrame
CreateFrame = function(...)
    local frame = create(...)
    function frame:RegisterEvent(event) if event == "UPDATE_INSTANCE_INFO" then lockoutFrame = self end end
    return frame
end
for _, file in ipairs({ "Common/Locale", "Common/LockoutLocale", "Mists/InstanceLockouts", "Mists/RaidCatalog",
    "Mists/TargetCatalogRuntime", "Mists/TargetCatalog", "Mists/PlannedTargets", "Mists/RaidProgress" }) do
    dofile("YiboAltoBoss/" .. file .. ".lua")
end
CreateFrame = create
local function serverScan()
    lockoutFrame:GetScript("OnEvent")(lockoutFrame, "UPDATE_INSTANCE_INFO")
    F.FlushTimers()
end
-- Journal-only raids have per-difficulty coverage, not an inferred loot rule.
EJ_GetNumTiers = function() return 1 end
EJ_SelectTier = function() end
EJ_GetInstanceByIndex = function(i, raid) if raid then return ({720, 967})[i] end end
EJ_GetInstanceInfo = function(id) return "Raid" .. id, nil, nil, nil, nil, nil, nil, nil, true, id end
EJ_SelectInstance, EJ_SetDifficulty = function() end, function() end
EJ_IsValidInstanceDifficulty = function(id) return id >= 3 and id <= 6 end
EJ_GetEncounterInfoByIndex = function(i, map)
    if i <= (map == 720 and 7 or 8) then return "Boss" .. map .. "-" .. i, nil, map * 100 + i end
end
local plans = YAB.PlannedTargets
assert(plans:Initialize()); assert(plans:Initialize()); F.FlushTimers()
local ref = assert(core.Contracts:Resolve("boss.raid-evidence", { major=1 }))
local function refresh() YAB.RefreshInstanceLockouts(); F.FlushTimers() end
refresh(); eq(state("C").weekly, "UNKNOWN", "unconfirmed empty list")
eq(state("C").nextAction:match("[^\n]+ · (.+)"), a:T("WEEK.WHY_SCAN"))
serverScan()
eq(state("C").weekly, "OPEN", "same empty list confirmed via server event")
eq(state("C", "WARGLAIVES").weekly, "OPEN")
eq(state("D").weekly, "UNKNOWN")
F.currentID = "D"; serverScan()
eq(state("D", "VALANYR").weekly, "OPEN")
local firstReset = reset
reset = reset + 604800
YAB.RaidProgress:Notify("D"); F.FlushTimers()
eq(state("D", "VALANYR").weekly, "UNKNOWN", "complete previous week")
eq(state("D", "VALANYR").nextAction:match("[^\n]+"), a:T("WEEK.WHY_STALE"))
reset = firstReset
refresh()
F.currentID = "C"
refresh(); eq(state("C").weekly, "UNKNOWN", "local read cannot renew coverage")
saved = { { mode=9 } }; serverScan(); eq(state("C").weekly, "UNKNOWN", "missing map")
saved = { { map=409, mode=4 } }; serverScan(); eq(state("C").weekly, "UNKNOWN", "different difficulty")
eq(state("C").nextAction:match("[^\n]+ · (.+)"), a:T("WEEK.WHY_MODE"))
saved = { { map=409, mode=9, {"Majordomo Executus", true} } }; serverScan()
eq(state("C").weekly, "UNKNOWN", "one saved boss does not clear the others")
eq(state("C").nextAction:match("[^\n]+ · (.+)"), a:T("WEEK.WHY_BOSS"))
eq(state("C", "WARGLAIVES").weekly, "OPEN", "unrelated saved raid")
saved = { { map=564, mode=4, {"Illidan Stormrage", true} } }; serverScan()
eq(state("C", "WARGLAIVES").weekly, "USED", "TBC catalog alias 4 -> 176")
local legacy = YiboAltoBossDB.knownChars.C
YiboAltoBossDB.knownChars.C = nil
saved = {}; serverScan()
eq(state("C").weekly, "UNKNOWN", "no character mapping")
eq(state("C").nextAction:match("[^\n]+ · (.+)"), a:T("WEEK.WHY_CHARACTER"))
YiboAltoBossDB.knownChars.C = legacy
local mc = { map=409, mode=9, {"Garr", true}, {"Baron Geddon", false}, {"Ragnaros", false} }
saved = { mc, { map=580, mode=176, {"Kalecgos", false} }, { map=564, mode=176, {"Illidan Stormrage", true} } }
refresh()
eq(state("C").weekly, "PARTIAL")
eq(state("C", "SORIDAL").weekly, "UNKNOWN", "partial SW sample")
eq(state("C", "WARGLAIVES").weekly, "USED")
eq(state("C", "SULFURAS").weekly, "OPEN")
eq(state("D").weekly, "UNKNOWN", "character isolation")
local request = { characterID="C", raids={{ mapID=409, difficultyID=9, encounterIDs={"raid:409:geddon"} }} }
local function query() return assert(core.Contracts:Call(a.NAME, ref, "Query", request)).raids[1].bosses[1] end
local b = query(); eq(b.state, "open"); b.state = "killed"; eq(query().state, "open", "copy")
scan("C", { [18563]=1, [32838]=1, [17193]=1 })
eq(state("C").weekly, "OPEN"); eq(#c.snapshot.targets.THUNDERFURY.currentNodeIds, 1)
eq(state("C").nextAction:find(a.Catalog:GetTarget("THUNDERFURY").nodes[1].boss, 1, true), nil)
eq(state("C", "WARGLAIVES").acquired, true)
eq(state("C", "SULFURAS").weekly, "OPEN", "hammer without eye")
assert(a.Model:SetTestProjection("C", "THUNDERFURY", "BINDING_RIGHT"))
local projected = w:State(a.Model:BuildSnapshot(F.characters[1], c), "THUNDERFURY")
eq(projected.weekly, "UNKNOWN", "test projection never borrows real readiness")
eq(projected.nextAction:find(a.Catalog:GetTarget("THUNDERFURY").nodes[2].boss, 1, true), nil)
assert(a.Model:SetTestProjection("C", "THUNDERFURY", "CLEAR"))
local manual = { completed=true, cycleKey=plans:Period("weekly"), observedAt=F.clock, validUntil=reset, source="manual" }
YiboAltoBossDB.characters.C.raidProgress = { ["409:9"]={ automatic={}, manual={ ["raid:409:geddon"]=manual } } }
YAB.RaidProgress:Notify("C"); F.FlushTimers(); eq(state("C").weekly, "USED"); eq(query().source, "manual")
manual.completed = false; YAB.RaidProgress:Notify("C"); F.FlushTimers(); eq(state("C").weekly, "OPEN", "revocation")
local previous = C_DateAndTime
C_DateAndTime = nil; w:Refresh(); eq(state("C").weekly, "UNKNOWN", "missing reset clock")
C_DateAndTime = previous
mc[2][2] = nil; refresh(); eq(state("C").weekly, "UNKNOWN", "nil is not false")
mc[2][2], mc.reset = false, 10; refresh(); eq(state("C").weekly, "OPEN")
F.clock = F.clock + 10; eq(state("C").weekly, "UNKNOWN", "expiry before notification")
mc.reset = nil; mc.mode = 4; refresh(); eq(state("C").weekly, "UNKNOWN", "wrong difficulty")
mc.mode = 9; refresh(); assert(YAB.RaidProgress:Observe("C", 409, 9, "raid:409:geddon")); F.FlushTimers()
eq(state("C").weekly, "USED", "event supersedes open")
eq(state("C").acquired, false, "kill is not loot")
local goal = { id="goal", intent={ objectID="THUNDERFURY", scope={characterID="C"} } }
local task = a.GoalTargets:Evaluate({goals={goal}}).evaluations.goal.task
eq(task.readiness, "blocked"); eq(task.state, "active")
F.currentID = "D"
local uld = { map=603, mode=4 }
for i, boss in ipairs(YAB.RaidCatalog[603].encounters) do uld[i] = { core.Locale:Get("YiboAltoBoss", boss.nameKey), i ~= 2 } end
saved = { uld, mc }; refresh()
eq(state("D", "VALANYR").weekly, "PARTIAL")
eq(state("D", "VALANYR").nextAction:find(uld[2][1], 1, true) ~= nil, true)
eq(state("D", "VALANYR").nextAction:find(uld[1][1], 1, true), nil)
eq(state("D").weekly, "USED", "only Garr missing")
scan("D", { [45038]=30 }); eq(state("D", "VALANYR").weekly, "NEXT")
F.clock, reset = reset, reset + 604800
w:Refresh(); eq(state("D").weekly, "UNKNOWN"); eq(state("C").weekly, "UNKNOWN", "past cycle")
scan("C", { [18564]=1, [17204]=1 }); eq(state("C").weekly, nil); eq(state("C", "SULFURAS").weekly, "COMBINE")
scan("C", { [19019]=1, [34334]=1 }); eq(state("C").acquired, true); eq(state("C", "SORIDAL").acquired, true)
refresh(); eq(state("D").weekly, "USED")
plans:Shutdown(); F.FlushTimers(); eq(state("D").weekly, "UNKNOWN", "unregistered")
assert(plans:Initialize()); F.FlushTimers(); eq(state("D").weekly, "USED", "late registration")
scan("D", { [50274] = 2 })
saved = { { map=631, mode=6, {"The Lich King", false} } }; refresh()
local shards = state("D", "SHADOWMOURNE")
eq(shards.weekly, "UNKNOWN", "unverified shared loot")
eq(shards.nextAction:find(a:T("WEEK.MODE6") .. " · " .. a:T("WEEK.LEFT", ""), 1, true) ~= nil, true)
for _, test in ipairs({ {"F", "ROGUE", 967, "FANGS"}, {"U", "MAGE", 720, "DRAGONWRATH"} }) do
    F.currentID = test[1]
    local char = test[1] == "F" and F.characters[3] or F.characters[4]
    char.class, char.level = test[2], 90
    YiboAltoBossDB.knownChars[char.id] = {}
    scan(char.id, {})
    local name = "Boss" .. test[3] .. "-1"
    saved = { { map=test[3], mode=3, {name, false} } }; refresh()
    local result = state(char.id, test[4])
    eq(result.weekly, "UNKNOWN", "journal cannot prove quest eligibility")
    eq(result.nextAction:find(a:T("WEEK.LEFT", name), 1, true) ~= nil, true, test[4])
end
core.AccountView.GetVisibleCharacters = function() return { F.characters[1] } end
core.Events:FireIsolated("ACCOUNT_VIEW_CHARACTERS_CHANGED", {}); F.FlushTimers(); eq(w.cache.D, nil)
eq(d.snapshot.targets.THUNDERFURY.weekly, nil, "derived data not persisted")
F.Done("LegendaryWeeklySpec")
