# YiboCore API v16 · 悬浮显示与统一项目菜单（`floating-display:1`、`business-item-actions:5`）

2026-12-17 · Core Mists 1.27.0 / Forever 0.17.0 / Retail 0.14.0，API16，schema 13 · 状态：**代码完成，三端离线通过；实机待验；未发布** · 台账：[CAP-023](Core-公共能力迁移台账.md#cap-023-悬浮显示-floating-display1)、[CAP-008](Core-公共能力迁移台账.md#cap-008业务项目主动添加)

设计来源（权威）：[Core 悬浮显示设计方案](Core-悬浮显示设计方案.md) §3（数据契约）与 §4（统一项目操作菜单）；实施计划：[文件级实施计划 §1.2](../../Docs/悬浮显示与行动中心重做-文件级实施计划.md)。

## 1. 悬浮显示 `floating-display:1`

Core 负责悬浮框的保存、排布、外观、格式化、刷新调度和角色解析；业务插件提供读数和可选的框模板。契约摘要如下，字段细节以设计方案为准。

| 项目 | 摘要 | 详细 |
| --- | --- | --- |
| PinRef | `{ providerID, itemType, objectID, variant?, scope }`，scope 为 `character`（Core 稳定角色 ID）、`current`（跟随当前角色）或 `account`。由业务生成，Core 序列化后作为同框去重键。业务永远收不到 `current`，Core 先解析为当前角色 | [§3.2](Core-悬浮显示设计方案.md#32-固定引用-pinref) |
| `display.readings` v1（Provider） | `Search`／`Describe`／`Read`，可选 `Validate`。自 v1.1 可选 `FrameTemplate({}) → { name, refs }`，每来源一个本地化名称和有序非空 PinRef 数组，仅限本来源；旧 Core 忽略。内容页只展示已连接且支持的来源，点击重新核验注册、引用、重复和容量后一次写入普通框。以 `templateProvider` 保存来源，复制不继承；重复使用只显示并选中，不重置内容。缺失或失败不建框。Read 批量 ≤ 60，只读业务已有缓存 | [§3.3](Core-悬浮显示设计方案.md#33-provider-契约-displayreadings-v1) |
| Reading | `status`（ok／unrecorded／stale／notApplicable／error）、`kind`（count／progress／state／text）、值、`readyAt`、`tone`、`observedAt` 等；格式化由 Core 统一负责 | [§3.4](Core-悬浮显示设计方案.md#34-读数结构-reading)、[§3.5](Core-悬浮显示设计方案.md#35-状态的显示规则) |
| 刷新 | 业务调用 `Contracts:NotifyChanged`，可带 `characterIDs`／`objectIDs`／`labels`；同帧合并，同一来源两次 Read 至少间隔 0.5 秒，隐藏的框不读 | [§3.6](Core-悬浮显示设计方案.md#36-刷新与性能) |
| 保存与上限 | `settings.floatingDisplay`（账号级）；最多 10 个框，每框 12 项，合计 40 项；只保存 PinRef 和标题快照，不保存数值 | [§3.7](Core-悬浮显示设计方案.md#37-保存结构) |
| `display.feeds` v1（Provider） | 动态内容框：`Describe`／`GetRows`／可选 `Activate`；一个提供者对应一个 Core 自动提供的框 | [§3.8](Core-悬浮显示设计方案.md#38-动态内容框-displayfeeds-v1供行动中心中枢使用) |
| 单框外观（2026-12-18 增补） | `Core.FloatingFrames:GetAppearance(frameID, key?)`、`Core.FloatingFrames:SetAppearance(frameID, key, value)`，见下文 | [§7.1](Core-悬浮显示设计方案.md#71-外观) |
| 外观设置组件（2026-12-18 增补，`floating-settings:1`） | `Core.FloatingSettings:BuildAppearanceEditor(parent, frameID, options)`、`OpenAppearance(frameID)`、`FF:OpenAppearanceSettings(frameID)`、`FF:ResolveCollapsedIcon(frameID, automatic)`，见 §1.3 | [§5](Core-悬浮显示设计方案.md#5-core-设置页)、[§6.7](Core-悬浮显示设计方案.md#67-收缩2026-12-17-新增) |

### 1.0 `floating-display:2`：FeedRow 受益角色与强调（2026-12-19，Core Mists 1.28.0／Forever 0.18.0／Retail 0.15.0，API16 内向后兼容）

Forever 实测「此处」行全是白字：「为 暴风、雷霆」的角色名由提供者拼进文字，而 Core 为测宽会清除行文字里的颜色码。v2 让提供者把这些放进结构字段，由 Core 上色：

| 字段 | 说明 |
| --- | --- |
| `forWhom` | 可选，Core 角色 ID 列表（规则同 `who`，最多 8 个）。Core 在行文字后显示「为 <角色>」，角色名按职业色；不认识的 ID 显示原 ID |
| `emphasis` | 可选，`text` 中的一段纯文字（NPC 名、地点名）。Core 以强调色画它在文字里第一次出现的位置；不在 `text` 中则忽略 |

提供者用 `Core:HasCapability("floating-display", 2)` 判断：有则只传字段、不把名字写进 `text`；没有则照旧把名字写进文字（v1 Core 忽略未知字段，不报错）。YiboTaskHub 1.0.0 是首个使用方。

### 1.1 单框外观读写（2026-12-18 增补，API16 内向后兼容）

业务插件需要改自己框的某个外观项时（例如行动中心的「中枢图标大小」），通过这两个函数读写，不要直接改 `settings.floatingDisplay`。动态框的 frameID 用 `Core.FloatingFeeds:FindFrame(providerID)` 查得（返回 `frameID, frame`；框尚未创建时返回 nil）。

| 函数 | 说明 |
| --- | --- |
| `FF:GetAppearance(frameID)` | 完整外观：单框覆盖 → 全局默认外观 → Core 默认值，已规范化。未知 frameID 返回全局默认 |
| `FF:GetAppearance(frameID, key)` | 只返回其中一项的规范化值 |
| `FF:SetAppearance(frameID, key, value)` | 写单框覆盖（`frame.appearance[key]`），规范化后保存并立即重绘该框；返回保存后的规范化值。数值按范围钳制（`collapseSize` 16–64 并取整像素、`fontScale` 0.8–1.5、`alpha` 0.3–1、`backgroundAlpha` 0–1、`maxRows` 1–30），枚举和布尔必须合法。`value = nil` 删除单框值，回到全局默认。失败返回 `nil, code`：`unknown-frame`、`unknown-key`、`invalid-value` |
| `FF.COLLAPSE_SIZE_RANGE` | `{ 16, 64 }`，收缩图标尺寸范围，供设置滑条使用 |
| `collapseIcon` 取值 | 游戏图标文件 ID（正整数）或贴图路径；`nil` 删除单框值（继承全局默认）；`false`（2026-12-18）表示单框明确使用「自动」，即使全局默认指定了图标。`GetAppearance` 对 `false` 报告 `nil` |

示例（YiboTaskHub `Common/Settings.lua`）：

```lua
local frames = Core.FloatingFrames
local frameID = Core.FloatingFeeds:FindFrame("YiboTaskHub:hub")
if frameID then frames:SetAppearance(frameID, "collapseSize", 40) end   -- 收缩成 40 px 图标
```

Core「悬浮框 · 外观 › 收缩与图标」与业务写入的是同一个保存值，两处显示始终一致。单框覆盖表被清空时自动删除（`frame.appearance = nil`），该框重新完全继承全局默认。

### 1.3 外观设置组件与深链（2026-12-18 增补，`floating-settings:1`）

设置工作台把悬浮显示拆为「悬浮框 · 内容」（目标 `floating`）和「悬浮框 · 外观」（目标 `floatingAppearance`）。业务插件不要自绘收缩图标、尺寸等外观控件，复用 Core 的组件：

| 函数 | 说明 |
| --- | --- |
| `Core.FloatingSettings:BuildAppearanceEditor(parent, frameID, options?)` | 在业务设置面板 `parent` 中渲染该框的外观控件（与「悬浮框 · 外观」页同一套行、写入和继承显示），返回 `editor, height`；失败返回 `nil, code`（`unavailable`、`unknown-frame`）。`options`：`width`、`sections`（`"text"`／`"layout"`／`"collapse"`／`"conditions"` 的列表）、`noHeadings`、`afterChange()`。重复调用复用同一组控件 |
| `Core.FloatingSettings:GetEditorRow(editor, settingKey)` | 取组件中的一行（`floating.appearance.<key>` 等），供测试和宿主使用 |
| `Core.FloatingSettings:OpenAppearance(frameID?)`／`OpenContent(frameID?)` | 打开对应设置页并选中该框；`OpenAppearance` 传 `Core.FloatingSettings.DEFAULTS_ID` 选中全局默认。战斗中与其他设置入口一样被拒绝 |
| `FF:OpenAppearanceSettings(frameID?)` | 同 `OpenAppearance`，收缩小图形右键菜单「外观…」使用 |
| `FF:ResolveCollapsedIcon(frameID, automatic?)` | 返回 `icon, source, cropped`：收缩小图形实际绘制的图标；`automatic = true` 时返回不指定 `collapseIcon` 时的「自动」图标。`source` 为 `appearance`／`describe`／`item`／`owner`／`core` |

收缩图标的「自动」顺序（2026-12-18 修订）：指定的 `collapseIcon` → 动态框 `Describe` 返回的 `icon`（插件自己的图标，如行动中心 `YiboTaskHub\Media\YiboTaskHubIcon-32`）→ 第一项／第一行的 `icon` → 来源插件目录图标 → Core 图标。只有游戏图标（文件 ID 或 `Interface\Icons\...`）裁掉内置边框，插件媒体图标完整绘制。

示例（YiboTaskHub `Common/Settings.lua`「中枢外观」）：

```lua
local editor, height = Core.FloatingSettings:BuildAppearanceEditor(parent, hubFrameID,
    { sections = { "collapse" }, noHeadings = true, width = 420 })
```

新版 Core 以 `FrameTemplate({profiles=true})` 表示能切换清单；未传时来源仍返回兼容清单。响应可附 `profileKey`（稳定 ASCII 字符串）、`profileName`（本地化）和 `legacyRefs`（旧默认序列）。来源在配置变化时通知 `labels=true`；Core 按键切换模板框的有序 `items`，仅缓存手改清单，按引用和顺序识别旧默认。无此扩展仍用原单清单。内容页搜索该来源时透传 `profileKey`，`Describe` 可给 `templateTitle` 作为本来源模板内的短名，不影响普通固定项。当前清单受单框与总数上限约束。重置仅替换当前配置项目，不动框级设置。

Alt 的收缩和关闭按钮覆盖展开框第一行右侧；不插行、不重排、不补偿锚点，松开恢复文字。战斗仅收缩。

### 1.2 按住 Alt 移动（2026-12-18 增补）

普通状态下按住 Alt（战斗外）拖动框体、行或收缩小图形即可移动整个框，吸附与九宫格锚点保存与编辑摆放相同（`Core.FloatingLayout`：`AltMouseDown`／`AltMouseUp`／`BeginAltDrag`／`OnAltReleased`／`CancelAltDrag`／`CanAltMove`）。业务不需要接入；动态框同样适用。不移动的点击仍交给原有点击（动态框 `Activate`、收缩小图形展开）。见设计方案 §6.6。

## 2. 统一项目操作菜单 `business-item-actions:5`

### 2.1 绑定

```lua
local ok = Core:CheckAPIVersion(16) and Core:HasCapability("business-item-actions", 5)
Core.BusinessItemActions:Bind(control, {
    owner = addonName,
    GetIntent = function() return intent end,       -- 可选；等同 payloads.actionCenter
    payloads = {                                    -- v5 新增，可选
        pin = function() return pinRef end,         -- 返回 nil 表示该格不可固定
    },
    label = "铁矿石",                               -- 可选：菜单标题中的项目名（字符串或返回字符串的函数）
    reservedButtons = { LeftButton = true },
    ctrlLeftSafe = true,                            -- 原有
})
control:SetScript("OnClick", function(self, button)
    if Core.BusinessItemActions:Handle(self, button) then return end
    -- 原点击行为
end)
```

- `GetIntent` 和 `payloads` 至少提供一个，否则返回 `nil, "invalid-binding"`。payloads 的值都必须是函数。两者都提供时，`GetIntent` 就是 `payloads.actionCenter`。
- v1～v4 的调用方式不变：只给 `GetIntent` 的绑定会自动获得菜单，菜单里只有行动中心一项。`menuPlacement`、`compactTooltip`、`menu = false`、`ConfigureCtrlLeft`、`Unbind`、`Invoke`、`GetOptions`／`SetOptions`、`GetGesture`／`SetGesture`、`GestureLabel` 的签名均不变。

### 2.2 可用性（按操作判断）

| 操作 | 可用条件 |
| --- | --- |
| `actionCenter`（加入行动中心） | `Core.Addons:IsFeatureAvailable("action-center")`，并且绑定有 intent |
| `pin`（固定到屏幕） | 绑定有 `payloads.pin`，返回值能规范化为合法 PinRef，并且该 `providerID` 已注册 `display.readings` v1（经 `Core.FloatingReadings` 判断） |

- 任意一项操作可用，绑定就生效：手势弹出菜单，并消费这次点击。
- 一项都不可用时，`Handle` 返回 false，原点击照常执行；不显示提示行，也不显示悬停按钮。
- `IsAvailable()` 表示是否有任何一项操作就绪；`IsAvailable(control)` 表示该绑定是否有可用操作。`Matches(button)` 要求有操作就绪，且手势完全匹配。

### 2.3 手势

| 模式 | 触发 | 结果 |
| --- | --- | --- |
| `middle`（默认） | 鼠标中键 | 弹出菜单 |
| `ctrlLeft` | Ctrl＋左键 | 弹出菜单；`ctrlLeftSafe` 和 `ConfigureCtrlLeft` 的规则不变 |
| `menu` | 悬停时右上角出现 `...` 按钮，点击 | 弹出菜单 |

- 手势**只弹出菜单**，不直接添加。v4 的「再按一次取消」已移除，移除目标改在行动中心里操作。
- 已保存的 mode 值直接沿用，不需要迁移。不支持 Shift＋左键。
- 悬停按钮使用 ASCII `...`：中文客户端字体常缺 `⋯` 字形，会显示为空方块。缺参数时仍临时显示该按钮。

### 2.4 菜单

单例菜单框，锚定在鼠标位置，点击外部或按 Esc 关闭。

```
星河 · 铁矿石                    （标题：角色 · 项目，能确定时才显示）
──────────────
加入行动中心…                    （已加入时：[勾] 在行动中心查看）
──────────────
固定到屏幕                >      [勾] 指定 星河   ┐ 仅当 PinRef 指向当前角色时显示
                                 跟随当前角色     ┘ 单选，默认「指定」
                                 ─────
                                 [勾] 日常读数    点击切换加入／移除
                                 新建悬浮框…
```

- 标题中的角色取自 intent 的 `scope.characterID` 或 PinRef 的 character scope；项目名取自 Bind 的 `label`，或 intent 的 `title`／`label`。
- 加入行动中心沿用 `Invoke`：参数齐全时直接 Add 并给出提示；缺参数时调用 Configure 打开补参面板；已存在的目标则 Locate。已加入时菜单项变为「在行动中心查看」，点击即 Locate。
- 固定到屏幕：子菜单列出全部普通悬浮框，已包含该 PinRef 的框打勾。如果 PinRef 指向当前角色，以 `current` scope 加入的同一项目也算已固定。新建悬浮框时默认命名为「新悬浮框 N」，并把项目加入新框。达到上限（框、每框项目或总项目）时，用 `Core:Print` 给出一行简短提示。
- 勾选状态使用原生 `UI-CheckBox-Check` 纹理，子菜单箭头使用 ASCII `>`。
- 操作注册表（`Core.ItemActionsMenu`）仅供 Core 内部使用，本期不对外开放。

### 2.5 提示与标记

- `TooltipLines(lines, control)` 生成的手势行：「中键：项目操作」「Ctrl+左键：项目操作」，菜单模式为「右上角 ...：项目操作」。项目已固定时，再加一行「已固定：<框名、框名>」。重复调用不会叠加。
- 已加入行动中心的金色折角／青绿圆点标记逻辑不变（`LookupItems`）；只有含 intent 的绑定才绘制标记。

### 2.6 消费方检查

```lua
if not (Core:CheckAPIVersion(16) and Core:HasCapability("business-item-actions", 5)) then
    -- 不提供 payloads.pin；原有 v1～v4 绑定照常工作
end
```

只使用 v1～v4 功能的插件不需要修改。需要提供固定功能的业务插件，除检查上述版本外，还需检查 `floating-display:1` 并注册 `display.readings` v1。

## 3. 验证

- `lua YiboCore/_NonRelease/Tests/ItemActionsMenuSpec.lua`：三端真实清单，234 项。
- `lua YiboCore/_NonRelease/Tests/AddonAvailabilitySpec.lua`：按操作判断可用性，106 项。
- 实机待验：菜单的位置、层级、Esc 和点击外部关闭，中文字体下的显示效果，安全控件的 Ctrl＋左键。
