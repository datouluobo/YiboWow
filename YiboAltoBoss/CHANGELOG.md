# YiboAltoBoss 更新日志 / Changelog

## Forever 0.4.1 — 2027-01-01

- 锁定主表为空时收起表头，按提示换行后的高度计算滚动区域。

## Mists 2.11.0 · 团本周锁定联动（2026-12-27）

- DEV-032：通过 Core.Contracts 提供只读 boss.raid-evidence v1，按角色、地图、难度和首领查询，不要求创建计划。
- 仅在完整且有效的本周服务器回包后记录 lockoutsCompleteAt；旧档空列表、部分记录与异难度均不推断可打。周键或完整性改变也通知订阅者。
- 沿用已发布的 Mists 2.10.0 目标行为。仅 Mists，客户端复验待补。

## Forever 0.4.0 · 加入行动中心（未发布）

- 副本页「暴风城监狱」格可用中键（或项目菜单）→「加入行动中心」，一键添加「该角色 · 普通 · 整本，完成一次」：加入后的某一趟击杀全部 5 名首领即完成。
- 只开放首领名单已实测核实的副本（目前为暴风城监狱）；其他普通本仍显示「待实测」，不能加入。无限服副本重置周期尚未核实，所以不按周期重复，也不支持指定首领或其他难度。没有观察到进本记录的角色显示待核实，不会算作完成。
- 需要 YiboCore API16（business-item-actions:5）；Core 较旧时只停用这一功能并提示一次，插件最低要求仍为 API14。

## Mists 2.10.0 · 行动中心一键加入（CF 10417185）

- 副本格「加入行动中心」在未指定难度时默认取该列的难度，没有时取第一个可追踪难度，直接添加，不再打开补全面板；范围默认整个副本、按周期重复。无限服不变（0.3.3）。

## Mists 2.9.3 / Forever 0.3.3 · 副本页内存优化（2026-12-16）

- 副本页在鼠标悬停时生成格子的详细提示，减少打开和刷新矩阵时的临时内存分配。
- MoP 副本进度、提示和目标绑定直接查询所需的副本目录条目，减少目录复制。

## Forever 0.3.0 候选 · 普通副本进度（2026-11-29）

- 记录普通副本的进出本和首领击杀，副本页和入口悬停共用同一份进度。暴风城监狱显示五名首领的完成进度，其余副本显示已记录击杀数并标为「待实测」。
- 参考目录覆盖 28 个地图和 241 条候选遭遇，客户端报告的目录外击杀也可记录。
- 出本后保留上次进度，下次进入开始新的观察记录。原生锁定和副本重置仍待取证。

## Mists 2.9.0 / Forever 0.2.0 · Core 像素线（2026-11-22）

- 首领矩阵、副本锁定格、页签与分隔线改由 Core 绘制 1 物理像素线，相邻行／格只共用一条线；UI 缩放变化后即时刷新。
- 两端最低要求 YiboCore API14（Mists 1.13.0 / Forever 0.3.0）及 `pixel-line:1`；旧 Core 下提示升级并停止。存档、页面与 `/yab` 不变。

## Mists 2.8.7 · 多目标加载（2026-11-20）

- 把 MoP 专用目录、事件和规则迁入 `Mists/`，两端复用自定义目标编辑和副本矩阵。保留原有页面、存档、设置和行动目标契约。
- 源码使用 `YiboAltoBoss_Mists.toc`，玩家包继续以 `YiboAltoBoss.toc` 加载。

## Forever 0.1.0 · 自定义目标与副本进度框架（2026-11-20）

- 可在 Core 设置按 NPC ID 管理目标，在账号页手动标记或撤销当前角色的击杀记录，并通过同源悬停查看。
- 副本页支持已知副本与难度、锁定、轮次和历史进度的展示。自动采集待本服样本，初始显示尚未采集。
- 使用独立 `YiboAltoBossForeverDB`，候选版待实机验收。

## 2.8.5 — 总览与目标计算性能维护（2026-10-30）

