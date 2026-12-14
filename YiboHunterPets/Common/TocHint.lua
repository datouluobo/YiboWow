local messages = {
    zh = "|cff20e070[Yibo]|r 猎宠图志：未选择适用的目标 TOC，请安装匹配客户端的插件包。",
    en = "|cff20e070[Yibo]|r Hunter Pet Almanac: No supported target TOC was selected. Install the matching client package.",
}
local locale = GetLocale and GetLocale() or "enUS"
local language = (locale == "zhCN" or locale == "zhTW") and "zh" or "en"
if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(messages[language]) end
