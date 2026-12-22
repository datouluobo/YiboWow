local _, Addon = ...

-- Roster solver: backtracking with pruning, three-state cells and exclusion
-- lists, ranked diverse plans, infeasibility suggestions, handoff order and
-- template reasons. Target independent; no WoW API (only `coroutine`).
--
-- Variables per character: `build` (class follows from build) and `profs`
-- (an unordered set of professionSlots nodes with distinct roots). Race does
-- not interact with anything but class, so it is resolved per class after the
-- search (current race first, then the previous value, then catalog order).

local Model = Addon.Model
local Engine = {}
Addon.Engine = Engine

Engine.DEFAULTS = {
    professionSlots = 2,
    maxSolutions = 60,      -- feasible solutions collected before ranking
    maxIterations = 200000, -- main search cap; result is flagged truncated
    checkIterations = 20000, -- cap per feasibility check during diagnosis
    checkSolutions = 20,    -- solutions a check collects for its estimate
    comboLimit = 200,       -- max pairwise checks when no single relaxation works
    maxDiagnosisIterations = 2000000,
    maxSuggestions = 5,
    budget = 2000,          -- default Step budget
}

-- Suggestion ordering (product doc §6.2): smaller rank = smaller change.
Engine.SUGGESTION_RANK = {
    relaxMin = 1, lowerTier = 1, unexclude = 2, unlock = 3,
    allowChange = 4, allowPaidRace = 4, relaxPolicy = 4, removeConstraint = 5, addCharacter = 6,
}

local function MergeOptions(opts)
    local merged = {}
    for k, v in pairs(Engine.DEFAULTS) do merged[k] = v end
    if opts then for k, v in pairs(opts) do merged[k] = v end end
    return merged
end

-------------------------------------------------------------------------------
-- Domains
-------------------------------------------------------------------------------

local function NewContext(plan, catalog, opts)
    local ctx = {
        plan = plan, catalog = catalog, index = Model.IndexCatalog(catalog), slots = opts.professionSlots,
        profFields = Model.ProfFields(opts.professionSlots), active = {},
        excludeClass = {}, excludeRace = {}, buildFor = {}, soloFor = {}, raceCache = {},
        -- Constraint index behind each unary rule (rejection reasons).
        buildForIndex = {}, soloForIndex = {},
    }
    for i, c in ipairs(plan.constraints or {}) do
        if not c.disabled then
            table.insert(ctx.active, { index = i, c = c })
            if c.kind == "excludeClass" then
                ctx.excludeClass[c.class] = ctx.excludeClass[c.class] or i
            elseif c.kind == "excludeRace" then
                ctx.excludeRace[c.race] = ctx.excludeRace[c.race] or i
            elseif c.kind == "buildFor" then
                ctx.buildFor[c.char] = ctx.buildFor[c.char] or {}
                table.insert(ctx.buildFor[c.char], c.build)
                ctx.buildForIndex[c.char] = ctx.buildForIndex[c.char] or {}
                ctx.buildForIndex[c.char][c.build] = ctx.buildForIndex[c.char][c.build] or i
            elseif c.kind == "soloFor" then
                if (c.tier or 0) > (ctx.soloFor[c.char] or -1) then ctx.soloForIndex[c.char] = i end
                ctx.soloFor[c.char] = math.max(ctx.soloFor[c.char] or 0, c.tier or 0)
            end
        end
    end
    for _, list in ipairs({ plan.constraints or {}, plan.preferences or {} }) do
        for _, c in ipairs(list) do
            if type(c) == "table" and c.kind == "count" and not c.disabled
                and (c.match.kind == "race" or (c.filter and c.filter.kind == "race")) then
                ctx.searchRaces = true
            end
        end
    end
    return ctx
end

local function IsLockedState(state) return state == "lock" or state == "fixed" end

local function RaceDomain(ctx, char, classId)
    local cacheKey = char.key .. "\1" .. classId
    local cached = ctx.raceCache[cacheKey]
    if cached then return cached end
    local plan, index = ctx.plan, ctx.index
    local function Allowed(race)
        return index.races[race] ~= nil and Model.IsRaceAllowed(index, plan.faction, classId, race)
            and not ctx.excludeRace[race] and not Model.IsExcluded(plan, char.key, "race", race)
    end
    local list, seen = {}, {}
    local state, value = Model.GetCellState(plan, ctx.catalog, char.key, "race")
    if IsLockedState(state) and value ~= nil then
        if Allowed(value) then list[1] = value end
    else
        local preferred = { char.current and char.current.race, char.fields and char.fields.race }
        for i = 1, 2 do
            local race = preferred[i]
            if race and not seen[race] and Allowed(race) then
                seen[race] = true
                table.insert(list, race)
            end
        end
        for _, race in ipairs(Model.RacesFor(index, plan.faction, classId)) do
            if not seen[race] and Allowed(race) then
                seen[race] = true
                table.insert(list, race)
            end
        end
    end
    ctx.raceCache[cacheKey] = list
    return list
end

local function ClassDomain(ctx, char)
    local state, value = Model.GetCellState(ctx.plan, ctx.catalog, char.key, "class")
    local source = (IsLockedState(state) and value ~= nil) and { value } or ctx.index.classOrder
    local list = {}
    for _, classId in ipairs(source) do
        if ctx.index.classes[classId] and not ctx.excludeClass[classId]
            and not Model.IsExcluded(ctx.plan, char.key, "class", classId)
            and #RaceDomain(ctx, char, classId) > 0 then
            table.insert(list, classId)
        end
    end
    return list
end

local function BuildDomain(ctx, char)
    local state, value = Model.GetCellState(ctx.plan, ctx.catalog, char.key, "build")
    local locked = IsLockedState(state) and value or nil
    local protected = Model.IsProtected(ctx.plan, char, "build") and char.current and char.current.build
    local required = ctx.buildFor[char.key]
    local tier = ctx.soloFor[char.key] or 0
    local list = {}
    for _, classId in ipairs(ClassDomain(ctx, char)) do
        for _, build in ipairs(ctx.index.buildsByClass[classId] or {}) do
            local ok = (locked == nil or build.id == locked) and (not protected or build.id == protected)
                and (build.solo or 0) >= tier
                and not Model.IsExcluded(ctx.plan, char.key, "build", build.id)
            if ok and required then
                for _, id in ipairs(required) do
                    if id ~= build.id then ok = false end
                end
            end
            if ok then table.insert(list, build) end
        end
    end
    return list
end

-- Lock requirements (any tree level) and excluded subtrees of the prof cells.
local function ProfRequirements(ctx, char)
    local reqs, excluded, slotLocks = {}, {}, {}
    for i, field in ipairs(ctx.profFields) do
        local state, value = Model.GetCellState(ctx.plan, ctx.catalog, char.key, field)
        if IsLockedState(state) and value ~= nil and ctx.index.nodes[value] then
            table.insert(reqs, value)
            slotLocks[i] = value
        end
        for _, v in ipairs(Model.GetExcluded(ctx.plan, char.key, field)) do table.insert(excluded, v) end
    end
    return reqs, excluded, slotLocks
end

local function MakeProfValue(index, nodes)
    table.sort(nodes, function(a, b) return index.nodes[a].order < index.nodes[b].order end)
    local value = { nodes = nodes, roots = {}, closure = {}, key = table.concat(nodes, "+") }
    for _, id in ipairs(nodes) do
        value.roots[index.nodes[id].root] = id
        for _, ancestor in ipairs(Model.Ancestors(index, id)) do value.closure[ancestor] = true end
    end
    return value
end

-- Candidate nodes are concrete branches (leaves). A branched profession is
-- one profession whose branches are alternatives (B-002): a lock or a
-- condition on a parent node means "any of its branches", so the parent
-- and inner nodes are never offered as a separate end point. The only
-- exception is an existing character's current value, which may be a
-- parent whose branch is not recorded; it can be kept as is.
local function ProfCandidateNodes(ctx, char)
    local index = ctx.index
    local reqs, excluded = ProfRequirements(ctx, char)
    local seen, candidates, current = {}, {}, {}
    for _, field in ipairs(ctx.profFields) do
        local value = char.existing and char.current and char.current[field]
        if value then current[value] = true end
    end
    local function Add(id)
        local node = id and index.nodes[id]
        if node and not seen[id] and (node.leaf or current[id]) then
            seen[id] = true
            table.insert(candidates, id)
        end
    end
    local function AddTree(id)
        Add(id)
        local node = index.nodes[id]
        if node then for _, child in ipairs(node.children) do AddTree(child) end end
    end
    for _, id in ipairs(index.leaves) do Add(id) end
    for _, id in ipairs(reqs) do AddTree(id) end
    for _, field in ipairs(ctx.profFields) do
        Add(char.current and char.current[field])
        Add(char.fields and char.fields[field])
    end
    local filtered = {}
    for _, id in ipairs(candidates) do
        local bad = false
        for _, ex in ipairs(excluded) do
            if Model.IsUnder(index, id, ex) then
                bad = true
                break
            end
        end
        if not bad then table.insert(filtered, id) end
    end
    table.sort(filtered, function(a, b) return index.nodes[a].order < index.nodes[b].order end)
    return filtered, reqs
end

