local _, Addon = ...
local Collection, Index, Journal, Store = Addon.Collection, Addon.Index, Addon.Journal, Addon.Store

Addon.VERSION = "0.2.2"
Addon.pendingSources = {}

function Addon:StartSession(reason)
    if self.sessionStarted then return end
    self.sessionStarted = true
    Index:Build(reason or "login")
end

-- Native list rebuilding is the fallback for collections with no usable
-- source signal. Keep it separate from the inexpensive per-source refresh.
function Addon:QueueFullScan()
    if Index.loadingLists or Index.building or self.fullScanPending then return end
    local now = self:Now()
    local last = Index.lastBuild and Index.lastBuild.at
    local delay = now and last and math.max(5, 60 - (now - last)) or 5
    self.fullScanPending = Collection:After(delay, function()
        self.fullScanPending = nil
        Index:Build("collection")
    end)
end

local function FlushSources(final)
    if not Index:IsReady() then return end
    local changed, unresolved = false, false
    for sourceID, event in pairs(Addon.pendingSources) do
        if Journal:ApplySourceSignal(sourceID, event) then
            Addon.pendingSources[sourceID], changed = nil, true
        elseif final then
            Addon.pendingSources[sourceID], unresolved = nil, true
        end
    end
    local refreshed = Index:RefreshTemporary()
    local reconciled = Journal:ReconcileTemporary()
    if changed or refreshed > 0 or reconciled > 0 then Addon:NotifyChanged("collection", true) end
    if unresolved then Addon:QueueFullScan() end
end

local function QueueSourceRefresh()
    if Addon.sourceRefreshPending then return end
    Addon.sourceRefreshPending = true
    Collection:After(1, function() FlushSources(false) end)
    Collection:After(5, function()
        Addon.sourceRefreshPending = nil
        FlushSources(true)
    end)
end

-- The first scan establishes the baseline. Later scans add newly observed
-- permanent visuals once; unreadable data cannot establish an acquisition.
local function SaveAccountSnapshot(hadBaseline, path)
    local previous, current, gains = {}, {}, {}
    for _, id in ipairs(Store:GetOwnedVisuals() or {}) do previous[id] = true end
    local covered = hadBaseline and Journal:GetCoveredVisuals()
    Index:ForEachVisual(function(visualID, visual)
        if visual.h or visual.s == "none" then return end
        current[visualID] = true
        if covered and visual.s == "owned" and not previous[visualID] and not covered[visualID] then
            gains[#gains + 1] = visualID
        end
    end)
    for id in pairs(previous) do
        if Index:GetVisualState(id) == "unknown" then current[id] = true end
    end
    table.sort(gains)
    for _, visualID in ipairs(gains) do
        local visual = Index:GetVisual(visualID)
        Journal:RecordAdded({
            sourceID = visual.ownedSourceID, visualID = visualID, categoryID = visual.categoryID,
            itemID = visual.itemID, sourceType = visual.sourceType, armorSubclass = visual.armorSubclass,
            via = path, detected = true,
        }, true)
    end
    local ids = {}
    for id in pairs(current) do ids[#ids + 1] = id end
    Store:SetOwnedVisuals(ids)
end

function Addon:OnIndexReady()
    local hadBaseline = Journal:GetBaseline() ~= nil
    local totals = self.Stats:GetTotals()
    Journal:EnsureBaseline(totals.total, Index.build, totals.unknown)
    FlushSources(true)
    SaveAccountSnapshot(hadBaseline, self.hasAccountSnapshot and "diff" or "login")
    self.hasAccountSnapshot = true
    self.CharacterUsage:RefreshCurrent()
    self:NotifyChanged("index")
end

function Addon:OnEvent(event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        self:StartSession("login")
    elseif event == "PLAYER_LEVEL_UP" then
        self:QueueFullScan()
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        local itemID, success = ...
        if Collection:OnItemData(itemID, success) then self:QueueItemLoaded(itemID) end
    elseif event == "TRANSMOG_COLLECTION_UPDATED" then
        local now, sweep = self:Now(), Collection.lastSweepReadAt
        if not sweep or not now or now - sweep >= 2 then self:QueueFullScan() end
    else
        local sourceID = ...
        if Store.ID(sourceID) then
            self.pendingSources[sourceID] = event == "TRANSMOG_COLLECTION_SOURCE_REMOVED" and "removed" or "added"
            QueueSourceRefresh()
        else
            self:QueueFullScan()
        end
    end
end

function Addon:StatusLines()
    local lines = { self:T("STATUS.HEADER", self.VERSION, self.Core.API_VERSION) }
    local status = Index:GetStatus()
    if status.state == "ready" then
        local totals = self.Stats:GetTotals()
        lines[#lines + 1] = self:T("STATUS.TOTALS", totals.total, totals.armor, totals.weapon)
        lines[#lines + 1] = self:T("STATUS.JOURNAL", Journal:GetCount(), self.Stats:GetGrowth().today)
    elseif status.state == "unavailable" then
        local reason = status.unavailableReason
        lines[#lines + 1] = self:T("STATUS.INDEX_UNAVAILABLE", reason == "api"
            and table.concat(Collection.missing, ", ") or tostring(reason))
    else
        lines[#lines + 1] = self.Pages:IndexStateText()
    end
    return lines
end

Addon:BindEntry()
