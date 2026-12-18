local Addon, Core = _G.YiboCurrency, _G.YiboCore

-- `action.opportunities` v1 provider (行动中心重做方案 §4, §7.3 防遗忘：
-- 货币接近上限).  Shared by the Mists and Forever targets.
--
-- providerID "YiboCurrency:opportunities", one interest type:
--   "YiboCurrency:currency-cap" (default on) - a holding cap or weekly cap
--   is at 90% or more, so further gains would be wasted.
--     * current character: one opportunity per currency, scope "character",
--       priority 1 at >= 95%, 2 at >= 90%;
--     * other characters (the characters the account page admits): one
--       opportunity per character listing its capped currencies in detail,
--       scope "account", priority 2.
--   kind "do" ("花掉/使用 X"), actions { "openSource" }; at most 3 per
--   evaluation (current character first), detail at most 6 lines.
--   baseKey "currency:<id>" (a multi-currency character row uses the sorted
--   IDs joined by "+"), so an ignored currency stays ignored at another
--   quantity.
--
-- Cap data: only cached cap fields count (maxQuantity, maxWeeklyQuantity with
-- weeklyQuantity), through the same projection, value rules and ratio as the
-- `display.readings` provider.  MoP records them; Forever's native discovery
-- records balances only, so Forever returns nothing until cap data exists.
--
-- Triggers: TaskHub's Context has no currency trigger, so the provider
-- declares "login" and "bags"; a committed currency snapshot reaches TaskHub
-- through NotifyChanged (BUSINESS_CONTRACT_CHANGED -> TaskHub refresh).
-- Evaluate never scans, queries the client or writes SavedVariables.
--
-- Optional: needs Core API16 and business-providers:1.  An older Core leaves
-- the provider unregistered; the addon's own minimum Core stays API13.
local Opportunities = {
    PROVIDER = "YiboCurrency:opportunities", CONTRACT = "action.opportunities",
    INTEREST = "YiboCurrency:currency-cap",
    ATTENTION_RATIO = 0.9, URGENT_RATIO = 0.95, LIMIT = 3, DETAIL_LINES = 6,
    TRIGGERS = { "login", "bags" },
}
Addon.Opportunities = Opportunities

local function Readings() return Addon.DisplayReadings end

local function Number(value)
    if type(BreakUpLargeNumbers) == "function" then
        local ok, text = pcall(BreakUpLargeNumbers, value)
        if ok and type(text) == "string" then return text end
    end
    return string.format("%d", value)
end

