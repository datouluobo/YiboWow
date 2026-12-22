# YiboNPCInteract MoP 4.0.8／无限 1.0.6 发布记录（2026-12-20）

源码提交 `28f1dcd`（功能）；`f139838`（登记 CF／Wago 工作流映射）、`af36dc7`（Wago 描述）、Wago 项目登记提交均已推送 `origin/main`。

**实机验收：未做。** 用户 2026-12-20 决定按 YAO 同样的流程先发。离线回归全部通过：AutomationSpec 94×2、DialogueSpec 198×2、NPCPanelSpec 123／126、ForeverSpec 233、TransitionSpec 源码 28×2，本地实际 ZIP 包模式 28×2；本地化、Lua 语法、`Tools/ReleaseNotes.py check`、双端 `-ValidateOnly` 通过。实机项见 `YiboNPCInteract/TEST_CHECKLIST.md`。

上一次发布为 MoP 4.0.7／无限 1.0.5（CF 文件 10224730／10224750，2026-12-11）。

## 内容

见 `YiboNPCInteract/ReleaseNotes.yaml` 与 `YiboNPCInteract/CHANGELOG.md`：自动打开服务或选择对话时，在聊天栏说明是哪条规则（新开关「在聊天栏说明自动操作」，默认开）；第三方接管自动对话或自动接交时，说明交给了它哪些功能，并在优先级列表中标出（不写对方插件的关闭方法）。

两端安装包都是双根目录：`YiboNPCInteract/` 和 `YiboQuestBlocker/`（迁移桥，C9 过渡期）。

## CurseForge（项目 1570489，`yibonpcinteract`）

| 目标 | 版本 | Actions run | CF 文件 ID | HTTP | 包 SHA-256 |
| --- | --- | --- | --- | --- | --- |
| Mists | 4.0.8 | 50565922601 | 10458020 | 200 | `2751e822f7861be15e82a42f25d781d47f0094cb7deedeb96c95b10a0c9837b7` |
| Forever | 1.0.6 | 50565926217 | 10458021 | 200 | `f10c222fa695d2b8f4a5e2e9dbff079d674d548053cf1adb68854c6a9339adad` |

上传为 release 类型，审核后自动发布。2026-12-20 用 CurseForge 公共 API 核对，两个文件的 `fileStatus` 都是 4（已批准），`isAvailable` 为 true。渠道说明取自 `ReleaseNotes.yaml` 玩家版（`Tools/Get-ChannelReleaseNotes.ps1`）。

本地玩家包（`Builds/`，构建时间戳不同，哈希与 CI 不同，不作为渠道文件）：Mists `7966bf88…`，Forever `6108dbcf…`。

## Wago（项目 ZKbAvR61，`yibonpcinteract-npc-interaction-quest-blocker`）

项目由 2026-12-20 用户与 Alma 在网页上创建（Custom 方式，分类 Quests & Leveling，链接照 YAO 的格式，Logo 用 512 像素图标）。Description 编辑器不接受脚本输入，由用户手动粘贴 `Docs/Publishing/Wago-YiboNPCInteract-description.md`。新建前后台只有 Core、TaskHub、YAO 三个项目，没有任何 YNI 版本。

按 2026-12-20 新规则：不二次确认，不需要 GitHub 批准，核对记录由 `New-WagoStandingReview` 自动生成。

| 目标 | 版本 | prepare run | publish run | HTTP | 包 SHA-256 | 防重占位 |
| --- | --- | --- | --- | --- | --- | --- |
| Mists | 4.0.8 | 50566506504 | 50566665322 | 201 | `dbfe3c763d384dc09977400a29a74672511a81a7f726228365c3c9650d9725c4` | `wago-reservations/bab3d414…6870` |
| Forever | 1.0.6 | 50566509913 | 50566668690 | 201 | `3c72b0620c48aa049b3db625b518a5587d698b5d1933ee86f1afd9be34721c11` | `wago-reservations/c58d8e67…9e28` |

公开版本页（stable）已列出 `YiboNPCInteract-mists-v4.0.8`（5.5.4）和 `YiboNPCInteract-forever-v1.0.6`（1.60.1），各 1.66 MB。

## 待办

- 按 `YiboNPCInteract/TEST_CHECKLIST.md` 实测，重点是 MoP 的飞行、训练师、旅店直达。
- Wago App／CF App 的实际安装和覆盖更新未验证。
