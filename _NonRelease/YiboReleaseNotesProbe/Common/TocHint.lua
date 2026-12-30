local messages = {
    zh = "|cff20e070[Yibo]|r 开发更新说明：未选择适用的目标 TOC，请安装匹配客户端的插件包。",
    en = "|cff20e070[Yibo]|r Development Release Notes: No supported target TOC was selected. Install the matching client package.",
}
local locale = GetLocale and GetLocale() or "enUS"
local language = (locale == "zhCN" or locale == "zhTW") and "zh" or "en"
if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(messages[language]) end
