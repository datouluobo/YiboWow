# 行动中心主动添加集成检查（TaskHub 1.0）

TaskHub 1.0 重写后（Needs 需求库取代 0.x 的 Goals／GoalContracts／GoalEditor／目标页／HUD），本目录只检查两件事：

1. **业务来源**：各插件真实的 `action.targets` 来源（GoalTargets）在 `YiboTaskHub/Common/Needs.lua` 上的规范化、配置、评估和完成。
2. **Core 菜单行为**：`business-item-actions:5` 统一项目菜单「加入行动中心…」经 `action.demands` v1.1 的 Add／Configure／Locate／Lookup／LookupItems／Update 到达需求库。

在仓库根目录用 Lua 5.1 运行，每个脚本是独立进程，以本目录完整相对路径传给 lua：

```
lua _NonRelease/TaskGoalIntegration/GoalsSpec.lua
lua _NonRelease/TaskGoalIntegration/GoalSourcesSpec.lua
lua _NonRelease/TaskGoalIntegration/CraftingCastSpec.lua
lua _NonRelease/TaskGoalIntegration/BossGoalsSpec.lua
lua _NonRelease/TaskGoalIntegration/CustomBossGoalsSpec.lua
```

`Fixture.lua` 是公共夹具：加载真实的 Core（Contracts、Events、Characters 命名、ItemActionsMenu、BusinessItemActions）和真实的 TaskHub 1.0 需求库（Database、Common/Needs、Mists/BossTargets，存档为 `YiboTaskHubMistsDB`）。中枢面板不在本目录加载（由 `YiboTaskHub/_NonRelease/Tests/HubPanelSpec.lua` 测试），夹具把 `Hooks.LocateNeed`／`Hooks.ConfigureNeed` 记录下来。角色名单、专业数据、客户端 API 和 Frame 几何都是受控输入，不能代替游戏内证据。

