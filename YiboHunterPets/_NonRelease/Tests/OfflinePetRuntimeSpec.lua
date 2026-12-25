local checks = 0
local function check(value) checks = checks + 1; assert(value) end
for _, target in ipairs({ "Retail", "Mists" }) do
    local ns, frames, readyCallback, counts = {}, {}, nil, { page = 0, entry = 0, cleanup = 0 }
    local events = {}
    WOW_PROJECT_MAINLINE, WOW_PROJECT_MISTS_CLASSIC = 1, 19
    WOW_PROJECT_ID = target == "Retail" and 1 or 19
    local function widget()
        return setmetatable({}, { __index = function(t, key)
            if key == "SetScript" then return function(self, _, cb) self.callback = cb end end
            if key == "GetWidth" then return function() return 500 end end
            if key == "CreateTexture" then return function() return widget() end end
            return function() end
        end })
    end
    CreateFrame = function()
        local f = widget()
        f.RegisterEvent = function(_, event) events[event] = true end
        frames[#frames + 1] = f
        return f
    end
    local class = "HUNTER"
    UnitClass = function() return class, class end
    YiboBeastPaths, YiboHunterPetsDB = nil, nil
    local core = { ready = false, Characters = {}, CharacterCleanup = {}, AccountView = {},
        Entry = {}, Locale = {}, Events = {}, UITheme = { Font = { body = 12, assist = 10 },
            Colors = { text = {}, muted = {}, panel = {}, lineSoft = {} } } }
    YiboCore = core
    function core:CheckAPIVersion(v) return v <= 14 end
    function core:IsInitialized() return self.ready end
    function core:HasCapability() return true end
    function core:RegisterAddon() counts.addon = (counts.addon or 0) + 1; return {} end
    function core.Characters:GetCurrentID() return "id" end
    function core.Characters:GetCurrent() return {} end
    function core.Characters:GetAll() return {} end
    function core.Characters:FormatName() return "Hunter" end
    function core.CharacterCleanup:RegisterOwner(_, def) counts.cleanup = counts.cleanup + 1; return def end
    function core.AccountView:RegisterPage(_, def) counts.page = counts.page + 1; counts.definition = def; return def end
    function core.AccountView:UnregisterPage() return true end
    function core.AccountView:NotifyPageChanged() end
    function core.AccountView:GetScrollSurfaceWidth() return 500 end
    function core.AccountView:ShowPage() counts.shown = true end
    function core.AccountView:Toggle() counts.shown = true end
    function core.AccountView:ShowSettings(id) counts.settings = id end
    function core.Entry:RegisterBusinessEntry(_, def) counts.entry = counts.entry + 1; return def end
    function core.Locale:Register() end
    function core.Locale:Get(_, key) return key end
    function core.Events:Register(_, _, callback) readyCallback = callback end
    function core.Events:Unregister() readyCallback = nil end
    function core.UITheme:CreateText() return widget() end
    function core.UITheme:GetCharacterNameColor() return 1, 1, 1 end
    function core.UITheme:CreateScrollFrame() return widget() end
    function core.UITheme:CreateBusinessTabs(_, _, onSelect) local tabs = widget(); tabs.onSelect = onSelect; return tabs end
    function core.UITheme:CreateInput() return widget() end
    function core.UITheme:CreateButton() return widget() end
    function core.UITheme:CreateDropdown() return widget() end
    function core.UITheme:ApplyPixelBackdrop(f) return f end
    ns.RegisterLocale = function() return true end
    ns.Text = function(key) return key end
    ns.CreateMaintenanceSettingsPanel = function() return 1 end
    assert(loadfile("YiboHunterPets/" .. target .. "/Target.lua"))("YiboHunterPets", ns)
    for _, file in ipairs({ "OfflinePetSnapshot", "OfflinePetCapture", "OfflinePetCoreGate", "OfflinePetPage", "OfflinePetRenderer" }) do
        assert(loadfile("YiboHunterPets/Stable/" .. file .. ".lua"))("YiboHunterPets", ns)
    end
    -- An API13 Core (no pixel-line:1) must be refused before readiness/registration.
    do
        local api, has = core.CheckAPIVersion, core.HasCapability
        function core:CheckAPIVersion(v) return v <= 13 end
        check(select(2, ns.CheckOfflinePetCore(core)) == "upgrade")
        core.CheckAPIVersion = api
        function core:HasCapability(name) return name ~= "pixel-line" end
        core.ready = true
        check(select(2, ns.CheckOfflinePetCore(core)) == "upgrade")
        core.ready, core.HasCapability = false, has
    end
    local captureOptions, originalNew = nil, ns.OfflinePetCapture.New
    ns.OfflinePetCapture.New = function(options)
        if not options.ActiveOnly then captureOptions = options end
        return originalNew(options)
    end
    local carried = { { slotID = 2, name = "Wolf", creatureID = 7001 } }
    ns.ReadActivePets = function()
        return { active = carried, stable = {}, coverage = "active", sourceBuild = "fixture", completeness = "unverified" }
    end
    local reads, queued = 0, {}
    local lastDelay
    C_Timer = { After = function(delay, callback) lastDelay = delay; queued[#queued + 1] = callback end }
    ns.ReadOfflinePets = function() reads = reads + 1; return { active = {}, stable = {}, completeness = "unverified" }, "unverified" end
    assert(loadfile("YiboHunterPets/Paths/Transition.lua"))("YiboHunterPets", ns)
    assert(loadfile("YiboHunterPets/Stable/OfflinePetRuntime.lua"))("YiboHunterPets", ns)
    local runtime = frames[#frames]
    check((events.PET_INFO_UPDATE == true) == (target == "Retail"))
    runtime.callback(runtime, "ADDON_LOADED", "YiboCore")
    check(YiboHunterPetsDB == nil and counts.page == 0)
    runtime.callback(runtime, "ADDON_LOADED", "YiboHunterPets")
    check(readyCallback ~= nil and counts.page == 0 and YiboHunterPetsDB == nil)
    runtime.callback(runtime, "PET_STABLE_SHOW")
    check(reads == 0 and readyCallback ~= nil)
    core.ready = true; readyCallback()
    local db = YiboHunterPetsDB
    check(type(db) == "table" and db.offlinePets == nil and db.visible == nil and YiboBeastPaths == nil)
    check(counts.page == 1 and counts.entry == 1 and counts.cleanup == 1 and reads == 1)
    check(ns.IsUnifiedPageReady())
    core.ready = false
    check(not ns.IsUnifiedPageReady())
    core.ready = true
    runtime.callback(runtime, "PLAYER_LOGIN")
    runtime.callback(runtime, "PET_STABLE_SHOW")
    check(counts.page == 1 and counts.entry == 1 and counts.addon == 1 and db.offlinePets == nil)
    check(captureOptions.Valid("id"))
    YiboHunterPetsDB = {}
    check(not captureOptions.Valid("id"))
    YiboHunterPetsDB = db
    queued = {}
    captureOptions.Schedule(function() end)
    check(lastDelay == 1.25 and #queued == 1)
    queued = {}
    local before = reads
    if target == "Retail" then
        runtime.callback(runtime, "PET_INFO_UPDATE")
        check(#queued == 1 and reads == before)
    end
    runtime.callback(runtime, "PET_STABLE_UPDATE")
    runtime.callback(runtime, "PET_STABLE_UPDATE")
    check(#queued == 1 and reads == before)
    queued[1](); queued = {}
    check(reads == before + 1)
    runtime.callback(runtime, "PET_STABLE_UPDATE")
    runtime.callback(runtime, "PET_STABLE_CLOSED")
    check(not captureOptions.Valid("id"))
    table.remove(queued, 1)()
    check(reads == before + 1)
    runtime.callback(runtime, "PET_STABLE_UPDATE")
    check(#queued == 1)
    queued = {}
    time = function() return 200 end
    db.offlinePets = { schema = 1, target = target, characters = { id = {
        active = { items = { { slotID = 1, name = "old active" } }, capturedAt = 100, completeness = "complete", coverage = "synthetic", sourceBuild = "fixture" },
        stable = { items = { { slotID = 6, name = "old stable" } }, capturedAt = 100, completeness = "complete", coverage = "synthetic", sourceBuild = "fixture" },
    } } }
    ns.ReadOfflinePets = function() return { active = {}, stable = {}, completeness = "unverified" }, "unverified" end
    runtime.callback(runtime, "PET_STABLE_SHOW")
    local record = db.offlinePets.characters.id
    queued[#queued]()
    check(record.lastAttempt.status == "unverified" and record.stable.capturedAt == 100
        and record.stable.items[1].name == "old stable")
    ns.ReadOfflinePets = function() error("read failed") end
    runtime.callback(runtime, "PET_STABLE_SHOW")
    check(record.lastAttempt.status == "unavailable" and record.active.capturedAt == 100)
    queued = {}
    ns.ReadOfflinePets = function() return { active = { { slotID = 1, name = "seen" } }, stable = {},
        completeness = "unverified", coverage = "candidate", sourceBuild = "fixture" }, "unverified" end
    runtime.callback(runtime, "PET_STABLE_SHOW")
    check(record.observation == nil and #queued == 1)
    queued[1]()
    check(record.observation and record.observation.active[1].name == "seen"
        and record.stable.items[1].name == "old stable")
    queued = {}
    runtime.callback(runtime, "PET_STABLE_CLOSED")
    runtime.callback(runtime, "UNIT_PET", "party1")
    runtime.callback(runtime, "UNIT_PET", "player")
    check(#queued == 1)
    table.remove(queued, 1)()
    table.remove(queued, 1)()
    local projected = ns.OfflinePetPage.Project(db, target, { { id = "id", class = "HUNTER" } }, function() return "Hunter" end)
    check(projected[1].active.items[1].name == "Wolf" and projected[1].stable.capturedAt == 100)
    carried = {}
    runtime.callback(runtime, "UNIT_PET", "player")
    table.remove(queued, 1)()
    table.remove(queued, 1)()
    check(record.activeObservation.active[1].name == "Wolf")
    WOW_PROJECT_ID = 99
    record.lastAttempt.at = 199
    runtime.callback(runtime, "PET_STABLE_SHOW")
    check(record.lastAttempt.at == 199)
    WOW_PROJECT_ID = target == "Retail" and 1 or 19
    class = "MAGE"
    local readsBefore = reads
    runtime.callback(runtime, "PET_STABLE_SHOW")
    check(reads == readsBefore)
    SlashCmdList = {}
    strtrim = function(text) return text:match("^%s*(.-)%s*$") end
    assert(loadfile("YiboHunterPets/Paths/Commands.lua"))("YiboHunterPets", ns)
    SlashCmdList.YIBOHUNTERPETS(" stable ")
    check(counts.shown and YiboBeastPaths == nil)
    local rows = ns.OfflinePetPage.Project(db, target, {
        { id = "mage", class = "MAGE" }, { id = "id", class = "HUNTER" },
    }, function(character) return character.class end)
    check(#rows == 1 and rows[1].stable.items[1].name == "old stable")
    db.offlinePets = "unknown future store"
    check(ns.OpenOfflinePets("maintenance") and db.offlinePets == "unknown future store")
    check(counts.settings == "yibo-beastpaths-offline-pets")
end
print("OfflinePetRuntimeSpec: " .. checks .. " checks passed")
