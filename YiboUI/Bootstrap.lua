local ADDON_NAME, Addon = ...
Addon = Addon or {}
_G.YiboUI = Addon
Addon.NAME = ADDON_NAME or "YiboUI"
Addon.VERSION = "0.1.2"
Addon.REQUIRED_CORE_API = 16
-- Every Core capability this addon calls. Checked before the store is opened.
Addon.REQUIRED_CAPABILITIES = {
    localization = 1,
    ["settings-workbench"] = 2,
}

-- Startup diagnostics run before (or without) the Core language service, so
-- they cannot use Core.Locale; everything else goes through Addon:T.
local STARTUP_TEXT = {
    en = {
        WRONG_CLIENT = "This YiboUI package does not match the running client. Yibo UI stopped without changing saved data.",
        CORE_REQUIRED = "Yibo UI requires YiboCore API 16 with localization:1 and settings-workbench:2. Please upgrade YiboCore. Yibo UI stopped.",
    },
    zh = {
        WRONG_CLIENT = "此 YiboUI 安装包与当前客户端不符。Yibo UI 已停止，未改动存档。",
        CORE_REQUIRED = "Yibo UI 需要 YiboCore API 16（localization:1、settings-workbench:2）。请升级 YiboCore。Yibo UI 已停止。",
    },
}

function Addon:PrintStartupMessage(key)
    local locale = GetLocale and GetLocale() or "enUS"
    local language = (locale == "zhCN" or locale == "zhTW") and "zh" or "en"
    local text = STARTUP_TEXT[language][key] or STARTUP_TEXT.en[key] or tostring(key)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff20e070[Yibo]|r " .. text) end
end

function Addon:T(key, ...)
    return self.Core.Locale:Get(self.NAME, key, ...)
end

function Addon:Print(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(self:T("CHAT.PREFIX") .. tostring(message)) end
end

-- Addon-loaded check shared by the adapters. Forever has C_AddOns; the
-- global fallback keeps the check from erroring on a client without it.
function Addon.IsAddOnLoaded(name)
    local api = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    return api ~= nil and api(name) and true or false
end

function Addon.GetAddOnVersion(name)
    local api = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
    return api and api(name, "Version") or nil
end
