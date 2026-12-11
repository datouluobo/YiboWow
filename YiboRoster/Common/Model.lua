local _, Addon = ...

-- Plan model: construction, validation, catalog indexing and reversible edit
-- operations. Pure Lua 5.1; no WoW API calls, so it also runs offline.

local Model = {}
Addon.Model = Model

Model.VERSION = 1
Model.DEFAULT_SLOTS = 2
Model.MAX_PREFERENCES = 5
Model.IDENTITY_FIELDS = { "race", "class", "build" }
Model.PREFERENCES = {
    fewerChanges = true, coverage = true, selfSufficient = true, enchantByArmor = true, fewerPaidRace = true,
    fewerProfessions = true, fewerBranches = true, fewerBuilds = true,
}
Model.CONSTRAINT_KINDS = {
    role = true, solo = true, soloFor = true, profession = true, feed = true,
    includeClass = true, excludeClass = true, excludeRace = true, buildFor = true, count = true,
}
Model.ROLES = { tank = true, healer = true, dps = true }
Model.CELL_STATES = { lock = true, must = true }

local function DeepCopy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    for k, v in pairs(value) do copy[DeepCopy(k, seen)] = DeepCopy(v, seen) end
    return copy
end
Model.DeepCopy = DeepCopy

function Model.Copy(plan) return DeepCopy(plan) end

function Model.ProfFields(slots)
    local list = {}
    for i = 1, (slots or Model.DEFAULT_SLOTS) do list[i] = "prof" .. i end
    return list
end

function Model.IsProfField(field)
    return type(field) == "string" and string.match(field, "^prof%d+$") ~= nil
end

-------------------------------------------------------------------------------
-- Catalog index
-------------------------------------------------------------------------------

local indexCache = setmetatable({}, { __mode = "k" })

function Model.IndexCatalog(catalog)
    local cached = indexCache[catalog]
    if cached then return cached end
    local index = {
        classes = {}, classOrder = {}, races = {}, raceOrder = {}, racesByFactionClass = {},
        builds = {}, buildOrder = {}, buildsByClass = {},
        nodes = {}, nodeOrder = {}, leaves = {}, roots = {},
        feedsFrom = {}, feedsTo = {}, feedList = {}, items = {}, itemOrder = {},
        armorGroups = catalog.armorGroups or {}, factions = {},
    }
    for _, faction in ipairs(catalog.factions or {}) do
        index.factions[faction] = true
        index.racesByFactionClass[faction] = {}
    end
    for i, class in ipairs(catalog.classes or {}) do
        index.classes[class.id] = class
        index.classOrder[i] = class.id
        index.buildsByClass[class.id] = {}
    end
    for i, race in ipairs(catalog.races or {}) do
        index.races[race.id] = race
        index.raceOrder[i] = race.id
        local factions = race.factions or { race.faction }
        for _, faction in ipairs(factions) do
            local byClass = index.racesByFactionClass[faction]
            if not byClass then
                byClass = {}
                index.racesByFactionClass[faction] = byClass
            end
            for _, classId in ipairs(race.classes or {}) do
                byClass[classId] = byClass[classId] or {}
                table.insert(byClass[classId], race.id)
            end
        end
    end
    for i, build in ipairs(catalog.builds or {}) do
        index.builds[build.id] = build
        index.buildOrder[i] = build.id
        if index.buildsByClass[build.class] then table.insert(index.buildsByClass[build.class], build) end
    end
    local function AddNode(def, parent, depth)
        local node = {
            id = def.id, parent = parent and parent.id, root = parent and parent.root or def.id, depth = depth,
            children = {}, nameKey = def.nameKey, gathering = def.gathering or (parent and parent.gathering) or false,
            verified = def.verified ~= false, order = #index.nodeOrder + 1,
        }
        index.nodes[def.id] = node
        table.insert(index.nodeOrder, def.id)
        if parent then table.insert(parent.children, def.id) end
        for _, child in ipairs(def.children or {}) do AddNode(child, node, depth + 1) end
        node.leaf = #node.children == 0
        return node
    end
    for _, def in ipairs(catalog.professions or {}) do
        AddNode(def, nil, 0)
        table.insert(index.roots, def.id)
    end
    for _, id in ipairs(index.nodeOrder) do
        if index.nodes[id].leaf then table.insert(index.leaves, id) end
    end
    for _, feed in ipairs(catalog.feeds or {}) do
        index.feedsFrom[feed.from] = index.feedsFrom[feed.from] or {}
        index.feedsTo[feed.to] = index.feedsTo[feed.to] or {}
        table.insert(index.feedsFrom[feed.from], feed.to)
        table.insert(index.feedsTo[feed.to], feed.from)
        table.insert(index.feedList, { from = feed.from, to = feed.to })
    end
    for i, item in ipairs(catalog.items or {}) do
        index.items[item.id] = item
        index.itemOrder[i] = item.id
    end
    indexCache[catalog] = index
    return index
