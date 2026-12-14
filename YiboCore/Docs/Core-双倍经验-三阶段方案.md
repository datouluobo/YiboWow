# Core 双倍经验（Rested XP）三阶段方案与 `rested-xp` 契约

2026-12-07 显示精度：角色档案主表、预览和双倍经验提示的百分比均按原始经验值保留一位小数；公开接口的整数 `percent` 契约不变。`RestedXPSpec` 221 项覆盖在线及小幅离线增长，三端统一构建预检和中英文格式检查通过，游戏内显示待验。

2026-12-07 排查：本机 Forever 存档中一名角色的下线快照缺少 `traitRank`，而历史登录样本记录为 0；旧实现因此停用估算。采集时天赋树暂不可读会丢掉先前等级，现保留本次登录期间最后一次成功读取的等级，下一会话重新采集，等级未知时按未加点计算基础估算并在提示中说明；登录成功采集后按实际等级计算。天赋提交后原生读取持续失败时，沿用的等级可能过期；重登实际值仍为权威。专项回归与三端统一构建预检通过；实机重登及离线增长对照待验。

状态：**三端均采集快照；无限服从 Core 0.13.3 起在角色档案显示离线估算**。`0.13.4` 起直接显示百分比。无限服估算与重登实值待实机对照，MoP 和正式服继续显示记录值。API15，未发布。

## 1. 背景与边界

- Core 原先完全不读双倍经验（无 `GetXPExhaustion`、`IsResting`、`UPDATE_EXHAUSTION`、`PLAYER_UPDATE_RESTING`）。
- `character.lastSeenAt` 是档案观测时间，不是下线时间；下线时间单独存在 `rested` 域的 `logoutAt`。
- 无限服传承天赋「精神抖擞」会提高双倍经验的积累速度和上限（冒险树节点 `110301`，法术 `1225478`）。积累速度和上限的无限服证据见 §7.1。[YiboLegacy 客户端取证](../../YiboLegacy/Docs/客户端取证与接手说明.md)
- 双倍经验是角色的原生事实，不属于任何业务插件，所以由 Core 采集。Core 不依赖 YiboLegacy：天赋等级只在无限服原生天赋树可读时顺带记下，读不到就留空。

## 2. 三阶段计划

| 阶段 | 内容 | 状态 |
|---|---|---|
| 1 | 当前角色快照（事件、定时、下线）；角色档案「双倍经验」列：当前角色显示实时百分比，离线角色显示「上次 N%」并在提示中给出记录时间；**不做离线估算** | 代码完成，待实机 |
| 2 | 用正式登录的「下线前／上线后」样本核对积累速度与上限 | 无限服基础速度和上限已有样本，继续收集天赋等级与特殊场景；MoP 和正式服待分析 |
| 3 | 在角色档案显示离线估算（例如 `85%`） | 无限服 0.13.3 的估算显示已见于用户截图。0.13.4 的百分比显示及重登实值对照待实机。悬停预览默认开启及宽度调整暂缓 |

## 3. 数据结构

存储在 Core 各目标自己的存档（`YiboCoreDB`／`YiboCoreForeverDB`／`YiboCoreRetailDB`）里，按角色 GUID 存放。所有字段可选，旧存档无需迁移。无限服 0.13.3 沿用 schema 12。

### 3.1 快照：`characters.byID[GUID].domains.rested`

标准数据域包装（`schemaVersion = 1, state, updatedAt, revision, data`）。`data`：

