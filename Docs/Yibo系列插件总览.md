# Yibo 系列插件总览

核对日期为 2026-12-03。按技术名查找插件用途、源码目标、Core 依赖、Slash 命令与详细说明。表中简称沿用技术名中的业务部分，实际插件列表标题及本地化以各目标 TOC 为准。

目标名称沿用仓库约定。MoP 为 `Mists`，无限服为 `Forever`，正式服为 `Retail`。下表的源码目标来自现有 TOC 和目标配置，功能范围与开发阶段可在各插件说明中查阅。版本、实机验收及已发布范围见[仓库当前状态总览](仓库当前状态总览.md)和[无限服适配与发布验收台账](无限服适配与发布验收台账.md)。

## 已有实现

| 技术名 | 简称 | 中文名称／用途 | 源码目标 | Core 依赖 | 主 Slash |
| --- | --- | --- | --- | --- | --- |
| [`YiboAltoBoss`](../YiboAltoBoss/README.md) | AltoBoss | MoP 首领追踪；无限服自定义 NPC 目标与副本进度 | Mists、Forever | 必需 | `/yab` |
| [`YiboAutoOpen`](../YiboAutoOpen/README.md) | AutoOpen | 自动开包 | Mists、Forever | Mists 可选，Forever 必需 | `/yao` |
| [`YiboBeastPaths`](../YiboBeastPaths/README.md) | BeastPaths | 隐兽寻踪旧版；猎宠图志 2.0.1 候选附同名存档交接目录 | Mists、Retail | 旧版可选 | 过渡别名 `/ybp` |
| [`YiboBuilds`](../YiboBuilds/README.md) | Builds | 角色构筑，查看装备与天赋快照 | Mists、Forever | 必需 | `/ybb` |
| [专注界面（`YiboUI`）](../YiboUI/README.md) | UI | 无界窗口配色、生命与资源双弧（开发版） | Mists、Forever | 必需 | 设置工作台 |
| [多角色总管（`YiboCore`）](../YiboCore/README.md) | Core | 角色目录、账号视图、统一设置、入口与公共能力 | Mists、Forever、Retail | 核心框架 | `/yco` |
| [`YiboCrafting`](../YiboCrafting/README.md) | Crafting | 专业制造，查阅角色专业和配方 | Mists、Forever | 必需 | `/ycr`（Forever） |
| [`YiboCurrency`](../YiboCurrency/README.md) | Currency | 货币管家，查看账号货币或金币快照 | Mists、Forever | 必需 | `/ycu` |
| [`YiboHunterPets`](../YiboHunterPets/README.md) | HunterPets | 猎宠图志／Hunter Pet Almanac；双端路线功能为隐兽寻踪／Hunter Pet Routes | Forever 1.0.2、Mists／Retail 2.0.1 候选 | Forever 必需，Mists／Retail 可选 | `/ypt` |
| [`YiboLegacy`](../YiboLegacy/产品讨论与开发方向.md) | Legacy | 传承助手，比较角色配点并查看账号挑战进度 | Forever | 必需 | `/ylc` |
| [`YiboLegendary`](../YiboLegendary/README.md) | Legendary | 传说之路，追踪 MoP 传说任务线 | Mists | 必需 | `/yle` |
| [`YiboMail`](../YiboMail/README.md) | Mail | 邮件助手，查看角色邮件并辅助收寄 | Mists、Forever | 必需 | `/yma` |
| [`YiboMounts`](../YiboMounts/README.md) | Mounts | 坐骑图鉴，查看来源与收藏信息 | Mists | 可选 | `/ymt` |
| [`YiboNPCInteract`](../YiboNPCInteract/README.md) | NPCInteract | NPC 交互与任务规则，承接 YiboQuestBlocker | Mists、Forever | 必需 | `/yni` |
| [`YiboQuestBlocker`](../YiboQuestBlocker/README.md) | QuestBlocker | 任务屏蔽，NPCInteract 改名前的插件 | Mists、Forever | 必需 | `/yqb` |
| [`YiboReputation`](../YiboReputation/README.md) | Reputation | 声望之路，跟踪角色声望 | Mists、Forever | 必需 | `/yrp` |
| [`YiboRoster`](../YiboRoster/产品讨论与开发方向.md) | Roster | 阵容规划，按条件生成多角色的职业、天赋方向与专业方案（Forever 0.1.0 代码完成，待实机，未发布） | Forever | 必需 | `/yrs` |
| [`YiboTaskHub`](../YiboTaskHub/README.md) | TaskHub | 行动中心，汇总业务插件提供的待办 | Mists | 必需 | `/yth` |
| [`YiboTodo`](../YiboTodo/README.md) | Todo | 账号待办，管理自定义和周期任务 | Mists | 必需 | `/ytd` |
| [`YiboVault`](../YiboVault/README.md) | Vault | 物品总览，查询角色库存与来源 | Mists、Forever | 必需 | `/yva` |

