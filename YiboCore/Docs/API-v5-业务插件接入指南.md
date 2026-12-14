# YiboCore API v5 业务插件接入指南

> Core1.12.4工作树 / API13起，economy／economy-items仅保留冻结旧快照读取，供Currency迁移；不再注册采集域或CurrencyCatalog。当前余额归Currency0.9.1工作树，档案通用消费见[新契约](API-v13-档案业务字段与清理所有者.md)。以下旧版数据示例保留历史语境。

适用版本：YiboCore `1.x`，Public API v5。

## 1. 接入边界

Core 负责角色目录、账号窗口、入口生命周期，以及身份、经济、声望、专业、装备、地点和专精等中性角色事实。业务插件继续拥有任务、Boss、收藏、路线等业务规则与所有业务 SavedVariables。

业务页面继续通过 `AccountView:RegisterPage()` 注册，独立入口继续通过 `Entry:RegisterBusinessEntry()` 注册；这两个 API 的签名未变。有账号页面的插件必须注册入口，并按 AGENTS.md「统一入口与账号视图」显式声明 `defaultChannels = { minimap = false, broker = false, builtinBar = false }`，三个通道默认全关，由玩家自行开启（见 [入口三通道](API-v13-入口三通道与内置条.md)）。不要因为升级 v5 而搬迁业务数据库，也不要向 `YiboCoreDB` 写入业务快照。

## 2. 最小注册方式

矩阵页面的表头、角色列头、行明暗交替与当前角色提示必须复用
`Core.UITheme` 的 `CreateMatrixHeader`、`SetMatrixHeader`、
`SetCharacterHeader`、`GetDataRowColor` 和 `CreateCurrentCharacterOutline`。
全服务器范围下，`SetCharacterHeader` 会按统一契约显示“角色名 / 服务器”双行列头；
单服务器范围保持单行。业务插件不得自行复制这些视觉状态。

Core API13 的 `account-surface-realm-scope:1` 支持在 `scope={mode="realms"}` 中声明 `previewOnly=true` 或 `mainOnly=true`。前者让服务器范围仅应用于入口悬停，后者仅应用于主窗。应用范围的视图仍复用 Core 的会话服务器选择、快照准入和排序。未选择有效范围且当前服务器没有可用记录时，默认使用所有服务器。使用这些字段的消费者须在初始化前检查能力版本。

API14 的 `account-surface-realm-scope:2` 支持可选的 `scope.GetSnapshotCharacters(characters)`。Core 在生成服务器选项时调用一次，消费方返回输入列表中拥有该业务快照的角色子集。返回空表、错误或非表时只保留所有服务器选项。已有 `HasCharacterSnapshot` 在未声明批量回调时继续使用。此回调仅控制服务器菜单，页面角色准入依然由 `GetEligibleCharacters` 负责。行动中心启动前检查版本 2。

业务插件只提供列定义、业务数据和当前角色列的标识；Core 独占矩阵保护间距、角色身份列测量、顶部角色列宽、交替行/列底纹、当前角色框的锚定与 viewport 裁切、列分页器和纵向滚动条沟槽。禁止以本地常量补偿 padding、图标间隔、滚动条宽度或分页按钮位置；禁止自行调用 `SetPoint` 重锚定当前角色框。

```lua
local compatible = Core:CheckAPIVersion(5)
if not compatible then
    return nil, "需要 YiboCore API v5。"
end

local addon, err = Core:RegisterAddon("YiboExample", {
    version = "1.0",
    requiredAPI = 5,
})
```

`.toc` 必须继续声明 `## RequiredDeps: YiboCore`。正式 Slash 命令仍须是全工作区唯一的三个英文字母；不要为旧命令保留别名。

## 3. 读取 Core 中性事实

新代码按领域读取快照，而不是读取或修改 `YiboCoreDB`：

