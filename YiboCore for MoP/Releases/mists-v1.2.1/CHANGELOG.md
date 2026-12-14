# Yibo Addon Suite - Account QoL Addons - Mists of Pandaria Classic - v1.2.1

Local release candidate / 本地发布候选；not uploaded / 未上传。

Suite snapshot containing all 15 Yibo addons released for Mists of Pandaria Classic. Component versions remain independent.
本整合包包含 熊猫人之谜怀旧服 已发布的全部 15 个 Yibo 插件。整合包与各插件分别维护版本号。

Source snapshot SHA256: 34ec1160842594ce9d5e19d122cfcde64b5e75369518dfcd8932de37087d29d1

## Included components / 本文件包含的具体组件

| Addon | Version | Required TOC dependencies / 必须依赖 | Optional TOC dependencies / 可选依赖 | Minimum Core API / 最低 Core API |
|---|---|---|---|---|
| YiboAltoBoss | 2.9.1 | YiboCore | - | 14 |
| YiboAutoOpen | 1.2.10 | - | YiboCore | Runtime capability check / 以运行时能力检查为准 |
| YiboBeastPaths | 1.10.1 | - | YiboCore | Runtime capability check / 以运行时能力检查为准 |
| YiboBuilds | 1.6.3 | YiboCore | - | 14 |
| YiboCore | 1.15.0 | - | LibDataBroker-1.1 | Provides API 14 |
| YiboCrafting | 1.3.1 | YiboCore | - | 14 |
| YiboCurrency | 1.1.5 | YiboCore | - | 13 |
| YiboLegendary | 2.3.1 | YiboCore | - | 14 |
| YiboMail | 1.5.1-api1 | YiboCore | - | 14 |
| YiboMounts | 1.0.3 | - | YiboCore | Runtime capability check / 以运行时能力检查为准 |
| YiboQuestBlocker | 3.3.1 | YiboCore | - | 14 |
| YiboReputation | 1.9.2 | YiboCore | - | 14 |
| YiboTaskHub | 0.7.1 | YiboCore | - | 14 |
| YiboTodo | 1.4.0 | YiboCore | - | 14 |
| YiboVault | 1.5.1-api1 | YiboCore | - | 14 |

## Installation, removal and update rules / 安装、删减与更新规则

# Yibo Addon Suite installation / 安装说明

Yibo Addon Suite is published as one package per game client: a Mists of Pandaria Classic package (`mists`) and a Forever package (`forever`). Each package contains every Yibo addon released for that client; each download contains a fixed component snapshot and every addon retains its own version. See the file changelog for the exact component versions. Install only the package for the client you play.

Yibo Addon Suite 按游戏客户端分别提供整合包：熊猫人之谜怀旧服（`mists`）与无限服（`forever`）。每个包含该客户端已发布的全部 Yibo 插件；整合包版本标识一次固定组件快照，各插件保留自己的版本号，具体版本以本次下载附带的 CHANGELOG 为准。只安装与所玩客户端对应的整合包。MoP 包内的 BeastPaths 维护包保留正式服 TOC，不代表整合包支持正式服。
## Manual installation / 手动安装

Exit WoW. Extract the addon folders directly into the matching client's Interface/AddOns directory. Keep the original folder names. `YiboCore/` is the primary addon folder; the other addon folders sit beside it.

完整退出游戏，把 ZIP 内各插件目录直接解压到对应客户端的 Interface/AddOns 下，保留目录名。`YiboCore/` 是主体插件目录，其余插件目录与它并列。

## Components and dependencies / 组件与依赖

All business addons may be disabled or removed individually. Keep YiboCore enabled while any addon marked as requiring it remains enabled. AutoOpen, BeastPaths and Mounts (MoP package) can run without Core; their Core settings or integrations then become unavailable. Core bundles its runtime libraries; a separate LibDataBroker installation is not required.

