local _, Addon = ...
-- Display text for catalog IDs, characters, conditions, reasons, handoff
-- steps and suggestions. Every string comes from the owner resources; the
-- engine only hands over keys and IDs.
local Model = Addon.Model
local Format = {}
Addon.Format = Format

local function T(key, ...) return Addon:T(key, ...) end
local function Catalog() return Addon.Catalogs.Forever end
local function Index() return Model.IndexCatalog(Catalog()) end

function Format.BuildLabel() return T(Catalog().buildLabelKey) end

function Format.Class(id)
    local class = id and Index().classes[id]
    return class and T(class.nameKey) or T("valueNone")
end

function Format.Race(id)
    local race = id and Index().races[id]
    return race and T(race.nameKey) or T("valueNone")
end

function Format.Build(id)
    local build = id and Index().builds[id]
    return build and T(build.nameKey) or T("valueNone")
end

function Format.Role(role) return role and T("role_" .. role) or T("valueNone") end
function Format.Tier(tier) return T("tier" .. (tonumber(tier) or 0)) end
function Format.TierShort(tier) return T("tierShort" .. (tonumber(tier) or 0)) end
function Format.Armor(armor) return armor and T("armor_" .. armor) or T("valueNone") end
function Format.Faction(faction) return faction and T("faction_" .. faction) or T("valueNone") end

-- "工程 · 地精"; deeper nodes show root and leaf ("锻造 · 铸斧").
function Format.Node(id)
    local index = Index()
    local node = id and index.nodes[id]
    if not node then return T("valueNone") end
    if not node.parent then return T(node.nameKey) end
    return T("nodeJoin", T(index.nodes[node.root].nameKey), T(node.nameKey))
end

-- Label of a node offered as a choice or named by a condition (B-002): a
-- node with branches means "any of its branches" and says so
-- ("工程（任一分支）"), so it never reads as a peer of its branches.
function Format.NodeChoice(id)
    local node = id and Index().nodes[id]
    if node and #node.children > 0 then return T("nodeAnyBranch", Format.Node(id)) end
    return Format.Node(id)
end

-- An existing character's current value without a recorded branch.
function Format.NodeCurrent(id)
    local node = id and Index().nodes[id]
    if node and #node.children > 0 then return T("nodeNoBranch", Format.Node(id)) end
    return Format.Node(id)
end

-- Short form used for the "原 xx" badge (branch only when it is a branch).
function Format.NodeShort(id)
    local node = id and Index().nodes[id]
    return node and T(node.nameKey) or T("valueNone")
end

function Format.Item(id)
    local item = id and Index().items[id]
    return item and T(item.nameKey) or tostring(id)
end

function Format.Value(field, value)
    if value == nil then return T("valueNone") end
    if field == "race" then return Format.Race(value) end
    if field == "class" then return Format.Class(value) end
    if field == "build" then return Format.Build(value) end
    return Format.Node(value)
end

function Format.FieldLabel(field)
    if field == "race" then return T("colRace") end
    if field == "class" then return T("colClass") end
    if field == "build" then return Format.BuildLabel() end
    local slot = string.match(tostring(field), "^prof(%d+)$")
    if slot then return T("colProf", tonumber(slot)) end
    if field == "prof" then return T("colProf", 1) end
    return tostring(field)
end

-- Character label and class colour. Existing characters use the Core
-- display name (short name when the player set one); new characters are
-- numbered; deleted ones keep a marker.
function Format.Character(plan, key)
    local char = plan and Model.GetCharacter(plan, key)
    local core = Addon.core
    if char and char.existing then
        local record = not char.missing and core.Characters:Get(key, { identityOnly = true })
        if record then
            local r, g, b = core.Characters:GetDisplayColor(record)
            return core.Characters:DisplayName(record, { nameMode = "short" }), { r, g, b }
        end
        return char.missingName or T("missingCharacter"), Addon.core.UITheme.Colors.muted
    end
    local number = tonumber(string.match(tostring(key), "^new:(%d+)$")) or 0
    return T("newCharacter", number), Addon.core.UITheme.Colors.text
end

function Format.CharacterPlain(plan, key)
    return (Format.Character(plan, key))
end