-- Holding and weekly ratios from cached cap fields (same rule as
-- DisplayReadings' CapRatio, kept apart so the detail can name the cap).
local function Ratios(value)
    local holding, weekly = 0, 0
    local weeklyCap, earned = tonumber(value.maxWeeklyQuantity), tonumber(value.weeklyQuantity)
    if weeklyCap and weeklyCap > 0 and earned then weekly = earned / weeklyCap end
    local holdingCap, quantity = tonumber(value.maxQuantity), tonumber(value.quantity)
    if holdingCap and holdingCap > 0 and quantity then holding = quantity / holdingCap end
    return holding, weekly
end

local function CapText(value)
    local parts = {}
    local holdingCap, weeklyCap = tonumber(value.maxQuantity), tonumber(value.maxWeeklyQuantity)
    local holding, weekly = Ratios(value)
    if weeklyCap and weeklyCap > 0 and weekly >= Opportunities.ATTENTION_RATIO then
        parts[#parts + 1] = Addon:T("FORMAT.WEEKLY", Number(tonumber(value.weeklyQuantity)), Number(weeklyCap))
    end
    if holdingCap and holdingCap > 0 and (holding >= Opportunities.ATTENTION_RATIO or #parts == 0) then
        parts[#parts + 1] = Addon:T("FORMAT.HOLDING", Number(tonumber(value.quantity) or 0), Number(holdingCap))
    end
    return table.concat(parts, " · ")
end

-- Native currency catalog entries only; items and money have no cap.
local function CurrencyEntries()
    local ok, catalog = pcall(Addon.GetCatalog, Addon)
    local result = {}
    for _, entry in ipairs(ok and type(catalog) == "table" and catalog or {}) do
        if entry.source == "currency" and tonumber(entry.currencyID) then result[#result + 1] = entry end
    end
    return result
end

-- Capped currencies of one character: { entry, value, ratio } sorted by
-- ratio (highest first), then currency ID.
local function Capped(projection, character, entries)
    local list = {}
    for _, entry in ipairs(entries) do
        local ok, value, state = pcall(Addon.ProjectionValue, Addon, projection, character, entry)
        if ok and type(value) == "table" then
            local kind = Addon:ValueState(value, state)
            if kind == "known" or kind == "bank" then
                local holding, weekly = Ratios(value)
                local ratio = math.max(holding, weekly)
                if ratio >= Opportunities.ATTENTION_RATIO then
                    list[#list + 1] = { entry = entry, value = value, ratio = ratio }
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.ratio ~= b.ratio then return a.ratio > b.ratio end
        return tonumber(a.entry.currencyID) < tonumber(b.entry.currencyID)
    end)
    return list
end

local function Title(entry) return entry.title or entry.shortTitle or entry.id end

local function CurrentOpportunity(characterID, item)
    local currencyID = string.format("%d", tonumber(item.entry.currencyID))
    return {
        id = Opportunities.PROVIDER .. ":" .. currencyID .. ":" .. characterID,
        baseKey = "currency:" .. currencyID,
        kind = "do", interestID = Opportunities.INTEREST,
        title = Addon:T("OPPORTUNITIES.SPEND", Title(item.entry)),
        priority = item.ratio >= Opportunities.URGENT_RATIO and 1 or 2,
        scope = "character", who = { characterID }, forWhom = { characterID },
        detail = { CapText(item.value) }, actions = { "openSource" },
    }, { entryID = item.entry.id, characterID = characterID }
end

local function OtherOpportunity(character, list)
    local ids, detail = {}, {}
    for _, item in ipairs(list) do ids[#ids + 1] = string.format("%d", tonumber(item.entry.currencyID)) end
    local sorted = {}
    for index, id in ipairs(ids) do sorted[index] = id end
    table.sort(sorted, function(a, b) return tonumber(a) < tonumber(b) end)
    for _, item in ipairs(list) do
        if #detail >= Opportunities.DETAIL_LINES then break end
        detail[#detail + 1] = Addon:T("OPPORTUNITIES.DETAIL_LINE", Title(item.entry), CapText(item.value))
    end
    local title = #list == 1 and Addon:T("OPPORTUNITIES.SPEND", Title(list[1].entry))
        or Addon:T("OPPORTUNITIES.SPEND_MANY", Title(list[1].entry), #list)
    return {
        id = Opportunities.PROVIDER .. ":character:" .. character.id,
        baseKey = "currency:" .. table.concat(sorted, "+"),
        kind = "do", interestID = Opportunities.INTEREST, title = title,
        priority = 2, scope = "account", who = { character.id }, forWhom = { character.id },
        detail = detail, actions = { "openSource" },
    }, { entryID = list[1].entry.id, characterID = character.id }
end

local function Enabled(request)
    for _, interest in ipairs(type(request) == "table" and type(request.interests) == "table" and request.interests or {}) do
        if type(interest) == "table" and interest.id == Opportunities.INTEREST then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Contract methods
---------------------------------------------------------------------------
function Opportunities:GetInterestTypes()
    return { types = { { id = self.INTEREST, title = Addon:T("OPPORTUNITIES.INTEREST_TITLE"),
        description = Addon:T("OPPORTUNITIES.INTEREST_DESCRIPTION"), defaultEnabled = true, priority = 2 } } }
end

function Opportunities:GetTriggers()
    local triggers = {}
    for index, trigger in ipairs(self.TRIGGERS) do triggers[index] = trigger end
    return { triggers = triggers }
end

function Opportunities:Evaluate(request)
    local focus = self.focus or {}
    self.focus = focus
    if not Enabled(request) then return { opportunities = {}, complete = true } end
    local entries = CurrencyEntries()
    if #entries == 0 then return { opportunities = {}, complete = true } end
    local context = type(request.context) == "table" and request.context or {}
    local currentID = type(context.characterID) == "string" and context.characterID ~= "" and context.characterID
        or Core.Characters:GetCurrentID()
    local current = type(currentID) == "string" and Core.Characters:Get(currentID, { identityOnly = true }) or nil
    local characters, others = {}, {}
    if current then characters[1] = current end
    local readings = Readings()
    for _, character in ipairs(readings and readings:AccountCharacters() or {}) do
        if character.id ~= currentID then characters[#characters + 1], others[#others + 1] = character, character end
    end
    local ok, projection = pcall(Addon.GetCurrencyProjection, Addon, {}, characters, entries)
    if not ok or type(projection) ~= "table" then return { opportunities = {}, complete = false } end

    local result = {}
    local function Add(opportunity, target)
        if #result >= self.LIMIT then return false end
        result[#result + 1] = opportunity
        focus[opportunity.id] = target
        return true
    end
    if current then
        local list = Capped(projection, current, entries)
        table.sort(list, function(a, b)
            local pa, pb = a.ratio >= self.URGENT_RATIO and 1 or 2, b.ratio >= self.URGENT_RATIO and 1 or 2
            if pa ~= pb then return pa < pb end
            if a.ratio ~= b.ratio then return a.ratio > b.ratio end
            return tonumber(a.entry.currencyID) < tonumber(b.entry.currencyID)
        end)
        for _, item in ipairs(list) do if not Add(CurrentOpportunity(current.id, item)) then break end end
    end
    if #result < self.LIMIT then
        local rows = {}
        for _, character in ipairs(others) do
            local list = Capped(projection, character, entries)
            if #list > 0 then rows[#rows + 1] = { character = character, list = list } end
        end
        table.sort(rows, function(a, b)
            if a.list[1].ratio ~= b.list[1].ratio then return a.list[1].ratio > b.list[1].ratio end
            if #a.list ~= #b.list then return #a.list > #b.list end
            return a.character.id < b.character.id
        end)
        for _, row in ipairs(rows) do if not Add(OtherOpportunity(row.character, row.list)) then break end end
    end
    return { opportunities = result, complete = true }
end

-- openSource: the account page on that currency row and character column.
-- The target comes from the stable ID; the row of a multi-currency
-- character opportunity is its highest currency, remembered by Evaluate.
local function Target(opportunityID)
    if type(opportunityID) ~= "string" then return nil end
    local prefix = Opportunities.PROVIDER .. ":"
    if opportunityID:sub(1, #prefix) ~= prefix then return nil end
    local rest = opportunityID:sub(#prefix + 1)
    local characterID = rest:match("^character:(.+)$")
    if characterID then
        local known = Opportunities.focus and Opportunities.focus[opportunityID]
        return { entryID = known and known.entryID or nil, characterID = characterID }
    end
    local currencyID, owner = rest:match("^(%d+):(.+)$")
    if currencyID then return { entryID = "currency:" .. currencyID, characterID = owner } end
end

function Opportunities:Activate(request)
    if type(request) ~= "table" or (request.action ~= nil and request.action ~= "openSource") then return nil, "unsupported-action" end
    local target = Target(request.opportunityID)
    if not target then return nil, "not-found" end
    if not Addon.FocusCurrencyPage then return nil, "unavailable" end
    local opened = Addon:FocusCurrencyPage(target.entryID, target.characterID)
    if opened == false then return nil, "unavailable" end
    return { opened = true }
end

---------------------------------------------------------------------------
-- Registration and change notification
---------------------------------------------------------------------------
function Opportunities:IsSupported()
    return Core and type(Core.CheckAPIVersion) == "function" and Core:CheckAPIVersion(16)
        and type(Core.HasCapability) == "function" and Core:HasCapability("business-providers", 1)
        and type(Core.Contracts) == "table" and type(Core.Contracts.Register) == "function"
        and type(Core.Contracts.NotifyChanged) == "function" and Readings() ~= nil or false
end

-- Idempotent; an unsupported Core silently leaves the provider out (the
-- action center itself needs API16, so there is nothing to tell the player).
function Opportunities:Initialize()
    if self.ref then return true end
    if not self:IsSupported() then return false end
    local ref = Core.Contracts:Register(Addon.NAME, { kind = "provider", name = self.CONTRACT,
        providerID = self.PROVIDER, version = { major = 1, minor = 0 },
        methods = {
            GetInterestTypes = function() return Opportunities:GetInterestTypes() end,
            GetTriggers = function() return Opportunities:GetTriggers() end,
            Evaluate = function(request) return Opportunities:Evaluate(request) end,
            Activate = function(request) return Opportunities:Activate(request) end,
        } })
    if not ref then return false end
    self.ref = ref
    return true
end

-- A committed snapshot, catalog, admission or level filter change.
function Opportunities:NotifyChanged()
    if not self.ref then return end
    Core.Contracts:NotifyChanged(Addon.NAME, self.ref, { interestIDs = { self.INTEREST }, reason = "currency-changed" })
end
