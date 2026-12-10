-- Catalog integrity and plan model rules.
local T = ...
local Addon = T.Addon
local Model, Engine = Addon.Model, Addon.Engine

local ARMOR = { cloth = true, leather = true, mail = true, plate = true }

for _, target in ipairs({ "Forever", "Mists" }) do
    T.Case(target .. " catalog integrity", function()
        local catalog = Addon.Catalogs[target]
        T.Equal(catalog.target, target, "target id")
        T.Equal(catalog.buildLabelKey, target == "Forever" and "buildTalent" or "buildSpec", "buildLabelKey")
        local expectedRule = "paid"
        if target == "Forever" then expectedRule = false end
        T.Equal(catalog.rules.raceChangeForExisting, expectedRule, "race rule")
        T.Check(catalog.professionSlots == nil, "professionSlots is not hardcoded in the catalog")
        local index = Model.IndexCatalog(catalog)
        local ids = {}
        local function Id(id)
            T.Check(type(id) == "string" and string.match(id, "^[%w._:]+$") ~= nil, "ASCII id " .. tostring(id))
            T.Check(not ids[id], "unique id " .. tostring(id))
            ids[id] = true
        end
        for _, c in ipairs(catalog.classes) do
            Id("class:" .. c.id)
            T.Check(ARMOR[c.armor], c.id .. " armor")
            T.Check(#index.buildsByClass[c.id] >= 3, c.id .. " has builds")
        end
        for _, r in ipairs(catalog.races) do
            Id("race:" .. r.id)
            for _, classId in ipairs(r.classes) do T.Check(index.classes[classId] ~= nil, r.id .. " class " .. classId) end
        end
        for _, b in ipairs(catalog.builds) do
            Id(b.id)
            T.Check(Model.ROLES[b.role], b.id .. " role")
            T.Check(b.solo == 0 or b.solo == 1 or b.solo == 2, b.id .. " solo")
            T.Equal(b.armor, index.classes[b.class].armor, b.id .. " armor follows class")
            T.Check(type(b.nameKey) == "string", b.id .. " nameKey")
        end
        for _, id in ipairs(index.nodeOrder) do
            Id(id)
            local node = index.nodes[id]
            if node.parent then T.Check(string.sub(id, 1, #node.parent + 1) == node.parent .. ".", id .. " path id") end
        end
        for _, feed in ipairs(catalog.feeds) do
            T.Check(index.nodes[feed.from] and index.nodes[feed.from].gathering, "feed from gathering " .. feed.from)
            T.Check(index.nodes[feed.to] and not index.nodes[feed.to].parent, "feed to root " .. feed.to)
        end
        for _, item in ipairs(catalog.items) do
            Id("item:" .. item.id)
            T.Check(index.nodes[item.craft] ~= nil, item.id .. " craft node")
        end
        for _, faction in ipairs(catalog.factions) do
            for _, c in ipairs(catalog.classes) do
                -- Every class is playable on each faction except Forever's
                -- druid-only-NightElf/Highborne style limits are still >= 1.
                T.Check(#Model.RacesFor(index, faction, c.id) >= 1, faction .. " has a race for " .. c.id)
            end
        end
    end)
end

T.Case("Forever profession tree and feeds", function()
    local index = Model.IndexCatalog(Addon.Catalogs.Forever)
    for _, id in ipairs({ "engineering.gnomish", "engineering.goblin", "leatherworking.dragonscale",
        "leatherworking.elemental", "leatherworking.tribal", "blacksmithing.armor", "blacksmithing.weapon.axe",
        "blacksmithing.weapon.hammer", "blacksmithing.weapon.sword", "alchemy", "enchanting", "tailoring" }) do
        T.Check(index.nodes[id] and index.nodes[id].leaf, "leaf " .. id)
    end
    for _, id in ipairs({ "mining", "herbalism", "skinning" }) do T.Check(index.nodes[id].gathering, "gathering " .. id) end
    T.Check(not index.nodes.enchanting.gathering, "enchanting is not gathering")
    T.Equal(table.concat(index.feedsFrom.mining, ","), "engineering,blacksmithing", "mining feeds")
    T.Equal(index.feedsFrom.skinning[1], "leatherworking", "skinning feeds")
    T.Equal(index.feedsFrom.herbalism[1], "alchemy", "herbalism feeds")
    T.Check(Model.IsUnder(index, "blacksmithing.weapon.axe", "blacksmithing.weapon"), "IsUnder subtree")
    T.Check(not Model.IsUnder(index, "blacksmithing.armor", "blacksmithing.weapon"), "IsUnder sibling")
    T.Equal(Model.ProfSlotCost(index, "mining", "mining"), 0, "same cost")
    T.Equal(Model.ProfSlotCost(index, "engineering", "engineering.goblin"), 0, "refine parent cost")
    T.Equal(Model.ProfSlotCost(index, "engineering.gnomish", "engineering.goblin"), 1, "branch cost")
    T.Equal(Model.ProfSlotCost(index, "mining", "herbalism"), 2, "profession cost")
    T.Equal(Model.ProfSlotCost(index, nil, "herbalism"), 0, "empty slot cost")
end)

T.Case("Forever Alliance combinations from the user document", function()
    local index = Model.IndexCatalog(Addon.Catalogs.Forever)
    local pairs_ = { { "HIGHBORNE", "DRUID" }, { "HUMAN", "PALADIN" }, { "NIGHTELF", "HUNTER" }, { "HIGHBORNE", "MAGE" },
        { "HIGHBORNE", "ROGUE" }, { "DWARF", "SHAMAN" }, { "GNOME", "WARLOCK" }, { "HUMAN", "PRIEST" }, { "HUMAN", "WARRIOR" } }
    for _, p in ipairs(pairs_) do
        T.Check(Model.IsRaceAllowed(index, "Alliance", p[2], p[1]), p[1] .. " " .. p[2])
    end
    T.Check(not Model.IsRaceAllowed(index, "Alliance", "SHAMAN", "HUMAN"), "human shaman not allowed")
    T.Check(not Model.IsRaceAllowed(index, "Horde", "DRUID", "HIGHBORNE"), "highborne is alliance only")
end)

T.Case("plan validation", function()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance")
    Model.AddExisting(plan, { key = "a", race = "HUMAN", class = "PALADIN", build = "PALADIN.holy",
        prof1 = "mining", prof2 = "mining.nope" })
    plan.constraints = { { kind = "role", role = "bard", min = 1 }, { kind = "nonsense" } }
    plan.preferences = { "coverage", "coverage" }
    local ok, errors = Model.Validate(plan, catalog)
    T.Check(not ok, "invalid plan rejected")
    local codes = {}
    for _, e in ipairs(errors) do codes[e.code] = true end
    T.Check(codes.unknownProfession, "unknown profession node")
    T.Check(codes.constraintRole, "bad role")
    T.Check(codes.unknownConstraint, "unknown constraint")
    T.Check(codes.duplicatePreference, "duplicate preference")
    T.Equal(Engine.Solve(plan, catalog).status, "invalid", "engine refuses invalid plans")
    plan.preferences = { "fewerChanges", "coverage", "selfSufficient", "enchantByArmor", "fewerPaidRace", "coverage" }
    local _, errors2 = Model.Validate(plan, catalog)
    local tooMany = false
    for _, e in ipairs(errors2) do if e.code == "tooManyPreferences" then tooMany = true end end
    T.Check(tooMany, "more than five preferences rejected")
end)

T.Case("profession slots are an unordered set", function()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance", { keepExisting = false })
    Model.AddExisting(plan, { key = "a", race = "HUMAN", class = "PRIEST", build = "PRIEST.holy",
        prof1 = "tailoring", prof2 = "alchemy" })
    -- Locks name the values in swapped slots; that is not a change.
    local char = Model.GetCharacter(plan, "a")
    char.fields.prof1, char.fields.prof2 = "alchemy", "tailoring"
    Model.SetState(plan, "a", "prof1", "lock")
    Model.SetState(plan, "a", "prof2", "lock")
    plan.preferences = { "fewerChanges" }
    local result = Engine.Solve(plan, catalog)
    T.Equal(result.status, "ok", "status")
    T.Equal(#result.plans.primary.changes, 0, "swap is not a change")
    T.Equal(result.plans.primary.characters.a.prof1, "alchemy", "slot follows the lock")
end)

T.Case("keepExisting implicitly locks existing cells", function()
    local catalog = Addon.Catalogs.Forever
    local plan = Model.NewPlan("Forever", "Alliance", { keepExisting = true })
    Model.AddExisting(plan, { key = "a", race = "HUMAN", class = "WARRIOR", build = "WARRIOR.arms",
        prof1 = "mining", prof2 = "blacksmithing.armor", lockBuild = false })
    T.Equal(Model.GetCellState(plan, catalog, "a", "prof1"), "lock", "prof locked by keepExisting")
    T.Equal(Model.GetCellState(plan, catalog, "a", "build"), "lock", "build locked by keepExisting")
    T.Equal(Model.GetCellState(plan, catalog, "a", "class"), "fixed", "class fixed")
    plan.options.allowChange = { a = true }
    T.Equal(Model.GetCellState(plan, catalog, "a", "prof1"), nil, "allowChange lifts the implicit lock")
end)
