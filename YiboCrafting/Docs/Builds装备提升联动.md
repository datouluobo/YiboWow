# 装备提升与配方联动

YiboBuilds 负责判断成品是否对应装备、附魔或插槽。YiboCrafting 负责配方与角色学习事实，YiboVault 继续负责库存。Builds 通过 Core 的 `business-services:1` 发现可选服务 `crafting.recipes` 1.0，装备提升原有操作继续由 Builds 与客户端处理。

- `LookupProducts({itemIDs, characterIDs})` 接受成品 Item ID 列表和 Core 角色 ID 列表，返回 `{recipes}`。每条结果含 `itemID, professionID, recipeID, characterIDs`。角色列表只包括有正向学习证据的角色。查询按成品及配方分别返回，同一成品可对应多条配方。空列表表示当前范围内尚无确认结果。
- `OpenRecipe({itemID, professionID, recipeID, characterID})` 在用户点击时重新核对产物与该角色的学习证据，再用 Core 账号工作台打开配方详情。详情绕过列表筛选并预选指定角色。材料需求及可选 Vault 缺口继续由原详情显示。成功返回 `true`，失败返回 `nil` 和 `invalid-request`、`combat` 或 `recipe-unavailable`。
- 查询结果是最近确认的学习快照。已学状态只用于制造者提示，Core 专业档案明确显示角色已不拥有该专业时排除旧记录。账号范围使用 Core 当前可见角色和服务器范围，含在该范围内的已采集离线角色。Builds 订阅 Core 的 `BUSINESS_CONTRACT_REGISTERED`、`BUSINESS_CONTRACT_UNREGISTERED`、`BUSINESS_CONTRACT_CHANGED`，按服务描述符刷新当前页。Crafting 发送 `reason = "recipes"`。订阅以模块为 owner，生命周期与已初始化的 Builds 一致，服务注销后按缺失处理。服务缺失、未就绪、注销或主版本不兼容时，装备提升继续可用。

## 成品范围

- MoP 当前装备按原有的可用槽位、附魔卷轴匹配和插槽规则查找成品，包括当前角色没带或没学但其他角色会做的成品。历史装备显示已装宝石、附魔等能从快照确认的成品。
- 无限服覆盖有已知物品 ID 的已装护甲片及客户端返回明确成品 ID 的适用候选。只有法术 ID 的直接施加效果没有独立成品入口。
- 同一个成品可以匹配多条配方。每条按自己的已学角色显示，装备所属角色也会做时优先预选该角色。其他情况预选列表第一名，详情仍可切换制造角色和份数。

## 加载与验收

| 插件 | MoP 源码目标清单、版本、存档 | 无限服源码目标清单、版本、存档 | 玩家包加载名 |
| --- | --- | --- | --- |
| YiboBuilds | `YiboBuilds_Mists.toc` · `1.6.5` · `YiboBuildsDB` | `YiboBuilds_Forever.toc` · `0.3.5` · `YiboBuildsForeverDB` | `YiboBuilds.toc` |
| YiboCrafting | `YiboCrafting_Mists.toc` · `1.3.3` · `YiboCraftingDB` | `YiboCrafting_Forever.toc` · `0.3.3` · `YiboCraftingForeverDB` | `YiboCrafting.toc` |

两端将 `Common/CraftingLinks.lua`、`Common/RecipeService.lua` 纳入对应目标清单，目标装备规则和配方目录继续由各端提供。默认源码清单继续只加载目标提示。两插件在业务写库前检查客户端和 Core 就绪，Builds 采用现有 API15 门槛，Crafting 采用 API14 并检查能力和方法。Builds 的可选服务检查与 Crafting 的服务注册均具备单次保护。两插件只声明 Core 为强依赖，保持存档及 schema 身份。新增文件由目标清单单次加载，旧路径残留没有新增引用入口。

2026-12-07 双端实际清单回放覆盖中英文、Crafting 缺席、晚注册、配方页禁用、已采集离线角色、返回装备页、注销及不兼容版本。联动测试直接从装备详情打开轻型护甲片配方，核对预选角色及真实 Vault 契约返回的材料缺口。MoP 原装备增强专项验证远端制造结果不会加入本地施加候选。统一构建验证四个候选包的目标、Interface、引用和包内容；实际客户端的窄面板、战斗限制、干净安装、保留旧文件覆盖、重载与完整退出恢复待验。现有 Builds Forever 通用回放的紧凑布局断言仍失败，禁用新增联动模块可复现，不作为联动验收通过的证据。
