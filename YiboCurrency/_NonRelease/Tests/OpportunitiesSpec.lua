-- YiboCurrency `action.opportunities` v1 provider (Common/Opportunities.lua)
-- on the real Core manifests (API16), the real YiboCurrency target manifests
-- and the real YiboTaskHub target manifests, for Mists and Forever.
-- Covers: registration and TaskHub discovery (interest type, default on,
-- triggers login + bags), thresholds (>= 95% priority 1, >= 90% priority 2,
-- below 90% nothing; holding and weekly caps, expired weekly progress),
-- current character (scope character, one per currency) vs other characters
-- (scope account, one per character with its currencies in detail), cap 3
-- per evaluation, baseKey, no cap data -> nothing (Forever), interest off,
-- login trigger and NotifyChanged refresh through TaskHub, Evaluate reads
-- cached data only, Activate openSource -> Currency page focused on the
-- currency row and character column, and the Core gate (API16 +
-- business-providers:1) leaving the rest of the addon working.
-- Run from the workspace root: lua YiboCurrency/_NonRelease/Tests/OpportunitiesSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboCurrency OpportunitiesSpec")
local Check = C.Check
local PROVIDER, INTEREST = "YiboCurrency:opportunities", "YiboCurrency:currency-cap"
local CURRENT, ALT, ALT2, NEWBIE = "Player-Hub-1", "Player-Hub-2", "Player-Hub-3", "Player-Hub-4"
local VALOR, JUSTICE, HONOR, CONQUEST = 396, 395, 392, 390

