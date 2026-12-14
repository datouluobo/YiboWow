# AltoBoss Forever 副本取证与适配准备

日期：2026-10-23。依据：[适配顺序](../../Docs/Yibo系列-无限服适用性与适配顺序-2026-10-19.md)、[无限服台账](../../Docs/无限服适配与发布验收台账.md)、[多版本开发规则](../../Docs/多版本开发规则.md)。用户本轮安排为先完成可做的适配工作，再集中实机测试。

## 本轮结论

**取证工具代码完成、离线通过，正式 Forever 业务仍待真实样本。** 新增独立非发布探针 `YiboAltoBossForeverProbe 0.1.0`；可在集中测试的一次正常副本过程中取得进入、首领事件、原生锁定、保存恢复证据。它不构成 AltoBoss Forever 版本、目标包或正式兼容声明。现有 MoP 2.8.3 运行文件、加载链与 SavedVariables 没有因本轮准备而改变。

现有 `_NonRelease/YiboForeverProbe/Samples/2026-10-18-build70374-baseline.json` 和 `2026-10-19-build70374-followup.json` 只证实 `GetNumSavedInstances`、`GetSavedInstanceInfo`、`C_RaidLocks.IsEncounterComplete` 函数存在。相应首轮审查（`../../_NonRelease/YiboForeverProbe/Samples/2026-10-18-build70374-首轮审查.md`，原件不在当前工作树）明确锁定尚未进入业务验证；复测审查（`../../_NonRelease/YiboForeverProbe/Samples/2026-10-19-build70374-复测审查.md`，原件不在当前工作树）仍把锁定和重置列为后续。没有正向副本锁定、首领变化、真实重置、不同角色／规则集样本，不能据接口名或 MoP 数据建立正式业务。

## 已完成的具体准备

- `_NonRelease/YiboAltoBossForeverProbe/` 的目录、TOC 同名，Interface 使用已审查的 `16001`。运行时在建库前复核项目 18 和 `WOW_PROJECT_CAMELOT`，误装目标停止。
- `/yaf start` 后只读采样：原始 `GetInstanceInfo`、原生缓存锁定、候选首领返回及白名单事件。原始状态区分缺失、nil、false、零、错误、受限与截断，不产生完成判断。
- 记录 24 份快照、120 条事件、会话与样本关联、真实时间源及淘汰计数；事件合并采样并在停止／转场／退出时取消未执行采样。报告可一次复制保留的整段过程。
- 明确每次最多 64 条锁定、每条 64 个首领、合计 512 个首领读取；候选参数位置在报告标注待核实。没有 API 位置正向证据前不把该读取模型写成已验证契约。
- 已写出 B0—B6 集中测试顺序、原生对照、`/reload` 与完整退出恢复条件；后续自然重置与不同角色／规则集另验。

完整步骤与数据边界见[探针说明 (探针 TOC)](../../_NonRelease/YiboAltoBossForeverProbe/YiboAltoBossForeverProbe.toc)。客户端联接状态由本轮集中测试安排记录，不因源码存在推定已安装或已加载。

## 样本到位后的最小实现边界

| 证据 | 可决定的最小范围 | 未满足时的处理 |
| --- | --- | --- |
| 进入／退出副本的地图、类型、难度候选值与玩家观察一致；重载身份稳定 | 当前角色实际进入记录；未知字段保留未知 | 保留原始探针证据，暂不生成正式副本身份 |
| 原生列表有真实锁定，首领前后行变化与实际击杀一致 | 仅已证明原生锁定来源的只读快照；由 AltoBoss 拥有与解释 | 不把事件、空表、锁定 ID 存在直接当作完成 |
| `ENCOUNTER_END`／`BOSS_KILL` 的本服返回及重复触发行为有对照 | 为已证实副本增量记录首领事实，并定义去重键 | 不导入 MoP encounter/NPC 目录或套用旧完成规则 |
| 自然重置前后、手动重置／难度变化有真实对照 | 已确认范围的过期与刷新规则 | 只展示采样时间和观察结果，不硬编码日周周期 |
| 第二角色／规则集对照足以证明各字段归属 | 按证据扩大离线／多角色视图 | 保持当前角色范围，不合并账号权威记录 |