end

function Model.GetRoot(index, nodeId)
    local node = nodeId and index.nodes[nodeId]
    return node and node.root or nodeId
end

-- True when `nodeId` equals `ancestorId` or lies anywhere in its subtree.
function Model.IsUnder(index, nodeId, ancestorId)
    if nodeId == nil or ancestorId == nil then return false end
    local id = nodeId
    while id do
        if id == ancestorId then return true end
        local node = index.nodes[id]
        id = node and node.parent
    end
    return false
end

function Model.Ancestors(index, nodeId)
    local list = {}
    local id = nodeId
    while id do
        table.insert(list, id)
        local node = index.nodes[id]
        id = node and node.parent
    end
    return list
end

function Model.RacesFor(index, faction, classId)
    local byClass = index.racesByFactionClass[faction]
    return byClass and byClass[classId] or {}
end

function Model.IsRaceAllowed(index, faction, classId, raceId)
    for _, id in ipairs(Model.RacesFor(index, faction, classId)) do
        if id == raceId then return true end
    end
    return false
end

-- Cost of turning profession slot value `from` into `to`:
-- 0 = unchanged, refined into a descendant branch, or filling an empty slot;
-- 1 = same profession, different branch; 2 = a different profession.
function Model.ProfSlotCost(index, from, to)
    if from == nil then return 0 end
    if to == from or Model.IsUnder(index, to, from) then return 0 end
    if Model.GetRoot(index, from) == Model.GetRoot(index, to) then return 1 end
    return 2
end

-------------------------------------------------------------------------------
-- Plan construction
-------------------------------------------------------------------------------

function Model.NewPlan(target, faction, options)
    options = options or {}
    return {
        version = Model.VERSION,
        target = target,
        faction = faction,
        characters = {},
        state = {},
        excluded = {},
        constraints = {},
        preferences = {},
        options = {
            keepExisting = options.keepExisting and true or false,
            allowPaidRaceChange = options.allowPaidRaceChange and true or false,
            newCount = 0,
            allowChange = {},
        },
    }
end

local CHARACTER_FIELDS = { "race", "class", "build", "prof1", "prof2", "prof3" }

local function CopyFields(source)
    local fields = {}
    for _, field in ipairs(CHARACTER_FIELDS) do fields[field] = source[field] end
    return fields
end

local LEGACY_COUNTS = {
    role = { "role", "role" }, solo = { "solo", "tier" }, profession = { "profession", "node" },
    includeClass = { "class", "class" }, excludeClass = { "class", "class" }, excludeRace = { "race", "race" },
}

function Model.AsCount(condition)
    if condition.kind == "count" then return condition end
    local spec = LEGACY_COUNTS[condition.kind]
    if not spec then return nil end
    local excludes = condition.kind == "excludeClass" or condition.kind == "excludeRace"
    return { kind = "count", match = { kind = spec[1], value = condition[spec[2]] },
        op = excludes and "atMost" or "atLeast", amount = excludes and 0 or (condition.min or 1) }
