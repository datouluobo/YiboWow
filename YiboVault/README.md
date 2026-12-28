# YiboVault

当前源码版本为 Mists `1.7.0-api1` 和 Forever `0.11.0-api1`，需要 Core API15 和 `adaptive-choice:2`（Core Mists 1.18.0／Forever 0.8.0 起）。在 Core API16 上还会为行动中心提供机会来源，见 [行动中心机会来源](Docs/行动中心机会来源.md)。按目标和版本查阅验收及发布状态。[更新日志](CHANGELOG.md) · [无限服验收台账](../Docs/无限服适配与发布验收台账.md)

2026-10-30：[性能修复](../Docs/其它插件-性能修复-2026-10-30.md)将 Mists 悬停范围与当前角色定位改为既有轻量身份；物品/公会/在途查询和存档保持，最低 API13 / character-identity:1 不变。离线通过，新字节实机待验。

2026-10-25：[MoP 发布前检查](Docs/Mists-发布前检查-20261025.md)。MoP `1.2.4-api1` 已列离线、覆盖安装及干净代码目录实机测试通过，本次仅声明手动覆盖安装，尚未发布。正式包与受测运行文件一致性及可发布结论见该记录；CurseForge客户端自动更新未验证。

2026-10-22：[双端采集加载拆分与覆盖更新验收](Docs/双端采集加载拆分与覆盖更新验收.md)。MoP 专用采集／初始化已迁入 `Mists/`，共用支持位于 `Common/`；离线及测试目录覆盖通过，客户端回归待验，功能与存档身份保持原基线。

> 文档状态更新（2026-10-16）：现有功能已由用户确认实机验收收口。当前源码版本与发行证据见[状态总览](../Docs/仓库当前状态总览.md)，后续任务见[延期清单](../Docs/后续开发任务清单.md)。下文旧版本的开发／待验收描述按其原日期理解；当前版本渠道状态没有明确证据时保留待核对。

