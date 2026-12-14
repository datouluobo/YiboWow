# YiboNPCInteract CurseForge Alpha 过渡验收

**仍在引用的历史证据。** 本页证明旧 Alpha 的更新、迁移与恢复行为。双根迁移及 `/yqb` 兼容仍在使用，正式候选的实机与 CurseForge App 更新另行验收。[当前过渡范围](../../Docs/YiboNPCInteract-产品规划.md)

2026-11-29 用户确认新技术名为 `YiboNPCInteract`，授权原 CurseForge 项目 `1570489` 的 Alpha 测试。两端分别打包。工作区正式 YQB 源码及玩家安装目录保持原状。

| 目标 | 旧 Release 文件 ID | Alpha 候选 | Interface | 旧变量 | 新变量 |
|---|---|---|---|---|---|
| MoP | 9823626，3.3.0 | 3.3.1-alpha.1 | 50504 | `YiboQuestBlockerDB` | `YiboNPCInteractDB` |
| Forever | 9823630，0.2.0 | 0.2.1-alpha.1 | 16001 | `YiboQuestBlockerForeverDB` | `YiboNPCInteractForeverDB` |

每个 ZIP 含 `YiboQuestBlocker/YiboQuestBlocker.toc` 和 `YiboNPCInteract/YiboNPCInteract.toc`。旧目录仅含该目标的按需迁移入口，新目录运行原有任务屏蔽实现。若客户端仍选中原业务 TOC，新包在业务 Lua 执行前停止。新档优先，旧档只供首次导入。新端验证实际客户端及 Core API 14、其现有能力和就绪状态后才导入。Core 的业务 owner、页面、入口 ID、Broker 名称及 `/yqb` 沿用，媒体路径使用新目录。此次无新增 Core 业务能力。

构建使用统一发布工具的 profile、目标 TOC 引用检查和 Lua 5.1 校验。两根例外限此次 Alpha，由独立构建脚本输出到本目录。两个已发布旧文件从 CurseForge CDN 下载核对，与本地验收起点字节一致。实际 ZIP 覆盖到对应旧包保留原文件，用现有业务回放工具完成双端各 11 项离线检查，包括旧档独立、账号／角色规则、暂停、筛选、单次加载桥、干净启动、禁用桥、误客户端和残留旧业务清单。磁盘文件保存和 App 管理行为待实测。

## 提交记录

2026-11-29 Forever 0.2.1-alpha.1 已作为原项目 1570489 的 Alpha 提交，文件 ID 9887869，游戏版本 1.60.1。后台确认上传成功。MoP 3.3.1-alpha.1 同项目文件 ID 9887908，游戏版本 5.5.4。作者后台已确认两份文件均为 Approved / Alpha，CDN 下载与本地对应候选 SHA256 一致。

App 隔离根目录及测试旧档 SHA256 记录于本地 CFAppTest/Manifest.json。两个根目录包含游戏识别所需的本地客户端元数据与可执行文件副本，以及独立的空 AddOns 与合成旧档。CurseForge Standalone 1.328.0.43478 已识别这两个隔离实例。目录未包含可运行游戏的数据文件。原游戏目录未用于更新。

## CurseForge App 验收

1. 将候选作为 Alpha 提交原项目，MoP 仅标 5.5.4，Forever 仅标 1.60.1。记录审核状态和 Alpha 文件 ID。作者后台将 Alpha 描述为 App 不可见，官方支持页则说已选择接收 Alpha 的 App 可同步。以本项目实际结果为准。
2. 在独立游戏安装或已隔离的测试安装中，由 App 安装上表旧 Release。两端现有真实游戏路径的 YQB 源码目录都是 Junction，不能让 App 对这些 Junction 执行更新。
3. 顺序在旧版各写入一条可辨认的全局规则、角色规则及一组开关。保存后完全退出客户端，记录旧存档和旧 TOC 哈希，保留备份。
4. 只在测试项目上切换 Alpha 通道并点击更新。记录是否出现更新、安装的文件 ID、App 是否仍识别为项目 1570489、新旧目录、旧 TOC 和迁移入口字节是否与 Alpha ZIP 一致。手动解压不能作为这一步的证据。
5. 分别登录确认 `/yqb`、原规则与 Core 入口设置。修改一项、重载、完整退出重登，核对两个独立存档文件和业务单次初始化。两端分开运行。

