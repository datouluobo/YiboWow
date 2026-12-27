-- Needs store (redo plan §3, §4.4, §5.4). Provides `action.demands` v1.1 for
-- Core's unified item menu ("加入行动中心"): Add, Configure, Locate, Lookup,
-- LookupItems, Update (revision checked), Query. Needs are validated and
-- normalized by the owning source through `action.targets` v1 (Normalize),
-- deduplicated by normalized identity, and evaluated through the same
-- source's Evaluate. Evaluation results stay in memory; only the player's
-- needs and notes persist.
--
-- Notes are plain text with an optional characterID and a manual done flag.
-- They are never evaluated.
local Addon = _G.YiboTaskHub
local Needs = { evaluations = {}, cache = {}, listeners = {} }
Addon.Needs = Needs

local TARGETS = "action.targets"
-- Characters, not bytes: notes are often Chinese (3 bytes per character).
local NOTE_MAX = 120
Needs.NOTE_MAX = NOTE_MAX

local function Core() return Addon.Core end
local function Copy(value) return Core().Defaults:Copy(value) end
local function Root() return Addon.db.needs end
local function NotesRoot() return Addon.db.notes end

-- Stable encoding of a value (sorted keys) for identity fallback and cache keys.
local function Encode(value)
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    local keys, parts = {}, {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do parts[#parts + 1] = Encode(key) .. "=" .. Encode(value[key]) end
    return "{" .. table.concat(parts, ";") .. "}"
end
Needs.Encode = Encode

local function Descriptor(providerID)
    for _, ref in ipairs(Core().Contracts:List(TARGETS, { major = 1 }) or {}) do
        if ref.providerID == providerID then return ref end
    end
end

---------------------------------------------------------------------------
-- Normalization and identity
---------------------------------------------------------------------------
-- One-click add (redo plan §5.4): a source that still reports missing
-- parameters but gave every missing field a `default` is completed with
-- those defaults. Returns the filled intent, or nil when a real choice is
-- left (a field without default, or no character for a character need).
local function ApplyDefaults(intent, spec)
    local filled, changed = Copy(intent), false
    filled.conditions = type(filled.conditions) == "table" and filled.conditions or {}
    local scope = type(filled.scope) == "table" and filled.scope or {}
    local hasCharacter = type(scope.characterID) == "string" and scope.characterID ~= ""
    if not hasCharacter and (spec.needsCharacter or (scope.mode ~= "account" and spec.managesExecutionScope ~= true)) then return nil end
    for _, field in ipairs(type(spec.fields) == "table" and spec.fields or {}) do
        local id = type(field) == "table" and field.id or field
        if id == "character" or (type(field) == "table" and field.kind == "character") then
            if not hasCharacter then return nil end
        elseif type(id) == "string" and filled.conditions[id] == nil then
            if type(field) ~= "table" or field.default == nil then return nil end
            filled.conditions[id], changed = Copy(field.default), true
        end
    end
    return changed and filled or nil
end
Needs.ApplyDefaults = ApplyDefaults

local function CallNormalize(descriptor, intent, restart, isNew)
    return Core().Contracts:Call(Addon.NAME, descriptor, "Normalize",
        { intent = intent, restart = restart == true, isNewGoal = isNew == true })
end

-- Returns normalized { intent, identity, identityAliases?, title, fields }
-- or a needsConfiguration table, or nil + error. When the source returns no
-- identity, the normalized intent itself (minus display fields) is the
-- identity, so two intents that normalize alike are one need. Missing
-- fields that carry a source default are filled (ApplyDefaults) only for
-- fresh intents from the item menu (fillDefaults: Add / Lookup); stored
-- needs are re-normalized as saved, so a legacy need never silently picks
-- up today's defaults (e.g. the current realm).
function Needs:Normalize(intent, restart, isNew, fillDefaults)
    if type(intent) ~= "table" or type(intent.providerID) ~= "string" or intent.providerID == "" then return nil, "invalid-intent" end
    local descriptor = Descriptor(intent.providerID)
    if not descriptor then return nil, Addon:T("NEEDS.SOURCE_NOT_READY") end
    local normalized, err = CallNormalize(descriptor, intent, restart, isNew)
    if type(normalized) ~= "table" then return nil, err or "invalid-target" end
    if normalized.needsConfiguration then
        if not fillDefaults then return normalized end
        local filled = ApplyDefaults(intent, normalized)
        local retry = filled and CallNormalize(descriptor, filled, restart, isNew)
        if type(retry) ~= "table" or retry.needsConfiguration then return normalized end
        normalized = retry
    end
    local clean = normalized.intent
    if type(clean) ~= "table" or clean.providerID ~= intent.providerID then return nil, "invalid-target" end
    local scope = clean.scope
    if type(scope) ~= "table" or (scope.mode ~= "character" and scope.mode ~= "account") then return nil, "invalid-scope" end
    if scope.mode == "character" and (type(scope.characterID) ~= "string" or scope.characterID == "") then return nil, "invalid-scope" end
    if scope.mode == "account" then
        if type(scope.characterIDs) ~= "table" or (#scope.characterIDs == 0 and normalized.allowEmptyAccountScope ~= true) then return nil, "invalid-scope" end
        for _, id in ipairs(scope.characterIDs) do if type(id) ~= "string" or id == "" then return nil, "invalid-scope" end end
    end
    if clean.repeatPolicy ~= nil and not ({ once = true, recurring = true, maintain = true })[clean.repeatPolicy] then return nil, "invalid-target" end
    local identity = normalized.identity
    if type(identity) ~= "string" or identity == "" then
        local key = Copy(clean); key.title, key.label = nil, nil
        identity = clean.providerID .. ":" .. Encode(key)
    end
    local aliases = {}
    if normalized.identityAliases ~= nil then
        if type(normalized.identityAliases) ~= "table" then return nil, "invalid-target" end
        for _, alias in ipairs(normalized.identityAliases) do
            if type(alias) ~= "string" or alias == "" then return nil, "invalid-target" end
            aliases[#aliases + 1] = alias
        end
    end
    local title = type(normalized.title) == "string" and normalized.title
        or type(intent.title) == "string" and intent.title or clean.providerID
    return { intent = clean, identity = identity, identityAliases = aliases, title = title,
        fields = type(normalized.fields) == "table" and normalized.fields or nil }
end

local function SameIdentity(need, normalized)
    if need.identity == normalized.identity then return true end
    for _, alias in ipairs(normalized.identityAliases or {}) do if need.identity == alias then return true end end
    return false
end

-- The existing need with the same normalized identity, if any.
function Needs:FindDuplicate(normalized, exceptID)
    for id, need in pairs(Root().byID) do
        if id ~= exceptID and need.intent.providerID == normalized.intent.providerID and SameIdentity(need, normalized) then return need end
    end
end

---------------------------------------------------------------------------
-- Change propagation
---------------------------------------------------------------------------
function Needs:Changed(providerID, reason)
    local root = Root()
    root.revision = root.revision + 1
    self.itemIndex = nil
    if reason ~= "need-completed" then self:InvalidateSource(providerID) end
    if self.ref then Core().Contracts:NotifyChanged(Addon.NAME, self.ref, { revision = root.revision, reason = reason or "needs-changed" }) end
    if Addon.BossTargets and Addon.BossTargets.NeedsChanged then Addon.BossTargets:NeedsChanged(providerID) end
    if Addon.Opportunities and Addon.Opportunities.NeedsChanged then Addon.Opportunities:NeedsChanged() end
    for _, callback in pairs(self.listeners) do pcall(callback, reason or "needs-changed") end
end
function Needs:Subscribe(callback)
    if type(callback) ~= "function" then return nil end
    self.listenerSeq = (self.listenerSeq or 0) + 1
    local token = "needs:" .. self.listenerSeq
    self.listeners[token] = callback
    return token
end
function Needs:Unsubscribe(token) self.listeners[token] = nil end

---------------------------------------------------------------------------
-- CRUD
---------------------------------------------------------------------------
local function Projection(need)
    local copy = Copy(need)
    local evaluation = Needs.evaluations[need.id]
    if evaluation then copy.evaluation = Copy(evaluation) end
    return copy
end

function Needs:Get(id)
    local need = Root().byID[id]
    return need and Projection(need) or nil
end

-- List({ state?, providerID?, characterID? }) sorted by creation then id.
function Needs:List(filter)
    filter = filter or {}
    local result = {}
    for _, need in pairs(Root().byID) do
        local scope = need.intent.scope
        local matches = (not filter.state or need.state == filter.state)
            and (not filter.providerID or need.intent.providerID == filter.providerID)
        if matches and filter.characterID then
            matches = scope.characterID == filter.characterID
            for _, id in ipairs(scope.characterIDs or {}) do if id == filter.characterID then matches = true end end
        end
        if matches then result[#result + 1] = Projection(need) end
    end
    table.sort(result, function(a, b)
        if a.createdAt ~= b.createdAt then return (a.createdAt or 0) < (b.createdAt or 0) end
        return a.id < b.id
    end)
    return result
end

function Needs:Add(intent)
    local clean, err = self:Normalize(intent, false, true, true)
    if not clean then return nil, err end
    if clean.needsConfiguration then return clean end
    local existing = self:FindDuplicate(clean)
    if existing then return { id = existing.id, existing = true, state = existing.state } end
    local root, now = Root(), Addon:Now()
    root.nextID = root.nextID + 1
    local id = "need:" .. root.nextID
    root.byID[id] = { id = id, identity = clean.identity, intent = Copy(clean.intent), title = clean.title,
        state = "active", revision = 1, createdAt = now, updatedAt = now }
    self:Changed(clean.intent.providerID, "need-added")
    -- title / message are additive fields: a caller may show
    -- "已加入行动中心：<title>" instead of a generic confirmation.
    return { id = id, title = clean.title, message = Addon:T("NEEDS.ADDED", clean.title) }
end

-- Missing parameters. The hub panel (later slice) registers
-- Addon.Hooks.ConfigureNeed; until then the player is told in chat.
function Needs:Configure(intent)
    self.pendingConfiguration = Copy(intent)
    local hook = Addon.Hooks.ConfigureNeed
    if type(hook) == "function" then
        local ok, result = pcall(hook, Copy(intent))
        if ok and result then return true end
    end
    Addon:Print(Addon:T("NEEDS.CONFIGURE_UNAVAILABLE"))
    return { pending = true }
end

function Needs:Locate(id)
    local need = Root().byID[id]
    if not need then return nil, Addon:T("NEEDS.NOT_FOUND") end
    local hook = Addon.Hooks.LocateNeed
    if type(hook) == "function" then
        local ok, result = pcall(hook, id)
        if ok and result then return true end
    end
    Addon:Print(Addon:T("NEEDS.LOCATED", need.title, Addon:T("NEEDS.STATE." .. need.state)))
    return true
end

function Needs:Lookup(intent)
    if type(intent) ~= "table" then return nil end
    local clean = self:Normalize(intent, false, false, true)
    if not clean or clean.needsConfiguration then return nil end
    local need = self:FindDuplicate(clean)
    if need then return { id = need.id, state = need.state, revision = need.revision } end
end

-- Item membership for menu markers: broader than identity (quantity or
-- completion mode may not be chosen yet). Indexed by provider + objectID.
function Needs:LookupItems(intents)
    local root = Root()
    if not self.itemIndex or self.itemIndexRevision ~= root.revision then
        self.itemIndex, self.itemIndexRevision = {}, root.revision
        for _, need in pairs(root.byID) do
            local intent = need.intent
            if intent.objectID ~= nil then
                local provider = self.itemIndex[intent.providerID] or {}
                self.itemIndex[intent.providerID] = provider
                local key = type(intent.objectID) .. ":" .. tostring(intent.objectID)
                provider[key] = provider[key] or {}
                table.insert(provider[key], need)
            end
        end
    end
    local items, currentScopes = {}, {}
    for index, intent in ipairs(type(intents) == "table" and intents or {}) do
        local summary = { count = 0, active = 0, paused = 0, completed = 0 }
        if type(intent) == "table" then
            local provider = self.itemIndex[intent.providerID]
            local list = provider and provider[type(intent.objectID) .. ":" .. tostring(intent.objectID)] or {}
            local characterID = type(intent.scope) == "table" and intent.scope.characterID
            for _, need in ipairs(list) do
                local scope, matches = need.intent.scope, not characterID
                if characterID then
                    if scope.mode == "account" then
                        -- Ask the owner for current eligibility: the saved
                        -- candidate list may predate realm or recipe changes.
                        if currentScopes[need.id] == nil then
                            local normalized = self:Normalize(need.intent)
                            currentScopes[need.id] = normalized and not normalized.needsConfiguration and normalized.intent.scope or false
                        end
                        scope = currentScopes[need.id]
                    end
                    matches = scope and scope.characterID == characterID or false
                    for _, id in ipairs(scope and scope.characterIDs or {}) do if id == characterID then matches = true end end
                end
                if matches then
                    summary.count = summary.count + 1
                    summary[need.state] = (summary[need.state] or 0) + 1
                end
            end
        end
        items[index] = summary
    end
    return { items = items, revision = root.revision }
end

-- Update(id, revision, patch): patch.state active|paused|removed (completed
-- needs reopen only with patch.reopen = true); patch.intent re-normalizes.
function Needs:Update(id, revision, patch)
    local need = Root().byID[id]
    if not need then return nil, Addon:T("NEEDS.NOT_FOUND") end
    if revision ~= need.revision then return nil, Addon:T("NEEDS.STALE") end
    patch = type(patch) == "table" and patch or {}
    if patch.state == "removed" then
        Root().byID[id] = nil
        self.evaluations[id] = nil
        self:Changed(need.intent.providerID, "need-removed")
        return { id = id, removed = true }
    end
    local copy = Copy(need)
    if patch.intent ~= nil then
        local clean, err = self:Normalize(patch.intent)
        if not clean or clean.needsConfiguration then return nil, err or Addon:T("NEEDS.NEEDS_DETAILS") end
        if self:FindDuplicate(clean, id) then return nil, Addon:T("NEEDS.DUPLICATE") end
        copy.intent, copy.identity, copy.title = Copy(clean.intent), clean.identity, clean.title
    end
    if patch.state ~= nil then
        if patch.state ~= "active" and patch.state ~= "paused" then return nil, "invalid-state" end
        if need.state == "completed" and patch.state == "active" and patch.reopen ~= true then return nil, Addon:T("NEEDS.REOPEN_CONFIRM") end
        copy.state = patch.state
    end
    -- Reopening a completed need is an explicit re-run (action.targets v1
    -- Normalize `restart`): the source resets its progress baseline, e.g. a
    -- "craft N times" need counts casts from now, not from its first run.
    -- Pause -> resume is not a re-run and keeps the baseline.
    if need.state == "completed" and copy.state == "active" then
        local clean, err = self:Normalize(copy.intent, true)
        if not clean or clean.needsConfiguration then return nil, err or Addon:T("NEEDS.NEEDS_DETAILS") end
        if self:FindDuplicate(clean, id) then return nil, Addon:T("NEEDS.DUPLICATE") end
        copy.intent, copy.identity, copy.title = Copy(clean.intent), clean.identity, clean.title
        copy.completedAt = nil
    end
    copy.revision, copy.updatedAt = need.revision + 1, Addon:Now()
    Root().byID[id] = copy
    if need.intent.providerID ~= copy.intent.providerID then self:InvalidateSource(need.intent.providerID) end
    self.evaluations[id] = nil
    self:Changed(copy.intent.providerID, "need-updated")
    return { id = id, revision = copy.revision }
end

local function Patch(id, state, extra)
    local need = Root().byID[id]
    if not need then return nil, Addon:T("NEEDS.NOT_FOUND") end
    local patch = { state = state }
    for key, value in pairs(extra or {}) do patch[key] = value end
    return Needs:Update(id, need.revision, patch)
end
function Needs:Pause(id) return Patch(id, "paused") end
function Needs:Resume(id) return Patch(id, "active", { reopen = true }) end
function Needs:Remove(id) return Patch(id, "removed") end

---------------------------------------------------------------------------
-- Evaluation through action.targets
---------------------------------------------------------------------------
-- Evaluates active needs grouped by source. A source is called again only
-- when its registration, need set or revisions changed, or the source
-- announced a change. Returns the number of sources called.
local function BatchKey(descriptor, list)
    local key = descriptor and descriptor.registrationRef or "missing"
    for _, need in ipairs(list) do
        if need.state == "active" then key = key .. "|" .. need.id .. ":" .. need.revision end
    end
    return key
end

local function CanComplete(need, evaluation, task, now)
    if need.intent.repeatPolicy ~= "once" or evaluation.invalid or not task or task.state ~= "completed" then return false end
    local freshness = task.freshness
    if type(freshness) ~= "table" or freshness.state ~= "known" then return false end
    local untilAt = freshness.validUntil
    return untilAt == nil or (type(untilAt) == "number" and untilAt > now)
end

local function ApplyResults(list, response, err, descriptor)
    local valid = type(response) == "table" and type(response.evaluations) == "table"
    local completed, now = false, Addon:Now()
    for _, need in ipairs(list) do
        local evaluation = valid and response.evaluations[need.id]
        if type(evaluation) == "table" then
            local task = type(evaluation.task) == "table" and evaluation.task or nil
            Needs.evaluations[need.id] = { task = task, reason = evaluation.reason, invalid = evaluation.invalid == true,
                evaluatedAt = now, sourceEpoch = response.sourceEpoch }
            if CanComplete(need, evaluation, task, now) then
                need.state, need.revision, need.updatedAt, need.completedAt = "completed", need.revision + 1, now, now
                completed = true
            end
        else
            Needs.evaluations[need.id] = { reason = valid and "not-evaluated" or (err or (descriptor and "invalid-result" or "source-missing")),
                evaluatedAt = now, unavailable = true }
        end
    end
    return completed
end

function Needs:Evaluate()
    if self.evaluating then return 0 end
    self.pending = nil
    self.evaluating, self.deferred = true, {}
    local session, groups = self.ref, {}
    for _, need in pairs(Root().byID) do
        if need.state == "active" then
            local providerID = need.intent.providerID
            groups[providerID] = groups[providerID] or {}
            table.insert(groups[providerID], need)
        end
    end
    local calls = 0
    for providerID, list in pairs(groups) do
        if self.ref ~= session then break end
        table.sort(list, function(a, b) return a.id < b.id end)
        local descriptor = Descriptor(providerID)
        local key = BatchKey(descriptor, list)
        if not self.deferred[true] and not self.deferred[providerID] and self.cache[providerID] ~= key then
            local response, err
            self.currentSource = providerID
            self.cache[providerID] = key
            if descriptor then
                calls = calls + 1
                local goals = {}
                for index, need in ipairs(list) do
                    goals[index] = { id = need.id, title = need.title, intent = need.intent, revision = need.revision, state = need.state }
                end
                response, err = Core().Contracts:Call(Addon.NAME, descriptor, "Evaluate", { goals = goals })
            end
            -- A callback can pause/remove a need, replace the registration or stop the service.
            if self.ref == session and self.cache[providerID] == key then
                if ApplyResults(list, response, err, descriptor) then
                    self.cache[providerID] = BatchKey(descriptor, list)
                    self:Changed(providerID, "need-completed")
                else
                    for _, callback in pairs(self.listeners) do pcall(callback, "needs-evaluated") end
                end
            end
            self.currentSource = nil
        end
    end
    local retry = next(self.deferred)
    self.evaluating, self.deferred = nil, nil
    if retry and self.ref == session then self:ScheduleEvaluation() end
    return calls
end
function Needs:GetEvaluation(id)
    local evaluation = self.evaluations[id]
    return evaluation and Copy(evaluation) or nil
end
function Needs:ScheduleEvaluation()
    if not Needs.ref or Needs.pending or Needs.evaluating then return end
    local ticket = {}
    Needs.pending = ticket
    Addon:After(0.1, function()
        if Needs.pending ~= ticket then return end
        Needs.pending = nil
        Needs:Evaluate()
    end)
end

function Needs:InvalidateSource(providerID)
    if providerID then self.cache[providerID] = nil else self.cache = {} end
    if self.evaluating then
        self.deferred[providerID or true] = true
    else
        self:ScheduleEvaluation()
    end
end

---------------------------------------------------------------------------
-- Notes: text, optional characterID, manual done. Never evaluated.
---------------------------------------------------------------------------
-- Truncates to NOTE_MAX characters without splitting a UTF-8 sequence.
local function CleanText(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local count, cut = 0, nil
    for position in text:gmatch("()[^\128-\191]") do
        count = count + 1
        if count > NOTE_MAX then cut = position - 1; break end
    end
    if cut then text = text:sub(1, cut) end
    return text
end
local function ValidCharacter(characterID)
    if characterID == nil then return true end
    if type(characterID) ~= "string" or characterID == "" then return false end
    return Core().Characters:Get(characterID, { identityOnly = true }) ~= nil
end
local function NotesChanged(reason)
    local root = NotesRoot()
    root.revision = root.revision + 1
    for _, callback in pairs(Needs.listeners) do pcall(callback, reason) end
end

function Needs:AddNote(text, characterID)
    local clean = CleanText(text)
    if not clean then return nil, Addon:T("NOTES.EMPTY") end
    if not ValidCharacter(characterID) then return nil, Addon:T("NOTES.CHARACTER_NOT_FOUND") end
    local root, now = NotesRoot(), Addon:Now()
    root.nextID = root.nextID + 1
    local id = "note:" .. root.nextID
    root.byID[id] = { id = id, text = clean, characterID = characterID, done = false, revision = 1, createdAt = now, updatedAt = now }
    NotesChanged("note-added")
    return { id = id }
end

-- patch: text?, characterID? (false clears), done?
function Needs:UpdateNote(id, patch)
    local note = NotesRoot().byID[id]
    if not note then return nil, Addon:T("NOTES.NOT_FOUND") end
    patch = type(patch) == "table" and patch or {}
    local copy = Copy(note)
    if patch.text ~= nil then
        copy.text = CleanText(patch.text)
        if not copy.text then return nil, Addon:T("NOTES.EMPTY") end
    end
    if patch.characterID == false then copy.characterID = nil
    elseif patch.characterID ~= nil then
        if not ValidCharacter(patch.characterID) then return nil, Addon:T("NOTES.CHARACTER_NOT_FOUND") end
        copy.characterID = patch.characterID
    end
    if patch.done ~= nil then
        if type(patch.done) ~= "boolean" then return nil, "invalid-done" end
        copy.done = patch.done
        copy.doneAt = patch.done and Addon:Now() or nil
    end
    copy.revision, copy.updatedAt = note.revision + 1, Addon:Now()
    NotesRoot().byID[id] = copy
    NotesChanged("note-updated")
    return { id = id, revision = copy.revision }
end
function Needs:SetNoteDone(id, done) return self:UpdateNote(id, { done = done == true }) end
function Needs:RemoveNote(id)
    if not NotesRoot().byID[id] then return nil, Addon:T("NOTES.NOT_FOUND") end
    NotesRoot().byID[id] = nil
    NotesChanged("note-removed")
    return true
end
function Needs:GetNote(id)
    local note = NotesRoot().byID[id]
    return note and Copy(note) or nil
end
-- ListNotes({ characterID?, includeDone? }) sorted by creation then id.
function Needs:ListNotes(filter)
    filter = filter or {}
    local result = {}
    for _, note in pairs(NotesRoot().byID) do
        if (filter.characterID == nil or note.characterID == filter.characterID)
            and (filter.includeDone ~= false or not note.done) then result[#result + 1] = Copy(note) end
    end
    table.sort(result, function(a, b)
        if a.createdAt ~= b.createdAt then return a.createdAt < b.createdAt end
        return a.id < b.id
    end)
    return result
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
function Needs:Initialize()
    if self.ref then return true end
    local core = Core()
    self.definition = self.definition or { name = "action.demands", kind = "service", providerID = Addon.NAME .. ":demands",
        version = { major = 1, minor = 1 }, methods = {
            Add = function(r) return Needs:Add(r and r.intent) end,
            Configure = function(r) return Needs:Configure(r and r.intent) end,
            Locate = function(r) return Needs:Locate(r and r.id) end,
            Lookup = function(r) return Needs:Lookup(r and r.intent) end,
            LookupItems = function(r) return Needs:LookupItems(r and r.intents) end,
            Update = function(r) return Needs:Update(r and r.id, r and r.revision, r and r.patch or {}) end,
            Query = function() return { revision = Root().revision, needs = Needs:List() } end,
        } }
    self.onIDChanged = self.onIDChanged or function(_, oldID, newID)
        if type(oldID) ~= "string" or type(newID) ~= "string" then return end
        local changed
        for _, need in pairs(Root().byID) do
            local scope, touched = need.intent.scope, false
            if scope.characterID == oldID then scope.characterID, touched = newID, true end
            for index, id in ipairs(scope.characterIDs or {}) do if id == oldID then scope.characterIDs[index], touched = newID, true end end
            if touched then need.revision, changed = need.revision + 1, true end
        end
        for _, note in pairs(NotesRoot().byID) do
            if note.characterID == oldID then note.characterID, note.revision = newID, note.revision + 1 end
        end
        if changed then Needs:Changed(nil, "character-id-changed") end
    end
    self.onContract = self.onContract or function(_, descriptor)
        if descriptor and descriptor.name == TARGETS and descriptor.version.major == 1 then
            Needs:InvalidateSource(descriptor.providerID)
        end
    end
    self.onSourceChanged = self.onSourceChanged or function(_, descriptor)
        -- Ignore synchronous echoes from Evaluate / completion, never lifecycle events.
        if descriptor and descriptor.providerID ~= Needs.currentSource then Needs.onContract(nil, descriptor) end
    end
    core.Events:Register("CHARACTER_ID_CHANGED", self, self.onIDChanged)
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", self, self.onSourceChanged)
    for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED" }) do
        core.Events:Register(event, self, self.onContract)
    end
    local err
    self.ref, err = core.Contracts:Register(Addon.NAME, self.definition)
    if not self.ref then self:Shutdown(); return nil, err end
    if next(Root().byID) then self:ScheduleEvaluation() end
    return true
end

function Needs:Shutdown()
    local core = Core()
    if core then
        for _, event in ipairs({ "CHARACTER_ID_CHANGED", "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
            core.Events:Unregister(event, self)
        end
        if self.ref then core.Contracts:Unregister(Addon.NAME, self.ref) end
    end
    self.ref, self.itemIndex, self.pendingConfiguration = nil, nil, nil
    self.pending = nil
    self.evaluations, self.cache = {}, {}
end
