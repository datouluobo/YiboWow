# YiboNPCInteract 更新日志（原 YiboQuestBlocker）

## Forever 1.1.1 — 2027-01-01

- 规则列表按数据行交替着色，受保护任务名称与悬停说明共用警示色。

## Forever 1.1.0 / Mists 4.1.0 · 2026-12-30 · DEV-014

- 自动交付可开启多选奖励预选：原生窗口或 DialogueUI 1.0.7 e 高亮卖店总价唯一最高项，玩家可改选并亲自确认领取。并列、信息不足或窗口未就绪时手选。金钱和确认检查提前到进度页。
- DialogueUI 预选会短暂等待奖励列表刷新和价格加载。已手选或关闭窗口后不再介入。
- 主窗分页管理 NPC 优先级、固定路径和最近命中；默认直达可按 NPC 与服务类型停用。补充帮助、状态、暂停和手动记录路径命令。
- 日常交付按角色与重置时间作会话标记；可选读取 QuestieDB 契约 7／8 起始任务作为独立线索组，设置显示连接状态。NPC 附加面板新增独立的「隐藏已完成任务」，默认关闭。沿用双端存档与 Core API15，详见[测试记录](TEST_CHECKLIST.md)。

## MoP 4.0.8／无限 1.0.6（2026-12-20，代码完成，实机待验）

- 自动操作说明（用户 2026-12-20 选定 UX1）：服务直达、NPC 专属优先级选择对话或服务、自动选择单条对话执行后，聊天栏输出一行说明（例如「已打开商店（服务直达）」「已按此 NPC 的优先级 1 选择「…」」），本次登录第一条附带「按住 Shift 与 NPC 对话可跳过自动操作」。任务接取、交付不另外播报，由客户端自己显示。新账号级开关 `runtime.reportAutomation`「在聊天栏说明自动操作」，默认开启，位于「NPC 自动化」中「自动选择单条对话」下方；与「任务屏蔽」的 `filters.reportChat` 相互独立。
- 第三方让出提示（UX2）：设置页的让出说明改写为直接说明哪些功能交给了对方、哪些仍由 YNI 负责；面板状态行改为「任务接交由 X 处理」「服务直达与对话由 X 处理」；自动化优先级中受影响的项显示「（已让出给 X）」并置灰，悬停说明执行时跳过、序号保留。自动对话被第三方接管、且 YNI 本来会执行（未暂停、服务直达开启）时，每次登录在聊天栏提示一次。按用户要求，提示中**不写**如何关闭对方插件的设置。
- 存档：只补 `reportAutomation` 缺失值，其它不变；迁移桥导入后同样补默认值。
- 离线：AutomationSpec 94×2（设置开关数 4→5 为有意调整，新增让出标注、开关切换）；DialogueSpec 198×2（新增 11 项聊天说明用例，去掉说明调用后 8 项失败，确认能发现问题）；NPCPanelSpec 123／126；ForeverSpec 233；TransitionSpec 28×2（精确复制断言另外排除新默认值）；本地化 0 问题；Lua 语法、更新说明校验、两端 `-ValidateOnly` 通过。
- 加载与兼容：只改 `Common/` 共享逻辑与文案，目标适配、TOC 加载链、Core API15 门槛及所需能力、误目标写库保护、单次初始化、存档身份 `YiboNPCInteractDB`／`YiboNPCInteractForeverDB` 与迁移桥均沿用；两端 TOC 及迁移桥 TOC 只改版本号。没有新增 Core 公共能力调用。

## MoP 4.0.7／无限 1.0.5（2026-12-12）

- 「NPC 自动化」新增「自动选择单条对话」，默认开启。NPC 菜单只有一条普通对话且没有任务时自动选择一次。按住 Shift、暂停或有其它插件接管自动对话时保留菜单。此开关独立于「服务直达」。

English: Under NPC Automation, "Auto-select single dialogue" is on by default. It selects the sole plain dialogue option when the NPC menu has no quests. Hold Shift to keep the menu open. Pausing or letting another addon handle dialogue also skips the selection. The service shortcut setting is independent.

## MoP 4.0.5／无限 1.0.3（2026-12-07，实机待验）