`YiboNPCInteract` 处于改名过渡期，并在过渡版本中兼容 `/yqb`。迁移范围和别名移除安排见[产品规划](YiboNPCInteract-产品规划.md)。

## 规划中的插件

| 技术名 | 简称 | 显示名与职责 | 计划目标 | 当前状态 | 预留 Slash |
| --- | --- | --- | --- | --- | --- |
| [`YiboAch`](后续开发任务清单.md#yiboach-成就助手) | Ach | [Yibo] 成就助手，追踪原生成就与跨角色进度 | Mists、Retail | **待开发** | `/yac` |
| [`YiboTransmog`](../YiboTransmog/产品讨论与开发方向.md) | Transmog | [Yibo] 幻化助手，浏览已收集外观及追踪目标 | Forever、Mists、Retail | Forever 0.2.0 已发布。Mists 0.1.0 源码联接通过首发实机验证。Retail 0.1.0 四页源码版经用户实测，已进入打包。见[正式服四页适配](../YiboTransmog/多版本幻化规则与分层设计.md#正式服四页适配) | `/ytm`（三目标共用） |

## 整合包与发布资料

[`YiboCore for MoP/`](../YiboCore%20for%20MoP/README.md) 是 MoP 和无限服整合包的资料与构建入口，目录名沿用历史名称。整合包组件按目标维护，各插件保留自己的技术名、版本与存档身份。目标清单和打包规则见[多版本目标与发行标识规范](多版本目标与发行标识规范.md)及[发布包约定](../发布包约定.md)。

## 独立探针命令

下列是已登记的历史命令。新分配或改名使用四个小写英文字母，首字母不限；与正式插件发生冲突时，探针先迁移。用途、目标、部署情况和样本见[非发布探针索引](非发布探针索引.md#现有可加载探针)。

| 探针或夹具技术名 | Slash 命令 |
| --- | --- |
| `!YiboCalendarTrace` | `/ycm` |
| `YiboAltoBossForeverProbe` | `/yaf` |
| `YiboBeastPathsForeverStableProbe` | `/stbl` |
| `YiboHunterPetForeverSkillProbe` | `/ypsk` |
| `YiboAltoBossProbe` | `/yip` |
| `YiboBeastPathsMistsPetProbe` | `/ymx` |
| `YiboBeastPathsPetProbe` | `/yhp` |
| `YiboBeastPathsRetailPetProbe` | `/yrx` |
| `YiboBuildsForeverProbe` | `/ybf` |
| `YiboCoreForeverR4` | `/yrf` |
| `YiboCoreMistsR4` | `/yrm` |
| `YiboCorePixelLineProbe` | `/ypx` |
| `YiboCoreRetailR4` | `/yrr` |
| `YiboCraftingStage0Probe` | `/yct` |
| `YiboCurrencyProbe` | `/ycp` |
| `YiboIconBrokerProbe` | `/yig` |
| `YiboLegacyForeverProbe` | `/ylg` |
| `YiboLegendaryProbe` | `/yep` |
| `YiboLocaleProbe` | `/ylp` |
| `YiboMailForeverFriendsProbe` | `/yff` |
| `YiboMailForeverProbe` | `/ymf` |
| `YiboMountsProbe` | `/ymp` |
| `YiboPerformanceProbe` | `/ypf` |
| `YiboUIProbe` | `/yuip` |
| `YiboProgressForeverProbe` | `/ypg` |
| `YiboQuestMigrationProbe` | `/ygm` |
| `YiboTodoProbe` | `/ytp` |
| `YiboTransmogForeverProbe` | `/ytf` |
| `YiboTransmogMistsProbe` | `/ytmm` |

## 维护说明

- 新增插件、目标或变更依赖时，同步更新本页和插件说明。实机、发行和渠道证据记入对应台账。
- 正式插件主 Slash 命令使用三个英文字母。分配或变更前先搜索全工作区的 `SLASH_*` 注册，再核对预留和探针命令。已实现的命令以源码注册为准。同一插件的不同目标可以复用主命令。
- 旧命令按 [AGENTS.md](../AGENTS.md) 的 Slash 约定处理。经批准的过渡别名记录在对应插件说明中。
