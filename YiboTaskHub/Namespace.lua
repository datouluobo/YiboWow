local ADDON_NAME, Addon = ...
Addon = Addon or {}
_G.YiboTaskHub = Addon
Addon.NAME = ADDON_NAME or "YiboTaskHub"
Addon.VERSION = "1.1.1"
Addon.REQUIRED_CORE_API = 16
-- Every Core capability the 1.0 runtime calls. Checked before any saved data
-- is created; a missing one stops initialization with an upgrade message.
Addon.REQUIRED_CAPABILITIES = {
    localization = 1,
    ["account-view"] = 2,
    ["settings-workbench"] = 2,
    ["business-providers"] = 1,
    ["business-services"] = 1,
    ["floating-display"] = 1,
    ["business-item-actions"] = 5,
}

-- Startup text is shown before (or without) the Core language service: on a
-- wrong client or an outdated Core it must not depend on Core.Locale.
local STARTUP_TEXT = {
    en = {
        WRONG_CLIENT = "This YiboTaskHub package does not match the running client. Action Hub stopped without changing saved data.",
        CORE_REQUIRED = "Action Hub 1.0 requires YiboCore API 16 with business-providers:1, floating-display:1 and business-item-actions:5. Please upgrade YiboCore. Action Hub stopped.",
        CORE_NOT_READY = "YiboCore did not finish initializing. Action Hub stopped.",
    },
    zh = {
        WRONG_CLIENT = "此 YiboTaskHub 安装包与当前客户端不符。行动中心已停止，未改动存档。",
        CORE_REQUIRED = "行动中心 1.0 需要 YiboCore API 16（business-providers:1、floating-display:1、business-item-actions:5）。请升级 YiboCore。行动中心已停止。",
        CORE_NOT_READY = "YiboCore 未完成初始化。行动中心已停止。",
    },
}
function Addon:GetStartupText(key)
    local locale = GetLocale and GetLocale() or "enUS"
    local language = (locale == "zhCN" or locale == "zhTW") and "zh" or "en"
    return STARTUP_TEXT[language][key] or STARTUP_TEXT.en[key] or tostring(key)
end
function Addon:PrintStartupMessage(key)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff20e070[Yibo]|r " .. self:GetStartupText(key)) end
end

function Addon:T(key, ...)
    local core = self.Core or _G.YiboCore
    return core.Locale:Get(self.NAME, key, ...)
end
function Addon:Print(message)
    if not DEFAULT_CHAT_FRAME then return end
    local prefix = "Action Hub: "
    local core = self.Core
    if core and core.Locale and type(core.Locale.Get) == "function" then prefix = self:T("CHAT.PREFIX") end
    DEFAULT_CHAT_FRAME:AddMessage("|cff20e070[Yibo]|r " .. prefix .. tostring(message))
end

-- Injectable clocks and timer. Specs replace them with SetClock; the runtime
-- never reads GetTime/GetServerTime/C_Timer directly.
--   time()      monotonic seconds (coalescing, throttling)
--   server()    server epoch seconds (persisted timestamps, resets)
--   after(d,f)  one-shot timer
--   profile()   high resolution milliseconds (evaluation budget)
local clock = {}
function Addon:SetClock(options)
    options = options or {}
    clock.time, clock.server, clock.after, clock.profile = options.time, options.server, options.after, options.profile
end
function Addon:GetTime()
    if clock.time then return clock.time() end
    return GetTime and GetTime() or os.time()
end
function Addon:Now()
    if clock.server then return clock.server() end
    return (GetServerTime and GetServerTime()) or time()
end
function Addon:After(delay, callback)
    if clock.after then return clock.after(delay, callback) end
    if C_Timer and C_Timer.After then return C_Timer.After(delay, callback) end
    callback()
end
function Addon:Profile()
    if clock.profile then return clock.profile() end
    if debugprofilestop then return debugprofilestop() end
    return self:GetTime() * 1000
end

-- Hooks for surfaces that are not part of this slice (hub panel, feed,
-- notifications). Each is optional; missing hooks fall back to chat text.
Addon.Hooks = Addon.Hooks or {}
