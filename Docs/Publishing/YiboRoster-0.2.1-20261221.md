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

release 类型，审核后自动发布。2026-12-21 用公共 API 核对：`fileStatus` 4（已批准），`isAvailable` true。渠道说明取自 `ReleaseNotes.yaml` 玩家版。

本地玩家包 `Builds/YiboRoster-forever-v0.2.1.zip`（构建时间戳不同，哈希与 CI 不同）：`f3bf2a98…`。

## Wago（项目 QN5BD76B，`yiboroster-alt-roster-planner`）

项目由 2026-12-21 用户与 Alma 在网页创建（Custom 方式，分类 Professions，Website／License 指 CF 项目页，Support 指 CF 评论页，Logo 用 `Media/YiboRosterIcon-512.png` 经 ChromeRelayUpload 直接上传）。Description 由用户粘贴 `Docs/Publishing/Wago-YiboRoster-description.md`。登记提交 `41a6c2c`。

按 2026-12-20 规则：不二次确认，不需要 GitHub 批准，核对记录由 `New-WagoStandingReview` 自动生成。

| 目标 | 版本 | prepare run | publish run | 包 SHA-256 | 防重占位 |
| --- | --- | --- | --- | --- | --- |
| Forever | 0.2.1 | 50655443919 | 50655567721 | `bcc3c259296b6fcbd33733fc35dcdd8c8379ec535c8437cff06dde61a5128b37` | `wago-reservations/fd550460…1f0b` |

公开版本页（stable）已列出 `YiboRoster-forever-v0.2.1`（1.60.1，1.49 MB），Wago 版本 ID `7QBG3v2d`。

## 待办

- 按 Roster 规划 13.4 实测，重点是 B-004 原始现象。
- Wago App／CF App 的实际安装和覆盖更新未验证。
