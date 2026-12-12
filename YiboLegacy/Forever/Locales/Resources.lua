local name, Addon = ...
local zh = {
    title = "传承助手", challenges = "挑战", points = "配点", rewards = "奖励",
    unavailable = "传承数据暂不可用", refresh = "刷新", pending = "待获点", all = "全部",
    unavailableDetail = "暂时无法打开原生挑战。", search = "搜索挑战或地区", allCategories = "全部",
    class = "职业", profession = "专业", adventure = "冒险", dungeon = "地下城", raid = "团本", pvp = "PvP", other = "其他",
    subTab = "%s %d/%d", empty = "暂无符合条件的挑战", characters = "角色",
    today = "今天 %s", yesterday = "昨天 %s", lastSeen = "采集于 %s",
    progress = "%d / %d", pointCount = "%d 点", pointsLeft = "还差 %d 点",
    placesLeft = "还差 %d 处", levelLeft = "还差 %d 级", skillLeft = "还差 %d 点技能",
    listSeparator = "、", dotSeparator = " · ",
    -- Cell states
    state_earned = "已获点", state_pending = "待获点", state_done = "已达成", state_unscanned = "未采集",
    state_unlearned = "未学习", state_na = "—", state_notOpen = "未开放", state_unconfirmed = "进度待确认",
    state_noCharacter = "无角色", state_explored = "账号已探索", state_unexplored = "账号未探索",
    state_conditionDone = "账号已完成", state_conditionOpen = "账号未完成", state_reached = "已达门槛",
    state_collected = "已收藏", state_claimAt = "待领取 · 棘齿城", state_locked = "未解锁",
    -- Header and toolbar
    pageSummary = "账号 %d / %d 点 · 每角色上限 %d · %s",
    pageSummaryShort = "%d/%d 点 · 下一奖励 %d", pageSummaryShortDone = "%d/%d 点 · 奖励已全部达成",
    treeEmpty = "未加点", rewardMeta = "%d 点 · %s",
    onlyCurrent = "仅看当前角色", noCharacters = "暂无已采集的角色",
    spentOfCap = "%d/%d", usedAvailable = "已用 %d · 可用 %d", currentName = "%s · 当前",
    -- Challenge views
    colChallenge = "传承挑战", colCharacters = "本账号角色", colClass = "职业",
    colProfession = "专业", colTiers = "账号档位", colRegion = "地区", colDungeon = "地下城 / 条件",
    colRaid = "团队副本 / 首领", colCondition = "账号条件", colPvp = "PvP 挑战", colReading = "原生读数",
    bandPending = "%s · 待获 %d", bandClosed = "%s · 待获 %d · 12月10日开放", viewCategory = "查看%s分类",
    moreInCategory = "另有 %d 项 · 查看%s ›", earnedSuffix = "%s · 已获点",
    accountCriteria = "账号条件 %d/%d", legendNearest = "琥珀色标记 = 同一挑战中最接近完成的角色",
    clickOpen = "点击查看原生挑战详情",
    milestone = "达到 %d 级", characterLevel = "%s Lv%d", moreCharacters = "%s +%d", characterUnscanned = "%s · 未采集",
    classFooter = "职业等级来自各角色自身的最近采集 · 无角色的职业可新建角色推进",
    nextTier = "下一档 %d",
    prof2937 = "炼金术", prof2938 = "锻造", prof2940 = "附魔", prof2941 = "工程学", prof2945 = "制皮", prof2948 = "裁缝",
    professionFooter = "账号档位对所有角色生效 · 角色技能显示最近采集结果",
    explorerBand = "%s · 按地区对比 · %s", regionLabel = "%s · %d 处", otherAdventure = "其他冒险挑战",
    explorationDetail = "%s · %s", explorationRemaining = "已探索 %d/%d · 剩余 %d 处",
    explorationComplete = "已探索 %d/%d · 已完成", explorationDate = "账号完成于 %04d-%02d-%02d",
    expand = "点击查看地区详情", collapse = "点击收起",
    adventureFooter = "琥珀色表示该地区进度领先的未完成角色",
    checklistBand = "%s · %s · 账号条件 %d/%d", checklistBandShort = "%s · %s",
    dungeonFooter = "条件为账号读数；由哪个角色完成尚待实机核对，因此本页不分角色列",
    raidNotice = "首批团队副本将于 12月10日 开放 · 当前不可推进",
    raidFooterClosed = "开放后再核对首领条件是否按角色记录", raidFooter = "条件为账号读数；角色归属待实机核对",
    pvpRank = "荣誉军衔", pvpReputation = "战场阵营崇拜", pvpSeason = "荣誉之地赛季",
    pvpFooter = "原生读数为当前登录角色的条件值；由哪个角色完成尚待实机核对，因此本页不分角色列",
    -- Traits
    traitsHeader = "传承树", traitsSummary = "已用 / 可用", traitsScanned = "采集时间", loginToScan = "登录该角色后采集",
    professions = "专业", progression = "充裕", node = "节点 %d", nodeRank = "%s %d级", nodeRankMax = "%s %d/%d",
    locked = "获得首个传承点后可打开传承树", traitsFooter = "仅显示已提交的配点 · 加点、退点在游戏原生传承面板中完成",
    -- Rewards
    colReward = "奖励", colThreshold = "门槛", colStatus = "状态", colClaim = "领取",
    nextReward = "下一奖励还差 %d 点", allRewardsReached = "全部奖励已达门槛",
    rewardFooter = "奖励按账号累计获点解锁，到棘齿城旅店领取 · 与每个角色 %d 点配点上限分开计算",
    -- Hover
    colCharacter = "角色", colTraits = "配点", colClosest = "最接近的挑战",
    hoverTraits = "%d/%d · 可用 %d", closest = "%s · %s", countPair = "%s %d",
    hoverTitle = "账号 %d / %d 点", hoverTitleNext = "账号 %d / %d 点 · 下一奖励还差 %d 点",
    pendingLine = "待获点：%s", nonePending = "全部挑战已获点", hoverHint = "左键打开传承助手",
    -- Startup
    badStore = "存档格式不受支持。", startFailed = "传承助手初始化失败：%s",
    incompatible = "请升级 YiboCore 后使用传承助手。", wrongTarget = "请安装适用于当前客户端的传承助手。",
}
local en = {
    title = "Legacy", challenges = "Challenges", points = "Traits", rewards = "Rewards",
    unavailable = "Legacy data is unavailable", refresh = "Refresh", pending = "Remaining", all = "All",
    unavailableDetail = "The native challenge could not be opened.", search = "Search challenges or regions", allCategories = "All",
    class = "Class", profession = "Professions", adventure = "Adventure", dungeon = "Dungeons", raid = "Raids", pvp = "PvP", other = "Other",
    subTab = "%s %d/%d", empty = "No matching challenges", characters = "Characters",
    today = "Today %s", yesterday = "Yesterday %s", lastSeen = "Scanned %s",
    progress = "%d / %d", pointCount = "%d pts", pointsLeft = "%d pts to go",
    placesLeft = "%d places left", levelLeft = "%d levels left", skillLeft = "%d skill left",
    listSeparator = ", ", dotSeparator = " · ",
    state_earned = "Earned", state_pending = "Not yet earned", state_done = "Reached", state_unscanned = "Not scanned",
    state_unlearned = "Not learned", state_na = "—", state_notOpen = "Not open", state_unconfirmed = "Unconfirmed",
    state_noCharacter = "No character", state_explored = "Account explored", state_unexplored = "Not explored",
    state_conditionDone = "Account done", state_conditionOpen = "Account open", state_reached = "Reached",
    state_collected = "Collected", state_claimAt = "Claim · Ratchet", state_locked = "Locked",
    pageSummary = "Account %d / %d points · %d per character · %s",
    pageSummaryShort = "%d/%d pts · next reward %d", pageSummaryShortDone = "%d/%d pts · all rewards reached",
    treeEmpty = "No points", rewardMeta = "%d pts · %s",
    onlyCurrent = "Current character only", noCharacters = "No scanned characters",
    spentOfCap = "%d/%d", usedAvailable = "%d spent · %d available", currentName = "%s · Current",
    colChallenge = "Legacy challenge", colCharacters = "Characters", colClass = "Class",
    colProfession = "Profession", colTiers = "Account tiers", colRegion = "Region", colDungeon = "Dungeon / criterion",
    colRaid = "Raid / boss", colCondition = "Account criterion", colPvp = "PvP challenge", colReading = "Native reading",
    bandPending = "%s · %d remaining", bandClosed = "%s · %d remaining · opens Dec 10", viewCategory = "Open %s",
    moreInCategory = "%d more · open %s ›", earnedSuffix = "%s · earned",
    accountCriteria = "Account criteria %d/%d", legendNearest = "Amber marker = closest character on that challenge",
    clickOpen = "Click to open the native challenge",
    milestone = "Level %d", characterLevel = "%s Lv%d", moreCharacters = "%s +%d", characterUnscanned = "%s · not scanned",
    classFooter = "Levels come from each character's latest scan · classes without a character need a new one",
    nextTier = "Next %d",
    prof2937 = "Alchemy", prof2938 = "Blacksmithing", prof2940 = "Enchanting", prof2941 = "Engineering", prof2945 = "Leatherworking", prof2948 = "Tailoring",
    professionFooter = "Earned tiers apply to every character · skills reflect the latest scan",
    explorerBand = "%s · by region · %s", regionLabel = "%s · %d places", otherAdventure = "Other adventure challenges",
    explorationDetail = "%s · %s", explorationRemaining = "Explored %d/%d · %d places left",
    explorationComplete = "Explored %d/%d · Complete", explorationDate = "Account completed on %04d-%02d-%02d",
    expand = "Click for region details", collapse = "Click to collapse",
    adventureFooter = "Amber shows the closest unfinished characters in each region",
    checklistBand = "%s · %s · account criteria %d/%d", checklistBandShort = "%s · %s",
    dungeonFooter = "Criteria are account readings; which character completed them is unconfirmed, so this page has no character columns",
    raidNotice = "The first raids open on December 10 · not available yet",
    raidFooterClosed = "Per-character boss attribution will be checked after opening", raidFooter = "Criteria are account readings; per-character attribution is unconfirmed",
    pvpRank = "Honor rank", pvpReputation = "Battleground exalted", pvpSeason = "Honor Field season",
    pvpFooter = "Native readings belong to the logged-in character; attribution is unconfirmed, so this page has no character columns",
    traitsHeader = "Legacy trees", traitsSummary = "Spent / available", traitsScanned = "Scanned", loginToScan = "Log in to scan",
    professions = "Professions", progression = "Progression", node = "Node %d", nodeRank = "%s rank %d", nodeRankMax = "%s %d/%d",
    locked = "Earn your first Legacy Point to unlock the trait trees", traitsFooter = "Committed traits only · spend and refund in the native Legacy panel",
    colReward = "Reward", colThreshold = "Threshold", colStatus = "Status", colClaim = "Claim",
    nextReward = "next reward in %d", allRewardsReached = "all rewards reached",
    rewardFooter = "Rewards unlock from account points and are claimed in Ratchet · separate from the %d-point character cap",
    colCharacter = "Character", colTraits = "Traits", colClosest = "Closest challenge",
    hoverTraits = "%d/%d · %d available", closest = "%s · %s", countPair = "%s %d",
    hoverTitle = "Account %d / %d points", hoverTitleNext = "Account %d / %d points · next reward in %d",
    pendingLine = "Remaining: %s", nonePending = "Every challenge is earned", hoverHint = "Left-click to open Legacy",
    badStore = "Unsupported save data format.", startFailed = "Legacy could not initialize: %s",
    incompatible = "Update YiboCore to use Legacy.", wrongTarget = "Install the Legacy package for this client.",
}

function Addon.RegisterLocale(core)
    core.Locale:Register(name, "zh", zh)
    core.Locale:Register(name, "en", en)
end

function Addon.Text(key, ...)
    return Addon.core.Locale:Get(name, key, ...)
end

function Addon.StartupMessage(key)
    local locale = GetLocale()
    local messages = (locale == "zhCN" or locale == "zhTW") and zh or en
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(messages[key]) end
end
