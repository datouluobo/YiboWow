-- Nine-character regression, handoff order, solo backfill, Step == Solve.
local T = ...
local Addon = T.Addon
local Model, Engine = Addon.Model, Addon.Engine
local F = T.Fixtures

local function Clock() return os.clock() end

T.Case("nine-character roster reproduces the documented end state", function()
    local plan, catalog = F.NinePlan()
    T.Check(Model.Validate(plan, catalog), "plan validates")
    local started = Clock()
    local result = Engine.Solve(plan, catalog)
    local elapsed = Clock() - started
    T.Equal(result.status, "ok", "status")
    print(string.format("  nine-character: iterations=%d solutions=%d truncated=%s time=%.3fs",
        result.iterations, result.solutionsFound or 0, tostring(result.truncated), elapsed))
    local primary = result.plans.primary
    for key, expected in pairs(F.NINE_EXPECTED) do
        local got = F.SortedProfs(primary.characters[key])
        T.Equal(table.concat(got, "+"), table.concat(expected, "+"), key .. " professions")
    end
    T.Equal(primary.characters["new:1"].class, "WARLOCK", "warlock class")
    T.Equal(primary.characters["new:1"].race, "GNOME", "warlock race")
    T.Equal(primary.characters["char:druid"].race, "HIGHBORNE", "druid race kept")
    -- Changes against the current state: paladin mining -> herbalism, and
    -- unspecialised parents refined into branches at no cost.
    local paladinChange
    for _, change in ipairs(primary.changes) do
        if change.char == "char:paladin" then paladinChange = change end
    end
    T.Check(paladinChange and paladinChange.from == "mining" and paladinChange.to == "herbalism"
        and paladinChange.kind == "profession", "paladin mining -> herbalism change")
    T.Equal(primary.scores.fewerChanges, 2, "total change cost")
    T.Equal(primary.scores.enchantByArmor, 44, "four armor groups enchant with their best solo")
    T.Check(result.plans.altA ~= nil, "an alternative exists")
    -- Reasons are template keys only.
    local reasons = primary.reasons["char:rogue"]
    local hasFeed, hasBoP = false, false
    for _, field in ipairs({ "prof1", "prof2" }) do
        for _, r in ipairs(reasons[field] or {}) do
            if r.key == "reasonFeeds" and r.args.receiver == "char:warrior" then hasFeed = true end
            T.Check(type(r.key) == "string" and string.match(r.key, "^reason%u") ~= nil, "reason is a template key")
        end
    end
    T.Check(hasFeed, "rogue mining feeds the warrior")
    for _, field in ipairs({ "prof1", "prof2" }) do
        for _, r in ipairs(primary.reasons["new:1"][field] or {}) do
            if r.key == "reasonBoP" and r.args.branch == "engineering.gnomish" then hasBoP = true end
        end
    end
    T.Check(hasBoP, "warlock gnomish cites a BoP item")
    local skillOnly = false
    for _, field in ipairs({ "prof1", "prof2" }) do
        for _, r in ipairs(primary.reasons["char:warrior"][field] or {}) do
            if r.key == "reasonSkillOnly" and r.args.item == "goblinSapperCharge" and r.args.skill == 205 then
                skillOnly = true
            end
        end
    end
    T.Check(skillOnly, "warrior gets the sapper skill-only reason")
end)

T.Case("alternatives differ substantively from the primary", function()
    local plan, catalog = F.NinePlan()
    local result = Engine.Solve(plan, catalog)
    local primary = result.plans.primary
    for _, name in ipairs({ "altA", "altB" }) do
        local alt = result.plans[name]
        if alt then
            local cells, newRoot = 0, false
            for key, row in pairs(primary.characters) do
                local other = alt.characters[key]
                for _, field in ipairs({ "race", "class", "build" }) do
                    if row[field] ~= other[field] then cells = cells + 1 end
                end
                local a, b = F.SortedProfs(row), F.SortedProfs(other)
                local inB, rootsB = {}, {}
                for _, id in ipairs(b) do
                    inB[id] = true
                    rootsB[string.match(id, "^[^.]+")] = true
                end
                for _, id in ipairs(a) do
                    if not inB[id] then cells = cells + 1 end
                    if not rootsB[string.match(id, "^[^.]+")] then newRoot = true end
                end
            end
            T.Check(cells >= 2 or newRoot, name .. " is substantively different")
        end
    end
end)

