# 无限服邮件好友 API 探针

`0.1.5` 用原生接口输出直接好友的默认密语目标 `directTitle`、在线角色 `isInCurrentRegion` 和本角色三个规则集标记。离线的直接好友可用 `/yff offline <最初添加的角色双名>` 查询。对方切换小号时，用 `/yff online <在线小号双名>` 对照 `directTitle` 与 `characterName`。无需启用或关闭 EllesmereUI，也无需发信。报告不记录 BattleTag、实名或会话账号 ID。[暴雪原生密语目标调用](https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua)

2026-12-02 为 YiboMail Forever `0.4.1-api1` 通讯录漏掉新版好友的反馈建立。现有 `/ymf` 探针观察邮件和附件；本探针直接读取原生好友 API，不依赖 YiboMail 或 YiboCore。

## 实机取样

1. 首次联接后完整退出并重开无限服，确认插件列表启用 `[Yibo] Forever Mail Friends Probe`。
2. 好友用目标双名登录无限服，原生好友面板显示其在线时，运行 `/yff online <目标角色双名>`。确认 `[YFF]` 输出包含 `friend` 行和 `isOnline=true` 的目标角色行。命令忽略输入名字中的空白用于匹配，报告保留 API 返回的原始名字和空格。
3. 保持自己的客户端和角色会话，等对方离开无限服、原生好友面板状态更新后，运行 `/yff offline`。如果条件允许，先测「退出游戏但战网仍在线」，再测「战网好友完全离线」。每次先截图或保存样本，下一次 `/yff offline` 会替换上一份离线样本。
4. 如果会话已重载，或对方已经离线，用 `/yff offline <战网昵称>` 直接定位离线好友。填战网昵称而非角色双名。如果同名，改用包含 `#数字` 的完整 BattleTag。确认是同一好友后再把这次结果和原在线样本对照。报告仅标记匹配方式 `matchedBy=BattleTag`。
5. `/yff report` 重显最近一组样本。要提供文本，重载或正常退出后，将该账号 `WTF/Account/<账号>/SavedVariables/YiboMailForeverFriendsProbe.lua` 里的报告发回。

`0.1.2` 在主游戏记录和每条枚举会话输出原生 `C_BattleNet.IsGameAccountOnSameRealm` 的 `sameRealm` 值。两位好友均在线时，在 PvE 角色上分别运行 `/yff online <PvE 好友角色双名>` 和 `/yff online <PvP 好友角色双名>`。逐条保留聊天输出，因为第二次成功采样会替换 `/yff report` 中的在线样本。对照两位好友自己的 `clientProgram="WoW"` 行。`n/a` 表示非 WoW 会话，`missingID` 表示缺少查询所需的游戏账号 ID，`unavailable` 或 `error` 表示调用不可用或失败。游戏账号 ID 只参与调用，不出现在报告中。无需试寄。

`0.1.3` 同时输出原生 WoW 会话的 `factionName`，可查看已知收件人是否实际返回 `Alliance` 或 `Horde`，无需发信。