-- Condition text ("坦克 ≥ 1"). Uses the plan for character names.
function Format.Constraint(plan, c)
    local kind = c.kind
    local min = c.min or 1
    if kind == "count" then
        local function Match(match)
            if match.kind == "role" then return Format.Role(match.value) end
            if match.kind == "solo" then return T("tierChip" .. match.value) end
            if match.kind == "class" then return Format.Class(match.value) end
            if match.kind == "race" then return Format.Race(match.value) end
            return Format.NodeChoice(match.value)
        end
        local scope = c.scope == "character" and (c.targetName or Format.CharacterPlain(plan, c.char))
            or T("scope_" .. (c.scope or "all"))
        local label = Match(c.match)
        if c.filter then label = T("matchBoth", label, Match(c.filter)) end
        local countText = c.op == "more" and T("count_more", label) or T("count_" .. c.op, label, c.amount)
        return T("countMode", scope, countText)
    end
    if kind == "role" then return T("cRole", Format.Role(c.role), min) end
    if kind == "solo" then return T("cSolo", T("tierChip" .. math.max(1, c.tier or 1)), min) end
    if kind == "soloFor" then return T("cSoloFor", Format.CharacterPlain(plan, c.char), T("tierChip" .. math.max(1, c.tier or 1))) end
    if kind == "profession" then return T("cProfession", Format.NodeChoice(c.node), min) end
    if kind == "feed" then return T("cFeed", Format.Node(c.from)) end
    if kind == "includeClass" then return T("cIncludeClass", Format.Class(c.class), min) end
    if kind == "excludeClass" then return T("cExcludeClass", Format.Class(c.class)) end
    if kind == "excludeRace" then return T("cExcludeRace", Format.Race(c.race)) end
    if kind == "buildFor" then return T("cBuildFor", Format.CharacterPlain(plan, c.char), Format.Build(c.build)) end
    return tostring(kind)
end

function Format.ConstraintKind(kind)
    if kind == "buildFor" then return T("kind_buildFor", Format.BuildLabel()) end
    return T("kind_" .. kind)
end

function Format.Preference(name)
    if type(name) == "table" then return Format.Constraint(Addon.Session.GetPlan(), name) end
    return T("pref_" .. name)
end
function Format.PreferenceShort(name)
    return type(name) == "table" and Format.Preference(name) or T("prefShort_" .. name)
end

