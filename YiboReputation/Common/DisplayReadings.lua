-- `display.readings` v1 provider (Core API16, floating-display:1) and the
-- matrix cell bindings that offer 固定到屏幕 (business-item-actions:5).
--
-- Reputation owns the data; Core only stores the PinRef and formats the
-- Reading. Every method reads the plugin's existing cache through the target
-- adapters (Addon:GetReadingCatalog / GetReadingFact / GetAccountReadingFact,
-- defined in <Target>/MatrixData.lua); nothing here scans the client.
--
-- PinRef: { providerID = "YiboReputation:readings", itemType = "reputation",
--           objectID = <faction ID>, scope = character | account }
-- Account scope exists only where the target records account-wide
-- reputations (Forever `isAccountWide`); elsewhere it reads notApplicable.
local Addon = _G.YiboReputation
local Readings = { PROVIDER = "YiboReputation:readings", ITEM_TYPE = "reputation", ACCOUNT_KEY = "account",
    REQUIRED_API = 16, ATTENTION_FRACTION = 0.95, SEARCH_LIMIT = 50, DEFAULT_LIMIT = 10 }
Addon.DisplayReadings = Readings

local function CoreRef() return _G.YiboCore end

---------------------------------------------------------------------------
-- Short titles: ≤ 6 CJK characters or ≤ 12 Latin characters (display width
-- 12, CJK counting 2). Cut on word boundaries when possible.
---------------------------------------------------------------------------
local SHORT_WIDTH = 12
local function Chars(text) return text:gmatch("[%z\1-\127\194-\244][\128-\191]*") end
local function CharWidth(char) return #char >= 3 and 2 or 1 end
local function Width(text)
    local columns = 0
    for char in Chars(text) do columns = columns + CharWidth(char) end
    return columns
