-- YiboTodo `action.opportunities` v1 provider (Opportunities.lua) on the real
-- Core Mists manifest (API16), the real YiboTodo_Mists.toc and the real
-- YiboTaskHub 1.0 Mists manifest.
-- Covers: registration and TaskHub discovery (three interests, default on,
-- triggers login + reset), todo-current (one row per unfinished item, kind
-- do / turn-in, baseKey, priority 1 + expiresAt within 3 h of reset, cap 3),
-- cooldown-ready (current per cooldown priority 1, others one row per
-- character priority 2, cap 3, current first), todo-others (one row per
-- character, priority 2 within 24 h else 3, detail), unknown / never
-- observed skipped, monitoring settings respected, Core admission and
-- Todo's level filter, interest off, triggers (login / reset evaluate, bags
-- / zone never call the provider), Todo commits refresh TaskHub only on a
-- real change, Evaluate reads cached data only (no quest-log / profession
-- reads, no SavedVariables change), Activate openSource -> Todo page
-- focused on the character and item column, HubFeed rows for a character
-- with Todo tasks, old action.todo v1 sources still registered, and the
-- Core gate (API16 + business-providers:1) leaving the rest of Todo working.
-- Run from the workspace root: lua YiboTodo/Tests/OpportunitiesSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboTodo OpportunitiesSpec")
local Check = C.Check
local PROVIDER = "YiboTodo:opportunities"
local I = { current = "YiboTodo:todo-current", cooldown = "YiboTodo:cooldown-ready", others = "YiboTodo:todo-others" }
local CURRENT, ALT, ALT2, NEWBIE, HIDDEN = "Player-Hub-1", "Player-Hub-2", "Player-Hub-3", "Player-Hub-4", "Player-Hub-5"
local TAILORING, ALCHEMY = 197, 171
local CLOTH, SILK, STEEL = "mop.tailoring.celestial-cloth", "mop.tailoring.imperial-silk", "mop.alchemy.living-steel"

