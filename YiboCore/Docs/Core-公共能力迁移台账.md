2026-12-31 CAP-002／004／005／009：Mounts Forever API15 复用 basic-input:1、业务页与三通道入口、工作台、主题多选和双语资源；与 Reputation Forever API14 经 business-services:1、events:1 可选双向查询。无 Core 运行改动。部分接入，离线回放通过，宿主待测；[DEV-041 证据](../../YiboMounts/Docs/无限服全量坐骑图鉴与联动方案.md)。

2026-12-31 CAP-003／009：YiboCrafting 与 YiboTransmog Mists／Forever 在 API15 下复用 `events:1` 同步投影唯一产物，制造沿用 `item-resolver`（Mists 1、Forever 2），两端复用 `localization:1`。无 Core 接口变更。[配方双状态](../../Docs/DEV-040-配方物品双状态.md)离线通过，实机待验。

2026-12-29 CAP-003：YiboMail Forever 0.8.0-api1／Mists 1.9.0-api1 附件箱复用 `item-resolver:2` 解析仅有链接的格子。Mail 与 YiboCrafting Forever 0.6.0／Mists 1.6.0 经 `events:1` 同步绑定和释放，最低 API15 不变。无新 Core 接口。[双端首绘与回收](../../Docs/系列物品状态角标规则.md#附件箱配方角标)离线通过，实机待验。

2026-12-28 CAP-001／002／003／004／009：Vault Forever 0.11.0-api1 与 Mists 1.7.0-api1 复用角色短名与职业色、输入框、ItemResolver、像素锚点和双语资源。Forever 格子接入既有 `events:1` 的 V1 角标消息，业务判定留在消费插件。最低 API15 不变，无新增 Core 契约。[双端回放](../../YiboVault/Docs/Forever-当前角色物品最小适配.md)通过，实机待验。

2026-12-27 CAP-001／004／009：YiboCrafting Forever 0.6.0、Mists 1.6.0 在账号页复用 `settings-workbench:2` 按钮及悬停并检查能力，制作角色选项显式用短名；YiboTransmog 三端沿用现有工作台。两插件复用 `localization:1`，最低 Core API15 不变。CoreNameIntegration、MerchantRecipes、HintsSpec 离线通过，实机待验。[角标契约](../../Docs/系列物品状态角标规则.md)共用内建图集，暂无通用状态渲染接口。

2026-12-27 YiboTodo Forever 0.1.0 工作树接入现有 API16，不升 Core API。CAP-001/004/005/007/009/010/011：短名、主题输入与下拉（计划编辑复用 CreateInput、CreateDropdown 及专业档案，模拟组词和账号页刷新）、页面/预览/工作台和独立入口、action.opportunities v1、GUID、双语资源、角色清理和专业档案。Core 仅扩展 Forever 目录与说明。真实清单模拟通过，客户端待验；[验收记录](../../YiboTodo/Docs/Forever-调查与交互.md)。

2026-12-26 CAP-004 `settings-entry:5`（Core Mists 1.28.0／Forever 0.18.0／Retail 0.15.0，API16 不变，未发布）：设置入口可选声明 `supportsMinimap`，Core 认领 `minimap-frame` 资源并在玩家勾选后创建小地图按钮，悬停沿用设置入口主题提示，点击沿用原左右键；未声明的 v4 入口仍拒绝小地图。「页面与入口」按声明显示小地图框，默认关闭。接入：YiboAutoOpen Mists 1.2.14／Forever 0.1.7（版本 5 时加小地图，最低门槛仍为 :4）；YiboMounts Mists 1.1.1／Forever 0.3.3（补 `supportsBroker`，:5 时加小地图）；YiboUI Forever 0.1.3（同 Mounts）；YiboTaskHub 1.1.0（Mists／Forever）为账号页 `taskhub` 补注册独立入口 `yth`（`account-entry:2` 可选，三通道显式默认关闭）。离线：Core `SettingsEntryMinimapSpec` 与全部 Core spec、AutoOpen EntrySpec、Mounts CoreRegistrationSpec、YiboUI Spec、TaskHub SummarySpec 通过；实机待验。

2026-12-25 CAP-001／004／009，YiboTransmog Forever 0.3.0／Mists 0.2.0／Retail 0.2.0 工作树（离线通过，实机待验）。CAP-001：`Pages:CharacterLabel` 显式传 `nameMode = "short"`，修复 B-005 的本插件条目，插件内无其它角色名显示或服务器拼接。CAP-004：账号页 `settings.CreateSettingsPanel` 接入设置工作台，新增能力检查 `settings-workbench:2`，最低 API 仍为 15。CAP-009：物品提示、任务汇总和设置文字新增 owner 资源，0 硬编码候选。物品 Tooltip 协调 Core 尚未提供，本插件在目标适配层自行挂钩（与 YiboVault 同时启用时各自追加，不互相去重），候选登记为[待合并 API 项 P-003](../../Docs/待合并API项.md)，不新增 Core API。[实施记录](../../YiboTransmog/产品讨论与开发方向.md#物品提示实施记录2026-12-25)

2026-12-19 CAP-004 YiboTaskHub 1.0.0（Mists／Forever）将业务设置挂在已有账号页 `taskhub`，由同一个设置目标承接侧栏及账号页的设置入口。最低 Core API16，写库前检查 `account-view:2` 和 `settings-workbench:2`，业务控件沿用 Core 主题及 owner 双语资源。HubPanelSpec 双端确认设置导航单项可点击、提醒可改、中枢外观与 Core 同步；记部分接入，实机显示及保存恢复待验。

2026-12-18 CAP-005／CAP-008／CAP-023 YiboTaskHub 1.0.0 工作树（Mists／Forever，未发布），部分接入，离线通过，实机待验。CAP-005：消费 `action.opportunities` v1 与 `action.targets` v1，重开已完成需求时向 Normalize 传 `restart = true`。CAP-008：经 Needs 提供 `action.demands` v1.1，统一菜单「加入行动中心」。CAP-023：作为 `display.feeds` 消费方的来源提供 `YiboTaskHub:hub`。CAP-004：账号汇总页仍用 Core 目录登记的 `taskhub`（`AccountView:RegisterPage`，角色准入与排序沿用 Core），Core `AddonCatalog` 的 TaskHub `supportedTargets` 增加 Forever，`Forever/Metadata.lua` 补帮助条目。已发现两处 Core 缺口，记作后续：动态内容框创建时不能指定初始收缩状态（TaskHub 暂用公开 `FloatingFrames:Collapse`）；`action.targets` v1 没有搜索方法（中枢面板无法按名称搜索添加）。

2026-12-17 CAP-024 新增 Core 能力 `npc-locations:1` 与 Core 自注册服务 `npc.locations` v1（Core Mists 1.27.0／Forever 0.17.0／Retail 0.14.0，API16，schema 13，工作树，未发布）。打开商人、训练师、银行、飞行管理员或对话时自采 NPC 位置，按 uiMapID 提供静态组按需加载接口（本版无静态表）。三端 `NPCLocationsSpec` 216 项及 Core 既有专项离线通过，实机待验；暂无业务消费方。接口见 [API-v16-NPC位置服务](API-v16-NPC位置服务.md)。

2026-12-16 CAP-011，YiboCrafting 双端配方 Tooltip 复用角色专业档案的 skillLevel／maxSkillLevel，有记录时在原生右列对齐显示。MoP NDui 适配需要把可见按钮映射到容器槽位，经原生 API 读取该槽位的物品 ID。Core 的整包物品 ID 查询不提供按钮或槽位关联。API15 和既有能力门槛沿用，双端离线通过，实机待验。[实现与验收](../../YiboCrafting/Docs/商人配方学习提示.md)

2026-12-16 CAP-001／009／011，YiboCrafting MoP／Forever 配方 Tooltip 接入 `character-display-name:1` 的 `Characters:DisplayName` 和 `GetDisplayColor`，角色准入复用专业档案，状态色复用 Core 主题。最低 API15，检查能力及方法后才初始化。双端离线回放通过，实机待验。[实现与验收](../../YiboCrafting/Docs/商人配方学习提示.md)

2026-12-16 CAP-004 字段拖拽排序。Core Mists 1.26.6／Forever 0.16.6／Retail 0.13.8（API15）提供 `account-field-order:1`，按页面和稳定字段 ID 保存顺序。主表、悬停和适用转置布局使用同一顺序。已接入角色档案、YiboAltoBoss（Mists）、YiboBuilds（Mists／Forever）、YiboCrafting（Mists／Forever）、YiboCurrency（Mists／Forever）、YiboLegendary（Mists）、YiboMail（Mists／Forever）、YiboNPCInteract（Mists／Forever）、YiboQuestBlocker 旧源码、YiboReputation（Mists／Forever）、YiboRoster（Forever）和 YiboTaskHub（Mists）。登记 `fieldOrder = 1`，Core 检查能力后启用；旧 Core 继续沿用原页面能力和启动门槛。角色身份及配方行标题等固定结构保留原位，只有独立业务视图的字段按各自投影消费顺序。货币目录通过排序专用清单接入，显隐继续由业务目录负责。拖动坐标复用 Core 客户端表面接口。共享工作台和各目标页面复用现有加载链、界面接口与存档身份。三端工作台离线、相关业务回归及统一构建预检通过，记部分接入，游戏内拖动命中、滚动、覆盖更新及退出恢复待验。[能力契约](API-v6-业务插件增量接入指南.md#111-账号字段排序account-field-order1)

2026-12-16 CAP-001／003／007／009／011，YiboCrafting Mists 1.3.5／Forever 0.3.5 工作树的商人配方提示复用 `Characters:GetCurrentID/GetAllCached/FormatName`、`ItemResolver:Parse`、`DataDomains:Get` 及 owner 中英文资源。最低 API14，继续校验 `characters:1`、`character-identity:1`、`character-name-format:1`、`item-resolver`（MoP 1／Forever 2）、`data-domains:1`、`localization:1`；Forever 沿用 `profession-profile:1`。商人商品槽位与 Tooltip 使用游戏界面入口，未增加 Core UI 契约。离线通过，实机待验，记部分接入。[实现与验收](../../YiboCrafting/Docs/商人配方学习提示.md)

2026-12-15，YiboHunterPets Mists／Retail 2.0.0 承接 YiboBeastPaths 的 CAP-001／002／004／007／009／010／013，仍记部分接入。离线兽栏与维护运行时分别检查 Core 就绪、API14 与所需能力；独立路线继续用同一组双语资源，Core 语言覆盖门槛为 API13 和 `localization:1`。继承 owner `YiboBeastPaths`、账号页 `yibo-beastpaths-offline-pets`、入口 `ybp-offline-pets` 与既有角色清理注册。新增改名提示复用 Core 客户端对话窗口，独立路线下回退聊天提示。真 Core 页面、设置宿主、重复注册和旧 Core 拦截离线通过；名称、页面、入口开关、实际角色存档恢复等仍待实机。路线解析与存档交接是插件自身职责。[双端验收清单](../../YiboHunterPets/Docs/Mists与Retail承接回归清单.md)

2026-12-13，YiboReputation Mists 1.10.0／Forever 0.4.0 关注与距崇拜。CAP-004／014：Forever 接入 Core 托管业务设置，和 MoP 共用主题控件、视口预算与角色分页。CAP-007：MoP 的离线差额详情使用既有角色身份能力并检查 `GetCurrentID`。CAP-009：新增提示使用各端 owner 中英文资源。最低 Core API14 沿用。双端源码、统一构建与安装包回放通过，游戏内设置与布局待验，记部分接入。 [实施与验收](../../YiboReputation/Docs/双端共享矩阵-实施与验收.md#2026-12-13-关注管理与距崇拜)

2026-12-12，YiboHunterPets Forever 1.0.0 F4 工作树补记（取代同日 0.1.0 条目的能力范围）。最低 API15，检查 `localization:1`、`characters:1`、`character-name-format:1`、`character-cleanup:2`、`account-view:2`、`account-entry:2`、`settings-workbench:2`、`basic-input:1`、`pixel-line:1`。新接入 CAP-001 角色名格式化、CAP-010 清理所有者（v2）、CAP-013 像素线、CAP-004 设置工作台业务设置；CAP-002／007／009 范围随界面扩大。存档改为账号级并按 Core 角色 ID 分猎人保存，Core 角色删除会同步清理。曾列入检查的 `account-character-admission:1` 实际未消费，已从检查中移除。TrackingSpec 与统一构建预检离线通过，实机待验，各 CAP 均记部分接入。[候选说明](../../YiboHunterPets/README.md) · [实施方案 §4.2](../../Docs/猎人宠物助手-产品与多端实施方案.md#42-界面形态2026-12-12-定稿)

2026-12-12，YiboHunterPets Forever 0.1.0 候选接入 CAP-002／004／007／009。最低 Core API15，检查 `basic-input:1`、`account-view:2`、`account-entry:2`、`characters:1`、`localization:1`。复用 Core 统一页面、控件、三通道入口、当前角色 ID 和 owner 语言。每角色追踪目标由插件自有存档保存，Core 账号缓存清理范围不包含该角色文件。真 Core 离线链路通过，客户端与双语实机待验，记部分接入。[候选说明](../../YiboHunterPets/README.md)

2026-12-10 CAP-004 入口默认值更正：上一条记录中“新业务入口默认只开内置条”的说法作废。用户决定，所有业务插件（现有和以后新增）的入口仍要注册，但小地图、Broker、内置条默认全关，注册时须显式写全 `defaultChannels`；设置入口设 `defaultBuiltinBar = false`。Core 自身入口仍默认开小地图与 Broker，内置条总开关仍默认关，Core 代码不变。本次改动：YiboRoster 改为全关；YiboAutoOpen 双端设置入口的内置条默认值改为关闭（只影响没有已保存选择的新用户，Mists 1.2.12／Forever 0.1.5 的 CHANGELOG 已记录）；YiboAltoBoss 双端、YiboLegacy Forever 原本依赖隐式全关，YiboBuilds Mists 原本用 `defaultMode = "none"`，这些都改为显式全关，行为不变。各插件专项及构建预检通过，实机未验。

2026-12-10 CAP-004／CAP-009：Core 三目标共享主窗口侧栏按页面用途归组，YiboRoster Forever 0.1.1 已由 Core 登记到「账号与角色」，账号页实机验收仍待完成。继续使用 API15、`account-view:2`、`settings-workbench:2` 和 Core 中英文资源。该展示单元继续使用既有业务注册契约。三目标双语离线专项和设置工作台回归通过。[分组规则](UI视觉系统与页面准则.md#账号主窗口侧栏)

2026-12-07 CAP-001／CAP-004／CAP-011 YiboCrafting 双端角色下拉、对照与详情按 Core 短名显示，角色与专业双向筛选沿用 Core 专业档案和各端配方快照。MoP 改用 Core `CreateBusinessTabs` 并在 API14 启动校验中补查该方法，Forever 单矩阵复用 Core 分页。双端专项离线通过，实机待验，记部分接入。[筛选与验收](../../YiboCrafting/Docs/配方来源筛选.md#2026-12-07-双端角色与专业筛选)

2026-12-07 CAP-005／CAP-002／CAP-004／CAP-009 YiboBuilds 和 YiboCrafting 双端接入装备提升联动。Crafting 通过 Core `business-services:1` 注册 `crafting.recipes` 1.0，Builds 按契约版本发现并订阅服务变化。角色使用 Core 稳定 ID、可见范围和名称格式，入口使用 Core 账号导航与主题，新增中英文使用各插件 owner 资源。沿用 Builds API15、Crafting API14。双端实际清单和统一构建通过，实机待验，记部分接入。[契约与验收](../../YiboCrafting/Docs/Builds装备提升联动.md)

2026-12-07 CAP-004／CAP-009 YiboCrafting MoP 1.3.3／Forever 0.3.3 工作树的来源类型与核实状态复用 Core 账号页下拉、控件样式及 owner 中英文资源。沿用 API14 和既有页面能力，来源语义由 Crafting 的目标目录提供。双端实际清单专项与统一构建通过，新控件待实机验收。[实施与验收](../../YiboCrafting/Docs/配方来源筛选.md)

2026-12-07 CAP-001／004／014 角色列按内容测宽。Core API15 工作树为既有表头测宽添加 `compact` 选项，为既有变宽分页添加可选当前角色 ID。Crafting、Currency、NPCInteract 双端按角色测量显示宽度，沿用各自的 API／能力门槛并在启动时检查实际调用的方法。Reputation 双端恢复共用表头测宽和等宽分页，使用 `GetCharacterMatrixColumnWidth`、`FitRepeatedColumnWidth` 与 `GetColumnPage`。离线回放与统一构建预检通过，实机显示、翻页和悬停待验。 [接口](API-v5-业务插件接入指南.md)

2026-12-06 CAP-005／CAP-002／CAP-004／CAP-009 YiboCrafting 双端在配方详情接入 Vault 库存。通过 Core `business-services:1` 发现 `vault.items` 1.1+ 及子能力，消费 1.3 的背包覆盖状态。Crafting 检查 Core API14、契约查找／调用和订阅清理方法，Vault 的 API15 门槛沿用。角色与份数使用 Core 下拉和数字输入，中英文显示由 Crafting owner 资源提供。晚注册、注销及库存更新通过 Core 事件刷新详情。双端真实清单中英文回放、Vault 计数及 Currency 联动回归通过，实机待验，记部分接入。[契约与验收](../../YiboCrafting/Docs/材料缺口与Vault联动.md)

2026-12-06 YiboCrafting MoP 1.3.1／Forever 0.3.1 工作树复用 CAP-003 的 `ItemResolver:Parse` 精确解析成品链接，详情用 `GetInfo`／`Request` 按需解析物品名并在关闭时取消等待；分别保留 `item-resolver:1`／`item-resolver:2`，显式校验方法，最低 API14。CAP-001／002／004／009 沿用 Core 角色名、输入、账号页和滚动及 owner 双语资源，账号学习聚合由 Crafting 负责。离线双端实际清单回放与统一构建通过，实机待验，记录为部分接入。[验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md#2026-12-06-成品查询与配方详情)

2026-12-05 CAP-004／CAP-018（Core 1.23.0／0.13.0／0.12.0 工作树，API15 不变，未发布）：设置工作台的宽度利用改为按实测自适应。字段清单自动多列；页面与入口在宽窗口下分块并排；常规、窗口的分区通过 `Form:Sections` 并排。`settings-workbench:2` 的接口和设置键不变，业务插件无需改动。档案金币去掉「~」，双倍经验去掉「上次」并新增休息图标。档案 provider 的 state 契约不变，只是不再显示。`friend-presence:1` 不变，Core 新增内部的 `GetDisplayStatus()`，用于在其他插件盖住暴雪好友列表时给出提示。离线验收通过，实机待验。

2026-12-04 CAP-004 新增 `settings-workbench:2`（Core 1.22.0／0.12.0／0.11.0 工作树，API15 不变，未发布）：Core 设置拆为七页；页面与入口、字段与悬停重做；角色档案的会话筛选移到页面工具栏；旧深链 ID 保持可用。业务接口不变，没有插件需要修改。离线验收通过，实机待验。[详情](#cap-004账号页面入口与设置接入基线)

2026-12-03 CAP-016 新增 Core 能力 `adaptive-choice:1`（API15 不变，Core Mists 1.17.0／Forever 0.7.0／Retail 0.6.0 工作树，未发布）：`Theme:CreateAdaptiveChoice` 把同一组单选项在宽度够时显示为分段按钮、放不下时改为 Core 下拉框，与角色列「放得下就展开」规则一致，由用户要求收归 Core。三端 AdaptiveChoiceSpec 72 项通过，实机待验。[接口](API-v15-自适应单选.md)

2026-12-03 CAP-004／009／016 YiboLegacy Forever 0.1.3 工作树按兄弟插件约定重排账号页，部分接入。移除自绘左侧角色栏；角色只以 Core 角色表头列出现在需要比较角色的页面（挑战·全部／专业／冒险、配点），地下城、团本、PvP、职业和奖励不带角色列；账号点数摘要放在页签行。挑战分类改用 CAP-016 `adaptive-choice:1`，删除插件内的页签／下拉切换实现；最低 API 提高到 15 并检查该能力与 `CreateAdaptiveChoice`，缺失时在写库前停止（回放覆盖 API14 Core 与缺能力两种停止路径）。悬停高度按实际行数计算，回放断言不出现纵向滚动条。新增文本均为 owner 中英文资源。样本回放、全仓库语法、双构建与语言检查通过，客户端待验。[0.1.3 记录](../../YiboLegacy/Docs/客户端取证与接手说明.md#013-按兄弟插件约定重排页面待实机)

2026-12-03 CAP-004／009／013 YiboLegacy Forever 0.1.2 工作树按 v2 设计重做账号页（左侧角色栏＋挑战／配点／奖励三页签＋挑战二级分类＋紧凑悬停），部分接入。新增显式检查 `account-surface-budget:2` 与所用 Theme／AccountView 方法，最低 API 仍 14；角色列宽、分页、表头、当前角色描边、页签、下拉、输入和复选框全部复用 Core，新增文本均为 owner 中英文资源。Core 没有进度轨道控件，奖励进度条在插件内绘制，未修改 Core。样本回放、构建和语言静态检查通过，客户端待验。[0.1.2 记录](../../YiboLegacy/Docs/客户端取证与接手说明.md#012-v2-页面代码完成待实机)

2026-12-01 CAP-004／附着面板：YiboNPCInteract（MoP 4.0.0／无限 1.0.0 工作树）成为 `attached-panel:1` 的首个使用者，状态为部分接入。启动门槛为 API15 + `attached-panel:1` + `Core.AttachedPanel.Register`，注册 `YiboNPCInteract.npc`（宿主 GossipFrame、QuestFrame，关闭宿主后保留），任务行只用 Core 文本、复选框、行色和像素线。Core 未改动。离线 NPCPanelSpec MoP 48 项、无限 51 项和两端构建预检通过，实机待验。[规划第 3 步](../../Docs/YiboNPCInteract-产品规划.md#5-开发顺序)

2026-12-04 CAP-004／CAP-009：YiboNPCInteract 双端服务排序接入既有 Core 设置工作台和 Theme 下拉控件。类别沿用 NPC 面板的语言资源，设置和调试文字使用同一 owner 的中英资源。沿用 API15、`basic-input:1`、`localization:1` 和已声明的其它能力门槛。基线 Core 离线回放与构建预检通过，实机待验。[产品规划](../../Docs/YiboNPCInteract-产品规划.md)

2026-12-01 CAP-009／关于页：`AddonCatalog` 条目新增可选 `installName`，`AddonStatus:Get(name, installName)` 向后兼容，关于页按安装目录读取状态与打包版本。首个使用者为 YiboNPCInteract（Core 内部 owner 仍为 `YiboQuestBlocker`）。Core 回归通过，实机待验。

2026-12-01 CAP-004 新增 Core 能力 `attached-panel:1`（API15）：业务插件在暴雪原生窗口旁放置入口按钮与展开面板，外框、标题栏、滚动、空态、定位、跟随宿主和生命周期均由 Core 提供，业务只渲染内容。首个使用方 YiboNPCInteract（待接入）。离线 AttachedPanelSpec 63 项与三端构建预检通过，实机待验。[接口](API-v15-附着面板.md)

2026-11-18 YiboMail Forever发件扩展：CAP-003接入既有item-picker:2/CreateItemPicker，CAP-007接入character-identity:2与account-identity-context:1用于联系人/规则；API13及对应能力/方法在写库前检查，不保留并行回退。CAP-004/009继续复用托管页面/设置和owner资源。Vault Forever经Core.Contracts消费mail.items v1.1离线角色在途；未新增Core公共API。真实Mail/Vault清单发送/失败/在途与隔离、双目标规则专项及缺依赖回归通过；金币发送继续客户端原生确认。实机与覆盖恢复待验，部分接入。见[Mail整体记录](../../YiboMail/Docs/Forever-整体适配方案-2026-11-17.md)。

2026-11-30 CAP-004 前端候选 YiboTodo Mists 1.3.1 沿用 API14、Core 实际滚动视口与按宽分页，根据当前页角色列与图标列的实际需求分配余量。布林顿仅通过插件原有安全按钮响应当前角色，悬停采用已有本地化字典，CAP-009 增加同键中英文提示。MoP 构建与双语布局离线回放通过，实机待验。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#mop-账号待办的页宽和布林顿-4000)

2026-11-30 CAP-004 前端候选：Mail（Mists 1.5.0-api1／Forever 0.4.0-api1）与 Vault（Mists 1.5.0-api1／Forever 0.9.0-api1）以 GetScrollSurfaceWidth 核算本次实际内容所需的滚动槽。两者要求 API14 和 account-surface-budget:2，并在写库前检查方法。Vault 页签与 TaskHub Mists 0.7.0 列宽复用 Theme 字宽测量和托管视口。CAP-009 沿用现有文本。此范围离线回放和构建预检通过，客户端待验，记部分接入。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#行动中心邮件与物品总览的空间分配)

2026-11-30 CAP-004 前端候选沿用 Core 页内尺寸预算及分页契约。Core 档案先按紧凑尺寸分页再将余量用于身份和地点。Builds MoP 角色列表、天赋和雕文继续通过原有 Core 视口预算与 Theme 字宽计算实现按内容分配；CAP-001 沿用 FormatName 和既有角色身份，跨服列表将角色与服务器分行显示。原 API 与能力门槛保持，实机待核对。[规则](Core-0.3-窗口尺寸与溢出契约.md#67-主窗口空间分配)

2026-11-30 CAP-004 前端候选：Builds、Crafting、Currency、Mail、QuestBlocker、Reputation、TaskHub、Vault 在触及的业务工具栏沿用现有 Core Theme:CreateButton 契约与原有 Core 版本门槛，按用途采用 view／primary／secondary 等共享样式。部署至本机测试的 Forever 联接已核对；新增样式实机待验，记部分接入。CAP-009 无新增玩家文本。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#业务工具栏样式接入)

2026-11-30 前端候选 CAP-004：AltoBoss 双端页签改用 Core UITheme.CreateBusinessTabs，沿用 API14 并在 Core 就绪检查中补查该方法；Forever 的外层模块名复用 CAP-009 的 FOREVER.TITLE，目标页签仍用原有资源。Builds Forever 装备／天赋及保存／刷新、Mail 共享收件显示方式、Vault MoP 仓储及 Forever 公会银行页签经既有 Theme:CreateButton 使用统一样式。后者沿用原有 API 和 Theme 方法契约。接入部分待实机验收。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#共享工具栏与模块入口)

2026-11-29 YiboCrafting Forever 0.3.0 通过 CAP-003 的 `item-resolver:2` 读取和按需请求物品信息，复用 CAP-004 的矩阵与悬停以及 CAP-009 双语资源。配套 Core Forever 0.4.0 / API14，基础能力缺失时在写库前停止。离线回放通过，客户端悬停和覆盖更新待验。[验收记录](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md#配方悬停与名称目录)

2026-11-30 CAP-002／004 前端候选复用现有角色下拉和 Core 视口度量。Builds、Vault 双端与 Mail MoP 按同一视口断点切换角色名单和下拉，现有 API14、目标入口与存档沿用。离线回放、预检和联接核对通过，客户端布局待验，记部分接入。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#窄窗角色切换)

2026-11-30 CAP-001／002／004 前端候选将角色名职业色统一到 UITheme，并给角色下拉选项补齐职业标识。BeastPaths、Builds、Crafting、Mail、TaskHub、Vault 的直接取色调用随现有 Core 门槛核对实际方法。离线回放覆盖已接入表面，实机待验，记部分接入。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#角色名职业色)

2026-11-30 CAP-002／004 前端候选的按钮与下拉采用可选角色样式。Builds、Crafting、Mail、Vault 双端以及 BeastPaths、TaskHub MoP 使用既有选择控件，沿用版本门槛和业务回调。旧版控件仍执行既有选择逻辑。离线回放及构建预检通过，实机待验，记部分接入。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#角色选择样式)

2026-11-30 CAP-002／004 前端候选继续使用现有 UITheme 下拉控件。下拉可标出不可选项，旧 Core 上 Vault 回调也拒绝选择未扫描分栏。Vault 双端、TaskHub MoP 和 Builds MoP 沿用 API14，检查现有下拉方法及适用能力，新增文字使用各 owner 中英文资源。Core 将标题栏菜单纳入悬停命中范围。离线回放与预检通过，实机待验，记部分接入。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#控件选择)

2026-11-30 CAP-004 前端候选沿用 Core UITheme 的布局度量、页签、下拉菜单、托管设置和滚动接口。MoP／Forever 页面采用共享首层边距及页内分组间距，现有 API、能力门槛与加载入口沿用。本轮只涉及布局，离线回归通过，实机视觉待验，记部分接入。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#双端间距)

2026-11-30 CAP-004 前端候选统一 Core 的直接页签与紧凑互斥控件。AltoBoss、Builds、Crafting、Currency、Mail、Reputation、TaskHub、Vault 在涉及范围内沿用 CreateBusinessTabs 或 CreateButton 的既有契约及最低版本。CAP-009 的 Builds 更新操作沿用 owner 双语资源。离线验证与构建预检通过，客户端待验，记部分接入。[验证范围](../../_NonRelease/CoreEnglishLayout/README.md#分段页签与三页布局)

2026-12-05 CAP-004 统一转置入口。字段清单用细竖线区分页面列表和勾选列组。Core「字段与悬停 → 行列布局」收集已注册的页面布局，覆盖 MoP 首领追踪和双端货币总览。沿用 `settings-workbench:2`、`viewModes` 与现有存档键，插件继续使用已有接口。Core 三端中英文离线设置检查、货币与首领追踪相关离线回放通过，实机待验。[界面准则](UI视觉系统与页面准则.md#12-统一设置工作台)

2026-12-05 YiboCurrency（CAP-004／009，MoP 1.1.5／Forever 0.2.2 工作树）。Core 统一工作台托管货币目录设置，字段页仅管理悬停布局。主窗与悬停货币目录选择由业务插件保存。要求 API13、`settings-workbench:2`，沿用 owner 双语资源。自定义目录继续复用 CAP-003。双端离线、构建和临时包内容核对通过，实机待验。[双端验收](../../YiboCurrency/Docs/双端货币目标-第三批验收.md#2026-12-05-双端货币显隐和悬停布局)

2026-11-28 Currency（CAP-001／004／009，MoP 1.1.4／Forever 0.2.0 工作树）。Forever 主窗复用已有图文宽度、角色范围、表头、分页与单元格提示。继续使用 API13、既有能力门槛及 owner 双语资源。双端离线与包检查通过，新布局的实机范围待验。[双端验收](../../YiboCurrency/Docs/双端货币目标-第三批验收.md#无限服跨角色主窗与货币列宽)

2026-11-27 Currency Mists 1.1.3 工作树 CAP-004 接入既有 Core 图文列宽测量，仅用于至尊石系列悬停短名。API13 保持并检查实际方法。MoP 双语、Forever 回归及双目标构建预检通过，MoP 实机待验。[目录与显示验收](../../YiboCurrency/Docs/货币目录与显示管理-实施与验收.md#2026-11-27-mop-至尊石悬停名称)

2026-11-27 Currency Forever 0.1.9 工作树 CAP-004 接入 Core 图标加文字列宽测量，用于悬停金币字段，并在初始化检查实际方法。API13 和既有能力版本沿用。普通与转置单金币离线验证和双端构建预检通过，实机待验。[主窗复验与列宽](../../YiboCurrency/Docs/双端货币目标-第三批验收.md#主窗截图复验与金币列宽)

2026-11-27 Currency 第三批货币目标（CAP-005／CAP-008／CAP-009，Mists 1.1.3／Forever 0.1.9）。既有 action.targets v1.1 和 Core 操作绑定接入 Forever，沿用 API13 及可选目标能力。双端离线通过，Forever 的消费端尚未接入，当前范围为部分接入。[第三批验收](../../YiboCurrency/Docs/双端货币目标-第三批验收.md)

2026-11-27 Currency 第二批设置共享（CAP-003／CAP-004／CAP-009，Mists 1.1.3／Forever 0.1.9 工作树）。共用 Core 物品选择与确认、动态主窗字段、悬停列分页和语言服务。API13 及能力版本沿用，Forever 入口补查字段读写、确认和按宽分页方法。本次接入范围部分接入，双端离线与构建通过，实机待验。[第二批验收](../../YiboCurrency/Docs/双端设置与悬停转置-第二批验收.md)

2026-11-27 Currency 第一批表格共享（CAP-001／CAP-004／CAP-009，Mists 1.1.3／Forever 0.1.9 工作树）。Forever 共用 Core 角色表头、颜色、列宽、分页与滚动视口，动态字段补查 `account-dynamic-fields:1`，沿用 API13、`account-surface-budget:2` 和语言服务。双端离线回放与构建通过，本批新增接入范围为部分接入，实机待验。[双端验收](../../YiboCurrency/Docs/双端目录与表格共享-第一批验收.md)

2026-11-18 YiboMail Forever收件表面：CAP-003复用Core.ItemConfirmation:Show完成批量退信/空信删除确认，API13与既有能力保持，初始化对collect增加Show方法检查，缺失在业务写库前停止；CAP-004/007/009沿用托管账号页、GUID与owner语言。真实目标清单UI安装/缺依赖/队列和退信离线通过，客户端确认与操作待验，记部分接入。见[Mail整体记录](../../YiboMail/Docs/Forever-整体适配方案-2026-11-17.md)。

2026-11-13 YiboBeastPaths 1.9.0：离线兽栏 CAP-001／002／004／007／009／010 按 API13 和所需能力接入角色格式、Core 输入下拉、托管页面／预览／入口、身份、owner 双语及清理 owner；角色选择检查 `basic-input:1` 和公开下拉方法。仍为**部分接入**：两端正向观察及退出重登恢复已实机验证，完整性仍未确认；真实旧档升级、部分客户端路径和双语验收待做。两目标真实 Core 合成数据页面及幂等／错目标离线检查通过；见[采集判据审查](../../_NonRelease/_Archive/YiboBeastPaths/Docs/1.9-采集判据审查-20261113.md)。下列旧版“待接入”行按历史范围理解。

2026-11-11 CAP-004 新增 `account-surface-realm-scope:1`。Forever Builds、Crafting、Currency、Mail、Reputation 声明范围只作用于入口悬停，Vault 声明只作用于仓储主窗。六个消费者在写库前检查能力，Core API13 保持。共享 Core 界面适用于 Mists、Forever、Retail。各目标既有清单及默认包清单、写库保护、Core 就绪、一次初始化、SavedVariables 身份、引用和旧文件覆盖路径保持。Forever 更新版本，其他目标通过回归和构建预检。292 项合批模拟及单角色真实存档回放通过，覆盖实机与切角色待验。见[范围契约](API-v5-业务插件接入指南.md)。

2026-11-25 CAP-004 提供 `account-surface-realm-scope:2` 批量服务器准入，原有范围消费者继续支持版本 1。YiboTaskHub Mists 启动前要求版本 2。33 角色存档回放验证开页不再逐角色调业务提供方，实机待验。见[范围契约](API-v5-业务插件接入指南.md)。

2026-12-05 CAP-001／004／009 复核 YiboMail Forever `0.4.15-api1`。账号邮件页及悬停退出 `account-surface-realm-scope`，MoP `1.5.3-api1` 继续声明并检查版本 1。角色显示复用 Core `FormatName` 的省略服务器选项，邮寄地址由 Mail 的 Forever 适配器处理。双语输入提示沿用 `localization:1`，静态检查和双端回放通过，客户端待验。[无限服台账](../../Docs/无限服适配与发布验收台账.md)

2026-11-11 Vault Forever 0.6.3-api1 主窗复用 CAP-002 输入、CAP-003 物品解析、CAP-004 托管页和下拉、CAP-007 GUID、CAP-009 双语资源。API13 和能力版本沿用，启动补查公开下拉方法。3145 项 Forever 模拟和双目标构建通过，实机待验。

2026-11-27 Vault 主窗第三批，MoP 1.4.0-api1 搜索名称接入 CAP-003 的 `ItemResolver:GetInfo`，与 Forever 0.8.0-api1 共用名称／ID 匹配和持有者归组。沿用 API14、`item-resolver:1` 及启动方法检查。CAP-002／004／007／009 继续使用公共输入、页面与控件、角色身份及既有语言资源。两端规格、构建及安装包干净和覆盖回放通过，游戏内交互待验，CAP-003 部分接入。[实施记录](../../YiboVault/Docs/Forever-MoP基线接入-2026-11-20.md#2026-11-27-共用主窗浏览与搜索)

2026-11-28 Crafting Forever 0.2.0 全目录主窗复用 CAP-004 的 Core 复选框与文字测量、CAP-009 的 owner 双语资源，以及 CAP-011 的权威专业档案判定角色是否拥有专业。沿用 API14 和现有能力门槛，启动补查控件和测量方法。155 项旧档回放、MoP 回归及双端构建预检通过，新增调用待实机验收。[全目录与验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md#2026-11-28-无限服主窗浏览全专业目录)

2026-11-11 Crafting Forever 0.1.4 配方悬停矩阵复用 CAP-002 输入、CAP-004 服务器范围和列分页、CAP-007 GUID、CAP-009 语言、CAP-011 专业档案。API13 和能力版本沿用，增加公开方法门槛。108 项 Forever 模拟和双目标构建通过，实机待验。

2026-11-11 Currency Forever 0.1.8 复用 CAP-004 范围、列分页及悬停字段设置、CAP-007 GUID 和 CAP-009 语言。通过现有 `character-archive.fields` Provider 接入档案金币，初始化查 `character-archive-providers:1`、`business-providers:1` 与实际方法。Core API13 保持，未增加公共契约。118 项 Forever 模拟、档案和 MoP 余额回归通过，实机待验。

2026-11-11 Mail Forever 0.1.3-api1 和 Reputation Forever 0.1.8 复用 CAP-004 托管预览和服务器范围。Mail 注册摘要字段，Reputation 使用 Core 列分页并检查公开方法。两者继续复用 CAP-007 GUID 和 CAP-009 语言，API13 与能力版本沿用。Forever 90／138 项模拟和双目标构建通过，实机待验。

2026-11-11 Builds Forever 0.1.19 在 CAP-004 既有托管预览和字段设置上注册装备槽列，继续用 CAP-003 物品解析、CAP-007 GUID、CAP-009 语言。API13 与能力门槛沿用。136 项 Forever 模拟和 1057 项 MoP Core13 回归通过，实机待验。

2026-11-10 Builds Forever 0.1.18 移除装备对照调用及其专用 `item-picker:1` 要求。CAP-003 继续用于物品解析，CAP-002／004／009／010 继续用于树内输入、托管窗口和入口、双语资源及缓存清理。Reputation Forever 0.1.7 通过既有 CAP-004 预览投影显示关注项，无新 Core 契约。API13 不变，双端离线通过，新客户端交互待验。

2026-10-28 YBP1.8.3：CAP-002／004／009既有共享输入、设置／维护页与owner语言调用开放Retail；最低API13及能力版本不变，Core无运行代码变化。两目标真实Flavor入口988项、中英文四页签91动作模拟及26文件语法通过，Retail新增交互与Mists简短回归待验，记为部分接入；离线兽栏仍待接入。见[本轮记录](../../_NonRelease/_Archive/YiboBeastPaths/Docs/Retail-Core维护接入-1.8.3.md)。

2026-10-27 Core R5：文档与台账收尾完成，见[R5验收](R5-文档与台账收尾验收.md)。CAP-001／004／007／009／010公开实现及最低API13／能力版本不变；R4仅新增Retail／Mists指定包的基本页面、声明覆盖、reload／完整退出恢复和原环境恢复证据，不把全部能力路径、英文／手动语言、宿主／战斗／IME等未验范围记为通过。Forever实机保留待测，整体未判定可发布；YBP离线兽栏仍待接入。按追加授权恢复误删源文件后15插件语法及适用回归通过，原5组失败和1条诊断保留，未发布。

2026-10-26 AltoBoss／Hub SW进度：CAP-003复用Core.ItemConfirmation进行本周期确认及撤销；CAP-004复用Core托管目标编辑器按钮；CAP-008经Core.Contracts消费AltoBoss action.targets:1.2的actions、ConfirmCycle／RevokeCycle，状态仍由AltoBoss唯一拥有；CAP-009新增owner中英文状态／确认资源。无Core运行代码或最低API13变化；事件归Mists，周期合并及Hub操作归Common。RaidProgress40、目录编辑468、身份33项四语言组合及相关回归通过，新增客户端行为与覆盖安装待验，详见[SW取证与确认](../../Docs/行动中心-SW锁定取证与本周期确认.md)。

2026-10-27 Core R3：CAP-001名称、CAP-004页面／准入／设置／三通道／预览／预算、CAP-007轻量身份、CAP-009 owner语言、CAP-010清理v2完成面向YBP离线兽栏的公共支持契约验证，详见[API13基线](API-v13-YBP离线兽栏公共支持契约.md)及[R3验收](R3-YBP离线兽栏公共契约实施验收.md)。2463项三目标合成消费者专项、适用Mists／Forever回归和三目标构建校验通过；生产字节、API13及能力版本不变，没有新公共接口。YiboBeastPaths的离线兽栏在上述各项均为“待接入”，当前仅测试owner CoreR3Consumer消费；既有路线／维护调用与最低要求不变。无业务输入／物品／跨业务消费需求，CAP-002／003／005／008／011不因本次夹具新增YBP接入；未触及的既有实现不改写状态。真实YBP提示／保存／恢复／客户端UI及R4最终包仍待，扩展旧夹具失败保留，未发布。

2026-10-27 Core R2-01／02：Retail0.1.0／API13／schema11接入32项共享基础设施，最小目录identity域和身份／等级两字段；不提供专业／位置／装备／日历或宠物业务。CAP-001／003／004／005／007／009／010相关实现按目标登记，既有能力版本不变，Mists／Forever各33项回归通过。115项Retail专项、213项三目标计划和索引／消费者回归通过；正式服源码就绪、独立存档归属、轻量身份、幂等和中文各页获用户确认。完整物品／宿主／语言／恢复／最终包及旧夹具仍待。见[验收记录](R2-01-02-Retail目标与构建实施验收.md)；YBP仅有既有路线元数据，离线兽栏未新增接入，业务最低要求未改变。

2026-10-27 Core R1-09：CAP-003物品失败文案、CAP-004状态／版本展示、CAP-009语言及CAP-005／007／010相关公开契约完成收尾，见[当前共享底座契约](API-v13-R1共享底座兼容与失败契约.md)与[验收记录](R1-09-文案与契约文档收尾验收.md)。新增6个双语key，563key静态审查无缺译／格式错／重复，791项自动／手动语言及失败路径专项和双目标回归通过。API13、能力版本及业务最低要求保持；item-picker当前v2、单项v1兼容门槛已明确。没有业务运行代码或接入状态变化；YBP兽栏和Retail未接入。旧夹具及新增实机／最终包继续待验。

2026-10-27 Core R1-07／08：CAP-004窗口／入口／设置／档案字段、CAP-005通用契约、CAP-007轻量角色身份、CAP-009语言、CAP-010清理所有者相关公共实现和证据完成本轮复核。目标元数据限定目录／帮助／期望owner，历史owner及pending保留；修复页面注销后新注册的Create和活动预览生命周期，现有重复／冲突契约保持。389＋465项专项及双目标／消费者回归、构建计划通过，扩展旧夹具与新增实机待验，见[验收记录](R1-07-08-目标元数据与通用契约实施验收.md)。API13、能力版本、业务最低要求和运行调用不变，没有新增业务接入；YBP兽栏和Retail未接入。

2026-10-27 Core R1-05／06：CAP-002基础输入、CAP-003公共物品、CAP-004窗口／入口／确认的原生查询通过内部目标surface集中；CAP-009复用现有本地化资源。API13、各能力版本及消费者最低Core要求不变；业务运行代码没有新增接入。192项专项与双目标／消费者回归、构建计划及语法通过，扩展旧夹具阻塞与新增实机待验，见[实施验收](R1-05-06-公共物品与UI原生边界实施验收.md)及[物品API补充](API-v7-物品选择与基础输入.md)。YBP业务及Retail未接入，不将内部机制记为它们已完成。

2026-10-22 Mail MoP1.3.0：包含既有退信与刷新修复，用户确认刷新修复实机通过并授权提交推送打包；沿用API13及CAP-003／007／009，无新增Core能力要求。其余专项及发行检查保留待验。

# Core 公共能力迁移台账

2026-12-10 CAP-022 新增 Core 能力 `charts:1`（API15 不变，Core 工作树，未发布）：`Theme.Colors.chart` 图表 token、分类登记（预登记共享域 `transmog-source`），以及指标卡、迷你走势、条形列表、柱线、构成条、热力矩阵 6 种控件，三端清单在 `UI/Theme.lua` 后加载 `UI/Charts.lua`。`ChartsSpec` 234 项、`AdaptiveChoiceSpec` 回归 72 项离线通过，实机待验。分享卡片未实现。接口见 [API-v15-数据图表](API-v15-数据图表.md)。

2026-12-10 CAP-004／CAP-011：YiboRoster Forever 0.1.0 工作树注册 Core 独立入口 `yrs`，部分接入，待实机。按同日修订的 AGENTS.md「统一入口与账号视图」，新业务插件必须注册入口，默认只开内置条；此前已注册的入口保持原默认。Roster 新增检查 `account-entry:2`、`settings-workbench:2`，悬停按规划类插件规则显示，接入细节见 CAP-004 表。Core 代码未改动。

2026-12-09 新插件 YiboRoster Forever 0.1.0 接入（部分接入，待实机）：最低 API15，检查 `localization:1`、`characters:1`、`character-display-name:1`、`character-cleanup:1`、`account-view:2`、`data-domains:1`、`profession-profile:1`、`target-features:1`、`events:1`、`pixel-line:1`、`adaptive-choice:1`、`basic-input:1` 及实际调用的方法，不满足时写库前停止。复用 CAP-001 显示名、CAP-004 账号页面／行分页（借用列分页接口）／设置工作台「数据与缓存」、CAP-007 角色 ID 关联、CAP-009 owner 中英文资源、CAP-010 清理所有者（删除角色时把已保存方案中的行标为“角色已不存在”）、CAP-011 专业档案、CAP-016 自适应单选、CAP-019 主专业位数。未注册入口，CAP-002 仅用于方案重命名输入，CAP-003／005／008 不适用。待 Core 支持：行分页接口。UI 冒烟 657 项与引擎 1221 项离线通过。[实现记录](../../YiboRoster/产品讨论与开发方向.md#12-实现记录forever-010)

2026-11-26 YiboBuilds 护甲片来源补齐。Forever 0.3.1 和 Mists 1.6.1 的角标、悬停或详情复用 CAP-003 ItemResolver 和 CAP-009 owner 语言。MoP 在 API14 下新增 `item-resolver:1` 和已使用方法检查，Forever 保持既有能力门槛。Forever 轻型显示有客户端确认，扩展目录及 MoP 新展示通过离线回归，待客户端验收。 [双端来源与验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md#2026-11-26-双端护甲片来源目录)

2026-11-26 YiboBuilds Forever 0.3.1 的护甲片角标与详情复用 CAP-003 ItemResolver 读取物品名与图标，以及 CAP-009 owner 中英文资源显示专业。增强 ID 与来源物品的本服映射归 Builds。Core API14、item-resolver:1 和 localization:1 门槛沿用。Forever 169 项模拟和双端构建预检通过，新增标识待客户端复验。 [来源与验证](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md#2026-11-26-已安装护甲片来源)

2026-11-26 YiboBuilds Forever 0.3.1 恢复的工作台继续接入 CAP-001/002/003/004/007/009/010/013/014，复用 Core 角色名称和 GUID、输入、物品解析、统一窗口及悬停字段、owner 双语、角色清理、像素线及视口预算。最低 API14，保留 `localization:1`、`account-surface-budget:2` 等现有能力检查，并核对矩阵表头及预览配色方法。构筑存档和本服附魔流程由 Builds 管理。MoP 1.6.1 仅修复悬停设置的读取，能力要求沿用。离线回归通过，恢复区域的客户端语言、排版及交互记为部分接入、待实机。详见 [构筑恢复与验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md#2026-11-26-统一窗口基线上的构筑恢复)。

2026-10-27 Core R1-03／04：角色身份与位置原生绑定经内部Client边界接入，Mists专业／装备／专精迁至目标目录，目标字段集合及旧槽映射拆出，失败读取保留域与旧profile及时间；known空快照仍可替换。133项专项、143项入口、334项启动、69项双端、268项七业务联合、92项专业消费者及其它角色／清理／业务回归通过；构建计划142＋148项通过，新实机待验。CAP-001／004／007／009／010／011适用公共实现与证据见[验收记录](R1-03-04-角色身份与数据域实施验收.md)；API13、能力版本及业务最低Core要求不变，没有新增业务接入。Retail未接入，前阶段及R0机器基线保持历史快照。

2026-10-27 Core R1-01／02公共底座保护：API13及现有能力版本保持，Mists／Forever均增加显式目标／生命周期与候选存档预检；CORE_READY在必要初始化与提交成功后单次隔离通知，失败保留存档并允许重试。CAP-004窗口／入口、CAP-007角色身份、CAP-009语言、CAP-010清理所有者相关底座回归见[实施验收](R1-01-02-启动与存档预检实施验收.md)；业务插件调用与最低Core要求无变化，未增加已接入插件。334项专项与两端／联合模拟通过，新增实机仍待；Retail未接入，不将共享机制存在记为正式服能力可用。

本轮Hub搜索与SW身份复核：CAP-003/004保留Core输入框生命周期，Hub筛选不再隐藏活动输入框；CAP-008由AltoBoss统一Mists TBC难度及历史目标identityAliases，Hub添加/查找/复制和投影复用同一来源；CAP-009新增175/176中英文资源。无Core运行代码或最低能力版本变化。33项四语言组合、458项目录夹具、20项列投影及相关专项通过，真实客户端和覆盖安装待验，详见[实施记录](../../Docs/行动中心-搜索焦点与副本身份一致性.md)。

2026-10-25 副本目录及Hub内添加：AltoBoss2.8.3／TaskHub0.6.1工作树，CAP-004复用Core搜索/单选/多选/分组/分页，CAP-008通过boss.target-catalog及action.targets元数据完成Hub内部目录选择，CAP-009新增owner资源及Mists目录名称。最低API13和能力版本不变，无Core运行代码变化；目录API/静态事实位于Mists、组合与Hub界面位于Common。456项四语言组合及相关专项通过，来源缺失/不兼容/晚注册已模拟，真实客户端和覆盖安装待验。未提高版本或发布，详见[实施记录](../../Docs/Archive/行动中心-副本首领范围修复-20261025.md)。

2026-10-25 本轮验收与版本：用户确认附魔目标添加、制作后Hub完成清理及Crafting角标清理通过；Core1.12.9、Crafting1.2.2、Hub0.6.1更新，公开API与能力版本不变。服务器范围及完整语言／覆盖安装矩阵继续保留精确待验范围，打包与提交不等于渠道发布。

2026-10-25 CAP-008完成状态标记补修：用户确认附魔制作后Hub任务清理实机通过，Crafting绿色来源标记仍保留。Core共享BusinessItemActions将角标／圆点条件改为active+paused>0，LookupItems完成历史、原契约及最低版本不变，无新业务分支；实际Core／Hub／Crafting集成覆盖配方和角色格清理、混合状态、重开与暂停，Core Contracts90、Forever69、三插件93文件语法及Mists构建校验通过。来源标记补修待实机，扩大性能回归有AltoBoss独立阻断，详见[完成后的来源标记](../../YiboCrafting/Docs/Mists-附魔制造目标修复与验收.md)。

2026-10-24 Crafting／Hub服务器范围：CAP-001／004／007／009与公开Contracts继续接入；新增owner中英文范围字段，复用Core角色目录realm数据与统一下拉，不新增Core能力。Crafting来源在保存、施法与库存判定中约束服务器，Hub账号标记经公开Normalize获取当前候选，目标管理共享职责移入Common/Goals.lua；两插件最低API13及既有能力要求不变。用户确认添加目标操作实机通过，卷轴及服务器新行为仍待实机；新增范围／Snapshot／标记测试、原回归、两插件构建校验及Forever兼容模拟通过，细目见[附魔目标及服务器范围](../../YiboCrafting/Docs/Mists-附魔制造目标修复与验收.md)。

2026-10-24 Crafting Mists附魔目标修复：按固定build 70032的附魔效果补齐319条卷轴映射；目标来源及配方目录归入Mists/。CAP-001／003／004／007／009沿用现有公开调用，API13／localization:1／business-item-actions:2要求不变。实际目录经Hub保存测试覆盖两种执行范围与制造／持有两种条件，卷轴查询复用ItemResolver与Contracts库存来源；5275条产物证据核对、原7组、新增目标测试、40文件语法、构建校验及Forever92项模拟通过。旧路径为空操作避免覆盖更新重复加载；无新增Core契约，客户端待验及扩展回归失败见[附魔目标验收](../../YiboCrafting/Docs/Mists-附魔制造目标修复与验收.md)。

2026-10-22 Vault MoP分类空位显示：CAP-004复用现有Core窗口／Theme物品格字体和颜色；CAP-009新增CAPACITY稳定键，zh/en参数一致，四语言标签与宽度198项模拟通过。最低API13／localization:1未变，无新Core契约；原解析、身份和查询范围不变。新增显示已同步独立MoP测试目录，客户端待验，Forever仅共享资源兼容回归通过。详见[分类空位验收](../../YiboVault/Docs/Mists-分类空位显示与验收.md)，不将新增显示记为实机完成。

2026-10-22 Vault双端采集拆分：迁移范围内MoP原生链接缺itemID时接入CAP-003 ItemResolver:Parse，并显式检查Parse方法；CAP-007共用错误状态与MoP采集的四处身份查询改用identityOnly。最低API13／item-resolver:1／character-identity:1不变，无新增Core契约。2874项双端模拟、加载专项106项、Mail联动69项及测试目录覆盖回放通过；旧专项11处失败与前态一致，客户端待验，沿用部分接入。未触及的旧调用不推定完成，见[拆分验收](../../YiboVault/Docs/双端采集加载拆分与覆盖更新验收.md)。

2026-10-22 Mail MoP1.2.26安全补修：紫翠玉39705铜邮件经用户确认，重载历史为已收取，实际钱包到账缺少独立余额证据；1.2.26单封拍卖成功邮件退信禁用、普通邮件与拍卖所得混选退信已实机通过（成功1封、跳过1封，拍卖邮件保留）。业务层新增原生canReply明确许可与非GM检查，复用既有CAP-003确认、CAP-007当前角色及CAP-009 owner中英文提示，最低API13和Core契约不变。10组离线入口、50文件语法与MoP构建ValidateOnly通过；其余补修实机及发行检查待完成，原1.2.25已验范围不外推到本次安全门槛，详见[退信事件与验收](../../YiboMail/Docs/Mists-单封与批量退信方案与验收.md)。

2026-11-10 Builds Forever 0.1.11 装备对照复用 CAP-004 统一页面及 Core Theme 下拉，CAP-009 新增中英文字段。API13 及能力门槛沿用，补查公开下拉方法。137 项目标模拟含缺方法停写，Core13Spec 和 Mists 构建预检通过，新界面待实机。详见[装备验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md)。

2026-11-10 Builds Forever 0.1.12 天赋视图复用 CAP-002 输入、CAP-004 托管页与下拉、CAP-009 双语资源及 CAP-010 既有清理。API13、能力和调用方法门槛保持。146 项目标模拟通过，新界面待实机。详见[天赋验收](../../YiboBuilds/Docs/Forever-天赋取证与适配准备.md)。

2026-11-10 Builds Forever 0.1.13 装备名称回退复用 CAP-003 ItemResolver，窄窗和入口列表沿用 CAP-004 托管页与同源悬停。API13、能力与方法门槛保持。150 项模拟通过，实际原生提示待验。见[装备验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md)。

2026-11-10 Builds Forever 0.1.14 按槽查看附魔复用 CAP-004 托管页、同源悬停及 Core 分页下拉，CAP-009 新增中英文标签。API13、能力与方法门槛沿用。157 项模拟通过，新增交互待实机。见[装备验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md)。

2026-11-10 Builds Forever 0.1.15 装备基准替换接入 CAP-003 Core ItemConfirmation，复用 CAP-004 页面生命周期及 CAP-009 双语文案。最低 API13 加查 `item-picker:1` 和公开方法，能力不足停写。166 项离线模拟通过，原生确认框待实机。见[装备验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md)。

2026-10-20 Builds Forever0.1.0装备最小版：CAP-001公共角色名、CAP-003 ItemResolver:Parse／GetInfo、CAP-004统一页面／滚动／字段／同源预览与三通道入口、CAP-007当前GUID、CAP-009 owner语言、CAP-010清理v2在本目标已调用；最低API13与item-resolver:1等能力及方法显式检查。没有新Core契约，未新增业务输入或跨业务能力；CAP-002／005／008本目标不适用，CAP-011未消费仍待评估。67项目标模拟、MoP Core13Spec1057及增强回归、Core69与其它五个Forever目标回归通过；原Mists接入记录保留。新目标全部待实机，记部分接入，详见[实施与验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md)。


2026-10-20 Crafting Forever阶段：Core0.2.0／API13提供CAP-011 profession-profile:1，Crafting0.1.0先通过公开专业档案确认本人专业，再拥有配方观察／保存。业务复用CAP-001／004／007／009／010；无输入、物品或跨业务消费，CAP-002／003／005本目标不适用。69项目标模拟、Crafting原7组、Core69及四个其它业务目标回归通过；70文件语法、两插件MoP构建校验通过。新增专业档案与Crafting全部待实机，无发布就绪声明，详见[实施与验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md)。

2026-10-20 Reputation0.1.1显示实机确认：用户确认等级名称、当前级进度、零进度和等级颜色条的中文主窗口展示，补充CAP-004／009证据；夜爪德鲁伊及高阶会已显示增长后值，采集触发方式未确认。悬停、其它语言、自动变化刷新、存档独立恢复及MoP回归等保持待验，整体仍为部分接入。见[声望实施与验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-10-20 Reputation Forever0.1.1显示接入复核：CAP-004继续复用Core窗口、字段显隐及同源悬停；等级名称／当前级进度／颜色条由Reputation业务层生成，未增加Core业务逻辑。CAP-009复用STANDING中英文资源并新增进度／已满／待确认资源；最低Core要求与其它能力调用不变。91项目标模拟和MoP原回归通过，0.1.1显示待实机复验；此前0.1.0采集与对照证据保留，见[声望实施与验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-10-20 Reputation原生对照／RL补充：用户截图确认暴风城、肯瑞托、诺莫瑞根流亡者、高阶会的原生等级进度与插件原始区间换算一致；用户明确最后一张为RL后，Core窗口与8项数值正常且已重新观察。补充CAP-004／007／009显示及重载路径证据；变化刷新、重采前存档恢复、完整退出落盘和其它验收仍待，CAP-010未获新证据，整体保持部分接入。见[声望实施与验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-10-20 Reputation实机证据补充：用户截图确认Forever0.1.0启动、当前角色8项声望采集展示（含正值与零值）及中文Core主窗口，补充CAP-001／004／007／009本次路径的实机证据。原生列表逐项对照、变化刷新、保存恢复、完整语言／字段／悬停及MoP回归仍待验证；CAP-010等未获新实机证据，整体保持部分接入，见[声望实施与验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-10-20 Reputation Forever阶段（部分接入，待实机）：0.1.0接入CAP-001名称／004窗口字段入口预览与角色准入／007 GUID／009语言／010缓存清理v2；最低API13及account-surface-budget:2显式检查。Reputation独立拥有当前角色声望事实，Core不恢复声望域；没有输入、物品或跨业务查询，CAP-002／003／005本目标无调用，不适用。70项目标模拟覆盖四语言、晚就绪、缺能力与停止建库、清理回放和同源预览；MoP原88项／Retention额外39及Hover、Core69、Currency60、Mail69、Vault2874、74文件语法与MoP构建校验通过。全部待实机，见[声望实施与验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-10-19 Currency实机证据补充：Forever0.1.0截图确认当前角色金币页面、正值采集及中文展示；窗口0金17银18铜与探针1718铜一致，为CAP-001／004／007／009本次路径补充实机证据。变化刷新、保存恢复、角色切换、完整语言模式、悬停及MoP回归仍待验证；CAP-010等未获新实机证据，整体保持部分接入，见[Forever 0.1.0 发行与验收记录](../../Docs/Publishing/YiboCurrency-Forever-0.1.0-20261106.md)。

2026-10-19 Currency金币Forever阶段（部分接入，待实机）：0.1.0复用CAP-001名称／004窗口字段入口预览与角色准入／007当前GUID／009语言／010清理v2，最低API13与account-surface-budget:2显式检查。单角色金币由Currency采集保存，Core不恢复货币域；没有跨业务消费或输入／物品需求，CAP-002／003／005本目标不适用。关于页声明目标与当前角色金币范围。60项目标模拟覆盖四种语言模式、清理回放、缺能力及停止写库；Core69、Vault2874、Mail69、Currency原四组Spec及72文件语法／MoP构建校验通过。实机全部待验证，见[Forever 0.1.0 发行与验收记录](../../Docs/Publishing/YiboCurrency-Forever-0.1.0-20261106.md)。

2026-10-19 Mail实机证据补充：用户截图确认Forever0.1.0-api1启动、当前角色空收件箱采集及中文Core主窗口。CAP-004／007／009的本次页面路径增加实机证据；其余能力、非空邮件、保存恢复、语言模式和MoP回归仍待验证，整体保持部分接入。Vault银行、邮件附件、拍卖行、公会银行状态不变。详见[Mail实施与验收](../../YiboMail/Docs/Forever-最小适配与验收.md)。

2026-10-19 Mail本体Forever阶段（部分接入，待实机）：Mail0.1.0-api1复用CAP-001／003／004／005／007／009／010及最低API13，显式要求account-surface-budget:2；无输入／物品选择器需求，CAP-002等未调用能力在本目标不适用，Mists原要求保持。独立存档与当前GUID范围，Core页／预览同源；mail.items v1.0只读收件契约供Vault0.6.0-api1可选消费，注册／注销／方法不兼容分别验证，数据不另存为第二权威。69项Mail双端与联动、Core69项、Vault2874项、107文件语法及两插件MoP构建校验通过；12旧Spec的两处失败与四共享文件前态内存对照一致。Mail及Vault四类来源均待实机，见[Mail实施与验收](../../YiboMail/Docs/Forever-最小适配与验收.md)。

2026-10-19 Vault公会银行阶段（部分接入，待实机）：Forever0.5.0-api1新增当前公会＋访问角色GUID隔离的guild-bank来源，复用CAP-001／003／004／005／007／009／010及API13检查。仅查看权限页、跟随原生当前页逐页采集，权限撤销过滤旧缓存，空页手动确认；主表／预览同源，Core清理所有者同步覆盖该GUID公会快照。无新Core契约，无跨业务私有读取；无输入控件，CAP-002不适用。2874项双端模拟包含MoP原GuildBank采集与账号查询，Core69项、76文件语法和MoP构建校验通过。银行、邮件附件、拍卖行、公会银行均待实机验证，见[公会银行实施记录](../../YiboVault/Docs/Forever-当前角色公会银行最小适配.md)。

2026-10-19 Vault拍卖阶段（部分接入，待实机）：Forever0.4.0-api1新增当前角色auction来源，只收集Active本人上架物品。CAP-001／003／004／005／007／009／010继续复用既有公开接口及API13检查，无新Core契约或私有业务读取；无新输入控件，CAP-002不适用。异步查询等待完整原生结果，错误／关闭保留旧快照，主表／预览同源。2538项双端模拟包含原MoP拍卖查询、采集及账号查询，Core69项、75文件语法和MoP构建校验通过。银行、邮件附件与拍卖行均待实机验证，见[拍卖实施与验收](../../YiboVault/Docs/Forever-当前角色拍卖行最小适配.md)。

2026-10-19 Vault邮件阶段（部分接入，待邮件实机）：Forever0.3.0-api1新增当前角色mail/inbox物品附件来源，沿用CAP-001／003／004／005／007／009／010与最低API13及既有能力检查。未新增Core公共能力，不读取其它业务实现或存档，邮件数据由Vault该目标采集器拥有；MoP原MailItems／Provider保留。新增页面与预览继续复用Core窗口／字段／入口，完整邮箱校验后提交，关闭保留过期快照。1925项双端模拟（含原MoP邮件采集／账号查询）、Core69项、74文件语法及MoP构建校验通过。邮件与银行均待实机验证，见[邮件实施与验收](../../YiboVault/Docs/Forever-当前角色邮件附件最小适配.md)。

2026-10-19 Vault银行阶段（部分接入，待银行实机）：Forever0.2.0-api1新增当前角色bank来源，继续复用CAP-001／003／004／005／007／009／010的既有公开接口及最低API13检查，无新增Core能力、无跨业务私有读取。UI复用同一页签／字段／预览与物品解析；此前按钮修复已获用户确认。842项双端模拟与Core69项通过；角色7级尚无银行环境，真实银行采集、保存与展示继续待测。MoP版本与范围保留，见[银行实施与验收](../../YiboVault/Docs/Forever-当前角色银行最小适配.md)。

## 当前基线

2026-10-19 Vault新目标接入（部分接入，待完整客户端验收）：Forever0.1.0-api1复用CAP-001名称格式化、CAP-003物品解析、CAP-004账号窗口／字段／入口、CAP-005服务、CAP-007当前角色身份、CAP-009语言与CAP-010清理所有者；最低API13，并明确检查account-surface-budget:2及account-character-admission:1。本次不自建基础输入、窗口壳、入口或角色排序；无输入控件需求，CAP-002不适用。用户截图已确认当前背包与装备采集、窗口切换和托管设置页；按Core既有Theme按钮签名修正误传高度导致标签显示28，并复用selected状态。320项双端模拟通过，Core目录同步加入Vault的Forever目标与当前角色描述；按钮修复、保存恢复和MoP待实机核对，不外推MoP既有验收结论，见[Vault实施记录](../../YiboVault/Docs/Forever-当前角色物品最小适配.md)。

2026-10-19 CAP-004目标显示补充：关于页改为直接消费按 `supportedTargets` 过滤的共享 AddonCatalog，未适配当前目标的条目不查询安装状态或创建卡片；空分组隐藏。Forever业务目录当前仅Vault，Mists业务目录保留13项，69项双端模拟通过，目录显示改动待实机复测。沿用 `addon-catalog:1`、Locale绑定与账号窗口能力，未新增公共契约；Vault目标接入状态见上条。

2026-10-19 新目标补充：Core 已实现 Forever 0.1.0 / API13 的最小开发清单，复用 CAP-004 窗口／设置、CAP-007 GUID角色目录与 CAP-009 语言，使用独立 `YiboCoreForeverDB`，原 Mists 1.12.7 基线保留。两端清单的离线启动／窗口／保存模拟已验证，原生清单选择与客户端验收待做；未新增公共能力或业务接入，不将已有 Mists 验收结论外推到 Forever。详见[最小适配与验收](Forever-最小适配与验收.md)。

> 最近复核：2026-10-18。当前 Core 源码为 1.12.7 / API 13；当前版本发行状态缺少明确记录时标待核对，历史发布记录按原日期保留。
>
> 用户于2026-10-16确认：除Legendary／Todo完整英文适配、BeastPaths后续宠物开发、TaskHub复杂任务链三项外，Core与全部现有业务插件的当前功能均已实机验收收口，包含AutoOpen与Mail。三项延期见[后续开发任务清单](../../Docs/后续开发任务清单.md)，逐插件源码版本与发行核对见[当前状态总览](../../Docs/仓库当前状态总览.md)。
>
> 本台账共登记 CAP-001 至 CAP-011。验收结论表示现有交付范围通过；下方旧版代码观察、候选与兼容边界保留追溯，不重新生成本轮待办，也不据用户验收推造新增接口或未执行的自动化证据。
> Reputation 1.7.1 数据归属改造已实施：Core 停止声望采集，Reputation 接管采集、目录与新存储；旧快照经公开接口一次性导入并冻结保留。迁移与验证证据见 CAP-009 和实施记录。

## 目录

- [当前基线](#当前基线)
- [当前实施节奏](#当前实施节奏2026-10-16)
- [维护与状态](#维护与状态)
- [首次审查依据与边界](#首次审查依据与边界)
- [API 版本演进与追赶要求](#api9-与-api10-合并发布及业务追赶要求)
- [活动能力总表](#活动能力总表)
- [插件最低版本与依赖基线](#当前插件最低版本与依赖基线)
- [CAP-001：公共名称格式化](#cap-001公共名称格式化)
- [CAP-002：基础输入](#cap-002基础输入)
- [CAP-003：物品解析、选择与操作确认](#cap-003物品解析选择与操作确认)
- [CAP-004：账号页面、入口与设置](#cap-004账号页面入口与设置接入基线)
- [CAP-005：跨业务能力连接](#cap-005通用跨业务能力连接)
- [CAP-006：首次打开提示](#cap-006页面首次打开提示)
- [CAP-007：轻量角色身份投影](#cap-007轻量角色身份投影)
- [CAP-008：业务项目主动添加](#cap-008业务项目主动添加)
- [CAP-009：语言服务与账号语言偏好](#cap-009公共语言服务与账号语言偏好)
- [CAP-010：角色缓存所有者与延后清理](#cap-010角色缓存所有者与延后清理)
- [后续更新记录](#后续更新记录)

## 当前实施节奏（2026-10-16）

- 保留触及即迁移；每次后续业务修改收尾时按实际 diff 检查，持续记录正确接入与遗漏。未触及的旧实现保留为迁移库存。
- 最近两天维护文档、延期任务与无限首次验证计划。无限开测日期待确认；从1级角色现有能力逐步采样，解锁系统后补测，见[首次验证计划](../../Docs/无限公测首次验证计划.md)。新目标适配范围依据真实证据另定。
- 大幅更新开始时固定当时已实现且满足验证要求的 Core 能力基线，补齐该插件全部适用项。基线须涵盖 api9／api10 合并增量，若当时 Core 又有新能力，也一并审查适用范围、最低版本及验证要求；接口明细继续按 CAP 条目登记。
- Core 负责通用操作实现，业务负责接入与业务回调。现有功能已验收；历史审查提及的调用位置仅在实际触及或新需求出现时核对，不自动重开旧开发事项。

## 维护与状态

- 使用稳定编号 `CAP-001` 等标识迁移事项；编号不代表运行时注册名称。
- Core 状态：`待实现`、`已提供`、`待扩展`。另列发布版本与验证情况；源码存在不等于已发布或已验收。
- 插件状态：`待评估`（尚未确定适用范围）、`待迁移`（已确认存在相关调用）、`部分接入`（已有接入但仍有剩余调用、版本要求或验证缺口）、`已接入`（所列范围完成接入、最低版本检查与必要验证）、`不适用`（已审查，所列范围没有该能力需求）。
- 每个状态仅适用于该能力条目明确列出的范围。使用旧接口或间接使用 Core 控件，不等于已接入新契约。
- Core 新增或发布能力、业务接入、发现遗漏、契约变化或新增插件时更新相关条目。新插件须在各活动能力下登记；未经审查先记为待评估。无变化时无需定期更新。
- 表格按插件技术名排序。后续更新须记录接入版本、已覆盖与剩余范围、验证证据、最近审查日期；未发布改动标注“工作树”，不猜测发布版本。
- 台账保存进度与证据，接口参数、返回值与兼容语义以对应 API 文档为准。每项能力的完成条件是 Core 已提供，所有适用插件已接入，且已知缺口已关闭。

## 首次审查依据与边界

审查仓库根目录的 `YiboCore` 与 13 个业务插件：以 `.toc` 加载清单、初始化检查、运行时代码和相关 API 文档为依据，排除第三方 Libs、探针、构建输出与测试辅助实现。分支为 `main`，工作树包含尚未提交的其他改动，以下结论是本次读取的本地源码快照，不代表远端或已发布安装包状态。

首次审查时 Core 源码版本为 **1.6.3 / API v7**。2026-10-08 后续发布记录：当前源码与 HEAD 均为 **1.9.0 / API v10**，提交 `1ef9ccf`；依据 [Bootstrap.lua](../Bootstrap.lua)、[YiboCore.toc](../YiboCore.toc) 及用户提供的发布页截图，渠道从 **v1.7.0-api8** 直接提交 **v1.9.0-api10**，未单独发布 **v1.8.0-api9**。截图中 api8 已 Approved，api10 为 Uploading；记录为已发起发布，尚无审核完成证据。业务插件工作树接入与游戏内验收仍分别记录，不能由 Core 发包推定完成。

本轮覆盖 14 个业务目录（13 个现有业务插件及 YiboTaskHub 项目基础），静态复核加载清单、最低版本、能力注册及接入调用。重新运行 RuntimePerformanceSpec、InboxReleaseSpec、MailProviderSpec、VaultIntegrationSpec 均通过；CharacterNamesSpec 在“API v10 应拒绝”的过期断言处失败，见 AUD-009。历史通过记录保留，但不能据此宣称当前工作树名称回归全部通过。首次提示本轮仅静态核对。

首次审查完整登记名称显示、基础输入和物品选择相关范围，并建立账号页面、入口、设置接入基线。其余已注册能力登记为现有接口索引，未进行逐调用验收；后续发现真实迁移需求时新增独立条目。

## api9 与 api10 合并发布及业务追赶要求

2026-10-08 用户确认：跳过 v1.8.0-api9 独立发布，api9 的实现随 v1.9.0-api10 一起发布。1.8.0 是实现阶段版本；使用 api9 能力的用户应升级到渠道包 **v1.9.0-api10 或更新版本**。运行时仍按实际所需 API／能力版本检查，不因合并发包把只需 API v9 的插件一律改成 requiredAPI=10。

**其它业务插件后续追赶 Core 时，必须把 api9 与 api10 纳入同一次接入审查和验收，补齐两代中全部适用项；不能只完成 api10 首次提示或提高版本声明，就将 api9 记为已完成。** 已有接入也需核对剩余范围；不适用项记录理由，不添加无需求功能。更早 API 的遗留项继续按各 CAP 条目记录。

| 代际 / 台账 | 同批核对与补齐范围 | 完成证据 |
| --- | --- | --- |
| api9／api11 / CAP-005 | 真实跨业务调用经 Core.Contracts；Service 与 Provider／List 均已实现，业务接入分别登记 | Service 查 API v9 / business-services:1，Provider 查 API v11 / business-providers:1；验证缺失、晚注册、注销、不兼容及业务时效 |
| api9 / CAP-004 | 已有 NotifyPageChanged 调用复用 Core 的合并刷新；核对可见性、切页、悬停及需要即时反馈的交互 | Core 内部刷新改进可直接继承，但需验收业务页面行为；不要求无需求插件新增刷新机制 |
| api9 / CAP-003 | 对本次涉及的物品展示加载复用已提供的 ItemResolver；核对异步回调、过期取消和错误／超时 | 公共解析接口仍为 API v7 / item-resolver:1；api9 是内部调度改进，不单独抬高该调用的门槛 |
| api10 / CAP-006 | 有首次引导需求的页面接入 firstUseTip；没有该需求时登记不适用；必需状态与安全提示保留常显 | 使用者检查 API v10 / account-view:2；验证一次性、预览不触发、成功记录、计时及低版本提示／停止 |

追赶记录须分别列出 api9 与 api10 的已覆盖、剩余、不适用和验证证据。Mail／Vault／Currency 的 api9 工作树接入，以及 Builds／Reputation／Todo 的 api10 工作树接入，均不代表整个插件已完成这次合并批次。

## API 11–13 版本演进补充

上方关于 API 10 的批准／上传状态是 2026-10-08 的历史发布记录，不是当前源码上限。之后的实现与接入按当时工作树版本记录；以下是从 API 10 补齐到当前 Core 1.12.6 / API 13 的能力基线。API 11–13 的发布状态按各版本记录区分；1.12.5 / API13 的角色清理 v2 已发布，1.12.6 为当前源码版本，渠道发行待核对。

| Core 基线 | 新增或扩展的公开能力 | 迁移台账与当前边界 |
|---|---|---|
| Core 1.10.0 / API 11 | `business-providers:1`（Provider/List）；`account-surface-budget:1`；`account-character-admission:1`；`character-identity:1` | CAP-004、CAP-005、CAP-007 分别登记。Provider、准入／高度预算及身份能力按真实消费者接入；没有对应需求的插件保持不适用或待评估。 |
| Core 1.11.0 / API 12 | `business-item-actions:1`，为业务页面提供 Core 管理的主动添加与目标操作入口 | CAP-008 登记提供方与消费方。Core 1.12.0 将其向后兼容扩展为 `business-item-actions:2`，已有 v1 调用仍有效。 |
| Core 1.12.0 / API 13 | `localization:1`；`account-entry:2`；`builtin-entry-bar:3`。并把 `business-item-actions` 升至 v2；统一下拉互斥等控件行为沿用既有接口 | CAP-004、CAP-008、CAP-009 登记。语言接入最低 API13；新入口消费者按具体所需能力检查版本。当前功能实机验收已收口；该版本历史发行证据分别保留。 |
| Core 1.12.4 / API 13 | `account-dynamic-fields:1`、`character-archive-providers:1`；Core 停止声望域采集并由 YiboReputation 接管权威数据 | CAP-004／005／009／010；Currency 与 Reputation 的代码、发布和验收状态见插件条目。 |
| Core 1.12.5 / API 13 | 已发布 `character-cleanup:2`，兼容 v1；持久所有者登记与延后删除上下文 | CAP-010；Builds 与 Currency 已接入 v2，其他调用按真实生命周期需要评估。 |
| Core 1.12.6 / API 13（工作树） | `account-surface-budget:2`；最终窗口高度与列宽预算，兼容 v1 页面 | CAP-004；六个业务插件接入，用户确认本轮实机验收完成；当前版本发行待核对。 |

YiboMounts 1.0.0 已按 API13 接入 `localization:1` 和 API v6 独立设置注册；Core 保持可选，增强功能要求 API13，独立来源 Tooltip 保持可用。现有范围已验收，契约与历史证据见 [YiboMounts API13 接入说明](../../YiboMounts/Docs/Core-API13-接入说明.md)。

2026-11-18 CAP-003物品元数据：Core工作树提供API13/item-resolver:2的quality/classID/subclassID可选字段，能力1兼容。Retail/Mists/Forever33项元数据、192项共享边界、70项Core及2463项消费者模拟通过；客户端与发布待验。Mail本轮仅建立Core能力，ViewModel/SendRules尚未接入新字段，不计业务迁移完成；其他消费者本轮未审查新字段需求，保持原接入状态。契约、字段未知语义及后续触发条件见[元数据扩展](物品元数据扩展-2026-11-18.md)。

## 活动能力总表

2026-11-18 CAP-009 / YiboMail：共同生命周期4条失败路径补齐owner中英文ERROR资源，新增8个实际注册失败提示用例，Forever122项通过。捆绑Python运行并人工查看工作区语言报告，Mail未知key0，全仓库资源缺英文/格式参数不一致0；3条Mail硬编码候选已分类为既有启动诊断/原生类别别名。实际双语言和手动模式排版仍待验；不据词法报告扩展已验区域。记录见Mail/Docs/Forever-重构剩余项-2026-11-18.md及带报告摘要的LocalizationReview。

2026-11-18 CAP-004 / YiboMail：本次触及寄金币确认时，已将私有StaticPopup流程收拢到Core.ItemConfirmation:Show；既有API13/Show方法检查继续作为门槛，无本地并行回退。共享草稿复核与目标按钮绑定分离；真实Core确认专项及19组Mail、114项Forever、3145项Vault模拟、双目标预检通过。此调用目前为Mists原生发件链，Forever仍未加载；原生安全转移/客户端确认与覆盖恢复待验，不扩展实机或整插件接入结论。

2026-11-18 Mail生命周期接入复核：Mists/Forever统一使用Core就绪/API13及item-resolver:2、account-surface-budget:2、account-surface-realm-scope:1等实际调用门槛，缺失在写库前停止；Mists窗口门槛由1提升2。CAP-004/005/007/009/010调用与角色别名清理集中在Common/Lifecycle，服务失败重试不重复页面/入口/清理注册的专项通过。111项Forever、18组Mail、3145项Vault模拟及双目标预检通过；客户端/覆盖待验，原生操作仍未完成，不扩大整插件接入结论。

2026-11-18 YiboMail Forever共享账号工作区接入CAP-003/004/007/009：加载共享ViewModel/CacheModel等模型，最低item-resolver:2；Core窗口/范围/字段/悬停与GUID沿用，无本地物品信息回退。Forever108项（含双角色总览/附件/历史和纯浏览不扫描）、Mail18组与Vault3145项模拟通过；实际界面/恢复待验。此前“Forever未加载新模型”仅属前一中间态，现已接入这些调用；收发模块/规则新字段在Forever尚未加载，不能记整插件完成。

2026-11-18 CAP-003 / YiboMail：Mists共享ViewModel物品边框、SendRules:GetItem和背包匹配已使用Core ItemResolver:GetInfo读取品质/类别/子类别，Bootstrap提高至item-resolver:2并检查GetInfo方法，旧能力在写库前停止；未保留本地GetItemInfo回退。新Core-only消费者Spec、18组Mail及84项中英文依赖拒绝检查通过，Mail/Vault现有联动模拟保持；业务客户端与新版覆盖待验。Forever当前只读链未加载这两个模型，不提高未调用能力的门槛，整插件仍按原部分接入记录，不能记完整迁移。类别目录查询已归Mists/RuleCategories.lua，未迁入Core业务规则；后续Forever接入共享模型时必须提高对应能力检查。

| 编号 | 能力 | Core 状态与最低版本 | 当前适配状态 | 后续事项 |
| --- | --- | --- | --- | --- |
| CAP-001 | 公共角色／联系人名称格式化 | 已提供；API v8 / `character-name-format:1` | 当前已验收插件按各自范围接入；Legendary、Todo 语言以外的当前范围按本轮验收结论处理 | AutoOpen 不涉及角色名；联系人特殊显示语义见插件条目 |
| CAP-002 | 基础输入控件 | 已提供；API v7 / `basic-input:1` | 当前适用范围实机验收完成 | 现有功能已收口；后续输入变更按公开能力审查 |
| CAP-003 | 物品解析、选择与操作确认 | 已提供；API v7基础；API13工作树`item-resolver:2`（兼容1），`item-picker:2` | 既有范围沿用实机记录；新增元数据仅离线通过，Mail待接入 | 新字段客户端与消费方迁移待验；独立模式与可选Core边界保持 |
| CAP-004 | 账号页面、入口与设置工作台 | 已提供；API 13 / `account-entry:2`、`builtin-entry-bar:3`、`account-surface-budget:2`；其余能力版本按消费范围检查 | 当前适用范围实机验收完成；可选集成仍按自身契约处理 | 无当前已知阻断；历史兼容边界见 CAP-004 |
| CAP-005 | 通用跨业务能力连接 | 已提供；Service API v9、Provider API v11；以能力版本为准 | 当前服务／提供者／消费者按 CAP-005 逐项记录，客户端适配验收完成 | 待评估项仅在出现真实跨业务需求时重审 |
| CAP-006 | 页面首次打开提示 | 已提供；API v10 / `account-view:2` | 当前适用页面按本轮验收结论完成 | 新增真实低频操作引导时再评估 |
| CAP-007 | 轻量角色身份投影 | 已提供；API v11 / `character-identity:1` | 14 个插件均已登记；各自适用范围见 CAP-007 | 后续身份查询触及时按需复用 |
| CAP-008 | 业务项目主动添加 → 统一项目操作菜单 | 已提供；API v12 起；API16 工作树提供 `business-item-actions:5`（手势只弹出菜单，按操作判断可用性，Bind 新增 `payloads`；v1～v4 调用兼容），按消费版本检查 | 当前适用插件的代码与验收状态见 CAP-008；v5 无需改动业务调用 | 业务插件提供 `payloads.pin` 时接入 CAP-023；各插件自绘的「中键添加」提示在下次修改界面时改用 `TooltipLines` |
| CAP-009 | 公共语言服务与账号语言偏好 | 已提供；API 13 / `localization:1` | 当前适用范围验收完成；Legendary、Todo 有硬编码候选暂缓 | 使用原版英文客户端处理 Legendary、Todo 候选 |
| CAP-010 | 角色缓存所有者与延后清理 | 已提供；Core 1.12.5 / API 13 / `character-cleanup:2`，v1 兼容 | 14 个插件逐项登记；当前适配验收完成不代表必须迁移到 v2 | 仅在确有 v2 生命周期需求时接入；发布状态见契约记录 |
| CAP-013 | 像素线宽与按边像素边框 | 工作树已实现；API 14 / `pixel-line:1`，离线通过；MoP／Forever／Retail 三端实机确认 1 像素一致及不重载改缩放即时刷新；13 个业务插件代码迁移完成（2026-11-22）（[证据](../../_NonRelease/YiboCorePixelLineProbe/Evidence-Mists-20261121.md)），其余组合与 Forever／Retail 待验 | Core 内部用线已迁移；AltoBoss Mists 账号页为样板，部分接入 | 其余插件触及即迁移；三端探针结果决定吸附路径 |
| CAP-016 | 自适应单选（宽则分段按钮、窄则下拉） | 工作树已实现；API 15 / `adaptive-choice:1`，Core 1.17.0／0.7.0／0.6.0，三端离线 72 项通过，未发布 | YiboLegacy Forever 0.1.3 部分接入（挑战分类）；其余插件待评估 | 新增或修改同类单选时触及即接入；实机待验 |
| CAP-018 | 双倍经验快照、校准日志与离线估算（只读） | API 15。无限服 0.13.3 提供 `rested-xp:2`，MoP 和正式服提供 `rested-xp:1`。离线通过，未发布 | Core 角色档案；无业务插件消费 | 无限服待实机对照，MoP 和正式服待积累及分析样本 |
| CAP-022 | 数据图表（token、分类登记、6 种控件） | 工作树已实现；API 15 / `charts:1`，三端离线 234 项通过，未发布；分享卡片未实现 | YiboTransmog Forever 0.1.0（工作树）：总览页使用全部 6 种控件，并登记私有分类域 `YiboTransmog.armor`；角色页用条形列表画可用数横条。代码完成，PagesSpec 131 项离线通过（加载真实 `UI/Charts.lua`），未实机 | 三端实机待验；YiboTransmog 实机验证后补证据 |
| CAP-021 | 统一角色排序解析 | 工作树已实现；API 15 / `character-order:1`，Core 1.21.0／0.11.0／0.10.0，schema 12，`CharacterOrderSpec` 2154 项通过，未发布 | Core 已接入；YiboMail 1.5.3／0.4.14 已接入（收件人＝系统排序）；YiboVault 兼容接口、结果一致 | 业务插件新增角色排序读取时触及即接入 `Apply`；实机待验 |
| CAP-023 | 悬浮显示（`display.readings`／`display.feeds` 消费、悬浮框、PinRef） | 工作树已实现；API 16 / `floating-display:1`，Core 1.27.0／0.17.0／0.14.0，schema 13，未发布；统一菜单的「固定到屏幕」操作已接入；2026-12-18 MoP 实测后：0 行动态框照常显示、二期编辑功能提前交付、范围标记、快捷编辑入口、按来源分页签添加 | Core 已接入；YiboCurrency、YiboMail、YiboReputation 部分接入（代码完成，离线通过） | 其余来源按设计方案第 10 节台账接入；实机待验 |
| CAP-024 | NPC 位置服务（自采＋静态组接口） | 工作树已实现；API 16 / `npc-locations:1`、Core 服务 `npc.locations` v1，Core 1.27.0／0.17.0／0.14.0，schema 13，`NPCLocationsSpec` 216 项三端离线通过，未发布 | Core 自采已接入；无业务消费方 | 行动中心、Crafting、Reputation、NPCInteract 在各自阶段接入；「清除自采 NPC 位置」按钮待账号级数据页；实机待验 |

### 当前插件最低版本与依赖基线


以下按 2026-10-16 台账复核整理，现有功能均已实机收口；历史接入版本保留在后续详细条目，当前源码版本以状态总览和主TOC为准。最低 API 是插件初始化／注册门槛，不代表该插件已消费该 API 的全部能力；TOC 插件版本与 Core 发布状态须分别核对。具体能力检查以各 CAP 条目和插件 Bootstrap 为准。

| 插件技术名 | 最低 Core API | TOC Core 依赖 | 能力要求与当前范围 |
| --- | --- | --- | --- |
| YiboAltoBoss | 13（基础与增强） | RequiredDeps | 工作树副本状态／悬停使用 localization:1；五人本 DBM 可选桥接使用 events:1，目标增强继续要求 business-services:1 / business-providers:1；旧设置壳移除见 CAP-004；AUD-005 已关闭 ；2026-10-16本轮矩阵接入另检查account-surface-budget:2及实际方法 |
| YiboAutoOpen | 13 + `localization:1`（可选设置） | OptionalDeps | Core 缺失或版本不足时独立基础队列保留；当前功能已实机收口 |
| YiboBeastPaths | 13（可选维护页） | OptionalDeps（各客户端 TOC） | 当前源码v1.8；固定 Core 1.12.1 基线；检查 localization:1、basic-input:1、account-view:2、account-surface-budget:1；独立路线功能保留 / 2026-10-13 |
| YiboBuilds | 13 | RequiredDeps | 当前源码1.5.0；Core1.12.5+；localization:1、character-name-format:1、character-identity:1、account-view:2、account-entry:2、character-cleanup:2、business-providers:1、business-item-actions:1；当前实机验收已收口 |
| YiboCrafting | 13 | RequiredDeps | 当前源码1.2.1；API13、名称／输入／物品解析及账号视图等要求见 CAP-001～009；当前验收完成 |
| YiboCurrency | 13 | RequiredDeps | 当前源码1.0.0：Core1.12.5 / API13、account-dynamic-fields:1、character-archive-providers:1、character-cleanup:2及实际接入能力；Vault仅经契约发现，无TOC业务依赖 |
| YiboHunterPets | 15 | RequiredDeps | Forever 1.0.0 工作树：`localization:1`、`characters:1`、`character-name-format:1`、`character-cleanup:2`、`account-view:2`、`account-entry:2`、`settings-workbench:2`、`basic-input:1`、`pixel-line:1`；任一不足时提示升级 Core，并在写库前停止 |
| YiboLegacy | 15 | RequiredDeps | Forever 0.1.3 检查入口、页面、角色、语言、缓存清理、专业档案、像素主题、`account-surface-budget:2` 与 `adaptive-choice:1`（CAP-016）及所用方法；实际角色及页面待实机 / 2026-12-03 |
| YiboLegendary | 13 | RequiredDeps | 当前源码2.2.3检查 `localization:1`、`character-name-format:1`、`account-view:2`、`account-entry:2` 与所需方法；语言硬编码候选暂缓至原版英文客户端处理；2026-10-16 矩阵接入另检查account-surface-budget:2及实际方法 |
| YiboMail | 13；action.todo 提醒 11 | RequiredDeps | 当前1.2.16-api1；API13初次接入时的基础业务要求 localization:1、business-services:1、character-name-format:1、basic-input:1、item-resolver:1、item-picker:2、character-identity:2、account-identity-context:1、characters:1、character-cleanup:1、account-view:2、account-character-admission:1、account-surface-budget:1、account-entry:2；邮件目标操作要求 business-item-actions:1；action.todo 新邮件提醒单独要求 business-providers:1，不足仅停止对应可选功能 |
| YiboMounts | 13（可选 Core 设置／语言增强） | OptionalDeps | 1.0.0：Core v6 设置面板与 API13 localization:1；Core 缺失或不兼容时来源 Tooltip 独立运行，见 Core-API13-接入说明 |
| YiboQuestBlocker | 13；localization:1、character-name-format:1、basic-input:1、account-view:2、account-entry:2 | RequiredDeps | 当前源码3.1.1；版本不足时提示升级并停止初始化 ；2026-10-16本轮矩阵接入另检查account-surface-budget:2及实际方法 |
| YiboReputation | 13（最低 Core1.12.4） | RequiredDeps | 当前源码1.7.2；localization:1、account-view:2、account-surface-budget:2、data-domains:1、events:1、basic-input:1、character-name-format:1、character-identity:1、character-cleanup:1；迁移检查 GetDefinitions 与停采集状态；目标增强另检查 API12 / business-item-actions:1、business-providers:1、character-identity:1 |
| YiboTaskHub | 13 | RequiredDeps | 工作树 0.6.0；语言与入口最低 API13，跨业务能力仍按各自能力版本检查；当前验收完成 |
| YiboTodo | 13 | RequiredDeps | 当前源码1.2.1；已检查 localization:1、account-view:2、character-identity:1、character-name-format:1、account-entry:2；语言硬编码候选待原版英文客户端处理 |
| YiboVault | 13（基础Core1.12.0起） | RequiredDeps | 当前源码1.2.3-api1；localization:1、business-services:1、character-name-format:1、basic-input:1、item-resolver:1、character-identity:1、account-entry:2；初始化逐项检查版本与所需方法 |

源码依据：各插件 Bootstrap、Namespace 或 CoreIntegration，及各自根目录 TOC。强依赖插件仍须按实际所需 API／能力检查，不能统一把最低版本改成 10；业务提供方缺失与 Core 版本不足是两种不同的失败路径。

## CAP-001：公共名称格式化

### Core 当前状态与边界

- 已有 [Characters:GetDisplayName](../Data/Characters.lua)：`short` 读取以角色 ID 保存的短名，其余模式返回原始角色名。现有 `full` **不包含服务器**，必须保留该接口的兼容语义。
- 已提供 `Characters:FormatName(identity, options)`，能力声明为 `character-name-format:1`。
ameMode=original/short` 与 `realmMode=omit/sameRealm/full` 独立选择；同服参照服务器必须由调用方明确提供。正式契约见 [API v8 公共名称格式化](API-v8-公共名称格式化.md)。
- [共享角色表头](../UI/Theme.lua) 已接入新接口；保留业务传入名称／服务器的覆盖优先级、两段布局、旧 full 名称模式、真实身份悬停与状态提示，不要求旧业务插件改动调用或提高最低版本。
- 目录外联系人可直接提供 `{name, realm}` 格式化，不建立角色目录记录；短名只按明确提供的 Core 角色 ID 读取。联系人备注、职业色、WoW 文本转义、地址解析与业务操作仍归调用方。
- Core 内部已覆盖范围：[Theme](../UI/Theme.lua) 的表头、身份悬停与宽度测量；[角色档案字段](../Data/Fields/CharacterArchive.lua)；[角色档案删除确认](../UI/AccountPages/CharacterArchive.lua)；[设置工作台](../UI/AccountPages/SettingsWorkbench.lua) 的排序、短名管理身份标签。身份键、业务地址与短名存档结构未改动。
- 旧接口说明：[角色短名与统一服务器切换实施方案](Core-角色短名与统一服务器切换实施方案.md)。实施源码版本为 Core 1.7.0 / API v8（尚未上传发布渠道）。2026-10-07 验证通过：[CharacterNamesSpec](../_NonRelease/Tests/CharacterNamesSpec.lua) 75 项检查、Core TOC 的 44 个 Lua 5.1 文件语法检查、现有 Currency CoreItemControlsSpec 回归。游戏内 Core 档案／设置与旧业务主窗口／预览仍待核对。

### 业务插件接入表

首次登记为 2026-10-07；以下 14 项于 2026-10-08 静态复核。共享表头在 Core 内部已接入，业务仍须分别核对调用、最低要求与实际行为。名称测试的历史通过不代替本轮验证，见 AUD-009。

| 插件 | 状态 | 已有路径与证据 | 剩余范围 / 后续触发 |
| --- | --- | --- | --- |
| YiboAltoBoss | 部分接入（适用代码完成，客户端验收完成） | Core API13 / character-name-format:1；主矩阵、转置及副本角色行／测量／行动统一 Core FormatName，经唯一ID与轻量身份读取 | 历史原生文本保留；短名及跨服实机验收完成，见 AltoBoss/Docs/Core-API13-完整接入.md / 2026-10-14；客户端验收完成：用户确认 2026-10-16 |
| YiboAutoOpen | 不适用 | [加载清单](../../YiboAutoOpen/YiboAutoOpen.toc) 与设置／队列代码未发现账号角色或联系人的名称显示需求 | 新增相应显示需求时重审；物品别名不属于角色短名 |
| YiboBeastPaths | 部分接入 | 1.9 角色显示使用 Characters:FormatName；两目标真实 Core 合成页面通过，真实快照及客户端待验；2026-11-13 |
| YiboBuilds | 部分接入（代码／离线通过，客户端验收完成） | 主表角色行与预览CharacterLabel统一调用FormatName；短名／所有服务器策略复用Core | Core13Spec（1057项）验证单服／全服与短名策略；最低API13 / character-name-format:1；2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboCrafting | 部分接入（代码完成／客户端验收完成） | 1.2.0 / API13；FormatName、共享角色表头、真实身份悬停全部接入，最低能力检查 | CoreNameIntegration／CoreAdaptation；中英文、短名、职业色及全服显示客户端验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboCurrency | 部分接入（适用代码完成／客户端验收完成） | 0.9.1工作树 / API13，检查 character-name-format:1；主矩阵共享表头及货币／库存提示角色标签使用Core格式化，不再本地拼接名称 | API13Spec四组各52项、CharacterNames77项通过；短名／全服／完整身份实机验收完成 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboHunterPets | 部分接入（代码／离线通过，待实机） | Forever 1.0.0 工作树，API15 检查 `character-name-format:1`；主窗口猎人选择和悬停分组的角色名用 `Characters:FormatName`；2026-12-23 Forever 工作树按 B-005 显式传 `nameMode = "short"`（`Forever/Page.lua`），`Stable/OfflinePetPage.lua`（Mists／Retail）仍待修 | TrackingSpec 覆盖两名猎人加一名非猎人，并断言设了 Core 短名的猎人在下拉中显示短名；短名实机待验 / 2026-12-23 |
| YiboLegacy | 部分接入 | Forever 0.1.0 以 Core ID 关联快照，主表和预览复用 `character-name-format:1` 的短名接口 | 回放通过；客户端短名和预览待验 / 2026-12-03 |
| YiboLegendary | 部分接入（API13 代码完成／客户端验收完成） | 工作树 2.2.0 检查 API13 / `character-name-format:1` 与 FormatName；角色行、行动标题按账号范围格式化，人工确认使用 original/full 身份 | 悬停、列表与完整身份客户端核对待做；名称历史状态不可由自动化或共享表头推定；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboMail | 当前适用范围实机已收口 | 当前工作树 1.2.9-api1 / API13；角色总览与预览复用 FormatName，能力要求见最低版本基线 | 用户2026-10-16确认当前功能实机收口；历史接口、实现观察和兼容边界保留，后续变更按实际范围审查 |
| YiboMounts | 不适用 | [加载清单](../../YiboMounts/YiboMounts.toc) 与图鉴提示／Core 设置适配未发现角色或联系人身份显示 | 新增相应显示需求时重审；坐骑名称与来源格式继续归业务；客户端验收完成：用户确认 2026-10-16 |
| YiboQuestBlocker | 部分接入（代码完成／客户端验收完成） | 工作树 3.1.0：共享表头不再覆盖 Core 格式化；当前角色分组通过 `Characters:FormatName` 使用短名 | 角色短名、同服／跨服表头、职业色和身份 Tooltip 需实机核对；身份 ID 与旧键迁移逻辑保持不变 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboReputation | 部分接入（API13 代码完成，客户端验收完成） | 1.7.1 检查 API13 / `character-name-format:1`；主矩阵、监控预览复用 Core 共享角色表头；遗留当前角色预览显式使用 `FormatName` | 角色短名、同服／跨服提示及职业色客户端验收完成核对；公会名称与公会键仍属公会身份，不作为角色格式化范围 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboRoster | 部分接入（代码／离线通过，待实机） | Forever 0.2.1 工作树：API15 / `character-display-name:1`；结果表行名（`Forever/Format.lua`）、条件编辑器角色列表与角色下拉（`Forever/ConditionEditor.lua`）显式传 `nameMode = "short"`，按 B-005 规定不依赖 Core 默认值；全插件仅此两处调用。UISmoke 1462 项，Core 替身统计未传 `nameMode` 的调用为 0 | 实机核对设置短名后行名、条件编辑器与下拉显示短名 / 2026-12-20 |
| YiboTaskHub | 部分接入 | 2026-10-09 0.3.1 主表执行角色／跨角色受益者、悬停角色标题／摘要复用 CreateMatrixHeader／SetCharacterHeader；FormatName short／sameRealm 用于紧凑角色行，详情执行者和跨角色受益者 original／full。显式检查共享方法，359 项回归及 Core 名称 77 项通过 | 修复 0.3.0 普通文本缺少职业色／统一身份提示；紧凑任务行采用共享控件单行模式；游戏内职业色／跨服身份验收完成；客户端验收完成：用户确认 2026-10-16 |
| YiboTodo | 部分接入 | 工作树 1.3.0 检查 API13 / `character-name-format:1`，角色标签使用 `Characters:FormatName` | 本轮涉及标签已迁移；其他可能属于身份提示的用户文本与客户端显示待审查 / 2026-10-12；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboVault | 部分接入（代码完成／客户端验收完成） | [Tooltip.lua](../../YiboVault/Tooltip.lua) 与 [StoragePage.lua](../../YiboVault/StoragePage.lua) 角色显示使用 `Characters:FormatName`；最低 API13 / `character-name-format:1` | 公会显示、容器名称和公会身份键仍由各自逻辑处理；角色显示客户端验收完成核对 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |

### 首次审查注意事项

1. “所选单服范围内省略服务器”与“相对当前登录服务器省略服务器”是两种不同调用语义。Currency、Legendary 等按 `context.scope` 显示；Mail、Vault 部分显示相对当前角色服务器。新契约与迁移须明确参照范围，不能直接用一种替换另一种。
2. Mail 的 `Recipients:Normalize / Key`、收件地址、规则发件人匹配，Core 的旧键别名及稳定角色 ID，均承担身份或操作语义。迁移只替换显示调用，不能向这些数据写入短名或省略服务器后的显示文本。
3. Mail 的 CacheModel / HistoryModel 已把短名加入搜索文本；它们是检索输入，不是身份标签。后续显示迁移时检查检索一致性，不能机械替换成单一格式化字符串。
4. 共享表头收到 `options.name` 时会覆盖默认短名；QuestBlocker、Currency 当前存在此路径。完成 Core 实现后仍需逐业务核对，不能据共享表头调用将它们记为已接入。

## CAP-002：基础输入

接口与首批验证记录见 [API v7 物品选择与基础输入](API-v7-物品选择与基础输入.md)。Core 入口为 [Theme:CreateInput](../UI/Input.lua)。

首次登记为 2026-10-07；以下条目于 2026-10-08 静态复核。输入控件专项历史验证本轮未重跑；最低版本按上方基线更新。

| 插件 | 状态 | 已覆盖 / 证据 | 剩余范围与接入版本 |
| --- | --- | --- | --- |
| YiboAltoBoss | 部分接入（适用代码完成，客户端验收完成） | API13 / basic-input:1 / level-filter:1；NPC与小时上限使用 CreateInput，等级表达式委托Core，旧重复过滤面板及解析已清理 | 中文输入法、失焦／提交及英文布局验收完成 / 2026-10-14；客户端验收完成：用户确认 2026-10-16 |
| YiboAutoOpen | 当前功能已实机收口 | 历史实现观察保留：[Settings.lua](../../YiboAutoOpen/Settings.lua) 中空位、物品、确认来源和别名输入均本地创建 | 用户2026-10-16确认；独立运行与OptionalDeps边界继续有效，后续变更按实际Core能力复核 |
| YiboBeastPaths | 部分接入（适用调用代码完成／客户端验收完成） | 1.7.0 Core 维护页多行导出迁移 CreateInput，最低 API13 / basic-input:1；不限长度、换行、IME／焦点生命周期；旧独立 DebugCalibrator 布局不由 Core 页面构建 | Core13IntegrationSpec 与双语 CoreDebugViewSmoke 通过，长文本复制与 IME 客户端验收完成，见 [接入说明](../../_NonRelease/_Archive/YiboBeastPaths/Docs/Core-API13-接入说明.md) / 2026-10-13；客户端验收完成：用户确认 2026-10-16 |
| YiboBuilds | 不适用 | 当前账号页面与设置接入代码未发现本地 EditBox | 新增输入时使用公共控件；无接入版本；客户端验收完成：用户确认 2026-10-16 |
| YiboCrafting | 部分接入（代码完成／客户端验收完成） | 1.2.0 搜索使用 CreateInput 的 OnChanged／OnSubmit／OnFocus 与共享清空，保留 Core IME／隐藏生命周期；API13 / basic-input:1 | 真实 Input 模块与 IME 合成回归通过，AUD-012 代码关闭；实际输入客户端验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboCurrency | 已接入（所列范围） | 0.9.1工作树 / API13；自定义选择器复用公共输入，检查basic-input:1及实际方法 | 中文／英文CoreItemControlsSpec通过；游戏内输入与布局验收完成 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboHunterPets | 部分接入（代码／离线通过，待实机） | Forever 1.0.0 工作树，API15 检查 `basic-input:1`；主窗口搜索框复用 Core `CreateInput`（清除按钮、占位文字），过滤和角色选择复用 Core 下拉 | 搜索与过滤组合回放通过；中文输入法和焦点实机待验 / 2026-12-12 |
| YiboLegacy | 部分接入 | 0.1.1 Forever / API14 检查 `basic-input:1`；挑战搜索复用 Core 输入、清空及 IME，分类复用 Core 下拉 | 缺失能力停止、输入和分类样本回放通过；中文输入法、焦点和布局待客户端验收 / 2026-12-03 |
| YiboLegendary | 不适用 | 当前业务页与业务设置未发现本地 EditBox | 新增输入时使用公共控件；无接入版本；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboMail | 当前适用范围实机已收口 | 当前工作树 1.2.9-api1 / API13；Core 托管设置中的适用输入接入 basic-input:1 | 用户2026-10-16确认当前功能实机收口；历史接口、实现观察和兼容边界保留，后续变更按实际范围审查 |
| YiboMounts | 不适用 | 图鉴及 Core 设置适配未发现本地 EditBox | 新增输入时使用公共控件；无接入版本；客户端验收完成：用户确认 2026-10-16 |
| YiboQuestBlocker | 部分接入（双目标代码与离线验证完成） | 2026-11-26：Mists 3.2.1／Forever 0.1.0 统一使用 `CreateInput` 和 `Core.LevelFilter`，启动检查 API14、`basic-input:1`、`level-filter:1`。任务 ID 校验及目标默认值在业务层 | 双目标构建及包回放通过，MoP 既有输入控件客户端证据保留。新字节及 Forever 实机输入待验。 [实现与验收](../../YiboQuestBlocker/YiboQuestBlocker_设计文档.md#11-双目标实现与验收2026-11-26) |
| YiboReputation | 部分接入（API13 代码完成，客户端验收完成） | 1.7.1 矩阵搜索使用 `Theme:CreateInput`，检查 `basic-input:1`；保留输入值、清空按钮并复用 IME 处理 | 中文输入法合成、清空／焦点及英文布局客户端验收完成核对 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboTaskHub | 部分接入（本轮范围） | 2026-10-10 0.4.0 TargetsPage 的搜索使用 CreateInput(clearable=true)，复用清空与 IME 处理；检查 API11 / basic-input:1 及方法；BossTargetsSpec 覆盖缺失能力停止和真实标签页操作 | 新增输入均已收拢，中文输入法与客户端布局验收完成；无物品选择需求；客户端验收完成：用户确认 2026-10-16 |
| YiboTodo | 不适用 | 当前待办设置与页面未发现本地 EditBox | 新增输入时使用公共控件；无接入版本；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboVault | 部分接入（适用输入已收拢） | [StoragePage.lua](../../YiboVault/StoragePage.lua) 搜索与 [AccountPage.lua](../../YiboVault/AccountPage.lua) 物品过滤均使用 Core `CreateInput`；初始化检查 API13 / `basic-input:1` 和方法 | IME、输入交互及设置布局客户端验收完成验收 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |

## CAP-003：物品解析、选择与操作确认

R1-09（2026-10-27）：物品缓存失败与includeBags读取失败文案分开，公开返回形状与能力版本保持；791项语言／失败专项及ItemControls通过，客户端新提示待验。单项item-picker:1兼容，批量需item-picker:2；见[当前契约](API-v13-R1共享底座兼容与失败契约.md)。

公共契约与验证依据同 [API v7 文档](API-v7-物品选择与基础输入.md)。业务保存、执行、物品准入与风险文案由消费方提供；不是所有物品展示或扫描都需要选择器。

初次审查为 2026-10-07；以下条目于 2026-10-08 静态复核。状态只覆盖所述功能；Smoke／控件专项等此前通过记录为历史证据，本轮重跑范围见审查边界。

| 插件 | 状态 | 已覆盖 / 证据 | 剩余范围与接入版本 |
| --- | --- | --- | --- |
| YiboAltoBoss | 部分接入（确认代码完成，客户端验收完成） | API13 Core.ItemConfirmation；目标移除位于数据区末尾，复核目标并在隐藏时取消 | NPC非物品，物品解析／选择不适用；确认／取消／切页验收完成 / 2026-10-14；客户端验收完成：用户确认 2026-10-16 |
| YiboAutoOpen | 当前功能已实机收口 | 历史实现观察保留：[ItemResolver.lua](../../YiboAutoOpen/ItemResolver.lua) 本地解析物品 ID／链接／名字；设置仍有本地输入 | 用户2026-10-16确认；独立运行与OptionalDeps边界继续有效，后续变更按实际Core能力复核 |
| YiboBeastPaths | 不适用 | 路线维护以坐标和路线数据为输入 | 无物品录入迁移项；客户端验收完成：用户确认 2026-10-16 |
| YiboBuilds | 不适用 | 当前构筑页面读取装备／配方数据，未发现可直接替换的物品输入选择器 | 业务动作与装备应用不自动纳入此项；客户端验收完成：用户确认 2026-10-16 |
| YiboCrafting | 部分接入（适用展示代码完成） | 1.2.0 / API13 / item-resolver:1；资料经 GetInfo，搜索只读已缓存项，事件去重；无物品编辑／批量确认／图标选择需求 | SearchPerformance／Smoke 通过；Tooltip 与实际搜索性能客户端验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboCurrency | 已接入（所列范围） | 0.9.1工作树 / API13；Settings复用CreateItemPicker、ItemResolver与ItemConfirmation，删除位于数据区末尾 | 中英文CoreItemControlsSpec通过；游戏内验收完成 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboLegendary | 不适用 | 人工目标确认不是物品身份选择 | 不为统一形式改造成物品确认器；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboMail | 既有范围实机收口；1.2.25退信确认部分接入（确认／取消实机通过，生命周期与缺方法待验） | 附件解析及规则物品选择沿用原公开接口；1.2.25-api1 MoP单封／批量退信新增Core.ItemConfirmation:Show，隐藏／关闭取消句柄，确认后复核选择、邮箱generation及全部可见邮件；初始化检查最低API13与Show方法。ReturnUISpec及InboxReleaseSpec覆盖确认／取消和缺方法升级停止 | 既有范围用户2026-10-16确认；2026-10-22用户确认普通单封／批量、二次确认／取消、金币／COD退信及退回内容通过；AH取消上架、按钮置灰、混选及收取通过。隐藏关闭／缺方法提示等专项仍待实机，详见[方案与验收](../../YiboMail/Docs/Mists-单封与批量退信方案与验收.md)。Forever未接入操作 |
| YiboMounts | 不适用 | 当前图鉴读取坐骑／物品来源，未提供通用物品录入 | 展示与来源查询不自动替换成选择器；客户端验收完成：用户确认 2026-10-16 |
| YiboQuestBlocker | 不适用 | 手动输入任务 ID | 校验与操作归任务业务；客户端验收完成：用户确认 2026-10-16 |
| YiboReputation | 不适用 | 搜索声望目录，未发现通用物品身份录入 | 声望搜索不属于物品解析；客户端验收完成：用户确认 2026-10-16 |
| YiboTaskHub | 部分接入 | 2026-10-09 0.3.1 的 Presentation 为三展示面使用 ItemResolver:GetInfo／Request 加载 item.itemID 图标；显式检查 API11 / item-resolver:1 和方法；来源 icon 直接渲染，缺失时通用任务图标 | OverviewSpec 包含一次请求、加载完成、非法元数据与缺能力停止；共 359 项回归通过，游戏内图标与加载效果验收完成；后续编辑器仍需重新评估控件；客户端验收完成：用户确认 2026-10-16 |
| YiboTodo | 不适用 | 当前配置选择活动／目标，未发现通用物品身份录入 | 活动 ID 与业务条件不属于物品解析；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboVault | 部分接入（展示及本轮MoP原生链接解析代码完成） | StoragePage 格子复用 `item-resolver:1` 加载展示；2026-10-22 Mists/Collector缺itemID时使用Parse，Common/CoreIntegration检查API13、能力及Parse／GetInfo／Request | 新解析及缺Parse停止专项、双端与覆盖模拟通过，新增路径实机待验；无损variantKey由业务记录格式保留，详见拆分验收。旧展示用户2026-10-16确认范围保留，未触及解析调用继续按后续修改审查 / 2026-10-22 |

## CAP-004：账号页面、入口与设置接入基线

2026-12-04 CAP-004 新增 `settings-workbench:2`（Core 1.22.0／0.12.0／0.11.0 工作树，API15 不变，未发布）。Core 通用设置拆为常规、窗口、角色、排序与过滤、页面与入口、字段与悬停、信息条七页：页面与入口改为一张“页面｜显示｜小地图｜Broker｜内置条”开关表，恢复默认使用各入口注册时的 `defaultChannels`；字段与悬停改为“左侧页面列表＋右侧主表／悬停清单”，沿用“悬停⊆主表”和 `IsAvailable` 规则；旧的“显示与入口”矩阵渲染已删除。角色档案的档案筛选和“含隐藏角色”移到角色档案页工具栏。旧目标 ID（`core`／`sorting`／`filters`／`display`）、业务页面 ID 和 `addon-settings:*` 继续可用。业务注册接口不变，**没有业务插件需要随之修改**，各插件接入状态不变。SettingsWorkbenchSpec 共 13571 项通过（三目标 × 中英文 × 0／1／25／60 角色 × 默认／窄外壳 × 七页，以及角色操作、旧 ID、恢复默认、悬停子集、晚注册／注销、面板报错占位）；随布局更新的旧规格已同步，全量规格无新增失败；实机待验。[接入说明](API-v6-业务插件增量接入指南.md#11-settings-workbench2core-1220012001100api15-不变2026-12-04)

2026-11-26 YiboQuestBlocker 的共用悬停接入现有 `context:SetTitleBarControl`，由 Core 管理暂停／恢复按钮的标题栏位置及页面切换清理。沿用 API14／`account-view:2` 门槛。使用 Core Forever 0.3.0／MoP 1.13.0 的离线包回放通过。用户实测 Forever 0.1.3 的新样式和暂停／恢复通过，MoP 新按钮实机待验。

2026-10-29切页生命周期：Core共享设置host的refreshPanel／refreshPage限于当前可见、注册身份及托管所有者匹配的设置目标，隐藏或离开时不执行旧UI工作；返回原目标时保留旧控件回调可用，业务notifyPageChanged独立。预览导航省去旧主页面重绘、布局重复恢复，保留公开退出／入口开关及重复悬停的返回状态。API／能力不变，无新增业务接入，既有插件接入状态不升级；66项适用回归及三个目标构建校验通过，新字节实机待验。契约见[接入指南](API-v6-业务插件增量接入指南.md)，证据见[专项记录](../../Docs/Core-性能排查合并记录-2026-10-29.md#切页回调与预览)。

2026-10-29 轻量账号上下文：Core 已提供 account-identity-context:1 / API13，保留页面准入／范围／排序而不复制 domains；Mail 登录提醒首个接入，缺能力在业务初始化前停止。契约见 API-v13-轻量账号上下文.md，62 项离线回归通过，实机待验。

2026-10-30 当前角色行／列外框收归（CAP-004）：UITheme 统一持有外框控件并负责创建、复用、样式、边距、锚点、裁切边界和显隐；业务页面仅提交当前行状态，或列的表头／viewport／布局边界。已迁移 Core 角色档案及 AltoBoss、Crafting、Currency、Legendary、QuestBlocker、Reputation、Todo 的现有外框调用；不改角色档案身份、业务存档或表格数据。最低版本/API 门槛是否需要调整按用户要求留待后续评估，本条不作推断。代码静态引用核对完成；统一构建校验及游戏客户端截图复验待做。


R2 Retail（2026-10-27）：共享窗口／入口／设置代码已接入Retail0.1.0；用户确认/yco及各页正常，当前仅身份／等级两字段。真实宿主、战斗、边界与完整三通道验收待补；既有消费者未变，见[本阶段记录](R2-01-02-Retail目标与构建实施验收.md)。

R1-09（2026-10-27）：About状态／版本区域以会话资源完整插值，明确未安装、状态不可读、版本未知和仅注册；布局／接口不变。新增双语路径离线通过、实机待验，见[收尾记录](R1-09-文案与契约文档收尾验收.md)。

R1-08复核（2026-10-27）：注册／冲突语义保持；页面注销关闭本页预览并清除旧实例槽，新注册执行新的Create。465项双目标契约专项覆盖同源预览、范围、分页与只读缓存；新增生命周期实机待验，见[本阶段记录](R1-07-08-目标元数据与通用契约实施验收.md)。

2026-10-18：Core 升至 1.12.7 / API 13，修正 `HandleEntryClick` 的业务入口右键路由，Core 入口仍打开“显示与入口”，业务 Broker／小地图／内置条直接打开其解析后业务页面对应的 Core 设置项；左键行为不变。无需新增能力版本或业务插件本地接入。契约见 [三通道入口与内置条](API-v13-入口三通道与内置条.md)。

2026-10-13：Core 1.12.1 / API13 工作树新增 `account-preview-characters:1`，公开页面字段 `previewCharacterLimit`，默认20名兼容、false保留全部准入角色。契约见 [悬停角色范围](API-v13-悬停角色范围.md)。消费者按技术名：YiboMail 1.2.13 已接入代码，显式检查能力；WorkspaceSpec 验证24角色跨服务器、末位仓库角色、旧默认与显式数量，中英文1／4／18／24行含提醒／无提醒完整尺寸与受限滚动、缺失能力停止。客户端仍待验收，记部分接入；其它业务插件新字段待评估，默认行为保持。CAP-001 本轮服务器名称继续复用 FormatName，以选中范围为参考；CAP-002 原生输入未改、CAP-003 附件解析未改、CAP-005 队列通知未改、CAP-006 无新增引导、CAP-007 既有 identityOnly 保持、CAP-008 既有目标绑定保持，无新增本地公共能力实现。

2026-10-11：Core 工作树 API13 新增 [三通道入口与内置条契约](API-v13-入口三通道与内置条.md)，起始提供 account-entry:2 / builtin-entry-bar:2、schema11；后续 `builtin-entry-bar` 已向后兼容升至 v3，见 2026-10-12 更新。旧 RegisterBusinessEntry/defaultMode/legacyIDs 兼容，不提高未改业务插件最低版本。Core 的小地图／Broker／内置条及设置已统一接入，1156项入口／布局专项与相关回归通过；真实业务客户端验收待完成，各插件下表状态不因此变更。没有新增业务本地实现，后续主动消费新 API 时检查 API13 及所需能力。最近审查 2026-10-12；证据见实施记录。

2026-10-09 0.3.0 收拢：AccountPage 新来源／状态下拉全部使用 UITheme:CreateDropdown；预览继续消费可用高度预算；HUD／登录列表入口使用 SetPageScope 与 ShowPage 回到全服第一页。新增 OverviewSpec 验证折叠／展开、筛选、行池按钮及入口重置；无新增 Core 接口。用户 0.2.1 截图证实上一轮修复生效，本轮 UI 仍待验收，见 [收拢记录](../../Docs/行动中心-概念图收拢与流程修正.md)。

2026-10-09 O4／O5 联合复核增加 [视图可用高度](API-v11-视图可用高度.md)：Core 1.10.0 / API v11 / account-surface-budget:1，主页面与悬停在测量前提供高度预算，原有页面行为兼容。TaskHub 0.2.1 显式检查并直接消费；SurfacesSpec 现为 95 项，含真实 Core 测量、压缩后尺寸与缺能力停止。用户 0.2.0 截图已定位问题，修复后仍待客户端验收；其余业务页未触及。

2026-10-09 O4 按真实需求补齐 [角色准入通知](API-v11-角色准入通知.md)：Core 1.10.0 / API v11 / account-character-admission:1，隐藏及默认页面等级筛选有效变化后发出隔离事件。TaskHub 为首个消费者；无改动和无效输入不通知，订阅可清理。SurfacesSpec 追加 86 项检查包含实际 AccountView 路径，游戏内尚未验收。

已有公开接口见 [API v5](API-v5-业务插件接入指南.md)、[API v6](API-v6-业务插件增量接入指南.md) 与 [统一协作计划](Core-0.3-统一协作与改造计划.md)。下表登记源码路径，**不是运行时验收表**；存在注册路径统一记为部分接入，待验证实际行为和遗留分支后才能关闭本条目。2026-10-08 已静态复核；首次发布版本未逐一追溯。首次提示增量独立记录于 CAP-006。

| 插件 | 状态 | 已有接入与证据 | 剩余核对范围 |
| --- | --- | --- | --- |
| YiboAltoBoss | 部分接入（适用代码完成，客户端验收完成） | API13 / account-view:2 / account-entry:2；仅Core设置／账号页／入口；固定副本选择接入account-preview-field-groups:1；独立设置壳、旧窗口及小地图接口已移除 | 旧SavedVariables字段保留而不读取；双语布局及入口组合验收完成 / 2026-10-14；客户端验收完成：用户确认 2026-10-16 |
| YiboAutoOpen | 当前功能已实机收口 | [CoreIntegration.lua](../../YiboAutoOpen/CoreIntegration.lua) 检查 API13、`localization:1` 与设置 UI 后可选注册统一业务设置；基础队列独立运行 | 用户2026-10-16确认现有功能验收；Core可选设置要求API13／localization:1，发行状态待核对 |
| YiboBeastPaths | 部分接入 | 1.9 接入兽栏页、准入、预览及 Core 入口；模拟通过，实机和真实快照待验；2026-11-13 |
| YiboBuilds | 部分接入（代码／离线通过，客户端验收完成） | API13统一页面与三通道入口；设置元数据双语，预览字段副本及ID校验；没有独立业务设置面板 | Core13Spec验证能力不足停止与重复注册；最低API13 / account-view:2 / account-entry:2；2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboCrafting | 部分接入（代码完成／客户端验收完成） | 1.2.0 / API13；统一账号页、共享矩阵视觉／滚动／分页、嵌入设置、三通道注册和同快照预览；按业务快照准入和高度预算投影 | CoreAdaptation 通过；实际入口／字段／安全边界客户端验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboCurrency | 部分接入（适用代码完成／客户端验收完成） | 0.9.1工作树 / Core1.12.4工作树 / API13，检查account-dynamic-fields:1、account-entry:2、account-preview-field-groups:1及表面／准入能力；自有目录动态字段注册、档案金币Provider、previewColumns、同源矩阵及可选悬停转置、统一工作台、三通道默认关闭 | 旧选择保留、动态增删、主表／悬停一致性：API13Spec四组各52项及EntryBar1133项通过；真实客户端验收完成 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboHunterPets | 部分接入（代码／离线通过，待实机） | Forever 1.0.0 工作树，API15 检查 `account-view:2`、`account-entry:2`、`settings-workbench:2`。账号页 `hunter-pets` 为技能总表加过滤；悬停在同一页面帧以 `context.preview` 构建，只列有追踪项的猎人，按 AGENTS.md 任务型例外记录于[实施方案 §4.2](../../Docs/猎人宠物助手-产品与多端实施方案.md#42-界面形态2026-12-12-定稿)。入口 `ypt` 以 `RegisterBusinessEntry` 注册，`defaultChannels` 三项显式为 false。Tooltip 五项显示开关以 `settings.CreateSettingsPanel` 托管在设置工作台 | 页面、悬停、设置面板渲染无错误，入口单次注册；窗口尺寸、滚动、悬停宽度和中英文实机待验 / 2026-12-12 |
| YiboLegacy | 部分接入 | Forever 0.1.0 检查 `account-view:2`、`account-entry:2` 及角色准入和预览能力，复用 Core 账号页、三入口生命周期和通用设置；0.1.2 v2 页面另检查 `account-surface-budget:2` 及所用方法，角色列复用 `GetScrollSurfaceWidth`／`FitRepeatedColumnWidth`／`GetColumnPage`／`UpdateColumnPager`（`columnPager=true`）、Core 表头、角色表头与当前角色行列描边，二级分类复用页签／下拉 | 样本回放覆盖全部新页面、窄窗口退回下拉与悬停准入；入口组合、角色范围、列宽分页和客户端视觉待验 / 2026-12-03 |
| YiboLegendary | 部分接入（API13 代码完成／客户端验收完成） | 工作树 2.2.0 检查 `account-view:2`、`account-entry:2`，注册本地化页面与 Core 业务设置，三入口默认关闭 | 核对悬停角色范围、完整矩阵、设置与三入口开关；本轮最低版本升至 API13；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboMail | 当前适用范围实机已收口 | [AccountPage.lua](../../YiboMail/AccountPage.lua) 注册页面、入口与业务设置 | 用户2026-10-16确认现有账号页、入口、设置与邮件功能收口；当前版本发行待核对 |
| YiboMounts | 部分接入（可选设置增强） | 1.0.0 检查 Core API13、初始化状态与 `localization:1`，注册 Locale 资源和 v6 设置面板；TOC 使用 `OptionalDeps: YiboCore` 保证加载顺序，未转为硬依赖 | Core 缺失／低版本时保留独立来源 Tooltip，停用收藏状态与 Core 设置；游戏内注册、设置保存和 Core 缺失／旧版路径验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboQuestBlocker | 部分接入（API13 代码完成／客户端验收完成） | 工作树 3.1.0 检查 API13、`account-view:2` 与 `account-entry:2`；页面注册预览字段；Broker、小地图、内置信息条入口首次均关闭；业务设置仍交给 Core 工作台托管 | 核对账号页与悬停快照／准入／筛选一致性、字段可见性、三入口独立开关／右键设置路由、设置保存与安全高度；未消费的 `account-surface-budget:1` 不列为依赖 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboReputation | 部分接入（API13 代码完成，客户端验收完成） | 1.7.1 检查 `account-view:2`、`account-surface-budget:1` 与页面所需方法；保留 Core 统一页面、入口、设置、悬停预览和 20 角色默认范围 | 英文入口／布局与页面尺寸客户端验收完成验收；声望由 Reputation 自有 Store 提供；旧 Core 只用于导入，角色删除接入 CharacterCleanup，87 项专项通过 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboRoster | 部分接入（代码／离线通过，待实机） | Forever 0.1.1 工作树：API15，检查 `account-view:2`、`account-entry:2`、`settings-workbench:2` 及 `Entry.RegisterBusinessEntry`，缺失时提示升级、写库前停止。入口 `yrs` 由 `RegisterBusinessEntry` 注册（可重复调用），按 2026-12-10 新规默认 `{ minimap=false, broker=false, builtinBar=false }`。左键经 Core 打开 `roster` 页，右键由 Core 处理。悬停是规划类任务型布局，由 Core 在同一页面帧以 `context.preview` 构建：方案名、账号摘要，每个方案角色一行目标专业／未完成交接，未采集与未建单独标示。两个仅悬停列存于 `settings.previewColumns`，默认开启。目标取值与页面共用 `Data.TargetValue`，实际专业与页面共用 `Data.ReadCharacter`（CAP-011） | UISmoke 757 项通过，含 Core 替身的入口单次注册、无方案／部分完成／未采集／未建四态中英文悬停，以及真实 Forever Core 清单下的入口登记、左键打开页面和悬停路由。实机待验：信息条图标与名称、悬停位置与滚动、小地图／Broker 改选、恢复默认、字段与悬停列开关 / 2026-12-10 |
| YiboTaskHub | 部分接入 | 0.5.0 检查 API13 / account-entry:2、builtin-entry-bar:1，RegisterBusinessEntry 通过 defaultChannels 明确三个入口默认关闭；保留 Core 对用户选择的统一管理 | ActionIntegrationSpec 检查最低 API 与默认值；客户端验证三个通道切换、悬停与页面跳转待做；旧截图不替代新编辑器、窄窗口、IME 和完整登录流程验收；客户端验收完成：用户确认 2026-10-16 |
| YiboTodo | 部分接入 | 工作树 1.3.0 整体最低 API13；检查 `account-view:2`、`character-identity:1`、`character-name-format:1`、`account-entry:2`、`localization:1`；入口显式默认关闭三个通道 | Core 注册、设置与低版本停止验收完成证；首次提示独立见 CAP-006；中英文与三个入口通道待客户端验收 / 2026-10-12；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboVault | 部分接入（适用接口代码完成） | [AccountPage.lua](../../YiboVault/AccountPage.lua) 注册账号页、Core 业务设置及 `account-entry:2` 三通道入口；默认通道均关闭，最低 API13 | 账号页、入口通道与统一设置工作台行为客户端验收完成验收；固定仓储页面由 Core 统一页面容器处理，不消费动态高度预算 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |

### CAP-004 增量：统一滚动表面预算（2026-10-16）

Core1.12.6 / API13未发布工作树提供account-surface-budget:2，[契约](API-v13-滚动表面预算.md)。Core按最终主窗口／入口悬停高度统一决定槽宽、向上取整及自然宽度优先，业务声明scrollContentHeight／scrollFixedHeight并通过GetScrollSurfaceWidth读取最终可用宽度。业务不再手工加减滚动槽；v1兼容。公共预算与账号页面本轮完成验证，不等于所有业务已迁移。

| 插件／区域（技术名排序） | 本轮状态／剩余范围 | 证据与触发点 |
| --- | --- | --- |
| YiboAltoBoss账号矩阵／锁定矩阵 | 已接入（2.7.1工作树；本轮范围离线通过，用户实机确认）；要求预算2及实际方法，主表两方向声明，锁定矩阵使用Core滚动容器 | MatrixBudget四组各100项、InstanceKills56；用户已确认本轮实机检查无问题；2026-10-16 |
| YiboCrafting账号／悬停矩阵 | 已接入（1.2.1工作树；本轮范围离线通过，用户实机确认）；预算2、分组／筛选计划与快照复用、显式悬停声明；专业多面板详情不套单矩阵预算 | MatrixBudget四组各100项，CoreAdaptation／CoreNameIntegration／Smoke／SearchPerformance／采集与目标回归；2026-10-16 |
| YiboCurrency主表／两种悬停 | 已接入（0.9.2工作树；本轮范围离线通过，用户实机确认）；显式要求预算2，取消本地槽宽计算 | 四组API13各52、Core预算10项及完整迁移回归；2026-10-16 |
| YiboLegendary目标列预览 | 已接入（2.2.3工作树；本轮范围离线通过，用户实机确认）；实际为角色行／目标列，预算2、图例固定高度、完整目标宽度及Core目标切片；升级检查已补 | MatrixBudget四组各100项含实际预览渲染、窄屏切片、字段隐藏与缺方法拒绝；2026-10-16 |
| YiboQuestBlocker主表／悬停 | 已接入（3.1.1工作树；本轮范围离线通过，用户实机确认）；要求预算2，完整角色范围任务分组与空态高度、Core宽度及悬停声明；隐藏角色字段无空页 | MatrixBudget四组各100项含实际主表／悬停、分组与分页一致及旧预算拒绝；2026-10-16 |
| YiboReputation主矩阵 | 已接入（1.7.2工作树；本轮范围离线通过，用户实机确认）；显式要求预算2，取消本地rows>20补槽，完整范围行发现后再切角色列 | 88+39迁移／清理、HoverSpec；用户已确认本轮实机检查无问题；2026-10-16 |
| YiboReputation监控预览 | 本次滚动槽不适用：独立布局声明verticalOverflow=none，没有纵向ScrollFrame | 保留既有分页和悬停检查，不预留空槽 |

Mail缓存／规则／原生界面的滚动槽调用属于独立内嵌列表，不是账号窗口自然宽度，不能直接套用窗口预算；后续触及这些独立容器时再评估适用的Core布局工具。Mail／Vault／Todo／TaskHub等页面本轮仅发现固定／行向或压缩布局，未做新预算的逐回调验收，保持待评估，不登记已接入。Core档案为字段列投影，不在本次角色列分页迁移范围。

CoreScrollBudget10、EntryBar1133、Contracts90、CharacterNames77与84文件语法及三owner语言检查通过。TaskHub旧SurfacesSpec前置Todo语言夹具失败，记录在契约中，不宣称整体通过。此次无运行时版本更新、提交、推送或打包。业务数据归属没有变化。

2026-10-16验收与版本补记：用户反馈“已实机看过没问题”，以上六插件本轮矩阵预算范围记为已接入；不扩展为其它功能或全部语言组合均已验收。配套工作树版本为Core1.12.6、AltoBoss2.7.1、Crafting1.2.1、Currency0.9.2、Legendary2.2.3、QuestBlocker3.1.1、Reputation1.7.2；API13及预算能力2不变，尚未提交、推送或打包发布。

## CAP-005：通用跨业务能力连接

2026-12-18 追加：YiboTodo 1.5.0（仅 Mists）注册 `action.opportunities` v1.0（`YiboTodo:opportunities`，关注 todo-current／cooldown-ready／todo-others，触发 login、reset，外加数据变化通知），复用 Todo 页面同一快照，未知不算未完成。Core API16＋`business-providers:1` 为可选门槛，不满足时静默跳过，Todo 总体最低仍为 API14。旧 `action.todo` v1 三个 Provider 仍保留注册，供 `GoalTargets` 与 `ActionIntegrationSpec` 使用，TaskHub 1.0 不再读取。`Tests/OpportunitiesSpec.lua` 93 项（真实 Core＋TaskHub，含中枢 `GetRows` 非空）与 10 个既有冒烟测试通过；实机待验。

2026-12-18 行动中心 P3：`action.opportunities` v1.0 首批四个 Provider 接入，均复用 Core API16／`business-providers:1`，由 YiboTaskHub 1.0 枚举消费；不新增 Core 能力或版本。YiboMail Mists 1.9.0-api1／Forever 0.8.0-api1（`YiboMail:opportunities`，另调用 `vault.items` ≥1.1 `GetPersonalCounts` 读取当前角色背包数量，索引未就绪时返回 `complete=false`），YiboVault 1.7.0-api1／0.11.0-api1（`YiboVault:opportunities`），YiboCrafting 1.5.0／0.5.0（`YiboCrafting:opportunities`，可选消费 CAP-024），YiboCurrency 1.2.0／0.3.0（`YiboCurrency:opportunities`）。各插件 Core 低于 API16 时只不注册此来源，总体最低版本不变。离线：Mail 190、Vault 132、Crafting 59、Currency 75 项，与 Core、TaskHub、集成回归合计 114 个 spec 通过；实机待验。契约见 [行动中心重做方案第 4 节](../../Docs/行动中心-重做方案.md#4-契约-actionopportunities-v1)，接入状态见其 6.1 节。

2026-11-24 Mail／Vault 的 Mists 与 Forever 复用 Core API14／`business-services:1`，通过 `mail.items` 1.2 可选传递按角色汇总的在途金币。Vault 监听契约就绪、变更与注销，金额单独显示，原有物品来源仍可独立使用。复用 CAP-004 账号页与 CAP-009 owner 中英文资源。双端 128 项专项与组合包回放通过，实机待验，Core 能力版本维持现状。[契约](../../Docs/YiboVault-Mail-API-v1-契约.md)

2026-10-29 Mail 在途服务：本地私有查询返回给已注册 Core.Contracts，由 Core 完成唯一边界隔离，直接 Mail API 仍复制，没有给业务消费方内部表引用。mail.items v1版本、缓存代次、失败和匹配语义不变；62项离线回归含双路径返回值修改隔离，实机待验，见[登录快照记录](../../Docs/Mail-性能排查合并记录-2026-10-29.md#登录提醒与账号快照)。

2026-10-29 Mail 登录占用审查：本次仅 Store 在既有就绪入口内共享值完全相同的附件观察，属于 Mail 私有数据管理；不新增 Core 公共能力或版本，不改 Contracts／角色目录／公开副本隔离。59 项离线回归通过，用户实数据只读重放保留全值，Mists／Forever 新字节实机待验。见[登录记录](../../Docs/Mail-性能排查合并记录-2026-10-29.md#登录常驻内存)。

2026-10-29 Mail 连续会话：复用既有 Contracts／角色身份／UITheme（规则提示清理使用 ClearTooltip），没有新增 Core 能力、最低版本或跨业务耦合。Mists 关闭释放批次、界面与派生缓存；mail.items v1 结果隔离与版本保持，后续查询可重建。58 项离线回归、14 批／5,040 附件及弱引用验证通过，完整历史保留，实机性能及恢复待验。见[会话记录](../../Docs/Mail-性能排查合并记录-2026-10-29.md#连续收件与关闭释放)。

2026-10-29 Mail 收件专项审查：仅 Mail 私有历史复制与 mail.items 实现优化，继续已有角色身份／目录和 Contracts 隔离，不新增 Core 公共能力、最低版本或跨业务耦合。无有效寄信时跳过收件证据解析，有寄信和重复／时间匹配契约保持；55 项当前离线回归通过，客户端待验。见[收件内存记录](../../Docs/Mail-性能排查合并记录-2026-10-29.md#批量收件内存)。

2026-10-29 Mail/Vault 缓存增量：mail.items v1 GetState 可选 transfersRevision，与角色 revision 区分纯状态和全账号在途证据变更。Vault 按数值提示、状态／观察时间、注册身份复用消费者私有快照，角色目录事件独立失效；缺提示的旧提供方沿用全局 revision。Core 契约隔离保持，Vault 去掉其后的二次复制；无直接业务对象／存档读取，最低 Core API13 与服务版本保持。52 项离线回归含真实集成、旧提示缺失、晚注册、目录和在途失效，客户端待验。见[契约](../../YiboMail/Docs/邮件状态与在途缓存版本.md)和[第三轮记录](../../Docs/Archive/性能修复-第三轮-2026-10-29.md)。

R1-08复核（2026-10-27）：同方法引用重入、版本／方法变化拒绝、服务冲突、Provider聚合、晚发现和注销后的旧descriptor均按原契约验证；未新增Service或业务接入。见[本阶段记录](R1-07-08-目标元数据与通用契约实施验收.md)。

2026-10-09 0.3.0 收拢：action.todo v1.0 增加可选 icon 显示元数据，Mail 1.2.5-api1 从自己附件快照提供纹理；中心验证并通用渲染，不按提供方技术名分支。MailSourceSpec 56 项、OverviewSpec 43 项，连同原集成与展示共 327 项。折叠只改变投影，保留所有原始身份、数量与业务引用。

2026-10-09 联合复核：Mail 1.2.4-api1 对 Schedule 的快照失效和同内容成功扫描的恢复发布已有 Items 事实，再由既有 action.todo Provider 合并通知。查询仍只读，不改变契约版本；TASK 通用消费，无来源分支。MailSourceSpec 55 项，连同展示及原集成共 283 项通过；邮件运行／启动／原生界面／API 回归通过。原始缺陷截图与修复后待验收项见 [联合记录](../../Docs/行动中心-O4-O5-联合验收与修复.md)。

### Core 状态与边界

- 初次设计时状态为待实现。2026-10-08 初次静态核对 [Registry](../Runtime/Registry.lua)、[Events](../Runtime/Events.lua)、[Capabilities](../Runtime/Capabilities.lua) 与 [Bootstrap](../Bootstrap.lua)：当时 Core 1.7.1 / API v8 没有跨业务 Service／Provider 调用接口。
- 真实需求为独立行动中心的需求下发、业务待办和角色工作流聚合；Core 只提供连接与生命周期，不接管中心、库存、配方或邮件数据。
- 当前契约：[API v9](API-v9-业务服务与刷新.md)。实现阶段 Core 1.8.0 起提供 Core.Contracts 的最小 Service 注册、发现、隔离调用和注销，能力为 business-services:1；未独立发布 api9，随 v1.9.0-api10 发起发布。本轮已登记 RuntimePerformanceSpec、MailProviderSpec、VaultIntegrationSpec、InboxReleaseSpec 通过；业务接入仍在工作树，游戏内待验收。
- 2026-10-09 工作树已提供 [API v11](API-v11-跨业务Provider.md) / `business-providers:1`；O2 已接入 Todo 首项 action.todo 输出与 TaskHub 消费，ContractsSpec 90 项、集成 70 项与相关回归通过。未发布、客户端待验收，草案 business-contracts:1 不作为实际能力检查。
- 实施范围为真实需要的最小连接、输入输出隔离、冲突、版本、晚注册、注销与通用事件；旧业务调用在涉及范围内逐步接入，既有 Core UI API 行为保持兼容。

### 业务接入台账

以下既有业务接入范围审查日期为 2026-10-08；2026-10-09 更新 Core Provider 实现和 Todo／TaskHub 下一步范围。Mail／Vault／Currency 的既有库存协作已接入最小 Service，最低 API v9，新回归通过不代表新增 Provider 已接入；其余业务状态不因 Core 扩展改变。

| 插件技术名 | 接入状态 | 已覆盖及证据 | 剩余范围与版本 |
| --- | --- | --- | --- |
| YiboAltoBoss | 部分接入（运行代码与自动化完成） | 2026-12-27 MoP API14 提供 boss.raid-evidence 1.0，完整扫描状态变化经 Contracts 通知，DEV-039 离线通过、客户端待验；2026-10-10 2.6.0 经 Core 提供 boss.target-catalog 与 action.todo / planned-targets，消费 task.boss-targets；奖励观察、精确副本／难度、旧目录稳定键及自动投影均由来源负责，136项联动检查通过 | 基础 API13 / localization:1；目标能力继续要求 business-services:1 / business-providers:1，五人本 DBM 可选桥接复用 events:1 与 character-identity:1；客户端映射、窗口、切号及重置验收完成；客户端验收完成：用户确认 2026-10-16 |
| YiboAutoOpen | 待评估 | 无该新连接接入证据 | 真实协作出现时评估，独立开包功能不因此扩展 |
| YiboBeastPaths | 不适用（当前范围） | 路线工具无跨业务查询、聚合或操作；Core 就绪通知复用公开 CORE_READY | 1.7.0 源码审查无业务对象／SavedVariables 读取；真实协作出现时重审 / 2026-10-13；客户端验收完成：用户确认 2026-10-16 |
| YiboBuilds | 部分接入（代码／离线通过，客户端验收完成） | action.targets Provider为构筑所有者提供具体装备强化目标，Core负责发现与操作绑定 | 既有实际应用判断保持；双语标题与错误；最低API13 / business-providers:1 / business-item-actions:1；安全点击客户端验收完成验收；2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboCrafting | 部分接入（当前连接代码完成） | 1.2.0 / API13；action.targets v1.2 注册／发现／公开库存调用，生命周期通知；制造规则与基线归来源，无业务私有访问 | GoalSourcesSpec72／GoalTargets 通过，尊重公开库存 validUntil；可选来源客户端验收完成，配方只读 Service 是后续产品功能 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboCurrency | 已接入（本轮连接范围，客户端验收完成） | 0.9.1工作树 / API13 / business-services:1、business-providers:1、character-archive-providers:1；vault.items经Resolve／Call，TOC无业务依赖，缺失／注销／不兼容／错误回退确认来源，返回覆盖校验 | VaultIntegrationSpec原样通过（已补身份夹具及生命周期回归）；货币权威迁移代码完成，实机验收完成；整角色Vault单一来源或自有随身快照，无旧Core运行读 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboLegendary | 部分接入 | 2026-12-27 MoP DEV-032 通过 business-services:1 读取 boss.raid-evidence 1.0；按角色、注册变化及周界刷新，复用 localization:1 显示未知原因 | API14；LegendaryWeeklySpec、DEV-039 离线通过，实机回包及跨周待验 |
| YiboMail | 部分接入（Provider代码与自动化完成／客户端待验收） | 1.2.11-api1：既有mail.items v1.1 GetTransfers按全账号签名／时间证据索引匹配，纯状态复用缓存且公共revision保持最新；自动查看多封信合并通知。邮件与新邮件查看状态仍由Mail所有，Vault仅经Core Service消费 | 基础API13 / business-services:1；TransfersPerformanceSpec 20角色／3411历史约0.04秒（旧约0.73秒），100封确认1次通知；MailProviderSpec真实服务集成与缺失／不兼容／晚注册通过。客户端仍待复验；logistics／evidence仍未公开 / 2026-10-12 |
| YiboMounts | 不适用 | 1.0.0 全面接入复核：Tooltip 图鉴只读取自身坐骑目录与 Core 账号级设置，无跨业务查询、提供或聚合需求 | 出现真实跨业务需求时按 Service／Provider 契约评估 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboQuestBlocker | 待评估 | 无该新连接接入证据 | 不把阻止接任务当成任务数据能力；真实需求出现再评估；客户端验收完成：用户确认 2026-10-16 |
| YiboReputation | 部分接入（目标 Provider 已接入，客户端验收完成） | 1.7.1 通过 Core.Contracts 注册 action.targets v1.1；Normalize／Evaluate 读取插件自有声望快照，未知友谊等级不回退普通 standingID；迁移专项覆盖已知／未知／采集错误目标判断 | 目标增强 API12 / business-providers:1、business-item-actions:1；总体最低 Core1.12.4 / API13；可选消费者与客户端继续验收 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboTaskHub | 部分接入（1.0 双端代码完成，离线通过，实机待验） | 2026-12-18 1.0.0 工作树（Mists／Forever，未发布）：消费 `action.opportunities` v1（Provider／List）与 `action.targets` v1（Normalize／Evaluate，重开已完成需求时传 `restart = true`）；提供 `action.demands` v1.1（Needs）、`display.feeds` 来源 `YiboTaskHub:hub`；Mists 仍提供 `task.boss-targets` v1。0.x 的 `action.todo` 消费、计划复制与 schema3 迁移已随重做移除。TaskHub 11 份 spec 1120 项、TaskGoalIntegration 5 份 332 项通过 | API16 / business-providers:1 / business-services:1 / floating-display:1 / business-item-actions:5；业务机会来源（P3）未接入；实机待验 |
| YiboTodo | 部分接入（运行代码与自动化完成） | 2026-10-09 1.1.4 注册神纹布与诺米 action.todo，独立 epoch／revision／覆盖与合并通知，持久元数据分开；实际模型及 133 项集成、日常／冷却／动作／旧日常回归通过 | 新集成 API v11 / business-providers:1；基础 UI 保留 API v10。游戏内观察、交付／重置与中心一致性验收完成；当前已扩展至全部适用监控项目，见下方 2026-10-09 全量接入复核；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboVault | 部分接入 | 1.2.1-api1 工作树消费 Mail `mail.items` v1.1 可选转移投影；Query、邮件仓储格与 Tooltip 单独显示在途，且不计入持有小计；vault.items 提升 v1.1 并保持 v1.0 消费兼容；本次未运行自动化 | 插件整体最低 Core API13；Service 仍只需 `business-services:1`。Mail 缺失／v1.0 时保留本地扫描基础行为；客户端联动验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |

行动中心技术名为 YiboTaskHub；2026-10-08 建立项目基础与客户端联接，2026-10-09 O2 已完成首项 Provider 消费及 Core 主页／入口，客户端待验收。其他业务能力仍按真实接入分别登记，不能推定全仓库迁移完成。

2026-10-09 O3 增加 Todo 的诺米 Provider；本次实际 diff 触及来源输出／注册／通知和中心状态文本。CAP-005 复用已有公开连接与版本门槛；中心既有主题／名称调用无改动，CAP-001／004 的客户端验证状态不变。没有新增通用输入、物品解析或首次提示调用，CAP-002／003／006 本次不适用。

## CAP-006：页面首次打开提示

### Core 状态与边界

- Core 1.9.0 / API v10 已提供，注册能力为 account-view:2；契约见 [API v10](API-v10-首次打开界面提示.md)。渠道包 v1.9.0-api10 包含 api9，截图为上传中；这不改变 v5 页面注册基础接口的最低要求。
- [AccountView](../UI/AccountView.lua) 读取页面定义 `firstUseTip`；[Theme](../UI/Theme.lua) 提供 ShowFirstUseTooltip；[Database](../Data/Database.lua) 默认保存 firstUseHints。只在主视图成功显示后记录，以 pageID 区分，6 秒自动关闭；预览不触发。Core 概览已使用。
- 业务插件提供提示文案，Core 不解释业务、复制业务缓存或替代必需的状态／风险说明。本轮静态确认调用与版本检查；没有首次提示专项自动化或游戏内验收证据。

### 业务接入表

最近审查：2026-10-08。`不适用` 仅表示当前未注册首次提示，无须为了追赶版本给每页强加提示；后续真实需要时重审。

| 插件技术名 | 状态 | 已覆盖 / 证据 | 剩余范围与版本 |
| --- | --- | --- | --- |
| YiboAltoBoss | 不适用（当前范围） | 页面无 firstUseTip | 新增首次引导需求时评估；客户端验收完成：用户确认 2026-10-16 |
| YiboAutoOpen | 不适用（当前范围） | 可选设置注册无 firstUseTip | 独立功能不因此提高 Core 门槛 |
| YiboBeastPaths | 不适用（当前范围） | 可选维护注册无 firstUseTip | 独立功能不因此提高 Core 门槛；客户端验收完成：用户确认 2026-10-16 |
| YiboBuilds | 部分接入 | CoreIntegration模型旋转／缩放提示已双语；统一API13 / account-view:2启动检查 | Core13Spec正常注册及缺失能力停止通过；一次性显示、预览与计时游戏内验收完成；2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboCrafting | 不适用（已审查） | 1.2.0 状态、搜索和添加提示常显；没有依赖一次性提示的隐藏操作 | 新增首次引导需求再评估 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboCurrency | 不适用（当前范围） | 页面无 firstUseTip | 新增首次引导需求时评估；客户端验收完成：用户确认 2026-10-16 |
| YiboLegendary | 不适用（当前范围） | 页面无 firstUseTip | 新增首次引导需求时评估；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboMail | 不适用（当前范围） | 页面无 firstUseTip | 安全提示继续常显；新增引导时评估 |
| YiboMounts | 不适用（当前范围） | 可选设置注册无 firstUseTip | 独立功能不因此提高 Core 门槛；客户端验收完成：用户确认 2026-10-16 |
| YiboQuestBlocker | 不适用（当前范围） | 页面无 firstUseTip | 新增首次引导需求时评估；客户端验收完成：用户确认 2026-10-16 |
| YiboReputation | 部分接入（API13 代码完成，客户端验收完成） | 1.7.1 提示文案经 Core Locale 注册中英文；整体初始化检查 API13 与 `account-view:2` | 静态资源已检查；低版本升级提示、一次性显示、预览不触发及计时客户端验收完成验收 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboTaskHub | 不适用（O4 范围） | 2026-10-09 主页面及只读展示没有低频操作引导，HUD 拖动／锁定说明在业务设置常显，未登记 firstUseTip | 后续编辑器存在真实引导需求时重新评估；客户端验收完成：用户确认 2026-10-16 |
| YiboTodo | 部分接入 | CoreIntegration 使用 firstUseTip；整体最低 Core API13 并检查 `account-view:2` | 工作树；低版本提示与停止、一次性显示、预览及计时验收完成证；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboVault | 不适用（当前范围） | 页面无 firstUseTip | 新增首次引导需求时评估；客户端验收完成：用户确认 2026-10-16 |

## 后续方向与实现状态

| 方向 | 当前证据 | 对迁移节奏的影响 |
| --- | --- | --- |
| 中英文客户端适配 | 已实现 localization:1 / API13，见 CAP-009 与语言服务文档；客户端待验收 | Core 已提供不代表业务已接入；按触及区域迁移并登记最低版本和验证证据 |
| 内置 LDB 与信息条 | 2026-10-11 工作树已内置三库，提供 account-entry:2 / builtin-entry-bar:2；三通道和总开关实现，1156项专项通过，客户端待验收 | 方案明确保留 RegisterBusinessEntry、defaultMode 与 legacyIDs 兼容；主要由 Core 改造，不作为全插件追版本的前提 |
| 业务任务聚合 | CAP-005 的 Provider／List 已提供；Todo／Mail 三个 action.todo 与 TaskHub 四个展示面已有代码及自动化 | 按真实提供方／消费方继续扩展；两个业务所有者已接入，不等同于全部业务或跨角色安排已实现 |
| 网络通讯协议 | 本轮在业务运行 Lua 中未找到 SendAddonMessage／CHAT_MSG_ADDON／RegisterAddonMessagePrefix；本机 Core.Events／Contracts 不属于网络协议 | 需求、契约和实现版本尚未确定；不作为当前追赶完成条件 |

## 其他现有能力索引

2026-10-08 按 TOC 所加载源码的 Capabilities:Register 复核；以下显式记录能力版本，不能把能力版本与 Public API 版本混为一谈：

| 类别 | 已注册能力 | 后续处理 |
| --- | --- | --- |
| 运行与配置 | runtime:1、database:1、migrations:1、events:1、resources:1、fields:1、addon-catalog:1、addon-status:1 | 现有基础设施；发现具体重复实现或版本缺口时建迁移条目 |
| 角色与数据 | characters:1、character-cleanup:1、character-profile:1、data-domains:1、domain-store:1、level-filter:1 | 角色身份与清理已有公共接口；character-profile 是旧兼容层，新功能按现有指南读取 DataDomains。数据域内容仍须遵守业务所有权 |
| 账号 UI | account-view:2、account-entry:2、builtin-entry-bar:3、account-character-admission:1 | 角色准入通知见 API-v11-角色准入通知；接入基线见 CAP-004，首次提示见 CAP-006；注册存在不代表全部行为已验收 |
| 输入与物品 | basic-input:1、item-resolver:1、item-picker:2、currency-catalog:1 | 迁移见 CAP-002／003；currency-catalog 后续有真实迁移需求时单列 |
| 名称与连接 | character-name-format:1、business-services:1 | 见 CAP-001／005；business-contracts 尚未注册 |

Core 1.7.0 新增 `character-name-format:1`，接入进度见 CAP-001。接口索引不构成新建服务目录或迁入业务数据的授权。

## 首次审查待处理项

| 编号 | 事项 | 关联能力 | 处理触发 / 验证要求 |
| --- | --- | --- | --- |
| AUD-001 | 部分关闭：十个插件适配验收完成；Legendary／Todo 语言候选暂缓；AutoOpen 待单独适配 | CAP-001／009 | 用户确认的验收范围、候选延期及 AutoOpen 后续处理均记录于当前基线与能力条目 |
| AUD-002 | Mail 输入／选择器最低要求已修正 | CAP-002／003 | 工作树 1.1.0-api1 检查 API v8、名称能力与 item-picker:2；InboxReleaseSpec 覆盖升级提示和停止行为，已关闭 |
| AUD-003 | Vault 最低 API 缺口关闭 | CAP-002 | 本轮初始化要求 API v9 / business-services:1，低版本停止并提示升级；搜索框原公共调用保留 |
| AUD-004 | 已关闭 | CAP-004 | Mounts 1.0.0 已登记 Core API13、设置 v6 与可选依赖行为；用户确认当前适配验收完成 / 2026-10-16 |
| AUD-005 | 已关闭 | CAP-004 | 当前记录显示独立设置壳、旧窗口及小地图接口已移除；用户确认当前适配验收完成 / 2026-10-16 |
| AUD-006 | Mail 已通过公开配置保留确认输入 | CAP-003 | Core 1.7.1 提供 retainInput 与 multiple；CoreItemControlsSpec 与 RuleSendUISpec 验证生命周期，已关闭 |
| AUD-007 | 已关闭 | CAP-005 | Currency 0.9.1 通过 Core 契约发现 Vault，当前记录明确 TOC 无业务插件依赖；生命周期与错误回退已验证 / 2026-10-15 |
| AUD-008 | API 总览过期，与 Core 发现边界冲突 | CAP-005 | 本轮更新总览至工作树 v10，修正 Mail 阶段及“直接调用业务提供方”的旧指引；已关闭，仅文档修正 |
| AUD-009 | 名称测试把当前 API v10 当未来版本拒绝 | CAP-001 | 2026-10-09 已关闭：接受 v10／当前版本、拒绝 API_VERSION+1；CharacterNamesSpec 77 项通过，旧版兼容覆盖保留 |
| AUD-010 | 已关闭（本轮验收） | CAP-006 | Builds、Reputation、Todo 的首次提示已按用户 2026-10-16 验收结论标记；语言候选延期不影响该项 |
| AUD-011 | 已关闭 | CAP-001 | Crafting 当前名称接入已复核；用户确认适配验收完成 / 2026-10-16 |
| AUD-012 | 已关闭 | CAP-002 | Crafting 1.2.0 使用 Core CreateInput；用户确认适配验收完成 / 2026-10-16 |

## 更新记录

| 日期 | 更新范围 | 结果与证据 |
| --- | --- | --- |
| 2026-10-16 | Core 1.12.6 / API13 与业务插件验收复核 | 更新 CAP-001～010 总表、插件版本基线与接入状态；用户确认 Builds、Crafting、QuestBlocker、Reputation、AltoBoss、BeastPaths、Currency、TaskHub、Mounts、Vault 当前适配验收完成。Legendary／Todo 语言硬编码候选暂缓至原版英文客户端处理；AutoOpen 为唯一待适配插件，另开对话处理。补齐 CAP-007／010 全部14个插件条目，复核并关闭已解决的 AUD-004／005／007／011／012。仅更新文档，未运行代码测试。 |
| 2026-10-10 | TaskHub 0.4.0／AltoBoss 2.6.0 刷取目标 | CAP-002 更新 Task 共享输入；CAP-004 更新共享业务标签页与工作台；CAP-005 登记两个 Service／一个 Provider 和最低版本边界。目标136项、原536项通过；CAP-001 新增 Task 角色选择及 AltoBoss 目标行动标题复用 FormatName；AltoBoss API5 基础行动保留原显示逻辑，版本兼容边界已记录；CAP-003 原物品显示未改；CAP-006 必要说明常显，无新首次提示。运行与自动化完成，客户端待验收，未发布 |
| 2026-10-09 | TASK 角色显示与新邮件语义复核 | TaskHub 0.3.1 的名称格式化已接入，补齐共享角色控件与 GetDataRowColor，显式检查所需方法；CAP-001／004 更新。Mail 1.2.6-api1 改为每角色一条新邮件提醒，已看未取由来源确认，CAP-005 更新。CAP-003 原调用保留并回归；本轮无输入／选择器及首次引导，CAP-002／006 不适用。359 项、Core 名称 77 项、邮件／Vault 回归通过；未提交／发布，客户端待验收 |
| 2026-10-09 | O5 邮件待收取跨业务来源 | Mail 1.2.4-api1 新增 action.todo，TaskHub 无运行改动；46 项新增／265 项累计与邮件启动／运行／API 回归通过。实际 diff 仅新增 Provider 注册、通知和业务投影，CAP-005 版本门槛与失败清理已接入；CAP-001／002／003／004／006 无新接入变化，旧迁移库存保持。未提交／发布，客户端待验收 |
| 2026-10-09 | O4 展示与提醒及角色准入通知 | Core 先补 account-character-admission:1，TaskHub 0.2.0 再接入；实际 diff 收拢名称／详情、预览字段、业务设置与角色准入。219 项集成及展示、Core 连接 90 项／名称 77 项／性能、待办日常回归与 88 个加载 Lua 语法通过。用户确认 0.1.1 主页面外观；O4 客户端待验收，未提交／发布 |
| 2026-10-07 | 建立台账；首次静态审查 Core 与全部 13 个业务插件 | 登记 CAP-001～004、现有能力索引及 AUD-001～006；源码路径见各表；本轮仅文档更新，未修改运行代码或运行测试 |
| 2026-10-07 | CAP-001 Core 实施 | Core 1.7.0 / API v8 提供 FormatName 与 character-name-format:1，完成 Core 内部显示迁移；75 项名称／兼容检查、44 文件语法检查及 Currency 控件回归通过。业务状态保留，游戏内尚未验收 |
| 2026-10-07 | Mail 1.1.0 工作树接入；Core 1.7.1 批量控件扩展 | CAP-001 记录已覆盖与剩余名称调用；CAP-002 最低版本缺口关闭、旧输入保留待迁移；CAP-003 完成所列范围接入；AUD-002／006 关闭。相关自动化及 Core／Mail 66 文件语法检查通过；尚未发布，游戏内待验收 |
| 2026-10-08 | CAP-005 通用跨业务连接契约设计 | 新增待实现条目，计划 API v9 / business-contracts:1，登记首批业务现状与后续范围；未新增连接运行时、未接入业务或执行测试 |
| 2026-10-08 | 新建 YiboTaskHub 项目基础 | CAP-001～005 登记新插件为待评估；TOC、Namespace 和客户端目录联接已建立，尚无公共能力接入 |
| 2026-10-08 | 刷新扫描修复与最小 Service 实施 | CAP-003 记录 Mail／Vault／Crafting 展示加载；CAP-005 记录 Core business-services:1 与 Mail／Vault／Currency；接口与测试见 API-v9 文档。未发布、游戏内待验收 |
| 2026-10-08 | 台账复核与迁移节奏审查 | 修正当前工作树 1.9.0 / API v10、CAP-005 总表及能力版本；新增插件最低版本表、CAP-006 和规划观察项；更新 API 总览，登记 AUD-007～010。4 个相关测试通过，名称测试因过期版本断言失败；仅改文档，未修改 AGENTS 或运行／测试代码 |
| 2026-10-08 | api9／api10 合并发布与追赶记录 | 用户确认跳过 v1.8.0-api9，随 v1.9.0-api10 发布；HEAD 已为 1ef9ccf，截图 api10 上传中。新增同批追赶要求与分代验收清单，修正 Core 当前发布依据；业务接入／验证状态不因 Core 发包自动完成 |
| 2026-10-08 | 触及即迁移执行审查 | 对规则生效时点、Core 合并提交及 38 个业务运行 Lua diff 逐项核对；列 10 个正确迁移实例、1 个当前调用层漏迁、1 个较早已提交历史漏迁。未触及旧实现不计违规；新增 AUD-011／012，仅改审查与台账文档 |
| 2026-10-08 | 确认迁移节奏与持续观察 | 用户确认保留触及即迁移，集中追赶随无限服开服后的各插件大幅更新执行；AGENTS 增加收尾 diff 核对，台账记录实际接入与遗漏。明确搜索清空已在 Core，业务搜索框需接入标准输入；未改运行代码 |
| 2026-10-09 | O1 Provider 与真实任务映射 | CAP-005 登记 Core 1.10.0 / API v11 / business-providers:1 与自动化回归；Todo／TaskHub 记待迁移、无运行接入；AUD-009 关闭。未发布、客户端待验收 |
| 2026-10-09 | O2 首项输出与两个角色列表 | Todo 1.1.3／TaskHub 0.1.0 接入 action.todo；70 项集成及待办／Core 回归、36 文件语法通过。按本轮实际修改审查 CAP-001～006，更新名称、页面／入口与 Provider 接入；客户端待验收，未提交／发布 |
| 2026-10-09 | O3 诺米第二来源 | Todo 1.1.4／TaskHub 0.1.1，两个真实 Provider 同属 Todo；133 项集成及待办日常／冷却／动作／旧日常、Core 连接／性能回归通过。复用 Core API v11，更新 CAP-005；其余本次相关能力无新接入变化，客户端待验收，未提交／发布 |
| 2026-10-09 | Crafting 专业与角色联动筛选 | 专业归属沿用 Core.DataDomains，自然宽度与分页复用 AccountView 公开接口；专业筛选、状态范围与 Core 原范围保留的针对性验证、Lua 5.1 语法通过。此次相关角色显示遗漏已在下一项补齐，AUD-011 更新为代码已修复、客户端待验收。输入控件及业务服务等未触及的旧范围继续按原状态登记 |
| 2026-10-09 | Crafting 角色表头及名称 API v8 接入 | 矩阵使用 Core 共享表头，角色下拉／详情使用 FormatName；初始化与注册要求 API v8，检查名称能力和方法，失败时提示升级并停止初始化。CoreNameIntegration、Crafting Smoke、Core 名称 77 项及四个相关文件语法通过；CAP-001 部分接入、AUD-011 代码已修复，游戏显示待验收 |


2026-10-09 CAP-005 / Todo 全量接入复核：YiboTodo 1.2.0 保持 API v11 / business-providers:1 门槛，基础 UI 继续最低 API v10。`profession-cooldown` 输出全部适用冷却组；
omi` 保留；新增 `activities` 输出其余 `monitoringProjects`，账号布林顿去重并投影候选。Core 连接实现和 TaskHub 消费实现无需改动。TodoSourcesSpec 177 项、原 359 项以及全部 Todo 烟雾测试通过；低版本停止、三来源注销／重注册已验证。状态仍为“部分接入（运行代码与自动化完成，客户端待验收）”。CAP-001／002／003／004／006 本次无新接入变化；未触及调用继续保持原台账状态。范围与实际契约见 [全量接入记录](../../Docs/行动中心-Todo全量接入.md)。

2026-10-12 CAP-005 Mail／Vault批量取件：Mail 1.2.12合并同轮扫描与收取归档通知、队列中间状态只更新原生进度；Vault 1.2.2经Core Contracts消费可选transfersUnchanged提示，仅状态变化刷新当前角色，缺失提示／实际数据／混合批次保持全账号刷新。最低API13／business-services:1不变，无来源私有访问；MailRuntimeSpec 30封90附件库存与归档一致、180次通知、1次队列完整刷新；MailProviderSpec含状态范围、混合失效、在途核实与缺失／不兼容／晚注册通过，客户端待验收。Core公共接口没有变化，CAP-007身份调用继续沿用既有接入，无新增能力迁移。

## CAP-007：轻量角色身份投影

2026-10-30 性能修复：Legendary、Vault、Builds、QuestBlocker、Reputation 的本次身份消费单元接入既有能力；Legendary/QuestBlocker增加能力不足停止，其他插件沿用既有门槛。Core默认完整副本、共享目录与领域契约未变；只对本轮调用登记，客户端新字节待验。详见[修复记录](../../Docs/其它插件-性能修复-2026-10-30.md)。

2026-10-29：Core API13 提供 character-identity:2（身份增加已知 faction）与 account-identity-context:1；默认完整目录契约保持。Mail Mists 已在业务写库前检查两项能力，登录提醒／联系人／行动与邮件查询／迁移／名称读取接入轻量路径，缺能力提示升级停止，无本地回退；62 项离线回归含真实上下文、缺能力、启动与共享目标通过，客户端待验。Core 与 Mail 须一起更新，详见[本轮记录](../../Docs/Mail-性能排查合并记录-2026-10-29.md#登录提醒与账号快照)。

2026-10-29 Core 内部增量：AccountView 的角色列当前角色定位、服务器范围选择改为既有 identityOnly；第三方完整上下文和 GetAllCached 契约不变，无新 API／能力版本。业务已有门槛不变，相关窗口、范围、身份与集成离线回归包含于52项通过范围，新字节实机待验；见[第三轮记录](../../Docs/Archive/性能修复-第三轮-2026-10-29.md)。

2026-10-28 性能修复增量（工作树，实机待验）：Mail Bootstrap 入口状态、Todo CoreIntegration／AccountPage、Vault Items 默认轻量范围及 PersonalCounts 显式角色范围补用已有 identityOnly；均沿用已有 API13／character-identity:1 检查，不增加回退实现或提高能力版本。Core 自有原生领域采集只取身份，第三方 Collect 完整隔离上下文保持；领域提交先比较后复制。44 项离线回归通过，含 1000 次原生派发无完整角色复制、第三方完整上下文隔离与个人计数回归。既有实机结论只覆盖原字节，新增范围待验；未触及完整查询仍为库存。CAP-005 本轮保留契约隔离与 Mail/Vault 数据所有权；CAP-009 诺米来源复用既有本地化标题。详见[性能第二轮记录](../../Docs/Archive/性能修复-第二轮-2026-10-28.md)。

R2 Retail（2026-10-27）：API13／character-identity:1保持，真实GUID目录、跨服ID、等级事件和轻量副本接入，禁止legacy导入和名字fallback。用户诊断确认DRUID66、identity=known、一个角色及独立内存存档；115项专项含晚GUID、错端／错档和幂等。完整落盘恢复待验，见[本阶段记录](R2-01-02-Retail目标与构建实施验收.md)。

2026-10-10；Core 状态：已提供（1.10.0 工作树，未发布）；API v11 / character-identity:1。职责、选项、返回字段、缺失及默认兼容语义见 [API 文档](API-v11-轻量角色身份.md)。不复制 domains，无新业务存储。

| 插件 | 状态与已覆盖范围 | 剩余范围／验证 | 最近审查 |
| --- | --- | --- | --- |
| YiboAltoBoss | 部分接入：API13 / character-identity:1；身份读取统一使用 identityOnly，公开角色引用经 Core 唯一 ID，旧数据存储键不变 | 多角色、改名与缺失身份场景已由用户验收 / 2026-10-16 | 2026-10-16 |
| YiboAutoOpen | 不适用（现有功能无角色身份目录查询） | 物品队列为独立业务；无 CAP-007 迁移项 | 2026-10-16 |
| YiboBeastPaths | 部分接入 | 1.9 使用 Core 角色 ID 关联快照；模拟通过，跨角色真实数据待验；2026-11-13 |
| YiboBuilds | 部分接入：目标校验及当前角色 Capture 使用 identityOnly；已有 API13 / character-identity:1 门槛 | 本轮采样调度与身份回归通过，错峰执行与稳定采样保持；新字节客户端待验，既有 2026-10-16 验收保留历史范围 | 2026-10-30 |
| YiboCrafting | 部分接入：1.2.0 的目标角色目录／存在性使用 identityOnly；领域快照仍经 DataDomains:Get | character-identity:1 / API13；GoalTargets 与来源集成已验证，用户验收完成 / 2026-10-16 | 2026-10-16 |
| YiboCurrency | 部分接入：0.9.1 工作树 / API13，目标角色校验使用 Get(identityOnly=true)，检查能力与实际方法 | API13Spec 四组各 52 项通过；用户验收完成 / 2026-10-16 | 2026-10-16 |
| YiboHunterPets | 部分接入（代码／离线通过，待实机） | Forever 1.0.0 工作树；账号级存档按 `Characters:GetCurrentID` 分角色保存，只为猎人建档；非猎人可打开页面查看猎人记录但不建档 | 两猎人加一非猎人回放通过；重登与跨角色实机待验 / 2026-12-12 |
| YiboLegendary | 部分接入：目标校验、GetCharacterStore、UI目录/当前角色均使用 identityOnly；初始化新检查 API13 / character-identity:1，无本地回退 | 100次货币事件完整复制101→0；真实增量、能力不足/未就绪/误目标停止及幂等通过；新字节实机待验，语言候选延期见CAP-009 | 2026-10-30 |
| YiboMail | 部分接入：当前 Mists 检查 API13 / character-identity:2 / account-identity-context:1；原有身份读取及联系人阵营、登录提醒、全目录／在途／行动查询均使用轻量投影；缺能力提示升级并停止 | 62 项离线回归，真实上下文、启动消费方和原历史／收取隔离通过；实际登录内存、语言与保存恢复待验。见[登录快照记录](../../Docs/Mail-性能排查合并记录-2026-10-29.md#登录提醒与账号快照) | 2026-10-29 |
| YiboMounts | 不适用：当前图鉴、坐骑目录与独立设置不读取 Core 角色身份目录或领域快照 | 新增账号角色级坐骑页面时重审 | 2026-10-16 |
| YiboQuestBlocker | 部分接入：页面名称/颜色/等级及相关旧身份迁移读取使用 identityOnly；Locale/集成检查 API13 / character-identity:1 | 真实Core/TOC验证误客户端/缺能力停止、旧规则/缓存保留、单次初始化与页面通知合并；新字节实机待验，不外推旧验收 | 2026-10-30 |
| YiboReputation | 部分接入：采集、目标、迁移与目录校验及矩阵/预览当前角色定位使用 identityOnly；业务数据仍归本地Store | 迁移/保留/悬停及真实视图生命周期通过；API13 / character-identity:1已有要求满足，新字节客户端待验 | 2026-10-30 |
| YiboTaskHub | 已接入：角色身份、目录、受益者、目标校验、主视图／预览／提醒均检查能力 | Overview 50 项、专项 219 项及依赖回归通过；用户验收完成 / 2026-10-16 | 2026-10-16 |
| YiboTodo | 已接入：Bootstrap 任务事件、DailyQuest 观察、Snapshot 与行动投影使用身份接口，最低 API v11 并检查能力 | 九个 smoke、TodoSources 177 项及专项 219 项通过；语言候选延期见 CAP-009 | 2026-10-16；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboVault | 部分接入：既有采集/目标/个人计数/MailProvider轻量身份保持；本轮AccountPage范围与Tooltip当前角色接入identityOnly，沿用API13 / character-identity:1 | 100次悬停范围完整复制100→0，真实库存/Tooltip/服务/邮件回归通过；公会等未触及完整查询仍保留，新字节客户端待验 | 2026-10-30 |
本表已补齐全部 14 个插件；未登记适用调用的插件明确说明不适用或当前无迁移需求。未来触及只需身份、存在性或等级的查询时迁移；需要完整领域快照的既有查询保持默认形式。

CAP-005 本轮复核：TaskHub 仅按稳定 Provider 标识与范围缓存、精准失效；AltoBoss 目标配置仍经 Core Service，缓存随 registrationRef／变化事实失效，投影仍由来源生成。无跨业务对象或 SavedVariables 读取。CAP-001／CAP-004 已接入的名称、统一准入和窗口刷新继续复用，本轮未新增UI壳或业务来源分支。测试与客户端复测边界见 [性能记录](../../Docs/任务链-性能异常修复-2026-10-10.md)。

2026-10-10 悬停／显隐设置复核：CAP-004 的 YiboTaskHub 本次业务设置继续复用统一工作台与共享控件，以 ShowSettings("sorting") 和 ShowSettings("todo") 跳转既有入口，不重复保存角色准入／来源监控。CAP-005 的 Todo 三个来源新增可选 displayGroups／task.displayGroup 展示元数据，TaskHub 经既有 Core Provider 获取完整冷却／活动目录，不直读来源业务对象或数据；缺少目录仅支持来源级显示开关。CAP-001／002／003／007 本次涉及调用保持现有接入与最低版本声明，无新增本地回退。46项显隐专项、既有集成回归和219项性能回归通过；客户端待验收。详情见 [显隐设置与契约](../../Docs/行动中心-显隐设置与悬停规则.md)。



## CAP-008：业务项目主动添加

2026-12-18 实机反馈修正（`business-item-actions:5` 不变）：`Invoke` 加入成功后，若 `action.demands` 的 `Add` 结果带非空 `message`，聊天框显示该文字（TaskHub 返回「已加入行动中心：<项目>」），否则沿用 Core 通用文字。同批 TaskHub 与各来源实现一键加入：来源提供默认值，`Add` 直接成功，不再弹补参表单；只有确实没有默认值时才打开表单，表单只用下拉、开关和步进器。字段描述新增可选 `options`／`default`／`min`／`max`／`step`／`description`，见 [最小能力契约 §0.2](../../Docs/行动中心-最小能力契约-v1.md)。117 个相关 spec 通过；实机待复测。

2026-12-18 Forever 补齐：YiboCrafting 0.5.0、YiboReputation 0.5.0、YiboAltoBoss 0.4.0、YiboBuilds 0.4.0 的 Forever 目标接入 `business-item-actions:5` 与 `action.targets`，「加入行动中心」在无限端可用（Crafting、Reputation 改为 `Common/GoalTargets.lua` 两端共用；AltoBoss、Builds 新增 Forever 适配）。支持范围按各插件 Forever 实际数据收窄，见 [无限服台账](../../Docs/无限服适配与发布验收台账.md)。API16 只是此功能的可选门槛，各插件总体最低不变。142 个离线 spec 通过；实机待验。

2026-12-17 `business-item-actions:5`（Core Mists 1.27.0／Forever 0.17.0／Retail 0.14.0，API16，工作树，未发布）：升级为统一项目操作菜单。新增 `UI/ItemActionsMenu.lua`，包含 Core 内部操作注册表（actionCenter、pin）和单例菜单。中键、Ctrl＋左键和悬停按钮（由 ＋ 改为 `...`）都只弹出菜单；移除「再按一次取消」，改为「在行动中心查看」。可用性按操作判断：任意一项可用就消费手势，否则原点击照常执行。Bind 新增可选 `payloads`，v1～v4 调用兼容，mode 设置不迁移。安全控件规则（ctrlLeftSafe、ConfigureCtrlLeft）不变。设置块改名为「项目操作」，在任意一项操作可用时显示。验证：`ItemActionsMenuSpec` 三端 234 项、`AddonAvailabilitySpec` 106 项；外部 GoalsSpec、GoalSourcesSpec、CustomBossGoalsSpec、CraftingCastSpec 和 ItemActionSettingsSpec 中检查旧手势添加／取消行为的断言已改为经菜单操作。实机待验。接口见 [API-v16-悬浮显示与统一项目菜单](API-v16-悬浮显示与统一项目菜单.md)。业务插件代码无改动。

2026-10-11 设置入口复核：共享添加方式与目标标记仍由 Core 的窗口页统一渲染保存；TaskHub 业务设置新增“添加方式与目标标记”直达按钮，通过既有 AccountView:ShowSettings("core") 导航，不重复设置控件或数据。宽窄布局相应预留按钮高度，沿用 API12 最低版本要求。

2026-10-11 触及审查：Core 增加 business-item-actions:2，统一鼠标焦点追踪和可选旁侧按钮位置；版本 1 调用兼容。Crafting 1.0.7 目标增强检查 API12 / 能力2，名称、产物、已学矩阵格均复用公共绑定，无业务本地按钮。TaskHub GoalEditor 消费 action.targets v1.2 可选执行范围元数据，维持原提供者兼容，无来源名分支。共享角色身份与专业归属来自 Characters / DataDomains，持有判断经 Contracts 调用 Vault；Core 不承担制造判断。GoalSourcesSpec 60 项、GoalsSpec 94 项及 Crafting 四项、BossTargetsSpec136 和 Lua语法检查通过；悬停视觉、跨角色共享任务及实际完成仍待游戏验收，接入记为部分完成。未触及能力维持原状态。

2026-10-10 客户端反馈复核：Core 菜单改为悬停显示与延迟 Lookup，九个业务绑定继续复用同一公共能力，无本地重复按钮。Task 添加导航经 CAP-005 的 action.targets v1.1 GetEntry 发现九个来源；v1.0 评估保持兼容。Task 角色显示偏好、分页及源状态继续复用 CAP-001／002／004／007 的名称、共享控件、账号壳与轻量身份，不建立第二套角色数据或设置窗口。AltoBoss 补 action.targets 变化通知，Task 目标投影不复制历史并仅清过期缓存。230项目标专项及相关回归通过；客户端视觉、战斗安全和性能采样待复测。详见 [反馈记录](../../Docs/行动中心-客户端反馈修复与发布前检查-2026-10-10.md)。

Core 状态：已提供，工作树 1.11.0 / API v12 / business-item-actions:1，未发布。职责、方法、失败行为与版本要求以 [API v12](API-v12-业务项目主动添加.md) 为准。目标写入与业务评估经 CAP-005 的既有 Contracts；Core 不保存用户目标或业务数据。

| 插件技术名 | 接入状态／已覆盖 | 剩余范围与验证 | 最近审查 |
| --- | --- | --- | --- |
| YiboAltoBoss | 部分接入（适用代码完成，客户端验收完成） | API13 / business-item-actions:3；世界／节日／副本及自定义目标通过公开主动添加，副本启用Core精简TP | 手势／菜单／缺参数实机验收完成；不保留本地按钮回退 / 2026-10-14；客户端验收完成：用户确认 2026-10-16 |
| YiboAutoOpen | 本轮对象不适用：即时操作 | 后续真实持久目标出现时评估；未改变基础功能 | 2026-10-10 |
| YiboBeastPaths | 本轮对象不适用：路线说明 | 无角色驯服完成采集；后续收藏入口再评估 | 2026-10-10；客户端验收完成：用户确认 2026-10-16 |
| YiboBuilds | 部分接入：宝石／附魔实际候选、具体装备与孔位；统一最低API13 / business-item-actions:1 | 原低版本基础功能兼容分支已收拢；客户端GUID／安全点击验收完成 | 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboCrafting | 部分接入（代码完成／客户端验收完成） | 1.2.0 / API13 / business-item-actions:2；配方名称、产物及已学角色格均走 Core，无本地按钮 | 默认参数／多产物配置／键鼠回归通过；真实交互客户端验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboCurrency | 部分接入：原生货币／金币角色格与标题 | 0.9.1工作树整体API13；目标增强检查business-item-actions:1／business-providers:1／character-identity:1与实际方法。API13Spec覆盖开启及stale未知；物品目标归Vault，账号合计不在范围；客户端验收完成 | 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboLegendary | 部分接入：角色最终目标；增强最低API12 | 客户端；任意中间节点与整链未接入 | 2026-10-10；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboMail | 当前已交付查看邮件目标范围实机收口；增强最低API12 | 寄达／收取需求关联按DEV-003的真实任务链需求另行设计 | 原接入记录2026-10-10；用户2026-10-16确认当前功能实机收口 |
| YiboMounts | 当前入口不适用：Tooltip 来源说明 | 未来收藏管理入口与完成采集再评估 | 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboQuestBlocker | 本轮对象不适用：屏蔽规则 | 规则不转目标；未来真实业务对象另评估 | 2026-10-10；客户端验收完成：用户确认 2026-10-16 |
| YiboReputation | 部分接入：角色声望单元格、来源等级；增强最低API12 | 1.7.1 使用 Reputation 自有 Store；91项专项覆盖正常与未知／错误快照，不将缺失好友度等级解释为普通standing；客户端与消费者联动验收完成 | 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboTaskHub | 部分接入：1.0 工作树经 Needs 提供 `action.demands` v1.1（Add／Configure／Locate／Lookup／LookupItems／Update／Query），消费 `business-item-actions:5` 统一菜单「加入行动中心」，缺参数时中枢面板补全，Locate 打开中枢面板定位；整体最低 API16 | 离线通过（NeedsSpec、ActionIntegrationSpec、TaskGoalIntegration）；实机待验 | 2026-12-18（0.x 实机验收：用户确认 2026-10-16，不覆盖 1.0） |
| YiboTodo | 部分接入：角色项目精确目标，不依赖显示监控；增强最低API12 | 客户端周期／账号活动；基础旧版本分支属兼容例外 | 2026-10-10；当前范围验收确认 2026-10-16，语言候选延期见 CAP-009 |
| YiboVault | 当前已交付范围实机收口：仓储物品格、阈值与固定账号范围；整体最低API13 | 增强检查兼容的 `business-item-actions:1`与角色身份能力；公会／拍卖目标属于后续范围；Core v2兼容v1调用 | 原接入记录2026-10-12；用户2026-10-16确认当前功能实机收口 |

验证证据：GoalsSpec62、GoalSources40、BossGoals15、GoalSurfaces12；相关原集成672、性能219、布局197、显隐46、Core连接90／名称77、Todo九个smoke及Crafting两个smoke通过；17TOC／255Lua语法通过。详见 [实施与验证](../../Docs/行动中心-主动添加实施与验证.md)。自动化帧夹具与客户端验收分别记录；原“部分接入”保留当时的接入范围，当前已交付功能实机验收按2026-10-16用户确认收口。新增实际对象或修改同类入口时复用本能力；暂无对象的插件不提前生成空Provider。

### 本轮直接相关公共能力核对

- CAP-001／007：新增参数角色下拉、来源校验、作用域与目标管理显示使用 Core.FormatName / identityOnly，不以短名关联业务。本轮新增调用已接入；其它旧范围保持原台账状态。
- CAP-002／003／004：目标编辑复用共享输入／下拉／按钮和统一账号壳；移除及复制复用 ItemConfirmation；仓储物品名称复用 ItemResolver；不建第二套窗口、入口或角色设置。本轮直接相关逻辑已接入，客户端待验收。
- CAP-005：新增 action.demands Service 与九个 action.targets Provider，制造→库存公开调用、Boss兼容配置投影都经Core；Task目标所有权唯一，来源查询不读Task内部实现。来源内部读取自身Catalog／SavedVariables不越权。
- CAP-006：本轮未修改首次提示机制，原接入状态保持；新增空态引导是必要产品说明。
- 兼容例外：九个来源仅主动添加增强要求API12，原有基础业务继续自身旧最低版本；低版本显式提示并停止增强，没有新交互本地回退。适用旧Core；当来源整体提升最低版本时收拢此分支。TaskHub整体最低API12。

CAP-007 历史记录：Vault Items 对个人仓储的明确 characters 范围逐个 Get(identityOnly=true)，不枚举并复制全部角色领域。此前 Items 查询兼容旧 Core；2026-10-12 Vault 整体最低版本升至 API13，旧 Core 身份回退已收拢；目标增强仍单独检查角色身份能力。本轮代码完成，客户端范围与目标行为待验收。

2026-10-10 CAP-008 追加审查：九类来源已有绑定直接复用 Core 常驻已加入折角与保持窗口的手势；无业务本地实现新增。CAP-005 的 action.demands v1.1 新增 LookupItems，按帧批量、按库 revision 索引；旧 minor0 保留添加，仅不显示可选标记。GoalsSpec 87 项覆盖角色、状态、移除、复用、注销、查询合并和中键不导航；客户端悬停与图标位置待复测。

2026-10-10 CAP-008 农场与切换手势复核：Todo 补齐农场目录校验，继续使用既有 Snapshot／ActionActivities，不新增业务判断到 Core；Core 统一 Handle 使用精确 Lookup 与 revision 校验 Update 实现再次手势取消。无新增公共能力，action.demands v1.1 的 Lookup 增加 revision 元数据。GoalsSpec89、GoalSourcesSpec46 通过，覆盖农场观察、重置、角色隔离与三次手势添加／取消／再添加；客户端待验收。

2026-10-10 CAP-005／008 图标执行接入：Todo action.targets v1.2 公开 GetClickAction／AfterClick，Task 以 Core Contracts 发现，不访问 Todo 全局实现或 SavedVariables；Todo 图标和提供方共享 Actions:Describe。Task 主表／悬停使用同一安全绑定，继续复用 Core UI 提示与战斗窗口生命周期；其它来源未迁移执行能力，不预建空接口。ClickActionsSpec26 与既有目标、布局、性能及 Todo 操作回归通过，客户端待验收。契约见 ../../Docs/行动中心-目标图标执行契约-v1.2.md。

2026-10-10 CAP-005 图标执行客户端反馈：Task 安全按钮改为锚定行 Frame＋工作列数值偏移，消除锚定 FontString 导致的刷新中断；Core 契约与 Todo 提供方无变化。ClickActionsSpec26、Layout197 与256文件语法检查通过，重载后客户端待复测。

2026-10-10 CAP-008 图标反馈：Core 统一添加按钮使用原生勾选纹理，消除中文字体缺字方块；Todo ActionNomi 经既有目标投影提供 item／icon，Task 继续通过公开来源消费，保留 ItemResolver 并补已可用纹理显示。无新增能力或跨业务私有访问。GoalsSpec90、ClickActionsSpec29、Layout197、TodoSources177 与语法检查通过，客户端待复测。

2026-10-10 CAP-005／008 连续点击与图标布局：Task 统一使用带边框的工作图标及同位安全按钮；当前角色目标逐项显示，完成行仅在当前打开的 UI 中保留到关闭。Todo Evaluate 可选提供 display.item／icon，未知专业只保留显示元数据，不推定执行或完成。继续复用 Core Contracts、ItemResolver 与 UITheme，未新增 Core 业务分支或来源私有访问。ClickActionsSpec45、Layout197、Performance219、256文件语法检查通过；客户端待复测。

CAP-008 设置与状态同步追加审查：Core 统一设置提供右上角按钮／中键／Ctrl＋左键互斥选择，以及金色折角／青绿圆点；旧自定义手势迁移保留。Todo、Builds 的安全属性由来源回调负责，Currency、Crafting、Mail、Legendary、Reputation 的普通入口声明安全消费 Ctrl＋左键；全部复用既有 API12 / business-item-actions:1，未增加本地按钮实现。CAP-005 的 Todo 精确查询与账号快照复用同一专业图标／动作元数据；每日预计状态由来源解释为准备，Task 不重算重置。ItemActionSettings30、TodoStateSync23 与既有专项及回归通过，客户端战斗与视觉仍待复测。

2026-10-11 CAP-005 同步复核：Todo 继续通过既有 action.targets／action.todo 输出，已学习可制作但无数值冷却的配方投影准备，保留 profession 置信度；Task 不读取来源 SavedVariables。Task 悬停分组保留既有 current/others 段标识，当前未知目标与主表同样逐项展示。无新增 Core 接口或本地回退；TodoStateSync36、ClickActions45、Layout197 及只读已保存观察回放通过，客户端仍待复测。

2026-10-11 CAP-005 活动关闭同步复核：Todo 通过既有 action.targets 任务的 active/not-applicable 状态表达暗月未开放，Task 复用 Snapshot 筛选并让完成行保留逻辑尊重明确不适用状态；无新增 Core 能力或来源内部访问。EventGoals17 验证午夜缓存到期、当前与其它角色、悬停、完成行移出、目标历史保留及下期恢复。

2026-10-11 CAP-005／008 AltoBoss 自定义目标复核：来源公开目录与进度纳入 custom NPC，Task 继续经 Core Contracts 消费，击杀和有效期仍归 AltoBoss。目录增删改经既有 NotifyChanged 失效；角色状态格复用 API12 / business-item-actions:1，并声明普通按钮安全消费 Ctrl＋左键。无新增 Core 接口、业务分支或跨插件内部访问；CustomBossGoalsSpec25 验证实际来源增删改、添加取消、角色隔离及有效期恢复，客户端仍待复测。


## CAP-009：公共语言服务与账号语言偏好

2026-11-29 YiboAltoBoss Forever 0.3.0 普通本进度复用 owner 的双语资源、Core 账号页刷新及角色 ID。静态目录覆盖 28 个地图和 241 条候选遭遇，原生副本及遭遇名称沿用客户端原文。未验副本在同源矩阵与悬停显示「待实测」。API14、`localization:1`、`account-view:2` 和 `character-identity:1` 门槛沿用。离线回放通过，双语客户端待验。 [副本取证记录](../../YiboAltoBoss/Docs/Forever-副本取证与适配准备.md)

2026-11-25 YiboAltoBoss Mists 2.9.0 五人副本难度筛选增加 13 对 owner 资源，动态地图名称继续取客户端原文。API14 与 `localization:1` 门槛沿用。中文及 Core 英文手动模式实机通过，原生英文客户端待验证，见[统一窗口实施记录](../../Docs/统一账号主窗口-实施与验证.md#mop-五人副本难度复测2026-11-25)。

2026-10-30：Legendary新增ERROR.CLIENT_REQUIRED并补充身份能力升级资源，QuestBlocker新增CORE.STARTUP_REQUIREMENTS，Mounts新增CLIENT_REQUIRED；均使用双语稳定key，Mounts沿用已记录的独立来源内置词条例外。18项自动/手动语言资源检查与静态缺英文/参数检查通过；客户端及其他既有语言延期范围未据此完成。详见[性能修复](../../Docs/其它插件-性能修复-2026-10-30.md)。

R2 Retail（2026-10-27）：复用563个资源与localization:1，无新增硬编码或业务接入；正式服中文各页基础显示已确认，英文／手动语言、原生名称及IME仍待实际客户端验证。见[本阶段记录](R2-01-02-Retail目标与构建实施验收.md)。

R1-09（2026-10-27）：Core共563个双语key，新增6个ASCII key，缺英文／格式不一致／重复均0；自动与手动语言、绑定身份、重复初始化和模拟重载专项通过。语言会话接口及localization:1不变，业务无新接入；新增字节实际语言验收待完成，见[收尾记录](R1-09-文案与契约文档收尾验收.md)。

2026-10-18 YiboAltoBoss 已排队时间Tooltip：CAP-009新增 `QUEUE.ELAPSED_WAIT` 一对中英文资源；CAP-004复用现有行动Tooltip，和预估时间相邻显示，同次系统查询计算已排队时长。API13与接口要求不变，无本地语言或计时回退。HolidayBossSpec261、语法及语言检查通过，客户端待确认。详见[排队状态同步修复](../../YiboAltoBoss/Docs/节日排队状态同步修复.md)。

2026-10-18 YiboAltoBoss 排队预估Tooltip：CAP-009新增两对 owner 资源，CAP-004继续使用现有 Tooltip 显示／定位／关闭及行动单元格；API13要求不变，没有新增Core接口或本地语言回退。HolidayBossSpec252含中英文实际Tooltip渲染、最新估算与异常数据检查，BossGoals19及语法／语言检查通过；实机显示待验。详见[排队状态同步修复](../../YiboAltoBoss/Docs/节日排队状态同步修复.md)。

2026-10-18 YiboAltoBoss 节日队列同步复核：实时状态与事件刷新复用 CAP-004 账号视图和 CAP-009 既有 owner 提示，API13要求不变，无新增Core契约或本地语言回退。HolidayBossSpec240、BossGoals19、InstanceKills56与语法检查通过，实际队列与系统图标状态仍待客户端核对。详见[同步修复](../../YiboAltoBoss/Docs/节日排队状态同步修复.md)。

2026-10-18 YiboAltoBoss 四类节日副本核查：新增埃霍恩与皇冠药剂公司两对 owner 资源，四类日历／副本输入别名分别审查；仍要求 API13 / localization:1，无 Core 契约变化。复用 CAP-004 统一视图与 CAP-005／008 目标目录。HolidayBossSpec225（四类首领共12组语言场景）、既有 Boss 目标／副本回归、语法与语言静态检查通过；新增节日的排队和奖励仍待实机验证，既往范围的验收结论不扩大。详见[核查与验收](../../YiboAltoBoss/Docs/四类节日副本首领核查与验收.md)。

2026-10-18 YiboAltoBoss 万圣节续接入：新增无头骑士显示名复用 API13 / localization:1 owner 资源，中英文各一项；节日目标继续经既有 CAP-005／008 契约枚举，无 Core 接口变化。HolidayBossSpec24、BossGoals19、CustomBossGoals25（含前置 BossGoals）、InstanceKills56、LockoutProjection16 与 Lua 语法通过；语言报告缺英文／格式差异为0，6个未知 key 位于未涉及的 AutoOpen。节日输入名称别名属识别数据。日历、排队、奖励及中英文客户端待验，不扩大此前实机验收结论。详见[接入与验收](../../YiboAltoBoss/Docs/万圣节首领接入与验收.md)。

2026-10-13 Mail 1.2.13 截图修复：寄信发送／取消按钮和保留期确认直接使用 Mail owner 的 Core.Locale 资源，不再让客户端 CANCEL／ACCEPT 覆盖手动英文；中英文到期数值统一 d／h、估算保留~。NativeInboxSpec 验证中文原生标签在 Core 英文及中文的悬停／启禁刷新，WorkspaceSpec 验证两种语言的范围与高度。基础最低 Core 1.12.1 / API13，新增范围能力见 CAP-004；语言能力仍 localization:1。未修改游戏动态名称、历史快照或用户文本，客户端语言／布局验收仍待完成。

Core 状态：**已提供（1.12.0 / API v13 起，语言服务仍兼容；当前 Core 工作树为 1.12.6）**。能力 `localization:1`，最低 API13。契约见 [API v13 语言服务](API-v13-语言服务.md)；Core 当前 532 对资源已接入，175 项语言验证、206 项语言模拟布局及1133项入口专项与相关回归通过，真实客户端待验收。Core 保留旧 API，不推动无关业务整体提版本。

职责：Core 提供账号模式与会话语言、资源注册/查询/格式化/中文回退/缺失报告；业务拥有翻译目录与业务数据。正常业务注册早于自身页面文件、晚于 Core 就绪；保存语言偏好只在下次重载或登录生效。临时预览只在非发布探针，不保存。

| 插件（技术名排序） | 接入状态 | 已覆盖 / 剩余范围与版本要求 | 验证证据 / 最近审查 |
|---|---|---|---|
| YiboAltoBoss | 部分接入（适用代码完成，客户端验收完成） | API13 / localization:1；311对owner资源覆盖正式UI、设置、状态／错误、静态回退目录与目标／命令反馈，无独立语言开关 | 原生API名、历史、自定义文本与输入别名保留；中英文及手动语言模式验收完成 / 2026-10-14；客户端验收完成：用户确认 2026-10-16 |
| YiboAutoOpen | 当前适用范围实机已收口 | 当前1.2.3，可选Core设置要求API13／localization:1；资源接入方式按现有实现，历史词法观察不作为本轮新增待办 | 用户2026-10-16确认；完整英文延期任务只登记Legendary／Todo，见DEV-001 |
| YiboBeastPaths | 部分接入 | 1.9 使用 Core owner 中英文资源；1074 项模拟含键和格式检查，实际双语待验；2026-11-13 |
| YiboBuilds | 部分接入（主要区域代码完成，客户端验收完成） | 页面／字段／设置元数据／悬停／状态与确认／目标／命令／专业标签接入owner资源；历史占位在展示时翻译，原生API／DB2名称和识别别名保持 | Core13Spec双语资源与格式、旧快照无改写；词法报告55候选已分类，布局与真实客户端验收完成；最低API13 + localization:1；2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboCrafting | 部分接入（适用区域代码完成） | 1.2.0 整体 API13 / localization:1；页面、设置、入口、Tooltip、状态／错误、目标和稳定分类 ID 均迁移，动态名称／历史来源原文保留 | CoreAdaptation 双语资源／页面与静态报告通过；真实中文／enUS／手动语言模式客户端验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboCurrency | 部分接入（适用代码与离线检查完成／客户端验收完成） | 0.9.1工作树 / API13 / localization:1；页面、设置、悬停、状态、目录、目标、诊断与数字单位均使用owner中英文资源；原生名称和自定义历史文本保留 | YiboCurrency-Migration-Report.md：0硬编码、缺英文、未知key及格式差异；四种语言组合各52项通过；真实客户端验收完成 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboHunterPets | 部分接入（代码／离线通过，待实机） | Forever 1.0.0 工作树，API15 检查 `localization:1`；页面、过滤、状态、悬停、Tooltip、设置、地图按钮全部走 owner 中英文资源；技能和族系名优先读客户端，野兽名按会话语言取生成数据中的对应语言列 | 本地化检查 0 候选（生成数据 `Forever/Data.lua` 列为已审查例外）；中英文客户端和手动语言模式实机待验 / 2026-12-12 |
| YiboLegacy | 部分接入 | Forever 0.1.0 注册 owner 中英文资源，涵盖页面、按钮、状态和错误；缺目标提示随客户端语言 | 本地化报告已审查，仅缺目标提示列为候选；双语实机待验 / 2026-12-03 |
| YiboLegendary | 部分接入（适用区域未完成） | 工作树 2.2.0 / API13 注册自有 zh/en 资源，并迁移 Core 页面元数据、设置说明、摘要、部分状态、错误、清理提示与人工确认；剩余硬编码候选待原版英文客户端处理 | `_NonRelease/Localization/Legendary-API13-Report.md`：305 个硬编码候选、90 个 Core Locale 引用；缺英文、未知 key、格式差异均为 0。Bootstrap/UI 与 Catalog 路线目录、Data 行动文案部分迁移；Data 定义与 Model 快照状态仍有大量静态文案待迁移。硬编码候选暂缓，待原版英文客户端处理；语言客户端验收待该客户端 / 2026-10-13 |
| YiboMail | 既有范围实机已收口；1.2.25退信区域待实机 | 工作树 1.2.9-api1，最低 Core 1.12.0 / API13；Mail 静态玩家文案、账号入口、邮件状态／错误、目标与目录使用 Mail 自有 zh/en 稳定 ASCII key 并由 Core.Locale 按账号会话语言解析；动态游戏名称、历史快照及存档值保持原文。可选 action.todo 继续单独要求 API11 / business-providers:1；邮件目标操作检查 business-item-actions:1 | 既有静态与布局验证证据保留；用户2026-10-16确认当前功能实机收口，2026-10-21新增MoP退信按钮、确认、结果与历史状态的中英文资源；专项报告0硬编码／未知key／格式差异，界面中英文模拟通过；2026-10-22用户确认普通单封／批量、确认／取消、金币／COD及内容核对、AH取消上架／按钮／混选／收取通过，完整中英文及手动语言模式仍待验；当前版本未发布 |
| YiboMounts | 部分接入（Core 增强） | 1.0.0 注册 `YiboMounts` zh/en 资源；Core 可用时设置面板、收藏状态 Tooltip 和固定文案使用账号会话语言。双语源目录保留其数据字段，独立模式保留本地 Locale 兼容文本以满足 Core 可选契约；Core 增强最低 API13 + `localization:1` | 静态检查到注册／查询路径；中文／英文会话、手动语言、设置保存、Core 缺失／旧版验收验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboQuestBlocker | 部分接入（适用区域代码完成／客户端验收完成） | 工作树 3.1.0 整体要求 API13 与 `localization:1`；页面、入口、设置、状态、错误和命令前缀使用 QuestBlocker 自有 zh/en 资源与 Core Locale | Workspace-Report：0 硬编码候选、0 未知 key、0 缺失英文、0 格式差异；动态任务名及旧存档迁移 token 保持原文；中文／enUS／手动语言模式和实际入口交互客户端验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboReputation | 部分接入（适用区域代码完成，客户端验收完成） | 1.7.1 / API13 注册 owner zh/en 资源并使用 Core Locale；覆盖页面／入口／首次提示、矩阵、设置、预览、状态／错误、目标和稳定资料片／分类目录；动态声望名称及历史快照保留原文 | `_NonRelease/Localization/Reputation-Migration-Report.md`：0 缺失英文、未知 key、格式差异；人工分类的原生游戏名称匹配 token 与低版本启动错误回退保留。中文／enUS、手动语言、IME 和入口客户端验收验收完成；新增迁移／采集失败／诊断／缓存影响中英文资源；数据归属迁移代码与离线验证已完成，真实客户端验收完成 / 2026-10-15；客户端验收完成：用户确认 2026-10-16 |
| YiboTaskHub | 部分接入（静态文案已迁移） | 工作树 0.6.0：最低 YiboCore 1.12.0 / API13、localization:1、account-entry:2、builtin-entry-bar:1；TOC 注册 zh/en 资源，页面、入口、错误、摘要、HUD、设置、状态、目标编辑与 Boss 目录静态文案均通过 `Addon:T` 调用 Core Locale。动态来源名称仍由来源插件提供；搜索归一化用标点不属于显示文案 | 6 个 TaskHub 独立 Spec 均通过；静态报告 `_NonRelease/Localization/TaskHub-API13-Report.md`：0 未处理候选、0 缺失英文／未知 key／参数差异；中英文客户端布局及登录验收验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |
| YiboTodo | 部分接入（适用区域代码未完成） | 工作树 1.3.0，最低 API13；`Locale.lua` 注册 zh/en，并接入页面注册元数据、统一升级／初始化错误、摘要、空页面、设置标题和命令帮助。业务数据和游戏动态名称保留来源原值 | `_NonRelease/Localization/Todo-API13-Report.md`：0 未知 key、0 参数差异；275 个硬编码候选暂缓，待原版英文客户端处理；语言客户端验收待该客户端 / 2026-10-12 |
| YiboTransmog | 部分接入（客户端未验收） | Forever、Mists 与 Retail 工作树要求 API15 与 `localization:1`，owner `YiboTransmog` 注册 zh/en 资源；启动诊断、状态、分类／护甲／来源／原因标签、职业页和制造未入藏筛选（DEV-010，2026-12-27）均走 `Core.Locale:Get`。Core 不可用时输出固定英文启动诊断。动态职业名、物品名保持 API 原文 | `Tools/Check-Localization.py --addon YiboTransmog`：0 硬编码候选；三端加载测试离线通过；中英文客户端待验 / 2026-12-15 |
| YiboVault | 部分接入（适用区域代码完成） | 工作树要求 YiboCore 1.12.0 / API13 与 `localization:1`；TOC 注册 zh/en 资源，页面、设置、入口、Tooltip、状态／错误与固定目录文本经 Core Locale。动态游戏名称、历史快照与玩家自定义文本保持原文 | `Vault-Core13-Report.md`：0 硬编码候选、缺失英文、未知 key、格式差异；中英文客户端、手动语言模式与登录验收验收完成 / 2026-10-12；客户端验收完成：用户确认 2026-10-16 |

证据：[实施与验收记录](../../Docs/Core系列中英文客户端适配-实施与验收记录.md)，`_NonRelease/Localization/{Core-Report,Workspace-Report}.md`。字符串数不是加权区域覆盖度。后续新增/修改区域触发接入；达到单插件收尾条件时固定能力基线并集中验证。Core 间接给旧业务页面提供英文壳，不等于该业务已接入语言服务。

2026-11-26 CAP-009：YiboAutoOpen 确认开包成功的详细提示复用现有双语资源入口（Mists 独立模式沿用本地资源例外，Core 路径维持 API13／localization:1）。YiboLegendary 的 `/yle test` 结果与 YiboQuestBlocker 的播报设置标签继续使用各自 owner 的中英文资源（API14／localization:1）。任务屏蔽开关复用 CAP-004 工作台与 Core 复选框，保存到既有 `filters.reportChat`。离线覆盖双语命令结果、开包模式与设置开关，客户端待验。其它提示、能力最低版本及接入状态沿用历史记录。

2026-12-06 CAP-004／009：YiboAutoOpen 双端在原设置工作台复用 Core 主题按钮和悬停提示，替换启用复选框。按钮文本使用 YiboAutoOpen owner 双语资源。Core API13 和既有能力要求沿用。Mists 259 项／Forever 265 项设置集成通过，中英文游戏内显示及交互待验。[验收记录](../../YiboAutoOpen/Docs/Forever-容器取证与适配准备.md#2026-12-06-共用暂停恢复按钮)

2026-12-06 CAP-004／009：Core 三目标共用入口新增 `settings-entry:1`（API15），承载无账号页的业务设置入口。YiboAutoOpen MoP／无限服已接入信息条和双语悬停，信息条另检查 `builtin-entry-bar:1`，原 API13 开包与设置仍可独立于该能力工作。入口专项 72 项、Core 信息条和设置工作台回归及统一构建预检通过，实机待验，记为部分接入。[入口接口](API-v13-入口三通道与内置条.md#设置页信息条入口api15settings-entry1) · [验收记录](../../YiboAutoOpen/Docs/Forever-容器取证与适配准备.md#2026-12-06-信息条与悬停)

2026-12-06 CAP-004／009：`settings-entry:2` 允许设置入口声明暂停状态并请求就地更新，保留版本 1 的定义。YiboAutoOpen 双端已接入，升级提示复用中英文资源。126 项入口回归、16／24／32px 离线预览通过，游戏内角标待验，保持部分接入。[验收记录](../../YiboAutoOpen/Docs/Forever-容器取证与适配准备.md#2026-12-06-静态暂停角标)

2026-12-06 CAP-004／009：`settings-entry:3` 允许设置入口声明独立 Broker 通道。YiboAutoOpen MoP／无限服已接入，双端继续复用同一摘要、Core 主题与 owner 双语提示。158 项入口回归、Core 信息条与设置工作台及构建预检通过。两端外部宿主显示及点击待实机，保持部分接入。[测试记录](../../YiboAutoOpen/Docs/Forever-容器取证与适配准备.md#2026-12-06-broker-入口补齐)

2026-12-06 CAP-004／009：`settings-entry:4` 支持设置入口提供暂停态 Broker 贴图。Core 统一更新内置条及 LDB 属性；YiboAutoOpen 双端已接入，沿用 owner 双语提示。170 项入口断言覆盖首次发布、左右状态切换及 LDB `icon` 属性通知，外部宿主实机待验，保持部分接入。[测试记录](../../YiboAutoOpen/Docs/Forever-容器取证与适配准备.md#2026-12-06-broker-启停图标)

2026-12-06 CAP-004／009：Core API15 的 `account-entry:3` 允许带账号页的入口复用内置条暂停角标和 Broker 状态贴图。YiboNPCInteract 双端声明其现有暂停状态，更新最低能力与双语升级提示；YiboAutoOpen 既有入口方法继续兼容。双端离线检查标题栏、悬停和图标同步，实机待验，记为部分接入。[入口契约](API-v13-入口三通道与内置条.md#账号页面入口的暂停图标api15account-entry3)

本轮仅修改 Core 运行代码及直接关联测试夹具；业务源代码没有因语言服务新增而迁移，CAP-001～008 状态保持。模拟布局中的 Fixture 是测试数据，不登记为插件接入。

2026-10-11 CAP-009：本轮 Core 入口／设置新增18对资源（总497对），继续 Core:Text 与统一会话语言，未涉及业务源码语言迁移；严格静态检查零缺失／未知／参数差异／硬编码，客户端待验收。

2026-10-11 CAP-009 文档同步：正式三模式设置承担插件显示语言覆盖，接口为 Core.Locale:GetLanguage() → zh/en，GetLocale() 保持客户端值；无需另建覆盖开关。zhCN 手动英文用于日常开发，真实 enUS 的原生名称、字体和业务场景验收仍待完成。探针仅作 Core 快速预览，未迁移业务状态保持。此次仅补齐文档，沿用既有验证证据，未新增运行验证。

2026-10-11 CAP-004／CAP-009 设置迭代：Core 新增 builtin-entry-bar:2 的外框、背景配色、透明度与稳定 ID 调序；设置三个固定页签、业务入口按高度分页。新增22对资源，当前519对；1156项入口专项、40项语言布局、175项语言契约通过，严格静态检查零缺失／未知／参数差异／硬编码。业务源码与接入范围未变；客户端验收待完成。

2026-10-12 CAP-004／CAP-009：Core 通用和信息条成为独立设置页，入口列表合并仅注册设置的插件，使用显式分页与总数；统一控件高度、行距和紧凑宽度。当前526对资源，1116项入口专项、58项语言布局通过；能力仍 API13 / account-entry:2 / builtin-entry-bar:2，业务源码与接入状态未变，客户端修正版待验收。

2026-10-12 本轮调整：点击 Core 常规设置直接显示语言与悬停，信息条与窗口等导航缩进为下一级。显示与入口完整展示注册的业务页面与独立设置，每个插件30高单行、38行距、共享表头，字段下拉仅显示数量；列表纵向滚动。builtin-entry-bar:3 增加图标拖拽调序，取消拖拽不改顺序，拖拽松开不触发打开页面；条与调序下拉统一使用去作者前缀的页面名称。Core 公共能力变化仅涉及 CAP-004／CAP-009，业务源码与接入范围未变。1133项入口专项、58项语言布局与532对资源严格检查通过；客户端交互仍待验收。

2026-10-12 文案与高度调整：Core 子页面统一导航按钮和文字锚点，信息条与其它子项对齐；设置隐藏重复页说明，入口表移除重复提示、注册数量与底部提示，保留字段表头、操作控件及必要风险确认。语言、重载、信息条拖拽与仅设置状态同步精简中英文。帮助页复用关于页高度规则，并优先读取关于页保存高度，覆盖旧帮助小窗口高度。1133项入口专项、61项布局（含子项对齐、帮助／关于默认及保存高度一致）、175项语言契约通过；532对资源严格静态检查无异常，客户端待验收。能力版本与业务接入范围未变。

2026-10-12 TaskHub 文案迁移：主总览、目标管理／编辑、Boss 目录、设置、悬停、HUD 与状态共 307 处静态资源调用使用 Core.Locale；英语列表分隔符已本地化。全量发布 Lua 静态检查 0 未处理候选、0 缺失英文／未知 key／格式参数差异；TaskHub 六个 Spec（683 项）与发布 Lua 语法检查通过。截图中业务来源动态名称仍由来源插件提供；英语客户端布局和完整登录验收待完成。CAP-009 接入状态仍为部分接入（自动化完成、客户端验收待完成）。

2026-10-12 Crafting 截图反馈修正（CAP-002／CAP-009）：已知专业显示按稳定 ID 优先使用 owner 双语资源，覆盖选择、列表、矩阵分组和详情，修复中文原生快照覆盖手动英文的遗漏。Core Theme 统一管理单选／多选下拉互斥与嵌套菜单关闭；Crafting 继续使用共用控件，无本地并行实现。公共接口与最低 API13 要求不变。CoreAdaptation、LocaleLayoutSpec 213项及运行文件语法检查通过；语言报告缺英文／未知 key／参数差异为0。原生配方／角色名称与历史数据保留，游戏菜单交互与专业显示待复验，状态仍为部分接入。

2026-10-12 YiboMail 1.2.8-api1 Core 1.12.0 / API13 适配：基础能力门槛增加 localization:1 与实际调用能力检查；Mail 玩家可见静态文本迁移到自有 zh/en 资源与稳定 ASCII key，目标操作检查 business-item-actions:1，action.todo 仍独立检查 API11 / business-providers:1。`YiboMail-API13-Report.md` 显示 0 硬编码候选、0 缺失英文／未知 key／格式参数差异；原生分类标记仅作内部识别。完整尺寸与中英文客户端、手动语言模式及登录验收待完成，故状态为部分接入。

2026-10-12 角色设置布局：信息条移至角色与排序、显示与入口之间；去掉三个导航资源文字内的前导空格，缩进统一由导航锚点控制。默认排序改下拉，操作按钮按文案宽度，业务等级过滤按宽度两至三列；角色档案过滤控件恢复分栏，等级输入固定120宽。Core 等级与短名输入改为既有 Theme:CreateInput（CAP-002 / basic-input:1），保留校验、回车保存、失焦保存和取消。仅 Core 消费实现接入变化，业务插件状态不变，无公共能力升版。206项布局覆盖中英文620／1200宽度、12业务过滤、共享输入与表达式保存、导航顺序与缩进；1133项入口专项通过。532对资源严格检查无异常，游戏内布局待验收。

2026-10-12 Vault Core 1.12.0 / API13 最新工作树复核：Vault 整体最低版本为 API13，启动时检查 `localization:1`、`business-services:1`、`character-name-format:1`、`basic-input:1`、`item-resolver:1`、`character-identity:1`、`account-entry:2` 及实际调用方法；能力不满足时提示并停止初始化。页面过滤输入迁移到 Core `CreateInput`，角色标签迁移到 `FormatName`，物品显示继续使用 ItemResolver；入口显式声明三个默认关闭通道；固定仓储页不需要 `account-surface-budget:1`。Core 最新 `business-item-actions:2` 向后兼容 v1，Vault 库存目标增强只调用并检查 v1；`builtin-entry-bar:3` 的拖拽排序由 Core 内部使用，Vault 未调用，不需依赖 v3。目标增强不满足 API13、`business-item-actions:1`、身份方法和 Core Contracts/绑定方法时单独停用。`vault.items` / `mail.items` 数据所有权和 Service 契约不变，Core 无需新增业务分支。语言静态报告为 0 硬编码候选、0 缺失英文、0 未知 key、0 格式差异；尚未做中英文游戏客户端与入口交互验收。

2026-10-12 YiboTodo 1.3.0 API13 适配：整体最低 Core API 升至13，启动检查 localization:1、account-view:2、character-identity:1、character-name-format:1、account-entry:2；目标操作仍独立检查 API12 / business-item-actions:1，Todo 来源仍检查 API11 / business-providers:1。角色名调用 FormatName，页面注册与部分基础 UI／帮助文本注册中英文资源；业务入口三通道默认关闭。语言检查报告显示 0 未知 key、0 格式参数差异，但有275个硬编码候选仍待人工分类／迁移，故 CAP-009 记部分接入。未进行客户端验收。

2026-10-12 YiboTodo 本地化续迁：完成账号矩阵状态与 Tooltip、农场／诺米状态、行动中心 Todo/Nomi 的动态状态原因、目标范围错误、共享清理说明、矩阵列标题和列表分隔符资源化。静态报告从415降至275个硬编码候选，语言资源引用由21增至152；未知 key、缺失英文和格式参数差异均为0。剩余候选主要在业务目录文本、探针／诊断与农场／日历的客户端原文匹配关键词；后者是输入匹配规则，不应翻译替换；客户端验证仍待完成。
2026-10-12 YiboTodo 目录名称渐进本地化：新增按稳定法术／物品／任务 ID 查询当前客户端显示名的辅助方法；成功时用于单配方冷却组、已记录任务、纳特鱼类与精确农场法术名称，API 缺失、数据未载入或返回空值时沿用原目录中文标签。任务投影按 questID 重新解析显示名，避免已保存的名称阻碍切换语言。中文农场关键词与暗月日历关键词识别保持原样，英文识别尚未验证，不计为完成；静态报告 275 项中按用户要求排除探针 57 项，本轮关注范围为 218 项，仍需按游戏实体名称、自定义目录文案及输入匹配规则逐类迁移。中文客户端行为以原标签和原匹配条件回退，英文客户端及目标 Classic API 实机验证待完成 / 2026-10-12

2026-10-12 Mail 英文截图修复（CAP-004／CAP-009）：账号／邮箱／规则控件复用 Theme 文字测量与既有共享控件，完整组换行；字段关联改用插件内部稳定 groupID，显示标题继续本地化。历史隐藏行停止逐条读取角色目录，角色名称仍经公开接口格式化。API13 门槛不变，无新公共能力。三个 UI Spec 与26个运行Lua语法检查通过，3411条历史模拟布局约0.02秒；游戏内待复验。CAP-002：账号搜索与规则输入继续公共输入，原生寄信控件保留原对象；NativeUI／RecipientUI／MailUI 的旧自建输入剩余范围仍待迁移，不据本轮尺寸修复升级为全部接入。

2026-10-12 Mail 1.2.9-api1 版本整理：合并 API13 适配与英文布局／历史性能修复，生成双渠道安装包；客户端验收状态仍保持待完成。

2026-10-13 YiboTodo 列头英文文案：CAP-009 接入范围内将职业列标题改为 `Cooldowns`，珠宝列标题改为 `JC`（Jewelcrafting 的常用缩写）；中文资源保持不变。职业列继续按图标内容宽度计算，珠宝列沿用当前语言标题测量，因此英语标题变短后列宽随之缩小。最低 Core API 与调用范围不变；游戏内英文／中文显示待验收。

2026-10-13 YiboTodo 设置页目录文案（CAP-009）：监控组标题和设置内静态目录项现在按稳定 group/item ID 查询 zh/en 资源，覆盖职业冷却、农场、诺米、日常分类、纳特、暗月与布林顿项目；业务设置页不再直接显示目录中的中文标签。角色动态采集名称仍遵循当前游戏 API 原文。Core API 与能力依赖不变；中英文客户端及手动语言模式待验收。

2026-10-13 YiboLegendary 2.2.0 API13 适配：基础初始化要求 `localization:1`、`character-name-format:1`、`account-view:2`、`account-entry:2` 与实际使用方法；注册中英文 Core Locale 资源，页面元数据、部分状态、设置、错误与人工确认已接入；角色显示与人工确认身份使用 Core `FormatName`；业务入口默认关闭三个通道。目标主动添加仍独立检查 API12 / `business-item-actions:1`。静态报告复核为305个硬编码候选、90个Locale引用，缺英文／未知key／格式参数差异为0；Catalog目录目标部分经稳定ID本地化，任务行动文案经Core.Locale解析。任务叙述、专有名词、路线说明及Model目标进度／任务诊断保留中文原文；英文范围限定为菜单、矩阵表头、按钮、控件和通用状态／错误提示，硬编码报告候选多为该业务文案且不作为此范围的未完成项；客户端待验收，故CAP-001／004／009均记部分接入。

2026-10-13 YiboLegendary 本地化续接（CAP-009）：Catalog扩展标签改为显式稳定键映射，消除动态 key 未知项；Data 任务行动与表格行动拆分为独立资源键，接入 Core.Locale。报告更新为305个硬编码候选、90个Locale引用，缺英文、未知key与格式参数差异均为0。任务定义和 Model 快照仍待迁移，客户端验收未完成。

2026-10-13 YiboLegendary 英文适配范围澄清（CAP-009）：任务步骤、专有名词、路线说明与目标进度缺少可靠原版英文来源，保留中文原文；英文适配聚焦菜单、矩阵表头、按钮、控件及通用状态／错误提示。静态词法候选数仍报告，但业务叙述候选不作为该范围的完成门槛。


2026-10-14 CAP-005：AltoBoss 五人本可选 DBM 适配器通过既有 Core events:1 发布 YIBOALTOBOSS_DUNGEON_COMPLETED v1 隔离事实；回调注册／注销、晚加载、版本化负载、Core 唯一角色ID／地图／难度／本轮校验与去重均由业务侧负责。无 DBM 依赖或 Core 业务分支，团本原生路径保持。最低 API13，接口与失效细节见 YiboAltoBoss/Docs/FivePlayerBossRecording.md；自动化通过，真实客户端待验收。

2026-10-14 YiboAltoBoss 普通五人本主表进度（CAP-009）：本轮完成集合投影到现有副本格及入口预览；新增 LOCKOUT.KILL_COUNT / LOCKOUT.CURRENT_RUN 双语资源，继续使用 owner Core.Locale:Get、API13 / localization:1。复用现有 Core 账号视图与入口，不新增公共能力。玩家截图已确认监狱三个 Boss 的历史采集；本次展示改动未运行自动化测试，中文／英文客户端及手动语言模式、击杀后显示和重置后恢复待客户端验收。

2026-10-14 CAP-008／CAP-009 AltoBoss 副本 TP：Core 提供 business-item-actions:3 / API13 的通用 Bind.compactTooltip 选项，保持既有调用默认行为与必要参数补充流程；契约见 API-v12-业务项目主动添加.md。AltoBoss 目标增强已检查能力3，副本格启用简短提示，缺能力提示升级并停止增强；基础采集／展示继续。副本 TP 使用既有 UITheme 双列／间隔／文本行，历史次数、最近时间、进入次数开关纳入统一业务设置；新增 TP.* owner 双语资源，历史默认关闭。CAP-001／CAP-004 继续复用现有账号视图、入口及工作台，不新增窗口或缓存权威。静态语法与语言检查通过，本次未运行自动化测试，客户端及交互验收待完成；按部分接入记录。其他插件与 AltoBoss Boss 格未启用简短提示，不推定其已接入能力3。

2026-10-14 CAP-009 AltoBoss 普通本显示时效：新增 TP.STALE／TP.STALE_HINT 中英文 owner 资源，离本 30 分钟后显示待刷新；业务时效和轮次事实仍由 AltoBoss 所有，复用现有 Core Locale／账号页刷新，公共契约与最低 API13 不变。Lua 语法与语言静态报告通过，本次未运行自动化测试，客户端计时／返回／重置及语言验收待完成。

2026-10-14 AltoBoss 2.6.1 对 Core1.12.2 审查：当前API13、localization:1、events:1／character-identity:1与business-item-actions:3调用兼容；InstanceKills带样本58项、BossGoals19项、CustomBossGoals25项通过。CAP-001角色名称、CAP-002公共输入、CAP-004旧独立设置分支与CAP-009其余界面语言仍未完成，保留部分接入／待迁移状态。发现Core TOC1.12.2与Bootstrap.VERSION1.12.1不一致，尚未修改运行代码。两组完整回归受前置测试阻断，详见 [审查报告](../../YiboAltoBoss/Docs/Core-1.12.2-适配审查.md)。

2026-10-14 AltoBoss API13 迁入收尾：按Core1.12.2既有能力补齐适用运行代码，删除独立设置壳、局部输入／名称／旧入口及窗口分支；统一工作台的数据区复用公共确认，历史不清除。Core Bootstrap版本与TOC对齐；CAP-004补齐既有预览字段group元数据传递并声明account-preview-field-groups:1，见[契约](API-v13-预览字段分组.md)。AltoBoss固定副本选择迁入Core显示与入口，旧选择导入previewColumns，客户端待验。适用代码与验证边界逐项见 [完整记录](../../YiboAltoBoss/Docs/Core-API13-完整接入.md)；保留客户端待验，台账不将其记为全部验收完成。

2026-10-15 CAP-004／CAP-009 AltoBoss设置页续改：公共能力调用无新增／遗漏，继续复用Core统一工作台、按钮／输入、BindTooltip与owner语言。业务规则前置，两个增长列表使用独立分页与窄宽度单列，破坏性操作保留数据区末尾及Core确认。新增5对资源（现316对），静态语法及语言报告通过；未运行测试，实际中文／英文客户端布局验收待完成。Core运行代码本轮无改动。

2026-10-15 CAP-004／CAP-009 发布记录：AltoBoss2.7.0与Core1.12.3 / API13同步发布，预览字段分组最低Core1.12.3 / account-preview-field-groups:1。保留本轮静态验证证据与客户端待验状态。

2026-10-15 YiboCurrency 0.9.1 对 Core1.12.3 / API13 只读运行代码审查：基础仍检查API9／business-services:1，目标增强独立检查API12／business-item-actions:1；CAP-001名称与CAP-009语言仍待迁移，CAP-004显示／悬停字段与排序仍保存在业务设置，待统一注册接入。CAP-002／003控件专项本轮通过；CAP-005 VaultIntegrationSpec原样因角色接口mock落后失败，仅内存补齐GetAllCached／Get后诊断通过，运行代码查询故障未据此成立。发现Core economy／economy-items仍采集并权威保存货币与代币，以及Core／Vault混合来源、未确认银行仍标known、容器兼容路径丢失carried问题；未改运行代码或删除历史数据。完整范围、证据与迁移顺序见[Currency适配与数据归属审查](../../YiboCurrency/Docs/Core-1.12.3-适配与货币数据归属审查.md)。上述状态未升级为全部接入或客户端验收完成。

2026-10-15 Reputation 1.7.1／Core1.12.4 声望归属迁移：CAP-004 接入 character-cleanup:1、角色身份事件与现有统一页面；CAP-005／008 action.targets 改读本地权威快照；CAP-009 补迁移、失败、诊断及缓存影响资源。Core 运行时停用声望域，旧域仅公开只读导入；未新增连接机制或业务 Service。87 项迁移专项、独立悬停、71 文件语法及语言检查通过；既有综合性能脚本被 AltoBoss 第107行断言阻断，未声称整体通过。真实客户端、旧数据最终清理及发布待完成，详见[实施记录](../../YiboReputation/Docs/声望数据归属迁移-实施与验收记录.md)。

2026-10-15 Reputation 数据迁移二次复查：CAP-004／005／008 公共调用边界不变，补充历史保留、重复导入、ID 重映射及 CharacterCleanup 验证。修复空失败占位阻断导入、标记存在而快照缺失不恢复、重复 ID 事件传播旧阻断，以及本地快照已就绪后 status 失败计数未收敛；原有91项加新增39项共126项通过。覆盖冷启动阻断持久化、Core完整旧来源不变、当前角色删除拒绝、owner失败重试、延后删除只执行一次与其它角色隔离。真实客户端验收仍待完成；详见[实施记录的二次复查](../../YiboReputation/Docs/声望数据归属迁移-实施与验收记录.md)。

2026-10-15 交付版本：Core1.12.4 / API13、Reputation1.7.1；提交推送并打包，保留126项迁移回归及客户端待验状态。

2026-10-15 Currency0.10.0收尾：Core1.12.4工作树按真实动态目录需求新增account-dynamic-fields:1，契约见[动态账号字段](API-v13-动态账号字段.md)。CAP-001～005／007～009按上表更新；CAP-006保持不适用。Core和Currency容器计数、确认来源完整度及中英文控件／版本停止回归已完成；RuntimePerformanceSpec在既有AltoBoss第107行阻断，HEAD AccountView诊断同样失败，未宣称整体通过。客户端尚未验收；[接入记录](../../YiboCurrency/Docs/Core-API13-实施与验收.md)与[数据归属方案](../../YiboCurrency/Docs/货币数据归属迁移方案.md)区分已完成代码和待确认迁移。无玩家存档迁移或清理。

## CAP-010：角色缓存所有者与延后清理

R2 Retail（2026-10-27）：清理基础设施v2已加载，目标期望owner为空（YBP离线业务尚未接入），已有存档／注册／历史owner合并规则保留。独立存档新增无戳拒绝策略，未改变Mists／Forever规则。真实删除／重放和退出恢复未据此判定通过，见[本阶段记录](R2-01-02-Retail目标与构建实施验收.md)。

R1-07复核（2026-10-27）：目标期望owner为Mists10／Forever6，继续合并存档和历史owner；新记录可选requiredOwners，旧记录兼容，pending不得裁剪。389项元数据／历史专项及59项既有清理回归通过，真实回放与恢复待验；接口与能力版本保持，见[本阶段记录](R1-07-08-目标元数据与通用契约实施验收.md)。

Core 1.12.5 / API 13 已发布 `character-cleanup:2`，兼容 v1：持久保存已登记所有者 ID，插件禁用后保留待清理记录；删除上下文提供 `deletedAt`、`deletionID` 与 `replay`。详见[契约](API-v13-档案业务字段与清理所有者.md)。

| 插件 | 状态与覆盖／剩余 | 验证／日期 |
| --- | --- | --- |
| YiboAltoBoss | 使用 v1 清理注册；本轮未要求迁移 v2 | 当前适配验收完成；仅生命周期变更时重审 / 2026-10-16 |
| YiboAutoOpen | 不适用：未登记角色档案缓存清理调用 | 当前功能已实机收口；现有可选Core边界见CAP-002／003／009 |
| YiboBeastPaths | 部分接入 | 1.9 注册 character-cleanup:2 owner，分组回放，未知采集时间拒绝确认；模拟通过，持久化及客户端待验；2026-11-13 |
| YiboBuilds | 已接入 v2：Inspect／Delete、别名清理及回放保留新观察 | Core13Spec 覆盖旧观察、别名、重采、未来时间与直接删除；用户验收完成 / 2026-10-16 |
| YiboCrafting | 使用 v1 清理注册；本轮未要求迁移 v2 | 当前适配验收完成；仅生命周期变更时重审 / 2026-10-16 |
| YiboCurrency | 已接入 v2：显式检查能力、注册 Inspect／Delete，阻止旧数据复活 | CoreSpec 23 项、Retention 107 项；用户验收完成 / 2026-10-16 |
| YiboHunterPets | 部分接入；Forever 1.0.0 工作树 以 `character-cleanup:2` 注册所有者，删除角色时移除该猎人的技能快照、宠物和追踪项 | 清理回放通过；客户端删除与保存恢复待验 / 2026-12-12 |
| YiboLegacy | 部分接入；Forever 0.1.0 通过 `character-cleanup:1` 注册传承快照所有者 | 回放覆盖角色快照清理；客户端删除与保存恢复待验 / 2026-12-03 |
| YiboLegendary | 使用 v1 清理注册；本轮未要求迁移 v2 | 语言候选暂缓事项见 CAP-009；仅生命周期变更时重审 / 2026-10-16 |
| YiboMail | 使用v1清理注册；本轮未要求迁移v2 | 用户2026-10-16确认当前功能实机收口；仅生命周期变更时重审 |
| YiboMounts | 不适用：未登记角色档案缓存清理调用 | 当前适配验收完成 / 2026-10-16 |
| YiboQuestBlocker | 使用 v1 清理注册；本轮未要求迁移 v2 | 当前适配验收完成；仅生命周期变更时重审 / 2026-10-16 |
| YiboReputation | 使用 v1 清理注册；兼容性与现有调用已验证，未改为要求 v2 | Retention 126 项；用户验收完成 / 2026-10-16 |
| YiboTaskHub | 不适用：未登记角色档案缓存清理调用 | 当前适配验收完成 / 2026-10-16 |
| YiboTodo | 使用 v1 清理注册；本轮未要求迁移 v2 | 当前适配验收结论见基线；语言候选延期见 CAP-009 / 2026-10-16 |
| YiboVault | 使用 v1 清理注册；本轮未要求迁移 v2 | 当前适配验收完成；仅生命周期变更时重审 / 2026-10-16 |

2026-10-15 Currency 货币归属实施与保留验证详见[实施与验收记录](../../YiboCurrency/Docs/货币数据归属迁移-实施与验收记录.md)。v2 是向后兼容扩展；除 Builds 与 Currency 已接入、Reputation 保留 v1 外，本轮不将 v2 接入列为适配阻断项。

## 后续更新记录

2026-10-15 Currency货币归属实施：Core1.12.4工作树停止货币域和目录采集，旧数据冻结；Currency0.9.1工作树接管原生余额与最小随身观察，通过公开副本导入，不自动清理历史。CAP-004／005新增通用档案字段Provider，`character-archive-providers:1`；CAP-010补动态所有者留存。CoreSpec23、迁移55、额外保留29（共107）、TOC额外15、容器额外10、双语API13四组各37、Vault／控件、EntryBar1133、声望126及语法／语言检查通过。真实客户端验收与发版待用户测试后处理，详见[实施与验收记录](../../YiboCurrency/Docs/货币数据归属迁移-实施与验收记录.md)。历史AltoBoss性能阻断已由用户反馈实测无问题，不作为本次交付阻断；未宣称旧综合脚本整体通过。

2026-10-15 Currency截图反馈：CAP-004接入现有autoFitWidth、FitRepeatedColumnWidth与GetColumnPageByWidth，主窗口优先完整角色列，悬停可在业务设置独立转置；实际方法检查齐全，未变更Core能力接口。CAP-009新增业务设置／转置开关中英文资源；四组API13各47项、设置控件及完整迁移回归通过，客户端待复测。版本保持原值，未提交、推送或打包。

2026-10-16 Currency自定义物品设置反馈：CAP-004在现有Core托管业务设置内恢复已保存目录列表，复用公共按钮、文本、Tooltip、ItemPicker与确认流程，不新增通用字段选择或本地设置窗口；CAP-003确认边界保持，CAP-009新增5对列表／空状态／分页资源。中英文控件及完整迁移回归通过；用户确认当前适配验收完成。Core公开契约没有变化，未改运行时版本或提交发布。

2026-10-16 Currency单项提示／分页复核：CAP-004继续复用Core矩阵、完整自然宽度、分页和Tooltip基础，补齐自然尺寸的滚动槽预算与向上取整，修复13角色末列被挤至第二页；单项提示共享Projection，不另查第二份库存或排全角色副本。CAP-009复用既有owner资源，无新硬编码。四组API13各51项及完整迁移回归通过；用户确认当前适配验收完成，无Core公共能力契约变化。

2026-10-19 Currency货币目录与显示管理：CAP-004按用户要求在Core托管货币设置中统一内置／自定义项目的主窗口、悬停两列显隐；主窗口右键与行内勾选共用稳定ID操作，Core通用字段设置读写相同状态；悬停保持只读投影。CAP-003复用物品Picker和确认框，拖入只加入目录，移出目录位于数据与缓存末尾并确认。CAP-009补齐中英文表头、目录操作、状态反馈与说明。最低版本和Core公开契约不变，补齐实际UI方法检查；离线证据及客户端待验收范围见[货币目录与显示管理](../../YiboCurrency/Docs/货币目录与显示管理-实施与验收.md)。

2026-10-19 Currency显示管理复核：CAP-003／004补齐新增自定义项目的目录页定位，超过24项时加入后自动显示所在页。遍历48项内置与1项合成自定义目录，四种语言组合API13各1102项覆盖四种显隐组合、设置／主窗口操作／悬停投影同步；实际Picker补查取消加入、取消移出、确认移出、重新加入与内置项目保护。CAP-009本次未新增文案，本地化报告无缺英文／未知键／参数差异／硬编码候选。客户端复验仍待完成，详见货币目录与显示管理记录。

2026-10-19 Currency设置分页面：CAP-004使用Core托管上下文的availableHeight，将内置目录独立为一页，自定义目录、悬停转置和目录管理集中于另一页；按高度调整目录分页容量，加入定位按实际页容量计算。模拟高度480／600、48项内置／6项自定义及长列表检查通过，Core契约与最低版本不变；CAP-009更新中英文页签。实际客户端布局待复验。

## CAP-011：当前角色专业档案

Core实现：Forever0.2.0／API13提供 `profession-profile:1`，复用 `data-domains:1` 的professions v1及DATA_DOMAIN_UPDATED；支持七个专业来源位、稳定skillLineID和技能等级，明确副专业精确ID。接口与失败／时效／所有权见[专业档案契约](Forever-专业档案契约.md)。MoP原采集器未统一提高要求。

最近审查：2026-10-20。Core／Crafting联合69项及Core双端69项通过；新能力全部待实机。

| 插件 | 接入状态与范围 | 剩余范围／证据 |
| --- | --- | --- |
| YiboAltoBoss | 待评估 | 未涉及专业调用，不能推定已接入 |
| YiboAutoOpen | 待评估 | 未涉及专业调用 |
| YiboBeastPaths | 待评估 | 未涉及专业调用 |
| YiboBuilds | 待评估 | 后续构筑涉及专业时审查 |
| YiboCrafting | **部分接入**；Forever已检查能力并通过公开professions域查询本人专业、显示档案、授权配方扫描；无本地专业回退 | 69项包含七位、档案错误保留／恢复、MoP副专业兼容与消费方停止行为；实机待验。Mists原professions域路径保留 |
| YiboCurrency | 待评估 | 当前Forever金币版无新增专业调用；旧范围待审 |
| YiboLegacy | **部分接入**；Forever 0.1.0 检查 `profession-profile:1`／`data-domains:1`，读取已知专业档案并按身份匹配 | 真档回放通过，实机挑战页确认两角色制皮 42/150 与未学习。其他专业挑战的客户端组合仍待验 / 2026-12-03 |
| YiboLegendary | 待评估 | 未涉及专业调用 |
| YiboMail | 待评估 | 未涉及专业调用 |
| YiboMounts | 待评估 | 未涉及专业调用 |
| YiboQuestBlocker | 待评估 | 未涉及专业调用 |
| YiboReputation | 待评估 | 未涉及专业调用 |
| YiboRoster | **部分接入**；Forever 0.1.1 检查 `profession-profile:1`／`data-domains:1`，把 `primaryProfessions[].id` 映射到目录根专业；域缺失或非 known 时标“未采集”，不当作没有专业。2026-12-10 入口悬停复用同一读取函数，按方案目标判断交接是否完成：已学算完成，未学算待办，未采集单独显示 | UI 冒烟 757 项，含未采集与专业更新，以及悬停四态；skillLineID 映射除 165 外待实机核对 / 2026-12-10 |
| YiboTaskHub | 待评估 | 来源及资格契约需要时审查 |
| YiboTodo | 待评估 | 后续专业冷却适配时审查 |
| YiboVault | 待评估 | 未涉及专业调用 |

2026-10-20 Crafting Forever 0.1.1诊断复核：CAP-004复用Core.UITheme按钮，CAP-009复用owner中英文资源，最低Core0.2.0/API13与能力要求不变。CAP-011专业档案已有制皮26/75实机对照，其余字段／恢复待验；Crafting配方采集报错，仍为部分接入，不能用档案展示代替业务采集验收。新增76项联合模拟包含诊断失败定位、脱敏和窗口复用；不新增Core契约。


## CAP-012：日历当天查询

最近审查：2026-10-22。Core Mists 1.12.8／API13提供 `calendar-day-query:1`，目标适配位于 `Mists/Calendar.lua`；[接口、最低版本、保护范围与失败语义](API-v13-日历当天查询.md)。Core实现与离线验证已完成，新增代码实机与发行检查待验；Forever未提供。Core不拥有活动业务规则或存档。

| 插件 | 接入状态与范围 | 剩余范围／证据 |
| --- | --- | --- |
| YiboAltoBoss | 部分接入；Mists节日日历通过目标适配层使用Core，启动检查新能力，无本地回退 | CalendarAnchor12、HolidayBoss284、BossGoals19、CustomBossGoals25；完整客户端与安装包待验 |
| YiboAutoOpen | 待评估 | 未触及日历查询 |
| YiboBeastPaths | 待评估 | 未触及日历查询 |
| YiboBuilds | 待评估 | 未触及日历查询 |
| YiboCrafting | 待评估 | 未触及日历查询 |
| YiboCurrency | 待评估 | 未触及日历查询 |
| YiboLegendary | 待评估 | 未触及日历查询 |
| YiboMail | 待评估 | 未触及日历查询 |
| YiboMounts | 待评估 | 未触及日历查询 |
| YiboQuestBlocker | 待评估 | 未触及日历查询 |
| YiboReputation | 待评估 | 未触及日历查询 |
| YiboTaskHub | 待评估 | 本次仅验证来源消费，不直接读取日历 |
| YiboTodo | 部分接入；Mists暗月及节日日历统一消费Core，启动检查新能力，无本地回退 | CalendarAnchor12、DarkmoonCalendar／Cycle与SpecialActivity通过、TodoSources177；完整客户端与安装包待验 |
| YiboVault | 待评估 | 未触及日历查询 |

Core CalendarDaySpec16项通过；三插件TOC语法107文件及Mists构建ValidateOnly通过。用户输出证实59个月相对查询返回0、绝对切至当前月后返回3；换角色恢复不算新增代码实机通过。BossTargetsSpec在既有前置ActionIntegrationSpec:188本地化夹具断言失败，未进入本轮断言；EventGoals既有前置provider-error仍未解除。


2026-10-22 CAP-012启动就绪补证：首份客户端追踪显示加载阶段C_DateAndTime返回1999-00-00、日历浏览2004-11，登录前恢复2026-10，后续Questie／MountsJournal调用未造成异常；未复现此前2021-11，来源保持待定。Core Mists日期读取增加有效范围校验，接口存在但失败或返回无效日期时保持未知，不用本机日期回退或据此校正基准；calendar-day-query:1及既有接入不变。Core CalendarDaySpec新增3项后19项通过，联合12、Todo暗月两组及AltoBoss HolidayBoss284通过；新保护客户端待验，两业务插件保持部分接入。原始日志与分析见[首份日历调用日志分析](../../_NonRelease/CalendarAnchor/Trace-Analysis-20261022.md)。


2026-10-29 Mail通知与初始占用复核：CAP-007 Core API13 新增 character-identity-cache:1（GetAllCached(identityOnly) 只读共享身份目录），Characters owner 变更先失效，默认完整缓存及可修改 GetAll 契约保持，见[身份API](API-v11-轻量角色身份.md)。Core Mists/Retail/Forever共享实现；Mail Mists/Forever启动检查新能力，缺少在写库前提示停止，无本地回退；Mail只读收件人、视图、待办、迁移和在途目录已接入，其它插件未触及范围不推定接入。CAP-004 摘要复用版本化原始统计，仍读实时状态／身份；CAP-005 在途证据按数据代次失效，Core隔离复制与公共订阅负载契约保持；Mail内部无负载信号不新增Core事件契约。CAP-009既有升级资源中英文同步，无新key。原有两个设置低频完整目录调用未在本轮迁移。离线验证与待实机边界见[本轮记录](../../Docs/Mail-性能排查合并记录-2026-10-29.md#通知刷新与初始占用)。


2026-10-29 CAP-007 Vault Mists邮件消费追加：MailProvider四处角色枚举接入API13 / character-identity-cache:1共享只读身份目录，避免Mail内容通知后因Core业务域失效而复制完整角色。可选邮件集成Connect/Install检查新能力，不足提示升级并停止该增强，已有本地邮件采集/存档不删除；无并行本地目录回退，能力恢复幂等重连。仅本次邮件消费单元完成接入，Vault其他完整查询仍为迁移库存，Forever独立提供者无变化。CAP-005业务服务版本、隔离与跨角色失效保持，CAP-004/009接口不变。79项回归（新增十封单附件真实Core→Mail→Vault链）与构建证据见[本轮报告](../../Docs/Mail-性能排查合并记录-2026-10-29.md#十封单附件与-vault-通知链)，客户端新增字节待验；不外推为Vault全部能力或性能已收口。

2026-11-04 AutoOpen CAP-009 局部复核：当前 1.2.4 工作树的保护拦截提示新增 QUEUE.MANUAL_REQUIRED 中英文资源，沿用既有 Addon:T／Core owner Locale:Get 及独立运行边界，Core 可选设置要求 API13／localization:1 保持。队列保护事件与手动提示的离线回归通过；新增客户端及语言验收待完成，不沿用旧版实机收口结论覆盖本次变化，详见 [保护拦截修复记录](../../YiboAutoOpen/Docs/Mists-保护拦截与手动开启.md)。

2026-11-04 AutoOpen CAP-009 补充：24476 添加拦截的命令与设置反馈新增 CATALOG.MANUAL_ONLY_REJECTED 中英文资源，复用既有可选 Core 的 Addon:T／owner Locale:Get；API13／localization:1 门槛保持。离线回归通过，客户端语言与操作验证待完成，详见 [手动专用与添加拦截](../../YiboAutoOpen/Docs/Mists-保护拦截与手动开启.md)。

2026-11-05 CAP-001/007 Core Forever名称修复：name采集原生完整双名，GUID身份与realm元数据保持，FormatName和共用表头消费目标displayRealm策略。API13、character-name-format:1、character-identity:1不变；Core内部档案/设置/确认/表头沿用公开名称接口，业务代码无新增接入。12组离线及三目标构建通过，原生姓名实机待reload确认。接口语义见[名称API](API-v8-公共名称格式化.md)，范围与证据见[姓名适配](Forever-完整角色姓名适配-2026-11-05.md)。

2026-11-05 CAP-004：Core共享档案尺寸契约按本语言可见列计算最低内容宽度，导航高度和渲染复用实际导航条目。Mists/Forever/Retail适用，API13与能力版本保持，无业务插件新增接入；13组离线、三目标构建/语法通过，当前游戏英文档案/导航待复验。见[布局修复](英文角色档案宽度与导航边界修复-2026-11-05.md)。

2026-11-05 Core Forever0.2.1/API13首批收尾：CAP-001/007完整双名、CAP-004窗口/导航/入口/预览、CAP-009手动English/中文/auto切换及档案英文布局，按用户确认范围完成当前客户端验证；等级过滤reload/完整退出恢复通过。已有API/能力版本和业务接入状态保持。复用MoP正常且未反馈异常的共用行为，不追加重复测试；版本标识调整不改变已验行为。正式包与渠道上传证据分别记录，见[发行说明](Forever-v0.2.1-发布说明.md)。


2026-11-06 YiboMail Mists 批量清理邮件：复用 Core ItemConfirmation、Characters:GetCurrent(identityOnly) 和 CAP-009 owner 中英文资源；现有 API13 及能力门槛保持。队列模拟及构建校验通过，客户端语言和删除行为待验。详见 [Mail 收件队列验收](../../YiboMail/Docs/Mists-收件队列优化与验收.md)。

2026-11-09 YiboVault Forever 0.6.1-api1 银行复核：CAP-009 通过既有 Core owner locale 接入银行待确认中英文状态。主窗口与悬停复用同一 CAP-004 页面状态，采集沿用 Core 角色身份。现有 API13 与能力门槛保持。离线回归和候选包检查通过，客户端事件、状态与语言待复验。详见[本批验收](../../Docs/无限服-银行与收件离线开发-2026-11-09.md)。

2026-11-09 YiboCrafting Forever 0.1.3：配方搜索接入 CAP-002 `basic-input:1`，启动时核对能力及控件方法。CAP-004 复用下拉和托管页面，CAP-009 复用中英文资源，API13 保持。102 项离线模拟与候选包核对通过；输入法和客户端布局待验，Forever 新输入接入记为部分接入。见[专业与配方验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md)。

2026-11-09 Mail Forever 0.1.1-api1 与 Vault Forever 0.6.2-api1：新增搜索区域复用 CAP-002 `basic-input:1`、CAP-003 ItemResolver、CAP-004 托管页及 CAP-009 owner 双语资源。Mail 新增输入能力检查，Vault 沿用已有检查，最低均为 API13。离线及构建验证通过，输入法和布局待实机，新增区域记部分接入。见[本批验收](../../Docs/无限服-仓储搜索与收件筛选-2026-11-09.md)。

2026-11-09 Builds 与 Currency Forever 0.1.1 界面复核。两者沿用 CAP-004 托管页及 CAP-009 owner 语言，Builds 新装备格复用 CAP-003 ItemResolver。既有 API13 和能力门槛保持。离线验证与候选包检查通过，新增界面待实机。见[界面补齐与验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md)。

2026-11-09 Reputation Forever 0.1.2 的搜索与等级筛选复用 CAP-002 `basic-input:1`、CAP-004 托管页与下拉及 CAP-009 owner 双语资源。新增输入能力检查，最低 API13。离线验证通过，输入法与客户端布局待验，新增区域记部分接入。见[声望验收记录](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-11-10 Builds Forever 0.1.2 天赋页复用 CAP-004 托管窗口、按钮及表格滚动，CAP-007 当前角色身份，CAP-009 owner 双语资源，并通过既有 Core 缓存清理入口删除天赋快照。原生天赋采集归 Builds Forever 所有。API13 与现有能力门槛保持，离线通过，新增区域实机及语言待验。见[天赋实施与验收](../../YiboBuilds/Docs/Forever-天赋取证与适配准备.md)。

2026-11-10 Builds Forever 0.1.3 树图继续使用 CAP-004 托管页、共用配色与滚动，CAP-007 当前角色身份及 CAP-009 owner 双语资源。几何和节点提示属于 Builds，快照沿用原清理所有者。Core API13 与能力要求保持，离线通过，客户端布局和语言待验。见[树图实施与验收](../../YiboBuilds/Docs/Forever-天赋取证与适配准备.md)。

2026-11-10 Builds Forever 0.1.4 装备增强页复用 CAP-003 物品名称、CAP-004 托管页与滚动、CAP-007 当前角色准入和 CAP-009 owner 双语资源。装备增强字段归 Builds，沿用同一快照、Core API13 与现有能力要求。离线通过，客户端布局和带增强装备待验。见[装备增强验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md)。

2026-11-10 Builds Forever 0.1.6 天赋节点提示复用 CAP-004 托管视图和配色与 CAP-009 owner 双语资源。节点等级和原生说明归 Builds，Core API13 与现有能力门槛保持。新增提示离线通过，实际客户端显示待验。见[天赋实施与验收](../../YiboBuilds/Docs/Forever-天赋取证与适配准备.md)。

2026-11-10 Builds Forever 0.1.8 天赋搜索接入 CAP-002 `basic-input:1`，检查能力与创建方法，缺失在写库前停止。继续复用 CAP-004 托管视图、滚动与 CAP-009 owner 双语资源。API13 保持。离线通过，客户端布局和中文输入法待验。见[天赋实施与验收](../../YiboBuilds/Docs/Forever-天赋取证与适配准备.md)。

2026-11-10 Builds Forever 0.1.9 装备对照复用 CAP-003 物品解析、CAP-004 托管页面、CAP-007 角色身份、CAP-009 双语资源及现有角色清理 owner。基准和普通附魔效果属于 Builds。Core API13 与现有能力门槛保持。离线通过，实机显示与恢复待验。见[装备验收](../../YiboBuilds/Docs/Forever-当前角色装备最小适配与验收.md)。

2026-11-10 Currency Forever 0.1.2 会话金币净变化复用 CAP-004 托管页面和配色、CAP-007 当前角色身份、CAP-009 双语资源及现有角色清理 owner。会话起点由 Currency 管理。Core API13 与既有能力门槛保持，离线通过，真实界面与自然收支待验。见[Currency 验收](../../YiboCurrency/Docs/多目标TOC修复与CF包核对-20261109.md)。

2026-11-10 Currency Forever 0.1.3 自定义 ID 接入 CAP-003 ItemPicker／ItemResolver／确认、CAP-004 动态字段与统一设置、CAP-007 角色身份及 CAP-009 双语资源。API13 加查 `item-picker:1` 与 `item-resolver:1`，未满足时写库前停止。沿用 Core 清理 owner，目录与数量由 Currency 管理。离线通过，实际客户端待验。见[Currency 验收](../../YiboCurrency/Docs/多目标TOC修复与CF包核对-20261109.md)。

2026-11-10 Currency Forever 0.1.4 复用 CAP-003 ItemPicker、确认和 CAP-004 托管设置、下拉及悬停投影，CAP-009 补齐双语标签。API13 及能力版本保持，初始化补查公开下拉方法。90 项离线模拟通过，布局和设置交互待实机。见[Currency 验收](../../YiboCurrency/Docs/多目标TOC修复与CF包核对-20261109.md)。

2026-11-10 Currency Forever 0.1.5 随身自定义物品净变化沿用 CAP-004 托管页面、CAP-009 双语标签与 CAP-010 角色清理。会话基准归 Currency，不新增 Core 公开能力。101 项 Forever 模拟通过，实际数量和布局待实机。见[Currency 验收](../../YiboCurrency/Docs/多目标TOC修复与CF包核对-20261109.md)。

2026-11-10 Currency Forever 0.1.6 物品明细可选接入 CAP-005 Core.Contracts／`business-services:1`，通过 Vault `vault.items` v1.1 按当前角色及物品查询装备／银行，并复用 CAP-004 托管界面及 CAP-009 双语标签。来源不可用时沿用 Currency 自有随身数量。API13 和强依赖保持。109 项模拟覆盖晚注册、移除及不兼容，实际提示待验。见[契约与验收](../../YiboCurrency/Docs/多目标TOC修复与CF包核对-20261109.md)。

2026-11-10 Currency Forever 0.1.7 自定义物品搜索接入 CAP-002 `basic-input:1`，复用 CAP-004 托管页面与 CAP-009 双语标签。最低 API13 并检查 `CreateInput` 方法。115 项离线模拟通过，布局和输入法待客户端验证。见[Currency 验收](../../YiboCurrency/Docs/多目标TOC修复与CF包核对-20261109.md)。

2026-11-10 Reputation Forever 0.1.3 关注阵营复用 CAP-004 托管页、CAP-007 角色身份、CAP-009 双语资源及现有清理 owner。关注记录由 Reputation 管理。API13 和能力要求保持，离线通过，实际客户端待验。见[声望验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-11-10 Reputation Forever 0.1.4 会话净变化沿用 CAP-004 托管字段及悬停配置、CAP-007 当前角色身份、CAP-009 双语资源和 CAP-010 清理。会话基准由 Reputation 持有。API13 及所需能力保持，118 项离线模拟通过，客户端待验。见[声望验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-11-10 Reputation Forever 0.1.5 阵营排序复用 CAP-004 托管页面、下拉与悬停投影，以及 CAP-009 中英文资源。业务排序保持在 Reputation，API13 和能力门槛沿用。127 项 Forever 模拟通过，实际界面待验。见[声望验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-11-10 Reputation Forever 0.1.6 复用 CAP-004 托管页面及 Core 滚动控件，业务只按视口投影声望行。API13 和能力门槛沿用。134 项模拟覆盖行控件重用、提示及尺寸变化，实际界面待验。见[声望验收](../../YiboReputation/Docs/Forever-当前角色声望最小适配与验收.md)。

2026-11-14 YiboBeastPaths 1.9.0（Retail／Mists）维护面板迁入 CAP-004 统一设置宿主：沿用唯一业务页面 `settings.CreateSettingsPanel`，使用 `createSection`／`refreshPanel` 回报动态高度，移除主页面维护子视图及整页内层滚动；复用 CAP-002 输入／按钮与 CAP-009 owner 中英文资源。Core API13、所需能力版本不变，关联入口增加 `AccountView:ShowSettings` 方法检查；不新增业务窗口壳或语言回退。两端真实 Core 离线注册／设置高度／控件复用及中英文视图检查通过，Retail 70783 与 Mists 70631 自动登录实机验证四页签、滚动和迁移入口；Mists 补重载。CAP-001／007／010 原有身份、快照与清理调用保持，整插件未验范围与部分接入状态不扩大。详见[维护设置迁移](../../_NonRelease/_Archive/YiboBeastPaths/Docs/1.9-维护面板迁入设置页-20261114.md)。

2026-11-17 AutoOpen Forever 0.1.0 CAP-002/003/009复核：新增目标要求Core API13/localization:1就绪后才写库，RequiredDeps与构建最低Core元数据已登记。Mists保留既有可选Core边界。共享输入和物品解析仍为历史实现，语言资源仍只有局部覆盖，接入状态为部分接入；不能以本次目标/队列离线测试替代完整能力迁移或中英文实机验收。范围和证据见[YAO记录](../../YiboAutoOpen/Docs/Forever-容器取证与适配准备.md)。

2026-11-17 YiboAutoOpen CAP-002/003/009最终复核（Forever0.1.1/Mists1.2.6）：Forever调用范围已全部接入Core CreateInput、ItemResolver Parse/GetInfo/Request、owner Locale:Get；最低API13及localization:1/basic-input:1/item-resolver:1写库前检查。中英文命令/设置/队列/绑定反馈已迁移；原生动态名称及玩家别名不翻译。Mists保留既有独立模式兼容范围，目标内LegacyResolver仅在无可用Core解析时调用，有Core时消费公共解析，Core设置不回退。无角色身份、缓存清理或跨业务服务调用，其他能力在本次职责单元不适用。接口直接复用Core现有公开契约，无Core实现变更。Forever235/Mists229联合断言及既有17组、Forever21项通过，静态语言key/格式检查通过；语言排版、手动模式和容器操作实机仍待验，状态为“代码接入/离线完成，实机待验”，不继承旧版实机通过结论。详见[YAO记录](../../YiboAutoOpen/Docs/Forever-容器取证与适配准备.md)。

2026-11-20 YiboAltoBoss Mists 2.8.7／Forever 0.1.0：Forever 首期接入 CAP-001/002/003/004/007/009/010 的名称、输入、确认、账号窗口与入口、角色身份、语言和缓存清理。保持 API13，写库前校验实际能力；已用实际 Core TOC 离线执行账号页、设置、悬停和存档恢复，实机待验，记为部分接入。Mists 原有 CAP-005/008 目标协作、CAP-012 日历和其他公共能力调用随业务迁移，维持现有门槛与行为。Forever 首期尚未接入目标提供者和日历。见 [实施记录](../../YiboAltoBoss/Docs/多目标重构与无限服接入方案.md#2026-11-20-实施记录)。

2026-11-20 YiboVault Forever 0.6.6-api1：复用 CAP-002 输入、CAP-003 物品解析、CAP-004 工作台和预览、CAP-005 库存服务、CAP-007 角色身份和 CAP-009 双语资源。新增可选 CAP-008 库存目标操作，使用 Core API13 与 business-item-actions:1，缺失时停止目标绑定。既有 Core 清理所有者覆盖角色缓存。双目标离线回归通过，客户端待验，记为部分接入。见[实施与验收](../../YiboVault/Docs/Forever-MoP基线接入-2026-11-20.md)。


## CAP-013：像素线宽与按边像素边框

最近审查：2026-11-21。Core 工作树 API 14 提供 `pixel-line:1`：线宽与线的内缩按物理像素换算，布局尺寸仍为 UI 单位；按边边框用于“一条边界只画一次”。客户端差异位于各目标 `Surface.lua` 的 `GetPhysicalScreenSize` 绑定，读不到时回退 1 UI 单位并报告 `unknown`。接口、默认与失败行为、刷新语义见 [API-v14-像素线宽](API-v14-像素线宽.md)；方案与范围见 [实施方案](Core-像素线宽统一控制-实施方案-2026-11-21.md)。Core 不写 SavedVariables。

Core 内部已接入：共用表头右线／底线（拐角只画一次）、当前角色行／列描边（新旧两种句柄）、按钮、页签基线、下拉菜单、复选框、滚动条、输入框与清除按钮、图标选择器、信息条、账号窗口与范围菜单、设置分组与分隔线、总览、帮助、关于页；角色档案行改为按边边框，相邻行只共用一条线。Core 版本号与发布状态未调整。

| 插件 | 接入状态与范围 | 剩余范围／证据 |
| --- | --- | --- |
| YiboAltoBoss | **部分接入**（代码完成）；Mists 首领矩阵、Mists/Forever 共用副本锁定页（相邻格共用竖线）、本地按钮全部迁移；Mists/Forever 门槛 API14 + `pixel-line:1` + 方法检查 | MultiTarget31（新增 Forever API13 拒绝）、LockoutPagePerformance（相邻格断言）等 10 组通过；MoP 首领矩阵已实机；锁定页两端实机待验 |
| YiboAutoOpen | 不适用 | 无自建 1 单位线；仅测试夹具补 `ApplyPixelBackdrop` 桩（真实 Core Input.lua 已迁移） |
| YiboBeastPaths | **部分接入**（代码完成）；Mists/Retail 共用：离线兽栏详情、维护面板分组卡／导出框／图标框、调试校准分隔线；离线兽栏与维护两条门槛均 API14 + `pixel-line:1`；`Locale.lua` 语言选择门槛有意保留 API13 | Core13Integration 1196、OfflinePetRuntime 54 等通过；ReleaseProfiles 无 RequiredCorePattern，构建器不校验其最低 Core；实机待验 |
| YiboBuilds | **部分接入**（代码完成）；Mists 本地像素边框改用 Core、面板／装备格／宝石孔／行底线；Forever 悬停装备格、天赋格；两端门槛 API14 | Core13Spec 1065 通过；MistsTargetGuardSpec 既有失败；实机待验 |
| YiboCrafting | **部分接入**（代码完成）；Mists 面板外框、行底线；描边与专业名进入列头；Mists 门槛 API14；Forever 无线框、门槛保持 API13 | CoreNameIntegration（新增 API13 拒绝）等 8 组通过；Smoke 既有失败；面板内 1 单位内缩未改（与宽度预算联动，待定）；ReleaseProfiles 无 RequiredCorePattern；实机待验 |
| YiboCurrency | 不适用（本轮） | 无自建 1 单位线；仍使用 Core 描边，随 Core 生效；门槛保持 API13 |
| YiboHunterPets | 部分接入；Forever 1.0.0 工作树 检查 `pixel-line:1`，表头分隔线用 `CreatePixelRule` | 离线渲染通过；缩放后线宽实机待验 / 2026-12-12 |
| YiboLegacy | **部分接入**；Forever 0.1.0 复用 Core 页签、按钮和滚动条像素主题，门槛 API14 / pixel-line:1 | Core 主题离线渲染通过；客户端缩放和显示待验 / 2026-12-03 |
| YiboLegendary | **部分接入**（代码完成）；Mists 归档分隔线，行描边由子框体承载；门槛 API14 | 无独立测试；实机待验 |
| YiboMail | **部分接入**（代码完成）；Mists/Forever 共用 19 处线框（收件人弹窗、发件字段／快捷格、附件块、收件列表行改为单底线、缓存卡、设置预览）；门槛 `REQUIRED_CORE_API=14` + `pixel-line:1` + 方法检查 | 21 组全部通过（InboxRelease 拒绝场景 96）；图标内缩改缩放后需刷新页面才重算；实机待验 |
| YiboMounts | 待评估 | 未触及线框 |
| YiboQuestBlocker | **部分接入**（代码完成）；Mists 矩阵行按边边框、工具栏与添加面板；门槛 API14 | 无测试文件；实机待验 |
| YiboReputation | **部分接入**（代码完成）；Mists 主矩阵与关注预览行按边边框、描边以最后一行为底；Forever 进度条；两端门槛 API14 | Migration 90、Retention、ForeverDiscovery（新增 API13 拒绝）通过；ReputationForever Smoke:147 既有失败；实机待验 |
| YiboTaskHub | **部分接入**（代码完成）；Mists 图标框、行底线、HUD 外框与内缩；门槛 API14；升级提示改用自身中英文资源 | 测试均因既有 `GetAllCached` 夹具缺失中断，新线条未被离线覆盖；实机待验 |
| YiboTodo | **部分接入**（代码完成）；Mists 行按边边框（ROW_GAP=0）、图标框、可执行描边；门槛 API14 | 4 组通过，6 组既有失败（GetAllCached／Settings）；实机待验 |
| YiboVault | **部分接入**（代码完成）；Mists 列表行（间隔 2）与物品格、Forever 物品格；`Namespace.lua` 门槛 API14（两端共用） | 16 组专项、VaultForever Smoke 3158、VaultSplit 6 组通过；实机待验 |

Core PixelLineSpec 64 项通过；Core 既有 7 组、Mail 3 组、Currency API13 1102 项、TaskGoalIntegration 3 组回归通过（测试夹具补加载 Events／Client，Currency 夹具补 `ReadPhysicalScreenSize`）。Core／AltoBoss Lua 5.1 语法 111 文件通过。Core 三目标 ValidateOnly 在本机 shell 将生成内容管道给 luac 时，连纯 ASCII 也报 BOM 字符错误，属构建环境问题，待在常规终端复跑。既有失败（在 `_NonRelease/VaultForever/PackageWorktree-20261120` 快照中同样失败，与本次无关）：Currency CoreItemControlsSpec（快照中止于 ItemResolver 缺 Client，本次夹具补 Client 后推进到背包读取断言）、GoalSourcesSpec:36、TaskHub TodoSources／ActionIntegration 的 `GetAllCached` 夹具缺失。

2026-11-21 CAP-013 MoP 首组实机：5.5.4/71060，2560×1476，UI 缩放 0.7。旧 1 UI 单位线为 1/2 像素混杂，Core 换算的 1 像素线在整数／+0.5 偏移下均为 1 像素，关闭纹理吸附结果相同，MoP 采用按像素换算路径、不启用吸附开关。AltoBoss Mists 首领矩阵（源码联接）行边界为单条 1 像素线、无内部竖线、普通格无边框。遗留：当前角色描边在表头处与表头右线相距 1 像素形成平行线组；副本页未迁移。其余分辨率／缩放、即时刷新及 Forever／Retail 待验。见[证据](../../_NonRelease/YiboCorePixelLineProbe/Evidence-Mists-20261121.md)。

2026-11-21 CAP-013 MoP 补充：2560×1600（0.7）、窗口 1920×1107（0.7）与 2560×1476 默认缩放 1.0 均为 1 像素单线；NDui 会覆盖游戏 UI 缩放，Core 按 UIParent 实际有效缩放换算不受影响。即时刷新（不重载改缩放）与 Forever／Retail 待验。

2026-11-21 CAP-013 当前角色描边修订（Core 内部，接口与版本不变）：描边改为画在格线上（列左边覆盖左邻右线、右边覆盖本列右线，行描边贴行边界、非首行覆盖上一行底线），消除表头处平行线；列描边底部按视口可见内容截止，修复行数少于窗口时描边延伸到空白区，滚动／尺寸／SetContentHeight 自动重定位。新旧句柄共用一套几何。PixelLineSpec 74 项、Crafting CoreAdaptation（夹具补 ApplyPixelBackdrop）等回归通过；实机待验。业务插件不需修改，覆盖 AltoBoss、Crafting、Currency、QuestBlocker、Reputation 主矩阵；Reputation 关注预览因视口非 Core 滚动仍以父框底部为界。

2026-11-21 CAP-013 描边第二轮（用户实机反馈后）：Core 修复普通 Frame 视口 HookScript(OnVerticalScroll) 报错导致“声望总览刷新失败”；列描边顶部统一取 header 上沿（旧句柄不再排除表头）。业务插件配合：YiboCrafting Mists 账号页改传当前角色表头格并移除专业分组行（专业名进入配方列表头，随首个可见行切换；多专业时各专业首行带专业标签，新增中英文 UI.RECIPE_HEADER_PROFESSION）；YiboReputation Mists 关注预览以最后一行为描边底界；YiboLegendary 主表与预览行描边改由只覆盖表格列宽的子框体承载。三插件只使用既有 Core 接口，最低 Core 要求不变。PixelLineSpec 76 项、Crafting 8 组（Smoke 为既有失败）、语法通过；实机待验。
2026-11-21 Core 表头对齐（CAP-004 共用表头，接口与版本不变，随 API14 工作树）：双行角色表头改为整组垂直居中；左/右对齐表头默认内距与正文 cellPadding 一致，居中表头不变。PixelLineSpec 80 项及 Core／Mail／Currency／AltoBoss／Crafting 回归通过。统一构建器修复生成内容的 luac 校验方式后，Core 三目标及 AltoBoss／Crafting／Reputation／Legendary ValidateOnly 通过；本地化报告 Core 缺英文 0、格式不一致 0。
2026-11-21 CAP-013 Forever 实机：1.60.1/71037，2560×1476，缩放 0.7111／0.82／1.0 均为 1 像素单线。整合界面插件直接调用 UIParent:SetScale 时，缩放事件和 UIParent:OnSizeChanged 均不触发；Core 增加 hooksecurefunc(UIParent, "SetScale") 后置钩子，不重载改缩放即时刷新通过。Retail 待验。
2026-11-21 CAP-013 MoP 即时刷新补测：游戏设置 0.8→1.0 不重载通过（缩放事件与 SetScale 钩子同时触发）。界面环境：MoP NDui、Forever EllesmereUI、Retail 原生界面。仅 Retail 待验。

2026-11-21 CAP-013 Retail 实机：原生界面 2560×1476，自动缩放 0.911 与改为 0.8 后均为 1 像素，缩放事件即时刷新。三端实机验证完成，剩余版本号与发布检查。

2026-11-22 CAP-013 全插件迁移：用户确认全部有线框的插件一并迁移（含 BeastPaths 维护与调试面板），最低 Core 统一 API14。AltoBoss、BeastPaths、Builds、Crafting、Mail、QuestBlocker、Reputation、TaskHub、Todo、Vault、Legendary 完成代码迁移与门槛提升；Currency、AutoOpen 无自建线框，不适用。全工作区（不含 _NonRelease、Libs、Tests、dist 旧包）已无 `edgeSize=1` 线框，剩余 `SetWidth/SetHeight(1)` 均为滚动占位或点击区。全工作区 141 个测试文件：112 通过，29 失败均与 2026-11-20 快照基线一致（既有夹具问题），AutoOpen CoreLocaleSpec 因 Core Input.lua 迁移需补桩，已补并通过。全部 36 个 TOC、431 文件语法通过；20 个目标 ValidateOnly 通过，最低 Core 读取为 14（Crafting、BeastPaths 无构建器规则）。所有版本号未改。实机待验。
2026-11-22 CAP-013 补充（用户决定）：(1) Core 公开 `Theme:SetPixelAnchor(region, anchor)`（属 `pixel-line:1`，工作树未发布，能力版本不变），业务插件依赖像素尺寸的内缩改用它在缩放变化后自动重定位；Crafting Mists 面板 1 单位内缩与 2 单位宽度预算改为按物理像素同步计算。(2) 统一构建器补齐最低 Core 读取：Crafting Mists（`Bootstrap.lua`）、Forever（`Forever/Bootstrap.lua`）；BeastPaths 共享包新增 `RequiredCoreChecks`，要求离线兽栏与维护两处门槛一致，当前为 14。(3) 待办：Core 新版本号确定后，补回 TaskHub 升级提示中的 Core 版本号（`CORE.UPGRADE_REQUIRED` 等中英文）。
2026-11-22 CAP-013 SetPixelAnchor 接入完成：Mail（图标内缩，InboxRelease 98）、Vault 物品图标、Reputation Forever 进度条、TaskHub HUD、Builds Forever 天赋角标、AltoBoss 两端页签衔接、Crafting Mists 面板内缩与宽高预算（按 2 个物理像素）均改为 `SetPixelAnchor`，并在各自方法检查中加入 `SetPixelAnchor`。全工作区 145 个在用测试 114 通过，失败均与 2026-11-20 基线一致；431 文件语法与 20 个目标 ValidateOnly 通过。实机待验：不重载改缩放后上述位置仍贴 1 像素边框。

2026-11-22 CAP-013 业务插件发布检查：Core API14 已发布（Mists 1.13.0／Forever 0.3.0／Retail 0.2.0）。AltoBoss 2.9.0/0.2.0、Builds 1.6.0/0.2.0、Mail 1.4.0/0.3.0-api1、Vault 1.3.0/0.7.0-api1、Reputation 1.8.0/0.2.0、Crafting 1.3.0/0.2.0、QuestBlocker 3.2.0、Todo 1.3.0、TaskHub 0.7.0、Legendary 2.3.0、BeastPaths 1.10.0（universal）完成正式包与打包回放，构建器读取最低 Core 14（Crafting Forever 13）。各插件接入状态在用户实机确认基础上记为已接入，发布状态以各发布记录为准；Todo、TaskHub 误装保护缺失与 BeastPaths 分包例外待用户决定。

## CAP-014 紧凑账号页和列宽

Core 在 API14 下提供 `account-compact-layout:2`，包含试点的 v1 测宽接口。页面声明、列宽参数和空间限制见[窗口尺寸与溢出契约第 6.6 节](Core-0.3-窗口尺寸与溢出契约.md#66-固定账号主窗口和紧凑布局)。已发行的 API14 是否具备该能力，仍由能力检查确定。

| 插件 | 状态 | 接入范围与验证 | 最近审查 |
|---|---|---|---|
| YiboAltoBoss | 部分接入 | Mists 副本进度主视图使用固定窗口和按列分页。首领页、悬停及 Forever 使用原布局。Mists 已测 Core 中英文模式。 | 2026-11-24 |
| YiboCrafting | 部分接入 | Mists 专业配方主视图使用固定窗口和角色／状态实测列宽。Forever 主表的学习与数据状态列复用 Core 测宽，最低为 API14／紧凑布局 1，低版本在写库前停止。双语实机和目标离线检查通过。悬停沿用现有投影。 | 2026-11-24 |
| 其余 Core 托管页 | 部分接入 | 共用固定外框。下面的推广记录列出业务侧适配，三目标双语离线通过，待集中实机检查。 | 2026-11-24 |

各目标构建和实机范围见[试点验收与回滚](../../Docs/主窗口紧凑列宽试点-验收与回滚.md)。

2026-11-24 推广阶段。Core 三目标将统一固定外框提升为 `account-compact-layout:2`，保留 v1 测宽接口。Core 注册的主页面及设置自动使用固定壳。YiboAltoBoss、YiboCrafting Mists 延续试点配置，YiboAutoOpen、YiboBeastPaths、YiboBuilds、YiboCrafting Forever、YiboCurrency Mists、YiboLegendary、YiboMail、YiboQuestBlocker、YiboReputation Forever、YiboTaskHub、YiboTodo、YiboVault按本次触及页面补齐窄布局。Todo 明确检查既有 `account-surface-budget:2` 及列分页方法，其余沿用已声明的账号页能力。离线证据与实机待验项见[统一窗口实施记录](../../Docs/统一账号主窗口-实施与验证.md)。

2026-11-24 MoP 集中实机修订。Core 固定外框调整为 800 × 544，现有 `UpdateColumnPager` 按页面的可选 `columnPager` 声明提供主窗口底部位置。角色档案、AltoBoss、Currency、QuestBlocker、Reputation、Todo 及 Crafting Forever 在相关主页面声明底部分页，悬停保留原调用锚点。声明可被较早的 Core 忽略，继续兼容已有能力门槛。MoP 中英文切页、实测列数及复测范围见[统一窗口实施记录](../../Docs/统一账号主窗口-实施与验证.md#mop-集中实机)。

2026-11-25 内容区高度试点。Core 三端自动回收单页分页的 34 UI 单位及设置顶部通用说明空间。YiboBuilds Forever、YiboCrafting Forever、YiboAltoBoss Mists 复用现有 Core 视口预算、字号／宽度测量、设置和分页，原有能力门槛保留。三端双语和业务专项离线通过，试点及后续验证范围见[统一窗口实施记录](../../Docs/统一账号主窗口-实施与验证.md#内容区高度试点2026-11-25)。

2026-11-27 Reputation Mists 1.8.0／Forever 0.2.0 共享矩阵，接入状态为部分接入。CAP-004／014 共用 Core 托管页、角色范围、视口预算 2、分页和字段显隐。CAP-001／007 共用角色表头、短名和 GUID 选择。CAP-002 使用 Core 输入，CAP-009 使用原 owner 双语资源，CAP-013 使用 `pixel-line:1` 的按边线框和像素锚点。启动继续要求 API14 和各目标所需能力，存档所有权、CAP-010 清理及 Mists CAP-005／008 目标操作沿用。两端实际清单和临时包回放通过，界面、语言及缩放实机待验。 [双端实施与验收](../../YiboReputation/Docs/双端共享矩阵-实施与验收.md)

2026-11-27 Reputation 首轮截图修订复用 CAP-004／014 的视口预算 2、FitRepeatedColumnWidth 与角色分页，启动核对已有方法，API14 门槛沿用。CAP-009 双语资源更新旧快照、阵营排序与 Core 角色排序。Core 三端双语窗口 630 项、工作区回放和三端构建预检通过。Reputation 双端构建和 179 项打包回放通过，客户端布局待验。 [修订证据](../../YiboReputation/Docs/双端共享矩阵-实施与验收.md#首轮截图修订)

2026-11-28 YiboCrafting 双端跨角色配方矩阵复核。Forever 在 API14 及紧凑布局 1 上新增 CAP-013 `pixel-line:1` 和共用矩阵方法检查，复用 Core 像素边框、行线及当前角色列描边。CAP-001／002／004／009／011／014 继续使用 Core 公开接口，MoP 既有 CAP-003／005／008 保留。实际清单双端回放通过，Forever 缺能力时在写库前停止，矩阵代码已接入，双端布局、交互与缩放实机待验。[Crafting 验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md#2026-11-28-双端跨角色配方矩阵)

2026-11-28 YiboReputation 双端主矩阵和悬停补齐 CAP-013 列分隔线，复用 Core API14 `pixel-line:1` 的 `CreatePixelRule` 和 `SetPixelAnchor`。列坐标沿用共享矩阵的角色布局。双端构建和离线回归通过，新增格线与缩放效果待实机，状态为部分接入。[声望验收](../../YiboReputation/Docs/双端共享矩阵-实施与验收.md#2026-11-28-共享矩阵列分隔线)

2026-11-28 YiboReputation 根据 Forever 实机截图补充 CAP-013 列缝底色，继续由 `CreatePixelRule` 提供固定物理宽度，由 `SetPixelAnchor` 对齐分隔线和进度槽。Forever 170 项及双端构建预检通过，第二轮观感待实机。[声望验收](../../YiboReputation/Docs/双端共享矩阵-实施与验收.md#2026-11-28-共享矩阵列分隔线)

2026-11-28 YiboReputation 二次实机反馈后取消额外列缝底色，CAP-013 继续复用 Core 表头、按边框、像素竖线及进度锚点。Forever 当前缩放的主矩阵与关注悬停普通行实机复验通过，其他缩放及 MoP 新布局待验。[声望验收](../../YiboReputation/Docs/双端共享矩阵-实施与验收.md#2026-11-28-共享矩阵列分隔线)

2026-11-28 按用户要求恢复 YiboReputation 原高进度条。CAP-013 固定底色限制在原有列间留白，表头与表体共用同色像素线。Forever 当前缩放的悬停和主矩阵已实机复验。[声望验收](../../YiboReputation/Docs/双端共享矩阵-实施与验收.md#2026-11-28-共享矩阵列分隔线)

2026-11-28 YiboCrafting Forever 配方资料 Tooltip 新接入 CAP-003 `item-resolver:1`，调用公开 GetInfo，物品名暂不可读时显示稳定 ID。复用 CAP-004 Tooltip 与 CAP-009 双语资源。启动检查能力及方法，缺失时在写库前停止，最低 API14 沿用。真实 TOC 与旧档回放通过，交互及动态名称实机待验。[资料与验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md#2026-11-28-无限服专业配方资料)

2026-11-28 YiboCrafting 双端成品交互共用后继续通过 CAP-003 ItemResolver:GetInfo 取原生链接，MoP 补方法检查，现有 API14／`item-resolver:1` 沿用。CAP-005／008 的 MoP 目标适配包在共用按钮外层，既有手势优先。双端离线通过，实机待验。[Crafting 验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md#双端共用成品图标和链接)

2026-11-28 YiboCrafting Forever 的教学物品 Tooltip 使用 CAP-003 ItemResolver:GetInfo 的品质字段，最低 `item-resolver:2`，API14 沿用。旧能力在写库前停止，双端构建预检及 Forever 148 项回放通过，用户确认重载后书名号与品质颜色显示正常。[Crafting 验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md#配方来源交叉核对)

2026-12-02 CAP-004 新增 `account-title-control:1`（Core 1.16.0／0.6.0／0.5.0 工作树，API15 不变）：页面经 `context:SetTitleBarControl` 放置的紧凑控件也进入主窗口标题栏，位于窗口按钮组左侧，标题层级按控件宽度避让，切页自动清除；悬停预览行为不变。首个使用方 YiboNPCInteract 把暂停按钮从工具栏移到主窗口与悬停共用的标题栏按钮，自动拒绝/自动放弃移入设置工作台。TitleBarControlSpec 三端 48 项、YNI ForeverSpec 180 项（含 736 宽中英文宽度检查）、CoreEnglishLayout 952 项通过，实机待验。[API 说明](API-v15-附着面板.md#同批能力主窗口标题栏控件account-title-control12026-12-02) · [YNI 规划](../../Docs/YiboNPCInteract-产品规划.md#3-首版范围)

## CAP-015 好友所在信息

- Core 已实现 `friend-presence:1`，最低 API15，Core Mists `1.16.2`、Forever `0.6.2`、Retail `0.5.2`，尚未发布。[接口文档](API-v15-好友所在信息.md)
- YiboMail Forever `0.4.11-api1` 部分接入。已改由 Core 获取在线好友快照，在写库前检查能力，Mail 保有通讯录和阵营确认。MoP 未消费该能力。2026-12-02 模拟新版与经典好友列表、显示开关及缺能力停止通过。三端实际好友数据和旧包覆盖待验。
- 2026-12-05 YiboMail Forever `0.4.15-api1` 仍使用 API15 和 `friend-presence:1`，Mail 将自动候选限定为 Core 返回的当前在线 Title 角色，实时候选不落盘。候选、权限门槛、双端回归和玩家包覆盖离线通过，客户端待验，保持部分接入。MoP 继续使用原生角色名单。[无限服台账](../../Docs/无限服适配与发布验收台账.md)
- 2026-12-05 Core Forever `0.13.2` 提供 `friend-presence:2`（API15），Mail Forever `0.4.16-api1` 在写库前检查版本和方法。Core 读取原生直接好友和战网角色范围，Mail 负责候选及本地角色观察缓存。双端 40 组回归、实际发布载荷及覆盖回放通过，待实机确认首次加载和离线直接地址，保持部分接入。MoP 与 Retail 继续提供版本 1。Mail 中英文名称和升级提示沿用 CAP-009。[好友能力契约](API-v15-好友所在信息.md) · [无限服证据](../../Docs/无限服适配与发布验收台账.md)

## CAP-016 自适应单选

- Core 已实现 `adaptive-choice:1`（`Theme:CreateAdaptiveChoice`），最低 API15，Core Mists `1.17.0`、Forever `0.7.0`、Retail `0.6.0`，尚未发布。同一组单选项宽度够时为分段按钮，放不下时为 Core 下拉框，规则与角色列分页一致。[接口文档](API-v15-自适应单选.md)
- 由来：2026-12-03 用户要求「与其它插件的角色列一样，宽度够就显示，宽度不够就自动变下拉；写到 core 里，类似情况都这样处理」。此前 YiboLegacy 0.1.2 在插件内自行比较页签总宽并切换 Core 页签与 Core 下拉。

| 插件 | 状态 | 接入范围与验证 | 最近审查 |
|---|---|---|---|
| YiboLegacy | 已接入（v1） | Forever 0.1.3 挑战页二级分类；插件内切换实现已删除，最低 API15 并检查能力与方法，API14 或缺能力时写库前停止。2026-12-03 实机：约 814 宽切换为下拉、800×544 正常。 | 2026-12-03 |
| YiboBuilds | 部分接入（v2） | Mists 1.6.4 / Forever 0.3.4：角色名单 ↔ 角色下拉改用 `kind = "character"`，名单行点击走 `Select`；本地 `CreateDropdown` 名单替代已删除。最低 API15，检查 `adaptive-choice:2` 与方法，缺失时写库前提示升级。`Core13Spec`、`StoreGuardSpec` 等 6 项通过；实机待验。 | 2026-12-03 |
| YiboVault | 部分接入（v2） | Mists 1.5.2 / Forever 0.9.2：所有者名单 ↔ 下拉（Forever 仍按格子列数决定收起，经 `compact` 传入）。最低 API15，检查能力与方法。16 项 spec 通过（`StoragePageCreateSpec` 断言窄窗 dropdown／宽窗 list）；实机待验。 | 2026-12-03 |
| YiboMail | 部分接入（v2） | Mists 1.5.2 / Forever 0.4.13：收件箱／历史角色名单 ↔ 下拉。最低 API15（Mists 由 14 升级），检查能力与方法。`WorkspaceSpec` 用真实 Core 控件断言窄窗下拉／宽窗名单；`InboxReleaseSpec` 覆盖 API14 与缺能力拒绝。`ExpirySpec`、`IdentityPerformanceSpec` 在本轮前的工作树上已失败（与本次无关）。实机待验。 | 2026-12-03 |
| YiboRoster | 部分接入（v1） | Forever 0.1.1 结果区主方案／备选分段与条件编辑器阵营选择；最低 API15，检查 `adaptive-choice:1` 与方法，缺失时写库前停止。UI 冒烟通过，实机待验。 | 2026-12-09 |
| 其余插件 | 触及即接入 | 出现同类单选或名单 ↔ 下拉时改用本控件。 | 2026-12-03 |

- 2026-12-03 `adaptive-choice:2`（Core 1.18.0 / 0.8.0 / 0.7.0）：按用户决定新增角色类型。Core 负责当前值、回调、角色样式分页下拉与切换判断；业务页面只画名单行。`CharacterChoiceSpec` 三端 51 项；v1 `AdaptiveChoiceSpec` 72 项不变。

## CAP-017 角色表头职业图标

- Core 已实现 `character-header-icon:1`（Core 1.18.0 / 0.8.0 / 0.7.0，API15，未发布）：`SetCharacterHeader(..., { classIcon = true })` 在职业色名字前画职业图标，`GetCharacterMatrixColumnWidth(context, characters, { classIcon = true })` 同步预留宽度。不传选项时表头与列宽不变。
- 由来：2026-12-03 YiboLegacy 0.1.3 实机「单调」反馈；兄弟插件的角色名单（Builds、Mail、Vault）都带职业图标，账号矩阵表头没有。放在 Core 而不是各插件自绘，以便其它矩阵页触及即用。

| 插件 | 状态 | 接入范围与验证 | 最近审查 |
|---|---|---|---|
| YiboLegacy | 部分接入 | Forever 0.1.4 所有角色列；启动时要求该能力（也用作「Core 已含无限服无服务器名角色修复」的标记）。回放断言每个角色表头有图标；Core `ForeverRealmlessRosterSpec` 断言预留宽度、图标在名字左侧不重叠、普通表头不变。实机待验。 | 2026-12-03 |
| 其余矩阵页 | 触及即接入 | Crafting、Reputation、Currency 等表头可传 `classIcon = true`。 | 2026-12-03 |

## CAP-007 补充：无限服无服务器名的角色登记（2026-12-03）

- 现象：YiboLegacy 0.1.3 实机中新建角色不出现。用户存档显示 Legacy／Reputation／Currency／Builds 已有新角色 GUID 的数据，但 `YiboCoreForeverDB.characters.byID` 只有 3 个旧角色，`lastSeenAt` 停在 11-18～11-21，`identity` 域为 `not-yet-scanned`；其他插件新写入的服务器键为空字符串。
- 根因：无限服 `GetRealmName()` 返回 `""`，`ReadNameRealm` 视为未扫描，`RefreshCurrent` 不再登记或刷新任何角色；所有业务矩阵都从 Core 目录取角色，因此全部看不到新角色。
- 修复（Core 1.18.0 / 0.8.0 / 0.7.0）：Forever 读取器 `realmOptional`；空服务器时身份仍为 known、服务器为 nil；新记录 `realm = ""`，已有记录保留旧服务器；读不到服务器时服务器范围只提供「全部」。MoP／正式服不变。`ForeverRealmlessRosterSpec`（34 项，含删除缓存角色后从页面名单消失、MoP／正式服仍等待服务器）。变异检查：去掉 `realmOptional` 分支时回放失败。
- 删除角色：Core 不会自动得知游戏内删除，机制保持为「设置 › 角色与排序」删除缓存（CAP-010）；YiboLegacy 0.1.4 起与 Crafting 一致，只列有业务快照的角色和当前角色，因此不会再出现从未采集的已删角色列。
- 2026-12-04 补充（Core 1.18.1 / 0.8.1 / 0.7.1）：0.8.0 登记后，`realm = ""` 的记录在 `FormatName(..., { realmMode = "full" })` 下返回 `missing-realm`。结果是档案姓名显示「—」，「角色与排序」拼接 nil 后整页报错；该页的删除按钮调用了未定义的全局函数，删除从未执行。修复：`character-name-format:2` 缺数据只降级；新增 `character-display-name:1`（`Characters:DisplayName`）并统一 Core 内部调用；设置页改用档案页的同一删除确认；共用表头复用时隐藏残留的职业图标。用户实际存档（只读副本）的 9 条记录已全部有名字，当前角色 `Player-6957-28F0AD43` 已登记。证据：`ForeverRosterSettingsSpec` 61 项、`CharacterNamesSpec` 92 项、`ForeverRealmlessRosterSpec` 37 项；用修复前文件回放会分别在姓名、设置页拼接和表头残留图标三处失败。实机待验。

## CAP-001 补充：统一显示名称 `character-display-name:1`（2026-12-04）

- Core 1.18.1 / 0.8.1 / 0.7.1（API15 不变，未发布）：`Characters:DisplayName(identity, options)` 总返回非空显示文本；`FormatName` 升为 v2，缺数据不再返回 nil。契约见 [API v8 补充](API-v8-公共名称格式化.md#2026-12-04-character-name-format2-与-character-display-name1core-1181--081--071api15-不变)。
- 审查范围：全工作区 `FormatName`／`GetDisplayName` 调用（不含 `_NonRelease`、旧包）。除下表已迁移项外，每处调用都带 `or 占位` 兜底或只用于测量／搜索，v2 下不会再走到 nil 分支，行为不变，按「触及即迁移」处理，不单独发版。

| 插件 | 状态 | 范围与验证 | 最近审查 |
|---|---|---|---|
| YiboCore | 已接入 | 档案姓名列、删除确认、角色与排序／短名行、共用表头与 tooltip、列宽测量 | 2026-12-04 |
| YiboLegacy | 已接入 | Forever 0.1.5 `View.Name` 改用 `DisplayName`，启动要求 `character-display-name:1`；回放覆盖缺能力时停止、表头复用不残留图标 | 2026-12-04 |
| YiboRoster | 部分接入 | Forever 0.1.1 结果表角色名、条件文本、建议与交接步骤中的角色名用 `DisplayName`／`GetDisplayColor`；启动要求 `character-display-name:1`。实机待验 | 2026-12-09 |
| Vault Forever | 触及即接入 | `AccountPage.lua` 366/420 行直接拼接／测量 `FormatName` 结果；v2 下不再为 nil，原先在 `realm = ""` 时的报错风险已由 Core 消除 | 2026-12-04 |
| Crafting Forever、Mail Forever | 触及即接入 | 下拉标签、标题直接使用 `FormatName` 结果；v2 下有值 | 2026-12-04 |
| 其余（Currency、Todo、Legendary、TaskHub、Mail、Vault Mists、Crafting Mists、NPCInteract、QuestBlocker、Reputation） | 触及即接入 | 均带 `or 占位` 兜底 | 2026-12-04 |

## CAP-018 双倍经验快照与校准日志

- 2026-12-07 三端角色档案百分比显示一位小数，公开接口整数 `percent` 不变；`RestedXPSpec` 221 项、三端构建预检和中英文格式检查通过，游戏内待验。

- 2026-12-07 Forever 0.15.1 工作树：修复同一登录期间天赋树暂不可读时丢失已采集等级、导致离线估算停用；未知等级按基础速度估算并提示。三端 `RestedXPSpec`及统一构建预检通过，Forever 重登与离线对照待验。能力契约和版本不变，详见双倍经验方案。

- 2026-12-07 Core Forever `0.14.1`／MoP `1.24.1`／Retail `0.13.1` 工作树修复升级同步。经验采集跳过尚未同步等级的旧读数，档案在新读数到达后恢复百分比；无限服档案格的帐篷提示在悬停期间每秒更新在线倒计时。复用 CAP-009 双语文案及原有能力版本。`RestedXPSpec` 175 项和三端统一构建预检通过，实机待验。[验证记录](Core-双倍经验-三阶段方案.md#8-验证)

- Core 已实现 `rested-xp:1`（阶段 1，Core Mists 1.19.0 / Forever 0.9.0 / Retail 0.8.0，API15 不变，未发布）。`Core.Rested:GetSnapshot`／`GetCalibrationSamples`／`Describe`／`IsApplicable`／`GetMaxLevelHint` 均只读，返回副本。[方案与接口](Core-双倍经验-三阶段方案.md)
- 由来：2026-12-04 用户批准三阶段方案，本次只实施阶段 1，并被动收集阶段 2 的校准样本；不显示离线估算。双倍经验是角色原生事实，不属于任何业务插件，因此由 Core 采集。精神抖擞等级只在无限服原生天赋树可读时顺带记录，不依赖 YiboLegacy。
- 同批扩展档案字段契约（Core 内部 `Fields:Register`）：可选 `IsApplicable(character)`（视图中没有任何角色适用时隐藏该列）与 `GetTooltip(value, character)`（主窗口格子提示）。没有声明这两个回调的字段行为不变。

| 插件 | 状态 | 范围与验证 | 最近审查 |
|---|---|---|---|
| YiboCore | 已接入 | 角色档案 `character.rested-xp`：主表默认显示，悬停默认不显示。1.23.0／0.13.0／0.12.0 起，离线值不再加「上次」；未满级、未关闭经验且在休息的角色显示 Zzz 图标（`Rested:IsRestingDescriptor`，当前角色用实时 `IsResting`）。档案字段的 `GetIcon` 可返回 `{ file, coords }`。`RestedXPSpec` 110 项通过，实机待验 | 2026-12-05 |
| YiboLegacy | 不适用（目前） | 未消费双倍经验；Core 自行读取原生精神抖擞节点，不读取 Legacy 数据 | 2026-12-04 |
| 其余插件 | 待评估 | 没有真实需求，不接入 | 2026-12-04 |

- 2026-12-04 补充（Core 1.20.0 / 0.10.0 / 0.9.0，未发布）：修复离线角色不显示双倍经验的问题。无限服在下线过程中读到空经验条（`xpMax = 0`），覆盖了下线前的正确快照。现在这类不可能的读数会被忽略，只记录下线时间。`RestedXPSpec` 增加多角色加切换当前角色的回归，共 80 项。

- 2026-12-05 Core Forever `0.13.3` 的角色档案接入 `rested-xp:2`。`EstimateOffline` 使用无限服规则在读时计算，`Describe` 仍返回记录值；主表及已启用的悬停字段复用估算。`RestedXPSpec` 128 项通过。本机无限服存档离线回放中 9 个离线角色均可估算，其中 3 个记录值为 `0%` 的角色出现非零估算。天赋各阶与实际重登数值对照待实机。新增的中英文显示资源沿用 CAP-009。[方案与契约](Core-双倍经验-三阶段方案.md)
- 2026-12-05 Core Forever `0.13.4` 将估算统一显示为普通百分比，提示保留估算标签。`RestedXPSpec` 133 项通过，覆盖重登读取实际值、双倍经验变化、下线取最新实值及下一段离线估算。能力版本继续为 `rested-xp:2`，中英文资源沿用 CAP-009。[显示与验证记录](Core-双倍经验-三阶段方案.md#5-显示角色档案字段-characterrested-xp)
- 2026-12-06 Core Forever `0.14.0` 源码补记帐篷减益图标和剩余时间。三端的休息图标移到百分比右侧，角色档案和已启用的悬停列共用布局。无限服专用读取和事件保留在目标目录，继续使用原角色快照和 CAP-009 中英文提示。`RestedXPSpec` 159 项通过，覆盖在线减少、离线暂停和同类图标跨行对齐。三端构建预检通过。原生减益变化、重登和游戏内布局待实机。[显示与验证记录](Core-双倍经验-三阶段方案.md#5-显示角色档案字段-characterrested-xp)

## CAP-019 目标功能声明 `target-features:1`

- Core 已实现（Core Mists 1.20.0 / Forever 0.10.0 / Retail 0.9.0，API15 不变，未发布）：`Core.Target:Has`／`HasAll`／`GetFeatureState`／`GetFeatures`／`GetProfessionSlots`，均为只读。同批升级 `fields:2`，字段可声明 `requires`，不满足时不注册，`GetByConsumer` 也会再过滤。功能声明以 [各客户端版本功能清单](各客户端版本功能清单.md) 为唯一来源，接口见 [API 文档](API-v15-目标功能声明与插件可用性.md)。
- 由来：Forever 的 `Fields.lua` 是从 Mists 复制的，开启了考古（无限服没有考古）。现在由目标功能声明和字段 `requires` 取代按目标复制的字段白名单，专业 ID 移入各目标目录，由 `Tools/Check-TargetFeatures.py` 检查。

| 插件 | 状态 | 范围与验证 | 最近审查 |
|---|---|---|---|
| YiboCore | 已接入 | 角色档案全部字段：装等、双倍经验、副专业（含 Forever 动态副专业列）；`_NonRelease/TargetFeatures/Spec.lua` 491 项，按三个目标的真实清单检查。实机待验 | 2026-12-04 |
| YiboCrafting | 待评估 | Forever 专业判断仍由业务插件自己负责；下次修改专业展示时评估是否改用 `Core.Target` | 2026-12-04 |
| YiboRoster | 部分接入 | Forever 0.1.1 用 `Target:GetProfessionSlots().primary` 决定主专业格数（传给引擎 `professionSlots`）；启动检查 `target-features:1`。实机待验 | 2026-12-09 |
| YiboTransmog | 部分接入 | Forever、Mists 与 Retail 共用启动契约。均在写库前检查 Core 就绪、API15、`target-features:1` 和 `Target:Has("transmog")`；0.3.0／0.2.0／0.2.0 起另查 `settings-workbench:2`。注册入口复用账号页面、角色、清理和语言能力。三端启动测试离线通过；Mists 源码联接首版获用户实机确认；Forever 0.2.1／Mists 0.1.1 职业统计 2026-12-25 用户确认实机通过（含旧包覆盖与完整退出恢复）；物品提示工作树待实机 | 2026-12-25 |
| YiboVault | 部分接入 | 双端物品提示检查 `target-features:1` 并用 `GetFeatureState("realm-name")` 区分无服务器与有服务器目标；TooltipRoster 登录、过滤及缺能力停止离线通过，实机待验 | 2026-12-29 |
| 其余插件 | 待评估 | 目前没有真实需求 | 2026-12-04 |

## CAP-020 业务插件可用性门控 `addon-availability:1`

- Core 已实现（同上版本）：`Core.Addons:IsSupported`／`IsConnected`／`IsAvailable`／`IsInstalled`／`MayHoldData`／`DeclareFeature`／`IsFeatureAvailable`，并在契约注册或注销时触发 `ADDON_AVAILABILITY_CHANGED`。同批 `business-item-actions:4` 新增 `IsAvailable()`。通用规则已写入 AGENTS.md「业务插件存在性与目标功能门控」。
- Core 内已接入：物品 `+` 按钮、添加手势、提示中的手势行、已添加标记；设置 › 窗口 ›「添加到行动中心」；帮助页卡片和说明；删除角色缓存确认中的「插件未加载」行。「关于」页的插件目录是明确例外。

| 插件 | 状态 | 范围与验证 | 最近审查 |
|---|---|---|---|
| YiboCore | 已接入 | `AddonAvailabilitySpec` 73 项，覆盖三个目标的无提供方、晚注册、注销和版本不兼容。实机待验 | 2026-12-04 |
| YiboCrafting | 待修复 | `Mists/GoalTargets.lua` 自己添加的「…添加到行动中心」提示没有检查 `BusinessItemActions:IsAvailable()`；下次修改该界面时迁移 | 2026-12-04 |
| YiboCurrency | 待修复 | `Common/AccountPage.lua`、`Common/Settings.lua` 中的 `UI.GOAL_HINT` 提示，同上 | 2026-12-04 |
| YiboMail | 部分接入 | `AccountPage.lua` 的提示只在 `GoalTargets.ref` 存在时显示，但 ref 只代表 Mail 自己的提供方已注册，不代表行动中心可用；待迁移 | 2026-12-04 |
| YiboVault | 部分接入 | `StoragePage.lua`、`Forever/AccountPage.lua` 的情况同 Mail | 2026-12-04 |
| YiboTaskHub | 不适用 | 自己就是行动中心提供方 | 2026-12-04 |
| 其余插件 | 待评估 | 未发现插件自己写的行动中心提示 | 2026-12-04 |

## CAP-021 统一角色排序解析 `character-order:1`

- Core 已实现（Core Mists 1.21.0 / Forever 0.11.0 / Retail 0.10.0，API15 不变，schema 12，未发布）：`Core.CharacterOrder` 是唯一的排序解析接口（`Resolve`／`Apply`／`ApplySystem`／`SetSystem`／`SetPage`／`FollowSystem`／`ResetAllPages`／`ListOverrides`），写入后触发 `CHARACTER_ORDER_CHANGED`（`"*"` 或页面 ID）。`pinCurrent` 只属于系统排序。原 `AccountView` 排序接口保留并委托解析器。[接口](API-v15-统一角色排序.md)、[实施记录](Core-统一角色排序实施计划.md#16-2026-12-03-统一解析器-character-order1)
- 由来：批次 B 分析发现 Core 页面标题栏会悄悄改系统排序、独立排序冻结系统置顶、残缺记录被系统值补齐等问题（R1–R7）。排序是 Core 的公共账号视图能力，业务插件只消费结果。

| 插件 | 状态 | 范围与验证 | 最近审查 |
|---|---|---|---|
| YiboCore | 已接入 | `BuildContext`、标题栏、设置工作台、角色档案（不再二次排序）；`CharacterOrderSpec` 2154 项、`SortSettingsSpec` 87 项。实机待验 | 2026-12-04 |
| YiboMail | 已接入 | 收件人角色列表用 `ApplySystem`（用户决定：使用系统排序），只在 `"*"` 通知时失效候选缓存；`Lifecycle` 检查 `character-order:1`。`InboxReleaseSpec`、`WorkspaceSpec`、`RecipientsSpec` 通过，`CharacterOrderSpec` 覆盖收件人顺序。实机待验 | 2026-12-04 |
| YiboVault | 已接入 | 双端 `Common/TooltipScope.lua` 用 `CharacterOrder:Apply(visible, "vault-items")`，启动检查 `character-order:1`，有序角色 ID 参与缓存键。CharacterOrderSpec 2157 项及 TooltipRoster 离线通过，实机待验 | 2026-12-29 |
| 其余插件 | 不适用（目前） | 只按 `context.characters` 的顺序渲染，不自行读取排序 | 2026-12-04 |

## CAP-023 悬浮显示 `floating-display:1`

- 2026-12-27：`floating-display:2` 可选 `STRUCTURED_TOOLTIP`，见[动态框契约](Core-悬浮显示设计方案.md)。TaskHub（Mists／Forever）接入其他角色分组及制造明细；Crafting 在 `action.opportunities` v1 附带可选 `feedSummary`（成品数量）、`feedTitle`（无角色前缀的任务）、`feedDetail`（材料与持有者 ID 行）。旧接口保留 `title`／`detail`。`HubFeedSpec`、`OpportunitiesSpec` 及 Core 三端 `FloatingFramesSpec` 离线通过，MoP 实机待验。

- 2026-12-18 MoP 实测反馈后（Core 工作树，未发布，离线通过，实机待验）：
  - 动态框 0 行时被整框隐藏（`LayoutFeed` 无行返回 false，`RefreshFrame` 据此 Hide）；改为始终显示标题加「暂无可做的事」。侧边 `defaultAnchor` 距边由 24 改为 120，避开竖排动作条，帧层级提高到 20。TaskHub 无需改动，`HubFeedSpec` 照常通过。
  - 编辑摆放提前交付设计方案 6.3、6.4 的框间磁吸、跨框拖动、拖出新建框、整框合并（停留 0.3 秒），全部可撤销，「完成」时删除被拖空的框；对齐网格仍未实现。
  - 项目行始终显示范围（指定角色名／「当前」／「账号」，「从不」时保留原生色块），Alt 明细和设置项目列表同步。
  - 快捷编辑入口：Alt 锁按钮、收缩图标右键菜单、`/yco float edit`。Core 入口右键无菜单、Core 无 Bindings.xml，这两项未做。
  - 设置「添加项目」改为每个 `display.readings` 来源一个页签。
  - 第三轮反馈（外观不好找、行动中心图标不能改）：设置拆为「悬浮框 · 内容」与「悬浮框 · 外观」两页；外观页选「全局默认」或任一框后直接列出全部外观和显示条件，继承项变灰可改、覆盖项带「重置」。收缩图标可选图（IconPicker／图标 ID／自动），尺寸滑条实时预览。动态框自动图标改为 `Describe` 图标优先（行动中心＝`YiboTaskHubIcon`），插件图标不裁边。新增 `floating-settings:1`：`Core.FloatingSettings:BuildAppearanceEditor`／`OpenAppearance`，`FF:OpenAppearanceSettings`／`ResolveCollapsedIcon`；收缩右键菜单加「外观…」。YiboTaskHub「中枢外观」复用该组件（单一保存值）。`SettingsFloatingAppearanceSpec`、`SettingsFloatingSpec`、`FloatingCollapseSpec`、TaskHub `HubPanelSpec` 离线通过，实机待验。
  - 第二轮反馈：按住 Alt（战斗外）直接拖动框体、行或收缩小图形即可移动，复用 `FloatingLayout` 的拖动、吸附与九宫格锚点保存，不进撤销栈、不合并、不调行序，动态框同样适用；收缩尺寸放宽到 16–64 px（角标字号、偏移、错误点等比缩放），设置改为滑条并实时预览；新增公开 `FloatingFrames:SetAppearance(frameID, key, value)`／`GetAppearance(frameID, key)`（[接口 §1.1](API-v16-悬浮显示与统一项目菜单.md)），TaskHub「中枢图标大小」经此写中枢动态框的 `collapseSize`，与 Core 设置共用一个保存值。FloatingLayoutSpec／FloatingCollapseSpec／FloatingFramesSpec／SettingsFloatingSpec、TaskHub HubPanelSpec 离线通过。

- Core 已实现（Core Mists 1.27.0 / Forever 0.17.0 / Retail 0.14.0，API16，schema 13，工作树，未发布）：`Core.FloatingReadings` 消费 `display.readings` v1，`Core.FloatingFeeds` 消费 `display.feeds` v1，悬浮框运行时为 `UI/FloatingFrames.lua`。统一项目菜单（CAP-008 v5）的「固定到屏幕」操作写入 PinRef，支持框勾选、加入／移除、新建悬浮框、上限提示，以及当前角色「指定／跟随当前角色」选择。[接口](API-v16-悬浮显示与统一项目菜单.md)、[设计 §3](Core-悬浮显示设计方案.md#3-数据契约)
- 业务插件要支持固定，需要注册 `display.readings` v1，并在 Bind 中提供 `payloads.pin`；检查 API16、`floating-display:1` 与 `business-item-actions:5`。

| 插件 | 状态 | 范围与验证 | 最近审查 |
|---|---|---|---|
| YiboBuilds | 部分接入 | Mists／Forever API16，`display.readings` 1.1 自动与固定属性、可选 FrameTemplate；StatMonitorSpec 双语点击与天赋切换离线通过，实机待验 | 2026-12-27 |
| YiboCore | 已接入 | 消费方、悬浮框与菜单固定操作；点击时复核固定引用。Floating* 专项与 `ItemActionsMenuSpec` 离线通过。实机待验 | 2026-12-28 |
| YiboCrafting | 部分接入 | Mists／Forever API16，`business-item-actions:5`、`floating-display:1`；`YiboCrafting:readings` 1.0 支持配方详情及原生列表按行固定学习状态。`Tests/RecipeActions.lua` 双端通过，实机待验 | 2026-12-28 |
| YiboTaskHub | 部分接入（代码完成，离线通过，实机待验） | 1.0.0 Mists／Forever 工作树：提供 `display.feeds` v1 来源 `YiboTaskHub:hub`（中枢框；Describe／GetRows／Activate），需求经 Needs 的 `action.demands` 提供；首次注册经公开 `FloatingFrames:Collapse` 默认收缩（Core 没有创建时指定初始状态的选项，见后续）；设置「中枢图标大小」（16–64 px）经公开 `FloatingFrames:SetAppearance` 写中枢框 `collapseSize`。HubFeedSpec、HubPanelSpec 离线通过 | 2026-12-18 |
| YiboCurrency | 部分接入（代码完成，离线通过，实机待验） | Mists 1.1.8／Forever 0.2.5；provider `YiboCurrency:readings`，item 类型 currency／money（`"gold"`）／item，角色与账号范围；账号合计使用账号页同一角色集合，部分未记录时状态 ok、弱化并加明细行，Forever 原生货币无账号读数；容量或周上限 ≥ 90% 标 attention（只有 MoP 有上限数据）。账号页角色格与合计格提供 `payloads.pin`，货币名称格与悬停预览不绑定。固定功能要求 API16＋`floating-display:1`＋`business-item-actions:5`，插件总体最低仍为 API13。`DisplayReadingsSpec` 181 项。[记录](../../YiboCurrency/Docs/悬浮显示读数来源-实施与验收.md) | 2026-12-17 |
| YiboMail | 部分接入（代码完成，离线通过，实机待验） | Mists 1.8.0-api1／Forever 0.7.0-api1；provider `YiboMail:readings`，item 类型 unread（待收取：有附件或非货到付款金币）／expiry（最早过期，readyAt 倒计时，3 天内 attention，过期后显示「已过期」）／newMail，角色与账号范围；关闭邮箱后的成功快照按正常加记录时间显示。角色行保留行动中心意图并加固定，过期格与提醒格新增仅固定的绑定。固定功能要求同上，插件总体最低仍为 API15。`DisplayReadingsSpec` 172 项；`InboxReleaseSpec` 启动提示数按新增升级提示调整。[记录](../../YiboMail/Docs/悬浮显示读数接入-2026-12-17.md) | 2026-12-17 |
| YiboReputation | 部分接入（代码完成，离线通过，实机待验） | Mists 1.11.0／Forever 0.5.0；provider `YiboReputation:readings`，item 类型 reputation，角色范围；Forever 账号通用声望另有账号范围。读数为当前等级内进度，text 为等级名；未满级且进度 ≥ 95% 标 attention；冷淡及以下为 bad。矩阵单元格（两端）提供 `payloads.pin`；Forever 此前无单元格绑定，新增仅固定的绑定。固定功能要求同上，插件总体最低仍为 API14。`DisplayReadingsSpec` 91 项。[记录](../../YiboReputation/Docs/悬浮显示读数-实施与验收.md) | 2026-12-17 |
| 其余插件 | 待评估 | 按[设计方案第 10 节台账](Core-悬浮显示设计方案.md#10-业务来源接入台账)逐个接入 | 2026-12-17 |

## CAP-024 NPC 位置服务 `npc-locations:1`

- Core 已实现（Core Mists 1.27.0 / Forever 0.17.0 / Retail 0.14.0，API16，schema 13，工作树，未发布）：`Core.NPCLocations` 在 `MERCHANT_SHOW`／`TRAINER_SHOW`／`BANKFRAME_OPENED`／`TAXIMAP_OPENED`／`GOSSIP_SHOW` 时自采生物 NPC 的位置，保存到账号级 `npcLocations.byNPC`（近点替换、远点追加、每个 NPC 最多 5 点、写入合并到下一帧）。Core 在 `CORE_READY` 后以 owner `YiboCore` 注册服务 `npc.locations` v1（`Get`／`FindOnMap`／`GetRevision`），提交后 `NotifyChanged` 发出 `{ npcIDs, uiMapIDs }`。`RegisterStaticGroup` 提供按 uiMapID 按需加载的静态数据接口，自采优先，本版不附带静态表。原生读取经目标 `Client` 绑定的 `ReadInteractionNPC`。[接口](API-v16-NPC位置服务.md)
- 由来：行动中心「此处」提醒、Crafting 图纸商人、Reputation 声望商人和 NPCInteract 都需要 NPC 位置，属于与业务无关的中性事实，见 [悬浮显示设计方案 3.9](Core-悬浮显示设计方案.md#39-npc-位置服务-npclocations-v1)。
- 同批 schema 13 创建 `settings.floatingDisplay`（悬浮显示，CAP-023 后续接入）与 `npcLocations`，已有表不覆盖，加载时做类型归一化。
- 「清除自采 NPC 位置」按钮放在「悬浮显示」设置页底部的「数据」区，见 [API 文档](API-v16-NPC位置服务.md)。
- 2026-12-17 Forever 1.60.1 实机接口取证（用户手动命令，非探针，未加载新 Core）：闪金镇旅店门口 `C_Map.GetBestMapForUnit("player")` 返回 1429，`GetPlayerMapPosition(...):GetXY()` 返回 0～1 坐标；打开商人杰萨拉·考迪尔时 `UnitGUID("npc")` 为 `Creature-0-16071-0-14109375-1318-…`，`UnitName` 正常；暴风城监狱副本内地图与坐标均为 nil。结论：Forever 地图与 NPC 接口可用，副本内不记录（与 Core 的空值保护一致）。该 GUID 已加入 `NPCLocationsSpec`（219 项）。新 Core 在 Forever 的实际自采仍待实机。

| 插件 | 状态 | 范围与验证 | 最近审查 |
|---|---|---|---|
| YiboCore | 已接入 | 自采、存档迁移与服务注册；`NPCLocationsSpec` 三端真实清单 216 项离线通过。实机待验 | 2026-12-17 |
| YiboTaskHub | 部分接入（离线通过，实机待验） | 1.0：中枢左键标点时对没有坐标的 NPC 用 `Get` 查位置 | 2026-12-18 |
| YiboCrafting | 部分接入（离线通过，实机待验） | Mists 1.5.0／Forever 0.5.0：机会来源「本区商人在卖未学图纸」使用 `FindOnMap`／`Get`／`GetRevision` 与变化通知；`npc-locations:1` 为可选依赖，缺少时只提示「本区有商人」。`Tests/OpportunitiesSpec.lua` 59 项 | 2026-12-18 |
| YiboReputation | 待评估 | 声望商人位置，后续需求出现时评估 | 2026-12-17 |
| YiboNPCInteract | 待评估 | NPC 记录，后续触及时评估 | 2026-12-17 |
| 其余插件 | 待评估 | 目前没有真实需求 | 2026-12-17 |

2026-12-17 YiboMounts Mists 1.1.0／Forever 0.3.0 工作树：触及设置入口、语言和物品名称，接入 API15、localization:1、settings-entry:4、builtin-entry-bar:1、item-resolver:1；设置入口默认关闭，物品名称使用 ItemResolver。离线验证及实机状态见 [方案](../../YiboMounts/Docs/双端提示统一方案.md)，实机待验，接入状态暂记部分接入。

2026-12-17 YiboMounts 接入补记：使用已有 `addon-availability:1` 检查目标支持，Core Forever 0.16.7 补录目标元数据；真实 Core 注册离线回放通过，无限服实机待复测。详见 [排查记录](../../YiboMounts/Docs/双端提示统一方案.md#2026-12-17-无限服悬停缺失排查)。

2026-12-18 目录补正：`Data/AddonCatalog.lua` 的 YiboMounts `supportedTargets` 补上 `Forever = true`，与 Forever 目标元数据和 `YiboMounts_Forever.toc` 一致；此前 Forever 帮助页有坐骑卡片、关于页却不列出该插件。`_NonRelease/CoreEnglishLayout` 两个过期 spec 同步更新：导航顺序改为按目录推导侧边栏发现条目（91cd6f1 之后的行为），帮助页卡片数改按目标元数据中带 `operation` 的条目计算。全部 Core spec 通过。
