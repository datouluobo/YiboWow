# YiboHunterPets 更新日志

## Forever 1.1.0／Mists／Retail 2.1.0（2026-12-23，代码完成，实机待验，未打包）

2026-12-25 正式服用户确认实测完成，MoP 野兽提示待验。

- MoP 接入 OnTooltipSetUnit，按家族匹配随身及兽栏记录，支持设置开关。

- 正式服接受 Vehicle 类型的 NPC 编号，仍须匹配兽栏才显示拥有。正式服实测完成，移除临时提示诊断命令及计时采样。

- Mists／Retail 通过「全部猎人」进入总表，移除重复按钮。正式服标明召唤技能锁定和同编号重复行。野兽提示按随身、兽栏合并，移除角色和槽号，正式服在单位回调和窗口显示后核对最终文字，补回被覆盖的已拥有提示。随身栏保留已锁空位，不计入宠物。进世界、换宠及离开兽栏后独立复读随身列表，两次一致且非空才保存，寄存列表保留原采集时间。账号页、预览和拥有提示共用投影。
- Retail 优先读取提示数据中的野兽 GUID，缺失时再读取单位 GUID。仍只显示有同 NPC ID 记录的正向匹配。

DEV-018。详见 `Docs/改版进度.md`。

- Forever：技能总表页新增「技能总表／按区域」页签（`Forever/Zones.lua`）。按区域汇总当前猎人未学的野外等级，区域内按等级去重计数；待确认单列，不算可学；追踪优先；当前区域可置顶。视图与置顶按账号存 `settings.view`、`settings.pinCurrentZone`。搜索、只看追踪适用，猎人、宠物类过滤在该视图隐藏。
- Mists／Retail：离线兽栏猎人下拉新增「全部猎人」账号总表（`Stable/OfflinePetAccount.lua`），同 `displayID` 标重复，搜索可匹配猎人名。
- Retail：野外 Tooltip「同种已拥有」（`Stable/OfflinePetTooltip.lua`、`Retail/TooltipEvidence.lua`），按 `UnitGUID` NPC ID 对兽栏 `creatureID`；证据不足不显示，从不显示「未拥有」；业务设置开关默认开。Mists 暂无可靠匹配依据（兽栏无 NPC ID，同一宠物 `displayID` 实测不稳定），不显示该行。
- B-005：`Forever/Page.lua`、`Stable/OfflinePetPage.lua` 角色名显式 `nameMode = "short"`。
- 离线测试 12 项通过（新增 `OfflinePetAccountSpec`，扩展 `TrackingSpec`），三目标 `-ValidateOnly` 通过。

## Mists／Retail 2.0.1（2026-12-15）

- 正式服更新至 12.1.7，并随原生兽栏的宠物信息更新事件补读。额外兽栏槽返回同一只宠物两次时合并重复记录，恢复离线兽栏采集。
- MoP 同步提升版本号，继续随对应目标包提供存档交接入口。

## Mists／Retail 2.0.0（待验收）

- 猎宠图志（原 Beast Paths）承接隐兽寻踪 1.11.0 的路线、离线兽栏与维护功能。英文路线功能名统一为 Hunter Pet Routes。
- 首次更新时启用旧目录的迁移入口，导入路线、兽栏与维护存档。确认导入并完整退出保存后，可以移除旧插件目录 `YiboBeastPaths`。
- 主命令改为 `/ypt`，过渡期沿用 `/ybp`。两端各使用对应的安装包。

## Forever 1.0.3（2026-12-19）

- 「去哪学」为黑海岸的森林陆行鸟标注「实测可教尘雾之云 1 级」。「猎人」一列按所选角色显示掌握状态。

## Forever 1.0.2（2026-12-13）

- 复用隐兽寻踪 Logo，更新插件列表、Core 账号页以及小地图、Broker 和内置信息条入口的图标。

## Forever 1.0.1（2026-12-13）

首个公开版本，以新名「猎宠图志」发布。

- 技能总表：Forever 全部 31 项宠物技能、152 个等级，分别列出猎人是否学会，以及随身、兽栏 1、兽栏 2 三只宠物的状态。
- 去哪学：训练师技能标明「宠物训练师」；野外技能列出所有会教的野兽，含名字、族系、等级、区域和坐标。
- 过滤：搜索、来源、猎人已学／未学、宠物、宠物状态、宠物等级、只看追踪，可组合，状态会保存。
- 追踪：可追踪猎人学会某级，或指定宠物学会某级；悬停按猎人列出追踪项和全部学习地点。
- 野外 Tooltip：可教等级按未学、已学、追踪、待确认分色，五项显示内容可在设置中分别开关。
- 地图：装有 TomTom（含 Waypoint Tracker）、WaypointUI 或 HandyNotes 时可一键标注，并可清除本插件放置的导航点。
- 需要 YiboCore（API15）。存档为账号级，按角色分别保存，只记录猎人。
- 数据来源 Tamed、AllTheThings、pfQuest（均为 MIT）及客户端数据，详见 NOTICE.txt。
