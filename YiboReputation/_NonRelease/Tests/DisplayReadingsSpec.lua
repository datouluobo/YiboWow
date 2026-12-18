-- YiboReputation `display.readings` v1 provider and 固定到屏幕 cell payloads
-- (Common/DisplayReadings.lua). Boots the real YiboCore manifest and the real
-- YiboReputation target manifest for Mists and Forever in a synthetic client.
-- Covers: registration gate (API16 + floating-display:1 +
-- business-item-actions:5) with one upgrade line and no other loss; Search
-- (query, characterIDs, scopeKinds, limit/cursor, short titles, groups);
-- Describe; Read statuses (ok / unrecorded / notApplicable / error),
-- progress values, attention ≥ 95 %, tone, observedAt, detail; account scope
-- only for Forever account-wide factions; NotifyChanged after the plugin's
-- own commit; Core end-to-end read through FloatingReadings; matrix cells
-- bound with payloads.pin whose menu shows 固定到屏幕 (both targets keep the goal
-- intent).
-- Run from the workspace root: lua YiboReputation/_NonRelease/Tests/DisplayReadingsSpec.lua
local BootCore = dofile("_NonRelease/CoreForever/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end
local GUID, ALT, NOBODY = "Player-Rep-1", "Player-Rep-2", "Player-Rep-3"
local NOW = 1792339474

local function Has(list, text) for _, value in ipairs(list) do if value == text then return true end end return false end

---------------------------------------------------------------------------
-- Client fixtures per target
---------------------------------------------------------------------------
local function MistsClient(env, state)
    env.WOW_PROJECT_MISTS_CLASSIC = 19
    -- name, desc, standing, min, max, value, atWar, canWar, header, collapsed, hasRep, watched, child, factionID
    state.rows = {
        { "熊猫人之谜", nil, nil, nil, nil, nil, false, false, true, false, false, false, false, nil },
        { "阡陌客", nil, 6, 9000, 21000, 20500, false, false, false, false, true, false, false, 1272 },
        { "影踪派", nil, 8, 42000, 43000, 42999, false, false, false, false, true, false, false, 1270 },
        { "金莲教", nil, 5, 3000, 9000, 3600, false, false, false, false, true, false, false, 1269 },
    }
    env.GetNumFactions = function() state.reads = (state.reads or 0) + 1; return #state.rows end
    env.GetFactionInfo = function(index) local row = state.rows[index]; if row then return unpack(row, 1, 14) end end
    env.GetFactionInfoByID = function() return nil end
end

local function ForeverRow(id, name, reaction, minimum, maximum, value, account)
    return { factionID = id, name = name, reaction = reaction, currentReactionThreshold = minimum, nextReactionThreshold = maximum,
        currentStanding = value, isHeader = false, isHeaderWithRep = false, isAccountWide = account }
end
local function ForeverClient(env, state)
    state.rows = {
        { isHeader = true, isHeaderWithRep = false, name = "Group" },
        ForeverRow(72, "Stormwind", 5, 3000, 9000, 8800, false),
        ForeverRow(2600, "The Severed Threads of the Assembly", 8, 42000, 43000, 42999, true),
        ForeverRow(81, "Thunder Bluff", 2, -6000, -3000, -5000, false),
    }
    state.byID = {}
    for _, row in ipairs(state.rows) do if row.factionID then state.byID[row.factionID] = row end end
    env.C_Reputation = {
        GetNumFactions = function() state.reads = (state.reads or 0) + 1; return #state.rows end,
        GetFactionDataByIndex = function(index) return state.rows[index] end,
        GetFactionDataByID = function(id) return state.byID[id] end,
    }
    env.UnitFactionGroup = function() return "Horde" end
    env.issecretvalue = function() return false end
end

---------------------------------------------------------------------------
-- Boot: Core (actual manifest), then the target Reputation manifest.
-- `restrict(core)` may downgrade the Core before the plugin loads.
---------------------------------------------------------------------------
local function Boot(target, restrict)
    local forever = target == "Forever"
    local state = {}
    local env, core, fire, _, load = BootCore(forever, nil, nil, function(e)
        e.TEST_GUID = GUID
        e.GetServerTime = function() return NOW end
        e.IsLoggedIn = function() return true end
        e.date = os.date
        e.GetMouseFocus = function() return e.TEST_FOCUS end
        e.GetMouseFoci = function() return { e.TEST_FOCUS } end
        e.IsControlKeyDown = function() return false end
        e.IsAltKeyDown = function() return false end
        e.IsShiftKeyDown = function() return false end
        if forever then ForeverClient(e, state) else MistsClient(e, state) end
    end)
    fire("ADDON_LOADED"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
    if restrict then restrict(core) end
    local manifest = forever and "YiboReputation_Forever.toc" or "YiboReputation_Mists.toc"
    local version
    for line in io.lines("YiboReputation/" .. manifest) do
        line = line:gsub("\r", "")
        version = version or line:match("^## Version:%s*(%S+)")
        if line:match("%.lua$") then load("YiboReputation/" .. line:gsub("\\", "/"), "YiboReputation") end
    end
    fire("ADDON_LOADED", "YiboReputation")
    if forever then fire("PLAYER_ENTERING_WORLD") end
    local function Flush()
        for _ = 1, 30 do
            if #env.TEST_TIMERS == 0 then return end
            local pending = env.TEST_TIMERS; env.TEST_TIMERS = {}
            for _, timer in ipairs(pending) do timer[2]() end
        end
        error("timer loop")
    end
    Flush()
    return env, core, env.YiboReputation, fire, Flush, state, version
end

local function AddCharacter(core, id, name)
    local db = core.Database:GetDB()
    db.characters.byID[id] = { id = id, name = name, realm = "ProbeRealm", class = "MAGE", level = 90, seenOrder = 5 }
end

local function Call(core, method, request)
    local descriptor
    for _, item in ipairs(core.Contracts:List("display.readings", { major = 1 }) or {}) do
        if item.providerID == "YiboReputation:readings" then descriptor = item end
    end
    assert(descriptor, "provider registered")
    local result, code = core.Contracts:Call("YiboCore", descriptor, method, request)
    assert(result, method .. " failed: " .. tostring(code))
    return result
end
local function Ref(objectID, scope)
    return { providerID = "YiboReputation:readings", itemType = "reputation", objectID = objectID,
        scope = scope or { kind = "character", characterID = GUID } }
end
local function ReadOne(core, ref) return Call(core, "Read", { refs = { ref } }).readings[1] end

-- Watch Contracts:NotifyChanged for this provider.
local function WatchNotify(core, addon)
    local calls = {}
    local original = core.Contracts.NotifyChanged
    core.Contracts.NotifyChanged = function(self, owner, ref, change)
        if owner == "YiboReputation" and ref == addon.DisplayReadings.ref then calls[#calls + 1] = change end
        return original(self, owner, ref, change)
    end
    return calls
end

---------------------------------------------------------------------------
-- Matrix binding and menu
---------------------------------------------------------------------------
local function CheckMenu(target, env, core, addon, factionID, expectGoal)
    env.SlashCmdList.YIBOREPUTATION("")
    local panel = core.AccountView.frame.instances.reputation
    Check(panel and panel.matrixRows, target .. ": matrix rendered")
    local hit, rowNode
    for _, row in ipairs(panel.matrixRows) do
        if row:IsShown() and row.matrixNode and row.matrixNode.factionID == factionID and row.goalHits and row.goalHits[1] then
            hit, rowNode = row.goalHits[1], row.matrixNode
        end
    end
    Check(hit, target .. ": faction cell has an item-actions hit frame")
    local binding = core.BusinessItemActions.bindings[hit]
    Check(binding and binding.payloads and type(binding.payloads.pin) == "function", target .. ": binding carries payloads.pin")
    local pin = binding.payloads.pin()
    Check(pin.providerID == "YiboReputation:readings" and pin.itemType == "reputation" and pin.objectID == factionID
        and pin.scope.kind == "character" and pin.scope.characterID == GUID, target .. ": pin is the cell's character + faction")
    Check(binding.label == rowNode.title, target .. ": label is the faction title")
    Check((binding.GetIntent ~= nil) == expectGoal, target .. ": goal intent " .. (expectGoal and "kept" or "absent"))
    if expectGoal then
        local intent = binding.GetIntent()
        Check(intent.providerID == "YiboReputation:targets" and intent.objectID == factionID and intent.scope.characterID == GUID,
            target .. ": existing goal intent unchanged")
    end
    local Menu = core.ItemActionsMenu
    core.BusinessItemActions:SetOptions({ mode = "middle" })
    Check(core.BusinessItemActions:Handle(hit, "MiddleButton") == true and Menu:IsShown(), target .. ": middle click opens the menu")
    local texts = {}
    for _, row in ipairs(Menu:GetRows(1)) do texts[#texts + 1] = row.text end
    Check(Has(texts, core:Text("ITEM_ACTIONS.PIN")) and core:Text("ITEM_ACTIONS.PIN") == "固定到屏幕", target .. ": menu shows 固定到屏幕")
    Check(Has(texts, core:Text("ITEM_ACTIONS.TITLE", "ProbeCharacter", rowNode.title)), target .. ": menu title is 角色 · 声望")
    Menu:Hide()
    return panel, hit
end

---------------------------------------------------------------------------
-- Core end-to-end: pin into a visible frame and read through FloatingReadings.
---------------------------------------------------------------------------
local function EndToEnd(target, core, ref, expectText)
    local R = core.FloatingReadings
    local clock, timers = 100, {}
    R:SetClock(function() return clock end, function() return NOW end,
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
    local frameID = R:CreateFrame("Rep")
    assert(R:AddItem(frameID, ref))
    R:SetFrameVisible(frameID, true)
    Run(1)
    local model = R:GetDisplay(frameID).items[1]
    Check(model.state == "ok" and model.text == expectText, target .. ": Core formats the pinned reading (" .. tostring(model.text) .. ")")
    Check(model.title and model.title ~= "" and model.attention == true and model.detail and #model.detail >= 3,
        target .. ": Core keeps Describe label, attention and detail lines")
    return R, frameID, Run
end

---------------------------------------------------------------------------
-- Mists
---------------------------------------------------------------------------
do
    local target = "Mists"
    local env, core, addon, fire, flush, state, version = Boot(target)
    Check(addon.CoreIntegration.initialized and addon.VERSION == version and version == "1.11.0", target .. ": initialized from the manifest, 1.11.0")
    Check(addon.DisplayReadings and addon.DisplayReadings.ref, target .. ": display.readings registered")
    Check(core:CheckAPIVersion(16) and core:HasCapability("floating-display", 1) and core:HasCapability("business-item-actions", 5),
        target .. ": real Core provides API16 capabilities")
    local snapshot = addon:GetSnapshot(GUID)
    Check(snapshot and snapshot.state == "known" and snapshot.data.factions[1272], target .. ": plugin scan committed")
    -- Idempotent registration.
    local ref = addon.DisplayReadings.ref
    Check(addon.DisplayReadings:Initialize() and addon.DisplayReadings.ref == ref, target .. ": repeated Initialize keeps one registration")
    Check(#core.Contracts:List("display.readings", { major = 1 }) == 1, target .. ": one provider")

    AddCharacter(core, ALT, "Alt")
    AddCharacter(core, NOBODY, "Nobody")
    addon:CommitSnapshot(ALT, { contractVersion = 1, coverage = "registered-and-enumerated",
        factions = { [1272] = { factionID = 1272, state = "known", name = "阡陌客", standingID = 5, value = 4000, min = 3000, max = 9000 } },
        statuses = { [1272] = "known" } }, "known", { reason = "import" })

    -- Search
    local result = Call(core, "Search", { query = "阡陌", limit = 10 })
    Check(#result.rows == 1 and result.rows[1].ref.objectID == 1272 and result.rows[1].ref.scope.kind == "character"
        and result.rows[1].ref.scope.characterID == GUID, target .. ": query matches localized name; current character by default")
    Check(result.rows[1].title == "阡陌客" and result.rows[1].shortTitle == "阡陌客" and result.rows[1].group == "熊猫人之谜",
        target .. ": title, short title and expansion group")
    result = Call(core, "Search", { query = "阡陌", characterIDs = { GUID, ALT, "Missing-ID" }, limit = 10 })
    Check(#result.rows == 2 and result.rows[2].ref.scope.characterID == ALT, target .. ": one ref per requested known character")
    result = Call(core, "Search", { query = "阡陌", scopeKinds = { "account" }, limit = 10 })
    Check(#result.rows == 0, target .. ": MoP never offers account scope")
    result = Call(core, "Search", { limit = 2 })
    Check(#result.rows == 2 and result.nextCursor == 2, target .. ": empty query pages with a cursor")
    local second = Call(core, "Search", { limit = 2, cursor = result.nextCursor })
    Check(second.rows[1].ref.objectID ~= result.rows[1].ref.objectID, target .. ": cursor advances")
    addon:GetSettings().monitoredFactionIDs = { 1269 }
    result = Call(core, "Search", { limit = 1 })
    Check(result.rows[1].ref.objectID == 1269, target .. ": empty query lists monitored factions first")
    result = Call(core, "Search", { limit = 500 })
    Check(#result.rows <= 50, target .. ": limit capped at 50")
    for _, row in ipairs(result.rows) do
        Check(core.FloatingFormat.DisplayWidth(row.shortTitle) <= 12, target .. ": short title within 6 CJK / 12 Latin: " .. row.shortTitle)
    end

    -- Describe
    local described = Call(core, "Describe", { refs = { Ref(1272), Ref(424242) } }).items
    Check(described[1].title == "阡陌客" and described[1].providerTitle == addon:T("PAGE.TITLE") and described[1].group == "熊猫人之谜",
        target .. ": Describe title/providerTitle/group")
    Check(described[2].title == addon:T("MATRIX.UNKNOWN_REPUTATION", 424242), target .. ": unknown faction described by ID")

    -- Read
    local reading = ReadOne(core, Ref(1272))
    Check(reading.status == "ok" and reading.kind == "progress" and reading.value == 11500 and reading.max == 12000
        and reading.text == addon:T("STANDING.6") and reading.observedAt == snapshot.updatedAt, target .. ": progress within standing")
    Check(reading.attention == true, target .. ": ≥ 95 % of the level draws attention")
    Check(reading.detail[1] == addon:T("READINGS.DETAIL_STANDING", addon:T("STANDING.6"))
        and reading.detail[2] == addon:T("READINGS.DETAIL_PROGRESS", 11500, 12000, 95)
        and reading.detail[#reading.detail] == addon:T("READINGS.DETAIL_OBSERVED", os.date("%m-%d %H:%M", snapshot.updatedAt)),
        target .. ": detail lines standing/progress/snapshot time")
    reading = ReadOne(core, Ref(1269))
    Check(reading.status == "ok" and reading.value == 600 and reading.max == 6000 and not reading.attention, target .. ": 10 % has no attention")
    reading = ReadOne(core, Ref(1270))
    Check(reading.status == "ok" and reading.text == addon:T("STANDING.8") and reading.value == reading.max and reading.tone == "good"
        and not reading.attention, target .. ": maxed standing is good, not attention")
    reading = ReadOne(core, Ref(1272, { kind = "character", characterID = ALT }))
    Check(reading.status == "ok" and reading.value == 1000 and reading.text == addon:T("STANDING.5") and reading.observedAt,
        target .. ": offline character reads its stored snapshot")
    Check(ReadOne(core, Ref(1272, { kind = "character", characterID = NOBODY })).status == "unrecorded", target .. ": no snapshot -> unrecorded")
    Check(ReadOne(core, Ref(1270, { kind = "character", characterID = ALT })).status == "unrecorded", target .. ": faction not yet seen by that character -> unrecorded")
    Check(ReadOne(core, Ref(1341)).status == "notApplicable", target .. ": faction unavailable to the character -> notApplicable")
    Check(ReadOne(core, Ref(424242)).status == "notApplicable", target .. ": faction unknown to this client -> notApplicable")
    Check(ReadOne(core, Ref(1272, { kind = "account", key = "account" })).status == "notApplicable", target .. ": account scope -> notApplicable")
    local bad = Ref(1272); bad.itemType = "currency"
    Check(ReadOne(core, bad).status == "error", target .. ": foreign itemType -> error")
    local reads = state.reads
    Call(core, "Read", { refs = { Ref(1272), Ref(1269), Ref(1270) } })
    Call(core, "Search", { query = "影" })
    Call(core, "Describe", { refs = { Ref(1272) } })
    Check(state.reads == reads, target .. ": provider methods never scan the client")

    -- Notify after the plugin's own commit
    local calls = WatchNotify(core, addon)
    state.rows[2][6] = 20900
    addon:ScanCurrent("test")
    Check(#calls == 1 and calls[1].characterIDs[1] == GUID and #calls[1].characterIDs == 1, target .. ": commit notifies characterIDs")
    Check(ReadOne(core, Ref(1272)).value == 11900, target .. ": next Read sees the committed value")
    addon:ScanCurrent("test")
    Check(#calls == 1, target .. ": unchanged scan does not notify")

    -- Core end-to-end and matrix menu
    EndToEnd(target, core, Ref(1272), addon:T("STANDING.6"))
    CheckMenu(target, env, core, addon, 1272, true)
    print(string.format("%s: provider, notify and pin checks passed", target))
end

-- Mists gate: Core without floating-display -> one upgrade line, no provider,
-- page and goal bindings unchanged.
do
    local target = "Mists (old Core)"
    local env, core, addon = Boot("Mists", function(core)
        local has = core.HasCapability
        core.HasCapability = function(self, name, version)
            if name == "floating-display" then return false end
            return has(self, name, version)
        end
    end)
    Check(addon.CoreIntegration.initialized and addon.CoreIntegration.pageRegistered, target .. ": Reputation still initializes")
    Check(addon.DisplayReadings.ref == nil and #core.Contracts:List("display.readings", { major = 1 }) == 0, target .. ": no provider registered")
    local upgrade = addon:T("READINGS.CORE_UPGRADE")
    local count = 0
    for _, message in ipairs(env.TEST_MESSAGES) do if tostring(message):find(upgrade, 1, true) then count = count + 1 end end
    Check(count == 1 and upgrade:find("升级 YiboCore 以使用固定到屏幕", 1, true), target .. ": one localized upgrade line")
    addon.DisplayReadings:Initialize()
    count = 0
    for _, message in ipairs(env.TEST_MESSAGES) do if tostring(message):find(upgrade, 1, true) then count = count + 1 end end
    Check(count == 1, target .. ": upgrade line printed once per session")
    env.SlashCmdList.YIBOREPUTATION("")
    local panel = core.AccountView.frame.instances.reputation
    local hit
    for _, row in ipairs(panel.matrixRows) do
        if row:IsShown() and row.matrixNode and row.matrixNode.factionID == 1272 and row.goalHits then hit = row.goalHits[1] end
    end
    local binding = hit and core.BusinessItemActions.bindings[hit]
    Check(binding and binding.GetIntent and not (binding.payloads and binding.payloads.pin), target .. ": goal binding without pin")
    print(target .. ": gate checks passed")
end

---------------------------------------------------------------------------
-- Forever
---------------------------------------------------------------------------
do
    local target = "Forever"
    local env, core, addon, fire, flush, state, version = Boot(target)
    Check(addon.initialized and addon.VERSION == version and version == "0.5.0", target .. ": initialized from the manifest, 0.5.0")
    Check(addon.DisplayReadings and addon.DisplayReadings.ref, target .. ": display.readings registered")
    local snapshot = addon.Store.db.characters[GUID]
    Check(snapshot and snapshot.factions[72], target .. ": plugin scan committed")
    AddCharacter(core, ALT, "Alt")
    AddCharacter(core, NOBODY, "Nobody")
    addon.Store.db.characters[ALT] = { observedAt = NOW - 100, factions = {
        [72] = { factionID = 72, name = "Stormwind", reaction = 4, minimum = 0, maximum = 3000, value = 2900, isAccountWide = false, observedAt = NOW - 100 },
        [2600] = { factionID = 2600, name = "The Severed Threads of the Assembly", reaction = 7, minimum = 21000, maximum = 42000,
            value = 30000, isAccountWide = true, observedAt = NOW - 100 } } }
    addon:NotifyChanged()

    -- Search
    local result = Call(core, "Search", { query = "severed", limit = 10 })
    Check(#result.rows == 2 and result.rows[1].ref.scope.characterID == GUID and result.rows[2].ref.scope.kind == "account"
        and result.rows[2].ref.scope.key == "account", target .. ": account-wide faction offers character and account scope")
    Check(result.rows[1].shortTitle == "Severed" and core.FloatingFormat.DisplayWidth(result.rows[1].shortTitle) <= 12,
        target .. ": Latin short title derived on word boundary")
    result = Call(core, "Search", { query = "storm", limit = 10 })
    Check(#result.rows == 1 and result.rows[1].ref.scope.kind == "character", target .. ": character-only faction has no account row")
    result = Call(core, "Search", { query = "severed", scopeKinds = { "character" }, characterIDs = { ALT } })
    Check(#result.rows == 1 and result.rows[1].ref.scope.characterID == ALT, target .. ": scopeKinds and characterIDs filter")

    -- Describe
    local described = Call(core, "Describe", { refs = { Ref(72) } }).items[1]
    Check(described.title == "Stormwind" and described.shortTitle == "Stormwind" and described.providerTitle == addon:T("PAGE.TITLE"),
        target .. ": Describe")

    -- Read
    local reading = ReadOne(core, Ref(72))
    Check(reading.status == "ok" and reading.kind == "progress" and reading.value == 5800 and reading.max == 6000
        and reading.text == addon:T("STANDING.5") and reading.attention == true and reading.observedAt == NOW, target .. ": current progress")
    reading = ReadOne(core, Ref(81))
    Check(reading.status == "ok" and reading.tone == "bad" and reading.value == 1000 and reading.max == 3000, target .. ": hostile standing tone bad")
    reading = ReadOne(core, Ref(2600))
    Check(reading.text == addon:T("STANDING.8") and reading.tone == "good" and reading.value == reading.max
        and Has(reading.detail, addon:T("READINGS.DETAIL_ACCOUNT")), target .. ": maxed account-wide faction")
    reading = ReadOne(core, Ref(72, { kind = "character", characterID = ALT }))
    Check(reading.status == "ok" and reading.value == 2900 and reading.max == 3000 and reading.observedAt == NOW - 100
        and Has(reading.detail, addon:T("STATE.STALE")), target .. ": offline snapshot ok with observedAt and old-snapshot detail")
    reading = ReadOne(core, Ref(2600, { kind = "account", key = "account" }))
    Check(reading.status == "ok" and reading.value == reading.max and reading.observedAt == NOW, target .. ": account scope reads newest observation")
    Check(ReadOne(core, Ref(72, { kind = "account", key = "account" })).status == "notApplicable", target .. ": character-only faction has no account reading")
    Check(ReadOne(core, Ref(81, { kind = "character", characterID = ALT })).status == "unrecorded", target .. ": not observed for that character -> unrecorded")
    Check(ReadOne(core, Ref(72, { kind = "character", characterID = NOBODY })).status == "unrecorded", target .. ": no snapshot -> unrecorded")
    Check(ReadOne(core, Ref(55555)).status == "notApplicable", target .. ": unknown faction -> notApplicable")
    local reads = state.reads
    Call(core, "Read", { refs = { Ref(72), Ref(81), Ref(2600) } })
    Call(core, "Search", {})
    Check(state.reads == reads, target .. ": provider methods never scan the client")

    -- Notify after commit
    local calls = WatchNotify(core, addon)
    state.byID[72].currentStanding = 8900
    fire("UPDATE_FACTION"); flush()
    Check(#calls == 1 and calls[1].characterIDs[1] == GUID, target .. ": commit notifies characterIDs")
    Check(ReadOne(core, Ref(72)).value == 5900, target .. ": next Read sees the committed value")
    addon.Store:Delete({ id = ALT })
    Check(#calls == 2 and calls[2].characterIDs[1] == ALT, target .. ": character deletion notifies")

    EndToEnd(target, core, Ref(72), addon:T("STANDING.5"))
    -- Forever 0.5.0: the cell carries both 固定到屏幕 and the 加入行动中心 intent.
    CheckMenu(target, env, core, addon, 72, true)
    print(target .. ": provider, notify and pin checks passed")
end

do
    local target = "Forever (old Core)"
    local env, core, addon = Boot("Forever", function(core)
        local check = core.CheckAPIVersion
        core.CheckAPIVersion = function(self, version) return version <= 15 and check(self, version) end
    end)
    Check(addon.initialized, target .. ": Reputation still initializes on API15")
    Check(addon.DisplayReadings.ref == nil and #core.Contracts:List("display.readings", { major = 1 }) == 0, target .. ": no provider")
    local count = 0
    for _, message in ipairs(env.TEST_MESSAGES) do if tostring(message):find(addon:T("READINGS.CORE_UPGRADE"), 1, true) then count = count + 1 end end
    Check(count == 1, target .. ": one upgrade line")
    env.SlashCmdList.YIBOREPUTATION("")
    local panel = core.AccountView.frame.instances.reputation
    local bound = false
    for _, row in ipairs(panel.matrixRows) do
        for _, hit in ipairs(row.goalHits or {}) do if core.BusinessItemActions.bindings[hit] then bound = true end end
    end
    Check(panel.matrixRows[1]:IsShown() and not bound, target .. ": matrix renders without pin bindings")
    print(target .. ": gate checks passed")
end

print(string.format("DisplayReadingsSpec PASS: %d checks (Mists + Forever, real Core and Reputation manifests)", checks))
