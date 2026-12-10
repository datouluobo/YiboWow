-- Class / race immutability and Mists paid race change.
local T = ...
local Addon = T.Addon
local Model, Engine = Addon.Model, Addon.Engine

T.Case("class never changes; Forever race of existing never changes", function()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance")
    Model.AddExisting(plan, { key = "r", race = "HIGHBORNE", class = "ROGUE", build = "ROGUE.combat",
        prof1 = "mining", prof2 = "engineering", lockBuild = false })
    plan.constraints = {
        { kind = "role", role = "tank", min = 1 },
        { kind = "excludeRace", race = "HIGHBORNE" },
    }
    plan.preferences = { "fewerChanges" }
    T.Check(not Model.IsChangeable(plan, catalog, "r", "class"), "class fixed")
    T.Check(not Model.IsChangeable(plan, catalog, "r", "race"), "Forever race fixed")
    local ok = Engine.SetCellState(plan, catalog, "r", "race", "must")
    T.Check(not ok, "cannot set state on fixed race")
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "infeasible", "rogue cannot tank and cannot change race")
    for _, s in ipairs(result.suggestions) do
        T.Check(not (s.target and s.target.kind == "lock" and (s.target.field == "class" or s.target.field == "race")),
            "no suggestion unlocks class/race")
    end
    local add
    for _, s in ipairs(result.suggestions) do if s.kind == "addCharacter" then add = s end end
    -- Removing either condition or adding a character are the ways out.
    T.Check(#result.suggestions >= 1, "has suggestions")
    if add then
        T.Check(add.recommend.class ~= "ROGUE" and add.recommend.race ~= "HIGHBORNE", "new character tanks, not highborne")
    end
end)

T.Case("Mists: paid race change only when allowed, counted by fewerPaidRace", function()
    local catalog = Addon.Catalogs.Mists
    local plan = Model.NewPlan("Mists", "Alliance")
    Model.AddExisting(plan, { key = "w", race = "HUMAN", class = "WARRIOR", build = "WARRIOR.protection",
        prof1 = "mining", prof2 = "blacksmithing" })
    Model.AddExisting(plan, { key = "m", race = "GNOME", class = "MAGE", build = "MAGE.frost",
        prof1 = "tailoring", prof2 = "enchanting" })
    plan.constraints = { { kind = "excludeRace", race = "HUMAN" } }
    plan.preferences = { "fewerPaidRace", "fewerChanges" }
    T.Check(not Model.IsChangeable(plan, catalog, "w", "race"), "race locked by default")
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "infeasible", "excluded race without paid change")
    local paid
    for _, s in ipairs(result.suggestions) do if s.kind == "allowPaidRace" then paid = s end end
    T.Check(paid ~= nil, "suggests allowing paid race change")

    plan.options.allowPaidRaceChange = true
    T.Check(Model.IsChangeable(plan, catalog, "w", "race"), "race unlockable when allowed")
    result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "ok", "solvable with paid change")
    local primary = result.plans.primary
    T.Check(primary.characters.w.race ~= "HUMAN", "warrior race changed")
    T.Equal(primary.characters.m.race, "GNOME", "mage keeps race")
    T.Equal(primary.scores.fewerPaidRace, 1, "one paid race change counted")
    T.Check(primary.characters.w.paidRace, "row flagged paidRace")
    local step
    for _, s in ipairs(primary.handoff) do if s.action == "changeRace" then step = s end end
    T.Check(step and step.char == "w" and step.from == "HUMAN" and step.paid, "changeRace handoff step")
    local change
    for _, c in ipairs(primary.changes) do if c.kind == "race" then change = c end end
    T.Check(change and change.paid, "race change listed")
    -- Without the exclusion nothing is paid.
    plan.constraints = {}
    T.Equal(Engine.Solve(plan, catalog).plans.primary.scores.fewerPaidRace, 0, "no paid changes needed")
    -- Class of existing characters stays fixed on Mists too.
    T.Check(not Model.IsChangeable(plan, catalog, "w", "class"), "Mists class fixed")
end)

T.Case("Mists catalog solves a simple roster", function()
    local catalog = Addon.Catalogs.Mists
    local plan = Model.NewPlan("Mists", "Horde")
    Model.SetNewCount(plan, 3)
    plan.constraints = {
        { kind = "role", role = "tank", min = 1 },
        { kind = "role", role = "healer", min = 1 },
        { kind = "profession", node = "jewelcrafting", min = 1 },
        { kind = "feed", from = "mining" },
    }
    plan.preferences = { "coverage", "selfSufficient" }
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "ok", "status")
    local roles, roots = {}, {}
    for _, row in pairs(result.plans.primary.characters) do
        roles[row.role] = true
        for _, f in ipairs({ "prof1", "prof2" }) do roots[string.match(row[f], "^[^.]+")] = true end
        T.Check(Model.IsRaceAllowed(Model.IndexCatalog(catalog), "Horde", row.class, row.race), "race fits class/faction")
    end
    T.Check(roles.tank and roles.healer, "tank and healer present")
    T.Check(roots.jewelcrafting and roots.mining, "jewelcrafting with a miner")
end)
