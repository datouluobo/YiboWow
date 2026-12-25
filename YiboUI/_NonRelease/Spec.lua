-- Offline spec for YiboUI Forever (Lua 5.1). From the repository root:
--   lua YiboUI/_NonRelease/Spec.lua
-- Loads the files listed by YiboUI_Forever.toc against stub WoW / YiboCore /
-- third-party APIs. Development self-check only; not client evidence.
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]_NonRelease[/\\]") or "YiboUI"

local failures, passed = 0, 0
local function check(condition, message)
    if condition then passed = passed + 1 else failures = failures + 1; print("FAIL: " .. message) end
end

---------------------------------------------------------------------------
-- Stub world
---------------------------------------------------------------------------
local world

-- Unknown widget methods (capitalised keys) are no-ops; plain fields stay nil.
local function NoOpObject(fields)
    local object = fields or {}
    return setmetatable(object, { __index = function(_, key)
        if type(key) == "string" and key:match("^%u") then return function() end end
    end })
end

local function NewFrame()
    local frame = { events = {}, scripts = {}, shown = true }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:SetScript(name, fn) self.scripts[name] = fn end
    function frame:GetScript(name) return self.scripts[name] end
    function frame:SetShown(shown) self.shown = shown and true or false end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:IsShown() return self.shown end
    function frame:CreateFontString()
        return NoOpObject({ GetStringHeight = function() return 14 end, SetText = function(s, t) s.text = t end })
    end
    function frame:CreateTexture() return NoOpObject() end
    world.frames[#world.frames + 1] = frame
    return NoOpObject(frame)
end

local function Fire(event, ...)
    for _, frame in ipairs(world.frames) do
        if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
end

local function NewCore(api, capabilities)
    local core = { API_VERSION = api, calls = { RegisterAddon = 0, RegisterSettingsPanel = 0 }, ready = true }
    function core:IsInitialized() return self.ready end
    function core:CheckAPIVersion(v) return self.API_VERSION >= v end
    function core:HasCapability(name, v) return (capabilities[name] or 0) >= v end
    function core:RegisterAddon() self.calls.RegisterAddon = self.calls.RegisterAddon + 1; return {} end
    function core:RegisterSettingsPanel(_, definition)
        self.calls.RegisterSettingsPanel = self.calls.RegisterSettingsPanel + 1
        self.panel = definition
        return definition
    end
    local listeners = {}
    core.Events = {
        Register = function(_, name, owner, fn) listeners[name] = listeners[name] or {}; listeners[name][owner] = fn end,
        Unregister = function(_, name, owner) if listeners[name] then listeners[name][owner] = nil end end,
        Fire = function(_, name) for owner, fn in pairs(listeners[name] or {}) do fn(owner) end end,
        Count = function(_, name) local n = 0; for _ in pairs(listeners[name] or {}) do n = n + 1 end; return n end,
    }
    local resources = {}
    core.Locale = {
        Register = function(_, owner, lang, values)
            resources[owner] = resources[owner] or {}
            local target = resources[owner][lang] or {}
            for key, value in pairs(values) do assert(target[key] == nil or target[key] == value, "conflict " .. key); target[key] = value end
            resources[owner][lang] = target
        end,
        Get = function(_, owner, key, ...)
            local value = resources[owner] and resources[owner].zh and resources[owner].zh[key]
            if not value then world.missingText[#world.missingText + 1] = key; return "[" .. key .. "]" end
            if select("#", ...) > 0 then return string.format(value, ...) end
            return value
        end,
    }
    local colors = { text = { 1, 1, 1 }, muted = { 0.6, 0.6, 0.6 }, accent = { 0, 1, 0.6 }, warning = { 1, 0.7, 0.2 } }
    core.UITheme = {
        Colors = colors, Font = { section = 16, body = 16, meta = 12 },
        CreateText = function(_, parent) return parent:CreateFontString() end,
        CreateButton = function() return NewFrame() end,
        BindTooltip = function(_, control, title) control.tooltipTitle = title end,
        ClearTooltip = function(_, control) control.tooltipTitle = nil end,
    }
    return core
end

local function band(a, b)
    local result, bit = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then result = result + bit end
        a, b, bit = math.floor(a / 2), math.floor(b / 2), bit * 2
    end
    return result
end

local BASE_GLOBALS = {}
for key in pairs(_G) do BASE_GLOBALS[key] = true end

local function Reset(options)
    options = options or {}
    for key in pairs(_G) do if not BASE_GLOBALS[key] then _G[key] = nil end end
    world = { frames = {}, chat = {}, loaded = options.loaded or {}, combat = false, loggedIn = false, missingText = {} }
    WOW_PROJECT_CAMELOT = 99
    WOW_PROJECT_ID = options.wrongClient and 1 or 99
    bit = { band = band }
    GetLocale = function() return "zhCN" end
    securecallfunction = function(fn, ...) return fn(...) end
    C_UIFileAsset = { IsKnownFile = function() return true end }
    CreateFrame = function() return NewFrame() end
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) world.chat[#world.chat + 1] = text end }
    InCombatLockdown = function() return world.combat end
    IsLoggedIn = function() return world.loggedIn end
    C_AddOns = { IsAddOnLoaded = function(name) return world.loaded[name] == true end }
    STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    StaticPopupDialogs = {}
    YiboUIForeverDB = options.db
    if options.core ~= false then
        YiboCore = NewCore(options.api or 16, options.capabilities or { localization = 1, ["settings-workbench"] = 2 })
    end
    if options.setup then options.setup() end
end

local function LoadAddon()
    local namespace = {}
    local toc = assert(io.open(ROOT .. "/YiboUI_Forever.toc", "r"))
    for line in toc:lines() do
        line = line:gsub("\r", "")
        if line ~= "" and not line:match("^#") then
            local chunk = assert(loadfile(ROOT .. "/" .. line:gsub("\\", "/")))
            chunk("YiboUI", namespace)
        end
    end
    toc:close()
    return _G.YiboUI
end

local function Boot(options)
    Reset(options)
    local addon = LoadAddon()
    Fire("ADDON_LOADED", "YiboUI")
    return addon
end

local function Login()
    world.loggedIn = true
    Fire("PLAYER_LOGIN")
end

local function ChatContains(fragment)
    for _, line in ipairs(world.chat) do if line:find(fragment, 1, true) then return true end end
    return false
end

---------------------------------------------------------------------------
-- Third-party stubs (shapes taken from the installed sources cited in the adapters)
---------------------------------------------------------------------------
local function QuestieStub()
    local profile = {
        trackerBackdropEnabled = false, currentBackdropEnabled = false,
        trackerBackdropColor = { r = 0, g = 0, b = 0, a = 1 },
        trackerBorderEnabled = false, currentBorderEnabled = false,
        trackerFontHeader = "Friz Quadrata TT", trackerFontZone = "Friz Quadrata TT",
        trackerFontQuest = "Friz Quadrata TT", trackerFontObjective = "Friz Quadrata TT",
        trackerFontSizeHeader = 12, trackerFontSizeZone = 12, trackerFontSizeQuest = 10, trackerFontSizeObjective = 10,
        TrackerLocation = { "TOPLEFT", 10, 20 }, trackerHeightRatio = 0.5, trackerQuestSort = "level",
    }
    local tracker = { started = true, updates = 0 }
    function tracker:Update() self.updates = self.updates + 1 end
    Questie = { db = { profile = profile } }
    QuestieLoader = { ImportModule = function(_, name) return name == "QuestieTracker" and tracker or {} end }
    return profile, tracker
end

local function EllesmereStub()
    local uf = { healthBarTexture = "none", player = { healthBarTexture = "beautiful" }, target = {}, focus = {},
        pet = { healthBarTexture = "inherit" }, boss = { healthBarTexture = "plating" }, player_width = 200 }
    local rb = { general = { barTexture = "none", anchorX = 0 }, health = { barTexture = "x" }, splitTex = false }
    EllesmereUIDB = { activeProfile = "Main", accentColor = { r = 1, g = 0, b = 0 }, profiles = {
        Main = { addons = { EllesmereUIUnitFrames = uf, EllesmereUIResourceBars = rb } },
        Other = { addons = {} },
    } }
    local calls = { accent = 0, uf = 0, rb = 0 }
    EllesmereUI = {
        GetActiveProfileData = function() return EllesmereUIDB.profiles[EllesmereUIDB.activeProfile] end,
        RefreshAccent = function() calls.accent = calls.accent + 1 end,
        ResolveTexturePath = function() end,
    }
    _EUF_ReloadFrames = function() calls.uf = calls.uf + 1 end
    _ERB_Apply = function() calls.rb = calls.rb + 1 end
    return EllesmereUIDB.profiles.Main, calls
end

local function DetailsStub()
    local details = { skins = {}, preset_version = 3, loaded = true, installed_skins_cache = {} }
    local instances = {}
    local function NewInstance(id, skin)
        local instance = { id = id, skin = skin, enabled = true, baseframe = {}, posicao = { normal = { x = id } }, look = skin }
        function instance:GetId() return self.id end
        function instance:IsEnabled() return self.enabled end
        function instance:ChangeSkin(name) self.skin = name or self.skin; self.look = self.skin end
        function instance:ExportSkin() return { version = 3, skin = self.skin, look = self.look, posicao = self.posicao } end
        function instance:ApplySavedSkin(style) self.skin = style.skin; self.look = style.look; self.posicao = style.posicao end
        instances[id] = instance
        return instance
    end
    function details.IsLoaded() return details.loaded end
    function details:InstallSkin(name, skin)
        if not skin.file then return false end
        self.skins[name] = skin
        return true
    end
    function details:ListInstances() return ipairs(instances) end
    function details:GetInstance(id) return instances[id] end
    function details:ChangeSkin() end
    function details:ExportSkin() end
    function details:ApplySavedSkin() end
    function details:GetNumericalSystem() return 1 end
    Details = details
    return details, NewInstance(1, "Minimalistic"), NewInstance(2, "Dark Theme")
end

---------------------------------------------------------------------------
-- Cases
---------------------------------------------------------------------------
do -- wrong client stops before any saved data is written
    local addon = Boot({ wrongClient = true })
    Login()
    check(YiboUIForeverDB == nil, "wrong client must not create YiboUIForeverDB")
    check(not addon.initialized, "wrong client must not initialize")
    check(ChatContains("与当前客户端不符"), "wrong client prints the startup message")
    check(YiboCore.calls.RegisterAddon == 0, "wrong client must not register with Core")
    check(addon.Media.LSM == nil, "wrong client must not register media")
end

do -- low Core API stops before any saved data is written
    local addon = Boot({ api = 15 })
    Login()
    check(YiboUIForeverDB == nil, "API 15 must not create YiboUIForeverDB")
    check(not addon.initialized and addon.Lifecycle.failed == "CORE_REQUIRED", "API 15 stops with CORE_REQUIRED")
    check(ChatContains("YiboCore API 16"), "API 15 prints the upgrade message")
end

do -- missing capability stops too
    Boot({ capabilities = { localization = 1, ["settings-workbench"] = 1 } })
    check(YiboUIForeverDB == nil, "settings-workbench:1 must not create the store")
end

do -- Core missing entirely
    Boot({ core = false })
    check(YiboUIForeverDB == nil, "missing Core must not create the store")
end

do -- store from another target is left untouched
    local foreign = { schema = 1, target = "mists", applied = { x = true } }
    local addon = Boot({ db = foreign })
    check(not addon.initialized and foreign.target == "mists" and foreign.applied.x == true, "foreign store untouched")
end

do -- pre-redesign store (schema 2, target "Forever", profiles) is replaced
    local legacy = { schema = 2, target = "Forever", profiles = { { preset = "focus" } }, disabled = true }
    local addon = Boot({ db = legacy })
    check(addon.initialized, "legacy store does not block startup")
    check(YiboUIForeverDB.schema == 1 and YiboUIForeverDB.target == "forever" and YiboUIForeverDB.profiles == nil, "legacy store replaced")
end

do -- foreign-target legacy store (Mists) is still left untouched
    local legacy = { schema = 2, target = "Mists", profiles = {} }
    local addon = Boot({ db = legacy })
    check(not addon.initialized and legacy.target == "Mists", "Mists legacy store untouched")
end

do -- Core not ready yet: waits for CORE_READY once, then initializes once
    Reset({})
    YiboCore.ready = false
    local addon = LoadAddon()
    Fire("ADDON_LOADED", "YiboUI")
    Fire("ADDON_LOADED", "YiboUI")
    check(YiboUIForeverDB == nil, "store not opened before Core is ready")
    check(YiboCore.Events:Count("CORE_READY") == 1, "one CORE_READY listener")
    YiboCore.ready = true
    YiboCore.Events:Fire("CORE_READY")
    check(addon.initialized and YiboUIForeverDB ~= nil, "initializes on CORE_READY")
    check(YiboCore.Events:Count("CORE_READY") == 0, "CORE_READY listener removed")
end

do -- repeated init is idempotent
    Reset({ loaded = { Questie = true } , setup = QuestieStub })
    local addon = LoadAddon()
    for _ = 1, 3 do Fire("ADDON_LOADED", "YiboUI") end
    Login(); Fire("PLAYER_LOGIN"); addon.Lifecycle:Start(); addon.Lifecycle:OnLogin()
    check(YiboCore.calls.RegisterAddon == 1, "RegisterAddon once")
    check(YiboCore.calls.RegisterSettingsPanel == 1, "RegisterSettingsPanel once")
    check(YiboUIForeverDB.schema == 1 and YiboUIForeverDB.target == "forever", "schema 1, target forever")
    local hints = 0
    for _, line in ipairs(world.chat) do if line:find("可统一外观", 1, true) then hints = hints + 1 end end
    check(hints == 1, "first-login hint printed once (got " .. hints .. ")")
    check(YiboUIForeverDB.notified == true, "hint recorded")
    local LSM = LibStub("LibSharedMedia-3.0")
    check(LSM:IsValid("statusbar", "Yibo 光面") and LSM:IsValid("statusbar", "Yibo 纯色"), "statusbar textures registered")
    check(LSM:IsValid("font", "Yibo 数字") and LSM:IsValid("border", "Yibo 细边"), "font and border registered")
    addon.Media:Register()
    local count = 0
    for _, name in ipairs(LSM:List("statusbar")) do if name:find("^Yibo") then count = count + 1 end end
    check(count == 2, "media not duplicated on re-registration")
    check(#addon.Registry:List() == 3, "three adapters registered once")
    -- second load of an adapter file must not duplicate it
    assert(loadfile(ROOT .. "/Adapters/Questie.lua"))("YiboUI", {})
    check(#addon.Registry:List() == 3, "adapter registration idempotent")
end

do -- adapters report absent when their addon is not loaded, and never write
    local addon = Boot({})
    Login()
    for _, adapter in ipairs(addon.Registry:List()) do
        check(addon.Registry:GetStatus(adapter.id) == "absent", adapter.id .. " absent")
        local result = addon.Registry:Request(adapter.id, "apply")
        check(result == nil and not YiboUIForeverDB.applied[adapter.id], adapter.id .. " absent apply refused")
    end
    check(not ChatContains("可统一外观"), "no hint without detectable addons")
end

do -- outdated: loaded but structure differs -> outdated, no write, no error
    local addon = Boot({ loaded = { Questie = true, EllesmereUI = true, Details = true }, setup = function()
        local profile = QuestieStub(); profile.trackerFontQuest = nil
        EllesmereUI = {}
        Details = { skins = {} }
    end })
    for _, adapter in ipairs(addon.Registry:List()) do
        check(addon.Registry:GetStatus(adapter.id) == "outdated", adapter.id .. " outdated")
        check(addon.Registry:Request(adapter.id, "apply") == nil, adapter.id .. " outdated apply refused")
    end
    check(Questie.db.profile.trackerBackdropEnabled == false, "outdated Questie untouched")
end

do -- Questie: backup/revert restores only untouched keys; player edits are kept
    local profile, tracker
    local addon = Boot({ loaded = { Questie = true }, setup = function() profile, tracker = QuestieStub() end })
    Login()
    check(addon.Registry:GetStatus("questie") == "ready", "questie ready")
    local result = addon.Registry:Request("questie", "apply")
    check(result == "done", "questie apply done")
    check(profile.trackerBackdropEnabled == true and profile.currentBackdropEnabled == true, "backdrop enabled (+ current mirror)")
    check(math.abs(profile.trackerBackdropColor.a - 0.78) < 1e-6, "backdrop uses panel token")
    check(profile.trackerFontSizeQuest == 10, "quest font size left untouched")
    check(tracker.updates == 1, "tracker refreshed after apply")
    check(profile.TrackerLocation[2] == 10 and profile.trackerQuestSort == "level", "position/sort untouched")
    local backup = YiboUIForeverDB.backup.questie.keys
    check(#backup == 9, "only the 9 touched keys backed up (got " .. #backup .. ")")
    check(addon.Registry:Request("questie", "apply") == "skipped", "second apply skipped")
    profile.trackerFontQuest = "My Font"          -- player edit after applying
    local reverted, kept = addon.Registry:Request("questie", "revert")
    check(reverted == "done" and kept == 1, "revert done, one kept")
    check(profile.trackerFontQuest == "My Font", "player edit kept")
    check(profile.trackerBackdropEnabled == false and profile.trackerFontZone == "Friz Quadrata TT", "other keys restored")
    check(profile.trackerBackdropColor.a == 1, "colour table restored")
    check(YiboUIForeverDB.backup.questie == nil and YiboUIForeverDB.applied.questie == nil, "backup cleared after revert")
end

do -- panel presets: switching re-applies applied adapters with new values; revert restores original
    local profile, tracker
    local addon = Boot({ loaded = { Questie = true }, setup = function() profile, tracker = QuestieStub() end })
    Login()
    check(addon.Style.panelPreset == "solid", "default preset solid")
    addon.Registry:Request("questie", "apply")
    addon.Settings:SetPanelPreset("light")
    check(YiboUIForeverDB.panelPreset == "light", "preset saved")
    check(math.abs(profile.trackerBackdropColor.a - 0.40) < 1e-6 and profile.trackerBackdropEnabled == true, "light preset re-applied")
    addon.Settings:SetPanelPreset("clear")
    check(profile.trackerBackdropEnabled == false and profile.currentBackdropEnabled == false, "clear preset hides backdrop")
    check(YiboUIForeverDB.applied.questie == true, "still applied after switching")
    addon.Registry:Request("questie", "revert")
    check(profile.trackerBackdropEnabled == false and profile.trackerBackdropColor.a == 1, "revert restores original backdrop")
    check(profile.trackerFontZone == "Friz Quadrata TT", "original fonts restored after switching presets")
    addon.Settings:SetPanelPreset("solid")
end

do -- preset persists across load
    local addon = Boot({ db = { schema = 1, target = "forever", panelPreset = "clear", applied = {}, backup = {}, written = {} } })
    check(addon.Style.panelPreset == "clear" and addon.Style.colors.panel[4] == 0, "saved preset restored on load")
    addon.Style:SetPanelPreset("solid")
end

do -- combat: apply is queued and runs on PLAYER_REGEN_ENABLED
    local profile
    local addon = Boot({ loaded = { Questie = true }, setup = function() profile = QuestieStub() end })
    Login()
    world.combat = true
    check(addon.Registry:Request("questie", "apply") == "queued", "queued in combat")
    check(profile.trackerBackdropEnabled == false and not YiboUIForeverDB.applied.questie, "nothing written in combat")
    check(addon.Registry:GetStatus("questie") == "queued", "status queued")
    Fire("PLAYER_REGEN_ENABLED")                   -- still in combat: stays queued
    check(profile.trackerBackdropEnabled == false, "still nothing while combat flag set")
    world.combat = false
    Fire("PLAYER_REGEN_ENABLED")
    check(profile.trackerBackdropEnabled == true and YiboUIForeverDB.applied.questie, "applied after combat")
    check(ChatContains("已套用"), "result reported after combat")
end

do -- EllesmereUI: accent + textures, profile-pinned revert
    local data, calls
    local addon = Boot({ loaded = { EllesmereUI = true, EllesmereUIUnitFrames = true, EllesmereUIResourceBars = true },
        setup = function() data, calls = EllesmereStub() end })
    Login()
    check(addon.Registry:GetStatus("ellesmere") == "ready", "ellesmere ready")
    check(addon.Registry:Request("ellesmere", "apply") == "done", "ellesmere apply done")
    local uf, rb = data.addons.EllesmereUIUnitFrames, data.addons.EllesmereUIResourceBars
    check(data.euiAccent and data.euiAccent.useClass == false and math.abs(data.euiAccent.custom.g - 0xD6 / 255) < 1e-6, "accent written")
    check(EllesmereUIDB.accentColor.r == 1, "options theme colour untouched")
    check(uf.healthBarTexture == "sm:Yibo 光面" and uf.player.healthBarTexture == "sm:Yibo 光面", "UF textures written")
    check(uf.boss.healthBarTexture == "sm:Yibo 光面" and uf.pet.healthBarTexture == "inherit", "boss own key written, inherit kept")
    check(rb.general.barTexture == "sm:Yibo 光面" and rb.health.barTexture == "x", "RB general written, split key untouched")
    check(uf.player_width == 200 and rb.general.anchorX == 0, "layout keys untouched")
    check(calls.accent == 1 and calls.uf == 1 and calls.rb == 1, "live refresh hooks called")
    uf.target.healthBarTexture = "mine"
    EllesmereUIDB.activeProfile = "Other"           -- profile switched before revert
    local result, kept = addon.Registry:Request("ellesmere", "revert")
    check(result == "done" and kept == 1, "ellesmere revert done, one kept")
    check(data.euiAccent == nil and uf.healthBarTexture == "none" and uf.player.healthBarTexture == "beautiful", "restored in original profile")
    check(uf.target.healthBarTexture == "mine", "player edit kept")
    check(uf.boss.healthBarTexture == "plating" and rb.general.barTexture == "none", "boss and RB restored")
    check(EllesmereUIDB.profiles.Other.euiAccent == nil, "other profile untouched")
end

do -- EllesmereUI without published refresh hook -> needs reload
    local addon = Boot({ loaded = { EllesmereUI = true, EllesmereUIUnitFrames = true },
        setup = function() EllesmereStub(); _EUF_ReloadFrames = nil end })
    Login()
    check(addon.Registry:Request("ellesmere", "apply") == "reload", "reload reported")
    check(addon.Registry:GetStatus("ellesmere") == "reload", "status reload")
end

do -- Details: skin registered on every login, switched only on apply
    local details, one, two
    local addon = Boot({ loaded = { Details = true }, setup = function() details, one, two = DetailsStub() end })
    Login()
    check(details.skins.Yibo ~= nil, "Yibo skin installed at login")
    check(one.skin == "Minimalistic" and two.skin == "Dark Theme", "login does not switch windows")
    local skin = details.skins.Yibo
    check(skin.instance_cprops.row_info.texture == "Yibo 光面", "skin uses Yibo bar texture")
    check(skin.instance_cprops.row_info.texture_class_colors == true, "class colours kept")
    check(skin.instance_cprops.row_info.texts[2].font.face:find("Barlow", 1, true) ~= nil, "numbers use Barlow")
    check(skin.instance_cprops.row_info.texts[1].font.face == nil, "names keep the text font")
    two.enabled = false
    check(addon.Registry:Request("details", "apply") == "done", "details apply done")
    check(one.skin == "Yibo" and two.skin == "Dark Theme", "only open windows switched")
    one.posicao = { normal = { x = 99 } }           -- player moved the window afterwards
    check(addon.Registry:Request("details", "revert") == "done", "details revert done")
    check(one.skin == "Minimalistic" and one.look == "Minimalistic", "previous skin and look restored")
    check(one.posicao.normal.x == 99, "current window position kept")
    addon.Registry:Request("details", "apply")
    one:ChangeSkin("ElvUI Frame Style")             -- player picks another skin
    local _, kept = addon.Registry:Request("details", "revert")
    check(one.skin == "ElvUI Frame Style" and kept == 1, "player skin choice kept")
end

do -- apply error rolls back and leaves no applied record
    local profile
    local addon = Boot({ loaded = { Questie = true }, setup = function() profile = QuestieStub() end })
    Login()
    QuestieLoader.ImportModule = function() return { started = true, Update = function() error("boom") end } end
    local result, err = addon.Registry:Request("questie", "apply")
    check(result == nil and tostring(err):find("boom", 1, true), "apply error reported")
    check(not YiboUIForeverDB.applied.questie and profile.trackerBackdropEnabled == false, "apply error rolled back")
end

do -- settings page renders, Apply All / Clear data
    local profile
    local addon = Boot({ loaded = { Questie = true }, setup = function() profile = QuestieStub() end })
    Login()
    local host = { refreshPanel = function() end, createButton = function() return NewFrame() end,
        bindTooltip = function(control, title) control.tooltipTitle = title end }
    local height = YiboCore.panel.CreateSettingsPanel(NewFrame(), host)
    check(type(height) == "number" and height > 100, "settings panel returns its height")
    addon.Settings:Run(addon.Settings:Select("ready"), "apply")
    check(YiboUIForeverDB.applied.questie and ChatContains("已套用：Questie 任务追踪"), "apply all reports result")
    addon.Settings:ClearData()
    check(profile.trackerBackdropEnabled == false, "clear data reverts first")
    check(next(YiboUIForeverDB.applied) == nil and YiboUIForeverDB.notified == nil and YiboUIForeverDB.schema == 1, "store cleared")
    check(#world.missingText == 0, "no missing locale keys (" .. table.concat(world.missingText, ",") .. ")")
end

print(string.format("YiboUI spec: %d passed, %d failed", passed, failures))
if failures > 0 then os.exit(1) end