local function HandoffPlan()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance")
    local paladin = Model.AddExisting(plan, { key = "char:paladin", race = "HUMAN", class = "PALADIN",
        build = "PALADIN.protection", prof1 = "mining", prof2 = "enchanting" })
    local rogue = Model.AddExisting(plan, { key = "char:rogue", race = "HIGHBORNE", class = "ROGUE",
        build = "ROGUE.combat", prof1 = "herbalism", prof2 = "engineering" })
    local warrior = Model.AddExisting(plan, { key = "char:warrior", race = "HUMAN", class = "WARRIOR",
        build = "WARRIOR.protection", prof1 = "engineering.gnomish", prof2 = "blacksmithing.armor" })
    local priest = Model.AddExisting(plan, { key = "char:priest", race = "HUMAN", class = "PRIEST",
        build = "PRIEST.holy", prof1 = "tailoring", prof2 = "alchemy" })
    paladin.fields.prof1, paladin.fields.prof2 = "herbalism", "enchanting"
    rogue.fields.prof1, rogue.fields.prof2 = "mining", "engineering.goblin"
    for _, char in ipairs({ paladin, rogue, warrior, priest }) do
        Model.SetState(plan, char.key, "prof1", "lock")
        Model.SetState(plan, char.key, "prof2", "lock")
    end
    plan.constraints = { { kind = "feed", from = "mining" }, { kind = "feed", from = "herbalism" } }
    plan.preferences = { "fewerChanges" }
    return plan, catalog
end

local function FindStep(handoff, char, action, prof)
    for i, step in ipairs(handoff) do
        if step.char == char and step.action == action and (prof == nil or step.prof == prof) then return i, step end
    end
end

T.Case("handoff: rogue learns mining before the paladin drops it", function()
    local plan, catalog = HandoffPlan()
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "ok", "status")
    local handoff = result.plans.primary.handoff
    local learnMining = FindStep(handoff, "char:rogue", "learn", "mining")
    local dropMining = FindStep(handoff, "char:paladin", "drop", "mining")
    local dropHerb = FindStep(handoff, "char:rogue", "drop", "herbalism")
    local learnHerb = FindStep(handoff, "char:paladin", "learn", "herbalism")
    local branch = FindStep(handoff, "char:rogue", "switchBranch")
    T.Check(learnMining and dropMining and learnMining < dropMining, "rogue learn mining < paladin drop mining")
    T.Check(dropHerb and learnMining and dropHerb < learnMining, "rogue frees the slot before learning")
    T.Check(dropMining and learnHerb and dropMining < learnHerb, "paladin frees the slot before learning")
    T.Check(branch ~= nil, "engineering -> goblin is its own switchBranch step")
    local _, step = FindStep(handoff, "char:paladin", "drop", "mining")
    local listed = false
    for _, a in ipairs(step.after) do
        if a == learnMining then listed = true end
    end
    T.Check(listed, "paladin drop lists the rogue learn in `after`")
    for i, s in ipairs(handoff) do
        for _, a in ipairs(s.after) do T.Check(a < i, "after indices point backwards") end
    end
end)

T.Case("handoff: new character creation precedes its learning steps", function()
    local plan, catalog = F.NinePlan()
    local handoff = Engine.Solve(plan, catalog).plans.primary.handoff
    local create = FindStep(handoff, "new:1", "create")
    local learn = FindStep(handoff, "new:1", "learn")
    T.Check(create and learn and create < learn, "create before learn")
end)

