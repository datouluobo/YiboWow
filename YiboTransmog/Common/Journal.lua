local _, Addon = ...

-- Acquisition journal. TRANSMOG_COLLECTION_SOURCE_ADDED, the native
-- collection chat line or the owned-snapshot diff (Bootstrap) appends a
-- derived record; SOURCE_REMOVED revokes the latest live record of that source (a
-- refund/trade is an undo, never a negative day). Everything owned before the
-- first index build counts as "collected before install" (baseline): one
-- bucket with a count and the install stamp, never per-item dates. Native
-- state stays authoritative; the journal is history only.
--
-- newAppearance invariant: among the live permanent entries of one visual at
-- most one carries newAppearance = true. Revoking it hands the flag to the
-- next permanent entry of that visual while the appearance is still owned;
-- a temporary entry that turns permanent drops the flag when another entry
-- already holds it.
local Journal = {}
Addon.Journal = Journal

Journal.revision = 0

local function DB() return Addon.Store:GetJournal() end
local function Touch() Journal.revision = Journal.revision + 1 end

function Journal:IsReady() return DB() ~= nil end
function Journal:GetRevision() return self.revision end

-- Called once the index is ready: freezes the pre-install baseline the first
-- time only. nextID marks the first entry recorded after the baseline, so
-- entries recorded while the first build was running are not counted twice.
function Journal:EnsureBaseline(ownedAppearances, build, unknown)
    local journal = DB()
    if not journal or journal.baseline then return false end
    local now = Addon:Now()
    if not now or type(ownedAppearances) ~= "number" then return false end
    journal.baseline = { at = now, appearances = ownedAppearances, build = build, nextID = journal.nextID,
        unknown = (type(unknown) == "number" and unknown > 0) and unknown or nil }
    Touch()
    return true
end

local function FindLive(journal, sourceID)
    for index = #journal.entries, 1, -1 do
        if journal.entries[index].sourceID == sourceID then return index end
    end
    return nil
end

-- Rollup: only the newest Store.MAX_JOURNAL entries stay detailed. Trimming
-- drops whole local days (every entry of the oldest trimmed day goes at
-- once), so a day is either rolled up or detailed and the per-day totals in
-- journal.daily[dayStart] = { n, s } are exact: n = permanent new
-- appearances, s = permanent sources (the Stats semantics; temporary entries
-- are dropped). Beyond Store.MAX_DAILY_DAYS days the oldest days fold into
-- journal.older = { n, s }. journal.trimmedDated counts trimmed new
-- appearances recorded before the baseline cut (GetPreInstall subtracts
-- them, as it does for the live ones). A rolled-up entry can no longer be
-- revoked by SOURCE_REMOVED.
local function RollDay(journal, day, n, s)
    local daily = journal.daily
    if not daily then daily = {}; journal.daily = daily end
    local bucket = daily[day]
    if bucket then
        bucket.n, bucket.s = bucket.n + n, bucket.s + s
        return
    end
    daily[day] = { n = n, s = s }
    local days, oldest = 0, nil
    for key in pairs(daily) do
        days = days + 1
        if not oldest or key < oldest then oldest = key end
    end
    while days > Addon.Store.MAX_DAILY_DAYS do
        local folded = daily[oldest]
        local older = journal.older or { n = 0, s = 0 }
        older.n, older.s = older.n + folded.n, older.s + folded.s
        journal.older, daily[oldest] = older, nil
        days, oldest = days - 1, nil
        for key in pairs(daily) do if not oldest or key < oldest then oldest = key end end
    end
end

