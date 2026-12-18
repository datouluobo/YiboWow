local Addon = _G.YiboMail
-- `action.opportunities` v1.0 provider for the TaskHub hub (YiboCore API16,
-- business-providers:1).  Redo plan §4, §7.1 (mailbox), §7.3 (loss
-- prevention), §8.1 (performance).
--
-- Interests (all default on):
--   YiboMail:mail-expiry          letters expiring within 3 days; priority 1
--                                 within 1 day, else 2.  Current character ->
--                                 scope "character", other characters ->
--                                 scope "account" (one row per character).
--   YiboMail:mail-new             new-mail notice (ActionTodo rule), priority 2.
--   YiboMail:mail-transit-arrived items another own character sent to the
--                                 current character that are still in transit
--                                 and have arrived -> collect, priority 2.
--   YiboMail:mail-send-to-need    items in the current character's bags that an
--                                 active need of ANOTHER character wants ->
--                                 "寄给 <角色>"; priority 1 while the mailbox
--                                 is open (scope "here"), else 2.
-- Triggers: login, mailbox, bags.
--
-- Evaluate reads Mail's saved snapshots, the transfer index and Vault's
-- personal-count index only: no mailbox, bag or inventory scans.  Results are
-- small and flat, at most PER_INTEREST rows per interest.
local Opp = {
    PROVIDER = "YiboMail:opportunities", CONTRACT = "action.opportunities",
    PER_INTEREST = 3, DETAIL_LINES = 6, DAY = 86400, WINDOW = 3 * 86400,
    -- Mail between characters of one account is delivered immediately.
    ARRIVAL_DELAY = 0,
    TRIGGERS = { "login", "mailbox", "bags" },
    NEED_TYPES = { "inventory", "item", "crafting" },
    INTEREST = {
        expiry = "YiboMail:mail-expiry",
        new = "YiboMail:mail-new",
        transit = "YiboMail:mail-transit-arrived",
        send = "YiboMail:mail-send-to-need",
    },
}
Addon.Opportunities = Opp

local function T(...) return Addon:T(...) end
local function CoreAPI() return Addon.Core end

---------------------------------------------------------------------------
-- Gate and registration
---------------------------------------------------------------------------
function Opp:IsCoreSupported(core)
    core = core or CoreAPI()
    return core ~= nil and type(core.CheckAPIVersion) == "function" and core:CheckAPIVersion(16)
        and type(core.HasCapability) == "function" and core:HasCapability("business-providers", 1)
        and core.Contracts ~= nil and type(core.Contracts.Register) == "function"
        and type(core.Contracts.NotifyChanged) == "function"
end

-- Optional enhancement: an older Core silently leaves it off (Mail's own
-- upgrade messages already cover Core updates).  Idempotent.
function Opp:Initialize()
    if self.ref then return true end
    local core = CoreAPI()
    if not self:IsCoreSupported(core) then return nil, "core-unsupported" end
    self.definition = self.definition or { name = self.CONTRACT, kind = "provider", providerID = self.PROVIDER,
        version = { major = 1, minor = 0 }, methods = {
            GetInterestTypes = function() return Opp:GetInterestTypes() end,
            GetTriggers = function() return Opp:GetTriggers() end,
            Evaluate = function(request) return Opp:Evaluate(request) end,
            Activate = function(request) return Opp:Activate(request) end,
        } }
    local ref, err = core.Contracts:Register(Addon.NAME, self.definition)
    if not ref then return nil, err end
    self.ref = ref
    self.signal = self.signal or function() Opp:MailChanged() end
    Addon.Items.Events:RegisterSignal(self, self.signal)
    if core.Events and type(core.Events.Register) == "function" and not self.vaultListener then
        self.vaultListener = function(_, descriptor) Opp:OnContract(descriptor) end
        core.Events:Register("BUSINESS_CONTRACT_REGISTERED", self, self.vaultListener)
        core.Events:Register("BUSINESS_CONTRACT_CHANGED", self, self.vaultListener)
    end
    return true
end

