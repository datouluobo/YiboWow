# Yibo Addon Suite - Account QoL Addons - Forever - v1.2.0

Local release candidate / 本地发布候选；not uploaded / 未上传。

Suite snapshot containing all 16 Yibo addons released for Forever. Component versions remain independent.
本整合包包含 无限服 已发布的全部 16 个 Yibo 插件。整合包与各插件分别维护版本号。

Source snapshot SHA256: d095c903eedd420647bbc16e8b3aa6b1ec0bd9f575d448d6ed73057fad3ab96a

## Included components / 本文件包含的具体组件

| Addon | Version | Required TOC dependencies / 必须依赖 | Optional TOC dependencies / 可选依赖 | Minimum Core API / 最低 Core API |
|---|---|---|---|---|
| YiboAltoBoss | 0.4.0 | YiboCore | - | 14 |
| YiboAutoOpen | 0.1.6 | YiboCore | - | 13 |
| YiboBuilds | 0.4.0 | YiboCore | - | 15 |
| YiboCore | 0.18.0 | - | LibDataBroker-1.1 | Provides API 16 |
| YiboCrafting | 0.5.0 | YiboCore | - | 15 |
| YiboCurrency | 0.3.0 | YiboCore | - | 13 |
| YiboHunterPets | 1.0.3 | YiboCore | - | 15 |
| YiboLegacy | 0.2.0 | YiboCore | - | 15 |
| YiboMail | 0.8.0-api1 | YiboCore | - | 15 |
| YiboMounts | 0.3.0 | YiboCore | - | 15 |
| YiboNPCInteract | 1.0.6 | YiboCore | - | 15 |
| YiboReputation | 0.5.0 | YiboCore | - | 14 |
| YiboRoster | 0.2.0 | YiboCore | - | 15 |
| YiboTaskHub | 1.1.0 | YiboCore | - | 16 |
| YiboTransmog | 0.2.1 | YiboCore | - | 15 |
| YiboVault | 0.11.0-api1 | YiboCore | - | 15 |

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

- `YiboAltoBoss-forever-v0.4.0.zip`: `75cf756233c9c4bff5bed9c9f297646ba6be949144baa199884f48594706fa85`
- `YiboAutoOpen-forever-v0.1.6.zip`: `11d833c848a83c8cfbcf631bdb49a14e81caf0c025f7cb98343fccabc4a04b39`
- `YiboBuilds-forever-v0.4.0.zip`: `2aea37637a35efee2b9f8017b9ab84bb1eaf3d5d7721e5c38bd437cbf988fca5`
- `YiboCore-forever-v0.18.0-api16.zip`: `681064256801c51546c40d411da0a6213b1fa3f17eef1a36e2a8793b1acc35a7`
- `YiboCrafting-forever-v0.5.0.zip`: `de6fd2ed7d8589a002ef3e413084ee28ab13ca44178d40dc4b8752b410af5da8`
- `YiboCurrency-forever-v0.3.0.zip`: `6c4e77aba2a134c01bf522748f04b871e71a7021fa44832706943f60ee757d82`
- `YiboHunterPets-forever-v1.0.3.zip`: `b181b18584d3000641426aea86f37afbdcee81dbdd08836b4c10d5144e0d5394`
- `YiboLegacy-forever-v0.2.0.zip`: `9a6ae2215794c624073513b0af178a20dd7ba7d92eb5bbcb8ff6fb3cdef35ec4`
- `YiboMail-forever-v0.8.0-api1.zip`: `aeb54882ac85bab03985ed00dc68e658a6fdd03d4a6978fd56b8d240fe2645b8`
- `YiboMounts-forever-v0.3.0.zip`: `1c33266add4edfdd73f4d5a949f91e36ba0861568a1e636c42f73554bfabe292`
- `YiboNPCInteract-forever-v1.0.6.zip`: `3dcdbdba18bfcc5e2b3480f7a4713524d830a8a982197c5dd8084e3465868407`
- `YiboReputation-forever-v0.5.0.zip`: `ed470a7bee3116814de0d91731f28155e1ff3321282f066d26ab040cd5dea1a6`
- `YiboRoster-forever-v0.2.0.zip`: `c67ab3163cfaa701d7ea0f784b01efab974ff3ea5b96b7ac8faac7e26e3134c6`
- `YiboTaskHub-forever-v1.1.0.zip`: `b3dcffdb7f0d2a6b227cf2107b8645151fc80c1551f1c1d5be0c60cf70ed2fe1`
- `YiboTransmog-forever-v0.2.1.zip`: `08a2a4caafbc1ab35aa479b801812742e990150e121d47bc35cd07af38801d4b`
- `YiboVault-forever-v0.11.0-api1.zip`: `2f4ce8802203c7e370459a9f164dd26c21a80c8e8f68c3320a9d44ac303a9fa0`