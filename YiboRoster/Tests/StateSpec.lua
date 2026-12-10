-- Three-state cells, exclusion lists and tree-level locks.
local T = ...
local Addon = T.Addon
local Model, Engine = Addon.Model, Addon.Engine

local function Single(fields)
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance")
    local f = fields or {}
    f.key = "a"
    f.race = f.race or "HUMAN"
    f.class = f.class or "WARRIOR"
    f.build = f.build or "WARRIOR.protection"
    Model.AddExisting(plan, f)
    plan.preferences = { "fewerChanges", "coverage" }
    return plan, catalog
end

T.Case("must excludes the value and later solves never return it", function()
    local plan, catalog = Single({ prof1 = "mining", prof2 = "blacksmithing.armor" })
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.plans.primary.characters.a.prof1, "mining", "kept with no marks")
    T.Check(Engine.MarkMust(plan, "a", "prof1", "mining", catalog), "mark must")
    T.Equal(plan.state.a.prof1, "must", "state is must")
    T.Equal(Model.GetExcluded(plan, "a", "prof1")[1], "mining", "mining excluded")
    local seen = { mining = true }
    for round = 1, 3 do
        result = Engine.Solve(plan, catalog)
        T.Equal(result.status, "ok", "round " .. round .. " status")
        local row = result.plans.primary.characters.a
        local value = row.prof1 == "blacksmithing.armor" and row.prof2 or row.prof1
        T.Check(not seen[value], "round " .. round .. " picks a new value (" .. tostring(value) .. ")")
        for _, other in ipairs({ row.prof1, row.prof2 }) do
            T.Check(other ~= "mining", "round " .. round .. " never returns mining")
        end
        seen[value] = true
        Model.AdoptResult(plan, result.plans.primary)
        local char = Model.GetCharacter(plan, "a")
        local field = char.fields.prof1 == value and "prof1" or "prof2"
        Engine.MarkMust(plan, "a", field, value, catalog)
    end
    T.Check(#Model.GetExcluded(plan, "a", "prof1") + #Model.GetExcluded(plan, "a", "prof2") == 4, "exclusions accumulate")
end)

T.Case("unexclude and clear restore candidates", function()
    local plan, catalog = Single({ prof1 = "mining", prof2 = "blacksmithing.armor" })
    Engine.MarkMust(plan, "a", "prof1", "mining", catalog)
    Engine.MarkMust(plan, "a", "prof1", "herbalism", catalog)
    T.Check(Engine.Unexclude(plan, "a", "prof1", "mining"), "unexclude")
    T.Check(not Model.IsExcluded(plan, "a", "prof1", "mining"), "mining is a candidate again")
    T.Check(Model.IsExcluded(plan, "a", "prof1", "herbalism"), "herbalism stays excluded")
    local removed = Engine.ClearExcluded(plan, "a", "prof1")
    T.Equal(#removed.prof1, 1, "cleared one value")
    T.Equal(#Model.GetExcluded(plan, "a", "prof1"), 0, "list empty")
end)

T.Case("CheckCellCandidates reports exhausted cells", function()
    local plan, catalog = Single({ build = "WARRIOR.arms", prof1 = "mining", prof2 = "blacksmithing" })
    Model.SetState(plan, "a", "build", nil)
    local n = Engine.CheckCellCandidates(plan, catalog, "a", "build")
    T.Equal(n, 3, "three warrior builds")
    Engine.MarkMust(plan, "a", "build", "WARRIOR.arms", catalog)
    Engine.MarkMust(plan, "a", "build", "WARRIOR.fury", catalog)
    T.Equal(Engine.CheckCellCandidates(plan, catalog, "a", "build"), 1, "one left")
    Engine.MarkMust(plan, "a", "build", "WARRIOR.protection", catalog)
    local count, values = Engine.CheckCellCandidates(plan, catalog, "a", "build")
    T.Equal(count, 0, "exhausted")
    T.Equal(#values, 0, "no values")
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "infeasible", "solve agrees")
    local hasCell = false
    for _, c in ipairs(result.conflicts) do
        if c.kind == "cell" and c.char == "a" and c.field == "build" then hasCell = true end
    end
    T.Check(hasCell, "conflict names the empty cell")
    local firstUnexclude = false
    for _, s in ipairs(result.suggestions) do if s.kind == "unexclude" then firstUnexclude = true end end
    T.Check(firstUnexclude, "suggests undoing an exclusion")
    -- Class of an existing character can never be marked.
    local ok, why = Engine.MarkMust(plan, "a", "class", "WARRIOR", catalog)
    T.Check(not ok and why == "fixed", "class cannot be marked must")
    -- Profession cell: blacksmithing whole subtree excluded from prof2.
    Engine.MarkMust(plan, "a", "prof2", "blacksmithing", catalog)
    local _, profValues = Engine.CheckCellCandidates(plan, catalog, "a", "prof2")
    for _, v in ipairs(profValues) do
        T.Check(string.sub(v, 1, 13) ~= "blacksmithing", "excluded subtree gone: " .. v)
    end
end)

T.Case("lock at any tree level keeps the result inside the subtree", function()
    local plan, catalog = Single({ prof1 = "mining", prof2 = "blacksmithing.weapon" })
    Model.SetState(plan, "a", "prof2", "lock")
    plan.preferences = { "coverage" }
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "ok", "status")
    for _, name in ipairs({ "primary", "altA", "altB" }) do
        local p = result.plans[name]
        if p then
            local v = p.characters.a.prof2
            T.Check(Model.IsUnder(Model.IndexCatalog(catalog), v, "blacksmithing.weapon"),
                name .. " prof2 in weapon subtree (" .. tostring(v) .. ")")
        end
    end
    -- Coverage refines the parent into a weapon leaf.
    T.Check(string.match(result.plans.primary.characters.a.prof2, "^blacksmithing%.weapon%.") ~= nil,
        "coverage picks a weapon leaf")
    -- Profession constraint on a leaf under the locked node is satisfiable.
    plan.constraints = { { kind = "profession", node = "blacksmithing.weapon.hammer", min = 1 } }
    result = Engine.Solve(plan, catalog)
    T.Equal(result.plans.primary.characters.a.prof2, "blacksmithing.weapon.hammer", "hammer chosen")
    -- A lock elsewhere in the tree makes the armor branch impossible.
    plan.constraints = { { kind = "profession", node = "blacksmithing.armor", min = 1 } }
    T.Equal(Engine.Solve(plan, catalog).status, "infeasible", "armor contradicts the weapon lock")
end)

T.Case("fewerChanges keeps an unspecialised parent when nothing needs a branch", function()
    local plan, catalog = Single({ prof1 = "mining", prof2 = "blacksmithing" })
    plan.preferences = { "fewerChanges" }
    local result = Engine.Solve(plan, catalog)
    T.Equal(T.ProfSet(result.plans.primary.characters.a), "blacksmithing+mining", "parent kept")
    T.Equal(#result.plans.primary.changes, 0, "no changes")
end)
