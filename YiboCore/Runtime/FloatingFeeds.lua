local Core = _G.YiboCore
if Core.FloatingFeeds then return end

-- Consumer side of the `display.feeds` v1 provider contract (design §3.8).
-- Owns: provider discovery through Core.Contracts, one auto-created feed
-- frame per provider in settings.floatingDisplay (kind = "feed"), Describe
-- snapshots, throttled GetRows for shown frames only, FeedRow normalization,
-- expiry against an injectable server clock, and Activate forwarding.
-- Pure logic: no WoW frames.  Rows live only in memory; a feed frame saves
-- its providerID and the last title snapshot.
local F = {
    _providers = {}, _info = {}, _feeds = {}, _visible = {}, _dirty = {}, _lastFetch = {}, _deferred = {},
    _subscribers = {}, _nextToken = 0,
}
Core.FloatingFeeds = F

F.CONTRACT = "display.feeds"
F.VERSION = { major = 1 }
F.FETCH_INTERVAL = 0.5
F.ROW_LIMIT = 12
F.MAX_ROW_LIMIT = 30
F.MORE_ROW_ID = "__more"
F.ID_PREFIX = "feed:"
F.ROW_ID_LENGTH = 64
F.TEXT_WIDTH = 64
F.SECTION_WIDTH = 24
F.TITLE_WIDTH = 64
F.DETAIL_LINES = 6
F.STRUCTURED_TOOLTIP = true
F.WHO_LIMIT = 8
F.ANCHORS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

---------------------------------------------------------------------------
-- Clock and timer (injectable for specs)
---------------------------------------------------------------------------
local function DefaultClock() return (GetTime and GetTime()) or os.time() end
local function DefaultServerTime() return (GetServerTime and GetServerTime()) or time() end
local function DefaultTimer(delay, callback)
    if C_Timer and C_Timer.After then C_Timer.After(delay, callback) else callback() end
end
F._clock, F._serverTime, F._timer = DefaultClock, DefaultServerTime, DefaultTimer

-- SetClock(clock, serverTime, timer): any nil argument restores the default.
function F:SetClock(clock, serverTime, timer)
    self._clock = type(clock) == "function" and clock or DefaultClock
    self._serverTime = type(serverTime) == "function" and serverTime or DefaultServerTime
    self._timer = type(timer) == "function" and timer or DefaultTimer
end

local function Copy(value) return Core.Defaults:Copy(value) end
local function Readings() return Core.FloatingReadings end

