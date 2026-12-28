-- YiboMail `action.opportunities` v1.0 provider (Common/Opportunities.lua)
-- driven by the real YiboTaskHub 1.0 engine on top of the real YiboCore
-- (API16) manifest, for Mists and Forever.  Covers: version gate (no print,
-- base mail unaffected); catalog (four default-on interests) and declared
-- triggers (login, mailbox, bags) as TaskHub reads them; mail-expiry
-- (priority by 1/3 days, character vs account scope, expiresAt, cap 3);
-- mail-new; mail-transit-arrived (GetTransfers for the current character);
-- mail-send-to-need (bags via Vault personal counts, only needs of OTHER
-- characters, priority 1 with an open mailbox); no scans during Evaluate;
-- Activate openSource (account page filtered) and prefillSend (fake compose:
-- recipient + attachments, never sends; hint when the mailbox is closed).
-- Run from the workspace root: lua YiboMail/_NonRelease/Tests/OpportunitiesSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboMail OpportunitiesSpec")
local Check = C.Check

local MAIN, ALT, THIRD, FOURTH, FIFTH = "Player-Mail-1", "Player-Mail-2", "Player-Mail-3", "Player-Mail-4", "Player-Mail-5"
local NAMES = { [MAIN] = "Mainchar", [ALT] = "Altchar", [THIRD] = "Thirdchar", [FOURTH] = "Fourthchar", [FIFTH] = "Fifthchar" }
local DAY = 86400
local PROVIDER = "YiboMail:opportunities"
local I = { expiry = "YiboMail:mail-expiry", new = "YiboMail:mail-new", transit = "YiboMail:mail-transit-arrived", send = "YiboMail:mail-send-to-need" }

local function Configure(env)
    env.UnitName = function() return NAMES[env.TEST_GUID] or "Probe" end
    env.UnitFactionGroup = function() return "Alliance", "Alliance" end
end