- 任务屏蔽矩阵按角色名称分别测宽。短名列收窄，较长名称只占用自身列的宽度。

- MoP 和无限服的内置条、Broker 入口随标题栏暂停／恢复按钮更新图标。暂停时原图稍微去饱和，右下角显示静态暂停标记。入口需要 Core API15 的 `account-entry:3`。
- 「NPC 自动化」改为一个统一的「自动化优先级（1 最高）」列表：交付任务、接取任务与商店、银行、拍卖行、训练师、飞行、旅店排在同一列表中，按序号处理，不再固定「先处理任务」。默认顺序为交付任务、接取任务，然后是原有服务排序，升级后行为不变。
- 自动交付、自动接取开关移到列表中对应项的旁边，「服务直达」开关位于列表标题右侧；关闭的项保留序号并置灰（显示「已关闭」），执行时跳过。设置页宽度足够时列表分两列显示。
- NPC 面板「对话与服务」分区在菜单同时有任务时新增「交付任务（全部可交）」「接取任务（全部可接）」两行，可加入该 NPC 的专属优先级，例如「1 商店，2 交付任务」。
- 原服务排序自动并入新列表（接在交付任务、接取任务之后），可重复执行，NPC 专属优先级原样保留。

English: NPC automation now uses one "Automation priority (1 is highest)" list. Turning in quests, accepting quests and the six services (vendor, bank, auction house, trainer, flight master, innkeeper) are ranked together instead of quests always coming first. The default order is turn in, accept, then your previous service ranks, so nothing changes until you reorder. Each quest switch sits beside its row, and the service shortcut switch sits on the list heading. Switched-off items stay in the list, greyed. The NPC panel adds "Turn in quests" / "Accept quests" rows so a single NPC can rank its quests against its services.

## MoP 4.0.3／无限 1.0.1（未发布）

- 「服务直达」下新增账号级优先级，可排序商店、银行、拍卖行、训练师、飞行和旅店。NPC 专属优先级先匹配，自动任务处理完成后再使用全局服务排序。

- 自动接交任务后，如果返回的对话菜单只剩一个商店选项，开启服务直达即可打开商店，无需为该 NPC 设置优先级。

- 修复手动领取任务奖励后，NPC 刷出的后续任务未自动接取的问题。

- 新增拍卖行直达。打开服务窗口后，若该 NPC 没有任务或已保存的优先级，隐藏空面板及入口。

- 修复选中可接任务后直接进入同一任务奖励页时自动交付停止的问题，固定奖励按正确索引领取。MoP 布林顿4000已实机确认自动领取礼包。

