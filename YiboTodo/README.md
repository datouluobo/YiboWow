# YiboTodo — 账号待办

当前 MoP 源码版本为 **1.5.0**，需要 **YiboCore API14** 和所需能力。暗月及节日使用 Core 日历查询，周期和历史完成记录继续由 Todo 管理。[更新日志](CHANGELOG.md)

> 文档状态更新（2026-10-16）：现有功能已实机验收收口；任务文本与相关原文识别的完整英文适配见DEV-001。当前源码版本与发行证据见[状态总览](../Docs/仓库当前状态总览.md)，后续任务见[延期清单](../Docs/后续开发任务清单.md)。下文旧版本的开发／待验收描述按其原日期理解；当前版本渠道状态没有明确证据时保留待核对。

旧版 1.2.3 要求 **YiboCore API13**，并检查 `localization:1`、`account-view:2`、`character-identity:1`、`character-name-format:1` 与 `account-entry:2`。它把已支持的专业冷却、农场操作、日常和特殊活动放进按角色组织的账号矩阵，可用 `/ytd` 打开。

## 功能

- 按监控项目查看各角色的专业冷却与下一次可制作时间。
- 记录农场操作观测；未采集或观测不足时显示待确认。
- 追踪诺米日常、烹饪／钓鱼／珠宝加工日常、纳特三鱼及支持的特殊活动。
- 支持布林顿 4000、开放期暗月马戏团等账号或角色活动。
- 通过图标与状态提示当前可处理、冷却中、准备核对材料或待确认。
- 当前角色适用时，可点击已支持的物品、诺米和专业操作；受保护的游戏动作由安全按钮执行。

监控项目由设置选择。部分信息只在角色实际进入相关专业、任务或场景后才能观测；未见记录不等于已完成或未解锁。冷却就绪不证明材料齐全。农场状态依据已支持的操作观测，不是完整的实时作物扫描。

## 可选行动中心集成

Todo 通过 Core Provider 输出来源任务，供兼容版本的 YiboTaskHub 读取。行动中心目标增强仍独立检查 API v12 与 `business-item-actions:1`；Todo 当前基础功能要求 API14。集成状态、能力版本与验收范围见 [更新日志](CHANGELOG.md)及 [行动中心 Todo 接入记录](../Docs/行动中心-Todo全量接入.md)。

### 行动中心机会来源（2026-12-18，1.5.0 工作树，未发布）

新版行动中心（YiboTaskHub 1.0）读取 `action.opportunities` v1.0 来源 `YiboTodo:opportunities`（`Opportunities.lua`），需要 Core API16 与 `business-providers:1`，较旧 Core 下静默不注册。

| 关注类型 | 内容 | 范围与优先级 |
| --- | --- | --- |
| `YiboTodo:todo-current` | 当前角色未完成的日常、周常、特殊活动（诺米、农场并入此类），每项一条，`baseKey = "todo:<项目 ID>"` | 当前角色；3 小时内重置为 1 并带 `expiresAt`（重置时间），否则 2 |
| `YiboTodo:cooldown-ready` | 就绪的专业冷却（含按重置推算的「预计可用」） | 当前角色每个冷却一条，优先级 1；其他角色每个角色一条，明细列出冷却，优先级 2 |
| `YiboTodo:todo-others` | 其他角色重置前未完成的项目，每个角色一条，明细最多 6 行 | 其他角色；24 小时内有项目重置为 2，否则 3 |

- 每类每次最多 3 条；只读账号页同一份缓存快照，遵守监控设置、Core 隐藏角色与 Todo 等级筛选。
- 未知不算未完成：状态未知、来源未观察到该角色、从未在任务日志出现过的日常（旧世日常、半山烹饪）、未观察到的角色特殊日常、从未领取过的布林顿，均不产生提醒。
- 触发 `login`、`reset`；Todo 记录变化后结果确有改变才 `NotifyChanged`，到达优先级边界时再通知一次。不声明 `bags`、`zone`：没有任何投影依赖背包或所在区域。
- `openSource` 打开 Todo 页面并定位到该角色行与项目列。
- 旧 `action.todo` v1 三个来源（`YiboTodo:profession-cooldown`、`YiboTodo:nomi`、`YiboTodo:activities`）保持注册，TaskHub 1.0 已不读取，但 `ActionIntegrationSpec` 与 `GoalTargets`（`action.targets`）仍依赖其投影。
- 离线验证：`lua YiboTodo/Tests/OpportunitiesSpec.lua`（真实 Core Mists、Todo TOC 与 TaskHub 1.0）；实机待验。

## 状态与发布

1.2.3 修复暗月完成记录因周期键分钟偏差而漏读的问题；2026-10-20 用户确认重载后钓鱼正确显示完成。离线回归已通过，完整退出恢复、周四重置及正式包干净／覆盖安装仍待对应实机或发行检查；尚未发布。详见[专项记录](../_NonRelease/YiboTodoDarkmoonCycle/README.md)。

1.2.2 的现有功能已由用户于2026-10-16确认实机验收收口；任务文本与相关原文识别的完整英文适配延期，见[DEV-001](../Docs/后续开发任务清单.md)。当前版本发行状态待核对，旧版本说明保留在[更新日志](CHANGELOG.md)。插件不把未知或过期来源推断为待办已完成。

## 图标资源（2026-10-14）

当前图标为 `Media/YiboTodoIcon`：默认TGA为64px，插件列表使用128px TGA；PNG提供16/24/32/64/128/512/1024px，母版为312px透明位图。版本、统一缩放和验证范围见[系列资源记录](../Docs/Design/Yibo系列Logo-20261014/README.md)。

![YiboTodo 图标](Media/YiboTodoIcon-128.png)
