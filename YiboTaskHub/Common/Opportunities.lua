-- Opportunity engine (redo plan §4, §8.1, §8.3). Consumes
-- `action.opportunities` v1 providers:
--   GetInterestTypes {} -> { types = { {id, title, description?, params?, defaultEnabled, priority?} } }
--   GetTriggers      {} -> { triggers = { "zone", "bags", ... }, needs = true|{targetType,...}? }
--   Evaluate { trigger, context, interests, needs } -> { opportunities = { Opportunity }, complete? }
--   Activate { opportunityID, action } (optional)
--
-- Performance rules:
--   * the interest catalog and triggers are read once per registration;
--   * a trigger calls only providers that declared it;
--   * results are cached per (providerID, interestID); a unit is recomputed
--     only when dirty (needs/interest/provider change) or when the trigger
--     context differs from the one it was computed for; otherwise the cache
--     answers without calling the provider;
--   * in combat nothing is computed (Context keeps triggers pending);
--   * a provider whose Evaluate exceeds the 5 ms budget three times in a row
--     is downgraded: flagged slow and evaluated at most every SLOW_INTERVAL.
--
-- Output: deduplicated by id, max 3 per interest (rest counted as overflow),
-- grouped here / current / others, ignore/snooze filters applied.
local Addon = _G.YiboTaskHub
local O = {
    CONTRACT = "action.opportunities",
    BUDGET_MS = 5,
    OVERRUN_LIMIT = 3,
    SLOW_INTERVAL = 10,
    PER_INTEREST = 3,
    DETAIL_LINES = 6,
    providers = {}, order = {}, units = {}, subscribers = {},
    stats = { computations = 0, evaluateCalls = 0, describeCalls = 0, byProvider = {} },
}
Addon.Opportunities = O

local KINDS = { buy = true, learn = true, craft = true, send = true, collect = true, ["do"] = true, info = true }
local SCOPES = { here = true, character = true, account = true }
local GROUPS = { here = "here", character = "current", account = "others" }

local function Core() return Addon.Core end
local function Copy(value) return Core().Defaults:Copy(value) end
local Encode = function(value) return Addon.Needs.Encode(value) end

