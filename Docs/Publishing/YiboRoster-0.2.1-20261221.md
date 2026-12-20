# YiboRoster Forever 0.2.1 发布记录（2026-12-21）

源码提交 `4194f72`（功能），`2d1bfb1`（登记 CF／Wago 工作流与 CF 项目映射），均已推送 `origin/main`。

**实机验收：未做。** 用户 2026-12-21 决定直接发布。离线回归：引擎 1339 项、UISmoke 1462 项通过；`Tools/ReleaseNotes.py check`、统一构建 `-ValidateOnly` 通过。实机项见 [Roster 规划 13.4](../../YiboRoster/产品讨论与开发方向.md)。

上一次发布：Forever 0.2.0（CF 文件 10209876，2026-12-11）。

## 内容

见 `YiboRoster/ReleaseNotes.yaml` 与 `YiboRoster/CHANGELOG.md`：修 B-002（分支专业只算一种）、B-003（不可选项灰显并给原因）、B-004（删除方案后编号复用；原始现象离线未复现，待实机）、B-005（Roster 部分，短名）；移除「起名」页签。

## CurseForge（项目 1864765，`yiboroster-alt-roster-planner`）

| 目标 | 版本 | Actions run | CF 文件 ID | HTTP | 包 SHA-256 |
| --- | --- | --- | --- | --- | --- |
| Forever | 0.2.1 | 50654310852 | 10473469 | 200 | `f1ffdd462a763a5cb63197b8a28d1f45117cab954cb20f49446f976145f37ec6` |

release 类型，审核后自动发布。渠道说明取自 `ReleaseNotes.yaml` 玩家版。

本地玩家包 `Builds/YiboRoster-forever-v0.2.1.zip`（构建时间戳不同，哈希与 CI 不同）：`f3bf2a98…`。

## Wago

Roster 尚无 Wago 项目，工作流已登记 `YiboRoster`。待用户在网页创建项目后登记 `Tools/WagoProjects.psd1`，再走 prepare → publish。
