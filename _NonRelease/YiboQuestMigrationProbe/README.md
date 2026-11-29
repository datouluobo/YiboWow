# YQB 技术名迁移阶段 0

适用 Mists 与 Forever。旧目录为 `YiboQuestLegacyProbe`，新目录为 `YiboQuestMigrationProbe`。两端使用四个不同的探针 SavedVariables，和正式 YQB 完全分离。这里验证 WoW 的存档文件交接机制，实际旧版 YQB 的数据结构与 Core 设置迁移留到正式实施。探针独立运行，Core API 和业务能力检查不适用。

## 实机采样

1. 确认目标客户端完整退出。在仓库根目录运行 `./_NonRelease/YiboQuestMigrationProbe/Set-ProbePhase.ps1 -Target Mists -Phase Seed`。无限服用 `-Target Forever`。工具读取 `Tools/ClientPaths.psd1` 并建立两个同名 Junction，已有的其它目录会拒绝覆盖。
2. 启动目标客户端并登录。首次确认两项探针已启用。输入 `/ygm`，预期 `state=legacy-entry-blocked legacy=1 new=0`。完整退出，确认该客户端账号下的 `SavedVariables/YiboQuestLegacyProbe.lua` 有对应目标的测试库和 `<目标>-legacy`。可记录输出，避免抄录账号目录或任何正式存档。
3. 运行同一脚本，把 `-Phase Seed` 改成 `-Phase Bridge`。这只更新旧探针的目标 TOC，保留旧业务模拟文件 `Legacy.lua`。完整启动后输入 `/ygm`，预期 `state=migrated legacy=0 new=1 marker=<目标>-legacy fixture=true`。这个结果同时验证了旧名按需读档及旧业务文件未运行。
4. 输入 `/ygm mark`，改写新档标记。执行 `/reload`，再输入 `/ygm`，预期 `state=restored legacy=0 new=1 marker=<目标>-new fixture=true`。完整退出并再次登录，重复检查。最后核对新旧存档文件独立存在，旧档仍为 `<目标>-legacy`。两端分别采样，记录 build、Interface、项目号和输出。
5. 采样结束后退出客户端，核对 Junction 类型及实际目标，仅断开两个同名 Junction，保留探针源码及测试存档。若要重新跑首次迁移，先在退出游戏后备份当次测试账号的两个探针存档。已有新档优先，不能用已有新档重复验证首次导入。

源码 Junction 路径见 `Tools/ClientPaths.psd1`。2026-11-29 已在 `D:/Program/World of Warcraft/_classic_/Interface/AddOns` 建立上述两个同名 Junction，分别指向仓库 `_NonRelease` 下的同名目录，用于 Seed 采样。同日已在 `D:/Program/World of Warcraft Forever/World of Warcraft/_forever_/Interface/AddOns` 建立同样两个 Junction。双端实机采样完成。同日确认 Forever 退出后已断开两个探针 Junction，源目录和存档保留。MoP 仍在运行，待退出后断开。

## 实机证据

| 目标 | 客户端 | 旧入口基线 | 迁移入口覆盖 |
|---|---|---|---|
| Mists | 5.5.4.71089 / Interface 50504 / Project 19 | 用户确认 `state=legacy-entry-blocked legacy=1 new=0`，本机查到 `Mists-legacy` | 保留 `Legacy.lua`，用户确认 `state=migrated legacy=0 new=1 marker=Mists-legacy fixture=true load=true/nil/Mists`。`/reload` 及完整退出重登均确认 `state=restored legacy=0 new=1 marker=Mists-new fixture=true load=-`。磁盘旧档仍为 `Mists-legacy`，新档为 `Mists-new`。 |
| Forever | 1.60.1.71139 / Interface 16001 / Project 18 | 用户确认 `state=legacy-entry-blocked legacy=1 new=0`，本机查到 `Forever-legacy` | 保留 `Legacy.lua`，用户确认 `state=migrated legacy=0 new=1 marker=Forever-legacy fixture=true load=true/nil/Forever`。`/reload` 及完整退出重登均确认 `state=restored legacy=0 new=1 marker=Forever-new fixture=true load=-`。磁盘旧档仍为 `Forever-legacy`，新档为 `Forever-new`。 |

Forever 首次覆盖启动报告 `bridge-failed:nil legacy=0 new=0`。这次确认旧业务未启动，但未拿到桥接快照。探针改为在本身的加载事件结束后发起按需加载，再等一帧核对旧入口的加载事件。新增 `load=` 诊断分别报告加载返回值、原因和桥接目标。双端延迟加载模拟各九项通过。Forever 客户端重载后确认首次导入通过。

## 安装包与离线检查

用 `python ./_NonRelease/YiboQuestMigrationProbe/Build-ProbeFixtures.py` 生成四个非发布测试包，输出到 `_NonRelease/YQB-MigrationFixtures`。每个目标的 Seed 包只有旧目录，Bridge 包有两个目录，每个目录只包含本目标的默认 TOC 和唯一 Lua 入口。验证玩家包形态时请用独立游戏安装或隔离环境，不将 ZIP 解压到源码 Junction。先安装 Seed 并登录保存，再直接覆盖 Bridge，保留 `Legacy.lua`。角色内报告与步骤 3、4 相同。

2026-11-29 用 Lua 5.1 执行 `lua ./_NonRelease/YiboQuestMigrationProbe/Test-Probe.lua ./_NonRelease`，两端各九项离线场景通过。模拟运行实际探针代码，覆盖旧入口仍在、首次导入、已有新档优先、旧入口缺失、没有旧数据、禁用桥接、误客户端和错目标旧库。Lua 语法与四个 ZIP 的目录结构也已检查。客户端自动发现 TOC、磁盘存档行为与更新器安装行为仍需实测。

## CurseForge

- [WoW 上传处理器说明](https://support.curseforge.com/support/solutions/articles/9000210425-curseforge-file-processor-rejections-and-how-to-solve-them)要求 ZIP 根级条目均为目录，且至少一个根目录包含同名 TOC。这个检查允许双根结构，和[客户端找不到插件的单根排障建议](https://support.curseforge.com/support/solutions/articles/9000196615-known-issues)适用范围不同。
- [MoP 整合包文件 9240724](https://www.curseforge.com/wow/addons/yibocore-for-mop-account-qol-addons/files/9240724)有同作者发布多目录文件的先例，仅证实平台可以分发这类包。
- [YQB 原项目 1570489](https://www.curseforge.com/wow/addons/yiboquestblocker/files/all)从单根升级到双根尚无实测证据。本地探针不上传到原项目。后续须用获准的实际过渡候选，在可控渠道与独立游戏环境从 CF App 安装的旧版点更新，分别记录两端文件 ID、App 版本、升级前后的目录与旧 TOC、WTF 恢复及再次更新时的项目关联。审核通过、App 识别和登录迁移分别记录。
