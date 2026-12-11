local _, Addon = ...

-- Forever entry point: target identity → Core readiness/API/capabilities →
-- store → registration → events. Initialize() is idempotent; ADDON_LOADED and
-- CORE_READY may both call it. Nothing is written before every check passes.
local Collection = Addon.Collection

-- Minimum Core: API15 (target-features:1 and charts:1 are API15 capabilities).
-- The account page (Common/Pages) needs the account-view family, charts:1
-- for every overview chart, basic-input for the name search and
-- character-display-name for journal / character rows.
Addon.CORE_CAPABILITIES = {
    localization = 1,                    -- Locale:Get / Register (owner YiboTransmog)
    characters = 1,                      -- Characters:GetCurrentID / GetCurrent / Get
    ["character-identity"] = 2,          -- GUID IDs, CHARACTER_ID_CHANGED
    ["character-name-format"] = 1,
    ["character-display-name"] = 1,      -- Characters:DisplayName / GetDisplayColor
    ["character-cleanup"] = 2,           -- CharacterCleanup:RegisterOwner
    events = 1,                          -- Events:Register (CORE_READY, CHARACTER_ID_CHANGED)
    ["target-features"] = 1,             -- Target:Has("transmog")
    ["account-view"] = 2,                -- RegisterPage / NotifyPageChanged / Toggle
    ["account-entry"] = 2,               -- RegisterBusinessEntry
    ["account-character-admission"] = 1, -- HasCharacterSnapshot (realm scope)
    ["account-surface-realm-scope"] = 1,
    ["basic-input"] = 1,                 -- CreateInput (collection name search)
    ["pixel-line"] = 1,                  -- ApplyPixelBackdrop
    charts = 1,                          -- CreateChart* + RegisterChartCategory
}

local REQUIRED_METHODS = {
    { "core", "RegisterAddon", "CheckAPIVersion", "IsInitialized", "HasCapability" },
    { "Locale", "Get", "Register" },
    { "Characters", "GetCurrentID", "GetCurrent", "Get", "DisplayName", "GetDisplayColor" },
    { "CharacterCleanup", "RegisterOwner" },
    { "Events", "Register" },
    { "Target", "Has" },
    { "Defaults", "Copy" },
    { "AccountView", "RegisterPage", "NotifyPageChanged", "Toggle" },
    { "Entry", "RegisterBusinessEntry" },
    { "UITheme", "CreateText", "CreateButton", "CreateDropdown", "CreateInput", "CreateScrollFrame",
        "CreateBusinessTabs", "ApplyPixelBackdrop", "MeasureText", "GetDataRowColor",
        "RegisterChartCategory", "CreateChartKPI", "CreateChartSparkline", "CreateChartBarList",
        "CreateChartColumnLine", "CreateChartComposition", "CreateChartHeatmap" },
}

local function Diagnostic(message)
    if Addon.reportedFailure == message then return end
    Addon.reportedFailure = message
    Addon:Print(message)
end

-- Returns true or false, reasonKey.
function Addon:CheckCore(core)
    if type(core) ~= "table" or type(core.IsInitialized) ~= "function" or not core:IsInitialized() then
        return false, "BOOT.CORE_NOT_READY"
    end
    if type(core.CheckAPIVersion) ~= "function" or not core:CheckAPIVersion(self.REQUIRED_CORE_API)
        or type(core.HasCapability) ~= "function" then return false, "BOOT.CORE_REQUIRED" end
    for capability, version in pairs(self.CORE_CAPABILITIES) do
        if not core:HasCapability(capability, version) then return false, "BOOT.CORE_REQUIRED" end
    end
    for _, group in ipairs(REQUIRED_METHODS) do
        local object = group[1] == "core" and core or core[group[1]]
        for index = 2, #group do
            if type(object) ~= "table" or type(object[group[index]]) ~= "function" then return false, "BOOT.CORE_REQUIRED" end
        end
    end
    if not core.Target:Has("transmog") then return false, "BOOT.TARGET_NO_TRANSMOG" end
    return true
end

