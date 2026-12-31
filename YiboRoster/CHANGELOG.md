# YiboRoster 更新日志

## Forever 0.3.1 — 2027-01-01

- 方案页签按操作区剩余宽度排布，结果表头增加底色和分隔线，入口预览使用交替行色。

## 0.3.0（Forever）· 2026-12-30

- B-004 防误操作：新建、保存新方案、更新当前、另存为及已保存反馈；切换前保护未保存更改。旧方案消失未复现，保持待查。
- DEV-016：条件编辑器追加全专业覆盖、供料闭环与按护甲组附魔偏好，可组合、撤销和微调。复用原条件与存档结构。
- 离线回归及实机清单见[产品讨论 §13.5](产品讨论与开发方向.md)。

## 0.2.1（Forever）· 2026-12-20

修复 B-002～B-005（Roster 部分），砍掉起名页签（产品讨论 §13.1）。未改 Core、未改其他插件。

- **B-002 专业分支**：`Common/Engine.lua` 的 `ProfCandidateNodes` 只产生叶节点。父节点和中间节点（工程、锻造、锻造 · 武器、制皮）只有在已有角色的现状就是它们时才保留（「未选分支、原样保留」）。父节点上的锁定和条件按「任一分支」理解：旧存档里 `node = "engineering"` 的条件和锁照常可用，求解结果落到具体分支。计数本来就按 closure 每人算 1 次，不会因父子重复计数。显示上，`Format.NodeChoice` 写成「工程（任一分支）」，`Format.NodeCurrent` 写成「工程（未选分支）」。条件编辑器和格子编辑器的下拉改为父节点一行、分支缩进在下。结果表里保留的父节点现状显示「未选分支」。
- **B-003 不可选原因**：`Engine.CheckCellCandidates` 新增可选参数 `opts.reasons = true`，打开后多返回第三个值 `rejected = { {value, reason, index?, field?, by?} }`。reason 取 `excluded`／`locked`／`lockedOther`／`excludeClass`／`excludeRace`／`buildFor`／`soloFor`／`protected`／`raceClass`／`emptySlot`／`unavailable`。不传该参数时返回值和以前一样。`CellEditor` 把不可选项灰显，标「（不可选）」，悬停显示原因，并提示「n 项不可选」。点了也不生效。三态按钮不再隐藏：正在生成、角色已删除或格子固定时置灰，悬停说明原因（生成中另在按钮下写一行）。
- **条件编辑器小改**：增加一行提示。父专业写「学任一分支都算 1 人」，具体分支写「只计学了该分支的角色」，数量条件写「必须会剔除，尽量只排序」。
- **B-004 方案保存**：先补复现用例（`Tests/UISmoke.lua` 的 B-004 段，全部通过真实的下拉菜单行、生成和保存按钮）。旧代码下，「方案 1 → 新建 → 生成 → 保存」在同一会话、重载后、先载入方案 1 再新建这三条路径上都正确得到 2 个方案，方案 1 不变。下拉在重绘时由代码调用 `SetValue` 不会触发载入。旧代码唯一复现的失败：删掉方案 1 后再保存新方案，`NewPlanID` 会复用 `plan:1`，名称又叫「方案 1」，看起来就像覆盖了原方案。修复：`Data.NewPlanID` 改为编号只增不减，存档里新增可选的高水位字段 `lastPlanNumber`（仍是 schema 1，缺失时按现存最大编号推算）；跳过默认名已被其他方案使用的编号。`Session.Save` 在 planID 为空或已不在存档里时一律新建。`ClearAll` 同时清除高水位。
- **B-005 角色名**：`Format.Character`、`ConditionEditor` 的角色勾选列表显式传 `nameMode = "short"`。全插件只有这两处调用。UISmoke 的 Core 替身会统计没有传 nameMode 的调用，结果为 0。
- **起名页签**：`TABS` 只剩 plan、saved。删除 `tabNames`／`comingSoon`／`namesPlaceholder` 资源（中英文）和占位面板。页签状态只在会话内保存，`SelectTab` 和刷新时遇到未知页签一律回到「规划」。
- **测试**：新增 `Tests/BranchSpec.lua`（5 个用例）。引擎测试 1262 → 1339 项，UISmoke 1386 → 1462 项，全部通过。新增用例在旧代码上会失败（已用临时目录回放核对）。

## 0.2.0（Forever）· 2026-12-11

- 生成条件支持至少、至多和恰好人数，加入种族、角色范围和同角色的第二项条件。数量条件可在「必须」和「尽量」间切换。
- 可分别保护已有天赋、主专业、专业分支，设置空位策略、角色例外和两类改动预算。现有方案保留原条件与偏好，新规则由玩家开启。
- 条件编辑器显示命中角色与偏好差距，标出冲突条件、范围不足、固定角色和未采集的现状。经试算可行的放宽可在确认后应用和撤销。

English: Added scoped roster counts, required and preferred goals, change protections and budgets, and condition-level results and conflicts. Existing plans keep their saved rules.

## 0.1.2（Forever）· 2026-12-10

- 修复：窗口较矮、条件较多时，结果表只剩 1 行并分成很多页。现在结果表优先：至少显示 min(角色数, 6) 行，空间不够时依次压缩条件摘要（每类一行、放不下的收为“+n 条”，再不够收为一行总摘要）和详情区（先降到 3 行并在内部滚动，再收为只剩页签，点页签临时展开）。全部压缩后仍放不下时，整页纵向滚动，不再把表格切成一行一页。窗口变高时按相反顺序恢复。

English: Fixed the result table shrinking to a single row split over many pages in short windows. The table now keeps at least six rows (or every character if fewer). Conditions and details compress first, and the page scrolls only as a last resort.

## 0.1.1（Forever）· 2026-12-10

- 首发候选。规划现有和未来角色的阵容，比较备选方案，锁定或排除选择，处理条件冲突并安排专业交接。支持命名保存方案。
- 输入 `/yrs` 或从配套 YiboCore 的「账号与角色」打开阵容规划。小地图、Broker 和内置信息条入口默认关闭，可在 Core 设置中开启。

English: Initial release candidate. Generate and compare alt rosters, lock or exclude individual choices, resolve conflicting requirements, and review profession handoffs. Save named plans and open the planner with `/yrs` or from Account & Characters in the accompanying YiboCore. Optional launcher channels are off by default.