-- Loads and initializes YiboCurrency inside the TaskHub harness environment
-- (Core ready, TaskHub not loaded yet).  beforeAddon(env, core) is the gate hook.
local function LoadCurrency(target, env, core, state, beforeAddon)
    env.TEST_KEYS = { ctrl = false, alt = false, shift = false }
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsShiftKeyDown = function() return false end
    env.GetMoney = function() return 0 end
    -- Client-style digit grouping, so the spec sees the client formatter used.
    env.BreakUpLargeNumbers = function(value)
        local text = tostring(value)
        local result
        repeat result = text; text = text:gsub("^(%d+)(%d%d%d)", "%1,%2") until text == result
        return text
    end
    local db = core.Database:GetDB()
    for index, id in ipairs({ ALT, ALT2, NEWBIE }) do
        db.characters.byID[id] = { id = id, guid = id, name = "Alt" .. index, realm = "ProbeRealm", class = "DRUID", level = 10 }
        db.characters.seenOrder[id] = 10 + index
    end
    core.Characters:InvalidateAllCache()
    if beforeAddon then beforeAddon(env, core) end
    env.TEST_MESSAGES = {}
    for line in io.lines("YiboCurrency/YiboCurrency_" .. target .. ".toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then
            local chunk = assert(loadfile("YiboCurrency/" .. line)); setfenv(chunk, env); chunk("YiboCurrency", {})
        end
    end
    local Addon = env.YiboCurrency
    if target == "Mists" then state.ok = Addon.CoreIntegration:Initialize() else state.ok = Addon:Initialize() end
    state.Addon = Addon
end

local function Boot(target, beforeAddon, afterAddon)
    local state = {}
    local hub = H.Boot(target, { guid = CURRENT, configure = function(env, core)
        LoadCurrency(target, env, core, state, beforeAddon)
        if afterAddon then afterAddon(env, core) end
    end })
    Check(state.ok, target .. ": YiboCurrency initializes")
    Check(hub.addon.initialized, target .. ": YiboTaskHub initializes")
    hub.addon.Context:SetReaders({ combat = function() return false end, bagItems = function() return { 1 } end,
        uiMapID = function() return 1415 end })
    return hub, state.Addon
end

local function CallProvider(core, method, request)
    for _, descriptor in ipairs(core.Contracts:List("action.opportunities", { major = 1 })) do
        if descriptor.providerID == PROVIDER then return core.Contracts:Call("YiboCurrency", descriptor, method, request or {}) end
    end
    error("provider not registered")
end
local function Evaluate(core, characterID, interests)
    return CallProvider(core, "Evaluate", { trigger = "login", context = { characterID = characterID },
        interests = interests or { { id = INTEREST, params = {} } }, needs = {} })
end
local function ByID(list) local map = {}; for _, o in ipairs(list) do map[o.id] = o end; return map end
local function SnapshotIDs(snapshot)
    local ids = {}
    for group, list in pairs(snapshot.groups) do for _, o in ipairs(list) do ids[o.id] = group end end
    return ids
end
local function Count(map) local n = 0; for _ in pairs(map) do n = n + 1 end; return n end

---------------------------------------------------------------------------
-- Mists: cap data recorded by the scanner.
---------------------------------------------------------------------------
do
    local target = "Mists"
    local hub, Addon = Boot(target)
    local env, core, hubAddon = hub.env, hub.core, hub.addon
    local Store, O = Addon.Store, hubAddon.Opportunities
    local now = env.GetServerTime()
    local P = Addon.Opportunities
    Check(P.ref ~= nil, target .. ": provider registered with API16")
    Check(P:Initialize() and #core.Contracts:List("action.opportunities", { major = 1 }) == 1, target .. ": registration is idempotent")

    -- Contract surface.
    local types = CallProvider(core, "GetInterestTypes").types
    Check(#types == 1 and types[1].id == INTEREST and types[1].defaultEnabled == true
        and types[1].title == Addon:T("OPPORTUNITIES.INTEREST_TITLE"), target .. ": one interest type, default on, localized")
    local triggers = CallProvider(core, "GetTriggers").triggers
    Check(#triggers == 2 and triggers[1] == "login" and triggers[2] == "bags", target .. ": triggers login + bags")
    local status = O:GetProviderStatus()
    Check(#status == 1 and status[1].providerID == PROVIDER and table.concat(status[1].triggers, ",") == "bags,login",
        target .. ": TaskHub discovers the provider and its triggers")
    Check(hubAddon.Interests:IsEnabled(INTEREST), target .. ": TaskHub enables the interest by default")

    -- No data yet -> nothing.
    Check(#Evaluate(core, CURRENT).opportunities == 0, target .. ": no snapshots -> nothing")

    local function Cell(quantity, extra)
        local cell = { quantity = quantity, state = "known", observedAt = now, weeklyState = "unknown" }
        for key, value in pairs(extra or {}) do cell[key] = value end
        return cell
    end
    -- Current: Valor weekly 950/1000 (95%) -> p1; Justice 3700/4000 (92.5%) -> p2;
    -- Honor 3560/4000 (89%) -> nothing; Conquest 1000 with no cap -> nothing.
    assert(Store:Commit(CURRENT, "native", { moneyCopper = 100, moneyState = "known", currencies = {
        [VALOR] = Cell(500, { maxQuantity = 3000, weeklyQuantity = 950, maxWeeklyQuantity = 1000, weeklyResetAt = now + 86400, weeklyState = "known" }),
        [JUSTICE] = Cell(3700, { maxQuantity = 4000 }),
        [HONOR] = Cell(3560, { maxQuantity = 4000 }),
        [CONQUEST] = Cell(1000),
    } }, "known"))
    -- ALT: Honor 3700/4000 and Conquest exactly 90% -> one row listing both.
    assert(Store:Commit(ALT, "native", { moneyCopper = 100, moneyState = "known", currencies = {
        [HONOR] = Cell(3700, { maxQuantity = 4000 }), [CONQUEST] = Cell(3600, { maxQuantity = 4000 }),
        [JUSTICE] = Cell(10, { maxQuantity = 4000 }) } }, "known"))
    -- NEWBIE: nothing near a cap.
    assert(Store:Commit(NEWBIE, "native", { moneyCopper = 100, moneyState = "known", currencies = {
        [HONOR] = Cell(100, { maxQuantity = 4000 }) } }, "known"))

    local before = Store.db.revision
    local originalGetMoney, originalInfo = env.GetMoney, env.C_CurrencyInfo
    env.GetMoney = function() error("client read during Evaluate") end
    env.C_CurrencyInfo = nil
    local result = Evaluate(core, CURRENT)
    env.GetMoney, env.C_CurrencyInfo = originalGetMoney, originalInfo
    Check(Store.db.revision == before, target .. ": Evaluate only reads cached data")
    Check(result.complete == true and #result.opportunities == 3, target .. ": two current + one other character = " .. #result.opportunities)
    local map = ByID(result.opportunities)
    local valor = map[PROVIDER .. ":396:" .. CURRENT]
    Check(valor and valor.priority == 1 and valor.scope == "character" and valor.kind == "do" and valor.baseKey == "currency:396"
        and valor.who[1] == CURRENT and valor.interestID == INTEREST and valor.actions[1] == "openSource",
        target .. ": weekly cap >= 95% -> current, priority 1, kind do, baseKey")
    Check(valor.title == Addon:T("OPPORTUNITIES.SPEND", Addon:GetCatalogEntry("currency:396").title), target .. ": title 花掉/使用 X")
    Check(valor.detail[1] == Addon:T("FORMAT.WEEKLY", "950", "1,000"), target .. ": detail names the weekly cap: " .. tostring(valor.detail[1]))
    local justice = map[PROVIDER .. ":395:" .. CURRENT]
    Check(justice and justice.priority == 2 and justice.scope == "character" and justice.baseKey == "currency:395"
        and justice.detail[1] == Addon:T("FORMAT.HOLDING", "3,700", "4,000"), target .. ": holding cap >= 90% -> priority 2")
    Check(map[PROVIDER .. ":392:" .. CURRENT] == nil and map[PROVIDER .. ":390:" .. CURRENT] == nil,
        target .. ": below 90% or no cap data -> nothing")
    Check(result.opportunities[1].id == valor.id, target .. ": priority 1 first")
    local alt = map[PROVIDER .. ":character:" .. ALT]
    Check(alt and alt.scope == "account" and alt.priority == 2 and alt.who[1] == ALT and alt.kind == "do"
        and alt.baseKey == "currency:390+392", target .. ": other character -> one account opportunity, priority 2")
    local honorTitle, conquestTitle = Addon:GetCatalogEntry("currency:392").title, Addon:GetCatalogEntry("currency:390").title
    Check(#alt.detail == 2 and alt.detail[1] == Addon:T("OPPORTUNITIES.DETAIL_LINE", honorTitle, Addon:T("FORMAT.HOLDING", "3,700", "4,000"))
        and alt.detail[2] == Addon:T("OPPORTUNITIES.DETAIL_LINE", conquestTitle, Addon:T("FORMAT.HOLDING", "3,600", "4,000")),
        target .. ": detail lists each capped currency, highest first")
    Check(alt.title == Addon:T("OPPORTUNITIES.SPEND_MANY", honorTitle, 2), target .. ": multi-currency title: " .. alt.title)
    Check(map[PROVIDER .. ":character:" .. NEWBIE] == nil, target .. ": character below 90% -> nothing")

    -- Seen from ALT, ALT's currencies are "current" and CURRENT's are "others".
    local fromAlt = ByID(Evaluate(core, ALT).opportunities)
    Check(fromAlt[PROVIDER .. ":392:" .. ALT] and fromAlt[PROVIDER .. ":392:" .. ALT].scope == "character"
        and fromAlt[PROVIDER .. ":390:" .. ALT].priority == 2 and fromAlt[PROVIDER .. ":character:" .. CURRENT].scope == "account",
        target .. ": current vs other follows context.characterID")
    Check(fromAlt[PROVIDER .. ":character:" .. CURRENT].priority == 2, target .. ": other characters stay priority 2 even at >= 95%")

    -- Interest not requested -> nothing.
    Check(#Evaluate(core, CURRENT, {}).opportunities == 0, target .. ": disabled interest -> nothing")

    -- Through TaskHub: the login trigger evaluates; snapshot groups.
    hub.event("PLAYER_ENTERING_WORLD", true, false)
    hub.run(2)
    local snapshot = O:GetSnapshot()
    local ids = SnapshotIDs(snapshot)
    Check(ids[valor.id] == "current" and ids[justice.id] == "current" and ids[alt.id] == "others" and snapshot.total == 3,
        target .. ": TaskHub groups current / others")
    Check(snapshot.attentionCount == 1 and snapshot.othersByCharacter[ALT] == 1, target .. ": one priority-1, one other character")

    -- Cap 3: a fourth near-cap currency on the current character pushes the other row out.
    local data = Store.Copy(Store.db.characters[CURRENT].native.data)
    data.currencies[HONOR].quantity = 3900
    data.currencies[CONQUEST].maxQuantity, data.currencies[CONQUEST].quantity = 4000, 4000
    assert(Store:Commit(CURRENT, "native", data, "known"))
    result = Evaluate(core, CURRENT)
    map = ByID(result.opportunities)
    Check(#result.opportunities == 3, target .. ": at most 3 per evaluation")
    Check(map[PROVIDER .. ":390:" .. CURRENT] and map[PROVIDER .. ":390:" .. CURRENT].priority == 1 and map[valor.id]
        and map[PROVIDER .. ":392:" .. CURRENT] and map[alt.id] == nil, target .. ": current character first, highest first")
    -- NotifyChanged reached TaskHub (BUSINESS_CONTRACT_CHANGED -> refresh).
    hub.run(1)
    ids = SnapshotIDs(O:GetSnapshot())
    Check(ids[PROVIDER .. ":390:" .. CURRENT] == "current" and ids[alt.id] == nil and O:GetSnapshot().overflowTotal == 0,
        target .. ": a commit refreshes TaskHub through NotifyChanged")

    -- Expired weekly progress is not a cap fact.
    data = Store.Copy(Store.db.characters[CURRENT].native.data)
    data.currencies[VALOR].weeklyResetAt = now - 1
    data.currencies[HONOR].quantity, data.currencies[CONQUEST].quantity = 100, 100
    assert(Store:Commit(CURRENT, "native", data, "known"))
    map = ByID(Evaluate(core, CURRENT).opportunities)
    Check(map[valor.id] == nil and map[justice.id] ~= nil, target .. ": expired weekly progress -> no weekly opportunity")

    -- Activate openSource: Currency page opens on that row and character column.
    hub.run(1)
    local view = core.AccountView
    local focused
    local original = Addon.FocusCurrencyPage
    Addon.FocusCurrencyPage = function(self, entryID, characterID)
        focused = { entryID = entryID, characterID = characterID }
        return original(self, entryID, characterID)
    end
    local activated = O:Activate(justice.id, "openSource")
    Check(activated and activated.opened == true, target .. ": Activate returns a result")
    Check(focused and focused.entryID == "currency:395" and focused.characterID == CURRENT, target .. ": focus on the currency and character")
    Check(view.frame and view.frame:IsShown() and view.activePageID == "currency", target .. ": Currency page is open")
    Check(Addon.pendingFocus == nil, target .. ": the focus was applied by the page render")
    local instance = view.frame.instances.currency
    Check(instance and instance.focusedEntryID == "currency:395", target .. ": focused row recorded by the page")
    -- Another character's opportunity focuses its column; an unknown id is refused.
    view.frame:Hide()
    Evaluate(core, ALT)
    local otherID = PROVIDER .. ":character:" .. CURRENT
    Check(CallProvider(core, "Activate", { opportunityID = otherID, action = "openSource" }) and focused.characterID == CURRENT,
        target .. ": account opportunity focuses that character")
    Check(focused.entryID == "currency:395", target .. ": account opportunity focuses its highest currency row")
    focused = nil
    Check(CallProvider(core, "Activate", { opportunityID = justice.id, action = "openSource" }) and focused.entryID == "currency:395"
        and focused.characterID == CURRENT, target .. ": stable id activates after another evaluation")
    Check(CallProvider(core, "Activate", { opportunityID = "nope", action = "openSource" }) == nil, target .. ": unknown id refused")
    Check(CallProvider(core, "Activate", { opportunityID = otherID, action = "mapPin" }) == nil, target .. ": unsupported action refused")
    Addon.FocusCurrencyPage = original
    print(target .. " done")
end

---------------------------------------------------------------------------
-- Forever: native discovery records balances only -> nothing.
---------------------------------------------------------------------------
do
    local target = "Forever"
    local hub, Addon = Boot(target)
    local env, core, O = hub.env, hub.core, hub.addon.Opportunities
    local Store, P = Addon.Store, Addon.Opportunities
    local now = env.GetServerTime()
    Check(P.ref ~= nil, target .. ": provider registered with API16")
    local status = O:GetProviderStatus()
    Check(#status == 1 and status[1].providerID == PROVIDER, target .. ": TaskHub discovers the provider")
    Addon.Scanner.inWorld = true
    Store.db.characters[CURRENT] = { moneyCopper = 50000, observedAt = now }
    Store.freshID = CURRENT
    Store.db.characters[ALT] = { moneyCopper = 30000, observedAt = now - 3600 }
    Store.db.nativeDiscovery = { schema = 1, directory = { [515] = { id = 515, name = "Darkmoon Prize Ticket", icon = 134481, discoveredAt = now, updatedAt = now } },
        characters = { [CURRENT] = { [515] = { quantity = 9999, observedAt = now - 60, state = "known" } },
            [ALT] = { [515] = { quantity = 9999, observedAt = now - 60, state = "known" } } } }
    Store.freshObservationsID, Store.freshObservations = CURRENT, { [515] = { quantity = 9999, observedAt = now - 60, state = "known" } }
    local result = Evaluate(core, CURRENT)
    Check(result.complete == true and #result.opportunities == 0, target .. ": balances without cap data -> nothing")
    hub.event("PLAYER_ENTERING_WORLD", true, false)
    hub.run(2)
    Check(O:GetSnapshot().total == 0 and O.stats.evaluateCalls >= 1, target .. ": login evaluates and publishes nothing")

    -- The shared rule applies as soon as a Forever value carries cap fields.
    local getValue = Addon.GetValue
    Addon.GetValue = function(self, character, entry, projection)
        local value, state = getValue(self, character, entry, projection)
        if value and entry.source == "currency" then value.maxQuantity = 10000 end
        return value, state
    end
    local map = ByID(Evaluate(core, CURRENT).opportunities)
    Check(map[PROVIDER .. ":515:" .. CURRENT] and map[PROVIDER .. ":515:" .. CURRENT].priority == 1, target .. ": cap data -> current opportunity")
    Addon.GetValue = getValue
    print(target .. " done")
end

---------------------------------------------------------------------------
-- Gate: older Core or missing business-providers -> no provider, the rest
-- of the addon still initializes, TaskHub sees no Currency source.
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever" }) do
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
        local label = target .. " (" .. case.name .. ")"
        local hub, Addon = Boot(target, case.apply, case.restore)
        local core = hub.core
        Check(Addon.Opportunities.ref == nil, label .. ": provider not registered")
        Check(#core.Contracts:List("action.opportunities", { major = 1 }) == 0, label .. ": no action.opportunities provider")
        Check(#hub.addon.Opportunities:GetProviderStatus() == 0, label .. ": TaskHub has no Currency source")
        Check(core.AccountView._pages.currency ~= nil, label .. ": account page still registered")
        Addon.Opportunities:NotifyChanged()
        Addon:NotifyChanged()
        Check(true, label .. ": NotifyChanged is a no-op")
    end
end

C.Done()
