local _, Addon = ...

-- Account-level appearance index (shared by every target; T6 algorithm).
-- An appearance is account-owned when any of its sources reports
-- PlayerHasTransmogItemModifiedAppearance = true; hide visuals (isHideVisual)
-- are indexed but never counted. The index is rebuilt each session from the
-- native lists (native data stays authoritative); only its signature is saved.
--
-- Performance: T6 measured ~15 ms for the whole account in one pass. The
-- build runs in one pass when the list is within SYNC_LIMIT, and falls back
-- to a per-frame budget when the lists are larger than expected or a single
-- pass exceeds SYNC_CEILING_MS. Readers keep the previous snapshot until the
-- new one is swapped in.
local Index = {}
Addon.Index = Index

Index.SYNC_LIMIT = 20000      -- appearances; above this start in budgeted mode
Index.SYNC_CEILING_MS = 50    -- longest single pass before continuing per frame
Index.FRAME_BUDGET_MS = 8     -- per-frame work in budgeted mode
Index.FRAME_COUNT = 1500      -- per-frame appearances when no clock exists
Index.CLOCK_STRIDE = 64       -- appearances between clock reads

Index.state = "idle"          -- idle | building | ready | unavailable
Index.revision = 0

local Collection, Model, Catalog

local function Bind()
    Collection, Model, Catalog = Addon.Collection, Addon.Model, Addon.Catalog
end

local function NewCategory(categoryID)
    return { id = categoryID, listed = 0, owned = 0, temporary = 0, unknown = 0, hidden = 0, currentUsable = 0,
        sources = 0 }
end

local function Tally(category, visual, sign)
    if visual.h then category.hidden = category.hidden + sign; return end
    category.listed = category.listed + sign
    if visual.s == "owned" then
        category.owned = category.owned + sign
        category.sources = category.sources + sign * (visual.k or 0)
        if visual.cc == true then category.currentUsable = category.currentUsable + sign end
    elseif visual.s == "temporary" then category.temporary = category.temporary + sign
    elseif visual.s == "unknown" then category.unknown = category.unknown + sign end
end

-- Packed "none" appearances ---------------------------------------------------
-- Most of the account's appearances are not owned. They carry no table each:
-- one number per appearance in the sorted array Index.packed,
--   code = (visualID * 64 + categoryID) * 32 + flags
-- flags = hidden (1) + collected (0 nil / 2 false / 4 true)
--         + usable (0 nil / 8 false / 16 true).
-- Codes sort by visualID, so lookups are a binary search. Appearances that
-- do not fit the encoding keep a table record in Index.visuals.
local PACK_FLAGS, PACK_CATEGORIES = 32, 64
local PACK_KEY = PACK_FLAGS * PACK_CATEGORIES
local MAX_PACKED_ID = 2 ^ 40

local function Tri(value, falseCode, trueCode)
    if value == true then return trueCode elseif value == false then return falseCode end
    return 0
end

-- Code for a "none" record, or nil when it cannot be packed.
local function Pack(visualID, visual)
    if visual.s ~= "none" or type(visualID) ~= "number" or visualID < 1 or visualID >= MAX_PACKED_ID
        or visualID % 1 ~= 0 then return nil end
    local categoryID = visual.c
    if type(categoryID) ~= "number" or categoryID < 0 or categoryID >= PACK_CATEGORIES or categoryID % 1 ~= 0 then
        return nil
    end
    local flags = (visual.h and 1 or 0) + Tri(visual.cc, 2, 4) + Tri(visual.cu, 8, 16)
    return (visualID * PACK_CATEGORIES + categoryID) * PACK_FLAGS + flags
end

local function FlagValue(flags, bit)
    local part = math.floor(flags / bit) % 4
    if part == 2 then return true elseif part == 1 then return false end
    return nil
end

-- Fills record (or a new table) from a code; returns record, visualID.
local function Unpack(code, record)
    record = record or {}
    local flags = code % PACK_FLAGS
    local rest = (code - flags) / PACK_FLAGS
    local categoryID = rest % PACK_CATEGORIES
    record.c, record.s, record.h = categoryID, "none", flags % 2 == 1
    record.cc, record.cu = FlagValue(flags, 2), FlagValue(flags, 8)
    return record, (rest - categoryID) / PACK_CATEGORIES