function Opp:Shutdown()
    self.generation, self.queued = (self.generation or 0) + 1, nil
    if Addon.Items and self.signal then Addon.Items.Events:Unregister(self, self.signal) end
    local core = CoreAPI()
    if core and core.Events and self.vaultListener then
        core.Events:Unregister("BUSINESS_CONTRACT_REGISTERED", self, self.vaultListener)
        core.Events:Unregister("BUSINESS_CONTRACT_CHANGED", self, self.vaultListener)
        self.vaultListener = nil
    end
    if self.ref then local ref = self.ref; self.ref = nil; core.Contracts:Unregister(Addon.NAME, ref) end
end

function Opp:IsReady() return self.ref ~= nil end

local function Notify(interestIDs, reason)
    if not Opp.ref then return end
    Addon.Core.Contracts:NotifyChanged(Addon.NAME, Opp.ref, { interestIDs = interestIDs, reason = reason })
end

-- Mail publications (scan, collection, send history) change the mailbox
-- interests; one notification per frame.
function Opp:MailChanged()
    if not self.ref or self.queued then return end
    self.queued = true
    local generation = self.generation
    local function Flush()
        if Opp.generation ~= generation or not Opp.ref then return end
        Opp.queued = nil
        Notify({ Opp.INTEREST.expiry, Opp.INTEREST.new, Opp.INTEREST.transit }, "mail-snapshot-changed")
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Flush) else Flush() end
end

-- Vault's personal-count index is built after login; when a send-to-need
-- evaluation found it pending, the next vault.items change asks again.
function Opp:OnContract(descriptor)
    if not self.ref or not self.vaultPending or type(descriptor) ~= "table" or descriptor.name ~= "vault.items" then return end
    self.vaultPending = nil
    Notify({ self.INTEREST.send }, "vault-ready")
end

---------------------------------------------------------------------------
-- Catalog
---------------------------------------------------------------------------
function Opp:GetInterestTypes()
    local I = self.INTEREST
    return { types = {
        { id = I.expiry, title = T("OPPORTUNITY.EXPIRY_TYPE"), description = T("OPPORTUNITY.EXPIRY_TYPE_DESC"), defaultEnabled = true, priority = 1 },
        { id = I.new, title = T("OPPORTUNITY.NEW_TYPE"), description = T("OPPORTUNITY.NEW_TYPE_DESC"), defaultEnabled = true, priority = 2 },
        { id = I.transit, title = T("OPPORTUNITY.TRANSIT_TYPE"), description = T("OPPORTUNITY.TRANSIT_TYPE_DESC"), defaultEnabled = true, priority = 2 },
        { id = I.send, title = T("OPPORTUNITY.SEND_TYPE"), description = T("OPPORTUNITY.SEND_TYPE_DESC"), defaultEnabled = true, priority = 1 },
    } }
end

function Opp:GetTriggers()
    local triggers, needs = {}, {}
    for index, trigger in ipairs(self.TRIGGERS) do triggers[index] = trigger end
    for index, targetType in ipairs(self.NEED_TYPES) do needs[index] = targetType end
    return { triggers = triggers, needs = needs }
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function Name(character)
    local core = Addon.Core
    local name = character and core.Characters:FormatName(character, { nameMode = "short" })
    return name or (character and character.name) or T("UI.TEXT_0400")
end

local function CharacterByID(id)
    return Addon.Core.Characters:Get(id, { identityOnly = true })
end

local function CurrentID(context)
    local id = type(context) == "table" and context.characterID
    if type(id) == "string" and id ~= "" then return id end
    return Addon.Core.Characters:GetCurrentID()
end

local function Remember(opportunity, data)
    Opp.byID[opportunity.id] = data
    return opportunity
end

