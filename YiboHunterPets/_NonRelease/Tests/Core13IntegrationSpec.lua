-- Optional Core contract: standalone, old/missing capabilities, late readiness,
-- idempotent registration, rollback, safe surface height, and owner resources.
local prints, frames = {}, {}
print = function(message) prints[#prints + 1] = message end
GetLocale = function() return "zhCN" end
CreateFrame = function()
    local frame = { RegisterEvent = function() end }
    function frame:SetScript(event, callback) self[event] = callback end
    frames[#frames + 1] = frame
    return frame
end
local checks = 0
local function check(value, message) checks = checks + 1; assert(value, message) end
for _, target in ipairs({ "Mists", "Retail" }) do
local function scenario(options)
    options = options or {}
    local ns, pages, settings, callbacks = {}, {}, {}, {}
    WOW_PROJECT_MAINLINE, WOW_PROJECT_MISTS_CLASSIC = 1, 19
    WOW_PROJECT_CLASSIC = 2
    WOW_PROJECT_ID = options.mists == false and 2 or (target == "Retail" and 1 or 19)
    assert(loadfile("YiboHunterPets/" .. target .. "/Target.lua"))("YiboHunterPets", ns)
    local counts = { addons = 0, panels = 0, pages = 0, shown = 0, removed = 0 }
    local ybp = { enabled = options.enabled == true }
    function ybp:IsDebugEnabled() return self.enabled end
    function ybp:SetDebugEnabled(enabled) self.enabled = enabled end
    function ybp:RefreshWorldMapButton() end
    local core
    if not options.absent then
        core = { ready = options.ready ~= false, api = options.api or 14,
            Registry = {}, SettingsRegistry = {}, UITheme = {}, AccountView = {}, Events = {},
            Capabilities = { Register = function() end } }
        function core:CheckAPIVersion(version) return self.api >= version end
        function core:IsInitialized() return self.ready end
        function core:HasCapability(name) return name ~= options.missing end
        for _, key in ipairs({ "CreateInput", "CreateScrollFrame", "CreateButton", "CreateText",
            "ApplyPixelBackdrop", "ApplyPixelRule" }) do
            core.UITheme[key] = function() end
        end
        function core:RegisterAddon(_, metadata)
            check(metadata.requiredAPI == 14)
            check(metadata.version == "2.0.0", "Registered version must match the release")
            counts.addons = counts.addons + 1; return {}
        end
        function core:RegisterSettingsPanel(_, definition)
            counts.panels = counts.panels + 1
            if options.rejectSettings then return nil, "settings-rejected" end
            settings[definition.id] = definition; return definition
        end
        function core.AccountView:RegisterPage(_, definition)
            counts.pages = counts.pages + 1
            if options.rejectPage then return nil, "page-rejected" end
            pages[definition.id] = definition; return definition
        end
        function core.AccountView:UnregisterPage(id)
            counts.removed = counts.removed + 1; pages[id] = nil
        end
        function core.AccountView:ShowPage() counts.shown = counts.shown + 1 end
        function core.AccountView:Toggle() counts.shown = counts.shown + 1 end
        function core.AccountView:ShowSettings(id)
            check(id == "addon-settings:yibo-beastpaths")
            counts.shown = counts.shown + 1
        end
        function core.AccountView:RefreshPage() end
        function core.AccountView:NotifyPageChanged() end
        function core.Events:Register(event, owner, callback) callbacks[event] = callback end
        function core.Events:Unregister(event) callbacks[event] = nil end
    end
    _G.YiboCore = core
    if core then
        assert(loadfile("YiboCore/Runtime/Locale.lua"))()
        core.Locale.language = "en" -- manual English on a Chinese client
    end
    ns.routes = ybp
    assert(loadfile("YiboHunterPets/Paths/Locale.lua"))("YiboHunterPets", ns)
    assert(loadfile("YiboHunterPets/Paths/Transition.lua"))("YiboHunterPets", ns)
    assert(loadfile("YiboHunterPets/Maintenance/CoreDebugAdapter.lua"))("YiboHunterPets", ns)
    if not ns.YBP_TARGET_OK then return ybp, core, ns, counts, settings, pages, callbacks end
    local init = frames[#frames]
    init.OnEvent(init, "ADDON_LOADED", "YiboHunterPets")
    return ybp, core, ns, counts, settings, pages, callbacks, init
end
-- api = 13: a pre-pixel-line Core must be refused.
for _, options in ipairs({ { absent = true }, { api = 6 }, { api = 13 }, { missing = "pixel-line" },
    { missing = "basic-input" },
    { missing = "account-view" }, { missing = "localization" }, { missing = "account-surface-budget" },
    { mists = false } }) do
    local ybp, _, ns, counts = scenario(options)
    if options.mists == false then
        check(ybp.OpenCoreRouteMaintenance == nil)
    else
        check(not ybp:OpenCoreRouteMaintenance())
        check(type(ns.Text("TITLE")) == "string")
    end
    check(counts.addons == 0 and counts.panels == 0 and counts.pages == 0)
end
do
    local ybp, _, _, counts, _, pages, _, init = scenario({ enabled = true })
    check(counts.panels == 1 and counts.pages == 0, "Maintenance registers settings only")
    check(pages['yibo-beastpaths-route-maintenance'] == nil)
    init.OnEvent(init, "PLAYER_LOGIN")
    check(counts.pages == 0 and counts.panels == 1, "Login does not duplicate settings")
end
local ybp, core, ns, counts, settings, pages, callbacks, init = scenario({ ready = false })
check(counts.addons == 0)
check(callbacks.CORE_READY ~= nil)
core.ready = true
callbacks.CORE_READY()
check(callbacks.CORE_READY == nil)
check(counts.addons == 1 and counts.panels == 1 and counts.pages == 0)
check(ns.Text("TITLE") == "Hunter Pet Routes", "Core session language must win over client locale")
check(ybp:OpenCoreRouteMaintenance())
for i = 1, 3 do init.OnEvent(init, "PLAYER_LOGIN") end
check(counts.addons == 1 and counts.panels == 1)
check(type(settings['yibo-beastpaths'].CreateSettingsPanel) == "function")
check(not ybp.enabled and counts.pages == 0)
check(ybp:OpenCoreRouteMaintenance() and counts.pages == 0)
check(counts.removed == 0)
-- Registration failure remains retryable without changing the old preference.
ybp, core, ns, counts, settings = scenario({ rejectSettings = true })
check(not ybp.enabled and counts.shown == 0)
check(not ybp:OpenCoreRouteMaintenance() and counts.panels == 2 and counts.pages == 0)
-- All catalog keys have matching formats and no missing English resources.
local function formats(text)
    local result = {}; for value in text:gmatch('%%[-+ #0%d%.]*[cdiouxXeEfgGqs]') do result[#result + 1] = value end
    return table.concat(result, ',')
end
for key, value in pairs(ns.LocaleResources.zh) do
    check(key:match('^[A-Z0-9_]+$'))
    check(ns.LocaleResources.en[key] ~= nil)
    check(formats(value) == formats(ns.LocaleResources.en[key]), key)
end
end
io.write('Core13IntegrationSpec: ', checks, ' checks passed\n')