local function StringList(value, limit)
    if type(value) ~= "table" then return nil end
    local result = {}
    for _, item in ipairs(value) do
        if type(item) == "string" and item ~= "" then result[#result + 1] = item end
        if limit and #result >= limit then break end
    end
    return result
end

-- itemID (number) and itemIDs (list) merged, positive integers, unique.
local function NumberList(single, list)
    local result, seen = {}, {}
    local function Add(value)
        if type(value) == "number" and value > 0 and value % 1 == 0 and not seen[value] then
            seen[value] = true
            result[#result + 1] = value
        end
    end
    Add(single)
    if type(list) == "table" then for _, value in ipairs(list) do Add(value) end end
    return result
end

---------------------------------------------------------------------------
-- Provider discovery
---------------------------------------------------------------------------
local function Bump(providerID, key)
    local stats = O.stats.byProvider[providerID] or { evaluate = 0, describe = 0, errors = 0, overruns = 0 }
    O.stats.byProvider[providerID] = stats
    stats[key] = stats[key] + 1
end

local function Describe(provider)
    local core, descriptor = Core(), provider.descriptor
    O.stats.describeCalls = O.stats.describeCalls + 1
    Bump(descriptor.providerID, "describe")
    local types = core.Contracts:Call(Addon.NAME, descriptor, "GetInterestTypes", {})
    local triggers = core.Contracts:Call(Addon.NAME, descriptor, "GetTriggers", {})
    provider.interestTypes, provider.triggers, provider.acceptsNeeds = {}, {}, nil
    for _, raw in ipairs(type(types) == "table" and type(types.types) == "table" and types.types or {}) do
        local clean = Addon.Interests:CleanType(descriptor.providerID, raw)
        if clean then provider.interestTypes[clean.id] = clean end
    end
    for _, trigger in ipairs(type(triggers) == "table" and type(triggers.triggers) == "table" and triggers.triggers or {}) do
        if type(trigger) == "string" then provider.triggers[trigger] = true end
    end
    if type(triggers) == "table" then
        if triggers.needs == true then provider.acceptsNeeds = true
        elseif type(triggers.needs) == "table" then
            provider.acceptsNeeds = {}
            for _, targetType in ipairs(triggers.needs) do if type(targetType) == "string" then provider.acceptsNeeds[targetType] = true end end
        end
    end
    provider.described = next(provider.interestTypes) ~= nil or next(provider.triggers) ~= nil
end

-- Reconciles the provider table with Core's registrations. Returns the
-- providerIDs that are new or re-registered.
function O:Discover()
    local list = Core().Contracts:List(self.CONTRACT, { major = 1 }) or {}
    local seen, fresh, order = {}, {}, {}
    for _, descriptor in ipairs(list) do
        local id = descriptor.providerID
        seen[id] = true
        order[#order + 1] = id
        local provider = self.providers[id]
        if not provider or provider.descriptor.registrationRef ~= descriptor.registrationRef then
            provider = { descriptor = descriptor, overruns = 0 }
            self.providers[id] = provider
            self.units[id] = {}
            Describe(provider)
            fresh[#fresh + 1] = id
        end
    end
    for id in pairs(self.providers) do
        if not seen[id] then self.providers[id], self.units[id] = nil, nil end
    end
    self.order = order
    self.catalog = nil
    return fresh
end

function O:GetInterestCatalog()
    if self.catalog then return self.catalog end
    local catalog = {}
    for _, id in ipairs(self.order) do
        for interestID, interestType in pairs(self.providers[id].interestTypes or {}) do
            if not catalog[interestID] then catalog[interestID] = interestType end
        end
    end
    self.catalog = catalog
    return catalog
end

function O:GetProviderStatus()
    local result = {}
    for _, id in ipairs(self.order) do
        local provider = self.providers[id]
        local triggers = {}
        for trigger in pairs(provider.triggers or {}) do triggers[#triggers + 1] = trigger end
        table.sort(triggers)
        result[#result + 1] = { providerID = id, owner = provider.descriptor.owner, triggers = triggers,
            slow = provider.slow == true, error = provider.error, lastMs = provider.lastMs }
    end
    return result
end

---------------------------------------------------------------------------
-- Normalization (§4.3)
---------------------------------------------------------------------------
function O:Normalize(raw, provider, requested, context, now)
    if type(raw) ~= "table" or type(raw.id) ~= "string" or raw.id == "" or type(raw.title) ~= "string" or raw.title == "" then return nil end
    local interestID = raw.interestID
    if interestID == nil and #requested == 1 then interestID = requested[1] end
    if type(interestID) ~= "string" or not provider.interestTypes[interestID] then return nil end
    local expiresAt = tonumber(raw.expiresAt)
    if expiresAt and expiresAt <= now then return nil end
    local interestType = provider.interestTypes[interestID]
    local priority = (raw.priority == 1 or raw.priority == 2 or raw.priority == 3) and raw.priority or interestType.priority or 2
    local opportunity = {
        id = raw.id,
        baseKey = type(raw.baseKey) == "string" and raw.baseKey ~= "" and raw.baseKey or nil,
        kind = KINDS[raw.kind] and raw.kind or "info",
        title = raw.title,
        feedSummary = type(raw.feedSummary) == "string" and raw.feedSummary ~= "" and raw.feedSummary or nil,
        feedTitle = type(raw.feedTitle) == "string" and raw.feedTitle ~= "" and raw.feedTitle or nil,
        feedDetail = type(raw.feedDetail) == "table" and Core().Defaults:Copy(raw.feedDetail) or nil,
        interestID = interestID,
        providerID = provider.descriptor.providerID,
        priority = priority,
        scope = SCOPES[raw.scope] and raw.scope or "character",
        who = StringList(raw.who) or {},
        forWhom = StringList(raw.forWhom) or {},
        needID = type(raw.needID) == "string" and raw.needID or nil,
        expiresAt = expiresAt,
        detail = StringList(raw.detail, self.DETAIL_LINES) or {},
        actions = StringList(raw.actions) or {},
        -- Route hints (redo plan §2.3): the source's order inside its own
        -- segment, and the items the step consumes or moves.
        step = type(raw.step) == "number" and raw.step or nil,
        items = NumberList(raw.itemID, raw.itemIDs),
    }
    if type(raw.where) == "table" then
        local where = {}
        for _, key in ipairs({ "uiMapID", "npcID", "x", "y" }) do
            if type(raw.where[key]) == "number" then where[key] = raw.where[key] end
        end
        if type(raw.where.label) == "string" then where.label = raw.where.label end
        if next(where) then opportunity.where = where end
    end
    return opportunity
end

---------------------------------------------------------------------------
-- Evaluation
---------------------------------------------------------------------------
-- A unit is valid for the context it was computed in, whichever trigger
-- produced it (a refresh and a later zone trigger in the same place share it).
local function Signature(_, context)
    return Encode(context or {})
end

local function NeedsFor(provider)
    if not provider.acceptsNeeds then return {} end
    local result = {}
    for _, need in ipairs(Addon.Needs:List({ state = "active" })) do
        local intent = need.intent
        if provider.acceptsNeeds == true or provider.acceptsNeeds[intent.targetType or ""] then
            result[#result + 1] = { id = need.id, title = need.title, providerID = intent.providerID, objectID = intent.objectID,
                targetType = intent.targetType, scope = intent.scope, conditions = intent.conditions }
        end
    end
    return result
end

-- Units of a provider that must be recomputed for this trigger.
function O:DirtyInterests(providerID, signature, force)
    local provider, units, dirty = self.providers[providerID], self.units[providerID], {}
    for interestID in pairs(provider.interestTypes) do
        if Addon.Interests:IsEnabled(interestID) then
            local unit = units[interestID]
            if force or not unit or unit.dirty or unit.signature ~= signature then dirty[#dirty + 1] = interestID end
        end
    end
    table.sort(dirty)
    return dirty
end

function O:Defer(providerID, wait)
    local provider = self.providers[providerID]
    if provider.deferred then return end
    provider.deferred = true
    local ref = provider.descriptor.registrationRef
    Addon:After(wait, function()
        local current = O.providers[providerID]
        if not current or current.descriptor.registrationRef ~= ref then return end
        current.deferred = nil
        if Addon.Context and Addon.Context.started then Addon.Context:Queue("refresh", { providerIDs = { providerID } })
        else O:Run("refresh", Addon.Context and Addon.Context:Build("refresh") or {}, { providerIDs = { [providerID] = true } }) end
    end)
end

-- Evaluates one provider for the given dirty interests. Returns true if it
-- was called.
function O:EvaluateProvider(providerID, trigger, context, dirty, signature)
    local provider = self.providers[providerID]
    local now = Addon:GetTime()
    if provider.slow and provider.lastEvalAt and now - provider.lastEvalAt < self.SLOW_INTERVAL then
        for _, interestID in ipairs(dirty) do
            local unit = self.units[providerID][interestID] or { opportunities = {} }
            unit.dirty = true
            self.units[providerID][interestID] = unit
        end
        self:Defer(providerID, self.SLOW_INTERVAL - (now - provider.lastEvalAt))
        return false
    end
    local interests = {}
    local only = {}
    for _, interestID in ipairs(dirty) do only[interestID] = true end
    interests = Addon.Interests:ForProvider(providerID, only)
    local request = { trigger = trigger, context = context, interests = interests, needs = NeedsFor(provider) }
    local started = Addon:Profile()
    local response, code, detail = Core().Contracts:Call(Addon.NAME, provider.descriptor, "Evaluate", request)
    local elapsed = Addon:Profile() - started
    provider.lastEvalAt, provider.lastMs = now, elapsed
    self.stats.evaluateCalls = self.stats.evaluateCalls + 1
    Bump(providerID, "evaluate")
    if elapsed > self.BUDGET_MS then
        provider.overruns, provider.fastRuns = provider.overruns + 1, 0
        Bump(providerID, "overruns")
        if provider.overruns >= self.OVERRUN_LIMIT and not provider.slow then
            provider.slow = true
            self.lastDiagnostic = { providerID = providerID, ms = elapsed, reason = "slow" }
        end
    else
        provider.overruns = 0
        -- Recovery mirrors the downgrade: three in-budget runs in a row.
        provider.fastRuns = (provider.fastRuns or 0) + 1
        if provider.slow and provider.fastRuns >= self.OVERRUN_LIMIT then provider.slow = nil end
    end
    if type(response) ~= "table" or type(response.opportunities) ~= "table" then
        provider.error = code or "invalid-result"
        provider.errorDetail = detail
        Bump(providerID, "errors")
        -- Keep the previous results; the units stay dirty for the next trigger.
        for _, interestID in ipairs(dirty) do
            local unit = self.units[providerID][interestID]
            if unit then unit.dirty = true end
        end
        return true
    end
    provider.error, provider.errorDetail = nil, nil
    local fresh, wallNow = {}, Addon:Now()
    for _, interestID in ipairs(dirty) do fresh[interestID] = {} end
    for _, raw in ipairs(response.opportunities) do
        local opportunity = self:Normalize(raw, provider, dirty, context, wallNow)
        if opportunity and fresh[opportunity.interestID] then
            table.insert(fresh[opportunity.interestID], opportunity)
        end
    end
    for interestID, list in pairs(fresh) do
        self.units[providerID][interestID] = { opportunities = list, signature = signature, computedAt = wallNow,
            complete = response.complete ~= false }
    end
    return true
end

-- Run(trigger, context, detail): one computation pass.
-- detail.providerIDs (set) limits a refresh; detail.all forces every unit.
function O:Run(trigger, context, detail)
    if not self.started then return 0 end
    if Addon.Context and Addon.Context:IsInCombat() then return 0 end
    detail = detail or {}
    local signature, called = Signature(trigger, context), 0
    for _, providerID in ipairs(self.order) do
        local provider = self.providers[providerID]
        local eligible
        if trigger == "refresh" then eligible = detail.providerIDs == nil or detail.providerIDs[providerID]
        else eligible = provider.triggers[trigger] == true end
        if eligible then
            local dirty = self:DirtyInterests(providerID, signature, false)
            if trigger == "refresh" then
                -- A refresh recomputes only dirty units, with the last signature.
                local list = {}
                for _, interestID in ipairs(dirty) do
                    local unit = self.units[providerID][interestID]
                    if detail.all or not unit or unit.dirty then list[#list + 1] = interestID end
                end
                dirty = list
            end
            if #dirty > 0 and self:EvaluateProvider(providerID, trigger, context, dirty, signature) then called = called + 1 end
        end
    end
    if called > 0 then
        self.stats.computations = self.stats.computations + 1
        self:Publish(trigger)
    end
    return called
end

---------------------------------------------------------------------------
-- Snapshot
---------------------------------------------------------------------------
local function Before(a, b)
    if a.priority ~= b.priority then return a.priority < b.priority end
    if a.providerID ~= b.providerID then return a.providerID < b.providerID end
    if a.interestID ~= b.interestID then return a.interestID < b.interestID end
    return a.id < b.id
end

function O:BuildSnapshot()
    local context = Addon.Context and Addon.Context.last or {}
    local now = Addon:Now()
    local all, hidden, nextChangeAt = {}, 0, nil
    local function Boundary(at) if at and at > now and (not nextChangeAt or at < nextChangeAt) then nextChangeAt = at end end
    for _, providerID in ipairs(self.order) do
        for interestID, unit in pairs(self.units[providerID] or {}) do
            if Addon.Interests:IsEnabled(interestID) then
                for _, opportunity in ipairs(unit.opportunities or {}) do
                    if not opportunity.expiresAt or opportunity.expiresAt > now then
                        Boundary(opportunity.expiresAt)
                        local reason, untilAt = Addon.Snooze:IsHidden(opportunity, context)
                        Boundary(untilAt)
                        if reason then hidden = hidden + 1
                        else all[#all + 1] = opportunity end
                    end
                end
            end
        end
    end
    table.sort(all, Before)
    local byID, perInterest, overflow, kept, duplicates = {}, {}, {}, {}, 0
    for _, opportunity in ipairs(all) do
        if byID[opportunity.id] then duplicates = duplicates + 1
        else
            byID[opportunity.id] = true
            local count = (perInterest[opportunity.interestID] or 0) + 1
            perInterest[opportunity.interestID] = count
            if count > self.PER_INTEREST then overflow[opportunity.interestID] = (overflow[opportunity.interestID] or 0) + 1
            else kept[#kept + 1] = opportunity end
        end
    end
    local snapshot = { groups = { here = {}, current = {}, others = {} }, overflow = overflow, overflowTotal = 0,
        hidden = hidden, duplicates = duplicates, total = #kept, attentionCount = 0, othersByCharacter = {}, nextChangeAt = nextChangeAt }
    for _, count in pairs(overflow) do snapshot.overflowTotal = snapshot.overflowTotal + count end
    for _, opportunity in ipairs(kept) do
        local group = GROUPS[opportunity.scope]
        table.insert(snapshot.groups[group], Copy(opportunity))
        if opportunity.priority == 1 then snapshot.attentionCount = snapshot.attentionCount + 1 end
        if group == "others" then
            for _, characterID in ipairs(opportunity.who) do
                snapshot.othersByCharacter[characterID] = (snapshot.othersByCharacter[characterID] or 0) + 1
            end
        end
    end
    return snapshot
end

-- Every visible opportunity (copies, sorted like the snapshot): same filters
-- as the snapshot (enabled interest, not expired, not hidden) but without
-- the per-interest display cap. Routes and the account summary need the
-- full set; both read it on demand only.
function O:Collect()
    local result, seen = {}, {}
    if not self.started then return result end
    local context = Addon.Context and Addon.Context.last or {}
    local now = Addon:Now()
    for _, providerID in ipairs(self.order) do
        for interestID, unit in pairs(self.units[providerID] or {}) do
            if Addon.Interests:IsEnabled(interestID) then
                for _, opportunity in ipairs(unit.opportunities or {}) do
                    if not seen[opportunity.id] and (not opportunity.expiresAt or opportunity.expiresAt > now)
                        and not Addon.Snooze:IsHidden(opportunity, context) then
                        seen[opportunity.id] = true
                        result[#result + 1] = Copy(opportunity)
                    end
                end
            end
        end
    end
    table.sort(result, Before)
    return result
end

-- Collect() keyed by needID.
function O:ListByNeed()
    local result = {}
    for _, opportunity in ipairs(self:Collect()) do
        if opportunity.needID then
            local list = result[opportunity.needID] or {}
            result[opportunity.needID] = list
            list[#list + 1] = opportunity
        end
    end
    return result
end

-- The cached snapshot is rebuilt once a snooze ends or an opportunity expires.
function O:GetSnapshot()
    local cached = self.snapshot
    if cached and cached.nextChangeAt and Addon:Now() >= cached.nextChangeAt then cached = nil end
    if not cached then self.snapshot = self:BuildSnapshot() end
    return Copy(self.snapshot)
end

-- One-shot timer for the next time-based change; no polling while idle.
function O:ScheduleExpiry(at)
    if not at or (self.expiryAt and self.expiryAt <= at) then return end
    self.expiryAt = at
    self.expiryGeneration = (self.expiryGeneration or 0) + 1
    local generation = self.expiryGeneration
    Addon:After(math.max(0, at - Addon:Now()), function()
        if generation ~= O.expiryGeneration or not O.started then return end
        O.expiryAt = nil
        O:Publish("expiry")
    end)
end

function O:Publish(reason)
    self.revision = (self.revision or 0) + 1
    self.snapshot = nil
    local snapshot = self:GetSnapshot()
    snapshot.revision = self.revision
    -- An earlier pending timer just republishes and reschedules; a later one
    -- is replaced by the new, earlier boundary.
    self:ScheduleExpiry(snapshot.nextChangeAt)
    for _, callback in pairs(self.subscribers) do
        local ok, err = pcall(callback, snapshot, reason)
        if not ok then self.lastSubscriberError = tostring(err) end
    end
end

function O:Subscribe(callback)
    if type(callback) ~= "function" then return nil end
    self.seq = (self.seq or 0) + 1
    local token = "opportunities:" .. self.seq
    self.subscribers[token] = callback
    return token
end
function O:Unsubscribe(token) self.subscribers[token] = nil end

---------------------------------------------------------------------------
-- Invalidation entry points
---------------------------------------------------------------------------
local function MarkDirty(providerID, interestID)
    local units = O.units[providerID]
    if not units then return end
    if interestID then
        local unit = units[interestID] or { opportunities = {} }
        unit.dirty = true
        units[interestID] = unit
    else
        for id in pairs(O.providers[providerID].interestTypes) do MarkDirty(providerID, id) end
    end
end
local function Refresh(providerIDs)
    if Addon.Context and Addon.Context.started then Addon.Context:Queue("refresh", { providerIDs = providerIDs }) end
end

function O:NeedsChanged()
    local ids = {}
    for _, providerID in ipairs(self.order) do
        if self.providers[providerID].acceptsNeeds then MarkDirty(providerID); ids[#ids + 1] = providerID end
    end
    if #ids > 0 then Refresh(ids) end
end
function O:InterestChanged(interestID, providerID)
    if not providerID or not self.units[providerID] then return end
    if Addon.Interests:IsEnabled(interestID) then
        MarkDirty(providerID, interestID)
        Refresh({ providerID })
    else
        self.units[providerID][interestID] = nil
        self:Publish("interest-disabled")
    end
end
function O:FiltersChanged() if self.started then self:Publish("filters") end end

-- Optional opportunity action, forwarded to the owning provider.
function O:Activate(opportunityID, action)
    for _, providerID in ipairs(self.order) do
        for _, unit in pairs(self.units[providerID]) do
            for _, opportunity in ipairs(unit.opportunities or {}) do
                if opportunity.id == opportunityID then
                    return Core().Contracts:Call(Addon.NAME, self.providers[providerID].descriptor, "Activate",
                        { opportunityID = opportunityID, action = action })
                end
            end
        end
    end
    return nil, "not-found"
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
function O:OnContract(event, descriptor, change)
    if type(descriptor) ~= "table" or descriptor.name ~= self.CONTRACT then return end
    if event == "BUSINESS_CONTRACT_REGISTERED" then
        local fresh = self:Discover()
        if #fresh > 0 then
            for _, providerID in ipairs(fresh) do MarkDirty(providerID) end
            Refresh(fresh)
        end
    elseif event == "BUSINESS_CONTRACT_UNREGISTERED" then
        self:Discover()
        self:Publish("provider-removed")
    elseif event == "BUSINESS_CONTRACT_CHANGED" then
        local provider = self.providers[descriptor.providerID]
        if not provider then return end
        if type(change) == "table" and change.catalog == true then
            Describe(provider)
            self.catalog = nil
        end
        local ids = type(change) == "table" and type(change.interestIDs) == "table" and change.interestIDs or nil
        if ids then for _, interestID in ipairs(ids) do if type(interestID) == "string" then MarkDirty(descriptor.providerID, interestID) end end
        else MarkDirty(descriptor.providerID) end
        Refresh({ descriptor.providerID })
    end
end

function O:Start()
    if self.started then return true end
    local core = Core()
    self.listeners = {}
    for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
        local callback = function(_, descriptor, change) O:OnContract(event, descriptor, change) end
        self.listeners[event] = callback
        core.Events:Register(event, self, callback)
    end
    self:Discover()
    self.contextToken = Addon.Context:Subscribe(function(trigger, context, detail)
        local providerIDs
        if detail and detail.providerIDs then providerIDs = detail.providerIDs end
        O:Run(trigger, context, { providerIDs = providerIDs, all = detail and detail.all })
    end)
    self.started = true
    return true
end

function O:Stop()
    local core = Core()
    if core then for event, callback in pairs(self.listeners or {}) do core.Events:Unregister(event, self, callback) end end
    if self.contextToken then Addon.Context:Unsubscribe(self.contextToken) end
    self.listeners, self.contextToken = {}, nil
    self.expiryGeneration, self.expiryAt = (self.expiryGeneration or 0) + 1, nil
    self.providers, self.order, self.units, self.catalog, self.snapshot = {}, {}, {}, nil, nil
    self.started = false
end

function O:ResetStats()
    self.stats = { computations = 0, evaluateCalls = 0, describeCalls = 0, byProvider = {} }
end