| 字段 | 含义 |
|---|---|
| `restedXP` | `GetXPExhaustion()`，返回 nil 时记为 0 |
| `xp`／`xpMax` | `UnitXP("player")`／`UnitXPMax("player")`，即当前等级的经验条 |
| `level` | `UnitLevel("player")` |
| `isResting` | `IsResting()` |
| `xpDisabled` | `IsXPUserDisabled()`；客户端没有此函数时为 nil |
| `maxLevel`／`maxLevelSource` | 按目标依次取 `GetMaxLevelForPlayerExpansion` → `GetMaxPlayerLevel` → `MAX_PLAYER_LEVEL`；`maxLevelSource` 记下实际用到的来源。都读不到时为 nil，**从不硬编码等级** |
| `zone` | `GetZoneText()`，只用于显示 |
| `snapshotAt` | `GetServerTime()`（服务器时间） |
| `source` | 触发原因：原生事件名或 `periodic` |
| `logoutAt` | 只在 `PLAYER_LOGOUT`／`PLAYER_LEAVING_WORLD` 写入（服务器时间）；新会话的第一份快照会去掉它 |
| `traitRank`／`traitMaxRanks` | 仅无限服：精神抖擞节点的已投等级。天赋树不可读或有未提交改动时为 nil |
| `tentDebuffIcon` | 仅无限服：原生帐篷减益的图标 ID，无减益时为 false，旧快照或未读取时为 nil |
| `tentDebuffExpiresAt` | 仅无限服：按游戏剩余时间换算的在线到期时刻。离线角色以下线时刻计算剩余时间，缺少下线记录时使用最后一次域更新时间。 |

读取失败时保留上一份有效值，域状态记为 `error`；下线事件仍会给上一份有效快照写上 `logoutAt`。

### 3.2 校准日志：`characters.byID[GUID].restedCalibration`

```lua
restedCalibration = { version = 1, samples = {
  { at, offlineSeconds, logoutEstimated,
    prevRestedXP, prevXPMax, prevLevel, prevIsResting,
    newRestedXP, newXPMax, newLevel,
    traitRank, traitRankAtLogin, target },
  ... } }  -- 最多 20 条，超出时丢弃最早的
```

- 只在**正式登录**时记录：`PLAYER_ENTERING_WORLD(isInitialLogin=true)`，且上一份快照来自更早的会话。`/reload`（`isReloadingUi`）和过场加载不记录。
- `offlineSeconds` = 本次登录服务器时间 − 上次 `logoutAt`。没有记录到正常下线（崩溃、断线、强退）时改用上次 `snapshotAt`，并标记 `logoutEstimated = true`。
- 离线不足 60 秒、上一份快照已满级或已关闭经验时不记录。
- `traitRank` 是下线时的等级，`traitRankAtLogin` 是上线后读到的等级（中途重新配点时两者不同）。

## 4. 事件与采集

`rested` 数据域（Core 所有，版本 1）监听 `PLAYER_ENTERING_WORLD`、`PLAYER_XP_UPDATE`、`UPDATE_EXHAUSTION`、`PLAYER_UPDATE_RESTING`、`PLAYER_LEVEL_UP`、`ZONE_CHANGED_NEW_AREA`、`PLAYER_LOGOUT`、`PLAYER_LEAVING_WORLD`。事件经 Core 生命周期框架注册，三端共用；每个目标的读取器绑定本目标的原生函数（`Forever/Client.lua`、`Mists/Client.lua`、`Retail/Client.lua`）。

另有一个定时器，每 300 秒保存一次（`C_Timer.After` 循环，每个会话一个）。注意：WoW 只在下线、`/reload` 或正常退出时把存档写盘。客户端硬崩溃时，留下的是最后一次写盘时的快照；定时保存保证正常下线前内存里的快照足够新，同时把 `logoutEstimated` 的误差压在几分钟以内。

`Lifecycle.lua` 记下当前派发事件的前两个参数（`Core._private.currentEvent`），用来区分登录、重载和过场加载。

## 5. 显示（角色档案字段 `character.rested-xp`）

| 状态 | 单元格 | 提示 |
|---|---|---|
| 当前角色，已采集 | `42%`（双倍经验 ÷ 本级经验条，不封顶，可超过 100%） | 数值、是否在休息 |
| 无限服离线角色，具备估算条件 | `42%`（整数百分比，按服务器时间重算） | 上次采集的经验值、记录时间、休息状态和当前估算经验值；缺少下线时间时注明用快照时间 |
| 离线角色，只有记录 | `42%`（1.23.0／0.13.0／0.12.0 起省略「上次」） | 记录值和记录信息，注明「下线后积累的双倍经验未计入」 |
| 已采集，双倍经验为 0 | `0%` 或包含离线增量的百分比（空白＝未采集／满级／关闭经验） | 同上 |
| 从未采集 | 空白（不显示 0%） | 无 |
| 满级（快照等级 ≥ 上限；未采集的角色用当前角色读到的上限判断） | 空白 | 无 |
| 已关闭经验获取 | 空白 | 无 |

