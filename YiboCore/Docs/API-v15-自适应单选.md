# YiboCore API v15 · 自适应单选（`adaptive-choice:1`）

2026-12-03 · 状态：v1 实机通过（YiboLegacy 0.1.3 挑战分类）；v2 角色类型工作树已实现，三端离线通过，实机待验 · v1 首个使用方：YiboLegacy Forever 0.1.3 · v2 使用方：YiboBuilds、YiboVault、YiboMail

## 职责

同一组单选项，宽度够时显示为一排分段按钮（与业务页签同一 `view` 样式），宽度不够时自动改为 Core 下拉框。与账号矩阵的角色列一样：先按完整内容测量，放得下就全部展开，放不下才收起，标签不截断。业务插件只提供选项、当前值和回调，并告诉控件本次可用宽度；切换、测宽、选中同步和下拉菜单由 Core 负责。

适用于二级分类、视图切换、筛选维度等「选一个」的场景。宽时角色名单、窄时角色下拉的角色选择用 v2 角色类型（见下文）；只需要一个角色下拉时仍用 `CreateDropdown(..., "character")`；一级业务页签仍用 `CreateBusinessTabs`。

## 版本检查

```lua
if not (Core:CheckAPIVersion(15) and Core:HasCapability("adaptive-choice", 1)
    and type(Core.UITheme.CreateAdaptiveChoice) == "function") then
    -- 提示升级 YiboCore，停止依赖该控件的初始化
end
```

API 版本仍为 15（新增能力，不改变已有接口），按能力版本判断是否可用。

## 用法

```lua
local choice = Theme:CreateAdaptiveChoice(parent, {
    height = Theme.Size.standard,   -- 可选，默认 Size.standard
    minTabWidth = 0,                -- 可选，单个分段按钮最小宽度
    dropdownMinWidth = 160,         -- 可选，下拉框偏好最小宽度
    dropdownMaxWidth = 260,         -- 可选，下拉框最大宽度
    options = { { value = "all", label = "全部 1/65" }, ... },  -- 可选，也可稍后 SetOptions
    onSelect = function(value, option) end,
})
choice:SetOptions(options)          -- 计数变化时重设标签
choice:SetValue("all")
choice:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
local mode, usedWidth, height = choice:Layout(availableWidth)   -- 每次刷新调用
```

| 方法 | 说明 |
| --- | --- |
| `SetOptions(options)` | `{ value, label }` 列表。多余的旧按钮隐藏；下拉菜单同步。 |
| `SetValue(value)` / `GetValue()` | 分段按钮选中态与下拉显示值始终一致。`SetValue` 不触发回调。 |
| `Layout(width)` | 按 `width` 选择呈现，返回 `"tabs"` 或 `"dropdown"`、实际占用宽度和高度；业务按返回高度排下一行。 |
| `GetMode()` | 最近一次 `Layout` 的结果。 |
| `GetTabsWidth()` | 分段按钮整排所需宽度（每项 = 标签宽 + `Space.md × 2`）。 |
| `GetDropdownWidth(available)` | 下拉显示最长标签所需宽度，夹在 `dropdownMaxWidth` 与可用宽度之间。 |
| `SetOnValueChanged(callback)` | 替换回调，签名 `(value, option)`。 |

## 行为

- **切换条件**：整排分段按钮所需宽度 ≤ 可用宽度时为分段按钮（恰好相等也算放得下），否则为下拉框。没有选项时不显示空的分段行。
- **测宽**：用 Core `MeasureText`（正文字号）测量每个标签，与 `CreateBusinessTabs` 的按钮宽度规则一致，所以同一页面的一级页签和二级选择视觉对齐。
- **下拉宽度**：显示最长标签所需宽度，不超过 `dropdownMaxWidth`，也不超过本次可用宽度；切到分段按钮时关闭已打开的菜单。
- **回调**：用户点击分段按钮或下拉选项后先更新值、再调用 `onSelect(value, option)`；`SetValue`、`SetOptions`、`Layout` 不触发回调。
- 不保存任何设置；当前值由业务页面持有。

## 失败与兼容

- 旧 Core 没有该能力时，业务插件在初始化前检查到缺失即提示升级并停止依赖它的功能，不保留本地「宽则页签、窄则下拉」的并行实现（AGENTS.md 公共能力收归规则）。
- 控件只用公开的 `CreateButton("view")` 和 `CreateDropdown`，不修改它们的已有行为，已有调用方不受影响。

