
## Forever 0.4.0（2027-01-01，待发布）

- DEV-041：复用账号 collection v1。按阵营保留最后可信采集及时间，移除未收时限和快照唤醒；图鉴、提示、统计共用合并结果，`/ymt unknown` 分列覆盖和最后采集时间。
- 139 个目录身份，模型异步加载与图标回退，补全三名科多兽商人中文名。采集和验收范围见[实施记录](Docs/无限服全量坐骑图鉴与联动方案.md)。

- DEV-041：点击图鉴搜索框 × 立即按保留的筛选条件恢复网格和命中摘要，回到顶部；与手动删空共用一次刷新。

- 入口左键打开图鉴、右键设置，保留原通道选择。新增双页签、悬浮组合筛选、模型开关、详情与全目录统计反查，原生轻入口与声望样本待实机。

## Mists 1.1.1 / Forever 0.3.3（2026-12-26，未发布）

- 设置入口声明 `supportsBroker`（`settings-entry:3`，已在 :4 门槛内）；Core 提供 `settings-entry:5` 时再声明 `supportsMinimap`。「页面与入口」的坐骑图鉴行出现 Broker 与小地图勾选，均默认关闭；左键仍打开设置页。CoreRegistrationSpec 增加通道检查。

## Forever: 0.3.2（2026-12-26）

缩短棕马等坐骑的商人提示，减少换行。 本轮实测通过，发行记录见无限服台账。

## Forever 0.3.1（2026-12-25，开发中）

- 2026-12-25 无限端合并商人的地点数量缩为 +N，来源行不拆行。

- B-006 来源提示：生成器新增手维护中文名表 `_NonRelease/Data/forever-names-zhCN.json`（NPC／任务／副本，证据来自本机 WDB 缓存与 Wowhead 中文库），缺名直接让生成失败；4 个无限服新 NPC、3 个新任务查不到中文，登记为 pending，仍显示英文。
- 暴风城马的主来源改为艾尔文森林凯蒂·亨特（`preferredVendorNpcByReputation`，用户 2026-12-25 决定显示主城 NPC）；大陆节点标 `role = "continent"`，提示里省略。
- 新增 `NS.Target.compactSources`（仅 Forever）：同类型、同条件的商人合成一行「等 N 处」，按玩家阵营隐藏对面商人，条件与费用合成一行，最多 2 个来源，其余写「另有 N 个来源」。全目录最多 2 行来源（原来棕马 8 行）。Mists 不受影响。
- 目录 `forever-0.3.0`；ForeverSpec 251 项（新增 14 项）、Mists 冒烟与 Core 注册回归通过。

## Mists 1.1.0 / Forever 0.3.0（开发中）

- 两端统一名称、来源、费用及收藏状态开关，收藏面板也显示提示；旧收藏设置保留。
- 两端改为依赖 YiboCore API 15，缺少或禁用 Core 时插件不加载；客户端验收待完成。

## Forever 0.2.0

- 补充鬼灵熊的传承奖励来源。提示只显示获取途径，条目证据保留在目录。
- Added the Spectral Bear's Legacy reward source. Tooltips display acquisition details, while evidence stays in the catalog.

## Forever 0.1.2

- 新增无限服坐骑来源，区分社区资料和国服礼包。商人来源保留已知地点、阵营及声望信息。
- Added Forever mount sources with community attribution and China region bundle entries. Vendor records retain available location, faction and reputation details.

## Forever 0.1.1 — 无限服开发版（2026-12-13）

- 鼠标悬停他人坐骑时，先显示一行「坐骑：<名称>」（名称取自原生坐骑收藏），再显示收藏状态；链接与法术提示本身已有名称，不重复。 / Hovering another player's mount now adds a "Mount: <name>" line (native journal name) before the status; link and spell tooltips already show the name and are unchanged.
- 点击聊天中的坐骑链接打开的提示（ItemRefTooltip）现在也会显示收藏状态，每个提示只显示一次。 / Clicked mount chat links (ItemRefTooltip) now show the collection status, once per tooltip.
- 客户端自带来源文字时显示来源（原文，按换行拆分）；客户端未提供时不显示，不编造来源。坐骑收藏面板内仍不显示。 / Shows the client's own mount source text when provided (verbatim, split per line); nothing is shown when the client provides none. Still never inside the Mount Journal.
- 收藏状态行去掉「收藏状态:」前缀，只显示「已拥有」或「未拥有」。 / The status line drops the "Collection:" prefix and shows only "Collected" or "Not collected".