- 在单轮账号摘要和行动计算中复用首领数据，并跳过无目标配置时不必要的投影准备。
- 保持首领归属、锁定与周期进度语义不变。
- 包含 AltoBoss 目录当前已确认改动；本次只生成 Mists 安装包。

## 2.8.4 — 副本目标与周期进度（2026-10-26）

- 补齐旧团本首领目录、显式尾王与合法难度，统一TBC难度身份并合并重复目标列。
- Hub内可选整本、尾王或多名首领；新增现场成功事件采集及可撤销的本周期手动确认。
- 原生锁定缺少首领记录时保留待核实；手动确认已获实机反馈，现场采集、自然重置与覆盖恢复仍待验。
- 沿用Core API13和既有能力要求；详见[本轮说明](Docs/Release-2.8.4.md)。

English: Adds complete legacy raid target selection, canonical TBC difficulty identities, live encounter evidence and revocable cycle-scoped manual confirmation. Manual confirmation was verified in game; live capture, reset and upgrade recovery still require client validation.

## 2.8.3 — 节日日历查询保护（2026-10-22）

- 节日开放判断通过Mists适配层使用Core公共日历查询，处理异常多年基准与未知数据；同步就绪按服务器日期记录。
- 需要Core1.12.8 / API13及 `calendar-day-query:1`，缺能力提示升级并停止初始化。
- 节日奖励、手动完成与目标回归通过；异常来源及完整活动结束边界继续观察，本地打包不代表渠道发布。

English: Uses Core calendar-day-query:1 for seasonal availability and date-scoped synchronization. Requires Core 1.12.8 / API13 with the new capability.

## 2.8.2 — Hub 目标手动完成（2026-10-21）

- 已加入 Hub 的节日首领矩阵格恢复普通左键手动标记完成，并通过同一角色当日记录同步 Hub 进度。
- 再次点击可撤销手动完成；系统任务或副本奖励确认的完成记录保持只读，Core 目标操作手势沿用原有行为。
- 用户已确认法师角色可点击改为已完成，Hub 同步正常。HolidayBossSpec284及相关目标回归通过；其它验收范围见节日实施记录。
- TOC 与 Core 注册版本统一为2.8.2，最低 Core 1.12.6 / API13 不变。

English: Restores left-click manual completion for seasonal Boss matrix cells linked to Hub goals, with shared character progress updating Hub. Manual marks can be toggled off; automatic completion records remain protected. In-game marking and Hub synchronization were confirmed. Requires YiboCore 1.12.6 / API13.

## 2.8.1 — 目标状态显示修复（2026-10-18）

- 缩短行动中心目标在首领矩阵中的中英文状态标签，避免状态文本被单元格裁切；来源与详细进度仍可悬停查看。
- 更新 AltoBoss 图标资源，并同步页面、入口和插件列表图标引用。
- 最低配套 Core 1.12.6 / API13 不变。

English: Shortens Action Center goal status labels in the Boss matrix so they fit their cells; source and detailed progress remain available on hover. Updates the AltoBoss icon assets and references. Requires YiboCore 1.12.6 / API13.

## 2.8.0 — 节日副本与排队信息（2026-10-18）

- 补齐情人节皇冠药剂公司、仲夏节埃霍恩、万圣节无头骑士，与美酒节科林统一支持自动显示、每日奖励及排队操作。
- 按客户端日历识别活动，修复固定日期误拦、日历晚加载和浏览其它月份时的活动显示。
- 排队按钮以系统实时状态为准，补齐确认弹窗和角色确认后的刷新；悬停同时显示系统预估等待与已排队时间，未知数据保留明确提示。
- 合并行动中心目标与普通副本的重复显示列，保留不同难度和其它角色的锁定状态；已有业务记录不变。
- 最低配套 Core 1.12.6 / API13 不变。HolidayBossSpec261、LockoutProjectionSpec16、InstanceKillsSpec56、BossGoalsSpec19及CustomBossGoalsSpec25通过；客户端验收按实施记录保留待验范围。

