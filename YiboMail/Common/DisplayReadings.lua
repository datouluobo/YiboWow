local Addon = _G.YiboMail
-- `display.readings` v1 provider (YiboCore API16, floating-display:1).
-- Reads only Mail's cached snapshots; never scans or opens the mailbox.
-- itemTypes: unread (letters still holding attachments or collectable gold),
-- expiry (earliest estimated expiry), newMail (Mail's new-mail notice rule).
-- objectID is always "self"; scope is a Core character or { kind = "account",
-- key = "account" } (visible account characters).
local Display = { PROVIDER = "YiboMail:readings", OBJECT = "self", ACCOUNT_KEY = "account",
    TYPES = { "unread", "expiry", "newMail" }, ATTENTION_SECONDS = 3 * 86400, URGENT_SECONDS = 86400,
    MAX_DETAIL = 6, MAX_SEARCH = 50 }
Addon.DisplayReadings = Display

local KNOWN_TYPES = { unread = true, expiry = true, newMail = true }
local VALID_SCAN = { known = true, ["known-empty"] = true, partial = true }
local TITLE_KEYS = {
    unread = { "DISPLAY.UNREAD_TITLE", "DISPLAY.UNREAD_SHORT", "DISPLAY.ACCOUNT_UNREAD_TITLE", "DISPLAY.ACCOUNT_UNREAD_SHORT" },
    expiry = { "DISPLAY.EXPIRY_TITLE", "DISPLAY.EXPIRY_SHORT", "DISPLAY.ACCOUNT_EXPIRY_TITLE", "DISPLAY.ACCOUNT_EXPIRY_SHORT" },
    newMail = { "DISPLAY.NEW_MAIL_TITLE", "DISPLAY.NEW_MAIL_SHORT", "DISPLAY.ACCOUNT_NEW_MAIL_TITLE", "DISPLAY.ACCOUNT_NEW_MAIL_SHORT" },
}

---------------------------------------------------------------------------
-- Gate and registration
---------------------------------------------------------------------------
function Display:IsCoreSupported(core)
    core = core or Addon.Core
    return core ~= nil and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(16)
        and core:HasCapability("floating-display", 1) and core:HasCapability("business-item-actions", 5)
        and core.Contracts ~= nil and type(core.Contracts.Register) == "function"
        and type(core.Contracts.NotifyChanged) == "function"
        and core.BusinessItemActions ~= nil and type(core.BusinessItemActions.Bind) == "function"
end

-- Optional enhancement: an older Core prints one upgrade line and leaves the
-- base mail features untouched.  Repeated calls never register twice.
function Display:Initialize()
    if self.ref then return true end
    local core = Addon.Core
    if not self:IsCoreSupported(core) then
        if not self.reportedUnsupported then self.reportedUnsupported = true; Addon:Print(Addon:T("DISPLAY.CORE_REQUIRED")) end
        return nil, "core-unsupported"
    end
    self.definition = self.definition or { name = "display.readings", kind = "provider", providerID = self.PROVIDER,
        version = { major = 1, minor = 0 }, methods = {
            Search = function(request) return Display:Search(request) end,
            Describe = function(request) return Display:Describe(request) end,
            Read = function(request) return Display:Read(request) end,
        } }
    local ref, err = core.Contracts:Register(Addon.NAME, self.definition)
    if not ref then return nil, err end
    self.ref = ref
    self.listener = self.listener or function(_, payload) Display:OnMailChanged(payload) end
    Addon.Items.Events:Register(self, self.listener)
    return true
end

function Display:Shutdown()
    self.generation = (self.generation or 0) + 1
    if Addon.Items and self.listener then Addon.Items.Events:Unregister(self, self.listener) end
    if self.ref then local ref = self.ref; self.ref = nil; Addon.Core.Contracts:Unregister(Addon.NAME, ref) end
end

function Display:IsReady() return self.ref ~= nil end

-- Mail publications are emitted after the scan/collection batch commits, one
-- payload per character; Core coalesces same-frame notifications.
function Display:OnMailChanged(payload)
    if not self.ref then return end
    local change = { reason = "mail-snapshot-changed" }
    if type(payload) == "table" and type(payload.characterID) == "string" and payload.characterID ~= "" then
        change.characterIDs = { payload.characterID }
    end
    Addon.Core.Contracts:NotifyChanged(Addon.NAME, self.ref, change)
end

-- A countdown that reaches zero must turn into "expired", not Core's "ready":
-- one shared timer re-notifies at the earliest future expiry last read.
function Display:WatchExpiry(at)
    if not at or not (C_Timer and C_Timer.After) then return end
    if self.expiryAt and self.expiryAt <= at and self.expiryAt > Addon:Now() then return end
    self.expiryAt = at
    self.generation = (self.generation or 0) + 1
    local generation = self.generation
    C_Timer.After(math.max(1, at - Addon:Now() + 1), function()
        if Display.generation ~= generation or not Display.ref then return end
        Display.expiryAt = nil
        Addon.Core.Contracts:NotifyChanged(Addon.NAME, Display.ref, { reason = "mail-expiry-reached" })
    end)
end

---------------------------------------------------------------------------
-- PinRef
---------------------------------------------------------------------------
function Display:Ref(itemType, characterID)
    local scope = characterID and { kind = "character", characterID = characterID } or { kind = "account", key = self.ACCOUNT_KEY }
    return { providerID = self.PROVIDER, itemType = itemType, objectID = self.OBJECT, scope = scope }
end

-- Pin payload for an account-page control; nil while the provider is not
-- registered, so the binding offers no pin operation.
function Display:PinRef(itemType, characterID)
    if not self.ref or not KNOWN_TYPES[itemType] then return nil end
    return self:Ref(itemType, characterID)
end

function Display:Label(itemType, account)
    local keys = TITLE_KEYS[itemType]
    return keys and Addon:T(keys[account and 3 or 1]) or nil
end

local function ValidRef(ref)
    if type(ref) ~= "table" or ref.providerID ~= Display.PROVIDER or not KNOWN_TYPES[ref.itemType]
        or ref.objectID ~= Display.OBJECT or ref.variant ~= nil or type(ref.scope) ~= "table" then return false end
    if ref.scope.kind == "account" then return ref.scope.key == Display.ACCOUNT_KEY end
    return ref.scope.kind == "character" and type(ref.scope.characterID) == "string" and ref.scope.characterID ~= ""
end

---------------------------------------------------------------------------
-- Snapshot facts (cached data only)
---------------------------------------------------------------------------
local function CharacterName(character)
    local core = Addon.Core
    local name = character and core.Characters:FormatName(character, { nameMode = "short" })
    return name or (character and character.name) or Addon:T("UI.TEXT_0400")
end

-- Pending = a visible letter that still holds attachments or gold that is not
-- cash-on-delivery: what the collection queue can take from the inbox.
local function IsPending(mail)
    return #(mail.attachments or {}) > 0 or ((tonumber(mail.money) or 0) > 0 and (tonumber(mail.cod) or 0) == 0)
end

-- Mail's notice rule (ActionTodo): observed, not opened by the player and
-- not already acknowledged; or a client arrival signal awaiting a scan.
local function IsNewMail(mail)
    return mail.state == "observed" and not mail.openedByUser and not mail.noticeHandled
end

-- Facts for one character.  status follows Mail's own query state:
--   no successful scan -> unrecorded; current-character scan error -> error;
--   closed-mailbox "stale" keeps the last observation (ok + observedAt);
--   partial is a lower bound (ok + partial flag).
function Display:Facts(characterID)
    local snapshot = Addon.db and Addon.db.byCharacter[characterID]
    local coverage = snapshot and snapshot.coverage
    local arrival = Addon.db and Addon.db.mailArrivalSignals[characterID]
    local facts = { characterID = characterID, pending = 0, newMail = 0, unknownExpiry = 0, mails = 0,
        arrivalPending = arrival and arrival.awaitingScan == true or false }
    local recorded = type(coverage) == "table" and VALID_SCAN[coverage.status] and type(coverage.observedAt) == "number"
        and type(snapshot.visibleKeys) == "table"
    local state = Addon.Items:GetState(characterID)
    facts.mailStatus = state and state.status
    if state and state.status == "error" then
        facts.status = "error"
    elseif recorded then
        facts.status = "ok"
    else
        facts.status = "unrecorded"
    end
    facts.recorded = recorded and true or false
    if not recorded then
        if facts.arrivalPending then facts.arrivalObservedAt = arrival.observedAt end
        return facts
    end
    facts.observedAt = coverage.observedAt
    facts.partial = coverage.status == "partial"
    facts.currentCount, facts.totalCount = coverage.currentCount, coverage.totalCount
    for _, key in ipairs(snapshot.visibleKeys) do
        local mail = snapshot.records[key]
        if mail then
            facts.mails = facts.mails + 1
            if IsPending(mail) then facts.pending = facts.pending + 1 end
            if IsNewMail(mail) then facts.newMail = facts.newMail + 1 end
            local expiry = tonumber(mail.expiresAtEstimate)
            if expiry and expiry > 0 then
                if not facts.expiry or expiry < facts.expiry then facts.expiry = expiry end
            else facts.unknownExpiry = facts.unknownExpiry + 1 end
        end
    end
    if facts.arrivalPending then facts.arrivalObservedAt = arrival.observedAt end
    return facts
end

local function PartialLine(facts)
    return Addon:T("DISPLAY.DETAIL_PARTIAL", tonumber(facts.currentCount) or 0, tonumber(facts.totalCount) or 0)
end

local function ExpiryTone(remaining)
    if remaining <= Display.URGENT_SECONDS then return "bad" end
    if remaining <= Display.ATTENTION_SECONDS then return "warn" end
    return nil
end

-- Fills kind/value fields of an expiry reading from the earliest expiry.
local function ApplyExpiry(reading, expiry, unknown, now)
    if expiry then
        local remaining = expiry - now
        reading.kind = "state"
        if remaining <= 0 then
            reading.stateKey, reading.text, reading.tone, reading.attention = "waiting", Addon:T("DISPLAY.EXPIRED"), "bad", true
        else
            reading.stateKey, reading.readyAt = "waiting", expiry
            reading.tone = ExpiryTone(remaining)
            reading.attention = remaining <= Display.ATTENTION_SECONDS or nil
            Display:WatchExpiry(expiry)
        end
    elseif unknown > 0 then
        reading.kind, reading.text, reading.tone = "text", Addon:T("UI.TEXT_0398"), "muted"
    else
        reading.kind, reading.stateKey = "state", "none"
    end
end

---------------------------------------------------------------------------
-- Readings
---------------------------------------------------------------------------
function Display:ReadCharacter(itemType, characterID, now)
    local facts = self:Facts(characterID)
    if facts.status == "error" then return { status = "error", code = "mail-scan-error", observedAt = facts.observedAt } end
    if itemType == "newMail" then
        if not facts.recorded and not facts.arrivalPending then return { status = "unrecorded" } end
        local reading = { status = "ok", kind = "state", observedAt = facts.observedAt or facts.arrivalObservedAt }
        if facts.newMail > 0 then
            reading.stateKey, reading.text = "ready", Addon:T("DISPLAY.NEW_MAIL_COUNT", facts.newMail)
            reading.tone, reading.attention = "good", true
        elseif facts.arrivalPending then
            reading.stateKey, reading.text = "ready", Addon:T("DISPLAY.NEW_MAIL_PENDING")
            reading.tone, reading.attention = "good", true
            reading.detail = { Addon:T("UI.TEXT_0446") }
        else
            reading.stateKey = "none"
        end
        return reading
    end
    if not facts.recorded then return { status = "unrecorded" } end
    local reading = { status = "ok", observedAt = facts.observedAt }
    if itemType == "unread" then
        reading.kind, reading.value = "count", facts.pending
    else
        ApplyExpiry(reading, facts.expiry, facts.unknownExpiry, now)
    end
    if facts.partial then reading.detail = { PartialLine(facts) } end
    return reading
end

function Display:AccountCharacters()
    local core = Addon.Core
    local ok, list = pcall(core.AccountView.GetVisibleCharacters, core.AccountView, { identityOnly = true })
    return ok and type(list) == "table" and list or {}
end

local function AddDetail(detail, line)
    if #detail < Display.MAX_DETAIL then detail[#detail + 1] = line end
end

-- Account: sum (unread), earliest (expiry) or count of characters
-- (newMail) over visible characters with a successful scan.  Unscanned,
-- partial and failed characters are named in the detail notes.
function Display:ReadAccount(itemType, now)
    local recorded, unscanned, partial, failed, oldest = {}, 0, 0, 0, nil
    for _, character in ipairs(self:AccountCharacters()) do
        local facts = self:Facts(character.id)
        facts.character = character
        if facts.recorded then
            recorded[#recorded + 1] = facts
            if facts.partial then partial = partial + 1 end
            if facts.status == "error" then failed = failed + 1 end
            if not oldest or facts.observedAt < oldest then oldest = facts.observedAt end
        elseif facts.status == "error" then failed = failed + 1
        elseif itemType == "newMail" and facts.arrivalPending then
            recorded[#recorded + 1] = facts
            local at = tonumber(facts.arrivalObservedAt)
            if at and (not oldest or at < oldest) then oldest = at end
        else unscanned = unscanned + 1 end
    end
    if #recorded == 0 then
        if failed > 0 then return { status = "error", code = "mail-scan-error" } end
        return { status = "unrecorded" }
    end
    local reading, detail = { status = "ok", observedAt = oldest }, {}
    if itemType == "unread" then
        local total = 0
        for _, facts in ipairs(recorded) do total = total + facts.pending end
        reading.kind, reading.value = "count", total
        for _, facts in ipairs(recorded) do
            if facts.pending > 0 then AddDetail(detail, Addon:T("DISPLAY.DETAIL_CHARACTER_COUNT", CharacterName(facts.character), facts.pending)) end
        end
    elseif itemType == "expiry" then
        local earliest, unknown
        for _, facts in ipairs(recorded) do
            if facts.expiry and (not earliest or facts.expiry < earliest.expiry) then earliest = facts end
            unknown = (unknown or 0) + facts.unknownExpiry
        end
        ApplyExpiry(reading, earliest and earliest.expiry, unknown or 0, now)
        if earliest then AddDetail(detail, Addon:T("DISPLAY.DETAIL_EARLIEST", CharacterName(earliest.character))) end
    else
        local characters = 0
        for _, facts in ipairs(recorded) do
            if facts.newMail > 0 or facts.arrivalPending then
                characters = characters + 1
                AddDetail(detail, facts.newMail > 0 and Addon:T("DISPLAY.DETAIL_CHARACTER_NEW", CharacterName(facts.character), facts.newMail)
                    or Addon:T("DISPLAY.DETAIL_CHARACTER_PENDING", CharacterName(facts.character)))
            end
        end
        reading.kind = "state"
        if characters > 0 then
            reading.stateKey, reading.text = "ready", Addon:T("DISPLAY.NEW_MAIL_CHARACTERS", characters)
            reading.tone, reading.attention = "good", true
        else reading.stateKey = "none" end
    end
    -- Coverage notes stay last so they survive the six-line detail limit.
    local notes = {}
    if unscanned > 0 then notes[#notes + 1] = Addon:T("DISPLAY.DETAIL_UNSCANNED", unscanned) end
    if partial > 0 then notes[#notes + 1] = Addon:T("DISPLAY.DETAIL_PARTIAL_CHARACTERS", partial) end
    if failed > 0 then notes[#notes + 1] = Addon:T("DISPLAY.DETAIL_FAILED", failed) end
    while #detail + #notes > self.MAX_DETAIL do table.remove(detail) end
    for _, line in ipairs(notes) do detail[#detail + 1] = line end
    if #detail > 0 then reading.detail = detail end
    return reading
end

function Display:ReadOne(ref, now)
    if not ValidRef(ref) then return { status = "error", code = "unknown-ref" } end
    if ref.scope.kind == "account" then return self:ReadAccount(ref.itemType, now) end
    return self:ReadCharacter(ref.itemType, ref.scope.characterID, now)
end

function Display:Read(request)
    local refs = type(request) == "table" and type(request.refs) == "table" and request.refs or {}
    local readings, now = {}, Addon:Now()
    for index, ref in ipairs(refs) do readings[index] = self:ReadOne(ref, now) end
    return { readings = readings }
end

---------------------------------------------------------------------------
-- Describe and Search
---------------------------------------------------------------------------
function Display:Labels(itemType, account)
    local keys = TITLE_KEYS[itemType]
    return { title = Addon:T(keys[account and 3 or 1]), shortTitle = Addon:T(keys[account and 4 or 2]),
        group = Addon:T("DISPLAY.GROUP"), providerTitle = Addon:T("DISPLAY.PROVIDER_TITLE") }
end

function Display:Describe(request)
    local refs = type(request) == "table" and type(request.refs) == "table" and request.refs or {}
    local items = {}
    for index, ref in ipairs(refs) do
        items[index] = ValidRef(ref) and self:Labels(ref.itemType, ref.scope.kind == "account") or { gone = true }
    end
    return { items = items }
end

local function Wanted(scopeKinds, kind)
    if type(scopeKinds) ~= "table" then return true end
    if scopeKinds[kind] == true then return true end
    for _, value in ipairs(scopeKinds) do if value == kind then return true end end
    return false
end

local function Matches(query, labels, itemType)
    if not query then return true end
    local text = string.lower(table.concat({ labels.title, labels.shortTitle, labels.group, labels.providerTitle, itemType }, " "))
    for word in query:gmatch("%S+") do
        if not text:find(word, 1, true) then return false end
    end
    return true
end

-- Rows: each requested character's three items, or "current" when no
-- character is named, then the account items.  cursor is a row offset.
function Display:Search(request)
    request = type(request) == "table" and request or {}
    local query = type(request.query) == "string" and request.query:match("^%s*(.-)%s*$") or ""
    query = query ~= "" and string.lower(query) or nil
    local limit = math.max(1, math.min(self.MAX_SEARCH, math.floor(tonumber(request.limit) or self.MAX_SEARCH)))
    local offset = math.max(0, math.floor(tonumber(request.cursor) or 0))
    local scopes = {}
    if type(request.characterIDs) == "table" and #request.characterIDs > 0 then
        local seen = {}
        for _, id in ipairs(request.characterIDs) do
            if type(id) == "string" and id ~= "" and not seen[id]
                and Addon.Core.Characters:Get(id, { identityOnly = true }) then
                seen[id] = true
                scopes[#scopes + 1] = { kind = "character", characterID = id }
            end
        end
    elseif Wanted(request.scopeKinds, "current") then
        scopes[#scopes + 1] = { kind = "current" }
    end
    if Wanted(request.scopeKinds, "account") then scopes[#scopes + 1] = { kind = "account", key = self.ACCOUNT_KEY } end
    local all = {}
    for _, scope in ipairs(scopes) do
        if scope.kind == "current" or Wanted(request.scopeKinds, scope.kind) then
            for _, itemType in ipairs(self.TYPES) do
                local labels = self:Labels(itemType, scope.kind == "account")
                if Matches(query, labels, string.lower(itemType)) then
                    all[#all + 1] = { ref = { providerID = self.PROVIDER, itemType = itemType, objectID = self.OBJECT, scope = scope },
                        title = labels.title, shortTitle = labels.shortTitle, group = labels.group, providerTitle = labels.providerTitle }
                end
            end
        end
    end
    local rows = {}
    for index = offset + 1, math.min(#all, offset + limit) do rows[#rows + 1] = all[index] end
    return { rows = rows, nextCursor = offset + limit < #all and (offset + limit) or nil }
end
