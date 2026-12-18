local Addon, Core = _G.YiboCurrency, _G.YiboCore

-- `display.readings` v1 provider (Core floating display, API16).  Shared by
-- the Mists and Forever targets: every value comes from the target's own
-- catalog and Addon:GetValue, i.e. only from data this addon already cached.
-- Read never scans, queries the client, or writes SavedVariables.
--
-- PinRef:  providerID "YiboCurrency:readings"
--   itemType "currency" objectID = native currency ID
--   itemType "money"    objectID = "gold"
--   itemType "item"     objectID = item ID of a catalog item token
--   scope character (Core character ID) or account (key "account").
-- Account = sum over the characters the account page itself admits (Core's
-- hidden-character rule, this addon's snapshot admission and level filter;
-- all realms).  Characters without a value are never counted as zero: the
-- total stays "ok" with a detail line and muted tone, like the page's "?"
-- total.  No character value at all is "unrecorded".
local Readings = {
    PROVIDER = "YiboCurrency:readings", CONTRACT = "display.readings",
    ACCOUNT_KEY = "account", ATTENTION_RATIO = 0.9,
    SEARCH_LIMIT = 10, SEARCH_MAX = 50,
}
Addon.DisplayReadings = Readings

local ITEM_TYPES = { currency = true, money = true, item = true }

local function PositiveInteger(value)
    return type(value) == "number" and value > 0 and value % 1 == 0 and value <= 2147483647
end

-- Catalog entry ID for a ref object, or nil.
local function EntryID(itemType, objectID)
    if itemType == "money" then return objectID == "gold" and "money" or nil end
    if (itemType == "currency" or itemType == "item") and PositiveInteger(objectID) then
        return itemType .. ":" .. string.format("%d", objectID)
    end
end

-- itemType, objectID for a catalog entry, or nil.
local function ObjectFor(entry)
    if type(entry) ~= "table" then return nil end
    if entry.source == "money" then return "money", "gold" end
    if entry.source == "currency" and PositiveInteger(tonumber(entry.currencyID)) then return "currency", tonumber(entry.currencyID) end
    if entry.source == "item" and PositiveInteger(tonumber(entry.itemID)) then return "item", tonumber(entry.itemID) end
end
Readings.EntryID, Readings.ObjectFor = EntryID, ObjectFor

