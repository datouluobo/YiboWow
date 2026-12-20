# YiboAutoOpen Mists 1.2.13／Forever 0.1.6 发布记录（2026-12-20）

源码提交 `acc028f`（功能）＋ `73b9af8`（登记 CF／Wago 工作流映射），均已推送 `origin/main`。

**实机验收：未做。** 用户 2026-12-20 决定先发：掷骰窗口与副本暂停不便实测，之后遇到问题再修。离线回归全部通过（TestRunner、EntrySpec 184、ForeverSpec 21、CoreLocaleSpec 双端），双端构建器 `-ValidateOnly` 与 `Tools/ReleaseNotes.py check` 通过。

上一次实际发布为 1.2.11／0.1.4；1.2.12／0.1.5（入口默认全关）从未单独发布，内容随本版一起带出。

## 内容

见 `YiboAutoOpen/ReleaseNotes.yaml` 与 `YiboAutoOpen/CHANGELOG.md`：`/yao on|off|retry|help`、副本内不自动开包（默认关）、团队掷骰窗口暂停、Mists 默认目录去掉 199210／200238／200239（目录 v2 迁移）、深渊蚌 52340 拒绝入目录、无 Core 名称解析冷缓存与全角空格。

## CurseForge（项目 1696556，`yiboautoopen`）

| 目标 | 版本 | Actions run | CF 文件 ID | HTTP | 包 SHA-256 |
| --- | --- | --- | --- | --- | --- |
| Mists | 1.2.13 | 50562419231 | 10457411 | 200 | `137dbf53c91846548d61a7214c4d4c37fcc45042d13dfc15e1fd0508b690b7fa` |
| Forever | 0.1.6 | 50562540756 | 10457447 | 200 | `9a26960a40e930750e44bb153290d5593afbc7bf9f94a497246b1f35f1b7f9fc` |

上传为 release 类型、审核后自动发布。审核状态与公开页面待核对。项目 ID 通过 CurseForge 公共 API 按 slug 查得，已登记到 `Tools/CurseForgeProjects.psd1`。

本地玩家包（`Builds/`，与 CI 包哈希不同，因构建时间戳不同，不作为渠道文件）：Mists `9764f7c7…0f88`，Forever `40299d45…8d`。

## Wago

YiboAutoOpen 在 Wago 上尚无项目。待用户在 Wago 后台创建项目后，把 ID 和 slug 登记到 `Tools/WagoProjects.psd1`，再按 [Wago 自动上传操作与核对](Wago自动上传操作与核对.md) 走 prepare → 人工核对 → publish。`wago-release-prepare.yml` 已加入 YiboAutoOpen 选项。