local function LoadMail(hub, target)
    for line in io.lines("YiboMail/YiboMail_" .. target .. ".toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then
            local chunk = assert(loadfile("YiboMail/" .. line:gsub("\\", "/"))); setfenv(chunk, hub.env); chunk("YiboMail", {})
        end
    end
    local addon = hub.env.YiboMail
    addon.Frame.scripts.OnEvent(addon.Frame, "ADDON_LOADED", "YiboMail")
    hub.flush()
    return addon
end

-- TaskHub boot (real Core + real TaskHub manifest), the roster, then Mail.
local function Start(target, options)
    options = options or {}
    local hub = H.Boot(target, { guid = MAIN })
    local env, core = hub.env, hub.core
    Configure(env)
    for _, id in ipairs({ FIFTH, FOURTH, THIRD, ALT, MAIN }) do env.TEST_GUID = id; core.Characters:RefreshCurrent() end
    hub.flush()
    assert(core.Characters:GetCurrentID() == MAIN, target .. ": Main is current")
    if options.beforeMail then options.beforeMail(hub) end
    local printed = {}
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) printed[#printed + 1] = message end }
    hub.printed = printed
    hub.mail = LoadMail(hub, target)
    return hub
end

local function MailRecord(index, fields)
    local mail = { inboxIndex = index, signature = "sig" .. index, sender = "S", subject = "Subject " .. index,
        money = 0, cod = 0, attachments = {}, mailType = "player", wasRead = false, state = "observed",
        observedAt = fields.now, daysLeftAtScan = 30, expiresAtEstimate = fields.now + 30 * DAY, openedByUser = true, noticeHandled = true }
    for key, value in pairs(fields) do if key ~= "now" then mail[key] = value end end
    return mail
end

local function Seed(addon, characterID, mails, observedAt, status)
    local records, keys = {}, {}
    for index, mail in ipairs(mails) do
        mail.mailKey = "k" .. characterID .. index
        records[mail.mailKey], keys[#keys + 1] = mail, mail.mailKey
    end
    addon.db.byCharacter[characterID] = { records = records, visibleKeys = keys, history = {},
        coverage = { status = status or "known", observedAt = observedAt, clockSource = "server", currentCount = #mails, totalCount = #mails, revision = 1 },
        character = { id = characterID, name = NAMES[characterID] } }
end

local function ByInterest(list, interestID)
    local result = {}
    for _, opportunity in ipairs(list) do if opportunity.interestID == interestID then result[#result + 1] = opportunity end end
    return result
end

local function Find(list, id)
    for _, opportunity in ipairs(list) do if opportunity.id == id then return opportunity end end
end

-- Fake Vault `vault.items` service: personal bag counts for MAIN only.
local function FakeVault(hub, bagCounts)
    local core = hub.core
    H.Owner(core, "YiboVault")
    local vault = { calls = {}, queries = 0, pending = false }
    assert(core.Contracts:Register("YiboVault", { kind = "service", name = "vault.items", providerID = "YiboVault:inventory",
        version = { major = 1, minor = 3 }, methods = {
            Query = function() vault.queries = vault.queries + 1; return { records = {} } end,
            GetPersonalCounts = function(request)
                vault.calls[#vault.calls + 1] = request
                if vault.pending then return nil, "index-pending" end
                local result = { apiVersion = 1, revision = 1, characters = {} }
                for _, id in ipairs(request.scope.characterIDs) do
                    local row = { coverage = { bags = { hasSnapshot = true } }, items = {} }
                    for _, itemID in ipairs(request.itemIDs) do
                        row.items[itemID] = { bags = id == MAIN and (bagCounts[itemID] or 0) or 99 }
                    end
                    result.characters[id] = row
                end
                return result
            end,
        } }))
    return vault
end

-- Counters on every reader that would mean a scan or a native mailbox call.
local function WatchScans(hub, addon)
    local env, counts = hub.env, { total = 0 }
    local function Wrap(owner, key, label)
        local original = owner[key]
        owner[key] = function(...) counts.total = counts.total + 1; counts[label] = (counts[label] or 0) + 1
            if original then return original(...) end end
    end
    Wrap(addon.Scanner, "Scan", "scan")
    Wrap(addon.Compose, "BagItems", "bagItems")
    for _, name in ipairs({ "GetInboxNumItems", "GetInboxHeaderInfo", "GetInboxItem", "CheckInbox", "GetContainerNumSlots", "GetContainerItemInfo" }) do
        Wrap(env, name, name)
    end
    env.C_Container = env.C_Container or {}
    Wrap(env.C_Container, "GetContainerNumSlots", "C_Container.GetContainerNumSlots")
    Wrap(env.C_Container, "GetContainerItemInfo", "C_Container.GetContainerItemInfo")
    return counts
end

for _, target in ipairs({ "Mists", "Forever" }) do
    ---------------------------------------------------------------------------
    -- Version gate: Core without business-providers:1 (or below API16) keeps
    -- Mail running, registers nothing, prints nothing extra.
    ---------------------------------------------------------------------------
    for _, mode in ipairs({ "capability", "api" }) do
        local hub = Start(target, { beforeMail = function(hub)
            local core = hub.core
            if mode == "capability" then
                local original = core.HasCapability
                core.HasCapability = function(self, name, version)
                    if name == "business-providers" then return false end
                    return original(self, name, version)
                end
            else
                local original = core.CheckAPIVersion
                core.CheckAPIVersion = function(self, version) if version >= 16 then return false end; return original(self, version) end
            end
        end })
        local addon = hub.mail
        Check(addon.initialized, target .. " gate/" .. mode .. ": base mail initializes")
        Check(addon.Opportunities.ref == nil, target .. " gate/" .. mode .. ": provider not registered")
        Check(#hub.core.Contracts:List("action.opportunities", { major = 1 }) == 0, target .. " gate/" .. mode .. ": Core lists no Mail provider")
        local select2 = select(2, addon.Opportunities:Initialize())
        Check(select2 == "core-unsupported", target .. " gate/" .. mode .. ": Initialize reports core-unsupported")
        for _, message in ipairs(hub.printed) do
            Check(not message:find("OPPORTUNITY", 1, true) and not message:find(addon:T("OPPORTUNITY.SEND_TYPE"), 1, true),
                target .. " gate/" .. mode .. ": no opportunity message printed")
        end
        Check(addon.REQUIRED_CORE_API == 15, target .. " gate/" .. mode .. ": Mail minimum Core stays API15")
    end

    ---------------------------------------------------------------------------
    -- Supported Core with TaskHub.
    ---------------------------------------------------------------------------
    local bagCounts = { [5001] = 12, [5002] = 4, [5003] = 0, [5004] = 2, [5005] = 7, [5006] = 9 }
    local vault
    local hub = Start(target, { beforeMail = function(hub) vault = FakeVault(hub, bagCounts) end })
    local env, core, addon, taskhub = hub.env, hub.core, hub.mail, hub.addon
    local Opp, O, Needs = addon.Opportunities, taskhub.Opportunities, taskhub.Needs
    local T = function(key, ...) return addon:T(key, ...) end
    Check(addon.initialized and Opp.ref, target .. ": provider registered")
    Check(Opp:Initialize() == true, target .. ": initialize is idempotent")
    local list = core.Contracts:List("action.opportunities", { major = 1 })
    Check(#list == 1 and list[1].providerID == PROVIDER and list[1].owner == "YiboMail", target .. ": Core lists the provider")
    Check(list[1].version.major == 1 and list[1].version.minor == 0, target .. ": contract v1.0")
    Check(addon.VERSION == (target == "Mists" and "1.10.0-api1" or "0.9.0-api1"), target .. ": minor version bump")

    -- TaskHub discovers the catalog and the declared triggers.
    hub.run(1)
    local provider = O.providers[PROVIDER]
    Check(provider and provider.described, target .. ": TaskHub described the provider")
    Check(provider.triggers.login and provider.triggers.mailbox and provider.triggers.bags and not provider.triggers.zone
        and not provider.triggers.merchant, target .. ": triggers login, mailbox, bags only")
    Check(provider.acceptsNeeds and provider.acceptsNeeds.inventory and provider.acceptsNeeds.item, target .. ": accepts item / inventory needs")
    for _, id in pairs(I) do
        Check(provider.interestTypes[id] and taskhub.Interests:IsEnabled(id), target .. ": interest " .. id .. " is default on")
    end
    Check(provider.interestTypes[I.expiry].priority == 1 and provider.interestTypes[I.new].priority == 2
        and provider.interestTypes[I.transit].priority == 2 and provider.interestTypes[I.send].priority == 1, target .. ": interest priorities")
    Check(provider.interestTypes[I.expiry].title == T("OPPORTUNITY.EXPIRY_TYPE"), target .. ": localized interest titles")

    -- Direct calls through Core (like TaskHub) with a controlled request.
    local descriptor = list[1]
    local function Evaluate(interests, extra)
        local request = { trigger = "login", context = { characterID = MAIN }, interests = {}, needs = {} }
        for _, id in ipairs(interests) do request.interests[#request.interests + 1] = { id = id, params = {} } end
        for key, value in pairs(extra or {}) do request[key] = value end
        return core.Contracts:Call("YiboTaskHub", descriptor, "Evaluate", request)
    end
    local function Activate(id, action) return core.Contracts:Call("YiboTaskHub", descriptor, "Activate", { opportunityID = id, action = action }) end

    ---------------------------------------------------------------------------
    -- mail-expiry
    ---------------------------------------------------------------------------
    local now = addon:Now()
    Seed(addon, MAIN, { MailRecord(1, { now = now, expiresAtEstimate = now + 2 * DAY }), MailRecord(2, { now = now, expiresAtEstimate = now + 2.5 * DAY }),
        MailRecord(3, { now = now, expiresAtEstimate = now + 20 * DAY }) }, now)
    Seed(addon, ALT, { MailRecord(1, { now = now, expiresAtEstimate = now + 0.5 * DAY }) }, now)
    Seed(addon, THIRD, { MailRecord(1, { now = now, expiresAtEstimate = now + 1.5 * DAY }) }, now)
    Seed(addon, FOURTH, { MailRecord(1, { now = now, expiresAtEstimate = now + 0.2 * DAY }) }, now)
    Seed(addon, FIFTH, { MailRecord(1, { now = now, expiresAtEstimate = now + 10 * DAY }) }, now)
    local scans = WatchScans(hub, addon)
    local result = Evaluate({ I.expiry })
    local expiry = ByInterest(result.opportunities, I.expiry)
    Check(#expiry == 3, target .. " expiry: capped at 3 of 4 characters in the window")
    local mine = Find(expiry, PROVIDER .. ":expiry:" .. MAIN)
    Check(mine and mine.scope == "character" and mine.priority == 2 and mine.who[1] == MAIN and mine.forWhom[1] == MAIN,
        target .. " expiry: current character kept, scope character, priority 2 within 3 days")
    Check(mine.expiresAt == now + 2 * DAY and mine.baseKey == "mail-expiry:" .. MAIN .. ":" .. (now + 2 * DAY), target .. " expiry: expiresAt + baseKey")
    Check(mine.title == T("OPPORTUNITY.EXPIRY_CURRENT", 2) and mine.actions[1] == "openSource" and #mine.actions == 1, target .. " expiry: title counts window letters; openSource")
    local alt, fourth = Find(expiry, PROVIDER .. ":expiry:" .. ALT), Find(expiry, PROVIDER .. ":expiry:" .. FOURTH)
    Check(fourth and fourth.scope == "account" and fourth.priority == 1 and fourth.who[1] == FOURTH, target .. " expiry: other character row, priority 1 within a day")
    Check(alt and alt.priority == 1, target .. " expiry: second most urgent other kept")
    Check(not Find(expiry, PROVIDER .. ":expiry:" .. THIRD) and not Find(expiry, PROVIDER .. ":expiry:" .. FIFTH), target .. " expiry: least urgent dropped, 10 days not offered")
    Check(alt.title:find("Altchar", 1, true), target .. " expiry: other character named")
    Check(#(mine.detail or {}) == 1, target .. " expiry: one detail line")
    Check(Evaluate({ I.expiry }).opportunities[1].id == expiry[1].id, target .. " expiry: stable ids")

    ---------------------------------------------------------------------------
    -- mail-new
    ---------------------------------------------------------------------------
    addon.db.byCharacter[ALT].records["k" .. ALT .. "1"].openedByUser = false
    addon.db.byCharacter[ALT].records["k" .. ALT .. "1"].noticeHandled = false
    addon.db.mailArrivalSignals[MAIN] = { present = true, awaitingScan = true, observedAt = now }
    local fresh = ByInterest(Evaluate({ I.new }).opportunities, I.new)
    Check(#fresh == 2, target .. " new: unopened letter + arrival signal")
    local newMain, newAlt = Find(fresh, PROVIDER .. ":new:" .. MAIN), Find(fresh, PROVIDER .. ":new:" .. ALT)
    Check(newMain and newMain.scope == "character" and newMain.priority == 2 and newMain.title == T("OPPORTUNITY.NEW_PENDING_CURRENT"), target .. " new: current pending signal")
    Check(newAlt and newAlt.scope == "account" and newAlt.title == T("OPPORTUNITY.NEW_OTHER", "Altchar", 1) and newAlt.kind == "collect", target .. " new: other character count")
    Check(type(newAlt.baseKey) == "string" and newAlt.actions[1] == "openSource", target .. " new: baseKey + openSource")
    addon.db.mailArrivalSignals[MAIN] = nil

    ---------------------------------------------------------------------------
    -- mail-transit-arrived (GetTransfers for the current character)
    ---------------------------------------------------------------------------
    local transfers = { records = {} }
    local originalTransfers = addon.Items.GetTransfers
    local transferCalls = {}
    addon.Items.GetTransfers = function(_, id) transferCalls[#transferCalls + 1] = id; return transfers end
    transfers.records = {
        { senderCharacterID = ALT, senderName = "Altchar", itemID = 7001, quantity = 5, observedAt = now + 100, itemLink = "[Ore]" },
        { senderCharacterID = THIRD, senderName = "Thirdchar", itemID = 7002, quantity = 2, observedAt = now - 50, itemLink = "[Herb]" },
        { senderCharacterID = THIRD, senderName = "Thirdchar", itemID = 7003, quantity = 1, observedAt = now - 40 },
        { senderCharacterID = FOURTH, senderName = "Fourthchar", itemID = 7004, quantity = 1, observedAt = now - DAY },
    }
    -- A complete scan at `now` already saw everything sent before it.
    local transit = ByInterest(Evaluate({ I.transit }).opportunities, I.transit)
    Check(transferCalls[#transferCalls] == MAIN, target .. " transit: GetTransfers for the current character only")
    Check(#transit == 0, target .. " transit: nothing arrived after the last complete scan; future send not arrived")
    addon.db.byCharacter[MAIN].coverage.observedAt = now - 2 * DAY
    transit = ByInterest(Evaluate({ I.transit }).opportunities, I.transit)
    Check(#transit == 2 and transit[1].id == PROVIDER .. ":transit:" .. MAIN .. ":" .. THIRD, target .. " transit: arrived since the scan, newest sender first")
    local row = transit[1]
    Check(row.kind == "collect" and row.priority == 2 and row.scope == "character" and row.who[1] == MAIN, target .. " transit: collect, priority 2, current character")
    Check(row.title == T("OPPORTUNITY.TRANSIT_TITLE", "Thirdchar", 3) and #row.detail == 2, target .. " transit: grouped by sender with item lines")
    Check(row.actions[1] == "openSource" and #row.itemIDs == 2, target .. " transit: openSource + itemIDs")
    transfers.records[#transfers.records + 1] = { senderCharacterID = FIFTH, senderName = "Fifthchar", itemID = 7005, quantity = 1, observedAt = now - 30 }
    transfers.records[#transfers.records + 1] = { senderCharacterID = ALT, senderName = "Altchar", itemID = 7006, quantity = 1, observedAt = now - 20 }
    transit = ByInterest(Evaluate({ I.transit }).opportunities, I.transit)
    Check(#transit == 3 and not Find(transit, PROVIDER .. ":transit:" .. MAIN .. ":" .. FOURTH), target .. " transit: four senders capped at 3, oldest dropped")
    addon.db.byCharacter[MAIN].coverage.observedAt = now
    addon.Items.GetTransfers = originalTransfers

    ---------------------------------------------------------------------------
    -- mail-send-to-need
    ---------------------------------------------------------------------------
    local function Need(id, characterID, itemID, quantity, targetType)
        return { id = id, title = "Need " .. id, providerID = "YiboVault:targets", objectID = itemID, targetType = targetType or "inventory",
            scope = { mode = "character", characterID = characterID }, conditions = { quantity = quantity } }
    end
    local needs = {
        Need("n-own", MAIN, 5001, 5),           -- own need: never offered
        Need("n-alt", ALT, 5001, 5),            -- 12 held -> send 5
        Need("n-third", THIRD, 5002, 10),       -- 4 held -> send 4
        Need("n-none", THIRD, 5003, 1),         -- none held
        Need("n-acct", nil, 5004, 1),           -- account scope: not a single recipient
        Need("n-y-four", FOURTH, 5005, 1),
        Need("n-z-five", FIFTH, 5006, 1),         -- fourth candidate: capped
    }
    needs[5].scope = { mode = "account", characterIDs = { ALT, THIRD } }
    vault.calls = {}
    local closed = ByInterest(Evaluate({ I.send }, { needs = needs }).opportunities, I.send)
    Check(#vault.calls == 1, target .. " send: one batched Vault call")
    local call = vault.calls[1]
    Check(#call.scope.characterIDs == 1 and call.scope.characterIDs[1] == MAIN and call.scope.mode == "characters", target .. " send: holdings for the current character only")
    Check(#closed == 3, target .. " send: cap 3")
    for _, opportunity in ipairs(closed) do
        Check(opportunity.forWhom[1] ~= MAIN and opportunity.who[1] == MAIN, target .. " send: only other characters' needs")
        Check(opportunity.needID ~= "n-own" and opportunity.needID ~= "n-none" and opportunity.needID ~= "n-acct", target .. " send: own / unheld / account needs skipped")
        Check(opportunity.priority == 2 and opportunity.scope == "character", target .. " send: priority 2 while the mailbox is closed")
        Check(opportunity.actions[1] == "prefillSend" and #opportunity.actions == 1 and opportunity.kind == "send", target .. " send: prefillSend action")
    end
    local toAlt = Find(closed, PROVIDER .. ":send:n-alt:5001")
    Check(toAlt and toAlt.needID == "n-alt" and toAlt.itemID == 5001 and toAlt.forWhom[1] == ALT and toAlt.baseKey == "mail-send:n-alt:5001", target .. " send: needID/itemID/forWhom/baseKey")
    Check(toAlt.title:find("Altchar", 1, true) and toAlt.title:find("5", 1, true), target .. " send: \"寄给 <角色>\" with wanted quantity")
    Check(Find(closed, PROVIDER .. ":send:n-third:5002").title:find("4", 1, true), target .. " send: quantity limited by bag count")
    local open = ByInterest(Evaluate({ I.send }, { needs = needs, context = { characterID = MAIN, mailboxOpen = true } }).opportunities, I.send)
    Check(open[1].priority == 1 and open[1].scope == "here", target .. " send: priority 1 / here when the mailbox is open")
    vault.pending = true
    local pending = Evaluate({ I.send }, { needs = needs })
    Check(#pending.opportunities == 0 and pending.complete == false and Opp.vaultPending, target .. " send: Vault index pending -> incomplete")
    vault.pending = false
    Check(#ByInterest(Evaluate({ I.send }, { needs = needs }).opportunities, I.send) == 3, target .. " send: rows back once Vault is ready")

    -- Nothing above scanned the mailbox, bags or Vault inventory.
    Check(scans.total == 0 and vault.queries == 0, target .. ": Evaluate made no scan or native inventory calls")

    -- Change notifications: Mail publications and Vault readiness.
    local changes = {}
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", changes, function(_, changed, change)
        if changed.providerID == PROVIDER then changes[#changes + 1] = change end
    end)
    addon.Items.Events:Emit({ characterID = MAIN }); addon.Items.Events:Emit({ characterID = ALT })
    hub.flush()
    Check(#changes == 1 and #changes[1].interestIDs == 3 and changes[1].reason == "mail-snapshot-changed", target .. ": mail changes coalesce into one notification")
    vault.pending = true; Evaluate({ I.send }, { needs = needs }); vault.pending = false
    core.Contracts:NotifyChanged("YiboVault", core.Contracts:Resolve("vault.items", { major = 1 }).registrationRef, { reason = "ready" })
    hub.flush()
    Check(#changes == 2 and changes[2].interestIDs[1] == I.send and not Opp.vaultPending, target .. ": Vault ready re-requests send-to-need once")
    core.Events:Unregister("BUSINESS_CONTRACT_CHANGED", changes)
    Evaluate({ I.send }, { needs = needs })

    ---------------------------------------------------------------------------
    -- Activate: prefillSend with a fake compose; never sends.
    ---------------------------------------------------------------------------
    local compose, controller = addon.Compose, addon.RuleSendController
    local mailboxOpen = false
    addon.Scanner.IsOpen = function() return mailboxOpen end
    local draft, attached, sent = {}, {}, 0
    compose.OpenNative = function() return true end
    compose.CanEditAttachments = function() return true end
    compose.CanPickupItems = function() return true end
    compose.HasCursorItem = function() return false end
    compose.AttachmentCapacity = function() return 12 end
    compose.BagItems = function() return {
        { bag = 0, slot = 1, itemID = 5001, quantity = 10, itemLink = "[Ore]", name = "Ore" },
        { bag = 0, slot = 2, itemID = 5001, quantity = 2, itemLink = "[Ore]", name = "Ore" },
        { bag = 1, slot = 1, itemID = 5002, quantity = 4, itemLink = "[Herb]", name = "Herb" },
    } end
    compose.WriteDraftFields = function(_, fields) for key, value in pairs(fields) do draft[key] = value end end
    compose.AttachBagItem = function(_, item, index) attached[#attached + 1] = { item = item, index = index }; return true end
    controller.Guard = function() return true end
    controller.DraftEmpty = function() return true end
    controller.Send = function() sent = sent + 1 end
    env.SendMail = function() sent = sent + 1 end
    local originalCanSend = addon.Recipients.CanRuleSend
    addon.Recipients.CanRuleSend = function() return true end

    hub.printed[#hub.printed + 1] = "--"
    local before = #hub.printed
    local hint = Activate(toAlt.id, "prefillSend")
    Check(hint and hint.action == "hint" and #attached == 0, target .. " prefill: closed mailbox -> hint only")
    Check(#hub.printed == before + 1 and hub.printed[#hub.printed]:find("Altchar", 1, true), target .. " prefill: localized hint printed")
    mailboxOpen = true
    local filled = Activate(toAlt.id, "prefillSend")
    Check(filled and filled.action == "prefillSend", target .. " prefill: filled")
    Check(draft.recipient and draft.recipient:find("Altchar", 1, true), target .. " prefill: recipient")
    -- Whole stacks, smallest first, until the wanted 5 are covered: 2 + 10.
    Check(#attached == 2 and attached[1].item.slot == 2 and attached[1].index == 1 and attached[2].item.slot == 1
        and attached[2].index == 2, target .. " prefill: attachments from bag stacks, smallest first")
    local total = 0
    for _, entry in ipairs(attached) do total = total + entry.item.quantity; Check(entry.item.itemID == 5001, target .. " prefill: only the needed item") end
    Check(total >= 5 and filled.quantity == total, target .. " prefill: covers the wanted quantity")
    Check(type(draft.subject) == "string" and draft.subject ~= "", target .. " prefill: subject from compose helper")
    Check(sent == 0, target .. " prefill: never sends")
    -- Default click on a send row (openSource) is the prefilled letter too.
    attached = {}
    Check(Activate(toAlt.id, "openSource").action == "prefillSend", target .. " prefill: openSource on a send row prefills")
    controller.DraftEmpty = function() return false end
    attached = {}
    Check(Activate(toAlt.id, "prefillSend") == nil and #attached == 0, target .. " prefill: refuses a non-empty draft")
    controller.DraftEmpty = function() return true end
    addon.Recipients.CanRuleSend = originalCanSend

    ---------------------------------------------------------------------------
    -- Activate: openSource -> account page filtered to the character.
    ---------------------------------------------------------------------------
    local toggled
    core.AccountView.Toggle = function(_, pageID) toggled = pageID end
    local opened = Activate(fourth.id, "openSource")
    Check(opened and opened.characterID == FOURTH and toggled == "mail-inbox", target .. " openSource: Mail account page")
    local inbox = addon.WorkspaceState:Get().inbox
    Check(inbox.character == FOURTH and inbox.risk == "threeDays", target .. " openSource: filtered to character and expiry window")
    Activate(newAlt.id, "openSource")
    Check(addon.WorkspaceState:Get().inbox.character == ALT and addon.WorkspaceState:Get().inbox.risk == "all", target .. " openSource: new mail row unfiltered by risk")
    Check(select(2, Activate("nope", "openSource")) == "not-found", target .. " activate: unknown id")

    ---------------------------------------------------------------------------
    -- Through the real TaskHub engine: triggers, needs, cap, hub activation.
    ---------------------------------------------------------------------------
    Needs = taskhub.Needs
    H.Targets(hub, "YiboVault", "YiboVault:targets")
    Needs:Add({ providerID = "YiboVault:targets", objectID = 5001, scope = { mode = "character", characterID = ALT }, conditions = { count = 3 } })
    Needs:Add({ providerID = "YiboVault:targets", objectID = 5002, scope = { mode = "character", characterID = MAIN }, conditions = { count = 3 } })
    hub.run(2)
    O:ResetStats()
    hub.event("MAIL_SHOW"); hub.run(1)
    Check(O.stats.byProvider[PROVIDER] and O.stats.byProvider[PROVIDER].evaluate >= 1, target .. " hub: mailbox trigger evaluates Mail")
    local snapshot = O:GetSnapshot()
    local sends = {}
    for _, group in pairs(snapshot.groups) do
        for _, opportunity in ipairs(group) do if opportunity.interestID == I.send then sends[#sends + 1] = opportunity end end
    end
    Check(#sends == 1 and sends[1].forWhom[1] == ALT and sends[1].priority == 1 and sends[1].scope == "here", target .. " hub: send-to-need for the other character only, here + priority 1")
    local perInterest = {}
    for _, group in pairs(snapshot.groups) do
        for _, opportunity in ipairs(group) do
            if opportunity.providerID == PROVIDER then perInterest[opportunity.interestID] = (perInterest[opportunity.interestID] or 0) + 1 end
        end
    end
    for interestID, count in pairs(perInterest) do Check(count <= 3, target .. " hub: <= 3 rows for " .. interestID) end
    Check((snapshot.overflow[I.expiry] or 0) == 0, target .. " hub: Mail itself caps expiry, no TaskHub overflow")
    attached = {}
    addon.Recipients.CanRuleSend = function() return true end
    local activated = O:Activate(sends[1].id, "openSource")
    Check(activated and activated.action == "prefillSend" and #attached >= 1 and sent == 0, target .. " hub: TaskHub default action prefills, never sends")
    O:ResetStats()
    hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    Check(not O.stats.byProvider[PROVIDER] or O.stats.byProvider[PROVIDER].evaluate == 0, target .. " hub: zone trigger does not wake Mail")
end
C.Done()
