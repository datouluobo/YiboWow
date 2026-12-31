# YiboMounts

2027-01-01 Forever 0.4.0（待发布）：从 Core「收藏与图鉴」打开[坐骑图鉴与收藏统计](Docs/无限服全量坐骑图鉴与联动方案.md)。本机同账号分别登录联盟和部落后，按最后可信记录合并收藏；重登对应阵营可更新，`/ymt unknown` 查看覆盖与采集时间。收藏不代表当前角色可骑或可买。部分来源与模型缺失，可在工作台关闭模型。单体与整合包请只选一种方式管理同一目录。

2026-12-17 开发中：[双端提示统一方案](Docs/双端提示统一方案.md)。Mists 1.1.0／Forever 0.3.0 改为强依赖 Core API 15，提供名称、来源、费用和收藏状态开关；客户端验收待完成。以下旧版本说明按原日期理解。

2026-12-12：[Forever 0.1.0](Docs/Forever-0.1.0-实施记录.md)（无限服开发版，代码完成、离线通过、实机待测）。源码清单 `YiboMounts_Forever.toc`，存档 `YiboMountsForeverDB`；只根据原生坐骑收藏显示收藏状态，需要 YiboCore；来源目录为空，待实证后补充。

2026-12-12：[多目标分层](Docs/多目标分层-实施记录.md)（1.0.5，无功能变化）。源码 Mists 清单为 `YiboMounts_Mists.toc`，默认 `YiboMounts.toc` 只做缺目标提示；玩家包仍只含 `YiboMounts.toc`。Mists 实机回归待测。

2026-10-30：[性能修复](../Docs/其它插件-性能修复-2026-10-30.md)将收藏查询与索引归入 `Mists/CollectionState.lua`，保留实时收藏/阵营核实。当前版本只支持 Mists，误目标在写库前停止；独立来源提示与设置存档保持，新加载字节实机待验。

> 文档状态更新（2026-10-16）：现有功能已由用户确认实机验收收口。当前源码版本与发行证据见[状态总览](../Docs/仓库当前状态总览.md)，后续任务见[延期清单](../Docs/后续开发任务清单.md)。下文旧版本的开发／待验收描述按其原日期理解；当前版本渠道状态没有明确证据时保留待核对。

YiboMounts is a lightweight World of Warcraft addon that provides compact mount acquisition information through in-game tooltips. Chinese and English bilingual.

## Current Scope

YiboMounts displays mount source information in the following locations:

- The player's buff auras
- The target's buff auras
- The tooltip of a mouseover unit
- Tooltips in the Mount Journal
- Mount or mount-spell links in chat

Mount source details may include dungeons, bosses, vendors, factions, achievements, quests, events, difficulty requirements, reputation requirements, prices, class restrictions, and faction restrictions.

YiboMounts requires YiboCore API 15 and uses its shared settings workbench.

---

# YiboMounts

YiboMounts 是一款轻量级《魔兽世界》插件，通过游戏内 Tooltip 提供紧凑的坐骑获取来源信息。中英双语。

## 当前功能范围

YiboMounts 会在以下位置显示坐骑来源信息：

- 玩家的 Buff 光环
- 目标的 Buff 光环
- 鼠标指向单位的 Tooltip
- 坐骑面板（Mount Journal）中的 Tooltip
- 聊天框中的坐骑或坐骑法术链接

坐骑来源信息可能包括副本、首领、商人、阵营、成就、任务、活动，以及难度、声望、价格、职业和阵营等限制条件。

YiboMounts 需要 YiboCore API 15，使用 Core 的账号语言和统一设置工作台。


## 行动中心主动添加（2026-10-10 工作树）

当前入口审查为不适用：提供Tooltip来源说明，没有业务收藏管理目标控件；未来新增收藏入口及采集后再接入。

实际契约、自动化与客户端待验收范围见 [实施与验证](../Docs/行动中心-主动添加实施与验证.md)。

## 图标资源（2026-10-14）

当前图标为 `Media/YiboMountsIcon`：默认TGA为64px，插件列表使用128px TGA；PNG提供16/24/32/64/128/512/1024px，母版为312px透明位图。版本、统一缩放和验证范围见[系列资源记录](../Docs/Design/Yibo系列Logo-20261014/README.md)。

![YiboMounts 图标](Media/YiboMountsIcon-128.png)