end

function Model.CountIncludes(condition, char)
    if char.missing or condition.targetRemoved then return false end
    local scope = condition.scope
    return scope == nil or scope == "all"
        or (scope == "existing" and char.existing == true)
        or (scope == "new" and not char.existing)
        or (scope == "character" and char.key == condition.char)
end

function Model.CountBounds(condition)
    local op = condition.op or "atLeast"
    return (op == "atMost" and 0 or condition.amount),
        (op == "atLeast" or op == "more") and math.huge or condition.amount
end

function Model.CountDistance(condition, hits)
    if condition.op == "more" then return -hits end
    local low, high = Model.CountBounds(condition)
    return math.max(0, low - hits, hits - high)
end

function Model.IsProtected(plan, char, field, slot)
    local policy = plan.options.protection
    if not (char.existing and policy and policy[field]) then return false end
    local exceptions = (policy.exceptions or {})[char.key] or {}
    return not exceptions[field] and not (slot and exceptions[field .. ":" .. slot])
end

function Model.GetCharacter(plan, key)
    for i, char in ipairs(plan.characters) do
        if char.key == key then return char, i end
    end
    return nil
end

-- info: { key = Core character id, race, class, build, prof1, prof2 } (current state).
-- The build cell starts explicitly locked, as the product spec requires; pass
-- lockBuild = false to start it free.
function Model.AddExisting(plan, info)
    local key = tostring(info.key)
    local char = { key = key, existing = true, current = CopyFields(info), fields = CopyFields(info) }
    table.insert(plan.characters, char)
    plan.state[key] = plan.state[key] or {}
    if info.build and info.lockBuild ~= false then plan.state[key].build = "lock" end
    return char
end

local function NextNewKey(plan)
    local n = 1
    while Model.GetCharacter(plan, "new:" .. n) do n = n + 1 end
    return "new:" .. n
end

local function CountNew(plan)
    local n = 0
    for _, char in ipairs(plan.characters) do
        if not char.existing then n = n + 1 end
    end
    return n
end

function Model.AddNew(plan, fields)
    local key = NextNewKey(plan)
    local char = { key = key, existing = false, fields = CopyFields(fields or {}) }
    table.insert(plan.characters, char)
    plan.state[key] = plan.state[key] or {}
    plan.options.newCount = CountNew(plan)
    return char
end

function Model.RemoveCharacter(plan, key)
    local char, position = Model.GetCharacter(plan, key)
    if not char then return nil end
    table.remove(plan.characters, position)
    local snapshot = { char = char, position = position, state = plan.state[key], excluded = plan.excluded[key] }
    plan.state[key] = nil
    plan.excluded[key] = nil
    plan.options.newCount = CountNew(plan)
    return snapshot
end

-- Adds or removes trailing new characters so that options.newCount == n.
function Model.SetNewCount(plan, n)
    while CountNew(plan) < n do Model.AddNew(plan) end
    for i = #plan.characters, 1, -1 do
        if CountNew(plan) <= n then break end
        if not plan.characters[i].existing then Model.RemoveCharacter(plan, plan.characters[i].key) end
    end
    plan.options.newCount = CountNew(plan)
end

-------------------------------------------------------------------------------
-- Cell rules and three-state
-------------------------------------------------------------------------------

-- "fixed": never changeable (class of existing; Forever race of existing;
--          Mists race of existing unless allowPaidRaceChange)
-- "implicitLock": keepExisting default lock, overridable by an explicit state
-- nil: freely changeable
function Model.CellRule(plan, catalog, char, field)
    if not char.existing then return nil end
    if field == "class" then return "fixed" end
    local options = plan.options or {}
    if field == "race" then
        local rule = catalog.rules and catalog.rules.raceChangeForExisting
        if rule ~= "paid" or not options.allowPaidRaceChange then return "fixed" end
    end
    if options.keepExisting and not (options.allowChange and options.allowChange[char.key]) then
        return "implicitLock"
    end
    return nil
