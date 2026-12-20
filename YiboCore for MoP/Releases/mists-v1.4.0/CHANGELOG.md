# Yibo Addon Suite - Account QoL Addons - Mists of Pandaria Classic - v1.4.0

Local release candidate / 本地发布候选；not uploaded / 未上传。

Suite snapshot containing all 16 Yibo addons released for Mists of Pandaria Classic. Component versions remain independent.
本整合包包含 熊猫人之谜怀旧服 已发布的全部 16 个 Yibo 插件。整合包与各插件分别维护版本号。

Source snapshot SHA256: b25a32f3ba5fb7ecccb971c62e70c02f8b082c432a124bb73687ad6b9344dab0

## Included components / 本文件包含的具体组件

| Addon | Version | Required TOC dependencies / 必须依赖 | Optional TOC dependencies / 可选依赖 | Minimum Core API / 最低 Core API |
|---|---|---|---|---|
| YiboAltoBoss | 2.10.0 | YiboCore | - | 14 |
| YiboAutoOpen | 1.2.13 | - | YiboCore | Runtime capability check / 以运行时能力检查为准 |
| YiboBuilds | 1.6.7 | YiboCore | - | 15 |
| YiboCore | 1.28.0 | - | LibDataBroker-1.1 | Provides API 16 |
| YiboCrafting | 1.5.0 | YiboCore | - | 15 |
| YiboCurrency | 1.2.0 | YiboCore | - | 13 |
| YiboHunterPets | 2.0.1 | - | YiboCore, YiboBeastPaths | 14 |
| YiboLegendary | 2.3.2 | YiboCore | - | 14 |
| YiboMail | 1.9.0-api1 | YiboCore | - | 15 |
| YiboMounts | 1.1.0 | YiboCore | - | 15 |
| YiboNPCInteract | 4.0.8 | YiboCore | - | 15 |
| YiboReputation | 1.11.0 | YiboCore | - | 14 |
| YiboTaskHub | 1.1.0 | YiboCore | - | 16 |
| YiboTodo | 1.5.0 | YiboCore | - | 14 |
| YiboTransmog | 0.1.1 | YiboCore | - | 15 |
| YiboVault | 1.7.0-api1 | YiboCore | - | 15 |

## Installation, removal and update rules / 安装、删减与更新规则

# Yibo Addon Suite installation / 安装说明

Yibo Addon Suite is published as one package per game client: a Mists of Pandaria Classic package (`mists`) and a Forever package (`forever`). Each package contains every Yibo addon released for that client; each download contains a fixed component snapshot and every addon retains its own version. See the file changelog for the exact component versions. Install only the package for the client you play.

Yibo Addon Suite 按游戏客户端分别提供整合包：熊猫人之谜怀旧服（`mists`）与无限服（`forever`）。每个包含该客户端已发布的全部 Yibo 插件；整合包版本标识一次固定组件快照，各插件保留自己的版本号，具体版本以本次下载附带的 CHANGELOG 为准。只安装与所玩客户端对应的整合包。
## Manual installation / 手动安装

Exit WoW. Extract the addon folders directly into the matching client's Interface/AddOns directory. Keep the original folder names. `YiboCore/` is the primary addon folder; the other addon folders sit beside it.

完整退出游戏，把 ZIP 内各插件目录直接解压到对应客户端的 Interface/AddOns 下，保留目录名。`YiboCore/` 是主体插件目录，其余插件目录与它并列。

## Components and dependencies / 组件与依赖

All business addons may be disabled or removed individually. Keep YiboCore enabled while any addon marked as requiring it remains enabled. AutoOpen and Hunter Pet Almanac (YiboHunterPets) in the MoP package can run without Core; their Core settings or integrations then become unavailable. Core bundles its runtime libraries; a separate LibDataBroker installation is not required.

所有业务插件均可逐个禁用或移除；仍启用任何强依赖 Core 的插件时，必须保留并启用 YiboCore。MoP 包中的 AutoOpen 与猎宠图志（YiboHunterPets）可独立运行，缺少 Core 时不提供相应统一设置或增强功能。Core 包含运行所需库，不要求额外安装 LibDataBroker。逐插件依赖见本文件配套 CHANGELOG。

Cross-addon integrations are optional. Removing a TaskHub source removes that source's tasks; TaskHub's own goals remain available. Without Mail, Vault loses the shared Mail snapshot and in-transit enhancement and uses its own collection. Without Vault, consumers lose Vault inventory enhancements. Compatibility is checked through Core capability contracts.