## CF App 实测结果

2026-11-29 分别选择路径已核实的隔离实例 MoP Classic 2 与 Forever。App 安装旧 Release 后，两端磁盘均只有旧业务目录，测试旧档 SHA256 与安装前一致。只有 YiboQuestBlocker 单插件切换至 Alpha。两端都出现原项目更新按钮，各点击一次后原项目行显示对应 Alpha 已安装。

| 目标 | 从旧 Release 到 Alpha | 更新后的 YiboQuestBlocker | 更新后的 YiboNPCInteract | 测试旧档 |
|---|---|---|---|---|
| Mists | 9823626 → 9887908 | 2 个文件，旧 TOC 改为按需 Bridge | 22 个文件 | SHA256 不变 |
| Forever | 9823630 → 9887869 | 2 个文件，旧 TOC 改为按需 Bridge | 24 个文件 | SHA256 不变 |

两端 App 都以 Alpha ZIP 内的过渡入口替换旧 TOC，并移除旧业务文件。所有已安装文件逐一与已获批的 ZIP 比对哈希一致。双端各 12 项用实际 App 安装字节的 Lua 回放通过，其中一项直接检查从磁盘保留下来的合成旧档导入规则和开关。此次 App 验收确认更新和保留旧档。实际 Alpha 的游戏内验证见下节。技术名迁移探针的双端实机证据另见阶段 0 记录。未提交 Release。

## 日常客户端 Alpha 实机

本轮先测 Forever。已在日常无限服根目录的 `_YiboNPCInteractAlphaTest` 保存原 YQB Junction、旧 YQB 与 Core 存档备份及 SHA256 清单。4 份备份复核通过。日常无限服 `AddOns` 中用获批的 9887869 ZIP 临时安装两个普通目录。Forever 采样、退出和恢复完成后才切到 MoP。

通过 `/yqb` 查看原规则，采样首次登录、重载和完整重登的新业务初始化与新库绑定，并检查桥接目录只在首次读档时加载。客户端退出后用 `Compare-LiveSettings.lua` 对照真实旧档备份及新档。恢复联接后，归档候选目录和本轮新档，并校验测试前的旧设置文件。记录只包含状态和规则计数。

- **Forever 0.2.1-alpha.1 / 9887869**。用户在 `/reload` 后和完整退出重登后均确认 `YQB Alpha true false true`，新版已初始化、旧桥未加载且绑定新版存档。首次登录未取得命令输出。新存档已落盘，并与实际旧档备份核对，全局与角色规则、设置及筛选字段一致。该无限服旧档样本没有全局规则，新档含 3 个角色记录。已归档测试新档并恢复原 Junction，核对旧设置备份无损。
- **Mists 3.3.1-alpha.1 / 9887908**。Forever 完全退出后，已备份原 Junction 和 8 份 YQB／Core 存档，哈希已复核，已临时安装 Alpha。新档落盘，核对 8 条全局规则、角色规则、设置及筛选字段一致，新档共含 33 个角色记录。实机首次登录 `YQB Alpha true true true`，旧桥加载并绑定新库；完整退出重登和后续 `/reload` 均为 `YQB Alpha true false true`，直接读取新库。已归档测试目录与新档并恢复原 Junction。

两端恢复后复核原 Junction 指向仓库 YiboQuestBlocker，原 YQB 存档（Forever 2 份、Mists 4 份，含 .bak）SHA256 与测试前一致。实际 Alpha 的两个目录和迁移后的存档分别保留在客户端根目录的 _YiboNPCInteractAlphaTest/AfterTest。测试通过，待发布检查。本轮只测试 Alpha。

2026-12-01 用户确认已在原 CurseForge 项目 1570489 手动归档 Forever Alpha 9887869 和 MoP Alpha 9887908。本地过渡 ZIP 与验收证据保留。改名方案验证已完成，后续开发及正式发布暂缓，YQB 沿用原正式版本。

同日（2026-12-01）用户决定恢复改名开发：新功能完成后以新名发布，过渡版本由统一构建器正式支持双根目录。本目录的脚本和验收项作为正式实施的起点，见 [YiboNPCInteract 产品规划](../../Docs/YiboNPCInteract-产品规划.md#21-迁移进入正式源码的工作)。