所有业务插件均可逐个禁用或移除；仍启用任何强依赖 Core 的插件时，必须保留并启用 YiboCore。AutoOpen、BeastPaths、Mounts（MoP 包）可独立运行，缺少 Core 时不提供相应统一设置或增强功能。Core 包含运行所需库，不要求额外安装 LibDataBroker。逐插件依赖见本文件配套 CHANGELOG。

Cross-addon integrations are optional. Removing a TaskHub source removes that source's tasks; TaskHub's own goals remain available. Without Mail, Vault loses the shared Mail snapshot and in-transit enhancement and uses its own collection. Without Vault, consumers lose Vault inventory enhancements. Compatibility is checked through Core capability contracts.

跨业务插件集成均为可选增强。移除行动中心来源插件会失去相应来源任务，行动中心自建目标仍可使用。移除 Mail 后，Vault 使用自有采集，不再获得 Mail 共享快照和在途增强；移除 Vault 后，消费方失去相应库存增强。能力兼容以 Core 契约检查为准。

## Wrong client / 装错客户端

Packages are not interchangeable between clients. An addon built for another client stops before reading or writing its saved data and prints a message; remove it and install the matching package.

不同客户端的包不可互换。装到其它客户端的插件会在读写存档前停止并提示；请删除后安装对应客户端的包。

## Overlay installation / 单体与 Suite 覆盖安装

Suite and standalone downloads use the same addon folder names and SavedVariables names. The last files copied win; no installer selects the newest component automatically. Compare component versions, not Suite's version against an addon version. Install Suite first, then overlay any standalone version you choose. A later Suite installation overwrites all included components and restores folders you previously removed. Disable unwanted addons in-game if you want to keep the complete Suite installed.

Suite 与单体使用相同目录和 SavedVariables 名称。最后复制的文件生效，不会自动保留较新组件；请比较具体组件版本，不能拿 Suite 版本与单体版本比较。可先安装 Suite，再覆盖自己选择的单体。之后再次安装 Suite 会覆盖全部包含组件，并恢复先前移除的目录；保留完整 Suite 时可在游戏内禁用不需要的插件。

Keep a compatible Core when mixing versions. Overlaying preserves existing settings because the package contains no WTF or SavedVariables data. Back up WTF before changing versions. Arbitrary downgrades are not guaranteed to read data migrated by newer versions. Copying over files also leaves obsolete files behind; follow any component-specific migration instructions. Review archive contents and component TOCs, then fully restart WoW after installation.

混用版本时须满足各插件最低 Core 要求。本包不含 WTF 或 SavedVariables 用户数据，覆盖安装沿用现有配置；切换版本前建议备份 WTF。旧版本不保证能读取新版迁移后的数据。合并覆盖可能保留旧包已移除的文件，应遵循组件专属迁移说明。安装后核对包内清单与组件 TOC，并完整重启游戏。

## CurseForge App limitation / CF 同时管理限制

Manual overlay installation is supported at the folder-layout level. Concurrent CurseForge App management of Suite and standalone projects sharing folders has NOT been verified. Do not rely on it to preserve newer standalone files or safely uninstall only one overlapping project. Updates/reinstalls may overwrite your chosen component versions; uninstalling an overlapping project may affect shared folders; rescans may change project identification. These are shared-folder risks, not confirmed observations of this Suite.

手动覆盖安装使用相同目录结构。CF 客户端同时管理 Suite 与共享目录的单体项目尚未验证，不承诺自动保留较新单体，也不承诺能安全地只卸载其中一方。更新或重装可能覆盖用户选定组件，卸载可能影响共享目录，重新扫描可能改变项目识别。这些属于共享目录风险推断，尚非本 Suite 实测结论。

Choose either Suite or standalone projects as the update authority. For deliberate manual mixing, disable automatic installation of updates for the relevant WoW instance, review each download's component list, and reapply chosen standalone versions as needed. Disabling auto-updates does not resolve folder ownership or uninstall risks. Do not uninstall an overlapping CF project merely to switch update modes without a backup and a complete replacement package ready.

