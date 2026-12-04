# API v15 · 统一角色排序 `character-order:1`

> Core Mists 1.21.0 / Forever 0.11.0 / Retail 0.10.0（API15 不变，schema 12，未发布）。实施记录见 [统一角色排序实施计划 §16](Core-统一角色排序实施计划.md#16-2026-12-03-统一解析器-character-order1)。

## 1. 职责

所有“这个界面用哪种角色顺序”的判断只在 `Core.CharacterOrder` 里完成：账号业务页面、悬停预览、Core 概览与角色档案、YiboMail 收件人角色列表、YiboVault 物品提示范围。比较器仍是 `Core.CharacterSort`（内部模块，不对业务插件公开）。

## 2. 数据模型（`YiboCoreDB.settings.accountView`）

| 字段 | 含义 |
|---|---|
| `characterSort = { mode, direction, pinCurrent }` | **系统排序**。`pinCurrent`（当前角色置顶）只在这里保存。 |
| `pageCharacterSorts[pageID] = nil` | 该页面**跟随系统**（唯一的跟随表示）。 |
| `pageCharacterSorts[pageID] = { mode, direction }` | 该页面**独立排序**；`mode = "custom"` 时不存 `direction`。 |
| `customCharacterOrder` | 全局唯一的自定义顺序。 |

- 页面不能设置 `pinCurrent`，置顶始终跟随系统。
- 读取时不跨层回退：页面记录缺 `direction` 时取该模式默认方向（名称升序、其余降序），**不**取系统方向。
- 非表、`mode = "inherit"`、非法模式、只有 `pinCurrent` 的记录都视为跟随，并在读取时清理为 `nil`；Core 自有页面（`overview`、`characters`、`settings`、`about`、`help`）的记录总是被清理。

## 3. 接口

| 方法 | 说明 |
|---|---|
| `Resolve(pageID)` | 返回 `{ mode, direction, pinCurrent, source = "system"\|"page", system = { mode, direction, pinCurrent } }`。`pageID` 为 `nil`／`"*"` 时解析系统排序本身。 |
| `Apply(characters, pageID)` | 返回新数组（不改输入）和解析结果。自定义模式自动带上全局自定义顺序。 |
| `ApplySystem(characters)` | 等同 `Apply(characters, nil)`；Mail 收件人使用。 |
| `GetSystem()` | 系统排序副本。 |
| `SetSystem(value)` | 规范化后写入系统排序；有实际变化时通知一次。 |
| `SetPage(pageID, { mode, direction })` | 写入页面独立排序；忽略 `pinCurrent`。`nil`／`"inherit"`／与系统相同的值（自定义与自定义视为相同）都存为跟随。Core 页面返回 `nil` 不写入。 |
| `FollowSystem(pageID)` | 页面恢复跟随（写 `nil`）。 |
| `ResetAllPages()` | 所有页面恢复跟随，返回清除的独立排序数；有清除时通知一次。 |
| `ListOverrides()` | 所有有效独立排序（含当前未加载插件的页面），已注册页面按导航顺序在前。每项 `{ pageID, mode, direction, title, registered }`。 |
| `IsInternalPage(pageID)` | Core 自有页面判断。 |
| `FormatValue(sort)` | “最近登录 ↓”／“自定义”（自定义不显示方向）。 |
| `NotifyChanged(scope, reason)` | 内部写入后调用；自定义顺序编辑也通过它通知。 |

## 4. 变化通知 `CHARACTER_ORDER_CHANGED`

- 负载：`(scope, { scope, reason })`。`scope = "*"` 表示系统排序或自定义顺序改变（所有跟随页面和系统消费者受影响）；`scope = pageID` 表示只有该页面的独立排序改变。
- 每次有效写入恰好一次；写入相同值、重复跟随、空的“全部恢复”不通知。
- 读取时清理无效记录不通知（清理前后的解析结果相同）。
- Core 订阅后在下一帧合并刷新当前页面／悬停（一帧最多一次）。YiboMail 收件人只在 `scope == "*"` 时失效候选缓存。YiboVault 提示范围按有序角色 ID 生成缓存键，顺序变化即为新键，无需订阅。

## 5. 兼容的 AccountView 接口

| 旧接口 | 现行为 |
|---|---|
| `GetDefaultCharacterSort()` | = `GetSystem()` |
| `GetPageCharacterSort(pageID)` | 跟随 → `{ mode = "inherit" }`；独立 → `{ mode, direction, pinCurrent }`（`pinCurrent` 为系统值） |
| `GetEffectiveCharacterSort(pageID)` | 形状不变，`inherited = (source == "system")`，另含 `source` |
| `SetDefaultCharacterSort(value)` | = `SetSystem` |
| `SetPageCharacterSort(pageID, value)` | = `SetPage`（忽略 `pinCurrent`，`"inherit"` = 跟随）；Core 页面返回 `nil` |
| `ResetPageCharacterSort(pageID)` | = `FollowSystem`，写 `nil` |
| `CycleCharacterSort` | 已删除（无调用方） |

`BuildContext` 的 `context.characterSort` 增加 `source`。业务页面仍只按 `context.characters` 的顺序渲染，不得再次排序。

## 6. 界面

- 业务页面标题栏：跟随时“角色排序：跟随系统（最近登录 ↓）”，独立时“角色排序：等级 ↓ · 本页”。窄窗依次退为“跟随系统（…）”／“等级 ↓ · 本页”／“最近登录 ↓”，按钮宽度不超过窗口宽度的 30%（最小 110）；悬停提示始终给出完整文字和说明。
- 下拉第一项“跟随系统（当前：…）”，之后是各模式和方向；自定义没有方向。
- 概览与角色档案：下拉只有“跟随系统（当前：…）”和“在设置中修改系统排序…”，后者打开「设置 › 角色与排序」，不会改动系统排序。
- 「设置 › 角色与排序」：系统排序三项控件，以及“页面独立排序”列表（每行“页面：值 · 恢复跟随系统”）和“全部恢复跟随系统”。列表为最小实现，批次 C 再重新设计。

## 7. 迁移（schema 12，`Migrations.CleanPageCharacterSorts`）

纯表操作、可重复执行（第二次返回 0、不改任何值）：

1. `pageCharacterSorts` 非表 → 重建为空表。
2. 非表记录、`inherit`、非法模式、空键／`"*"`、Core 页面键 → 删除（跟随）。
3. `seen` → `custom`；自定义只保留 `{ mode = "custom" }`。
4. 其余模式保留 `mode`，`direction` 非法或缺失时取**模式默认值**（不取系统值）。
5. 删除 `pinCurrent`。
6. 与**当前**系统 `mode + direction` 相同（自定义对自定义）→ 删除（自动跟随）。

`Validation` 不再因 `pageCharacterSorts` 中的非表记录拒绝整份存档，改由迁移清理。

## 8. 版本要求与已接入调用处

| 消费方 | 接入 | 最低要求 |
|---|---|---|
| Core AccountView（`BuildContext`、标题栏、设置工作台） | `Apply`／`Resolve`／`SetSystem`／`SetPage`／`FollowSystem`／`ResetAllPages`／`ListOverrides` | — |
| Core 角色档案 | 直接使用 `context.characters` 的顺序，不再二次排序 | — |
| YiboMail 1.5.3-api1 / 0.4.14-api1 收件人角色列表 | `ApplySystem`；订阅 `CHARACTER_ORDER_CHANGED("*")` | `character-order:1`，缺失时提示升级 Core 并停止初始化 |
| YiboVault 提示范围 | 仍用兼容接口 `GetEffectiveCharacterSort("vault-items")` + `CharacterSort:Sort`，结果与解析器一致 | 无变化；下次修改该文件时迁移到 `Apply` |
