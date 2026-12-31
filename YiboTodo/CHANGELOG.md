# Forever 0.1.2 — 2027-01-01

- 空列表按提示文本实测高度排列分页和角色名单，非空矩阵增加表头底色。

# Forever 0.1.1 — 2026-12-27（首发候选，未发布）

- 合并未发布的 0.1.0。新计划默认固定创建角色，可选固定名单或动态资格；保留逐角色与共享进度，校验适用人数。用户已确认新版角色选择流程，详见[编辑器验收](Docs/Forever-0.1.0-编辑器验收.md)。

- 修正计划输入、分字段提示及保存定位；预置名可编辑，图标、专业和周期可选，专业冷却只列已有记录并补双语名称。

- 源码默认清单改为 Hint；原 MoP 清单原样移到 `_Mists.toc`，1.5.0 和 YiboTodoDB 不变。`_Forever.toc` 使用 16001、API16 及独立 YiboTodoForeverDB schema 1。
- Forever 增加 Core 托管的计划矩阵、五种调度、模板、勾选、角色/账号范围、专业及等级条件、设置与双语入口。提供 `action.opportunities` v1 手动计划；实验观察不产生就绪机会。详见[实施与验收](Docs/Forever-调查与交互.md)。

# YiboTodo 1.5.0

## 未发布 — 行动中心机会来源（2026-12-18）

- 新增 `action.opportunities` v1.0 来源 `YiboTodo:opportunities`（`Opportunities.lua`），让新版行动中心（YiboTaskHub 1.0）显示 Todo 待办。三类关注均默认开启，每类每次最多 3 条：
  - **当前角色的待办**（`YiboTodo:todo-current`）：当前角色未完成的日常、周常与特殊活动（诺米、农场、烹饪／钓鱼／珠宝日常、纳特三鱼、暗月、布林顿等），每项一条；3 小时内重置为高优先级并带到期时间，否则中优先级。
  - **专业冷却就绪**（`YiboTodo:cooldown-ready`）：当前角色每个就绪冷却一条（高优先级）；其他角色每个角色一条，明细列出就绪冷却（中优先级）。
  - **其他角色的待办**（`YiboTodo:todo-others`）：其他角色重置前未完成的项目，每个角色一条，24 小时内有项目重置为中优先级，否则低优先级；明细最多 6 行。
- 只读取账号页使用的同一份缓存快照，遵守监控设置、Core 隐藏角色与 Todo 等级筛选。未观察到的项目不算未完成：从未在任务日志中出现过的日常、未观察过的特殊活动、状态未知的冷却都不产生提醒。
- 触发：登录与重置；Todo 每次记录变化后只在提醒结果实际改变时通知行动中心，到达 3 小时／24 小时优先级边界时再通知一次。不监听背包与区域，计算时不读取任务日志或专业窗口。
- 在行动中心点击「打开来源」会打开 Todo 页面并定位到对应角色与项目列（必要时切换服务器范围）。
- 需要 YiboCore API16 与 `business-providers:1`；Core 较旧时不注册此来源、不提示，Todo 最低要求仍为 API14。旧 `action.todo` v1 来源保持不变。
- Adds an `action.opportunities` v1.0 source so the new Action Hub lists Todo tasks: current-character dailies/weeklies/special activities, ready profession cooldowns and other characters' unfinished tasks. Unobserved items are never treated as incomplete. Requires YiboCore API16; older Core leaves it off silently.

# YiboTodo 1.3.1

## YiboTodo 1.3.1 — 商业冷却修复（2026-11-25）

- 修复熊猫人之谜中贾德的特制能量源实际可制作、账号待办却显示已完成的问题。打开本人专业窗口会用新观察更新状态。
- 只有当前玩家的制作成功事件会记录冷却。制作后的短暂同步期间保留完成状态。
- Fixed a Mists issue where Jard's Peculiar Energy Source could show as completed while ready to craft.

## YiboTodo 1.3.0 — 像素线宽（2026-11-22）

- 账号页数据行、账号共享行、项目图标框与当前角色可执行描边改用 YiboCore 像素线：1 线宽按物理像素绘制，相邻行只共用一条线。
- 最低配套 YiboCore Mists 1.13.0 / API 14，并检查 `pixel-line:1`；Core 版本不足时提示升级并停止初始化，任务周期与角色存档保持不变。
- 误装保护：加载时先确认当前客户端为熊猫人之谜，并确认 YiboCore 已就绪、API 14 与所需能力可用，之后才创建或修改 `YiboTodoDB`、向 Core 注册。误装到其它客户端时只提示“请安装 YiboTodo 熊猫人之谜版本”并停止，不改动存档、不注册页面与入口；Core 未就绪或版本不足时提示升级并停止。

# YiboTodo 1.2.5

