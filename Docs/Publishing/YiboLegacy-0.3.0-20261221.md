# YiboLegacy Forever 0.3.0 发布记录（2026-12-21）

源码提交 `3d19deb`（功能与文档），`7816e98`（登记 CF／Wago 工作流与 CF 项目映射），`c690498`（登记 Wago 项目），均已推送 `origin/main`。

**实机验收：用户 2026-12-21 实测通过。** 离线回放 292 项断言通过（另做 20 处单点变异均被捕获），中英文本地化 144 键对齐，`Tools/ReleaseNotes.py check`、统一构建 `-ValidateOnly` 通过。次版本升级，发布前已做 no-negative-echo 审核。

上一次发布：Forever 0.2.0（CF 文件 10245564，2026-12-12）。

## 内容

见 `YiboLegacy/ReleaseNotes.yaml`：升级、配点、获得挑战点后自动更新，登出保存当前角色；离线快照过期提示；刷新失败提示；修复解锁后旧角色仍显示「未解锁」、新增地区冲掉离线探索、专业两页不一致、「仅看当前角色」影响职业等页面、奖励卡片首次缺少品质色。团本按开放后状态呈现。最低 YiboCore 仍为 Forever 0.8.1（API 15）。

## CurseForge（项目 1849160，`yibolegacy-legacy-progress-tracker`）

| 目标 | 版本 | Actions run | CF 文件 ID | HTTP | 包 SHA-256 |
| --- | --- | --- | --- | --- | --- |
| Forever | 0.3.0 | 50725783376 | 10494030 | 200 | `99f86d1643d4e7eb07c9020269628dc4e7b52f9550401651e29822e2f1a1e24f` |

release 类型，审核后自动发布。渠道说明取自 `ReleaseNotes.yaml` 玩家版。上传时待审核。

## Wago（项目 aNe9qgN2，`yibolegacy-legacy-progress-tracker`）

项目由 2026-12-21 用户与 Alma 在网页创建（Custom 方式，分类 Achievements，Website／License 指 CF 项目页，Support 指 CF 评论页，Logo 用 `Media/YiboLegacyIcon-512.png` 经 ChromeRelayUpload 上传）。Description 由用户粘贴 `Docs/Publishing/Wago-YiboLegacy-description.md`。

按 2026-12-20 规则：不二次确认，不需要 GitHub 批准。

| 目标 | 版本 | prepare run | publish run | HTTP | 包 SHA-256 | 防重占位 |
| --- | --- | --- | --- | --- | --- | --- |
| Forever | 0.3.0 | 50726442586 | 50726645564 | 201 | `673c7309b02218e6cec967b3bc8d82d641f3383b60f908671e459c1bd9a6eb43` | `wago-reservations/4c95f265…cef6` |

公开版本页（stable）已列出 `YiboLegacy-forever-v0.3.0`。

## 待办

- CF 审核结果待核对。
- 团本首领条件是否按角色记录：继续取证（客户端取证与接手说明 0.3.0 清单第 9 项）。
- 繁中客户端显示简体：待 Core 语言服务支持 zhTW。
