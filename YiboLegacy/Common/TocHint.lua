local messages = {
    zh = "|cff20e070[Yibo]|r 传承助手：未选择适用的目标 TOC，请安装匹配客户端的插件包。",
    en = "|cff20e070[Yibo]|r Legacy: No supported target TOC was selected. Install the matching client package.",
}
local locale = GetLocale()
if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage(messages[(locale == "zhCN" or locale == "zhTW") and "zh" or "en"])
end