English: Adds the four seasonal dungeon encounters, calendar-driven visibility, live queue status, estimated wait and elapsed queue time. Merges duplicate goal/instance columns while preserving difficulty and character progress. Requires YiboCore 1.12.6 / API13; new client scenarios remain pending verification.

## 2.7.1 — 统一矩阵预算（2026-10-16）

- 首领矩阵两种方向及锁定矩阵接入 Core 统一预算与分页；锁定行使用 Core 滚动容器，隐藏角色列时不产生空分页。
- 同步 Core 注册版本与 TOC 版本。
- 最低配套 Core 1.12.6 / API13，并检查 `account-surface-budget:2` 及实际预算方法。
- 相关离线回归通过；用户已确认本轮实机检查无问题。当前仅更新工作树版本，尚未提交或打包发布。

## 2.7.0 — 2026-10-15

最低 Core 1.12.3 / API13，包含 `account-preview-field-groups:1`。

### 设置页布局

- 业务规则与副本TP选项前置；监控目标和自定义目标并列，窄内容区自动单列。
- 监控列表每页最多10行（含分组标题），自定义目标每页8项，独立翻页；跨页保留组名，页码越界自动收敛。
- 两列底部对齐，按实际内容计算高度；长名称悬停显示全文，删除确认仍在数据区末尾。
- 复用Core设置壳、输入、控件和语言资源；静态语法／语言检查通过，游戏内布局待重载验收。

### Core API13 完整接入与旧窗口清理

- 统一检查Core能力与公共方法；设置壳、入口、名称、身份、输入、等级过滤、确认及会话语言复用Core。
- 清理独立设置窗口、回退、重复过滤、缓存编辑和旧小地图／窗口接口；已有历史数据保留。
- 正式UI与目标／命令反馈使用owner双语资源；动态游戏名称、玩家文本和历史快照保持原文。
- 固定副本预览列迁入Core「显示与入口」，保留旧选择；依赖account-preview-field-groups:1，需同步更新Core。
- 自定义目标移除位于数据区并通过Core确认；取消／切页不执行删除。
- 现有58项副本、19／25项目标及4项初始化检查通过；客户端验收待完成，见完整接入记录。

## 2.6.1 — 2026-10-14

发布五人本独立记录与可选 DBM 补充、本轮进度、精简 TP 与历史开关、进度时效和按需校对。基础最低 Core API13 / localization:1；目标操作使用 Core 1.12.2 / business-item-actions:3。下列实施条目归入此版本；实际验收边界见 Docs/FivePlayerBossRecording.md。

## 未发布 — 普通本超时校对按需运行（2026-10-14）

- 仅有非空、未过期普通本进度时启用 15 秒安全校对；没有进度、全部过期或重置清空时注销 OnUpdate。
- 移除重复到期计时器；新击杀和游戏事件按需重新启用，单纯历史／英雄本／团本不启动此校对。

## 未发布 — 普通本超时旧记录修复（2026-10-14）

- 补齐旧轮次缺少离本时间时的显示时效迁移，避免旧 3/3 无期限保留。
- 每 15 秒校对位置及过期状态，修正区域事件时序与离线角色行的显示刷新；不清除历史或完成事实。

## 未发布 — 普通本离本后进度时效（2026-10-14）

- 普通本离本／退出角色后 30 分钟，旧进度自动变为待刷新；本内长驻不超时，历史与去重事实保留。
- 本轮范围重验和明确重置仍控制实际轮次；英雄本／团本沿用 API 锁定到期，不按此期限处理。
- Normal-dungeon progress becomes stale 30 minutes after leaving or logging out, without resetting the game instance or discarding kill history.

## 未发布 — 精简副本 TP 与历史开关（2026-10-14）