local function Clean(value, width)
    if type(value) ~= "string" then return nil end
    local Format = Core.FloatingFormat
    if Format then value = (Format.Truncate(value, width)) else
        value = value:gsub("[%z\1-\31\127]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    end
    return value ~= "" and value or nil
end

local function ValidIcon(icon)
    return (type(icon) == "number" and icon == icon and icon > 0 and icon % 1 == 0)
        or (type(icon) == "string" and icon ~= "" and #icon <= 128 and not icon:find("[|%c]")) or false
end

---------------------------------------------------------------------------
-- Store: feed frames live beside item frames; FloatingReadings:Sanitize
-- owns structural repair of both kinds.
---------------------------------------------------------------------------
local function Store()
    local db = Core.Database and Core.Database:GetDB()
    if type(db) ~= "table" or type(db.settings) ~= "table" then return nil end
    local display = db.settings.floatingDisplay
    if type(display) ~= "table" or type(display.frames) ~= "table" or type(display.frameOrder) ~= "table" then
        display = Core.Migrations.NormalizeFloatingDisplay(db.settings)
    end
    return display
end

function F.FrameIDFor(providerID) return F.ID_PREFIX .. providerID end

-- The feed frame for a provider (by saved providerID, not only by ID).
function F:FindFrame(providerID)
    local display = Store()
    if not display or type(providerID) ~= "string" then return nil end
    for _, id in ipairs(display.frameOrder) do
        local frame = display.frames[id]
        if type(frame) == "table" and frame.kind == "feed" and frame.providerID == providerID then return id, frame end
    end
    for id, frame in pairs(display.frames) do
        if type(frame) == "table" and frame.kind == "feed" and frame.providerID == providerID then return id, frame end
    end
end

local function FeedFrame(frameID)
    local display = Store()
    local frame = display and type(frameID) == "string" and display.frames[frameID]
    if type(frame) ~= "table" or frame.kind ~= "feed" then return nil end
    return frame, display
end

function F:GetFrameIDs()
    local display = Store()
    local result = {}
    for _, id in ipairs(display and display.frameOrder or {}) do
        local frame = display.frames[id]
        if type(frame) == "table" and frame.kind == "feed" then result[#result + 1] = id end
    end
    return result
end

local function FeedFrameCount(display)
    local count = 0
    for _, id in ipairs(display.frameOrder) do
        if type(display.frames[id]) == "table" and display.frames[id].kind == "feed" then count = count + 1 end
    end
    return count
end

-- EnsureFrame(providerID) -> frameID, created.  Visible by default; a frame
-- the player hid (visible = false) stays hidden; a frame whose provider is
-- missing stays saved.
function F:EnsureFrame(providerID)
    local R = Readings()
    local display = R and R:Sanitize()
    if not display then return nil, "not-ready" end
    local id = self:FindFrame(providerID)
    if id then return id, false end
    if FeedFrameCount(display) >= R.LIMITS.feedFrames then return nil, "feed-frame-limit" end
    id = F.FrameIDFor(providerID)
    if display.frames[id] then return nil, "frame-conflict" end
    local info = self._info[providerID]
    local title = info and info.title
    display.frames[id] = { kind = "feed", providerID = providerID, name = Clean(title, R.NAME_WIDTH) or providerID,
        visible = true, items = {}, layout = Core.FloatingFrames:TemplateLayout(), label = { title = title } }
    display.frameOrder[#display.frameOrder + 1] = id
    R:Notify({ [id] = true }, "feed-frame-created")
    self:Notify({ [id] = true }, "frame-created")
    return id, true
end

-- Only a frame whose provider is gone can be deleted: a registered provider
-- would get its frame back on the next registration.  Hide it instead.
function F:DeleteFrame(frameID)
    local frame, display = FeedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    if self._providers[frame.providerID] then return nil, "provider-registered" end
    display.frames[frameID] = nil
    for index, id in ipairs(display.frameOrder) do
        if id == frameID then table.remove(display.frameOrder, index); break end
    end
    self._visible[frameID] = nil
    Readings():Notify({ [frameID] = true }, "feed-frame-deleted")
    self:Notify({ [frameID] = true }, "frame-deleted")
    return true
end

---------------------------------------------------------------------------
-- Subscribers
---------------------------------------------------------------------------
function F:Subscribe(callback)
    if type(callback) ~= "function" then return nil, "invalid-callback" end
    self._nextToken = self._nextToken + 1
    self._subscribers[self._nextToken] = callback
    return self._nextToken
end

function F:Unsubscribe(token)
    if not self._subscribers[token] then return false end
    self._subscribers[token] = nil
    return true
end

-- Subscribers receive (frameIDs, reason); frameIDs is a sorted list.
function F:Notify(frameIDs, reason)
    local list = {}
    for id in pairs(frameIDs or {}) do list[#list + 1] = id end
    if #list == 0 then return end
    table.sort(list)
    local tokens = {}
    for token in pairs(self._subscribers) do tokens[#tokens + 1] = token end
    table.sort(tokens)
    for _, token in ipairs(tokens) do
        local callback = self._subscribers[token]
        if callback then
            local ok, err = pcall(callback, Copy(list), reason)
            if not ok and not self._reportedSubscriberError then
                self._reportedSubscriberError = true
                if Core.Print then Core:Print(Core:Text("CORE.EVENT_CALLBACK_FAILED") .. tostring(err)) end
            end
        end
    end
end

local function ProviderFrames(providerID)
    local id = F:FindFrame(providerID)
    return id and { [id] = true } or {}
end

---------------------------------------------------------------------------
-- Providers
---------------------------------------------------------------------------
function F:DiscoverProviders()
    local list = Core.Contracts:List(self.CONTRACT, self.VERSION) or {}
    local providers = {}
    for _, descriptor in ipairs(list) do providers[descriptor.providerID] = descriptor end
    self._providers = providers
    return providers
end

function F:GetProvider(providerID) return self._providers[providerID] end

local function Call(descriptor, method, request)
    return Core.Contracts:Call(Core.NAME, descriptor, method, request)
end

-- Describe({}) -> { title, icon, defaultAnchor }.  Not throttled: called on
-- registration and on change.labels.
function F:Describe(providerID)
    local descriptor = self._providers[providerID]
    if not descriptor then return nil, "provider-missing" end
    local result, code = Call(descriptor, "Describe", {})
    if type(result) ~= "table" then return nil, tostring(code or "invalid-result") end
    local info = {
        title = Clean(result.title, self.TITLE_WIDTH),
        icon = ValidIcon(result.icon) and result.icon or nil,
        defaultAnchor = type(result.defaultAnchor) == "string" and self.ANCHORS[result.defaultAnchor] and result.defaultAnchor or nil,
    }
    self._info[providerID] = info
    local _, frame = self:FindFrame(providerID)
    if frame and info.title then
        frame.label = type(frame.label) == "table" and frame.label or {}
        frame.label.title = info.title
    end
    return info
end

---------------------------------------------------------------------------
-- FeedRow normalization
---------------------------------------------------------------------------
local function RowID(value)
    return type(value) == "string" and value ~= "" and #value <= F.ROW_ID_LENGTH and not value:find("[|%c]")
        and value ~= F.MORE_ROW_ID
end

local function CharacterIDs(list)
    if type(list) ~= "table" then return nil end
    local ids, seen = {}, {}
    for _, id in ipairs(list) do
        if type(id) == "string" and id ~= "" and #id <= 128 and not id:find("[|%c]") and not seen[id] and #ids < F.WHO_LIMIT then
            seen[id] = true
            ids[#ids + 1] = id
        end
    end
    return #ids > 0 and ids or nil
end

local function NormalizeRow(row)
    if type(row) ~= "table" or not RowID(row.id) then return nil end
    local R = Readings()
    local result = { id = row.id }
    -- Structured tooltips opt into wrapping instead of the compact feed's
    -- width and line limits. Only Core may introduce colour escapes.
    if type(row.tooltip) == "table" and Core.FloatingFormat then
        local lines = {}
        for _, line in ipairs(row.tooltip) do
            if type(line) == "table" and type(line.text) == "string" then
                local text = Core.FloatingFormat.Clean(line.text)
                if text ~= "" then
                    lines[#lines + 1] = { text = text, who = CharacterIDs(line.who), forWhom = CharacterIDs(line.forWhom) }
                end
            end
        end
        if #lines > 0 then result.tooltip = lines end
    end
    if result.tooltip and type(row.text) == "string" then
        local text = Core.FloatingFormat.Clean(row.text)
        if text ~= "" then result.text = text end
    else
        result.text = Clean(row.text, F.TEXT_WIDTH)
    end
    result.section = Clean(row.section, F.SECTION_WIDTH)
    result.who = CharacterIDs(row.who)
    -- floating-display:2 (2026-12-19): characters the row is for, drawn by
    -- Core after the text as "为 <names>" in class colour, and one plain
    -- phrase of the text (an NPC or place name) drawn in the accent colour.
    result.forWhom = CharacterIDs(row.forWhom)
    local emphasis = Clean(row.emphasis, F.TEXT_WIDTH)
    if emphasis and result.text and result.text:find(emphasis, 1, true) then result.emphasis = emphasis end
    if row.value ~= nil then
        local reading = R and R.ValidReading(row.value)
        if reading and (reading.status == "ok" or reading.status == "stale") then result.value = Copy(reading) end
    end
    if not result.text and not result.value then return nil end
    if Core.FloatingFormat and Core.FloatingFormat.TONE_KEYS[row.tone] then result.tone = row.tone end
    if ValidIcon(row.icon) then result.icon = row.icon end
    result.attention = row.attention == true
    if type(row.detail) == "table" then
        local detail = {}
        for _, line in ipairs(row.detail) do
            local text = Clean(line, F.TEXT_WIDTH)
            if text and #detail < F.DETAIL_LINES then detail[#detail + 1] = text end
        end
        if #detail > 0 then result.detail = detail end
    end
    if type(row.expiresAt) == "number" and row.expiresAt == row.expiresAt and row.expiresAt < math.huge then
        result.expiresAt = row.expiresAt
    end
    return result
end
F.NormalizeRow = NormalizeRow

local function Count(value)
    return type(value) == "number" and value == value and value >= 0 and value < math.huge and math.floor(value) or nil
end

-- Row limit for a frame: appearance.maxRows (1..MAX_ROW_LIMIT) or ROW_LIMIT.
function F:GetRowLimit(frameID)
    local frame = FeedFrame(frameID)
    local appearance = frame and type(frame.appearance) == "table" and frame.appearance or {}
    local limit = Count(appearance.maxRows) or self.ROW_LIMIT
    return math.max(1, math.min(limit, self.MAX_ROW_LIMIT))
end

---------------------------------------------------------------------------
-- Fetch, throttle, expiry
---------------------------------------------------------------------------
local function Readable(display, frameID)
    return F._started and display.enabled ~= false and F._visible[frameID] == true
end

function F:Fetch(providerID)
    local descriptor = self._providers[providerID]
    local frameID, frame = self:FindFrame(providerID)
    if not descriptor or not frameID then return false end
    local limit = self:GetRowLimit(frameID)
    self._lastFetch[providerID] = self._clock()
    local result, code = Call(descriptor, "GetRows", { limit = limit })
    local feed = { limit = limit, rows = {}, total = 0, attentionCount = 0 }
    if type(result) ~= "table" or type(result.rows) ~= "table" then
        feed.error = tostring(code or "invalid-result")
    else
        local seen, attention = {}, 0
        for _, row in ipairs(result.rows) do
            local normalized = NormalizeRow(row)
            if normalized and not seen[normalized.id] then
                seen[normalized.id] = true
                if #feed.rows < limit then
                    feed.rows[#feed.rows + 1] = normalized
                    if normalized.attention then attention = attention + 1 end
                end
            end
        end
        feed.total = math.max(Count(result.total) or 0, #feed.rows)
        feed.attentionCount = math.max(Count(result.attentionCount) or 0, attention)
    end
    self._feeds[providerID] = feed
    self:ScheduleExpiry(providerID)
    return true
end

-- One timer per provider at its soonest future expiresAt; when it fires the
-- frame is re-rendered (rows are filtered on read, not refetched).
function F:ScheduleExpiry(providerID)
    local feed = self._feeds[providerID]
    if not feed then return end
    local now, soonest = self._serverTime(), nil
    for _, row in ipairs(feed.rows) do
        if row.expiresAt and row.expiresAt > now and (not soonest or row.expiresAt < soonest) then soonest = row.expiresAt end
    end
    if not soonest or feed.expiryAt == soonest then return end
    feed.expiryAt = soonest
    self._timer(soonest - now, function()
        if F._feeds[providerID] ~= feed then return end
        feed.expiryAt = nil
        F:Notify(ProviderFrames(providerID), "expired")
        F:ScheduleExpiry(providerID)
    end)
end

-- MarkDirty(providerID): refetch on the next flush, only for a shown frame.
function F:MarkDirty(providerID)
    local display = Store()
    local frameID = self:FindFrame(providerID)
    if not display or not frameID or not self._providers[providerID] or not Readable(display, frameID) then return false end
    self._dirty[providerID] = true
    self:Schedule()
    return true
end

function F:MarkAllDirty()
    for providerID in pairs(self._providers) do self:MarkDirty(providerID) end
end

-- Same-frame coalescing.
function F:Schedule()
    if self._scheduled or not self._started then return end
    self._scheduled = true
    self._timer(0, function() F._scheduled = nil; F:Flush() end)
end

function F:Flush()
    local frames, now = {}, self._clock()
    local providers = {}
    for providerID in pairs(self._dirty) do providers[#providers + 1] = providerID end
    table.sort(providers)
    for _, providerID in ipairs(providers) do
        local last = self._lastFetch[providerID]
        local wait = last and (last + self.FETCH_INTERVAL - now) or 0
        if wait > 0 then
            if not self._deferred[providerID] then
                self._deferred[providerID] = true
                self._timer(wait, function() F._deferred[providerID] = nil; F:Flush() end)
            end
        else
            self._dirty[providerID] = nil
            local display = Store()
            local frameID = self:FindFrame(providerID)
            if display and frameID and Readable(display, frameID) and self:Fetch(providerID) then frames[frameID] = true end
        end
    end
    self:Notify(frames, "rows")
end

---------------------------------------------------------------------------
-- Visibility (set by the frame layer)
---------------------------------------------------------------------------
function F:SetFrameVisible(frameID, visible)
    local frame = FeedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    visible = visible == true
    if (self._visible[frameID] == true) == visible then return true end
    self._visible[frameID] = visible or nil
    if visible then self:MarkDirty(frame.providerID) end
    return true
end

function F:IsFrameVisible(frameID) return self._visible[frameID] == true end

---------------------------------------------------------------------------
-- Read side
---------------------------------------------------------------------------
local function WhoNames(who)
    local names = {}
    for index, id in ipairs(who) do
        local ok, character = pcall(Core.Characters.Get, Core.Characters, id)
        local name = ok and type(character) == "table" and Core.Characters:DisplayName(character, { nameMode = "short", realmMode = "omit" })
        names[index] = type(name) == "string" and name ~= "" and name or id
    end
    return names
end

local function RowModel(row, now)
    local model = Copy(row)
    model.toneKey = Core.FloatingFormat and Core.FloatingFormat.ToneKey(row.tone) or "text"
    if row.who then model.whoNames = WhoNames(row.who) end
    if row.value and Core.FloatingFormat then
        local text, toneKey, info = Core.FloatingFormat.Format(row.value, { now = now })
        model.valueText, model.valueToneKey, model.countdown = text, toneKey, info.countdown == true
        model.valueMuted = row.value.status == "stale"
    end
    return model
end

-- GetRows(frameID, options?) -> { rows, total, attentionCount, shownLimit,
-- sections, more?, state, errorCode? }.  Expired rows are filtered here
-- (options.now = server time) and taken out of total / attentionCount.
function F:GetRows(frameID, options)
    local frame = FeedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    options = type(options) == "table" and options or {}
    local now = type(options.now) == "number" and options.now or self._serverTime()
    local limit = self:GetRowLimit(frameID)
    local result = { rows = {}, total = 0, attentionCount = 0, shownLimit = limit, sections = {} }
    local providerID = frame.providerID
    local feed = self._feeds[providerID]
    if not self._providers[providerID] then
        result.state = "providerMissing"
        return result
    end
    if not feed then result.state = "pending"; return result end
    if feed.error then result.state, result.errorCode = "error", feed.error; return result end
    result.state = "ok"
    local expired, expiredAttention, attention, seenSection = 0, 0, 0, {}
    for _, row in ipairs(feed.rows) do
        if row.expiresAt and row.expiresAt <= now then
            expired = expired + 1
            if row.attention then expiredAttention = expiredAttention + 1 end
        elseif #result.rows < limit then
            local model = RowModel(row, now)
            result.rows[#result.rows + 1] = model
            if model.attention then attention = attention + 1 end
            if model.section and not seenSection[model.section] then
                seenSection[model.section] = true
                result.sections[#result.sections + 1] = model.section
            end
        end
    end
    result.total = math.max(feed.total - expired, #result.rows)
    result.attentionCount = math.max(feed.attentionCount - expiredAttention, attention)
    local hidden = result.total - #result.rows
    if hidden > 0 then
        result.more = { id = self.MORE_ROW_ID, count = hidden, text = Core:Text("FLOATING.FEED_MORE", hidden) }
    end
    return result
end

-- GetFeed(frameID, options?) -> frame metadata plus GetRows.
function F:GetFeed(frameID, options)
    local frame = FeedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    local result = self:GetRows(frameID, options)
    local info = self._info[frame.providerID] or {}
    local label = type(frame.label) == "table" and frame.label or {}
    result.frameID, result.kind, result.providerID = frameID, "feed", frame.providerID
    result.name = frame.name
    result.title = info.title or label.title or frame.providerID
    result.icon, result.defaultAnchor = info.icon, info.defaultAnchor
    result.visible = frame.visible ~= false
    result.shown = self._visible[frameID] == true
    if result.state == "providerMissing" then
        result.text, result.settingsText = Core:Text("FLOATING.PROVIDER_MISSING"), Core:Text("FLOATING.DETAIL_PROVIDER_MISSING")
    end
    return result
end

-- Activate(frameID, rowID, button): forwards a click.  "__more" is the
-- overflow footer; any other ID must be a row the provider last returned.
function F:Activate(frameID, rowID, button)
    local frame = FeedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    local descriptor = self._providers[frame.providerID]
    if not descriptor then return nil, "provider-missing" end
    if type(rowID) ~= "string" then return nil, "unknown-row" end
    if rowID ~= self.MORE_ROW_ID then
        local feed, known = self._feeds[frame.providerID], false
        for _, row in ipairs(feed and feed.rows or {}) do if row.id == rowID then known = true; break end end
        if not known then return nil, "unknown-row" end
    end
    button = type(button) == "string" and button ~= "" and button or "LeftButton"
    return Call(descriptor, "Activate", { rowID = rowID, button = button })
end

---------------------------------------------------------------------------
-- Lifecycle and contract events
---------------------------------------------------------------------------
local function IsFeeds(descriptor)
    return type(descriptor) == "table" and descriptor.name == F.CONTRACT and descriptor.kind == "provider"
end

-- Describe, ensure the frame, mark dirty.
function F:Attach(providerID)
    self:Describe(providerID)
    self:EnsureFrame(providerID)
    self:MarkDirty(providerID)
end

function F:Start()
    if self._started then return true end
    if not Core:IsInitialized() or not Readings() then return false end
    self._started = true
    Readings():Sanitize()
    self:DiscoverProviders()
    local ids = {}
    for providerID in pairs(self._providers) do ids[#ids + 1] = providerID end
    table.sort(ids)
    for _, providerID in ipairs(ids) do self:Attach(providerID) end
    return true
end

function F:OnProviderRegistered(descriptor)
    if not self._started or not IsFeeds(descriptor) then return end
    self:DiscoverProviders()
    local providerID = descriptor.providerID
    if not self._providers[providerID] then return end
    self._feeds[providerID], self._lastFetch[providerID] = nil, nil
    self:Attach(providerID)
    self:Notify(ProviderFrames(providerID), "provider-registered")
end

function F:OnProviderUnregistered(descriptor)
    if not self._started or not IsFeeds(descriptor) then return end
    local providerID = descriptor.providerID
    self:DiscoverProviders()
    if self._providers[providerID] then return end
    self._feeds[providerID], self._info[providerID], self._dirty[providerID], self._lastFetch[providerID] = nil, nil, nil, nil
    self:Notify(ProviderFrames(providerID), "provider-unregistered")
end

function F:OnProviderChanged(descriptor, change)
    if not self._started or not IsFeeds(descriptor) then return end
    local current = self._providers[descriptor.providerID]
    if not current or current.registrationRef ~= descriptor.registrationRef then return end
    if type(change) == "table" and change.labels == true then
        self:Describe(descriptor.providerID)
        self:Notify(ProviderFrames(descriptor.providerID), "labels")
    end
    self:MarkDirty(descriptor.providerID)
end

function F:OnEnteringWorld()
    if not self._started then return end
    self:MarkAllDirty()
end

Core.Events:Register("CORE_READY", F, function(owner) owner:Start() end)
Core.Events:Register("BUSINESS_CONTRACT_REGISTERED", F, function(owner, descriptor) owner:OnProviderRegistered(descriptor) end)
Core.Events:Register("BUSINESS_CONTRACT_UNREGISTERED", F, function(owner, descriptor) owner:OnProviderUnregistered(descriptor) end)
Core.Events:Register("BUSINESS_CONTRACT_CHANGED", F, function(owner, descriptor, change) owner:OnProviderChanged(descriptor, change) end)
-- Character switch only changes who-name rendering; consumers re-render.
Core.Events:Register("CHARACTER_UPDATED", F, function(owner)
    pcall(function()
        local frames = {}
        for _, id in ipairs(owner:GetFrameIDs()) do frames[id] = true end
        owner:Notify(frames, "character-changed")
    end)
end)

if CreateFrame then
    local frame = CreateFrame("Frame")
    F._frame = frame
    pcall(frame.RegisterEvent, frame, "PLAYER_ENTERING_WORLD")
    frame:SetScript("OnEvent", function() F:OnEnteringWorld() end)
end
if Core:IsInitialized() then F:Start() end
