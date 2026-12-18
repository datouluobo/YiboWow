-- ForeverActionTargetsSpec: YiboReputation `action.targets`
-- ("YiboReputation:targets", Common/GoalTargets.lua shared with Mists) on
-- Forever with the real Core, the real YiboTaskHub Forever manifest and the
-- real YiboReputation Forever manifest.
--   * provider registered (API16 + business-item-actions:5);
--   * matrix cell binding carries the goal intent and payloads.pin, so the
--     Core menu shows 加入行动中心 and 固定到屏幕;
--   * 加入行动中心 adds "next standing" with no Configure;
--   * Evaluate: current scan known; reaching the rank completes; an offline
--     snapshot keeps its observedAt; missing rows / unconfirmed ranks never
--     complete; a non-standard row is not offered as a goal;
--   * LookupItems marker; API15 gate keeps the page and pin-free cells.
-- Run from the workspace root: lua YiboReputation/_NonRelease/Tests/ForeverActionTargetsSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboReputation ForeverActionTargetsSpec")
local Check = C.Check
local PROVIDER, CURRENT, ALT = "YiboReputation:targets", "Player-Hub-1", "Player-Rep-Alt"

local function Row(id, name, reaction, minimum, maximum, value, account)
    return { factionID = id, name = name, reaction = reaction, currentReactionThreshold = minimum, nextReactionThreshold = maximum,
        currentStanding = value, isHeader = false, isHeaderWithRep = false, isAccountWide = account }
end

