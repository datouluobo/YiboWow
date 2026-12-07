# 制作材料与库存位置

YiboCrafting 拥有配方、直接材料用量与角色学习事实。YiboVault 拥有角色背包和银行库存、覆盖状态及观察时间。玩家在配方详情选确认学会该配方的角色并输入制作次数，Crafting 在页面内计算需求与该角色背包的缺口，列出 Core 当前范围内有记录的个人背包和银行位置。数量与选择仅保留在打开的详情中。

经 Core `business-services:1` 发现 `vault.items` 1.1 或更新的 1.x 服务，检查 `items.query:1`、`source.bags:1` 和 `source.bank:1`。按材料 Item ID 使用 `Query`，范围用 Core 当前页面角色 GUID，来源限定 `bags`／`bank`，含旧库存记录。结果用 `records` 按角色、来源和观察状态分组。只有制造者背包中的数量用于计算缺口。仓库位置不代表物品可跨角色转移。

`vault.items` 1.3 为 `Query` 返回的个人背包 coverage 增加 `scanStatus`，由 Vault 按客户端应采集的容器判定 `complete`（均有成功扫描）、`stale`（覆盖齐全但有旧快照）或 `partial`（有未扫或失败位置）。完整背包快照给出缺口，旧快照缺口明确标记为上次记录。覆盖不全或旧版服务缺少该字段时，显示已观察位置，缺口待确认。服务缺失、不兼容或调用失败时，配方详情和材料需求仍可用。

详情订阅 Core 的服务注册、注销和数据失效通知。背包和银行变动合并刷新正在显示的查询。关闭详情时取消订阅。Crafting 不持久化库存，也不启动 Vault 的采集。

## 2026-12-06 实施与验收

2026-12-07 此契约纳入 YiboVault MoP `1.5.2-api1`／Forever `0.9.2-api1` 候选与 YiboCrafting MoP `1.3.3`／Forever `0.3.3` 联动候选。Vault 两端均以已提交分支的 Core API14 门槛为基线，存档与安装身份沿用。历史包仍可返回材料位置。

- 适用版本为工作树 Crafting MoP 1.3.1／Forever 0.3.1，Vault MoP 1.5.2-api1／Forever 0.9.2-api1。Crafting 双目标清单新增共享 `Common/MaterialPlan.lua`，Vault MoP 容器清单仍由 Mists 采集器维护，Forever 复用既有目标容器清单。预览只显示配方矩阵，材料交互位于主窗详情。
- 四份源码清单为 `YiboCrafting_Mists.toc`、`YiboCrafting_Forever.toc`、`YiboVault_Mists.toc`、`YiboVault_Forever.toc`。各单目标包分别加载 `YiboCrafting.toc` 或 `YiboVault.toc`。启动保留实际目标校验、Core 就绪门槛和单次初始化，Crafting 在写库前显式检查契约及事件方法。Vault 仍为可选增强。两插件继续使用各自原有的 MoP／Forever SavedVariables，schema 无变化。离线核对各目标加载引用与包内容，旧文件不会由新增引用重复加载。
- 双端实际 Core／Crafting／Vault 清单回放通过，覆盖中英文、角色选择、数量变更、同角色银行和其他角色库存、旧记录、未扫齐、范围过滤、晚注册／注销、旧版／不兼容服务及关闭后清理。四个临时包通过统一构建器与内容核验。Forever Crafting 148 项及 Vault 个人计数、变更事件、Currency 库存消费和 Crafting 制造动作回归通过。Vault 的历史 Smoke 仍断言 0.9.1，当前源码为 0.9.2，双端真实清单联动测试另行覆盖启动和库存服务。
- 待实机核对中英文窄窗口输入与滚动、当前角色刷新、离线角色背包和银行、干净安装、保留旧文件覆盖及完整退出恢复。当前记录为代码完成和专项离线通过，版本沿用，待实机与发行检查。
