-- YiboMail `display.readings` v1 provider (Common/DisplayReadings.lua) and
-- the account page pin payloads, loaded from the real Mists and Forever
-- manifests on top of the real YiboCore (API16) manifest.  Covers: gate and
-- one-time upgrade print; registration through Core.Contracts; Search (per
-- character + account, query, scopeKinds, limit/cursor); Describe (titles,
-- gone); Read for unread / expiry / newMail in character and account scope;
-- account aggregation with unscanned / partial notes; expiry readyAt,
-- attention and tone; status mapping (unrecorded, closed-mailbox stale -> ok,
-- error, partial); NotifyChanged with characterIDs after a scan commit; Core
-- formatting of the readings; pin payload and the unified menu entry on the
-- account summary row and expiry cell.
-- Run from the workspace root: lua YiboMail/_NonRelease/Tests/DisplayReadingsSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local MAIN, ALT, NEW = "Player-Mail-1", "Player-Mail-2", "Player-Mail-3"
local NAMES = { [MAIN] = "Mainchar", [ALT] = "Altchar", [NEW] = "Newchar" }
local DAY = 86400

local function Configure(env)
    env.TEST_GUID = MAIN
    env.UnitName = function() return NAMES[env.TEST_GUID] or "Probe" end
    env.GetMouseFocus = function() return env.TEST_FOCUS end
    env.GetMouseFoci = function() return { env.TEST_FOCUS } end
    env.IsControlKeyDown = function() return false end
    env.IsAltKeyDown = function() return false end
    env.IsShiftKeyDown = function() return false end
end

