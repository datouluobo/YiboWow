# API15 好友所在信息

`friend-presence:1` 由 Core 提供。首个消费方为 YiboMail Forever `0.4.11-api1`。Core 负责读取好友当前游戏会话、规范化可读字段和在 O 键好友列表中显示信息。Mail 负责通讯录准入、角色快照、阵营确认和投递规则。

| 接口 | 返回 |
| --- | --- |
| `Core.FriendPresence:UsesTitleFriends()` | 当前客户端是否启用游戏内新版好友。 |
| `Core.FriendPresence:ReadFriends(allowEmpty)` | 新数组。每项包含仅本次登录可用于关联的 `sessionID`、`titleFriend` 和当前在线无限服会话数组 `games`。离线好友的 `games` 为空。 |
| `Core.FriendPresence:DescribeGame(game)` | 从原生会话构造独立结果，供 Core 显示使用。 |
| `Core.FriendPresence:ReadPrimary(index)` | 指定原生好友序号的主会话。兼容现代账号信息和经典好友面板的原生读取。 |

会话字段包括 `target="Forever"`、`name`、`realm`、`faction` 和 `ruleset`。缺失字段返回 `nil`。规则集值为 `PVE` 或 `PVP`，取自活动状态的规则集段或明确的服务器标识。会话序号和 ID 不可用作跨登录身份。名单失败时返回 `nil` 和 `unavailable`、`not-ready` 或 `incomplete`。只有传入 `allowEmpty` 才把零人采样认定为空名单。快照只反映读取时点，不保存 BattleTag、实名或历史在玩信息。

Core 常规设置的「显示好友当前所在信息」按账号保存，默认开启。暴雪原生新版列表让标签与角色名同一行，旧版列表附在原生角色名所在行。无限服 Core `0.13.1` 起，同一开关也控制 EllesmereUI 10.0.7 自建列表里的信息行，标签排在原有地点和备注前。显示依据好友是否正在玩无限服，缺失字段显示未知。Forever Mail 在写库前检查 Core 就绪、API15、`friend-presence:1` 和方法。MoP Mail 业务继续沿用原流程。

内部显示状态 `Core._private.friendPresenceUI:GetDisplayStatus()` 返回 `shown`（已挂接暴雪列表或正在使用已接入的 EllesmereUI 列表）、`covered`（原生 ScrollBox 透明且未接入覆盖它的列表）或 `not-loaded`（本次登录的好友列表尚未加载）。开关打开且状态为 `covered` 时，「常规」页显示提示。无限服适配器在 Core 就绪后对 EllesmereUI 的好友行绘制接口安装一次后置钩子，依据当前行的战网账号信息复用 Core 格式化。开关变化时通过 EllesmereUI 自己的刷新接口重绘。EllesmereUI 未安装或所需接口缺失时继续使用暴雪列表入口及原有遮挡提示。

三端 Core 源清单增加共享读取及显示模块。玩家包加载 `YiboCore.toc`，Core／Mail 的安装名和目标存档身份保持原有约定。Mail 旧文件覆盖到新版后只运行新版的邮件读取流程。Core 按原生面板可用性选入口，每个面板和列表行只安装一次。实机跨客户端显示、开关、保留旧文件覆盖和完整退出恢复待验。

## 多端好友来源

Forever Core `0.13.2` 提供 `friend-presence:2`，仍使用 API15。`ReadFriends` 保持原有接口，游戏会话附带原生 `sameRegion`。`ReadRelationships(allowEmpty)` 保持相同的就绪、完整性与返回结构，并补充以下字段。MoP 和 Retail 继续提供版本 1。

| 字段或方法 | 含义 |
| --- | --- |
| `row.directName` | 已接受的 `Title` 关系所返回的原生默认密语目标。缺失、受限时留空。用户昵称和游戏会话角色名保持各自的语义。 |
| `row.battleNetFriend`／`row.battleTag` | 战网好友的关系类型及可读取的完整 BattleTag。地址和会话 ID 维持各自的用途。Core 不持久保存战网身份。 |
| `game.sameRegion` | 原生 `isInCurrentRegion` 的可读结果，资料缺失时留空。 |
| `ReadLocalRuleset()` | 读取本机无限服规则标记，返回 `PVE`、`PVP`、`RP`、`RP-PVP`、`HARDCORE` 或未知 `nil`。 |

Mail `0.4.16-api1` 写库前检查版本 2 和新增方法，通过原生关系及会话生成选人名单。Mail 在本地保存以 BattleTag 关联的已确认角色资料，完整名单确认关系移除后淘汰。观看好友列表时所用的界面与此查询独立，EllesmereUI 的绘制、分组和昵称均无需安装才能查询。[暴雪原生密语目标调用](https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua)

| 来源 | 关系范围 | 适配边界 |
| --- | --- | --- |
| 传统角色好友 | 当前角色，走 `C_FriendList` 或该目标已有的原生兼容入口。 | MoP Mail 已消费此来源。若有共同读取需求，由 Core 提供来源与就绪状态，Mail 仍拥有其它角色历史快照和候选并集。 |
| `Title` 游戏好友 | 需要对方接受的游戏内关系。Forever 用户已确认同账号小号共享。 | 检查本机目标和 `C_BattleNet.AreTitleFriendsEnabled()`。跨规则集和其它 WoW 子账号的共享边界按实测登记。 |
| 战网好友 | 战网关系，可有多个游戏会话。 | 按原生好友级别和会话所属目标读取。存在好友关系时，即使没有在线 WoW 会话也保留该关系的状态。 |

Core 按目标和原生开关选择读取入口。零人、未就绪、读取失败和来源不可用是不同状态。目标适配层读取原生字段，共享接口提供来源、关系作用域和可用会话，业务插件按用途消费。同一关系能否作为邮件候选、游戏角色地址怎样匹配及邮件能否投递由 Mail 负责。账号范围的 Title 数据与按角色存储的旧名单分别处理。需要扩展现有契约时，登记能力版本并保持现行调用方的兼容性。[Mail 多端通讯录设计](../../Docs/YiboMail-产品边界与开发路线图.md#多端好友来源设计)