end
local function Cut(text, limit)
    local parts, width = {}, 0
    for char in Chars(text) do
        local w = CharWidth(char)
        if width + w > limit then break end
        parts[#parts + 1], width = char, width + w
    end
    return (table.concat(parts):gsub("%s+$", ""))
end
function Readings.ShortTitle(name)
    if type(name) ~= "string" then return "" end
    if Width(name) <= SHORT_WIDTH then return name end
    local trimmed = name:gsub("^[Tt]he%s+", "")
    if Width(trimmed) <= SHORT_WIDTH then return trimmed end
    if trimmed:find(" ", 1, true) then
        local words, width = {}, 0
        for word in trimmed:gmatch("%S+") do
            local w = Width(word) + (#words > 0 and 1 or 0)
            if width + w > SHORT_WIDTH then break end
            words[#words + 1], width = word, width + w
        end
        if #words > 0 then return table.concat(words, " ") end
    end
    return Cut(trimmed, SHORT_WIDTH)
end

---------------------------------------------------------------------------
-- Catalog (target adapter, cached per data revision)
---------------------------------------------------------------------------
function Readings:Catalog()
    local revision = Addon._matrixDataRevision or 0
    if self._catalog and self._catalogRevision == revision then return self._catalog end
    local list, byID = {}, {}
    for _, entry in ipairs(Addon:GetReadingCatalog() or {}) do
        if type(entry.id) == "number" and type(entry.name) == "string" and entry.name ~= "" and not byID[entry.id] then
            local item = { id = entry.id, name = entry.name, lower = entry.name:lower(), shortTitle = Readings.ShortTitle(entry.name),
                group = entry.group, accountWide = entry.accountWide == true }
            list[#list + 1], byID[entry.id] = item, item
        end
    end
    table.sort(list, function(a, b) if a.name == b.name then return a.id < b.id end return a.name < b.name end)
    self._catalog, self._catalogRevision = { list = list, byID = byID }, revision
    return self._catalog
end

local function ProviderTitle() return Addon:T("PAGE.TITLE") end

local function ValidRef(ref)
    return type(ref) == "table" and ref.providerID == Readings.PROVIDER and ref.itemType == Readings.ITEM_TYPE
        and type(ref.objectID) == "number" and type(ref.scope) == "table"
end

function Readings:PinRef(characterID, factionID)
    if not self.ref or type(characterID) ~= "string" or type(factionID) ~= "number" then return nil end
    return { providerID = self.PROVIDER, itemType = self.ITEM_TYPE, objectID = factionID,
        scope = { kind = "character", characterID = characterID } }
end

---------------------------------------------------------------------------
-- Search({ query, characterIDs, scopeKinds, limit, cursor })
---------------------------------------------------------------------------
local function KindSet(scopeKinds)
    if type(scopeKinds) ~= "table" then return nil end
    local set = {}
    for key, value in pairs(scopeKinds) do
        if type(value) == "string" then set[value] = true elseif value == true and type(key) == "string" then set[key] = true end
    end
    return set
end

function Readings:Search(request)
    request = type(request) == "table" and request or {}
    local Core = CoreRef()
    local catalog = self:Catalog()
    local kinds = KindSet(request.scopeKinds)
    local wantCharacter = not kinds or kinds.character == true
    local wantAccount = not kinds or kinds.account == true
    local characters = {}
    if wantCharacter then
        if type(request.characterIDs) == "table" and #request.characterIDs > 0 then
            for _, id in ipairs(request.characterIDs) do
                if type(id) == "string" and Core.Characters:Get(id, { identityOnly = true }) then characters[#characters + 1] = id end
            end
        else
            local current = Core.Characters:GetCurrentID()
            if current then characters[1] = current end
        end
    end
    local query = type(request.query) == "string" and request.query:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    local matches = {}
    if query == "" then
        -- Common items first: the player's monitored (watched) factions.
        local seen = {}
        for _, id in ipairs(Addon:GetMonitoredFactions() or {}) do
            local item = catalog.byID[id]
            if item and not seen[id] then seen[id] = true; matches[#matches + 1] = item end
        end
        for _, item in ipairs(catalog.list) do if not seen[item.id] then matches[#matches + 1] = item end end
    else
        for _, item in ipairs(catalog.list) do
            if item.lower:find(query, 1, true) or (item.group and item.group:lower():find(query, 1, true)) then
                matches[#matches + 1] = item
            end
        end
    end
    local rows = {}
    for _, item in ipairs(matches) do
        for _, characterID in ipairs(characters) do
            rows[#rows + 1] = { ref = { providerID = self.PROVIDER, itemType = self.ITEM_TYPE, objectID = item.id,
                scope = { kind = "character", characterID = characterID } }, title = item.name, shortTitle = item.shortTitle, group = item.group }
        end
        if wantAccount and item.accountWide then
            rows[#rows + 1] = { ref = { providerID = self.PROVIDER, itemType = self.ITEM_TYPE, objectID = item.id,
                scope = { kind = "account", key = self.ACCOUNT_KEY } }, title = item.name, shortTitle = item.shortTitle, group = item.group }
        end
    end
    local limit = math.max(1, math.min(tonumber(request.limit) or self.DEFAULT_LIMIT, self.SEARCH_LIMIT))
    local offset = math.max(0, math.floor(tonumber(request.cursor) or 0))
    local page = {}
    for index = offset + 1, math.min(#rows, offset + limit) do page[#page + 1] = rows[index] end
    return { rows = page, nextCursor = offset + limit < #rows and (offset + limit) or nil }
end

---------------------------------------------------------------------------
-- Describe({ refs })
---------------------------------------------------------------------------
function Readings:Describe(request)
    local catalog, items = self:Catalog(), {}
    for index, ref in ipairs(type(request) == "table" and type(request.refs) == "table" and request.refs or {}) do
        if not ValidRef(ref) then
            items[index] = { gone = true }
        else
            local item = catalog.byID[ref.objectID]
            local title = item and item.name or Addon:T("MATRIX.UNKNOWN_REPUTATION", ref.objectID)
            items[index] = { title = title, shortTitle = item and item.shortTitle or Readings.ShortTitle(title),
                group = item and item.group or nil, providerTitle = ProviderTitle() }
        end
    end
    return { items = items }
end

---------------------------------------------------------------------------
-- Read({ refs }) -> Reading per ref, from cached snapshots only.
-- attention: true when a non-maximum level is at least 95% complete.
-- Reputation never expires, so an old or offline snapshot is status "ok"
-- with observedAt (Core mutes records older than 7 days); `fact.stale` only
-- adds a detail line. Adapter facts:
--   { status = "ok", label, value?, max?, complete?, rank?, accountWide?, stale?, observedAt }
--   { status = "unrecorded" | "notApplicable" | "error", code? }
---------------------------------------------------------------------------
local function FormatTime(stamp)
    if type(stamp) ~= "number" then return nil end
    return date and date("%m-%d %H:%M", stamp) or tostring(stamp)
end

function Readings.BuildReading(fact)
    if type(fact) ~= "table" then return { status = "error", code = "no-fact" } end
    if fact.status ~= "ok" then
        return { status = fact.status or "error", code = fact.code, observedAt = fact.observedAt }
    end
    local label = fact.label or Addon:T("STATE.UNKNOWN")
    local reading = { status = fact.status, observedAt = fact.observedAt, text = label, detail = {} }
    local detail = reading.detail
    detail[#detail + 1] = Addon:T("READINGS.DETAIL_STANDING", label)
    local value, maximum = fact.value, fact.max
    if fact.complete then
        reading.kind, reading.tone = "progress", "good"
        reading.max = (type(maximum) == "number" and maximum > 0) and maximum or 1
        reading.value = reading.max
        detail[#detail + 1] = Addon:T("READINGS.DETAIL_MAXED")
    elseif type(value) == "number" and type(maximum) == "number" and maximum > 0 then
        reading.kind, reading.value, reading.max = "progress", value, maximum
        local fraction = value / maximum
        reading.attention = fraction >= Readings.ATTENTION_FRACTION or nil
        detail[#detail + 1] = Addon:T("READINGS.DETAIL_PROGRESS", value, maximum, math.floor(math.max(0, math.min(1, fraction)) * 100))
    else
        reading.kind = "text"
    end
    if not fact.complete and type(fact.rank) == "number" and fact.rank <= 3 then reading.tone = "bad" end
    if fact.accountWide then detail[#detail + 1] = Addon:T("READINGS.DETAIL_ACCOUNT") end
    if fact.stale then detail[#detail + 1] = Addon:T("STATE.STALE") end
    local observed = FormatTime(fact.observedAt)
    if observed then detail[#detail + 1] = Addon:T("READINGS.DETAIL_OBSERVED", observed) end
    return reading
end

function Readings:Read(request)
    local readings, cache = {}, {}
    for index, ref in ipairs(type(request) == "table" and type(request.refs) == "table" and request.refs or {}) do
        local fact
        if not ValidRef(ref) then
            fact = { status = "error", code = "invalid-ref" }
        elseif ref.scope.kind == "character" and type(ref.scope.characterID) == "string" then
            fact = Addon:GetReadingFact(ref.scope.characterID, ref.objectID, cache)
        elseif ref.scope.kind == "account" and ref.scope.key == self.ACCOUNT_KEY and Addon.GetAccountReadingFact then
            fact = Addon:GetAccountReadingFact(ref.objectID)
        else
            fact = { status = "notApplicable", code = "unsupported-scope" }
        end
        readings[index] = Readings.BuildReading(fact)
    end
    return { readings = readings }
end

-- Stable method table: re-registration with the same callbacks is idempotent.
Readings.methods = {
    Search = function(request) return Readings:Search(request) end,
    Describe = function(request) return Readings:Describe(request) end,
    Read = function(request) return Readings:Read(request) end,
}

---------------------------------------------------------------------------
-- Gate, registration, change notification
---------------------------------------------------------------------------
function Readings:IsSupported()
    local Core = CoreRef()
    return Core and type(Core.CheckAPIVersion) == "function" and Core:CheckAPIVersion(self.REQUIRED_API)
        and type(Core.HasCapability) == "function" and Core:HasCapability("floating-display", 1)
        and Core:HasCapability("business-item-actions", 5)
        and Core.Contracts and type(Core.Contracts.Register) == "function" and type(Core.Contracts.NotifyChanged) == "function"
        and Core.BusinessItemActions and type(Core.BusinessItemActions.Bind) == "function"
        and type(Core.BusinessItemActions.Handle) == "function" and type(Core.BusinessItemActions.Unbind) == "function"
        and type(Core.BusinessItemActions.TooltipLines) == "function"
        and Core.Characters and type(Core.Characters.Get) == "function" and type(Core.Characters.GetCurrentID) == "function"
        or false
end

-- Optional enhancement: an older Core prints one upgrade line per session and
-- leaves every other Reputation feature running. No local fallback.
function Readings:Initialize()
    if self.ref then return true end
    if not self:IsSupported() then
        if not self.upgradeNotified then
            self.upgradeNotified = true
            Addon:Print(Addon:T("READINGS.CORE_UPGRADE"))
        end
        return false
    end
    local Core = CoreRef()
    local ref = Core.Contracts:Register(Addon.NAME, { kind = "provider", name = "display.readings", providerID = self.PROVIDER,
        version = { major = 1, minor = 0 }, methods = self.methods })
    if not ref then return false end
    self.ref = ref
    -- Mists commits fire this event after every snapshot change; Forever
    -- forwards its commits through Addon:NotifyChanged(characterID).
    if Core.Events and type(Core.Events.Register) == "function" then
        Core.Events:Register("YIBO_REPUTATION_SNAPSHOT_CHANGED", self, self.OnSnapshotChanged)
    end
    return true
end

function Readings.OnSnapshotChanged(self, payload)
    if type(payload) == "table" then self:NotifyChanged(payload.characterID) end
end

function Readings:NotifyChanged(characterID)
    if not self.ref or type(characterID) ~= "string" then return false end
    return CoreRef().Contracts:NotifyChanged(Addon.NAME, self.ref, { characterIDs = { characterID } }) == true
end

---------------------------------------------------------------------------
-- Matrix cells: one hit frame per character cell carrying the item-actions
-- binding. `intentFor(character)` adds the Action Center intent (Mists goal
-- targets); the pin payload is added whenever the provider is registered.
---------------------------------------------------------------------------
function Readings:BindCells(row, node, characters, intentFor)
    local Core = CoreRef()
    local actions = Core and Core.BusinessItemActions
    row.goalHits = row.goalHits or {}
    for _, hit in ipairs(row.goalHits) do
        hit:Hide()
        if actions and actions.Unbind then actions:Unbind(hit) end
    end
    if not actions or node.kind ~= "faction" then return end
    local pinnable = self.ref ~= nil
    if not pinnable and not intentFor then return end
    for i, character in ipairs(characters) do
        local cell = row.cells and row.cells[i + 1]
        if cell then
            local hit = row.goalHits[i]
            if not hit then
                hit = CreateFrame("Button", nil, row)
                Core.UITheme:BindTooltip(hit)
                row.goalHits[i] = hit
            end
            hit:ClearAllPoints(); hit:SetAllPoints(cell); hit:SetFrameLevel(row:GetFrameLevel() + 2)
            hit:RegisterForClicks("AnyUp")
            local options = { owner = Addon.NAME, ctrlLeftSafe = true, reservedButtons = { LeftButton = true, RightButton = true } }
            local intent = intentFor and intentFor(character)
            if intent then options.GetIntent = function() return intent end end
            local pin = pinnable and self:PinRef(character.id, node.factionID)
            if pin then
                options.payloads = { pin = function() return pin end }
                options.label = node.title
            end
            actions:Bind(hit, options)
            hit:SetScript("OnClick", function(control, button)
                if actions:Handle(control, button) then return end
                local original = row:GetScript("OnClick"); if original then original(row, button) end
            end)
            hit:SetScript("OnEnter", function(control)
                local lines = {}
                local display = row.displays and row.displays[i]
                for _, text in ipairs(display and display.details or {}) do lines[#lines + 1] = { kind = "text", text = text } end
                Core.UITheme:ShowTooltip(control, node.title, actions:TooltipLines(lines, control))
            end)
            hit:Show()
        end
    end
end
