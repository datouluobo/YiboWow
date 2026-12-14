-- Missing-target hint (Docs/多版本目标与发行标识规范.md §2.2). Loaded only by the
-- source default TOC before Core or any language service exists.
local messages = {
    zh = "|cff20e070[Yibo]|r YiboQuestBlocker：未选择适用的目标 TOC，请安装匹配客户端的插件包。",
    en = "|cff20e070[Yibo]|r Quest Blocker: No supported target TOC was selected. Install the matching client package.",
}
local locale = GetLocale and GetLocale() or "enUS"
local language = (locale == "zhCN" or locale == "zhTW") and "zh" or "en"
if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(messages[language]) end