```lua
local snapshot = Core.DataDomains:Get(characterID, "economy")
local state = Core.DataDomains:GetState(characterID, "economy")
local money = snapshot and snapshot.data and snapshot.data.money
```

领域快照包含 `data`、`state`、`updatedAt`、`revision` 与 `schemaVersion`。`known` 表示本次采集成功；`not-yet-scanned`、`unavailable`、`stale` 和 `error` 都不是可当作零值使用的数据。插件必须保留自己的业务数据源，不得注册或写入 Core 已有领域。

## 4. 刷新协议

业务事实仍由业务插件的 WoW 事件采集并调用 `AccountView:NotifyPageChanged(pageID)`。仅当页面实际展示或依赖 Core 中性事实时，才订阅 `DATA_DOMAIN_UPDATED`：

```lua
Core.Events:Register("DATA_DOMAIN_UPDATED", addon, function(_, payload)
    if payload.domainID ~= "reputation" then return end
    Core.AccountView:NotifyPageChanged("example-page")
end)
```

`payload` 提供 `characterID`、`domainID`、`revision`、`changedKeys`、`reason`、`updatedAt` 和 `state`。监听器必须按 `domainID` 过滤，不能把任意领域变化当作业务快照更新，也不能在回调中再次采集或写入同一领域。

## 5. 兼容期与禁止项

### 发布兼容承诺

Public API v5 在整个 `1.x` 兼容期内只增不删：较新的 Core 必须继续满足声明 `requiredAPI = 5` 的旧子插件；新增能力必须先以可选方法或 Capability 暴露，不能改变既有注册、页面或入口调用的含义。只有需要移除或改变既有 v5 语义时才升级 API 主版本。

较新的子插件若开始依赖新的 API，必须把 `.toc` 的依赖保持为 `YiboCore`，并把 `requiredAPI` 提升到实际所需版本；旧 Core 会在初始化时给出“需要 API vN”的明确错误并停止注册，而不是半初始化。子插件不得仅根据 Core 的显示版本号猜测功能是否存在；可选能力使用 `Core.Capabilities` 或方法存在性检查后再调用。

`Profile:Get()`、`Profile:RegisterCollector()` 与 `CHARACTER_PROFILE_UPDATED` 在整个 `0.6.x` 仅用于旧插件兼容。所有新功能使用 `DataDomains` 和 `DATA_DOMAIN_UPDATED`。现有业务页不依赖 Core 中性事实时无需为了“使用新事件”而订阅它。

不得直接修改领域快照、直接触碰 `character.domains`，或从业务插件创建窗口壳、Broker、小地图拖拽和入口设置。窗口、悬停预览与入口由 Core 管理；业务插件只提供其数据、页面内容和业务设置。

### 矩阵接入补充契约

- 角色为行时，业务插件请求 Core 身份列布局；仅当角色行头确实显示职业图标时传入 `16`px 图标意图，不能自行把图标宽度或两侧留白加入列宽。
- 角色为列时，使用 Core 的短名等宽表头和 tooltip；不得因完整角色名、服务器或数值而扩张某一列，也不得在顶部角色列添加职业图标。
- 页面必须使用 `Theme:CreateScrollFrame()` 和 `BindScrollbarGutter()`；不得常驻预留滚动条空间或创建私有滑轨。页面度量只报告真实内容，不重复加 `16`px 沟槽。
- 使用 `GetColumnPage()` 或 `GetColumnPageByWidth()` 和 `UpdateColumnPager()`；分页器属于数据表头右侧，业务工具栏不得复制上一页、下一页和页码控件。
- 角色列按内容排版时，用 `GetCharacterMatrixColumnWidth(context, { character }, { compact = true })` 测量单个表头，取表头与本列正文所需宽度的较大值。主表、悬停、表头、正文和描边均按对应投影的同一组列宽定位。传当前角色 ID 给 `GetColumnPageByWidth` 的第六个参数后，角色集合或分页分组变化时优先定位当前角色，窗口拖动仍优先定位拖动前的首列。
