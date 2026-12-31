# YiboTransmog 更新记录

## Forever 0.5.1 — 2027-01-01

- 业务页签按可用宽度排布，收藏与日志列表增加悬停底色，角色页标出已展开的职业行。

## Forever 0.5.0 / Mists 0.4.0（2026-12-31）

- [DEV-040](../Docs/DEV-040-配方物品双状态.md)：双端订阅配方格和提示事件，复用账号外观判定，避让学习角标及邮件数量；收藏变化刷新，复用格解绑。

## Forever 0.4.4 / Mists 0.3.4 / Retail 0.3.3（2026-12-30）

- B-019：`995cc01` MoP [任务装备角标](../Docs/系列物品状态角标规则.md#任务奖励角标)验收通过，账号缺失可提醒换角色再做。Forever 交付解锁全部外观，取消逐件幻化角标，保留汇总和独立的配方学习标。
- B-014：同物品优先保留变体链接；原生来源去重，明细和统计统一按永久入藏，临时及不可读分开。冷索引缺当前来源不判未收。截图中的 55576 与 10223 仅作模拟输入，实机偏差待查，见[数据层](Docs/数据层接口.md)。
- B-015：Mists 品质 0、1 在提示和账号角标统一排除。O-005：[角标](../Docs/系列物品状态角标规则.md)区分当前未收、当前已收但未齐、全齐和角色受限。DEV-010：收藏变化同时刷新制造列表与角标，见[专项](Docs/DEV-010-制造外观.md)。
- Lua 5.1 三端 13 组 1940 项通过，含 SourceAccuracySpec、HintsSpec 和 MistsAlaSpec；双端 MerchantRecipes、DEV039、三端 Both ValidateOnly 通过。本地化扫描本插件 0 硬编码候选。Vault 分段核验：StoragePageCreateSpec 页面扩展回放切换不同绑定后，浏览及搜索均发出对应 V1 ID；VaultCases 走 Core 事件验证灰白格清标。V1 只有 ID，不能证明变体身份。
- Foundation `b140e23737214e70f089b5b5e5f9be0760b385bb` §7：P1 通过（上述回放）；B1 通过（复用字体和内建图集）；U1 未验证（皮肤、缩放、双语和手动语言）；U2 通过（离线未知重试、格子复用与过滤恢复）；D1 通过（本地会话复用，无新存储或外发）；R1 未验证（实机帧耗、覆盖、重载及完整退出恢复）；S1 不适用（未发行）。无新增例外。共享提示、制造及目标 Mists 品质规则分层，Core API15、语言和事件契约、入口、存档与加载链不变。

## Forever 0.4.3 / Mists 0.3.3（2026-12-29）

- Vault V1 cell events now drive account-wide gear badges in browse and search views. Reused or hidden cells release their badges. Existing visibility and corner settings apply.
- B-014 来源数据准确性、B-015 熊猫人之谜灰白装备的收藏判定仍待核实。Appearance source accuracy and badge eligibility for poor and common gear on Mists remain open.

- 物品总览普通浏览和搜索格接入幻化助手账号收藏角标，复用制造成品的账号判定、开关和位置。换格、隐藏、收藏变化与配方数量避让见[联动验证](Docs/Vault角标.md)。

## Forever 0.4.2 / Mists 0.3.2 / Retail 0.3.2（2026-12-27）

- 制造成品跨甲按账号收藏判断。MoP 的 alaTradeSkill 增加配方行标及选中详情；未收藏外观／来源筛选限原生制造列表。
- 已知问题 B-014：来源数据仍可能不准确，后续版本跟进。本轮用户仅确认美术与设置。
- Multi-source tooltips show account progress and adjustable detail rows, quality-colored names and collection icons. Chinese tooltips replace internal template names with slot descriptions. Crafted items use account status across armor types. On Mists, alaTradeSkill shows recipe markers and selected details; missing appearance/source filters apply to the native list only. Source data may still be inaccurate (B-014).

- 物品和比较提示合并幻化状态、来源进度与折叠数，明细以品质色和右侧收藏标记显示。中文会话优先本地化名称，内部模板使用部位说明，异步补名沿用同一规则。

- 三端「物品提示」可循环选择来源明细上限（默认 8，0 仅进度），按目标保存。全量原生来源决定状态和进度，修复稀疏列表、部分物品映射和收藏刷新期间可能误报的问题。

- 三端物品提示保留当前幻化状态，多来源外观追加账号来源进度和当前优先的物品明细。公会银行及制造提示共用；角标、筛选和出售判断沿用原规则。

## Forever 0.4.1 / Mists 0.3.1 / Retail 0.3.1（2026-12-27，候选）

- 物品角标、制造行标和成品统一使用[系列物品状态角标规则](../Docs/系列物品状态角标规则.md)。保留角标偏好、适用范围与收藏判断。

## Forever 0.4.0 / Mists 0.3.0 / Retail 0.3.0（2026-12-27）

- Crafting lists and output icons show collection status. Filter for missing appearances or missing sources, including sources of appearances you already own. Click the selected filter again to clear it.

- Forever／Retail 原生专业配方树和 Mists 制造列表增加独立外观状态及「外观未入藏」「当前来源未入藏」两档互斥筛选，再点取消；详情沿用物品角标，按成品纹理短边缩放。行悬停使用现有幻化提示与去重。见[实现及验收](Docs/DEV-010-制造外观.md)。

## Retail 0.2.2（2026-12-26）

- 正式服安装包只声明客户端 12.1.7；12.2.0 等后续版本待正式客户端更新并实测后再加入。

## Forever: 0.3.1 / Mists: 0.2.1 / Retail: 0.2.1（2026-12-26）

修复无限副本手册中部分装备需鼠标划过才显示角标的问题。 本轮实测通过，发行记录见无限服台账。


## Forever 0.3.0 · 2026-12-26（未发布）

- DungeonsForever 2.2.80 可见时每 0.25 秒检查掉落绑定，显式访问滚动内容，换物品及时更新，未显示的角标每秒重试。/ytm status 在手册打开时报告扫描、物品、角标数量与首件 ID。
- 手册字段与遍历留在 Forever，沿用共享角标与设置。未新增 Core 能力或改变加载、初始化、存档。三端构建校验与 11 组离线用例通过，实机首屏待验。

## Forever 0.3.0 / Mists 0.2.0 / Retail 0.2.0 · 2026-12-25（工作树，离线通过，实机待验）

- 2026-12-26 MoP 本轮实测结束，无限端邮件附件实测通过。副本手册首开分批检查可见掉落行，跟随滚动内容尺寸变化刷新，优先使用物品链接。HintsSpec 266 项通过，初次显示待实机复测。
- 2026-12-25 无限端适配 DungeonsForever 2.2.80 的掉落行。手册及邮箱打开、点击和图标更新后合并刷新，复用空行清除角标。

- 三端在 Core 设置工作台增加角标位置按钮，保存在 settings.badgeCorner，默认右下。MoP 跨甲拾绑提示「未收集（当前角色护甲不符）」。
- MoP 原生拍卖及 Collectionator 列表刷新用户已验。已收集跨甲来源保留收藏状态，角标改金勾，猎人看板甲模拟通过。
- 正式服用户确认实测完成。MoP 补现代 AuctionHouseFrame、Auctionator 物品键及异步行刷新，小图标缩小角标。MoP 补原生银行格、NDui 分类、分列公会银行、旧版拍卖列表与 Auctionator 行。三端日标题按当前可见记录拆分新外观和新来源，记录和收藏行绑定物品时主动绘制角标，悬停不再覆盖。
- 三端修复鼠标移出商人、第三方背包后角标消失，防止悬停链接覆盖手册物品。仅清理仍由悬停临时生成的角标。
- 三端角标接入 EllesmereUI 的物品覆盖层回调和可用的手册行初始化，提升绘制层级，所有角标统一右下角，精简悬停文字。
- **物品 Tooltip 外观状态（三端）**：新增 `Common/Hints.lua`（状态判定、缓存、行生成、任务汇总）与 `Common/ItemHooks.lua`（钩子适配，机制由各目标 `Target.itemHooks` 声明）。状态沿用 `Model.STATE`，新增 `notCollectable`：外观未收集／同外观已有（其他来源）／此来源已收集／临时入藏（附说明）／不可收集／未知；无外观物品（戒指、饰品等）不加行。三端装绑和正式、无限拾绑按账号判定。仅 MoP 拾绑跨甲未收集时显示不可收集，装绑跨甲提示换对应护甲职业绑定。颜色取 Core 主题 token（未收集 `accent`、临时 `warning`、已入藏 `muted`）。
- **挂钩机制**：Forever 与 Retail 注册 `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item)`；Forever 与 Mists 另对 GameTooltip、ItemRefTooltip、ShoppingTooltip1–3、ItemRefShoppingTooltip1–3、WorldMap 对比提示挂 `OnTooltipSetItem`（帧存在才挂）。每个 tooltip 按渲染记标记，`OnTooltipCleared`／`OnHide` 时清除，多条路径同时触发也只加一次。`ADDON_LOADED` 时重跑幂等安装，补挂晚加载帧。
- **性能**：结果按物品串与数据版本缓存（`BoundedSet` 上限 256），重复悬停不再调用索引；未命中只走 `Index:ResolveItem` 的单外观路径，不触发整体重建。
- **可放心卖**：`GameTooltip:SetBagItem` 后置钩子只对随身背包（0 到已装备背包）追加「外观已入藏，可出售」；条件为此来源已收集或同外观已有，Forever 灰白装备按 `Rules:UnlocksOnLoot` 视为已解锁；无售价物品不标。
- **物品角标**：`MerchantFrame_UpdateMerchantInfo`／`UpdateBuybackInfo` 后置钩子加 `MERCHANT_SHOW`／`MERCHANT_UPDATE`，翻页与回购页都刷新；可新增外观用插件图标，当前来源永久收藏用绿色对勾，同外观其他来源用金色对勾，关闭商人时清除商人角标。三端扩展到背包、银行、任务、拾取、掷骰、手册、拍卖、邮件、交易、装备栏、动作条等物品位置。复用物品链接、按钮更新和悬停信息，切换内容时刷新。
- **任务奖励汇总**：`QUEST_DETAIL`／`QUEST_PROGRESS`／`QUEST_COMPLETE` 后一帧在 QuestFrame 右侧显示「完成此任务可新增 N 个外观」及列表（最多 8 件），按外观去重。Forever、Retail 可选奖励全部计入；Mists 可选奖励最多计 1 个并注明「只解锁你选择的那件」；读不到的奖励单列数量。
- **设置**：账号页注册 `settings.CreateSettingsPanel`，设置工作台「幻化助手」页有四个开关（悬停状态、可出售、物品角标、任务汇总），默认全开，存于各目标 `db.settings`（缺省视为开启，schema 不变）。新增 Core 能力检查 `settings-workbench:2`，最低 API 仍为 15。
- **B-005**：`Pages:CharacterLabel` 显式传 `{ nameMode = "short", realmMode = "omit" }`；插件内无其它角色名显示或「名-服务器」拼接。
- 测试：新增 `HintsSpec` 261 项（三端），`DataLayerSpec` 边界扫描纳入 `Settings`／`Hints`；11 组共 1334 项通过。

## Mists 0.1.1 / Forever 0.2.1 · 2026-12-15

- 幻化助手的「职业」页按全账号汇总，每个职业只显示一行，点击可展开各部位的可用数量和不可用原因。已有的采集记录可直接使用。

## Retail 0.1.0 · 2026-12-15

- 正式服 0.1.0 工作树接入总览、收藏、职业和记录，显示账号已收集数、职业可用数和入藏记录。正式服清单声明 12.1.7 与 12.2.0，配套 YiboCore Retail API15。

## Mists 0.1.0 · 2026-12-13

- 提供账号幻化总览、已收集外观、角色可用情况与入藏记录。
- 使用 Mists 原生来源状态区分临时与永久入藏，只有永久来源计入增量。
- 使用独立的 Mists 存档，需要 YiboCore API15。三个业务入口通道默认关闭，`/ytm` 打开页面。

## Forever 0.2.0 · 2026-12-12

- 在「记录」中分别显示来源类型和入藏类型，可按来源筛选。
- 修正制造物品在「记录」和「收藏」中被标为「不可收集」的问题，已有记录读取时同步修正。
- 优先增量更新受影响外观并精简索引，减少连续拾取、交任务时重复重建索引的内存开销。
- 保留最近 2,000 条详细入藏记录，较早的记录计入统计汇总。
- 需要带 `charts:1` 的 YiboCore API15。配套无限服构建为 YiboCore 0.16.4。