2026-10-25 MoP 发布候选 `1.2.4-api1`。`1.2.4` 为插件版本，`api1` 为对外 `Items` API 版本。该版本要求 YiboCore 1.12.0 / API 13，并检查 `localization:1`、`business-services:1`、`character-name-format:1`、`basic-input:1`、`item-resolver:1`、`character-identity:1` 与 `account-entry:2`；缺失或版本不足时停止 Vault 初始化并提示升级。Core 的语言、名称、输入、入口和物品显示能力只通过公开接口使用。YiboCurrency 是可选调用方。Vault 通过 Core 发现 `mail.items`，提供方兼容时消费邮件快照及可选在途投影；缺失或不兼容时独立采集。Vault 通过 `vault.items` 提供只读库存查询，Service 契约仍为 `business-services:1`，见 [API v9](../YiboCore/Docs/API-v9-业务服务与刷新.md)。YiboCore 不包含在本插件下载中，仅从其[官方 CurseForge 项目](https://www.curseforge.com/wow/addons/yibocore)获取。

正式版变化见 [更新日志](CHANGELOG.md)。

安装 YiboMail 时，Vault 通过 Core 的 `mail.items` 服务按角色优先使用 Mail 邮箱快照。v1.1 还会把 Mail 成功发件历史中可精确解析到账号角色的物品，显示在收件角色的邮件区域并标记“在途”；收件角色扫描到匹配的发件人和附件后，或发件角色收到匹配的退回邮件后，移除在途投影。该数量单独展示，不计入已持有合计。v1.0 Mail 仍提供收件箱快照，但没有在途增强。Mail 关闭、历史状态或刷新失败但仍有成功快照时，继续使用该快照；成功空邮箱覆盖旧数量。Mail 从未采集该角色、公开接口不可用或不兼容时，使用 Vault 自有缓存。收件箱来源不会重复叠加；主窗口、仓储页、查询 API 与 Tooltip 共用同一投影。兼容 Mail 服务已注册时，Vault 不启动第二套邮箱扫描；服务缺失或注销后恢复独立采集。未安装 Mail 时，Vault 只记录实际扫描到的邮件物品。TOC 变化后需完整退出并重新进入游戏。

收件箱来源联动回归命令：`lua YiboVault/_NonRelease/Tests/MailProviderSpec.lua`。该用例覆盖既有 Mail API、Vault 查询与来源适配器；本次 v1.1 在途扩展尚未运行自动化，需补充角色匹配、在途计数隔离和收件／退回结束状态的验证。客户端联动也待验收。

> 当前状态：背包/装备、Core 账号查询页、个人银行及公会银行已完成首轮客户端检查；AH 正式采集和当前角色明细已通过客户端检查。角色仓储页与容量展示已获用户确认；物品 Tooltip 的 Vault 区块已通过截图核对。Vault 已接入可选 YiboMail.Items v1.1 邮件来源与在途投影；既有收件箱联动测试通过记录不覆盖本次新增逻辑，新增自动化和客户端联动待验收。YiboCurrency 已作为可选公共 API 调用方，并忽略在途数量。

> 仓储视图实施进度：容量快照、只读汇总接口、Core 页面角色浏览与物品 Tooltip 已按 [概念图](Media/YiboVault-Storage-Tooltip-Concept.png) 实现并通过本地 Lua 校验；仓储页与容量展示已获用户确认，Tooltip 的基本显示与数量汇总已获客户端截图验证。新版 Tooltip 行布局与服务器范围设置已通过本地检查，尚待客户端复核。

`0.2.0-test.13-api1` 将 Public API 版本加入插件显示版本与发布包文件名；功能版本和 `Addon.API_VERSION` 仍分别维护。`0.2.0-test.12` 新增 `items.personal-counts` v1 能力与 `GetPersonalCounts` 批量计数接口。个人背包、个人银行按来源独立返回数量与扫描状态；运行时索引跨帧建立，物品代币悬停无需遍历完整物品记录。接口形状及待就绪事件见 [Public API v1 契约](../Docs/YiboVault-Mail-API-v1-契约.md)。

`0.2.0-test.14-api1` 扩展 `GetPersonalCounts`，按扫描状态返回个人装备来源的物品数量，供货币余额合并已装备代币；API 仍为 v1，既有调用方可忽略新增字段。

运行仓库根目录 `Tools/Build-ReleasePackages.ps1 -Addon YiboVault -Target Mists`，或原 `_NonRelease/Tools/Build-ReleasePackages.ps1` 兼容入口，在 `Builds/` 生成 `YiboVault-mists-v<功能版本>-api<API版本>-curseforge.zip` 与一份 `YiboVault-mists-v<功能版本>-api<API版本>-src.<源码及配置摘要>-github.zip`。统一入口校验源 TOC、版本常量、Interface、静态 Lua 引用与语法；CF 包只含目标运行文件和 TGA 图标，GitHub 归档包含公开源码、各目标实现、文档与设计资源。包内 JSON 清单记录源码标识、目标版本和最低 Core API。当前仅配置 Mists；其它目标请求停止。可用 `-Channel CurseForge`、`-Channel GitHub` 单独构建渠道，或 `-ValidateOnly` 只校验计划。旧包按对应渠道/目标移入 `Builds/Archive/YiboVault/`，其它最新产物保留。正式命名与范围见 [目标与发行标识规范](../Docs/多版本目标与发行标识规范.md)。1.2.4候选的升级、依赖、渠道文案见[候选发布说明](Releases/v1.2.4/RELEASE.md)。

YiboVault 是 Yibo 系列的账号物品缓存与查询服务。首轮实现顺序、职责边界及验收门见：

- [Vault／Mail 公共契约](../Docs/YiboVault-Mail-API-v1-契约.md)
- [产品边界与开发路线图](../Docs/YiboVault-产品边界与开发路线图.md)
- [Public API v1 契约](../Docs/YiboVault-Mail-API-v1-契约.md)
- [阶段 0 客户端验证记录](_NonRelease/Docs/Stage0-客户端验证记录.md)
- [阶段 0 契约烟雾测试](_NonRelease/Tests/Stage0ContractSpec.lua)
- [非发布探针索引（按需查找诊断工具）](../Docs/非发布探针索引.md)
- [Core API v6 增量接入指南](../YiboCore/Docs/API-v6-业务插件增量接入指南.md)
- [阶段 1 客户端首轮验证记录](_NonRelease/Docs/Stage1-客户端首轮验证.md)
- [仓储视图与物品悬停规则](Docs/仓储视图与物品悬停规则.md)

正式 Slash 命令已完成全工作区占用检查并冻结为 `/yva`。

## 阶段 1 已实现范围

- `YiboVaultDB` 保存按角色、来源位置分区的背包、装备、个人银行与 AH 快照，以及按公会/页签分区的公会银行快照；不写入 `YiboCoreDB`。
- 登录/进入世界时初始化全量采集；背包在 `BAG_UPDATE_DELAYED` 后按脏 bag 更新；装备在装备变化事件后完整重扫 `1..19` 槽。
- `YiboVault.Items` 提供 API v1 能力检查、范围查询、来源状态、revision 和变更事件；个人银行与 AH 能力仅在对应窗口打开并成功扫描后产生已知快照。
- 查询调用规则已冻结：省略范围只查当前角色；账号和服务器范围排除 Core 隐藏角色；显式角色 ID 可查隐藏角色。覆盖状态统一放在持有者的 `locations` 中；非法参数返回 `nil, errorCode`，不伪装成空库存。详细结构见 API 契约。
- `/yva scan` 重扫当前角色背包与装备，`/yva status` 仅在当前缓存有扫描错误时显示错误。正常扫描不在聊天窗口发送通告。Broker使用 `Media/YiboVaultIcon.tga`（64px），插件列表使用 `Media/YiboVaultIcon-128.tga`，由游戏界面按实际控件尺寸缩放显示；完整PNG尺寸组与312px透明位图母版也保存在 `Media/`。
- Core 负责设置工作台壳、账号页面和角色缓存清理；Vault 使用单一仓储页，顶部按物品名称或 ID 搜索，按公会和职业色角色短名分组，展示名称、位置与合计数量。清空后回到原浏览页。普通浏览保留独立堆叠和各客户端的来源选择，详见[仓储规则](Docs/仓储视图与物品悬停规则.md)。
- 角色按背包、邮件、个人银行、拍卖、装备浏览；公会共享库存按公会页签单独列出。Vault 保存并提供已扫描容量、空位及可识别的包名称/大小组成摘要，Core 继续负责统一页面壳与角色范围。
- 原生物品 Tooltip 追加 Vault 的缓存合计、角色来源图标与公会页签分布。所有角色与公会均保留成功保存过的数量：登录、重载、关闭窗口或刷新失败不隐藏历史快照；只有没有可用快照的来源以 `~` 表示未知，部分邮箱的数量保留并以 `+` 标识下限。主窗口仍展示快照状态，历史来源标为“上次缓存”。悬停复用只读物品查询，服务器范围可在 Vault 业务设置中选为当前或所有服务器，角色准入与排序沿用 Core。
- `/yva open` 打开统一账号视图中的物品总览页；Core 管理的 Broker/小地图入口也指向同一页面。

## 仓储容量接口

`YiboVault.Items:HasCapability("storage.summary", 1)` 已开放。`Items:GetStorageSummary(scope)` 是公共只读接口，`scope` 与 `Items:Query` 相同；完整字段与调用规则见 [API v1 契约](../Docs/YiboVault-Mail-API-v1-契约.md)。结果包含 `characters` 与去重后的 `guilds`；返回有完整扫描记录的角色与公会，也保留可验证的旧版公会页签作为陈旧快照。每个区域有已记录的 `locations`，以及可读取时的 `totalSlots`、`freeSlots`、`completeCapacity`。单位置 `capacity` 可包含 `bagName`、`bagType`。无法可靠读取的容量字段保持 `nil`，不从物品数量推算空槽；`completeCapacity=false` 表示容量数字只覆盖有数据的部分位置。

同内容、同容量、同状态重复扫描不会递增修订；空位、页签名称或覆盖状态变化会在快照提交后递增修订并发出 `VAULT_ITEMS_CHANGED`。

## 拍卖行采集

- 打开 AH 后自动调用本人上架查询；任意页签均可触发，不要求切到“取消”。
- 仅在 `OWNED_AUCTIONS_UPDATED` 响应后提交整份本人上架快照；关闭期间的空返回不会覆盖已有数据。
- 使用 `GetNumOwnedAuctions` 与逐条 `GetOwnedAuctionInfo` 读取本人上架；首次扫描完成后，拍卖行打开期间的后续更新事件仍会刷新快照。逐条记录缺失或读取期间数量变化时保留已有快照。
- 按稳定 `auctionID` 保存首次观测时间与当前剩余时间档位上界；服务端时间超过保守到期点后，自动从 Vault 的 AH 数量移除，并通过既有库存修订通知消费方。该规则只表示不再计入上架，不判断售出或退回；旧快照可在支持的客户端 API 下按最近观测时间补建到期点。
- 仓储页的全局搜索包含 AH 上架物品；角色可在“拍卖上架”储存区查看命中记录，AH 仍由查询 API 与实体库存分开统计。
- 客户端扫描、重复打开和当前角色明细验证见[阶段 1 客户端首轮验证记录](_NonRelease/Docs/Stage1-客户端首轮验证.md)中的“AH 正式接入客户端初测”。


## 行动中心主动添加（2026-10-10 工作树）

物品格可添加角色／固定账号范围的数量目标，一次／持续模式；支持背包、银行、装备、邮件及四者合计，要求全部预期位置覆盖，统一邮件来源计数一次；公会／拍卖目标未接入。

新增强最低 Core API v12 / business-item-actions:1，不足提示升级并停止增强；原基础业务保留既有最低版本，作为旧 Core 兼容例外，无新交互本地回退。整体提高最低版本时收拢此例外。

实际契约、自动化与客户端待验收范围见 [实施与验证](../Docs/行动中心-主动添加实施与验证.md)。

## 图标资源（2026-10-14）

当前图标为 `Media/YiboVaultIcon`：默认TGA为64px，插件列表使用128px TGA；PNG提供16/24/32/64/128/512/1024px，母版为312px透明位图。版本、统一缩放和验证范围见[系列资源记录](../Docs/Design/Yibo系列Logo-20261014/README.md)。

![YiboVault 图标](Media/YiboVaultIcon-128.png)
## 无限服最小适配（2026-10-19）

Forever开发清单现为0.6.0-api1，覆盖当前角色背包／装备／角色银行／邮件附件／本人上架物品及可查看公会银行采集、独立YiboVaultForeverDB、Core账号页面与同快照预览。背包／装备采集、展示与按钮已获实机确认；银行仅打开原生界面时读取，未访问保持未知，关闭后保留过期快照。MoP继续使用1.2.3-api1及原存档、完整来源和仓储页。银行、邮件附件、拍卖行、公会银行与保存恢复待客户端验收，详见[背包装备阶段](Docs/Forever-当前角色物品最小适配.md)、[角色银行阶段](Docs/Forever-当前角色银行最小适配.md)、[邮件附件阶段](Docs/Forever-当前角色邮件附件最小适配.md)、[拍卖行阶段](Docs/Forever-当前角色拍卖行最小适配.md)和[公会银行阶段](Docs/Forever-当前角色公会银行最小适配.md)。

Forever0.6.0-api1新增Mail公开快照可选接入：兼容mail.items提供方存在时停止本地邮件采集，仅投影附件；未注册或不兼容时本地基础功能保留。旧本地缓存休眠保留，不复制Mail权威存档。69项Mail双端／联动检查通过，银行、邮件附件、拍卖行、公会银行均待实机，见[Mail目标记录](../YiboMail/Docs/Forever-最小适配与验收.md)。