end

local function PackedID(code) return math.floor(code / PACK_KEY) end

-- Index of visualID in the sorted packed array, or nil plus the insert position.
local function FindPacked(packed, visualID)
    if not packed then return nil, 1 end
    local low, high = 1, #packed
    while low <= high do
        local middle = math.floor((low + high) / 2)
        local id = PackedID(packed[middle])
        if id == visualID then return middle end
        if id < visualID then low = middle + 1 else high = middle - 1 end
    end
    return nil, low
end

-- Detail of an owned (non-hidden) appearance: item, source type, quality and
-- armor subclass of the representative owned source.
local function Describe(visual, categoryID)
    local info = Collection:GetSourceInfo(visual.o)
    if info then
        visual.i, visual.t, visual.q = info.itemID, info.sourceType, info.quality
        if visual.i and Catalog:IsArmorTyped(categoryID) then
            local class = Collection:GetItemClass(visual.i)
            visual.a = class and class.classID == 4 and class.subclassID or nil
        end
    end
end

-- Whether conditional (trade / refund window) ownership must be checked.
-- Only an explicit "absent" in the target capability table skips it.
local function ChecksConditional()
    return Addon.Target:GetCapabilityState("conditionalCollect") ~= "absent"
end

-- Evaluates one appearance (T6 account algorithm). ids: source IDs (or nil
-- when unreadable). The appearance is owned when any source reports
-- PlayerHasTransmogItemModifiedAppearance = true; it is "temporary" when
-- every owned source is only conditionally owned. Conditional checks stop at
-- the first permanent source (one extra native call per owned appearance).
-- visual.k counts owned sources not identified as conditional. Only owned /
-- temporary appearances keep their sources in sourceToVisual; others are
-- unmapped (resolved lazily by GetVisualIDForSource).
local function Evaluate(visual, ids, has, categoryID, sourceToVisual, visualID)
    visual.o, visual.k = nil, nil
    if not ids then visual.s, visual.n = "unknown", nil; return end
    visual.n = #ids
    local checkConditional = not visual.h and ChecksConditional()
    local permanent, conditional, count, unknown = nil, nil, 0, false
    for index = 1, #ids do
        local id = ids[index]
        local value = has(id)
        if value == true then
            local temporary
            if not permanent and checkConditional then temporary = Collection:IsSourceConditional(id) end
            if temporary == true then
                conditional = conditional or id
            elseif not permanent and checkConditional and Addon.Target.explicitSourceState and temporary == nil then
                unknown = true
            else
                permanent = permanent or id
                count = count + 1
            end
        elseif value == nil then
            unknown = true
        end
    end
    if permanent then visual.s, visual.o, visual.k = "owned", permanent, count
    elseif conditional then visual.s, visual.o = "temporary", conditional
    elseif unknown then visual.s = "unknown"
    else visual.s = "none" end
    if sourceToVisual then
        local mapped = visual.o ~= nil
        for index = 1, #ids do
            local id = ids[index]
            if mapped then sourceToVisual[id] = visualID
            elseif sourceToVisual[id] == visualID then sourceToVisual[id] = nil end
        end
    end
    if visual.o and not visual.h then Describe(visual, categoryID) end
end

function Index:GetSignature(lists)
    local signature = {}
    for categoryID, rows in pairs(lists) do signature[categoryID] = #rows end
    return signature
end

