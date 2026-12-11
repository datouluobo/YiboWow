# YiboCore API v15 · 数据图表（`charts:1`）

2026-12-10 · 状态：工作树已实现，三端离线通过（`ChartsSpec` 234 项），实机待验，未发布 · 首个使用方：YiboTransmog Forever（总览页） · 规范：[UI 准则第 16 节](UI视觉系统与页面准则.md#16-数据可视化与图表2026-12-10)

## 职责

Core 统一提供图表配色和图表控件，所有业务插件共用，不得自建图表配色或绘制代码。业务插件只提供数据、分类键和标签；配色、色阶、增减表达、空状态和区域复用由 Core 负责。

图表只用于「总体怎样、变化如何、构成如何」。逐条比较或需要操作的内容，继续用表格与矩阵。

## 版本检查

```lua
if not (Core:CheckAPIVersion(15) and Core:HasCapability("charts", 1)
    and type(Core.UITheme.CreateChartKPI) == "function") then
    -- 提示升级 YiboCore，停止依赖图表的页面初始化
end
```

API 版本仍为 15（新增能力，不改变已有接口），按能力版本判断是否可用。加载文件 `UI/Charts.lua` 紧跟 `UI/Theme.lua`，Forever、Mists、Mainline 三个目标清单都已加入。

## 颜色 token

`Theme.Colors.chart`，取值见规范 16.3–16.5：

| token | 用途 |
|---|---|
| `c1`–`c8` | 分类色，按分类键登记，不按名次分配 |
| `other`／`unknown` | 「其他」合并项／「未知」 |
| `ramp1`–`ramp5` | 顺序色阶，accent 色相 20%／35%／50%／68%／85% |
| `up`／`down` | 增加（accent）／减少（warning 琥珀）；红色不表示减少 |

## 分类登记

```lua
Theme:RegisterChartCategory(domain, key, slot)   -- slot: "c1".."c8" / "other" / "unknown"
local r, g, b, a = Theme:GetChartCategoryColor(domain, key)
local slot = Theme:GetChartCategorySlot(domain, key)
local level = Theme:GetChartHeatLevel(value, thresholds)   -- 0–5，默认阈值 {3, 7, 12, 18}
```

- 数字形式的键按数字保存，`"2"` 与 `2` 是同一个键。
- 未登记的键、未知域或无效槽位一律返回 `unknown`。
- 共享域由 Core 预登记，跨插件同一概念同一颜色。已预登记的域如下：

| 域 | 键（`Enum.TransmogSource`） | 槽位 |
|---|---|---|
| `transmog-source` | 2 任务 | c1 |
| | 4 世界掉落 | c2 |
| | 3 商人 | c3 |
| | 8 专业制造 | c4 |
| | 1 副本首领 | c5 |
| | 7 成就 | c6 |
| | 10 商栈 | c7 |
| | `unknown` | unknown |

新共享域或新键先在 Core 登记，业务插件不得自行登记共享域。

## 控件

所有控件都是 `Theme:CreateChartX(parent, opts)`，返回对象：

- `:GetFrame()`：控件根框体，由业务插件定位。
- `:SetData(data)`：重绘；区域按池复用，反复调用不新增多余区域。
- `:IsEmpty()`：上次数据是否为空；为空时隐藏全部图形，只显示 `opts.emptyText`。
- `:GetRegionCount()`／`:GetUsedRegionCount()`：供测试核对复用。

通用选项为 `emptyText`、`width`、`height`。

| 控件 | 数据 | 主要选项 |
|---|---|---|
| `CreateChartKPI` | `{ title, value, delta = { value, label }, lines = { ... } }`。增量显示 `↑ +n`（up）／`↓ -n`（down）／`±0`（muted）。`:GetSparklineHost()` 返回底部固定子框体 | `valueSize`、`sparklineHeight` |
| `CreateChartSparkline` | `{ values = { ... } }`，折线加末点 | `color`（默认 c1） |
| `CreateChartBarList` | `{ rows = { { label, value } }, max?, columns = 1 或 2 }`，0 值行弱化；未给 `height` 时按行数定高 | `rowHeight`、`labelWidth`、`valueWidth`、`color` |
| `CreateChartColumnLine` | `{ columns = { ... }, line = { ... }, xLabels = { { index, text } }, highlightLast }`。历史柱 c1 38%，当前柱满强度；累计线 c2 加末点；3 条 `matrixLine` 虚线；左轴为柱刻度，右轴为线刻度 | `axisLeft`、`axisRight` |
| `CreateChartComposition` | `{ domain, segments = { { key, label, value } } }`。100% 堆叠条加图例（颜色、名称、数量、%）。按数值排序，超过上限时保留前 5 段，其余合并为「其他」。`:GetSegments()` 返回实际绘制的段 | `maxSegments`（默认 6）、`otherLabel`、`legendColumns`、`barHeight` |
| `CreateChartHeatmap` | `{ columns = { ... }, rows = { { label, values, deltas, span, spanNote } }, totals }`。0 不填色、数字弱化；其余按阈值取 ramp1–5，ramp4 起深色文字；正增量显示小号 `+n`（up）；`span` 行一格横跨所有列并显示 `spanNote` | `thresholds`、`labelWidth`、`rowHeight`、`totalLabel` |

「其他」「合计」默认文字来自 Core 语言资源 `CORE.CHART_OTHER`／`CORE.CHART_TOTAL`。

**不提供**：环形图（WoW 无原生弧形绘制，暂缓，规范 16.2）。

## 分享卡片

规范 16.7 的 `Core.Share:Open(spec)` **尚未实现**，`charts:1` 不包含。首个使用方 YiboTransmog 需要分享时，再按真实需求增加能力 `share-card:1`。在此之前，业务页面不显示「分享卡片」按钮（不支持的控件不创建）。

## 失败与默认行为

- 数据缺失或为空：显示空状态文字，不画空坐标轴。
- 单个值不是数字：按 0 处理，不报错；业务插件应先把「未知」与 0 区分开，未知值不要传入图表。
- 无 `frame:CreateLine` 的客户端：水平和垂直线段用细纹理绘制；斜线退化为单点。三个目标的实机效果待验。

## 验证

- `lua YiboCore\_NonRelease\Tests\ChartsSpec.lua`：234 项通过，覆盖 Forever、Mists、Mainline 三个清单的加载顺序、分类颜色、6 种控件、增量箭头与颜色、「其他」合并、空数据和区域池复用。
- `AdaptiveChoiceSpec` 回归 72 项通过。
- 实机：三个目标均未验证。

## 使用方

| 插件 | 状态 |
|---|---|
| YiboTransmog Forever | 待接入（总览页） |