| 脚本 | 检查数 | 覆盖 |
|---|---|---|
| GoalsSpec | 118 | 需求库：去重、防御性副本、旧 revision 拒绝、失败不写入；`action.targets` 评估缓存，暂停的需求不评估；过期证据不能完成；`once` 新鲜完成后转为 completed，重开须显式；recurring／maintain 保留需求；来源缺失或主版本不兼容时需求保留且标为不可验证，来源晚到后恢复；20 个角色一次批量评估。Core 菜单：手势只打开菜单，由菜单添加，第二次手势不移除并改为提供「在行动中心查看」（Locate），显式 Invoke 定位已有需求，保留原点击，保留按钮冲突，复用菜单按钮，精确 Lookup，Lookup 推迟到打开菜单时，原生勾选纹理。LookupItems 标记：按物品和角色匹配，暂停仍标记，移除或完成后清除，completed 仍计数，多次绑定合并为一次查询。缺参数时 keepOpen 只标记绑定，否则打开 Configure。设置（原 ItemActionSettingsSpec）：menu／middle／Ctrl+左键 三种模式互斥，Ctrl+左键打开菜单后添加且第二次不移除，受保护 Ctrl+左键属性随模式切换，多余修饰键保留原行为，dot／corner 标记样式，战斗中拒绝修改，无效值拒绝，旧手势迁移。TaskHub 缺失时标记清除，添加安全失败。 |
| GoalSourcesSpec | 127 | 真实来源：Todo 专业冷却（经菜单添加，不做全量扫描，确认冷却即完成本周期，recurring 保留）、农场（无观察时未验证，种植投影，重置，跨角色隔离，旧 Core 停用）；Vault（菜单一键加入：保持库存、当前持有数、个人仓储、该角色，不打开 Configure；每个字段都有默认值；LookupItems 标记，覆盖不全为 unknown，maintain，账号范围名单，第二次手势保留）；Reputation（等级为本地化下拉框，一键加入默认下一级，友谊按自身等级，过期的崇拜不能完成，新鲜数据完成并计入 LookupItems）；Crafting（制作次数只认施法，两次施法完成；重开已完成的需求以 `restart = true` 重新规范化，取当前施法数为新基线，旧施法不再算数，两次新施法后再次完成；共享专业需求不累加各角色次数，单角色完成，只标记有资格的角色；持有模式按角色查询库存，过期库存证据为 unknown；未学会／未知的单元格不绑定；产品默认值；共享产品一键加入默认当前服务器、持有 1；多产物配方立即配置；中英文字段）；Builds（宝石，装备实例更换标 invalid 且不完成，未知实例）；Currency（一键加入：金币下一个 1000 金、有上限取上限、否则 ＋1，一次达标；过期余额，maintain 阈值）；Legendary（菜单添加、查看、保留原左键，投影不算完成证据）；Mail（未扫描的邮箱不算空）；Vault Items 只读角色身份。 |
| CraftingCastSpec | 41 | 带 castBarID 的成功施法 → 计入正确配方 → Core 变更事件使需求库来源缓存失效 → 指定角色与任一角色两条 `once` 需求转为 completed → 标记清除，completed 仍可查；重开、暂停、移除时的标记。产品按钮：中键、Ctrl+左键（施法安全，只开菜单）和 menu 模式都由菜单调用 Invoke，共享产品以当前服务器默认值直接添加；普通左键物品链接、Shift 聊天链接，以及行复用。 |
| BossGoalsSpec | 42 | 真实 AltoBoss 目录、PlannedTargets、GoalTargets：API 不足时停用；注册不产生需求；首领单元格手势打开菜单，菜单添加，保留原点击，第二次手势保留并提供查看，LookupItems 标记；副本重复首领去重，手册 ID 或不可追踪难度要求配置，缺难度时取默认难度直接添加，难度／范围／周期字段都有默认值；Configure 转发意图；评估；`task.boss-targets` v1 投影供 AltoBoss 自动显示使用（按角色，暂停即停用，不串角色）；观察通知使缓存失效，recurring 完成后保留；once 与 recurring 是两条需求；来源移除后需求保留且不可验证，来源晚到后恢复。 |
| CustomBossGoalsSpec | 26（另含 BossGoalsSpec 夹具 42 项，不重复计数） | 真实 AltoBoss Core 自定义 NPC：目录增删改，中键／Ctrl+左键 经菜单添加，第二次手势保留，保留原击杀标记操作，手动击杀完成本周期，24 小时到期后恢复，不串角色，改名刷新，once 完成后到期仍保持完成，删除 NPC 后需求保留且未验证。 |

## 已移除的 0.x 覆盖

以下内容只检查已删除的 0.x 界面或缓存，没有迁移：

- `GoalSurfacesSpec.lua`（整份删除）：账号页过滤、悬停预览、HUD、登录提醒、显示设置、目标编辑器的分页、角色筛选、入口选择。这些界面在 1.0 中已删除，后续切片的中枢面板会单独测试。
- `ItemActionSettingsSpec.lua`（整份删除，内容已并入 GoalsSpec）。
- GoalsSpec：0.x `Snapshot`／`Contracts:GetGoalResults` 投影计数、按周期的完成历史、schema3→4 旧首领迁移（1.0 不迁移旧目标）、`PreviewCopy`／`ApplyCopy` 复制事务。
- GoalSourcesSpec：Crafting 复制时重置制作基线（复制事务已删除）。
- BossGoalsSpec：0.x `BossTargets:Put／Edit／PreviewCopy／ApplyCopy` 旧编辑器，以及 GoalEditor 中「本周期已完成」的说明行。
- CustomBossGoalsSpec：完成历史条数（1.0 不保存历史）。

`RaidCatalogFacts.json` 是 AltoBoss 副本目录的事实记录，见 YiboAltoBoss/Docs/RaidCatalog.md。`Feedback-2026-10-10/` 是旧文档引用的截图。
