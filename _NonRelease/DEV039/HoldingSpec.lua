-- From repository root: lua5.1 _NonRelease/DEV039/HoldingSpec.lua
-- Separate globals/registries per target. Fixture supplies client APIs and a
-- Mists TaskHub (not exercised); select Core readers, catalog and Vault branch.
-- No TOC/startup, real scans, SavedVariables, scheduler or timing claims.
local function Run(target)
    local forever = target == "Forever"
    YiboCore = { _private = { target = { id = target, requireGUID = forever, legacyImports = not forever } } }
    local F = dofile("_NonRelease/TaskGoalIntegration/Fixture.lua")
    local contracts, eq = F.Core.Contracts, F.Equal
    for _, character in ipairs(F.characters) do
        if forever then character.realm = nil end
        F.domains[character.id] = { state = "known", data = { professions = { { id = 197 } } } }
    end
    local recipes, learned = {}, { C = true, D = true }
    for i = 1, 8 do
        recipes[100 + i] = forever and { products = { 200 + i } } or { outputItemIDs = { 200 + i } }
    end
    F.Register("YiboCrafting", forever and 16 or 13)
    YiboCrafting = { NAME = "YiboCrafting", RecipeCatalog = forever and { [197] = recipes } or { professions = { [197] = recipes } },
        Store = { db = {}, GetRecipeState = function(_, id) return learned[id] and "learned" or "unknown" end } }
    dofile("YiboCrafting/Locales/Targets.lua")
    dofile("YiboCrafting/Common/GoalTargets.lua")
    local craft = YiboCrafting.GoalTargets
    assert(craft:Initialize())

    local stock, counts, expires
    F.Register("YiboVault", 13)
    YiboVault = { NAME = "YiboVault", Core = F.Core, Target = { id = target }, db = {},
        Copy = function(v) return F.Core.Defaults:Copy(v) end, Now = function() return F.clock end,
        Print = function(_, message) error(message) end }
    F.Localize("YiboVault", { "zh", "en" })
    NUM_BAG_SLOTS = 4
    YiboVault.Items = { GetRevision = function() return 1 end }
    function YiboVault.Items:Query(options)
        eq(table.concat(options.sources, ","), "bags", "bags only")
        eq(options.includeStale, false, "exclude stale")
        eq(#options.scope.characterIDs, 1, "single inventory owner")
        local id = options.scope.characterIDs[1]
        local key = options.itemID .. ":" .. id
        counts.queries[key] = (counts.queries[key] or 0) + 1
        local value = stock[id]
        if value == nil then return nil end
        local locations = {}
        if value ~= "empty-coverage" then
            for bag = 0, (value == "subset" and 0 or 4) do
                locations[tostring(bag)] = { status = value == 0 and "known-empty" or "known", observedAt = F.clock, completedScan = true }
            end
            if value == "stale" then locations["0"].status = "stale" end
        end
        return { coverage = { bags = { [id] = { locations = locations } } }, totals = { totalQuantity = tonumber(value) or 0 } }
    end
    dofile("YiboVault/GoalTargets.lua")
    local vault = YiboVault.GoalTargets
    local list, call, evaluate = contracts.List, contracts.Call, vault.Evaluate
    function contracts:List(name, ...)
        counts.list = counts.list + 1
        eq(name, "action.targets")
        return list(self, name, ...)
    end
    function contracts:Call(owner, ref, method, request)
        counts.call = counts.call + 1
        eq(owner, "YiboCrafting"); eq(ref.providerID, vault.PROVIDER); eq(method, "Evaluate")
        local result, err = call(self, owner, ref, method, request)
        return assert(result, err)
    end
    function vault:Evaluate(request)
        counts.evaluate = counts.evaluate + 1
        eq(#request.goals, 1, "one goal per Vault request")
        local goal = request.goals[1]
        eq(goal.intent.conditions.mode, "once"); eq(goal.intent.conditions.quantity, 4)
        local result = evaluate(self, request)
        -- Vault emits coverage, not validUntil. Inject only this optional
        -- contract field to exercise Crafting's strict expiry boundary.
        if expires then result.evaluations[goal.id].task.freshness.validUntil = expires end
        return result
    end
    local function Goal(i, id)
        local intent = { providerID = craft.PROVIDER, objectID = 100 + i,
            scope = id and { mode = "character", characterID = id } or { mode = "account" },
            conditions = { professionID = 197, outputItemID = 200 + i, mode = "holding", quantity = 4,
                executorMode = id and "character" or "any", realmScope = "all" } }
        return { id = "g" .. i, intent = assert(craft:Normalize({ intent = intent })).intent }
    end
    -- Measure inside one real Crafting Evaluate, excluding setup/TaskHub.
    local function Check(label, goals, ids, input, expected, quantity, absent)
        stock, counts = input, { list = 0, call = 0, evaluate = 0, queries = {} }
        local result = craft:Evaluate({ goals = goals })
        local n = absent and 0 or #goals * #ids
        eq(counts.list, 1, label); eq(counts.call, n, label); eq(counts.evaluate, n, label)
        for i, goal in ipairs(goals) do
            local task = assert(result.evaluations[goal.id].task, label)
            eq(task.state, expected == "done" and "completed" or "active", label)
            eq(task.readiness, expected == "done" and "not-applicable" or expected, label)
            eq(task.freshness.state, expected == "unknown" and "partial" or "known", label)
            eq(task.item.quantity, quantity, label)
            eq(task.item.itemID, 200 + i, label)
            for _, id in ipairs(ids) do
                local key = task.item.itemID .. ":" .. id
                eq(counts.queries[key], not absent and 1 or nil, label .. " " .. key)
                counts.queries[key] = nil
            end
        end
        eq(next(counts.queries), nil, "unexpected inventory query")
        print(string.format("%s %s %dx%d List/Call/Vault.Evaluate=%d/%d/%d", target, label, #goals, #ids, counts.list, counts.call, counts.evaluate))
    end
    local one, any = { Goal(1, "C") }, { Goal(1) }
    local c, cd = { "C" }, { "C", "D" }
    Check("missing", one, c, {}, "unknown", 0, true)
    assert(vault:Initialize())
    Check("single", one, c, { C = 4 }, "done", 4)
    Check("zero", one, c, { C = 0, D = 4 }, "preparation", 0)
    Check("unknown", one, c, {}, "unknown", 0)
    Check("stale", one, c, { C = "stale" }, "unknown", 0)
    Check("uncovered", one, c, { C = "empty-coverage" }, "unknown", 0)
    -- Forever trusts a nonempty enumerated batch; Mists requires bags 0..4.
    Check("subset", one, c, { C = "subset" }, forever and "preparation" or "unknown", 0)
    Check("split", any, cd, { C = 2, D = 2 }, "preparation", 2)
    Check("partial", any, cd, { C = 2 }, "unknown", 2)
    Check("winner", any, cd, { D = 4 }, "done", 4)
    expires = F.clock + 1
    Check("valid", one, c, { C = 4 }, "done", 4)
    F.clock = expires
    Check("expired", one, c, { C = 4 }, "unknown", 4)
    expires = nil
    local old = vault.ref
    assert(contracts:Unregister("YiboVault", old))
    Check("removed", any, cd, {}, "unknown", 0, true)
    -- Simulate provider teardown explicitly; Unregister does not clear owner state.
    vault.ref = nil
    assert(vault:Initialize()); assert(vault.ref ~= old)
    Check("restored", any, cd, { C = 4 }, "done", 4)
    Check("batch", { Goal(1), Goal(2), Goal(3) }, cd, { C = 1, D = 3 }, "preparation", 3)
    learned.F, learned.U = true, true
    local batch = {}
    for i = 1, 8 do batch[i] = Goal(i) end
    Check("batch", batch, { "C", "D", "F", "U" }, { C = 4, D = 0, F = 1, U = 2 }, "done", 4)
    -- An old observation is not evidence when no eligible character remains.
    YiboCrafting.Store.db.goalObservedAt = F.clock - 10
    learned = {}
    counts = { list = 0, call = 0, evaluate = 0, queries = {} }
    local empty = assert(craft:Evaluate({ goals = any }).evaluations.g1.task)
    eq(empty.readiness, "unknown"); eq(empty.state, "active")
    eq(#empty.execution.candidateCharacterIDs, 0)
    eq(empty.freshness.state, "unavailable"); eq(empty.freshness.observedAt, nil)
    eq(empty.item.itemID, 201); eq(empty.item.quantity, nil)
    eq(empty.reason, F.Core.Locale:Get("YiboCrafting", "NO_ELIGIBLE_CRAFTER"))
    eq(empty.summary, empty.reason)
    eq(counts.list, 1); eq(counts.call, 0); eq(counts.evaluate, 0)
    print(string.format("%s no-candidates 1x0 List/Call/Vault.Evaluate=%d/%d/%d readiness=%s freshness=%s quantity=%s",
        target, counts.list, counts.call, counts.evaluate, empty.readiness, empty.freshness.state, tostring(empty.item.quantity)))
    local cast = F.Core.Defaults:Copy(any)
    cast[1].intent.conditions.mode = "craft-times"
    local pending = assert(craft:Evaluate({ goals = cast }).evaluations.g1.task)
    eq(pending.freshness.state, "unavailable"); eq(pending.readiness, "unknown")
    eq(pending.reason, empty.reason); eq(pending.item, nil); eq(counts.call, 0)
    learned.C = true
    Check("eligible-again-zero", any, c, { C = 0 }, "preparation", 0)
    Check("eligible-again-done", any, c, { C = 4 }, "done", 4)
    F.Done("HoldingSpec " .. target)
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.loadfile = function(path) return setfenv(assert(loadfile(path)), env) end
    env.dofile = function(path) return env.loadfile(path)() end
    setfenv(Run, env)(target)
end