-- Keeps the current character's row (if any) and fills the rest in the
-- given order, up to PER_INTEREST rows.
local function Cap(rows, currentID)
    local result, kept = {}, nil
    for _, row in ipairs(rows) do
        if row.characterID == currentID then kept = row; result[1] = row; break end
    end
    for _, row in ipairs(rows) do
        if #result >= Opp.PER_INTEREST then break end
        if row ~= kept then result[#result + 1] = row end
    end
    return result
end

---------------------------------------------------------------------------
-- mail-expiry (§7.3): DisplayReadings facts give the earliest expiry per
-- character; letters inside the window are counted only for characters whose
-- earliest expiry is already inside it.
---------------------------------------------------------------------------
local function CountExpiring(characterID, now, limit)
    local snapshot = Addon.db.byCharacter[characterID]
    local count = 0
    for _, key in ipairs(snapshot and snapshot.visibleKeys or {}) do
        local mail = snapshot.records[key]
        local expiry = mail and tonumber(mail.expiresAtEstimate)
        if expiry and expiry > now and expiry <= limit then count = count + 1 end
    end
    return count
end

function Opp:Expiry(currentID, now)
    local rows = {}
    for _, character in ipairs(Addon.DisplayReadings:AccountCharacters()) do
        local facts = Addon.DisplayReadings:Facts(character.id)
        if facts.recorded and facts.expiry and facts.expiry > now and facts.expiry - now <= self.WINDOW then
            rows[#rows + 1] = { characterID = character.id, character = character, expiry = facts.expiry }
        end
    end
    table.sort(rows, function(a, b)
        if a.expiry ~= b.expiry then return a.expiry < b.expiry end
        return a.characterID < b.characterID
    end)
    local result = {}
    for _, row in ipairs(Cap(rows, currentID)) do
        local id, current = row.characterID, row.characterID == currentID
        local remaining = row.expiry - now
        local count = CountExpiring(id, now, now + self.WINDOW)
        local title = current and T("OPPORTUNITY.EXPIRY_CURRENT", count)
            or T("OPPORTUNITY.EXPIRY_OTHER", Name(row.character), count)
        result[#result + 1] = Remember({
            id = self.PROVIDER .. ":expiry:" .. id, baseKey = "mail-expiry:" .. id .. ":" .. row.expiry,
            interestID = self.INTEREST.expiry, kind = "collect", title = title,
            priority = remaining <= self.DAY and 1 or 2, scope = current and "character" or "account",
            who = { id }, forWhom = { id }, expiresAt = row.expiry,
            detail = { T("OPPORTUNITY.EXPIRY_DETAIL", Addon.Expiry:FormatDuration(remaining)) },
            actions = { "openSource" },
        }, { kind = "expiry", characterID = id })
    end
    return result
end

---------------------------------------------------------------------------
-- mail-new: Mail's new-mail notice rule (observed, unopened, not
-- acknowledged; or the client arrival signal awaiting a scan).
---------------------------------------------------------------------------
function Opp:NewMail(currentID)
    local rows = {}
    for _, character in ipairs(Addon.DisplayReadings:AccountCharacters()) do
        local facts = Addon.DisplayReadings:Facts(character.id)
        if facts.status ~= "error" and (facts.newMail > 0 or facts.arrivalPending) then
            rows[#rows + 1] = { characterID = character.id, character = character, count = facts.newMail }
        end
    end
    table.sort(rows, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.characterID < b.characterID
    end)
    local result = {}
    for _, row in ipairs(Cap(rows, currentID)) do
        local id, current = row.characterID, row.characterID == currentID
        local title
        if row.count > 0 then
            title = current and T("OPPORTUNITY.NEW_CURRENT", row.count) or T("OPPORTUNITY.NEW_OTHER", Name(row.character), row.count)
        else
            title = current and T("OPPORTUNITY.NEW_PENDING_CURRENT") or T("OPPORTUNITY.NEW_PENDING_OTHER", Name(row.character))
        end
        local batch = Addon.db.mailNoticeBatches and Addon.db.mailNoticeBatches[id]
        result[#result + 1] = Remember({
            id = self.PROVIDER .. ":new:" .. id, baseKey = "mail-new:" .. id .. ":" .. tostring(batch or "pending"),
            interestID = self.INTEREST.new, kind = "collect", title = title, priority = 2,
            scope = current and "character" or "account", who = { id }, forWhom = { id },
            actions = { "openSource" },
        }, { kind = "new", characterID = id })
    end
    return result
end