## YiboTodo 1.2.5 — 刷新与快照性能维护（2026-10-30）

- 减少账号快照中的重复领域读取、目录遍历和状态刷新；稳定状态转换时复用计时器。
- 保留现有任务判定、业务历史与角色存档。
- 包含 Todo 目录当前已确认改动；本次只生成 Mists 安装包。

- 暗月及节日活动统一使用Core日历当天查询，主动请求并在日历同步后刷新；异常多年基准先校正，未就绪或失败保持未知。
- 需要Core1.12.8 / API13及 `calendar-day-query:1`，保留既有任务周期和完成记录。原始异常来源继续观察。
- 专项与行动中心离线回归通过，完整结束边界及安装包客户端验收仍待完成。本地包未上传发布渠道。

English: Uses Core calendar-day-query:1 for Darkmoon and holiday availability, including stale calendar anchor recovery and asynchronous refresh. Requires Core 1.12.8 / API13 with the new capability.

# YiboTodo 1.2.3

**暗月完成状态修复版，尚未上传发布渠道。**

- 修复暗月钓鱼等专业任务已交付却仍显示可处理：周期键存在分钟偏差时，按原始交付时间识别本轮完成记录，保留历史数据并继续遵守周四重置。
- 2026-10-20 用户确认：重载后暗月钓鱼已正确显示完成。其余场景的验证范围见专项记录。
- 2026-10-22 工作树追加修复：主动请求日历并在同步后刷新账号快照，按服务器日期与当前浏览月份计算查询偏移；未同步、读取失败不再断言关闭，移除首个周日公式回退。客户端待验，未重新打包。
- 同日复发追查：客户端日历基准落在2021年，相对查询返回空列表；暗月与节日统一接入Core `calendar-day-query:1`，由Core校正异常多年基准再查询。需要更新Core并完整退出重进，新增代码客户端待验。详见仓库 `_NonRelease/CalendarAnchor/README.md`。

# YiboTodo 1.2.2

**暗月周期修复版，尚未上传发布渠道。**

- 移除图标动作成功时对整个按钮的短暂透明度变化，避免图标及已添加目标角标一起闪烁。
- 修复暗月马戏团同月再次开幕时沿用上次完成状态的问题：每轮周日 00:00 建立独立周期，周四 07:00 切换第二周期；有效旧完成记录按交付时间保留，账号视图和行动中心同步刷新。

# YiboTodo 1.2.0

**当前工作树版本，尚未发布。上一个已发布版本为 1.1.2。**

- 适配 YiboCore 1.12.0 / API v13 工作树：检查语言服务、公共角色名格式化与账号入口能力，最低 Core API 提升至 v13。
- Todo 页面注册文案接入 Core.Locale 中英文资源；角色名改用 Core 的 FormatName；业务入口默认关闭，由玩家在 Core 统一设置中选择。
- 账号矩阵列宽根据当前语言标题测量；英文列头使用 `Cooldowns` 与 `JC`。
- 设置页的监控组与静态目录项目按稳定 ID 显示中英文资源，游戏动态名称保留客户端原文。
- Provider（API v11）与主动目标（API v12）的能力门槛保持独立，不因整体 Core 最低版本变化而改变契约。

## 历史版本

# YiboTodo 1.2.0

**当前工作树版本，尚未发布。** 本文件下的 1.2.0 与“未发布”条目记录仓库功能及其发布状态；不得视为已上传 CF 的版本。

## 未发布 — 活动主动添加（2026-10-10）

- 专业冷却、农场、诺米、日常和特殊活动可按其业务目录添加角色或明确账号范围目标；来源仍负责状态、周期与完成判断。
- 兼容一次已确认的专业冷却可作为本周期完成证据；预计可用、未扫描和过期快照不会被当作完成。目标能力需要 Core API v12 / `business-item-actions:1`；基础 Provider 使用 Core API v11。

目标评估在专业数据尚未就绪时提供可选 display.item／icon 元数据，供行动中心显示目录图标；待核实状态与执行准入仍由来源规则决定。

诺米任务投影补传物品／图标元数据，行动中心复用原业务图标；状态与操作定义保持一致。

## 未发布 — 行动中心图标执行（2026-10-10）

- action.targets v1.2 通过 Core 提供 GetClickAction／AfterClick；Task 主列表和悬停可使用诺米物品、选中诺米，以及打开专业／制作一次。
- Todo 原图标与 Task 复用 Actions:Describe，执行由硬件点击的安全按钮完成；专业点击后走原合并采集，不提前完成目标。

## 未发布 — 农场目标修复（2026-10-10）

- 目标校验补查 farmOperations 目录，农场操作可主动加入行动中心。复用原农场快照与日重置规则；无观察时待核实，一次已验证操作仍按既有整轮投影，不另建完成规则。

