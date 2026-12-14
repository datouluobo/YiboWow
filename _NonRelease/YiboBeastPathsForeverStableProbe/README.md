# 无限服兽栏取证

2026-12-04，探针 0.1.0，阶段 0。只在 Forever 运行，复用该客户端已验证的默认 TOC 发现机制（Interface 16001，运行时比较 `WOW_PROJECT_ID` 与 `WOW_PROJECT_CAMELOT`）。取样会话记录实际版本、build、Interface 和项目 ID。

- 部署：2026-12-04 核对 Forever 1.60.1.71139 后，建立 `D:/Program/World of Warcraft Forever/World of Warcraft/_forever_/Interface/AddOns/YiboBeastPathsForeverStableProbe` 到 `D:/Development/YiboWow/_NonRelease/YiboBeastPathsForeverStableProbe` 的同名临时 Junction。源与链接的 TOC 和 Lua 哈希一致。
- 离线通过：Lua 5.1 语法、错目标无初始化和写库、重复入口、无效事件注册、API 返回空洞、槽位 0、外观字段、更新合并与关窗、非猎人拒绝采集。客户端重新发现、实际事件和读数、完整性及退出保存待取证。

## 2026-12-05 实机基线

已从客户端探针存档归档 [Forever 71309 样本](Samples/Forever-71309-level4-baseline-20261205.lua)。文件保留原始会话历史，最新会话为 `1.60.1.71309`／Interface `16001`／项目 ID `18`，包含登录自动样本和截图对应的第 2 条 `/stbl` 手动样本。用户确认当前猎人 4 级、无法驯服，本次未打开兽栏。两次读数一致。

- `C_StableInfo.GetActivePetList`／`GetStabledPetList` 返回空表，随身和兽栏计数均为 0，`IsAtStableMaster` 为 false。旧全局 `GetStablePetInfo`／`GetNumStableSlots` 均缺失。
- `C_StableInfo.GetStablePetInfo` 在探针扫描的 0–10 全部返回 nil，`C_PlayerInfo.GetPetStableCreatureDisplayInfoID` 全部返回 0。未读到槽位上限常量，0–10 是探针扫描范围。
- `PET_STABLE_SHOW`、`PET_STABLE_UPDATE`、`PET_STABLE_CLOSED` 均可注册；本次只实际收到 `PLAYER_LOGIN`。占用槽、有效外观 ID、开窗与移动事件及读取完整性继续待取样。

### 6 级猎人开窗空栏

同日 6 级猎人已在多兰纳尔找到兽栏管理员瑟里亚迪并打开兽栏。用户截图显示当前宠物位为空、两个存放槽显示锁定，界面提示可花 5 银购买一个存放槽。已从 SavedVariables 归档 [Forever 71309 空栏样本](Samples/Forever-71309-level6-empty-stable-20261205.lua)，最新会话包含登录、开窗、`/stbl 0` 和两条同一时间戳的关窗记录。

- 界面上的 0 只与 API 一致：开窗及手动复读的随身和兽栏计数均为 0、列表均为空。登录和关窗也返回同样结果。扫描 0–10 仍逐槽返回 nil、外观 ID 返回 0，实际槽位上限仍未知。
- 实际收到一次 `PET_STABLE_SHOW`、连续两次 `PET_STABLE_CLOSED`，未收到 `PET_STABLE_UPDATE`。两次关窗回调中，`C_StableInfo.IsAtStableMaster()` 依次为 true、false；开窗和手动复读时都为 true。只用该布尔值会把第一次关窗误判为仍开着。
- 本次确认未购存放槽且无当前宠物时的空栏读数。已购空槽、占用槽、移动事件、有效外观 ID 和通用完整性判据仍待取证。

## 2026-12-06 单只宠物存入及取回

已归档 [Forever 71309 移动样本](Samples/Forever-71309-level10-pet-move-20261206.lua)。角色为 10 级猎人，最新会话的手动样本 6／8／10 分别对应存入前、存入后、取回后。

| 手动样本 | API 随身／兽栏计数 | 宠物所在列表与 `slotID` | 外观 ID | 对应最近更新 |
| --- | --- | --- | --- | --- |
| 6，存入前 | 1／0 | 随身，槽 1 | 10832 | #21，移动前已收到 |
| 8，存入后 | 0／1 | 兽栏，槽 2 | 10832 | #24 |
| 10，取回后 | 1／0 | 随身，槽 1 | 10832 | #25 |

