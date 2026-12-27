-- Repository root: lua.exe _NonRelease/DEV039/PilotSpec.lua (Lua 5.1)
-- Real target manifests and contracts. Only client inputs and saved learning
-- snapshots are synthetic. Keep automatic observations before any manual read-through.
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local ME, ALT = "Player-Hub-1", "Player-Alt-A"
local PROF, RECIPE, PRODUCT, COUNT = 129, 7929, 6451, 4
local CRAFT, VAULT = "YiboCrafting:targets", "YiboVault:targets"

local function Load(h, target, name)
    local private = {}
    for line in io.lines(name .. "/" .. name .. "_" .. target .. ".toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then
            local chunk = assert(loadfile(name .. "/" .. line:gsub("\\", "/")))
            setfenv(chunk, h.env); chunk(name, private)
        end
    end
    h.event("ADDON_LOADED", name)
    return h.env[name]
end

local function Drain(h)
    for _ = 1, 50 do
        h.run(4)
        if #h.env.TEST_TIMERS == 0 and #h.timers == 0 then return end
        h.flush()
    end
    error("timers did not settle")
end

local function Roster(h, target, craft)
    local characters = h.core.Database:GetDB().characters.byID
    local alt = h.core.Defaults:Copy(characters[ME])
    alt.id, alt.name, alt.seenOrder = ALT, "Alt", 2
    alt.domains.identity.data.id, alt.domains.identity.data.name = ALT, alt.name
    characters[ALT] = alt
    for _, id in ipairs({ ME, ALT }) do
        characters[id].domains.professions = { state = "known", revision = 1, updatedAt = h.server, schemaVersion = 1,
            data = { professions = { { id = PROF, name = "First Aid", skillLevel = 300, maxSkillLevel = 450 } } } }
    end
    h.core.Characters:InvalidateAllCache()
    return function(id, learned)
        local p = {}
        if target == "Forever" then
            p.observedAt = h.server
            p.recipes = { [RECIPE] = { recipeID = RECIPE, name = "Bandage", learned = learned, observedAt = h.server } }
        else
            p.learnedRecipeIDs = {}
            p.recipeSpellSnapshot = { source = "IsPlayerSpell", catalogVersion = craft.RecipeCatalog.catalogVersion,
                states = { [RECIPE] = learned } }
        end
        craft.Store.db.characters[id] = { professions = { [PROF] = p } }
        craft.GoalTargets:RecipeStatesChanged(id, PROF)
    end
end

local function Run(target)
    local h = H.Boot(target, { guid = ME })
    local env, core, hub = h.env, h.core, h.addon
    local contracts, needs = core.Contracts, hub.Needs
    local stock = 0
    env.GetServerTime = function() return math.floor(h.server) end
    -- Forever samples the profession domain again on BAG_UPDATE_DELAYED.
    env.GetProfessions = function() return nil, nil, nil, nil, nil, 1 end
    env.GetProfessionInfo = function() return "First Aid", nil, 300, 450, nil, nil, PROF end
    env.GetTime = function() return h.now end
    env.NUM_BAG_SLOTS = 4
    env.C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
        GetContainerItemInfo = function(bag, slot)
            if bag == 0 and slot == 1 and stock > 0 then return { itemID = PRODUCT, stackCount = stock } end
            if bag == 0 and slot == 2 then return { itemID = 4306, stackCount = 6 } end
        end,
    }
    local craft = Load(h, target, "YiboCrafting")
    local vault = Load(h, target, "YiboVault")
    h.event("PLAYER_LOGIN"); h.event("PLAYER_ENTERING_WORLD")
    Drain(h)
    assert(craft.initialized and vault.initialized and craft.Opportunities.ref and vault.Opportunities.ref)
    local learn = Roster(h, target, craft)
    learn(ME, true); learn(ALT, true)
    local function Bags(n)
        stock = n
        for bag = 0, 4 do h.event("BAG_UPDATE", bag) end
        h.event("BAG_UPDATE_DELAYED"); Drain(h)
    end
    Bags(0)
    local demands = assert(contracts:Resolve("action.demands", { major = 1 }))
    local function Add(id, mode)
        local result = assert(contracts:Call("YiboCrafting", demands, "Add", { intent = {
            providerID = CRAFT, objectID = RECIPE, scope = { mode = id and "character" or "account", characterID = id },
            conditions = { professionID = PROF, outputItemID = PRODUCT, quantity = COUNT, mode = mode,
                executorMode = id and "character" or "any", realmScope = not id and "all" or nil } } }))
        assert(result.id, "unexpected configuration required")
        return result
    end
    local function Size()
        return #assert(contracts:Call("YiboCrafting", demands, "Query", {})).needs
    end
    local outer, inner, queries, changes, relay = 0, 0, 0, 0, 0
    local evaluations, evaluate = 0, needs.Evaluate
    function needs:Evaluate(...)
        evaluations = evaluations + 1
        return evaluate(self, ...)
    end
    local call, query = contracts.Call, vault.Items.Query
    function contracts:Call(caller, ref, method, request)
        if method == "Evaluate" and ref.providerID == CRAFT then outer = outer + 1 end
        if method == "Evaluate" and ref.providerID == VAULT and caller == "YiboCrafting" then inner = inner + 1 end
        return call(self, caller, ref, method, request)
    end
    function vault.Items:Query(options, ...)
        if options.itemID == PRODUCT then queries = queries + 1 end
        return query(self, options, ...)
    end
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", h, function(_, ref, change)
        if ref.providerID == VAULT then changes = changes + 1 end
        if ref.providerID == CRAFT and change.reason == "holding-source-changed" then relay = relay + 1 end
    end)
    local function Report(label, id)
        local n = assert(needs:Get(id))
        local e = n.evaluation
        local t = e and e.task
        print(target, label, n.state, t and t.freshness.state or (e and e.reason or "unevaluated"),
            t and t.item and tostring(t.item.quantity) or "-", "craft/vault/query=" .. outer .. "/" .. inner .. "/" .. queries,
            "Needs:Evaluate=" .. evaluations, "notify(V/holding)=" .. changes .. "/" .. relay, "needs=" .. Size())
        return n, t
    end
    local id = Add(ME, "holding").id
    Drain(h)
    Report("AUTO Add", id)
    local again = Add(ME, "holding")
    assert(again.existing and again.id == id and Size() == 1)
    local function Suggestion(key, who)
        local found = 0
        for _, row in ipairs(hub.Opportunities:Collect()) do
            if row.needID == key and row.kind == "craft" then
                found = found + 1
                assert(row.items[1] == PRODUCT and #row.who == 1 and row.who[1] == who, "wrong product or crafter")
                assert(row.detail[1] == core.Locale:Get("YiboCrafting", "OPPORTUNITY.NEED_LINE", needs:Get(key).title, COUNT), "wrong quantity")
            end
        end
        assert(found == 1, "craft suggestions: " .. found)
    end
    Suggestion(id, ME)
    local before, forwarded = changes, relay
    Bags(COUNT)
    local auto = Report("AUTO bags=4", id)
    assert(changes > before and relay > forwarded, "missing inventory notification")
    if auto.state ~= "completed" then print(target, "GAP: no automatic completion after bag events") end

    -- Explicit consumer call, never invalidate the cache here.
    local function Evaluate(label, key, expected)
        local a, b, q = outer, inner, queries
        local calls = needs:Evaluate()
        local n, task = Report("MANUAL " .. label, key)
        assert(calls == 1 and outer == a + 1 and inner == b + expected and queries == q + expected, label .. " call counts")
        return n, task
    end
    local done, task
    if auto.state == "completed" then done, task = auto, auto.evaluation.task
    else done, task = Evaluate("bags=4", id, 1) end
    assert(done.state == "completed" and task.state == "completed" and task.freshness.state == "known" and task.item.quantity == COUNT)
    local other = Add(ALT, "holding").id
    local casts = Add(ME, "craft-times").id
    assert(other ~= id and casts ~= id and other ~= casts and Size() == 3)
    Drain(h); Suggestion(other, ALT)
    Evaluate("isolated", other, 1)
    assert(needs:Get(other).state == "active" and needs:Get(casts).state == "active")
    assert(needs:Remove(other)); assert(needs:Remove(casts))
    learn(ALT, false); Bags(0)
    local any = Add(nil, "holding").id
    Drain(h)
    local function Zero(label)
        local n, t = Evaluate(label, any, 1)
        assert(n.state == "active" and t.freshness.state == "known" and t.item.quantity == 0)
    end
    Zero("zero")
    local a, b, q = outer, inner, queries
    assert(needs:Evaluate() == 0 and outer == a and inner == b and queries == q)
    Report("MANUAL cache hit", any)
    learn(ME, false); Drain(h)
    local n, t = Evaluate("no candidate", any, 0)
    assert(n.state == "active" and t.readiness == "unknown" and t.freshness.state == "unavailable" and t.item.quantity == nil)
    learn(ME, true); Drain(h); Zero("learned again")
    for _, addon in ipairs({ vault, craft }) do
        local source = addon.GoalTargets
        local revision = needs:Get(any).revision
        assert(contracts:Unregister(addon.NAME, source.ref)); Drain(h)
        if addon == vault then
            local _, missing = Evaluate("Vault absent", any, 0)
            assert(missing.freshness.state ~= "known")
        else
            assert(needs:Evaluate() == 0 and needs:GetEvaluation(any).unavailable)
            Report("MANUAL Crafting absent", any)
        end
        assert(needs:Get(any).state == "active" and needs:Get(any).revision == revision)
        source.ref = assert(contracts:Register(addon.NAME, source.definition)); Drain(h)
        Zero(addon.NAME .. " restored")
        assert(needs:Get(any).revision == revision and Size() == 2)
    end
    print(target, "manual checks passed; automatic completion=" .. tostring(auto.state == "completed"))
    return auto.state == "completed"
end

local ok, automatic = true, true
for _, target in ipairs({ "Mists", "Forever" }) do
    local passed, result = xpcall(function() return Run(target) end, debug.traceback)
    if not passed then ok = false; print(target, result)
    elseif not result then automatic = false end
end
assert(ok, "pilot assertions failed")
assert(automatic, "automatic completion missing; manual evaluation is not an automatic pass")
