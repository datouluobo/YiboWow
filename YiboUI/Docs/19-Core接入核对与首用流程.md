# Core 接入核对与首用流程

[首用交互稿](预设对照/guide.html) · [集中验收](18-组件决议与集中验收.md) · [现有公共能力台账](../../YiboCore/Docs/Core-公共能力迁移台账.md)

以下是接入前核对记录。当前状态见[首版运行记录](20-专注预设首版接入.md)。

## 可直接复用的边界

以下版本来自当前分支源码。运行时仍需检查实际加载端和依赖。未给正式插件新增能力编号。

|职责|现有依据|首版决议|
|---|---|---|
|平台就绪|[Bootstrap](../../YiboCore/Bootstrap.lua) API16、[现有设置插件接入](../../YiboAutoOpen/CoreIntegration.lua)|按当前分支以 API16 为开发基线，分端身份、IsInitialized、CheckAPIVersion 及所用能力全部满足后才允许初始化与写库。发行下限按最终使用的契约复核。|
|设置与本地化|[设置工作台](../../YiboCore/UI/AccountPages/SettingsWorkbench.lua) settings-workbench:2、[语言](../../YiboCore/Runtime/Locale.lua) localization:1|通过 RegisterSettingsPanel 进入工作台。首用结束后保留重新运行入口。正式文本采用 owner 的中英文资源。|
|入口|[Entry](../../YiboCore/UI/Entry.lua) settings-entry:4、builtin-entry-bar:3|只注册设置入口，defaultBuiltinBar 为 false。不复制 Broker、悬停、拖动或图标栏设置，不占账号页面。|
|信息面板|[FloatingFrames](../../YiboCore/UI/FloatingFrames.lua) floating-display:2、[面板设置](../../YiboCore/UI/AccountPages/SettingsFloatingAppearance.lua) floating-settings:1|复用现有面板。仅在实施场景联动时核验相应能力，缺失时不改变面板。业务快照与操作继续由来源持有。|
|主题|[公共样式](../../YiboCore/UI/Theme.lua)、[图标栏](../../YiboCore/UI/EntryBar.lua)|Core.UITheme 已绘制控件，像素线刷新不能覆盖所有已创建纹理。扩展主题的注册、注销、可用性选择和重绘仍需 Core 实现。禁止从 YiboUI 改写全局颜色表。|

## 首个实现单元

1. 在 Core 现有主题实现内保留基础样式，分别记录玩家选择与当前可用主题。提供者晚到、停用或更新时只重算有效主题。相同来源重复注册不重复订阅，跨来源同名拒绝覆盖。
2. 第一批刷新点为设置工作台、账号主窗口和图标栏。对已取色并设置到纹理上的控件显式重绘，隐藏窗口在下次打开时取当前有效样式。保持焦点、分页、列选择、窗口位置及业务快照。
3. 未安装 UI 时仍可用基础主题。Core 共享改动需覆盖 Retail、Mists、Forever。扩展缺失时保留偏好，原生面板适配独立授权，未经验证不接管。
4. 本次未新增 Core 代码或改变公共能力。正式新增前按公共能力台账同步最低版本、已接入范围、恢复路径和验证结果。

## 首次使用演示

首选专注布局作为演示起点。经典布局代表用户现有界面。完整体验和仅美化各三步，混合使用多一步选择保留项，保持现状直接结束。仅美化沿用示例的水平生命、圆点资源和布局。混合示例只实现地图与侧栏、生命与资源造型两项，演示不扫描插件、不持久保存。

交互检查覆盖四条路径、返回、修改范围和跳过。正式入口还需按有效档案跳过首次引导，保存明确停用的选择，读取实际管理权并在应用前显示不可用项。实机合并到 01、04、07 段。