T.Case("buildFor retribution + solo: other characters backfill", function()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance")
    Model.AddExisting(plan, { key = "p", race = "HUMAN", class = "PALADIN", build = "PALADIN.retribution",
        prof1 = "mining", prof2 = "enchanting", lockBuild = false })
    Model.AddExisting(plan, { key = "h", race = "NIGHTELF", class = "HUNTER", build = "HUNTER.marksmanship",
        prof1 = "skinning", prof2 = "leatherworking", lockBuild = false })
    Model.AddExisting(plan, { key = "m", race = "GNOME", class = "MAGE", build = "MAGE.fire",
        prof1 = "tailoring", prof2 = "enchanting", lockBuild = false })
    plan.constraints = {
        { kind = "buildFor", char = "p", build = "PALADIN.retribution" },
        { kind = "solo", tier = 2, min = 2 },
    }
    plan.preferences = { "fewerChanges" }
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "ok", "status")
    local rows = result.plans.primary.characters
    T.Equal(rows.p.build, "PALADIN.retribution", "retribution kept")
    T.Equal(rows.h.build, "HUNTER.beastMastery", "hunter backfills")
    T.Equal(rows.m.build, "MAGE.frost", "mage backfills")
    local hasReason = false
    for _, r in ipairs(result.plans.primary.reasons.h.build or {}) do
        if r.key == "reasonConstraint" and r.source == "must:2" then hasReason = true end
    end
    T.Check(hasReason, "solo reason on hunter build")
    -- With tier 2 x3 the paladin cannot comply, and the engine must not
    -- override buildFor: infeasible.
    plan.constraints[2].min = 3
    T.Equal(Engine.Solve(plan, catalog).status, "infeasible", "solo x3 impossible without changing ret")
end)

T.Case("Step in small budgets equals Solve", function()
    local plan, catalog = F.NinePlan()
    local direct = Engine.Solve(plan, catalog)
    local job = Engine.NewJob(plan, catalog)
    local steps, lastProgress, monotonic = 0, 0, true
    while true do
        local done, progress = job:Step(50)
        steps = steps + 1
        if progress < lastProgress then monotonic = false end
        lastProgress = progress
        if done then break end
    end
    local stepped = job:GetResult()
    T.Check(steps > 1, "job yielded at least once (" .. steps .. " steps)")
    T.Check(monotonic, "progress is monotonic")
    T.Equal(stepped.status, direct.status, "status")
    T.Equal(stepped.iterations, direct.iterations, "iterations")
    for _, name in ipairs({ "primary", "altA", "altB" }) do
        local a, b = direct.plans[name], stepped.plans[name]
        T.Equal(a ~= nil, b ~= nil, name .. " presence")
        if a and b then
            for key, row in pairs(a.characters) do
                for _, field in ipairs({ "race", "class", "build", "prof1", "prof2" }) do
                    T.Equal(b.characters[key][field], row[field], name .. " " .. key .. " " .. field)
                end
            end
            T.Equal(#b.handoff, #a.handoff, name .. " handoff length")
        end
    end
    -- Infeasible jobs also run stepwise.
    plan.constraints[5] = { kind = "role", role = "tank", min = 9 }
    local infeasibleDirect = Engine.Solve(plan, catalog)
    local job2 = Engine.NewJob(plan, catalog)
    while not job2:Step(500) do end
    T.Equal(job2:GetResult().status, "infeasible", "stepwise infeasible")
    T.Equal(#job2:GetResult().suggestions, #infeasibleDirect.suggestions, "same suggestion count")
end)

T.Case("iteration cap returns the best found and flags truncation", function()
    local plan, catalog = F.NinePlan()
    local result = Engine.Solve(plan, catalog, { maxIterations = 40 })
    T.Check(result.truncated == true, "truncated flag")
end)
