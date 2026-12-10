-- Infeasibility diagnosis, suggestion ordering, exclusive groups, apply/undo.
local T = ...
local Addon = T.Addon
local Model, Engine = Addon.Model, Addon.Engine

local function Scenario()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance", { keepExisting = true })
    Model.AddExisting(plan, { key = "pal", race = "HUMAN", class = "PALADIN", build = "PALADIN.holy",
        prof1 = "mining", prof2 = "enchanting" })
    Model.AddExisting(plan, { key = "mage", race = "GNOME", class = "MAGE", build = "MAGE.frost",
        prof1 = "tailoring", prof2 = "enchanting" })
    Model.AddExisting(plan, { key = "war", race = "HUMAN", class = "WARRIOR", build = "WARRIOR.arms",
        prof1 = "engineering.gnomish", prof2 = "blacksmithing.armor" })
    Model.AddExisting(plan, { key = "pri", race = "HUMAN", class = "PRIEST", build = "PRIEST.holy",
        prof1 = "leatherworking.tribal", prof2 = "alchemy" })
    Model.SetNewCount(plan, 1)
    -- With existing characters kept, only the single new character can
    -- tank, so two tanks are impossible.
    plan.constraints = {
        { kind = "role", role = "tank", min = 2 },
        { kind = "profession", node = "blacksmithing.weapon", min = 1 },
        { kind = "feed", from = "skinning" },
        { kind = "excludeClass", class = "DRUID" },
    }
    plan.preferences = { "fewerChanges", "coverage" }
    return plan, catalog
end

