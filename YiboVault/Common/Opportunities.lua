-- `action.opportunities` v1.0 provider (redo plan §2.3, §4, §7.1, §7.3, §8.1).
-- Vault answers "who has it": for each active item need it can resolve, the
-- account characters and guild banks that hold the item, plus two
-- context hints (bank open, bags almost full).
--
-- Interests (all on by default):
--   YiboVault:need-holders  other characters / guild banks holding a needed
--                           item -> send (bags, step 5) or collect (bank or
--                           guild bank, step 4). Priority 2.
--   YiboVault:bank-for-need bank open and the current character's bank holds
--                           a needed item -> collect, priority 1, scope here.
--   YiboVault:bag-full-needed free bag slots <= 2 while the bags hold an
--                           item some need wants -> one row, priority 1.
-- Triggers: login, bags, bank.
--
-- Data rules:
--   * reads only the runtime personal-counts index (bags / bank per
--     character), a guild-bank count cache rebuilt only after guild-bank
--     changes, and the stored bag capacity. Evaluate never scans the client
--     and never starts a collection;
--   * a source without a snapshot is unknown, never zero: unknown holders are
--     skipped, an unknown recipient keeps the full quantity, and a pending
--     index answers `complete = false`;
--   * in-transit mail to the recipient is not counted as held; it is only
--     mentioned in the detail;
--   * results are small and flat: at most 3 per interest, detail <= 6 lines.
local Addon = _G.YiboVault
local O = {
    PROVIDER = "YiboVault:opportunities",
    CONTRACT = "action.opportunities",
    REQUIRED_CORE_API = 16,
    PER_INTEREST = 3,
    BAG_FULL_SLOTS = 2,
    HOLDERS = "YiboVault:need-holders",
    BANK = "YiboVault:bank-for-need",
    BAG_FULL = "YiboVault:bag-full-needed",
    STEP_COLLECT = 4,
    STEP_SEND = 5,
    stats = { evaluate = 0, notify = 0 },
    targets = {},
}
Addon.Opportunities = O

-- Vault's own inventory goal storages; a need counted from the bank is not
-- advanced by taking the item out of that bank.
local STORAGE_SOURCES = { bags = { bags = true }, bank = { bank = true }, equipment = { equipment = true },
    mail = { mail = true }, personal = { bags = true, bank = true, equipment = true, mail = true } }

local function T(...) return Addon:T(...) end
local function Core() return Addon.Core end

local function ItemName(itemID)
    local resolver = Core().ItemResolver
    local info = resolver and type(resolver.GetInfo) == "function" and resolver:GetInfo(itemID)
    return info and info.name or T("OPP.ITEM_FALLBACK", itemID)
end

local function CharacterName(characterID)
    local characters = Core().Characters
    local identity = characters:Get(characterID, { identityOnly = true })
    return identity and characters:FormatName(identity, { nameMode = "short" }) or T("OPP.UNKNOWN_CHARACTER")
end

local function PositiveInteger(value)
    return type(value) == "number" and value > 0 and value % 1 == 0 and value or nil
end