`0.1.4` 增加 `richPresence`、`areaName` 和 `hasRealmInfo`。用户截图中战网桌面端显示「无限 - PvP - 阿拉希高地」。对方在线时执行 `/yff online <PvP 好友角色双名>`，查看同一角色 WoW 行的 `richPresence` 是否含有 `PvP`，再与已知 PvE 好友对照。桌面端截图只证明战网可显示规则集，游戏插件是否能通过原生字段读取仍待取样。无需试寄。[原生 API 字段](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/BattleNetDocumentation.lua#L508-L523)

报告记录客户端版本、Build、Interface、当前项目 ID、两套好友系统开关与名单人数；对目标好友记录好友级别、在线状态、原始角色名、`clientProgram`、`wowProjectID` 与服务器名／ID。依次检查 `GetFriendAccountInfo` 的主游戏记录和 `GetFriendGameAccountInfo` 枚举结果；离线后如果好友行消失，另查 `GetAccountInfoByID`。`nil`、`""`、`false`、`unavailable` 与 `error` 分别显示。会话内用战网账号 ID 追踪同一好友，避免离线后角色名消失或名单重排导致认错；战网账号 ID、BattleTag 与实名不写入报告。命令的 `online` 和 `offline` 是采样标签，实际在线状态以字段和当时的原生面板为准。

## 加载与验证范围

- 单目标 Forever，源码与实际加载名均为 `YiboMailForeverFriendsProbe.toc`，Interface `16001`，只加载 `Forever/Probe.lua`。客户端产品身份不符时在注册命令或写库前停止。重复执行不替换已注册的命令，没有后台事件和自动采集。
- 独立存档 `YiboMailForeverFriendsProbeDB`，不访问 YiboMail 或 Core 的存档。Core 就绪和能力检查不适用，因为只调用游戏 API。
- 首版没有旧版覆盖起点；通过同名 Junction 直接加载当前源码。探针仅在 `_NonRelease` 下，未登记到统一构建器的发布配置，也没有正式 TOC 引用或发布包，发行构建与玩家覆盖更新不适用。
- 2026-12-02 为本机 Forever `wowf` CN `1.60.1.71139` 临时部署。用途为采集同一新版好友在线与离线的原生 API 样本，采样完成后断开联接。
- 已通过统一 Lua 5.1 清单／语法检查、本机 Junction 目标核对，以及误目标停止、重复加载、在线双名、好友重排后的离线空字段、按 ID 回查和重载后报告的离线回放。实机验证范围见下方样本。离线回放仅验证探针自身，不作为游戏 API 或邮件投递证据。

## 实机样本

2026-12-02 15:47:16，用户提供在线样本。Forever `1.60.1.71139`（Interface `16001`，项目 `18`）已加载探针并执行命令。新版好友启用，旧角色好友关闭且人数为 0。目标是 BattleTag 好友。主游戏记录和枚举中的 WoW 会话均返回完整角色双名（保留中间空格）、`isOnline=true`、`clientProgram="WoW"`、`wowProjectID=18`。这两条记录的 `realmName`、`realmDisplayName` 和 `realmID` 均为 `nil`。同一好友还枚举到一个在线 `App` 会话，没有角色名或 WoW 项目 ID。该样本确认在线时可辨认 Forever 角色，服务器仍未从这两个返回路径取得。同一好友离线、存档落盘和重载恢复待采。

用户确认好友和战网均离线。首次尝试返回命令帮助，报告仅重显旧在线样本，未取得离线字段。`0.1.1` 增加按 BattleTag 定位离线好友，现有同名联接和存档身份沿用，等待实机取样。

2026-12-02 17:24，侧会话在同一构建用 `/yff` 读取新添加的《魔兽世界》好友。`isFriend=true`、`isBattleTagFriend=false`、`friendLevel=3`（Title）。主游戏记录和枚举中的 WoW 会话都返回完整双名、`isOnline=true`、`clientProgram="WoW"` 和 `wowProjectID=18`，三个服务器字段均为 `nil`。另外枚举到在线 App 会话，无角色名和 WoW 项目 ID。按 `isBattleTagFriend=true` 筛选会漏掉这类好友。Title 好友的同人离线样本待采。[原生好友级别枚举](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/BattleNetSharedDocumentation.lua)

2026-12-02 17:31:29，用户在同一构建上执行 `/yff offline <战网昵称>`，成功通过 BattleTag 定位。对方已退出游戏，战网仍在线。好友关系仍可读取，`gameCount` 从 2 变为 1。主游戏记录和唯一枚举项均为在线的 `App`，`characterName`、`wowProjectID`、`realmName`、`realmDisplayName`、`realmID` 全为 `nil`。在这一状态下，两条读取路径均未保留上次在线的 WoW 角色信息。战网也离线后的有效样本仍待采。

2026-12-02 用户实机确认跨规则集无法添加《魔兽世界》好友，也无法寄信，两项均已确认，无需重复测试。目标头像右键提供「添加好友 → 添加《魔兽世界》好友」，本次 `/who` 结果右键未显示该入口。官方说明规则集取代传统选服，跨规则集组队暂不开放。`wowProjectID=18` 只确认无限服，两个在线样本的服务器字段均未提供规则集线索。适配仍需确认 API 能否识别在线角色的规则集，包括已有 BattleTag 好友切换角色后的归属。[官方规则集说明](https://wow.blizzard.cn/news/24302070/)

2026-12-02 18:31–18:32，用户从 PvE 角色对照 `0.1.2` 的同服输出。同规则集的 PvE 游戏好友（Title，`friendLevel=3`）及 PvP 战网好友（BattleTag，`friendLevel=1`）的在线 WoW 记录均返回 `sameRealm=false`。该 API 无法区分这两个样本。确认过程中未重复试寄。

2026-12-02 21:19:33，用户提供的 `0.1.4` 在线样本。主记录与枚举 WoW 会话都返回 `richPresence="无限 - 普通 - 暴风城"`、`areaName="暴风城"`、`factionName="Alliance"`、`hasRealmInfo=true`。`realmName`、`realmDisplayName`、`realmID` 均为 `nil`。确认游戏内可从活动状态文本读到「普通」。同格式的游戏内 PvP 样本仍待核对。