local function Trim(journal)
    local entries = journal.entries
    local overflow = #entries - Addon.Store.MAX_JOURNAL
    if overflow <= 0 then return false end
    local DayStart = Addon.Stats.DayStart
    -- Latest day among the entries that must go; every entry on or before
    -- it is rolled up (entries are appended roughly in time order).
    local cut
    for index = 1, overflow do
        local day = DayStart(entries[index].at)
        if not cut or day > cut then cut = day end
    end
    -- Entries before the baseline cut (IsAfterBaseline false). Without a
    -- baseline yet, every entry predates the future cut (nextID).
    local baseline = journal.baseline
    local function BeforeCut(entry)
        if not baseline then return true end
        return baseline.nextID ~= nil and entry.id < baseline.nextID
    end
    local cutEnd = DayStart(cut, 1)
    local totals, kept = {}, 0
    for index = 1, #entries do
        local entry = entries[index]
        if entry.at < cutEnd then
            if not entry.temporary then
                local day = DayStart(entry.at)
                local bucket = totals[day] or { n = 0, s = 0 }
                totals[day] = bucket
                bucket.s = bucket.s + 1
                if entry.newAppearance == true then
                    bucket.n = bucket.n + 1
                    if BeforeCut(entry) then journal.trimmedDated = (journal.trimmedDated or 0) + 1 end
                end
            end
        else
            kept = kept + 1
            entries[kept] = entry
        end
    end
    for index = #entries, kept + 1, -1 do entries[index] = nil end
    for day, bucket in pairs(totals) do RollDay(journal, day, bucket.n, bucket.s) end
    return true
end

-- Brings a loaded save in line with the current caps: trims an oversized
-- entry list (saves from before 0.1.5 kept up to 20000) and drops the legacy
-- `trimmed` counter, which carried no dates. Returns true when changed.
function Journal:Compact()
    local journal = DB()
    if not journal then return false end
    local changed = journal.trimmed ~= nil
    journal.trimmed = nil
    if Trim(journal) then changed = true end
    if changed then Touch() end
    return changed
end

-- Live permanent entry of visualID that holds newAppearance, if any.
local function NewHolder(journal, visualID, except)
    for _, entry in ipairs(journal.entries) do
        if entry ~= except and entry.visualID == visualID and not entry.temporary and entry.newAppearance == true then
            return entry
        end
    end
    return nil
end

