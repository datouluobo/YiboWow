local T = ...
local M, E, catalog = T.Addon.Model, T.Addon.Engine, T.Addon.Catalogs.Forever

local function Plan()
    return M.NewPlan("Forever", "Alliance")
end

local function Count(kind, value, op, amount, scope, char, filter)
    return { kind = "count", match = { kind = kind, value = value },
        op = op, amount = amount, scope = scope, char = char, filter = filter }
end

T.Case("Forever presets merge without replacing scoped rules or preferences", function()
    local S = T.Addon.Session
    local plan = Plan()
    S.state.plan = plan
    local scoped = Count("profession", "mining", "atLeast", 1, "existing")
    local paused = Count("profession", "alchemy", "atLeast", 1)
    paused.disabled = true
    plan.constraints = { scoped, paused, { kind = "profession", node = "engineering.goblin", min = 2 },
        Count("profession", "tailoring", "exactly", 1), { kind = "feed", from = "mining" } }
    plan.preferences = { "coverage", "fewerChanges" }
    T.Check(S.ApplyPreset("professions"), "add missing profession roots")
    T.Equal(#plan.constraints, 12, "seven new roots, scoped and paused do not satisfy coverage")
    T.Check(not S.ApplyPreset("professions"), "repeated preset is a no-op")
    S.UndoPreset()
    T.Check(#plan.constraints == 5 and plan.constraints[1] == scoped and paused.disabled, "undo preserves originals")
    T.Check(S.ApplyPreset("feeds") and #plan.constraints == 7 and not S.ApplyPreset("feeds"), "three distinct suppliers")
    T.Check(S.ApplyPreset("armor") and plan.preferences[3] == "enchantByArmor", "append soft goal last")
    S.UndoPreset()
    S.AddPreference("selfSufficient"); S.AddPreference("fewerBranches"); S.AddPreference("fewerBuilds")
    T.Check(not S.ApplyPreset("armor") and #plan.preferences == 5, "full priorities untouched")
    S.state.plan = nil
end)

T.Case("Forever preset constraints solve together", function()
    local S, plan = T.Addon.Session, Plan()
    S.state.plan = plan
    for i = 1, 5 do M.AddNew(plan) end
    S.ApplyPreset("professions"); S.ApplyPreset("feeds"); S.ApplyPreset("armor")
    T.Check(M.Validate(plan, catalog, { professionSlots = 2 }), "valid preset rules")
    local result = E.Solve(plan, catalog, { professionSlots = 2 })
    T.Equal(result.status, "ok", "all professions fit in ten slots")
    if result.status == "ok" then
        local seen, index = {}, M.IndexCatalog(catalog)
        for _, row in pairs(result.plans.primary.characters) do
            for _, slot in ipairs({ "prof1", "prof2" }) do
                if row[slot] then seen[M.GetRoot(index, row[slot])] = true end
            end
        end
        for _, root in ipairs(catalog.professions) do T.Check(seen[root.id], root.id) end
    end
    S.state.plan, S.state.presetUndo = nil, nil
end)

local function Mage(plan, key, build, prof1, prof2)
    return M.AddExisting(plan, { key = key, race = "HUMAN", class = "MAGE",
        build = build, prof1 = prof1, prof2 = prof2 })
end

local function Solve(plan, opts) return E.Solve(plan, catalog, opts) end

local function HasConflict(result, kind)
    for _, ref in ipairs(result.conflicts or {}) do
        if ref.kind == kind then return ref end
    end
end

T.Case("P1 race, exact and maximum counts with existing/new scope", function()
    local p = Plan()
    Mage(p, "old", "MAGE.frost")
    local a, b = M.AddNew(p), M.AddNew(p)
    p.constraints = {
        Count("race", "DWARF", "exactly", 1, "new"),
        Count("race", "DWARF", "atLeast", 1),
        Count("role", "healer", "atMost", 0),
        Count("profession", "mining", "atMost", 0, "existing"),
        Count("profession", "mining", "atLeast", 1, "character", a.key),
    }
    local view = Solve(p).plans.primary
    T.Equal(view.countResults[1].count, 1, "exactly one dwarf")
    T.Equal(view.countResults[2].count, 1, "one dwarf in entire roster")
    T.Equal(view.countResults[3].count, 0, "no healers")
    T.Equal(view.countResults[4].count, 0, "existing characters do not mine")
    T.Equal(view.countResults[5].hits[1], a.key, "specified new character mines")
    T.Check(view.characters[a.key].race == "DWARF" or view.characters[b.key].race == "DWARF", "race explored during solving")
end)

T.Case("P1 intersection requires one character to match both attributes", function()
    local p = Plan()
    local weak = Mage(p, "weak", "MAGE.fire", "enchanting", "alchemy")
    local strong = Mage(p, "strong", "MAGE.frost", "mining", "tailoring")
    M.SetState(p, strong.key, "prof1", "lock")
    M.SetState(p, strong.key, "prof2", "lock")
    p.constraints = { Count("profession", "enchanting", "atLeast", 1, "existing", nil, { kind = "solo", value = 2 }) }
    local bad = Solve(p)
    T.Equal(bad.status, "infeasible", "separate characters cannot satisfy intersection")
    T.Equal(HasConflict(bad, "countCandidates").high, 0, "conflict reports attainable count")
    M.SetState(p, strong.key, "prof1", nil)
    local view = Solve(p).plans.primary
    T.Equal(view.countResults[1].hits[1], strong.key, "same qualifying character meets both")
    T.Check(view.countResults[1].hits[1] ~= weak.key, "daily solo does not meet elite floor")
end)

T.Case("P1 counts report overlap, empty scope, removed target and fixed matches", function()
    local p = Plan()
    Mage(p, "first", "MAGE.frost")
    Mage(p, "second", "MAGE.fire")
    p.constraints = {
        Count("race", "HUMAN", "atLeast", 2),
        Count("race", "HUMAN", "atMost", 1),
        Count("profession", "mining", "atLeast", 1, "new"),
        Count("class", "MAGE", "atMost", 0, "character", "removed"),
    }
    local bad = Solve(p)
    T.Check(HasConflict(bad, "countOverlap"), "overlapping bounds")
    T.Equal(HasConflict(bad, "countScope").actual, 0, "empty scope")
    T.Check(HasConflict(bad, "countMissing"), "missing target even with upper bound")
    T.Equal(#HasConflict(bad, "countCandidates").hits, 2, "names of fixed matches")
end)

T.Case("P1 protects builds, roots and branches independently", function()
    local p = Plan()
    local char = Mage(p, "maker", "MAGE.fire", "engineering.gnomish", "mining")
    M.SetState(p, char.key, "build", nil)
    p.options.protection = { profession = true, branch = true }
    p.constraints = {
        Count("profession", "engineering.goblin", "atLeast", 1),
        Count("solo", 2, "atLeast", 1),
    }
    local blocked = Solve(p)
    local suggestion = blocked.suggestions[1]
    T.Equal(blocked.status, "infeasible", "branch protection blocks different branch")
    T.Check(suggestion ~= nil, "conflict has a removable restriction")
    M.ApplyOp(p, { op = "setProtection", field = "branch", char = char.key, value = true })
    local view = Solve(p).plans.primary
    T.Equal(view.characters[char.key].build, "MAGE.frost", "unprotected build can change")
    T.Equal(T.ProfSet(view.characters[char.key]), "engineering.goblin+mining", "protected roots remain")
    p.constraints[#p.constraints + 1] = Count("profession", "enchanting", "atLeast", 1)
    T.Equal(Solve(p).status, "infeasible", "root protection applies to mining")
    M.ApplyOp(p, { op = "setProtection", field = "profession:prof2", char = char.key, value = true })
    local exceptionView = Solve(p).plans.primary
    T.Equal(T.ProfSet(exceptionView.characters[char.key]), "enchanting+engineering.goblin", "slot exception preserves the other root")
    p.options.protection.build = true
    T.Equal(Solve(p).status, "infeasible", "build protection blocks otherwise unlocked build")
end)

T.Case("P1 empty slot policies, known baselines and budgets", function()
    local p = Plan()
    local char = Mage(p, "maker", "MAGE.frost", "mining")
    p.options.protection = { empty = "preserve" }
    local view = Solve(p).plans.primary
    T.Equal(view.characters[char.key].prof2, nil, "known empty slot stays empty")
    p.options.protection.empty = "allow"
    p.constraints = { Count("profession", "mining", "atMost", 0) }
    p.preferences = { "fewerProfessions", "fewerBranches", "fewerBuilds" }
    p.options.protection.maxProfessions = 0
    local bad = Solve(p)
    T.Equal(bad.status, "infeasible", "dropping a root consumes budget")
    local budget
    for _, suggestion in ipairs(bad.suggestions) do
        if suggestion.target and suggestion.target.field == "maxProfessions" then budget = suggestion end
    end
    T.Check(budget and budget.args.to == 1, "feasible budget relaxation quantified")
    local relaxed, undo = E.ApplySuggestions(p, { budget })
    T.Equal(Solve(relaxed).plans.primary.scores.fewerProfessions, 1, "relaxation allows drop")
    T.Equal(E.UndoSuggestions(relaxed, undo).options.protection.maxProfessions, 0, "undo restores zero budget")
    p.options.protection.maxProfessions = nil
    p.options.protection.maxCharacters = 0
    T.Equal(Solve(p).status, "infeasible", "character budget includes profession changes")
    char.profUnknown = true
    T.Equal(HasConflict(Solve(p), "unknownBaseline").char, char.key, "unknown baseline reported")
end)

T.Case("P1 soft conditions yield to hard rules and targets stop scoring at threshold", function()
    local p = Plan()
    Mage(p, "old", "MAGE.frost")
    M.AddNew(p)
    p.constraints = { Count("class", "PRIEST", "atMost", 0) }
    p.preferences = { Count("class", "PRIEST", "atLeast", 1), Count("race", "HUMAN", "atLeast", 1) }
    local view = Solve(p).plans.primary
    T.Equal(view.goalResults[1].distance, 1, "missed preference leaves a solution")
    T.Equal(view.goalResults[2].distance, 0, "target reached")
    T.Equal(M.CountDistance(p.preferences[2], 2), 0, "additional hits give no bonus")
    p.preferences[2].op = "more"
    T.Equal(Solve(p).plans.primary.goalResults[2].count, 2, "more matches ranks ahead")
    p.constraints[#p.constraints + 1] = p.preferences[1]
    table.remove(p.preferences, 1)
    T.Equal(Solve(p).status, "infeasible", "the same goal as hard condition rejects candidates")
end)

T.Case("P1 soft upper and exact counts and separate change scores", function()
    local p = Plan()
    local char = Mage(p, "maker", "MAGE.fire", "engineering.gnomish", "mining")
    M.SetState(p, char.key, "build", nil)
    p.constraints = {
        Count("solo", 2, "atLeast", 1),
        Count("profession", "engineering.goblin", "atLeast", 1),
        Count("profession", "enchanting", "atLeast", 1),
    }
    p.preferences = { "fewerProfessions", "fewerBranches", "fewerBuilds",
        Count("profession", "enchanting", "atMost", 0), Count("role", "dps", "exactly", 1) }
    local view = Solve(p).plans.primary
    T.Equal(view.scores.fewerProfessions, 1, "one primary profession replaced")
    T.Equal(view.scores.fewerBranches, 1, "one branch changed")
    T.Equal(view.scores.fewerBuilds, 1, "one build changed")
    T.Equal(view.goalResults[4].distance, 1, "one over soft upper bound")
    T.Equal(view.goalResults[5].distance, 0, "soft exact target reached")
    T.Equal(view.preferenceScores[1], -1, "primary profession score ranks independently")
    T.Equal(view.preferenceScores[2], -1, "branch score ranks independently")
    T.Equal(view.preferenceScores[3], -1, "build score ranks independently")
end)
