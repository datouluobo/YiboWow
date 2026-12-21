local name, Addon = ...
Addon.VERSION = "0.3.0"
-- API15 for `adaptive-choice:1` (challenge categories: tabs or dropdown).
-- `character-header-icon:1` marks Core 0.8.0, which also registers newly
-- created Forever characters when GetRealmName() returns "" (build 71139).
-- `character-display-name:1` marks Core 0.8.1: names for realmless records
-- and pooled headers that drop a stale class icon.
Addon.REQUIRED_CORE_API = 15

if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then
    Addon.StartupMessage("wrongTarget")
    return
end

local capabilities = {
    localization = 1, characters = 1, ["character-name-format"] = 1,
    ["character-cleanup"] = 1, ["account-view"] = 2, ["account-entry"] = 2,
    ["account-character-admission"] = 1, ["account-preview-characters"] = 1,
    ["data-domains"] = 1, ["profession-profile"] = 1, ["pixel-line"] = 1, ["basic-input"] = 1,
    ["account-surface-budget"] = 2, ["adaptive-choice"] = 1, ["character-header-icon"] = 1,
    ["character-display-name"] = 1,
}
-- Every Core method the Forever files call, by Core module. Startup refuses
-- an incomplete Core before any save write instead of failing mid-render.
local requiredMethods = {
    AccountView = { "RegisterPage", "NotifyPageChanged", "Toggle", "GetScrollSurfaceWidth",
        "FitRepeatedColumnWidth", "GetColumnPage", "UpdateColumnPager" },
    UITheme = { "CreateBusinessTabs", "CreateAdaptiveChoice", "CreateInput", "CreateCheckbox", "CreateButton",
        "CreateText", "CreateScrollFrame", "CreateMatrixHeader", "SetMatrixHeader", "SetCharacterHeader",
        "GetCharacterHeaderHeight", "GetCharacterMatrixColumnWidth", "GetCharacterNameColor", "GetDataRowColor",
        "CreateCurrentCharacterOutline", "UpdateCurrentCharacterColumnOutline", "ApplyDataColumnTints",
        "ApplyPixelBackdrop", "ApplyPixelRule", "ApplyTextStyle", "MeasureText", "BindTooltip", "ClearTooltip" },
    Characters = { "GetCurrentID", "DisplayName" },
    DataDomains = { "Get" },
    CharacterCleanup = { "RegisterOwner" },
    Entry = { "RegisterBusinessEntry" },
    Events = { "Register" },
    Locale = { "Register", "Get" },
}

local function HasMethods(object, names)
    if type(object) ~= "table" then return false end
    for _, method in ipairs(names) do
        if type(object[method]) ~= "function" then return false end
    end
    return true
end

local function CheckCore(core)
    if not (core and core.IsInitialized and core:IsInitialized() and core.CheckAPIVersion
        and core:CheckAPIVersion(Addon.REQUIRED_CORE_API) and core.HasCapability
        and type(core.RegisterAddon) == "function") then return false end
    for capability, version in pairs(capabilities) do
        if not core:HasCapability(capability, version) then return false end
    end
    for module, methods in pairs(requiredMethods) do
        if not HasMethods(core[module], methods) then return false end
    end
    return true
end

local function Initialize()
    local core = _G.YiboCore
    if not CheckCore(core) then Addon.StartupMessage("incompatible"); return end
    Addon.core = core
    Addon.RegisterLocale(core)
    local store = _G.YiboLegacyForeverDB
    if store == nil then store = { schema = 1, characters = {} } end
    if type(store) ~= "table" or store.schema ~= 1 or type(store.characters) ~= "table" then
        return nil, Addon.Text("badStore")
    end
    Addon.db = store

    local registered, err = core:RegisterAddon(name, { version = Addon.VERSION, requiredAPI = Addon.REQUIRED_CORE_API })
    if not registered then return nil, err end
    registered, err = core.CharacterCleanup:RegisterOwner(name, {
        Inspect = function(character)
            return { hasData = store.characters[character.id] ~= nil, label = Addon.Text("title") }
        end,
        Delete = function(character)
            store.characters[character.id] = nil
            return true
        end,
    })
    if not registered then return nil, err end
    registered, err = Addon.RegisterPage(name)
    if not registered then return nil, err end
    _G.YiboLegacyForeverDB = store
    core.Events:Register("DATA_DOMAIN_UPDATED", Addon, function(_, payload)
        if payload.domainID == "professions" then
            Addon.Invalidate()
            core.AccountView:NotifyPageChanged(Addon.pageID)
        end
    end)
    SLASH_YIBOLEGACY1 = "/ylc"
    SlashCmdList.YIBOLEGACY = function() core.AccountView:Toggle(Addon.pageID) end
    return true
