local _, P = ...
local en = {
    ready = "Ready: /ytmm api, scan, class [ID], cat ID, item ID|link, bags, quest, verify, report. Read-only; reload or log out to save.",
    help = "/ytmm api (function/event/enum inventory); scan (counts, sets, filters); class [ID] (account-level algorithm per category, one per frame); cat ID; item ID|link; bags (incl. trade/refund timers); quest; verify; report. Loot, collection chat lines and SOURCE_ADDED/REMOVED are logged automatically.",
    sampled = "Saved sample %d (%s): %d rows. /ytmm report to copy the summary.",
    unavailable = "Sampling stopped: not the Mists client or unknown saved-data schema. Existing data is preserved.",
    not_ready = "Enter the game world before sampling.",
    invalid = "Use a positive integer ID or an item link.",
    no_quest = "Open a quest detail or quest-complete window first.",
    no_pending = "No turned-in quest to verify. Open the quest-complete window, turn the quest in, then try again.",
    no_sample = "No sample has been captured in this client yet.",
    title = "Yibo Mists transmog evidence - select all / copy",
    close = "Close",
    report_error = "Report could not be displayed: %s",
    class_start = "Class scan started: %d categories, one per frame. Wait for the saved-sample message.",
    class_busy = "A class scan is already running.",
    missing_core = "Required transmog API missing: %s. Run /ytmm api and send the report.",
}
local zh = {
    ready = "已就绪：/ytmm api、scan、class [分类ID]、cat 分类ID、item 物品ID或链接、bags、quest、verify、report。只读；重载或退出后落盘。",
    help = "/ytmm api（函数／事件／枚举清单）；scan（计数、套装、筛选）；class [分类ID]（逐分类账号级算法，每帧一个）；cat 分类ID；item 物品ID或链接；bags（含交易／退货时限）；quest；verify；report。拾取、入藏系统提示和 SOURCE_ADDED/REMOVED 自动记录。",
    sampled = "已保存样本 %d（%s）：%d 行。/ytmm report 复制摘要。",
    unavailable = "已停止采样：不是 Mists 客户端或存档结构未知。已有数据保持原样。",
    not_ready = "请进入游戏世界后再采样。",
    invalid = "请输入正整数ID或物品链接。",
    no_quest = "请先打开任务详情或任务交付窗口。",
    no_pending = "没有可核对的已交付任务。请先打开任务交付窗口并交付，再重试。",
    no_sample = "当前客户端尚无采样。",
    title = "Yibo Mists 幻化取证 - 全选后复制",
    close = "关闭",
    report_error = "无法显示报告：%s",
    class_start = "职业对照扫描开始：共 %d 个分类，每帧一个。请等待“已保存样本”提示。",
    class_busy = "职业对照扫描正在进行。",
    missing_core = "缺少必需的幻化接口：%s。请执行 /ytmm api 并发送报告。",
}
-- Independent non-release probe; it neither requires Core nor saves a language preference.
local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
P.text = (locale == "zhCN" or locale == "zhTW") and zh or en