local function Boot(options)
    options = options or {}
    local state = {}
    local hub = H.Boot("Forever", { configure = function(env)
        env.GetMouseFocus = function() return env.TEST_FOCUS end
        env.GetMouseFoci = function() return { env.TEST_FOCUS } end
        env.IsControlKeyDown = function() return false end
        env.IsAltKeyDown = function() return false end
        env.IsShiftKeyDown = function() return false end
        env.IsLoggedIn = function() return true end
        env.issecretvalue = function() return false end
        env.UnitFactionGroup = function() return "Horde" end
        env.date = os.date
        state.rows = {
            { isHeader = true, isHeaderWithRep = false, name = "Group" },
            Row(72, "Stormwind", 5, 3000, 9000, 8800, false),
            Row(81, "Thunder Bluff", 2, -6000, -3000, -5000, false),
            -- Non-standard range: the rank cannot be confirmed as a standing.
            Row(2640, "Odd Friendship", 5, 0, 2500, 100, false),
        }
        state.byID = {}
        for _, row in ipairs(state.rows) do if row.factionID then state.byID[row.factionID] = row end end
        env.C_Reputation = {
            GetNumFactions = function() return #state.rows end,
            GetFactionDataByIndex = function(index) return state.rows[index] end,
            GetFactionDataByID = function(id) return state.byID[id] end,
        }
    end })
    local env, core = hub.env, hub.core
    env.GetServerTime = function() return hub.server end
    if options.beforeReputation then options.beforeReputation(env, core) end
    for line in io.lines("YiboReputation/YiboReputation_Forever.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then hub.load("YiboReputation/" .. line:gsub("\\", "/"), "YiboReputation") end
    end
    hub.event("ADDON_LOADED", "YiboReputation"); hub.event("PLAYER_ENTERING_WORLD")
    for _ = 1, 20 do
        if #env.TEST_TIMERS == 0 then break end
        local pending = env.TEST_TIMERS; env.TEST_TIMERS = {}
        for _, timer in ipairs(pending) do timer[2]() end
    end
    hub.rep, hub.state = env.YiboReputation, state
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
local function CellHit(hub, factionID, characterID)
    hub.env.SlashCmdList.YIBOREPUTATION("")
    local panel = hub.core.AccountView.frame.instances.reputation
    for _, row in ipairs(panel.matrixRows or {}) do
        if row:IsShown() and row.matrixNode and row.matrixNode.factionID == factionID then
            for _, hit in ipairs(row.goalHits or {}) do
                local binding = hub.core.BusinessItemActions.bindings[hit]
                local scoped = binding and binding.payloads and binding.payloads.pin and binding.payloads.pin().scope
                if hit:IsShown() and scoped and scoped.characterID == characterID then return hit, row.matrixNode end
            end
        end
    end
end
local function Evaluate(rep, need)
    return rep.GoalTargets:Evaluate({ goals = { { id = need.id, intent = need.intent, revision = need.revision } } }).evaluations[need.id]
end

do
    local hub = Boot()
    local env, core, rep = hub.env, hub.core, hub.rep
    local Actions, Menu, Needs = core.BusinessItemActions, core.ItemActionsMenu, hub.addon.Needs
    local ADD, PIN = core:Text("ITEM_ACTIONS.ADD_TO_ACTION_CENTER"), core:Text("ITEM_ACTIONS.PIN")
    Check(rep.initialized and rep.Store.db.characters[CURRENT] and rep.Store.db.characters[CURRENT].factions[72], "Forever Reputation scanned the current character")
    Check(rep.GoalTargets.ref ~= nil, "action.targets registered on Forever")
    local listed
    for _, ref in ipairs(core.Contracts:List("action.targets", { major = 1 })) do if ref.providerID == PROVIDER then listed = ref end end
    Check(listed ~= nil, "Core lists YiboReputation:targets")
    Actions:SetOptions({ mode = "middle" })

    -- Offline alt with a saved (older) snapshot.
    local db = core.Database:GetDB()
    local alt = core.Defaults:Copy(db.characters.byID[CURRENT])
    alt.id, alt.name, alt.seenOrder = ALT, "Alt", 3
    alt.domains = { identity = core.Defaults:Copy(db.characters.byID[CURRENT].domains.identity) }
    alt.domains.identity.data.id, alt.domains.identity.data.name = ALT, "Alt"
    db.characters.byID[ALT] = alt
    core.Characters:InvalidateAllCache()
    rep.Store.db.characters[ALT] = { observedAt = hub.server - 100, factions = {
        [72] = { factionID = 72, name = "Stormwind", reaction = 4, minimum = 0, maximum = 3000, value = 2900, isAccountWide = false, observedAt = hub.server - 100 } } }
    rep:NotifyChanged()

    -- Cell: both operations.
    local hit, node = CellHit(hub, 72, CURRENT)
    Check(hit ~= nil, "Stormwind cell for the current character is bound")
    local binding = Actions.bindings[hit]
    local intent = binding.GetIntent and binding.GetIntent()
    Check(intent and intent.providerID == PROVIDER and intent.objectID == 72 and intent.scope.characterID == CURRENT, "cell intent is this character + faction")
    Check(binding.payloads.pin and binding.payloads.pin().objectID == 72, "cell keeps payloads.pin")
    Check(Actions:Handle(hit, "MiddleButton") == true and Menu:IsShown(), "middle click opens the Core menu")
    local texts = Texts(Menu)
    Check(Has(texts, ADD) and Has(texts, PIN), "menu shows 加入行动中心 and 固定到屏幕")

    -- One click: next standing (5 Friendly -> 6 Honored), no Configure.
    local configured
    hub.addon.Hooks.ConfigureNeed = function() configured = true; return true end
    Click(Menu, ADD)
    local list = Needs:List({ providerID = PROVIDER })
    Check(#list == 1 and not configured, "need added with defaults, no Configure")
    local need = list[1]
    Check(need.intent.conditions.rank == 6 and need.intent.repeatPolicy == "once", "default is the next standing, once")
    Check(need.title == "Stormwind · " .. rep:T("STANDING.6"), "title names the target standing")
    Check(env.TEST_MESSAGES[#env.TEST_MESSAGES]:find("Stormwind", 1, true), "chat confirms the add")

    -- Marker.
    Actions:RefreshMarkers()
    Check(hit.yiboGoalMarkerH and hit.yiboGoalMarkerH:IsShown(), "LookupItems marker on the added cell")

    -- Evaluate: known, active; reaching Honored completes.
    local evaluation = Evaluate(rep, need)
    Check(evaluation.task.state == "active" and evaluation.task.freshness.state == "known" and evaluation.task.readiness == "actionable",
        "current standing below target: active, known")
    hub.state.byID[72].reaction, hub.state.byID[72].currentStanding = 6, 9100
    hub.state.byID[72].currentReactionThreshold, hub.state.byID[72].nextReactionThreshold = 9000, 21000
    hub.event("UPDATE_FACTION")
    for _ = 1, 20 do
        if #env.TEST_TIMERS == 0 then break end
        local pending = env.TEST_TIMERS; env.TEST_TIMERS = {}
        for _, timer in ipairs(pending) do timer[2]() end
    end
    Check(rep.Store.db.characters[CURRENT].factions[72].reaction == 6, "scan committed Honored")
    evaluation = Evaluate(rep, need)
    Check(evaluation.task.state == "completed", "reaching the target standing completes")
    hub.run(1); Needs:Evaluate()
    Check(Needs:Get(need.id).state == "completed", "TaskHub records completion")

    -- Offline alt: next standing from its saved row (4 -> 5); observedAt kept.
    local altHit = CellHit(hub, 72, ALT)
    Check(altHit ~= nil, "offline alt cell bound")
    Menu:Hide(); Actions:Handle(altHit, "MiddleButton"); Click(Menu, ADD)
    local altNeed
    for _, item in ipairs(Needs:List({ providerID = PROVIDER })) do if item.intent.scope.characterID == ALT then altNeed = item end end
    Check(altNeed and altNeed.intent.conditions.rank == 5 and not configured, "alt default is its own next standing")
    evaluation = Evaluate(rep, altNeed)
    Check(evaluation.task.state == "active" and evaluation.task.freshness.observedAt == rep.Store.db.characters[ALT].factions[72].observedAt
        and evaluation.task.freshness.observedAt < hub.server - 100, "offline snapshot keeps its own observedAt")

    -- Missing row: unknown, never complete; default is the top standing.
    local missing = rep.GoalTargets:Normalize({ intent = { providerID = PROVIDER, objectID = 81, scope = { mode = "character", characterID = ALT }, conditions = { rank = 1 } } })
    evaluation = rep.GoalTargets:Evaluate({ goals = { { id = "m", intent = missing.intent, revision = 1 } } }).evaluations.m
    Check(evaluation.task.state == "active" and evaluation.task.readiness == "unknown" and evaluation.task.freshness.state == "partial",
        "no saved row: unknown, not completed even for rank 1")
    -- Saved row with an unknown rank (no reaction / no value): unconfirmed,
    -- never errors and never completes.
    rep.Store.db.characters[ALT].factions[81] = { factionID = 81, name = "Thunder Bluff", reaction = nil, minimum = -6000, maximum = -3000, value = nil, observedAt = hub.server - 100 }
    local standing = rep:GetGoalStanding(ALT, 81)
    Check(standing and standing.unconfirmed == true and standing.rank == nil, "unknown rank row reads as unconfirmed")
    local ok, unknownResult = pcall(rep.GoalTargets.Evaluate, rep.GoalTargets, { goals = { { id = "u", intent = missing.intent, revision = 1 } } })
    local unknownTask = ok and unknownResult.evaluations.u and unknownResult.evaluations.u.task
    Check(ok and (not unknownTask or (unknownTask.state ~= "completed" and unknownTask.readiness == "unknown")),
        "unknown rank row: no error, not completed even for rank 1")
    rep.Store.db.characters[ALT].factions[81].reaction = 2
    ok, standing = pcall(rep.GetGoalStanding, rep, ALT, 81)
    Check(ok and standing and standing.unconfirmed == true, "reaction without a value reads as unconfirmed, no error")
    rep.Store.db.characters[ALT].factions[81] = nil
    -- Non-standard (unconfirmed) row: not a goal, cell has pin only.
    Check(rep.GoalTargets:Normalize({ intent = { providerID = PROVIDER, objectID = 2640, scope = { mode = "character", characterID = CURRENT }, conditions = {} } }) == nil,
        "unconfirmed standing is refused")
    local odd = CellHit(hub, 2640, CURRENT)
    Check(odd and Actions.bindings[odd].GetIntent == nil and Actions.bindings[odd].payloads.pin, "unconfirmed faction cell keeps 固定到屏幕 only")
    hub.addon.Hooks.ConfigureNeed = nil
end

-- Gate: API15 Core keeps Reputation running without the provider.
do
    local hub = Boot({ beforeReputation = function(_, core) core.API_VERSION = 15 end })
    Check(hub.rep.initialized and hub.rep.GoalTargets.ref == nil, "API15: page runs without the targets provider")
    local lines = 0
    for _, message in ipairs(hub.env.TEST_MESSAGES) do
        if message:find(hub.rep:T("ERROR.GOAL_CAPABILITY_FOREVER"), 1, true) then lines = lines + 1 end
    end
    Check(lines == 1, "API15: one upgrade line")
end

C.Done()