---------------------------------------------------------------------------
-- Needs Vault can resolve
---------------------------------------------------------------------------
-- Returns { id, title, itemID, quantity, characterID?, characterIDs, storage? }
-- or nil. Only item intents: Vault's own inventory goals, generic item needs,
-- and crafting "holding" needs with a known output item.
function O:ResolveNeed(need)
    if type(need) ~= "table" or type(need.id) ~= "string" then return nil end
    local conditions = type(need.conditions) == "table" and need.conditions or {}
    local itemID, quantity, storage
    if need.targetType == "inventory" or need.targetType == "item" then
        itemID = PositiveInteger(need.objectID)
        quantity = PositiveInteger(conditions.quantity) or PositiveInteger(conditions.count) or 1
        if need.providerID == Addon.GoalTargets.PROVIDER then storage = STORAGE_SOURCES[conditions.storage] end
    elseif need.targetType == "crafting" and conditions.mode == "holding" then
        itemID = PositiveInteger(conditions.outputItemID)
        quantity = PositiveInteger(conditions.quantity) or 1
    end
    if not itemID then return nil end
    local scope = type(need.scope) == "table" and need.scope or {}
    local characterIDs = {}
    if scope.mode == "character" and type(scope.characterID) == "string" then characterIDs[1] = scope.characterID
    elseif type(scope.characterIDs) == "table" then
        for _, id in ipairs(scope.characterIDs) do if type(id) == "string" then characterIDs[#characterIDs + 1] = id end end
    end
    return { id = need.id, title = type(need.title) == "string" and need.title or ItemName(itemID), itemID = itemID,
        quantity = quantity, characterID = scope.mode == "character" and characterIDs[1] or nil,
        characterIDs = characterIDs, storage = storage }
end

---------------------------------------------------------------------------
-- Cached projections
---------------------------------------------------------------------------
-- Guild bank counts per guild, rebuilt only after a guild-bank change.
function O:GuildCounts()
    if self.guildCache then return self.guildCache end
    local cache = {}
    for guildKey, guild in pairs(Addon.db and Addon.db.byGuild or {}) do
        if type(guild) == "table" and guild.hidden ~= true then
            local known, visitor = false, nil
            for _, state in pairs(guild.coverage or {}) do
                if type(state) == "table" and state.completedScan then
                    known = true
                    -- The character that last viewed the bank can withdraw.
                    if type(state.visitorCharacterID) == "string" and (not visitor or state.visitorCharacterID < visitor) then
                        visitor = state.visitorCharacterID
                    end
                end
            end
            visitor = visitor or (type(guild.viewerCharacterID) == "string" and guild.viewerCharacterID or nil)
            if known then
                local counts = {}
                for _, records in pairs(guild.tabs or {}) do
                    for _, record in ipairs(type(records) == "table" and records or {}) do
                        local itemID, quantity = tonumber(record.itemID), tonumber(record.quantity)
                        if itemID and quantity and quantity > 0 then counts[itemID] = (counts[itemID] or 0) + quantity end
                    end
                end
                cache[guildKey] = { name = guild.guildName, counts = counts, visitor = visitor }
            end
        end
    end
    self.guildCache = cache
    return cache
end

-- Personal counts (bags / bank / equipment) for the given items and
-- characters, from the runtime index. nil when the index is pending.
local function Counts(itemIDs, characterIDs)
    if #itemIDs == 0 or #characterIDs == 0 then return { characters = {} } end
    return Addon.Items:GetPersonalCounts({ itemIDs = itemIDs, scope = { mode = "characters", characterIDs = characterIDs } })
end

-- Quantity in transit to a character (mail sent, not yet received).
function O:InTransit(characterID, itemID)
    local total = 0
    for _, record in ipairs(Addon:GetCharacterRecords(characterID, "mail", itemID) or {}) do
        if record.mailStatus == "in-transit" and record.itemID == itemID then total = total + (tonumber(record.quantity) or 0) end
    end
    return total
end

local function VisibleCharacterIDs()
    local core, ids = Core(), {}
    local list = core.AccountView and type(core.AccountView.GetVisibleCharacters) == "function"
        and core.AccountView:GetVisibleCharacters({ identityOnly = true })
        or core.Characters:GetAllCached({ identityOnly = true })
    for _, character in ipairs(list or {}) do ids[#ids + 1] = character.id end
    return ids
end

---------------------------------------------------------------------------
-- Interests
---------------------------------------------------------------------------
-- Held by the recipient in the storages the need counts (default bags +
-- bank): a number only when every counted source has a snapshot.
local function Held(row, need)
    local item = row and row.items[need.itemID]
    if not item then return nil end
    local storage, total = need.storage or { bags = true, bank = true }, 0
    for _, source in ipairs({ "bags", "bank", "equipment" }) do
        if storage[source] then
            if item[source] == nil then return nil end
            total = total + item[source]
        end
    end
    return total
end

local function SortCandidates(list)
    table.sort(list, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.amount ~= b.amount then return a.amount > b.amount end
        return a.id < b.id
    end)
end

-- bankShown: the bank-for-need interest covers the current character's bank,
-- so a bank-only row for the current character is left to it.
function O:NeedHolders(needs, counts, currentID, bankShown)
    local candidates = {}
    local guilds = self:GuildCounts()
    for _, need in ipairs(needs) do
        local recipient = need.characterID
        if recipient then
            local held = Held(counts.characters[recipient], need)
            local remaining = held and (need.quantity - held) or need.quantity
            if remaining > 0 then
                local function Add(holderKey, kind, amount, who, detail, extra)
                    local candidate = { id = "YiboVault:holder:" .. need.id .. ":" .. holderKey .. ":" .. need.itemID,
                        baseKey = "YiboVault:holder:" .. holderKey .. ":" .. need.itemID .. ":" .. recipient,
                        kind = kind, interestID = self.HOLDERS, priority = 2, step = kind == "send" and self.STEP_SEND or self.STEP_COLLECT,
                        who = who, forWhom = { recipient }, needID = need.id, itemID = need.itemID,
                        amount = amount, here = who[1] == currentID, need = need, held = held, detailLines = detail,
                        actions = { "openSource" } }
                    for key, value in pairs(extra or {}) do candidate[key] = value end
                    candidate.scope = candidate.here and "here" or (who[1] == currentID and "character" or "account")
                    candidates[#candidates + 1] = candidate
                end
                for holderID, row in pairs(counts.characters) do
                    local item = row.items[need.itemID]
                    if holderID ~= recipient and item then
                        -- Unknown sources (nil) are skipped, never read as zero.
                        local bags, bank = item.bags or 0, item.bank or 0
                        if bankShown and holderID == currentID and bags == 0 then bank = 0 end
                        if bags + bank > 0 then
                            local amount = math.min(bags + bank, remaining)
                            local name = ItemName(need.itemID)
                            local kind = bags > 0 and "send" or "collect"
                            local title = kind == "send" and T("OPP.SEND_TITLE", name, math.min(bags, remaining), CharacterName(recipient))
                                or T("OPP.COLLECT_BANK_TITLE", name, amount)
                            Add(holderID, kind, amount, { holderID }, { T("OPP.HOLDER_STOCK", CharacterName(holderID),
                                item.bags == nil and "?" or tostring(item.bags), item.bank == nil and "?" or tostring(item.bank)) }, { title = title })
                        end
                    end
                end
                for guildKey, guild in pairs(guilds) do
                    local amount = guild.counts[need.itemID]
                    if amount and amount > 0 then
                        amount = math.min(amount, remaining)
                        local label = guild.name or T("OPP.GUILD_FALLBACK")
                        Add(guildKey, "collect", amount, guild.visitor and { guild.visitor } or {}, { T("OPP.GUILD_STOCK", label, guild.counts[need.itemID]) },
                            { title = T("OPP.COLLECT_GUILD_TITLE", label, ItemName(need.itemID), amount), here = false })
                    end
                end
            end
        end
    end
    SortCandidates(candidates)
    local result = {}
    for index = 1, math.min(#candidates, self.PER_INTEREST) do
        local candidate = candidates[index]
        local need, detail = candidate.need, {}
        detail[1] = T("OPP.FOR_NEED", need.title, need.quantity)
        if candidate.held then detail[2] = T("OPP.RECIPIENT_HELD", CharacterName(need.characterID), candidate.held)
        else detail[2] = T("OPP.RECIPIENT_UNKNOWN", CharacterName(need.characterID)) end
        for _, line in ipairs(candidate.detailLines) do detail[#detail + 1] = line end
        local transit = self:InTransit(need.characterID, need.itemID)
        if transit > 0 then detail[#detail + 1] = T("OPP.IN_TRANSIT", transit, CharacterName(need.characterID)) end
        candidate.detail = detail
        result[#result + 1] = candidate
    end
    return result
end

function O:BankForNeed(needs, counts, currentID)
    local row = counts.characters[currentID]
    local candidates = {}
    for _, need in ipairs(needs) do
        local item = row and row.items[need.itemID]
        local inScope = false
        for _, id in ipairs(need.characterIDs) do if id == currentID then inScope = true end end
        -- A need that already counts this bank gains nothing from a withdrawal.
        local counted = inScope and need.storage and need.storage.bank
        if item and item.bank and item.bank > 0 and not counted then
            local recipient = need.characterID
            local amount = math.min(item.bank, need.quantity)
            candidates[#candidates + 1] = {
                id = "YiboVault:bank:" .. need.id .. ":" .. need.itemID,
                baseKey = "YiboVault:bank:" .. need.itemID .. ":" .. tostring(recipient or "account"),
                kind = "collect", interestID = self.BANK, priority = 1, scope = "here", step = self.STEP_COLLECT,
                title = T("OPP.COLLECT_BANK_TITLE", ItemName(need.itemID), amount),
                who = { currentID }, forWhom = recipient and { recipient } or {}, needID = need.id, itemID = need.itemID,
                detail = { T("OPP.FOR_NEED", need.title, need.quantity), T("OPP.BANK_HAS", item.bank) },
                actions = { "openSource" }, amount = amount, here = true,
            }
        end
    end
    SortCandidates(candidates)
    local result = {}
    for index = 1, math.min(#candidates, self.PER_INTEREST) do result[index] = candidates[index] end
    return result
end

-- Free general-purpose bag slots of a character from the stored bag
-- capacity (profession bags excluded). nil when any general bag's free count
-- is unknown or the bags were never scanned.
function O:FreeBagSlots(characterID)
    local store = Addon.db and Addon.db.byCharacter and Addon.db.byCharacter[characterID]
    local coverage = store and store.coverage and store.coverage.bags
    local free, any = 0, false
    for _, state in pairs(coverage or {}) do
        if type(state) == "table" and state.completedScan then
            local capacity = type(state.capacity) == "table" and state.capacity or nil
            local bagType = capacity and tonumber(capacity.bagType) or 0
            if capacity and capacity.totalSlots == 0 then
                -- Empty bag slot: no capacity.
            elseif bagType == 0 then
                if not capacity or type(capacity.freeSlots) ~= "number" then return nil end
                free, any = free + capacity.freeSlots, true
            end
        end
    end
    return any and free or nil
end

function O:BagFull(needs, counts, currentID)
    local free = self:FreeBagSlots(currentID)
    -- Unknown capacity is not "full".
    if type(free) ~= "number" or free > self.BAG_FULL_SLOTS then return {} end
    local row = counts.characters[currentID]
    local items, seen, detail = {}, {}, { T("OPP.BAG_FREE", free) }
    for _, need in ipairs(needs) do
        local item = row and row.items[need.itemID]
        if item and item.bags and item.bags > 0 and not seen[need.itemID] then
            seen[need.itemID] = true
            items[#items + 1] = need.itemID
            if #detail < 6 then detail[#detail + 1] = T("OPP.BAG_ITEM", ItemName(need.itemID), item.bags, need.title) end
        end
    end
    if #items == 0 then return {} end
    return { { id = "YiboVault:bag-full:" .. currentID, baseKey = "YiboVault:bag-full", kind = "info",
        interestID = self.BAG_FULL, priority = 1, scope = "character",
        title = T("OPP.BAG_FULL_TITLE", #items), who = { currentID }, forWhom = {},
        itemID = items[1], itemIDs = items, detail = detail, actions = { "openSource" } } }
end

---------------------------------------------------------------------------
-- Contract methods
---------------------------------------------------------------------------
function O:GetInterestTypes()
    return { types = {
        { id = self.HOLDERS, title = T("OPP.INTEREST.HOLDERS"), description = T("OPP.INTEREST.HOLDERS_DESC"), defaultEnabled = true, priority = 2 },
        { id = self.BANK, title = T("OPP.INTEREST.BANK"), description = T("OPP.INTEREST.BANK_DESC"), defaultEnabled = true, priority = 1 },
        { id = self.BAG_FULL, title = T("OPP.INTEREST.BAG_FULL"), description = T("OPP.INTEREST.BAG_FULL_DESC"), defaultEnabled = true, priority = 1 },
    } }
end

function O:GetTriggers()
    return { triggers = { "login", "bags", "bank" }, needs = { "inventory", "item", "crafting" } }
end

local function Clean(opportunity)
    return { id = opportunity.id, baseKey = opportunity.baseKey, kind = opportunity.kind, title = opportunity.title,
        interestID = opportunity.interestID, priority = opportunity.priority, scope = opportunity.scope,
        who = opportunity.who, forWhom = opportunity.forWhom, needID = opportunity.needID, step = opportunity.step,
        itemID = opportunity.itemID, itemIDs = opportunity.itemIDs, detail = opportunity.detail, actions = opportunity.actions }
end

function O:Evaluate(request)
    self.stats.evaluate = self.stats.evaluate + 1
    request = type(request) == "table" and request or {}
    local wanted = {}
    for _, interest in ipairs(type(request.interests) == "table" and request.interests or {}) do
        if type(interest) == "table" and type(interest.id) == "string" then wanted[interest.id] = true end
    end
    local context = type(request.context) == "table" and request.context or {}
    local currentID = context.characterID or Core().Characters:GetCurrentID()
    local needs, itemIDs, seen = {}, {}, {}
    for _, raw in ipairs(type(request.needs) == "table" and request.needs or {}) do
        local need = self:ResolveNeed(raw)
        if need then
            needs[#needs + 1] = need
            if not seen[need.itemID] then seen[need.itemID] = true; itemIDs[#itemIDs + 1] = need.itemID end
        end
    end
    table.sort(needs, function(a, b) return a.id < b.id end)
    local opportunities = {}
    if #needs == 0 or not currentID then return { opportunities = opportunities, complete = true } end
    local characterIDs = wanted[self.HOLDERS] and VisibleCharacterIDs() or { currentID }
    local hasCurrent = false
    for _, id in ipairs(characterIDs) do if id == currentID then hasCurrent = true end end
    if not hasCurrent then characterIDs[#characterIDs + 1] = currentID end
    for _, need in ipairs(needs) do
        if need.characterID and not seen[need.characterID] then
            seen[need.characterID] = true
            local listed = false
            for _, id in ipairs(characterIDs) do if id == need.characterID then listed = true end end
            if not listed then characterIDs[#characterIDs + 1] = need.characterID end
        end
    end
    local counts = Counts(itemIDs, characterIDs)
    if not counts then return { opportunities = opportunities, complete = false } end
    local lists = {}
    local bankShown = wanted[self.BANK] and context.bankOpen == true
    if wanted[self.HOLDERS] then lists[#lists + 1] = self:NeedHolders(needs, counts, currentID, bankShown) end
    if wanted[self.BANK] and context.bankOpen then lists[#lists + 1] = self:BankForNeed(needs, counts, currentID) end
    if wanted[self.BAG_FULL] then lists[#lists + 1] = self:BagFull(needs, counts, currentID) end
    for _, list in ipairs(lists) do
        for _, opportunity in ipairs(list) do
            self.targets[opportunity.id] = opportunity.itemID
            opportunities[#opportunities + 1] = Clean(opportunity)
        end
    end
    return { opportunities = opportunities, complete = true }
end

-- Opens the Vault page searching the opportunity's item.
function O:OpenSearch(itemID)
    local core, text = Core(), tostring(itemID)
    core.AccountView:ShowPage(Addon.AccountPage.ID)
    local page = Addon.StoragePage and Addon.StoragePage.page or Addon.AccountPage.host
    if not (page and page.search) then return false end
    page.search:SetValue(text, true)
    if page.browse then page.browse:SetQuery(text) end
    if Addon.StoragePage and Addon.StoragePage.page == page then
        page.searchRefreshSerial = (page.searchRefreshSerial or 0) + 1
        if page.ready then Addon.StoragePage:Refresh(page, page.context) end
    else
        core.AccountView:NotifyPageChanged(Addon.AccountPage.ID)
    end
    return true
end

function O:Activate(request)
    if type(request) ~= "table" or type(request.opportunityID) ~= "string" then return nil, "invalid-request" end
    local action = request.action or "openSource"
    if action ~= "openSource" then return nil, "unsupported-action" end
    local itemID = self.targets[request.opportunityID]
    if not itemID then return nil, "not-found" end
    return self:OpenSearch(itemID)
end

---------------------------------------------------------------------------
-- Registration and change hints
---------------------------------------------------------------------------
function O:Notify(interestIDs)
    if not self.ref then return end
    self.stats.notify = self.stats.notify + 1
    Core().Contracts:NotifyChanged(Addon.NAME, self.ref, interestIDs and { interestIDs = interestIDs } or {})
end

function O:OnItemsEvent(eventName, payload)
    if eventName == "VAULT_PERSONAL_COUNTS_READY" then self:Notify(); return end
    if eventName ~= "VAULT_ITEMS_CHANGED" or type(payload) ~= "table" then return end
    if payload.source == "guild-bank" then
        self.guildCache = nil
        self:Notify({ self.HOLDERS })
    elseif payload.source == "bank" then
        -- Bank scans land after the TaskHub bank trigger; refresh both units.
        self:Notify({ self.HOLDERS, self.BANK })
    end
end

-- Core API16 + business-providers:1 only for this provider; the addon's
-- overall minimum Core stays unchanged. Returns true when registered.
function O:Initialize()
    if self.ref then return true end
    local core = Core()
    if not (core and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(self.REQUIRED_CORE_API)
        and type(core.HasCapability) == "function" and core:HasCapability("business-providers", 1)
        and core.Contracts and type(core.Contracts.Register) == "function"
        and type(core.Contracts.NotifyChanged) == "function") then
        self.unavailable = "core-api"
        return false
    end
    self.unavailable = nil
    self.definition = { name = self.CONTRACT, kind = "provider", providerID = self.PROVIDER, version = { major = 1, minor = 0 },
        methods = {
            GetInterestTypes = function() return O:GetInterestTypes() end,
            GetTriggers = function() return O:GetTriggers() end,
            Evaluate = function(request) return O:Evaluate(request) end,
            Activate = function(request) return O:Activate(request) end,
        } }
    self.ref = core.Contracts:Register(Addon.NAME, self.definition)
    if self.ref and not self.listening then
        self.listening = true
        Addon.Items.Events:Register(O, function(eventName, payload) O:OnItemsEvent(eventName, payload) end)
    end
    return self.ref ~= nil
end
