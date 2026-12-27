-- Startup: client identity -> Core readiness/API/capabilities -> store ->
-- Core registration. Each step stops before any saved data is opened when it
-- fails. Every entry point is idempotent (repeated ADDON_LOADED / CORE_READY
-- / PLAYER_LOGIN never registers twice).
local Addon = _G.YiboUI
local Lifecycle = {}
Addon.Lifecycle = Lifecycle

local SCHEMA = 1

function Lifecycle:CheckCore()
    local core = _G.YiboCore
    if not (type(core) == "table" and type(core.CheckAPIVersion) == "function" and type(core.HasCapability) == "function") then return nil end
    if not core:CheckAPIVersion(Addon.REQUIRED_CORE_API) then return nil end
    for name, version in pairs(Addon.REQUIRED_CAPABILITIES) do
        if not core:HasCapability(name, version) then return nil end
    end
    for _, group in ipairs({ { core, "IsInitialized", "RegisterAddon", "RegisterSettingsPanel" },
        { core.Locale, "Get", "Register" }, { core.Events, "Register", "Unregister" },
        { core.UITheme, "CreateButton", "CreateText", "BindTooltip", "ClearTooltip" } }) do
        if type(group[1]) ~= "table" then return nil end
        for index = 2, #group do if type(group[1][group[index]]) ~= "function" then return nil end end
    end
    return core
end

-- The pre-redesign YiboUI (codex/yiboui, never released) used the same
-- SavedVariables name with target "Forever"/"Mists" (capitalised), schema 2
-- and a `profiles` table. It holds no data this version can use, so it is
-- discarded instead of blocking startup.
local function IsLegacyStore(db, target)
    return type(db) == "table" and db.applied == nil and db.backup == nil
        and type(db.target) == "string" and db.target:lower() == target.dbTarget
        and db.target ~= target.dbTarget and type(db.profiles) == "table"
end

-- Opens YiboUIForeverDB. A store from another target or a newer schema is
-- left untouched.
function Lifecycle:OpenStore(target)
    local db = _G[target.savedVariable]
    if db ~= nil and type(db) ~= "table" then return nil end
    if IsLegacyStore(db, target) then db = nil end
    if db and ((db.target ~= nil and db.target ~= target.dbTarget) or (tonumber(db.schema) or 0) > SCHEMA) then return nil end
    db = db or {}
    _G[target.savedVariable] = db
    db.schema, db.target = SCHEMA, target.dbTarget
    for _, key in ipairs({ "applied", "backup", "written" }) do
        if type(db[key]) ~= "table" then db[key] = {} end
    end
    Addon.db = db
    return db
end

local function Fail(key)
    Lifecycle.failed = key
    Addon:PrintStartupMessage(key)
    return false
end

function Lifecycle:Start()
    if Addon.initialized then return true end
    if self.failed then return false end
    if not Addon.Target:MatchesClient() then return Fail("WRONG_CLIENT") end
    local core = self:CheckCore()
    if not core then return Fail("CORE_REQUIRED") end
    if not core:IsInitialized() then
        if not self.waiting then
            self.waiting = true
            core.Events:Register("CORE_READY", Lifecycle, function() Lifecycle:Start() end)
        end
        return false
    end
    if self.waiting then core.Events:Unregister("CORE_READY", Lifecycle); self.waiting = nil end
    Addon.Core = core
    if not self:OpenStore(Addon.Target) then
        self.failed = "store"
        Addon:Print(Addon:T("DB.WRONG_STORE"))
        return false
    end
    Addon.Style:SetPanelPreset(Addon.db.panelPreset)
    Addon.Style:SetBarColorMode(Addon.db.barColorMode)
    Addon.Style:SetJadeLevel(Addon.db.jadeLevel)
    local registered, registerError = core:RegisterAddon(Addon.NAME, { version = Addon.VERSION, requiredAPI = Addon.REQUIRED_CORE_API })
    if not registered then self.failed = "register"; Addon:Print(tostring(registerError)); return false end
    local panel, panelError = core:RegisterSettingsPanel(Addon.NAME, {
        id = Addon.NAME, title = Addon:T("SETTINGS.TITLE"), description = Addon:T("SETTINGS.DESCRIPTION"),
        icon = "Interface\\AddOns\\YiboUI\\Media\\YiboUIIcon",
        CreateSettingsPanel = function(parent, host) return Addon.Settings:CreatePanel(parent, host) end,
    })
    if not panel then Addon:Print(tostring(panelError)) else self:RegisterEntry(core) end
    Addon.Registry.OnQueueFlushed = function(outcomes)
        if #outcomes > 0 then Addon.Settings:ReportOutcomes(outcomes) end
        if Addon.Settings.pendingBarColor then Addon.Settings:RefreshBarColor() end
    end
    Addon.initialized = true
    if IsLoggedIn and IsLoggedIn() then self:OnLogin() end
    return true
