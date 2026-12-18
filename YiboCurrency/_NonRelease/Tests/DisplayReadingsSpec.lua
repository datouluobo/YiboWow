-- YiboCurrency `display.readings` v1 provider (Common/DisplayReadings.lua) on
-- the real Core manifests (API16) and the real YiboCurrency target manifests
-- for Mists and Forever.  Covers: Search (query, character filter, scope
-- kinds, cursor), Describe (labels, gone), Read for character / account /
-- money / item tokens, cap attention (holding and weekly), partial account
-- totals, unrecorded and notApplicable, NotifyChanged with characterIDs and
-- an end-to-end Core floating frame refresh, payloads.pin and the item menu
-- on account page cells, and the Core version gate.
-- Run from the workspace root: lua YiboCurrency/_NonRelease/Tests/DisplayReadingsSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end
local PROVIDER = "YiboCurrency:readings"
local CURRENT, ALT, NEWBIE = "Player-R2-1", "Player-R2-2", "Player-R2-3"

local function Configure(env)
    env.TEST_KEYS = { ctrl = false, alt = false, shift = false }
    env.IsControlKeyDown = function() return env.TEST_KEYS.ctrl end
    env.IsAltKeyDown = function() return env.TEST_KEYS.alt end
    env.IsShiftKeyDown = function() return env.TEST_KEYS.shift end
    env.GetMouseFocus = function() return env.TEST_FOCUS end
    env.GetMouseFoci = function() return { env.TEST_FOCUS } end
    env.GetItemInfo = function(id) if id == 43589 then return "Wintergrasp Mark" end end
    env.GetMoney = function() return 0 end
end

