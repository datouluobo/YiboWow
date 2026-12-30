local _, Addon = ...
-- Session controller: the working plan, the engine result, the time-boxed
-- solver driver and every edit the page offers. UI files call these actions
-- and re-render on Addon.Notify(); nothing here draws.
local Model, Engine, Data = Addon.Model, Addon.Engine, Addon.Data
local Session = {}
Addon.Session = Session

Session.FRAME_BUDGET_MS = 8      -- wall-clock budget per frame
Session.STEP_ITERATIONS = 250    -- engine iterations between clock checks
Session.MAX_STEPS_PER_FRAME = 200 -- hard cap should the clock be unavailable
Session.MAX_NEW = 10
Session.MAX_MIN = 10

local S = {}
Session.state = S

local function Catalog() return Addon.Catalogs.Forever end
local function Index() return Model.IndexCatalog(Catalog()) end
local function Now()
    local now = GetServerTime and GetServerTime()
    return tonumber(now) or (time and time()) or 0
end
local function Clock()
    if debugprofilestop then return debugprofilestop() end
    return (GetTime and GetTime() or os.clock()) * 1000
end

function Addon.Notify()
    if Addon.core and Addon.pageID then Addon.core.AccountView:NotifyPageChanged(Addon.pageID) end
end

-------------------------------------------------------------------------------
-- Roster and plan lifecycle
-------------------------------------------------------------------------------

