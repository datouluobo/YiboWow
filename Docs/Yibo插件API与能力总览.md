# Yibo 插件 API 与能力总览

2026-12-27 · [DEV-039](DEV-039-业务能力声明与发现.md) 阶段二评审基线 `d40005d34bdf2d82fd8b4dd6e16e8bf3ce31b443`。第三阶段离线证据与两项差异复验见专项文末，未改变静态基线。这是开发索引，不随包加载。下文「提供」指目标清单加载、启动路径存在且满足条件时尝试注册，不表示本机已注册、角色已有数据或渠道已发布。方法和门槛以该提交的定义与调用点为准；DEV-009 配方需求与固定读数按 `7354007` 补充。

## 1. 从业务问题反查

M = Mists，F = Forever，R = Retail（源码 `_Mainline.toc`）。短名均加 `Yibo`；文件相对对应插件，省略 `.lua`。MF 表示两端均有路径，不承诺内容相同。箭头从所有者指向消费方。版本是**契约**版本，`≥1.x` 限同一主版本；只传 `major=1` 等价于最低 1.0，不保证每个次版本有相同字段。

| 想做什么 | 从哪里开始 | 谁已经在用 |
|---|---|---|
| 附件箱显示配方学习状态 | Mail MF → Crafting MF，Core `events:1` 同步 [MAIL_ITEM_CELL_CHANGED_V1](系列物品状态角标规则.md#附件箱配方角标) | Crafting 订阅并通知 Mail 重放当前绑定；释放即失效，缺任一侧仅无此标，不是 Contracts 查询 |
| 配方物品同时看学习与制成品外观 | Crafting MF → Transmog MF，API15 `events:1` [RECIPE_PRODUCT_*_V1](DEV-040-配方物品双状态.md) | Transmog 订阅当前格子和悬停，晚注册请求重放；释放即失效，缺插件、未知或版本不匹配不补收藏 |
| 棕马查声望、暴风城反查坐骑 | `reputation.threshold`、`mounts.reputation` | Mounts、Reputation F |
| 查谁能做装备提升、跳到配方 | `crafting.recipes` | Builds MF |
| 看材料缺口、物品代币、拍卖到期 | `vault.items` | Crafting、Currency、Mail MF，方法门槛各异 |
| 区分收件箱、在途物品和金币 | `mail.items` | Vault MF |
| 判断成品持有或其他业务目标 | `action.targets` | TaskHub MF；Crafting MF 指定 Vault |
| 把一次选择变成需求、检查重复 | `action.demands` | Core 菜单与绑定、Crafting MF 配方入口，实际服务 MF |
| 汇集当前能做的事、查附近商人 | `action.opportunities`、`npc.locations` | TaskHub、Crafting MF |
| 查团本本周证据、反查追踪需求 | `boss.raid-evidence`、`task.boss-targets` | Legendary、AltoBoss M |
| 显示配方学习等读数、行动列表、档案金币 | `display.readings`、`display.feeds`、`character-archive.fields` | Core MFR，业务来源限 MF |
| 查旧刷取目录、旧待办投影 | `boss.target-catalog`、`action.todo` | 本基线未见正式消费，不能当成当前 TaskHub 输入 |

**先分三层。** [Registry](../YiboCore/Runtime/Registry.lua) 登记身份与最低 API；[Contracts](../YiboCore/Runtime/Contracts.lua) 要求 owner 和 caller 已登记，单服务 `Resolve`，多来源 `List`，用返回描述 `Call`。最后按业务结果判断具体角色、范围、覆盖、采样与有效期。缺服务、调用失败、未采集、陈旧、部分覆盖、已知空和已知零分别处理；不要从无行推断没有。角色用 Core ID，存档与重置解释归来源。下列服务与来源合计 **10 个 service 名、6 个 provider 名**，不是登录成功数。

## 2. 单服务：提供版本 → 调用最低版本

### 收藏与声望（DEV-025 / DEV-041，2026-12-31 Forever 工作树）

- `reputation.threshold` 1.0，Reputation API14 `Forever/MountRewards` → Mounts API15 `Forever/GuideLinks` ≥1.0，Read 当前角色最新 observed 普通声望与距崇拜点数。
- `mounts.reputation` 1.0，Mounts → Reputation ≥1.0，Lookup / Open。仅阵营 72 与目录 6 的待验路径，返回 Forever 本机账号合并收藏三态（匹配身份的已收优先，对立方未收证据限 24 小时，缺证据未知），不保证可买。两者均可选 `business-services:1`、`events:1`，缺失、过期或版本不合撤回，晚注册刷新。见[契约与证据](../YiboMounts/Docs/无限服全量坐骑图鉴与联动方案.md)。

### 装备、制造与商人

- MF `crafting.recipes` 1.0 `YiboCrafting:recipes` → Builds ≥1.0。Crafting `Bootstrap:88`／`Forever/Bootstrap:46` 传入各端目录和学习判断，[Common/RecipeService](../YiboCrafting/Common/RecipeService.lua) 建立产物索引。`LookupProducts` 批量传 itemIDs、characterIDs，按有效角色、专业档案和学习记录返回配方与制作者；制造页关闭也会返回空。不是完整配方普查。`OpenRecipe` 还要 professionID、recipeID 和指定角色，重新查验，战斗或不可用拒绝。Builds `CoreIntegration:93`／`Forever/Bootstrap:52` → [Common/CraftingLinks](../YiboBuilds/Common/CraftingLinks.lua) 要求 services 1、可见角色与事件接口；按可见角色批查，缺失则省略联动，点击重新发现。学习状态变更通知，注册、注销、变化触发页面更新；没有独立实时有效期保证。
- MFR `npc.locations` 1.0 `YiboCore:npc-locations` → Crafting MF ≥1.0，另查 `npc-locations:1`。Core `Runtime/NPCLocations:298–322` 就绪后注册；`Get` 按 NPC 和可选地图、`FindOnMap` 按地图、`GetRevision` 取修订。静态组和交互观察随位置变化通知，不证明 NPC 此刻在场。Crafting `Common/Opportunities:325–400,655–671` 可省坐标，不补造位置；M 观察商人，F 使用商人目录。仅见订阅契约变化，晚注册后的即时重算留待回放。

### 库存与邮件

MF `vault.items` 1.3 `YiboVault:inventory`：Vault `Common/CoreIntegration:71–75` → [Items:412](../YiboVault/Items.lua)。公开方法是 `HasCapability / Query / GetPersonalCounts / GetAuctionTimings`；模块内其他函数不自动公开。按角色集、来源和覆盖判断；区分观察与历史，`transitRecords` 不计入持有。反向消费如下：

| 调用方与证据 | 最低门槛、请求与降级 |
|---|---|
| Currency M `VaultIntegration:7–80` | ≥1.0，再查 `items.personal-counts:1` 或 `items.query:1`；个人数量和明细分别取，缺少增强时不把随身观察扩成完整库存 |
| Currency F `Forever/CustomItems:25–43` | ≥1.1，services 1、`items.query/state` 各 1，按支持的 `source.equipment/bank` 查指定角色，允许历史；缺能力省对应明细 |
| Crafting MF [Common/MaterialPlan](../YiboCrafting/Common/MaterialPlan.lua) | ≥1.1，`items.query`、`source.bags`、`source.bank` 各 1；逐物品跨角色 Query，允许历史，分开 `observed/stale`，看背包 `scanStatus`；缺服务与查询失败分开。**解析门槛不是 1.3**，低次版缺覆盖字段的表现待回放 |
| Mail MF `Common/Opportunities:336`、`Common/Expiry:222` | 寄给有需求角色的建议用 ≥1.1 `GetPersonalCounts`；到期提示用 ≥1.2 `GetAuctionTimings` 按角色集取，服务器时钟不可用会失败。缺数据不据此建议或推算到期 |

MF `mail.items` `YiboMail:inbox` → Vault。Mail `Common/Lifecycle:86` → [Items:259–272](../YiboMail/Items.lua)：基础 1.0，开启 transfers 为 1.1，再有 Expiry 为 1.2；两端 `Namespace`／`Forever/Target` 开 transfers 且 TOC 加载 `Common/Expiry`，预期均为 **1.2**，三档不是三个服务。Vault `MailProvider`／`Forever/MailProvider` ≥1.0 `GetRevision/GetState/GetByCharacter` 按角色检查来源、状态、修订与覆盖；≥1.1 `GetTransfers`，`Items:26` ≥1.2 `GetTransitMoney` 按范围。收件与在途分开失效。M 有自有邮箱扫描路径；F 连接失败返回 false、快照可为 nil，不能据 M 推定 F 自动补扫。双向查询分属不同问题，不把在途再次计入库存。参阅[物品契约](YiboVault-Mail-API-v1-契约.md)。

### 需求与首领

- MF `action.demands` 1.1 `YiboTaskHub:demands` → Core MFR `UI/BusinessItemActions:137–182`、`UI/ItemActionsMenu:467–478`。≥1.0 `Add/Configure/Locate/Lookup`，≥1.1 `LookupItems` 批查；`Update/Query` 也定义，未见外部调用。`Common/Lifecycle:54` → [Common/Needs](../YiboTaskHub/Common/Needs.lua) 保存角色或账号意图，按来源和规范身份判重，变更带 revision，重开传 restart；Core `Runtime/Addons` 的 `action-center` 门控只查主版，不能替代批查门槛。无服务则无对应操作。R 没有 TaskHub 来源。
- MF [Crafting/Common/RecipeActions](../YiboCrafting/Common/RecipeActions.lua) 也消费 `action.demands` ≥1.0（API16、A5、`business-providers:1`，需自身目标来源）。详情按所选角色和次数、原生窗口按当前角色 1 次提交已学配方；`Lookup` 查重，已有则 `Locate`，否则 `Add`、必要时 `Configure`。服务不可用时禁用添加。
- M `task.boss-targets` 1.0 `YiboTaskHub:boss-targets` → AltoBoss ≥1.0。TaskHub `Mists/Bootstrap` 将 `Mists/BossTargets` 纳入 modules，按角色集 Query 过滤 `YiboAltoBoss:targets` 需求，变更发 sourceEpoch/revision。AltoBoss `Mists/PlannedTargets:31–38` 消费计划，不是击杀证据；缺失不能确认追踪集合。
- M `boss.raid-evidence` 1.0 `YiboAltoBoss:raid-evidence` → Legendary ≥1.0。AltoBoss `Mists/CoreIntegration:321` → [PlannedTargets:270–332](../YiboAltoBoss/Mists/PlannedTargets.lua)，需 services/providers 1 等、前置目录与旧来源注册成功且有 RaidProgress；失败可 Shutdown。`Query({characterID, raids})` 按单角色批量查团本。[RaidProgress:38–105](../YiboAltoBoss/Mists/RaidProgress.lua) 判断周期、难度、首领与锁定，击杀证据或锁定受周界和各自有效期约束，缺记录为 unknown。Legendary `Bootstrap:220` → [Mists/Weekly:59–228](../YiboLegendary/Mists/Weekly.lua) 另查 services 1，DEV-032 反馈修复后接受有效 lockout 明确未击杀或 scan 证实同周完整枚举无该图锁定；空旧档、同图其他难度、已有锁定缺首领、过期、服务缺失不推可刷。可选 reason 见联动记录，完整性变化也按角色通知。按契约事件、角色变化和到期刷新，周机会不等于最终获得。见 [DEV-032](../YiboLegendary/Docs/传说之路开发与联动.md)。
- M `boss.target-catalog` 1.0 `YiboAltoBoss:target-catalog`：同一 PlannedTargets 先注册，`Query` 返回追踪目录，副本更新时失效；未见外部 Resolve，不能据此判断角色进度。

## 3. 多来源：按 providerID 反查

### `action.targets` → TaskHub MF ≥1.0、Crafting MF ≥1.0

ID 均为技术名加 `:targets`。各插件 `GoalTargets` 定义，表中注明目录；`GetEntry` 是页面入口信息，`Normalize` 规范意图，`Evaluate` 才是判断。TaskHub `Common/Needs:36–69,352–398,530–540` 按 ID 找来源，按来源分组评估并缓存；注册、注销、变化使对应来源失效。找不到原来源时保留原意图，不自动改投。A 表示 `business-item-actions` 的局部门槛，仍须满足 §4 启动条件。

| 来源 | 端、版本与定义 | 对象、范围与失效 |
|---|---|---|
| AltoBoss | M 1.2 `Mists/` A3；F 1.1 `Forever/` API16 A5 | M 角色副本、难度与首领，按周期和观察更新；F 限普通整本、一次、指定角色，不提供周证据服务 |
| Builds | MF 1.1 根目录／`Forever/`，M A1、F API16 A5 | 角色装备实际应用，M 宝石和附魔，F 当前装备附魔；装备快照变化重判，非背包持有 |
| Crafting | MF 1.2 `Common/`，M A2、F API16 A5 | 角色或候选角色，制作次数基线与成品持有分开，学习、制作和库存变化失效，见下 |
| Currency | MF 1.1 `Common/` A1 | 角色货币或金币阈值，按余额变化重算，非 known 不判达标 |
| Legendary | M 1.1 根目录 A1 | 角色传说目标，进度证据和周投影变化更新，最终获得与本周状态分开 |
| Mail | MF 1.1 根目录 A1 | 单角色查看邮箱，不要求取完附件；邮箱观察、提醒和覆盖变化重判 |
| Reputation | MF 1.1 `Common/` M A1、F API16 A5 | 角色阵营等级，按声望快照和采样时间；无可信等级为部分覆盖 |
| Todo | M 1.2 根目录 A1 | 角色周期活动、专业冷却和诺米，按活动快照与重置变化；F 无该注册 |
| Vault | MF 1.1 根目录 | 角色或固定账号角色集，选定容器与数量阈值；扫描、覆盖、陈旧影响判断 |

**制造持有的特殊语义。** [Crafting/Common/GoalTargets:171–223,282](../YiboCrafting/Common/GoalTargets.lua) 每批 List 后指定 `YiboVault:targets`，持有分支逐目标逐候选角色传单项 `Evaluate`，`storage=bags`、单人、一次；任一角色达标即完成，进度取最大值，不求和。无人达标且有人未知则不能确认，检查 freshness 和 validUntil。制作次数走本地计数。对此来源注册、注销和变更有监听。[Vault/GoalTargets:4,51–88](../YiboVault/GoalTargets.lua) 排除陈旧，M 核对袋位、F 依赖已枚举容器批次，覆盖不全返回 partial。Vault 自身 personal 可含背包、银行、装备和邮件；固定账号合计、在途、材料历史和此处背包判断均不可互换。

### `action.opportunities` 1.0 → TaskHub MF ≥1.0

技术名加 `:opportunities`。五家双端，均核对 API16 与 providers 1。TaskHub [Common/Opportunities:79–102,262,437,524–582](../YiboTaskHub/Common/Opportunities.lua) 先取 `GetInterestTypes/GetTriggers`，按兴趣、上下文与触发器 `Evaluate`，交互才 `Activate`。按来源和兴趣缓存，变更标脏、注销移除、过期与稍后提醒到点重建；不把无建议解释成需求已完成。见[行动中心方案](行动中心-重做方案.md)。

| 来源与定义 | 对象与变化边界 |
|---|---|
| Crafting `Common/Opportunities` | 商人未学配方、附近商人、可为需求制造；按商人、地图、学习与材料变化，位置和库存分别可缺 |
| Currency `Common/Opportunities` | 货币接近上限，依赖角色余额、上限与重置，变化按兴趣通知 |
| Mail `Common/Opportunities` | 到期、新邮件、在途到达、寄给需求角色；邮件变化、到期及 Vault 数量影响不同建议 |
| Vault `Common/Opportunities` | 持有人、银行、背包空间，按角色库存和场景；不代替正式目标评估 |
| Todo M `Opportunities`／F `Forever/Model:155–194` | M 当前日常、专业冷却、其他角色；F 自建计划 `:plans`，登录、重置和计划变更。相同来源 ID 不说明兴趣可跨端复用 |

### 展示与兼容来源

- `display.readings` 1.0 → Core `Runtime/FloatingReadings` ≥1.0。MF Currency、Mail、Reputation `Common/DisplayReadings` 各 `:readings`，API16、`floating-display:1`、A5。`Search/Describe/Validate/Read` 依来源支持，按引用批读角色或账号读数；余额、邮件到期、声望采样及来源变化失效，不能把失效引用显示成零。
- MF [Crafting/Common/RecipePins](../YiboCrafting/Common/RecipePins.lua) 注册 `YiboCrafting:readings`，`display.readings` 1.0 → Core 悬浮框 ≥1.0。API16、A5、`business-providers:1`、`floating-display:1`。仅从配方详情固定，`Search` 返回空列表；`Describe/Read` 按指定或当前角色批读最近观测的学习状态与时间，学习状态变化通知刷新。无记录为 `unrecorded`，无效引用为 `gone`／`unknown-ref`；缺悬浮能力不注册读数，不影响添加需求。
- MF Builds `Common/DisplayReadings` 注册 `YiboBuilds:readings`，`display.readings` 1.1 → Core 悬浮框（兼容 1.0；可选 `FrameTemplate` 提供跟随当前角色的有序引用，Mists 另给专精配置键与旧默认引用，缺失时隐藏模板）。API16、`floating-display:1`、`business-providers:1`，`Search/Describe/Read` 按角色批读自动槽或固定属性；当前事件合并更新，离线 stale，未知 unrecorded，缺能力只停监控。见[属性契约](../YiboBuilds/Docs/角色属性与悬浮监控.md)。
- `display.feeds` 1.0 → Core `Runtime/FloatingFeeds` ≥1.0。MF TaskHub `Common/HubFeed:432–445` `:hub`，`Describe/GetRows/Activate` 输出限行的行动中枢与点击操作；行随需求、机会和提醒快照变化，缺来源不再可操作。
- `character-archive.fields` 1.0 → Core `Runtime/ArchiveFields:23,72` ≥1.0。MF Currency `ArchiveProvider:28–34` `:archive-currency`，`GetFields/Read` 按角色集提供 `character.money`，带 revision、生成时间；角色采样和来源变化失效，非通用货币目录。
- `action.todo` 1.0 旧 `Query` 投影：M AltoBoss `Mists/PlannedTargets` `:planned-targets`；MF Mail `ActionTodo` `:inbox-collection`；M Todo `ActionContracts` 组装 `ActionTodo/ActionNomi/ActionActivities` 的 `:profession-cooldown/:nomi/:activities`（末项按模块存在）。随计划、邮箱或周期活动修订变化。未见正式 List 消费；不可因旧来源缺失推断无任务。

## 4. 加载覆盖与未开放项

逐行以 `Yibo名称/Yibo名称_<目标>.toc` 为证据起点。除注明可选外 TOC 要求 Core；API 数字是启动或接入检查，不替代更高的模块门槛与逐项能力检查。表中路径为定位入口，不表示每个初始化返回值均被上层检查。未开放表示加载链未见对外 Contracts 注册或查询，不否认 Core 页面、事件、数据域等其他集成。

| 插件 | 目标 | 启动/接入核查点与边界 |
|---|---|---|
| YiboAltoBoss | MF | API14 `Mists/CoreRequirements` → `CoreIntegration` → PlannedTargets；`Forever/Target` → Bootstrap；F 仅目标 |
| YiboAutoOpen | MF | `Bootstrap`、`CoreIntegration`；M 可选、F 要 API13。开包清单与执行队列内部使用，不是库存 |
| YiboBeastPaths | MR | 旧实现，可选 Core，`Common/OfflinePetRuntime`、各端 OfflinePetReader；路线与旧宠物观察未开放 |
| YiboBuilds | MF | API15 `Bootstrap` → CoreIntegration／`Forever/Bootstrap`，目标、配方联动、属性悬浮读数（API16）分开 |
| YiboCrafting | MF | API15 根目录／`Forever/Bootstrap`，目录注册与增强入口分开；未提供通用材料计划服务 |
| YiboCurrency | MF | API13 `CoreIntegration`／`Forever/Bootstrap`，档案、目标、读数、机会；余额规则归本插件 |
| YiboHunterPets | MFR | MR 可选 Core，`Paths/Transition`、`Stable/OfflinePetRuntime`；F API15 `Forever/Bootstrap` 图志。路线、宠物和技能状态未开放 |
| YiboLegacy | F | API15 `Forever/Bootstrap`、Data；传承挑战与探索分组未开放 |
| YiboLegendary | M | 默认 `YiboLegendary.toc` 实载，API14 `Bootstrap:217–220`，周证据是可选增强 |
| YiboMail | MF | API15 `Common/Lifecycle:86,129–132`，服务与旧待办、目标、读数、机会分别注册 |
| YiboMounts | MF | `Common/CoreIntegration` API15、各端 Bootstrap；F 另见 §2 声望样本，其余收藏与来源提示内部使用 |
| YiboNPCInteract | MF | API15 `Common/Bootstrap`、NPCPanel；交互、任务规则与拒绝操作未开放，不提供 NPC 位置服务 |
| YiboQuestBlocker | MF | 旧实现 API14 `Common/Bootstrap`、AccountPage；屏蔽与规则未开放 |
| YiboReputation | MF | API14 `Mists/CoreIntegration`／`Forever/Bootstrap`，目标与读数；F 另见 §2 声望差额，收益解释内部使用 |
| YiboRoster | F | API15 `Forever/Bootstrap`、PlanPage；方案与交接待办未开放 |
| YiboTaskHub | MF | API16 `Namespace`、`Common/Lifecycle:54–69`，services/providers 1、floating-display 1、A5，M 另有 BossTargets |
| YiboTodo | MF | M API14 `Namespace` → `CoreIntegration:108–113`；F API16 `Forever/Bootstrap:97` 仅机会 |
| YiboTransmog | MFR | API15 `Common/Namespace`、Common/Bootstrap 和目标 Bootstrap；MF 消费 Crafting 的 `RECIPE_PRODUCT_*_V1` 展示事件；外观索引、收藏状态未开放，展示钩子不是服务 |
| YiboUI | F | API16 `Bootstrap`、`Common/Lifecycle`；设置与外观适配未开放，Core 入口支持另看目录 |
| YiboVault | MF | API15 `Namespace`、`Common/CoreIntegration:71–75`，目标、库存、机会独立，邮件按目标适配 |
| YiboCore | MFR | `Bootstrap` API16；公共连接与角色事实，业务契约自身只提供上述 NPC 服务；不计业务插件 |

**查漏口径。** 根目录 20 个业务源码目录、38 个业务目标（M17/F18/R3），含两套旧实现；按改名产品合并为 18 条业务线、34 个产品目标。`YiboHunterPets/Transition` 的 BeastPaths MR 与 `YiboNPCInteract/Transition` 的 QuestBlocker MF 共四份嵌套 TOC 只载 `Bridge.lua`，不再计数，不与根目录旧实现混同。`YiboCore for MoP` 无根 TOC。排除 `_NonRelease`、包和历史副本。含 Core 的 61 份一级 TOC 中 20 份只载 TocHint，41 份实载；逐项解析非注释引用 M508/F414/R193，共 1115 次、680 个不同文件，本轮无 XML 入口。按加载集合交叉搜 `Contracts`、别名、契约名、`BUSINESS_CONTRACT_*`、定义构造与启动调用；Core `SettingsFloating/SettingsWorkbench` 监听事件不另算业务消费者。10 个业务目录有契约路径，另 10 个只有内部业务或一般 Core 集成。静态检索不能排除动态拼名、条件提前返回、依赖版本不满足或回调失败。

## 5. 维护与历史证据

变更时从 TOC 追到启动调用、定义、反向调用、变化和注销；同步修改问题入口、对应契约和覆盖行，新增目标重算分母。契约 ID、方法版本、来源和失败边界写本页；性能与决策只写专项；接入验收见[公共能力迁移台账](../YiboCore/Docs/Core-公共能力迁移台账.md)，发布另查渠道。公开连接参考 [API v9](../YiboCore/Docs/API-v9-业务服务与刷新.md)、[v11](../YiboCore/Docs/API-v11-跨业务Provider.md)、[v15](../YiboCore/Docs/API-v15-目标功能声明与插件可用性.md)、[v16](../YiboCore/Docs/API-v16-悬浮显示与统一项目菜单.md)。

旧表及 10–12 月补记保留在 `git show 23e0204:Docs/Yibo插件API与能力总览.md`。其中 Core API12/13、Mounts 可选依赖、TaskHub 仍读旧待办、Todo 机会仅 M、库存仅 Currency 消费均不作为本基线结论。历史依据另见[物品数据归属迁移](../YiboCurrency/Docs/货币数据归属迁移-实施与验收记录.md)、[主动添加验证](行动中心-主动添加实施与验证.md)、[邮件语义](行动中心-新邮件语义与角色显示复核.md)。