- 副本 TP 采用副本／难度与进度标题、逐 Boss 状态和单行操作提示；历史击杀、最近时间、进入次数默认隐藏，可在统一业务设置分别开启。
- 状态以当前轮次或游戏锁定为准，历史不推断本轮进度；团本／英雄本有效重置时间仍显示。
- 目标操作增强最低 Core API13 / business-item-actions:3；采集和副本展示仍使用 API13 / localization:1。
- Compact instance tooltips show current boss states. Optional history fields default off and can be enabled independently in unified settings. Target actions require Core business-item-actions:3.

## 未发布 — 普通五人本本轮进度（2026-10-14）

- 普通本没有游戏锁定快照时，主表与入口预览从本轮完成集合显示 Boss 进度；监狱显示 1/3、2/3、3/3。完整目录未知时仅显示击杀数。
- 成功重置后恢复未锁定，累计历史保留；悬停区分本轮进度与历史，团本继续使用锁定快照。
- Normal dungeon cells now show current-run progress without a saved lockout. Resetting clears the progress while preserving kill history; raid status is unchanged.

## 未发布 — 五人本 DBM 可选补充（2026-10-14）

- 五人本通过公开 DBM 开战／完成回调补齐复杂遭遇，按客户端副本、难度和遭遇目录校验身份；缺少 DBM 时保留独立记录。
- 五人本原生事件、死亡日志和 DBM 通知按本轮统一去重，支持重置、实例范围变化与已知英雄锁定到期后的新一轮；轮次跨重载保留。
- 团本继续使用已有原生记录和去重逻辑。DBM 适配通过既有 Core events:1 传递隔离事实，未增加业务依赖。
- Optional public DBM callbacks supplement five-player encounters. Dungeon sources share persistent per-run deduplication; raid recording retains its native behavior.

## 未发布 — 五人本 Boss 击杀历史（2026-10-13）

- 按地图与 NPC ID 过滤单体 Boss 死亡日志，与原生完成事件合并计数；成功重置后短期内重打可再次记录。
- 普通本无锁定时也能悬停副本格查看历史次数、难度与最近击杀；剧情 NPC 和小怪不纳入历史。
- 副本状态与单元格详情使用 Core 账号语言；基础最低 Core API13 / localization:1。复杂遭遇的覆盖范围与客户端待验项见五人本记录文档。
- Added map/NPC-filtered single-boss death history, completion-event deduplication and counting after successful resets.
- Instance cells show kill history even without a saved lockout. Lockout status and detail text use the Core account language; Core API13 / localization:1 is required.

## 未发布 — 自定义目标接入行动中心（2026-10-11）

- 自定义 NPC 纳入公开首领目录，可从角色状态格加入任务目标；Ctrl＋左键安全消费添加操作，普通左键保留击杀标记。
- 完成与周期恢复复用 AltoBoss 的击杀记录及 24 小时有效期；新增、改名、删除即时失效目录缓存。删除来源不删除用户目标与历史。
- CustomBossGoalsSpec 25 项实际模块检查通过，客户端待复测。

## 未发布 — 任务链性能修复（2026-10-10）

- 2026-10-10 性能修复：不变奖励／节日观察不刷新；目标查询复用有时效的账号投影与配置缓存，角色存在／等级读取使用 Core character-identity:1。缺少能力仅停止目标增强。

详见 [性能修复记录](../Docs/任务链-性能异常修复-2026-10-10.md)。

## 未发布 — v2.6.0 刷取目标协作（2026-10-10）

- 经 Core 提供 boss.target-catalog 与 action.todo / planned-targets，消费 TaskHub 的逐角色目标；业务增强要求 API11，基础追踪保留 API5。
- 目录明确地图／Journal／encounter 身份，补双语与缩写搜索别名；旧副本完整采集后分配持久业务键，未验证目录限制保存。
- 修正副本锁定采集第4返回值被当作首领 ID 的问题；在精确副本与难度目录内解析首领，按完整采集数量核验。
- 新增周常奖励观察、精确难度及指定首领／整本进度、日周失效与节日日历状态；查询只读，源变化合并通知。
- 自动显示计划与手动展示取并集；主表与悬停使用同一目标进度，关闭开关／暂停仅撤下自动来源。136项联动检查通过，客户端待验收。

