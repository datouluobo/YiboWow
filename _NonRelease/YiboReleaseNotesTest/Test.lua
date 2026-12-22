-- Non-release test helper for player release notes (Docs/玩家更新说明规范.md, 2026-12-19).
-- Loads generated data for YiboCore and YiboTaskHub from source so the popup can be
-- tested in game without building packages. Never shipped; remove the client link after testing.
--
--   /ybrn            show status (target, seen versions, last error)
--   /ybrn reset      forget seen versions of YiboCore and YiboTaskHub; /reload then shows the popup
--   /ybrn older      pretend the previous versions were seen; /reload then shows only the newest version
--   /ybrn older2     pretend two versions back were seen; /reload then shows both versions
--   /ybrn show       open the popup now with everything bundled (ignores seen state)
local Probe = CreateFrame("Frame")

local function Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff20e070[Yibo 更新说明测试]|r " .. tostring(text))
end

local function Notes()
    local core = _G.YiboCore
    return core and core._private and core._private.ReleaseNotes, core
end

local PREVIOUS = {
    Mists = { YiboCore = "1.27.0", YiboTaskHub = "1.0.0" },
    Forever = { YiboCore = "0.17.0", YiboTaskHub = "1.0.0" },
    Retail = { YiboCore = "0.14.0" },
}

local function Target(core)
    local target = core and core._private and core._private.target
    return target and target.id or "?"
end

local function Status()
    local notes, core = Notes()
    if not notes then Print("YiboCore 未加载或版本没有更新说明功能。") return end
    local store = notes:GetStore()
    local seen = store and store.seen or {}
    local data = _G.YiboReleaseNotes or {}
    Print(("目标 %s；测试数据：YiboCore=%s，YiboTaskHub=%s"):format(Target(core),
        data.YiboCore and data.YiboCore.current or "无", data.YiboTaskHub and data.YiboTaskHub.current or "无"))
    Print(("已看过：YiboCore=%s，YiboTaskHub=%s；最近错误：%s"):format(tostring(seen.YiboCore),
        tostring(seen.YiboTaskHub), tostring(notes.lastError)))
end

SLASH_YIBORELEASENOTESTEST1 = "/ybrn"
SlashCmdList.YIBORELEASENOTESTEST = function(message)
    message = (message or ""):lower():match("^%s*(.-)%s*$")
    local notes, core = Notes()
    if not notes then Print("YiboCore 未加载或版本没有更新说明功能。") return end
    local store = notes:GetStore()
    if message == "reset" then
        -- Empty records = "existing user meets the feature for the first time": current version only.
        for name in pairs(store.seen) do store.seen[name] = nil end
        Print("已清空记录（按老用户第一次用到本功能处理，只显示当前版本）。输入 /reload 后约 5 秒弹出。")
    elseif message == "older" or message == "older2" then
        -- An older seen version = normal upgrade: shows the range (seen, current].
        local previous = PREVIOUS[Target(core)] or {}
        for name, version in pairs(previous) do store.seen[name] = version end
        local older = { Mists = { YiboCore = "1.26.0", YiboTaskHub = "0.7.0" }, Forever = { YiboCore = "0.16.0", YiboTaskHub = "0.7.0" } }
        if message == "older2" then for name, version in pairs(older[Target(core)] or {}) do store.seen[name] = version end end
        Print("已设为看过旧版。输入 /reload 后约 5 秒弹出（older：只显示最新一版；older2：显示两版）。")
    elseif message == "show" then
        local popup = core.ReleaseNotesPopup
        local groups = notes.GetAllGroups and notes:GetAllGroups()
        if popup and groups and #groups > 0 then popup:Show(groups) else Print("没有可显示的内容。") end
    else
        Status()
        Print("命令：/ybrn reset｜older｜older2｜show")
    end
end

Probe:RegisterEvent("PLAYER_LOGIN")
Probe:SetScript("OnEvent", function() Status() end)
