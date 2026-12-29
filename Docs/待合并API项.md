# 待合并 API 项

记录「有价值但不值得单独升级 Core Public API」的能力。下次确实需要升级 Core API 时，先核对本表，按证据逐项决定是否纳入，避免为小功能单独升级。

- 本表只是候选清单，不代表已承诺实现；纳入时按 `AGENTS.md`「能力契约与生命周期」补齐契约文档，并更新 [Yibo 插件 API 与能力总览](Yibo插件API与能力总览.md) 与 [Core 公共能力迁移台账](../YiboCore/Docs/Core-公共能力迁移台账.md)。
- 纳入某次 API 升级后，把该项移到「已纳入」并注明 API 版本；放弃的项目移到「已放弃」并写明原因。

2026-12-29：[双端发布](无限服适配与发布验收台账.md)仍为 API16。按 [DEV-039](DEV-039-业务能力声明与发现.md) 独立评审 P-001、P-003，不并入能力发现排期。

## 待合并

| 编号 | 提出日期 | 能力（暂定名） | 需求与用途 | 为什么不单独升级 | 来源 |
|---|---|---|---|---|---|
| P-001 | 2026-12-19 | `release-notes-view:1` | 业务插件「关于」页放一个「查看本插件更新说明」按钮，直接打开 Core 更新说明窗口并定位到该插件。按能力判断有没有，没有就不显示按钮。 | 不是必需。第一版只在 Core 侧栏「帮助与信息」组提供总入口，玩家可以在那里看全部插件的更新说明。[侧栏](../YiboCore/UI/AccountView.lua)已有 `release-notes`，未见定位能力注册。 | [玩家更新说明规范](玩家更新说明规范.md) |
| P-002 | 2026-12-20 | `profession-profile:2`（专业分支） | Core 专业档案增加分支字段（工程侏儒／地精、锻造护甲／武器及铸斧／铸锤／铸剑、制皮龙鳞／元素／部族），登录时识别并存储，供 Roster（替换手动「现状」分支）等插件读取。没有该能力时消费方退回手动。 | 先要取证：Forever／Mists 如何可靠识别分支（已学法术或其它 API），未取证前定不了契约。分支需求目前仅见 Roster；[Forever 档案](../YiboCore/Forever/Professions.lua) 与 Roster 仍用 `profession-profile:1`。未见双端识别实测，[B-002](待修问题.md) 的分支计数不算识别证据。**2026-12-20 用户决定：放到下次 Core API 升级时一起做；升级前必须先完成 Forever（及 Mists）分支识别实测。若到升级时仍未实测，先提醒用户，不要直接纳入。** | [Roster 规划 13.3](../YiboRoster/产品讨论与开发方向.md#133-发展方向)、[DEV-016](后续开发任务清单.md) |
| P-003 | 2026-12-25 | `item-tooltip:1`（物品 Tooltip 协调） | 统一挂一次物品 Tooltip（Forever／Retail 的 Item 数据后置回调，Mists 等旧架构的 `OnTooltipSetItem` 与对比、链接帧），按渲染去重，再按注册顺序分发给各业务提供者追加行，并负责背包槽位上下文和刷新。业务插件只注册「物品 → 追加行」的回调。现有独立挂钩：YiboVault（持有数量）、YiboTransmog（外观状态、可出售）、[YiboCrafting 商人配方](../YiboCrafting/Common/MerchantRecipeDisplay.lua)（另有 Spell 回调）；YiboLegacy 同类需求待核。 | 各插件自挂钩子目前可用，同时启用时只是各自追加、行序不固定，没有功能错误；单独为此升级 Core API 不划算。下次升级时评估收拢 Transmog `Common/ItemHooks.lua`、Vault `Tooltip.lua` 与制造的物品挂钩；[B-014／015](待修问题.md) 来源及收藏规则仍归幻化。 | [Transmog 物品提示实施记录](../YiboTransmog/产品讨论与开发方向.md#物品提示实施记录2026-12-25)、[Core 多端公共能力方向](../YiboCore/Docs/Core-多端公共能力与界面提升方向.md) |

## 已纳入

（暂无）

## 已放弃

（暂无）