- 插件由 YiboQuestBlocker 更名为 YiboNPCInteract（NPC交互），沿用原 CurseForge 项目。新命令 `/yni`，`/yqb` 在过渡期内保留。
- 过渡版本同时安装 `YiboNPCInteract` 和仅含迁移入口的 `YiboQuestBlocker` 文件夹。首次登录时自动导入原有规则、设置和筛选，原存档保持不变；迁移后弹出一次改名提示，之后可删除旧文件夹。
- NPC 面板：与 NPC 对话时，对话框（Gossip / 任务框）右上外侧出现 YiboNPCInteract 按钮。点开列出该 NPC 的任务、状态（可接 / 已接 / 可交），可直接勾选「本角色」「全局」屏蔽，与主页面共用规则，关键任务仍需确认。已屏蔽的任务也会列出。换 NPC、换角色或过图时清除。
- 面板跟随 NPC 对话框：对话框关闭时面板一起关闭。设置中新增「附着面板默认」：默认打开、默认关闭或保持上次状态（默认，跨重载保存；只记录玩家自己的展开/收起）。
- 自动接取任务、自动交付任务：两个独立的账号级开关，默认关闭，暂停处理时不执行。仅在只有任务的 NPC 菜单中，先逐个交付可交任务，再逐个接取未屏蔽的任务；需要选择奖励、支付金币或额外确认（含共享任务确认）时停在原生界面；混合菜单不处理。被屏蔽的任务从不自动接取。
- NPC 任务记录：附着面板会记住每个 NPC 有过的任务（未接、已接、已完成），跨会话保存，账号内所有角色共用。当前角色的每个任务显示为 可交 / 可接 / 已接 / 未接 / 其他角色已完成 / 已完成，悬停可看到哪些角色已经完成。屏蔽勾选对每一行有效，所以一个角色做完后（例如无限服幻化已在账号解锁），可以直接给其它角色屏蔽。可重复任务的完成状态不保存。设置「数据与缓存」中的「清除 NPC 任务记录」可清空记录（会先确认）。
- 按住 Shift 打开 NPC 对话：本次交互全部手动，任务屏蔽照常生效。
- 检测到 !Pig、NDui QuickQuest、Questie、Leatrix Plus 等插件的自动接交时，NPC交互让出自动接交，只保留屏蔽，设置页显示让出原因。面板顶部显示一行自动接交状态。
- 要求 YiboCore API15 及 `attached-panel:1`（MoP 1.16.0／无限 0.6.0），首版与该版 Core 同批发布；Core 版本不足时提示更新并停止初始化。包含此前未发布的 MoP 3.3.1／无限 0.2.1 候选内容。
- 任务屏蔽行为不变。
- 服务直达（默认开启）：菜单没有任务、只有单个服务（商店、个人银行、训练师、飞行管理员或旅店），其余都是普通对话时，直接打开该服务界面；有两个及以上服务或含「其它服务」时不自动打开，按优先级列表处理。暂停、按住 Shift 或其它插件的自动对话开启时不处理。只负责打开界面，买卖、存取、学习技能、选择航线、设为家及其确认都由玩家操作。识别不准的选项归为「其它服务」，不会自动打开。
- 选项优先级（账号共用，每个 NPC 最多 5 项）：在面板「对话与服务」或「任务」分区的「优先级」列点击加入，显示序号 1、2、3…；再点一次移出，后面的序号前移。执行时按序号取第一个在本次菜单中唯一匹配且满足条件的项（交付需开启自动交付且可交，接取需开启自动接取且未屏蔽），都不满足时保留菜单。例如「1. 交付任务 A，2. 打开商店」：A 可交时只交 A，否则打开商店。本次未出现的项显示为「已保存：…（本次未出现）」，保留序号、可移出。以前保存的单个自动选择会自动转为第 1 项。每次交互最多自动选一个对话或服务，金币或确认类弹窗从不自动确认。「数据与缓存」中可「清除 NPC 优先级」（会先确认）。
- 主窗口与设置整理（2026-12-02）：暂停/恢复按钮移到主窗口标题栏（与悬停预览同一个按钮、同一个开关），是唯一的暂停入口，设置中不再有「运行」分区；去掉顶部工具栏，矩阵直接从标题栏下开始，「日常」「普通」「隐藏已完成」移到底部操作栏右端（窄窗口下先收窄任务 ID 输入框，仍放不下时换到底部第二行）；「自动拒绝」「自动放弃」移到设置「任务屏蔽」。表头改为「屏蔽任务」「全局屏蔽」，分组为「已屏蔽任务（N 个）」，勾选格悬停说明勾选效果。设置分区顺序：任务屏蔽、NPC 自动化、附着面板、适配状态（MoP）、数据与缓存，详细说明改为悬停提示。窄窗口下任务列收窄、过长的设置文字换行。开关和规则不变。需要 YiboCore `account-title-control:1`（同批 Core 1.16.0／0.6.0）。
- 标题栏暂停/运行按钮按状态着色：运行时绿色，暂停时红色。
- 任务优先：NPC 菜单同时有任务和对话、服务时，没有设置优先级（或优先级里没有可执行项）也会照常自动交付、接取其中的任务，对话和服务选项不动；一次性任务不需要逐个设置。本次处理过任务后不再自动打开服务。
- 面板状态合并：「可接」并入「未接」，本次 NPC 正在提供的排在前面，悬停提示区分「本次可接」和「本次未提供」。
- 服务窗口也显示 NPC 面板：从 NPC 打开商人、银行、训练师或飞行地图后（包括优先级或服务直达跳过对话直接打开），按钮和面板继续显示在该窗口旁，列出这个 NPC 的任务和已保存的优先级（「已保存：…」）；关闭服务窗口时一起关闭。自动接交不会在服务窗口上执行任何操作。入口按钮移到宿主窗口右上角（关闭键）的正上方，被换皮插件加宽的窗口不再把按钮挤出屏幕；宿主上方放不下时仍在侧边。