end

-- Event-driven capture. Account events (achievement earned, criteria
-- changes) need the full catalog read; level and trait changes only the
-- character layer. Events are merged: the first one schedules a run DELAY
-- seconds later, later ones push it back (CRITERIA_UPDATE fires 6-27 times
-- at login), and MAX_WAIT bounds the postponement. One run serves every
-- event of the burst. In combat the run waits for PLAYER_REGEN_ENABLED.
local Capture = { DELAY = 1.5, MAX_WAIT = 6, RETRY = { 2, 5, 10 } }
Addon.CaptureQueue = Capture
local accountEvents = { ACHIEVEMENT_EARNED = true, CRITERIA_UPDATE = true, PLAYER_ENTERING_WORLD = true }
local characterEvents = { PLAYER_LEVEL_UP = true, TRAIT_CONFIG_UPDATED = true }

local function Now() return GetTime and GetTime() or 0 end
local function After(delay, callback)
    if C_Timer and C_Timer.After then C_Timer.After(delay, callback) else callback() end
end

function Capture.Run()
    Capture.timer = nil
    local scope = Capture.scope
    if not scope then return end
    if InCombatLockdown and InCombatLockdown() then
        Capture.combat = true
        Addon.startup:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    Capture.scope, Capture.firstAt, Capture.dueAt = nil, nil, nil
    local ok
    if scope == "account" or not Addon.account then ok = Addon.Capture() else ok = Addon.CaptureCharacter() end
    if ok then
        Capture.retries = 0
        Addon.refreshFailed = nil
        Addon.core.AccountView:NotifyPageChanged(Addon.pageID)
    elseif (Capture.retries or 0) < #Capture.RETRY then
        -- Achievement data is often not ready on the first read: back off
        -- and try again a few times, keeping whatever was stored.
        Capture.retries = (Capture.retries or 0) + 1
        Capture.Request(scope, Capture.RETRY[Capture.retries], true)
    end
end

local function Tick()
    local now = Now()
    if Capture.dueAt and now < Capture.dueAt and now - Capture.firstAt < Capture.MAX_WAIT then
        Capture.timer = true
        After(math.min(Capture.dueAt, Capture.firstAt + Capture.MAX_WAIT) - now, Tick)
        return
    end
    Capture.Run()
end

function Capture.Request(scope, delay, retry)
    if not retry then Capture.retries = 0 end
    if Capture.scope ~= "account" then Capture.scope = scope end
    local now = Now()
    Capture.firstAt = Capture.firstAt or now
    Capture.dueAt = now + (delay or Capture.DELAY)
    if Capture.timer or Capture.combat then return end
    Capture.timer = true
    After(delay or Capture.DELAY, Tick)
end

-- Logout: character layer only, synchronously. Reads that are unavailable
-- while the client tears down keep the stored values (CaptureCharacter never
-- writes an empty read), and nothing here may raise.
local function CaptureAtLogout()
    if Addon.db then pcall(Addon.CaptureCharacter) end
end

if Addon.startup then return end
local frame = CreateFrame("Frame")
Addon.startup = frame
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        local ok, err = Initialize()
        if ok then
            for _, name in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "TRAIT_CONFIG_UPDATED",
                "ACHIEVEMENT_EARNED", "CRITERIA_UPDATE", "PLAYER_LOGOUT" }) do
                self:RegisterEvent(name)
            end
        elseif err and DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage(Addon.Text("startFailed", tostring(err)))
        end
    elseif event == "PLAYER_LOGOUT" then
        CaptureAtLogout()
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent(event)
        Capture.combat = nil
        Capture.Run()
    else
        -- Only the first entering-world of the session needs a capture;
        -- zoning and instance changes do not change Legacy data.
        if event == "PLAYER_ENTERING_WORLD" then self:UnregisterEvent(event) end
        Capture.Request(accountEvents[event] and "account" or (characterEvents[event] and "character") or "account")
    end
end)
