-- B-002: a branched profession is one profession whose branches are
-- alternatives. B-003: rejected cell candidates carry a reason.
local T = ...
local Addon = T.Addon
local Model, Engine = Addon.Model, Addon.Engine
local catalog = Addon.Catalogs.Forever
local index = Model.IndexCatalog(catalog)

local BRANCHED = { "engineering", "blacksmithing", "blacksmithing.weapon", "leatherworking" }

local function Count(kind, value, op, amount)
    return { kind = "count", match = { kind = kind, value = value }, op = op or "atLeast", amount = amount or 1 }
end

local function Leaves(row)
    for slot = 1, 2 do
        local node = row["prof" .. slot]
        if node and not index.nodes[node].leaf then return false, node end
    end
    return true
end

T.Case("B-002 new characters always end on a concrete branch", function()
    for _, parent in ipairs(BRANCHED) do
        local plan = Model.NewPlan("Forever", "Alliance")
        Model.AddNew(plan)
        plan.constraints = { Count("profession", parent) }
        plan.preferences = { "coverage" }
        local result = Engine.Solve(plan, catalog)
        T.Equal(result.status, "ok", parent .. " solvable")
        local row = result.plans.primary.characters["new:1"]
        local ok, bad = Leaves(row)
        T.Check(ok, parent .. " resolves to a leaf (got " .. tostring(bad) .. ")")
        local under = false
        for slot = 1, 2 do
            if Model.IsUnder(index, row["prof" .. slot], parent) then under = true end
        end
        T.Check(under, parent .. " condition met by one of its branches")
    end
end)

T.Case("B-002 old profession conditions on a parent mean any branch", function()
    -- Saved before 0.2.1: node = "engineering" (legacy kind) and a count rule.
    for _, c in ipairs({ { kind = "profession", node = "engineering", min = 2 }, Count("profession", "engineering", "atLeast", 2) }) do
        local plan = Model.NewPlan("Forever", "Alliance")
        Model.AddNew(plan); Model.AddNew(plan)
        plan.constraints = { c }
        local result = Engine.Solve(plan, catalog)
        T.Equal(result.status, "ok", c.kind .. " engineering >= 2 solvable")
        local hits = 0
        for _, key in ipairs({ "new:1", "new:2" }) do
            local row = result.plans.primary.characters[key]
            for slot = 1, 2 do
                local node = row["prof" .. slot]
                if Model.IsUnder(index, node, "engineering") then
                    hits = hits + 1
                    T.Check(node ~= "engineering", c.kind .. " " .. key .. " gets gnomish or goblin, not the bare parent")
                end
            end
        end
        T.Equal(hits, 2, c.kind .. " both characters have engineering")
        if c.kind == "count" then T.Equal(result.plans.primary.countResults[1].count, 2, "count rule counts two") end
    end
end)

T.Case("B-002 an existing branch satisfies the parent and counts once", function()
    local plan = Model.NewPlan("Forever", "Alliance")
    Model.AddExisting(plan, { key = "a", race = "GNOME", class = "MAGE", build = "MAGE.frost",
        prof1 = "engineering.gnomish", prof2 = "tailoring" })
    Model.AddExisting(plan, { key = "b", race = "DWARF", class = "HUNTER", build = "HUNTER.marksmanship",
        prof1 = "engineering.goblin", prof2 = "mining" })
    plan.options.keepExisting = true
    plan.constraints = { Count("profession", "engineering", "exactly", 2) }
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "ok", "both branches satisfy engineering exactly 2")
    T.Equal(result.plans.primary.countResults[1].count, 2, "one engineer each, never doubled by the parent")
    plan.constraints = { Count("profession", "engineering", "exactly", 1) }
    T.Equal(Engine.Solve(plan, catalog).status, "infeasible", "two branch holders are two engineers, not one")
end)