function Addon:Initialize()
    if self.initialized then return true end
    if not self.Target:IsClient() then
        Diagnostic(self:HasText() and self:T("BOOT.WRONG_CLIENT") or "This YiboTransmog manifest requires the Forever client.")
        return false
    end
    local core = _G.YiboCore
    local ok, reasonKey = self:CheckCore(core)
    if not ok then
        if reasonKey == "BOOT.CORE_NOT_READY" then return false end -- CORE_READY retries
        Diagnostic(self:HasText() and self:T(reasonKey, self.REQUIRED_CORE_API)
            or "YiboTransmog requires YiboCore API 15 with localization and character identity.")
        return false
    end
    self.Core = core
    local stored, why = self.Store:Initialize()
    if not stored then self.Core = nil; Diagnostic(self:T("BOOT.STORE_MISMATCH", tostring(why))); return false end
    -- Older saves: trim to the current journal cap, drop the legacy counter.
    self.Journal:Compact()
    -- Each registration runs once even when a later step failed and
    -- Initialize is retried by the next ADDON_LOADED / CORE_READY / login.
    self.registeredSteps = self.registeredSteps or {}
    local steps = self.registeredSteps
    if not steps.addon then
        local registered, err = core:RegisterAddon(self.NAME, { version = self.VERSION, requiredAPI = self.REQUIRED_CORE_API })
        if not registered then Diagnostic(tostring(err)); return false end
        steps.addon = true
    end
    if not steps.cleanup then
        local registered, err = core.CharacterCleanup:RegisterOwner(self.NAME, {
            Inspect = function(character)
                local id = character and character.id
                return { hasData = Addon.CharacterUsage:Has(id) or Addon.Journal:HasCharacter(id), label = Addon:T("CACHE.LABEL") }
            end,
            Delete = function(character)
                Addon.CharacterUsage:Delete(character.id)
                Addon.Journal:RemoveCharacter(character.id)
                Addon:NotifyChanged("character-deleted")
                return true
            end,
        })
        if not registered then Diagnostic(tostring(err)); return false end
        steps.cleanup = true
    end
    if not steps.identity then
        core.Events:Register("CHARACTER_ID_CHANGED", self, self.OnCharacterIDChanged)
        steps.identity = true
    end
    if not steps.page then
        -- Page and entry register once; a failed entry is retried on the next
        -- Initialize without registering the page again (Pages:Register).
        local registered, err = self.Pages:Register()
        if not registered then Diagnostic(self:T("BOOT.PAGE_REGISTER", tostring(err))); return false end
        steps.page = true
    end
    Collection:Probe()
    self.initialized = true
    self.unsupportedEvents = {}
    for _, event in ipairs(Collection.EVENTS) do self:RegisterNative(event) end
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "BAG_UPDATE_DELAYED", "QUEST_TURNED_IN",
        "LOOT_CLOSED", "CHAT_MSG_LOOT" }) do self:RegisterNative(event) end
    if type(IsLoggedIn) == "function" and IsLoggedIn() then self:StartSession("login") end
    return true
end

-- Core promoted a fallback character ID to the GUID: move usage rows and
-- journal attribution to the new ID.
function Addon.OnCharacterIDChanged(_, oldID, newID)
    local usage = Addon.CharacterUsage:Rename(oldID, newID)
    local journal = Addon.Journal:RenameCharacter(oldID, newID)
    if usage or journal then Addon:NotifyChanged("character-renamed") end
end

function Addon:RegisterNative(event)
    local ok, reason = pcall(self.Frame.RegisterEvent, self.Frame, event)
    if not ok then self.unsupportedEvents[event] = tostring(reason) end
end

-- First world entry builds the index; later entries do nothing (reloads run
-- Initialize again from scratch, so the session starts there).
function Addon:StartSession(reason)
    if self.sessionStarted then return end
    self.sessionStarted = true
    self.Index:Build(reason)
end

-- Called after every index build.
function Addon:OnIndexReady()
    local hadBaseline = self.Journal:GetBaseline() ~= nil
    local totals = self.Stats:GetTotals()
    if totals.ready then self.Journal:EnsureBaseline(totals.total, self.Index.build, totals.unknown) end
    self.Journal:ReconcileTemporary()
    local recorded = self:DiffOwnedSnapshot(hadBaseline)
    self.CharacterUsage:RefreshCurrent()
    if recorded > 0 then self.Messages:Fire(self.MESSAGE.JOURNAL_CHANGED, { count = self.Journal:GetCount() }) end
    self:NotifyChanged("index")
end

-- Diagnostics for /ytm status: native events seen and journal writes by path.
Addon.diagnostics = { sourceAdded = 0, updated = 0, chatLines = 0,
    recorded = { event = 0, diff = 0, login = 0, chat = 0 } }

-- Visuals journaled this session by any path (the chat path skips them), and
-- visuals journaled by the diff / chat paths whose late SOURCE_ADDED is a
-- duplicate (consumed by the first such event).
-- Bound: both are dedupe hints that must outlive the +15 s refresh burst (a
-- late SOURCE_ADDED or a repeated chat line can come minutes later), so
-- they are not cleared per burst. Instead at most SESSION_VISUALS_CAP
-- marks are kept: past that both maps restart empty. Losing a hint costs at
-- most one extra row for an acquisition recorded thousands of rows earlier;
-- the same-source duplicate check in Journal:RecordAdded still applies.
Addon.SESSION_VISUALS_CAP = 4096
Addon.sessionVisuals, Addon.lateVisuals, Addon.sessionMarks = {}, {}, 0
function Addon:MarkRecorded(visualID, late)
    if not visualID then return end
    if self.sessionMarks >= self.SESSION_VISUALS_CAP then
        self.sessionVisuals, self.lateVisuals, self.sessionMarks = {}, {}, 0
    end
    self.sessionMarks = self.sessionMarks + 1
    self.sessionVisuals[visualID] = true
    if late then self.lateVisuals[visualID] = true end
end

function Addon:NoteRecord(path, entry, reason)
    local diagnostics = self.diagnostics
    if entry then diagnostics.recorded[path] = diagnostics.recorded[path] + 1
    else diagnostics.lastReject = path .. ":" .. tostring(reason) end
end

