# YiboTaskHub — 行动中心

技术名 `YiboTaskHub`，英文名 Action Hub。版本 **1.1.2（Mists / Forever）**。设计见 [行动中心重做方案](../Docs/行动中心-重做方案.md) 与 [文件级实施计划 §3](../Docs/悬浮显示与行动中心重做-文件级实施计划.md#3-p2-行动中心骨架taskhub-10)，变更见 [CHANGELOG](CHANGELOG.md)。

## 目标与存档

| 清单 | Interface | 存档 |
| --- | --- | --- |
| `YiboTaskHub.toc` | 50504, 16001 | 无，只加载 `Common/TocHint.lua` 提示缺目标 |
| `YiboTaskHub_Mists.toc` | 50504 | `YiboTaskHubMistsDB` |
| `YiboTaskHub_Forever.toc` | 16001 | `YiboTaskHubForeverDB` |

旧 `YiboTaskHubDB` 不读不写。依赖 YiboCore API16 与 `business-providers:1`、`floating-display:1`、`business-item-actions:5`；不足时提示升级并停止，不建存档。

## 模块

- `Common/Needs.lua`：需求库与备忘；提供 `action.demands` v1.1（Add、Configure、Locate、Lookup、LookupItems、Update、Query），通过来源的 `action.targets` 规范化与评估。
- `Common/Context.lua`：统一采集上下文与触发合并（时钟与计时器可注入）。
- `Common/Interests.lua`、`Common/Opportunities.lua`：消费 `action.opportunities` v1 来源，缓存、预算、去重、分组，`Subscribe(cb)` 输出快照。
- `Common/Snooze.lua`：忽略与稍后提醒、区域屏蔽、恢复与 7 天清理。
- `Common/HubFeed.lua`：`display.feeds` v1 来源 `YiboTaskHub:hub`（Core 动态内容框），机会 → 行，左键标点或打开来源，右键菜单；服务于需求的行，悬停 detail 附带该需求的建议路线。
- `Common/HubPanel.lua`：中枢面板「现在／需求／关注」三页；需求展开显示建议路线；可按角色聚焦（汇总页跳转）。
- `Common/Routes.lua`：建议路线。每次调用即时从带 `needID` 的机会串联，按种类（买 → 学 → 做 → 取 → 寄）再按来源给的 `step` 排序；不保存；两个有效需求涉及同一物品时标注「与需求 X 共用」。
- `Common/Summary.lua`：Core 账号窗口只读汇总页 `taskhub`，「全部角色」（按最值得登录排序）与「全部备忘」（按角色分组）；点击行跳到中枢面板对应位置。
- `Common/Notify.lua`、`Common/MapPin.lua`、`Common/Settings.lua`：聊天提示与闪烁、地图标点、设置。
- `Mists/BossTargets.lua`：`task.boss-targets` v1，供 YiboAltoBoss 读取首领需求。
- `Common/Lifecycle.lua`、`Mists|Forever/Bootstrap.lua`：启动门槛与一次性初始化。

「最值得登录」分数 = 3 × 高优先机会 + 1 × 中优先机会 + 2 × 24 小时内过期的机会；低优先不计分；同分按 Core 角色排序。

重开已完成的需求会以 `restart = true` 让来源重新规范化（制作类需求重设计数起点）；暂停后恢复不重设。

`/yth` 打开中枢面板（`/yth needs`、`/yth interests`、`/yth now` 选页），`/yth status` 显示状态，`/yth refresh` 重算全部机会。

## 1.1.2 双端验收

- B-009：登录、添加、恢复需求和来源变更合并调度。检查背包达标后无需手动刷新、一次性需求只完成一次、过期证据不完成、停用来源保留需求及恢复后重算。
- 配合 Core API16 和新版专业制造，检查当前及其他角色的摘要去重、长材料列表、持有人职业色与数量。结构化悬停由 `floating-display:2` 和 `STRUCTURED_TOOLTIP` 启用。
- 双端按 1.1.1 保留旧文件覆盖，核对原需求、偏好、重载及完整退出恢复。用户已确认双端制造建议刷新、材料显示、覆盖更新与重载、完整退出恢复正常。

## 离线测试

在仓库根目录运行 `lua YiboTaskHub/_NonRelease/Tests/<Spec>.lua`：HubFreshStartSpec、NeedsScheduleSpec、NeedsSpec、OpportunitiesSpec、SnoozeSpec、BossTargetsSpec、ActionIntegrationSpec、HubFeedSpec、HubPanelSpec、NotifySpec、RoutesSpec、SummarySpec。业务来源集成见 `_NonRelease/TaskGoalIntegration/`。客户端验收待做。