English: Renamed from YiboQuestBlocker to YiboNPCInteract (same CurseForge project). New command `/yni`; `/yqb` stays during the transition. Transition packages ship a migration-only `YiboQuestBlocker` folder that imports your rules and settings once and leaves the old save untouched; a one-time notice then explains that the old folder can be removed. New NPC panel: a button beside the gossip/quest dialog lists the NPC's quests with their status (available / accepted / ready) and lets you block each one for this character or globally; blocked quests stay listed. The panel also remembers every quest each NPC has shown (account-wide, across sessions) and shows it for the current character as ready / available / accepted / not taken / done by alt / completed, with the characters that completed it in the tooltip; non-repeatable turn-ins are recorded per character, and "Clear NPC quest records" under Data and cache wipes them after a confirmation. The panel now closes with the NPC dialog, and a new "Attached panel default" setting opens it, keeps it closed or keeps the last state. New account-wide Auto-accept and Auto turn-in switches (both off by default) handle NPC menus that contain only quests: turn-ins first, then unblocked offers; reward choices, money costs and confirmations stop at the native window. Hold Shift when opening a dialog to handle it manually. When a known auto accept/turn-in addon is active, NPC Interact yields to it. Service shortcut (on by default) opens a lone vendor or personal-bank option directly. Each NPC can have one saved automatic choice (a dialogue option, or a quest turn-in/accept as priority action in mixed menus), matched by option ID so reordering does not break it; unmatched or ambiguous menus are left alone and confirmations are never accepted. "Available" and "not taken" are merged into one status. The panel also stays beside the merchant, bank, trainer or flight map opened from the NPC (also when a priority entry or the service shortcut skips the menu), listing the NPC's quests and saved priorities, and closes with that window; automation never acts on service windows. The entry button now sits above the host's top-right corner (its close button), so skins that widen a window no longer push it off screen. The pause/resume button now sits in the main window title bar as well as the hover preview and is the only pause control (Settings no longer has a Running section); the top toolbar row is gone, so the matrix starts right under the title bar and the Daily / Normal / Hide completed filters sit at the right end of the bottom bar; Auto-reject and Auto-abandon moved to Settings → Quest blocking, the matrix reads "Blocked quests" / "Block (all)" with cell tooltips, and settings are ordered Quest blocking, NPC automation, Attached panel, Compatibility status (MoP), Data and cache. Requires YiboCore API15 with attached-panel:1 and account-title-control:1. Quest blocking behaviour is unchanged.


- 共用账号页、设置工作台和悬停预览。自动拒绝与自动放弃可分别开启，标题栏图标可暂停或恢复已启用的动作。
- 无限端支持拒绝名单任务，并在启用自动放弃时直接处理已接的名单任务。关键任务仍受保护。

## 3.2.0 — 像素线宽（2026-11-22）

- 账号页数据行、工具栏与添加面板改用 YiboCore 像素线：1 线宽按物理像素绘制，相邻行只共用一条线。
- 最低配套 YiboCore Mists 1.13.0 / API 14，并检查 `pixel-line:1`；Core 版本不足时提示升级并停止初始化，规则与角色存档保持不变。

## 3.1.2 — 性能优化（2026-10-30）

- 合并任务日志触发的页面刷新通知；阻止规则和业务队列仍同步处理。
- MoP 实机回归通过；现有角色规则与缓存数据保持不变。

# YiboQuestBlocker 更新日志

## 3.1.0

- 适配 YiboCore 1.12.0 / API v13，检查语言服务、角色名格式化、基础输入、账号页面与入口能力；不兼容时提示升级并停止 QuestBlocker 初始化。
- 页面、入口、设置、提示与运行状态接入 QuestBlocker 自有中英文资源。
- 角色表头与当前角色分组名称使用 Core 公共角色名格式化；等级表达式和任务 ID 输入使用 Core 公共输入控件。
- 独立 Broker、小地图与内置信息条入口首次默认关闭，用户可在 Core 的“显示与入口”中分别启用。

