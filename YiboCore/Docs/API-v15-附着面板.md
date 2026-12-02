# YiboCore API v15 · 附着面板（`attached-panel:1`）

2026-12-01 · 状态：工作树已实现，离线通过，三端实机待验 · 视觉与交互：[UI 准则 8.4](UI视觉系统与页面准则.md#84-附着面板attached-panel12026-12-01) · 尺寸：[尺寸契约 11.1](Core-0.3-窗口尺寸与溢出契约.md#111-附着面板尺寸attached-panel1) · 首个使用方：[YiboNPCInteract](../../Docs/YiboNPCInteract-产品规划.md#31-npc-面板入口合并自原-121)

## 职责

在暴雪原生窗口（宿主）旁放一个入口按钮和一块可展开的面板。Core 负责按钮、面板外框、标题栏、关闭、滚动、空态、展开方向、跟随宿主、宿主关闭后的保留和 Esc；业务插件只声明宿主、图标、文案和宽度，并用 Core 控件在内容区渲染行。附着面板不修改宿主自身的任何区域，也不执行受保护操作。

## 版本检查

```lua
if not (Core:CheckAPIVersion(15) and Core:HasCapability("attached-panel", 1)
    and type(Core.AttachedPanel) == "table" and type(Core.AttachedPanel.Register) == "function") then
    -- 提示升级 YiboCore，停止依赖附着面板的功能
end
```

## 注册

```lua
local handle = Core.AttachedPanel:Register("YiboNPCInteract.npc", {
    addonName = "YiboNPCInteract",                  -- 必填，多个按钮的排序键
    hosts = { "GossipFrame", "QuestFrame" },        -- 必填，全局框体名或框体
    render = function(handle, content, width, host) -- 必填，返回内容高度
        -- 用 Core 控件在 content 中布局，宽度为 width
        return contentHeight
    end,
    icon = "Interface\\AddOns\\YiboNPCInteract\\Media\\Icon",
    title = function(handle, host) return npcName end,
    tooltipTitle = "YiboNPCInteract", tooltipText = "…", disabledText = "…",
    emptyText = "暂无已知任务",
    width = 300,                                    -- 240–420，越界取边界
    isAvailable = function(handle, host) return true end,
    keepOnHostHide = true,
    onExpand = function(handle, host) end, onCollapse = function(handle) end, onDetach = function(handle) end,
})
```

- `title`、`tooltipTitle`、`tooltipText`、`disabledText`、`emptyText`、`width` 可为值或函数；函数出错按未提供处理。
- 同一 `id` 重复注册返回已有句柄。宿主尚未创建（按需加载的暴雪插件）时，Core 在 `ADDON_LOADED` 上重试，全部解析后停止监听。
- `render`、`isAvailable` 出错时不抛出：`render` 退回空态，`isAvailable` 视为不可用，均只在聊天框报告一次。

## 句柄

| 方法 | 说明 |
| --- | --- |
| `Expand()` / `Collapse()` / `Toggle()` | 展开或收起；`Collapse` 同时清除「下次自动展开」偏好。同一宿主展开一个面板会先收起其它面板。 |
| `Close()` | 结束本次显示，保留展开偏好（业务结束本次上下文时用）。 |
| `Refresh()` | 宿主或业务数据变化后重新判断可用性、排列按钮并重绘内容。 |
| `SetEnabled(enabled)` | 业务功能关闭时隐藏按钮和面板。 |
| `IsExpanded()`、`IsDetached()`、`GetHost()`、`GetContent()`、`GetPanel()` | 查询状态。 |

## 行为

- 按钮在宿主上沿之外、右对齐宿主右上角（原生关闭键正上方），与宿主留 `hostGap`；多个业务按 `addonName` 字母序，第一个占右上角，其余以 `buttonGap` 向左延伸。宿主向左右加宽不影响该位置（2026-12-02 用户报告：换皮的两列商人窗口）。宿主不可见、尺寸为零或边缘不可读时不显示。
- 宿主上沿距屏幕上沿不足「按钮尺寸 + 安全边距」时，按钮退回旧位置：宿主外沿顶端、向下堆叠，侧别同面板。
- 面板侧别按宿主会话决定一次：按钮在上方时，右侧放得下最宽面板就直接贴在宿主右侧，否则左侧，与宿主顶端对齐、不再让出按钮位置；按钮退回侧边时，右侧需求含按钮，面板在按钮外侧。宿主显示期间不翻转，下次显示重新判断。
- `Refresh()` 会复查宿主：宿主已隐藏（例如 OnHide 钩子被替换对话框的 `SetScript` 清除）时按宿主关闭处理。
- 高度 = 标题栏 + 内边距 + 内容高度，上限为屏幕安全高度；超出时内容区按缩去滚动沟槽后的宽度重新渲染并显示 Core 滚动条。
- 宿主关闭：默认面板随之关闭并记住展开偏好，下次宿主出现时自动展开；`keepOnHostHide` 时面板脱离宿主留在原屏幕位置，可拖动，加入 Esc 关闭列表，`×` 或 Esc 结束。宿主再次出现时重新贴回。
- 面板与宿主同 strata、更高 frame level；按钮和面板不继承宿主缩放。

## 测试

`lua YiboCore/_NonRelease/Tests/AttachedPanelSpec.lua`：75 项（2026-12-01 增加按钮随侧别移到左侧、宿主会话重新判断；2026-12-02 按钮改到宿主上方：有意修改按钮锚点、面板偏移、左侧时按钮位置、堆叠方向和剩余按钮槽位的断言，新增宿主加宽跟随、同排堆叠、上沿不足回退侧边（右／左、面板在按钮外侧、边界值）），覆盖版本与能力、注册校验、按钮位置与层级、提示、展开收起、空态、宽度夹取、左右侧别与不翻转、溢出与沟槽、宿主关闭后保留／Esc／重新贴回、多按钮排序与互斥、可用性与错误隔离、零尺寸宿主、上沿回退、延迟宿主解析。

## 同批能力：主窗口标题栏控件（`account-title-control:1`，2026-12-02）

不属于附着面板，随 API15 同批发布，API 版本号不变。业务页面在 `Refresh(instance, context)` 中调用 `context:SetTitleBarControl(control[, width])`，可在标题栏放一个紧凑控件（例如暂停/恢复图标按钮）；此前只在悬停预览生效，现在主窗口同样生效。

```lua
if Core:HasCapability("account-title-control", 1) then
    context:SetTitleBarControl(instance.pauseButton)   -- 主窗口和悬停预览都用这一行
end
-- 不需要时：context:ClearTitleBarControl()
```

- **位置**：主窗口放在窗口自身的排序 / 设置 / 关闭按钮组左侧（间距 `Space.sm`）；有同排的范围切换栏时放在其左侧；悬停预览保持原位（标题栏右缘）。
- **标题避让**：Core 在选择标题层级（UI 准则 6.3：插件名+版本 → 插件名 → 页面名 → 无图标页面名 → 空）时扣除控件宽度，控件不会和标题重叠。
- **生命周期**：每次页面刷新前 Core 先清除上一页的控件，页面需要时在本次 `Refresh` 中重新放置；切换页面、进入设置工作台时自动隐藏。控件的父框体由 Core 改为标题栏，业务插件不要自行锚定。
- **一个页面一个控件**；控件由业务插件用 Core 控件（`Theme:CreateButton` 等）创建。
- **测试**：`lua YiboCore/_NonRelease/Tests/TitleBarControlSpec.lua`（三端，48 项）：能力注册、主窗口位置、与窗口按钮共存、宽控件降低标题层级、清除、切页隐藏、悬停预览原位。首个使用方：YiboNPCInteract 暂停按钮（`YiboNPCInteract/_NonRelease/Tests/ForeverSpec.lua`）。
