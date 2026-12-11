# API15 目标功能声明与插件可用性（`target-features:1`、`addon-availability:1`、`fields:2`、`business-item-actions:4`）

日期：2026-12-04。Core Mists 1.20.0 / Forever 0.10.0 / Retail 0.9.0，API15 不变，schema 11 不变，未发布。**代码完成，离线通过；实机待验。**

## 1. 目标功能声明 `target-features:1`

### 职责

每个客户端目标在 `YiboCore/<Target>/Target.lua` 中声明该客户端有哪些游戏功能（`features`）以及原生专业位数（`professionSlots`）。取值：`true` 表示有，`false` 表示没有，`"unverified"` 表示未验证，按没有处理。所有声明以 [各客户端版本功能清单](各客户端版本功能清单.md) 为准，`_NonRelease/TargetFeatures/Spec.lua` 检查文档与代码一致。

### 接口（只读）

| 方法 | 返回 |
|---|---|
| `Core.Target:GetID()` | `"Mists"`／`"Forever"`／`"Retail"` |
| `Core.Target:Has(feature)` | 只有声明为 `true` 时返回 true |
| `Core.Target:HasAll(featureOrList)` | 列出的功能全部为 `true` 时返回 true；传 nil 时返回 true |
| `Core.Target:GetFeatureState(feature)` | `present`、`absent`、`unverified`，或未声明时返回 `unknown` |
| `Core.Target:GetFeatures()` | 整张声明表的副本 |
| `Core.Target:GetProfessionSlots()` | `{ primary, secondary }`，未声明时返回 nil |

**消费方须知**：先检查 `Core:HasCapability("target-features", 1)`。业务插件按自己的业务规则决定是否使用某项功能。Core 只负责声明客户端事实，不替业务插件判断业务资格。

## 2. 字段 `requires`（`fields:2`）

`Core.Fields:Register(owner, { ..., requires = "feature" | { "a", "b" } })`：

- 列出的功能在当前目标不是全部为 `true` 时，字段**不注册**，返回 `nil, "target-unsupported"`。这不是错误。
- `GetByConsumer` 会再按 `requires` 过滤一次，主表、悬停、字段选择器和档案筛选都会自动跟随。
- `requires` 不是字符串或字符串数组时，返回 `nil, "invalid-requires"`。
- 已保存的列显示设置读取时会忽略不存在的字段，但不会删除，以后目标或声明变化后仍然有效。

Core 副专业列已改为由目标声明驱动，见功能清单的「角色档案副专业列」。Forever 采集到不在已知列表中的副专业时，会动态新增 `character.profession.<skillLineID>` 列。

## 3. 插件可用性 `addon-availability:1`

### 通用规则

Core 中**只为某个业务插件存在的界面**都必须通过 `Core.Addons` 判断是否显示，包括设置行、物品按钮和手势、帮助卡片和说明、清理文案、导航与入口、提示文字。不得按插件名在 Core 里写业务分支。

| 方法 | 含义 |
|---|---|
| `Core.Addons:IsSupported(name)` | 插件属于当前目标的插件目录（`<Target>/Metadata.lua`） |
| `Core.Addons:IsConnected(name)` | 本次会话中插件已向 Core 注册 |
| `Core.Addons:IsAvailable(name)` | 同时满足 `IsSupported` 和 `IsConnected` |
| `Core.Addons:IsInstalled(name)` | 原生插件列表中已安装（不论是否启用） |
| `Core.Addons:MayHoldData(name)` | 已连接、曾登记为数据所有者或已安装，即可能有角色数据 |
| `Core.Addons:DeclareFeature(id, { contract, version })` | 声明一项由业务契约提供、由 Core 承载的功能 |
| `Core.Addons:IsFeatureAvailable(id)` | 对应契约能按兼容版本解析时返回 true |

- 功能开关以**契约**为准：插件已安装但未启用、版本不兼容或尚未加载，都按不可用处理。
- 契约注册或注销时，Core 触发 `ADDON_AVAILABILITY_CHANGED`，负载为 `{ feature, available }`。设置页和物品操作会自动刷新，不需要重新绑定。
- 已声明功能：`action-center` 对应契约 `action.demands` v1（YiboTaskHub 提供，目前只支持 MoP）。

### 已接入的 Core 界面

| 界面 | 判断条件 | 不可用时 |
|---|---|---|
| 物品 `+` 按钮、添加手势、提示中的手势行、已添加标记（`BusinessItemActions`） | `action-center` 可用 | 隐藏；`Matches`／`Handle` 返回 false，手势不被拦截，原控件点击照常 |
| 设置 › 窗口 ›「添加到行动中心」整块设置 | `action-center` 可用 | 不显示；可用后自动出现 |
| 帮助页业务卡片和使用说明 | 对应插件 `IsAvailable` | 只显示 Core 卡片和已连接插件的卡片 |
| 删除角色缓存确认中的「插件未加载，下次启用时清理」 | 对应插件 `MayHoldData` | 从未安装或登记过的插件不再列出 |
| 显示与入口、导航、业务设置页 | 以插件注册页面或设置面板为准（原有机制） | 未注册的插件没有对应行 |

**明确例外**：「关于」页和账号主窗口的插件发现入口用于发现与下载。关于页列出当前目标支持的目录；侧边栏只列有账号页面的目录条目，尊重已保存的页面隐藏选择。未注册页面以状态入口展示，点击定位关于页，未安装时展开可复制下载链接；已禁用、已启用未连接或状态未知时显示对应提示。发现入口不注册业务页面，也不开放业务功能；实际业务入口和控件仍按可用性门控。目录的 `accountPageID` 须与各目标真实页面 ID 一致，只有设置页的插件不得声明。

### `business-item-actions:4`

在 v3 基础上新增 `Core.BusinessItemActions:IsAvailable()`。业务插件自己添加的手势提示（例如「中键添加到行动中心」）应在 `IsAvailable()` 为 true 时才显示。现有的 Vault、Mail、Currency、Crafting、TaskHub 提示属于待迁移库存，各插件下次修改相应界面时迁移。

## 4. 版本与兼容

- API 仍为 15，schema 仍为 11，不需要迁移存档。
- 新增能力：`target-features:1`、`addon-availability:1`。升级能力：`fields:2`、`business-item-actions:4`。原有调用方式保持兼容：不声明 `requires` 的字段照常注册，`Bind`／`Unbind` 签名不变。
- Mists／Forever／Retail 三个清单都在 `Runtime/Capabilities.lua` 之后加载 `Runtime/Target.lua`，在 `Runtime/Contracts.lua` 之后加载 `Runtime/Addons.lua`。

## 5. 验证

- `lua _NonRelease/TargetFeatures/Spec.lua`：按真实清单逐个目标检查字段和数据域基线、`requires`、文档与代码一致、不存在的功能确实不注册、已保存设置被忽略但保留，以及 Forever 动态副专业列（含重载后恢复）。
- `lua YiboCore/_NonRelease/Tests/AddonAvailabilitySpec.lua`：三个目标都覆盖无提供方、晚注册、注销、版本不兼容四种情况下的 `+` 按钮、手势、提示行、设置块，以及帮助卡片和清理文案。
- `python Tools/Check-TargetFeatures.py`：检查共享代码中不得出现专业 ID，各目标数据文件不得互为副本。Core 构建校验会自动运行该脚本。
- 实机待验：三个目标的设置页、物品按钮、帮助页、档案列，以及 MoP 下晚加载 TaskHub 的情况。
