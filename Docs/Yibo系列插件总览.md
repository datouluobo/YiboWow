# Yibo 系列插件总览

现役 **19 款**（含 Core）。2026-12-29 按[发行配置](../Tools/ReleaseProfiles.psd1)的 Addons 条目、目标 TOC 和 Lua 注册核对。按插件计一次，按目标分别计：无限服 Forever 18、MoP Mists 16、正式服 Retail 3。Retail 源码清单后缀为 `_Mainline.toc`，单目标 Legendary 使用默认 TOC。

目标列表示有源码和发行配置。版本、实机与渠道证据查[仓库当前状态总览](仓库当前状态总览.md)，投入顺序查[产品战略与发展路线](YiboWow产品战略与发展路线.md)，模块分工查[系列总纲](Yibo系列总纲.md)。

## 已有实现

| 技术名 | 简称 | 中文名称／用途 | 源码目标 | Core 依赖 | 主 Slash |
| --- | --- | --- | --- | --- | --- |
| [`YiboAltoBoss`](../YiboAltoBoss/README.md) | AltoBoss | MoP 首领追踪；无限服自定义 NPC 目标与副本进度 | Forever、Mists | 必需 | `/yab` |
| [`YiboAutoOpen`](../YiboAutoOpen/README.md) | AutoOpen | 自动开包 | Forever、Mists | Mists 可选，Forever 必需 | `/yao` |
| [`YiboBuilds`](../YiboBuilds/README.md) | Builds | 角色构筑，查看装备与天赋快照 | Forever、Mists | 必需 | `/ybb` |
| [`YiboCore`](../YiboCore/README.md) | Core | 角色中枢，提供角色目录、账号视图、设置和入口 | Forever、Mists、Retail | 核心框架 | `/yco` |
| [`YiboCrafting`](../YiboCrafting/README.md) | Crafting | 专业制造，查阅角色专业和配方 | Forever、Mists | 必需 | `/ycr`（Forever） |
| [`YiboCurrency`](../YiboCurrency/README.md) | Currency | 货币总览，查看账号货币或金币快照 | Forever、Mists | 必需 | `/ycu` |
| [`YiboHunterPets`](../YiboHunterPets/README.md) | HunterPets | 猎宠图志，查阅猎宠资料；Mists／Retail 含隐兽寻踪路线 | Forever、Mists、Retail | Forever 必需，Mists／Retail 可选 | `/ypt` |
| [`YiboLegacy`](../YiboLegacy/产品讨论与开发方向.md) | Legacy | 传承助手，比较角色配点并查看账号挑战进度 | Forever | 必需 | `/ylc` |
| [`YiboLegendary`](../YiboLegendary/README.md) | Legendary | 传说之路，追踪 MoP 传说任务线 | Mists | 必需 | `/yle` |
| [`YiboMail`](../YiboMail/README.md) | Mail | 邮件助手，查看角色邮件并辅助收寄 | Forever、Mists | 必需 | `/yma` |
| [`YiboMounts`](../YiboMounts/README.md) | Mounts | 坐骑图鉴，查看来源与收藏信息 | Forever、Mists | 必需 | `/ymt` |
| [`YiboNPCInteract`](../YiboNPCInteract/README.md) | NPCInteract | NPC交互，管理交互与任务规则 | Forever、Mists | 必需 | `/yni` |
| [`YiboReputation`](../YiboReputation/README.md) | Reputation | 声望之路，跟踪角色声望 | Forever、Mists | 必需 | `/yrp` |
| [`YiboRoster`](../YiboRoster/产品讨论与开发方向.md) | Roster | 阵容规划，生成多角色职业、天赋与专业方案 | Forever | 必需 | `/yrs` |
| [`YiboTaskHub`](../YiboTaskHub/README.md) | TaskHub | 行动中心，汇总业务插件提供的待办 | Forever、Mists | 必需 | `/yth` |
| [`YiboTodo`](../YiboTodo/README.md) | Todo | 账号待办，管理自定义和周期任务 | Forever、Mists | 必需 | `/ytd` |
| [`YiboTransmog`](../YiboTransmog/产品讨论与开发方向.md) | Transmog | 幻化助手，浏览外观与追踪目标 | Forever、Mists、Retail | 必需 | `/ytm` |
| [`YiboUI`](../YiboUI/README.md) | UI | 统一界面配色、材质、边框和字体 | Forever | 必需 | 不注册 |
| [`YiboVault`](../YiboVault/README.md) | Vault | 物品总览，查询角色库存与来源 | Forever、Mists | 必需 | `/yva` |

## 历史名与迁移桥

- [YiboQuestBlocker](../YiboQuestBlocker/README.md)（任务屏蔽）由 YiboNPCInteract 承接。Forever／Mists 的旧名根来自 [Transition](../YiboNPCInteract/Transition/)，用于旧档迁移；过渡别名 /yqb 和退出条件见[产品规划](YiboNPCInteract-产品规划.md)。
- [YiboBeastPaths](../_NonRelease/_Archive/YiboBeastPaths/README.md)（隐兽寻踪）完整源码已冻结，由 YiboHunterPets 承接。Mists／Retail 包由 [Transition](../YiboHunterPets/Transition/) 附旧名根交接存档，保留 /ybp 和原 Core owner、页面及入口 ID；Forever 单根。2027-03-15 起再评估，见[过渡期规则](../AGENTS.md#隐兽寻踪归档与猎宠图志过渡期)。

## 规划中的插件

[YiboAch 成就助手](后续开发任务清单.md#yiboach-成就助手) 预留 /yac，候选目标和需求归开发清单。幻化助手已转入[已有实现](#已有实现)。

## 整合包与发布资料

[`YiboCore for MoP/`](../YiboCore%20for%20MoP/README.md) 是 MoP 和无限服整合包的资料与构建入口，目录名沿用历史名称。整合包组件按目标维护，各插件保留自己的技术名、版本与存档身份。目标清单和打包规则见[多版本目标与发行标识规范](多版本目标与发行标识规范.md)及[发布包约定](../发布包约定.md)。

## 独立探针命令

命令分配前查[现有探针](非发布探针索引.md#现有可加载探针)及该页归档记录。下表登记避让用的命令（含历史夹具），不代表仍在部署。新增或改名按[探针规范](非发布探针命名与组织规范.md)使用四个小写字母，冲突时探针先迁移。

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
| `YiboMailStage0Probe` | `/ymz` |
| `YiboMountsProbe` | `/ymp` |
| `YiboPerformanceProbe` | `/ypf` |
| `YiboProgressForeverProbe` | `/ypg` |
| `YiboQuestMigrationProbe` | `/ygm` |
| `YiboTodoProbe` | `/ytp` |
| `YiboTransmogForeverProbe` | `/ytf` |
| `YiboTransmogMistsProbe` | `/ytmm` |

## 维护说明

- 新增插件、目标或变更依赖时，同步更新本页和插件说明。实机、发行和渠道证据记入对应台账。
- 正式插件主 Slash 命令使用三个英文字母。分配或变更前先搜索全工作区的 `SLASH_*` 注册，再核对预留和探针命令。已实现的命令以源码注册为准。同一插件的不同目标可以复用主命令。
- 旧命令按 [AGENTS.md](../AGENTS.md) 的 Slash 约定处理。经批准的过渡别名记录在对应插件说明中。
