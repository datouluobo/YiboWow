local Core = _G.YiboCore
if Core.FloatingReadings then return end

-- Consumer side of the `display.readings` v1 provider contract (design §3.2-3.7).
-- Owns: PinRef normalization and keys, frame/item data operations on
-- settings.floatingDisplay, provider discovery through Core.Contracts,
-- "current" scope resolution, batched and throttled Describe/Read, and the
-- per-item display model.  Pure logic: no WoW frames.  Readings live only in
-- memory; saved items hold the PinRef and the last label snapshot.
local R = {
    _providers = {}, _visible = {}, _readings = {}, _gone = {}, _invalid = {}, _validated = {},
    _dirty = {}, _dirtyLabels = {}, _lastRead = {}, _deferred = {}, _subscribers = {}, _nextToken = 0,
}
Core.FloatingReadings = R

R.CONTRACT = "display.readings"
R.VERSION = { major = 1 }
-- frames counts item frames only; feed frames (kind = "feed", owned by
-- Core.FloatingFeeds, one per display.feeds provider) have their own cap.
R.LIMITS = { frames = 10, itemsPerFrame = 12, items = 40, feedFrames = 20 }
R.READ_BATCH = 60
R.READ_INTERVAL = 0.5
R.SEARCH_GROUP_LIMIT = 10
R.OLD_RECORD_SECONDS = 7 * 86400
R.NAME_WIDTH = 24
R.SHORT_TITLE_WIDTH = 12
R.TITLE_WIDTH = 64
R.STATUSES = { ok = true, unrecorded = true, stale = true, notApplicable = true, error = true }
R.KINDS = { count = true, progress = true, state = true, text = true }

local SCOPE_KINDS = { character = true, current = true, account = true }

---------------------------------------------------------------------------
-- Clock and timer (injectable for specs)
---------------------------------------------------------------------------
local function DefaultClock() return (GetTime and GetTime()) or os.time() end
local function DefaultServerTime() return (GetServerTime and GetServerTime()) or time() end
local function DefaultTimer(delay, callback)
    if C_Timer and C_Timer.After then C_Timer.After(delay, callback) else callback() end
end
R._clock, R._serverTime, R._timer = DefaultClock, DefaultServerTime, DefaultTimer

-- SetClock(clock, serverTime, timer): any nil argument restores the default.
function R:SetClock(clock, serverTime, timer)
    self._clock = type(clock) == "function" and clock or DefaultClock
    self._serverTime = type(serverTime) == "function" and serverTime or DefaultServerTime
    self._timer = type(timer) == "function" and timer or DefaultTimer
end

local function Copy(value) return Core.Defaults:Copy(value) end

---------------------------------------------------------------------------
-- PinRef
---------------------------------------------------------------------------
local function Token(value, maxLength, pattern)
    return type(value) == "string" and value ~= "" and #value <= maxLength and value:match(pattern) ~= nil
end
local ASCII_ID = "^[%w_%-%.]+$"
local ASCII_OBJECT = "^[%w_%-%.:/]+$"

local function NormalizeScope(scope)
    if type(scope) ~= "table" or not SCOPE_KINDS[scope.kind] then return nil, "invalid-scope" end
    if scope.kind == "current" then return { kind = "current" } end
    if scope.kind == "character" then
        if not Token(scope.characterID, 128, "^[^|%c]+$") then return nil, "invalid-scope" end
        return { kind = "character", characterID = scope.characterID }
    end
    if not Token(scope.key, 64, ASCII_OBJECT) then return nil, "invalid-scope" end
    return { kind = "account", key = scope.key }
end
R.NormalizeScope = NormalizeScope

-- Returns a fresh normalized PinRef, or nil, code.
function R.NormalizeRef(ref)
    if type(ref) ~= "table" then return nil, "invalid-ref" end
    if not Token(ref.providerID, 96, "^[^:|%c]+:[^|%c]+$") then return nil, "invalid-provider" end
    if not Token(ref.itemType, 32, ASCII_ID) then return nil, "invalid-item-type" end
    local objectID = ref.objectID
    if type(objectID) == "number" then
        if objectID ~= objectID or objectID % 1 ~= 0 or objectID < -2147483648 or objectID > 2147483647 then
            return nil, "invalid-object"
        end
    elseif not Token(objectID, 64, ASCII_OBJECT) then
        return nil, "invalid-object"
    end
    if ref.variant ~= nil and not Token(ref.variant, 32, ASCII_ID) then return nil, "invalid-variant" end
    local scope, code = NormalizeScope(ref.scope)
    if not scope then return nil, code end
    return { providerID = ref.providerID, itemType = ref.itemType, objectID = objectID, variant = ref.variant, scope = scope }
end

local function Escape(value) return (tostring(value):gsub("%%", "%%25"):gsub("|", "%%7C")) end

-- Stable serialization; the dedupe key inside a frame.
function R.RefKey(ref)
    local normalized = R.NormalizeRef(ref)
    if not normalized then return nil end
    local scope = normalized.scope
    local scopeKey = scope.kind == "current" and "current"
        or scope.kind == "character" and ("c:" .. Escape(scope.characterID)) or ("a:" .. Escape(scope.key))
    local object = type(normalized.objectID) == "number" and ("n:" .. string.format("%d", normalized.objectID))
        or ("s:" .. Escape(normalized.objectID))
    return table.concat({ Escape(normalized.providerID), normalized.itemType, object, normalized.variant or "", scopeKey }, "|")
end

---------------------------------------------------------------------------
-- Store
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

