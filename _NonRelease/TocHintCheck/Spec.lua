-- Offline check of every <Addon>/Common/TocHint.lua (missing-target hint).
-- Run from the workspace root:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" _NonRelease/TocHintCheck/Spec.lua
-- For each hint and each of zhCN / zhTW / enUS / frFR (plus GetLocale missing
-- and DEFAULT_CHAT_FRAME missing) it loads the file in an empty environment
-- and asserts: exactly one message, the |cff20e070[Yibo]|r prefix, the
-- right language, the shared sentence, and no global written. It also checks
-- that the default <Addon>.toc loads only the hint and no target TOC does.
-- Offline only; it is not a game-loadable probe and has no TOC.
local ADDONS = { "AltoBoss", "AutoOpen", "BeastPaths", "Builds", "Core", "Crafting", "Currency", "Legacy",
    "Mail", "Mounts", "NPCInteract", "QuestBlocker", "Reputation", "Roster", "Transmog", "Vault" }
local PREFIX = "|cff20e070[Yibo]|r "
local ZH_TAIL = "：未选择适用的目标 TOC，请安装匹配客户端的插件包。"
local EN_TAIL = ": No supported target TOC was selected. Install the matching client package."

local passed, failed = 0, 0
local function Check(condition, message)
    if condition then passed = passed + 1 else failed = failed + 1; print("FAIL " .. message) end
end

local function TocLua(path)
    local list = {}
    local file = io.open(path, "r")
    if not file then return nil end
    for line in file:lines() do
        line = line:gsub("\r", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if line ~= "" and not line:match("^#") and line:lower():match("%.lua$") then list[#list + 1] = line:gsub("\\", "/") end
    end
    file:close()
    return list
end

local function Run(path, locale, withFrame)
    local messages = {}
    local env = {}
    if locale then env.GetLocale = function() return locale end end
    if withFrame ~= false then
        env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) messages[#messages + 1] = text end }
    end
    local chunk = assert(loadfile(path))
    setfenv(chunk, setmetatable(env, { __newindex = function(t, k, v) rawset(t, k, v); t.__written = k end }))
    chunk()
    return messages, rawget(env, "__written")
end

local function Ends(text, tail) return text:sub(-#tail) == tail end

for _, short in ipairs(ADDONS) do
    local addon = "Yibo" .. short
    local path = addon .. "/Common/TocHint.lua"
    -- Load graph.
    local default = TocLua(addon .. "/" .. addon .. ".toc")
    Check(default and #default == 1 and default[1] == "Common/TocHint.lua", addon .. " default TOC loads only the hint")
    local listing = io.popen('dir /b "' .. addon .. '\\*.toc" 2>nul')
    for name in listing:lines() do
        if name ~= addon .. ".toc" then
            for _, lua in ipairs(TocLua(addon .. "/" .. name) or {}) do
                Check(lua ~= "Common/TocHint.lua", addon .. " target " .. name .. " does not load the hint")
            end
        end
    end
    listing:close()
    -- Behaviour per client language.
    for _, case in ipairs({ { "zhCN", "zh" }, { "zhTW", "zh" }, { "enUS", "en" }, { "frFR", "en" }, { nil, "en" } }) do
        local locale, language = case[1], case[2]
        local messages, written = Run(path, locale)
        local label = addon .. " " .. tostring(locale)
        Check(#messages == 1, label .. " prints exactly one message")
        local text = messages[1] or ""
        Check(text:sub(1, #PREFIX) == PREFIX, label .. " uses the [Yibo] prefix")
        Check(Ends(text, language == "zh" and ZH_TAIL or EN_TAIL), label .. " uses the " .. language .. " sentence")
        Check(written == nil, label .. " writes no global")
    end
    local messages = Run(path, "zhCN", false)
    Check(#messages == 0, addon .. " tolerates a missing DEFAULT_CHAT_FRAME")
end

print(string.format("TocHintCheck: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