T.Case("B-002 free cell candidates are leaves; a parent is kept only as the current value", function()
    local plan = Model.NewPlan("Forever", "Alliance")
    Model.AddNew(plan)
    local _, values = Engine.CheckCellCandidates(plan, catalog, "new:1", "prof1")
    for _, id in ipairs(values) do
        T.Check(index.nodes[id].leaf, "new character candidate " .. id .. " is a branch or a plain profession")
    end
    local plan2 = Model.NewPlan("Forever", "Alliance")
    Model.AddExisting(plan2, { key = "a", race = "HUMAN", class = "WARRIOR", build = "WARRIOR.arms",
        prof1 = "engineering", prof2 = "mining" })
    local _, kept = Engine.CheckCellCandidates(plan2, catalog, "a", "prof1")
    local hasParent = false
    for _, id in ipairs(kept) do if id == "engineering" then hasParent = true end end
    T.Check(hasParent, "an existing unspecialised engineer may keep engineering as is")
    -- A parent lock (old plans picked "工程") means any branch.
    Model.SetState(plan, "new:1", "prof1", "lock")
    Model.GetCharacter(plan, "new:1").fields.prof1 = "engineering"
    local result = Engine.Solve(plan, catalog)
    local row = result.plans.primary.characters["new:1"]
    local slot = Model.IsUnder(index, row.prof1, "engineering") and row.prof1 or row.prof2
    T.Check(slot == "engineering.gnomish" or slot == "engineering.goblin", "parent lock resolves to a branch (" .. tostring(slot) .. ")")
end)

T.Case("B-003 rejected candidates carry reasons; two-result call unchanged", function()
    local plan = Model.NewPlan("Forever", "Alliance")
    Model.AddNew(plan)
    plan.constraints = { { kind = "excludeClass", class = "PRIEST" }, { kind = "soloFor", char = "new:1", tier = 2 } }
    local n, values, extra = Engine.CheckCellCandidates(plan, catalog, "new:1", "build")
    T.Check(n == #values and extra == nil, "without opts.reasons only count and values are returned")
    local count, list, rejected = Engine.CheckCellCandidates(plan, catalog, "new:1", "build", { reasons = true })
    T.Equal(count, n, "same count with reasons")
    T.Equal(#list, #values, "same values with reasons")
    local byValue = {}
    for _, r in ipairs(rejected) do byValue[r.value] = r end
    T.Equal(byValue["PRIEST.shadow"] and byValue["PRIEST.shadow"].reason, "excludeClass", "priest build excluded by condition")
    T.Equal(byValue["PRIEST.shadow"] and byValue["PRIEST.shadow"].index, 1, "points at condition 1")
    T.Equal(byValue["MAGE.fire"] and byValue["MAGE.fire"].reason, "soloFor", "solo tier rules out fire mage")
    T.Equal(byValue["MAGE.fire"] and byValue["MAGE.fire"].index, 2, "points at condition 2")
    T.Check(byValue["MAGE.frost"] == nil, "frost mage is a candidate")
    for _, r in ipairs(rejected) do T.Check(type(r.reason) == "string", "every rejection has a reason key") end

    -- Exclusion and lock reasons on profession cells.
    local p = Model.NewPlan("Forever", "Alliance")
    Model.AddNew(p)
    Model.AddExcluded(p, "new:1", "prof1", "engineering")
    local char = Model.GetCharacter(p, "new:1")
    char.fields.prof2 = "blacksmithing.armor"
    Model.SetState(p, "new:1", "prof2", "lock")
    local _, _, rej = Engine.CheckCellCandidates(p, catalog, "new:1", "prof1", { reasons = true })
    local r = {}
    for _, item in ipairs(rej) do r[item.value] = item end
    T.Equal(r["engineering.goblin"] and r["engineering.goblin"].reason, "excluded", "excluded subtree")
    T.Equal(r["engineering.goblin"] and r["engineering.goblin"].by, "engineering", "names the excluded node")
    T.Equal(r["blacksmithing.weapon.axe"] and r["blacksmithing.weapon.axe"].reason, "lockedOther", "same root locked in slot 2")
    T.Check(r["engineering"] == nil and r["blacksmithing"] == nil, "parents are not separate entries")

    -- Change rule protecting the current build.
    local q = Model.NewPlan("Forever", "Alliance")
    Model.AddExisting(q, { key = "a", race = "HUMAN", class = "WARRIOR", build = "WARRIOR.arms", lockBuild = false })
    q.options.protection = { build = true }
    local _, _, rb = Engine.CheckCellCandidates(q, catalog, "a", "build", { reasons = true })
    local fury
    for _, item in ipairs(rb) do if item.value == "WARRIOR.fury" then fury = item end end
    T.Equal(fury and fury.reason, "protected", "protected build rule named")
    T.Equal(fury and fury.field, "build", "names the build rule")
end)