跨业务插件集成均为可选增强。移除行动中心来源插件会失去相应来源任务，行动中心自建目标仍可使用。移除 Mail 后，Vault 使用自有采集，不再获得 Mail 共享快照和在途增强；移除 Vault 后，消费方失去相应库存增强。能力兼容以 Core 契约检查为准。

## Renamed addons / 改名插件

Suite contains only the current addon folders. It does not include the old-name transition folders shipped in standalone packages: Hunter Pet Almanac is now `YiboHunterPets` (formerly `YiboBeastPaths`), and NPC Interact is now `YiboNPCInteract` (formerly `YiboQuestBlocker`). If you previously used `YiboBeastPaths` or `YiboQuestBlocker`, exit WoW and delete those old folders from Interface/AddOns after installing Suite. Settings from the old names migrate only through the standalone packages' transition bridge: to keep them, first install the standalone `YiboHunterPets` / `YiboNPCInteract` package and log in once, then switch to Suite and delete the old folders.

整合包只含现行插件目录，不带单体包中的改名过渡旧目录：猎宠图志现为 `YiboHunterPets`（旧名 `YiboBeastPaths`），NPC 交互现为 `YiboNPCInteract`（旧名 `YiboQuestBlocker`）。若此前用过 `YiboBeastPaths` 或 `YiboQuestBlocker`，安装整合包后请退出游戏，并从 Interface/AddOns 删除这些旧目录。旧名设置只能通过单体包的过渡迁移桥迁移：需要保留时，先安装单体 `YiboHunterPets`／`YiboNPCInteract` 包并登录一次，再换用整合包并删除旧目录。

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

The Suite includes each component package's own addon folder byte-for-byte after extraction; rename-transition folders of standalone packages are not included. Its manifest records each runtime file checksum.
Suite 内各组件自身插件目录与本次单体包解压内容逐字节一致；单体包的改名过渡旧目录不随整合包提供。清单逐文件记录运行内容校验值。

- `YiboAltoBoss-mists-v2.10.0.zip`: `05d3071e47e652aba07c5c39ea5a29386b27757ec42a42b878f7ebb5ba9eafd2`
- `YiboAutoOpen-mists-v1.2.13.zip`: `6cc9c6cd918a72eb76d710182332a22a9e0335fa46717deb8271e6b5e00acf89`
- `YiboBuilds-mists-v1.6.7.zip`: `873cf1a4ee6b8617652d357085b862362e3a094312a6bd61cdca5589c4047fcc`
- `YiboCore-mists-v1.28.0-api16.zip`: `472ef8933099b90d067bef22d6903e8febff7208ef25a1b2062e50c2deea9ab6`
- `YiboCrafting-mists-v1.5.0.zip`: `6e142f90004edd539ced6032c92677cf20143781278069a218e3b1367e2708df`
- `YiboCurrency-mists-v1.2.0.zip`: `1b21f25c7c44c40e79434178e12e964370d941861fe53e55e26136d83a8aa402`
- `YiboHunterPets-mists-v2.0.1.zip`: `a66725dfe616828efaa1c1afad65a8a8ef50663590f0043402735d98d324d715`
- `YiboLegendary-mists-v2.3.2.zip`: `bd6e0025491228b268b79f170a35b9ab5ec2085b0d7149eeecf104b397a0df8a`
- `YiboMail-mists-v1.9.0-api1.zip`: `7bd2eee54cda8d413bd170429e3e6297259d6395c16778769c43d1ebd9e790bd`
- `YiboMounts-mists-v1.1.0.zip`: `fd28680aa693cb96d66b3d9c106256aac55c25009b38d41126b28f8867fa218f`
- `YiboNPCInteract-mists-v4.0.8.zip`: `4a1234ae97fc5aeb847706bcae453e6f2bcdbd2e769192688b8ad700d4e64684`
- `YiboReputation-mists-v1.11.0.zip`: `71749916081953d520abb223cb1397e5d95cc416f655bb2f6c42ccae8b3d3146`
- `YiboTaskHub-mists-v1.1.0.zip`: `780dc01e935abbcdf13bccd6e3719b67c52f4352b142073dada6310d894b8bdb`
- `YiboTodo-mists-v1.5.0.zip`: `75a9da56803f9914d6c6cc3db268c593525e691c217c6fa48afe5dcb5c415b00`
- `YiboTransmog-mists-v0.1.1.zip`: `f3e0b337e374d8d43c751dec9111efc9a7be25a5014e662cfd6491037d3c0efd`
- `YiboVault-mists-v1.7.0-api1.zip`: `339bbbd6993f198b39af330e8e37b4694957d0ab3a0687d0384a25022008a24a`