-- characters: Core character snapshots in page order (context.characters).
function Session.RefreshRoster(characters)
    local roster, byID = {}, {}
    for order, character in ipairs(characters or {}) do
        local info = Data.ReadCharacter(character)
        info.order = order
        roster[#roster + 1] = info
        byID[info.id] = info
    end
    S.roster, S.rosterByID = roster, byID
    if not S.plan then
        Session.NewDraft()
    elseif Data.SyncPlan(S.plan, byID) then
        S.dirty, S.presetUndo = true, nil
    end
    if S.plan then Data.SortCharacters(S.plan, byID) end
end

function Session.NewDraft()
    S.plan = Data.NewPlan(S.roster or {}, Data.DefaultFaction(S.roster or {}))
    Data.SortCharacters(S.plan, S.rosterByID)
    S.planID, S.planName, S.dirty, S.round = nil, nil, false, 0
    S.presetUndo, S.selected = nil, nil
    Session.ClearResult()
end

function Session.ClearResult()
    Session.Cancel(true)
    S.result, S.view, S.stale, S.message = nil, "primary", false, nil
    S.sugSelected, S.lastAccept, S.highlight = {}, nil, nil
end

function Session.GetPlan() return S.plan end

-- Marks the plan edited: the shown result no longer matches the conditions.
local function Changed(keepResult)
    S.presetUndo = nil
    S.dirty = true
    if S.result and not keepResult then S.stale = true end
    Addon.Notify()
end
Session.Changed = Changed

-- The plan of the selected result view, or nil.
function Session.GetView()
    local result = S.result
    if not (result and result.status == "ok") then return nil end
    return result.plans[S.view] or result.plans.primary
end

function Session.SetView(view)
    local result = S.result
    if not (result and result.status == "ok" and result.plans[view]) then return end
    S.presetUndo = nil
    if S.view ~= view then S.dirty = true end
    S.view = view
    Model.AdoptResult(S.plan, result.plans[view])
    Addon.Notify()
end

function Session.Select(key)
    S.selected = key
    Addon.Notify()
end

-------------------------------------------------------------------------------
-- Solver driver
-------------------------------------------------------------------------------

-- Copy for the engine: deleted characters do not take part.
local function SolveCopy()
    local copy = Model.Copy(S.plan)
    for i = #copy.characters, 1, -1 do
        local char = copy.characters[i]
        if char.missing then
            Model.RemoveCharacter(copy, char.key)
            for _, c in ipairs(copy.constraints) do
                if c.char == char.key and c.kind ~= "count" then c.disabled = true end
            end
        end
    end
    -- Model.RemoveCharacter keeps newCount in step; missing rows are existing.
    return copy
end

local driver
local function Finish(job)
    if driver then driver:SetScript("OnUpdate", nil) end
    S.job, S.progress = nil, nil
    local result = job:GetResult() or { status = "error", error = "nil" }
    if result.status == "cancelled" then
        S.message = Addon:T("cancelled")
    else
        S.result, S.view, S.stale, S.message = result, "primary", false, nil
        S.sugSelected = {}
        S.round = (S.round or 0) + 1
        if result.status == "ok" then
            Model.AdoptResult(S.plan, result.plans.primary)
            local keyStillThere = S.selected and result.plans.primary.characters[S.selected]
            if not keyStillThere then S.selected = result.plans.primary.order[1] end
        end
        S.dirty = true
    end
    Addon.Notify()
end

local function Tick()
    local job = S.job
    if not job then
        if driver then driver:SetScript("OnUpdate", nil) end
        return
    end
    local started, done, progress = Clock(), false, S.progress or 0
    local steps = 0
    repeat
        done, progress = job:Step(Session.STEP_ITERATIONS)
        steps = steps + 1
    until done or steps >= Session.MAX_STEPS_PER_FRAME or Clock() - started >= Session.FRAME_BUDGET_MS
    S.progress = progress
    if done then Finish(job) elseif Addon.OnProgress then Addon.OnProgress() end
end

function Session.IsSolving() return S.job ~= nil end

function Session.Generate()
    if S.job or not S.plan then return false end
    local catalog = Catalog()
    S.presetUndo = nil
    S.job = Engine.NewJob(SolveCopy(), catalog, { professionSlots = Addon.professionSlots })
    S.progress, S.message = 0, nil
    if not driver then driver = CreateFrame("Frame") end
    driver:SetScript("OnUpdate", Tick)
    Addon.Notify()
    return true
end

function Session.Cancel(silent)
    local job = S.job
    if not job then return end
    job:Cancel()
    if driver then driver:SetScript("OnUpdate", nil) end
    S.job, S.progress = nil, nil
    if not silent then
        S.message = Addon:T("cancelled")
        Addon.Notify()
    end
end

-- Test and debugging hook: runs the pending job to completion now.
function Session.RunToCompletion()
    while S.job do Tick() end
end

-------------------------------------------------------------------------------
-- Cells
-------------------------------------------------------------------------------

Session.FIELDS = { "race", "class", "build" }

function Session.CellFields()
    local list = { "race", "class", "build" }
    for _, field in ipairs(Model.ProfFields(Addon.professionSlots)) do list[#list + 1] = field end
    return list
end

-- state ("fixed"|"lock"|"must"|nil), value, implicit
function Session.CellState(key, field)
    return Model.GetCellState(S.plan, Catalog(), key, field)
end

function Session.IsChangeable(key, field)
    local char = Model.GetCharacter(S.plan, key)
    if not char or char.missing then return false end
    return Model.IsChangeable(S.plan, Catalog(), key, field)
end

-- Value shown in the table for a cell.
function Session.DisplayValue(key, field)
    return Data.TargetValue(S.plan, Session.GetView(), key, field)
end

-- Frees one implicit (keepExisting) lock: the character becomes changeable
-- and its other implicit cells are pinned so only this cell opens up.
local function FreeImplicit(key, field)
    local plan = S.plan
    plan.options.allowChange = plan.options.allowChange or {}
    plan.options.allowChange[key] = true
    plan.state[key] = plan.state[key] or {}
    for _, other in ipairs(Session.CellFields()) do
        if other ~= field and plan.state[key][other] == nil then
            local char = Model.GetCharacter(plan, key)
            plan.options.allowChange[key] = nil
            local rule = Model.CellRule(plan, Catalog(), char, other)
            plan.options.allowChange[key] = true
            if rule == "implicitLock" then plan.state[key][other] = "lock" end
        end
    end
    plan.state[key][field] = nil
end

function Session.SetCellState(key, field, state)
    if S.job or not Session.IsChangeable(key, field) then return false end
    local plan = S.plan
    local current, _, implicit = Session.CellState(key, field)
    if state == "must" then
        Engine.MarkMust(plan, key, field, Session.DisplayValue(key, field), Catalog())
    elseif state == nil and implicit then
        FreeImplicit(key, field)
    else
        Engine.SetCellState(plan, Catalog(), key, field, state)
    end
    if current ~= state then Changed() end
    return true
end

-- Player picks a concrete value: the cell is locked to it.
function Session.PickValue(key, field, value)
    if S.job or not Session.IsChangeable(key, field) then return false end
    local plan, index = S.plan, Index()
    local char = Model.GetCharacter(plan, key)
    char.fields[field] = value
    if Model.IsProfField(field) and value then
        local root = index.nodes[value] and index.nodes[value].root
        for _, other in ipairs(Model.ProfFields(Addon.professionSlots)) do
            local node = other ~= field and char.fields[other]
            if node and index.nodes[node] and index.nodes[node].root == root then
                char.fields[other] = nil
                if plan.state[key] then plan.state[key][other] = nil end
            end
        end
    elseif field == "build" and value then
        local build = index.builds[value]
        if build and not char.existing then char.fields.class = build.class end
    elseif field == "class" and value then
        local build = char.fields.build and index.builds[char.fields.build]
        if build and build.class ~= value then char.fields.build = nil end
    end
    Model.SetState(plan, key, field, "lock")
    Changed()
    return true
end

-- Existing character's current talent direction (manual in v1).
function Session.SetCurrentBuild(key, build)
    local plan = S.plan
    local char = Model.GetCharacter(plan, key)
    if not (char and char.existing) then return end
    Addon.db.settings.currentBuilds[key] = build
    char.current = char.current or {}
    char.current.build = build
    if build and not (plan.state[key] and plan.state[key].build == "must") then
        char.fields.build = build
        plan.state[key] = plan.state[key] or {}
        plan.state[key].build = plan.state[key].build or "lock"
    end
    if S.rosterByID and S.rosterByID[key] then S.rosterByID[key].build = build end
    Changed()
end

-- Existing character's current branch of a root profession (manual).
function Session.SetCurrentBranch(key, field, node)
    local plan, index = S.plan, Index()
    local char = Model.GetCharacter(plan, key)
    local old = char and char.current and char.current[field]
    if not (char and old and index.nodes[node]) then return end
    local root = index.nodes[old].root
    if index.nodes[node].root ~= root then return end
    local branches = Addon.db.settings.currentBranches
    branches[key] = branches[key] or {}
    branches[key][root] = node ~= root and node or nil
    if next(branches[key]) == nil then branches[key] = nil end
    char.current[field] = node
    if char.fields[field] == old then char.fields[field] = node end
    Changed()
end

function Session.Unexclude(key, field, value)
    Engine.Unexclude(S.plan, key, field, value)
    Changed()
end

function Session.ClearExcluded(key, field)
    Engine.ClearExcluded(S.plan, key, field)
    Changed()
end

function Session.Candidates(key, field)
    return Engine.CheckCellCandidates(S.plan, Catalog(), key, field, { professionSlots = Addon.professionSlots })
end

-------------------------------------------------------------------------------
-- Conditions
-------------------------------------------------------------------------------

local function RemoveCharacterConstraints(key)
    local plan = S.plan
    for _, pref in ipairs(plan.preferences) do
        if type(pref) == "table" and pref.char == key then pref.targetRemoved = true end
    end
    for i = #plan.constraints, 1, -1 do
        local c = plan.constraints[i]
        if c.char == key then
            if c.kind == "count" then c.targetRemoved = true
            else table.remove(plan.constraints, i) end
        end
    end
end

function Session.SetIncluded(key, included)
    local plan = S.plan
    local present = Model.GetCharacter(plan, key)
    if included and not present then
        local info = S.rosterByID and S.rosterByID[key]
        if not (info and info.eligible and info.faction == plan.faction) then return end
        Data.AddExisting(plan, info)
        Data.SortCharacters(plan, S.rosterByID)
    elseif not included and present then
        Model.RemoveCharacter(plan, key)
        RemoveCharacterConstraints(key)
        if S.selected == key then S.selected = nil end
    else
        return
    end
    Changed()
end

function Session.SetFaction(faction)
    local plan = S.plan
    if plan.faction == faction or not Index().factions[faction] then return end
    for i = #plan.characters, 1, -1 do
        local char = plan.characters[i]
        if char.existing then
            Model.RemoveCharacter(plan, char.key)
            RemoveCharacterConstraints(char.key)
        else
            char.fields.race = nil
            if plan.state[char.key] then plan.state[char.key].race = nil end
            if plan.excluded[char.key] then plan.excluded[char.key].race = nil end
        end
    end
    plan.faction = faction
    for i = #plan.constraints, 1, -1 do
        local c = plan.constraints[i]
        if c.kind == "excludeRace" then
            local race = Index().races[c.race]
            local ok = false
            for _, f in ipairs(race and race.factions or {}) do if f == faction then ok = true end end
            if not ok then table.remove(plan.constraints, i) end
        end
    end
    for _, info in ipairs(S.roster or {}) do
        if info.eligible and info.faction == faction then Data.AddExisting(plan, info) end
    end
    Data.SortCharacters(plan, S.rosterByID)
    S.selected = nil
    Changed()
end

function Session.SetNewCount(n)
    n = math.max(0, math.min(Session.MAX_NEW, math.floor(tonumber(n) or 0)))
    local plan = S.plan
    if (plan.options.newCount or 0) == n then return end
    local before = {}
    for _, char in ipairs(plan.characters) do before[char.key] = true end
    Model.SetNewCount(plan, n)
    for key in pairs(before) do
        if not Model.GetCharacter(plan, key) then RemoveCharacterConstraints(key) end
    end
    Data.SortCharacters(plan, S.rosterByID)
    Changed()
end

function Session.SetKeepExisting(keep)
    S.plan.options.keepExisting = keep and true or false
    if not keep then S.plan.options.allowChange = {} end
    Changed()
end

function Session.SetProtection(field, value, char)
    if S.job then return end
    Model.ApplyOp(S.plan, { op = "setProtection", field = field, value = value, char = char })
    Changed()
end

function Session.SetCountRule(c, soft, source)
    if S.job then return false end
    local plan = S.plan
    local previousIndex
    if source then
        for i, rule in ipairs(source.soft and plan.preferences or plan.constraints) do
            if rule == source.rule then previousIndex = i; break end
        end
        if not previousIndex then return false end
    end
    if soft and not (source and source.soft) and #plan.preferences >= Model.MAX_PREFERENCES then return false end
    local destination = soft and plan.preferences or plan.constraints
    if source and source.soft == soft then
        destination[previousIndex] = c
    else
        if source then table.remove(source.soft and plan.preferences or plan.constraints, previousIndex) end
        destination[#destination + 1] = c
    end
    S.lastAccept = nil
    Changed()
    return true
end

-- Presets append ordinary rules. Never replace scoped rules, change priority,
-- or turn a paused rule back on. The editor can undo the last batch.
function Session.PresetChanges(key)
    local plan, additions, used = S.plan, {}, {}
    if key == "armor" then
        for _, pref in ipairs(plan.preferences) do
            if pref == "enchantByArmor" then return additions end
        end
        if #plan.preferences >= Model.MAX_PREFERENCES then return additions, "prefCapacity" end
        additions[1] = "enchantByArmor"
    elseif key == "professions" then
        for _, rule in ipairs(plan.constraints) do
            local c = Model.AsCount(rule)
            if c and not c.disabled and not c.filter and (not c.scope or c.scope == "all")
                and c.match.kind == "profession" and Model.CountBounds(c) >= 1 then
                used[Model.GetRoot(Index(), c.match.value)] = true
            end
        end
        for _, root in ipairs(Catalog().professions) do
            if not used[root.id] then
                additions[#additions + 1] = { kind = "count", match = { kind = "profession", value = root.id },
                    op = "atLeast", amount = 1 }
            end
        end
    elseif key == "feeds" then
        for _, rule in ipairs(plan.constraints) do
            if rule.kind == "feed" and not rule.disabled then used[rule.from] = true end
        end
        for _, feed in ipairs(Catalog().feeds) do
            if not used[feed.from] then
                additions[#additions + 1] = { kind = "feed", from = feed.from }
                used[feed.from] = true
            end
        end
    end
    return additions
end

function Session.ApplyPreset(key)
    if S.job or not S.plan then return false end
    local additions = Session.PresetChanges(key)
    if #additions == 0 then return false end
    local list = key == "armor" and S.plan.preferences or S.plan.constraints
    S.presetUndo = { list = list, count = #additions, dirty = S.dirty, stale = S.stale,
        previous = S.presetUndo, lastAccept = S.lastAccept }
    for _, rule in ipairs(additions) do list[#list + 1] = rule end
    S.lastAccept, S.dirty = nil, true
    if S.result then S.stale = true end
    Addon.Notify()
    return true
end

function Session.UndoPreset()
    local undo = S.presetUndo
    if S.job or not undo then return end
    for i = 1, undo.count do table.remove(undo.list) end
    S.presetUndo, S.dirty, S.stale, S.lastAccept = undo.previous, undo.dirty, undo.stale, undo.lastAccept
    Addon.Notify()
end

function Session.AddConstraint(c)
    if type(c) ~= "table" or not Model.CONSTRAINT_KINDS[c.kind] then return false end
    table.insert(S.plan.constraints, c)
    Changed()
    return true
end

function Session.RemoveConstraint(i)
    if not S.plan.constraints[i] then return end
    table.remove(S.plan.constraints, i)
    S.lastAccept = nil
    Changed()
end

function Session.SetConstraintMin(i, min)
    local c = S.plan.constraints[i]
    if not c then return end
    c.min = math.max(1, math.min(Session.MAX_MIN, math.floor(tonumber(min) or 1)))
    Changed()
end

function Session.SetConstraintEnabled(i, enabled)
    local c = S.plan.constraints[i]
    if not c then return end
    c.disabled = (not enabled) or nil
    Changed()
end

function Session.AvailablePreferences()
    local list, used = {}, {}
    for _, name in ipairs(S.plan.preferences) do used[name] = true end
    local paid = Catalog().rules and Catalog().rules.raceChangeForExisting == "paid"
    for _, name in ipairs({ "fewerChanges", "fewerProfessions", "fewerBranches", "fewerBuilds", "coverage", "selfSufficient", "enchantByArmor", "fewerPaidRace" }) do
        if not used[name] and (name ~= "fewerPaidRace" or paid) then list[#list + 1] = name end
    end
    return list
end

function Session.AddPreference(name)
    local prefs = S.plan.preferences
    if #prefs >= Model.MAX_PREFERENCES or not Model.PREFERENCES[name] then return end
    for _, existing in ipairs(prefs) do if existing == name then return end end
    prefs[#prefs + 1] = name
    Changed()
end

function Session.RemovePreference(i)
    if not S.plan.preferences[i] then return end
    table.remove(S.plan.preferences, i)
    Changed()
end

function Session.MovePreference(i, delta)
    local prefs = S.plan.preferences
    local j = i + delta
    if not (prefs[i] and prefs[j]) then return end
    prefs[i], prefs[j] = prefs[j], prefs[i]
    Changed()
end

-------------------------------------------------------------------------------
-- Suggestions
-------------------------------------------------------------------------------

function Session.GetSuggestions()
    local result = S.result
    return result and result.status == "infeasible" and result.suggestions or {}
end

-- Groups claimed by a suggestion (its own and those of combo parts).
local function Groups(s)
    local groups = {}
    if s.exclusiveGroup then groups[s.exclusiveGroup] = true end
    for _, part in ipairs(s.parts or {}) do
        if part.exclusiveGroup then groups[part.exclusiveGroup] = true end
    end
    return groups
end

-- True when suggestion i conflicts with any other selected suggestion.
function Session.IsSuggestionBlocked(i)
    local list = Session.GetSuggestions()
    local mine = Groups(list[i] or {})
    for j in pairs(S.sugSelected) do
        if j ~= i and list[j] then
            for group in pairs(Groups(list[j])) do
                if mine[group] then return true end
            end
        end
    end
    return false
end

function Session.ToggleSuggestion(i)
    if not Session.GetSuggestions()[i] then return end
    if S.sugSelected[i] then
        S.sugSelected[i] = nil
    elseif not Session.IsSuggestionBlocked(i) then
        S.sugSelected[i] = true
    end
    Addon.Notify()
end

-- Selected count and the estimated plan count after accepting them. Each
-- relaxation only widens the search, so the best single estimate is a floor.
function Session.SelectionEstimate()
    local list, count, plans = Session.GetSuggestions(), 0, 0
    for i in pairs(S.sugSelected) do
        if list[i] then
            count = count + 1
            plans = math.max(plans, list[i].estimate and list[i].estimate.plans or 0)
        end
    end
    return count, plans
end

local function HighlightRefs(list)
    local refs = { constraints = {}, scope = false }
    for _, s in ipairs(list) do
        local parts = s.parts or { s }
        for _, part in ipairs(parts) do
            local target = part.target or {}
            if target.kind == "constraint" then refs.constraints[target.index] = true
            else refs.scope = true end
        end
    end
    return refs
end

function Session.AcceptSuggestions(indices)
    if S.job then return false end
    local all, list = Session.GetSuggestions(), {}
    for _, i in ipairs(indices) do
        if all[i] then list[#list + 1] = all[i] end
    end
    if #list == 0 then return false end
    local newPlan, undo = Engine.ApplySuggestions(S.plan, list)
    if not newPlan then return false end
    S.plan = newPlan
    Data.SortCharacters(S.plan, S.rosterByID)
    S.lastAccept = { undo = undo }
    S.highlight = HighlightRefs(list)
    local token = {}
    S.highlightToken = token
    if C_Timer and C_Timer.After then
        C_Timer.After(5, function()
            if S.highlightToken == token then
                S.highlight = nil
                Addon.Notify()
            end
        end)
    end
    S.dirty = true
    Session.Generate()
    return true
end

function Session.AcceptSelected()
    local indices = {}
    for i in pairs(S.sugSelected) do indices[#indices + 1] = i end
    table.sort(indices)
    return Session.AcceptSuggestions(indices)
end

function Session.UndoAccept()
    local accept = S.lastAccept
    if not accept or S.job then return end
    S.plan = Engine.UndoSuggestions(S.plan, accept.undo)
    Data.SortCharacters(S.plan, S.rosterByID)
    S.lastAccept, S.highlight = nil, nil
    Changed()
end

-------------------------------------------------------------------------------
-- Saved plans
-------------------------------------------------------------------------------

local function StoredResult()
    local result = S.result
    if not (result and result.status == "ok") or S.stale then return nil end
    return { status = "ok", truncated = result.truncated, solutionsFound = result.solutionsFound, plans = Model.Copy(result.plans), view = S.view, round = S.round }
end

-- A plan with an ID that is still saved is updated in place; anything else
-- (a new draft, or a plan whose saved entry was deleted meanwhile) always
-- becomes a new saved plan with a fresh number and name (B-004).
function Session.Save(asCopy)
    if S.job or not S.plan then return end
    local store = Addon.db
    local id = not asCopy and S.planID
    if not (id and store.plans[id]) then
        local function NameFor(n) return Addon:T("defaultPlanName", n) end
        local number
        id, number = Data.NewPlanID(store, NameFor)
        S.planName = NameFor(number)
    end
    store.plans[id] = { name = S.planName, updatedAt = Now(), plan = Model.Copy(S.plan), result = StoredResult() }
    store.current = id
    S.presetUndo = nil
    S.planID, S.dirty = id, false
    Addon.Notify()
    return id
end

function Session.Load(id)
    local store = Addon.db
    local entry = store.plans[id]
    if not entry then return false end
    local plan = Model.Copy(entry.plan)
    local ok = type(plan.characters) == "table" and plan.target == Catalog().target
        and Model.Validate(plan, Catalog(), { professionSlots = Addon.professionSlots })
    if not ok then
        S.message = Addon:T("loadFailed")
        Addon.Notify()
        return false
    end
    Session.Cancel(true)
    S.presetUndo = nil
    S.plan, S.planID, S.planName = plan, id, entry.name
    Data.SyncPlan(S.plan, S.rosterByID or {})
    Data.SortCharacters(S.plan, S.rosterByID)
    S.result, S.view, S.stale, S.message = nil, "primary", false, nil
    S.sugSelected, S.lastAccept, S.highlight, S.selected = {}, nil, nil, nil
    local stored = entry.result
    if type(stored) == "table" and stored.status == "ok" and type(stored.plans) == "table" and stored.plans.primary then
        S.result = { status = "ok", truncated = stored.truncated, solutionsFound = stored.solutionsFound,
            plans = Model.Copy(stored.plans) }
        S.view = stored.plans[stored.view] and stored.view or "primary"
        S.round = stored.round or 1
    else
        S.round = 0
    end
    S.dirty = false
    store.current = id
    Addon.Notify()
    return true
end

function Session.Rename(id, name)
    local entry = Addon.db.plans[id]
    name = type(name) == "string" and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if not entry or name == "" then return false end
    entry.name = name
    if S.planID == id then S.planName = name end
    Addon.Notify()
    return true
end

function Session.Delete(id)
    local store = Addon.db
    if not store.plans[id] then return end
    S.presetUndo = nil
    store.plans[id] = nil
    if store.current == id then store.current = nil end
    if S.planID == id then S.planID, S.planName, S.dirty = nil, nil, true end
    Addon.Notify()
end

function Session.ClearAll()
    local store = Addon.db
    for id in pairs(store.plans) do store.plans[id] = nil end
    S.presetUndo = nil
    store.current, store.lastPlanNumber = nil, nil
    store.settings.currentBuilds = {}
    store.settings.currentBranches = {}
    if S.planID then S.planID, S.planName, S.dirty = nil, nil, true end
    Addon.Notify()
end

function Session.OnCharacterDeleted(character)
    S.presetUndo = nil
    if S.plan and Data.MarkMissing(S.plan, character) then S.dirty = true end
    if S.rosterByID then S.rosterByID[character.id] = nil end
end

-------------------------------------------------------------------------------
-- Counts for the summary and the stats line
-------------------------------------------------------------------------------

function Session.Counts()
    local plan = S.plan
    local existing, new, missing = 0, 0, 0
    for _, char in ipairs(plan.characters) do
        if char.existing then
            existing = existing + 1
            if char.missing then missing = missing + 1 end
        else new = new + 1 end
    end
    local must, active = 0, 0
    for _, c in ipairs(plan.constraints) do
        must = must + 1
        if not c.disabled then active = active + 1 end
    end
    local locks, musts = 0, 0
    for _, char in ipairs(plan.characters) do
        if not char.missing then
            for _, field in ipairs(Session.CellFields()) do
                local state = Model.GetCellState(plan, Catalog(), char.key, field)
                if state == "lock" then locks = locks + 1 elseif state == "must" then musts = musts + 1 end
            end
        end
    end
    return { existing = existing, new = new, missing = missing, total = existing + new, constraints = must,
        active = active, preferences = #plan.preferences, locks = locks, musts = musts }
end

function Session.ChangeCount(view)
    local count = 0
    for _, change in ipairs(view and view.changes or {}) do
        if (change.cost or 0) > 0 or change.kind == "race" then count = count + 1 end
    end
    return count
end
