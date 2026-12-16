# YiboCore API v6 业务插件增量接入指南

> 适用版本：YiboCore `1.x`，Public API v6。
>
> 本文只说明 v6 相对 [API v5 业务插件接入指南](API-v5-业务插件接入指南.md) 的增量。页面、入口、矩阵、事件和数据领域的 v5 约束继续有效。

> 2026-10-08 协作边界说明：新增或本次修改涉及的跨业务集成按仓库 AGENTS.md 通过 Core 注册与发现协作。Core 1.8.0 / API v9 工作树已提供 [最小 Service](API-v9-业务服务与刷新.md)，Mail／Vault／Currency 本轮接入。行动中心 [最小能力契约 v1](../../Docs/行动中心-最小能力契约-v1.md) 中的完整 Provider 等机制仍为草案；本文已有 UI 接口仍有效。

## 1. v6 新增的稳定接入点

v6 新增独立设置面板注册：

```lua
Core:RegisterSettingsPanel("YiboExample", {
    id = "YiboExample",
    title = "示例设置",
    description = "只放业务设置与数据/缓存操作。",
    CreateSettingsPanel = function(parent, host)
        -- 创建业务控件；窗口壳、导航、滚动与关闭操作由 Core 管理。
    end,
})
```

`RegisterSettingsPanel` 与 v5 的 `AccountView:RegisterPage`、`Entry:RegisterBusinessEntry` 是并列接口，不会替代或隐式创建后两者：

| 需求 | 接口 |
|---|---|
| 账号业务页面、字段和悬停投影 | `AccountView:RegisterPage` |
| Core 管理的 Broker/小地图入口 | `Entry:RegisterBusinessEntry` |
| 统一设置工作台中的业务设置区 | `Core:RegisterSettingsPanel` |
| 删除单角色缓存时清理业务快照 | `CharacterCleanup:RegisterOwner` |

设置面板按插件技术名字母序排列。业务设置页不得重复角色排序、页面/入口显示、主表字段或悬停字段；这些由 Core 的通用页面保存和渲染。