## 未发布 — 行动中心显示目录（2026-10-10）

- action.todo 来源新增可选 displayGroups 目录与 task.displayGroup，公开稳定项目 ID 和标题。专业冷却目录不依赖角色是否采集，诺米／活动继续由来源维护目录。
- TaskHub 可逐项目保存展示偏好；不修改 Todo 的监控、采集、完成判断或数据库。沿用现有 Core Provider 契约与版本检查。

## 未发布 — 任务链性能修复（2026-10-10）

- 2026-10-10 性能修复：不变日常／活动观察不再失效全账号快照；固定整分钟重置边界，避免逐秒漂移。任务链角色枚举使用 Core character-identity:1；最低 Core API v11 并检查该能力。

详见 [性能修复记录](../Docs/任务链-性能异常修复-2026-10-10.md)。

## 未发布 — 全量现有待办接入行动中心

- 专业冷却 Provider 扩展到全部已监控且适用的目录组，保持既有来源 ID 与任务身份，物品和图标取自原快照。
- 新增 `YiboTodo:activities`，从主视图 `monitoringProjects` 输出农场、烹饪、珠宝、钓鱼日常、纳特三鱼、开放期暗月及布林顿；诺米保留独立来源。
- 布林顿按账号只输出一条任务，执行候选限制在请求角色范围；完成由来源判断，次日按原规则恢复。
- 特殊活动模型补充自身周期、作用域、观察时间与下次变化时间；中心不计算业务重置。
- TodoSourcesSpec 177 项及原行动中心 359 项检查、Todo 全部烟雾回归通过。新增 TOC 文件，须完整退出游戏后重新进入；未发布、客户端待验收。
- 契约、范围和验证见 [全量接入记录](../Docs/行动中心-Todo全量接入.md)。

## 未发布 — 诺米来源接入

- 新增 action.todo v1.0 Provider `YiboTodo:nomi`，复用已有诺米项目、日常周期及已确认资格，供行动中心展示所有监控角色的工作。
- 可处理、待交付、今日已完成与未知保持来源判断；完成后中心移出该角色工作，次日按持续资格恢复可接取，谢师礼不推断重复日常资格。
- 诺米与神纹布分别保存来源代际、版本和派生指纹，独立通知；多来源注册幂等，注销清理排队生命周期。
- 新增 ActionNomi.lua 加载项，更新后须完整退出并重新进入游戏；基础 Core 要求继续为 API v10，新集成单独要求 API v11。
- 自动化和客户端验收证据见 [O3 记录](../Docs/行动中心-O3-诺米字段映射.md)。未发布、客户端待验收。

## 未发布 — 行动中心来源接入

- 新增 action.todo v1.0 Provider `YiboTodo:profession-cooldown`，只读输出已监控的神纹布冷却，复用自己的 Snapshot／State／Schedule。
- 冷却就绪输出“准备·核对材料”；未观察、估计或跨重置的旧快照保持待核实，不推断材料齐全或完成。
- 公开输出保存稳定 epoch／revision 与可再生指纹元数据，业务变化提交后合并通知；查询和重载保持任务身份。
- 新集成单独检查 Core API v11 / business-providers:1；基础待办继续使用原 API v10 / account-view:2。旧 Core 提示升级并停止新增集成。
- ActionIntegrationSpec 与既有冷却／动作／旧日常回归通过，未发布、客户端待验收。

## 未发布 — 性能修复

- 完整账号快照重建时只读取一次当前角色，烹饪和旧日常项目复用该身份判断，避免逐角色、逐项目复制 Core 角色记录。
- 将活动监控列说明改为账号待办首次打开提示，并提高最低 YiboCore API 要求至 v10。

## 中文

- 修复暗月马戏团任务周期的重置判断，避免周四重置后仍沿用旧周期状态。
- 修复任务日志条目计数返回多个值时的读取错误。

## English

- Fixed Darkmoon Faire task cycle detection so the previous cycle does not persist after the Thursday reset.
- Fixed quest log entry counting when the API returns multiple values.

## 未发布 — 状态同步与每日准备

- 专业精确目标与账号快照复用图标、专业及配方动作描述；Todo 变化继续经 Core 通知 Task 失效缓存。
- 每日重置后的预计可用在 Task 中显示准备，保留预计置信度与原采集时间；无观察、未知专业与冲突继续待核实。
- 成功制作的日冷却证据不被同周期滞后零冷却刷新覆盖，下一周期接受新扫描。

- 修正已学习且可制作、冷却接口无数值的配方：沿用 Todo 的 actionable 投影为准备，明确冷却待确认；不作为制作完成证据。

- 暗月活动结束时，精确目标查询明确返回活动未开放，行动中心同步隐藏目标；保留目标及历史供下次活动恢复。来源缺失仍待核实。
