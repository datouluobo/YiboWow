local _, Addon = ...
local Collection, Index, Journal = Addon.Collection, Addon.Index, Addon.Journal

Addon.VERSION = "0.3.1"
Addon.pendingSources = {}

function Addon:StartSession(reason)
    if self.sessionStarted then return end
    self.sessionStarted = true
    Index:Build(reason)
end

function Addon:RefreshCollection()
    local updated = false
    for sourceID, event in pairs(self.pendingSources) do
        if Journal:ApplySourceSignal(sourceID, event) then
            self.pendingSources[sourceID] = nil
            updated = true
        end
    end
    local visuals = Index:RefreshTemporary()
    local entries = Journal:ReconcileTemporary(true)
    if updated or visuals > 0 or entries > 0 then self:NotifyChanged("collection", true) end
end

function Addon:ScheduleCollectionRefresh()
    if not Index:IsReady() or self.refreshPending then return end
    self.refreshPending = true
    Collection:After(1, function() Addon:RefreshCollection() end)
    Collection:After(5, function()
        Addon.refreshPending = nil
        Addon:RefreshCollection()
        -- Keep unresolved signals until a later collection update or manual rebuild.
    end)
end

function Addon:OnIndexReady()
    local totals = self.Stats:GetTotals()
    if totals.ready then Journal:EnsureBaseline(totals.total, Index.build, totals.unknown) end
    self:RefreshCollection()
    self.CharacterUsage:RefreshCurrent()
    self:NotifyChanged("index")
end

function Addon:OnEvent(event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        self:StartSession("login")
    elseif event == "PLAYER_LEVEL_UP" then
        if self.sessionStarted then Index:Build("level-up") end
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        local itemID, success = ...
        if Collection:OnItemData(itemID, success) then self:QueueItemLoaded(itemID) end
    else
        if event == "TRANSMOG_COLLECTION_SOURCE_ADDED" or event == "TRANSMOG_COLLECTION_SOURCE_REMOVED" then
            local sourceID = ...
            if self.Store.ID(sourceID) then
                self.pendingSources[sourceID] = event == "TRANSMOG_COLLECTION_SOURCE_ADDED" and "added" or "removed"
            end
        end
        self:ScheduleCollectionRefresh()
    end
end

function Addon:StatusLines()
    local lines = { self:T("STATUS.HEADER", self.VERSION, self.Core.API_VERSION) }
    local status = Index:GetStatus()
    if status.state == "ready" then
        local totals = self.Stats:GetTotals()
        lines[#lines + 1] = self:T("STATUS.TOTALS", totals.total, totals.armor, totals.weapon)
        if totals.temporary > 0 or totals.unknown > 0 then
            lines[#lines + 1] = self:T("STATUS.UNCERTAIN", totals.temporary, totals.unknown)
        end
        local growth = self.Stats:GetGrowth()
        lines[#lines + 1] = self:T("STATUS.JOURNAL", Journal:GetCount(), growth.today, growth.week)
    elseif status.state == "building" then
        lines[#lines + 1] = self:T("STATUS.INDEX_BUILDING", status.done, status.total)
    elseif status.state == "unavailable" then
        lines[#lines + 1] = self:T("STATUS.INDEX_UNAVAILABLE", table.concat(Collection.missing, ", "))
    else
        lines[#lines + 1] = self:T("STATUS.INDEX_IDLE")
    end
    return lines
end

Addon:BindEntry()