-- Boot Core + YiboCurrency for a target.  beforeAddon(env, core) runs after
-- Core is ready and before the addon initializes (used by the gate tests).
local function Start(target, beforeAddon)
    local env, core, event, flush = Boot(target, nil, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized() and core.API_VERSION >= 16, target .. ": Core API16 ready")
    -- Two more known characters (same realm, created through the Core store).
    local db = core.Database:GetDB()
    for index, id in ipairs({ ALT, NEWBIE }) do
        db.characters.byID[id] = { id = id, guid = id, name = "Alt" .. index, realm = "ProbeRealm", class = "DRUID", level = 10 }
        db.characters.seenOrder[id] = 10 + index
    end
    core.Characters:InvalidateAllCache()
    if beforeAddon then beforeAddon(env, core) end
    env.TEST_MESSAGES = {}
    for line in io.lines("YiboCurrency/YiboCurrency_" .. target .. ".toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then
            local chunk = assert(loadfile("YiboCurrency/" .. line)); setfenv(chunk, env); chunk("YiboCurrency", {})
        end
    end
    local Addon = env.YiboCurrency
    local ok
    if target == "Mists" then ok = Addon.CoreIntegration:Initialize() else ok = Addon:Initialize() end
    Check(ok, target .. ": YiboCurrency initializes")
    env.TEST_TIMERS = {}
    return env, core, Addon, flush
end

local function Ref(itemType, objectID, scope)
    return { providerID = PROVIDER, itemType = itemType, objectID = objectID, scope = scope }
end
local function Char(id) return { kind = "character", characterID = id } end
local ACCOUNT = { kind = "account", key = "account" }

local function Call(core, method, request)
    local descriptor = core.Contracts:List("display.readings", { major = 1 })
    for _, item in ipairs(descriptor) do
        if item.providerID == PROVIDER then return core.Contracts:Call("YiboCurrency", item, method, request) end
    end
    error("provider not registered")
end
local function Read(core, refs) return Call(core, "Read", { refs = refs }).readings end
local function HasLine(lines, text)
    for _, line in ipairs(lines or {}) do if line == text then return true end end
    return false
end

---------------------------------------------------------------------------
-- Shared checks on the Core side: registration, Core-visible Search, the
-- frame refresh on NotifyChanged, the pin payload and the item menu.
---------------------------------------------------------------------------
local function CoreSide(target, env, core, Addon, flush, sample)
    local R, actions, Menu = core.FloatingReadings, core.BusinessItemActions, core.ItemActionsMenu
    local T = function(key, ...) return core:Text(key, ...) end
    Check(R:GetProvider(PROVIDER) ~= nil, target .. ": Core discovers the provider")
    local again = Addon.DisplayReadings:Initialize()
    Check(again and #core.Contracts:List("display.readings", { major = 1 }) == 1, target .. ": registration is idempotent")

    -- Core search: query by localized name, character words parsed by Core.
    local found = R:Search(sample.query)
    local group = found.groups[1]
    Check(group and group.providerID == PROVIDER and #group.rows > 0, target .. ": Core search reaches the provider")
    local sawCurrent, sawAccount = false, false
    for _, row in ipairs(group.rows) do
        Check(row.ref.itemType == sample.itemType and row.ref.objectID == sample.objectID, target .. ": search rows match the query")
        if row.ref.scope.kind == "current" then sawCurrent = true end
        if row.ref.scope.kind == "account" then sawAccount = true end
    end
    Check(sawCurrent and sawAccount == sample.accountable, target .. ": search offers current and (when totalled) account")
    Check(group.providerTitle == Addon:T("CURRENCY.CURRENCY_OVERVIEW_370A71"), target .. ": providerTitle is the localized addon title")

    -- End-to-end: a visible frame reads, and NotifyChanged(characterIDs) refreshes it.
    local clock, timers = 1000, {}
    R:SetClock(function() return clock end, function() return env.GetServerTime() end,
        function(delay, callback) timers[#timers + 1] = { at = clock + delay, callback = callback } end)
    local function Run(advance)
        clock = clock + (advance or 0)
        local ran = true
        while ran do
            ran = false
            for index, timer in ipairs(timers) do
                if timer.at <= clock then table.remove(timers, index); timer.callback(); ran = true; break end
            end
        end
    end
    local frameID = assert(R:CreateFrame("Currency"))
    local ref = Ref(sample.itemType, sample.objectID, Char(CURRENT))
    assert(R:AddItem(frameID, ref))
    R:SetFrameVisible(frameID, true)
    Run(1)
    local item = R:GetDisplay(frameID).items[1]
    Check(item.state == "ok" and item.text == sample.text, target .. ": frame shows the cached value: " .. tostring(item.text))
    Check(item.label.title == sample.title and item.label.providerTitle == Addon:T("CURRENCY.CURRENCY_OVERVIEW_370A71"),
        target .. ": Describe label stored as the title snapshot")
    local changes = {}
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", changes, function(_, descriptor, change)
        if descriptor.providerID == PROVIDER then changes[#changes + 1] = change end
    end)
    sample.change()
    Check(#changes >= 1 and changes[1].characterIDs and changes[1].characterIDs[1] == CURRENT,
        target .. ": commit notifies with the committed characterID")
    Run(1)
    item = R:GetDisplay(frameID).items[1]
    Check(item.text == sample.changedText, target .. ": NotifyChanged refreshes the visible frame: " .. tostring(item.text))
    for index = #changes, 1, -1 do changes[index] = nil end
    Addon:NotifyChanged()
    Check(changes[1] and changes[1].labels == true and changes[1].characterIDs == nil, target .. ": global change re-describes everyone")
    -- Pinned values are never persisted by Core.
    local saved = core.Database:GetDB().settings.floatingDisplay.frames[frameID].items[1]
    Check(saved.ref.objectID == sample.objectID and saved.value == nil and saved.label.title == sample.title, target .. ": only the ref and label are saved")

    -- Account page cells: payloads.pin on character and total cells.
    local view = core.AccountView
    local page = view._pages.currency
    local parent = env.CreateFrame("Frame", nil, env.UIParent); parent:SetSize(1400, 600)
    Addon:CreateCurrencyPage(parent)
    local context = view:BuildContext(page)
    context.surfaceAvailableWidth = 1400
    Addon:RefreshCurrencyPage(parent, context)
    local row
    for _, candidate in ipairs(parent.currencyRows) do if candidate:IsShown() and candidate.entry.id == sample.entryID then row = candidate end end
    Check(row ~= nil, target .. ": sample row rendered")
    local characterIndex
    for index, header in ipairs(parent.currencyHeaders) do
        if header:IsShown() and index > 2 then
            local column = context.characters[index - 2]
            if column and column.id == CURRENT then characterIndex = index end
        end
    end
    Check(characterIndex ~= nil, target .. ": current character column rendered")
    local cell, total, name = row.goalHits[characterIndex], row.goalHits[2], row.goalHits[1]
    local binding = actions.bindings[cell]
    Check(binding and binding.payloads.pin and binding.label == row.entry.title, target .. ": character cell binds pin and label")
    local pinRef = binding.payloads.pin()
    Check(pinRef.providerID == PROVIDER and pinRef.itemType == sample.itemType and pinRef.objectID == sample.objectID
        and pinRef.scope.kind == "character" and pinRef.scope.characterID == CURRENT, target .. ": character pin ref")
    Check(sample.goals == (binding.GetIntent ~= nil), target .. ": action-center intent kept where goals apply")
    if binding.GetIntent then
        local intent = binding.GetIntent()
        Check(intent.providerID == "YiboCurrency:targets" and intent.objectID == sample.entryID and intent.scope.characterID == CURRENT,
            target .. ": GetIntent unchanged")
    end
    local totalBinding = actions.bindings[total]
    if sample.accountable then
        local accountRef = totalBinding and totalBinding.payloads.pin()
        Check(accountRef and accountRef.scope.kind == "account" and accountRef.scope.key == "account" and totalBinding.GetIntent == nil,
            target .. ": total cell pins the account total without an intent")
    else
        Check(totalBinding == nil, target .. ": a never-totalled entry binds no total cell")
    end
    local nameBinding = actions.bindings[name]
    Check(nameBinding == nil or nameBinding.payloads.pin == nil, target .. ": currency name cell has no pin")

    -- Menu: the gesture opens it with 固定到屏幕; pinning adds the ref.
    actions:SetOptions({ mode = "middle" })
    Check(actions:Handle(cell, "MiddleButton") == true and Menu:IsShown(), target .. ": gesture opens the item menu")
    local PIN = T("ITEM_ACTIONS.PIN")
    local pinRow = Menu:FindRow(PIN, 1)
    Check(pinRow ~= nil, target .. ": menu lists 固定到屏幕")
    local titleRow = Menu:GetRows(1)[1]
    Check(titleRow.text == T("ITEM_ACTIONS.TITLE", "ProbeCharacter", row.entry.title), target .. ": menu title is character · item: " .. tostring(titleRow.text))
    pinRow.scripts.OnEnter(pinRow)
    local frameRow = Menu:FindRow("Currency", 2)
    Check(frameRow and frameRow.check:IsShown(), target .. ": the frame already holding the ref is checked")
    local other = assert(R:CreateFrame("Other"))
    Menu:Rebuild(); pinRow = Menu:FindRow(PIN, 1); pinRow.scripts.OnEnter(pinRow)
    local otherRow = Menu:FindRow("Other", 2)
    otherRow.scripts.OnClick(otherRow)
    local frames = R:FindRef(pinRef)
    Check(#frames == 2 and (frames[1] == other or frames[2] == other), target .. ": menu pins into another frame")
    Menu:Hide()
    -- Tooltip hint comes from Core (gesture line plus pinned frames).
    env.GameTooltip:SetOwner(cell); env.GameTooltip.lines = {}
    local tooltipLines = {}
    local originalAdd = env.GameTooltip.AddLine
    env.GameTooltip.AddLine = function(_, text) tooltipLines[#tooltipLines + 1] = text end
    Addon:AddItemActionHint(cell)
    env.GameTooltip.AddLine = originalAdd
    Check(HasLine(tooltipLines, T("ITEM_ACTIONS.TOOLTIP_GESTURE", T("CORE.MIDDLE_CLICK"))), target .. ": tooltip shows 中键：项目操作")
    -- Preview (hover) cells never bind.
    local previewContext = view:BuildContext(page, { preview = true })
    previewContext.surfaceAvailableWidth = 1400
    Addon:SetCurrencyDisplay(sample.entryID, "hover", true)
    Addon:RefreshCurrencyPage(parent, previewContext)
    local previewBound = false
    for _, candidate in ipairs(parent.currencyRows) do
        for _, hit in pairs(candidate.goalHits or {}) do if hit:IsShown() and actions.bindings[hit] then previewBound = true end end
    end
    Check(not previewBound, target .. ": hover preview cells are not bound")
    R:SetClock()
end

---------------------------------------------------------------------------
-- Mists
---------------------------------------------------------------------------
do
    local target = "Mists"
    local env, core, Addon, flush = Start(target)
    local DR, Store = Addon.DisplayReadings, Addon.Store
    local now = env.GetServerTime()
    Check(DR.ref ~= nil, target .. ": provider registered with API16")
    local VALOR, JUSTICE, HONOR = 396, 395, 392
    local function Cell(quantity, extra)
        local cell = { quantity = quantity, state = "known", observedAt = now, weeklyState = "unknown" }
        for key, value in pairs(extra or {}) do cell[key] = value end
        return cell
    end
    -- Current: weekly 950/1000 (95%) Valor, Justice 3700/4000 (92.5%), Honor 100/4000.
    assert(Store:Commit(CURRENT, "native", { moneyCopper = 12345678, moneyState = "known", currencies = {
        [VALOR] = Cell(1800, { maxQuantity = 3000, weeklyQuantity = 950, maxWeeklyQuantity = 1000, weeklyResetAt = now + 86400, weeklyState = "known" }),
        [JUSTICE] = Cell(3700, { maxQuantity = 4000 }),
        [HONOR] = Cell(100, { maxQuantity = 4000 }),
    } }, "known"))
    assert(Store:Commit(CURRENT, "carriedTokens", { items = { [43589] = { carried = 5 } } }, "partial"))
    -- Alt: money and Honor only (no Valor or Justice cell).
    assert(Store:Commit(ALT, "native", { moneyCopper = 20000, moneyState = "known", currencies = { [HONOR] = Cell(300, { maxQuantity = 4000 }) } }, "known"))
    -- NEWBIE has no snapshot at all.

    -- Search directly: character filter, scope kinds, cursor.
    local valorTitle = Addon:T("CURRENCY.VALOR_POINTS_5983A0")
    local result = Call(core, "Search", { query = valorTitle, limit = 10 })
    Check(#result.rows == 2 and result.rows[1].ref.scope.kind == "current" and result.rows[2].ref.scope.kind == "account",
        target .. ": empty character filter -> current + account")
    Check(result.rows[1].title == valorTitle and result.rows[1].shortTitle == Addon:T("CURRENCY.VALOR_5C5DBB")
        and result.rows[1].group == Addon:T("CURRENCY.CATACLYSM_MISTS_OF_PANDARIA_AFE11B"), target .. ": row title, short title and group")
    Check(result.rows[2].title == Addon:T("READINGS.ACCOUNT_TITLE", valorTitle), target .. ": account row is labelled")
    result = Call(core, "Search", { query = valorTitle, characterIDs = { ALT, NEWBIE, "missing" }, limit = 10 })
    Check(#result.rows == 2 and result.rows[1].ref.scope.characterID == ALT and result.rows[2].ref.scope.characterID == NEWBIE,
        target .. ": characterIDs filter lists exactly the known characters")
    result = Call(core, "Search", { query = valorTitle, scopeKinds = { "account" }, limit = 10 })
    Check(#result.rows == 1 and result.rows[1].ref.scope.kind == "account", target .. ": scopeKinds narrows to account")
    result = Call(core, "Search", { query = "392", limit = 10 })
    Check(result.rows[1] and result.rows[1].ref.objectID == HONOR, target .. ": numeric query matches the currency ID")
    local page1 = Call(core, "Search", { limit = 3 })
    Check(#page1.rows == 3 and page1.nextCursor == 3, target .. ": empty query pages with a cursor")
    local page2 = Call(core, "Search", { limit = 3, cursor = page1.nextCursor })
    Check(#page2.rows == 3 and page2.rows[1].ref.objectID ~= page1.rows[1].ref.objectID or page2.rows[1].ref.scope.kind ~= page1.rows[1].ref.scope.kind,
        target .. ": cursor continues after the first page")
    Check(page1.rows[1].ref.itemType == "money" and page1.rows[1].ref.objectID == "gold", target .. ": money is objectID gold")
    local items = Call(core, "Search", { query = Addon:T("CURRENCY.WINTERGRASP_1A70D5"), limit = 10 }).rows
    Check(items[1] and items[1].ref.itemType == "item" and items[1].ref.objectID == 43589, target .. ": catalog item tokens are searchable by item ID")
    Check(#Call(core, "Search", { query = "no-such-currency-xyz", limit = 10 }).rows == 0, target .. ": unmatched query returns nothing")

    -- Describe.
    local described = Call(core, "Describe", { refs = {
        Ref("currency", VALOR, Char(CURRENT)), Ref("currency", VALOR, ACCOUNT), Ref("currency", 999999, Char(CURRENT)),
        Ref("money", "silver", Char(CURRENT)), Ref("currency", VALOR, { kind = "account", key = "realm:x" }) } }).items
    Check(described[1].title == valorTitle and described[1].shortTitle == Addon:T("CURRENCY.VALOR_5C5DBB")
        and described[1].providerTitle == Addon:T("CURRENCY.CURRENCY_OVERVIEW_370A71"), target .. ": Describe title/short/provider")
    Check(described[2].title == Addon:T("READINGS.ACCOUNT_TITLE", valorTitle), target .. ": Describe account title")
    Check(described[3].gone and described[4].gone and described[5].gone, target .. ": unknown objects and account keys are gone")

    -- Read: character values, cap attention, detail, observedAt.
    local readings = Read(core, {
        Ref("currency", VALOR, Char(CURRENT)), Ref("currency", JUSTICE, Char(CURRENT)), Ref("currency", HONOR, Char(CURRENT)),
        Ref("money", "gold", Char(CURRENT)), Ref("currency", VALOR, Char(ALT)), Ref("currency", VALOR, Char(NEWBIE)),
        Ref("item", 43589, Char(CURRENT)), Ref("currency", 999999, Char(CURRENT)), Ref("currency", VALOR, Char("Player-gone")) })
    local valor = readings[1]
    Check(valor.status == "ok" and valor.kind == "count" and valor.value == 1800 and valor.text == nil and valor.observedAt == now,
        target .. ": currency count with observedAt")
    Check(valor.attention == true and valor.tone == "warn", target .. ": weekly cap >= 90% raises attention and warn")
    Check(HasLine(valor.detail, Addon:FormatWeeklyProgress(Store:Get(CURRENT, "native").data.currencies[VALOR], Addon:GetCatalogEntry("currency:396"))),
        target .. ": detail carries weekly and holding cap progress")
    Check(readings[2].attention == true and readings[2].tone == "warn", target .. ": holding cap >= 90% raises attention")
    Check(readings[3].attention == nil and readings[3].tone == nil, target .. ": below 90% has no attention")
    local money = readings[4]
    Check(money.status == "ok" and money.value == 12345678 and money.text == Addon:FormatCompact({ quantity = 12345678 }, Addon:GetCatalogEntry("money")),
        target .. ": money keeps copper as value and the addon formatter as text")
    Check(readings[5].status == "unrecorded", target .. ": character without this currency is unrecorded")
    Check(readings[6].status == "unrecorded", target .. ": character with no snapshot is unrecorded")
    local token = readings[7]
    Check(token.status == "ok" and token.value == 5 and token.tone == "muted" and HasLine(token.detail, Addon:T("MIGRATION.CARRIED_ONLY")),
        target .. ": carried-only token is ok, muted, explained")
    Check(readings[8].status == "notApplicable" and readings[9].status == "unrecorded", target .. ": unknown object / unknown character")
    for _, reading in ipairs(readings) do Check(core.FloatingReadings.ValidReading(reading) ~= nil, target .. ": Core accepts every reading") end

    -- Account totals: unknown never counts as zero, partial is explained.
    readings = Read(core, { Ref("currency", VALOR, ACCOUNT), Ref("currency", HONOR, ACCOUNT), Ref("money", "gold", ACCOUNT),
        Ref("currency", 3350, ACCOUNT) })
    local account = readings[1]
    Check(account.status == "ok" and account.value == 1800, target .. ": account Valor sums recorded characters only")
    Check(HasLine(account.detail, Addon:T("READINGS.ACCOUNT_PARTIAL", 1)) and HasLine(account.detail, Addon:T("READINGS.ACCOUNT_CHARACTERS", 1)),
        target .. ": partial account total says how many characters are missing")
    Check(account.attention == true and account.tone == "warn" and HasLine(account.detail, Addon:T("READINGS.ACCOUNT_NEAR_CAP", 1)),
        target .. ": any character near cap marks the total")
    Check(readings[2].value == 400 and readings[2].tone == nil and not HasLine(readings[2].detail, Addon:T("READINGS.ACCOUNT_PARTIAL", 1)),
        target .. ": complete total is plain")
    Check(readings[3].value == 12365678 and readings[3].text == Addon:FormatCompact({ quantity = 12365678 }, Addon:GetCatalogEntry("money")),
        target .. ": account gold")
    Check(readings[4].status == "unrecorded", target .. ": nobody recorded -> unrecorded, not zero")
    local page = Addon:GetCurrencyProjection({}, Addon:GetEligibleCurrencyCharacters(core.Characters:GetAll()), { Addon:GetCatalogEntry("currency:392") })
    Check(page.totals["currency:392"].quantity == readings[2].value, target .. ": account total equals the page total")
    -- The level filter applies to the total as on the page.
    Addon:GetSettings().levelExpr = "20"
    Check(Read(core, { Ref("currency", HONOR, ACCOUNT) })[1].status == "unrecorded", target .. ": page level filter applies")
    Addon:GetSettings().levelExpr = ""
    -- Hidden characters are excluded as on the page.
    core.AccountView:GetSettings().hiddenCharacters[ALT] = true
    Check(Read(core, { Ref("currency", HONOR, ACCOUNT) })[1].value == 100, target .. ": hidden characters are not totalled")
    core.AccountView:GetSettings().hiddenCharacters[ALT] = nil
    -- Stale snapshot keeps its value, muted (the scanner stamps snapshot and cells together).
    local altNative = Store.db.characters[ALT].native
    altNative.observedAt, altNative.data.currencies[HONOR].observedAt = now - 2 * 86400, now - 2 * 86400
    local stale = Read(core, { Ref("currency", HONOR, Char(ALT)), Ref("currency", HONOR, ACCOUNT) })
    Check(stale[1].status == "ok" and stale[1].value == 300 and stale[1].tone == "muted" and stale[1].observedAt == now - 2 * 86400,
        target .. ": historical balance stays ok, muted, with its own observedAt")
    Check(stale[2].tone == "muted" and stale[2].observedAt == now - 2 * 86400, target .. ": account total reports the oldest record")
    altNative.observedAt, altNative.data.currencies[HONOR].observedAt = now, now
    -- Read never touches SavedVariables or the client.
    local before = Store.db.revision
    local originalGetMoney = env.GetMoney
    env.GetMoney = function() error("client read during Read") end
    Read(core, { Ref("money", "gold", Char(CURRENT)), Ref("currency", VALOR, ACCOUNT) })
    env.GetMoney = originalGetMoney
    Check(Store.db.revision == before, target .. ": Read only uses cached data")
    Check(#Read(core, {}) == 0, target .. ": empty batch")

    CoreSide(target, env, core, Addon, flush, {
        query = valorTitle, itemType = "currency", objectID = VALOR, entryID = "currency:396", accountable = true, goals = true,
        title = valorTitle, text = "1,800",
        change = function()
            local data = Store.db.characters[CURRENT].native.data
            local copy = Store.Copy(data); copy.currencies[VALOR].quantity = 2000
            assert(Store:Commit(CURRENT, "native", copy, "known"))
        end,
        changedText = "2,000",
    })
    print(target .. " done")
end

---------------------------------------------------------------------------
-- Forever
---------------------------------------------------------------------------
do
    local target = "Forever"
    local env, core, Addon, flush = Start(target)
    local DR, Store = Addon.DisplayReadings, Addon.Store
    local now = env.GetServerTime()
    Check(DR.ref ~= nil, target .. ": provider registered with API16")
    Addon.Scanner.inWorld = true
    Store.db.characters[CURRENT] = { moneyCopper = 50000, observedAt = now }
    Store.freshID = CURRENT
    Store.db.characters[ALT] = { moneyCopper = 30000, observedAt = now - 3600 }
    Store.db.nativeDiscovery = { schema = 1, directory = { [515] = { id = 515, name = "Darkmoon Prize Ticket", icon = 134481, discoveredAt = now, updatedAt = now } },
        characters = { [CURRENT] = { [515] = { quantity = 12, observedAt = now - 60, state = "known" } } } }
    Store.freshObservationsID, Store.freshObservations = CURRENT, { [515] = { quantity = 12, observedAt = now - 60, state = "known" } }
    Store.db.settings.customItems = { [6948] = "Hearthstone" }
    Store.db.itemSnapshots = { [CURRENT] = { [6948] = { count = 1, observedAt = now - 30 } } }

    local result = Call(core, "Search", { query = "Darkmoon", limit = 10 })
    Check(#result.rows == 1 and result.rows[1].ref.objectID == 515 and result.rows[1].ref.scope.kind == "current",
        target .. ": native currencies have no account row (page never totals them)")
    result = Call(core, "Search", { query = Addon:T("CURRENCY.GOLD_61F608"), limit = 10 })
    Check(#result.rows == 2 and result.rows[2].ref.scope.kind == "account", target .. ": gold offers an account total")
    Check(Call(core, "Search", { query = "Hearthstone", limit = 10 }).rows[1].ref.objectID == 6948, target .. ": custom item tokens are searchable")
    Check(Call(core, "Describe", { refs = { Ref("currency", 515, ACCOUNT) } }).items[1].gone, target .. ": account ref of a never-totalled currency is gone")

    local readings = Read(core, { Ref("money", "gold", Char(CURRENT)), Ref("money", "gold", Char(ALT)), Ref("money", "gold", Char(NEWBIE)),
        Ref("currency", 515, Char(CURRENT)), Ref("currency", 515, Char(ALT)), Ref("item", 6948, Char(CURRENT)),
        Ref("money", "gold", ACCOUNT), Ref("currency", 515, ACCOUNT) })
    Check(readings[1].status == "ok" and readings[1].value == 50000 and readings[1].text == Addon:FormatCompact({ quantity = 50000 }, { source = "money" })
        and readings[1].tone == nil and readings[1].observedAt == now, target .. ": current gold uses the Forever money formatter")
    Check(readings[2].value == 30000 and readings[2].tone == "muted" and readings[2].observedAt == now - 3600
        and HasLine(readings[2].detail, Addon:T("FOREVER.HISTORICAL_BALANCE")), target .. ": other character's gold is a historical balance")
    Check(readings[3].status == "unrecorded", target .. ": unrecorded character")
    Check(readings[4].value == 12 and readings[4].observedAt == now - 60 and readings[4].attention == nil,
        target .. ": native currency count with its observation time (no cap data on Forever)")
    Check(readings[5].status == "unrecorded", target .. ": no native observation -> unrecorded")
    Check(readings[6].value == 1 and readings[6].observedAt == now - 30, target .. ": custom item count and stamp")
    Check(readings[7].status == "ok" and readings[7].value == 80000 and readings[7].tone == "muted"
        and HasLine(readings[7].detail, Addon:T("READINGS.ACCOUNT_CHARACTERS", 2)), target .. ": account gold of admitted characters, historical muted")
    Check(readings[8].status == "notApplicable", target .. ": never-totalled currency has no account reading")
    -- Long Forever money text is clipped to whole gold for the 16-wide frame.
    Store.db.characters[ALT].moneyCopper = 123456789012
    local wide = Read(core, { Ref("money", "gold", Char(ALT)) })[1]
    Check(wide.text == Addon:T("READINGS.GOLD_ONLY", core.FloatingFormat.Count(12345678)) and wide.value == 123456789012,
        target .. ": wide money text falls back to whole gold: " .. tostring(wide.text))
    Store.db.characters[ALT].moneyCopper = 30000

    CoreSide(target, env, core, Addon, flush, {
        query = Addon:T("CURRENCY.GOLD_61F608"), itemType = "money", objectID = "gold", entryID = "money", accountable = true, goals = true,
        title = Addon:T("CURRENCY.GOLD_61F608"), text = Addon:FormatCompact({ quantity = 50000 }, { source = "money" }),
        change = function() assert(Store:Commit(CURRENT, 70000, now)) end,
        changedText = Addon:FormatCompact({ quantity = 70000 }, { source = "money" }),
    })
    print(target .. " done")
end

---------------------------------------------------------------------------
-- Version gate: older Core or missing capability -> one localized print,
-- no provider, no pin payload; the rest of the addon still initializes.
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever" }) do
    for _, case in ipairs({
        { name = "API15", apply = function(_, core) core.API_VERSION = 15 end },
        { name = "no floating-display", apply = function(_, core)
            local has = core.HasCapability
            core.HasCapability = function(self, name, version) if name == "floating-display" then return false end; return has(self, name, version) end
        end },
        { name = "business-item-actions:4", apply = function(_, core)
            local has = core.HasCapability
            core.HasCapability = function(self, name, version) if name == "business-item-actions" then return version <= 4 end; return has(self, name, version) end
        end },
    }) do
        local label = target .. " (" .. case.name .. ")"
        local env, core, Addon = Start(target, case.apply)
        local DR = Addon.DisplayReadings
        Check(DR.ref == nil and #core.Contracts:List("display.readings", { major = 1 }) == 0, label .. ": provider not registered")
        local upgrade = Addon:T("READINGS.CORE_UPGRADE")
        local count = 0
        for _, message in ipairs(env.TEST_MESSAGES) do if message:find(upgrade, 1, true) then count = count + 1 end end
        Check(count == 1, label .. ": one localized upgrade line (" .. count .. ")")
        Check(not DR:Initialize(), label .. ": retry stays disabled")
        count = 0
        for _, message in ipairs(env.TEST_MESSAGES) do if message:find(upgrade, 1, true) then count = count + 1 end end
        Check(count == 1, label .. ": the line is not repeated")
        Check(DR:PinRef({ source = "money", id = "money" }, CURRENT) == nil, label .. ": no pin refs")
        Check(core.AccountView._pages.currency ~= nil, label .. ": account page still registered")
        DR:NotifyChanged(CURRENT)
        local target2 = Addon.GoalTargets
        local control = env.CreateFrame("Button", nil, env.UIParent)
        if target2.ref then
            Check(target2:Bind(control, "money", CURRENT, { label = "Gold" }), label .. ": goal binding still works")
            local binding = core.BusinessItemActions.bindings[control]
            Check(binding.payloads.pin == nil and binding.GetIntent ~= nil, label .. ": no pin payload, intent kept")
        end
    end
end

print("DisplayReadingsSpec: " .. checks .. " checks passed")