## 1.0.6 — 收藏状态文字精简（2026-12-13）

- 收藏状态行去掉「收藏状态:」前缀，只显示「已拥有」或「未拥有」，颜色不变；其它行为不变。 / The collection status line drops the "Collection:" prefix and shows only "Collected" or "Not collected" in the same colors; no other changes.

## Forever 0.1.0 — 无限服开发版（2026-12-12）

- 首个无限服（Forever）目标，开发版／Beta，实机验证待完成。 / First Forever target build; development/Beta, client verification pending.
- 鼠标悬停单位的坐骑光环、法术／坐骑提示和聊天链接中，根据原生坐骑收藏显示「已拥有／未拥有」；坐骑收藏面板内不重复显示，读不到时不显示。需要 YiboCore（API 13 / localization:1）。 / Shows Collected / Not collected from the native mount journal on hovered-unit mount auras, spell/mount tooltips and chat links; never inside the Mount Journal, hidden when unknown. Requires YiboCore (API 13 / localization:1).
- 来源目录暂为空：客户端没有提供可核对的来源文字，取得实证前不显示来源，也不沿用熊猫人之谜的坐骑数据。 / The source catalog is empty: the client returned no verifiable source text, so no sources are shown until verified, and no Mists catalog data is reused.
- 独立存档 `YiboMountsForeverDB`；误装到其它客户端时在写存档前停止。Mists 1.0.5 行为不变。 / Separate save `YiboMountsForeverDB`; stops before any save write on other clients. Mists 1.0.5 behavior unchanged.

## 1.0.5 — 内部目录分层（2026-12-12）

- 内部目录分层，无功能变化 / Internal multi-target layout, no functional changes.
- 源码改为 `YiboMounts_Mists.toc` 目标清单，玩家包仍只含 `YiboMounts.toc`；存档 `YiboMountsDB`／`YiboMountsDiagnostics` 不变。覆盖安装时旧版根目录 Lua 残留不再被加载，可保留也可手动删除。

## 1.0.3 — 性能优化（2026-10-30）

- 坐骑收藏状态提示使用可失效的图鉴索引，减少重复全表遍历并保留实时拥有状态。
- MoP 实机回归通过；收藏数据与提示规则保持不变。

# YiboMounts Changelog / 更新日志

## 1.0.2

### 中文

- 修正现代 Classic 增益光环的法术 ID 读取，兼容旧返回格式，恢复 PvP 赛季坐骑来源提示。
- 将冷酷角斗士的暮光幼龙来源统一为第 10 赛季。
- 离线覆盖 S1–S15 全部 15 只正式赛季坐骑；本轮实机复验仍待完成。

### English

- Fixed spell ID parsing for modern Classic buff auras while retaining support for older return formats, restoring PvP season mount source tooltips.
- Corrected the Ruthless Gladiator's Twilight Drake source to Arena Season 10.
- Offline regression checks cover all 15 supported S1–S15 reward mounts; client verification remains pending.

## 1.0.0

### 中文

- 发布坐骑来源 Tooltip、图鉴数据与收藏状态提示的 V1。
- 全面接入 YiboCore API 13 可选语言服务与统一设置工作台；Core 不可用或版本过低时，独立来源 Tooltip 继续运行。
- 修正雷霆玛瑙云端翔龙（惑龙）的坐骑名称，并补齐暗色凤凰相关来源的英文标签。

### English

- Released V1 mount source tooltips, catalog data, and collection status hints.
- Added optional YiboCore API 13 localization and shared settings workbench integration. Standalone source tooltips remain available when Core is missing or outdated.
- Corrected the Huolon mount name and English source labels for Dark Phoenix entries.

## 0.8.6

### 中文

- 接入 YiboCore 1.12.0 / API 13 语言服务与统一设置面板 API v6；Core 不可用或版本过低时仅关闭 Core 增强，独立来源 Tooltip 仍可用。
- 修正暗色凤凰的公会商人与流沙秘宝库来源英文标签，并同步更新相关坐骑的活动名称。

### English