建议选择 Suite 或单体其中一种作为更新来源。主动手动混用时，关闭对应 WoW 实例的自动安装更新，每次更新前查看组件清单，必要时重新覆盖所选单体。关闭自动更新不能解决目录归属和卸载风险。切换管理方式前先备份，并备好完整替代安装包，勿直接依赖卸载重叠项目来切换。

Before claiming concurrent App support, verify both installation orders, updates of each project, reinstalls, individual uninstalls and identification after an App restart in an isolated test installation.

宣称支持 CF 同时管理前，须在隔离安装中验收两种安装顺序、双方更新、重装、分别卸载以及客户端重启后的识别。

References / 参考：[CF automatic updates](https://support.curseforge.com/support/solutions/articles/9000193488-getting-started?locale=zh), [WoW archive processor](https://support.curseforge.com/support/solutions/articles/9000210425-elerium-file-processor-errors-per-game). Official documentation does not establish safe ownership of shared addon folders by separate projects.


## Component package checksums / 组件安装包校验

The Suite includes each component package byte-for-byte after extraction. Its manifest records each runtime file checksum.
Suite 内组件内容与本次单体包解压内容逐字节一致；清单逐文件记录运行内容校验值。

- `YiboAltoBoss-mists-v2.9.1-curseforge.zip`: `9b55682989154e6d373c1444e9b40abc3d21af5618731a664860862e1d0237be`
- `YiboAutoOpen-mists-v1.2.10-curseforge.zip`: `618d6edab2cb498d95dc41dd72f3c7e3b4a5656a71ba5131f8624f4de7ae1790`
- `YiboBeastPaths-universal-v1.10.1-curseforge.zip`: `6564e690224e93d8bf42a5ee63533142e1bcd011a14654204b4d1f85770dd82f`
- `YiboBuilds-mists-v1.6.3-curseforge.zip`: `0bbd26ac7ac98d09509094590f051e83e768432159847a008da1f4d35f66463b`
- `YiboCore-mists-v1.15.0-api14-curseforge.zip`: `256c79bc4de95cabd7c17d61d9e114b721ef2fe6f6b0348557bbb29e201d6f99`
- `YiboCrafting-mists-v1.3.1-curseforge.zip`: `c78dce528cb09542af5fcf020106ea78cae872a664038a899c4b6a66d02160ec`
- `YiboCurrency-mists-v1.1.5-curseforge.zip`: `d3056b5e72298169a1c5e48404541863b69436414524ebd7a3255810ab22b917`
- `YiboLegendary-mists-v2.3.1-curseforge.zip`: `16f32f542844aecc50dd9b50cd6cdd8a23b7924ff036b13caa73daade50c5ea8`
- `YiboMail-mists-v1.5.1-api1-curseforge.zip`: `9f33e421726f6d5435c7fb6173446f1c78e1081d4947a83bf24710aa4446bdbf`
- `YiboMounts-mists-v1.0.3-curseforge.zip`: `524305d5981fbc12188ee908981c827baa6b55ea3e03e570f9a1ce6f71431ebb`
- `YiboQuestBlocker-mists-v3.3.1-curseforge.zip`: `991b182cdb4282fbb6aca7f55213e0ae569e3a1ab07cace5bbf09648586aa825`
- `YiboReputation-mists-v1.9.2-curseforge.zip`: `1d1ceb64f4904a02aed438e7f08a322983bea15407b00f2d4b6de720bfb787fd`
- `YiboTaskHub-mists-v0.7.1-curseforge.zip`: `cbfffd0900f366c0d6c81dd411426abe3932297f92262a6b927fc9e36b34da45`
- `YiboTodo-mists-v1.4.0-curseforge.zip`: `ad91e77a178f02e86cc666483b6a4b7627c16382409376879165e57895e820a7`
- `YiboVault-mists-v1.5.1-api1-curseforge.zip`: `aeb696df0439bd20d734571b0a47ac498ecf317cba60413e1e24bf716e1ce9e6`