end

-- Settings entry (AGENTS.md: settings-only addons use RegisterSettingsEntry,
-- every channel off by default). Core only accepts addons listed in its
-- target catalog (Core.Addons:IsSupported, Forever/Metadata.lua; listed from
-- YiboCore Forever 0.18.0). With an older Core the page is reached through the
-- settings navigation only.
function Lifecycle:RegisterEntry(core)
    if self.entry then return self.entry end
    if not (core:HasCapability("settings-entry", 4) and core:HasCapability("addon-availability", 1)
        and type(core.Entry) == "table" and type(core.Entry.RegisterSettingsEntry) == "function"
        and type(core.Addons) == "table" and type(core.Addons.IsSupported) == "function"
        and core.Addons:IsSupported(Addon.NAME)) then return nil end
    self.entry = core.Entry:RegisterSettingsEntry(Addon.NAME, {
        id = Addon.NAME, settingsPanelID = Addon.NAME, defaultBuiltinBar = false,
        -- Broker needs settings-entry:3 (met by the :4 check above); the
        -- minimap channel needs settings-entry:5. Both stay off by default.
        supportsBroker = true,
        supportsMinimap = core:HasCapability("settings-entry", 5) or nil,
        OnActivate = function() core.AccountView:ShowSettings("addon-settings:" .. Addon.NAME) end,
        GetTooltip = function() return { Addon:T("SETTINGS.HEADER") } end,
    })
    return self.entry
end

-- Runtime-only work after login: skin registration (never switches a window),
-- re-attaching applied overlays, and the one-time hint.
function Lifecycle:OnLogin()
    if not Addon.initialized or self.loggedIn then return end
    self.loggedIn = true
    local available = 0
    for _, adapter in ipairs(Addon.Registry:List()) do
        if adapter.OnLogin then pcall(adapter.OnLogin, adapter, Addon.Style) end
        if Addon.Registry:Detect(adapter) == "ok" then available = available + 1 end
    end
    Addon.Registry:Reattach()
    Addon.Registry:RecordHostVersions()
    local upgraded = Addon.Registry:UpgradeApplied()
    for _, outcome in ipairs(upgraded) do
        local adapter = Addon.Registry:Get(outcome.id)
        if outcome[1] then Addon:Print(Addon:T("RESULT.UPGRADED", Addon:T(adapter.nameKey)))
        else Addon:Print(Addon:T("RESULT.FAILED", Addon:T(adapter.nameKey), tostring(outcome[2]))) end
    end
    if not Addon.db.notified and available > 0 then
        Addon.db.notified = true
        Addon:Print(Addon:T("HINT.FIRST", available))
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == Addon.NAME then
        Lifecycle:Start()
    elseif event == "PLAYER_LOGIN" then
        Lifecycle:Start()
        Lifecycle:OnLogin()
    end
end)
Lifecycle.frame = frame
