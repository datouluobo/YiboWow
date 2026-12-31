-- ForeverActionTargetsSpec: YiboAltoBoss `action.targets` on Forever
-- (Forever/GoalTargets.lua) with the real Core, the real YiboTaskHub Forever
-- manifest and the real YiboAltoBoss Forever manifest.
--   * provider registered (API16 + business-item-actions:5);
--   * only verified dungeons (The Stockade, normal) are goal cells; the
--     Deadmines column (pending verification) is not bound;
--   * middle click -> Core menu -> 加入行动中心 adds "Stockade · Normal ·
--     whole instance, once" with no Configure;
--   * Evaluate: before any run known/active; a run before the goal does not
--     count; a full clear after adding completes; offline characters stay
--     unknown; recurring / boss scope / other difficulty are refused;
--   * LookupItems marker; API15 gate.
-- Run from the workspace root: lua YiboAltoBoss/_NonRelease/Tests/ForeverActionTargetsSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboAltoBoss ForeverActionTargetsSpec")
local Check = C.Check
local PROVIDER, CURRENT, ALT = "YiboAltoBoss:targets", "Player-Hub-1", "Player-Boss-Alt"
local STOCKADE = { 2756, 2757, 2758, 2759, 2760 }

local function Boot(options)
    options = options or {}
    local hub = H.Boot("Forever", { configure = function(env)
        env.GetMouseFocus = function() return env.TEST_FOCUS end
        env.GetMouseFoci = function() return { env.TEST_FOCUS } end
        env.IsControlKeyDown = function() return false end
        env.IsAltKeyDown = function() return false end
        env.IsShiftKeyDown = function() return false end
        env.date = os.date
        env.GetInstanceInfo = function() return "Elwynn", "none", 0 end
    end })
    local env, core = hub.env, hub.core
    getmetatable(env.UIParent).__index.GetRegions = getmetatable(env.UIParent).__index.GetRegions or function() end
    env.GetServerTime = function() return hub.server end
    if options.beforeAltoBoss then options.beforeAltoBoss(env, core) end
    for line in io.lines("YiboAltoBoss/YiboAltoBoss_Forever.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then
            -- AltoBoss reads its addon name from `...`; pass it explicitly.
            local chunk = assert(loadfile("YiboAltoBoss/" .. line:gsub("\\", "/"))); setfenv(chunk, env); chunk("YiboAltoBoss", {})
        end
    end
    hub.event("ADDON_LOADED", "YiboAltoBoss"); hub.event("PLAYER_LOGIN"); hub.flush()
    hub.yab = env.YAB
    return hub
end

local function Texts(menu)
    local list = {}
    for _, row in ipairs(menu:GetRows(1)) do list[#list + 1] = row.text end
    return list
end
local function Has(list, value) for _, v in ipairs(list) do if v == value then return true end end return false end
local function Click(menu, text)
    local row = menu:FindRow(text, 1)
    assert(row, "menu row missing: " .. tostring(text) .. " in {" .. table.concat(Texts(menu), "|") .. "}")
    row.scripts.OnClick(row)
end
local function Enter(hub, mapID, name)
    hub.env.GetInstanceInfo = function() return name, "party", 1, "Normal", 5, 0, false, mapID end
    hub.event("PLAYER_ENTERING_WORLD")
end
local function Leave(hub)
    hub.env.GetInstanceInfo = function() return "Elwynn", "none", 0 end
    hub.event("PLAYER_ENTERING_WORLD")
end
local function Kill(hub, encounterID) hub.event("ENCOUNTER_END", encounterID, "Boss " .. encounterID, 1, 5, 1, {}) end
local function Page(hub)
    local view = hub.core.AccountView
    view:Toggle("alto-lockouts")
    if not (view.frame and view.frame:IsShown()) then view:Toggle("alto-lockouts") end
    hub.flush()
    return view.frame.instances["alto-lockouts"]
end
local function CellFor(instance, characterRow, catalogKey)
    local row = instance.rows[characterRow]
    for _, cell in ipairs(row and row.cells or {}) do
        if cell:IsShown() and cell.progressColumn and cell.progressColumn.key == catalogKey then return cell end
    end
end
local function Evaluate(hub, need)
    return hub.yab.GoalTargets:Evaluate({ goals = { { id = need.id, intent = need.intent, revision = need.revision } } }).evaluations[need.id]
end

do
    local hub = Boot()
    local core, yab = hub.core, hub.yab
    local Actions, Menu, Needs = core.BusinessItemActions, core.ItemActionsMenu, hub.addon.Needs
    local ADD = core:Text("ITEM_ACTIONS.ADD_TO_ACTION_CENTER")
    Check(yab.initialized and yab.GoalTargets.ref ~= nil, "Forever AltoBoss registered action.targets")
    local listed
    for _, ref in ipairs(core.Contracts:List("action.targets", { major = 1 })) do if ref.providerID == PROVIDER then listed = ref end end
    Check(listed ~= nil, "Core lists YiboAltoBoss:targets")
    Actions:SetOptions({ mode = "middle" })

    -- An earlier, partial Stockade run and an observed Deadmines run.
    Enter(hub, 34, "The Stockade"); Kill(hub, 2756); Leave(hub)
    Enter(hub, 36, "The Deadmines"); Kill(hub, 2741); Leave(hub)
    hub.run(10)
    local instance = Page(hub)
    local stockade, deadmines = CellFor(instance, 1, "34:1"), CellFor(instance, 1, "36:1")
    Check(stockade and deadmines, "both observed dungeons render as columns")
    local expected = stockade.text.textColor
    stockade.text:SetTextColor(0, 0, 0)
    hub.core.AccountView:RefreshPage()
    Check(stockade.text.textColor[1] == expected[1] and stockade.text.textColor[2] == expected[2]
        and stockade.text.textColor[3] == expected[3], "reused status label restores the current tone")
    Check(Actions.bindings[stockade] and Actions.bindings[stockade].GetIntent, "verified Stockade cell carries an intent")
    Check(not Actions.bindings[deadmines], "unverified Deadmines cell is not bound")
    local intent = Actions.bindings[stockade].GetIntent()
    Check(intent.providerID == PROVIDER and intent.objectID == "forever-dungeon:34" and intent.scope.characterID == CURRENT, "intent is this character + Stockade")

    -- One click: whole instance, normal, once.
    local configured
    hub.addon.Hooks.ConfigureNeed = function() configured = true; return true end
    Check(Actions:Handle(stockade, "MiddleButton") == true and Menu:IsShown(), "middle click opens the Core menu")
    Check(Has(Texts(Menu), ADD), "menu offers 加入行动中心")
    Click(Menu, ADD)
    local list = Needs:List({ providerID = PROVIDER })
    Check(#list == 1 and not configured, "need added with defaults, no Configure")
    local need = list[1]
    local c = need.intent.conditions
    Check(c.difficultyID == 1 and c.scope == "all" and need.intent.repeatPolicy == "once" and type(c.since) == "number", "defaults: normal, whole instance, once, since now")
    Check(need.title:find(yab.Text("FOREVER.DUNGEON_34"), 1, true) or need.title:find("Stockade", 1, true), "title names the dungeon")

    -- Marker.
    Actions:RefreshMarkers()
    Check(stockade.yiboGoalMarkerH and stockade.yiboGoalMarkerH:IsShown(), "LookupItems marker on the Stockade cell")

    -- Evaluate: the earlier partial run does not count.
    local evaluation = Evaluate(hub, need)
    Check(evaluation.task.state == "active" and evaluation.task.freshness.state == "known" and evaluation.task.progress.current == 0,
        "earlier run ignored; current character active and known")
    hub.run(5)
    Enter(hub, 34, "The Stockade")
    for i = 1, 4 do Kill(hub, STOCKADE[i]) end
    evaluation = Evaluate(hub, need)
    Check(evaluation.task.state == "active" and evaluation.task.progress.current == 4, "partial clear: 4/5, active")
    Kill(hub, STOCKADE[5])
    evaluation = Evaluate(hub, need)
    Check(evaluation.task.state == "completed" and evaluation.task.freshness.state == "known", "full clear after adding completes")
    Leave(hub)
    hub.run(1); Needs:Evaluate()
    Check(Needs:Get(need.id).state == "completed", "TaskHub records completion")

    -- Offline character: no observed run -> unknown, never completed.
    local db = core.Database:GetDB()
    local alt = core.Defaults:Copy(db.characters.byID[CURRENT])
    alt.id, alt.name, alt.seenOrder = ALT, "Alt", 3
    alt.domains = { identity = core.Defaults:Copy(db.characters.byID[CURRENT].domains.identity) }
    alt.domains.identity.data.id, alt.domains.identity.data.name = ALT, "Alt"
    db.characters.byID[ALT] = alt
    core.Characters:InvalidateAllCache()
    local offline = yab.GoalTargets:Normalize({ intent = { providerID = PROVIDER, objectID = "forever-dungeon:34", scope = { mode = "character", characterID = ALT },
        conditions = { catalogID = "forever-dungeon:34", difficultyID = 1, scope = "all" }, repeatPolicy = "once" } })
    evaluation = yab.GoalTargets:Evaluate({ goals = { { id = "alt", intent = offline.intent, revision = 1 } } }).evaluations.alt
    Check(evaluation.task.state == "active" and evaluation.task.readiness == "unknown" and evaluation.task.freshness.state == "partial",
        "offline character without an observed run is unknown")

    -- Only supported shapes.
    local function Refused(conditions, policy)
        return yab.GoalTargets:Normalize({ intent = { providerID = PROVIDER, objectID = conditions.catalogID, scope = { mode = "character", characterID = CURRENT },
            conditions = conditions, repeatPolicy = policy } }) == nil
    end
    Check(Refused({ catalogID = "forever-dungeon:34", difficultyID = 1, scope = "all" }, "recurring"), "recurring refused (reset cycle unverified)")
    Check(Refused({ catalogID = "forever-dungeon:34", difficultyID = 1, scope = "boss", encounterIDs = { 2756 } }, "once"), "specific bosses refused")
    Check(Refused({ catalogID = "forever-dungeon:34", difficultyID = 2, scope = "all" }, "once"), "other difficulty refused")
    Check(Refused({ catalogID = "forever-dungeon:36", difficultyID = 1, scope = "all" }, "once"), "unverified dungeon refused")
    hub.addon.Hooks.ConfigureNeed = nil
end

-- Gate: API15 Core keeps AltoBoss Forever running without the provider.
do
    local hub = Boot({ beforeAltoBoss = function(_, core) core.API_VERSION = 15 end })
    Check(hub.yab.initialized and hub.yab.GoalTargets.ref == nil, "API15: AltoBoss runs without the targets provider")
    local lines = 0
    for _, message in ipairs(hub.env.TEST_MESSAGES) do
        if message:find(hub.yab.Text("FOREVER.GOAL_UPGRADE"), 1, true) then lines = lines + 1 end
    end
    Check(lines == 1, "API15: one upgrade line")
    Enter(hub, 34, "The Stockade"); Leave(hub)
    local instance = Page(hub)
    local cell = CellFor(instance, 1, "34:1")
    Check(cell and not hub.core.BusinessItemActions.bindings[cell], "API15: Stockade cell renders without a binding")
end

C.Done()