## 3.0.2

- 同步插件元数据、YiboCore 注册版本与发布包版本号。

## 3.0.1

- 自动接任务兼容性结论：`!Pig` 与 NDui QuickQuest 为支持的自动接任务插件；Questie 与 Leatrix Plus 不兼容拒绝模式，使用 YQB 时须关闭其自动接任务功能。
- DialogueUI 已确认不提供自动接任务功能，移出自动接任务适配状态与验证范围，仅作为任务界面共存插件处理。

## 3.0.0

- 已屏蔽任务改为接取前直接拒绝；命中规则时不再调用原始 `AcceptQuest` 或 `ConfirmAcceptQuest`。
- 设置精简为统一“处理模式”选择器：拒绝、兼容旧版的放弃，以及不处理任务的暂停；主窗口与悬停使用相同控件，设置页说明三种行为。
- 新增有限诊断记录、运行时已知自动接任务插件检测，以及 NPC 交互批次的拒绝动作锁。
- 修正 `!Pig` 多任务循环：在 `C_GossipInfo.SelectAvailableQuest` 选择层跳过被屏蔽 ID，避免循环最后一个任务覆盖已放行任务详情。
- 适配状态改用当前客户端的 `C_AddOns` 载入检测；不再向普通用户展示诊断清理入口。
- 第三方插件版本或候选规则未经实机验证时自动降级为“仅直接拒绝”，不代替它选择后续任务。
- 既有自动放弃保留为直接拒绝被绕过时的恢复层；现有拒绝规则和角色数据会原样迁移。

## 2.0

- 修正任务矩阵内容宽度与“全局”列绘制宽度不一致，避免最后一个角色列右侧多出空白。
- 统一中英文角色名表头为单行固定宽度，将当前服务器角色列增至 72px；主窗口行底色铺满可视区，悬停保持按内容紧凑显示。
- 修正悬停预览右侧尺寸契约：为滚动条保留独立 16px 槽位，避免最右角色列被裁切或被滚动条覆盖。
- 接入 YiboCore 单角色缓存删除契约，只清理目标角色的个人拒绝列表与任务名缓存。
- 全局拒绝任务、全局任务名缓存和插件设置不会随角色删除。

- 角色身份、服务器、职业、等级和账号顺序全面改由 YiboCore 角色目录提供
- 角色任务快照改为按 Core `characterID` 存储，不再使用 `服务器-角色名` 或 `角色名-服务器` 键
- 首次升级将现有角色屏蔽数据转入 `characterData[characterID]`，随后删除 v1 的 `knownChars`、`perChar` 与 `customCharOrder`
- 服务器范围由 Core 根据角色目录和 QuestBlocker 快照准入动态生成，主界面与悬停共用
- 移除 v1 运行时键解析、角色导入和临时诊断逻辑

## 1.2.2

- 完整接入 YiboCore：注册“任务屏蔽”账号页面和可选业务入口
- Broker、小地图入口、悬停账号预览及入口位置统一由 YiboCore 创建和保存
- 移除 QuestBlocker 自建入口依赖与旧小地图位置写入；`/yqb` 改为打开 Core 页面


## 3.1.1 — 统一矩阵预算（2026-10-16；本地包已生成）

- 主表与悬停接入 Core 统一预算；角色翻页保持任务分组一致，隐藏角色字段时不显示空分页。
- 最低配套 Core 1.12.6 / API13，并检查 `account-surface-budget:2` 及实际预算方法。
- 相关离线回归通过；用户已确认本轮实机检查无问题。CurseForge 与 GitHub 包已生成，尚未发布。

## 1.2.1

- 抽离可复用的 Broker / LibDBIcon / fallback 小地图入口模块
- 保持 `YiboQuestBlocker` 现有点击、悬停临时展开与拖拽定位行为不变
- 为后续在 `YiboAltoBoss` 等插件中直接复用入口源码做准备

## 1.2.0

围绕 Broker 生态兼容做的一次入口增强更新。

### 新增

- 新增 `LibDataBroker-1.1` launcher 支持，可被常见 Broker 面板识别
- 新增 `LibDBIcon-1.0` 小地图图标支持
- 新增账号级 `minimap` 配置区，用于保存 Broker 图标状态与位置