2026-10-29 API13工作树生命周期补充：host.refreshPanel／refreshPage只刷新仍注册、当前可见且属于本目标的设置UI；离开、隐藏或注销后调用不重建旧面板，也不刷新其它目标。返回原目标后，仍由原控件持有的同所有者回调继续有效。notifyPageChanged是业务数据失效通知，不受这项UI可见性限制；显式selectSettingsTarget也保留导航语义。业务状态的保存／失效仍由业务所有者负责，不以UI刷新是否执行判断保存成功。方法签名和能力版本不变，证据与实机边界见[切页生命周期记录](../../Docs/Core-性能排查合并记录-2026-10-29.md#切页回调与预览)。

### 1.1 settings-workbench:2（Core 1.22.0／0.12.0／0.11.0，API15 不变，2026-12-04）

Core 的通用设置拆成七个页面：常规、窗口、角色、排序与过滤、页面与入口、字段与悬停、信息条。业务插件的接口与注册方式**不变**，以下是接入方需要知道的行为变化：

- **深链目标**：`AccountView:ShowSettings(id)`／`host.selectSettingsTarget(id)` 仍接受旧 ID：`core`→`general`，`sorting`／`filters`→`ordering`，`display`→`entries`。业务页面 ID 和 `addon-settings:<panelID>` 不变。新代码应使用新 ID。目标未注册或已注销时回到“常规”，不再显示空白。
- **页面与入口**：入口默认通道取自 `Entry:RegisterBusinessEntry` 的 `defaultChannels`，用户点“恢复默认”时回到这些值；没有声明时视为全部关闭。所有有账号页面的业务插件按 AGENTS.md「统一入口与账号视图」必须注册入口，并显式声明 `defaultChannels = { minimap = false, broker = false, builtinBar = false }`，三个通道默认全关，由玩家在本页自行开启；不得省略后依赖上面的隐式全关（见 [入口三通道](API-v13-入口三通道与内置条.md)）。只注册了 `RegisterSettingsPanel`、没有账号页面的插件，在该页底部以“仅有业务设置：…”列出。
- **字段与悬停**：页面字段继续来自 `GetFieldDefinitions`，`group` 用于分组筛选（两个及以上分组时出现），`viewModes` 用于布局方式选择，`IsAvailable()` 为假的字段不出现。悬停列需要页面同时提供 `previewEnabled = true`、`GetPreviewFields()`（返回 `{ [fieldID] = boolean }`）和 `SetPreviewFieldVisible(id, visible)`；`preview = false` 的字段在悬停列显示“—”。只在悬停中出现的字段可通过可选的 `GetPreviewFieldDefinitions()` 提供。“恢复默认”会清除 Core 保存的主表显隐和布局方式；悬停部分优先调用页面可选的 `ResetPreviewFields()`，未提供时按字段的 `defaultPreviewVisible` 逐项写回。悬停始终是主表的子集，主表关闭时悬停选择保留但不生效。
- **业务设置区**：`CreateSettingsPanel` 抛错时显示错误占位，聊天框报告一次，其它设置页不受影响。
- **晚注册／注销**：页面注册或注销会触发设置页重绘；正在打开“字段与悬停”时，新页面直接出现，已注销页面移除，选择回到角色档案。
- 能力：`settings-workbench:2`。只依赖上述注册接口的业务插件无需检查此能力；需要按新页面 ID 深链时检查 `Core.Capabilities:Has("settings-workbench", 2)`，旧 ID 在两个版本都可用。

### 11.1 账号字段排序（account-field-order:1）

- Core API15 提供 `account-field-order:1`。原有的 `GetFieldDefinitions`、`GetPreviewFieldDefinitions` 和显隐契约继续使用。主表和悬停从同一套已保存的顺序派生，状态独立保存。
- 页面接通渲染后，在注册时声明 `fieldOrder = 1`。字段定义可用 `orderable = false` 保留身份或行标题等结构位置。单字段清单无需显示手柄。
- 页面优先用 `context.fields` 的顺序生成表头和内容。自绘或仅在悬停中显示的字段可用 `context:OrderFields(items[, getID])`。默认读取元素的 `id`，自定义取值函数应返回已注册的稳定字段 ID。输入表不会被改动。需要共享另一页面设置的内部视图可调用 `Core.AccountView:OrderFields(pageID, items[, getID])`。
- 保留目录显隐入口的页面可同时注册 `GetFieldOrderDefinitions()`，返回只用于排序的字段定义。Core 的清单此时显示手柄和顺序恢复操作，业务目录仍负责原有显隐设置。货币目录走这一入口，主表货币行和两种方向的悬停从同一顺序生成。
- 用户尚未调整顺序时沿用页面的默认排列。没有排序位置的字段按传入顺序追加，暂时不可用的字段保留已保存位置。分组视图只重排该组所占位置。排序只影响展示，业务存档和字段定义由原所有者维护。
- 此能力可随 Core 和插件独立更新逐步启用。插件仅在 Core 生成的上下文提供 `OrderFields` 时消费用户顺序，旧 Core 下沿用现有账户页面行为和原有启动门槛。需要通过 Core 注册手柄的页面应先完成主表、悬停和适用布局的顺序验证。Core 只在已声明支持的页面显示设置手柄。

## 2. 同一范围与角色顺序

业务页面的 `Create` / `Refresh` 会收到 Core 构造的 context。插件必须以 `context.characters` 作为唯一的页面角色切片：

```lua
local function BuildScope(context)
    local ids = {}
    for index, character in ipairs(context.characters or {}) do
        ids[index] = character.id
    end
    return { mode = "characters", characterIDs = ids }
end
```

Core 已在构造 context 时依次应用：账号隐藏规则、业务角色准入、等级过滤、服务器范围、统一角色排序，以及悬停时最多 20 名角色的投影。业务插件不得再次排序或从 `Characters:GetAll()` 重建另一份范围。

- `context.scope` 是页面当前范围 ID，例如 `realm:<realm>` 或 `all`。
- `context.scopeDefinition` 是可选范围定义。
- `context.characters` 才是过滤和排序后的最终角色列表；跨插件查询应从它构造显式 characterIDs。
- 主页面与悬停调用同一个业务查询函数，只传不同的 context，不维护第二套摘要数据。

后台任务没有页面 context 时，必须显式构造范围，不能读取其它页面的 `GetPageScope()` 来猜用户意图。

## 3. 公共接口与 Core 接入点的边界

- Core 注册回调只用于 UI 与生命周期接入，不自动成为其它业务插件的数据 API。
- 业务插件若向其它插件提供数据，必须拥有独立版本、能力、状态、只读结果和事件契约。
- 业务 API 版本不能用 `Core.API_VERSION` 代替；Core 的通用连接只负责注册、发现、调用边界与生命周期，不解释或持久化业务查询结果。
- 新增跨业务调用通过 Core 注册与发现的公开契约协作，缺失或不兼容时只影响对应增强；消费者不得直接绑定提供者全局实现对象。现有旧接口在本次涉及范围内渐进接入，具体最低版本见相关契约。

## 4. Vault / Mail 接入结论

现有 v6 已能支撑 YiboVault 与 YiboMail：

- `Characters` 提供稳定 characterID 与角色目录；
- `AccountView` 提供同一页面/悬停范围和排序后的角色列表；
- `Entry` 负责入口生命周期；
- `RegisterSettingsPanel` 负责业务设置；
- `CharacterCleanup` 负责角色级缓存删除；
- `Events` 是通用事实变化通知机制；业务事件须明确来源、负载和清理方式。行动中心的通用连接生命周期通知按新契约实施，不能假定 v6 已存在专门业务连接接口。

上述为 v6 阶段的 UI 接入范围，未增加业务连接 Capability。后续出现真实通用缺口时按仓库约定单独设计向后兼容增量；行动中心的连接草案不改变这些既有 UI 方法签名。

## 5. 多布局页面的字段与通用控件

2026-10-05 的向后兼容 UI 增量用于同一业务页面的多个标签或查看方式：

- 字段可提供 `group = "收件箱"`，Core“显示与入口”的主表字段菜单按组显示；未提供分组的页面继续使用原布局。
- 字段设置 `preview = false` 可排除悬停字段选项；预览回调仍须为全部字段提供明确布尔投影，避免其它布局的字段通过主表默认值进入预览。
- `defaultVisible = false` 同时适用于字段对象和 `context:GetFieldVisible("field-id")` 字符串查询；已有显隐配置优先。
- `Core.UITheme:CreateBusinessTabs(parent, definitions, onSelect)` 接收 `{id, title, width}` 定义列表，返回 `SetActive(id)` 与按 ID 索引的 `buttons`；业务插件拥有标签状态，Core 提供视觉与控件。
- `Core.UITheme:CreateDropdown(...)` 增加可选 `SetMenuPageSize(size)`，只对显式启用的菜单分页；`nil` 恢复完整菜单。关闭控件会关闭其弹出菜单，屏幕下缘空间不足时向上展开。
- 联接当前 Core 时，下拉选项可提供可选的 `disabled = true`。禁用项可见且不可选，点击不修改当前值、不触发业务回调。接口签名沿用现有下拉控件。
- Core 的 `CreateButton(parent, width, label, "character")` 和 `CreateDropdown(parent, width, options, "character")` 可用于角色选择。角色下拉继续通过 `SetValue` 和 `SetOnValueChanged` 接收角色 ID，列表行使用既有 `SetState`。省略样式参数时沿用各控件现行外观。旧 Core 上可按既有按钮和下拉交互使用。
- 角色下拉选项的可选 `class`、角色按钮的 `characterClass` 接收 Core 角色记录的职业标识，控件使用既有 `SetValue`／`SetState` 刷新职业色。其它角色名可将 `UITheme:GetCharacterNameColor(class)` 返回的 RGB 传给 `SetTextColor`。自定义职业色优先，未知职业回到主题文字色。
- API13 基线的共用 `CreateDropdown` / `CreateMultiSelectDropdown` 自动管理互斥：打开菜单关闭其它非祖先菜单，嵌套下拉保留父菜单；父菜单或源控件隐藏时关闭整条子菜单链。业务插件无需维护独立的展开状态或关闭其它控件。接口签名与能力版本不变。

这些控件不保存业务浏览状态，不增加业务依赖，也不改变现有 API 版本。

## 6. 游戏图标选择器

2026-10-06 向后兼容增量：`Core:ShowIconPicker(config)` 打开由 Core 管理的单例选择窗口，返回 picker。config 可提供 `icon`（当前游戏纹理）、`autoTexture`、`autoCoords`（自动预览）与 `onConfirm(icon)`；icon=nil 表示自动图标。确认前仅修改窗口草稿，取消或 `Core:HideIconPicker()` 不触发回调。调用方拥有业务保存和过期编辑校验，Core 不保存角色或业务状态。`Core:IsBuiltinIcon(icon)` 检查本客户端枚举集合。

仅枚举游戏宏/物品图标，图标列表按需生成。没有可用枚举数据时提示，并允许确认自动图标。消费方按方法是否存在判断支持；缺失时提示同步更新 Core。新增 TOC 文件需要客户端完整重启。
