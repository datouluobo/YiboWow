# 当前版本发布回放

2026-12-10 起的发布回放入口。离线验证**当前工作区源码**构建出的安装包能否干净安装，以及从旧包覆盖升级。策略见[发布包约定 › 发布回放策略](../../发布包约定.md#发布回放策略2026-12-10)。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File _NonRelease\CurrentReleaseReplay\Run.ps1 -Addon YiboBuilds -Target Forever
# 指定升级起点：-From 0.3.3；首次发行没有旧包：-NoOverlay；保留临时目录排查：-KeepTemp
```

## 做了什么

1. 用 `Tools\Build-ReleasePackages.ps1 -OutputRoot <临时目录>` 从当前源码构建 YiboCore 和目标插件。不写 `Builds/`，也不归档旧包。
2. 解压新包，作为干净安装。
3. 从 `Builds/` 或 `Builds/Archive/<插件>/` 取升级起点包，先解压旧包，再把新包解压到同一目录，保留旧文件。默认取最近的另一个版本，可用 `-From` 指定发布约定中声明的起点。旧包只作为覆盖起点。脚本会列出旧包残留的 `.toc/.xml/.lua`。
4. `Replay.lua` 通过 `BusinessReleaseHarness-20261122/Harness.lua` 按客户端顺序加载 Core 包和插件包。多 TOC 包加载客户端选中的 `<插件>_Mists.toc` 或 `_Mainline.toc`。检查项如下：
   - 选中的 TOC 版本是新包版本；覆盖目录的加载链与干净安装一致。
   - 中文和英文客户端下，Core 都能初始化。插件版本与 TOC 一致，重复生命周期事件不会重复注册。
   - 用本会话存档重载后，注册次数与首次相同，原有存档顶层键都还在，也没有处理器错误。
   - 装到其他客户端时，在注册前和写库前停止。
5. 删除临时目录，不提交任何冻结副本。

插件需要额外客户端桩时，放在 `Fixtures/<插件>.lua`，返回 `{ Setup(env), AfterFile(file, env) }`。目前只有 YiboBeastPaths 需要。

本回放只覆盖通用安装、升级、加载链与目标隔离。业务行为继续由各插件 `_NonRelease/Tests`、`_NonRelease/<插件>Forever/Smoke.lua` 等源码测试覆盖。离线回放不能代替客户端加载和真实存档恢复，这一点见发布约定。

## 2026-12-10 首次运行

| 插件 / 目标 | 新包 | 覆盖起点 | 结果 |
| --- | --- | --- | --- |
| YiboCore Mists | 1.26.1-api15 | 1.26.0-api15 | 18/0 |
| YiboMail Mists | 1.6.1-api1 | 1.6.0-api1 | 152/0 |
| YiboTodo Mists | 1.4.1 | 1.4.0 | 72/0 |
| YiboBeastPaths Mists / Retail | universal 1.11.0 | universal 1.10.1 | 78/0、78/0 |
| YiboAltoBoss Forever | 0.3.2 | 0.3.1 | 60/0 |
| YiboBuilds Forever | 0.3.6 | 0.3.5 | 52/0 |
| YiboReputation Forever | 0.3.4 | 0.3.3 | 56/0 |

各覆盖起点都没有留下旧包独有文件。

## 历史冻结回放（不再运行）

下列目录是 2026-11-22～24 那批发布的一次性证据。它们回放的是当时**特定 ZIP 的解压副本**，结论已写入对应发布记录和台账，任务已经完成。解压副本已丢失，只剩空目录骨架，因此不再维护，也不再运行。脚本、日志和结果文本保留作记录。目录内的 `HISTORICAL.md` 注明对应的发布记录。2026-12-24 起，除 `YiboQuestBlockerRelease-20261122`（仍被 `YQB-MultiTarget` 引用）外，下表现存目录已移至 [`_NonRelease/_Archive/`](../_Archive/README.md)。

| 目录 | 对应发布记录 |
| --- | --- |
| `CoreRelease-20261122` | Docs/Publishing/YiboCore-1.13.0-API14-20261122.md |
| `MailRelease-20261122`、`VaultRelease-20261122` | Docs/Publishing/YiboMail-1.4.0-0.3.0-20261122.md、YiboVault-1.3.0-0.7.0-20261122.md |
| `YiboAltoBossRelease-20261122` | Docs/Publishing/YiboAltoBoss-2.9.0-0.2.0-20261122.md |
| `YiboBeastPathsRelease-20261122` | Docs/Publishing/YiboBeastPaths-1.10.0-20261122.md |
| `YiboBuildsRelease-20261122` | Docs/Publishing/YiboBuilds-1.6.0-0.2.0-20261122.md |
| `YiboCraftingRelease-20261122` | Docs/Publishing/YiboCrafting-1.3.0-0.2.0-20261122.md |
| `YiboLegendaryRelease-20261122` | Docs/Publishing/YiboLegendary-2.3.0-20261122.md |
| `YiboQuestBlockerRelease-20261122` | Docs/Publishing/YiboQuestBlocker-3.2.0-20261122.md |
| `YiboReputationRelease-20261122` | Docs/Publishing/YiboReputation-1.8.0-0.2.0-20261122.md |
| `YiboTaskHubRelease-20261122` | Docs/Publishing/YiboTaskHub-0.7.0-20261122.md |
| `YiboTodoRelease-20261122` | Docs/Publishing/YiboTodo-1.3.0-20261122.md |
| `SuiteRelease-20261122` | Docs/Publishing/Yibo-Addon-Suite-20261122.md |
| `MailVaultRelease-20261122`、`MailVaultHoverTest-20261123/-20261124`、`MailVaultTransitGoldTest-20261124`、`AutoOpenLockbox-20261124` | 整个目录为空。测试包 ZIP 已不在；SHA256 仍记录在 YiboMail/Docs/邮件倒计时推算与验收.md 和台账中 |

`BusinessReleaseHarness-20261122/Harness.lua` 仍在使用，作为本回放的加载器。同目录的 `Spec.lua` 是历史回放规格，不再运行。
