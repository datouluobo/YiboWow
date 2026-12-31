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
    function frame:GetWidth() return self.width or 600 end
    function frame:SetWidth(width) self.width = width end
    function frame:SetPoint(_, x, y) self.x, self.y = x, y end
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:SetScript(name, fn) self.scripts[name] = fn end
    function frame:GetScript(name) return self.scripts[name] end
    function frame:SetShown(shown) self.shown = shown and true or false end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:IsShown() return self.shown end
    function frame:CreateFontString()
        return NoOpObject({ GetStringHeight = function() return 14 end, SetText = function(s, t) s.text = t end,
            GetText = function(s) return s.text end, SetPoint = frame.SetPoint, SetWidth = frame.SetWidth })
    end
    function frame:CreateTexture()
        return NoOpObject({ SetHeight = function(s, h) s.height = h end,
            SetColorTexture = function(s, ...) s.color = table.concat({ ... }, ",") end })
    end
    world.frames[#world.frames + 1] = frame
    return NoOpObject(frame)
end

local function Fire(event, ...)
    for _, frame in ipairs(world.frames) do
        if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
end

local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local forever = Harness.Boot({ client = "Forever", coreRoot = "YiboCore", coreManifest = "YiboCore_Forever.toc" })
local theme = forever.Core.UITheme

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
            local strings = resources[owner] and resources[owner][world.language or "zh"]
            local value = strings and strings[key]
            if not value then world.missingText[#world.missingText + 1] = key; return "[" .. key .. "]" end
            if select("#", ...) > 0 then return string.format(value, ...) end
            return value
        end,
    }
    local colors = { text = { 1, 1, 1 }, muted = { 0.6, 0.6, 0.6 }, accent = { 0, 1, 0.6 }, warning = { 1, 0.7, 0.2 } }
    core.UITheme = {
        CreateAdaptiveChoice = function(_, _, settings)
            return theme:CreateAdaptiveChoice(forever.env.UIParent, settings)
        end,
        GetDataRowColor = function(_, index) return theme:GetDataRowColor(index) end,
        Colors = colors, Font = { section = 16, body = 16, meta = 12 },
        MeasureText = function(_, size, text) return theme:MeasureText(size, text) end,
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
    world.versions = options.versions or {}
    C_AddOns = { IsAddOnLoaded = function(name) return world.loaded[name] == true end,
        GetAddOnMetadata = function(name, field) if field == "Version" then return world.versions[name] end end }
    STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    -- Post-hook like the client's: the original runs first, its results are returned.
    hooksecurefunc = function(target, key, hook)
        if type(target) == "string" then target, key, hook = _G, target, key end
        local original = target[key]
        assert(type(original) == "function", "hooksecurefunc target " .. tostring(key))
        target[key] = function(...)
            local results = { original(...) }
            hook(...)
            return unpack(results)
        end
    end
    StaticPopupDialogs = {}
    YiboUIForeverDB = options.db
    if options.core ~= false then
        YiboCore = NewCore(options.api or 16, options.capabilities or { localization = 1, ["settings-workbench"] = 2, ["adaptive-choice"] = 1 })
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
    -- Most cases were written against the former "solid" default; pin it unless the
    -- case checks the shipped default (options.shippedDefaults).
    if not options or not options.shippedDefaults then addon.Style.panelPreset = "solid" end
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

-- Shapes from EllesmereUI 10.2.3 (Docs/08). Profile tables hold only stored
-- keys, like a real profile after EUI's defaults merge: borders default to
-- solid 1px black (unset borderTexture = solid).
local function EllesmereStub()
    local uf = { healthBarTexture = "none", player = { healthBarTexture = "beautiful", showPlayerCastbar = true,
            frameWidth = 200, castbarWidth = 210 },
        target = { showCastbar = true, castSpellNameSize = 17, powerPosition = "none" }, focus = { showCastbar = false },
        pet = { healthBarTexture = "inherit" }, boss = { healthBarTexture = "plating", showCastbar = true },
        player_width = 200 }
    local rb = { general = { barTexture = "none", anchorX = 0 }, health = { barTexture = "x" }, splitTex = false }
    local rf = { healthBarTexture = "atrocity", party_healthBarTexture = "plating", frameWidth = 80,
        party_nameSize = 16, partyFrameWidth = 192, debuffSize = 35,
        partySyncSections = { healthBar = false, indicators = false },
        party_cornerRadius = 0 }
    local ab = { squareIcons = true, bars = {
        MainBar = { buttonWidth = 35, keybindFontSize = 13 },
        Bar2 = { buttonShape = "circle" },                      -- custom shape: stays as it is
        Bar3 = { borderTexture = "pixels" },                     -- style that cannot round
        Bar4 = { borderThickness = "none" },                     -- no border
        MicroBar = { enabled = true },                           -- visibility-only bar
        XPBar = { width = 198, height = 9.75 }, RepBar = { barTexture = "matte" },
    } }
    local cdm = { cdmBars = { bars = {
        { key = "cooldowns", iconSize = 40 },
        { key = "focuskick" },
        { key = "__ghost_cd", isGhostBar = true },
        { key = "utility", iconShape = "hexagon" },
    } } }
    local np = { focusOverlayTexture = "striped-wide-v2" }
    local chat = { chat = { bgAlpha = 0.2, chatFontSize = 18, chatPosition = { x = 1 } } }
    EllesmereUIDB = { activeProfile = "Main", accentColor = { r = 1, g = 0, b = 0 }, profiles = {
        Main = {
            addons = { EllesmereUIUnitFrames = uf, EllesmereUIResourceBars = rb, EllesmereUIRaidFrames = rf,
                EllesmereUIActionBars = ab, EllesmereUICooldownManager = cdm, EllesmereUINameplates = np,
                EllesmereUIChat = chat },
            -- a spec override holding the target cast bar radius: left alone
            specOverrides = { { values = { [105] = { ["EllesmereUIUnitFrames\31target\30castbarCornerRadius"] = 6 } } } },
        },
        Other = { addons = {} },
    } }
    local calls = { accent = 0, uf = 0, rb = 0, rf = 0, ab = {}, data = {}, cdm = {}, np = 0, chat = 0, sweep = 0 }
    local DATA = { XPBar = true, RepBar = true, FavorBar = true }
    local VIS = { MicroBar = true, BagBar = true, XPBar = true, RepBar = true, FavorBar = true }
    local partySections = { healthBarTexture = "healthBar", cornerRadius = "indicators", targetBorderColor = "indicators",
        borderTexture = "indicators" }
    local modules = {
        EllesmereUIRaidFrames = { ReloadFrames = function() calls.rf = calls.rf + 1 end,
            ReloadPartyFrames = function() calls.party = (calls.party or 0) + 1 end, _PARTY_KEY_SECTION = partySections },
        EllesmereUIUnitFrames = { GetUnitFrameSource = function(unit) return unit == "focus" and "blizzard" or "eui" end },
        EllesmereUIActionBars = {
            EAB = { ApplyBordersForBar = function(_, key) calls.ab[#calls.ab + 1] = key end },
            ResolveBorderThickness = function(s) return (s.borderThickness == "none") and 0 or 1 end,
            ApplyDataBarLayout = function(key) calls.data[#calls.data + 1] = key end,
            BAR_DROPDOWN_ORDER = { "MainBar", "Bar2", "Bar3", "Bar4", "MicroBar", "XPBar", "RepBar", "FavorBar" },
            VISIBILITY_ONLY = VIS, DATA_BAR = DATA,
        },
        EllesmereUICooldownManager = {
            RefreshCDMIconAppearance = function(key) calls.cdm[#calls.cdm + 1] = key end,
            CDM_SwingSweepSync = function() calls.sweep = calls.sweep + 1 end,
        },
        EllesmereUINameplates = {
            defaults = { wrapBorderCastbar = false, customBorderEnabled = false, healthBarTexture = "none" },
            RefreshBorder = function() calls.np = calls.np + 1 end, RefreshCastBorder = function() end,
            RefreshAllSettings = function() end,
        },
        EllesmereUIChat = { ECHAT = { ApplyBackground = function() calls.chat = calls.chat + 1 end,
            ApplyTabAppearance = function() calls.tabs = (calls.tabs or 0) + 1 end } },
    }
    EllesmereUI = {
        GetActiveProfileData = function() return EllesmereUIDB.profiles[EllesmereUIDB.activeProfile] end,
        RefreshAccent = function() calls.accent = calls.accent + 1 end,
        ResolveTexturePath = function() end,
        RoundedStyleOK = function(style) return style == nil or style == "solid" or style == "glow" or style == "shadow" end,
        _ModuleNS = modules,
    }
    _EUF_ReloadFrames = function() calls.uf = calls.uf + 1 end
    _ERB_Apply = function() calls.rb = calls.rb + 1 end
    return EllesmereUIDB.profiles.Main, calls
end

local ELLESMERE_ALL = { EllesmereUI = true, EllesmereUIUnitFrames = true, EllesmereUIResourceBars = true,
    EllesmereUIRaidFrames = true, EllesmereUIActionBars = true, EllesmereUICooldownManager = true,
    EllesmereUINameplates = true, EllesmereUIChat = true }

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
        function instance:SetBackgroundColor(r, g, b) self.bg = { r, g, b } end
        function instance:SetBackgroundAlpha(a) self.bg_alpha = a end
        function instance:InstanceColor(r, g, b, a) self.headerAlpha = a end
        function instance:SetBarSettings(_, _, colorclass, fixed) self.barClass = colorclass; self.barFixed = fixed end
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

-- Stateful widget stub for overlay checks: remembers alpha, colour, gradient,
-- points, masks and bar values. Unknown capitalised methods stay no-ops.
local function Region(fields)
    local region = fields or {}
    region.alpha, region.color, region.masks = region.alpha or 1, region.color or { 1, 1, 1, 1 }, {}
    if region.shown == nil then region.shown = true end
    function region:SetAlpha(a) self.alpha = a end
    function region:GetAlpha() return self.alpha end
    function region:SetVertexColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
    function region:GetVertexColor() return unpack(self.color) end
    function region:Show() self.shown = true end
    function region:Hide() self.shown = false end
    function region:SetShown(shown) self.shown = shown and true or false end
    function region:IsShown() return self.shown end
    function region:SetPoint(...) self.point = { ... } end
    function region:GetPoint() if self.point then return unpack(self.point, 1, 5) end end
    function region:ClearAllPoints() self.point = nil end
    function region:SetTexture(path) self.texture = path end
    function region:SetSize(w, h) self.width, self.height = w, h end
    function region:SetAllPoints(target) self.point = { "ALL", target } end
    -- Client limit: a texture takes at most 3 masks (AddMaskTexture errors beyond).
    function region:AddMaskTexture(mask)
        local count = 0
        for _ in pairs(self.masks) do count = count + 1 end
        if not self.masks[mask] and count >= 3 then error("Texture already has the maximum number of mask textures (3)") end
        self.masks[mask] = true
    end
    function region:RemoveMaskTexture(mask) self.masks[mask] = nil end
    function region:CreateTexture() return Region() end
    function region:CreateMaskTexture() return Region() end
    function region:SetMinMaxValues(low, high) self.min, self.max = low, high end
    function region:SetValue(value) self.value = value end
    function region:SetText(text) self.text = text end
    function region:GetText() return self.text end
    function region:GetFont() return "font", self.size or 12 end
    function region:GetUnboundedStringWidth() return #(self.text or "") * 6 end
    function region:GetWidth() return 300 end
    -- Questie keeps data in capitalised fields (line.Quest, line.Objective).
    local data = { Quest = true, Objective = true }
    return setmetatable(region, { __index = function(_, key)
        if type(key) == "string" and key:match("^%u") and not data[key] then return function() end end
    end })
end

local function MaskCount(region)
    local count = 0
    for _ in pairs(region.masks) do count = count + 1 end
    return count
end

local function UseRegionFrames()
    CreateFrame = function(kind) if kind == "StatusBar" then return Region() end return NewFrame() end
end

local function Quest(id, complete)
    return { Id = id, state = complete and 1 or 0, IsComplete = function(self) return self.state end }
end

-- Questie 12.22.0 tracker shapes (Adapters/QuestieDeep.lua evidence): a pool of
-- reused line frames, UpdateFormatting at the end of each layout, header icon.
local function QuestieDeepStub(count)
    local q = {}
    q.profile, q.tracker = QuestieStub()
    function q.tracker:UpdateFormatting() end
    q.lines = {}
    for index = 1, count or 6 do
        local line = Region({ shown = false })
        line.label = Region({ text = "" })
        q.lines[index] = line
    end
    q.pool = {
        GetLine = function(index) return q.lines[index] end,
        UpdateQuestLines = function(questId, quest)
            for _, line in ipairs(q.lines) do
                if line.Objective and line.Quest and line.Quest.Id == questId then
                    line.Objective = quest.Objectives[line.Objective.Index]
                    line.label:SetText(line.Objective.Description)
                end
            end
        end,
    }
    local icon = Region()
    icon.texture = Region()
    q.header = { headerFrame = { questieIcon = icon }, Update = function() end }
    q.modules = { QuestieTracker = q.tracker, TrackerLinePool = q.pool, TrackerHeaderFrame = q.header }
    QuestieLoader = { _modules = q.modules, ImportModule = function(_, name)
        q.modules[name] = q.modules[name] or {}
        return q.modules[name]
    end }
    q.originalFormatting = q.tracker.UpdateFormatting
    -- One Questie layout: lines filled in order, the rest hidden and cleared.
    function q.Layout(entries)
        for index, line in ipairs(q.lines) do
            local entry = entries[index]
            if entry then
                line.mode, line.Quest, line.Objective = entry.mode, entry.quest, entry.objective
                line.label:SetText(entry.text or "")
                line:Show()
            else
                line.mode, line.Quest, line.Objective = nil, nil, nil
                line:Hide()
            end
        end
        q.tracker:UpdateFormatting()
    end
    return q
end

-- Details shapes (Adapters/DetailsDeep.lua evidence): windows inherit Details
-- methods through their metatable; rows hold textura / background / statusbar.
local function DetailsDeepStub()
    local d = { instances = {} }
    local details = { skins = { Minimalistic = {} }, preset_version = 3 }
    details.__index = details
    function details.IsLoaded() return true end
    function details:InstallSkin(name, skin) self.skins[name] = skin; return true end
    function details:ListInstances() return ipairs(d.instances) end
    function details:GetInstance(id) return d.instances[id] end
    function details:GetId() return self.id end
    function details:IsEnabled() return true end
    function details:GetNumericalSystem() return 1 end
    function details:ExportSkin() return { version = 3, skin = self.skin } end
    function details:ApplySavedSkin(style) self:ChangeSkin(style.skin) end
    -- window_main.lua:4348-4350: class colour read back and written with alpha 1
    function details:InstanceRefreshRows(instance)
        if instance then self = instance end
        for _, row in ipairs(self.barras) do
            local r, g, b = row.textura:GetVertexColor()
            row.textura:SetVertexColor(r, g, b, 1)
        end
    end
    function details:ChangeSkin(name) self.skin = name or self.skin; self:InstanceRefreshRows(); self:ChangeIcon() end
    function details:ChangeIcon()
        local icon = self.baseframe.cabecalho.atributo_icon
        icon:ClearAllPoints()
        icon:SetPoint("right", self.menu_attribute_string.widget, "left", -4, 1)
    end
    function details:AttributeMenu() end
    function details:GetTitleBarFontString() return self.menu_attribute_string end
    function d.NewWindow(id, skin)
        local instance = setmetatable({ id = id, skin = skin, barras = {}, baseframe = Region(),
            menu_attribute_string = { widget = Region() } }, details)
        instance.baseframe.cabecalho = { atributo_icon = Region() }
        instance:ChangeIcon()
        d.instances[id] = instance
        return instance
    end
    -- CreateNewLine (window_main.lua:3413-3419) ends with InstanceRefreshRows.
    function d.NewRow(instance, color)
        local row = Region()
        row.statusbar, row.textura, row.background = Region(), Region(), Region()
        row.textura:SetVertexColor(unpack(color))
        instance.barras[#instance.barras + 1] = row
        instance:InstanceRefreshRows()
        return row
    end
    d.details = details
    Details = details
    return d
end

local function Near(left, right) return math.abs(left - right) < 1e-6 end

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
    check(count == 3, "media not duplicated on re-registration")
    check(#addon.Registry:List() == 9, "nine adapters registered once")
    -- second load of an adapter file must not duplicate it
    assert(loadfile(ROOT .. "/Adapters/Questie.lua"))("YiboUI", {})
    assert(loadfile(ROOT .. "/Adapters/QuestieDeep.lua"))("YiboUI", {})
    check(#addon.Registry:List() == 9, "adapter registration idempotent")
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
    local addon = Boot({ loaded = { Questie = true, EllesmereUI = true, Details = true,
        EllesmereUIBlizzardSkin = true, EllesmereUIBags = true }, setup = function()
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

do -- shipped default: "clear" (无底) when nothing is saved; a saved choice wins
    local addon = Boot({ loaded = { Questie = true }, shippedDefaults = true, setup = function() QuestieStub() end })
    Login()
    check(addon.Style.panelPreset == "clear" and addon.Style.colors.panel[4] == 0, "default preset clear")
    addon.Settings:SetPanelPreset("light")
    check(YiboUIForeverDB.panelPreset == "light", "saved choice stored")
end

do -- panel presets: switching re-applies applied adapters with new values; revert restores original
    local profile, tracker
    local addon = Boot({ loaded = { Questie = true }, setup = function() profile, tracker = QuestieStub() end })
    Login()
    check(addon.Style.panelPreset == "solid", "pinned preset solid")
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
    local addon = Boot({ loaded = { EllesmereUI = true, EllesmereUIUnitFrames = true, EllesmereUIResourceBars = true, EllesmereUIRaidFrames = true },
        setup = function() data, calls = EllesmereStub() end })
    Login()
    check(addon.Registry:GetStatus("ellesmere") == "ready", "ellesmere ready")
    check(addon.Registry:Request("ellesmere", "apply") == "done", "ellesmere apply done")
    check((calls.party or 0) >= 1, "party frames reloaded too")
    local uf, rb = data.addons.EllesmereUIUnitFrames, data.addons.EllesmereUIResourceBars
    check(data.euiAccent and data.euiAccent.useClass == false and math.abs(data.euiAccent.custom.g - 0xD6 / 255) < 1e-6, "accent written")
    check(EllesmereUIDB.accentColor.r == 1, "options theme colour untouched")
    check(uf.healthBarTexture == "sm:Yibo 渐变" and uf.player.healthBarTexture == "sm:Yibo 渐变", "UF textures written")
    check(uf.boss.healthBarTexture == "sm:Yibo 渐变" and uf.pet.healthBarTexture == "inherit", "boss own key written, inherit kept")
    check(rb.general.barTexture == "sm:Yibo 渐变" and rb.health.barTexture == "x", "RB general written, split key untouched")
    check(uf.player_width == 200 and rb.general.anchorX == 0, "layout keys untouched")
    check(calls.accent == 1 and calls.uf == 1 and calls.rb == 1, "live refresh hooks called")
    local rf = data.addons.EllesmereUIRaidFrames
    check(rf.healthBarTexture == "sm:Yibo 渐变" and rf.party_healthBarTexture == "sm:Yibo 渐变", "raid and stored party texture written")
    check(rf.frameWidth == 80 and calls.rf == 1, "raid layout untouched, raid frames reloaded")
    uf.target.healthBarTexture = "mine"
    EllesmereUIDB.activeProfile = "Other"           -- profile switched before revert
    check(addon.Registry:GetStatus("ellesmere") == "elsewhere", "profile switched: status says applied elsewhere")
    local chatBefore = calls.chat
    addon.Settings:SetPanelPreset("light")
    check(next(EllesmereUIDB.profiles.Other.addons) == nil and calls.chat == chatBefore, "preset switch leaves the other profile alone")
    addon.Settings:SetPanelPreset("solid")
    EllesmereUIDB.activeProfile = "Main"
    check(addon.Registry:GetStatus("ellesmere") == "applied", "back on the applied profile: applied")
    EllesmereUIDB.activeProfile = "Other"
    local result, kept = addon.Registry:Request("ellesmere", "revert")
    check(result == "done" and kept == 1, "ellesmere revert done, one kept")
    check(data.euiAccent == nil and uf.healthBarTexture == "none" and uf.player.healthBarTexture == "beautiful", "restored in original profile")
    check(uf.target.healthBarTexture == "mine", "player edit kept")
    check(uf.boss.healthBarTexture == "plating" and rb.general.barTexture == "none", "boss and RB restored")
    check(rf.healthBarTexture == "atrocity" and rf.party_healthBarTexture == "plating", "raid and party textures restored")
    check(EllesmereUIDB.profiles.Other.euiAccent == nil, "other profile untouched")
end

do -- adapter applied by an older revision is re-applied once at login with the new key set
    local data, calls
    local old = { schema = 1, target = "forever", applied = {}, backup = {}, written = {} }
    local addon = Boot({ db = old, loaded = { EllesmereUI = true, EllesmereUIUnitFrames = true, EllesmereUIRaidFrames = true },
        setup = function() data, calls = EllesmereStub() end })
    -- simulate a 0.1.1 apply that did not know raid frames: apply, then drop the RF keys and the revision
    addon.Registry:Run("ellesmere", "apply")
    local rf = data.addons.EllesmereUIRaidFrames
    rf.healthBarTexture, rf.party_healthBarTexture = "atrocity", "plating"
    local keys = YiboUIForeverDB.backup.ellesmere.keys
    for i = #keys, 1, -1 do if keys[i].path[2] == "EllesmereUIRaidFrames" then table.remove(keys, i); table.remove(YiboUIForeverDB.written.ellesmere.keys, i) end end
    YiboUIForeverDB.revision = nil
    addon.Lifecycle.loggedIn = nil
    Login(); addon.Lifecycle:OnLogin()
    check(rf.healthBarTexture == "sm:Yibo 渐变" and rf.party_healthBarTexture == "sm:Yibo 渐变", "upgrade re-applies with raid frames")
    check(YiboUIForeverDB.revision.ellesmere == 6 and ChatContains("已按新版本重新套用"), "revision recorded and reported")
    addon.Registry:Request("ellesmere", "revert")
    check(rf.healthBarTexture == "atrocity" and rf.party_healthBarTexture == "plating", "revert after upgrade restores raid frames")
    check(data.addons.EllesmereUIUnitFrames.healthBarTexture == "none", "revert after upgrade restores unit frames")
end

do -- EllesmereUI look (revision 3+, radii 6/7): corners, icons, nameplates, data bars, highlight, chat
    local data, calls
    local addon = Boot({ loaded = ELLESMERE_ALL, setup = function() data, calls = EllesmereStub() end })
    Login()
    check(addon.Registry:GetStatus("ellesmere") == "ready", "ellesmere look ready")
    check(addon.Registry:Request("ellesmere", "apply") == "done", "ellesmere look apply done")
    local a = data.addons
    local uf, rf, ab, cdm, np, chat = a.EllesmereUIUnitFrames, a.EllesmereUIRaidFrames, a.EllesmereUIActionBars,
        a.EllesmereUICooldownManager, a.EllesmereUINameplates, a.EllesmereUIChat.chat
    local tex = "sm:Yibo 渐变"
    -- unit frames
    check(uf.player.cornerRadius == 6 and uf.target.cornerRadius == 6, "UF main frames rounded (6)")
    check(uf.focus.cornerRadius == nil and uf.focus.auraBorderCornerRadius == nil, "UF Blizzard-source frame skipped")
    check(uf.boss.cornerRadius == nil, "UF boss frame without own border skipped")
    check(uf.player.castbarCornerRadius == 6 and uf.boss.castbarCornerRadius == 6, "UF cast bars rounded")
    check(uf.target.castbarCornerRadius == nil, "UF key held by a spec override skipped")
    check(uf.pet.castbarCornerRadius == nil and uf.focus.castbarCornerRadius == nil, "UF cast bars that are off skipped")
    check(uf.player.auraBorderCornerRadius == 7 and uf.boss.auraBorderCornerRadius == 7, "UF aura icons rounded (7)")
    -- raid & party
    check(rf.cornerRadius == 6 and rf.debuffBorderCornerRadius == 7, "raid cells and debuff icons rounded")
    check(rf.party_cornerRadius == 6, "party Custom section with stored value written")
    check(rf.targetBorderColor and math.abs(rf.targetBorderColor.g - 0xD6 / 255) < 1e-6, "raid target highlight in accent")
    check(rf.party_targetBorderColor == nil, "party value never created")
    -- action bars
    check(ab.bars.MainBar.borderCornerRadius == 7, "action buttons rounded (7)")
    check(ab.bars.Bar2.borderCornerRadius == nil and ab.bars.Bar3.borderCornerRadius == nil
        and ab.bars.Bar4.borderCornerRadius == nil, "custom shape / non-round style / no border skipped")
    check(ab.bars.MicroBar.borderCornerRadius == nil and ab.bars.XPBar.borderCornerRadius == nil, "visibility-only bars no radius")
    check(ab.bars.XPBar.barTexture == tex and ab.bars.RepBar.barTexture == tex, "XP and reputation bar textures")
    check(ab.bars.FavorBar == nil, "missing data bar not created")
    -- cooldown manager
    local bars = cdm.cdmBars.bars
    check(bars[1].borderCornerRadius == 7, "CDM bar rounded")
    check(bars[2].borderCornerRadius == nil and bars[3].borderCornerRadius == nil and bars[4].borderCornerRadius == nil,
        "CDM focuskick, ghost and custom-shape bars skipped")
    -- nameplates and chat
    check(np.cornerRadius == 6 and np.healthBarTexture == tex and np.castBarTexture == tex, "nameplates rounded and textured")
    check(math.abs(chat.bgAlpha - 0.78) < 1e-6 and math.abs(chat.bgR - 12 / 255) < 1e-6, "chat background follows solid preset")
    check(chat.activeUnderlineColorMode == "accent" and (calls.tabs or 0) >= 1, "chat tab underline in accent, tabs repainted")
    check(uf.player.borderPowerSeam == true, "player health/power seam on")
    check(uf.target.borderPowerSeam == nil and uf.focus.borderPowerSeam == nil, "seam skipped without power bar / Blizzard source")
    -- nothing else
    check(ab.bars.MainBar.buttonWidth == 35 and ab.bars.MainBar.keybindFontSize == 13, "button size and font untouched")
    check(uf.player.frameWidth == 200 and uf.player.castbarWidth == 210 and uf.target.castSpellNameSize == 17, "UF size/font untouched")
    check(rf.party_nameSize == 16 and rf.partyFrameWidth == 192 and rf.debuffSize == 35 and rf.frameWidth == 80, "raid size/font untouched")
    check(bars[1].iconSize == 40 and chat.chatFontSize == 18 and chat.chatPosition.x == 1, "CDM size, chat font and position untouched")
    check(uf.player.borderTexture == nil and uf.player.borderSize == nil and rf.borderTexture == nil
        and ab.bars.MainBar.borderTexture == nil and ab.bars.MainBar.borderThickness == nil
        and bars[1].borderTexture == nil and np.focusOverlayTexture == "striped-wide-v2", "border styles and sizes untouched")
    for _, entry in ipairs(YiboUIForeverDB.backup.ellesmere.keys) do
        local last = entry.path[#entry.path]
        if last:find("Font") or last:find("Width") or last:find("Height") or last:find("Size") or last:find("Position") then
            check(false, "layout/font key in backup: " .. last)
        end
    end
    -- live refresh
    check(table.concat(calls.ab, ",") == "MainBar,Bar2,Bar3,Bar4", "button bars repainted, visibility bars not")
    check(table.concat(calls.data, ",") == "XPBar,RepBar", "data bars laid out")
    check(table.concat(calls.cdm, ",") == "cooldowns,utility" and calls.sweep == 1, "CDM bars restyled")
    check(calls.np == 1 and calls.chat == 1 and calls.rf == 1 and calls.uf == 1, "nameplates, chat, raid, UF refreshed")
    -- panel preset switch re-applies with the new chat background
    addon.Settings:SetPanelPreset("light")
    check(math.abs(chat.bgAlpha - 0.40) < 1e-6 and ab.bars.MainBar.borderCornerRadius == 7, "light preset re-applied")
    addon.Settings:SetPanelPreset("clear")
    check(chat.bgAlpha == 0 and calls.chat == 5 and YiboUIForeverDB.applied.ellesmere, "clear preset re-applied (revert+apply refresh each)")
    -- revert into the original profile; a player edit is kept
    ab.bars.MainBar.borderCornerRadius = 9
    EllesmereUIDB.activeProfile = "Other"
    local result, kept = addon.Registry:Request("ellesmere", "revert")
    check(result == "done" and kept == 1 and ab.bars.MainBar.borderCornerRadius == 9, "revert keeps the player's radius")
    check(uf.player.cornerRadius == nil and uf.boss.castbarCornerRadius == nil and uf.player.auraBorderCornerRadius == nil, "UF corners restored")
    check(rf.cornerRadius == nil and rf.party_cornerRadius == 0 and rf.targetBorderColor == nil
        and rf.debuffBorderCornerRadius == nil, "raid/party restored (party original 0)")
    check(ab.bars.XPBar.barTexture == nil and ab.bars.RepBar.barTexture == "matte" and bars[1].borderCornerRadius == nil, "AB/CDM restored")
    check(np.cornerRadius == nil and np.healthBarTexture == nil and np.castBarTexture == nil, "nameplates restored")
    check(math.abs(chat.bgAlpha - 0.2) < 1e-6 and chat.bgR == nil, "chat background restored")
    check(chat.activeUnderlineColorMode == nil and uf.player.borderPowerSeam == nil, "underline mode and seam restored")
    check(next(EllesmereUIDB.profiles.Other.addons) == nil and EllesmereUIDB.profiles.Other.euiAccent == nil, "other profile untouched")
    addon.Settings:SetPanelPreset("solid")
end

do -- party sections that follow the raid get no party key
    local data
    local addon = Boot({ loaded = ELLESMERE_ALL, setup = function()
        data = EllesmereStub()
        data.addons.EllesmereUIRaidFrames.partySyncSections = { healthBar = true, indicators = true }
    end })
    Login()
    addon.Registry:Request("ellesmere", "apply")
    local rf = data.addons.EllesmereUIRaidFrames
    check(rf.party_cornerRadius == 0 and rf.party_healthBarTexture == "plating", "synced party sections untouched")
    check(rf.cornerRadius == 6 and rf.healthBarTexture == "sm:Yibo 渐变", "raid keys still written (party follows them)")
end

do -- new EllesmereUI modules with unexpected structures -> outdated, nothing written
    local cases = {
        { "action bars hook", function(d) EllesmereUI._ModuleNS.EllesmereUIActionBars.EAB = nil end },
        { "action bars table", function(d) d.addons.EllesmereUIActionBars.bars = "x" end },
        { "cooldown manager bars", function(d) d.addons.EllesmereUICooldownManager.cdmBars = nil end },
        { "nameplate defaults", function(d) EllesmereUI._ModuleNS.EllesmereUINameplates.defaults = nil end },
        { "chat namespace", function(d) EllesmereUI._ModuleNS.EllesmereUIChat = nil end },
        { "party sections", function(d) EllesmereUI._ModuleNS.EllesmereUIRaidFrames._PARTY_KEY_SECTION = nil end },
        { "rounding API", function(d) EllesmereUI.RoundedStyleOK = nil end },
    }
    for _, case in ipairs(cases) do
        local data
        local addon = Boot({ loaded = ELLESMERE_ALL, setup = function() data = EllesmereStub(); case[2](data) end })
        Login()
        check(addon.Registry:GetStatus("ellesmere") == "outdated", "outdated: " .. case[1])
        check(addon.Registry:Request("ellesmere", "apply") == nil and data.euiAccent == nil
            and data.addons.EllesmereUIUnitFrames.player.cornerRadius == nil, "outdated writes nothing: " .. case[1])
    end
end

do -- revision 2 install upgrades to the revision 3 look once at login
    local data
    local old = { schema = 1, target = "forever", applied = {}, backup = {}, written = {} }
    local addon = Boot({ db = old, loaded = ELLESMERE_ALL, setup = function() data = EllesmereStub() end })
    -- simulate a 0.1.1 / revision 2 apply: only accent and health/bar textures
    addon.Registry:Run("ellesmere", "apply")
    local REV2 = { euiAccent = true, healthBarTexture = true, barTexture = true, party_healthBarTexture = true }
    local keys, written = YiboUIForeverDB.backup.ellesmere.keys, YiboUIForeverDB.written.ellesmere.keys
    for i = #keys, 1, -1 do
        local path = keys[i].path
        local inData = path[2] ~= "EllesmereUIActionBars" and path[2] ~= "EllesmereUINameplates"
        if not (REV2[path[#path]] and inData) then
            local node = data
            for j = 1, #path - 1 do node = node[path[j]] end
            node[path[#path]] = keys[i].value
            table.remove(keys, i); table.remove(written, i)
        end
    end
    local ab = data.addons.EllesmereUIActionBars
    check(ab.bars.MainBar.borderCornerRadius == nil and data.addons.EllesmereUIChat.chat.bgAlpha == 0.2, "revision 2 state prepared")
    YiboUIForeverDB.revision = { ellesmere = 2 }
    addon.Lifecycle.loggedIn = nil
    Login(); addon.Lifecycle:OnLogin()
    check(YiboUIForeverDB.revision.ellesmere == 6, "upgraded to revision 6")
    check(ab.bars.MainBar.borderCornerRadius == 7 and data.addons.EllesmereUIUnitFrames.player.cornerRadius == 6
        and data.addons.EllesmereUINameplates.healthBarTexture == "sm:Yibo 渐变", "upgrade applies the new look keys")
    check(ChatContains("已按新版本重新套用"), "upgrade reported")
    addon.Registry:Request("ellesmere", "revert")
    check(ab.bars.MainBar.borderCornerRadius == nil and data.addons.EllesmereUIUnitFrames.healthBarTexture == "none"
        and data.addons.EllesmereUIRaidFrames.party_healthBarTexture == "plating"
        and math.abs(data.addons.EllesmereUIChat.chat.bgAlpha - 0.2) < 1e-6, "revert after upgrade restores originals")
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
    check(skin.instance_cprops.row_info.use_spec_icons == false, "spec icons off (Forever secret spec icon id)")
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

do -- host addon updated after apply: status "updated", re-apply refreshes the record
    local profile
    local addon = Boot({ loaded = { Questie = true }, versions = { Questie = "12.22.0" },
        setup = function() profile = QuestieStub() end })
    Login()
    check(addon.Registry:Request("questie", "apply") == "done", "questie applied")
    check(YiboUIForeverDB.hostVersion.questie == "12.22.0", "host version recorded at apply")
    check(addon.Registry:GetStatus("questie") == "applied", "same version: applied")
    world.versions.Questie = "12.23.0"
    check(addon.Registry:GetStatus("questie") == "updated", "newer host: status updated")
    addon.Settings:SetPanelPreset("light")
    check(YiboUIForeverDB.hostVersion.questie == "12.23.0", "style switch re-applies an updated host too")
    world.versions.Questie = "12.24.0"
    local result = addon.Registry:Request("questie", "reapply")
    check(result == "done" and addon.Registry:GetStatus("questie") == "applied"
        and YiboUIForeverDB.hostVersion.questie == "12.24.0", "re-apply records the new version")
    addon.Registry:Request("questie", "revert")
    check(YiboUIForeverDB.hostVersion.questie == nil, "revert clears the record")
    addon.Settings:SetPanelPreset("solid")
end

do -- 0.1.2 installs without a recorded host version get one at login, no prompt
    local addon = Boot({ loaded = { Questie = true }, versions = { Questie = "12.22.0" },
        setup = function() QuestieStub() end })
    Login()
    addon.Registry:Request("questie", "apply")
    YiboUIForeverDB.hostVersion = nil
    addon.Lifecycle.loggedIn = nil
    addon.Lifecycle:OnLogin()
    check(YiboUIForeverDB.hostVersion.questie == "12.22.0" and addon.Registry:GetStatus("questie") == "applied",
        "baseline recorded, still applied")
end

do -- Details: bar colour mode (class / accent) persists and reaches Yibo windows
    local details
    local addon = Boot({ loaded = { Details = true }, setup = function() details = DetailsStub() end })
    Login()
    addon.Registry:Request("details", "apply")
    local skin = details.skins.Yibo
    check(skin.instance_cprops.row_info.texture_class_colors == true, "default: class colours")
    addon.Settings:SetBarColorMode("accent")
    check(YiboUIForeverDB.barColorMode == "accent" and details.skins.Yibo.instance_cprops.row_info.texture_class_colors == false,
        "accent: skin uses the fixed colour")
    local fixed = details.skins.Yibo.instance_cprops.row_info.fixed_texture_color
    check(math.abs(fixed[2] - 0xD6 / 255) < 1e-6, "fixed colour is the accent")
    local window = details:GetInstance(1)
    check(window.barClass == false and window.barFixed and math.abs(window.barFixed[2] - 0xD6 / 255) < 1e-6, "Yibo window bars set through Details' setter")
    addon.Settings:SetBarColorMode("bogus")
    check(YiboUIForeverDB.barColorMode == "class", "unknown mode falls back to class")
    local reg, backup = addon.Registry, addon.db.backup.details
    reg.Reapply = function() error("colour must not reapply adapters") end
    window.bg_alpha = .37
    world.combat = true
    addon.Settings:SetBarColorMode("accent")
    check(window.barClass and addon.Settings.pendingBarColor, "defer only bar refresh")
    world.combat = false
    Fire("PLAYER_REGEN_ENABLED")
    check(window.barClass == false and window.bg_alpha == .37 and backup == addon.db.backup.details,
        "combat refresh preserves original backup and manual background")
    for _, instance in details:ListInstances() do instance.skin = "Other" end
    addon.Settings:SetBarColorMode("class")
    check(ChatContains(addon:T("RESULT.BARCOLOR_EMPTY")) and window.barClass == false, "no eligible windows")
    world.combat = true
    reg:Request("details", "revert")
    addon.Settings:SetBarColorMode("accent")
    world.combat = false
    Fire("PLAYER_REGEN_ENABLED")
    check(not addon.db.applied.details and ChatContains(addon:T("RESULT.BARCOLOR_OFF")), "queued revert takes precedence")
end

do -- Details: panel preset reaches windows already on the Yibo skin
    local details, one
    local addon = Boot({ loaded = { Details = true }, setup = function() details, one = DetailsStub() end })
    Login()
    addon.Registry:Request("details", "apply")
    check(Near(one.bg_alpha, 0.78) and Near(one.headerAlpha, 0.95), "solid preset on apply")
    addon.Settings:SetPanelPreset("light")
    check(one.skin == "Yibo" and Near(one.bg_alpha, 0.40) and Near(one.headerAlpha, 0.70), "light preset pushed to Yibo window")
    addon.Settings:SetPanelPreset("clear")
    check(Near(one.bg_alpha, 0) and Near(one.headerAlpha, 0.85), "clear preset pushed to Yibo window")
    addon.Settings:SetPanelPreset("solid")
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

do -- Real Forever tabs and dropdown share the original settings actions.
    local addon = Boot({})
    Login()
    world.language = "en"
    local owner, host = NewFrame(), { createButton = NewFrame, bindTooltip = function() end }
    addon.Settings:CreatePanel(owner, host)
    local groups = owner.yiboUIPanel.choices
    for _, group in ipairs(groups) do
        local choice = group.control
        local index = choice.options[1].value == choice:GetValue() and 2 or 1
        choice.buttons[index]:Fire("OnClick")
        check(choice:GetMode() == "tabs" and addon.db[group.field] == choice.options[index].value
            and choice.buttons[index].state == "selected", group.field .. " click saves and selects")
    end
    local jade = groups[2].control
    local saved = jade:GetValue()
    world.combat = true
    jade.buttons[3]:Fire("OnClick")
    world.combat = false
    check(jade:GetValue() == saved and addon.db.jadeLevel == saved, "rejected combat click restores selection")
    owner:SetWidth(192)
    addon.Settings:CreatePanel(owner, host)
    check(jade:GetMode() == "dropdown" and jade.dropdown:IsShown(), "narrow intensity dropdown visible")
    jade.dropdown:Fire("OnClick")
    jade.dropdown.menu.buttons[3]:Fire("OnClick")
    owner:SetWidth(600)
    addon.Settings:CreatePanel(owner, host)
    check(addon.db.jadeLevel == "rich" and jade.buttons[3].state == "selected" and not jade.dropdown.menu:IsShown()
        and #forever.env.TEST_ERRORS == 0, "dropdown click persists on expansion")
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

do -- Questie deep skin: not attached unless applied
    local q
    local addon = Boot({ loaded = { Questie = true }, setup = function() UseRegionFrames(); q = QuestieDeepStub() end })
    Login()
    check(addon.Registry:GetStatus("questie-deep") == "ready", "questie-deep ready")
    check(q.tracker.UpdateFormatting == q.originalFormatting, "no hook installed before apply")
    q.Layout({ { mode = "zone", text = "Elwynn" } })
    check(q.lines[1].label.alpha == 1 and q.header.headerFrame.questieIcon.texture.alpha == 1, "nothing styled when not applied")
end

do -- Questie deep skin: apply, host refresh, pooled reuse, combat update, revert, login
    local q
    local addon = Boot({ loaded = { Questie = true }, setup = function() UseRegionFrames(); q = QuestieDeepStub() end })
    Login()
    local done = Quest(1, true)
    local open = Quest(2, false)
    open.Objectives = { { Index = 1, Collected = 3, Needed = 10, Description = "Wolves slain: 3/10" } }
    q.Layout({
        { mode = "zone", text = "Elwynn" },
        { mode = "quest", quest = done, text = "[10] Done" },
        { mode = "quest", quest = open, text = "[11] Open" },
        { mode = "objective", quest = open, objective = open.Objectives[1], text = "Wolves slain: 3/10" },
    })
    check(addon.Registry:Request("questie-deep", "apply") == "done", "questie-deep apply done")
    local deep = addon.Registry:Get("questie-deep")
    local icon = q.header.headerFrame.questieIcon
    check(deep.header and deep.header.dot.shown and icon.texture.alpha == 0, "header icon replaced by accent dot")
    check(Near(deep.header.dot.color[2], 0xD6 / 255), "dot uses the accent colour")
    check(Near(q.lines[1].label.alpha, addon.Style.deep.zoneAlpha), "zone header dimmed")
    check(deep.lines[q.lines[2]].check.shown, "complete quest tagged")
    check(not (deep.lines[q.lines[3]] and deep.lines[q.lines[3]].check), "open quest not tagged")
    local bar = deep.lines[q.lines[4]].bar
    check(bar.shown and bar.value == 3 and bar.max == 10, "objective progress bar 3/10")
    check(YiboUIForeverDB.applied["questie-deep"] == true and YiboUIForeverDB.backup["questie-deep"] == nil
        and YiboUIForeverDB.written["questie-deep"] == nil, "overlay persists only the applied flag")
    check(q.profile.trackerFontSizeQuest == 10 and q.profile.trackerBackdropEnabled == false, "Questie settings untouched")
    -- combat-safe text update (TrackerLinePool.UpdateQuestLines)
    open.Objectives[1] = { Index = 1, Collected = 5, Needed = 10, Description = "Wolves slain: 5/10" }
    q.pool.UpdateQuestLines(2, open)
    check(bar.value == 5, "bar follows the combat text update")
    -- host refresh reusing the pooled lines for other content
    local talk = Quest(3, false)
    talk.Objectives = { { Index = 1, Description = "Talk to Marshal" } }
    q.Layout({
        { mode = "quest", quest = open, text = "[11] Open" },
        { mode = "zone", text = "Westfall" },
        { mode = "objective", quest = talk, objective = talk.Objectives[1], text = "Talk to Marshal" },
    })
    check(q.lines[1].label.alpha == 1, "reused zone line restored when it shows a quest")
    check(Near(q.lines[2].label.alpha, addon.Style.deep.zoneAlpha), "line reused as zone header dimmed")
    check(not deep.lines[q.lines[2]].check.shown, "no stale check on reused line")
    check(not (deep.lines[q.lines[3]] and deep.lines[q.lines[3]].bar), "objective without count gets no bar")
    check(not bar.shown, "hidden pooled line keeps no stale bar")
    check(icon.texture.alpha == 0 and deep.header.dot.shown, "dot survives the host refresh")
    -- revert removes everything, further host refreshes stay plain
    check(addon.Registry:Request("questie-deep", "revert") == "done", "questie-deep revert done")
    check(icon.texture.alpha == 1 and not deep.header.dot.shown, "header icon restored")
    check(q.lines[2].label.alpha == 1, "zone alpha restored")
    q.Layout({ { mode = "zone", text = "Elwynn" }, { mode = "quest", quest = done, text = "[10] Done" } })
    check(q.lines[1].label.alpha == 1 and not deep.lines[q.lines[2]].check.shown, "no overlay after revert and refresh")
    check(YiboUIForeverDB.applied["questie-deep"] == nil, "applied flag cleared")
    -- applied again, then a new session re-attaches on login
    addon.Registry:Request("questie-deep", "apply")
    local saved = YiboUIForeverDB
    local q2
    local fresh = Boot({ db = saved, loaded = { Questie = true }, setup = function() UseRegionFrames(); q2 = QuestieDeepStub() end })
    check(fresh.Registry:Get("questie-deep").header == nil, "nothing attached before login")
    Login()
    local again = fresh.Registry:Get("questie-deep")
    check(again.active and again.header and again.header.dot.shown, "applied overlay re-attached on login")
    q2.Layout({ { mode = "zone", text = "Elwynn" } })
    check(Near(q2.lines[1].label.alpha, fresh.Style.deep.zoneAlpha), "re-attached overlay follows host refresh")
end

do -- Questie deep skin with the config adapter and every panel preset
    local q
    local addon = Boot({ loaded = { Questie = true }, setup = function() UseRegionFrames(); q = QuestieDeepStub() end })
    Login()
    addon.Registry:Request("questie", "apply")
    addon.Registry:Request("questie-deep", "apply")
    local open = Quest(2, false)
    open.Objectives = { { Index = 1, Collected = 1, Needed = 4, Description = "Ore: 1/4" } }
    for _, preset in ipairs({ "light", "clear", "solid" }) do
        addon.Settings:SetPanelPreset(preset)
        q.Layout({ { mode = "objective", quest = open, objective = open.Objectives[1], text = "Ore: 1/4" } })
        local deep = addon.Registry:Get("questie-deep")
        check(deep.active and deep.header.dot.shown and deep.lines[q.lines[1]].bar.shown, "deep skin renders with preset " .. preset)
    end
    check(q.profile.trackerBackdropEnabled == true, "config adapter still owns the backdrop")
end

do -- Questie deep skin: a hook error never reaches Questie and pauses the overlay
    local q
    local addon = Boot({ loaded = { Questie = true }, setup = function() UseRegionFrames(); q = QuestieDeepStub() end })
    Login()
    addon.Registry:Request("questie-deep", "apply")
    q.pool.GetLine = function() error("pool changed") end
    local ok = pcall(q.Layout, {})
    check(ok, "host refresh unaffected by an overlay error")
    check(addon.Registry:Get("questie-deep").paused ~= nil and ChatContains("出错"), "overlay paused and reported")
    local before = #world.chat
    pcall(q.Layout, {})
    check(#world.chat == before, "error reported once")
end

do -- Questie deep skin: outdated when a hook target is missing
    local addon = Boot({ loaded = { Questie = true }, setup = function()
        UseRegionFrames()
        local q = QuestieDeepStub()
        q.pool.UpdateQuestLines = nil
    end })
    Login()
    check(addon.Registry:GetStatus("questie-deep") == "outdated", "questie-deep outdated without UpdateQuestLines")
    check(addon.Registry:Request("questie-deep", "apply") == nil, "outdated questie-deep refused")
    check(addon.Registry:GetStatus("questie") == "ready", "config adapter unaffected")
end

do -- Details deep skin: only Yibo windows, gradient survives refreshes, revert, login
    local d, yibo, other
    local addon = Boot({ loaded = { Details = true }, setup = function()
        UseRegionFrames()
        d = DetailsDeepStub()
        yibo, other = d.NewWindow(1, "Minimalistic"), d.NewWindow(2, "Minimalistic")
        d.NewRow(yibo, { 0.2, 0.4, 0.6, 1 })
        d.NewRow(other, { 0.9, 0.1, 0.1, 1 })
    end })
    Login()
    local originalRefresh = d.details.InstanceRefreshRows
    check(addon.Registry:GetStatus("details-deep") == "ready", "details-deep ready")
    other.enabled = false
    function other:IsEnabled() return false end
    addon.Registry:Request("details", "apply")      -- switches window 1 to the Yibo skin
    check(yibo.skin == "Yibo" and other.skin == "Minimalistic", "skin adapter switched window 1 only")
    check(d.details.InstanceRefreshRows == originalRefresh, "no Details hook before applying the deep skin")
    check(addon.Registry:Request("details-deep", "apply") == "done", "details-deep apply done")
    local deep = addon.Registry:Get("details-deep")
    local row = yibo.barras[1]
    check(MaskCount(row.textura) == 2 and MaskCount(row.background) == 1, "rounded mask on fill and track, gradient mask on fill (within the 3-mask limit)")
    local hasGradient = false
    for mask in pairs(row.textura.masks) do if mask.texture == addon.Media.TEXTURES.gradient then hasGradient = true end end
    check(hasGradient, "fill uses the 80% -> 53% gradient mask")
    check(Near(row.textura.color[1], 0.2) and Near(row.textura.color[3], 0.6) and row.textura.color[4] == 1, "class colour left as Details set it")
    local window = deep.windows[yibo]
    check(window.dot.shown and yibo.baseframe.cabecalho.atributo_icon.color[4] == 0, "title dot in place of the attribute icon")
    check(MaskCount(other.barras[1].textura) == 0 and deep.windows[other] == nil, "non-Yibo window untouched")
    -- per-bar colour refresh (SetBarColors) and window refresh (InstanceRefreshRows read-back)
    row.textura:SetVertexColor(1, 1, 1, 1)          -- row now shows a priest
    yibo:InstanceRefreshRows()
    check(row.textura.color[1] == 1 and row.textura.color[2] == 1 and MaskCount(row.textura) == 2, "new class colour kept, masks survive the row refresh")
    d.details:InstanceRefreshRows(yibo)            -- called with self = Details
    check(MaskCount(row.textura) == 2, "Details:InstanceRefreshRows(instance) form handled")
    local newRow = d.NewRow(yibo, { 0.1, 0.8, 0.1, 1 })
    check(MaskCount(newRow.textura) == 2 and MaskCount(newRow.background) == 1, "row created later gets the overlay")
    -- title text switched off in Details (AttributeMenu hides the fontstring)
    yibo.menu_attribute_string.widget:Hide()
    yibo:AttributeMenu()
    check(not window.dot.shown and yibo.baseframe.cabecalho.atributo_icon.color[4] == 1, "no title text: no dot, icon left visible")
    yibo.menu_attribute_string.widget:Show()
    yibo:AttributeMenu()
    check(window.dot.shown and yibo.baseframe.cabecalho.atributo_icon.color[4] == 0, "title text back: dot again")
    -- player switches the window to another skin and back
    yibo:ChangeSkin("Minimalistic")
    check(MaskCount(row.textura) == 0 and MaskCount(row.background) == 0 and not window.dot.shown, "other skin: overlay removed")
    check(yibo.baseframe.cabecalho.atributo_icon.color[4] == 1, "attribute icon visible again")
    yibo:ChangeSkin("Yibo")
    check(MaskCount(row.textura) == 2 and window.dot.shown, "back on Yibo: overlay re-attached")
    -- revert
    check(addon.Registry:Request("details-deep", "revert") == "done", "details-deep revert done")
    check(MaskCount(row.textura) == 0 and MaskCount(row.background) == 0, "rows restored")
    check(not window.dot.shown and yibo.baseframe.cabecalho.atributo_icon.color[4] == 1, "title restored")
    yibo:InstanceRefreshRows()
    yibo:ChangeIcon()
    check(MaskCount(row.textura) == 0 and not window.dot.shown, "nothing re-attached by refreshes after revert")
    check(yibo.skin == "Yibo", "deep revert leaves the skin adapter's choice")
    check(YiboUIForeverDB.backup["details-deep"] == nil, "details-deep saved nothing but the flag")
    -- re-attached on the next login
    addon.Registry:Request("details-deep", "apply")
    local saved = YiboUIForeverDB
    local d2, window2
    local fresh = Boot({ db = saved, loaded = { Details = true }, setup = function()
        UseRegionFrames()
        d2 = DetailsDeepStub()
        window2 = d2.NewWindow(1, "Yibo")
        d2.NewRow(window2, { 0.2, 0.4, 0.6, 1 })
    end })
    Login()
    check(fresh.Registry:Get("details-deep").active and MaskCount(window2.barras[1].textura) == 2, "details-deep re-attached on login")
end

do -- Details deep skin: outdated when a hook target is missing
    local addon = Boot({ loaded = { Details = true }, setup = function()
        UseRegionFrames()
        local d = DetailsDeepStub()
        d.details.ChangeIcon = nil
    end })
    Login()
    check(addon.Registry:GetStatus("details-deep") == "outdated", "details-deep outdated without ChangeIcon")
    check(addon.Registry:Request("details-deep", "apply") == nil, "outdated details-deep refused")
end

do -- settings page lists the deep skins with their own rows and texts
    local addon = Boot({ loaded = { Questie = true, Details = true }, setup = function()
        UseRegionFrames(); QuestieDeepStub(); DetailsDeepStub()
    end })
    Login()
    local host = { refreshPanel = function() end, createButton = function() return NewFrame() end,
        bindTooltip = function(control, title) control.tooltipTitle = title end }
    local parent = NewFrame()
    YiboCore.panel.CreateSettingsPanel(parent, host)
    local names = {}
    for _, row in ipairs(parent.yiboUIPanel.rows) do names[row.adapter.id] = row end
    check(names["questie-deep"] and names["details-deep"], "deep skins have their own rows")
    check(names["questie-deep"].method.text == "叠加" and names["questie-deep"].touches.text:find("进度细条", 1, true), "overlay method and touches shown")
    addon.Settings:Run(addon.Settings:Select("ready"), "apply")
    check(YiboUIForeverDB.applied["questie-deep"] and YiboUIForeverDB.applied["details-deep"], "apply all includes the deep skins")
    addon.Settings:ClearData()
    check(not addon.Registry:Get("questie-deep").active and not addon.Registry:Get("details-deep").active, "clear data reverts overlays")
    check(#world.missingText == 0, "no missing locale keys for deep skins (" .. table.concat(world.missingText, ",") .. ")")
end

do -- settings entry: Broker always offered, minimap only with settings-entry:5, all channels off
    local function EntryBoot(entryVersion)
        local registered
        Boot({ capabilities = { localization = 1, ["settings-workbench"] = 2, ["settings-entry"] = entryVersion,
            ["addon-availability"] = 1 }, setup = function()
            YiboCore.Addons = { IsSupported = function(_, name) return name == "YiboUI" end }
            YiboCore.Entry = { RegisterSettingsEntry = function(_, owner, definition)
                registered = { owner = owner, definition = definition }; return definition end }
        end })
        return registered
    end
    local v5 = EntryBoot(5)
    check(v5 and v5.owner == "YiboUI" and v5.definition.defaultBuiltinBar == false, "entry registered with bar off by default")
    check(v5.definition.supportsBroker == true and v5.definition.supportsMinimap == true, "settings-entry:5 offers Broker and minimap")
    local v4 = EntryBoot(4)
    check(v4 and v4.definition.supportsBroker == true and v4.definition.supportsMinimap == nil, "settings-entry:4 offers Broker only")
    check(EntryBoot(3) == nil, "settings-entry:3 registers no entry")
end

do -- EUI 10.2.5: resident modules only, no LoadOnDemand options
    local skin, bags = "EllesmereUIBlizzardSkin", "EllesmereUIBags"
    local win, pop, tip, bag = "ellesmere-windows", "ellesmere-popups", "ellesmere-tooltips", "ellesmere-bags"
    local loaded = { EllesmereUI = true, [skin] = true, [bags] = true }
    local paints, calls = 0, 0
    local function Paint() paints = paints + 1 end
    local function Setup()
        local main = EllesmereStub()
        local ns = EllesmereUI._ModuleNS
        ns[skin] = { WSkin = { RefreshStyles = Paint, RefreshBorders = Paint, RefreshLooks = Paint,
            UsesPixelBorders = function() return EllesmereUIDB.blizzWinBorderTexture == "pixels" end } }
        EllesmereUI.BlizzWindowSkinsKilled = function() return EllesmereUI.GetActiveProfileData().disableWindowSkins end
        EllesmereUI.GetBlizzWindowStyle = function() return "eui" end
        EllesmereUI.SyncAuraTooltipSkin = Paint
        ns[bags] = { PadUIStandDown = function() return false end,
            ApplyWindowBackground = function() calls = calls + 1 end }
        EUI_Bags, EUI_BankFrame = {}, {}
        main.addons[bags] = { bagBgGradientEnabled = true, bagSlotSize = 41 }
        EllesmereUIDB.profiles.Other.addons[bags] = { bagBgOpacity = 70 }
        EllesmereUI._bagsDB = { profile = main.addons[bags] }
    end
    local addon = Boot({ loaded = loaded, setup = Setup })
    Login()
    local reg, db = addon.Registry, EllesmereUIDB
    local main, other = db.profiles.Main, db.profiles.Other
    local p = main.addons[bags]
    db.blizzWindowLegacyBackgrounds = { mail = false }
    db.lootWindowBorderColorMode = "quality"
    local orig = reg.Copy(db)
    check(reg:Request("ellesmere", "apply") == "done" and not db.blizzWinCornerRadius, "original EUI row independent")
    check(reg:Request(win, "apply") == "done" and paints == 3 and db.blizzWinCornerRadius == 8, "window refresh trio")
    check(db.blizzWindowBackground == "custom" and db.blizzWindowModernDefault.a == .95
        and Near(db.blizzWindowModernDefault.g, 22/255) and db.blizzWindowLegacyBackgrounds.mail == false, "window ink jade and exception")
    check(db.blizzWinBorderTexture == "solid" and db.blizzWinAccentBar.useCustom and db.lootWindowBorderColorMode == "quality", "atlas edge and quality")
    check(reg:Request(win, "apply") == "skipped" and paints == 3, "window backup not replaced")
    check(reg:Request(pop, "apply") == "done" and db.popupMenuBorderCornerRadius == 6 and not db.tooltipBgColor, "independent popup")
    check(reg:Request(tip, "apply") == "done" and paints == 4 and db.tooltipRoundedCorners == 6
        and db.tooltipBgOpacity == .95 and Near(db.tooltipBgColor.r, 9/255), "tooltip keys and sync")
    check(reg:Request(bag, "apply") == "done" and calls == 2 and p.bagBgOpacity == 95 and not p.bagBgGradientEnabled
        and p.bagSlotSize == 41 and p.bagBgColor.a == 1, "both bag backgrounds only")
    check(db.blizzWinBorderThickness == "thin" and db.blizzWinBorderThicknessPx == "1|1|solid"
        and db.popupMenuBorderThicknessPx == "2|2|solid"
        and db.tooltipBorderThickness == "normal" and db.blizzWinBorderOpacity == .90, "solid ring coverage")
    local backup, written = addon.db.backup[win], addon.db.written[win]
    -- Reconstruct revision 1: no width ownership, original .65 alpha.
    for i = #backup.keys, 1, -1 do
        local key = backup.keys[i].path[1]
        if key:find("BorderThickness") then
            table.remove(backup.keys, i); table.remove(written.keys, i); db[key] = nil
        elseif key == "blizzWinBorderOpacity" then db[key], written.keys[i].value = .65, .65 end
    end
    written.level, addon.db.revision[win] = nil, 1
    db.blizzWinCornerRadius = 10
    reg:UpgradeApplied()
    check(addon.db.revision[win] == 3 and db.blizzWinBorderThickness == "thin" and db.blizzWinBorderOpacity == .90
        and db.blizzWinCornerRadius == 10 and backup == addon.db.backup[win], "in-place migration keeps manual radius")
    db.blizzWinCornerRadius = 8
    local originalRow = addon.db.backup.ellesmere
    world.combat = true
    addon.Settings:SetJadeLevel("light")
    world.combat = false
    check(addon.Style.jadeLevel == "rich" and p.bagBgOpacity == 95, "combat refuses jade switch")
    addon.Settings:SetJadeLevel("light")
    check(db.blizzWinBorderOpacity == .74 and db.popupMenuBorderOpacity == .74 and db.tooltipBgOpacity == .88
        and p.bagBgOpacity == 88 and addon.db.jadeLevel == "light", "light reaches four applied surfaces")
    db.tooltipBorderOpacity = .31
    addon.Settings:SetJadeLevel("standard")
    check(db.blizzWinBorderOpacity == .82 and db.tooltipBorderOpacity == .31 and p.bagBgOpacity == 92
        and originalRow == addon.db.backup.ellesmere and addon.Style.barColorMode == "class", "standard respects edits and other adapters")
    db.tooltipBorderOpacity = .74
    reg:Request("ellesmere", "revert")
    db.activeProfile, EllesmereUI._bagsDB.profile = "Other", other.addons[bags]
    local before = calls
    addon.Settings:SetJadeLevel("rich")
    check(p.bagBgOpacity == 92 and calls == before and db.tooltipBgOpacity == .95, "switch skips foreign bag profile")
    check(reg:GetStatus(bag) == "elsewhere" and reg:GetStatus(win) == "applied", "profile vs account scope")
    reg:Request(bag, "revert")
    check(calls == before and reg.Same(p, orig.profiles.Main.addons[bags]) and other.addons[bags].bagBgOpacity == 70, "restore old bag profile only")
    reg:Request(win, "revert")
    check(not db.blizzWinAccentBar and db.tooltipRoundedCorners == 6 and db.popupMenuBorderCornerRadius == 6, "no shared key collision")
    db.tooltipBgOpacity = .4
    addon.Settings:SetPanelPreset("clear")
    check(db.tooltipBgOpacity == .4 and db.tooltipBgColor, "preset leaves manual edits intact")
    world.versions[skin] = "10.2.5"
    check(reg:GetStatus(tip) == "updated" and reg:Request(tip, "reapply") == "done" and db.tooltipBgOpacity == .4,
        "host update keeps hand edits and original backup")
    db.customTooltips = false
    check(reg:GetStatus(tip) == "inactive", "off after apply can revert")
    local result, kept = reg:Request(tip, "revert")
    check(result == "done" and kept == 1 and db.tooltipBgOpacity == .4 and db.customTooltips == false, "keep hand edit and master")
    reg:Request(pop, "revert")
    db.activeProfile, EllesmereUI._bagsDB.profile = "Main", p
    db.customTooltips, db.tooltipBgOpacity = nil, nil
    check(reg.Same(db, orig), "all originally absent keys restored")
    main.disableWindowSkins, db.reskinPopupsMenus, db.customTooltips, p.enhancedBags = true, false, false, false
    for _, id in ipairs({ win, pop, tip, bag }) do
        check(reg:GetStatus(id) == "disabled" and not reg:Request(id, "apply") and not addon.db.applied[id], id .. " off")
    end
    p.enhancedBags = true
    db.syncedModules = { [bags] = { Main = true, Other = true } }
    check(reg:GetStatus(bag) == "shared" and not reg:Request(bag, "apply"), "no cross-profile bag sync")
    db.syncedModules = nil
    main.specOverrides = nil
    main.condOverrides = { { values = { x = { [bags .. "\31bagBgColor\30r"] = 1 } } } }
    check(reg:GetStatus(bag) == "shared", "conditional override without spec overrides")
    main.disableWindowSkins, db.reskinPopupsMenus, db.customTooltips = false, true, true
    db.blizzWindowSkinStyles = { mail = "modern", merchant = "eui" }
    db.blizzWinAccentBar, db.popupMenuBorderTexture, db.tooltipBorderTexture = { enabled = false }, "pixels", "glow"
    reg:Request(win, "apply")
    check(not db.blizzWindowBackground and not db.blizzWinAccentBar.useCustom, "legacy mix and disabled strip preserved")
    check(not reg:Request(pop, "apply") and not db.popupMenuBorderCornerRadius, "pixel art popup untouched")
    addon.Settings:SetJadeLevel("standard")
    check(not db.tooltipBgColor and not db.popupMenuBorderOpacity, "level does not apply unselected surfaces")
    EllesmereUI.SyncAuraTooltipSkin = function() error("refresh") end
    check(reg:Request(tip, "apply") == "reload" and not db.tooltipRoundedCorners and reg:GetStatus(tip) == "reload", "non-solid tooltip; failed sync requests reload")
    local saved = addon.db
    addon = Boot({ loaded = loaded, db = saved, versions = world.versions, setup = function()
        Setup(); EllesmereUIDB = db; EllesmereUI._bagsDB.profile = p
    end })
    Login()
    reg = addon.Registry
    check(addon.Style.jadeLevel == "standard" and db.tooltipBgOpacity == .92, "jade selection survives reload")
    check(reg:GetStatus(tip) == "applied" and reg:Request(tip, "revert") == "done" and not db.tooltipBgColor, "revert after reload")
    loaded[skin] = false
    addon.Settings:ClearData()
    check(reg:GetStatus(win) == "unloaded" and saved.backup[win], "unloaded host cannot lose backup on clear")
    world.versions[skin] = nil
    check(reg:GetStatus(win) == "absent" and not reg:Request(win, "revert") and saved.backup[win], "removed host keeps backup")
    loaded[skin] = true
    local parent, host = NewFrame(), { createButton = NewFrame, bindTooltip = function() end }
    local height = addon.Settings:CreatePanel(parent, host)
    local rows = parent.yiboUIPanel.rows
    check(#rows == 9 and height > 650, "workbench returns height for nine rows")
    for _, lang in ipairs({ "en", "zh" }) do
        world.language = lang
        local owner = NewFrame()
        for _, width in ipairs({ 600, 320, 192, 600 }) do
            owner:SetWidth(width)
            local before = addon.Settings:CreatePanel(owner, host)
            local panel = owner.yiboUIPanel
            for _, row in ipairs(panel.rows) do
                check(row.name.x == panel.columns.addon.x and row.status.x == panel.columns.status.x
                    and row.method.x == panel.columns.method.x and row.button.x == panel.columns.action.x
                    and math.min(row.name.width, row.status.width, row.method.width) >= theme.Font.body
                    and row.button.x + row.button.width <= width - 12, lang .. " aligned adapter columns")
            end
            check(#panel.choices == 3, lang .. " three adaptive groups")
            for _, group in ipairs(panel.choices) do
                local choice = group.control
                local _, _, _, x, y = choice:GetPoint(1)
                check(x + choice:GetWidth() <= width - 12 and group.note.y == y - choice:GetHeight() - 4
                    and group.note.x == x and group.note.x + group.note.width == width - 12, lang .. " choice and note fit")
                check(choice:GetValue() == addon.Style[group.field] and choice:GetMode() ==
                    (choice:GetTabsWidth() <= width - 24 and "tabs" or "dropdown"), lang .. " adaptive mode and value")
            end
            for i, row in ipairs(panel.rows) do
                local detail = row.touches.text ~= "" and 18 or 0
                check(row.background.color == table.concat(theme:GetDataRowColor(i), ",")
                    and row.background.height == 30 + detail + 4, lang .. " one stripe per adapter and description")
            end
            local note = panel.choices[1].note
            note.GetStringHeight = function() return 58 end
            check(addon.Settings:CreatePanel(owner, host) == before + 40, lang .. " wrapped note reserves height")
            note.GetStringHeight = function() return 14 end
        end
    end
    world.language = nil
    for _, row in ipairs(rows) do
        if row.adapter.id == win then row.touches.GetStringHeight = function() return 52 end end
    end
    check(addon.Settings:CreatePanel(parent, host) == height + 34 and #world.missingText == 0, "wrapped touches increase scroll height")

    addon = Boot({ loaded = loaded, setup = Setup, versions = { [skin] = "10.2.5", EllesmereUI = "10.2.5" } })
    Login()
    reg, db = addon.Registry, EllesmereUIDB
    reg:Request(win, "apply")
    local windows = reg:Get(win)
    local function OldWidth()
        addon.db.revision[win] = 2
        for i, entry in ipairs(addon.db.backup[win].keys) do
            local key = entry.path[1]
            if key:find("BorderThickness") then
                db[key] = key:find("Px") and "2|2|solid" or "normal"
                addon.db.written[win].keys[i].value = db[key]
            end
        end
    end
    OldWidth()
    db.blizzWinBorderThicknessPx = "2|4|solid"
    reg:UpgradeApplied()
    check(db.blizzWinBorderThickness == "normal" and db.blizzWinBorderThicknessPx == "2|4|solid", "manual pair survives v2")
    OldWidth()
    reg:UpgradeApplied()
    check(addon.db.revision[win] == 3 and db.blizzWinBorderThickness == "thin" and db.blizzWinBorderThicknessPx == "1|1|solid", "managed v2 to v3")

    local scale, cells, overlay = 1, {}
    local function Shell()
        local f = NewFrame()
        function f:IsVisible() return true end
        function f:GetEffectiveScale() return scale end
        function f:GetEffectiveAlpha() return 1 end
        function f:GetRect() return 20, 40, 400, 300 end
        return f
    end
    UIParent, CharacterFrame = Shell(), Shell()
    local ring, c = Shell(), Shell()
    c._top, c._bottom, c._left, c._right, c._snapEdge = NewFrame(), NewFrame(), NewFrame(), NewFrame(), 1
    function c._top:GetVertexColor()
        local color = db.blizzWinBorderColor
        return color.r, color.g, color.b, db.blizzWinBorderOpacity
    end
    EllesmereUI.PP = { perfect = 1, GetBorders = function() return c end }
    EllesmereUI.RoundedRadiusCap = function(r) return r end
    local state = { shellKey = "charsheet", rounded = true, roundFromWindow = true, roundKey = 8,
        roundStyleKey = "solid", roundRing = ring, roundBorder = ring }
    local states = { [CharacterFrame] = state }
    EllesmereUI._ModuleNS[skin].WSkin.FFD = states
    CreateFrame = function(_, _, owner)
        check(owner == UIParent, "no host children")
        overlay, cells = NewFrame(), {}
        function overlay:CreateTexture()
            local cell = NewFrame()
            function cell:SetPoint(point, _, _, x, y) self.point, self.x, self.y = point, math.abs(x), math.abs(y) end
            function cell:SetSize(w) self.w = w end
            function cell:SetColorTexture(_, _, _, a) self.a = a end
            cells[#cells + 1] = cell
            return cell
        end
        return overlay
    end
    local function Tick() windows.watcher.scripts.OnUpdate(nil, .06) end
    local function Measure(bits, radius)
        Tick()
        local area, valid, outside = {}, true, 0
        for _, t in ipairs(cells) do
            if t.shown then
                local x, y = t.x*scale, t.y*scale
                valid = valid and Near(t.w*scale, 1) and x >= 1 and y >= 1 and x < radius and y < radius
                area[t.point] = (area[t.point] or 0) + t.a/db.blizzWinBorderOpacity
                -- Nearest point of the entire 1px cell to the arc centre.
                if math.max(0, radius-x-1)^2 + math.max(0, radius-y-1)^2 >= radius^2 then
                    outside = outside + 1
                end
            end
        end
        check(outside == 0, "no wholly exterior arc cells r=" .. radius)
        -- The measured opacity-weighted area plus the host's outer 1px
        -- quadrant must equal a 2px annulus, independently at each corner.
        for i, point in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
            -- EUI snaps the hole radius in UI units, not physical pixels.
            -- At 1.25x the 9px inner square contains an 8.75px fillet.
            local hole = math.floor(8 - 1/scale + .5) * scale
            local holeArea = (radius-1)^2 - (1-math.pi/4)*hole^2
            local total = (area[point] or 0) + math.pi*radius^2/4 - holeArea
            if band(bits, 2^(i-1)) > 0 then
                valid = valid and math.abs(total - math.pi*(radius-1)) < .35
            else valid = valid and not area[point] end
        end
        check(overlay and overlay.shown and valid, "1px sides, 2px arc area bits=" .. bits .. " r=" .. radius)
    end
    Measure(15, 8)
    do
        local oldPrint, lines, reads = addon.Print, {}, 0
        function addon:Print(line) lines[#lines+1] = line end
        local function Position(f, x, y)
            function f:GetLeft() return x end
            function f:GetBottom() return y end
        end
        Position(CharacterFrame, 20, 40)
        Position(overlay, 21, 39)
        function overlay:IsVisible() return self.shown end
        function overlay:GetEffectiveScale() return scale end
        local function Texture(owner, masks)
            local t = NewFrame()
            Position(t, 20, 40)
            function t:GetParent() reads = reads + 1; return owner end
            function t:GetTexCoord() return 0, .06, 0, .94 end
            function t:GetAlpha() return .8 end
            function t:GetNumMaskTextures() return masks end
            return t
        end
        local model = Texture(CharacterFrame, 0)
        state.atlasBorderFrame, states[ring] = ring, { windowLeftPaneBg = model }
        ProfessionsBookFrame = Shell()
        Position(ProfessionsBookFrame, 20, 40)
        local bg = Texture(ProfessionsBookFrame, 2)
        states[ProfessionsBookFrame] = { bg = bg, roundTex = { [3] = bg }, rounded = true, roundKey = 8 }
        Tick(); check(reads == 0, "no probe on arc refresh")
        addon:ProbeCorners()
        local report = table.concat(lines, "\n")
        check(report:find("CharacterFrame model dBL=0.00,0.00 uv=0.000,0.940 a=0.80 masks=0 list=0", 1, true), "unmasked model at shell origin")
        check(report:find("ProfessionsBookFrame bg dBL=0.00,0.00 uv=0.000,0.940 a=0.80 masks=2 list=1", 1, true), "masked comparison shell")
        check(report:find("arc dBL=1.00,-1.00 R=8.00", 1, true), "live overlay displacement")
        lines, world.combat = {}, true
        addon:ProbeCorners()
        check(#lines == 1 and reads == 2, "no probe in combat")
        world.combat = false
        function CharacterFrame:IsProtected() return true end
        addon:ProbeCorners()
        check(lines[2] == "CharacterFrame restricted" and reads == 3, "restricted shell skipped independently")
        CharacterFrame.IsProtected, states[ProfessionsBookFrame], ProfessionsBookFrame = nil, nil, nil
        local pane, masks, adds, removes = Shell(), {}, 0, 0
        function pane:GetParent() return CharacterFrame end
        function pane:IsVisible() return self.shown end
        function model:GetParent() return pane end
        function pane:GetRect() return 20, 40, 260, 270 end
        model.GetRect = pane.GetRect
        function model:IsObjectType(kind) return kind == "Texture" end
        function model:GetDrawLayer() return "BACKGROUND" end
        function model:GetTexture() return 12345 end
        function model:GetTextureFilePath() return nil end
        function model:GetNumMaskTextures() return #masks end
        function model:GetMaskTexture(i) return masks[i] end
        function model:AddMaskTexture(m) adds = adds + 1; masks[#masks+1] = m end
        function model:RemoveMaskTexture(m)
            removes = removes + 1
            for i, old in ipairs(masks) do if old == m then table.remove(masks, i); break end end
        end
        local body = Texture(CharacterFrame, 0)
        state.bg, state.bgOverlay = Texture(CharacterFrame, 1), Texture(CharacterFrame, 1)
        state.roundTex = { state.bg, state.bgOverlay }
        function state.bg:GetMaskTexture() return body end
        function state.bgOverlay:GetMaskTexture() return body end
        c._snapEdge = 2
        Tick(); Tick(); windows:OnLogin(); Tick()
        check(#masks == 1 and masks[1] == body and adds == 1 and removes == 0, "borrow exact body mask once even without arc")
        lines = {}; addon:ProbeCorners(); report = table.concat(lines, "\n")
        check(report:find("arc=off:width", 1, true) and report:find("clip=on", 1, true), "separate arc and clip reasons")
        c._snapEdge = 1
        local tint = c._top.GetVertexColor
        function c._top:GetVertexColor() local r, g, b = tint(); return r, g, b, 1 end
        local panel, sideMasks = Shell(), {}
        CharacterFrame.RightPaneHost = Shell()
        function panel:GetParent() return CharacterFrame.RightPaneHost end
        function panel:GetRect() return 280, 40, 140, 270 end
        local side = Texture(panel, 0)
        side.GetRect, side.GetDrawLayer = panel.GetRect, model.GetDrawLayer
        function side:GetNumMaskTextures() return #sideMasks end
        function side:GetMaskTexture(i) return sideMasks[i] end
        function side:AddMaskTexture(m) sideMasks[#sideMasks+1] = m end
        function side:RemoveMaskTexture(m) if sideMasks[1] == m then table.remove(sideMasks, 1) end end
        function side:IsObjectType(kind) return kind == "Texture" end
        function side:GetRight() return 420 end
        function CharacterFrame:GetRight() return 420 end
        PaperDollSidebarTabs = Shell()
        function PaperDollSidebarTabs:GetPoint() return "TOP", side, "TOP", 0, 4 end
        lines = {}; Tick(); addon:ProbeCorners(); report = table.concat(lines, "\n")
        check(report:find("arc=off:alpha:1.00/0.90", 1, true) and masks[1] == body, "opaque host skips arc only")
        check(report:find("sidebar dBR=0.00,0.00", 1, true) and sideMasks[1] == body, "sidebar shares exact mask")
        check(report:find("clip=on sidebarClip=on", 1, true) and report:find("texture=number:12345", 1, true), "numeric art and both clip diagnostics")
        c._top.GetVertexColor = tint
        function PaperDollSidebarTabs:IsVisible() return self.shown end
        pane:Hide(); PaperDollSidebarTabs:Hide(); Tick()
        check(#masks == 0 and removes == 1 and #sideMasks == 0, "page hide releases both")
        function model:GetTexture() return "Interface/AddOns/EllesmereUIBlizzardSkin/Media/character-bg" end
        pane:Show(); PaperDollSidebarTabs:Show(); Tick(); Tick()
        check(masks[1] == body and #sideMasks == 1, "extensionless return to equipment")
        scale, c._snapEdge = 1.251, 1/1.251
        body = Texture(CharacterFrame, 0); Tick()
        check(#masks == 1 and masks[1] == body and removes == 2 and sideMasks[1] == body, "follow replacement shell mask at screenshot scale")
        scale, c._snapEdge = 1, 1
        local other = NewFrame()
        sideMasks[2] = other; Tick()
        check(#sideMasks == 1 and sideMasks[1] == other and masks[1] == body, "sidebar existing mask independent")
        sideMasks = {}; panel.IsProtected = function() return true end; Tick()
        check(#sideMasks == 0, "protected sidebar skipped")
        panel.IsProtected = nil
        local anchor = PaperDollSidebarTabs.GetPoint
        function PaperDollSidebarTabs:GetPoint() return "TOP", side, "TOP", 0, 0 end
        Tick(); check(#sideMasks == 0, "unrecognized anchor skipped")
        PaperDollSidebarTabs.GetPoint = anchor
        masks[2] = other; Tick()
        check(#masks == 1 and masks[1] == other, "host addition preserved")
        masks[2], masks[3] = other, other; Tick(); check(#masks == 3 and adds == 3, "no fourth mask")
        masks = {}; world.combat = true; Tick(); check(#masks == 0, "no combat attach")
        world.combat = false; Tick(); world.combat = true; pane:Hide(); Tick()
        check(masks[1] == body, "no combat detach")
        world.combat = false; Tick(); check(#masks == 0, "deferred detach")
        pane:Show(); pane.IsProtected = function() return true end; Tick()
        check(#masks == 0, "protected owner skipped")
        pane.IsProtected = nil; Tick(); state.roundTex[7] = model; Tick()
        check(masks[1] == body, "host adoption retains shared mask")
        state.roundTex[7], masks = nil, {}; Tick()
        reg:Request(win, "revert")
        check(#masks == 0 and #sideMasks == 0 and state.bg:GetMaskTexture(1) == body and not windows.watcher.shown, "revert removes only our link")
        reg:Request(win, "apply"); Tick(); check(masks[1] == body and sideMasks[1] == body, "reapply after revert")
        CharacterFrame.IsVisible = function() return false end
        Tick(); check(#masks == 0 and #sideMasks == 0, "closing character releases both")
        CharacterFrame.IsVisible = function() return true end
        model.GetRect = panel.GetRect
        Tick(); check(#masks == 0 and sideMasks[1] == body, "misaligned model skipped independently")
        model.GetRect = pane.GetRect
        function model:GetDrawLayer() return "ARTWORK" end
        Tick(); check(#masks == 0, "non-background rejected")
        model.GetDrawLayer = side.GetDrawLayer; Tick()
        check(masks[1] == body, "recognized model restored")
        state.bg = nil; Tick(); check(#masks == 0 and #sideMasks == 0, "missing body disables both")
        PaperDollSidebarTabs = nil
        addon.Print = oldPrint
    end
    scale, c._snapEdge = .5, 2
    Measure(15, 4)
    scale, c._snapEdge = 1.25, .8
    Measure(15, 10)
    scale, c._snapEdge = 1, 1
    WorldMapFrame, CharacterFrame = CharacterFrame, nil
    state.shellKey, state.roundAvoid, state.roundCorners = "worldmap", true, 11
    Measure(11, 8)
    state.roundCorners = 3
    Measure(3, 8)
    state.rounded = nil; Tick(); check(not overlay.shown, "square map clears all arcs")
    state.rounded = true
    WorldMapFrame.IsMaximized = function() return true end
    Tick(); check(not overlay.shown, "maximized map ignores stale bits")
    FriendsFrame, WorldMapFrame = WorldMapFrame, nil
    state.shellKey, state.roundCorners = "socialui", nil
    Measure(15, 8)
    c._snapEdge = 2; Tick(); check(not overlay.shown, "no extra paint on thick ring")
    c._snapEdge = 1; world.combat = true; Tick(); check(not overlay.shown, "combat suspends arcs")
    world.combat = false; FriendsFrame.IsProtected = function() return true end
    Tick(); check(not overlay.shown, "protected shell skipped")
    FriendsFrame.IsProtected = nil; db.blizzWinBorderOpacity = .4
    Tick(); check(not overlay.shown, "manual edits suspend arcs")
    db.blizzWinBorderOpacity = .90; Measure(15, 8)
    reg:Request(win, "revert")
    check(not overlay.shown and not windows.watcher.shown and not db.blizzWinBorderThicknessPx, "revert removes arcs and stops watcher")
end

print(string.format("YiboUI spec: %d passed, %d failed", passed, failures))
if failures > 0 then os.exit(1) end