local function CatalogMap()
    local map, list = {}, {}
    local ok, catalog = pcall(Addon.GetCatalog, Addon)
    for _, entry in ipairs(ok and type(catalog) == "table" and catalog or {}) do
        if ObjectFor(entry) then map[entry.id] = entry; list[#list + 1] = entry end
    end
    return map, list
end

local function CanTotal(entry) return entry.totalAllowed ~= false end

-- Returns entry, scope for a ref this provider owns, or nil.
local function Resolve(ref, map)
    if type(ref) ~= "table" or ref.providerID ~= Readings.PROVIDER or not ITEM_TYPES[ref.itemType] then return nil end
    local entry = map[EntryID(ref.itemType, ref.objectID) or ""]
    local scope = ref.scope
    if not entry or type(scope) ~= "table" then return nil end
    if scope.kind == "account" then
        if scope.key ~= Readings.ACCOUNT_KEY or not CanTotal(entry) then return nil end
    elseif scope.kind ~= "character" or type(scope.characterID) ~= "string" or scope.characterID == "" then
        return nil
    end
    return entry, scope
end

function Readings:PinRef(entry, characterID)
    if not self.ref then return nil end
    local itemType, objectID = ObjectFor(entry)
    if not itemType then return nil end
    local scope
    if characterID == self.ACCOUNT_KEY then
        if not CanTotal(entry) then return nil end
        scope = { kind = "account", key = self.ACCOUNT_KEY }
    elseif type(characterID) == "string" and characterID ~= "" then
        scope = { kind = "character", characterID = characterID }
    else
        return nil
    end
    return { providerID = self.PROVIDER, itemType = itemType, objectID = objectID, scope = scope }
end

local function Label(entry, scope)
    local title = entry.title or entry.id
    local label = { title = title, shortTitle = entry.shortTitle or title, group = entry.expansion or entry.sourceType }
    if scope.kind == "account" then label.title = Addon:T("READINGS.ACCOUNT_TITLE", title) end
    return label
end

local function ProviderTitle() return Addon:T("CURRENCY.CURRENCY_OVERVIEW_370A71") end

---------------------------------------------------------------------------
-- Search
---------------------------------------------------------------------------
local function Matches(entry, query)
    if not query then return true end
    for _, text in ipairs({ entry.title, entry.shortTitle }) do
        if type(text) == "string" and text:lower():find(query, 1, true) then return true end
    end
    local _, objectID = ObjectFor(entry)
    return type(objectID) == "number" and tostring(objectID) == query
end

local function Shown(entry)
    local visible = Addon.IsVisible and Addon:IsVisible(entry)
    local monitored = Addon.IsMonitored and Addon:IsMonitored(entry)
    return visible == true or monitored == true
end

function Readings:Search(request)
    request = type(request) == "table" and request or {}
    local limit = math.floor(tonumber(request.limit) or self.SEARCH_LIMIT)
    limit = math.max(1, math.min(limit, self.SEARCH_MAX))
    local offset = math.max(0, math.floor(tonumber(request.cursor) or 0))
    local query = type(request.query) == "string" and request.query:gsub("^%s+", ""):gsub("%s+$", ""):lower() or ""
    if query == "" then query = nil end
    local kinds
    if type(request.scopeKinds) == "table" then
        kinds = {}
        for _, kind in ipairs(request.scopeKinds) do kinds[kind] = true end
    end
    local function Allowed(kind) return kinds == nil or kinds[kind] == true end

    local scopes, account = {}, false
    local requested = {}
    for _, id in ipairs(type(request.characterIDs) == "table" and request.characterIDs or {}) do
        if type(id) == "string" and Core.Characters:Get(id, { identityOnly = true }) then requested[#requested + 1] = id end
    end
    if #requested > 0 then
        if Allowed("character") then
            for _, id in ipairs(requested) do scopes[#scopes + 1] = { kind = "character", characterID = id } end
        end
    else
        local currentID = Core.Characters.GetCurrentID and Core.Characters:GetCurrentID()
        if Allowed("current") then scopes[#scopes + 1] = { kind = "current" }
        elseif Allowed("character") and type(currentID) == "string" then scopes[#scopes + 1] = { kind = "character", characterID = currentID } end
        account = Allowed("account")
    end

    local _, catalog = CatalogMap()
    local entries = {}
    for _, entry in ipairs(catalog) do
        if Matches(entry, query) and (query or Shown(entry)) then entries[#entries + 1] = entry end
    end
    if not query and #entries == 0 then entries = catalog end

    local rows, total = {}, 0
    local function Add(entry, scope)
        total = total + 1
        if total <= offset or #rows >= limit then return end
        local itemType, objectID = ObjectFor(entry)
        local label = Label(entry, scope)
        rows[#rows + 1] = { ref = { providerID = self.PROVIDER, itemType = itemType, objectID = objectID, scope = scope },
            title = label.title, shortTitle = label.shortTitle, group = label.group, providerTitle = ProviderTitle() }
    end
    for _, entry in ipairs(entries) do
        for _, scope in ipairs(scopes) do Add(entry, { kind = scope.kind, characterID = scope.characterID }) end
        if account and CanTotal(entry) then Add(entry, { kind = "account", key = self.ACCOUNT_KEY }) end
    end
    return { rows = rows, nextCursor = offset + #rows < total and (offset + #rows) or nil }
end

---------------------------------------------------------------------------
-- Describe
---------------------------------------------------------------------------
function Readings:Describe(request)
    local map = CatalogMap()
    local items = {}
    for index, ref in ipairs(type(request) == "table" and type(request.refs) == "table" and request.refs or {}) do
        local entry, scope = Resolve(ref, map)
        if entry then
            local label = Label(entry, scope)
            items[index] = { title = label.title, shortTitle = label.shortTitle, group = label.group, providerTitle = ProviderTitle() }
        else
            items[index] = { gone = true }
        end
    end
    return { items = items }
end

---------------------------------------------------------------------------
-- Read
---------------------------------------------------------------------------
local function Quantity(entry, value)
    if type(value) ~= "table" then return nil end
    local quantity
    if entry.source == "item" then quantity = value.total or value.carried or value.quantity else quantity = value.quantity end
    return type(quantity) == "number" and quantity or nil
end

-- Highest of holding-cap and weekly-cap ratios (cached cap fields only).
local function CapRatio(entry, value)
    if entry.source ~= "currency" or type(value) ~= "table" then return 0 end
    local ratio = 0
    local weeklyCap, weekly = tonumber(value.maxWeeklyQuantity), tonumber(value.weeklyQuantity)
    if weeklyCap and weeklyCap > 0 and weekly then ratio = math.max(ratio, weekly / weeklyCap) end
    local holdingCap, quantity = tonumber(value.maxQuantity), tonumber(value.quantity)
    if holdingCap and holdingCap > 0 and quantity then ratio = math.max(ratio, quantity / holdingCap) end
    return ratio
end

-- Value stamp first; then the target's own per-object stamp (Forever native
-- discovery and carried items); then the character snapshot time the page
-- header shows.
local function ObservedAt(projection, character, entry, value)
    local stamp = type(value) == "table" and value.observedAt or nil
    local store = Addon.Store
    if type(stamp) ~= "number" and entry.source == "currency" and store and type(store.GetNativeCurrency) == "function" then
        local ok, _, _, observed = pcall(store.GetNativeCurrency, store, character.id, entry.currencyID)
        if ok then stamp = observed end
    elseif type(stamp) ~= "number" and entry.source == "item" and store and type(store.GetCachedItemCount) == "function" then
        local ok, _, _, observed = pcall(store.GetCachedItemCount, store, character.id, entry.itemID)
        if ok then stamp = observed end
    end
    if type(stamp) ~= "number" and Addon.GetProjectionCharacterMeta then
        local ok, observed = pcall(Addon.GetProjectionCharacterMeta, Addon, character, projection)
        if ok then stamp = observed end
    end
    return type(stamp) == "number" and stamp > 0 and stamp or nil
end

-- One projection per Read batch: the same read model, Vault query and value
-- rules the account page uses for its cells and totals.
local function ReadValue(projection, character, entry)
    local ok, value, state = pcall(Addon.ProjectionValue, Addon, projection, character, entry)
    if not ok then return nil, "error" end
    local kind = Addon:ValueState(value, state)
    if (kind == "known" or kind == "bank") and Quantity(entry, value) ~= nil then return value, state, kind end
    return nil, state
end

local function Missing(state)
    if state == "unsupported" or state == "unverified" then return { status = "notApplicable" } end
    if state == "error" then return { status = "error", code = "read-failed" } end
    return { status = "unrecorded" }
end

-- Money: value stays copper (sorting); the text is this addon's own money
-- formatter.  A formatter result wider than Core's 16-column text budget
-- (Forever's "g s c" form for large balances) falls back to whole gold.
local function MoneyText(entry, quantity)
    if entry.source ~= "money" then return nil end
    local ok, text = pcall(Addon.FormatCompact, Addon, { quantity = quantity }, entry)
    text = ok and type(text) == "string" and text ~= "" and text or nil
    local Format = Core.FloatingFormat
    if text and Format and type(Format.DisplayWidth) == "function" and Format.DisplayWidth(Format.Clean(text)) > (Format.TEXT_WIDTH or 16) then
        local gold = math.floor(quantity / 10000)
        text = Addon:T("READINGS.GOLD_ONLY", type(Format.Count) == "function" and Format.Count(gold) or tostring(gold))
    end
    return text
end

local function Icon(entry)
    local ok, icon = pcall(Addon.GetIcon, Addon, entry)
    return ok and icon or nil
end

local function Detail(lines, text)
    if type(text) == "string" and text ~= "" and #lines < 6 then lines[#lines + 1] = text end
end

function Readings:ReadCharacter(projection, entry, character)
    if not character then return { status = "unrecorded" } end
    local value, state = ReadValue(projection, character, entry)
    if not value then return Missing(state) end
    local quantity = Quantity(entry, value)
    local detail = {}
    if Addon.FormatWeeklyProgress then Detail(detail, Addon:FormatWeeklyProgress(value, entry)) end
    if state ~= "known" and Addon.StateDescription then Detail(detail, Addon:StateDescription(value, state)) end
    local attention = CapRatio(entry, value) >= self.ATTENTION_RATIO
    -- Historical or incomplete sources stay "ok" (the balance is still the
    -- last recorded fact) but muted, matching the page cell colour.
    local tone = attention and "warn" or (state ~= "known" and "muted" or nil)
    return { status = "ok", kind = "count", value = quantity, text = MoneyText(entry, quantity),
        observedAt = ObservedAt(projection, character, entry, value), icon = Icon(entry),
        attention = attention or nil, tone = tone, detail = #detail > 0 and detail or nil }
end

-- The characters the account page itself would aggregate, across realms.
function Readings:AccountCharacters()
    local view = Core.AccountView
    local roster = view and type(view.GetVisibleCharacters) == "function" and view:GetVisibleCharacters() or Core.Characters:GetAll()
    local characters = roster or {}
    if Addon.GetEligibleCurrencyCharacters then characters = Addon:GetEligibleCurrencyCharacters(characters) or {} end
    local settings = Addon.GetSettings and Addon:GetSettings()
    local expression = settings and settings.levelExpr
    local filter = Core.LevelFilter
    if type(expression) == "string" and expression ~= "" and filter and type(filter.Compile) == "function" then
        local matcher = filter:Compile(expression)
        if matcher then
            local filtered = {}
            for _, character in ipairs(characters) do
                if matcher:Matches(character.level) then filtered[#filtered + 1] = character end
            end
            characters = filtered
        end
    end
    return characters
end

function Readings:ReadAccount(projection, entry, characters)
    if not CanTotal(entry) then return { status = "notApplicable" } end
    local total, confirmed, missing, incomplete, nearCap, oldest, newest = 0, 0, 0, false, 0, nil, nil
    for _, character in ipairs(characters) do
        local value, _, kind = ReadValue(projection, character, entry)
        if value then
            total, confirmed = total + Quantity(entry, value), confirmed + 1
            if kind == "bank" then incomplete = true end
            if CapRatio(entry, value) >= self.ATTENTION_RATIO then nearCap = nearCap + 1 end
            local stamp = ObservedAt(projection, character, entry, value)
            if stamp and (not oldest or stamp < oldest) then oldest = stamp end
            if stamp and (not newest or stamp > newest) then newest = stamp end
        else
            missing = missing + 1
        end
    end
    if confirmed == 0 then return { status = "unrecorded" } end
    local detail = {}
    Detail(detail, Addon:T("READINGS.ACCOUNT_CHARACTERS", confirmed))
    if missing > 0 then Detail(detail, Addon:T("READINGS.ACCOUNT_PARTIAL", missing)) end
    if incomplete then Detail(detail, Addon:T("CURRENCY.INCOMPLETE_PERSONAL_INVENTORY_87D2C2")) end
    if nearCap > 0 then Detail(detail, Addon:T("READINGS.ACCOUNT_NEAR_CAP", nearCap)) end
    -- Core prints observedAt (the oldest contributing snapshot); the newest
    -- one is added here when the range matters.
    if newest and oldest and newest ~= oldest and date then
        Detail(detail, Addon:T("READINGS.ACCOUNT_NEWEST", date("%Y-%m-%d %H:%M", newest)))
    end
    local attention = nearCap > 0
    return { status = "ok", kind = "count", value = total, text = MoneyText(entry, total),
        observedAt = oldest, icon = Icon(entry), attention = attention or nil,
        tone = attention and "warn" or ((missing > 0 or incomplete) and "muted" or nil), detail = detail }
end

function Readings:Read(request)
    local map = CatalogMap()
    local refs = type(request) == "table" and type(request.refs) == "table" and request.refs or {}
    local resolved, entries, seenEntries, characters, seenCharacters, account = {}, {}, {}, {}, {}, nil
    local function AddCharacter(character)
        if character and not seenCharacters[character.id] then
            seenCharacters[character.id] = character
            characters[#characters + 1] = character
        end
    end
    for index, ref in ipairs(refs) do
        local entry, scope = Resolve(ref, map)
        if entry then
            resolved[index] = { entry = entry, scope = scope }
            if not seenEntries[entry.id] then seenEntries[entry.id] = true; entries[#entries + 1] = entry end
            if scope.kind == "account" then
                if not account then
                    account = self:AccountCharacters()
                    for _, character in ipairs(account) do AddCharacter(character) end
                end
            else
                AddCharacter(Core.Characters:Get(scope.characterID, { identityOnly = true }))
            end
        end
    end
    local projection
    if #entries > 0 then
        local ok, result = pcall(Addon.GetCurrencyProjection, Addon, {}, characters, entries)
        projection = ok and result or nil
    end
    local readings = {}
    for index = 1, #refs do
        local item, ok, reading = resolved[index], true, nil
        if not item then
            reading = { status = "notApplicable" }
        elseif not projection then
            reading = { status = "error", code = "read-failed" }
        elseif item.scope.kind == "account" then
            ok, reading = pcall(self.ReadAccount, self, projection, item.entry, account)
        else
            ok, reading = pcall(self.ReadCharacter, self, projection, item.entry, seenCharacters[item.scope.characterID])
        end
        readings[index] = ok and reading or { status = "error", code = "read-failed" }
    end
    return { readings = readings }
end

---------------------------------------------------------------------------
-- Registration and change notification
---------------------------------------------------------------------------
function Readings:IsSupported()
    local core = Core
    return core and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(16)
        and type(core.HasCapability) == "function" and core:HasCapability("floating-display", 1)
        and core:HasCapability("business-item-actions", 5)
        and type(core.Contracts) == "table" and type(core.Contracts.Register) == "function"
        and type(core.Contracts.NotifyChanged) == "function" or false
end

-- Optional enhancement: an older Core prints one upgrade line and leaves
-- every other feature of the addon untouched.  Idempotent.
function Readings:Initialize()
    if self.ref then return true end
    if not self:IsSupported() then
        if not self.reported then self.reported = true; Addon:Print(Addon:T("READINGS.CORE_UPGRADE")) end
        return false
    end
    local ref, err = Core.Contracts:Register(Addon.NAME, { kind = "provider", name = self.CONTRACT,
        providerID = self.PROVIDER, version = { major = 1, minor = 0 },
        methods = {
            Search = function(request) return Readings:Search(request) end,
            Describe = function(request) return Readings:Describe(request) end,
            Read = function(request) return Readings:Read(request) end,
        } })
    if not ref then
        if not self.reported then self.reported = true; Addon:Print(Addon:T("READINGS.CORE_UPGRADE") .. " (" .. tostring(err) .. ")") end
        return false
    end
    self.ref = ref
    return true
end

-- characterID: a committed character snapshot; nil: catalog, admission or
-- freshness changed for everyone (labels are re-described as well).
function Readings:NotifyChanged(characterID)
    if not self.ref then return end
    local change = type(characterID) == "string" and { characterIDs = { characterID }, reason = "currency-changed" }
        or { labels = true, reason = "currency-changed" }
    Core.Contracts:NotifyChanged(Addon.NAME, self.ref, change)
end