-- Starts (or queues) a rebuild. reason is a free diagnostic string.
function Index:Build(reason, prepared)
    Bind()
    if not Collection:IsAvailable() then
        self.state, self.unavailableReason = "unavailable", "api"
        return false
    end
    if self.job then self.job.again = reason or true; return true end
    if Collection.ReadAccountLists and not prepared then
        if self.loadingLists then return true end
        self.loadingLists = true
        if self.state ~= "ready" then self.state = "building" end
        Collection:ReadAccountLists(function(lists, failure)
            self.loadingLists = nil
            if lists then
                self.unavailableReason = nil
                self:Build(reason, lists)
            else
                if self.state ~= "ready" then self.state = "unavailable" end
                self.unavailableReason = failure
                Addon:NotifyChanged("scan-unavailable")
            end
        end)
        return true
    end
    local lists, total, failed, order = {}, 0, {}, {}
    for _, categoryID in ipairs(Collection:GetCategoryIDs()) do
        local rows, why
        if prepared then rows = prepared[categoryID]
        else rows, why = Collection:GetCategoryAppearances(categoryID) end
        if rows then
            lists[categoryID] = rows; total = total + #rows; order[#order + 1] = categoryID
        else
            failed[categoryID] = why or "invalid"
        end
    end
    local has = Collection:GetHasSourceFunction()
    local clock = Collection:Clock()
    self.job = {
        reason = reason, lists = lists, order = order, failed = failed, total = total, done = 0,
        categoryIndex = 1, rowIndex = 1, has = has, started = clock,
        visuals = {}, packed = {}, sourceToVisual = {}, categories = {}, dirty = {}, seen = {},
        mode = (total <= self.SYNC_LIMIT) and "sync" or "budgeted",
    }
    for _, categoryID in ipairs(order) do self.job.categories[categoryID] = NewCategory(categoryID) end
    if self.state ~= "ready" then self.state = "building" end
    self.building = true
    if self.job.mode == "sync" then
        if self:Step(clock and self.SYNC_CEILING_MS or math.huge) then return true end
        self.job.mode = "budgeted"
    end
    self:Schedule()
    return true
end

function Index:Schedule()
    Collection:After(0, function() Index:Continue() end)
end

function Index:Continue()
    local job = self.job
    if not job then return end
    local budget = Collection:Clock() and self.FRAME_BUDGET_MS or nil
    if not self:Step(budget, budget == nil and self.FRAME_COUNT or nil) then
        Addon.Messages:Fire(Addon.MESSAGE.INDEX_PROGRESS, { done = job.done, total = job.total, mode = job.mode })
        self:Schedule()
    end
end