function Format.CountResult(plan, record)
    local names = {}
    for _, key in ipairs(record.hits) do names[#names + 1] = Format.CharacterPlain(plan, key) end
    local text = T("countMatches", record.count, #names > 0 and table.concat(names, T("listJoin")) or T("countNoMatch"))
    if record.distance > 0 then text = T("countMode", text, T("countDistance", record.distance)) end
    return text
end

function Format.Source(source)
    local kind, number = string.match(tostring(source or ""), "^(%a+):(%d+)$")
    if kind == "must" then return T("sourceMust", tonumber(number)) end
    if kind == "pref" then return T("sourcePref", tonumber(number)) end
    if source == "lock" then return T("sourceLock") end
    return T("sourceData")
end

function Format.Reason(plan, reason)
    local a = reason.args or {}
    local key = reason.key
    if key == "reasonConstraint" then
        local c = plan.constraints[a.index]
        return T(key, c and Format.Constraint(plan, c) or tostring(a.index))
    elseif key == "reasonKeep" then
        return T(key, Format.Node(a.prof))
    elseif key == "reasonFeeds" then
        return T(key, Format.CharacterPlain(plan, a.giver), Format.Node(a.prof), Format.CharacterPlain(plan, a.receiver), Format.Node(a.receiverProf))
    elseif key == "reasonBoP" then
        return T(key, Format.Item(a.item), Format.Node(a.branch))
    elseif key == "reasonSkillOnly" then
        return T(key, Format.Item(a.item), Format.Node(a.prof), tonumber(a.skill) or 0, Format.Node(a.branch))
    elseif key == "reasonEnchantArmor" then
        return T(key, Format.Armor(a.armor))
    end
    return T(key)
end

function Format.Step(plan, step)
    local who = Format.CharacterPlain(plan, step.char)
    local action = step.action
    if action == "create" then return T("step_create", who, Format.Race(step.race), Format.Class(step.class)) end
    if action == "changeRace" then return T("step_changeRace", who, Format.Race(step.to)) end
    if action == "changeBuild" then return T("step_changeBuild", who, Format.Build(step.from), Format.Build(step.to)) end
    if action == "learn" then return T("step_learn", who, Format.Node(step.prof)) end
    if action == "drop" then return T("step_drop", who, Format.Node(step.prof)) end
    if action == "switchBranch" then return T("step_switchBranch", who, Format.Node(step.from), Format.Node(step.to)) end
    return tostring(action)
end

function Format.StepAfter(step)
    if not step.after or #step.after == 0 then return nil end
    local list = {}
    for _, n in ipairs(step.after) do list[#list + 1] = tostring(n) end
    return T("after", table.concat(list, T("listJoin")))
end

function Format.Ref(plan, ref)
    if ref.kind == "countMissing" or ref.kind == "countScope" or ref.kind == "countOverlap" or ref.kind == "countCandidates" then
        local c = Format.Constraint(plan, plan.constraints[ref.index])
        if ref.kind == "countScope" then return T(ref.kind, c, ref.actual) end
        if ref.kind == "countOverlap" then return T(ref.kind, c, Format.Constraint(plan, plan.constraints[ref.other])) end
        if ref.kind == "countCandidates" then
            local text = T(ref.kind, c, ref.low, ref.high)
            local names = {}
            for _, key in ipairs(ref.hits) do names[#names + 1] = Format.CharacterPlain(plan, key) end
            if #names > 0 then text = T("countMode", text, T("countForced", table.concat(names, T("listJoin")))) end
            return text
        end
        return T(ref.kind, c)
    elseif ref.kind == "unknownBaseline" then
        return T(ref.kind, Format.CharacterPlain(plan, ref.char), T("policy_" .. ref.field))
    elseif ref.kind == "protection" then
        return ref.char and T("policyException", Format.CharacterPlain(plan, ref.char), T("policy_" .. ref.field))
            or T("policyRelax", T("policy_" .. ref.field))
    elseif ref.kind == "constraint" then
        local c = plan.constraints[ref.index]
        return c and Format.Constraint(plan, c) or tostring(ref.index)
    elseif ref.kind == "cell" then
        local field = ref.field == "prof" and "prof1" or ref.field
        return T("conflictCell", Format.CharacterPlain(plan, ref.char), Format.FieldLabel(field))
    elseif ref.kind == "lock" then
        return T("conflictLock", Format.CharacterPlain(plan, ref.char), Format.Value(ref.field, ref.value))
    elseif ref.kind == "excluded" then
        return T("conflictExcluded", Format.CharacterPlain(plan, ref.char), Format.Value(ref.field, ref.value))
    elseif ref.kind == "keepExisting" then
        return T("conflictKeep", Format.CharacterPlain(plan, ref.char))
    elseif ref.kind == "newCount" then
        return T("conflictNewCount")
    elseif ref.kind == "option" then
        return T("conflictPaidRace")
    end
    return tostring(ref.kind)
end

local function Recommend(rec)
    if not rec then return nil end
    local parts = { Format.Race(rec.race) .. " " .. Format.Class(rec.class), Format.Build(rec.build) }
    for slot = 1, Addon.professionSlots do
        if rec["prof" .. slot] then parts[#parts + 1] = Format.Node(rec["prof" .. slot]) end
    end
    return T("sug_addRecommend", table.concat(parts, T("listJoin")))
end

-- One suggestion part (also used for both halves of a combo).
function Format.SuggestionPart(plan, s)
    local target, args = s.target or {}, s.args or {}
    local kind = s.kind
    if kind == "relaxPolicy" then
        if args.to then return T("policyBudgetTo", T("policy_" .. target.field), args.to) end
        return Format.Ref(plan, target)
    end
    if kind == "relaxMin" then
        return T("sug_relaxMin", Format.Ref(plan, target), args.to or 1)
    elseif kind == "lowerTier" then
        return T("sug_lowerTier", Format.Ref(plan, target), T("tierChip" .. math.max(1, args.to or 1)))
    elseif kind == "unexclude" then
        return T("sug_unexclude", Format.CharacterPlain(plan, target.char), Format.Value(target.field, target.value))
    elseif kind == "unlock" then
        return T("sug_unlock", Format.CharacterPlain(plan, target.char), Format.Value(target.field, target.value))
    elseif kind == "allowChange" then
        return T("sug_allowChange", Format.CharacterPlain(plan, target.char))
    elseif kind == "allowPaidRace" then
        return T("sug_allowPaidRace")
    elseif kind == "removeConstraint" then
        return T("sug_removeConstraint", Format.Ref(plan, target))
    elseif kind == "addCharacter" then
        return T("sug_addCharacter")
    end
    return tostring(kind)
end

-- Returns title, detail lines.
function Format.Suggestion(plan, s)
    local lines = {}
    if s.kind == "combo" then
        for _, part in ipairs(s.parts or {}) do lines[#lines + 1] = Format.SuggestionPart(plan, part) end
        local rec = Recommend(s.recommend)
        if rec then lines[#lines + 1] = rec end
        return T("sug_combo"), lines
    end
    local rec = s.kind == "addCharacter" and Recommend(s.recommend)
    if rec then lines[#lines + 1] = rec end
    return Format.SuggestionPart(plan, s), lines
end

-- Short reason why a cell value cannot be chosen (Engine rejection, B-003).
function Format.Rejection(plan, field, r)
    local reason = r.reason
    if reason == "excluded" then
        if r.by ~= nil and r.by ~= r.value then return T("why_excludedBy", Format.Value(field, r.by)) end
        return T("why_excluded")
    elseif reason == "locked" then
        return T("why_locked", Format.Value(field, r.by))
    elseif reason == "lockedOther" then
        local other = r.field or field
        return T("why_lockedOther", Format.FieldLabel(other), Format.Value(other, r.by))
    elseif reason == "excludeClass" or reason == "excludeRace" or reason == "buildFor" or reason == "soloFor" then
        if r.index then return T("why_constraint", r.index) end
        return T("why_unavailable")
    elseif reason == "protected" then
        return T("why_protected", T("policy_" .. tostring(r.field)))
    elseif reason == "raceClass" then
        return T("why_raceClass")
    elseif reason == "emptySlot" then
        return T("why_emptySlot")
    end
    return T("why_unavailable")
end

function Format.Estimate(s)
    local e = s.estimate or {}
    return T("sugEstimate", e.plans or 0, e.changes or 0)
end