## 测试

`lua YiboCore/_NonRelease/Tests/AdaptiveChoiceSpec.lua`（Mists／Forever／Retail 三端各 24 项，共 72 项）：能力与方法注册、宽时为分段按钮且逐个相接、点击回调与选中同步、恰好放得下仍为分段、少 1 单位转为下拉、下拉宽度上限与可用宽度夹取、下拉选择回写分段选中态、选项减少时隐藏旧按钮、无选项不显示空行、无 Lua 错误。

## 已接入

| 插件 | 版本 | 调用处 | 状态 |
| --- | --- | --- | --- |
| YiboLegacy | Forever 0.1.3 | 挑战页二级分类（全部 / 职业 / 专业 / 冒险 / 地下城 / 团本 / PvP，带已获/总点数） | 实机通过（2026-12-03，约 814 宽切换为下拉） |
| YiboBuilds | Mists 1.6.4 / Forever 0.3.4 | 角色名单 ↔ 角色下拉（v2 角色类型） | 离线通过，实机待验 |
| YiboVault | Mists 1.5.2 / Forever 0.9.2 | 仓库所有者名单 ↔ 角色下拉（v2 角色类型） | 离线通过，实机待验 |
| YiboMail | Mists 1.5.2 / Forever 0.4.13 | 收件箱 / 历史的角色名单 ↔ 角色下拉（v2 角色类型） | 离线通过，实机待验 |

## v2：角色类型（`adaptive-choice:2`，Core 1.18.0 / 0.8.0 / 0.7.0）

2026-12-03 用户决定把 Builds、Vault、Mail 的窄窗角色切换迁入本控件。角色名单与分段按钮不同：名单是竖排的，而且每行带业务数据（等级、邮件数、风险、仓库），所以 Core 不画名单行，只接管其余部分。

```lua
if not (Core:HasCapability("adaptive-choice", 2) and type(Theme.CreateAdaptiveChoice) == "function") then
    -- 提示升级 YiboCore，停止初始化
end
local picker = Theme:CreateAdaptiveChoice(parent, {
    kind = "character", dropdownWidth = 240, menuPageSize = 8,
    listMinWidth = nil,          -- 可选；默认 Theme.Geometry.characterRosterMinWidth
    onSelect = function(characterID, option) end,
})
picker:SetOptions({ { value = id, label = name, class = "DRUID" }, ... })
picker:SetValue(selectedID)
picker:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
local mode, width, height = picker:Layout(availableWidth)            -- 按宽度判断
local mode = picker:Layout(availableWidth, { compact = true })       -- 页面按内容自行判断
-- 名单行点击：picker:Select(characterID)，与下拉选择走同一个 onSelect
```

| 方法 | 说明 |
| --- | --- |
| `Layout(width, { compact })` | 返回 `"list"` 或 `"dropdown"`。`list` 时下拉隐藏、占用高度 0，页面显示自己的名单；`dropdown` 时显示 Core 角色下拉（职业色、分页菜单），返回其宽度和 `Size.standard` 高度。没有角色时不显示下拉。`width` 省略时沿用上一次的宽度（选项在布局后才更新的页面使用）。 |
| `Select(value, option)` | 名单行点击时调用：更新当前值、同步下拉并调用 `onSelect`。 |
| `IsList()` / `GetMode()` | 最近一次布局结果。 |
| `SetOptions` / `SetValue` / `GetValue` / `SetOnValueChanged` | 同 v1。 |

v1（分段按钮）行为与测试不变；`adaptive-choice:2` 同时满足 `HasCapability("adaptive-choice", 1)`。

**迁移后不再保留**的本地实现：各插件自建的 `CreateDropdown(..., "character")` 名单替代控件及其显示／隐藏判断。各插件仍按自己的内容决定何时收起（Vault Forever 依据格子列数，Mail 在总览页不收起），通过 `compact` 传入。

测试：`lua YiboCore/_NonRelease/Tests/CharacterChoiceSpec.lua`（三端各 17 项，共 51 项）；使用方：Mail `WorkspaceSpec`（真实 Core 控件，窄窗下拉／宽窗名单）、Vault `StoragePageCreateSpec`、Builds `Core13Spec`（缺少 `adaptive-choice:2` 时提示升级并停止）。
