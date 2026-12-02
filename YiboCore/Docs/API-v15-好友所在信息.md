# API15 好友所在信息

`friend-presence:1` 由 Core 提供。首个消费方为 YiboMail Forever `0.4.11-api1`。Core 负责读取好友当前游戏会话、规范化可读字段和维护原生 O 键好友列表。Mail 负责通讯录准入、角色快照、阵营确认和投递规则。

| 接口 | 返回 |
| --- | --- |
| `Core.FriendPresence:UsesTitleFriends()` | 当前客户端是否启用游戏内新版好友。 |
| `Core.FriendPresence:ReadFriends(allowEmpty)` | 新数组。每项包含仅本次登录可用于关联的 `sessionID`、`titleFriend` 和当前在线无限服会话数组 `games`。离线好友的 `games` 为空。 |
| `Core.FriendPresence:DescribeGame(game)` | 从原生会话构造独立结果，供 Core 显示使用。 |
| `Core.FriendPresence:ReadPrimary(index)` | 指定原生好友序号的主会话。兼容现代账号信息和经典好友面板的原生读取。 |

会话字段包括 `target="Forever"`、`name`、`realm`、`faction` 和 `ruleset`。缺失字段返回 `nil`。规则集值为 `PVE` 或 `PVP`，取自活动状态的规则集段或明确的服务器标识。会话序号和 ID 不可用作跨登录身份。名单失败时返回 `nil` 和 `unavailable`、`not-ready` 或 `incomplete`。只有传入 `allowEmpty` 才把零人采样认定为空名单。快照只反映读取时点，不保存 BattleTag、实名或历史在玩信息。

Core 常规设置的「显示好友当前所在信息」按账号保存，默认开启。开关只控制原生面板显示。新版列表让标签与角色名同一行，旧版列表附在原生角色名所在行。显示依据好友是否正在玩无限服，缺失字段显示未知。Forever Mail 在写库前检查 Core 就绪、API15、`friend-presence:1` 和方法。MoP Mail 业务继续沿用原流程。

三端 Core 源清单增加共享读取及显示模块。玩家包加载 `YiboCore.toc`，Core／Mail 的安装名和目标存档身份保持原有约定。Mail 旧文件覆盖到新版后只运行新版的邮件读取流程。Core 按原生面板可用性选入口，每个面板和列表行只安装一次。实机跨客户端显示、开关、保留旧文件覆盖和完整退出恢复待验。