-- Owned-snapshot diff. SOURCE_ADDED is not delivered on every build (none on
-- 1.60.1.71346), so after each index build the set of owned / temporary
-- appearances is compared with the previous one: the first build of a
-- session compares with the set saved by the last session ("login", entries
-- flagged detected = true: the stamp is when the addon noticed), later
-- builds with this session's snapshot ("diff"). Appearances that already have
-- a live journal entry (any path) are skipped; hidden visuals are never part
-- of the set. Unreadable ("unknown") visuals are kept in the set as possibly
-- owned, so an unknown → owned flicker is never a new acquisition. The
-- first-ever build only freezes the baseline. Returns entries recorded.
local SNAPSHOT_STATES = { owned = true, temporary = true, unknown = true }
function Addon:DiffOwnedSnapshot(hadBaseline)
    local Index, Store = self.Index, self.Store
    if not Index:IsReady() or not Store:IsReady() then return 0 end
    local current = {}
    Index:ForEachVisual(function(visualID, visual)
        if not visual.h and SNAPSHOT_STATES[visual.s] then current[visualID] = visual.s end
    end)
    local previous, path = self.ownedSnapshot, "diff"
    if not previous then
        path = "login"
        local saved = Store:GetOwnedVisuals()
        -- First-ever build (baseline just frozen) or a 0.1.0 save without the
        -- list: nothing to compare with; dates are never fabricated.
        if hadBaseline and saved then
            previous = {}
            for _, visualID in ipairs(saved) do previous[visualID] = "owned" end
        end
    end
    local recorded = 0
    if previous then
        local covered = self.Journal:GetCoveredVisuals()
        local pending = {}
        for visualID, state in pairs(current) do
            if self:IsSnapshotGain(previous[visualID], state, covered[visualID]) then pending[#pending + 1] = visualID end
        end
        recorded = self:RecordSnapshotGains(pending, previous, path)
        -- Keep visuals whose state is unreadable now (not known to be gone).
        for visualID, state in pairs(previous) do
            if current[visualID] == nil and Index:GetVisualState(visualID) ~= "none" then current[visualID] = state end
        end
    end
    self.ownedSnapshot = current
    self:SaveOwnedSnapshot()
    return recorded
end

-- Snapshot rule shared by the full and targeted diffs: a visual is a new
-- acquisition when it is readable now, was neither owned nor unreadable
-- before, and has no live journal entry.
function Addon:IsSnapshotGain(before, state, covered)
    return state ~= nil and state ~= "unknown" and before ~= state and before ~= "owned" and before ~= "unknown"
        and not covered
end

-- Journals the gained visuals (sorted for a stable order). Returns entries recorded.
function Addon:RecordSnapshotGains(pending, previous, path)
    local recorded = 0
    table.sort(pending)
    for _, visualID in ipairs(pending) do
        local visual = self.Index:GetVisual(visualID)
        if visual and visual.ownedSourceID then
            local change = { sourceID = visual.ownedSourceID, visualID = visualID, categoryID = visual.categoryID,
                itemID = visual.itemID, sourceType = visual.sourceType, armorSubclass = visual.armorSubclass,
                conditional = visual.state == "temporary", detected = path == "login" or nil, via = path }
            local entry, reason = self.Journal:RecordAdded(change, previous[visualID] ~= "owned")
            self:NoteRecord(path, entry, reason)
            if entry then
                recorded = recorded + 1
                self:MarkRecorded(visualID, true)
            end
        end
    end
    return recorded
end

-- Saves the session snapshot as the owned-visual list, only when the set
-- differs from the saved one (same count and every saved ID still in the
-- snapshot = same set), so an unchanged pass allocates nothing and the
-- saved table is never replaced. Returns true when rewritten.
function Addon:SaveOwnedSnapshot()
    local snapshot, saved = self.ownedSnapshot, self.Store:GetOwnedVisuals()
    if saved then
        local count = 0
        for _ in pairs(snapshot) do count = count + 1 end
        -- Past the store cap only the lowest IDs are saved (Store:SetOwnedVisuals).
        if math.min(count, self.Store.MAX_OWNED_VISUALS) == #saved then
            local same = true
            for index = 1, count do
                if snapshot[saved[index]] == nil then same = false; break end
            end
            if same then return false end
        end
    end
    local ids = {}
    for visualID in pairs(snapshot) do ids[#ids + 1] = visualID end
    return self.Store:SetOwnedVisuals(ids)
end

-- Targeted variant of DiffOwnedSnapshot over onlyVisuals (list of visual
-- IDs) with the same semantics: only those entries of this session's
-- snapshot are compared and updated (an unreadable visual keeps its previous
-- state; one that reads "none" leaves the set). Needs the snapshot of a full
-- build (it never runs the login comparison). Returns entries recorded.
function Addon:DiffOwnedVisuals(onlyVisuals)
    local Index = self.Index
    local snapshot = self.ownedSnapshot
    if not snapshot or not Index:IsReady() or not self.Store:IsReady() then return 0 end
    local covered = self.Journal:GetCoveredVisuals()
    local pending, previous, changed = {}, {}, false
    for _, visualID in ipairs(onlyVisuals) do
        local visual = Index:PeekVisual(visualID)
        local state = visual and not visual.h and SNAPSHOT_STATES[visual.s] and visual.s or nil
        local before = snapshot[visualID]
        previous[visualID] = before
        if self:IsSnapshotGain(before, state, covered[visualID]) then pending[#pending + 1] = visualID end
        if state and state ~= before then
            snapshot[visualID], changed = state, true
        elseif not state and before and Index:GetVisualState(visualID) == "none" then
            snapshot[visualID], changed = nil, true
        end
    end
    local recorded = self:RecordSnapshotGains(pending, previous, "diff")
    if changed then self:SaveOwnedSnapshot() end
    return recorded
end

-- Targeted refresh ---------------------------------------------------------
-- Loot / bag / quest / collection events no longer rebuild the index. The
-- first event of a burst schedules one pass at each of REFRESH_DELAYS
-- seconds; later events in the window only add candidates. A pass
-- re-evaluates (Index:RefreshVisual) the candidate visuals — items from loot
-- lines, quest rewards and collection lines, resolved through the adapter —
-- plus every visual in the temporary / unknown state, then runs the snapshot
-- diff over those visuals only. Candidates owned after a pass are dropped;
-- the set (at most CANDIDATE_CAP items) is cleared after the burst's last pass.
-- A full rebuild remains the fallback: when TRANSMOG_COLLECTION_UPDATED
-- arrived and no targeted pass found a change for FALLBACK_QUIET seconds,
-- at most once per FALLBACK_INTERVAL seconds.
Addon.REFRESH_DELAYS = { 1, 5, 15 }
Addon.CANDIDATE_CAP = 64
Addon.FALLBACK_QUIET = 15
Addon.FALLBACK_INTERVAL = 60

-- visualID → sourceID (category hint for visuals the index lacks), plus
-- links not resolvable yet (item data pending); both count toward the cap.
Addon.candidates, Addon.candidateLinks, Addon.candidateCount = {}, {}, 0

function Addon:AddCandidateLink(link)
    if self.candidateCount >= self.CANDIDATE_CAP or type(link) ~= "string" then return false end
    local appearance, why = Collection:GetLinkAppearance(link)
    if appearance and appearance.visualID then
        return self:AddCandidateVisual(appearance.visualID, appearance.sourceID)
    elseif why == "pending" and not self.candidateLinks[link] then
        self.candidateLinks[link] = true
    else
        return false
    end
    self.candidateCount = self.candidateCount + 1
    return true
end

function Addon:AddCandidateVisual(visualID, sourceID)
    if not visualID then return false end
    if self.candidates[visualID] then return true end
    if self.candidateCount >= self.CANDIDATE_CAP then return false end
    self.candidates[visualID] = sourceID or true
    self.candidateCount = self.candidateCount + 1
    return true
end

function Addon:ClearCandidates()
    self.candidates, self.candidateLinks, self.candidateCount = {}, {}, 0
end

-- An event of a burst: schedules the passes once per burst.
function Addon:ScheduleTargetedRefresh()
    if not self.sessionStarted then return end
    if self.refreshBurst then return end
    local burst = {}
    self.refreshBurst = burst
    local delays = self.REFRESH_DELAYS
    for index, delay in ipairs(delays) do
        local last = index == #delays
        Collection:After(delay, function()
            if Addon.refreshBurst ~= burst then return end
            if last then Addon.refreshBurst = nil end
            Addon:RunTargetedPass(last)
        end)
    end
end

-- Notes that the index saw a real ownership change (any path); the fallback
-- rebuild only runs after a quiet period.
function Addon:NoteTargetedChange()
    self.lastTargetedChange = self:Now() or 0
end

function Addon:RunTargetedPass(last)
    local Index = self.Index
    self.diagnostics.passes = (self.diagnostics.passes or 0) + 1
    if Index:IsReady() then
        -- Links whose item data has arrived since.
        for link in pairs(self.candidateLinks) do
            local appearance = Collection:GetLinkAppearance(link)
            if appearance and appearance.visualID then
                self.candidateLinks[link] = nil
                self.candidateCount = self.candidateCount - 1
                self:AddCandidateVisual(appearance.visualID, appearance.sourceID)
            end
        end
        local visuals, seen = {}, {}
        for visualID in pairs(self.candidates) do visuals[#visuals + 1], seen[visualID] = visualID, true end
        Index:ForEachVisual(function(visualID, visual)
            if (visual.s == "temporary" or visual.s == "unknown") and not seen[visualID] then
                visuals[#visuals + 1] = visualID
            end
        end)
        local changed = 0
        for _, visualID in ipairs(visuals) do
            local hint, sourceID = nil, self.candidates[visualID]
            if type(sourceID) == "number" and not Index:PeekVisual(visualID) then
                local info = Collection:GetSourceInfo(sourceID)
                hint = info and info.categoryID or nil
            end
            local previous, state = Index:RefreshVisual(visualID, hint)
            if previous ~= state then changed = changed + 1 end
        end
        local recorded = self:DiffOwnedVisuals(visuals)
        -- Owned candidates are settled; the rest wait for the next pass.
        for visualID in pairs(self.candidates) do
            local state = Index:GetVisualState(visualID)
            if state == "owned" or state == "temporary" then
                self.candidates[visualID] = nil
                self.candidateCount = self.candidateCount - 1
            end
        end
        if changed > 0 then
            self:NoteTargetedChange()
            local reconciled = self.Journal:ReconcileTemporary()
            self.Messages:Fire(self.MESSAGE.COLLECTION_CHANGED, { revision = Index.revision, kind = "refreshed" })
            if recorded > 0 or reconciled > 0 then
                self.Messages:Fire(self.MESSAGE.JOURNAL_CHANGED, { count = self.Journal:GetCount() })
            end
            self:NotifyChanged("refresh", true)
        end
    end
    if last then
        self:ClearCandidates()
        self:MaybeFallbackBuild()
    end
end

-- Full rebuild fallback (see above). Returns true when a build started.
function Addon:MaybeFallbackBuild()
    local updatedAt = self.collectionUpdatedAt
    if not updatedAt or not self.sessionStarted then return false end
    local now = self:Now() or 0
    if self.lastTargetedChange and now - self.lastTargetedChange < self.FALLBACK_QUIET then
        self.collectionUpdatedAt = nil -- explained by a recent targeted change
        return false
    end
    if self.lastFallbackBuild and now - self.lastFallbackBuild < self.FALLBACK_INTERVAL then return false end
    self.collectionUpdatedAt, self.lastFallbackBuild = nil, now
    self.diagnostics.fallbackBuilds = (self.diagnostics.fallbackBuilds or 0) + 1
    self.Index:Build("fallback")
    return true
end

-- Coalesced follow-up after bursts of TRANSMOG_COLLECTION_UPDATED.
function Addon:ScheduleReconcile()
    if self.reconcilePending then return end
    self.reconcilePending = true
    Collection:After(0.5, function()
        Addon.reconcilePending = nil
        if not Addon.Index:IsReady() then return end
        local refreshed = Addon.Index:RefreshTemporary()
        local changed = Addon.Journal:ReconcileTemporary()
        if refreshed > 0 then
            Addon:NoteTargetedChange()
            Addon.Messages:Fire(Addon.MESSAGE.COLLECTION_CHANGED, { revision = Addon.Index.revision, kind = "reconciled" })
        end
        if changed > 0 then Addon.Messages:Fire(Addon.MESSAGE.JOURNAL_CHANGED, { count = Addon.Journal:GetCount() }) end
        Addon:NotifyChanged("reconcile", true)
    end)
end

-- Item data arrives one item per event; pages get one message per frame.
function Addon:QueueItemLoaded(itemID)
    self.loadedItems = self.loadedItems or {}
    self.loadedItems[itemID] = true
    if self.itemFlushPending then return end
    self.itemFlushPending = true
    Collection:After(0, function()
        local items = Addon.loadedItems
        Addon.loadedItems, Addon.itemFlushPending = nil, nil
        if items then Addon.Messages:Fire(Addon.MESSAGE.ITEM_DATA_LOADED, { itemIDs = items }) end
    end)
end

function Addon:OnSourceAdded(sourceID)
    local change = self.Index:ApplySourceChange(sourceID)
    if change.previous ~= change.state then self:NoteTargetedChange() end
    -- The targeted passes bring the session snapshot in step.
    if self:AddCandidateVisual(change.visualID, sourceID) then self:ScheduleTargetedRefresh() end
    local newAppearance
    if self.Index:IsReady() and change.state then
        -- Only permanent ownership counts: an appearance held temporarily
        -- before (trade window) is still new when a source becomes permanent.
        if change.state == "owned" or change.state == "temporary" then
            newAppearance = change.previous ~= "owned"
        end
    elseif change.visualID then
        -- Index not ready (or appearance unlisted): ask the native lists directly.
        local owned = Collection:IsVisualOwnedExcept(change.visualID, sourceID)
        if owned == true then newAppearance = false elseif owned == false then newAppearance = true end
    end
    if change.hidden then newAppearance = false end -- hide visuals never count
    change.newAppearance, change.via = newAppearance, "event"
    -- One acquisition, one row: the first late event for a visual the
    -- snapshot diff or the chat line already recorded this session is a
    -- duplicate (the same source is rejected by RecordAdded itself). Later
    -- sources of that visual are journaled normally.
    local entry, reason
    if change.visualID and self.lateVisuals[change.visualID] then
        self.lateVisuals[change.visualID] = nil
        reason = "duplicate"
    else
        entry, reason = self.Journal:RecordAdded(change, newAppearance)
        if entry then self:MarkRecorded(change.visualID) end
    end
    self:NoteRecord("event", entry, reason)
    self.Messages:Fire(self.MESSAGE.COLLECTION_CHANGED, { revision = self.Index.revision, kind = "added",
        sourceID = sourceID, visualID = change.visualID, categoryID = change.categoryID, newAppearance = newAppearance })
    if entry then self.Messages:Fire(self.MESSAGE.JOURNAL_CHANGED, { count = self.Journal:GetCount() }) end
    self:NotifyChanged("source-added", true)
end

-- A refund / trade removed a source: revoke its journal entry (an undo, not a
-- negative day). Ownership after the removal comes from the index, or from
-- the native lists while the index is not ready.
function Addon:OnSourceRemoved(sourceID)
    local change = self.Index:ApplySourceChange(sourceID)
    if change.previous ~= change.state then self:NoteTargetedChange() end
    if self:AddCandidateVisual(change.visualID, sourceID) then self:ScheduleTargetedRefresh() end
    local stillOwned
    if self.Index:IsReady() and change.state then stillOwned = change.state == "owned"
    elseif change.visualID then stillOwned = Collection:IsVisualOwnedExcept(change.visualID, sourceID) == true end
    local revoked = self.Journal:RecordRemoved(sourceID, stillOwned)
    self.Messages:Fire(self.MESSAGE.COLLECTION_CHANGED, { revision = self.Index.revision, kind = "removed",
        sourceID = sourceID, visualID = change.visualID, categoryID = change.categoryID })
    if revoked then self.Messages:Fire(self.MESSAGE.JOURNAL_CHANGED, { count = self.Journal:GetCount() }) end
    self:NotifyChanged("source-removed", true)
end

-- Collection chat line path ---------------------------------------------------
-- Build 1.60.1.71346 delivers neither SOURCE_ADDED nor a changed ownership
-- reading right away, but it always prints the native collection line with
-- the item link. The line is handled one frame later so a SOURCE_ADDED /
-- SOURCE_REMOVED that does arrive wins; every hit is kept in the save's diag
-- list with what the native API reported, then and 2 s later.
Addon.CHAT_DELAY, Addon.CHAT_RECHECK = 0, 2
-- System lines with an item link and "外观" / "appearance" that match no
-- rule: the first UNMATCHED_LIMIT per session go to the diag list.
Addon.UNMATCHED_LIMIT, Addon.UNMATCHED_TEXT = 10, 200

-- Raw line → save-safe text: at most UNMATCHED_TEXT characters of the line
-- (never splitting a UTF-8 character), then | doubled to ||.
function Addon:EscapeChatText(message)
    local text = message
    if #text > self.UNMATCHED_TEXT then
        local cut = self.UNMATCHED_TEXT
        while cut > 0 do
            local byte = text:byte(cut + 1)
            if not byte or byte < 128 or byte >= 192 then break end
            cut = cut - 1
        end
        text = text:sub(1, cut)
    end
    return (string.gsub(text, "|", "||"))
end

function Addon:NoteUnmatchedChat(message)
    if not Collection:IsCollectionLike(message) then return false end
    self.unmatchedChat = (self.unmatchedChat or 0) + 1
    if self.unmatchedChat > self.UNMATCHED_LIMIT then return false end
    local _, patternSource = Collection:GetChatPatterns()
    local stored = self.Store:AddDiag({ at = self:Now() or 0, kind = "unmatched", result = "unmatched",
        pattern = patternSource, text = self:EscapeChatText(message) })
    if stored then self:NotifyChanged("diag", true) end
    return stored ~= nil
end

function Addon:OnCollectionChat(message)
    local kind, link, patternSource = Collection:ParseCollectionChat(message)
    if not kind then self:NoteUnmatchedChat(message); return false end
    self.diagnostics.chatLines = self.diagnostics.chatLines + 1
    -- The targeted passes re-check the item too (ownership may read late).
    if self:AddCandidateLink(link) then self:ScheduleTargetedRefresh() end
    Collection:After(self.CHAT_DELAY, function()
        if kind == "added" then Addon:RecordChatAdded(link, patternSource)
        else Addon:RecordChatRemoved(link, patternSource) end
    end)
    return true
end

-- Resolves the link and fills the diagnostic fields shared by both kinds.
function Addon:ChatDiag(kind, link, patternSource)
    if not patternSource then
        local _, source = Collection:GetChatPatterns()
        patternSource = source
    end
    local appearance, why = Collection:GetLinkAppearance(link)
    local record = { at = self:Now() or 0, kind = kind, itemID = appearance.itemID, sourceID = appearance.sourceID,
        visualID = appearance.visualID, via = appearance.via, pattern = patternSource, reason = why }
    if record.visualID then
        local visual = self.Index:GetVisual(record.visualID)
        record.inIndex = visual ~= nil
        record.before = visual and visual.state or (self.Index:IsReady() and "absent" or "not-ready")
        record.ownedBefore = visual and visual.ownedSourceID or nil
    end
    if record.sourceID then
        record.hasNow = Collection:HasSource(record.sourceID)
        local info = Collection:GetSourceInfo(record.sourceID)
        record.categoryID = info and info.categoryID or nil
        record.info = info
        if record.visualID then record.listed = Collection:IsSourceListed(record.visualID, record.sourceID) end
    end
    return record
end

-- Stores the record (without the transient fields) and schedules the 2 s
-- ownership re-read.
function Addon:SaveChatDiag(record)
    local info, ownedBefore = record.info, record.ownedBefore
    record.info, record.ownedBefore = nil, nil
    local stored = self.Store:AddDiag(record)
    self.lastChatDiag = stored or record
    if stored and stored.sourceID then
        Collection:After(self.CHAT_RECHECK, function()
            stored.hasLater = Collection:HasSource(stored.sourceID)
            -- Ownership may become readable only now: refresh totals again.
            Addon:RefreshChatVisual(stored, info)
            Addon:NotifyChanged("diag", true)
        end)
    end
    return info, ownedBefore
end

-- Refreshes the appearance in the index (category hint from the source) so
-- totals follow; returns the new state.
function Addon:RefreshChatVisual(record, info)
    if not record.visualID then return nil end
    local previous, state = self.Index:RefreshVisual(record.visualID, info and info.categoryID,
        record.sourceID and Collection:GetCurrentCharacterFlags(record.sourceID) or nil)
    if previous ~= nil or state ~= nil then
        if previous ~= state then self:NoteTargetedChange() end
        self.Messages:Fire(self.MESSAGE.COLLECTION_CHANGED, { revision = self.Index.revision, kind = "chat",
            sourceID = record.sourceID, visualID = record.visualID, categoryID = record.categoryID })
    end
    return state
end

function Addon:RecordChatAdded(link, patternSource)
    local record = self:ChatDiag("added", link, patternSource)
    local info = record.info
    local ownedBefore, before = record.ownedBefore, record.before
    local entry, reason
    if not record.sourceID then
        reason = record.reason or "no-source"
    else
        record.after = self:RefreshChatVisual(record, info)
        if self.Journal:IsReady() and self:HasLiveEntry(record.sourceID) then
            reason = "duplicate"
        elseif record.visualID and self.sessionVisuals[record.visualID] then
            reason = "visual-recorded"
        else
            -- New appearance unless the index already showed another owned
            -- source of this visual; hidden visuals never count.
            local newAppearance = true
            if before == "owned" and ownedBefore and ownedBefore ~= record.sourceID then newAppearance = false
            elseif (before == "owned" or not self.Index:IsReady())
                and Collection:IsVisualOwnedExcept(record.visualID, record.sourceID) == true then
                newAppearance = false
            end
            local visual = record.visualID and self.Index:GetVisual(record.visualID)
            if visual and visual.hidden then newAppearance = false end
            local itemID = info and info.itemID or record.itemID
            local class = itemID and Collection:GetItemClass(itemID)
            local change = { sourceID = record.sourceID, visualID = record.visualID, categoryID = record.categoryID,
                itemID = itemID, sourceType = info and info.sourceType or nil,
                armorSubclass = class and class.classID == 4 and class.subclassID or nil,
                conditional = Collection:IsSourceConditional(record.sourceID) == true and record.hasNow == true,
                via = "chat" }
            entry, reason = self.Journal:RecordAdded(change, newAppearance)
            if entry then self:MarkRecorded(record.visualID, true) end
        end
    end
    record.result, record.reason = entry and "recorded" or "skipped", (not entry) and reason or nil
    self:SaveChatDiag(record)
    self:NoteRecord("chat", entry, reason)
    if entry then self.Messages:Fire(self.MESSAGE.JOURNAL_CHANGED, { count = self.Journal:GetCount() }) end
    self:NotifyChanged("chat", true)
    return entry, reason
end

function Addon:RecordChatRemoved(link, patternSource)
    local record = self:ChatDiag("removed", link, patternSource)
    local info = record.info
    local revoked = false
    if record.sourceID then
        record.after = self:RefreshChatVisual(record, info)
        local stillOwned = record.visualID and Collection:IsVisualOwnedExcept(record.visualID, record.sourceID) == true
        revoked = self.Journal:RecordRemoved(record.sourceID, stillOwned)
        if revoked and record.visualID then
            self.sessionVisuals[record.visualID], self.lateVisuals[record.visualID] = nil, nil
        end
    end
    record.result = revoked and "revoked" or "skipped"
    record.reason = (not revoked) and (record.sourceID and "no-entry" or record.reason or "no-source") or nil
    self:SaveChatDiag(record)
    if revoked then self.Messages:Fire(self.MESSAGE.JOURNAL_CHANGED, { count = self.Journal:GetCount() }) end
    self:NotifyChanged("chat", true)
    return revoked
end

-- Whether the journal holds a live entry for sourceID.
function Addon:HasLiveEntry(sourceID)
    local found = false
    self.Journal:ForEach(function(entry) if entry.sourceID == sourceID then found = true end end)
    return found
end

function Addon:OnEvent(event, ...)
    if event == "PLAYER_ENTERING_WORLD" then self:StartSession("login")
    elseif event == "CHAT_MSG_SYSTEM" then self:OnCollectionChat((...))
    elseif event == "TRANSMOG_COLLECTION_SOURCE_ADDED" then
        self.diagnostics.sourceAdded = self.diagnostics.sourceAdded + 1
        self:OnSourceAdded((...))
    elseif event == "TRANSMOG_COLLECTION_SOURCE_REMOVED" then self:OnSourceRemoved((...))
    elseif event == "TRANSMOG_COLLECTION_UPDATED" then
        self.diagnostics.updated = self.diagnostics.updated + 1
        self.collectionUpdatedAt = self:Now() or 0
        self:ScheduleReconcile()
        self:ScheduleTargetedRefresh()
    elseif event == "CHAT_MSG_LOOT" then
        for _, link in ipairs(Collection:ExtractItemLinks((...), 8)) do self:AddCandidateLink(link) end
        self:ScheduleTargetedRefresh()
    elseif event == "QUEST_TURNED_IN" then
        for _, link in ipairs(Collection:GetQuestRewardLinks()) do self:AddCandidateLink(link) end
        self:ScheduleTargetedRefresh()
    elseif event == "BAG_UPDATE_DELAYED" or event == "LOOT_CLOSED" then
        self:ScheduleTargetedRefresh()
    elseif event == "PLAYER_LEVEL_UP" then
        -- Current-character usability flags change with level; rebuild (~15 ms).
        if self.sessionStarted then self.Index:Build("level-up") end
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        local itemID, success = ...
        if Collection:OnItemData(itemID, success) then self:QueueItemLoaded(itemID) end
    elseif event == "TRANSMOG_COLLECTION_ITEM_UPDATE" then
        self:ScheduleTargetedRefresh()
        -- No payload: re-check every pending item.
        for itemID in pairs(Collection.pendingItems) do
            if Collection:IsItemDataCached(itemID) == true and Collection:OnItemData(itemID, true) then
                self:QueueItemLoaded(itemID)
            end
        end
    end
end

-- "HH:MM:SS" of a stamp (local calendar), "?" when unreadable.
function Addon:FormatClock(stamp)
    local fields = Collection:DateTable(stamp)
    if not fields then return "?" end
    return string.format("%02d:%02d:%02d", fields.hour or 0, fields.min or 0, fields.sec or 0)
end

-- Diagnostic status lines (/ytm status); the pages show the same data.
function Addon:StatusLines()
    local lines = {}
    local status = self.Index:GetStatus()
    lines[#lines + 1] = self:T("STATUS.HEADER", self.VERSION, self.Core and self.Core.API_VERSION or "?")
    if status.state == "ready" then
        local totals = self.Stats:GetTotals()
        lines[#lines + 1] = self:T("STATUS.INDEX_READY", status.appearances or 0,
            status.ms and string.format("%.1f", status.ms) or "?", self:T("STATUS.MODE_" .. string.upper(status.lastMode or "sync")))
        lines[#lines + 1] = self:T("STATUS.TOTALS", totals.total, totals.armor, totals.weapon)
        if totals.temporary > 0 or totals.unknown > 0 then
            lines[#lines + 1] = self:T("STATUS.UNCERTAIN", totals.temporary, totals.unknown)
        end
    elseif status.state == "building" then
        lines[#lines + 1] = self:T("STATUS.INDEX_BUILDING", status.done or 0, status.total or 0)
    elseif status.state == "unavailable" then
        lines[#lines + 1] = self:T("STATUS.INDEX_UNAVAILABLE", table.concat(Collection.missing or {}, ", "))
    else
        lines[#lines + 1] = self:T("STATUS.INDEX_IDLE")
    end
    local growth = self.Stats:GetGrowth()
    lines[#lines + 1] = self:T("STATUS.JOURNAL", self.Journal:GetCount(), growth.today, growth.week)
    local diagnostics = self.diagnostics
    lines[#lines + 1] = self:T("STATUS.JOURNAL_PATHS", diagnostics.sourceAdded, diagnostics.updated,
        diagnostics.recorded.event, diagnostics.recorded.diff, diagnostics.recorded.login)
    lines[#lines + 1] = self:T("STATUS.CHAT_PATH", diagnostics.chatLines, diagnostics.recorded.chat)
    if diagnostics.lastReject then lines[#lines + 1] = self:T("STATUS.JOURNAL_REJECT", diagnostics.lastReject) end
    local diag = self.Store:GetLastDiag("matched")
    if diag then
        local function Show(value) return value == nil and "?" or tostring(value) end
        lines[#lines + 1] = self:T("STATUS.CHAT_DIAG", diag.at > 0 and self:FormatClock(diag.at) or "?",
            diag.kind == "removed" and self:T("STATUS.CHAT_REMOVED") or self:T("STATUS.CHAT_ADDED"),
            Show(diag.itemID), Show(diag.sourceID), Show(diag.visualID), Show(diag.categoryID))
        lines[#lines + 1] = self:T("STATUS.CHAT_DIAG_STATE", Show(diag.inIndex), Show(diag.before), Show(diag.after),
            Show(diag.hasNow), Show(diag.hasLater), Show(diag.listed))
        lines[#lines + 1] = self:T("STATUS.CHAT_DIAG_RESULT", diag.result .. (diag.reason and (":" .. diag.reason) or ""),
            Show(diag.pattern))
    else
        lines[#lines + 1] = self:T("STATUS.CHAT_DIAG_NONE")
    end
    local unmatched = self.Store:GetLastDiag("unmatched")
    if unmatched then
        lines[#lines + 1] = self:T("STATUS.CHAT_UNMATCHED", self.unmatchedChat or 0,
            unmatched.at > 0 and self:FormatClock(unmatched.at) or "?", unmatched.text or "")
    end
    local current = self.Core.Characters:GetCurrentID()
    local usage = current and self.CharacterUsage:Get(current)
    if usage then
        lines[#lines + 1] = self:T("STATUS.USAGE", usage.usable, usage.owned, #self.CharacterUsage:GetAll())
    else
        lines[#lines + 1] = self:T("STATUS.USAGE_UNKNOWN")
    end
    local pending = Collection:CountPendingItems()
    if pending > 0 then lines[#lines + 1] = self:T("STATUS.ITEMS_PENDING", pending) end
    return lines
end

Addon.Frame = Addon.Frame or CreateFrame("Frame")
SLASH_YIBOTRANSMOG1 = Addon.SLASH
SlashCmdList.YIBOTRANSMOG = function(message)
    if not Addon.initialized then
        if not Addon.Target:IsClient() then
            Addon:Print(Addon:HasText() and Addon:T("BOOT.WRONG_CLIENT") or "This YiboTransmog manifest requires the Forever client.")
            return
        end
        Addon:Print(Addon:HasText() and Addon:T("BOOT.CORE_REQUIRED", Addon.REQUIRED_CORE_API)
            or "YiboTransmog requires YiboCore API 15.")
        return
    end
    local command = string.lower((message or ""):match("^%s*(%S*)") or "")
    if command == "rebuild" then
        Addon.Index:Build("manual")
        Addon:Print(Addon:T("STATUS.REBUILD_STARTED"))
    elseif command == "status" then
        for _, line in ipairs(Addon:StatusLines()) do Addon:Print(line) end
    elseif command == "" then
        Addon.Pages:Toggle()
    else
        Addon:Print(Addon:T("STATUS.HELP"))
    end
end

Addon.Messages:Register(Addon.MESSAGE.INDEX_READY, Addon, function() Addon:OnIndexReady() end)
Addon.Frame:RegisterEvent("ADDON_LOADED")
Addon.Frame:RegisterEvent("PLAYER_LOGIN")
Addon.Frame:SetScript("OnEvent", function(frame, event, ...)
    if event == "ADDON_LOADED" then
        if (...) == Addon.NAME then Addon:Initialize() end
    elseif event == "PLAYER_LOGIN" then
        frame:UnregisterEvent("PLAYER_LOGIN")
        -- Last chance: Core still not ready at login means it failed; say so once.
        if not Addon.initialized and not Addon:Initialize() and Addon.Target:IsClient()
            and not Addon.reportedFailure then
            Diagnostic(Addon:HasText() and Addon:T("BOOT.CORE_REQUIRED", Addon.REQUIRED_CORE_API)
                or "YiboTransmog requires YiboCore API 15 with localization and character identity.")
        end
    elseif Addon.initialized then
        Addon:OnEvent(event, ...)
    end
end)
local core = _G.YiboCore
if type(core) == "table" and type(core.Events) == "table" and type(core.Events.Register) == "function" then
    core.Events:Register("CORE_READY", Addon, function() Addon:Initialize() end)
end