T.Case("infeasible scenario returns ranked suggestions", function()
    local plan, catalog = Scenario()
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "infeasible", "status")
    print(string.format("  infeasible: iterations=%d suggestions=%d truncated=%s",
        result.iterations, #result.suggestions, tostring(result.truncated)))
    T.Check(#result.suggestions > 0, "suggestions not empty")
    T.Check(#result.suggestions <= 5, "at most five suggestions")
    T.Check(#result.conflicts > 0, "conflicts reported")
    local lastRank = 0
    for i, s in ipairs(result.suggestions) do
        T.Check(s.rank >= lastRank, "suggestion " .. i .. " sorted by rank (" .. s.kind .. ")")
        lastRank = s.rank
        T.Check(type(s.estimate) == "table" and s.estimate.plans >= 1 and s.estimate.changes >= 0, "estimate " .. i)
        T.Check(type(s.apply) == "table" and #s.apply >= 1, "apply ops " .. i)
        T.Equal(Engine.SUGGESTION_RANK[s.kind] or s.rank, s.rank, "rank matches kind " .. i)
    end
    -- Relaxing and removing the tank condition are mutually exclusive.
    local relax, remove, add
    for _, s in ipairs(result.suggestions) do
        if s.kind == "relaxMin" then relax = s end
        if s.kind == "removeConstraint" then remove = s end
        if s.kind == "addCharacter" then add = s end
    end
    T.Check(relax and relax.target.index == 1 and relax.args.to == 1, "tank min 2 -> 1 suggested")
    T.Equal(result.suggestions[1], relax, "relaxMin is the first card")
    if remove then
        T.Equal(remove.exclusiveGroup, relax.exclusiveGroup, "same exclusive group for one condition")
        T.Check(select(2, Engine.ApplySuggestions(plan, { relax, remove })) == "exclusive", "combination refused")
    end
    T.Check(add and add.recommend and add.recommend.class, "add-character card with a recommendation")
    local applied = Engine.ApplySuggestions(plan, { relax })
    T.Equal(applied.constraints[1].min, 1, "apply wrote the relaxed min")
end)

T.Case("every single suggestion makes the plan solvable; undo restores", function()
    local plan, catalog = Scenario()
    local result = Engine.Solve(plan, catalog)
    for i, s in ipairs(result.suggestions) do
        local applied, undo = Engine.ApplySuggestions(plan, { s })
        T.Check(applied ~= nil, "apply " .. i)
        local solved = Engine.Solve(applied, catalog)
        T.Equal(solved.status, "ok", "suggestion " .. i .. " (" .. s.kind .. ") solves")
        if s.kind == "addCharacter" then
            T.Check(s.recommend and s.recommend.class and s.recommend.build and s.recommend.prof1,
                "addCharacter carries a recommended class/build/professions")
        end
        local restored = Engine.UndoSuggestions(applied, undo)
        T.Equal(Engine.Solve(restored, catalog).status, "infeasible", "undo " .. i .. " restores infeasibility")
        T.Equal(#restored.characters, #plan.characters, "undo " .. i .. " character count")
    end
    T.Equal(plan.options.keepExisting, true, "original plan untouched")
end)

T.Case("exclusive groups: two relaxations of one condition", function()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance", { keepExisting = true })
    Model.AddExisting(plan, { key = "pal", race = "HUMAN", class = "PALADIN", build = "PALADIN.protection",
        prof1 = "mining", prof2 = "enchanting" })
    Model.AddExisting(plan, { key = "mage", race = "GNOME", class = "MAGE", build = "MAGE.frost",
        prof1 = "tailoring", prof2 = "enchanting" })
    plan.constraints = { { kind = "role", role = "tank", min = 3 } }
    plan.preferences = { "fewerChanges" }
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "infeasible", "status")
    local byGroup = {}
    for _, s in ipairs(result.suggestions) do
        if s.exclusiveGroup then
            byGroup[s.exclusiveGroup] = byGroup[s.exclusiveGroup] or {}
            table.insert(byGroup[s.exclusiveGroup], s)
        end
    end
    local group = byGroup["constraint:1"]
    T.Check(group and #group >= 2, "relaxMin and removeConstraint share the condition's group")
    local relax, remove
    for _, s in ipairs(group or {}) do
        if s.kind == "relaxMin" then relax = s end
        if s.kind == "removeConstraint" then remove = s end
    end
    T.Check(relax and relax.args.to == 1, "relaxMin lowers to 1")
    T.Check(remove ~= nil, "remove suggested")
    local first = result.suggestions[1]
    T.Equal(first.kind, "relaxMin", "relaxMin ranks first")
    local newPlan, err = Engine.ApplySuggestions(plan, { relax, remove })
    T.Check(newPlan == nil and err == "exclusive", "exclusive suggestions cannot be combined")
end)

T.Case("combination suggestions when no single relaxation works", function()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance", { keepExisting = true })
    Model.AddExisting(plan, { key = "pri", race = "HUMAN", class = "PRIEST", build = "PRIEST.holy",
        prof1 = "tailoring", prof2 = "alchemy" })
    plan.constraints = {
        { kind = "role", role = "tank", min = 1 },
        { kind = "excludeClass", class = "WARRIOR" },
        { kind = "excludeClass", class = "PALADIN" },
        { kind = "excludeClass", class = "DRUID" },
    }
    plan.preferences = { "fewerChanges" }
    local result = Engine.Solve(plan, catalog, { comboLimit = 200 })
    T.Equal(result.status, "infeasible", "status")
    local hasSingle = false
    for _, s in ipairs(result.suggestions) do if not s.parts then hasSingle = true end end
    -- Removing the tank condition alone already solves it.
    T.Check(hasSingle, "single relaxation found")
    -- Make removal impossible by requiring both a tank and warrior-free
    -- roster with no free characters: only combos (add + unexclude) solve.
    plan.constraints = {
        { kind = "includeClass", class = "WARRIOR", min = 1 },
        { kind = "excludeClass", class = "WARRIOR" },
    }
    result = Engine.Solve(plan, catalog, { comboLimit = 200 })
    T.Equal(result.status, "infeasible", "contradiction infeasible")
    T.Check(#result.suggestions > 0, "suggestions exist")
    for _, s in ipairs(result.suggestions) do
        local applied = Engine.ApplySuggestions(plan, { s })
        T.Equal(Engine.Solve(applied, catalog).status, "ok", "suggestion " .. s.kind .. " solves")
    end
end)

T.Case("pairwise combination card", function()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance", { keepExisting = true })
    Model.AddExisting(plan, { key = "pri", race = "HUMAN", class = "PRIEST", build = "PRIEST.holy",
        prof1 = "tailoring", prof2 = "alchemy" })
    -- A tank and a dps are both required. Unlocking the priest gives dps but
    -- no tank; one new character gives one role; removing one condition
    -- leaves the other. Only pairs solve it.
    plan.constraints = {
        { kind = "role", role = "tank", min = 1 },
        { kind = "role", role = "dps", min = 1 },
    }
    plan.preferences = { "fewerChanges" }
    local result = Engine.Solve(plan, catalog, { comboLimit = 200 })
    T.Equal(result.status, "infeasible", "status")
    T.Check(#result.suggestions > 0, "combination suggestions exist")
    local lastRank = 0
    for i, s in ipairs(result.suggestions) do
        T.Equal(s.kind, "combo", "suggestion " .. i .. " is a combination card")
        T.Equal(#s.parts, 2, "combo " .. i .. " has two parts")
        T.Check(s.rank >= lastRank, "combo " .. i .. " sorted")
        lastRank = s.rank
        local applied = Engine.ApplySuggestions(plan, { s })
        T.Equal(Engine.Solve(applied, catalog).status, "ok", "combo " .. i .. " solves")
    end
    -- The smallest combination unlocks the priest's build (dps) and drops
    -- the tank condition; nothing ranks below it.
    local first = result.suggestions[1]
    local kinds = {}
    for _, part in ipairs(first.parts) do kinds[part.kind] = true end
    T.Check(kinds.unlock and kinds.removeConstraint, "unlock + remove ranks first")
    T.Equal(first.rank, Engine.SUGGESTION_RANK.unlock + Engine.SUGGESTION_RANK.removeConstraint, "combo rank is the sum")
    -- The comboLimit bounds the number of pairwise checks.
    local limited = Engine.Solve(plan, catalog, { comboLimit = 1 })
    T.Check(limited.truncated == true, "comboLimit reached flags truncation")
end)