-- change: Index:ApplySourceChange result. newAppearance: true / false / nil.
-- Returns the stored entry copy, or nil, reason.
function Journal:RecordAdded(change, newAppearance)
    local journal = DB()
    if not journal then return nil, "not-ready" end
    if type(change) ~= "table" or not Addon.Store.ID(change.sourceID) then return nil, "invalid" end
    if FindLive(journal, change.sourceID) then return nil, "duplicate" end
    local now = Addon:Now()
    if not now then return nil, "time" end
    local core = Addon.Core
    local characterID = core and core.Characters and core.Characters:GetCurrentID() or nil
    local temporary = change.conditional == true
    if newAppearance == true and change.visualID and NewHolder(journal, change.visualID) then newAppearance = false end
    local entry = {
        id = journal.nextID, sourceID = change.sourceID, visualID = change.visualID,
        categoryID = change.categoryID, itemID = change.itemID,
        sourceType = Addon.Catalog:ResolveSourceType(change.sourceType, change.itemID),
        armorSubclass = change.armorSubclass, at = now,
        characterID = type(characterID) == "string" and characterID or nil,
        newAppearance = newAppearance, temporary = temporary or nil,
        detected = change.detected == true or nil,
        via = type(change.via) == "string" and change.via or nil,
    }
    if not Addon.Store:ValidEntry(entry) then return nil, "invalid" end
    -- A permanent new appearance supersedes pending temporary claims on it.
    if not temporary and newAppearance == true and change.visualID then
        for _, other in ipairs(journal.entries) do
            if other.visualID == change.visualID and other.temporary and other.newAppearance == true then
                other.newAppearance = false
            end
        end
    end
    journal.nextID = journal.nextID + 1
    journal.entries[#journal.entries + 1] = entry
    Trim(journal)
    Touch()
    return Addon.Store:Copy(entry)
end

-- Revokes the latest record of a removed source. visualStillOwned: whether
-- the appearance is still permanently owned after the removal (Index state);
-- when true and the revoked entry was the new-appearance holder, the flag
-- moves to the next live permanent entry of the same visual.
-- Returns true when one was removed.
function Journal:RecordRemoved(sourceID, visualStillOwned)
    local journal = DB()
    if not journal then return false end
    local index = FindLive(journal, sourceID)
    if not index then return false end
    local removed = table.remove(journal.entries, index)
    if removed.newAppearance == true and visualStillOwned and removed.visualID then
        for _, entry in ipairs(journal.entries) do
            if entry.visualID == removed.visualID and not entry.temporary and entry.at >= removed.at then
                entry.newAppearance = true
                break
            end
        end
    end
    Touch()
    return true
end

-- Apply a native source signal only after the collection API confirms it.
function Journal:ApplySourceSignal(sourceID, event)
    local collection, index = Addon.Collection, Addon.Index
    local source = Addon.Model.SOURCE
    local state = collection:GetSourceState(sourceID)
    if event == "removed" then
        if state ~= source.NONE then return false end
        local change = index:ApplySourceChange(sourceID)
        if change.sourceState ~= source.NONE then return false end
        self:RecordRemoved(sourceID, change.state == "owned")
    else
        if state ~= source.PERMANENT and state ~= source.CONDITIONAL then return false end
        local change = index:ApplySourceChange(sourceID)
        if not change.visualID or change.sourceState ~= state then return false end
        local newAppearance
        if change.hidden then newAppearance = false
        elseif change.previous == "none" or change.previous == "temporary" then newAppearance = true
        elseif change.previous == "owned" then newAppearance = false
        else
            local other = collection:IsVisualOwnedExcept(change.visualID, sourceID)
            if other ~= nil then newAppearance = not other end
        end
        change.via = "event"
        self:RecordAdded(change, newAppearance)
    end
    return true
end

-- Temporary (trade/refund window) entries become permanent silently; this
-- re-reads their native state. Returns the number of changed entries.
-- Entries whose source is no longer owned are revoked (missed REMOVED event).
function Journal:ReconcileTemporary(requireRemovalEvent)
    local journal = DB()
    if not journal then return 0 end
    local Collection, SOURCE = Addon.Collection, Addon.Model.SOURCE
    local changed = 0
    for index = #journal.entries, 1, -1 do
        local entry = journal.entries[index]
        if entry.temporary then
            local state = Collection:GetSourceState(entry.sourceID)
            if state == SOURCE.PERMANENT then
                entry.temporary = nil
                if entry.newAppearance == true and entry.visualID and NewHolder(journal, entry.visualID, entry) then
                    entry.newAppearance = false
                end
                changed = changed + 1
            elseif state == SOURCE.NONE and not requireRemovalEvent then
                table.remove(journal.entries, index); changed = changed + 1
            end
        end
    end
    if changed > 0 then Touch() end
    return changed
end

function Journal:RemoveCharacter(characterID)
    local journal = DB()
    if not journal then return false end
    local touched = false
    for _, entry in ipairs(journal.entries) do
        if entry.characterID == characterID then entry.characterID = nil; touched = true end
    end
    if touched then Touch() end
    return touched
end

function Journal:RenameCharacter(oldID, newID)
    local journal = DB()
    if not journal or type(newID) ~= "string" then return false end
    local touched = false
    for _, entry in ipairs(journal.entries) do
        if entry.characterID == oldID then entry.characterID = newID; touched = true end
    end
    if touched then Touch() end
    return touched
end

function Journal:HasCharacter(characterID)
    local journal = DB()
    if not journal then return false end
    for _, entry in ipairs(journal.entries) do
        if entry.characterID == characterID then return true end
    end
    return false
end

-- Read API ---------------------------------------------------------------

-- Copy of the baseline { at, appearances, build, nextID, unknown } or nil
-- before the first index build.
function Journal:GetBaseline()
    local journal = DB()
    return journal and journal.baseline and Addon.Store:Copy(journal.baseline) or nil
end

-- "Collected before install" bucket for the log page:
-- { appearances, installedAt, unknown } or nil before the first build.
-- appearances excludes the new appearances journaled while the first build
-- ran (they have real dates). The bucket never carries per-item dates.
function Journal:GetPreInstall()
    local journal = DB()
    local baseline = journal and journal.baseline
    if not baseline then return nil end
    local dated = journal.trimmedDated or 0
    if baseline.nextID then
        for _, entry in ipairs(journal.entries) do
            if entry.id < baseline.nextID and entry.newAppearance == true and not entry.temporary then dated = dated + 1 end
        end
    end
    return { appearances = math.max(0, baseline.appearances - dated), installedAt = baseline.at,
        unknown = baseline.unknown }
end

-- Whether an entry belongs to the post-install journal (not already inside
-- the baseline count).
function Journal:IsAfterBaseline(entry)
    local journal = DB()
    local baseline = journal and journal.baseline
    return not (baseline and baseline.nextID and entry.id < baseline.nextID)
end

-- Set of visual IDs that already have a live entry (through the entry's
-- visualID, or its source's visual in the index when the ID was unreadable).
-- The snapshot diff skips these so one acquisition is never recorded twice.
function Journal:GetCoveredVisuals()
    local covered = {}
    local journal = DB()
    if not journal then return covered end
    for _, entry in ipairs(journal.entries) do
        local visualID = entry.visualID or Addon.Index:GetVisualIDForSource(entry.sourceID)
        if visualID then covered[visualID] = true end
    end
    return covered
end

function Journal:GetCount()
    local journal = DB()
    return journal and #journal.entries or 0
end

-- Newest-first entry copies. options = { limit, offset, since, until,
-- newOnly, includeTemporary, categoryID, sourceType, characterID }.
-- Entry: { id, sourceID, visualID, categoryID, itemID, sourceType,
-- armorSubclass, at, characterID, newAppearance, temporary, detected, via }.
-- detected = true: noticed at session start, `at` is the detection time.
-- via: write path ("event" | "diff" | "login" | "chat"; nil before 0.1.2).
function Journal:List(options)
    local journal = DB()
    if not journal then return {} end
    options = options or {}
    local result, skipped = {}, 0
    local offset, limit = options.offset or 0, options.limit or math.huge
    for index = #journal.entries, 1, -1 do
        local entry = journal.entries[index]
        local sourceType = Addon.Catalog:ResolveSourceType(entry.sourceType, entry.itemID)
        if (not options.since or entry.at >= options.since) and (not options["until"] or entry.at < options["until"])
            and (not options.newOnly or entry.newAppearance == true)
            and (options.includeTemporary or not entry.temporary)
            and (not options.categoryID or entry.categoryID == options.categoryID)
            and (not options.sourceType or sourceType == options.sourceType)
            and (not options.characterID or entry.characterID == options.characterID) then
            if skipped < offset then skipped = skipped + 1
            else
                -- Shallow row copy (entries are flat): read-only for callers.
                local copy = {}
                for field, value in pairs(entry) do copy[field] = value end
                copy.sourceType = sourceType
                result[#result + 1] = copy
                if #result >= limit then break end
            end
        end
    end
    return result
end

-- Earliest live permanent entry per visual: { [visualID] = { at, sourceType,
-- characterID, itemID } }. Visuals owned before install have no entry (the
-- page shows them as 「安装前已收集」). Memoized per journal revision.
function Journal:GetFirstAcquisitions()
    if self.firstCache and self.firstRevision == self.revision then return self.firstCache end
    local first = {}
    self:ForEach(function(entry)
        if entry.temporary or not entry.visualID then return end
        local seen = first[entry.visualID]
        if not seen or entry.at < seen.at then
            first[entry.visualID] = { at = entry.at, characterID = entry.characterID,
                sourceType = Addon.Catalog:ResolveSourceType(entry.sourceType, entry.itemID),
                itemID = entry.itemID }
        end
    end)
    self.firstCache, self.firstRevision = first, self.revision
    return first
end

-- Internal iteration for Stats (no copies). Callers must not mutate.
function Journal:ForEach(callback)
    local journal = DB()
    if not journal then return end
    for _, entry in ipairs(journal.entries) do callback(entry) end
end

-- Rolled-up days for Stats: callback(dayStart, n, s) per kept day (any
-- order). Disjoint from the detailed entries, so Stats adds both.
function Journal:ForEachDay(callback)
    local journal = DB()
    if not journal or not journal.daily then return end
    for day, bucket in pairs(journal.daily) do callback(day, bucket.n, bucket.s) end
end

-- Totals folded out of the daily rollup: n, s (0, 0 when none).
function Journal:GetOlder()
    local journal = DB()
    local older = journal and journal.older
    if not older then return 0, 0 end
    return older.n, older.s
end

-- Rolled-up new appearances recorded after the baseline cut (for the
-- unanchored cumulative: baseline + journal).
function Journal:GetRolledNewAfterBaseline()
    local journal = DB()
    if not journal then return 0 end
    local total = journal.older and journal.older.n or 0
    for _, bucket in pairs(journal.daily or {}) do total = total + bucket.n end
    return math.max(0, total - (journal.trimmedDated or 0))
end

-- Oldest rolled-up day kept in journal.daily, or nil.
function Journal:GetOldestDay()
    local journal = DB()
    local oldest
    for day in pairs(journal and journal.daily or {}) do if not oldest or day < oldest then oldest = day end end
    return oldest
end
