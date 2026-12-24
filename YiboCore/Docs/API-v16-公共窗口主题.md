# API 16 · 公共窗口主题

2026-12-23 工作树，CAP-025，能力 `ui-theme:1`。由 [Core.UITheme](../UI/Theme.lua) 提供，首个提供方为 YiboUI 0.1.0。三端 Core 支持此契约，YiboUI 本轮只在 Mists、Forever 提供配色。仅在 Core 就绪、API 和所需能力通过后调用。

## 数据与生命周期

`Core.Database:GetDB().settings.windowTheme` 在当前目标的账号范围保存窗口偏好，缺省 follow。有效主题由 Core 在当前会话计算，默认 ink。扩展未加载时保留偏好，重启或晚注册后重新匹配。预设只通过 FollowPalette 提交会话选择，不改玩家单独指定的配色。业务插件仍由 Core 控件绘制，不向业务库复制主题。

|Core.UITheme 方法|约定|
|---|---|
|RegisterPalette(owner, id, 1, colors, label)|owner 用技术名，id 为小写字母开头的小写字母、数字或短横线，ink 和 follow 保留。非空颜色表按下列清单校验后复制，label 为会话语言名称，缺省用 ID。返回布尔值。相同 owner 和 ID 重复调用成功，保留首次定义，新定义先注销。跨来源冲突、未知版本或非法颜色返回 false。|
|UnregisterPalette(owner, id)|仅所有者可撤销。撤销后重算，当前不可用时恢复墨，保留玩家偏好。不存在或无权返回 false。|
|FollowPalette(owner, id)|提供者指定当前预设主题，传 nil 由当前来源解除跟随。调用成功返回 true。|
|SelectPalette(id)|玩家在 Core 常规设置选择 follow、ink 或已注册 ID。成功写入并重新计算，不接受未知 ID。|
|GetSelection()|返回偏好 ID、实际 ID。|
|PaletteOptions()|供常规页构造新选项列表，按 ID 排序，扩展缺失时标记。无扩展且自动跟随时隐藏无效选择。|

允许覆盖 bg、chrome、nav、panel、toolbar、line、lineSoft、selected、row、alternate（RGBA）及 accent（RGB）。每个通道 0～1。未提供项从基础配色恢复，状态语义色不开放覆盖。颜色表原位更新，保留现有引用。只有实际 ID 改变时才触发 `UI_THEME_CHANGED`，载荷为新 ID，监听者按 Core.Events 规则注销。

## 刷新范围

账号与设置共用外框、导航高亮和托管设置分区直接刷新。图标栏保持玩家指定的背景与透明度。新增公共表面优先使用内部 BindSurface，回调只为已有控件着色。表格、图表和未绑定的历史控件在下次来源重绘时使用新颜色。不会重建业务页面、改变坐标、写入业务库或接管原生窗口。不是所有历史控件都已接入实时重绘。

[离线用例](../_NonRelease/Tests/PaletteSpec.lua) 覆盖三端冲突、复制、注销、晚注册、恢复及表面刷新。游戏中的画面、输入焦点、缩放和重载纳入[集中验收](../../YiboUI/Docs/18-组件决议与集中验收.md)。
