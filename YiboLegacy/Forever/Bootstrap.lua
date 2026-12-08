local name, Addon = ...
Addon.VERSION = "0.1.6"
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
local viewMethods = { "RegisterPage", "NotifyPageChanged", "Toggle", "GetScrollSurfaceWidth",
    "FitRepeatedColumnWidth", "GetColumnPage", "UpdateColumnPager" }
local themeMethods = { "CreateBusinessTabs", "CreateAdaptiveChoice", "CreateInput", "CreateCheckbox", "CreateMatrixHeader",
    "SetMatrixHeader", "SetCharacterHeader", "UpdateCurrentCharacterColumnOutline",
    "ApplyDataColumnTints", "BindTooltip", "ClearTooltip" }

local function HasMethods(object, names)
    if type(object) ~= "table" then return false end
    for _, method in ipairs(names) do
        if type(object[method]) ~= "function" then return false end
    end
    return true
end

local function CheckCore(core)
    if not (core and core.IsInitialized and core:IsInitialized() and core.CheckAPIVersion
        and core:CheckAPIVersion(Addon.REQUIRED_CORE_API) and core.HasCapability) then return false end
    for capability, version in pairs(capabilities) do
        if not core:HasCapability(capability, version) then return false end
    end
    return HasMethods(core.UITheme, themeMethods) and HasMethods(core.AccountView, viewMethods)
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
        if payload.domainID == "professions" then core.AccountView:NotifyPageChanged(Addon.pageID) end
    end)
    SLASH_YIBOLEGACY1 = "/ylc"
    SlashCmdList.YIBOLEGACY = function() core.AccountView:Toggle(Addon.pageID) end
    return true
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
            self:RegisterEvent("PLAYER_ENTERING_WORLD")
        elseif err and DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage(Addon.Text("startFailed", tostring(err)))
        end
    elseif Addon.Capture() then
        self:UnregisterEvent(event)
        Addon.core.AccountView:NotifyPageChanged(Addon.pageID)
    end
end)