- 三次列表和逐槽结构中的 `petNumber` 始终相同，`creatureID` 均为 1995。列表和 `C_StableInfo.GetStablePetInfo` 的 `displayID` 均与 `C_PlayerInfo.GetPetStableCreatureDisplayInfoID` 一致。兽栏列表的第 1 项携带 `slotID=2`，应使用记录内的槽位字段。扫描范围内其余索引逐槽返回 nil，外观查询返回 0。
- 存入、取回均收到 `PET_STABLE_UPDATE`，约 0.5 秒后的探针复读与后续手动样本一致。移动前同样收到过更新，所以事件说明需要重新读取，单靠事件无法判断发生了哪种移动。关窗样本再次观察到 `IsAtStableMaster()` 仍为 true。
- 三次界面总数均为 1，且列表、计数和逐槽读数相符。本次验证覆盖一只宠物和一个存放槽。已解锁空槽的精确 API 含义、其它槽位、多宠物、重登后的数据就绪及通用完整性判据继续待测，探针仍标记 `unverified`。

## 实机操作

当前可用猎人只有 4 级，尚不能驯服宠物。首轮可只采登录基线：完整退出并重开客户端，登录猎人输入 `/stbl`，然后正常退出以保存。若正好能打开兽栏，可额外记录一次开窗读数。这个样本可用来核对加载、API 是否存在、调用结果和当前读数；低等级的 nil、0 或空列表不能证明已解锁猎人的空栏语义或读取完整性。占用槽、移动事件、外观 ID 与完整性留待有宠物样本时取证。

有宠物后使用以下步骤：

1. 完整退出并重新启动客户端，以发现新探针。登录猎人，先保持兽栏关闭，探针记录登录样本。
2. 和兽栏管理员对话打开原生兽栏，等列表稳定后输入 `/stbl`。如果界面明确显示当前宠物总数，例如 4 只，输入 `/stbl 4` 记录独立界面对照。若界面不显示总数，记下当前宠物、已占用的兽栏槽和已解锁的空槽。
3. 如当前有方便移动的宠物，通过原生界面移动或交换一只，等列表稳定后再次输入 `/stbl`。记录移动前后具体槽位或截图。只需核对一次已知变化。探针自动记录开窗、关闭、收到的更新事件和开窗期间的延迟复读。
4. 关闭兽栏并正常退出游戏，让客户端保存探针数据。证据来自对应账号的 `WTF/Account/<账号>/SavedVariables/YiboBeastPathsForeverStableProbe.lua`。可在后续补测重新登录、自然空栏或更多颜色样本。

## 如何判读

| 检查 | 证据与结论边界 |
| --- | --- |
| API 和返回签名 | 分别记录旧全局槽位 API 与 `C_StableInfo` 列表／逐槽／计数 API。区分缺接口、调用失败、零返回、返回 nil 和返回 0。数字、布尔值、返回位置和结构字段名保留，宠物名称等字符串值只存类型。 |
| 槽位 | 从 0 开始记录，覆盖旧槽位常量、购买槽位数、现代总槽位及额外槽候选范围，最小扫描至 10、最大至 300。把已购槽、占用槽、当前宠物和插件返回索引与原生 UI 样本对照，尤其核对 slot 0、首末已解锁槽和空槽。扫描上界只是取证范围。 |
| 事件与新鲜度 | 分别记录注册是否成功和事件是否实际触发。通过开窗、一次已知变化、关窗与重登对照，判断什么时候可采集、什么时候可能仍是缓存。 |
| 外观 ID | 比较逐槽外观 API 与结构化返回的 `displayID`（若存在）。同时记录其他数字字段，保留各 ID 的来源。兽栏侧样本只证明兽栏可见的数据，野外 Tooltip 的读法和颜色匹配留作后续专项。 |
| 完整性 | 以 UI 可见占用、已知移动前后与 API 计数／列表／逐槽互相校验；开窗复读一致只能说明该样本稳定。缺少边界或 UI 对照时保留 `unverified`，空栏和关窗可读性分别评估。 |

探针只读取客户端 API，使用独立的 `YiboBeastPathsForeverStableProbeDB`。无 Core 依赖、业务存档、正式入口或构建配置。源码无旧版覆盖路径。正式统一构建器与安装包验收不适用。实机使用根目录下的同名临时 Junction，采样后断开。
