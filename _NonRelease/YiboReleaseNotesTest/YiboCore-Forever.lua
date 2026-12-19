-- Generated from ReleaseNotes.yaml by the Yibo release packager. Do not edit.
YiboReleaseNotes = YiboReleaseNotes or {}
YiboReleaseNotes["YiboCore"] = {
    format = 1,
    target = "Forever",
    current = "0.18.0",
    releases = {
        {
            version = "0.18.0",
            date = "2026-12-20",
            added = {
                { zh = "插件更新后首次登录会弹出更新说明，也可在「帮助与信息」中回看。", en = "After an update, the first login shows what changed; reread it any time under Help & Info." },
                { zh = "展开的悬浮框悬停即显示「编辑摆放」和「收缩」按钮。", en = "Hovering an expanded floating frame now shows Edit Layout and Collapse buttons." },
            },
            improved = {
                { zh = "悬浮框右键菜单改为整洁的列表，悬停高亮更清楚。", en = "The floating frame right-click menu is now a clean list with clearer hover highlights." },
                { zh = "悬浮内容中的角色名按职业着色，商人名和地点名会突出显示。", en = "Character names in floating frames use class colours, and vendor or place names stand out." },
            },
            fixed = {
                { zh = "修复无限服中，悬浮框图标的右键菜单点击后没有反应。", en = "Fixed the floating icon's right-click menu doing nothing on WoW Forever." },
            },
        },
        {
            version = "0.17.0",
            date = "2026-12-19",
            added = {
                { zh = "新增悬浮框：把关心的数值或行动中心固定在屏幕上，可收缩为小图标。", en = "Floating frames pin values or the Action Hub on screen and can collapse to a small icon." },
                { zh = "中键、Ctrl＋左键或右上角「...」可打开项目菜单，加入行动中心或固定到屏幕。", en = "Middle-click, Ctrl-click or the \"...\" button opens an item menu to add to the Action Hub or pin it." },
                { zh = "打开商人、训练师等 NPC 时会记住其位置，供行动中心指路。", en = "NPC locations are remembered when you talk to them, so the Action Hub can point the way." },
            },
        },
    },
}