**休息标记（1.23.0／0.13.0／0.12.0）**：未满级、未关闭经验且有数据（「live」或「last」）的角色，若处于休息区（旅店或城市）则在百分比前显示游戏人物头像的休息图标 `Interface\CharacterFrame\UI-StateIcon`（左上 32×32，三端均自带）。当前角色读实时 `IsResting()`，离线角色读最后一次快照的 `isResting`。满级、关闭经验、从未采集不显示。图标放在双倍经验格而非地点格：它说明的是「是否在积累双倍」，与百分比同读；地点格宽度紧，图标会挤掉地名。悬停仍显示记录时间与记录时是否休息。

**2026-12-06 源码更新**。三端改用「百分比、休息图标、帐篷减益图标」的顺序。两种图标各用一个固定位置，同类图标在不同角色行之间对齐。帐篷图标仅在无限服采集，由 `Forever/Client.lua` 以法术 ID `1229451` 读取原生减益、图标和到期时间。进入世界和常规采集时读取，当前角色的 `UNIT_AURA` 事件在标记或到期时间变化时刷新。悬停显示剩余时间，当前角色按在线时间计算，离线角色按保存的到期时间继续倒计时，到期后刷新视图时隐藏图标，重登重新读取。旧快照未记录到期时间时只显示已记录的减益状态。[原生减益数据](https://www.wowhead.com/forever/spell=1229451/boosted-rest)

- 当前视图里所有角色都是满级、关闭经验或满级未采集时，整列隐藏（字段新增可选回调 `IsApplicable`）。从未采集但未满级的角色仍保留该列。
- 主表默认显示；**悬停预览默认关闭**。用户可在「字段与悬停」逐列打开。双倍经验详情可在主窗口查看。启用「休息」预览列后，带帐篷减益的行在主窗口和预览中都可悬停整格查看剩余时间。
- 悬停宽度：模拟测量 `GetHoverMetrics().preferredWidth`，打开该列后中文 874→950（+76），英文 1396→1528（+132），Mists 与 Forever 相同；Retail 只有两列，窄于 520 的下限，宽度不变。英文悬停本来就超宽，阶段 3 若默认打开，需要先评估悬停宽度预算（例如缩短英文列标题或单元格写法）。
- 窗口打开时，`rested` 域每次更新都会合并刷新角色档案页，包含已有的 300 秒定时采集；窗口隐藏时不刷新。估算值每次渲染重新计算，不存入角色快照。
- 登录时以游戏读到的实测值替换显示与快照，并清除上次下线时间。双倍经验变化和下线事件更新快照，下一段离线以最新有效快照和下线时间为起点。

## 6. 公开接口 `rested-xp:1`（API15，只读）

消费方先检查 `Core:HasCapability("rested-xp", 1)`。

| 方法 | 返回 |
|---|---|
| `Core.Rested:GetSnapshot(characterID)` | §3.1 `data` 的副本；从未采集时返回 nil |
| `Core.Rested:GetCalibrationSamples(characterID)` | §3.2 样本数组的副本（可能为空） |
| `Core.Rested:Describe(character, data?, currentID?, maxLevelHint?)` | `{ state = "live"/"last"/"none"/"max"/"disabled", percent?, data?, logoutEstimated? }` |
| `Core.Rested:IsApplicable(descriptor)` | 状态为 live／last／none 时为 true |
| `Core.Rested:GetMaxLevelHint()` | 当前角色快照里的等级上限，或 nil |

`rested-xp:1` 的 `Describe` 继续返回记录值。无限服 0.13.3 提供 `rested-xp:2`，增加 `Core.Rested:EstimateOffline(descriptor)`，消费 `Describe` 返回的描述符并返回独立的 `{ amount, percent }`。离线角色具有有效时间和休息状态即可估算；天赋等级未知时按 0 级计算并返回 `rankUnknown = true`，其它计算条件不足时返回 nil。`amount` 是估算的双倍经验整数，`percent` 是估算值占本级经验条的整数百分比。估算不写库，目前仅角色档案使用（台账 CAP-018）。

## 7. 查看校准数据

所有方式都是只读：

1. 完全退出游戏后打开对应客户端的 `WTF/Account/<账号>/SavedVariables/YiboCore.lua`，搜索 `restedCalibration`。同一角色记录下的 `domains.rested.data` 是最近一次快照。
2. **游戏内**：`/dump YiboCore.Rested:GetCalibrationSamples(UnitGUID("player"))`，或 `/dump YiboCore.Rested:GetSnapshot(UnitGUID("player"))`。
3. 阶段 2 分析时，按 `target`、`prevIsResting`、`traitRank` 分组，计算 `(newRestedXP − prevRestedXP) / offlineSeconds`，并用接近上限的样本求上限。`prevXPMax ≠ newXPMax` 或 `prevLevel ≠ newLevel` 的样本需要单独处理。

### 7.1 无限服离线规则证据

- 2026-12-05 只读检查本机无限服 1.60.1.71309 的存档，读到 11 条正式重登样本。0 阶休息区三次分别积累约 `0.597`、`0.591`、`0.615` 个百分点／小时，接近 `0.625` 的连续模型。0 阶野外的两个长样本约为 `0.129`、`0.149` 个百分点／小时；1 阶野外约为 `0.161`，与基础 `0.15625` 及天赋加成相符。6 级角色以 `5400 / 3600` 下线后约 8.9 小时仍为 `5400 / 3600`，支持 0 阶 `150%` 上限。短样本保留，估算不拟合到单次离散变化。
- 无限服使用休息区每 8 小时 `5%`、野外每 32 小时 `5%` 的连续估算。基础上限为本级经验 `150%`，精神抖擞每阶令速度和上限各增加 `4%`。已有快照高于模型上限时保留记录值。仍需采样 2–5 阶及天赋上限，并对照游戏的实际结算时点。[暴雪的精神抖擞说明](https://wow.blizzard.cn/news/24303313/index.html) · [无限服客户端天赋数值](https://bindonforever.com/legacy) · [无限服休息区速度与上限](https://wowforever.be/guides/experience/)

## 8. 验证

- 2026-12-07 将百分比和图标拆成独立的「双倍经验」与「休息」列。休息列的主窗口整格可接收悬停，只有该角色有帐篷减益时才展示提示。无限服 `0.14.1` 源码联接重载后，实机确认点击图标及同格空白处均能触发悬停提示，在线计时持续更新，只有休息图标时无提示。离线暂停由专项回放覆盖。

- 2026-12-07 无限服档案的绿色帐篷减益图标使用独立的悬停区域。图标提示保留在线逐秒倒计时及离线记录，双倍经验格继续显示经验详情。模拟验证悬停区域与图标重合、优先于格子区域，以及移开鼠标或减益消失时停止刷新。游戏内鼠标命中待验。

- 2026-12-07 Core Forever `0.14.1`／MoP `1.24.1`／Retail `0.13.1` 工作树修复升级同步。目录采用 `PLAYER_LEVEL_UP` 的等级；当原生经验读取仍返回旧等级时保留快照并暂不显示旧百分比，后续经验事件用新快照恢复。旧角色记录可在读取时采用更新的经验快照中观察到的较高等级。无限服主窗口的双倍经验格提示每秒更新在线帐篷减益时间，离线提示继续显示离线前记录。三端清单 `RestedXPSpec` 175 项和统一构建预检通过，实机升级与倒计时待验。

- 无限服 0.13.4 的 `RestedXPSpec` 共 133 项。切换角色回放验证离线显示 55%，重登读到实际 53%，经验消耗后更新为 30%，下线采集到 20%，再过八小时后按新记录显示 25%。中英文提示继续注明估算。用户截图确认 0.13.3 实机已显示离线估算。
- 无限服 0.13.3 的 `RestedXPSpec` 共 128 项，覆盖旅店与野外、精神抖擞、上限、无下线时间、缺少天赋的旧快照、窗口内定时刷新及中英文提示。三端构建预检通过。本机存档回放中 9 个离线角色均可估算，3 个原 `0%` 出现非零估算。重登时的实际数值对照仍待实机。
- `lua YiboCore/_NonRelease/Tests/RestedXPSpec.lua`：66 项，使用真实的 Forever／Mists／Retail 清单。覆盖：各事件快照、nil 双倍经验记为 0、服务器时间（故意把本地 `time()` 设错）、300 秒定时器及重新挂起、正常下线、崩溃时估算下线时间并标记、校准样本内容、`/reload`／过场／60 秒内重登不记录、最多 20 条且先丢最早的、返回副本、六种显示状态、今天／昨天／日期提示、全部满级时隐藏列、悬停默认不显示、页面渲染、中英文资源、MoP 用 `MAX_PLAYER_LEVEL` 兜底、无上限 API 时为 nil、正式服采集、读取失败保留旧值且下线仍写入时间。
- 实机待验：三端原生函数是否存在及返回值（尤其无限服 `IsXPUserDisabled`、等级上限的实际来源、`PLAYER_ENTERING_WORLD` 的参数）、精神抖擞节点读取、提示文字、存档写盘、旧包覆盖。

### 8.1 2026-12-04 修复：离线角色为空（Core 1.20.0 / 0.10.0 / 0.9.0）

- 现象：只有当前在线角色显示数值，其他登录过的角色格子为空。
- 根因（来自用户 Forever 存档的只读证据）：两个在旅店下线的角色，`rested` 快照来源都是 `PLAYER_LOGOUT`，内容为 `xp = 0, xpMax = 0, restedXP = 0, isResting = false`。也就是说，无限服在下线过程中返回空经验条，这份读数把下线前的正确快照覆盖了，`Describe` 因 `xpMax <= 0` 判为 `none`，格子留空。在线角色每次事件都会重新采集，所以看起来正常。数据读取路径本身没有问题：离线记录由 `GetAllCached` 完整读出，字段 `Read` 拿到的也是存档数据。
- 修复：未满级且 `xpMax <= 0`，或等级低于上一份快照的读数视为不可能，不写入，保留上一份快照；下线事件只写 `logoutAt` 和 `source`。上一份快照本身就不合理时，不生成校准样本。
- 已被旧版写坏的角色，下次登录后自动修复；在那之前仍为空白，不会显示假的 0%。
- 回归：`RestedXPSpec` 第 15 节，多个角色存档后换一个当前角色，并模拟下线时读到空经验条，共 80 项。

## 9. 多版本与加载记录

- 适用：YiboCore 三个目标。新文件 `Data/Domains/Rested.lua` 已加入 `YiboCore_Mists.toc`、`YiboCore_Forever.toc`、`YiboCore_Mainline.toc`；三个目标的读取器绑定在各自的 `Client.lua`；字段准入写在各目标的 `Fields.lua`。玩家包仍输出为 `YiboCore.toc`。
- 写库前的目标身份校验、单次初始化（数据域注册在加载时执行一次；定时器每个会话一个，用 `_ticking` 防止重复）、SavedVariables 身份和 schema 都不变。
- 旧文件覆盖：只新增文件，没有删除或改名；旧包里不存在会被重复执行的路径。统一构建器 `-ValidateOnly` 三个目标均通过；实机覆盖待验。

2026-12-12：用户实测帐篷减益下线期间仍减少；源码改为按服务器时间计算离线剩余时间，旧快照没有到期时间时仍标记为记录状态。`RestedXPSpec` 225 项通过，覆盖离线倒计时、到期及重登；修改后游戏内显示与到期刷新待验证。