## 未发布 — 请求与刷新（2026-10-08）

- 副本信息响应不再回发 RequestRaidInfo；主动请求合并、有限超时，无关系统消息忽略。
- 锁定实质变化及首次成功扫描才通知；PersistDB 避免重复整库迁移。
- 节日排队延迟确认仅在状态变化时通知。


## v2.5.1

### 中文

- 修复节日 Boss 排队后再次点击行动按钮无法实际取消排队的问题。

### English

- Fixed the holiday Boss action button failing to leave the Dungeon Finder queue when clicked again.

## v2.5

### 中文

- 新增跨角色副本锁定页，支持按资料片浏览团队副本与五人副本的锁定状态。
- 可在设置中固定悬停预览副本，并查看角色副本锁定、首领击杀及副本进入统计。
- 增加普通五人副本每小时进入次数记录与可配置上限。
- Boss 与副本页面共用窗口标签，记住上次查看页面，并分别按页面内容计算尺寸。

### English

- Added a cross-character instance lockout page with raid and dungeon views grouped by expansion.
- Added configurable pinned instances for hover previews, with lockout, boss-kill, and run-history details.
- Added per-hour entry tracking and a configurable limit for normal five-player dungeons.
- Added shared Boss and instance tabs, persisted page selection, and page-specific window sizing.

## v2.4.1

### 中文

1. 修复节日 Boss 击杀记录与历史状态回填。
2. 修复职责选择、刷新和 Tooltip 显示。
3. 优化节日 Boss 状态与可排队按钮。
4. 修复点击加入或取消排队后按钮状态不会立即刷新的问题。

### English

1. Fixed holiday Boss kill records and historical status backfill.
2. Fixed role selection, refresh behavior, and tooltip display.
3. Improved holiday Boss status labels and the queue-ready button.
4. Fixed the queue button not refreshing immediately after joining or leaving.

## v2.4

### 中文

- 新增节日 Boss 目录；美酒节开放期间自动显示科林·烈酒，后续节日目标可按同一目录扩展。
- 节日 Boss 状态按服务器日追踪，支持每日任务、副本完成奖励和明确标注的人工标记。
- 行动格可直接排入或取消节日副本队列，并显示客户端返回的不可排原因；“位面 / 职责”格显示当前已选职责。
- 新增首领追踪业务设置“节日 Boss”，默认开启且可持久关闭。
- Todo 不再维护节日 Boss 专属目录、矩阵列和探针，保留通用特殊活动与暗月马戏团逻辑。

### English

- Added a seasonal-Boss catalog. Coren Direbrew appears automatically during Brewfest, and future holiday targets can use the same catalog.
- Seasonal completion is tracked per server day from daily quests, LFG completion rewards, and explicitly labeled manual marks.
- The Action field can join or leave the seasonal queue and reports client-provided eligibility failures; the “Phase / Role” field shows the selected LFG roles.
- Added a persistent, default-on “Holiday Boss” option in Boss Tracker settings.
- Todo no longer owns seasonal-Boss-specific catalog, matrix, or probe behavior while retaining its shared special-activity and Darkmoon Faire support.

## v2.3

### 中文

- 账号矩阵新增“角色为行 / 角色为列”方向切换，并由 Core 统一保存设置与刷新页面。
- 转置视图按 Boss、行动、位面和同一角色列切片计算宽度；切换后立即重排并在必要时分页。
- 角色列按当前可见角色名在四至六字间自适应；跨服查看时服务器名显示为第二行，且不会覆盖相邻列。

### English

- Added a Core-managed “characters as rows / characters as columns” matrix direction setting.
- The transposed view measures Boss, Action, Phase, and one consistent character-column slice together; it reflows immediately and paginates only when needed.
- Character columns now adapt to visible names from four to six CJK glyphs. In the all-realms scope, realm names appear on a second line without overlapping adjacent columns.