正式实现时首批只消费已验证的数据源；原生动态名称保持 API 原文。一个副本样本只授权相应范围；目录增量按本服地图／首领稳定 ID 和来源事实记录。

## 2026-11-29 暴风城监狱实机样本

无限服 `1.60.1`（build `71139`，Interface `16001`），`YiboAltoBossForeverProbe 0.1.0` 会话 5。直接读取用户 `/reload` 后落盘的 `YiboAltoBossForeverProbe.lua`，并与同会话复制报告交叉核对。留存 53 条事件和 24 份快照。最早 5 份快照因留存上限淘汰，事件无淘汰。报告与存档的业务字段一致，少量 `GetTime` 数值的小数精度不同。原始存档含角色标识，继续保存在本机客户端。

- 记录三次进入和三次离开。最后一次 13:46:24 进入，13:55:44 回到室外（北京时间）。本内 `IsInInstance` 返回 `true, "party"`，`GetInstanceInfo` 返回暴风城监狱、`party`、难度 ID `1`（普通），第 8 个返回值为 `34`。出本后的 `PLAYER_ENTERING_WORLD` 与手动 `exited` 快照均为 `none`。
- 记录 6 组 `ENCOUNTER_START`／`ENCOUNTER_END`。第五参数为 `1` 的 5 条结束事件对应可怕的塔格尔 `2756`、迪克斯特·瓦德 `2759`、卡姆·深怒 `2757`、哈姆霍克 `2758`、巴吉尔·特雷德 `2760`。巴吉尔·特雷德第一次结束的第五参数为 `0`，再次开打后为 `1`。报告显示已注册 `BOSS_KILL`，本次事件中没有该信号。
- 所有留存快照的原生 `GetNumSavedInstances()` 返回 `0`，锁定行为空，与玩家看到的无副本锁定一致。该探针读取原生缓存。此次验证覆盖普通监狱的进出本、遭遇成功与失败、无锁定对照及 `/reload` 落盘；正向锁定字段、重置、新一轮识别、跨角色与正式插件行为仍待验。

## Forever 0.2.1 普通监狱接入