---------------------------------------------------------------------------
-- mail-transit-arrived: GetTransfers (cached transfer index) for the current
-- character, grouped per sender.  A record whose recipient mailbox was
-- already fully scanned after arrival is not offered: nothing to collect.
---------------------------------------------------------------------------
function Opp:Transit(currentID, now)
    if not (Addon.CAPABILITIES and Addon.CAPABILITIES["mail-items.transfers"] == 1) then return {} end
    local transfers = Addon.Items:GetTransfers(currentID)
    if not transfers then return {} end
    local coverage = Addon.db.byCharacter[currentID] and Addon.db.byCharacter[currentID].coverage
    local scannedAt = coverage and (coverage.status == "known" or coverage.status == "known-empty") and tonumber(coverage.observedAt)
    local bySender, order = {}, {}
    for _, record in ipairs(transfers.records or {}) do
        local arrivesAt = (tonumber(record.observedAt) or 0) + self.ARRIVAL_DELAY
        if arrivesAt <= now and not (scannedAt and scannedAt >= arrivesAt) and type(record.senderCharacterID) == "string" then
            local group = bySender[record.senderCharacterID]
            if not group then
                group = { senderID = record.senderCharacterID, senderName = record.senderName, quantity = 0, items = {}, itemIDs = {}, seen = {}, latest = 0 }
                bySender[record.senderCharacterID] = group
                order[#order + 1] = group
            end
            group.quantity = group.quantity + (tonumber(record.quantity) or 0)
            group.latest = math.max(group.latest, tonumber(record.observedAt) or 0)
            if not group.seen[record.itemID] then
                group.seen[record.itemID] = true
                group.itemIDs[#group.itemIDs + 1] = record.itemID
            end
            if #group.items < self.DETAIL_LINES then
                group.items[#group.items + 1] = T("OPPORTUNITY.ITEM_LINE", record.itemLink or T("OPPORTUNITY.ITEM_FALLBACK", record.itemID), tonumber(record.quantity) or 0)
            end
        end
    end
    table.sort(order, function(a, b)
        if a.latest ~= b.latest then return a.latest > b.latest end
        return a.senderID < b.senderID
    end)
    local result = {}
    for index = 1, math.min(#order, self.PER_INTEREST) do
        local group = order[index]
        local sender = CharacterByID(group.senderID)
        result[#result + 1] = Remember({
            id = self.PROVIDER .. ":transit:" .. currentID .. ":" .. group.senderID,
            baseKey = "mail-transit:" .. currentID .. ":" .. group.senderID .. ":" .. group.latest,
            interestID = self.INTEREST.transit, kind = "collect",
            title = T("OPPORTUNITY.TRANSIT_TITLE", sender and Name(sender) or (group.senderName or T("UI.TEXT_0400")), group.quantity),
            priority = 2, scope = "character", who = { currentID }, forWhom = { currentID },
            itemIDs = group.itemIDs, detail = group.items, actions = { "openSource" },
        }, { kind = "transit", characterID = currentID })
    end
    return result
end

---------------------------------------------------------------------------
-- mail-send-to-need (§7.1 mailbox): needs come in the Evaluate request; the
-- current character's bag counts come from Vault's personal-count index.
---------------------------------------------------------------------------
local function NeedItem(need)
    if need.targetType == "inventory" or need.targetType == "item" then
        if type(need.objectID) == "number" then return need.objectID end
    end
    local conditions = type(need.conditions) == "table" and need.conditions or {}
    if type(conditions.outputItemID) == "number" then return conditions.outputItemID end
    if type(need.objectID) == "number" and need.targetType ~= "crafting" then return need.objectID end
end

local function NeedQuantity(need)
    local conditions = type(need.conditions) == "table" and need.conditions or {}
    local value = tonumber(conditions.quantity) or tonumber(conditions.count)
    if value and value >= 1 then return math.floor(value) end
end

function Opp:BagCounts(currentID, itemIDs)
    local contracts = Addon.Core.Contracts
    if type(contracts.Resolve) ~= "function" or type(contracts.Call) ~= "function" then return nil, "unavailable" end
    local descriptor = contracts:Resolve("vault.items", { major = 1, minMinor = 1 })
    if not descriptor then return nil, "unavailable" end
    local result, err = contracts:Call(Addon.NAME, descriptor, "GetPersonalCounts",
        { scope = { mode = "characters", characterIDs = { currentID } }, itemIDs = itemIDs })
    if not result then return nil, err end
    local row = result.characters and result.characters[currentID]
    if not row then return nil, "unknown-character" end
    return row.items or {}
end

function Opp:SendToNeed(currentID, needs, context)
    local candidates, itemIDs, seen = {}, {}, {}
    for _, need in ipairs(type(needs) == "table" and needs or {}) do
        local scope = type(need) == "table" and need.scope
        local target = type(scope) == "table" and scope.mode == "character" and scope.characterID
        local itemID = type(need) == "table" and NeedItem(need)
        if type(need.id) == "string" and type(target) == "string" and target ~= currentID and itemID then
            candidates[#candidates + 1] = { need = need, target = target, itemID = itemID }
            if not seen[itemID] then seen[itemID] = true; itemIDs[#itemIDs + 1] = itemID end
        end
    end
    if #candidates == 0 then return {}, true end
    local counts, err = self:BagCounts(currentID, itemIDs)
    if not counts then
        if err == "index-pending" then self.vaultPending = true end
        return {}, false
    end
    table.sort(candidates, function(a, b)
        if a.need.id ~= b.need.id then return a.need.id < b.need.id end
        return a.itemID < b.itemID
    end)
    local open = type(context) == "table" and context.mailboxOpen == true
    local result = {}
    for _, candidate in ipairs(candidates) do
        if #result >= self.PER_INTEREST then break end
        local held = counts[candidate.itemID] and tonumber(counts[candidate.itemID].bags) or 0
        local character = held > 0 and CharacterByID(candidate.target)
        local address = character and Addon.Recipients:CharacterAddress(character)
        -- A recipient this character can never mail (other realm or faction)
        -- is not offered; an unknown faction is left to the send guard.
        local allowed = address and Addon.Recipients:CanRuleSend(address)
        if address and allowed ~= false then
            local want = NeedQuantity(candidate.need)
            local quantity = want and math.min(held, want) or held
            local info = Addon.Core.ItemResolver and Addon.Core.ItemResolver:GetInfo(candidate.itemID)
            local itemName = info and info.name or T("OPPORTUNITY.ITEM_FALLBACK", candidate.itemID)
            local id = self.PROVIDER .. ":send:" .. candidate.need.id .. ":" .. candidate.itemID
            local detail = { T("OPPORTUNITY.SEND_DETAIL", held) }
            if type(candidate.need.title) == "string" and candidate.need.title ~= "" then
                detail[#detail + 1] = T("OPPORTUNITY.SEND_NEED", candidate.need.title)
            end
            if not open then detail[#detail + 1] = T("OPPORTUNITY.SEND_AT_MAILBOX") end
            result[#result + 1] = Remember({
                id = id, baseKey = "mail-send:" .. candidate.need.id .. ":" .. candidate.itemID,
                interestID = self.INTEREST.send, kind = "send",
                title = T("OPPORTUNITY.SEND_TITLE", Name(character), itemName, quantity),
                priority = open and 1 or 2, scope = open and "here" or "character",
                who = { currentID }, forWhom = { candidate.target }, needID = candidate.need.id,
                itemID = candidate.itemID, detail = detail, actions = { "prefillSend" },
            }, { kind = "send", characterID = candidate.target, itemID = candidate.itemID, quantity = quantity,
                address = address, name = Name(character) })
        end
    end
    return result, true
end

---------------------------------------------------------------------------
-- Evaluate
---------------------------------------------------------------------------
function Opp:Evaluate(request)
    request = type(request) == "table" and request or {}
    local context = type(request.context) == "table" and request.context or {}
    local wanted = {}
    for _, interest in ipairs(type(request.interests) == "table" and request.interests or {}) do
        if type(interest) == "table" and type(interest.id) == "string" then wanted[interest.id] = true end
    end
    local currentID = CurrentID(context)
    local opportunities, complete = {}, true
    if not currentID or not Addon.db then return { opportunities = opportunities, complete = false } end
    self.byID = self.byID or {}
    local now = Addon:Now()
    local function Add(list) for _, opportunity in ipairs(list) do opportunities[#opportunities + 1] = opportunity end end
    -- Remembered activation data is rebuilt per evaluated interest only.
    for id, data in pairs(self.byID) do
        if wanted[self.INTEREST[data.kind]] then self.byID[id] = nil end
    end
    if wanted[self.INTEREST.expiry] then Add(self:Expiry(currentID, now)) end
    if wanted[self.INTEREST.new] then Add(self:NewMail(currentID)) end
    if wanted[self.INTEREST.transit] then Add(self:Transit(currentID, now)) end
    if wanted[self.INTEREST.send] then
        local list, done = self:SendToNeed(currentID, request.needs, context)
        Add(list)
        complete = complete and done
    end
    return { opportunities = opportunities, complete = complete }
end

---------------------------------------------------------------------------
-- Activate
---------------------------------------------------------------------------
-- openSource: Mail account page, inbox filtered to the character (and to the
-- three-day window for expiry rows).
function Opp:OpenSource(data)
    if not Addon.FEATURES.account or not Addon.AccountPage then return nil, "unsupported" end
    local core = Addon.Core
    if core.Client and type(core.Client.IsInCombat) == "function" and core.Client:IsInCombat() then
        Addon:Print(T("OPPORTUNITY.COMBAT"))
        return nil, "combat"
    end
    Addon.WorkspaceState:Locate(data.characterID, data.kind == "expiry" and "threeDays" or "all")
    core.AccountView:Toggle(Addon.AccountPage.ID)
    core.AccountView:NotifyPageChanged(Addon.AccountPage.ID)
    return { action = "openSource", characterID = data.characterID }
end

-- prefillSend: recipient, subject and the item's bag stacks in an empty
-- draft, using Mail's compose helpers.  Never sends.
function Opp:PrefillSend(data)
    if not Addon.Scanner:IsOpen() then
        Addon:Print(T("OPPORTUNITY.OPEN_MAILBOX_HINT", data.name or "", data.quantity or 0))
        return { action = "hint" }
    end
    if not Addon.FEATURES.send then return nil, "unsupported" end
    local controller, compose = Addon.RuleSendController, Addon.Compose
    local function Fail(message) Addon:Print(message); return nil, "blocked" end
    local ok, err = controller:Guard()
    if not ok then return Fail(err) end
    if not controller:DraftEmpty() then return Fail(T("RULE.FINISH_MANUAL_DRAFT")) end
    if not compose:CanEditAttachments() then return Fail(T("UI.TEXT_0229")) end
    if not compose:CanPickupItems() then return Fail(T("UI.TEXT_0228")) end
    local allowed, reason = Addon.Recipients:CanRuleSend(data.address)
    if allowed == false then return Fail(reason) end
    local opened, openErr = compose:OpenNative()
    if not opened then return Fail(openErr) end
    -- Whole stacks, smallest first, until the wanted quantity is covered.
    local stacks = {}
    for _, item in ipairs(compose:BagItems()) do if item.itemID == data.itemID then stacks[#stacks + 1] = item end end
    table.sort(stacks, function(a, b)
        if a.quantity ~= b.quantity then return a.quantity < b.quantity end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    local packet, total = {}, 0
    for _, item in ipairs(stacks) do
        if total >= (data.quantity or 0) or #packet >= compose:AttachmentCapacity() then break end
        packet[#packet + 1] = item
        total = total + (item.quantity or 0)
    end
    if #packet == 0 then return Fail(T("OPPORTUNITY.SEND_NOTHING")) end
    compose:WriteDraftFields({ recipient = data.address })
    compose:WriteDraftFields({ subject = compose:SubjectForAttachments(packet) or "" })
    local attached = 0
    for index, item in ipairs(packet) do
        local success = compose:AttachBagItem(item, index)
        if not success or compose:HasCursorItem() then
            compose:ClearItemCursor()
            return Fail(T("UI.TEXT_0225"))
        end
        attached = attached + 1
    end
    Addon:Print(T("OPPORTUNITY.PREFILLED", data.name or "", total))
    return { action = "prefillSend", attached = attached, quantity = total }
end

function Opp:Activate(request)
    request = type(request) == "table" and request or {}
    local data = self.byID and self.byID[request.opportunityID]
    if not data then return nil, "not-found" end
    -- TaskHub's default click asks for openSource; on a send row the source
    -- action is the prefilled letter.
    if data.kind == "send" then
        if request.action == "prefillSend" or request.action == "openSource" then return self:PrefillSend(data) end
        return nil, "unsupported-action"
    end
    if request.action == "openSource" then return self:OpenSource(data) end
    return nil, "unsupported-action"
end
