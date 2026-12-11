# YiboRoster 更新日志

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