## v2.2.1

### 中文

- 首领追踪的 Broker 与小地图悬停预览现在由 YiboCore 统一处理自动关闭。
- 修复复杂 Boss 矩阵的滚动单元格可能让鼠标离开预览后仍被误判为停留在窗口内的问题。
- 右键业务入口可直接进入首领追踪设置页，避免偶发的空白设置内容。

### English

- Boss Tracker Broker and minimap previews now use YiboCore's unified automatic-close behavior.
- Fixed interactive Boss matrix cells being able to misreport the cursor as still inside a preview after it had visibly left.
- Right-clicking a business entry now opens Boss Tracker settings directly, avoiding occasional blank settings content.

## v2.2

### 中文

- 自定义目标支持直接添加当前选中的 NPC，并显示客户端本地化名称与 NPC ID。
- 按 ID 添加的自定义目标在首次选中对应 NPC 时自动补全名称，并刷新矩阵和设置页。
- 自定义目标的击杀标记保存 24 小时过期时间；当前角色、宠物或载具的战斗死亡证据会同步更新矩阵状态。

### English

- Custom targets can be added from the current NPC target and show the client-localized name with the NPC ID.
- ID-only custom targets fill in their name when first targeted, then refresh the matrix and settings view.
- Custom-target kill marks carry a 24-hour expiry; player, pet, and vehicle combat death evidence now updates the matrix status.

## v2.1.2

### 中文

- 缩窄角色列宽、减少分组间距。
- 切换 AltoBoss 设置页时确保面板正确显示。

### English

- Narrowed character columns and reduced group spacing.
- Ensured the AltoBoss settings panel displays correctly when switching pages.

## v2.1.1

### 中文

- 恢复账号页的“行动”和“位面”信息列及其真实数据、刷新预测和位置悬停详情。
- 修复账号页切换布局后窗口右侧、底部出现多余留白的问题。
- 修正页面自然尺寸计算，使窗口尺寸与 Boss 行、角色列的实际内容一致。

### English

- Restored the account page's Action and Phase columns with live data, respawn predictions, and location hover details.
- Fixed excessive right and bottom whitespace after switching the account page layout.
- Corrected natural-size metrics so the window matches the actual boss rows and character columns.

## v2.0

> 依赖：需要安装并启用 **YiboCore API v5**。<br>
> Requirement: Requires **YiboCore API v5** to be installed and enabled.

### 中文

- 接入 YiboCore 单角色缓存删除契约，只清理目标角色的 `knownChars` 与 Boss 角色快照。
- 角色缓存删除入口统一收口到 Core 角色档案；停用 AltoBoss 原有批量清理入口。
- 账号共享位面、刷新历史、目标和显示设置不会随角色删除。
- 已升级为 YiboCore API v5；继续使用统一账号视图、角色目录、设置和可选入口生命周期，Boss 业务数据仍保留在本插件。
- 保持 `YiboAltoBossDB` 对 Boss、位面、刷新样本、自定义目标和显示配置的所有权。
- 正式页面与入口悬停预览复用同一 Boss 行渲染和角色准入逻辑。
- 完善四天神击杀记录的战斗日志记录、周锁定恢复与手动修正命令。

### English

- Integrated YiboCore's single-character cache deletion contract. Only the selected character's `knownChars` and boss snapshots are removed.
- Consolidated character-cache deletion under Core's character directory and retired AltoBoss's former bulk-cleanup entry point.
- Shared account data, including phase observations, respawn history, custom targets, and display settings, is preserved when a character is deleted.
- Upgraded to YiboCore API v5 while retaining the unified account view, character directory, settings, and optional-entry lifecycle; boss data remains owned by this addon.
- Kept `YiboAltoBossDB` as the owner of boss, phase, respawn-sample, custom-target, and display data.
- The main page and entry hover preview now reuse the same boss-row renderer and character eligibility rules.
- Improved Four Celestials kill tracking with combat-log recording, weekly-lock recovery, and manual correction commands.
