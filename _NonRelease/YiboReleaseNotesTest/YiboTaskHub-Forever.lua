-- Generated from ReleaseNotes.yaml by the Yibo release packager. Do not edit.
YiboReleaseNotes = YiboReleaseNotes or {}
YiboReleaseNotes["YiboTaskHub"] = {
    format = 1,
    target = "Forever",
    current = "1.1.0",
    releases = {
        {
            version = "1.1.0",
            date = "2026-12-20",
            improved = {
                { zh = "中枢里其他角色按职业着色，商人名突出显示，更易读。", en = "The hub now shows other characters in class colours and highlights vendor names." },
            },
            fixed = {
                { zh = "修复「此处」一行中商人名重复显示两次。", en = "Fixed vendor names appearing twice on \"Here\" rows." },
                { zh = "修复无限服中中枢行的右键菜单点击后没有反应。", en = "Fixed the hub row right-click menu doing nothing on WoW Forever." },
                { zh = "修复设置侧栏中出现两条「行动中心」。", en = "Fixed the Action Hub appearing twice in the settings sidebar." },
            },
        },
        {
            version = "1.0.0",
            date = "2026-12-19",
            notice = { zh = "行动中心已全新重做，旧版的目标不会保留，请重新添加。", en = "The Action Hub has been rebuilt; goals from older versions are not kept, please add them again." },
            added = {
                { zh = "在声望、配方、首领等项目上中键即可加入行动中心，通常一步完成。", en = "Middle-click a reputation, recipe or boss to add it to the Action Hub, usually in one step." },
                { zh = "中枢按「此处」「当前角色」「其他角色」提示现在能做的事。", en = "The hub lists what you can do now under Here, Current Character and Other Characters." },
                { zh = "账号窗口新增行动中心页，按最值得登录的顺序列出各角色。", en = "A new Action Hub page in the account window ranks characters by what is worth logging in for." },
                { zh = "可为需求写备忘，并可指定角色。", en = "You can add notes to needs and assign them to a character." },
            },
        },
    },
}