local function ProfDomain(ctx, char)
    local index, k = ctx.index, ctx.slots
    local candidates, reqs = ProfCandidateNodes(ctx, char)
    local _, _, slotLocks = ProfRequirements(ctx, char)
    local out, pick, usedRoot = {}, {}, {}
    local policy = ctx.plan.options.protection or {}
    local keepEmpty = char.existing and policy.empty == "preserve" and not char.profUnknown
    local minimum = policy.empty == "allow" and 0 or k
    local keepRoot = Model.IsProtected(ctx.plan, char, "profession")
    local keepBranch = Model.IsProtected(ctx.plan, char, "branch")
    if keepEmpty then
        for slot, field in ipairs(ctx.profFields) do
            if not char.current[field] then
                if slotLocks[slot] then return {} end
                k = k - 1
            end
        end
        minimum = k
    end
    local function Recurse(start, depth)
        if depth > minimum then
            local nodes = {}
            for i = 1, depth - 1 do nodes[i] = pick[i] end
            local value = MakeProfValue(index, nodes)
            if keepRoot or keepBranch then
                for _, field in ipairs(ctx.profFields) do
                    local current = char.current[field]
                    if current then
                        local root = index.nodes[current].root
                        local target = value.roots[root]
                        if (not target and Model.IsProtected(ctx.plan, char, "profession", field))
                            or (root ~= current and target ~= current and Model.IsProtected(ctx.plan, char, "branch", field)) then
                            value = nil
                            break
                        end
                    end
                end
            end
            if value then
                for _, req in ipairs(reqs) do
                    local target = value.roots[index.nodes[req].root]
                    if not target or not Model.IsUnder(index, target, req) then value = nil; break end
                end
            end
            if value then table.insert(out, value) end
        end
        if depth > k then return end
        for i = start, #candidates do
            local id = candidates[i]
            local root = index.nodes[id].root
            if not usedRoot[root] then
                usedRoot[root] = true
                pick[depth] = id
                Recurse(i + 1, depth + 1)
                usedRoot[root] = nil
            end
        end
    end
    Recurse(1, 1)
    return out
end

-- Minimum total slot cost between current slots and a value (slots unordered).
local function ProfCost(index, current, fields, nodes)
    local k = #fields
    local best = math.huge
    local used = {}
    local function Recurse(slot, acc)
        if acc >= best then return end
        if slot > k then
            best = acc
            return
        end
        for j = 1, k do
            if not used[j] then
                used[j] = true
                local from, to = current[fields[slot]], nodes[j]
                Recurse(slot + 1, acc + (from and not to and 2 or Model.ProfSlotCost(index, from, to)))
                used[j] = nil
            end
        end
    end
    Recurse(1, 0)
    return best
end

-------------------------------------------------------------------------------
-- Problem
-------------------------------------------------------------------------------

local function MatchPart(match, value)
    if match.kind == "profession" then return value.closure[match.value] == true end
    if match.kind == "role" then return value.build.role == match.value end
    if match.kind == "class" then return value.build.class == match.value end
    if match.kind == "race" then return value.race == match.value end
    return (value.build.solo or 0) >= match.value
end