end

function Model.IsChangeable(plan, catalog, key, field)
    local char = Model.GetCharacter(plan, key)
    return char ~= nil and Model.CellRule(plan, catalog, char, field) ~= "fixed"
end

-- Returns effectiveState ("fixed"|"lock"|"must"|nil), lockValue, isImplicit.
function Model.GetCellState(plan, catalog, key, field)
    local char = Model.GetCharacter(plan, key)
    if not char then return nil end
    local fields = char.fields or {}
    local rule = Model.CellRule(plan, catalog, char, field)
    if rule == "fixed" then
        local value = char.current and char.current[field]
        if value == nil then value = fields[field] end
        return "fixed", value
    end
    local explicit = plan.state[key] and plan.state[key][field]
    if explicit then return explicit, fields[field] end
    if rule == "implicitLock" then return "lock", fields[field], true end
    return nil, fields[field]
end

function Model.SetState(plan, key, field, state)
    plan.state[key] = plan.state[key] or {}
    local old = plan.state[key][field]
    plan.state[key][field] = state
    return old
end

function Model.GetExcluded(plan, key, field)
    return plan.excluded[key] and plan.excluded[key][field] or {}
end

function Model.IsExcluded(plan, key, field, value)
    for _, v in ipairs(Model.GetExcluded(plan, key, field)) do
        if v == value then return true end
    end
    return false
end

function Model.AddExcluded(plan, key, field, value, position)
    if value == nil or Model.IsExcluded(plan, key, field, value) then return false end
    plan.excluded[key] = plan.excluded[key] or {}
    plan.excluded[key][field] = plan.excluded[key][field] or {}
    local list = plan.excluded[key][field]
    if position and position <= #list + 1 then table.insert(list, position, value) else table.insert(list, value) end
    return true
end

function Model.RemoveExcluded(plan, key, field, value)
    local list = plan.excluded[key] and plan.excluded[key][field]
    if not list then return false end
    for i, v in ipairs(list) do
        if v == value then
            table.remove(list, i)
            return true, i
        end
    end
    return false
end

-------------------------------------------------------------------------------
-- Reversible operations (used by Engine.ApplySuggestions / UndoSuggestions)
-------------------------------------------------------------------------------