local function CleanText(value, width)
    local Format = Core.FloatingFormat
    if type(value) ~= "string" then return nil end
    if Format then return (Format.Truncate(value, width)) end
    value = value:gsub("[%z\1-\31\127]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return value
end

local function NormalizeLabel(label)
    if type(label) ~= "table" then return {} end
    local result = {}
    for field, width in pairs({ title = R.TITLE_WIDTH, shortTitle = R.SHORT_TITLE_WIDTH,
        templateTitle = R.SHORT_TITLE_WIDTH, providerTitle = R.TITLE_WIDTH }) do
        local text = CleanText(label[field], width)
        if text and text ~= "" then result[field] = text end
    end
    return result
end

local function ItemCount(display)
    local count = 0
    for _, id in ipairs(display.frameOrder) do count = count + #display.frames[id].items end
    return count
end

local function IsFeed(frame) return type(frame) == "table" and frame.kind == "feed" end
R.IsFeedFrame = IsFeed

local function ItemFrameCount(display)
    local count = 0
    for _, id in ipairs(display.frameOrder) do if not IsFeed(display.frames[id]) then count = count + 1 end end
    return count
end

-- Feed frames: a provider ID, no items; one frame per provider.
local function SanitizeFeed(frame, providers)
    local providerID = frame.providerID
    if type(providerID) ~= "string" or not providerID:match("^[^:|%c]+:[^|%c]+$") or #providerID > 96
        or providers[providerID] then return false end
    providers[providerID] = true
    frame.items = {}
    if type(frame.label) ~= "table" then frame.label = {} end
    local title = CleanText(frame.label.title, R.TITLE_WIDTH)
    frame.label = { title = title ~= "" and title or nil }
    if type(frame.name) ~= "string" or frame.name == "" then frame.name = frame.label.title or providerID end
    if type(frame.visible) ~= "boolean" then frame.visible = true end
    for _, field in ipairs({ "layout", "appearance", "conditions" }) do
        if frame[field] ~= nil and type(frame[field]) ~= "table" then frame[field] = nil end
    end
    return true
end

-- Repairs frames and items in place: unknown frames are appended to the
-- order, invalid refs and in-frame duplicates dropped, limits enforced in
-- list order.  Feed frames survive with their providerID and count only
-- against LIMITS.feedFrames.  Idempotent; run before every data operation
-- and on start.
function R:Sanitize()
    local display = Store()
    if not display then return nil end
    local listed = {}
    for _, id in ipairs(display.frameOrder) do listed[id] = true end
    local extra = {}
    for id, frame in pairs(display.frames) do
        if type(id) == "string" and type(frame) == "table" and not listed[id] then extra[#extra + 1] = id end
    end
    table.sort(extra)
    for _, id in ipairs(extra) do display.frameOrder[#display.frameOrder + 1] = id end
    local order, total, itemFrames, feedFrames, feedProviders, kept = {}, 0, 0, 0, {}, {}
    for _, id in ipairs(display.frameOrder) do
        local frame = display.frames[id]
        if kept[id] then
            -- A repeated ID in the order: the first occurrence already decided.
        elseif IsFeed(frame) then
            if feedFrames < self.LIMITS.feedFrames and SanitizeFeed(frame, feedProviders) then
                feedFrames = feedFrames + 1
                order[#order + 1] = id
            else
                display.frames[id] = nil
            end
        elseif type(frame) == "table" and itemFrames < self.LIMITS.frames then
            itemFrames = itemFrames + 1
            order[#order + 1] = id
            frame.kind = nil
            if type(frame.name) ~= "string" or frame.name == "" then frame.name = Core:Text("FLOATING.DEFAULT_FRAME_NAME", itemFrames) end
            if type(frame.visible) ~= "boolean" then frame.visible = true end
            local items, seen = {}, {}
            for _, item in ipairs(type(frame.items) == "table" and frame.items or {}) do
                local ref = type(item) == "table" and R.NormalizeRef(item.ref)
                local key = ref and R.RefKey(ref)
                if key and not seen[key] and #items < self.LIMITS.itemsPerFrame and total < self.LIMITS.items then
                    seen[key], total = true, total + 1
                    items[#items + 1] = { ref = ref, label = NormalizeLabel(item.label) }
                end
            end
            frame.items = items
            for _, field in ipairs({ "layout", "appearance", "conditions" }) do
                if frame[field] ~= nil and type(frame[field]) ~= "table" then frame[field] = nil end
            end
        else
            display.frames[id] = nil
        end
        kept[id] = true
    end
    display.frameOrder = order
    return display
end

---------------------------------------------------------------------------
-- Subscribers
---------------------------------------------------------------------------
function R:Subscribe(callback)
    if type(callback) ~= "function" then return nil, "invalid-callback" end
    self._nextToken = self._nextToken + 1
    local token = self._nextToken
    self._subscribers[token] = callback
    return token
end

function R:Unsubscribe(token)
    if not self._subscribers[token] then return false end
    self._subscribers[token] = nil
    return true
end

-- Subscribers receive (frameIDs, reason); frameIDs is a sorted list.
function R:Notify(frameIDs, reason)
    local list = {}
    if frameIDs == true then
        local display = Store()
        for _, id in ipairs(display and display.frameOrder or {}) do list[#list + 1] = id end
    else
        for id in pairs(frameIDs or {}) do list[#list + 1] = id end
    end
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

---------------------------------------------------------------------------
-- Current character resolution
---------------------------------------------------------------------------
function R:GetCurrentCharacterID()
    local ok, id = pcall(Core.Characters.GetCurrentID, Core.Characters)
    return ok and type(id) == "string" and id ~= "" and id or nil
end

-- The ref a provider receives: "current" replaced by the current character.
function R:Resolve(ref)
    local normalized = R.NormalizeRef(ref)
    if not normalized then return nil, "invalid-ref" end
    if normalized.scope.kind == "current" then
        local characterID = self:GetCurrentCharacterID()
        if not characterID then return nil, "no-character" end
        normalized.scope = { kind = "character", characterID = characterID }
    end
    return normalized
end

---------------------------------------------------------------------------
-- Frame and item operations.  All return ok (or a value), or nil, code.
---------------------------------------------------------------------------
local function FrameName(name)
    if type(name) ~= "string" then return nil end
    name = CleanText(name, R.NAME_WIDTH)
    return name ~= "" and name or nil
end

local function GetFrame(frameID)
    local display = R:Sanitize()
    if not display then return nil, nil, "not-ready" end
    local frame = type(frameID) == "string" and display.frames[frameID]
    if not frame then return display, nil, "unknown-frame" end
    return display, frame
end

local function Changed(frameIDs, reason)
    if reason:match("^item%-") then
        local display = Store()
        for id in pairs(frameIDs) do
            local frame = display.frames[id]
            if frame.templateKey then frame.templateEdited = true end
        end
    end
    R:Notify(frameIDs, reason)
end

local function CreateItemFrame(display, name, items, templateProvider)
    if not display then return nil, "not-ready" end
    local itemFrames = ItemFrameCount(display)
    if itemFrames >= R.LIMITS.frames then return nil, "frame-limit" end
    if name ~= nil and not FrameName(name) then return nil, "invalid-name" end
    local highest = 0
    for id in pairs(display.frames) do
        local number = tonumber(tostring(id):match("^f(%d+)$"))
        if number and number > highest then highest = number end
    end
    local id = "f" .. (highest + 1)
    display.frames[id] = { name = FrameName(name) or Core:Text("FLOATING.DEFAULT_FRAME_NAME", itemFrames + 1),
        visible = true, items = items or {}, templateProvider = templateProvider,
        layout = Core.FloatingFrames:TemplateLayout() }
    display.frameOrder[#display.frameOrder + 1] = id
    Changed({ [id] = true }, "frame-created")
    return id
end

function R:CreateFrame(name)
    return CreateItemFrame(self:Sanitize(), name)
end

function R:RenameFrame(frameID, name)
    local _, frame, code = GetFrame(frameID)
    if not frame then return nil, code end
    name = FrameName(name)
    if not name then return nil, "invalid-name" end
    frame.name = name
    Changed({ [frameID] = true }, "frame-renamed")
    return true
end

function R:DeleteFrame(frameID)
    local display, frame, code = GetFrame(frameID)
    if not frame then return nil, code end
    if IsFeed(frame) then return nil, "feed-frame" end
    display.frames[frameID] = nil
    for index, id in ipairs(display.frameOrder) do
        if id == frameID then table.remove(display.frameOrder, index); break end
    end
    self._visible[frameID] = nil
    Changed({ [frameID] = true }, "frame-deleted")
    return true
end

-- MoveFrame(frameID, toIndex): settings-list order (frameOrder); feed
-- frames move like item frames.  Returns the clamped index.
function R:MoveFrame(frameID, toIndex)
    local display, frame, code = GetFrame(frameID)
    if not frame then return nil, code end
    if type(toIndex) ~= "number" or toIndex % 1 ~= 0 then return nil, "invalid-index" end
    local from
    for index, id in ipairs(display.frameOrder) do if id == frameID then from = index end end
    table.remove(display.frameOrder, from)
    toIndex = math.max(1, math.min(toIndex, #display.frameOrder + 1))
    table.insert(display.frameOrder, toIndex, frameID)
    if toIndex ~= from then Changed({ [frameID] = true }, "frame-moved") end
    return toIndex
end

-- CopyFrame(frameID, name?) -> new frameID, inserted after the source.  Items,
-- appearance and conditions are copied; the copy starts expanded.  Fails as
-- a whole when the copy would pass a limit.
function R:CopyFrame(frameID, name)
    local display, frame, code = GetFrame(frameID)
    if not frame then return nil, code end
    if IsFeed(frame) then return nil, "feed-frame" end
    if ItemFrameCount(display) >= self.LIMITS.frames then return nil, "frame-limit" end
    if ItemCount(display) + #frame.items > self.LIMITS.items then return nil, "total-limit" end
    local id, newCode = self:CreateFrame(FrameName(name) or frame.name)
    if not id then return nil, newCode end
    local copy = display.frames[id]
    copy.items = Copy(frame.items)
    for _, field in ipairs({ "appearance", "conditions" }) do
        if type(frame[field]) == "table" then copy[field] = Copy(frame[field]) end
    end
    local at
    for index, value in ipairs(display.frameOrder) do if value == frameID then at = index end end
    self:MoveFrame(id, (at or #display.frameOrder) + 1)
    local seen = {}
    for _, item in ipairs(copy.items) do
        local providerID = item.ref.providerID
        if not seen[providerID] then seen[providerID] = true; self:MarkDirty(providerID, { frameID = id }) end
    end
    Changed({ [id] = true }, "frame-copied")
    return id
end

local function IndexOf(frame, key, skip)
    for index, item in ipairs(frame.items) do
        if index ~= skip and R.RefKey(item.ref) == key then return index end
    end
end

-- AddItem(frameID, ref, label?) -> index
function R:AddItem(frameID, ref, label)
    local display, frame, code = GetFrame(frameID)
    if not frame then return nil, code end
    if IsFeed(frame) then return nil, "feed-frame" end
    local normalized, refCode = R.NormalizeRef(ref)
    if not normalized then return nil, refCode end
    if IndexOf(frame, R.RefKey(normalized)) then return nil, "duplicate" end
    if #frame.items >= self.LIMITS.itemsPerFrame then return nil, "item-limit" end
    if ItemCount(display) >= self.LIMITS.items then return nil, "total-limit" end
    frame.items[#frame.items + 1] = { ref = normalized, label = NormalizeLabel(label) }
    self:MarkDirty(normalized.providerID, { labels = true, frameID = frameID })
    Changed({ [frameID] = true }, "item-added")
    return #frame.items
end

local function ValidIndex(frame, index)
    return type(index) == "number" and index % 1 == 0 and index >= 1 and index <= #frame.items
end

function R:RemoveItem(frameID, index)
    local _, frame, code = GetFrame(frameID)
    if not frame then return nil, code end
    if not ValidIndex(frame, index) then return nil, "invalid-index" end
    table.remove(frame.items, index)
    Changed({ [frameID] = true }, "item-removed")
    return true
end

-- MoveItem(frameID, fromIndex, toIndex, toFrameID?): reorder, or move into
-- another frame (toIndex clamped to its end).
function R:MoveItem(frameID, fromIndex, toIndex, toFrameID)
    local display, frame, code = GetFrame(frameID)
    if not frame then return nil, code end
    if not ValidIndex(frame, fromIndex) then return nil, "invalid-index" end
    toFrameID = toFrameID or frameID
    local target = display.frames[toFrameID]
    if type(toFrameID) ~= "string" or not target then return nil, "unknown-frame" end
    if IsFeed(target) then return nil, "feed-frame" end
    if type(toIndex) ~= "number" or toIndex % 1 ~= 0 then return nil, "invalid-index" end
    local item = frame.items[fromIndex]
    if target ~= frame then
        if IndexOf(target, R.RefKey(item.ref)) then return nil, "duplicate" end
        if #target.items >= self.LIMITS.itemsPerFrame then return nil, "item-limit" end
    end
    table.remove(frame.items, fromIndex)
    toIndex = math.max(1, math.min(toIndex, #target.items + 1))
    table.insert(target.items, toIndex, item)
    if target ~= frame then self:MarkDirty(item.ref.providerID, { frameID = toFrameID }) end
    Changed({ [frameID] = true, [toFrameID] = true }, "item-moved")
    return toIndex
end

function R:SetItemScope(frameID, index, scope)
    local _, frame, code = GetFrame(frameID)
    if not frame then return nil, code end
    if not ValidIndex(frame, index) then return nil, "invalid-index" end
    local normalized, scopeCode = NormalizeScope(scope)
    if not normalized then return nil, scopeCode end
    local ref = Copy(frame.items[index].ref)
    ref.scope = normalized
    if IndexOf(frame, R.RefKey(ref), index) then return nil, "duplicate" end
    frame.items[index].ref = ref
    self:MarkDirty(ref.providerID, { frameID = frameID })
    Changed({ [frameID] = true }, "item-scope")
    return true
end

-- Frames that already hold this ref (exact key, including scope).
function R:FindRef(ref)
    local key = R.RefKey(ref)
    local display = Store()
    local result = {}
    if not key or not display then return result end
    for _, id in ipairs(display.frameOrder) do
        local frame = display.frames[id]
        if type(frame) == "table" and IndexOf(frame, key) then result[#result + 1] = id end
    end
    return result
end

local function CharacterRefs(characterID, remove, rename)
    local display = R:Sanitize()
    if not display or type(characterID) ~= "string" then return 0, {} end
    local count, frames = 0, {}
    local function Visit(id, items)
        if type(items) ~= "table" then return end
        for index = #items, 1, -1 do
            local item = items[index]
            local ref = type(item) == "table" and R.NormalizeRef(item.ref)
            if ref and ref.scope.kind == "character" and ref.scope.characterID == characterID then
                count, frames[id] = count + 1, true
                if rename then
                    ref.scope.characterID = rename
                    if IndexOf({ items = items }, R.RefKey(ref), index) then table.remove(items, index)
                    else item.ref = ref end
                elseif remove then table.remove(items, index) end
            end
        end
    end
    for _, id in ipairs(display.frameOrder) do
        local frame = display.frames[id]
        Visit(id, frame.items)
        if type(frame.templateLists) == "table" then
            for _, items in pairs(frame.templateLists) do Visit(id, items) end
        end
    end
    return count, frames
end

function R:CountCharacterRefs(characterID)
    return (CharacterRefs(characterID, false))
end

-- Character cleanup v2: items pinned to a deleted character.  "current" and
-- account refs are untouched.
function R:RemoveCharacterRefs(characterID)
    local count, frames = CharacterRefs(characterID, true)
    if count > 0 then Changed(frames, "character-removed") end
    return count
end

-- A legacy fallback ID promoted to the GUID keeps its pins.
function R:RenameCharacter(oldID, newID)
    if type(oldID) ~= "string" or type(newID) ~= "string" or oldID == newID then return 0 end
    local count, frames = CharacterRefs(oldID, false, newID)
    if count > 0 then Changed(frames, "character-renamed") end
    return count
end

---------------------------------------------------------------------------
-- Providers
---------------------------------------------------------------------------
function R:DiscoverProviders()
    local list = Core.Contracts:List(self.CONTRACT, self.VERSION) or {}
    local providers = {}
    for _, descriptor in ipairs(list) do providers[descriptor.providerID] = descriptor end
    self._providers = providers
    return providers
end

function R:GetProvider(providerID)
    return self._providers[providerID]
end

local function Call(descriptor, method, request)
    return Core.Contracts:Call(Core.NAME, descriptor, method, request)
end

-- One optional preset per provider. Never infer it from paged search results.
local function Template(descriptor)
    if not Core.Addons:IsAvailable(descriptor.owner) then return end
    local data = Call(descriptor, "FrameTemplate", { profiles = true })
    if type(data) == "table" and FrameName(data.name) and type(data.refs) == "table" and #data.refs > 0 then
        return data
    end
end

function R:FrameTemplates()
    local result = {}
    for _, descriptor in ipairs(Core.Contracts:List(self.CONTRACT, { major = 1, minMinor = 1 }) or {}) do
        local data = Template(descriptor)
        if data then result[#result + 1] = { descriptor = descriptor, name = FrameName(data.name) } end
    end
    return result
end

-- Keep only the active list in items: inactive pins must not trigger reads.
-- Archive edits, not defaults, so later provider revisions can take effect.
local function Matches(items, refs)
    if type(refs) ~= "table" or #items ~= #refs then return false end
    for i, item in ipairs(items) do
        if R.RefKey(item.ref) ~= R.RefKey(refs[i]) then return false end
    end
    return true
end

local function ProfileKey(data)
    local key = data and data.profileKey
    if type(key) == "string" and #key <= 64 and key:match("^[%w:_%-]+$") then return key end
end

function R:TemplateProfile(frame)
    local descriptor = frame.templateKey and self:GetProvider(frame.templateProvider)
    local data = descriptor and Template(descriptor)
    if data and ProfileKey(data) == frame.templateKey then return FrameName(data.profileName) or frame.templateKey end
end

local function SwitchProfile(id, frame, data, reset)
    local key = ProfileKey(data)
    if not key then return nil, "unavailable" end
    local old = frame.templateKey
    if not reset and not old and not Matches(frame.items, data.legacyRefs) and not Matches(frame.items, data.refs) then
        -- A manually edited legacy list has no trustworthy profile of origin.
        frame.templateKey, frame.templateEdited = key, true
        return true
    end
    if not reset and key == old and (frame.templateEdited or Matches(frame.items, data.refs)) then return true end
    local saved = type(frame.templateLists) == "table" and frame.templateLists or {}
    local custom = not reset and type(saved[key]) == "table" and saved[key]
    local source = custom or data.refs
    if #source > R.LIMITS.itemsPerFrame then return nil, "item-limit" end
    if ItemCount(Store()) - #frame.items + #source > R.LIMITS.items then return nil, "total-limit" end
    local items, seen, providers = {}, {}, {}
    for i, entry in ipairs(source) do
        if type(entry) ~= "table" then return nil, "invalid-ref" end
        local ref = R.NormalizeRef(custom and entry.ref or entry)
        if not ref or (not custom and ref.providerID ~= frame.templateProvider) then return nil, "invalid-ref" end
        local identity = R.RefKey(ref)
        if seen[identity] then return nil, "duplicate" end
        seen[identity], providers[ref.providerID] = true, true
        items[i] = { ref = ref, label = custom and NormalizeLabel(entry.label) or nil }
    end
    if old and old ~= key and frame.templateEdited then saved[old] = frame.items end
    saved[key] = nil
    frame.items, frame.templateLists = items, saved
    frame.templateKey, frame.templateEdited = key, custom and true or nil
    for provider in pairs(providers) do R:MarkDirty(provider, { frameID = id, labels = true }) end
    Changed({ [id] = true }, "template-changed")
    return true
end

local pendingTemplates = {}
function R:TemplateError(frame)
    local code = pendingTemplates[frame.templateProvider]
    if type(code) == "string" then return code end
end

local function SyncTemplate(descriptor)
    local display = Store()
    local provider = descriptor.providerID
    local previous = pendingTemplates[provider]
    pendingTemplates[provider] = nil
    for _, id in ipairs(display and display.frameOrder or {}) do
        local frame = display.frames[id]
        if frame.templateProvider == provider then
            local data = Template(descriptor)
            if not ProfileKey(data) then return end
            -- Keep placement undo/cancel scoped to the list captured on entry.
            if Core.FloatingLayout and Core.FloatingLayout:IsActive() then
                pendingTemplates[provider] = true
                return
            end
            local ok, code = SwitchProfile(id, frame, data)
            if not ok and code == "total-limit" then pendingTemplates[provider] = code end
            if previous ~= pendingTemplates[provider] then Changed({ [id] = true }, "template-availability") end
            return ok, code
        end
    end
end

function R:RetryTemplates()
    for provider in pairs(pendingTemplates) do
        local descriptor = self:GetProvider(provider)
        if descriptor then SyncTemplate(descriptor) else pendingTemplates[provider] = nil end
    end
end

R:Subscribe(function(_, reason)
    if reason == "item-removed" or reason == "frame-deleted" or reason == "character-removed" then
        R:RetryTemplates()
    end
end)

function R:ResetTemplate(id, expected)
    local _, frame = GetFrame(id)
    local descriptor = frame and self:GetProvider(frame.templateProvider)
    local data = descriptor and Template(descriptor)
    if not expected or ProfileKey(data) ~= expected then return nil, "unavailable" end
    return SwitchProfile(id, frame, data, true)
end

function R:ApplyFrameTemplate(descriptor)
    -- Recheck registration at click time, before touching settings.
    local data = Template(descriptor)
    if not data then return nil, "unavailable" end
    local display = Store()
    if not display then return nil, "not-ready" end
    local providerID = descriptor.providerID
    for _, id in ipairs(display.frameOrder) do
        local frame = display.frames[id]
        if not IsFeed(frame) and frame.templateProvider == providerID then
            if ProfileKey(data) then
                local ok, code = SwitchProfile(id, frame, data)
                if not ok then return nil, code end
            end
            return id
        end
    end
    if #data.refs > self.LIMITS.itemsPerFrame then return nil, "item-limit" end
    if ItemCount(display) + #data.refs > self.LIMITS.items then return nil, "total-limit" end
    local items, seen = {}, {}
    for index = 1, #data.refs do
        local ref = R.NormalizeRef(data.refs[index])
        if not ref or ref.providerID ~= providerID then return nil, "invalid-ref" end
        local key = R.RefKey(ref)
        if seen[key] then return nil, "duplicate" end
        items[index], seen[key] = { ref = ref }, true
    end
    local id, code = CreateItemFrame(display, data.name, items, providerID)
    if id then
        display.frames[id].templateKey = ProfileKey(data)
        self:MarkDirty(providerID, { labels = true, frameID = id })
    end
    return id, code
end

-- Visible frames, enabled store, started runtime: the only time Read runs.
local function Readable(display, frameID)
    return R._started and display.enabled ~= false and R._visible[frameID] == true
end

local function ForEachItem(providerID, callback)
    local display = Store()
    if not display then return end
    for _, id in ipairs(display.frameOrder) do
        local frame = display.frames[id]
        if type(frame) == "table" then
            for index, item in ipairs(frame.items or {}) do
                if item.ref.providerID == providerID then callback(id, frame, index, item, display) end
            end
        end
    end
end

-- MarkDirty(providerID, change): change.characterIDs / objectIDs filter the
-- refs; labels = true also re-describes; frameID limits to one frame.
-- A characterIDs filter only narrows character-scoped refs: account refs may
-- aggregate characters, so they are refreshed too.
function R:MarkDirty(providerID, change)
    change = type(change) == "table" and change or {}
    local characters, objects
    if type(change.characterIDs) == "table" then
        characters = {}
        for _, id in ipairs(change.characterIDs) do characters[tostring(id)] = true end
    end
    if type(change.objectIDs) == "table" then
        objects = {}
        for _, id in ipairs(change.objectIDs) do objects[tostring(id)] = true end
    end
    local readKeys, labelKeys = {}, {}
    ForEachItem(providerID, function(frameID, _, _, item, display)
        if change.frameID and change.frameID ~= frameID then return end
        local resolved = self:Resolve(item.ref)
        if not resolved then return end
        if objects and not objects[tostring(resolved.objectID)] then return end
        if characters and resolved.scope.kind == "character" and not characters[resolved.scope.characterID] then return end
        local key = R.RefKey(resolved)
        if change.labels then labelKeys[key] = true end
        if Readable(display, frameID) then readKeys[key] = true end
    end)
    local scheduled = false
    if next(readKeys) then
        local dirty = self._dirty[providerID] or {}
        for key in pairs(readKeys) do dirty[key] = true end
        self._dirty[providerID], scheduled = dirty, true
    end
    if next(labelKeys) then
        local dirty = self._dirtyLabels[providerID] or {}
        for key in pairs(labelKeys) do dirty[key] = true end
        self._dirtyLabels[providerID], scheduled = dirty, true
    end
    if scheduled then self:Schedule() end
    return scheduled
end

function R:MarkAllDirty(labels)
    local seen = {}
    local display = Store()
    for _, id in ipairs(display and display.frameOrder or {}) do
        for _, item in ipairs(display.frames[id].items or {}) do
            local providerID = item.ref.providerID
            if self._providers[providerID] and not seen[providerID] then
                seen[providerID] = true
                self:MarkDirty(providerID, { labels = labels })
            end
        end
    end
end

-- Same-frame coalescing: everything marked before the next frame is flushed once.
function R:Schedule()
    if self._scheduled or not self._started then return end
    self._scheduled = true
    self._timer(0, function() R._scheduled = nil; R:Flush() end)
end

-- Gather resolved refs for the keys, in frame order, deduplicated.
local function Collect(providerID, keys, includeHidden)
    local refs, seen = {}, {}
    ForEachItem(providerID, function(frameID, _, _, item, display)
        if not includeHidden and not Readable(display, frameID) then return end
        local resolved = R:Resolve(item.ref)
        local key = resolved and R.RefKey(resolved)
        if key and keys[key] and not seen[key] then
            seen[key] = true
            refs[#refs + 1] = resolved
        end
    end)
    return refs
end

local function Batches(refs, size, callback)
    for first = 1, #refs, size do
        local batch = {}
        for index = first, math.min(first + size - 1, #refs) do batch[#batch + 1] = refs[index] end
        callback(batch)
    end
end

local function FramesFor(providerID, keys)
    local frames = {}
    ForEachItem(providerID, function(frameID, _, _, item)
        local resolved = R:Resolve(item.ref)
        if resolved and keys[R.RefKey(resolved)] then frames[frameID] = true end
    end)
    return frames
end

local function ProviderFrames(providerID)
    local frames = {}
    ForEachItem(providerID, function(frameID) frames[frameID] = true end)
    return frames
end

function R:Describe(providerID, keys)
    local descriptor = self._providers[providerID]
    if not descriptor then return false end
    local refs = Collect(providerID, keys, true)
    local changed = {}
    Batches(refs, self.READ_BATCH, function(batch)
        local result = Call(descriptor, "Describe", { refs = batch })
        local items = type(result) == "table" and type(result.items) == "table" and result.items or nil
        if not items then return end
        for index, ref in ipairs(batch) do
            local key, entry = R.RefKey(ref), items[index]
            if type(entry) == "table" then
                if entry.gone == true then
                    self._gone[key] = true
                else
                    self._gone[key] = nil
                    local label = NormalizeLabel(entry)
                    ForEachItem(providerID, function(_, _, _, item)
                        local resolved = R:Resolve(item.ref)
                        if resolved and R.RefKey(resolved) == key and next(label) then item.label = Copy(label) end
                    end)
                end
                changed[key] = true
            end
        end
    end)
    return changed
end

local function ValidReading(reading)
    if type(reading) ~= "table" or not R.STATUSES[reading.status] then return nil end
    if reading.status == "ok" or reading.status == "stale" then
        if not R.KINDS[reading.kind] then return nil end
        local text = type(reading.text) == "string" and reading.text ~= ""
        if not text and reading.readyAt == nil then
            if (reading.kind == "count" or reading.kind == "progress") and type(reading.value) ~= "number" then return nil end
            if reading.kind == "progress" and type(reading.max) ~= "number" then return nil end
            if reading.kind == "state" and type(reading.stateKey) ~= "string" then return nil end
        end
    end
    return reading
end
R.ValidReading = ValidReading

function R:Read(providerID, keys)
    local descriptor = self._providers[providerID]
    if not descriptor then return {} end
    local refs = Collect(providerID, keys, false)
    local changed = {}
    if #refs == 0 then return changed end
    self._lastRead[providerID] = self._clock()
    Batches(refs, self.READ_BATCH, function(batch)
        local result, code = Call(descriptor, "Read", { refs = batch })
        local readings = type(result) == "table" and type(result.readings) == "table" and result.readings or nil
        for index, ref in ipairs(batch) do
            local key = R.RefKey(ref)
            local reading = readings and ValidReading(readings[index])
            if not reading then
                reading = { status = "error", code = readings and "invalid-reading" or tostring(code or "invalid-result") }
            end
            self._readings[key] = reading
            changed[key] = true
        end
    end)
    return changed
end

-- Preview(providerID, refs) -> { {text, toneKey, state} } for search result
-- rows in settings: one direct Read (refs ≤ READ_BATCH, "current" resolved),
-- formatted like a frame row; nothing is cached or persisted.
function R:Preview(providerID, refs)
    local descriptor = self._providers[providerID]
    local result = {}
    if not descriptor or type(refs) ~= "table" then return result end
    local batch, positions = {}, {}
    for index, ref in ipairs(refs) do
        local resolved = self:Resolve(ref)
        if resolved and #batch < self.READ_BATCH then batch[#batch + 1] = resolved; positions[#batch] = index end
    end
    if #batch == 0 then return result end
    local response = Call(descriptor, "Read", { refs = batch })
    local readings = type(response) == "table" and type(response.readings) == "table" and response.readings or {}
    local Format = Core.FloatingFormat
    for position, index in ipairs(positions) do
        local reading = ValidReading(readings[position])
        local entry = { state = reading and reading.status or "error", toneKey = "muted" }
        if reading and (reading.status == "ok" or reading.status == "stale") and Format then
            entry.text, entry.toneKey = Format.Format(reading, { now = self._serverTime() })
        elseif reading and reading.status == "unrecorded" then
            entry.text = Core:Text("FLOATING.UNRECORDED")
        else
            entry.text = Format and Format.EMPTY or "-"
        end
        result[index] = entry
    end
    return result
end

-- Optional Validate on provider registration: gone, or replacedBy (the
-- replacement keeps a saved "current" scope).
function R:Validate(providerID)
    local descriptor = self._providers[providerID]
    if not descriptor or self._validated[providerID] == descriptor.registrationRef then return end
    self._validated[providerID] = descriptor.registrationRef
    local items, refs = {}, {}
    ForEachItem(providerID, function(frameID, frame, index, item)
        local resolved = R:Resolve(item.ref)
        if resolved then items[#items + 1] = { frame = frame, item = item }; refs[#refs + 1] = resolved end
    end)
    if #refs == 0 then return end
    local offset = 0
    Batches(refs, self.READ_BATCH, function(batch)
        local base = offset
        offset = offset + #batch
        local result = Call(descriptor, "Validate", { refs = batch })
        if type(result) ~= "table" or type(result.results) ~= "table" then return end
        for index, ref in ipairs(batch) do
            local outcome = result.results[index]
            if outcome == "gone" then
                self._invalid[R.RefKey(ref)] = true
            elseif type(outcome) == "table" then
                local replacement = R.NormalizeRef(outcome.replacedBy)
                local entry = items[index + base]
                if replacement and entry then
                    if entry.item.ref.scope.kind == "current" then replacement.scope = { kind = "current" } end
                    local key = R.RefKey(replacement)
                    local frame = entry.frame
                    local position
                    for i, item in ipairs(frame.items) do if item == entry.item then position = i end end
                    if position and IndexOf(frame, key, position) then
                        table.remove(frame.items, position)
                    elseif position then
                        entry.item.ref = replacement
                    end
                end
            end
        end
    end)
end

-- Flush dirty labels (not throttled) and reads (throttled per provider).
function R:Flush()
    local frames = {}
    local labels = self._dirtyLabels
    self._dirtyLabels = {}
    for providerID, keys in pairs(labels) do
        local changed = self:Describe(providerID, keys)
        for frameID in pairs(changed and FramesFor(providerID, changed) or {}) do frames[frameID] = true end
    end
    local now = self._clock()
    local providers = {}
    for providerID in pairs(self._dirty) do providers[#providers + 1] = providerID end
    table.sort(providers)
    for _, providerID in ipairs(providers) do
        local last = self._lastRead[providerID]
        local wait = last and (last + self.READ_INTERVAL - now) or 0
        if wait > 0 then
            if not self._deferred[providerID] then
                self._deferred[providerID] = true
                self._timer(wait, function()
                    R._deferred[providerID] = nil
                    R:Flush()
                end)
            end
        else
            local keys = self._dirty[providerID]
            self._dirty[providerID] = nil
            local changed = self:Read(providerID, keys)
            for frameID in pairs(FramesFor(providerID, changed)) do frames[frameID] = true end
        end
    end
    self:Notify(frames, "readings")
end

---------------------------------------------------------------------------
-- Visibility (set by the frame layer: eye button, conditions, master switch)
---------------------------------------------------------------------------
function R:SetFrameVisible(frameID, visible)
    local display = Store()
    if not display or type(frameID) ~= "string" or not display.frames[frameID] then return nil, "unknown-frame" end
    visible = visible == true
    if (self._visible[frameID] == true) == visible then return true end
    self._visible[frameID] = visible or nil
    if visible then
        local seen = {}
        for _, item in ipairs(display.frames[frameID].items) do
            local providerID = item.ref.providerID
            if not seen[providerID] then
                seen[providerID] = true
                self:MarkDirty(providerID, { frameID = frameID })
            end
        end
    end
    return true
end

function R:IsFrameVisible(frameID)
    return self._visible[frameID] == true
end

---------------------------------------------------------------------------
-- Display model (design §3.5)
---------------------------------------------------------------------------
local function Muted(model)
    model.muted, model.toneKey = true, "muted"
end

local function BuildItem(self, frameID, index, item, options, currentID, now)
    local Format = Core.FloatingFormat
    local ref, label = item.ref, item.label or {}
    local model = {
        frameID = frameID, index = index, key = R.RefKey(ref), ref = Copy(ref), label = Copy(label),
        providerID = ref.providerID, providerTitle = label.providerTitle,
        title = (options.templateProvider == ref.providerID and label.templateTitle)
            or label.shortTitle or label.title or Core:Text("FLOATING.UNTITLED_ITEM"),
        text = "", toneKey = "text", hidden = false, muted = false, strike = false,
    }
    if not self._providers[ref.providerID] then
        model.state, model.text = "providerMissing", Core:Text("FLOATING.PROVIDER_MISSING")
        model.settingsText = Core:Text("FLOATING.DETAIL_PROVIDER_MISSING")
        Muted(model)
        return model
    end
    local resolved = self:Resolve(ref)
    if not resolved then model.state = "pending"; return model end
    model.resolvedRef = resolved
    local key = R.RefKey(resolved)
    if self._gone[key] or self._invalid[key] then
        model.state, model.hidden, model.settingsText = "gone", true, Core:Text("FLOATING.DETAIL_GONE")
        return model
    end
    local reading = self._readings[key]
    if not reading then model.state = "pending"; return model end
    local status = reading.status
    model.state, model.attention, model.icon = status, reading.attention == true, reading.icon
    if type(reading.detail) == "table" then
        local detail = {}
        for i = 1, math.min(6, #reading.detail) do
            if type(reading.detail[i]) == "string" then detail[#detail + 1] = Format and Format.Clean(reading.detail[i]) or reading.detail[i] end
        end
        model.detail = detail
    end
    model.observedAt = type(reading.observedAt) == "number" and reading.observedAt or nil
    if status == "ok" or status == "stale" then
        local info
        if Format then
            model.text, model.toneKey, info = Format.Format(reading, { now = now, countMode = options.countMode, progressMode = options.progressMode })
            model.template = Format.WidestTemplate(reading, { countMode = options.countMode, progressMode = options.progressMode })
            model.countdown = info.countdown == true
        end
        if status == "stale" then
            Muted(model)
            model.strike = not (type(reading.text) == "string" and reading.text ~= "")
            model.settingsText = Core:Text("FLOATING.DETAIL_STALE")
        elseif resolved.scope.kind == "character" and resolved.scope.characterID ~= currentID
            and model.observedAt and now - model.observedAt > self.OLD_RECORD_SECONDS then
            Muted(model)
            model.state = "old"
            model.settingsText = Core:Text("FLOATING.DETAIL_OLD_RECORD", math.floor((now - model.observedAt) / 86400))
        end
    elseif status == "unrecorded" then
        model.text = ref.providerID == options.templateProvider and Format.EMPTY or Core:Text("FLOATING.UNRECORDED")
        model.settingsText = Core:Text("FLOATING.DETAIL_UNRECORDED")
        Muted(model)
    elseif status == "notApplicable" then
        model.hidden = not options.showNotApplicable
        model.text, model.settingsText = Format and Format.EMPTY or "-", Core:Text("FLOATING.DETAIL_NOT_APPLICABLE")
        Muted(model)
    else
        model.text = Format and Format.EMPTY or "-"
        model.errorCode = tostring(reading.code or "error")
        model.settingsText = Core:Text("FLOATING.DETAIL_ERROR", model.errorCode)
        Muted(model)
    end
    return model
end

-- GetDisplay(frameID, options?) -> { frameID, name, visible, items = { model } }.
-- options: showNotApplicable, countMode, progressMode, now (server time).
-- The frame's appearance supplies defaults for the first three.
function R:GetDisplay(frameID, options)
    local display = Store()
    local frame = display and type(frameID) == "string" and display.frames[frameID]
    if type(frame) ~= "table" then return nil, "unknown-frame" end
    local appearance = type(frame.appearance) == "table" and frame.appearance or {}
    local defaults = type(display.defaults.appearance) == "table" and display.defaults.appearance or {}
    -- Built-in appearance defaults have one source: Core.FloatingFrames (§7.1).
    local builtin = Core.FloatingFrames and Core.FloatingFrames.APPEARANCE_DEFAULTS or {}
    options = type(options) == "table" and options or {}
    local resolved = { templateProvider = frame.templateProvider }
    for _, field in ipairs({ "showNotApplicable", "countMode", "progressMode" }) do
        local value = options[field]
        if value == nil then value = appearance[field] end
        if value == nil then value = defaults[field] end
        if value == nil then value = builtin[field] end
        resolved[field] = value
    end
    local now = type(options.now) == "number" and options.now or self._serverTime()
    local currentID = self:GetCurrentCharacterID()
    local result = { frameID = frameID, kind = IsFeed(frame) and "feed" or "items", name = frame.name, visible = frame.visible ~= false,
        shown = self._visible[frameID] == true, items = {} }
    for index, item in ipairs(frame.items or {}) do
        result.items[index] = BuildItem(self, frameID, index, item, resolved, currentID, now)
    end
    return result
end

function R:GetFrameOrder()
    local display = Store()
    return Copy(display and display.frameOrder or {})
end

---------------------------------------------------------------------------
-- Search aggregator
---------------------------------------------------------------------------
local function Lower(text) return type(text) == "string" and text:lower() or nil end

-- Words equal (case-insensitive) to a character name or short name become
-- characterIDs; the rest is the provider query.
function R:ParseSearch(text)
    local names = {}
    for _, character in ipairs(Core.Characters:GetAll() or {}) do
        for _, name in ipairs({ character.name, Core.Characters:GetDisplayName(character, "short") }) do
            local key = Lower(name)
            if key and key ~= "" then
                names[key] = names[key] or {}
                names[key][#names[key] + 1] = character.id
            end
        end
    end
    local characterIDs, seen, words = {}, {}, {}
    for word in tostring(text or ""):gmatch("%S+") do
        local ids = names[Lower(word)]
        if ids then
            for _, id in ipairs(ids) do
                if not seen[id] then seen[id] = true; characterIDs[#characterIDs + 1] = id end
            end
        else
            words[#words + 1] = word
        end
    end
    return table.concat(words, " "), characterIDs
end

-- Search(text, options?) -> { query, characterIDs, groups = { {providerID,
-- providerTitle, rows, nextCursor?, error?} } }; rows ≤ 10 per provider.
-- options: providerID (one source), characterIDs (added to the parsed names),
-- scopeKinds, cursor (passed to the provider; use with providerID), limit.
function R:Search(text, options)
    options = type(options) == "table" and options or {}
    local query, characterIDs = self:ParseSearch(text)
    if type(options.characterIDs) == "table" then
        local seen = {}
        for _, id in ipairs(characterIDs) do seen[id] = true end
        for _, id in ipairs(options.characterIDs) do
            if type(id) == "string" and not seen[id] then seen[id] = true; characterIDs[#characterIDs + 1] = id end
        end
    end
    local result = { query = query, characterIDs = characterIDs, groups = {} }
    local providers = {}
    for providerID in pairs(self._providers) do providers[#providers + 1] = providerID end
    table.sort(providers)
    local limit = math.min(tonumber(options.limit) or self.SEARCH_GROUP_LIMIT, self.SEARCH_GROUP_LIMIT)
    for _, providerID in ipairs(providers) do
        if not options.providerID or options.providerID == providerID then
            local descriptor = self._providers[providerID]
            local request = { query = query ~= "" and query or nil, limit = limit, profileKey = ProfileKey(options) }
            if #characterIDs > 0 then request.characterIDs = Copy(characterIDs) end
            if type(options.scopeKinds) == "table" then request.scopeKinds = Copy(options.scopeKinds) end
            if type(options.cursor) == "string" or type(options.cursor) == "number" then request.cursor = options.cursor end
            local response, code = Call(descriptor, "Search", request)
            local group = { providerID = providerID, providerTitle = descriptor.owner, rows = {} }
            if type(response) ~= "table" or type(response.rows) ~= "table" then
                group.error = tostring(code or "invalid-result")
            else
                for _, row in ipairs(response.rows) do
                    local ref = type(row) == "table" and R.NormalizeRef(row.ref)
                    if ref and ref.providerID == providerID and #group.rows < limit then
                        local label = NormalizeLabel(row)
                        group.rows[#group.rows + 1] = { ref = ref, title = label.title, shortTitle = label.shortTitle,
                            group = type(row.group) == "string" and row.group or nil }
                        if label.providerTitle then group.providerTitle = label.providerTitle end
                    end
                end
                if type(response.nextCursor) == "string" or type(response.nextCursor) == "number" then
                    group.nextCursor = response.nextCursor
                end
            end
            if #group.rows > 0 or group.error then result.groups[#result.groups + 1] = group end
        end
    end
    return result
end

---------------------------------------------------------------------------
-- Lifecycle and contract events
---------------------------------------------------------------------------
function R:Start()
    if self._started then return true end
    if not Core:IsInitialized() then return false end
    self._started = true
    self:Sanitize()
    self._currentID = self:GetCurrentCharacterID()
    self:DiscoverProviders()
    for providerID, descriptor in pairs(self._providers) do
        SyncTemplate(descriptor)
        self:Validate(providerID)
    end
    self:MarkAllDirty(true)
    return true
end

local function IsReadings(descriptor)
    return type(descriptor) == "table" and descriptor.name == R.CONTRACT and descriptor.kind == "provider"
end

function R:OnProviderRegistered(descriptor)
    if not self._started or not IsReadings(descriptor) then return end
    self:DiscoverProviders()
    local providerID = descriptor.providerID
    if not self._providers[providerID] then return end
    SyncTemplate(descriptor)
    self:Validate(providerID)
    self:MarkDirty(providerID, { labels = true })
    self:Notify(ProviderFrames(providerID), "provider-registered")
end

function R:OnProviderUnregistered(descriptor)
    if not self._started or not IsReadings(descriptor) then return end
    local providerID = descriptor.providerID
    self:DiscoverProviders()
    if self._providers[providerID] then return end
    pendingTemplates[providerID] = nil
    local prefix = Escape(providerID) .. "|"
    for _, store in ipairs({ self._readings, self._gone, self._invalid }) do
        for key in pairs(store) do if key:sub(1, #prefix) == prefix then store[key] = nil end end
    end
    self._dirty[providerID], self._dirtyLabels[providerID], self._validated[providerID] = nil, nil, nil
    self._lastRead[providerID] = nil
    self:Notify(ProviderFrames(providerID), "provider-unregistered")
end

function R:OnProviderChanged(descriptor, change)
    if not self._started or not IsReadings(descriptor) then return end
    local current = self._providers[descriptor.providerID]
    if not current or current.registrationRef ~= descriptor.registrationRef then return end
    change = type(change) == "table" and change or {}
    if change.labels then SyncTemplate(descriptor) end
    self:MarkDirty(descriptor.providerID, { characterIDs = change.characterIDs, objectIDs = change.objectIDs,
        labels = change.labels == true })
end

-- Re-resolve "current" refs; a different character means a full read.
function R:OnCharacterChanged()
    if not self._started then return end
    local currentID = self:GetCurrentCharacterID()
    if currentID == self._currentID then return end
    self._currentID = currentID
    self:MarkAllDirty(true)
    self:Notify(true, "character-changed")
end

Core.Events:Register("CORE_READY", R, function(owner) owner:Start() end)
Core.Events:Register("BUSINESS_CONTRACT_REGISTERED", R, function(owner, descriptor) owner:OnProviderRegistered(descriptor) end)
Core.Events:Register("BUSINESS_CONTRACT_UNREGISTERED", R, function(owner, descriptor) owner:OnProviderUnregistered(descriptor) end)
Core.Events:Register("BUSINESS_CONTRACT_CHANGED", R, function(owner, descriptor, change) owner:OnProviderChanged(descriptor, change) end)
-- CHARACTER_UPDATED / CHARACTER_ID_CHANGED use the non-isolated Fire:
-- never let a floating display error break character bookkeeping.
Core.Events:Register("CHARACTER_UPDATED", R, function(owner) pcall(owner.OnCharacterChanged, owner) end)
Core.Events:Register("CHARACTER_ID_CHANGED", R, function(owner, oldID, newID)
    pcall(owner.RenameCharacter, owner, oldID, newID)
    pcall(owner.OnCharacterChanged, owner)
end)

-- Zoning: refresh everything visible once (current refs re-resolved first).
function R:OnEnteringWorld()
    if not self._started then return end
    self:OnCharacterChanged()
    self:MarkAllDirty(false)
end
if CreateFrame then
    local frame = CreateFrame("Frame")
    R._frame = frame
    pcall(frame.RegisterEvent, frame, "PLAYER_ENTERING_WORLD")
    frame:SetScript("OnEvent", function() R:OnEnteringWorld() end)
end
if Core:IsInitialized() then R:Start() end