local function Encode(value)
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    local keys, parts = {}, {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do parts[#parts + 1] = Encode(key) .. "=" .. Encode(value[key]) end
    return "{" .. table.concat(parts, ";") .. "}"
end

-- Loads the real Todo manifest into the TaskHub harness environment (Core
-- ready, TaskHub not loaded yet) and runs Todo's own ADDON_LOADED /
-- PLAYER_LOGIN.  The world clock follows the TaskHub harness server clock.
local function LoadTodo(env, core, state, beforeAddon)
    env.GetServerTime = function() return state.hub and state.hub.server or 1792339474 end
    env.GetGameTime = function()
        local now = env.GetServerTime()
        return math.floor(now % 86400 / 3600), math.floor(now % 3600 / 60)
    end
    env.date = function(format, at) return os.date(format, at) end
    -- A client calendar with the Darkmoon Faire on today's date.
    env.C_DateAndTime.GetCurrentCalendarTime = function()
        local t = os.date("!*t", env.GetServerTime())
        return { year = t.year, month = t.month, monthDay = t.day, weekday = t.wday }
    end
    env.C_Calendar = {
        OpenCalendar = function() end,
        GetMonthInfo = function() local t = os.date("!*t", env.GetServerTime()); return { year = t.year, month = t.month } end,
        GetNumDayEvents = function() return state.darkmoon and 1 or 0 end,
        GetDayEvent = function() return { title = "暗月马戏团", eventID = 1 } end,
    }
    -- The logged-in character's skill lines (Core's Mists collector re-reads
    -- them on login / entering world): tailoring and alchemy.
    local skills = { { "Tailoring", false, nil, 600, nil, nil, 600 }, { "Alchemy", false, nil, 600, nil, nil, 600 } }
    env.GetNumSkillLines = function() return #skills end
    env.GetSkillLineInfo = function(index) return unpack(skills[index]) end
    env.IsLoggedIn = function() return true end
    state.log = {}
    env.GetNumQuestLogEntries = function() return #state.log end
    env.GetQuestLogTitle = function(index)
        local entry = state.log[index]
        return entry and entry.label, 90, nil, false, false, entry and entry.complete or false, 1, entry and entry.id
    end
    local db = core.Database:GetDB()
    local levels = { [ALT] = 90, [ALT2] = 10, [NEWBIE] = 90, [HIDDEN] = 90 }
    for index, id in ipairs({ ALT, ALT2, NEWBIE, HIDDEN }) do
        db.characters.byID[id] = { id = id, guid = id, name = "Alt" .. index, realm = "ProbeRealm", class = "DRUID", level = levels[id] }
        db.characters.seenOrder[id] = 10 + index
    end
    core.Characters:InvalidateAllCache()
    if beforeAddon then beforeAddon(env, core) end
    local first = #env.TEST_FRAMES
    for line in io.lines("YiboTodo/YiboTodo_Mists.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then
            local chunk = assert(loadfile("YiboTodo/" .. line:gsub("\\", "/"))); setfenv(chunk, env); chunk("YiboTodo", {})
        end
    end
    local function Fire(event, ...)
        for index = first + 1, #env.TEST_FRAMES do
            local frame = env.TEST_FRAMES[index]
            if frame.events and frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
        end
    end
    Fire("ADDON_LOADED", "YiboTodo")
    Fire("PLAYER_LOGIN")
    state.Todo = env.YiboTodo
end

local function Boot(beforeAddon, afterAddon)
    local state = { darkmoon = true }
    local hub = H.Boot("Mists", { guid = CURRENT, configure = function(env, core)
        LoadTodo(env, core, state, beforeAddon)
        if afterAddon then afterAddon(env, core) end
    end })
    state.hub = hub
    Check(state.Todo.initialized == true, "YiboTodo initializes")
    Check(hub.addon.initialized, "YiboTaskHub initializes")
    hub.addon.Context:SetReaders({ combat = function() return false end, bagItems = function() return state.bags or { 1 } end,
        uiMapID = function() return state.map or 1415 end })
    return hub, state.Todo, state
end

local function Descriptor(core)
    for _, descriptor in ipairs(core.Contracts:List("action.opportunities", { major = 1 })) do
        if descriptor.providerID == PROVIDER then return descriptor end
    end
    error("provider not registered")
end
local function CallProvider(core, method, request)
    return core.Contracts:Call("YiboTodo", Descriptor(core), method, request or {})
end
local function All() return { { id = I.current, params = {} }, { id = I.cooldown, params = {} }, { id = I.others, params = {} } } end
local function Evaluate(core, characterID, interests)
    return CallProvider(core, "Evaluate", { trigger = "login", context = { characterID = characterID },
        interests = interests or All(), needs = {} })
end
local function ByID(list) local map = {}; for _, o in ipairs(list) do map[o.id] = o end; return map end
local function Interest(list, interestID)
    local result = {}
    for _, o in ipairs(list) do if o.interestID == interestID then result[#result + 1] = o end end
    return result
end
local function SnapshotIDs(snapshot)
    local ids = {}
    for group, list in pairs(snapshot.groups) do for _, o in ipairs(list) do ids[o.id] = group end end
    return ids
end
local function TodoID(characterID, itemID) return PROVIDER .. ":todo:" .. characterID .. ":" .. itemID end
local function CooldownID(characterID, groupID) return PROVIDER .. ":cooldown:" .. characterID .. ":" .. groupID end
local function OthersID(characterID) return PROVIDER .. ":others:" .. characterID end
local function CooldownsID(characterID) return PROVIDER .. ":cooldowns:" .. characterID end

-- Fixture facts through Core and Todo's own stores.
local function Professions(core, characterID, ids)
    local primary = {}
    for _, id in ipairs(ids) do primary[#primary + 1] = { id = id, skillLevel = 600, name = "P" .. id } end
    assert(core.DomainStore:Commit(characterID, "professions", { primaryProfessions = primary, professions = {} }, "known"))
end
local function ReadyCooldown(Todo, characterID, groupID, readyAt)
    local record = Todo.Database:GetProvider(characterID, "profession-cooldown", true)
    local now = Todo:Now()
    record.lastSuccessAt, record.state = now, "known"
    local recipes = {}
    for _, recipe in pairs(Todo.Catalog.recipes) do
        if recipe.catalogEnabled and recipe.cooldownGroupID == groupID and recipe.recipeSpellID then
            recipes[recipe.recipeSpellID] = { learned = true, craftable = true, cooldownKnown = true, readyAt = readyAt or 0 }
        end
    end
    record.observations[groupID] = { sourceState = "known", observedAt = now, recipes = recipes }
end
local function QuestID(Todo, activityID, index) return Todo.Catalog.dailyActivities[activityID].members[index or 1].questID end

---------------------------------------------------------------------------
-- Mists: real Core + Todo + TaskHub.
---------------------------------------------------------------------------
do
    local hub, Todo, state = Boot()
    local env, core, hubAddon = hub.env, hub.core, hub.addon
    local O, P = hubAddon.Opportunities, Todo.Opportunities
    local daily, special = Todo.Providers.Registry:Get("daily-quest"), Todo.Providers.Registry:Get("special-activity")
    local function Settle()
        hub.flush(); hub.flush()
        hub.run(1)
    end

    -- Registration and contract surface.
    Check(P.ref ~= nil, "provider registered with API16")
    Check(P:Initialize() and #core.Contracts:List("action.opportunities", { major = 1 }) == 1, "registration is idempotent")
    Check(#core.Contracts:List("action.todo", { major = 1 }) == 3, "old action.todo v1 sources stay registered")
    local types = CallProvider(core, "GetInterestTypes").types
    local typeIDs = {}
    for _, t in ipairs(types) do typeIDs[t.id] = t end
    Check(#types == 3 and typeIDs[I.current] and typeIDs[I.cooldown] and typeIDs[I.others], "three interest types")
    Check(typeIDs[I.current].defaultEnabled and typeIDs[I.cooldown].defaultEnabled and typeIDs[I.others].defaultEnabled,
        "all interests default on")
    Check(typeIDs[I.current].title == Todo:T("OPPORTUNITIES.CURRENT_TYPE") and typeIDs[I.current].title ~= "[YiboTodo:OPPORTUNITIES.CURRENT_TYPE]",
        "interest titles localized")
    local triggers = CallProvider(core, "GetTriggers")
    Check(#triggers.triggers == 2 and triggers.triggers[1] == "login" and triggers.triggers[2] == "reset" and triggers.needs == nil,
        "triggers login + reset, no needs")
    local status = O:GetProviderStatus()
    Check(#status == 1 and status[1].providerID == PROVIDER and table.concat(status[1].triggers, ",") == "login,reset",
        "TaskHub discovers the provider and its triggers")
    Check(hubAddon.Interests:IsEnabled(I.current) and hubAddon.Interests:IsEnabled(I.cooldown) and hubAddon.Interests:IsEnabled(I.others),
        "TaskHub enables the interests by default")

    -- Login observation only (empty quest log): nothing is "incomplete" yet.
    hub.flush()
    local result = Evaluate(core, CURRENT)
    Check(result.complete == true and #result.opportunities == 0, "no observations -> nothing: " .. #result.opportunities)

    -- Facts.
    -- CURRENT: tailoring + alchemy; three cooldowns ready; Nomi lesson, TBC
    -- and WLK fishing dailies in the quest log; Darkmoon open (tailoring).
    Professions(core, CURRENT, { TAILORING, ALCHEMY })
    for _, group in ipairs({ CLOTH, SILK, STEEL }) do ReadyCooldown(Todo, CURRENT, group) end
    state.log = { { id = 31333, label = "第2课" }, { id = QuestID(Todo, "tbc.fishing-daily"), label = "TBC" },
        { id = QuestID(Todo, "wlk.fishing-daily"), label = "WLK" } }
    daily:Observe(CURRENT)
    daily:ObserveLegacyActivities(CURRENT)
    -- ALT: tailoring, cloth ready, Nomi lesson ready to hand in, CTM cooking
    -- done yesterday (proves the daily, so today it is open again).  Special
    -- activities never observed for ALT -> its Darkmoon item is unknown.
    Professions(core, ALT, { TAILORING })
    ReadyCooldown(Todo, ALT, CLOTH)
    state.log = { { id = 31334, label = "第3课", complete = true } }
    daily:Observe(ALT)
    local now = Todo:Now()
    local yesterday = Todo.Model.Schedule:ServerDay(now - 86400, 7)
    local record = Todo.Database:GetProvider(ALT, "daily-quest", true)
    record.activityDays = record.activityDays or {}
    record.activityDays["ctm.cooking-daily"] = { [yesterday] = { state = "completed", questID = QuestID(Todo, "ctm.cooking-daily"),
        observedAt = now - 86400, completedAt = now - 86400, nextResetAt = Todo.Model.Schedule:CurrentResetAt(now, 7) } }
    -- ALT2: tailoring, special activities observed: only the Darkmoon item,
    -- which resets on Thursday (> 24 h).  Nomi never proven -> unknown.
    Professions(core, ALT2, { TAILORING })
    special:ObserveCharacter(ALT2)
    -- HIDDEN: same facts as ALT, but hidden from Core's account pages.
    Professions(core, HIDDEN, { TAILORING })
    ReadyCooldown(Todo, HIDDEN, CLOTH)
    state.log = { { id = 31334, label = "第3课", complete = true } }
    daily:Observe(HIDDEN)
    core.AccountView:GetSettings().hiddenCharacters[HIDDEN] = true
    -- NEWBIE: nothing observed at all.
    state.log = { { id = 31333, label = "第2课" }, { id = QuestID(Todo, "tbc.fishing-daily"), label = "TBC" },
        { id = QuestID(Todo, "wlk.fishing-daily"), label = "WLK" } }
    Todo:NotifyChanged()
    hub.flush()

    -- Evaluate reads cached data only.
    Todo.Snapshot:Build()
    local before = Encode(env.YiboTodoDB)
    local saved = { env.GetNumQuestLogEntries, env.GetQuestLogTitle, env.GetTradeSkillLine, env.C_TradeSkillUI, env.C_QuestLog, env.GetSpellCooldown }
    local reads = 0
    local function Boom() reads = reads + 1; error("client read during Evaluate") end
    env.GetNumQuestLogEntries, env.GetQuestLogTitle, env.GetTradeSkillLine, env.GetSpellCooldown = Boom, Boom, Boom, Boom
    env.C_TradeSkillUI = setmetatable({}, { __index = function() return Boom end })
    env.C_QuestLog = setmetatable({}, { __index = function() return Boom end })
    result = Evaluate(core, CURRENT)
    env.GetNumQuestLogEntries, env.GetQuestLogTitle, env.GetTradeSkillLine, env.C_TradeSkillUI, env.C_QuestLog, env.GetSpellCooldown = unpack(saved, 1, 6)
    Check(reads == 0, "Evaluate never reads the quest log or profession window")
    Check(Encode(env.YiboTodoDB) == before, "Evaluate does not change YiboTodoDB")
    Check(result.complete == true, "complete result")
    local map = ByID(result.opportunities)

    -- todo-current.
    local current = Interest(result.opportunities, I.current)
    Check(#current == 3, "todo-current capped at 3 of 5 items: " .. #current)
    local nomi = map[TodoID(CURRENT, "mop.nomi")]
    Check(nomi and nomi.kind == "do" and nomi.scope == "character" and nomi.baseKey == "todo:mop.nomi" and nomi.who[1] == CURRENT
        and nomi.actions[1] == "openSource" and nomi.priority == 2 and nomi.expiresAt == nil,
        "Nomi: kind do, scope character, baseKey todo:<itemID>, priority 2 outside 3 h")
    Check(nomi.title == Todo:T("OPPORTUNITIES.DO", "诺米·第2课：方便面"), "title names the item and lesson: " .. tostring(nomi.title))
    Check(#nomi.detail >= 1 and #nomi.detail <= 6, "detail is short")
    Check(map[TodoID(CURRENT, "tbc.fishing-daily")] and map[TodoID(CURRENT, "wlk.fishing-daily")], "observed legacy dailies listed")
    Check(map[TodoID(CURRENT, "mop.darkmoon-faire.29520")] == nil, "Darkmoon items (latest reset) beyond the cap")
    Check(map[TodoID(CURRENT, "ctm.fishing-daily")] == nil and map[TodoID(CURRENT, "ctm.cooking-daily")] == nil,
        "a daily never seen in the quest log is unknown -> no row")
    Check(map[TodoID(CURRENT, "mop.nat-pagle.flying-tiger-gourami")] == nil, "a special daily never seen -> no row")

    -- cooldown-ready: current character first, one per cooldown, cap 3.
    local cooldowns = Interest(result.opportunities, I.cooldown)
    Check(#cooldowns == 3, "cooldown-ready capped at 3")
    local cloth = map[CooldownID(CURRENT, CLOTH)]
    Check(cloth and cloth.kind == "craft" and cloth.priority == 1 and cloth.scope == "character" and cloth.baseKey == "cooldown:" .. CLOTH,
        "current cooldown: craft, priority 1, scope character")
    Check(map[CooldownID(CURRENT, SILK)] and map[CooldownID(CURRENT, STEEL)] and map[CooldownsID(ALT)] == nil,
        "three current cooldowns push the other character out")

    -- todo-others.
    local others = Interest(result.opportunities, I.others)
    Check(#others == 2, "todo-others: ALT and ALT2 only: " .. #others)
    local alt = map[OthersID(ALT)]
    Check(alt and alt.scope == "account" and alt.priority == 2 and alt.who[1] == ALT and alt.kind == "do" and alt.baseKey == "todo-others:" .. ALT,
        "ALT: account scope, priority 2 (resets within 24 h)")
    Check(#alt.detail == 2 and alt.title == Todo:T("OPPORTUNITIES.MANY", alt.detail[1], 2), "ALT detail lists its two items")
    local altDetail = table.concat(alt.detail, "|")
    Check(altDetail:find("诺米", 1, true) and altDetail:find("CTM", 1, true) and not altDetail:find("裁缝", 1, true),
        "ALT: Nomi + proven CTM cooking; unobserved Darkmoon skipped: " .. altDetail)
    local alt2 = map[OthersID(ALT2)]
    Check(alt2 and alt2.priority == 3 and #alt2.detail == 1, "ALT2: only Darkmoon (resets Thursday) -> priority 3")
    Check(others[1].id == alt.id, "priority 2 before priority 3")
    Check(map[OthersID(NEWBIE)] == nil and map[CooldownsID(NEWBIE)] == nil, "never observed character -> nothing")
    Check(map[CooldownsID(ALT2)] == nil and Todo.Snapshot:GetCharacter(ALT2).activities[CLOTH].state == "unknown",
        "a cooldown never observed (state unknown) is not ready -> no row")
    Check(map[OthersID(HIDDEN)] == nil and map[CooldownsID(HIDDEN)] == nil, "character hidden in Core -> nothing")

    -- Seen from ALT: ALT is current, CURRENT is "others".
    local fromAlt = ByID(Evaluate(core, ALT).opportunities)
    Check(fromAlt[TodoID(ALT, "mop.nomi")] and fromAlt[TodoID(ALT, "mop.nomi")].title == Todo:T("OPPORTUNITIES.TURN_IN", "诺米·第3课：烤鱼干"),
        "objective complete -> turn in")
    Check(fromAlt[CooldownID(ALT, CLOTH)] and fromAlt[CooldownsID(CURRENT)] and fromAlt[CooldownsID(CURRENT)].priority == 2
        and fromAlt[CooldownsID(CURRENT)].scope == "account" and #fromAlt[CooldownsID(CURRENT)].detail == 3
        and fromAlt[CooldownsID(CURRENT)].title == Todo:T("OPPORTUNITIES.COOLDOWNS_MANY", fromAlt[CooldownsID(CURRENT)].detail[1], 3),
        "other character's cooldowns: one account row, priority 2, detail lists each")
    Check(fromAlt[OthersID(CURRENT)] and #fromAlt[OthersID(CURRENT)].detail == 5, "CURRENT seen as other: 5 items in detail (two Darkmoon professions): " .. table.concat(fromAlt[OthersID(CURRENT)] and fromAlt[OthersID(CURRENT)].detail or {}, "|"))

    -- Interests not requested -> nothing for them.
    Check(#Evaluate(core, CURRENT, {}).opportunities == 0, "no interests -> nothing")
    Check(#Interest(Evaluate(core, CURRENT, { { id = I.others } }).opportunities, I.current) == 0, "only requested interests")

    -- Todo's level filter and Core admission.
    Todo.db.settings.levelExpr = ">=80"
    Check(ByID(Evaluate(core, CURRENT).opportunities)[OthersID(ALT2)] == nil, "Todo level filter excludes ALT2 (level 10)")
    Todo.db.settings.levelExpr = ""

    -- Monitoring settings.
    Todo.Settings:SetMonitoringItemEnabled("nomi", "mop.nomi", false)
    map = ByID(Evaluate(core, CURRENT).opportunities)
    Check(map[TodoID(CURRENT, "mop.nomi")] == nil and map[TodoID(CURRENT, "mop.darkmoon-faire.29506")] ~= nil,
        "Nomi monitoring off -> no Nomi row; the next item moves up")
    Check(#map[OthersID(ALT)].detail == 1, "Nomi off also leaves the other character's row")
    Todo.Settings:SetMonitoringItemEnabled("nomi", "mop.nomi", true)
    Todo.Settings:SetMonitoringGroupEnabled("profession-cooldown", false)
    Check(#Interest(Evaluate(core, CURRENT).opportunities, I.cooldown) == 0, "cooldown group off -> no cooldown rows")
    Todo.Settings:SetMonitoringGroupEnabled("profession-cooldown", true)
    Todo.Settings:SetMonitoringItemEnabled("darkmoon-faire", "mop.darkmoon-faire.29520", false)
    Check(ByID(Evaluate(core, CURRENT).opportunities)[OthersID(ALT2)] == nil, "Darkmoon tailoring off -> ALT2 has nothing")
    Todo.Settings:SetMonitoringItemEnabled("darkmoon-faire", "mop.darkmoon-faire.29520", true)

    -- Through TaskHub: login evaluates; groups; hub rows.

    Settle()
    local calls = O.stats.evaluateCalls
    state.map = 390 -- a new context: TaskHub's per-context cache cannot answer
    hub.event("PLAYER_ENTERING_WORLD", true, false)
    hub.run(2)
    Check(O.stats.evaluateCalls > calls, "login trigger evaluates the provider")
    local snapshot = O:GetSnapshot()
    local ids = SnapshotIDs(snapshot)
    Check(ids[TodoID(CURRENT, "mop.nomi")] == "current" and ids[CooldownID(CURRENT, CLOTH)] == "current" and ids[OthersID(ALT)] == "others",
        "TaskHub groups current / others: " .. Encode(ids))
    local rows = hubAddon.HubFeed:GetRows({})
    Check(#rows.rows > 0, "hub shows rows for a character with Todo tasks: " .. #rows.rows)
    local texts = {}
    for _, row in ipairs(rows.rows) do texts[#texts + 1] = row.text end
    local joined = table.concat(texts, "|")
    Check(joined:find(Todo:T("OPPORTUNITIES.DO", "诺米·第2课：方便面"), 1, true) and joined:find(Todo:T("OPPORTUNITIES.CRAFT", "神纹布"), 1, true),
        "hub rows include the Nomi task and the cloth cooldown")
    Check(rows.attentionCount >= 3, "ready current cooldowns are high priority")

    -- bags / zone never call the provider; reset does.
    calls = O.stats.evaluateCalls
    state.bags = { 1, 2, 3 }
    hub.event("BAG_UPDATE_DELAYED")
    state.map = 371
    hub.event("ZONE_CHANGED_NEW_AREA")
    hub.run(3)
    Check(O.stats.evaluateCalls == calls, "bags and zone triggers do not call the provider")
    hubAddon.Context:Queue("reset", { resetKind = "daily" })
    hub.run(1)
    Check(O.stats.evaluateCalls == calls + 1, "reset trigger evaluates the provider")

    -- Todo commit -> NotifyChanged -> TaskHub refresh; unchanged commit is quiet.
    local notices = 0
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", "todo-spec", function(_, descriptor)
        if descriptor.providerID == PROVIDER then notices = notices + 1 end
    end)
    Settle()
    notices = 0
    Todo:NotifyChanged()
    Settle()
    Check(notices == 0, "a commit without a result change does not notify")
    state.log = { { id = 31443, label = "Nat", complete = true } }
    special:ObserveCharacter(CURRENT)
    Settle()
    Check(notices == 1, "a Todo observation that changes the result notifies once")
    ids = SnapshotIDs(O:GetSnapshot())
    map = ByID(Evaluate(core, CURRENT).opportunities)
    local nat = map[TodoID(CURRENT, "mop.nat-pagle.flying-tiger-gourami")]
    Check(nat and nat.title:find(Todo:T("OPPORTUNITIES.TURN_IN", ""), 1, true) ~= nil, "observed special daily now listed")
    Check(ids[TodoID(CURRENT, "mop.nomi")] ~= nil, "TaskHub refreshed after NotifyChanged")
    -- Hand-in removes the row.
    special:RecordTurnIn(CURRENT, 31443)
    Settle()
    Check(ByID(Evaluate(core, CURRENT).opportunities)[TodoID(CURRENT, "mop.nat-pagle.flying-tiger-gourami")] == nil,
        "completed item -> no row")

    -- Reset priority: within 3 h of the 07:00 reset -> priority 1 + expiresAt.
    local resetAt = Todo.Model.Schedule:NextResetAt(Todo:Now(), 7)
    hub.run(resetAt - 2.5 * 3600 - hub.server)
    notices = 0
    Settle()
    Check(notices == 1, "the 3-hour boundary re-notifies without a Todo change")
    map = ByID(Evaluate(core, CURRENT).opportunities)
    nomi = map[TodoID(CURRENT, "mop.nomi")]
    Check(nomi and nomi.priority == 1 and nomi.expiresAt == resetAt, "within 3 h: priority 1, expiresAt = reset")
    -- Only the weekly Darkmoon items left: they keep priority 2.
    for _, id in ipairs({ "tbc.fishing-daily", "wlk.fishing-daily" }) do Todo.Settings:SetMonitoringItemEnabled("fishing-daily", id, false) end
    Todo.Settings:SetMonitoringItemEnabled("nomi", "mop.nomi", false)
    local darkmoon = ByID(Evaluate(core, CURRENT).opportunities)[TodoID(CURRENT, "mop.darkmoon-faire.29520")]
    Check(darkmoon and darkmoon.priority == 2 and darkmoon.expiresAt == nil, "weekly Darkmoon keeps priority 2 near the daily reset")
    for _, id in ipairs({ "tbc.fishing-daily", "wlk.fishing-daily" }) do Todo.Settings:SetMonitoringItemEnabled("fishing-daily", id, true) end
    Todo.Settings:SetMonitoringItemEnabled("nomi", "mop.nomi", true)
    Settle()
    hub.run(1)
    snapshot = O:GetSnapshot()
    local hubNomi
    for _, o in ipairs(snapshot.groups.current) do if o.id == TodoID(CURRENT, "mop.nomi") then hubNomi = o end end
    Check(hubNomi and hubNomi.priority == 1 and hubNomi.expiresAt == resetAt, "TaskHub carries priority 1 and expiresAt")
    local hubRows = hubAddon.HubFeed:GetRows({})
    local expiring = false
    for _, row in ipairs(hubRows.rows) do if row.expiresAt == resetAt then expiring = true end end
    Check(expiring, "hub row carries expiresAt")

    -- Activate openSource: the Todo page focused on the character and item column.
    local view = core.AccountView
    local focused
    local original = Todo.FocusTodoPage
    Todo.FocusTodoPage = function(self, characterID, itemID, groupID)
        focused = { characterID = characterID, itemID = itemID, groupID = groupID }
        return original(self, characterID, itemID, groupID)
    end
    local activated = O:Activate(TodoID(CURRENT, "mop.nomi"), "openSource")
    Check(activated and activated.opened == true, "Activate returns a result")
    Check(focused and focused.characterID == CURRENT and focused.itemID == "mop.nomi" and focused.groupID == "nomi",
        "focus on the character and the Nomi column")
    Check(view.frame and view.frame:IsShown() and view.activePageID == "todo", "Todo page is open")
    Check(Todo.pendingFocus == nil, "the focus was applied by the page render")
    local instance = view.frame.instances and view.frame.instances.todo
    Check(instance and instance.focusedCharacterID == CURRENT and instance.focusedItemID == "mop.nomi", "focused row recorded by the page")
    view.frame:Hide()
    focused = nil
    Check(CallProvider(core, "Activate", { opportunityID = CooldownID(CURRENT, CLOTH), action = "openSource" })
        and focused.itemID == CLOTH and focused.groupID == "profession-cooldown", "cooldown row focuses the profession column")
    view.frame:Hide()
    Evaluate(core, CURRENT)
    Check(CallProvider(core, "Activate", { opportunityID = OthersID(ALT), action = "openSource" }) and focused.characterID == ALT
        and focused.itemID ~= nil, "other character row focuses that character and its first item")
    view.frame:Hide()
    P.focus = {}
    Check(CallProvider(core, "Activate", { opportunityID = OthersID(ALT2), action = "openSource" }) and focused.characterID == ALT2,
        "stable id activates without a previous Evaluate")
    view.frame:Hide()
    Check(CallProvider(core, "Activate", { opportunityID = "nope", action = "openSource" }) == nil, "unknown id refused")
    Check(CallProvider(core, "Activate", { opportunityID = OthersID(ALT), action = "mapPin" }) == nil, "unsupported action refused")
    Todo.FocusTodoPage = original

    -- After the reset the expired rows leave TaskHub.
    hub.run(resetAt + 60 - hub.server)
    snapshot = O:GetSnapshot()
    for _, o in ipairs(snapshot.groups.current) do
        Check(not o.expiresAt or o.expiresAt > hub.server, "no expired row after the reset: " .. o.id)
    end

    -- Shutdown leaves no provider.
    P:Shutdown()
    Check(#core.Contracts:List("action.opportunities", { major = 1 }) == 0, "Shutdown unregisters")
    Todo:NotifyChanged(); hub.flush()
    Check(P:Initialize() and P.ref ~= nil, "re-initialize after shutdown")
    print("Mists done")
end

---------------------------------------------------------------------------
-- Gate: older Core or missing business-providers -> no provider, the rest
-- of Todo still initializes, TaskHub sees no Todo source.
---------------------------------------------------------------------------
for _, case in ipairs({
    { name = "API15", apply = function(_, core) core.API_VERSION = 15 end, restore = function(_, core) core.API_VERSION = 16 end },
    { name = "no business-providers", apply = function(_, core)
        local has = core.HasCapability
        core._specHas = has
        core.HasCapability = function(self, name, version)
            if name == "business-providers" and debug.getinfo(2, "S").source:find("Opportunities", 1, true) then return false end
            return has(self, name, version)
        end
    end, restore = function(_, core) core.HasCapability = core._specHas end },
}) do
    local label = "gate (" .. case.name .. ")"
    local hub, Todo = Boot(case.apply, case.restore)
    local core = hub.core
    Check(Todo.Opportunities.ref == nil, label .. ": provider not registered")
    Check(#core.Contracts:List("action.opportunities", { major = 1 }) == 0, label .. ": no action.opportunities provider")
    Check(#hub.addon.Opportunities:GetProviderStatus() == 0, label .. ": TaskHub has no Todo source")
    Check(core.AccountView._pages.todo ~= nil, label .. ": Todo page still registered")
    Check(#core.Contracts:List("action.todo", { major = 1 }) == 3, label .. ": old action.todo sources unaffected")
    Todo:NotifyChanged(); hub.flush()
    Todo.Opportunities:Changed()
    Check(true, label .. ": NotifyChanged is a no-op")
end

C.Done()