local function LoadMail(env, target)
    for line in io.lines("YiboMail/YiboMail_" .. target .. ".toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then
            local chunk = assert(loadfile("YiboMail/" .. line:gsub("\\", "/"))); setfenv(chunk, env); chunk("YiboMail", {})
        end
    end
end

local function Start(target, configure)
    local env, core, event, flush = Boot(target, nil, nil, function(env) Configure(env); if configure then configure(env) end end)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    -- Seed the Core roster: Alt and New are known characters; Main is current.
    for _, id in ipairs({ ALT, NEW, MAIN }) do env.TEST_GUID = id; core.Characters:RefreshCurrent() end
    flush()
    Check(core.Characters:GetCurrentID() == MAIN, target .. ": Main is current")
    return env, core, event, flush
end

local function Mail(index, fields)
    local mail = { inboxIndex = index, signature = "sig" .. index .. (fields.tag or ""), sender = "S", subject = "Subject " .. index,
        money = 0, cod = 0, attachments = {}, mailType = "player", wasRead = false, state = "observed",
        observedAt = fields.now, daysLeftAtScan = 30, expiresAtEstimate = fields.now + 30 * DAY }
    for key, value in pairs(fields) do if key ~= "tag" and key ~= "now" then mail[key] = value end end
    return mail
end

local function Item(index) return { attachmentIndex = 1, itemID = 1000 + index, variantKey = "i" .. index, quantity = 1, name = "Item" .. index } end

-- Writes a cached snapshot the way CommitScan leaves it.
local function Seed(addon, characterID, mails, coverage)
    local records, keys = {}, {}
    for index, mail in ipairs(mails) do
        mail.mailKey = "k" .. characterID .. index
        records[mail.mailKey], keys[#keys + 1] = mail, mail.mailKey
    end
    addon.db.byCharacter[characterID] = { records = records, visibleKeys = keys, coverage = coverage,
        character = { id = characterID, name = NAMES[characterID] } }
end

local function Ref(itemType, scope)
    return { providerID = "YiboMail:readings", itemType = itemType, objectID = "self", scope = scope }
end
local function CharScope(id) return { kind = "character", characterID = id } end
local ACCOUNT = { kind = "account", key = "account" }

for _, target in ipairs({ "Mists", "Forever" }) do
    -------------------------------------------------------------------------
    -- Gate: an older Core keeps base mail running and prints once.
    -------------------------------------------------------------------------
    do
        local env, core = Start(target)
        local original = core.HasCapability
        core.HasCapability = function(self, name, version)
            if name == "floating-display" then return false end
            return original(self, name, version)
        end
        LoadMail(env, target)
        env.TEST_MESSAGES = {}
        local printed = {}
        env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) printed[#printed + 1] = message end }
        env.YiboMail.Frame.scripts.OnEvent(env.YiboMail.Frame, "ADDON_LOADED", "YiboMail")
        local addon = env.YiboMail
        Check(addon.initialized, target .. " gate: base mail initializes without floating-display")
        Check(addon.DisplayReadings.ref == nil, target .. " gate: provider not registered")
        Check(#core.Contracts:List("display.readings", { major = 1 }) == 0, target .. " gate: no readings provider in Core")
        local count = 0
        for _, message in ipairs(printed) do if message:find(addon:T("DISPLAY.CORE_REQUIRED"), 1, true) then count = count + 1 end end
        Check(count == 1, target .. " gate: one localized upgrade line")
        addon.DisplayReadings:Initialize(); addon.DisplayReadings:Initialize()
        count = 0
        for _, message in ipairs(printed) do if message:find(addon:T("DISPLAY.CORE_REQUIRED"), 1, true) then count = count + 1 end end
        Check(count == 1, target .. " gate: repeated initialize does not print again")
        Check(addon.DisplayReadings:PinRef("unread", MAIN) == nil, target .. " gate: no pin payload")
        Check(addon.GoalTargets.ref ~= nil, target .. " gate: view-mailbox target unaffected")
        local control = env.CreateFrame("Button", nil, env.UIParent)
        local clicked = 0
        addon.AccountPage:BindItemActions(control, { id = MAIN }, "unread", function() clicked = clicked + 1 end)
        local binding = core.BusinessItemActions.bindings[control]
        Check(binding and binding.payloads.actionCenter and not binding.payloads.pin, target .. " gate: row keeps the v1 intent binding only")
        local cell = env.CreateFrame("Button", nil, env.UIParent)
        addon.AccountPage:BindItemActions(cell, { id = MAIN }, "expiry", function() clicked = clicked + 1 end, true)
        Check(core.BusinessItemActions.bindings[cell] == nil, target .. " gate: pin-only cell is not bound")
        cell.scripts.OnClick(cell, "LeftButton")
        Check(clicked == 1, target .. " gate: pin-only cell keeps its original click")
    end

    -------------------------------------------------------------------------
    -- Supported Core.
    -------------------------------------------------------------------------
    local env, core, event, flush = Start(target)
    LoadMail(env, target)
    env.YiboMail.Frame.scripts.OnEvent(env.YiboMail.Frame, "ADDON_LOADED", "YiboMail")
    flush()
    local addon = env.YiboMail
    local Display = addon.DisplayReadings
    local T = function(key, ...) return addon:T(key, ...) end
    Check(addon.initialized and Display.ref, target .. ": provider registered")
    local list = core.Contracts:List("display.readings", { major = 1 })
    Check(#list == 1 and list[1].providerID == "YiboMail:readings" and list[1].owner == "YiboMail", target .. ": Core lists the provider")
    Check(core.FloatingReadings:GetProvider("YiboMail:readings") ~= nil, target .. ": FloatingReadings discovered the provider")
    local ref = Display.ref
    Check(Display:Initialize() == true and Display.ref == ref, target .. ": initialize is idempotent")
    local descriptor = list[1]
    local function Call(method, request) return core.Contracts:Call("YiboCore", descriptor, method, request) end

    -- Notifications observed through the real contract event.
    local notes = {}
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", notes, function(_, changed, change)
        if changed.providerID == "YiboMail:readings" then notes[#notes + 1] = change end
    end)

    local now = env.GetServerTime()

    -------------------------------------------------------------------------
    -- Search
    -------------------------------------------------------------------------
    local result = Call("Search", { limit = 50 })
    Check(#result.rows == 6, target .. ": empty search returns current + account rows")
    Check(result.rows[1].ref.scope.kind == "current" and result.rows[4].ref.scope.kind == "account", target .. ": current first, account last")
    Check(result.rows[1].ref.itemType == "unread" and result.rows[2].ref.itemType == "expiry" and result.rows[3].ref.itemType == "newMail",
        target .. ": three item types")
    Check(result.rows[1].title == T("DISPLAY.UNREAD_TITLE") and result.rows[4].title == T("DISPLAY.ACCOUNT_UNREAD_TITLE")
        and result.rows[1].providerTitle == T("DISPLAY.PROVIDER_TITLE"), target .. ": localized titles")
    for _, row in ipairs(result.rows) do
        Check(core.FloatingReadings.NormalizeRef(row.ref) ~= nil and row.ref.objectID == "self", target .. ": rows are valid PinRefs")
    end
    result = Call("Search", { characterIDs = { MAIN, ALT, "Player-Unknown" }, limit = 50 })
    Check(#result.rows == 9 and result.rows[1].ref.scope.characterID == MAIN and result.rows[4].ref.scope.characterID == ALT,
        target .. ": requested characters (known only) + account")
    result = Call("Search", { characterIDs = { MAIN }, scopeKinds = { "account" }, limit = 50 })
    Check(#result.rows == 3 and result.rows[1].ref.scope.kind == "account", target .. ": scopeKinds filters to account")
    result = Call("Search", { query = T("DISPLAY.EXPIRY_SHORT"), limit = 50 })
    Check(#result.rows >= 1, target .. ": localized query matches")
    for _, row in ipairs(result.rows) do Check(row.ref.itemType == "expiry", target .. ": query keeps expiry rows only") end
    result = Call("Search", { query = "zzzz-none", limit = 50 })
    Check(#result.rows == 0, target .. ": unmatched query returns nothing")
    local first = Call("Search", { characterIDs = { MAIN, ALT }, limit = 4 })
    local second = Call("Search", { characterIDs = { MAIN, ALT }, limit = 4, cursor = first.nextCursor })
    Check(#first.rows == 4 and first.nextCursor == 4 and #second.rows == 4 and second.rows[1].ref.scope.characterID == ALT,
        target .. ": limit and cursor page the rows")
    local search = core.FloatingReadings:Search("", { providerID = "YiboMail:readings" })
    Check(#search.groups == 1 and #search.groups[1].rows == 6, target .. ": Core search aggregator accepts the rows")

    -------------------------------------------------------------------------
    -- Describe
    -------------------------------------------------------------------------
    local described = Call("Describe", { refs = { Ref("expiry", CharScope(MAIN)), Ref("newMail", ACCOUNT),
        { providerID = "YiboMail:readings", itemType = "other", objectID = "self", scope = ACCOUNT } } })
    Check(described.items[1].title == T("DISPLAY.EXPIRY_TITLE") and described.items[1].shortTitle == T("DISPLAY.EXPIRY_SHORT"),
        target .. ": describe character title")
    Check(described.items[2].title == T("DISPLAY.ACCOUNT_NEW_MAIL_TITLE"), target .. ": describe account title")
    Check(described.items[3].gone == true, target .. ": unknown item type is gone")

    -------------------------------------------------------------------------
    -- Unrecorded before any scan.
    -------------------------------------------------------------------------
    local readings = Call("Read", { refs = { Ref("unread", CharScope(NEW)), Ref("expiry", CharScope(NEW)),
        Ref("newMail", CharScope(NEW)), Ref("unread", ACCOUNT) } }).readings
    Check(readings[1].status == "unrecorded" and readings[2].status == "unrecorded" and readings[3].status == "unrecorded",
        target .. ": never scanned -> unrecorded")
    Check(readings[4].status == "unrecorded", target .. ": account without any scan -> unrecorded")

    -------------------------------------------------------------------------
    -- Cached snapshots: Main (current, closed mailbox), Alt (partial).
    -------------------------------------------------------------------------
    Seed(addon, MAIN, {
        Mail(1, { now = now, attachments = { Item(1) }, expiresAtEstimate = now + 2 * DAY, openedByUser = true, noticeHandled = true }),
        Mail(2, { now = now, money = 5000, expiresAtEstimate = now + 10 * DAY, noticeHandled = false }),
        Mail(3, { now = now, money = 300, cod = 100, expiresAtEstimate = now + 20 * DAY, noticeHandled = true }),
        Mail(4, { now = now, expiresAtEstimate = now + 25 * DAY, noticeHandled = true }),
    }, { status = "known", observedAt = now - 60, currentCount = 4, totalCount = 4, revision = 1 })
    Seed(addon, ALT, {
        Mail(1, { now = now - DAY, attachments = { Item(2) }, expiresAtEstimate = now + 10 * 3600, noticeHandled = true }),
        Mail(2, { now = now - DAY, attachments = { Item(3) }, expiresAtEstimate = now + 9 * DAY, noticeHandled = true }),
    }, { status = "partial", observedAt = now - DAY, currentCount = 2, totalCount = 5, unscannedCount = 3, revision = 1 })

    local state = addon.Items:GetState(MAIN)
    Check(state.status == "stale" and state.lastScanStatus == "known", target .. ": Mail reports closed-mailbox snapshot as stale")
    readings = Call("Read", { refs = { Ref("unread", CharScope(MAIN)), Ref("expiry", CharScope(MAIN)), Ref("newMail", CharScope(MAIN)) } }).readings
    Check(readings[1].status == "ok" and readings[1].kind == "count" and readings[1].value == 2 and readings[1].observedAt == now - 60,
        target .. ": unread counts attachments/collectable gold, excludes COD-only and empty letters")
    Check(readings[1].detail == nil, target .. ": complete scan has no partial note")
    Check(readings[2].status == "ok" and readings[2].kind == "state" and readings[2].readyAt == now + 2 * DAY,
        target .. ": expiry readyAt is the earliest expiry")
    Check(readings[2].attention == true and readings[2].tone == "warn", target .. ": expiry within 3 days -> attention + warn")
    Check(readings[3].status == "ok" and readings[3].stateKey == "ready" and readings[3].attention == true
        and readings[3].text == T("DISPLAY.NEW_MAIL_COUNT", 1), target .. ": newMail follows the notice rule")

    readings = Call("Read", { refs = { Ref("unread", CharScope(ALT)), Ref("expiry", CharScope(ALT)), Ref("newMail", CharScope(ALT)) } }).readings
    Check(readings[1].status == "ok" and readings[1].value == 2 and readings[1].detail[1] == T("DISPLAY.DETAIL_PARTIAL", 2, 5),
        target .. ": partial -> ok with a lower-bound note")
    Check(readings[2].readyAt == now + 10 * 3600 and readings[2].tone == "bad" and readings[2].attention == true,
        target .. ": expiry within a day -> bad")
    Check(readings[3].status == "ok" and readings[3].stateKey == "none" and not readings[3].attention, target .. ": no new mail -> none")

    -- Expiry beyond three days; expired; unknown.
    local snapshot = addon.db.byCharacter[MAIN]
    snapshot.records[snapshot.visibleKeys[1]].expiresAtEstimate = now + 5 * DAY
    local reading = Call("Read", { refs = { Ref("expiry", CharScope(MAIN)) } }).readings[1]
    Check(reading.readyAt == now + 5 * DAY and not reading.attention and reading.tone == nil, target .. ": > 3 days -> no attention")
    snapshot.records[snapshot.visibleKeys[1]].expiresAtEstimate = now - 10
    reading = Call("Read", { refs = { Ref("expiry", CharScope(MAIN)) } }).readings[1]
    Check(reading.readyAt == nil and reading.text == T("DISPLAY.EXPIRED") and reading.tone == "bad" and reading.attention,
        target .. ": past estimate -> expired text, never Core 'ready'")
    snapshot.records[snapshot.visibleKeys[1]].expiresAtEstimate = now + 2 * DAY

    -- Arrival signal while no notice letter exists.
    addon.db.mailArrivalSignals[NEW] = { present = true, awaitingScan = true, observedAt = now - 5 }
    reading = Call("Read", { refs = { Ref("newMail", CharScope(NEW)), Ref("unread", CharScope(NEW)) } }).readings
    Check(reading[1].status == "ok" and reading[1].stateKey == "ready" and reading[1].text == T("DISPLAY.NEW_MAIL_PENDING")
        and reading[1].observedAt == now - 5, target .. ": arrival signal awaiting scan -> new mail")
    Check(reading[2].status == "unrecorded", target .. ": arrival alone does not record unread")
    addon.db.mailArrivalSignals[NEW] = nil

    -------------------------------------------------------------------------
    -- Account aggregation.
    -------------------------------------------------------------------------
    readings = Call("Read", { refs = { Ref("unread", ACCOUNT), Ref("expiry", ACCOUNT), Ref("newMail", ACCOUNT) } }).readings
    local unread, expiry, newMail = readings[1], readings[2], readings[3]
    Check(unread.status == "ok" and unread.value == 4, target .. ": account unread sums known characters")
    Check(unread.observedAt == now - DAY, target .. ": account observedAt is the oldest contributing scan")
    local function HasLine(detail, text) for _, line in ipairs(detail or {}) do if line == text then return true end end return false end
    Check(HasLine(unread.detail, T("DISPLAY.DETAIL_UNSCANNED", 1)) and HasLine(unread.detail, T("DISPLAY.DETAIL_PARTIAL_CHARACTERS", 1)),
        target .. ": account notes unscanned and partial characters")
    local altName = core.Characters:FormatName(core.Characters:Get(ALT), { nameMode = "short" })
    Check(HasLine(unread.detail, T("DISPLAY.DETAIL_CHARACTER_COUNT", altName, 2)), target .. ": account detail names characters")
    Check(expiry.readyAt == now + 10 * 3600 and expiry.attention and expiry.tone == "bad"
        and HasLine(expiry.detail, T("DISPLAY.DETAIL_EARLIEST", altName)), target .. ": account expiry is the earliest, naming the character")
    Check(newMail.stateKey == "ready" and newMail.text == T("DISPLAY.NEW_MAIL_CHARACTERS", 1), target .. ": account newMail counts characters")
    Check(#unread.detail <= 6, target .. ": detail stays within six lines")

    -------------------------------------------------------------------------
    -- Error: current character scan failure.
    -------------------------------------------------------------------------
    addon.Scanner.lastError = "boom"
    readings = Call("Read", { refs = { Ref("unread", CharScope(MAIN)), Ref("unread", ACCOUNT), Ref("unread", CharScope(ALT)) } }).readings
    Check(readings[1].status == "error" and readings[1].code == "mail-scan-error", target .. ": Mail error -> error")
    Check(readings[2].status == "ok" and HasLine(readings[2].detail, T("DISPLAY.DETAIL_FAILED", 1)), target .. ": account notes failures")
    Check(readings[3].status == "ok", target .. ": other characters keep their reading")
    addon.Scanner.lastError = nil

    -------------------------------------------------------------------------
    -- Core formatting and frame models.
    -------------------------------------------------------------------------
    local R = core.FloatingReadings
    local frameID = assert(R:CreateFrame("Mail"))
    assert(R:AddItem(frameID, Ref("unread", CharScope(MAIN))))
    assert(R:AddItem(frameID, Ref("expiry", { kind = "current" })))
    assert(R:AddItem(frameID, Ref("unread", ACCOUNT)))
    R:SetFrameVisible(frameID, true)
    R:MarkAllDirty(true)
    R:Flush()
    local display = R:GetDisplay(frameID, { now = now })
    Check(display.items[1].text == "2" and display.items[1].state == "ok", target .. ": Core formats the unread count")
    Check(display.items[2].countdown == true and display.items[2].attention == true and display.items[2].toneKey ~= "text",
        target .. ": Core shows the expiry countdown with attention")
    Check(display.items[3].text == "4" and #display.items[3].detail >= 2, target .. ": account item with detail")
    Check(display.items[1].label.title == T("DISPLAY.UNREAD_TITLE"), target .. ": Describe label snapshot stored")

    -------------------------------------------------------------------------
    -- NotifyChanged after a real scan commit.
    -------------------------------------------------------------------------
    local main = core.Characters:Get(MAIN, { identityOnly = true })
    local before = #notes
    addon:CommitScan(main, { Mail(1, { now = now, tag = "x", attachments = { Item(9) } }) },
        { status = "known", currentCount = 1, totalCount = 1, unscannedCount = 0, observedAt = now, clockSource = "server" })
    Check(#notes > before, target .. ": scan commit notifies Core")
    local change = notes[#notes]
    Check(change.characterIDs and change.characterIDs[1] == MAIN and #change.characterIDs == 1, target .. ": notification carries characterIDs")
    reading = Call("Read", { refs = { Ref("unread", CharScope(MAIN)) } }).readings[1]
    Check(reading.value == 1 and reading.observedAt == now, target .. ": read reflects the committed scan")
    before = #notes
    addon:WithPublicationBatch(function()
        addon:Publish(MAIN, {}, {}, "scan", true)
        addon:Publish(MAIN, {}, {}, "scan", true)
    end)
    Check(#notes == before + 1, target .. ": batched publications notify once per character")

    -------------------------------------------------------------------------
    -- Pin payload and menu on the account summary.
    -------------------------------------------------------------------------
    Check(Display:PinRef("unread", MAIN).scope.characterID == MAIN and Display:PinRef("bogus", MAIN) == nil, target .. ": PinRef")
    local parent = env.CreateFrame("Frame", nil, env.UIParent)
    parent:SetSize(1200, 600)
    addon.AccountPage:CreateSummary(parent)
    local opened
    parent.onCharacter = function(id, risk) opened = { id, risk } end
    local characters = { core.Characters:Get(MAIN), core.Characters:Get(ALT) }
    local context = { characters = characters, GetFieldVisible = function() return true end }
    addon.AccountPage:RefreshSummary(parent, context)
    local row = parent.mailRows[1]
    local actions, Menu = core.BusinessItemActions, core.ItemActionsMenu
    local binding = actions.bindings[row]
    Check(binding and type(binding.payloads.pin) == "function" and type(binding.payloads.actionCenter) == "function",
        target .. ": character row binds pin + view-mailbox intent")
    local pin = binding.payloads.pin()
    Check(pin.providerID == "YiboMail:readings" and pin.itemType == "unread" and pin.scope.characterID == MAIN, target .. ": row pin payload")
    local link
    for _, candidate in ipairs(row.links or {}) do if actions.bindings[candidate] then link = candidate; break end end
    Check(link ~= nil, target .. ": expiry/alert cell is bound")
    local linkBinding = actions.bindings[link]
    Check(linkBinding.payloads.pin().itemType == "expiry" and linkBinding.payloads.actionCenter == nil, target .. ": cell binds pin only")
    actions:SetOptions({ mode = "middle" })
    Check(actions:IsAvailable(row) and actions:IsAvailable(link), target .. ": pin operation available")
    Check(actions:Handle(row, "MiddleButton") == true and Menu:IsShown(), target .. ": gesture opens the unified menu")
    local texts = {}
    for _, menuRow in ipairs(Menu:GetRows(1)) do texts[#texts + 1] = menuRow.text end
    local PIN = core:Text("ITEM_ACTIONS.PIN")
    local hasPin = false
    for _, text in ipairs(texts) do if text == PIN then hasPin = true end end
    Check(hasPin, target .. ": menu lists pin to screen")
    Menu:Hide()
    Check(actions:Handle(link, "MiddleButton") == true and Menu:IsShown(), target .. ": cell gesture opens the menu")
    local pinRow = Menu:FindRow(PIN, 1)
    pinRow.scripts.OnEnter(pinRow)
    local newRow = Menu:FindRow(core:Text("ITEM_ACTIONS.NEW_FRAME"), 2)
    Check(newRow ~= nil, target .. ": pin submenu offers a new frame")
    newRow.scripts.OnClick(newRow)
    local found = R:FindRef(Ref("expiry", CharScope(MAIN)))
    Check(found and #found >= 1, target .. ": pinning adds the expiry PinRef to a frame")
    Menu:Hide()
    opened = nil
    link.scripts.OnClick(link, "LeftButton")
    Check(opened and opened[1] == MAIN, target .. ": cell left click still opens the character")
    opened = nil
    row.scripts.OnClick(row, "LeftButton")
    Check(opened and opened[1] == MAIN and opened[2] == nil, target .. ": row left click unchanged")
    local tooltipLines = actions:TooltipLines({}, row)
    Check(#tooltipLines >= 1, target .. ": tooltip carries the item action line")

    -- Unregistering removes the pin operation; the row falls back cleanly.
    Display:Shutdown()
    Check(#core.Contracts:List("display.readings", { major = 1 }) == 0, target .. ": shutdown unregisters")
    addon.AccountPage:RefreshSummary(parent, context)
    binding = actions.bindings[parent.mailRows[1]]
    Check(binding and binding.payloads.pin == nil and binding.payloads.actionCenter, target .. ": without provider the row keeps the intent only")
    Check(Display:Initialize() == true and Display.ref ~= nil, target .. ": re-register after shutdown")
    print(string.format("PASS %s: YiboMail display.readings", target))
end
print(string.format("PASS: YiboMail DisplayReadingsSpec, %d checks", checks))
