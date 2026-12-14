# Yibo Addon Suite - Account QoL Addons - Forever - v1.1.0

Local release candidate / 本地发布候选；not uploaded / 未上传。

Suite snapshot containing all 10 Yibo addons released for Forever. Component versions remain independent.
本整合包包含 无限服 已发布的全部 10 个 Yibo 插件。整合包与各插件分别维护版本号。

Source snapshot SHA256: 19dca085d9c101dd1111324d69238bac8e7eaa4dcf55f9787f3882f82216290e

## Included components / 本文件包含的具体组件

| Addon | Version | Required TOC dependencies / 必须依赖 | Optional TOC dependencies / 可选依赖 | Minimum Core API / 最低 Core API |
|---|---|---|---|---|
| YiboAltoBoss | 0.3.1 | YiboCore | - | 14 |
| YiboAutoOpen | 0.1.3 | YiboCore | - | 13 |
| YiboBuilds | 0.3.3 | YiboCore | - | 14 |
| YiboCore | 0.5.0 | - | LibDataBroker-1.1 | Provides API 14 |
| YiboCrafting | 0.3.1 | YiboCore | - | 14 |
| YiboCurrency | 0.2.2 | YiboCore | - | 13 |
| YiboMail | 0.4.1-api1 | YiboCore | - | 14 |
| YiboQuestBlocker | 0.2.1 | YiboCore | - | 14 |
| YiboReputation | 0.3.3 | YiboCore | - | 14 |
| YiboVault | 0.9.1-api1 | YiboCore | - | 14 |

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

- `YiboAltoBoss-forever-v0.3.1-curseforge.zip`: `100403eb910324a48c79dcdfaf2c932c6149d2c2fff1a6b31369f582f9f68c66`
- `YiboAutoOpen-forever-v0.1.3-curseforge.zip`: `4b76b1855aac379e36d86414e513bc2e2fbaf68187c53cb0ec7cb0f442b853be`
- `YiboBuilds-forever-v0.3.3-curseforge.zip`: `f6767080ff5a8c95c3b8e641f72b0de802ec679f63f6316a5b364c53a7ff6366`
- `YiboCore-forever-v0.5.0-api14-curseforge.zip`: `71756fd58ad7a3941569e215bdeb6537e31ae08a4b7b98e1e49403f17fe7ca8c`
- `YiboCrafting-forever-v0.3.1-curseforge.zip`: `570db463320912956d2d423e1c51710e60b6a386d534f33db3effc5b9fc78dde`
- `YiboCurrency-forever-v0.2.2-curseforge.zip`: `f48918104814a497dce0579dcafdc54c4292e681b2a02b54f3ad35146ceb6c76`
- `YiboMail-forever-v0.4.1-api1-curseforge.zip`: `aab88bb45d1629b43131c77b811a6346d17546a917f5cc91c7a78529c1679c1b`
- `YiboQuestBlocker-forever-v0.2.1-curseforge.zip`: `7f0f0b5a94716b6b204f2fcb93b84a3bc71a8d98ee3c867aec26521bccef8f1c`
- `YiboReputation-forever-v0.3.3-curseforge.zip`: `d0b051490bfa6144ff3e39ee7e8deceb86e231f0c1108b04c26116fd0915e8d4`
- `YiboVault-forever-v0.9.1-api1-curseforge.zip`: `ebec89f3a53bb7640df4cce61359b0ad7499374c89f5a35569184ba51f60332e`