local function CountTargets(P, c)
    local targets = {}
    for ci, ch in ipairs(P.chars) do
        if Model.CountIncludes(c, ch.char) then
            local t = { ci = ci, build = {}, profs = {} }
            for _, var in ipairs({ ch.vb, ch.vp }) do
                local matchSet = t[var.kind]
                local any, all = false, #var.domain > 0
                for _, value in ipairs(var.domain) do
                    local function Match(match)
                        return (match.kind == "profession") ~= (var.kind == "profs") or MatchPart(match, value)
                    end
                    if Match(c.match) and (not c.filter or Match(c.filter)) then
                        matchSet[value], any = true, true
                    else
                        all = false
                    end
                end
                t[var.kind .. "Any"], t[var.kind .. "All"] = any, all
            end
            targets[#targets + 1] = t
        end
    end
    return targets
end

local function CountRange(targets, assigned, hits)
    local low, high = 0, 0
    for _, t in ipairs(targets) do
        local entry = assigned and assigned[t.ci]
        local b, p = entry and entry.b, entry and entry.p
        if (b and t.build[b] or not b and t.buildAll) and (p and t.profs[p] or not p and t.profsAll) then
            low = low + 1
            if hits then hits[#hits + 1] = t.ci end
        end
        if (b and t.build[b] or not b and t.buildAny) and (p and t.profs[p] or not p and t.profsAny) then
            high = high + 1
        end
    end
    return low, high
end

local function BuildProblem(plan, catalog, opts)
    local ctx = NewContext(plan, catalog, opts)
    local index = ctx.index
    local P = { ctx = ctx, chars = {}, vars = {}, empty = {}, counting = {}, feeds = {},
        prefs = plan.preferences or {}, profFields = ctx.profFields, counts = {}, goals = {},
        policy = plan.options.protection or {} }

    for _, a in ipairs(ctx.active) do
        local c = a.c
        if c.kind == "role" then
            table.insert(P.counting, { index = a.index, var = "build", min = c.min or 1,
                test = function(v) return v.build.role == c.role end })
        elseif c.kind == "solo" then
            table.insert(P.counting, { index = a.index, var = "build", min = c.min or 1,
                test = function(v) return (v.build.solo or 0) >= (c.tier or 0) end })
        elseif c.kind == "includeClass" then
            table.insert(P.counting, { index = a.index, var = "build", min = c.min or 1,
                test = function(v) return v.build.class == c.class end })
        elseif c.kind == "profession" then
            table.insert(P.counting, { index = a.index, var = "profs", min = c.min or 1,
                test = function(v) return v.closure[c.node] == true end })
        elseif c.kind == "feed" then
            table.insert(P.feeds, { index = a.index, from = c.from, receivers = index.feedsFrom[c.from] or {} })
        end
    end

    for ci, char in ipairs(plan.characters) do
        local current = char.existing and (char.current or {}) or {}
        local ch = { key = char.key, existing = char.existing and true or false, current = current,
            fields = char.fields or {}, pos = ci, char = char }
        P.chars[ci] = ch

        local builds = BuildDomain(ctx, char)
        if #builds == 0 then
            table.insert(P.empty, { char = char.key, field = #ClassDomain(ctx, char) == 0 and "class" or "build" })
        end
        local bvals, classes = {}, {}
        for _, build in ipairs(builds) do
            local races = RaceDomain(ctx, char, build.class)
            for ri = 1, ctx.searchRaces and #races or 1 do
                local race = races[ri]
                table.insert(bvals, {
                    build = build, race = race,
                    cost = (ch.existing and current.build and current.build ~= build.id) and 1 or 0,
                    paid = (ch.existing and current.race and race ~= current.race) and 1 or 0,
                    stable = (ch.fields.build == build.id) and 1 or 0,
                })
            end
            classes[build.class] = true
        end
        local onlyClass
        for classId in pairs(classes) do
            if onlyClass then
                onlyClass = false
                break
            end
            onlyClass = classId
        end
        if onlyClass then
            ch.class = onlyClass
            ch.armor = index.classes[onlyClass].armor
        end

        local pvals = ProfDomain(ctx, char)
        if #pvals == 0 then table.insert(P.empty, { char = char.key, field = "prof" }) end
        for _, value in ipairs(pvals) do
            value.cost = ch.existing and ProfCost(index, current, P.profFields, value.nodes) or 0
            value.rootsChanged, value.branchesChanged, value.changed = 0, 0, false
            if ch.existing then
                local oldCount = 0
                for _, field in ipairs(P.profFields) do
                    local old = current[field]
                    if old then
                        oldCount = oldCount + 1
                        local new = value.roots[index.nodes[old].root]
                        if not new then value.rootsChanged = value.rootsChanged + 1
                        elseif new ~= old then value.branchesChanged = value.branchesChanged + 1 end
                    end
                end
                value.changed = oldCount ~= #value.nodes or value.rootsChanged > 0 or value.branchesChanged > 0
            end
            local stable = 0
            for _, field in ipairs(P.profFields) do
                local previous = ch.fields[field]
                if previous and value.roots[index.nodes[previous] and index.nodes[previous].root or previous] == previous then
                    stable = stable + 1
                end
            end
            value.stable = stable
        end

        ch.vb = { kind = "build", ci = ci, domain = bvals }
        ch.vp = { kind = "profs", ci = ci, domain = pvals }
        table.insert(P.vars, ch.vb)
        table.insert(P.vars, ch.vp)
    end

    for _, a in ipairs(ctx.active) do
        if a.c.kind == "count" then
            local low, high = Model.CountBounds(a.c)
            P.counts[#P.counts + 1] = { index = a.index, c = a.c, low = low, high = high, targets = CountTargets(P, a.c) }
        end
    end
    for i, pref in ipairs(P.prefs) do
        if type(pref) == "table" then P.goals[i] = CountTargets(P, pref) end
    end

    -- Static satisfaction tables for pruning.
    for _, var in ipairs(P.vars) do
        var.helps, var.feeds = {}, {}
        for _, value in ipairs(var.domain) do
            value.sat = {}
            for k, cc in ipairs(P.counting) do
                if cc.var == var.kind and cc.test(value) then
                    table.insert(value.sat, k)
                    var.helps[k] = true
                end
            end
            if var.kind == "profs" then
                for f, fd in ipairs(P.feeds) do
                    if value.roots[fd.from] then var.feeds[f] = true end
                end
            end
        end
    end

    -- Static order: fewest candidates first (locked cells are singletons),
    -- builds before profession sets, then plan order.
    P.order = {}
    for i, var in ipairs(P.vars) do P.order[i] = var end
    table.sort(P.order, function(a, b)
        if #a.domain ~= #b.domain then return #a.domain < #b.domain end
        if a.kind ~= b.kind then return a.kind == "build" end
        return a.ci < b.ci
    end)
    return P
end

-------------------------------------------------------------------------------
-- Search
-------------------------------------------------------------------------------

local function NewSearchState(P)
    local S = { count = {}, remaining = {}, feedRemaining = {}, rootCount = {}, closureCount = {},
        enchantArmor = {}, assign = {} }
    for k = 1, #P.counting do
        S.count[k] = 0
        S.remaining[k] = 0
    end
    for f = 1, #P.feeds do S.feedRemaining[f] = 0 end
    for _, var in ipairs(P.vars) do
        for k in pairs(var.helps) do S.remaining[k] = S.remaining[k] + 1 end
        for f in pairs(var.feeds) do S.feedRemaining[f] = S.feedRemaining[f] + 1 end
    end
    for ci = 1, #P.chars do S.assign[ci] = {} end
    return S
end

local function ArmorOf(P, S, ci)
    local bv = S.assign[ci].b
    if bv then return P.ctx.index.classes[bv.build.class].armor end
    return P.chars[ci].armor
end

local function Assign(P, S, var, value, delta)
    for _, k in ipairs(value.sat) do S.count[k] = S.count[k] + delta end
    for k in pairs(var.helps) do S.remaining[k] = S.remaining[k] - delta end
    if var.kind == "build" then
        S.assign[var.ci].b = delta > 0 and value or nil
        return
    end
    for f in pairs(var.feeds) do S.feedRemaining[f] = S.feedRemaining[f] - delta end
    for root in pairs(value.roots) do S.rootCount[root] = (S.rootCount[root] or 0) + delta end
    for node in pairs(value.closure) do S.closureCount[node] = (S.closureCount[node] or 0) + delta end
    if value.roots.enchanting then
        local slot = S.assign[var.ci]
        local armor = delta > 0 and ArmorOf(P, S, var.ci) or slot.enchantArmor
        if armor then S.enchantArmor[armor] = (S.enchantArmor[armor] or 0) + delta end
        slot.enchantArmor = delta > 0 and armor or nil
    end
    S.assign[var.ci].p = delta > 0 and value or nil
end

local function Feasible(P, S)
    for k, cc in ipairs(P.counting) do
        if S.count[k] + S.remaining[k] < cc.min then return false end
    end
    for f, fd in ipairs(P.feeds) do
        if (S.rootCount[fd.from] or 0) == 0 and S.feedRemaining[f] == 0 then
            for _, receiver in ipairs(fd.receivers) do
                if (S.rootCount[receiver] or 0) > 0 then return false end
            end
        end
    end
    for _, rule in ipairs(P.counts) do
        local low, high = CountRange(rule.targets, S.assign)
        if high < rule.low or low > rule.high then return false end
    end
    if P.policy.maxCharacters or P.policy.maxProfessions then
        local characters, professions = 0, 0
        for _, entry in ipairs(S.assign) do
            local b, p = entry.b, entry.p
            if (b and (b.cost > 0 or b.paid > 0)) or (p and p.changed) then characters = characters + 1 end
            professions = professions + (p and p.rootsChanged or 0)
        end
        if characters > (P.policy.maxCharacters or math.huge)
            or professions > (P.policy.maxProfessions or math.huge) then return false end
    end
    return true
end

-- Value-ordering tuple (higher first). Follows the preference order; the
-- "helps an unmet hard condition" term sits right after fewerChanges so
-- existing characters keep their values while free cells fill the gaps.
local function HeuristicTuple(P, S, var, value)
    local index = P.ctx.index
    local helps = 0
    for _, k in ipairs(value.sat) do
        if S.count[k] < P.counting[k].min then helps = helps + 1 end
    end
    if var.kind == "profs" then
        for _, fd in ipairs(P.feeds) do
            if value.roots[fd.from] and (S.rootCount[fd.from] or 0) == 0 then helps = helps + 1 end
        end
    end
    local t, placed = {}, false
    for i, pref in ipairs(P.prefs) do
        local h = 0
        if P.goals[i] then
            local entry = S.assign[var.ci]
            local key = var.kind == "build" and "b" or "p"
            entry[key] = value
            local low, high = CountRange(P.goals[i], S.assign)
            entry[key] = nil
            local target = math.min(high, math.max(low, pref.amount))
            h = -Model.CountDistance(pref, pref.op == "more" and high or target)
            table.insert(t, h)
            h = -Model.CountDistance(pref, low)
        elseif pref == "fewerProfessions" then
            h = -(value.rootsChanged or 0)
        elseif pref == "fewerBranches" then
            h = -(value.branchesChanged or 0)
        elseif pref == "fewerBuilds" then
            h = var.kind == "build" and -value.cost or 0
        elseif pref == "fewerChanges" then
            h = -value.cost
        elseif var.kind == "profs" then
            if pref == "coverage" then
                local newRoots, newNodes = 0, 0
                for root in pairs(value.roots) do
                    if (S.rootCount[root] or 0) == 0 then newRoots = newRoots + 1 end
                end
                for node in pairs(value.closure) do
                    if (S.closureCount[node] or 0) == 0 then newNodes = newNodes + 1 end
                end
                h = newRoots * 100 + newNodes
            elseif pref == "selfSufficient" then
                for _, feed in ipairs(index.feedList) do
                    local hasFrom = value.roots[feed.from] or (S.rootCount[feed.from] or 0) > 0
                    local hasTo = value.roots[feed.to] or (S.rootCount[feed.to] or 0) > 0
                    local wasMet = (S.rootCount[feed.from] or 0) > 0 and (S.rootCount[feed.to] or 0) > 0
                    if hasFrom and hasTo and not wasMet then h = h + 1 end
                end
            elseif pref == "enchantByArmor" and value.roots.enchanting then
                local armor = ArmorOf(P, S, var.ci)
                if armor and (S.enchantArmor[armor] or 0) == 0 then
                    local bv = S.assign[var.ci].b
                    h = 10 + (bv and bv.build.solo or 0)
                end
            end
        else
            if pref == "enchantByArmor" then
                local pv = S.assign[var.ci].p
                if pv and pv.roots.enchanting then h = value.build.solo or 0 end
            elseif pref == "fewerPaidRace" then
                h = -value.paid
            end
        end
        table.insert(t, h)
        if pref == "fewerChanges" then
            table.insert(t, helps)
            placed = true
        end
    end
    if not placed then table.insert(t, 1, helps) end
    table.insert(t, value.stable)
    if var.kind == "build" then table.insert(t, value.build.solo or 0) end
    return t
end

local function CompareTuples(a, b)
    for i = 1, math.max(#a, #b) do
        local x, y = a[i] or 0, b[i] or 0
        if x ~= y then return x > y end
    end
    return nil
end

local function OrderValues(P, S, var)
    local domain = var.domain
    if #domain <= 1 then return domain end
    local decorated = {}
    for i, value in ipairs(domain) do
        decorated[i] = { value = value, t = HeuristicTuple(P, S, var, value), i = i }
    end
    table.sort(decorated, function(a, b)
        local r = CompareTuples(a.t, b.t)
        if r == nil then return a.i < b.i end
        return r
    end)
    local out = {}
    for i, d in ipairs(decorated) do out[i] = d.value end
    return out
end

-- Depth-first search. `job:Tick()` counts iterations and yields when the
-- step budget runs out, so the search is interruptible and resumable.
local function Search(job, P, limits)
    local result = { solutions = {}, iterations = 0, truncated = false }
    if #P.empty > 0 or (#P.counts > 0 and #Engine.CountConflicts(P.ctx.plan) > 0) then return result end
    local S = NewSearchState(P)
    if not Feasible(P, S) then return result end
    local n, stop = #P.order, false
    local function Dfs(depth)
        if depth > n then
            local sol = { b = {}, p = {}, seq = #result.solutions + 1 }
            for ci = 1, #P.chars do
                sol.b[ci] = S.assign[ci].b
                sol.p[ci] = S.assign[ci].p
            end
            table.insert(result.solutions, sol)
            if #result.solutions >= limits.maxSolutions then stop = true end
            return
        end
        local var = P.order[depth]
        for _, value in ipairs(OrderValues(P, S, var)) do
            result.iterations = result.iterations + 1
            if result.iterations > limits.maxIterations then
                result.truncated = true
                stop = true
                return
            end
            job:Tick(result, limits)
            Assign(P, S, var, value, 1)
            if Feasible(P, S) then Dfs(depth + 1) end
            Assign(P, S, var, value, -1)
            if stop then return end
        end
    end
    Dfs(1)
    return result
end

-------------------------------------------------------------------------------
-- Scoring, ranking and diversity
-------------------------------------------------------------------------------

local PREF_VALUE = {
    fewerChanges = function(sc) return -sc.fewerChanges end,
    coverage = function(sc) return sc.coverage end,
    selfSufficient = function(sc) return sc.selfSufficient end,
    enchantByArmor = function(sc) return sc.enchantByArmor end,
    fewerPaidRace = function(sc) return -sc.fewerPaidRace end,
    fewerProfessions = function(sc) return -sc.fewerProfessions end,
    fewerBranches = function(sc) return -sc.fewerBranches end,
    fewerBuilds = function(sc) return -sc.fewerBuilds end,
}

local function ScoreSolution(P, sol)
    local index = P.ctx.index
    local sc = { fewerChanges = 0, coverage = 0, selfSufficient = 0, enchantByArmor = 0, fewerPaidRace = 0 }
    sc.fewerProfessions, sc.fewerBranches, sc.fewerBuilds = 0, 0, 0
    local closure, roots, groups = {}, {}, {}
    local nRoots, nNodes = 0, 0
    for ci = 1, #P.chars do
        local bv, pv = sol.b[ci], sol.p[ci]
        sc.fewerChanges = sc.fewerChanges + bv.cost + pv.cost
        sc.fewerPaidRace = sc.fewerPaidRace + bv.paid
        sc.fewerProfessions = sc.fewerProfessions + pv.rootsChanged
        sc.fewerBranches = sc.fewerBranches + pv.branchesChanged
        sc.fewerBuilds = sc.fewerBuilds + bv.cost
        for node in pairs(pv.closure) do
            if not closure[node] then
                closure[node] = true
                nNodes = nNodes + 1
            end
        end
        for root in pairs(pv.roots) do
            if not roots[root] then
                roots[root] = true
                nRoots = nRoots + 1
            end
        end
        local armor = index.classes[bv.build.class].armor
        local solo = bv.build.solo or 0
        local g = groups[armor] or { max = -1, enchant = -1 }
        groups[armor] = g
        if solo > g.max then g.max = solo end
        if pv.roots.enchanting and solo > g.enchant then g.enchant = solo end
    end
    sc.coverage = nRoots * 100 + nNodes
    for _, feed in ipairs(index.feedList) do
        if roots[feed.from] and roots[feed.to] then sc.selfSufficient = sc.selfSufficient + 1 end
    end
    for _, g in pairs(groups) do
        if g.enchant >= 0 then
            sc.enchantByArmor = sc.enchantByArmor + 10
            if g.enchant == g.max then sc.enchantByArmor = sc.enchantByArmor + 1 end
        end
    end
    return sc
end

local function SolutionAssignments(sol)
    local assigned = {}
    for ci, b in ipairs(sol.b) do assigned[ci] = { b = b, p = sol.p[ci] } end
    return assigned
end

local function RankSolutions(P, solutions)
    local ranked = {}
    for i, sol in ipairs(solutions) do
        local sc = ScoreSolution(P, sol)
        local key = {}
        local assigned = next(P.goals) and SolutionAssignments(sol)
        for j, pref in ipairs(P.prefs) do
            local fn = PREF_VALUE[pref]
            if fn then table.insert(key, fn(sc))
            elseif P.goals[j] then
                table.insert(key, -Model.CountDistance(pref, CountRange(P.goals[j], assigned)))
            end
        end
        ranked[i] = { sol = sol, scores = sc, key = key }
    end
    table.sort(ranked, function(a, b)
        local r = CompareTuples(a.key, b.key)
        if r == nil then return a.sol.seq < b.sol.seq end
        return r
    end)
    return ranked
end

-- Substantive difference: at least two cells differ, or some character has
-- a different profession (not only a different branch).
local function IsSubstantiallyDifferent(P, a, b)
    local cells = 0
    for ci = 1, #P.chars do
        local ba, bb = a.b[ci], b.b[ci]
        if ba.build.id ~= bb.build.id then cells = cells + 1 end
        if ba.build.class ~= bb.build.class then cells = cells + 1 end
        if ba.race ~= bb.race then cells = cells + 1 end
        local pa, pb = a.p[ci], b.p[ci]
        if pa.key ~= pb.key then
            local inB = {}
            for _, id in ipairs(pb.nodes) do inB[id] = true end
            for _, id in ipairs(pa.nodes) do
                if not inB[id] then cells = cells + 1 end
            end
            for root in pairs(pa.roots) do
                if not pb.roots[root] then return true end
            end
        end
    end
    return cells >= 2
end

local function PickDiverse(P, ranked, count)
    local picks = {}
    for _, entry in ipairs(ranked) do
        local ok = true
        for _, chosen in ipairs(picks) do
            if not IsSubstantiallyDifferent(P, entry.sol, chosen.sol) then
                ok = false
                break
            end
        end
        if ok then
            table.insert(picks, entry)
            if #picks >= count then break end
        end
    end
    return picks
end

-------------------------------------------------------------------------------
-- Materialising a plan: slots, changes, reasons, handoff
-------------------------------------------------------------------------------

local function AlignSlots(P, ch, pv)
    local index, fields = P.ctx.index, P.profFields
    local _, _, slotLocks = ProfRequirements(P.ctx, ch.char)
    local result, used = {}, {}
    for i = 1, #fields do
        if slotLocks[i] and not (P.policy.empty == "preserve" and ch.existing and not ch.current[fields[i]]) then
            for _, id in ipairs(pv.nodes) do
                if not used[id] and Model.IsUnder(index, id, slotLocks[i]) then
                    result[i] = id
                    used[id] = true
                    break
                end
            end
        end
    end
    for i, field in ipairs(fields) do
        local base = ch.current[field] or ch.fields[field]
        if not result[i] and base then
            local root = Model.GetRoot(index, base)
            for _, id in ipairs(pv.nodes) do
                if not used[id] and index.nodes[id].root == root then
                    result[i] = id
                    used[id] = true
                    break
                end
            end
        end
    end
    for i = 1, #fields do
        if not result[i] and not (P.policy.empty == "preserve" and ch.existing and not ch.current[fields[i]]) then
            for _, id in ipairs(pv.nodes) do
                if not used[id] then
                    result[i] = id
                    used[id] = true
                    break
                end
            end
        end
    end
    return result
end

-- Pairs the current slot values with the target values (unordered) at the
-- minimum total cost. Returns { {from=, to=, cost=}, ... } with unchanged
-- pairs omitted; a slot that becomes empty yields to = nil.
local function PairSlots(index, fields, current, row)
    local from, to = {}, {}
    for _, field in ipairs(fields) do
        if current[field] then table.insert(from, current[field]) end
        if row[field] then table.insert(to, row[field]) end
    end
    local best, bestPerm = math.huge, nil
    local used, perm = {}, {}
    local function Cost(a, b)
        if b == nil then return a == nil and 0 or 2 end
        if a == nil then return 0 end
        if a == b then return 0 end
        if Model.IsUnder(index, b, a) then return 0.5 end -- refinement: free but prefer identity
        return Model.ProfSlotCost(index, a, b)
    end
    local n = math.max(#from, #to)
    local function Recurse(i, acc)
        if acc >= best then return end
        if i > n then
            best = acc
            bestPerm = {}
            for k = 1, n do bestPerm[k] = perm[k] end
            return
        end
        for j = 1, n do
            if not used[j] then
                used[j] = true
                perm[i] = j
                Recurse(i + 1, acc + Cost(from[i], to[j]))
                used[j] = nil
            end
        end
    end
    Recurse(1, 0)
    local pairsOut = {}
    for i = 1, n do
        local a, b = from[i], to[bestPerm[i]]
        if a ~= b then
            table.insert(pairsOut, { from = a, to = b, cost = b and Model.ProfSlotCost(index, a, b) or 2 })
        end
    end
    return pairsOut
end

local function PrefSource(P, name)
    for k, pref in ipairs(P.prefs) do
        if pref == name then return "pref:" .. k end
    end
    return nil
end

local function AddReason(out, key, field, reasonKey, args, source)
    out.reasons[key] = out.reasons[key] or {}
    out.reasons[key][field] = out.reasons[key][field] or {}
    table.insert(out.reasons[key][field], { key = reasonKey, args = args or {}, source = source })
end

local function BuildReasons(P, out)
    local ctx, index = P.ctx, P.ctx.index
    local feedConstraint, professionConstraints = {}, {}
    for _, a in ipairs(ctx.active) do
        if a.c.kind == "feed" then feedConstraint[a.c.from] = feedConstraint[a.c.from] or a.index end
        if a.c.kind == "profession" then table.insert(professionConstraints, a) end
    end
    local feedSource = function(root)
        local i = feedConstraint[root]
        return i and ("must:" .. i) or PrefSource(P, "selfSufficient") or "data"
    end
    for _, ch in ipairs(P.chars) do
        local key, row = ch.key, out.characters[ch.key]
        local build = index.builds[row.build]
        for _, field in ipairs({ "race", "class", "build" }) do
            local state = Model.GetCellState(ctx.plan, ctx.catalog, key, field)
            if IsLockedState(state) then AddReason(out, key, field, "reasonLocked", {}, "lock") end
        end
        for _, a in ipairs(ctx.active) do
            local c = a.c
            local source = "must:" .. a.index
            if (c.kind == "role" and build.role == c.role) or (c.kind == "solo" and (build.solo or 0) >= (c.tier or 0))
                or (c.kind == "soloFor" and c.char == key) or (c.kind == "buildFor" and c.char == key) then
                AddReason(out, key, "build", "reasonConstraint", { index = a.index }, source)
            elseif c.kind == "includeClass" and row.class == c.class then
                AddReason(out, key, "class", "reasonConstraint", { index = a.index }, source)
            end
        end
        for i, field in ipairs(P.profFields) do
            local node = row[field]
            local info = node and index.nodes[node]
            if info then
                local root = info.root
                local state = Model.GetCellState(ctx.plan, ctx.catalog, key, field)
                if IsLockedState(state) then AddReason(out, key, field, "reasonLocked", {}, "lock") end
                for _, a in ipairs(professionConstraints) do
                    if Model.IsUnder(index, node, a.c.node) then
                        AddReason(out, key, field, "reasonConstraint", { index = a.index }, "must:" .. a.index)
                    end
                end
                -- Keep: an existing character keeps exactly this value.
                if ch.existing then
                    for _, f in ipairs(P.profFields) do
                        if ch.current[f] == node then
                            AddReason(out, key, field, "reasonKeep", { prof = node },
                                PrefSource(P, "fewerChanges") or "data")
                            break
                        end
                    end
                end
                -- Feeds: this character gathers for another character's craft.
                for _, receiverRoot in ipairs(index.feedsFrom[root] or {}) do
                    for _, other in ipairs(P.chars) do
                        if other.key ~= key then
                            local otherRow = out.characters[other.key]
                            for _, f in ipairs(P.profFields) do
                                local otherNode = otherRow[f]
                                if otherNode and index.nodes[otherNode] and index.nodes[otherNode].root == receiverRoot then
                                    AddReason(out, key, field, "reasonFeeds",
                                        { giver = key, prof = node, receiver = other.key, receiverProf = otherNode },
                                        feedSource(root))
                                end
                            end
                        end
                    end
                end
                -- Items: only verified items and verified nodes are cited.
                for _, itemId in ipairs(index.itemOrder) do
                    local item = index.items[itemId]
                    local craftNode = item.craft and index.nodes[item.craft]
                    if item.verified ~= false and craftNode and craftNode.verified and info.verified then
                        if item.bop and Model.IsUnder(index, node, item.craft) then
                            local source = "data"
                            for _, a in ipairs(professionConstraints) do
                                if Model.IsUnder(index, item.craft, a.c.node) then
                                    source = "must:" .. a.index
                                    break
                                end
                            end
                            AddReason(out, key, field, "reasonBoP", { item = itemId, branch = item.craft }, source)
                        elseif item.use and item.use.skill and item.use.prof == root
                            and not Model.IsUnder(index, node, item.craft) then
                            AddReason(out, key, field, "reasonSkillOnly",
                                { item = itemId, prof = item.use.prof, skill = item.use.skill, branch = item.craft }, "data")
                        end
                    end
                end
                if root == "enchanting" then
                    AddReason(out, key, field, "reasonEnchantArmor", { armor = row.armor },
                        PrefSource(P, "enchantByArmor") or "data")
                end
            end
        end
    end
end

local function BuildHandoff(P, out)
    local index = P.ctx.index
    local steps, edges = {}, {}
    local function Add(step)
        table.insert(steps, step)
        step.tmp = #steps
        edges[step.tmp] = {}
        return step
    end
    local function Edge(before, after) edges[before.tmp][after.tmp] = true end
    local created, learns, drops = {}, {}, {}

    for _, ch in ipairs(P.chars) do
        if not ch.existing then
            local row = out.characters[ch.key]
            created[ch.key] = Add({ char = ch.key, action = "create", class = row.class, race = row.race, build = row.build })
        end
    end
    for _, ch in ipairs(P.chars) do
        local row = out.characters[ch.key]
        if ch.existing then
            if ch.current.race and row.race ~= ch.current.race then
                Add({ char = ch.key, action = "changeRace", from = ch.current.race, to = row.race, paid = true })
            end
            if ch.current.build and row.build ~= ch.current.build then
                Add({ char = ch.key, action = "changeBuild", from = ch.current.build, to = row.build })
            end
        end
        for _, pair in ipairs(PairSlots(index, P.profFields, ch.current, row)) do
            local from, to = pair.from, pair.to
            do
                if from and to and Model.GetRoot(index, from) == Model.GetRoot(index, to) then
                    Add({ char = ch.key, action = "switchBranch", prof = Model.GetRoot(index, to), from = from, to = to })
                else
                    local drop
                    if from then
                        drop = Add({ char = ch.key, action = "drop", prof = from })
                        table.insert(drops, drop)
                    end
                    if to then
                        local learn = Add({ char = ch.key, action = "learn", prof = to })
                        table.insert(learns, learn)
                        -- A full profession slot must be freed before learning.
                        if drop then Edge(drop, learn) end
                        if created[ch.key] then Edge(created[ch.key], learn) end
                    end
                end
            end
        end
    end

    -- Cross-character handoff: a character keeps a profession until another
    -- character has learned it. Feeder handoffs with more receivers in the
    -- target plan are added first; an edge that would close a cycle is
    -- skipped (the step order is then a best effort for that profession).
    local receivers = {}
    for _, ch in ipairs(P.chars) do
        local row = out.characters[ch.key]
        for _, field in ipairs(P.profFields) do
            local node = row[field]
            if node then
                local root = Model.GetRoot(index, node)
                for _, from in ipairs(index.feedsTo[root] or {}) do receivers[from] = (receivers[from] or 0) + 1 end
            end
        end
    end
    local soft = {}
    for _, drop in ipairs(drops) do
        local root = Model.GetRoot(index, drop.prof)
        for _, learn in ipairs(learns) do
            if learn.char ~= drop.char and Model.GetRoot(index, learn.prof) == root then
                table.insert(soft, { learn = learn, drop = drop, weight = receivers[root] or 0 })
            end
        end
    end
    table.sort(soft, function(a, b)
        if a.weight ~= b.weight then return a.weight > b.weight end
        if a.drop.tmp ~= b.drop.tmp then return a.drop.tmp < b.drop.tmp end
        return a.learn.tmp < b.learn.tmp
    end)
    local function Reaches(fromId, toId)
        local seen, stack = { [fromId] = true }, { fromId }
        while #stack > 0 do
            local id = table.remove(stack)
            if id == toId then return true end
            for nextId in pairs(edges[id]) do
                if not seen[nextId] then
                    seen[nextId] = true
                    table.insert(stack, nextId)
                end
            end
        end
        return false
    end
    for _, e in ipairs(soft) do
        if not Reaches(e.drop.tmp, e.learn.tmp) then Edge(e.learn, e.drop) end
    end

    -- Stable topological order.
    local indegree, preds = {}, {}
    for id = 1, #steps do
        indegree[id] = 0
        preds[id] = {}
    end
    for id = 1, #steps do
        for nextId in pairs(edges[id]) do
            indegree[nextId] = indegree[nextId] + 1
            table.insert(preds[nextId], id)
        end
    end
    local order, placed, final = {}, {}, {}
    while #order < #steps do
        local pick
        for id = 1, #steps do
            if not placed[id] and indegree[id] == 0 then
                pick = id
                break
            end
        end
        placed[pick] = true
        table.insert(order, pick)
        final[pick] = #order
        for nextId in pairs(edges[pick]) do indegree[nextId] = indegree[nextId] - 1 end
    end
    local handoff = {}
    for position, id in ipairs(order) do
        local step = steps[id]
        step.tmp = nil
        step.after = {}
        for _, p in ipairs(preds[id]) do table.insert(step.after, final[p]) end
        table.sort(step.after)
        handoff[position] = step
    end
    return handoff
end

local function Materialize(P, entry)
    local index = P.ctx.index
    local sol = entry.sol
    local out = { characters = {}, order = {}, changes = {}, reasons = {}, scores = {} }
    for k, v in pairs(entry.scores) do out.scores[k] = v end
    local met = 0
    for _ in ipairs(P.ctx.active) do met = met + 1 end
    out.constraints = { met = met, total = met }
    for ci, ch in ipairs(P.chars) do
        local bv, pv = sol.b[ci], sol.p[ci]
        local build = bv.build
        local row = { race = bv.race, class = build.class, build = build.id, role = build.role, solo = build.solo or 0,
            armor = index.classes[build.class].armor, existing = ch.existing, paidRace = bv.paid == 1 }
        local slots = AlignSlots(P, ch, pv)
        for i, field in ipairs(P.profFields) do row[field] = slots[i] end
        out.characters[ch.key] = row
        out.order[ci] = ch.key
        if ch.existing then
            if ch.current.race and row.race ~= ch.current.race then
                table.insert(out.changes, { char = ch.key, field = "race", from = ch.current.race, to = row.race,
                    kind = "race", paid = true, cost = 0 })
            end
            if ch.current.build and row.build ~= ch.current.build then
                table.insert(out.changes, { char = ch.key, field = "build", from = ch.current.build, to = row.build,
                    kind = "build", cost = 1 })
            end
            for _, pair in ipairs(PairSlots(index, P.profFields, ch.current, row)) do
                local field
                for _, f in ipairs(P.profFields) do
                    if (pair.to and row[f] == pair.to) or (not pair.to and ch.current[f] == pair.from) then field = f end
                end
                local sameRoot = pair.from and pair.to and Model.GetRoot(index, pair.from) == Model.GetRoot(index, pair.to)
                table.insert(out.changes, { char = ch.key, field = field, from = pair.from, to = pair.to,
                    kind = sameRoot and "branch" or "profession", cost = pair.cost })
            end
        end
    end
    out.countResults, out.goalResults, out.preferenceScores = {}, {}, entry.key
    local assigned = SolutionAssignments(sol)
    local function Record(targets, condition)
        local hits = {}
        local count = CountRange(targets, assigned, hits)
        for i, ci in ipairs(hits) do hits[i] = P.chars[ci].key end
        return { hits = hits, count = count, distance = Model.CountDistance(condition, count) }
    end
    for _, rule in ipairs(P.counts) do out.countResults[rule.index] = Record(rule.targets, rule.c) end
    for i, targets in pairs(P.goals) do out.goalResults[i] = Record(targets, P.prefs[i]) end
    BuildReasons(P, out)
    out.handoff = BuildHandoff(P, out)
    return out
end

-------------------------------------------------------------------------------
-- Diagnosis and suggestions
-------------------------------------------------------------------------------

local UnknownBaseline

local function CheckPlan(job, plan, ops)
    local trial = Model.Copy(plan)
    local added
    for _, op in ipairs(ops) do
        local inverse = Model.ApplyOp(trial, op)
        if op.op == "addCharacter" then added = inverse.char end
    end
    local P = BuildProblem(trial, job.catalog, job.opts)
    if #UnknownBaseline(P) > 0 then return { feasible = false } end
    local res = Search(job, P, { maxSolutions = job.opts.checkSolutions, maxIterations = job.opts.checkIterations })
    job.diagnosisIterations = job.diagnosisIterations + res.iterations
    if #res.solutions == 0 then return { feasible = false, truncated = res.truncated } end
    local ranked = RankSolutions(P, res.solutions)
    local best = Materialize(P, ranked[1])
    local check = { feasible = true, plans = #PickDiverse(P, ranked, 3), changes = #best.changes }
    if added then
        local row = best.characters[added]
        check.recommend = { race = row.race, class = row.class, build = row.build }
        for _, field in ipairs(P.profFields) do check.recommend[field] = row[field] end
    end
    return check
end

-- Candidate relaxations, each a family of variants tried in order (the
-- first feasible variant becomes the suggestion).
local function Relaxations(job, P)
    local plan, catalog = job.plan, job.catalog
    local list = {}
    local function Push(kind, target, variants, group)
        table.insert(list, { kind = kind, rank = Engine.SUGGESTION_RANK[kind], target = target, variants = variants,
            exclusiveGroup = group })
    end
    for i, c in ipairs(plan.constraints or {}) do
        if not c.disabled then
            local group = "constraint:" .. i
            local target = { kind = "constraint", index = i }
            if c.kind == "count" and c.scope ~= "character" and c.op == "atLeast" and c.amount > 1 then
                local variants = {}
                for n = c.amount - 1, 1, -1 do
                    variants[#variants + 1] = { args = { from = c.amount, to = n },
                        ops = { { op = "setConstraint", index = i, field = "amount", value = n } } }
                end
                Push("relaxMin", target, variants, group)
            elseif (c.kind == "role" or c.kind == "solo" or c.kind == "profession" or c.kind == "includeClass")
                and (c.min or 1) > 1 then
                local variants = {}
                for m = (c.min or 1) - 1, 1, -1 do
                    table.insert(variants, { args = { from = c.min, to = m },
                        ops = { { op = "setConstraint", index = i, field = "min", value = m } } })
                end
                Push("relaxMin", target, variants, group)
            end
            if (c.kind == "solo" or c.kind == "soloFor") and (c.tier or 0) > 1 then
                local variants = {}
                for t = c.tier - 1, 1, -1 do
                    table.insert(variants, { args = { from = c.tier, to = t },
                        ops = { { op = "setConstraint", index = i, field = "tier", value = t } } })
                end
                Push("lowerTier", target, variants, group)
            end
            Push("removeConstraint", target, { { args = {}, ops = { { op = "disableConstraint", index = i } } } }, group)
        end
    end
    local fields = { "race", "class", "build" }
    for _, f in ipairs(P.profFields) do table.insert(fields, f) end
    for _, char in ipairs(plan.characters) do
        for _, field in ipairs(fields) do
            for _, value in ipairs(Model.GetExcluded(plan, char.key, field)) do
                Push("unexclude", { kind = "excluded", char = char.key, field = field, value = value },
                    { { args = {}, ops = { { op = "unexclude", char = char.key, field = field, value = value } } } })
            end
        end
    end
    for _, char in ipairs(plan.characters) do
        for _, field in ipairs(fields) do
            local explicit = plan.state[char.key] and plan.state[char.key][field]
            local value = char.fields and char.fields[field]
            local rule = Model.CellRule(plan, catalog, char, field)
            local implicitLocked = rule == "implicitLock" and explicit == nil
            if (explicit == "lock" or implicitLocked) and value ~= nil and rule ~= "fixed" then
                local ops = { { op = "setState", char = char.key, field = field, value = nil } }
                if rule == "implicitLock" then
                    -- Under keepExisting clearing the state would fall back to
                    -- the implicit lock. Unlock exactly this cell: lift the
                    -- character's implicit lock and pin its other cells.
                    ops = { { op = "allowChange", char = char.key, value = true } }
                    for _, other in ipairs(fields) do
                        local otherState = plan.state[char.key] and plan.state[char.key][other]
                        if other ~= field and otherState == nil
                            and Model.CellRule(plan, catalog, char, other) == "implicitLock" then
                            table.insert(ops, { op = "setState", char = char.key, field = other, value = "lock" })
                        end
                    end
                    if explicit ~= nil then
                        table.insert(ops, { op = "setState", char = char.key, field = field, value = nil })
                    end
                end
                Push("unlock", { kind = "lock", char = char.key, field = field, value = value },
                    { { args = {}, ops = ops } })
            end
        end
    end
    if plan.options.keepExisting then
        for _, char in ipairs(plan.characters) do
            if char.existing and not (plan.options.allowChange and plan.options.allowChange[char.key]) then
                Push("allowChange", { kind = "keepExisting", char = char.key },
                    { { args = {}, ops = { { op = "allowChange", char = char.key, value = true } } } })
            end
        end
    end
    if catalog.rules and catalog.rules.raceChangeForExisting == "paid" and not plan.options.allowPaidRaceChange then
        local hasExisting = false
        for _, char in ipairs(plan.characters) do
            if char.existing then hasExisting = true end
        end
        if hasExisting then
            Push("allowPaidRace", { kind = "option", field = "allowPaidRaceChange" },
                { { args = {}, ops = { { op = "setOption", field = "allowPaidRaceChange", value = true } } } })
        end
    end
    local policy = P.policy
    for _, field in ipairs({ "build", "profession", "branch" }) do
        if policy[field] then
            for _, ch in ipairs(P.chars) do
                if Model.IsProtected(plan, ch.char, field) then
                    Push("relaxPolicy", { kind = "protection", field = field, char = ch.key },
                        { { args = {}, ops = { { op = "setProtection", field = field, char = ch.key, value = true } } } })
                end
            end
        end
    end
    for _, field in ipairs({ "maxCharacters", "maxProfessions" }) do
        if policy[field] then
            local maximum = #P.chars * (field == "maxProfessions" and #P.profFields or 1)
            local variants = {}
            for n = policy[field] + 1, maximum do
                variants[#variants + 1] = { args = { from = policy[field], to = n },
                    ops = { { op = "setProtection", field = field, value = n } } }
            end
            if #variants > 0 then Push("relaxPolicy", { kind = "protection", field = field }, variants) end
        end
    end
    if policy.empty == "preserve" then
        Push("relaxPolicy", { kind = "protection", field = "empty" },
            { { args = {}, ops = { { op = "setProtection", field = "empty", value = "allow" } } } })
    end
    Push("addCharacter", { kind = "newCount" },
        { { args = { from = plan.options.newCount or 0, to = (plan.options.newCount or 0) + 1 },
            ops = { { op = "addCharacter", fields = {} } } } })
    return list
end

local function SortSuggestions(list)
    for i, s in ipairs(list) do s.seq = i end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if (a.parts and 1 or 0) ~= (b.parts and 1 or 0) then return not a.parts end
        if a.estimate.changes ~= b.estimate.changes then return a.estimate.changes < b.estimate.changes end
        if a.estimate.plans ~= b.estimate.plans then return a.estimate.plans > b.estimate.plans end
        return a.seq < b.seq
    end)
    for _, s in ipairs(list) do s.seq = nil end
end

local function Diagnose(job, P)
    local opts = job.opts
    local relaxations = Relaxations(job, P)
    job.diagnosisTotal = #relaxations
    job.diagnosisDone = 0
    local found, conflicts, truncated = {}, {}, false
    for _, cell in ipairs(P.empty) do
        table.insert(conflicts, { kind = "cell", char = cell.char, field = cell.field, reason = "noCandidates" })
    end
    local function OverBudget()
        if job.diagnosisIterations >= opts.maxDiagnosisIterations then
            truncated = true
            return true
        end
        return false
    end
    local feasibleVariant = {}
    for i, relax in ipairs(relaxations) do
        if OverBudget() then break end
        for _, variant in ipairs(relax.variants) do
            local check = CheckPlan(job, job.plan, variant.ops)
            if check.feasible then
                feasibleVariant[i] = variant
                table.insert(found, {
                    kind = relax.kind, rank = relax.rank, target = relax.target, args = variant.args,
                    apply = variant.ops, exclusiveGroup = relax.exclusiveGroup,
                    estimate = { plans = check.plans, changes = check.changes }, recommend = check.recommend,
                })
                table.insert(conflicts, relax.target)
                break
            end
            if OverBudget() then break end
        end
        job.diagnosisDone = i
    end

    if #found == 0 and not truncated then
        -- Pairs of relaxations, using each family's most relaxed variant.
        local checks = 0
        for i = 1, #relaxations do
            for j = i + 1, #relaxations do
                local a, b = relaxations[i], relaxations[j]
                if checks >= opts.comboLimit or OverBudget() then break end
                if not (a.exclusiveGroup and a.exclusiveGroup == b.exclusiveGroup) then
                    local va, vb = a.variants[#a.variants], b.variants[#b.variants]
                    local ops = {}
                    for _, op in ipairs(va.ops) do table.insert(ops, op) end
                    for _, op in ipairs(vb.ops) do table.insert(ops, op) end
                    checks = checks + 1
                    local check = CheckPlan(job, job.plan, ops)
                    if check.feasible then
                        local parts = {
                            { kind = a.kind, target = a.target, args = va.args, apply = va.ops, exclusiveGroup = a.exclusiveGroup },
                            { kind = b.kind, target = b.target, args = vb.args, apply = vb.ops, exclusiveGroup = b.exclusiveGroup },
                        }
                        table.insert(found, {
                            -- Combos only appear when no single relaxation
                            -- works; their rank is the sum of both parts.
                            kind = "combo", rank = a.rank + b.rank, parts = parts, apply = ops,
                            estimate = { plans = check.plans, changes = check.changes }, recommend = check.recommend,
                        })
                        table.insert(conflicts, a.target)
                        table.insert(conflicts, b.target)
                    end
                end
            end
        end
        if checks >= opts.comboLimit then truncated = true end
    end

    SortSuggestions(found)
    local suggestions = {}
    for i = 1, math.min(#found, opts.maxSuggestions) do suggestions[i] = found[i] end
    local seen, unique = {}, {}
    for _, ref in ipairs(conflicts) do
        local id = table.concat({ ref.kind or "", tostring(ref.index or ""), ref.char or "", ref.field or "",
            tostring(ref.value or "") }, "|")
        if not seen[id] then
            seen[id] = true
            table.insert(unique, ref)
        end
    end
    return { suggestions = suggestions, conflicts = unique, truncated = truncated }
end

-------------------------------------------------------------------------------
-- Jobs
-------------------------------------------------------------------------------

local Job = {}
Job.__index = Job

function Job:Tick(result, limits)
    self.iterations = self.iterations + 1
    self.used = self.used + 1
    if self.used >= self.budget then
        if self.phase == "search" then
            local a = #result.solutions / limits.maxSolutions
            local b = result.iterations / limits.maxIterations
            self.progress = 0.8 * math.min(0.99, math.max(a, b))
        else
            self.progress = 0.8 + 0.2 * math.min(0.99, (self.diagnosisDone or 0) / math.max(1, self.diagnosisTotal or 1))
        end
        coroutine.yield()
    end
end

function Engine.CountConflicts(plan)
    local list = {}
    local constraints = plan.constraints or {}
    for i, entry in ipairs(constraints) do
        local c = not entry.disabled and Model.AsCount(entry)
        if c then
            local low, high = Model.CountBounds(c)
            local available = 0
            for _, char in ipairs(plan.characters) do
                if Model.CountIncludes(c, char) then available = available + 1 end
            end
            if entry.kind == "count" and c.scope == "character" and available == 0 then
                list[#list + 1] = { kind = "countMissing", index = i }
            elseif entry.kind == "count" and low > available then
                list[#list + 1] = { kind = "countScope", index = i, actual = available }
            end
            for j = 1, i - 1 do
                local previous = constraints[j]
                local other = not previous.disabled and Model.AsCount(previous)
                if other and (entry.kind == "count" or previous.kind == "count")
                    and (other.scope or "all") == (c.scope or "all")
                    and c.char == other.char and c.match.kind == other.match.kind and c.match.value == other.match.value
                    and ((not c.filter and not other.filter) or (c.filter and other.filter
                        and c.filter.kind == other.filter.kind and c.filter.value == other.filter.value)) then
                    local min, max = Model.CountBounds(other)
                    if low > max or min > high then
                        list[#list + 1] = { kind = "countOverlap", index = i, other = j }
                    end
                end
            end
        end
    end
    return list
end

UnknownBaseline = function(P)
    local conflicts = {}
    local policy = P.policy
    for _, ch in ipairs(P.chars) do
        local char = ch.char
        if ch.existing then
            if char.profUnknown and (policy.maxCharacters or policy.maxProfessions or policy.empty == "preserve"
                or Model.IsProtected(P.ctx.plan, char, "profession") or Model.IsProtected(P.ctx.plan, char, "branch")) then
                conflicts[#conflicts + 1] = { kind = "unknownBaseline", char = char.key, field = "profession" }
            end
            if not ch.current.build and (policy.maxCharacters or Model.IsProtected(P.ctx.plan, char, "build")) then
                conflicts[#conflicts + 1] = { kind = "unknownBaseline", char = char.key, field = "build" }
            end
        end
    end
    return conflicts
end

local function Run(job)
    local plan, catalog, opts = job.plan, job.catalog, job.opts
    local valid, errors = Model.Validate(plan, catalog, opts)
    if not valid then return { status = "invalid", errors = errors, iterations = 0 } end
    job.phase = "search"
    local P = BuildProblem(plan, catalog, opts)
    local unknown = UnknownBaseline(P)
    if #unknown > 0 then return { status = "infeasible", conflicts = unknown, suggestions = {}, iterations = 0 } end
    local references = Engine.CountConflicts(plan)
    for _, rule in ipairs(P.counts) do
        local low, high = CountRange(rule.targets)
        if low > rule.high or high < rule.low then
            local hits = {}
            for _, target in ipairs(rule.targets) do
                if target.buildAll and target.profsAll then hits[#hits + 1] = P.chars[target.ci].key end
            end
            references[#references + 1] = { kind = "countCandidates", index = rule.index,
                low = low, high = high, hits = hits }
        end
    end
    local res = #references == 0 and Search(job, P, { maxSolutions = opts.maxSolutions,
        maxIterations = opts.maxIterations }) or { solutions = {} }
    if #res.solutions > 0 then
        local ranked = RankSolutions(P, res.solutions)
        local picks = PickDiverse(P, ranked, 3)
        return {
            status = "ok", truncated = res.truncated, iterations = job.iterations, solutionsFound = #res.solutions,
            plans = { primary = Materialize(P, picks[1]), altA = picks[2] and Materialize(P, picks[2]),
                altB = picks[3] and Materialize(P, picks[3]) },
        }
    end
    job.phase = "diagnose"
    local diag = Diagnose(job, P)
    for _, ref in ipairs(diag.conflicts) do references[#references + 1] = ref end
    return {
        status = "infeasible", truncated = res.truncated or diag.truncated, searchLimited = res.truncated,
        iterations = job.iterations, conflicts = references, suggestions = diag.suggestions,
    }
end

-- Creates a resumable solve job. Nothing runs until Step is called.
function Engine.NewJob(plan, catalog, opts)
    local job = setmetatable({
        plan = plan, catalog = catalog, opts = MergeOptions(opts), iterations = 0, diagnosisIterations = 0,
        used = 0, budget = 0, done = false, progress = 0, phase = "pending",
    }, Job)
    job.co = coroutine.create(function() return Run(job) end)
    return job
end

-- Advances by at most `budget` search iterations. Returns done, progress.
function Job:Step(budget)
    if self.done then return true, 1 end
    self.budget = budget or self.opts.budget
    self.used = 0
    local ok, result = coroutine.resume(self.co)
    if not ok then
        self.done, self.progress = true, 1
        self.result = { status = "error", error = tostring(result), iterations = self.iterations }
    elseif coroutine.status(self.co) == "dead" then
        self.done, self.progress = true, 1
        self.result = result
    end
    return self.done, self.progress
end

function Job:Cancel()
    if not self.done then
        self.done, self.progress = true, 1
        self.result = { status = "cancelled", iterations = self.iterations }
    end
end

function Job:GetResult() return self.result end

function Engine.Solve(plan, catalog, opts)
    local job = Engine.NewJob(plan, catalog, opts)
    while not job:Step(math.huge) do end
    return job.result
end

-------------------------------------------------------------------------------
-- Suggestions application and cell helpers
-------------------------------------------------------------------------------

-- Applies suggestions to a copy of plan. Returns newPlan, undo
-- (or nil, errorCode when two suggestions share an exclusiveGroup).
function Engine.ApplySuggestions(plan, list)
    local groups = {}
    for _, s in ipairs(list) do
        local group = s.exclusiveGroup
        if group then
            if groups[group] then return nil, "exclusive" end
            groups[group] = true
        end
        for _, part in ipairs(s.parts or {}) do
            if part.exclusiveGroup then
                if groups[part.exclusiveGroup] and part.exclusiveGroup ~= group then return nil, "exclusive" end
                groups[part.exclusiveGroup] = true
            end
        end
    end
    local newPlan = Model.Copy(plan)
    local inverse = {}
    for _, s in ipairs(list) do
        for _, op in ipairs(s.apply) do table.insert(inverse, 1, Model.ApplyOp(newPlan, op)) end
    end
    return newPlan, { ops = inverse }
end

-- Reverts ApplySuggestions on a copy of the plan it returned.
function Engine.UndoSuggestions(plan, undo)
    local restored = Model.Copy(plan)
    for _, op in ipairs(undo.ops) do Model.ApplyOp(restored, op) end
    return restored
end

-- Marks a cell "must change": state = must and the current value joins the
-- cell's exclusion list. Refuses fixed cells (class of existing characters,
-- race of existing characters unless paid race change is allowed; pass the
-- catalog to evaluate the race rule).
function Engine.MarkMust(plan, charKey, field, currentValue, catalog)
    local char = Model.GetCharacter(plan, charKey)
    if not char then return false, "unknownCharacter" end
    if char.existing then
        if field == "class" then return false, "fixed" end
        if field == "race" and not (catalog and Model.IsChangeable(plan, catalog, charKey, field)) then
            return false, "fixed"
        end
    end
    if currentValue == nil then currentValue = char.fields and char.fields[field] end
    Model.SetState(plan, charKey, field, "must")
    if currentValue ~= nil then Model.AddExcluded(plan, charKey, field, currentValue) end
    return true
end

function Engine.SetCellState(plan, catalog, charKey, field, state)
    if state ~= nil and not Model.CELL_STATES[state] then return false, "unknownState" end
    if not Model.IsChangeable(plan, catalog, charKey, field) then return false, "fixed" end
    Model.SetState(plan, charKey, field, state)
    return true
end

function Engine.Unexclude(plan, charKey, field, value)
    return Model.RemoveExcluded(plan, charKey, field, value)
end

-- Clears one cell's exclusion list, or all cells of the character when
-- field is nil. Returns the removed { field = {values} } map.
function Engine.ClearExcluded(plan, charKey, field)
    local byField = plan.excluded[charKey]
    if not byField then return {} end
    local removed = {}
    if field then
        removed[field] = byField[field]
        byField[field] = nil
    else
        for f, values in pairs(byField) do removed[f] = values end
        plan.excluded[charKey] = nil
    end
    return removed
end

-- Values a cell could show at all, in catalog order: every class and race
-- of the plan faction, the builds of the class the cell can have (all
-- classes when the class is open), and every concrete profession branch
-- plus the character's current professions.
local function CellUniverse(ctx, char, field)
    local plan, index, list = ctx.plan, ctx.index, {}
    local function FactionClass(classId) return #Model.RacesFor(index, plan.faction, classId) > 0 end
    if field == "class" then
        for _, classId in ipairs(index.classOrder) do
            if FactionClass(classId) then list[#list + 1] = classId end
        end
    elseif field == "race" then
        for _, race in ipairs(index.raceOrder) do
            for _, classId in ipairs(index.classOrder) do
                if Model.IsRaceAllowed(index, plan.faction, classId, race) then
                    list[#list + 1] = race
                    break
                end
            end
        end
    elseif field == "build" then
        local state, value = Model.GetCellState(plan, ctx.catalog, char.key, "class")
        local only = IsLockedState(state) and value or nil
        for _, classId in ipairs(index.classOrder) do
            if (only == nil and FactionClass(classId)) or classId == only then
                for _, build in ipairs(index.buildsByClass[classId] or {}) do list[#list + 1] = build.id end
            end
        end
    elseif Model.IsProfField(field) then
        local current = {}
        for _, f in ipairs(ctx.profFields) do
            local v = char.existing and char.current and char.current[f]
            if v then current[v] = true end
        end
        for _, id in ipairs(index.nodeOrder) do
            if index.nodes[id].leaf or current[id] then list[#list + 1] = id end
        end
    end
    return list
end

-- Why one value is not a candidate of the cell (B-003): the first rule that
-- rules it out, as { reason, index?, field?, by? }. reason is a stable key:
--   excluded      the value (or, for professions, a node above it) is on the
--                 cell's exclusion list; by = the listed value
--   locked        the cell itself is locked to another value; by = that value
--   lockedOther   another cell of the character is locked; field, by
--   excludeClass / excludeRace / buildFor / soloFor
--                 a required condition; index = its position in constraints
--   protected     a change rule (options.protection); field = rule name
--   raceClass     no allowed class of the character can have this race
--   emptySlot     the slot is kept empty by the change rules
--   unavailable   none of the above can be named (combination effects)
local function RejectReason(ctx, char, field, value)
    local plan, index, catalog = ctx.plan, ctx.index, ctx.catalog
    local function Locked(f)
        local state, v = Model.GetCellState(plan, catalog, char.key, f)
        if IsLockedState(state) and v ~= nil then return v end
    end
    if Model.IsProfField(field) then
        local node = index.nodes[value]
        if not node then return { reason = "unavailable" } end
        local policy = plan.options.protection or {}
        if policy.empty == "preserve" and char.existing and not char.profUnknown
            and not (char.current and char.current[field]) then
            return { reason = "emptySlot", field = "empty" }
        end
        for _, f in ipairs(ctx.profFields) do
            for _, ex in ipairs(Model.GetExcluded(plan, char.key, f)) do
                if Model.IsUnder(index, value, ex) then return { reason = "excluded", by = ex } end
            end
        end
        local own = Locked(field)
        if own and index.nodes[own] and not Model.IsUnder(index, value, own) then return { reason = "locked", by = own } end
        for _, f in ipairs(ctx.profFields) do
            local other = f ~= field and Locked(f)
            if other and index.nodes[other] and index.nodes[other].root == node.root then
                return { reason = "lockedOther", field = f, by = other }
            end
        end
        if char.existing and char.current then
            for _, f in ipairs(ctx.profFields) do
                local current = char.current[f]
                local cnode = current and index.nodes[current]
                if cnode and cnode.root == node.root and current ~= cnode.root and not Model.IsUnder(index, value, current)
                    and Model.IsProtected(plan, char, "branch", f) then
                    return { reason = "protected", field = "branch", by = current }
                end
            end
            -- Every slot holds a protected profession of another root.
            local held = 0
            for _, f in ipairs(ctx.profFields) do
                local current = char.current[f]
                if current and index.nodes[current] and index.nodes[current].root ~= node.root
                    and Model.IsProtected(plan, char, "profession", f) then
                    held = held + 1
                end
            end
            if held >= #ctx.profFields then return { reason = "protected", field = "profession" } end
        end
        return { reason = "unavailable" }
    end
    local classOf = field == "class" and value or (field == "build" and index.builds[value] and index.builds[value].class)
    if field == "race" then
        if ctx.excludeRace[value] then return { reason = "excludeRace", index = ctx.excludeRace[value] } end
        if Model.IsExcluded(plan, char.key, "race", value) then return { reason = "excluded", by = value } end
        local own = Locked("race")
        if own and own ~= value then return { reason = "locked", by = own } end
        local fit = false
        for _, build in ipairs(BuildDomain(ctx, char)) do
            if Model.IsRaceAllowed(index, plan.faction, build.class, value) then fit = true; break end
        end
        if not fit then
            local lockedClass = Locked("class")
            if lockedClass then return { reason = "lockedOther", field = "class", by = lockedClass } end
            return { reason = "raceClass" }
        end
        return { reason = "unavailable" }
    end
    if not classOf then return { reason = "unavailable" } end
    if ctx.excludeClass[classOf] then return { reason = "excludeClass", index = ctx.excludeClass[classOf] } end
    if Model.IsExcluded(plan, char.key, "class", classOf) then
        return field == "class" and { reason = "excluded", by = classOf } or { reason = "lockedOther", field = "class", by = classOf }
    end
    local lockedClass = Locked("class")
    if lockedClass and lockedClass ~= classOf then
        return field == "class" and { reason = "locked", by = lockedClass } or { reason = "lockedOther", field = "class", by = lockedClass }
    end
    local lockedRace = Locked("race")
    if lockedRace and not Model.IsRaceAllowed(index, plan.faction, classOf, lockedRace) then
        return { reason = "lockedOther", field = "race", by = lockedRace }
    end
    local builds = field == "build" and { index.builds[value] } or (index.buildsByClass[classOf] or {})
    local lockedBuild = Locked("build")
    local protected = Model.IsProtected(plan, char, "build") and char.current and char.current.build
    local required = ctx.buildFor[char.key]
    local tier = ctx.soloFor[char.key] or 0
    -- For a class, a build-level reason applies only when every build of
    -- the class is ruled out; the first build's reason is reported.
    local found
    for _, build in ipairs(builds) do
        local why
        if field == "build" and Model.IsExcluded(plan, char.key, "build", build.id) then
            why = { reason = "excluded", by = build.id }
        elseif lockedBuild and build.id ~= lockedBuild then
            why = field == "build" and { reason = "locked", by = lockedBuild } or { reason = "lockedOther", field = "build", by = lockedBuild }
        elseif protected and build.id ~= protected then
            why = { reason = "protected", field = "build", by = protected }
        elseif (build.solo or 0) < tier then
            why = { reason = "soloFor", index = ctx.soloForIndex[char.key] }
        elseif required then
            for _, id in ipairs(required) do
                if id ~= build.id then why = { reason = "buildFor", index = ctx.buildForIndex[char.key][id] }; break end
            end
        end
        if not why then return { reason = "unavailable" } end
        found = found or why
    end
    return found or { reason = "unavailable" }
end

local CellCandidates

-- Remaining candidates for one cell under the current locks, exclusions and
-- unary conditions. Returns count, values. A "must" cell with count 0 should
-- be flagged in the UI immediately.
-- opts.reasons = true adds a third result (B-003): rejected = { { value,
-- reason, index?, field?, by? }, ... } for every value of the cell's
-- universe (CellUniverse) that is not a candidate, in catalog order; see
-- RejectReason for the keys. Without that option the call returns exactly
-- count, values as before.
function Engine.CheckCellCandidates(plan, catalog, charKey, field, opts)
    local wantReasons = opts and opts.reasons
    opts = MergeOptions(opts)
    local char = Model.GetCharacter(plan, charKey)
    if not char then
        if wantReasons then return 0, {}, {} end
        return 0, {}
    end
    local ctx = NewContext(plan, catalog, opts)
    local count, values = CellCandidates(ctx, char, field)
    if not wantReasons then return count, values end
    local accepted, rejected = {}, {}
    for _, v in ipairs(values) do accepted[v] = true end
    for _, v in ipairs(CellUniverse(ctx, char, field)) do
        if not accepted[v] then
            local why = RejectReason(ctx, char, field, v)
            why.value = v
            rejected[#rejected + 1] = why
        end
    end
    return count, values, rejected
end

CellCandidates = function(ctx, char, field)
    local plan = ctx.plan
    local values, seen = {}, {}
    local function Add(v)
        if v ~= nil and not seen[v] then
            seen[v] = true
            table.insert(values, v)
        end
    end
    if field == "class" then
        for _, build in ipairs(BuildDomain(ctx, char)) do Add(build.class) end
    elseif field == "race" then
        for _, build in ipairs(BuildDomain(ctx, char)) do
            for _, race in ipairs(RaceDomain(ctx, char, build.class)) do Add(race) end
        end
    elseif field == "build" then
        for _, build in ipairs(BuildDomain(ctx, char)) do Add(build.id) end
    elseif Model.IsProfField(field) then
        if ctx.plan.options.protection and ctx.plan.options.protection.empty == "preserve"
            and char.existing and not char.profUnknown and not char.current[field] then return 0, {} end
        local _, _, slotLocks = ProfRequirements(ctx, char)
        local slot = tonumber(string.match(field, "%d+"))
        for _, value in ipairs(ProfDomain(ctx, char)) do
            for _, id in ipairs(value.nodes) do
                local takenByOther = false
                for i, lockValue in pairs(slotLocks) do
                    if i ~= slot and Model.IsUnder(ctx.index, id, lockValue) then takenByOther = true end
                end
                if not takenByOther then Add(id) end
            end
        end
    end
    return #values, values
end

Engine._internal = { BuildProblem = BuildProblem, ScoreSolution = ScoreSolution }