-- Applies `op` to `plan` in place; returns the inverse operation.
function Model.ApplyOp(plan, op)
    local kind = op.op
    if kind == "setConstraint" then
        local c = plan.constraints[op.index]
        local old = c[op.field]
        c[op.field] = op.value
        return { op = "setConstraint", index = op.index, field = op.field, value = old }
    elseif kind == "disableConstraint" then
        plan.constraints[op.index].disabled = true
        return { op = "enableConstraint", index = op.index }
    elseif kind == "enableConstraint" then
        plan.constraints[op.index].disabled = nil
        return { op = "disableConstraint", index = op.index }
    elseif kind == "unexclude" then
        local _, position = Model.RemoveExcluded(plan, op.char, op.field, op.value)
        return { op = "exclude", char = op.char, field = op.field, value = op.value, position = position }
    elseif kind == "exclude" then
        Model.AddExcluded(plan, op.char, op.field, op.value, op.position)
        return { op = "unexclude", char = op.char, field = op.field, value = op.value }
    elseif kind == "setState" then
        local old = Model.SetState(plan, op.char, op.field, op.value)
        return { op = "setState", char = op.char, field = op.field, value = old }
    elseif kind == "allowChange" then
        plan.options.allowChange = plan.options.allowChange or {}
        local old = plan.options.allowChange[op.char]
        plan.options.allowChange[op.char] = op.value
        return { op = "allowChange", char = op.char, value = old }
    elseif kind == "setProtection" then
        local policy = plan.options.protection or {}
        plan.options.protection = policy
        if op.char then
            policy.exceptions = policy.exceptions or {}
            policy.exceptions[op.char] = policy.exceptions[op.char] or {}
            policy = policy.exceptions[op.char]
        end
        local old = policy[op.field]
        policy[op.field] = op.value
        return { op = "setProtection", field = op.field, char = op.char, value = old }
    elseif kind == "setOption" then
        local old = plan.options[op.field]
        plan.options[op.field] = op.value
        return { op = "setOption", field = op.field, value = old }
    elseif kind == "addCharacter" then
        local char = Model.AddNew(plan, op.fields)
        return { op = "removeCharacter", char = char.key }
    elseif kind == "removeCharacter" then
        local snapshot = Model.RemoveCharacter(plan, op.char)
        return { op = "restoreCharacter", snapshot = snapshot }
    elseif kind == "restoreCharacter" then
        local s = op.snapshot
        table.insert(plan.characters, math.min(s.position, #plan.characters + 1), s.char)
        plan.state[s.char.key] = s.state
        plan.excluded[s.char.key] = s.excluded
        plan.options.newCount = CountNew(plan)
        return { op = "removeCharacter", char = s.char.key }
    end
    error("Unknown plan op: " .. tostring(kind))
end

-- Writes the values of an engine result plan into plan.fields so the next
-- round of lock / must marks refers to what the player is looking at.
function Model.AdoptResult(plan, resultPlan)
    for key, values in pairs(resultPlan.characters) do
        local char = Model.GetCharacter(plan, key)
        if char then
            for _, field in ipairs(CHARACTER_FIELDS) do
                if values[field] ~= nil or (Model.IsProfField(field) and plan.options.protection
                    and plan.options.protection.empty) then
                    char.fields[field] = values[field]
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Validation
-------------------------------------------------------------------------------

function Model.Validate(plan, catalog, opts)
    local errors = {}
    local function Fail(code, extra)
        local e = extra or {}
        e.code = code
        table.insert(errors, e)
    end
    if type(plan) ~= "table" then
        Fail("planMissing")
        return false, errors
    end
    local index = Model.IndexCatalog(catalog)
    local slots = (opts and opts.professionSlots) or Model.DEFAULT_SLOTS
    if plan.target ~= catalog.target then Fail("targetMismatch") end
    if not index.factions[plan.faction] then Fail("unknownFaction") end
    local policy = plan.options and plan.options.protection
    if policy ~= nil then
        if type(policy) ~= "table" then
            Fail("invalidProtection")
        else
            for _, key in ipairs({ "maxCharacters", "maxProfessions" }) do
                local n = policy[key]
                if n ~= nil and (type(n) ~= "number" or n < 0 or n % 1 ~= 0) then Fail("invalidProtection") end
            end
            if policy.empty and policy.empty ~= "allow" and policy.empty ~= "preserve" then Fail("invalidProtection") end
            if policy.exceptions ~= nil then
                if type(policy.exceptions) ~= "table" then Fail("invalidProtection")
                else
                    for _, exception in pairs(policy.exceptions) do
                        if type(exception) ~= "table" then Fail("invalidProtection") end
                    end
                end
            end
        end
    end
    local seen = {}
    for _, char in ipairs(plan.characters or {}) do
        local key = char.key
        if type(key) ~= "string" or key == "" then
            Fail("characterKey")
        elseif seen[key] then
            Fail("duplicateCharacter", { char = key })
        else
            seen[key] = true
            local f = char.fields or {}
            if char.existing and not (char.current and char.current.class and char.current.race) then
                Fail("existingIdentityMissing", { char = key })
            end
            if f.class and not index.classes[f.class] then Fail("unknownClass", { char = key, field = "class" }) end
            if f.race and not index.races[f.race] then Fail("unknownRace", { char = key, field = "race" }) end
            if f.build then
                local build = index.builds[f.build]
                if not build then
                    Fail("unknownBuild", { char = key, field = "build" })
                elseif f.class and build.class ~= f.class then
                    Fail("buildClassMismatch", { char = key, field = "build" })
                end
            end
            local roots = {}
            for _, field in ipairs(Model.ProfFields(slots)) do
                local node = f[field]
                if node ~= nil then
                    if not index.nodes[node] then
                        Fail("unknownProfession", { char = key, field = field })
                    else
                        local root = index.nodes[node].root
                        if roots[root] then Fail("duplicateProfession", { char = key, field = field }) end
                        roots[root] = true
                    end
                end
            end
            for field, state in pairs(plan.state[key] or {}) do
                if not Model.CELL_STATES[state] then Fail("unknownState", { char = key, field = field }) end
            end
        end
    end
    local function ValidCount(c, soft)
        local function ValidMatch(match)
            if type(match) ~= "table" then return false end
            local kind, value = match.kind, match.value
            return (kind == "role" and Model.ROLES[value])
                or (kind == "solo" and (value == 1 or value == 2))
                or (kind == "class" and index.classes[value])
                or (kind == "race" and index.races[value])
                or (kind == "profession" and index.nodes[value])
        end
        return ValidMatch(c.match) and (c.filter == nil or ValidMatch(c.filter))
            and (c.scope == nil or c.scope == "all" or c.scope == "existing" or c.scope == "new"
                or (c.scope == "character" and type(c.char) == "string"))
            and (c.op == "atLeast" or c.op == "atMost" or c.op == "exactly" or (soft and c.op == "more"))
            and type(c.amount) == "number" and c.amount >= 0 and c.amount % 1 == 0
    end
    for i, c in ipairs(plan.constraints or {}) do
        local kind = c.kind
        if not Model.CONSTRAINT_KINDS[kind] then
            Fail("unknownConstraint", { index = i })
        elseif kind == "count" and not ValidCount(c) then
            Fail("constraintCount", { index = i })
        elseif kind == "role" and not Model.ROLES[c.role] then
            Fail("constraintRole", { index = i })
        elseif (kind == "solo" or kind == "soloFor") and not (type(c.tier) == "number" and c.tier >= 0 and c.tier <= 2) then
            Fail("constraintTier", { index = i })
        elseif kind == "profession" and not index.nodes[c.node] then
            Fail("constraintNode", { index = i })
        elseif kind == "feed" and not index.feedsFrom[c.from] then
            Fail("constraintFeed", { index = i })
        elseif (kind == "includeClass" or kind == "excludeClass") and not index.classes[c.class] then
            Fail("constraintClass", { index = i })
        elseif kind == "excludeRace" and not index.races[c.race] then
            Fail("constraintRace", { index = i })
        elseif (kind == "soloFor" or kind == "buildFor") and not seen[c.char] then
            Fail("constraintCharacter", { index = i })
        elseif kind == "buildFor" and not index.builds[c.build] then
            Fail("constraintBuild", { index = i })
        end
        if c.min ~= nil and not (type(c.min) == "number" and c.min >= 1) then Fail("constraintMin", { index = i }) end
    end
    local prefs = plan.preferences or {}
    if #prefs > Model.MAX_PREFERENCES then Fail("tooManyPreferences") end
    local prefSeen = {}
    for i, name in ipairs(prefs) do
        if type(name) == "table" then
            if name.kind ~= "count" or not ValidCount(name, true) then Fail("constraintCount", { index = i }) end
        else
            if not Model.PREFERENCES[name] then Fail("unknownPreference", { index = i }) end
            if prefSeen[name] then Fail("duplicatePreference", { index = i }) end
            prefSeen[name] = true
        end
    end
    return #errors == 0, errors
end