-- Processes appearances until finished (returns true) or the budget (ms) /
-- count is spent (returns false).
function Index:Step(budgetMs, countLimit)
    local job = self.job
    local started = budgetMs and Collection:Clock() or nil
    local processed = 0
    while job.categoryIndex <= #job.order do
        local categoryID = job.order[job.categoryIndex]
        local rows, category = job.lists[categoryID], job.categories[categoryID]
        while job.rowIndex <= #rows do
            local row = rows[job.rowIndex]
            if not job.seen[row.visualID] then
                job.seen[row.visualID] = true
                local visual = { c = categoryID, h = row.isHideVisual == true, cc = row.isCollected, cu = row.isUsable }
                local ids = Collection:GetAppearanceSourceIDs(row.visualID)
                Evaluate(visual, ids, job.has, categoryID, job.sourceToVisual, row.visualID)
                local code = Pack(row.visualID, visual)
                if code then job.packed[#job.packed + 1] = code else job.visuals[row.visualID] = visual end
                Tally(category, visual, 1)
            end
            job.rowIndex, job.done, processed = job.rowIndex + 1, job.done + 1, processed + 1
            if countLimit and processed >= countLimit then return false end
            if started and processed % self.CLOCK_STRIDE == 0 then
                local now = Collection:Clock()
                if now and now - started >= budgetMs then return false end
            end
        end
        job.categoryIndex, job.rowIndex = job.categoryIndex + 1, 1
    end
    self:Finish()
    return true
end

function Index:Finish()
    local job = self.job
    self.job, self.building = nil, false
    self.visuals, self.sourceToVisual, self.categories = job.visuals, job.sourceToVisual, job.categories
    table.sort(job.packed)
    self.packed, self.sourceCache, self.sourceCacheSize = job.packed, {}, 0
    self.failedCategories = job.failed
    self.signature = self:GetSignature(job.lists)
    local finished = Collection:Clock()
    self.lastBuild = { reason = job.reason, mode = job.mode, appearances = job.total,
        ms = (job.started and finished) and (finished - job.started) or nil, at = Addon:Now() }
    self.state = "ready"
    self.revision = self.revision + 1
    -- Events that arrived mid-build are re-applied on the new snapshot.
    local dirty = job.dirty
    -- Release the build-time data (native row lists, has-closure, working
    -- tables) so nothing keeps the finished build alive.
    job.lists, job.order, job.has, job.dirty = nil, nil, nil, nil
    job.visuals, job.packed, job.sourceToVisual, job.categories, job.failed = nil, nil, nil, nil, nil
    for visualID in pairs(dirty) do self:RefreshVisual(visualID) end
    self.build = Collection:GetBuild()
    if Addon.Store:IsReady() then Addon.Store:SetIndexMeta(self.build, self.signature, Addon:Now()) end
    Addon.Messages:Fire(Addon.MESSAGE.INDEX_READY, { revision = self.revision, appearances = job.total,
        ms = self.lastBuild.ms, mode = job.mode, reason = job.reason })
    if job.again then self:Build(type(job.again) == "string" and job.again or "queued") end
end

-- Table record of an indexed appearance (packed ones are unpacked into a new
-- table), or nil.
function Index:FindRecord(visualID)
    local visual = self.visuals and self.visuals[visualID]
    if visual then return visual end
    local position = type(visualID) == "number" and FindPacked(self.packed, visualID) or nil
    return position and (Unpack(self.packed[position])) or nil
end

-- Re-evaluates one appearance in place and keeps category totals in step.
-- Returns previousState, newState (nil, nil when the visual is unknown to
-- the index and no category could be read).
function Index:RefreshVisual(visualID, categoryHint, currentFlags)
    Bind()
    if self.job then self.job.dirty[visualID] = true end
    if self.state ~= "ready" then return nil, nil end
    local visual = self.visuals[visualID]
    if not visual and type(visualID) == "number" then
        local position = FindPacked(self.packed, visualID)
        if position then
            visual = Unpack(table.remove(self.packed, position))
            self.visuals[visualID] = visual
        end
    end
    local previous = visual and visual.s or nil
    if not visual then
        local categoryID = categoryHint
        if not categoryID then return nil, nil end
        visual = { c = categoryID, h = false }
        self.visuals[visualID] = visual
        self.categories[categoryID] = self.categories[categoryID] or NewCategory(categoryID)
    else
        Tally(self.categories[visual.c], visual, -1)
    end
    visual.o, visual.i, visual.t, visual.q, visual.a = nil, nil, nil, nil, nil
    local has = Collection:GetHasSourceFunction() or function() return nil end
    Evaluate(visual, Collection:GetAppearanceSourceIDs(visualID), has, visual.c, self.sourceToVisual, visualID)
    if type(currentFlags) == "table" then
        if currentFlags.collected ~= nil then visual.cc = currentFlags.collected end
        if currentFlags.usable ~= nil then visual.cu = currentFlags.usable end
    end
    Tally(self.categories[visual.c], visual, 1)
    local code = Pack(visualID, visual)
    if code then
        local _, position = FindPacked(self.packed, visualID)
        table.insert(self.packed, position, code)
        self.visuals[visualID] = nil
    end
    self.revision = self.revision + 1
    return previous, visual.s
end

-- Re-evaluates every temporarily owned appearance (trade / refund windows
-- end silently, or a REMOVED event may be missed). Returns the number of
-- appearances whose state changed.
function Index:RefreshTemporary()
    if self.state ~= "ready" then return 0 end
    local pending = {}
    for visualID, visual in pairs(self.visuals) do
        if visual.s == "temporary" then pending[#pending + 1] = visualID end
    end
    local changed = 0
    for _, visualID in ipairs(pending) do
        local previous, state = self:RefreshVisual(visualID)
        if previous ~= state then changed = changed + 1 end
    end
    return changed
end

-- Applies a native source add/remove. Returns a change record:
-- { sourceID, visualID, categoryID, previous, state, itemID, sourceType,
--   armorSubclass, conditional } (fields nil when unreadable).
function Index:ApplySourceChange(sourceID)
    Bind()
    local change = { sourceID = sourceID }
    local info = Collection:GetSourceInfo(sourceID)
    local visualID = (self.sourceToVisual and self.sourceToVisual[sourceID]) or (info and info.visualID)
    change.visualID = visualID
    if info then
        change.categoryID, change.itemID, change.sourceType = info.categoryID, info.itemID, info.sourceType
        if info.itemID then
            local class = Collection:GetItemClass(info.itemID)
            change.armorSubclass = class and class.classID == 4 and class.subclassID or nil
        end
    end
    if not visualID then return change end
    local flags = Collection:GetCurrentCharacterFlags(sourceID)
    change.previous, change.state = self:RefreshVisual(visualID, change.categoryID, flags)
    local visual = self:FindRecord(visualID)
    if visual then change.categoryID, change.hidden = change.categoryID or visual.c, visual.h or nil end
    change.sourceState = Collection:GetSourceState(sourceID)
    change.conditional = change.sourceState == Model.SOURCE.CONDITIONAL
    return change
end

-- Read API ---------------------------------------------------------------

function Index:IsReady() return self.state == "ready" end

-- { state, revision, done, total, mode, appearances, ms, builtAt, unknown,
--   failedCategories = { [categoryID] = reason }, build }
function Index:GetStatus()
    local status = { state = self.state, revision = self.revision, build = self.build,
        unavailableReason = self.unavailableReason }
    if self.job then status.done, status.total, status.mode = self.job.done, self.job.total, self.job.mode end
    if self.loadingLists then status.done, status.total = Collection:GetScanProgress() end
    if self.lastBuild then
        status.appearances, status.ms, status.builtAt = self.lastBuild.appearances, self.lastBuild.ms, self.lastBuild.at
        status.lastMode = self.lastBuild.mode
    end
    local unknown = 0
    for _, category in pairs(self.categories or {}) do unknown = unknown + category.unknown end
    status.unknown = unknown
    local failed = {}
    for categoryID, reason in pairs(self.failedCategories or {}) do failed[categoryID] = reason end
    status.failedCategories = failed
    return status
end

local function Expand(visualID, visual)
    return { visualID = visualID, categoryID = visual.c, state = visual.s, hidden = visual.h,
        sourceCount = visual.n, ownedSourceID = visual.o, itemID = visual.i, sourceType = visual.t,
        quality = visual.q, armorSubclass = visual.a,
        armorColumn = Catalog:IsArmorTyped(visual.c) and Catalog:GetArmorColumn(visual.a) or nil,
        group = Catalog:GetGroup(visual.c), kind = Catalog:GetKind(visual.c),
        currentCollected = visual.cc, currentUsable = visual.cu }
end

-- "owned" | "temporary" | "none" | "unknown"
function Index:GetVisualState(visualID)
    local visual = self.state == "ready" and self:FindRecord(visualID)
    return visual and visual.s or Addon.Model.VISUAL.UNKNOWN
end

function Index:GetVisual(visualID)
    Bind()
    local visual = self.state == "ready" and self:FindRecord(visualID)
    return visual and Expand(visualID, visual) or nil
end

-- Compact internal record of one appearance (or nil); in-addon use only,
-- callers must not mutate (same contract as ForEachVisual).
function Index:PeekVisual(visualID)
    return self.state == "ready" and self:FindRecord(visualID) or nil
end

-- Source → appearance. Owned / temporary appearances are mapped by the
-- build; any other source is read from the native source info once and kept
-- in a small cache (cleared when it reaches SOURCE_CACHE_LIMIT entries).
Index.SOURCE_CACHE_LIMIT = 512
function Index:GetVisualIDForSource(sourceID)
    local visualID = self.sourceToVisual and self.sourceToVisual[sourceID]
    if visualID then return visualID end
    if type(sourceID) ~= "number" then return nil end
    local cache = self.sourceCache
    if cache and cache[sourceID] then return cache[sourceID] end
    Bind()
    if not Collection then return nil end
    local info = Collection:GetSourceInfo(sourceID)
    visualID = info and info.visualID or nil
    if not visualID then return nil end
    if not cache or (self.sourceCacheSize or 0) >= self.SOURCE_CACHE_LIMIT then
        cache, self.sourceCacheSize = {}, 0
        self.sourceCache = cache
    end
    cache[sourceID], self.sourceCacheSize = visualID, self.sourceCacheSize + 1
    return visualID
end

-- Category totals copy: { id, listed, owned, temporary, unknown, hidden,
-- currentUsable } or nil, reason ("not-ready" | "unavailable" | "unlisted").
function Index:GetCategoryCounts(categoryID)
    if self.state ~= "ready" then return nil, "not-ready" end
    if self.failedCategories and self.failedCategories[categoryID] then return nil, "unavailable" end
    local category = self.categories[categoryID]
    if not category then return nil, "unlisted" end
    local copy = {}
    for key, value in pairs(category) do copy[key] = value end
    return copy
end

function Index:GetCategoryIDs()
    local ids = {}
    for categoryID in pairs(self.categories or {}) do ids[#ids + 1] = categoryID end
    table.sort(ids)
    return ids
end

-- Iterates every indexed appearance as compact internal records; for
-- in-addon aggregation only (Stats, CharacterUsage). Callers must not mutate
-- and must not keep a record past the callback (packed appearances share one
-- scratch record).
function Index:ForEachVisual(callback)
    if self.state ~= "ready" then return false end
    for visualID, visual in pairs(self.visuals) do callback(visualID, visual) end
    local scratch, packed = {}, self.packed or {}
    for index = 1, #packed do
        local record, visualID = Unpack(packed[index], scratch)
        callback(visualID, record)
    end
    return true
end

-- Owned (counted) appearances matching filter, as expanded copies sorted by
-- category then visualID. filter = { categoryID, group, armorColumn,
-- sourceType, includeTemporary }. Returns nil, "not-ready" before the build.
function Index:ListOwned(filter)
    Bind()
    if self.state ~= "ready" then return nil, "not-ready" end
    filter = filter or {}
    local list = {}
    for visualID, visual in pairs(self.visuals) do
        local counted = visual.s == "owned" or (filter.includeTemporary and visual.s == "temporary")
        if counted and not visual.h and (not filter.categoryID or visual.c == filter.categoryID)
            and (not filter.group or Catalog:GetGroup(visual.c) == filter.group)
            and (not filter.sourceType or visual.t == filter.sourceType)
            and (not filter.armorColumn or (Catalog:IsArmorTyped(visual.c) and Catalog:GetArmorColumn(visual.a) == filter.armorColumn)) then
            list[#list + 1] = Expand(visualID, visual)
        end
    end
    table.sort(list, function(left, right)
        if left.categoryID ~= right.categoryID then
            return Catalog:Get(left.categoryID).order < Catalog:Get(right.categoryID).order
        end
        return left.visualID < right.visualID
    end)
    return list
end

-- Item (ID or link) → state, details. state is a Model.STATE id; details =
-- { itemID, visualID, sourceID, visualState, sourceState, reason }.
-- Cache miss: evaluates only that appearance and stores it.
function Index:ResolveItem(itemRef)
    Bind()
    local appearance, reason = Collection:GetItemAppearance(itemRef)
    if not appearance then return Model.STATE.UNKNOWN, { reason = reason } end
    local details = { itemID = appearance.itemID, visualID = appearance.visualID, sourceID = appearance.sourceID }
    if not appearance.hasAppearance then return Model:Resolve({ hasAppearance = false }), details end
    local sourceState, why = Collection:GetSourceState(appearance.sourceID)
    details.sourceState, details.reason = sourceState, why
    local visualState = self:GetVisualState(appearance.visualID)
    if self.state == "ready" and not self:FindRecord(appearance.visualID) then
        local info = Collection:GetSourceInfo(appearance.sourceID)
        self:RefreshVisual(appearance.visualID, info and info.categoryID)
        visualState = self:GetVisualState(appearance.visualID)
    elseif self.state ~= "ready" then
        local owned = Collection:IsVisualOwnedExcept(appearance.visualID, appearance.sourceID)
        visualState = owned == true and Model.VISUAL.OWNED or owned == false and Model.VISUAL.NONE or Model.VISUAL.UNKNOWN
    end
    details.visualState = visualState
    return Model:Resolve({ hasAppearance = true, source = sourceState, visual = visualState }), details
end