- 数据源为 build 71139 实测的副本 ID `34`、普通难度 `1` 和五个遭遇 ID。DF 本机 2.0.23 的 `Core/Data/Data_DungeonLoot.lua` 与 Wowhead 核对五名首领的目录归属和名称。英文静态名采用目录交集，中文以实测原生名称为准。已观察的动态名称继续使用客户端原文。Wowhead 的区域 ID 属于另一套标识。资料中的稀有怪布鲁高·铁拳没有本次遭遇样本，首领进度分母为已验证的五个遭遇。 [DF 项目](https://www.wowforeveraddon.com/addon/dungeonsforever/) · [Wowhead Forever 监狱指南](https://www.wowhead.com/forever/guide/the-stockade-dungeon-overview-location-rewards)
- `Forever/InstanceRuns.lua` 仅对普通监狱用 `PLAYER_ENTERING_WORLD` 记录进入或离开，用 `ENCOUNTER_END` 的第五个参数 `1` 记录击杀，按遭遇 ID 去重。出本只标记已离开并保留最近一次结果，下一次观察到进本建立新记录。副本内普通重载恢复同一记录。暂未验证服务器轮次身份和重置，重新进本可能仍是同一服务器副本。首领未观察到成功时标记为未知。旧探针样本保存在探针自己的存档。
- 共用副本矩阵与 Core 悬停读取同一个 `instanceSnapshots`。自动采集按 Core 当前角色 ID 写入，使用既有角色清理、页面刷新和双语资源，最低 Core API14 及能力门槛沿用。原生事件和副本业务数据由 AltoBoss 管理。
- 加载单元为 Forever 专用采集和共用进度投影。源码通过 `YiboAltoBoss_Forever.toc`（16001）加载，单目标玩家包通过同目录 `YiboAltoBoss.toc` 加载。Mists 沿用既有清单（50504），不订阅 Forever 采集器。现有入口先验证 Forever 项目身份和 Core 就绪、API14 及能力版本，成功后单次注册采集。两端 SavedVariables 及 schema 沿用。Forever 新清单只增一个 Lua 引用，无 XML 或间接加载新增；旧 0.2.0 的默认 TOC 由玩家包覆盖。
- 统一构建器完成 Forever 0.2.1／Mists 2.9.0 的目标、Interface、引用和包内容检查。源码、干净包、0.2.0 保留旧文件覆盖后的 `MultiTargetSpec` 各 44 项通过，覆盖单次注册、门槛拦截、首领成功／失败／重试、页面和 Core 悬停以及模拟重载恢复。三份源码 TOC 的 37 个 Lua 文件语法通过，`InstanceKillsSpec` 57 项、`LockoutProjectionSpec` 35 项通过。全套测试中的 `LockoutPagePerformanceSpec` 缺少当前页面所需的夹具数据，在本次改动之前的 HEAD 同行复现。
- 客户端待验范围为使用新采集器打一趟、中文及英文模式下页面和悬停、干净安装与保留 0.2.0 文件覆盖、重载与完整退出恢复。已有探针现场采集与本次正式代码回放分别记录。正向锁定、其他副本、重置及跨角色实机仍待验。

## Forever 0.3.0 扩展普通副本

- 采集接受客户端实际报告的 `party`、普通难度 `1` 与有效副本 ID。每个角色、每张地图保留最近一次进本观测，出本后仍可查看。转入另一张地图会结束前一趟。客户端实际报告成功的 `ENCOUNTER_END` 按遭遇 ID 去重，普通本没有原生锁定也可记录。目录缺项仍可照常采集。普通重载保留进行中的观察记录，同地图出本后再进开始新观察记录。服务器是否重置另待实测。
- DF 2.0.23 的 `Data_Dungeons.lua` 和 Wowhead 普通本总览核对范围。共享副本地图的分区合用地图条目，例如血色修道院、厄运之槌、黑石塔与斯坦索姆，当前不推测客户端实际分区。目录覆盖 28 个地图，其中包含无限服新增的 9 个地图。用同构建的中英文 `Map` 和 `DungeonEncounter` 表生成 241 条候选遭遇（静态难度 0 或 1），以原生 ID 关联。对照 DF 的 `Data_DungeonLoot.lua`，189 条与带 NPC ID 的英文首领条目同名；其余存在名称差异、NPC ID 缺项或双方收录范围差异。比如领主大厅的 DF 和 Wowhead 使用 Magmatus，DB2 条目显示 Infurnus。差异条目沿用 DB2 的候选名字，暂不按名称推定对应关系。静态目录没有赋予掉落 NPC 一个未证实的遭遇 ID。 [DF 项目](https://www.wowforeveraddon.com/addon/dungeonsforever/) · [Wowhead Forever 副本总览](https://www.wowhead.com/forever/guide/dungeons-overview-locations-details) · [同构建地图](https://wago.tools/db2/Map/csv?build=1.60.1.71139) · [同构建遭遇](https://wago.tools/db2/DungeonEncounter/csv?build=1.60.1.71139)
- 普通监狱沿用已验证的五个遭遇和分母。其余副本只显示已观察击杀数并标「待实测」，Tooltip 同时列出候选首领和实际观察的成功击杀。未观察的候选为未知。共用副本矩阵和 Core 入口悬停读同一快照。新增双语资源由插件 owner 注册，继续使用 API14、`localization:1`、`account-view:2` 和 `character-identity:1`。目录生成脚本位于 `_NonRelease/Tools/Build-ForeverDungeonCatalog.py`，输入四份 DB2 CSV 及 DF 目录、掉落表。生成结果重复运行哈希一致。
- Forever 源码清单新增 `Forever/DungeonCatalog.lua`，在采集器及页面前加载。玩家包的唯一加载清单仍为 `YiboAltoBoss.toc`。新逻辑沿用目标及 Core 门槛、一次初始化和 `YiboAltoBossForeverDB` schema 1。已写入的监狱记录可继续完成，旧默认 TOC 由新包替换，无 XML 或间接加载新增。Mists 清单、存档和采集路径沿用。
- 双目标统一构建通过。源码、干净包及保留 0.2.0 文件覆盖的包各 52 项联合回放通过，包含死亡矿井候选、未知地图、目录外遭遇、旧监狱记录继续写入、双语资源取值和副本间时间戳隔离。三份 TOC 的 38 个 Lua 文件语法通过。正式采集器在无限服的实际事件、双语页面、覆盖安装、重载和完整退出恢复继续待验。

## 后续迁移单元与 Core 审查

本轮运行代码只新增独立探针，没有触及正式 AltoBoss 公共能力调用；因此不迁移未修改的旧 MoP 职责，不调整其最低 Core 要求，不更新为已接入 Forever。非发布探针自有保存、报告窗口和中英文诊断资源，不创建业务页面、账号入口或跨插件服务；CAP-001 至 CAP-011 对本次探针无业务接入变化。

进入正式业务实施时以当时已实现且验证满足需求的 Core 能力重新固定基线。目前已检查 `CoreRequirements.lua` 与[API13 接入记录](Core-API13-完整接入.md)：正式 AltoBoss 使用 API13、语言／角色／输入／统一页面／入口／清理／等级过滤等公开能力；当前 MoP 日历功能另依赖 `calendar-day-query:1`。Forever 首批不能机械要求尚未使用的 MoP 日历、节日队列或目标功能。

需要按完整职责切分的旧实现已定位：

| 职责单元 | 当前入口／规则 | 后续目标归属 |
| --- | --- | --- |
| 原生副本与锁定采集 | `InstanceLockouts.lua` 的 `GetInstanceInfo`／`GetSavedInstanceInfo`／事件处理 | 已支持 MoP 规则收拢到 `Mists/`；Forever 只放目标实测 API 与事件；稳定快照接口按需放 `Common/` |
| 运行／首领完成与重置 | `DungeonRuns.lua` 的普通难度、30 分钟展示过期、GUID 拆解，以及副本锁定到期；`InstanceLockouts.lua` 击杀信号 | 这些规则不能推定跨目标稳定。分别保留 MoP 行为与建立本服已证明规则 |
| 静态副本／首领与节日 | `DungeonBossCatalog.lua`、`TargetCatalog.lua`、`HolidayBoss.lua` 及 `Mists/Calendar.lua` | MoP 目录归 MoP；本服目录由真实样本增量建立，节日不属于首批默认范围 |
| 页面、入口、设置与快照 | `LockoutsPage.lua`／`AccountPage.lua`／`CoreIntegration.lua`／`Settings.lua` | 可复用的布局与投影需先明确输入契约；窗口、入口、语言、角色身份继续消费 Core |

正式迁移还须同步 TOC／间接加载、构建、独立 Forever SavedVariables、旧包覆盖保留旧文件测试；共享变更回归 MoP，分别记录离线与实机。现在不预建空目标服务、业务数据库或占位页面。

## 本轮验证与状态

2026-10-23 执行：

```powershell
lua _NonRelease/YiboAltoBossForeverProbe/Tests/Smoke.lua
.\Tools\Test-LuaSyntax.ps1 -ProjectRoot .\_NonRelease -Addon YiboAltoBossForeverProbe
```

结果：**143 项检查、2 个 TOC Lua 文件语法通过**。模拟覆盖原始结果、数量与历史上限、事件合并、停止与跨加载生命周期、schema／目标保护、中英文 key 与参数。正式插件只增加本文档，未修改其运行代码；这不触发 MoP 运行迁移或声称原插件重新验收。

| 状态 | 结果 |
| --- | --- |
| 取证工具代码完成 | 是，0.1.0 |
| 取证工具离线通过 | 是，143 项及 2 文件语法 |
| 客户端探针通过 | 待集中测试 |
| AltoBoss Forever 业务代码完成 | 否，等待首批真实业务证据 |
| AltoBoss Forever 可发布／已发布 | 否，未建立正式目标包与发布范围 |
