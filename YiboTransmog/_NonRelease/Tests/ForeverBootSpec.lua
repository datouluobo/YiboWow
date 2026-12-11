-- YiboTransmog Forever bootstrap spec: target guard, Core checks, store
-- protection, single initialization, slash status.
-- Run from the repository root: lua YiboTransmog/_NonRelease/Tests/ForeverBootSpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")
local ROOT, TOC = "YiboTransmog", "YiboTransmog_Forever.toc"

local function World()
    local world = M.NewWorld()
    M.AddAppearance(world, 1, 100, { { id = 1001, itemID = 501, owned = true } }, { usable = true })
    M.AddAppearance(world, 4, 200, { { id = 2001, itemID = 502 } })
    return world
end

local function Boot(coreOptions, wowOptions)
    local world = World()
    M.InstallWoW(world, wowOptions)
    local core = M.InstallCore(coreOptions)
    local addon = M.LoadAddon(ROOT, TOC)
    return addon, core, world
end

-- 1. Wrong client: no store, no registration, message printed.
do
    local addon, core = Boot(nil, { projectID = 2 })
    M.check(not addon:Initialize(), "wrong client refused")
    M.check(_G.YiboTransmogForeverDB == nil and addon.Store.db == nil, "wrong client never touches the save")
    M.equal(core.registered.YiboTransmog, nil, "wrong client does not register")
    M.check(#M.printed == 1, "wrong client prints one diagnostic")
    addon:Initialize()
    M.check(#M.printed == 1, "repeated wrong-client attempts do not spam")
end

-- 2. Core API too old.
do
    local addon, core = Boot({ api = 14 })
    M.check(not addon:Initialize(), "API14 Core refused")
    M.check(addon.Store.db == nil and core.registered.YiboTransmog == nil, "API14: no write, no registration")
    M.check(M.printed[1] and M.printed[1]:find("API15", 1, true) ~= nil, "API14: upgrade hint names API15")
end

-- 3. Missing capability (character-identity).
do
    local addon = Boot({ missingCapability = "character-identity" })
    M.check(not addon:Initialize() and addon.Store.db == nil, "missing character-identity refused before store")
end

-- 4. Missing localization capability (and no Locale service): English fallback.
do
    local addon = Boot({ missingCapability = "localization", noLocale = true })
    M.check(not addon:Initialize(), "missing localization refused")
    M.check(M.printed[1] and M.printed[1]:find("YiboCore API 15", 1, true) ~= nil, "no-locale fallback text is English")
end

-- 5. Core not initialized yet: silent, then CORE_READY initializes once.
do
    local addon, core = Boot({ initialized = false })
    M.check(not addon:Initialize(), "Core not ready: deferred")
    M.equal(#M.printed, 0, "Core not ready: no message")
    core.IsInitialized = function() return true end
    core:Fire("CORE_READY")
    M.check(addon.initialized, "CORE_READY initializes")
    M.FireEvent("ADDON_LOADED", "YiboTransmog")
    core:Fire("CORE_READY")
    M.equal(core.registered.YiboTransmog, 1, "RegisterAddon runs once")
    M.check(core.owners.YiboTransmog ~= nil, "cleanup owner registered")
end

-- 6. Target without transmog.
do
    local addon = Boot({ noTransmog = true })
    M.check(not addon:Initialize() and addon.Store.db == nil, "Core target without transmog refused")
end

-- 7. Incompatible save is kept untouched.
do
    local bad = { schema = 1, clientScope = { target = "Mists", projectID = 18 } }
    local addon = Boot(nil, { db = bad })
    M.check(not addon:Initialize(), "foreign-scope save refused")
    M.check(_G.YiboTransmogForeverDB == bad and bad.journal == nil, "foreign save left untouched")
    local newer = { schema = 99 }
    addon = Boot(nil, { db = newer })
    M.check(not addon:Initialize() and newer.schema == 99, "newer schema refused and untouched")
end

-- 8. Happy path: ADDON_LOADED → init, store created, index built at login.
do
    local addon, core, world = Boot()
    M.FireEvent("ADDON_LOADED", "Other")
    M.check(not addon.initialized, "other addon's ADDON_LOADED ignored")
    M.FireEvent("ADDON_LOADED", "YiboTransmog")
    M.check(addon.initialized, "initialized on own ADDON_LOADED")
    local db = _G.YiboTransmogForeverDB
    M.check(type(db) == "table" and db.schema == 1 and db.clientScope.target == "Forever", "store created with scope")
    M.check(addon.Index:IsReady(), "index built (logged in)")
    M.FireEvent("PLAYER_ENTERING_WORLD")
    M.equal(addon.Index.revision, 1, "second world entry does not rebuild")
    M.check(addon.Journal:GetBaseline() ~= nil and addon.Journal:GetBaseline().appearances == 1, "baseline frozen at 1")
    M.check(addon.CharacterUsage:Get(core.characterID) ~= nil, "current character usage saved")
    local frame = M.frames[1]
    for _, event in ipairs({ "TRANSMOG_COLLECTION_SOURCE_ADDED", "TRANSMOG_COLLECTION_SOURCE_REMOVED",
        "TRANSMOG_COLLECTION_UPDATED", "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_UP" }) do
        M.check(frame.events[event], "registered " .. event)
    end
    -- Slash status
    M.check(_G.SLASH_YIBOTRANSMOG1 == "/ytm", "slash /ytm")
    M.printed = {}
    _G.SlashCmdList.YIBOTRANSMOG("status")
    local text = table.concat(M.printed, "\n")
    M.check(text:find("幻化助手 " .. addon.VERSION, 1, true) ~= nil, "status header")
    M.check(text:find("收到 SOURCE_ADDED 0 次", 1, true) ~= nil, "status journal path diagnostics")
    M.check(text:find("账号已收集外观 1 个", 1, true) ~= nil, "status totals")
    M.check(not text:find("%[YiboTransmog:"), "status uses no missing keys")
    M.printed = {}
    core.language = "en"
    _G.SlashCmdList.YIBOTRANSMOG("status")
    M.check(table.concat(M.printed, "\n"):find("Account appearances collected: 1", 1, true) ~= nil, "status in English")
    M.printed = {}
    _G.SlashCmdList.YIBOTRANSMOG("")
    M.check(core.AccountView.toggled[1] == "transmog" and #M.printed == 0, "bare /ytm toggles the account page")
    M.printed = {}
    _G.SlashCmdList.YIBOTRANSMOG("nope")
    M.check(M.printed[1]:find("/ytm status", 1, true) ~= nil, "help text")
    _G.SlashCmdList.YIBOTRANSMOG("rebuild")
    M.equal(addon.Index.revision, 2, "rebuild command rebuilds")
    -- Character cleanup owner
    local owner = core.owners.YiboTransmog
    M.check(owner.Inspect({ id = core.characterID }).hasData, "cleanup sees current character data")
    M.check(owner.Delete({ id = core.characterID }) == true, "cleanup delete ok")
    M.check(addon.CharacterUsage:Get(core.characterID) == nil, "cleanup removed usage row")
    -- ID promotion
    addon.CharacterUsage:RefreshCurrent()
    core:Fire("CHARACTER_ID_CHANGED", core.characterID, "Player-1-0002")
    M.check(addon.CharacterUsage:Has("Player-1-0002") and not addon.CharacterUsage:Has(core.characterID), "usage follows ID change")
end

-- 9. Reload keeps the saved data and validates it.
do
    local addon = Boot()
    addon:Initialize()
    local saved = M.DeepCopy(_G.YiboTransmogForeverDB)
    local world = World()
    M.InstallWoW(world, { db = saved })
    M.InstallCore()
    local again = M.LoadAddon(ROOT, TOC)
    M.check(again:Initialize(), "reload with saved db")
    M.check(_G.YiboTransmogForeverDB == saved, "same save table reused")
    M.equal(again.Journal:GetBaseline().appearances, 1, "baseline survives reload")
end

-- 10. Missing required collection API: initialized but index unavailable.
do
    local addon = Boot(nil, { missingApi = "GetAllAppearanceSources" })
    M.check(addon:Initialize(), "initializes without the API")
    M.equal(addon.Index:GetStatus().state, "unavailable", "index unavailable")
    M.check(addon.Stats:GetTotals().ready == false, "totals report not ready, not zero")
    M.printed = {}
    _G.SlashCmdList.YIBOTRANSMOG("status")
    M.check(table.concat(M.printed, "\n"):find("GetAllAppearanceSources", 1, true) ~= nil, "status lists missing API")
end

-- 11. Unsupported native event does not break init.
do
    local addon = Boot(nil, { badEvents = { ITEM_DATA_LOAD_RESULT = true } })
    M.check(addon:Initialize(), "init survives unsupported event")
    M.check(addon.unsupportedEvents.ITEM_DATA_LOAD_RESULT ~= nil, "unsupported event recorded")
end

M.finish("ForeverBootSpec")