- Integrated YiboCore 1.12.0 / API 13 localization and the API v6 settings panel. Core enhancements are disabled when Core is unavailable or outdated; independent source tooltips remain available.
- Corrected the Dark Phoenix guild vendor and Sands of Time Vault source labels, including related event names.

## 0.8.5

### 中文

- 修正坐骑日志隐藏标志对收藏状态的影响：未拥有坐骑正常显示；对立阵营限定仍避免误报。
- 支持坐骑日志以数字阵营 ID 返回阵营限定信息。
- 补充星骓对应 WLK 80 级直升礼包（388 档）的来源标注，并兼容当前客户端的坐骑法术 ID。

### English

- Corrected collection status handling for mounts hidden in the journal while retaining protection against opposing-faction false negatives.
- Added support for numeric faction IDs returned by the Mount Journal.
- Updated the Celestial Steed source label and added a runtime alias for its current client spell ID.

## 0.8.4

### 中文

- 固化完整怀旧服分支边界，恢复曾在 5.5.4 分支出现的坐骑目录项。
- 补齐本轮坐骑来源路径；已确认进入目录的坐骑只补充信息，不因来源暂缺反复增删。

## 0.8.3

### 中文

- 修复敌对阵营或坐骑日志 ID 失配时，已拥有坐骑被误报为未拥有的问题。
- 按 spellID 校验并重新解析当前坐骑日志；无法可靠判定时保持静默。

### English

- Fixed collected mounts being reported as uncollected for opposing factions or stale journal IDs.
- Validated and re-resolved current journal entries by spellID, while keeping uncertain states silent.

## 0.8.2

### 中文

- 补充“风暴乌鸦”（spellID 1298512）到运行时坐骑目录，并记录其挑战模式白金币兑换来源。
- 补全挑战模式坐骑来源：四只熊猫人凤凰、风暴乌鸦、冰霜巨龙、幽灵驭风者、魔法公鸡与白毛犀牛，并记录白金币价格。

### English

- Added Storm Crow (spellID 1298512) to the runtime mount catalog with its Challenge Mode Platinum Coin source.
- Normalized Challenge Mode sources for the four Pandaren Phoenixes, Stormcrow, Juvenile Frostwyrm, Spectral Wind Rider, Magic Rooster, and Wooly White Rhino, including Platinum Coin prices.

## 0.8.1

### 中文

- 设置页改为两个独立选项：显示已拥有、显示未拥有；移除总开关。
- 修复收藏状态设置选项无法正常切换的问题。

### English

- Replaced the collection-status master switch with two independent options: show collected and show uncollected.
- Fixed collection-status settings not toggling correctly.

## 0.8

### 中文

- 新增账号级坐骑收藏状态提示，可在 YiboCore 设置中分别控制已拥有与未拥有状态。
- 坐骑收藏面板沿用游戏原生收藏状态；玩家自身坐骑光环不重复显示收藏状态。
- 未知收藏状态保持静默，不误报为未拥有。
- 修复 Core 设置面板递归刷新、维护页按钮重叠和设置导航重复条目问题。

### English

- Added account-wide mount collection status tooltips with separate YiboCore controls for collected and uncollected mounts.
- The Mount Journal keeps its native collection state, and the player's own mount auras no longer repeat it.
- Unknown collection states remain silent instead of being reported as uncollected.
- Fixed recursive Core settings refreshes, overlapping maintenance buttons, and duplicate settings navigation entries.

## 0.7

### 中文

- 现在支持在坐骑面板中悬停坐骑，查看对应的获取来源。
- 现在支持在聊天框中悬停坐骑链接或坐骑法术链接，查看对应的获取来源。
- 坐骑面板与聊天链接复用现有坐骑图鉴数据和来源格式化逻辑。
- 未收录或未知链接保持静默，不影响原生 Tooltip 显示。
- 保留原有坐骑 Aura Tooltip 行为，并处理重复来源追加。

### English

- Mount tooltips in the Mount Journal now show the corresponding acquisition source.
- Hovering a mount link or mount spell link in chat now shows the corresponding acquisition source.
- Mount Journal and chat-link tooltips reuse the existing mount catalog and source formatting logic.
- Unknown or untracked links remain silent and do not alter the native tooltip.
- Existing mount-aura tooltip behavior is preserved, with duplicate source lines suppressed.