### 兼容

- 缺少 Broker 相关库时，自动回退到插件内置手写小地图按钮
- 旧版本保存在角色数据里的 `minimapPos` 会作为新图标配置的初始位置来源

### 交互

- Broker 图标与内置小地图图标统一支持悬停临时展开主窗口
- 悬停展开的主窗口会贴着图标下方出现，便于直接把鼠标移入窗口操作
- 左键点击打开的主窗口与悬停临时展开的主窗口状态已拆分，避免移出时误关正式打开的窗口

## 1.1.1

围绕游戏小幅更新后的自动放弃兼容性做的一次修复更新。

### 修复

- 修正自动放弃流程在最新游戏小更新后失效的问题
- 自动放弃前的可放弃判断改为更稳妥的任务 ID 路径，减少日志索引变化带来的兼容性问题
- 统一手动放弃与自动放弃的执行流程，避免两条路径行为不一致
- 放弃确认弹窗改为扫描当前可见确认框，提升兼容性

## 1.1.0

围绕“已拒绝任务的后续处理”和“界面过滤可用性”做的一次增强更新。

### 新增

- 新增 `聊天提示` 开关，可控制插件是否在聊天框输出状态提示
- 新增 `自动放弃` 开关，可把已拒绝且已经进入任务日志的任务加入自动放弃队列
- 新增自动放弃队列与延迟处理逻辑，避免在任务对话仍打开时立即执行放弃
- 新增角色表头每行字数调节，可在右侧顺序窗口中修改显示密度
- 新增当前任务列表总数统计，显示为“可见数量/总数量”

### 界面

- 等级过滤从旧的最小值/最大值切换为表达式输入
- 等级过滤支持 `90`、`1-20`、`<=3`、`>=85` 以及英文逗号分隔的多条件组合
- 等级过滤输入框在格式错误时会高亮提示
- “放弃已拒绝”按钮增加 3 秒倒计时，降低误触概率
- 右侧角色顺序窗口支持显示更多角色项，并补充空状态与非自定义排序提示
- 主窗口尺寸和角色表头显示设置改为持久化保存
- 刷新界面时会主动同步过滤复选框状态，减少显示与配置不一致的问题

### 行为调整

- 已拒绝任务在启用自动放弃时，会先进入队列，再按条件自动执行放弃
- 自动放弃前会检查任务是否仍在日志中，以及该任务当前是否允许放弃
- 对当前任务列表的“隐藏完成”过滤改为真正受开关控制
- 当前任务刷新逻辑增加节流，减少重复扫描任务日志
- 聊天提示统一走可开关的输出路径，便于静默使用

### 兼容与数据迁移

- 旧版本的等级过滤配置会自动迁移到新的表达式格式
- 旧版本保存在角色数据里的窗口尺寸会自动迁移到新的 UI 配置区域
- 新增 UI 配置存储区，用于保存窗口尺寸和角色表头显示参数

## 1.0.0

首个公开版本。

### 新增

- 任务自动拦截功能
- 全局拒绝与角色独立拒绝
- 主界面网格管理
- 当前任务列表快速加入拒绝
- 手动输入任务 ID 添加拒绝
- “放弃已拒绝”按钮
- 小地图图标
- `/yqb` 与 `/yiboquestblocker` 命令
- 角色列等级过滤
- 角色列自定义排序
- 右侧角色顺序调整窗口

### 界面

- 主界面重构为更紧凑的深色风格
- 标题栏加入插件图标和版本号
- 角色名按职业颜色显示
- 滚动条、折叠箭头、过滤区交互细节优化

### 任务过滤

- 日常/普通/完成状态过滤
- 对日常、周常、月常、可重复任务统一归入“日常”过滤组
- 修正四风谷农场“产品订单”类任务被误判为普通任务的问题

### 行为调整

- 默认静默启动，进游戏不自动弹出主界面
- 小地图图标或斜杠命令手动打开主界面
- 加入拒绝不再自动放弃当前任务，改为手动执行“放弃已拒绝”以避免误操作
- 修正 `/reload` 后拒绝数据未正确读回的问题
