# YiboMounts Forever 0.1.0：实施记录

日期：2026-12-12。范围：阶段 2，在[多目标分层](多目标分层-实施记录.md)的 Common 契约上实现 Forever（无限）目标 0.1.0。证据见 [Forever 取证与适配准备](Forever-取证与适配准备.md)。依据 `AGENTS.md`「TOC 与运行入口强制规范」「多版本触及即迁移」、[多版本开发规则](../../Docs/多版本开发规则.md) §十、§十一、§十四，以及[目标与发行标识规范](../../Docs/多版本目标与发行标识规范.md) §2.1。

**状态：代码完成，离线通过，实机待测。** 不是可发布版本。

## 1. 范围（只做有证据的部分）

| 能力 | 0.1.0 | 依据 |
| --- | --- | --- |
| 收藏状态（已拥有／未拥有） | 实现：经原生 `C_MountJournal` 按 spellID 判定 | build 70450 上 136 个 ID 中第 11 位仅 2 个原生列出的坐骑为 true，属**候选**正向证据 |
| 来源行 | **不实现**：Forever 目录为空 | `GetMountInfoExtraByID` 第 2／3 位为空字符串，没有可核对的来源 |
| MoP 目录、ID、别名 | 不加载、不复制 | §十 YiboMounts |
| 未知状态 | 不显示（不会被当作未拥有） | 非布尔值、受限值（secret）、接口出错、敌对阵营限制 |

## 2. 文件

| 文件 | 说明 |
| --- | --- |
| `YiboMounts_Forever.toc` | 新增。Interface 16001，`X-Yibo-Target: Forever`，版本 0.1.0，`SavedVariables: YiboMountsForeverDB`，`OptionalDeps`／`Group: YiboCore`；Title 与图标同 Mists；Notes 写明“开发版、收藏状态、来源待实证”。只加载 `Common/`、`Locale/`、`Forever/`。未设诊断存档（Forever 没有诊断写入）。 |
| `Forever/Target.lua` | 新增。`id="Forever"`、`version="0.1.0"`、`interface=16001`、`savedVariable="YiboMountsForeverDB"`，无 `spellIDAliases`；`IsClient()` 为 `type(WOW_PROJECT_CAMELOT)=="number" and WOW_PROJECT_ID==WOW_PROJECT_CAMELOT`；`statusWithoutCatalog=true`、`coreRequiredKey="CORE_REQUIRED_FOREVER"`；`capabilities` 证据表（收藏字段 `candidate`，来源文字／光环／事件／链接／共享 `unverified`）。 |
| `Forever/Data/MountCatalog.lua` | 新增。schema 1，`mounts={}`、`mountKeyBySpellID={}`；头注释写明追加条目的条件（样本 build、对象 mountID＋spellID、原生来源证据、验证状态）。 |
| `Forever/CollectionState.lua` | 新增。`Get(record, spellID)`（record 可为 nil）、`GetJournalSpellID(mountID)`、`IsJournalSpell(spellID)`、`Invalidate`；spellID→mountID 索引由 `GetMountIDs` 建立，`NEW_MOUNT_ADDED`／`PLAYER_ENTERING_WORLD` 经 `pcall(RegisterEvent)` 失效。所有读取包 `pcall`，受限值或非布尔值视为未知；阵营规则同 Mists。 |
| `Forever/AuraTooltip.lua` | 新增。`ReadBuff` 优先 `C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")`，否则 `UnitBuff`；取 `spellId`，跳过受限值，任何错误都被拦截。挂钩 `SetUnitAura`／`SetUnitBuff`（拒绝 HARMFUL）及存在时的 `SetUnitBuffByAuraInstanceID`／`SetUnitAuraByAuraInstanceID`（只接受明确 `isHelpful==true`）。 |
| `Forever/TooltipHooks.lua` | 新增。实现 `NS.TooltipHooks` 契约；`TooltipDataProcessor.AddTooltipPostCall` 注册 `Unit`（悬停单位光环）、`Spell`、`Mount`（枚举存在才注册，只处理 `GameTooltip`）；没有 TDP 时回退 `OnTooltipSetUnit`。另挂 `OnTooltipSetHyperlink`／`SetHyperlink`／`SetMountBySpellID`（存在时）及 `OnTooltipCleared`／`OnHide` 清标记。坐骑收藏面板：`SetMountBySpellID` 标记，加上 post-call 时沿 `GetOwner()` 父链查 `MountJournal`／`CollectionsJournal`。 |
| `Forever/Bootstrap.lua` | 新增。误客户端时只输出 `CLIENT_REQUIRED_FOREVER` 并停止（早于存档写入、Core 注册与任何挂钩）；`ADDON_LOADED` 建档；`PLAYER_LOGIN` 先 `CoreIntegration:Initialize()`，**成功后**才 `Tooltip:Initialize()`。 |
| `Forever/Commands.lua` | 新增。沿用 `/ymt`（已全仓搜索 `SLASH_*`，只有 Mists 与旧打包暂存目录使用同一命令，同一插件不会同时加载两个目标），输出 `PROBE_MOVED_FOREVER` 指向 `/ypg mounts`；误客户端不注册。 |
| `Locale/zhCN.lua`、`Locale/enUS.lua` | 各新增 3 个 key：`CLIENT_REQUIRED_FOREVER`、`CORE_REQUIRED_FOREVER`、`PROBE_MOVED_FOREVER`。原有文案未改。 |
| `Common/Tooltip.lua`、`Common/CoreIntegration.lua` | 最小契约扩展，见 §3。 |
| `Tools/ReleaseProfiles.psd1` | YiboMounts 增加 Forever 目标，见 §6。 |
| `_NonRelease/Tests/Forever/ForeverSpec.lua` | 新增 Forever 独立测试（§十一），见 §7。 |

与 Mists 的差异：Forever 没有独立来源提示，所以**没有 Core 时不挂钩**、只提示一次 `CORE_REQUIRED_FOREVER`（不承诺“独立来源提示仍可使用”）。Core 要求与 Mists 相同（API 13 + `localization:1` + `IsInitialized` 及所需方法），仍为 `OptionalDeps`；无 Core 时插件静默，不报错。

## 3. Common 契约变更与 Mists 不受影响的依据

1. `Common/Tooltip.lua`
   - `AppendSource`：`NS.Catalog:GetBySpellID` 返回 nil 时，**仅当** `NS.Target.statusWithoutCatalog == true` 才调用 `AppendCollectionStatus(tooltip, spellID, nil, source, identity)`，有新行时 `Show()`；否则与原来一样直接返回。
   - `FindMountAuras`：没有目录记录时，**仅当**该标志为 true 且 `NS.CollectionState:IsJournalSpell(spellID)` 为 true，才把该光环列为匹配（不带 record）。
   - 契约新增可选方法 `NS.CollectionState:IsJournalSpell(spellID)`，只在该标志下读取。
2. `Common/CoreIntegration.lua`：缺 Core 提示的 key 改为 `NS.Target.coreRequiredKey or "CORE_REQUIRED"`。

Mists：`Mists/Target.lua` 未设置 `statusWithoutCatalog`／`coreRequiredKey`，两处新分支都走原路径（未知法术静默、提示 `CORE_REQUIRED`）。验证：`RunLuaSmokeTests.lua`（含 Formatter、TooltipState、Aura、PvP 240 例）、4 个单独 smoke、`MountsManifestSpec`、`LanguageSpec` 18 项、`BehaviorSpec` 87 项、`CatalogValidationSmoke.py` 6 项在改动前后都通过，Mists 测试文件均未修改。`TooltipStateSmoke` 中“unknown hyperlinks remain silent”一项直接覆盖了未知法术路径。Mists 版本号保持 1.0.5：共享文件的加载字节有变化，但 Mists 运行结果不变；下次 Mists 发包时按惯例重新核对。

## 4. 目标、清单与运行入口（AGENTS.md 收尾项）

- **适用插件／目标**：YiboMounts / Forever（新增）；Mists 只受 §3 的共享改动影响。
- **清单与实际加载名**：源码 `YiboMounts_Forever.toc`，玩家包输出为默认 `YiboMounts.toc`（16001）。源码默认 `YiboMounts.toc` 仍为缺目标提示（`50504, 16001`）。`_Forever.toc` 后缀选择沿用其它插件在无限客户端已验证的机制，本插件尚未实测。
- **误目标写库保护**：`Forever/Target.lua` 最先加载并计算 `NS.CLIENT_SUPPORTED`；不符时 Bootstrap 只输出提示，不写 `YiboMountsForeverDB`，不注册 Core、挂钩、post-call 或 `/ymt`，`CollectionState:Get` 返回 nil。测试覆盖了 Mists 项目号和 `WOW_PROJECT_CAMELOT` 不存在两种情况。
- **Core 就绪与版本检查**：`PLAYER_LOGIN` 时检查 `CheckAPIVersion(13)`、`HasCapability("localization", 1)`、`IsInitialized()`、`RegisterAddon`、`RegisterSettingsPanel`、`UITheme`、`Locale.Register/Get`；不满足时提示一次并保持静默。收藏状态还要求 `IsCollectionStatusAvailable()`。
- **单次初始化**：`Tooltip.initialized`、`CollectionState.frame`、`CoreIntegration.initialized` 守卫；重复 `ADDON_LOADED`／`PLAYER_LOGIN` 不会重复挂钩、post-call、Core 注册或设置面板（已测试）。
- **存档身份**：只用 `YiboMountsForeverDB`（schema 1：`version`、`settings.collectionStatus`）；不读取、不创建 `YiboMountsDB`／`YiboMountsDiagnostics`。是新存档，无迁移。
- **旧文件覆盖**：之前没有 Forever 包，无 Forever 升级起点。玩家包的 `YiboMounts.toc` 只引用 `Common/`、`Locale/`、`Forever/`；即使安装目录残留 Mists 或 1.0.3/1.0.4 的根目录 Lua，也不会被加载。包内只有一个 `.toc`。
- **构建引用**：见 §6。
- **Core 公共能力**：沿用 API13／CAP-009 语言与设置工作台，与 Mists 相同，没有新的接入或迁移；Mounts 不读 `Core.Target:Has("mount-journal")`（Core 对它仍写 `"unverified"`），收藏判断由 Mounts 自己的 `Forever/Target.lua` 证据表负责，Core 功能清单未修改。

## 5. 未验证、按未知处理

光环元组／受限值、`NEW_MOUNT_ADDED` 是否存在、聊天链接格式（`spell:` 或 `mount:`）、`Enum.TooltipDataType.Mount` 的 `data.id` 是 mountID 还是 spellID（两种都按日志解析）、原生面板 tooltip 的 owner 链、账号共享范围、明确未拥有的原生对象。上述各项都只在读到明确值时才显示，读不到则静默。

## 6. 构建

`Tools/ReleaseProfiles.psd1` → `YiboMounts.Targets.Forever`：`SourceToc='YiboMounts_Forever.toc'`、`LoadToc='YiboMounts.toc'`、`VersionFile='Forever/Target.lua'`、`VersionPattern='^\s*version\s*=\s*"([^"]+)"'`、`Interfaces=@(16001)`、`CurseForgeFlavor='forever'`、`CurseForgeVersionNames=@('1.60.1')`、`LuaVersion='5.1'`、`ValidationState='forever-0.1.0-dev-client-pending-20261212'`。`Media` 沿用插件级 `ResourceDirectories`。统一构建器不需要其它改动。

## 7. 离线结果

| 检查 | 结果 |
| --- | --- |
| `lua YiboMounts/_NonRelease/Tests/Forever/ForeverSpec.lua` | 181 项通过。加载真实 `YiboMounts_Forever.toc`，在模拟 Forever 环境中运行（2 个样本已拥有坐骑、1 个未拥有、1 个受限 isCollected、1 个受限 spellID）；覆盖加载顺序与目录隔离、两种误客户端停止（不写库、不挂钩、不注册 slash）、单次初始化、已拥有／未拥有／未知、Spell／Mount post-call、链接、设置开关与面板勾选、面板内不显示（`SetMountBySpellID` 与 owner 链）、悬停光环（本人光环不显示，同 Mists）、HARMFUL 拒绝、无 MoP 目录／别名、索引失效、中文、无 Core／Core 过旧、API 缺失或报错、`UnitBuff` 元组回退、阵营规则。另做过变异检查：把 `statusWithoutCatalog` 关闭后测试会失败。 |
| Mists 全部测试（见 §3） | 改动前后均通过 |
| `luac -p`（三份 TOC 共 30 个条目＋测试文件） | 0 失败 |
| `Tools/Test-LuaSyntax.ps1 -Addon YiboMounts` | 23 个文件／3 个 TOC，通过 |
| `Build-ReleasePackages.ps1 -Addon YiboMounts -Target Forever -ValidateOnly` | 0.1.0／16001 通过 |
| 同上 `-Target Mists` | 1.0.5／50504 通过；`Builds/` 文件数不变（186） |
| `Check-Localization.py --addon YiboMounts` | 4114 个候选（4111 + 新增 3 个 zhCN 资源值），未知 key 0；新增 Lua 代码中没有硬编码中文 |
| `_NonRelease/TocHintCheck/Spec.lua` | 1133 项通过 |

## 8. 实机待测（无限客户端）

1. 首次登录：插件列表显示“坐骑图鉴”，没有 Lua 错误，`YiboMountsForeverDB` 已创建，Core 设置中出现“坐骑图鉴”面板。
2. 鼠标悬停**他人**骑乘坐骑时：显示收藏状态（若对方的坐骑是天蓝傲爪／忠诚伙伴，应为“已拥有”）。悬停自己时不显示。
3. 聊天坐骑链接（自己发一个）：提示中有收藏状态；记录链接是 `spell:` 还是 `mount:`。
4. 坐骑收藏面板悬停：**不**增加我们的行。
5. 已拥有与未拥有：至少一个原生面板确认未拥有的坐骑显示“未拥有”。
6. 设置：关闭“显示已拥有”／“显示未拥有”后对应行消失，`/reload` 后保持。
7. `/reload` 与完整退出后再登录：无重复行，设置保留。
8. 不启用 YiboCore：只提示一次，没有任何提示行，没有 Lua 错误。
9. 误装（Mists 包装到无限，或 Forever 包装到 MoP）：只提示一次，不创建存档。
10. `/ymt` 输出探针指引。

## 9. 2026-12-13 实机反馈与 0.1.1 修复

### 9.1 用户实机结果（无限客户端 16001，Forever 0.1.0）

| 项（§8） | 结果 |
| --- | --- |
| 1 首次登录 | 通过 |
| 2 悬停他人坐骑 | **部分通过**：能显示「未拥有」，但**缺陷 A**：只有一行「收藏状态: 未拥有」，看不出是哪只坐骑（Forever 目录为空，没有来源行可以辨认）。截图 `alma/attachments/45e06da26544604f/image.png` |
| 3 聊天坐骑链接 | **缺陷 B**：点击 [天蓝傲爪] 打开的是 ItemRefTooltip，截图中有其它插件写的「SpellID 1309208」，说明链接是 `spell:` 格式，我们的行缺失（0.1.0 只接受 GameTooltip）。截图 `alma/attachments/cf25a3d67e92203c/image.png`。鼠标悬停聊天链接（GameTooltip 路径）未单独报告，0.1.1 需复测 |
| 4 坐骑收藏面板内不加行 | 通过 |
| 5 已拥有／未拥有 | 「未拥有」显示通过；「已拥有」在该角色上无法测试（需悬停骑着已拥有坐骑的他人，或在非面板提示中查看已拥有坐骑） |
| 6 设置开关 | 未单独报告，待测 |
| 7 `/reload` | 通过（完整退出未单独报告） |
| 8 不启用 Core | 通过 |
| 9 误装客户端 | 通过 |
| 10 `/ymt` | 未单独报告 |
| MoP 1.0.5 回归 | 全部正常 |

用户另提两点：状态行去掉「收藏状态: 」前缀（两个目标共用文案）；Forever 尚未实现原本的主功能「显示来源」。

### 9.2 修复与新增（Forever 0.1.1；Mists 1.0.6 只因共享文案变化）

1. **状态文字**（`Common/Tooltip.lua`、Locale）：状态行只显示 `COLLECTION_STATUS_COLLECTED`／`_UNCOLLECTED`（「已拥有」「未拥有」／“Collected”“Not collected”），颜色不变；删除不再使用的 `COLLECTION_STATUS` key。Mists 测试只改了 `TooltipStateSmoke.lua` 三处期望文字，其余 Mists 测试输出与改动前逐字相同。
2. **缺陷 A：悬停单位显示坐骑名**：新增可选目标标志 `NS.Target.mountNameOnUnitHover`（Forever 为 true，Mists 未设置）。仅在 `OnTooltipSetUnit`（悬停单位光环扫描）路径，且本块至少有来源行或状态行时，在前面加一行绿色 `MOUNT_NAME_FORMAT`（「坐骑：%s」／“Mount: %s”）；名称由 `CollectionState:GetJournalMountName(spellID)` 从 `GetMountInfoByID` 第 1 位取得（WoW 原文）。受限值、非字符串、空字符串都不显示名称行。链接／法术／光环设置器提示本身已显示名称，不加。
3. **缺陷 B：ItemRefTooltip**（`Forever/TooltipHooks.lua`）：`Spell`／`Mount` post-call 同时接受 `GameTooltip` 与 `ItemRefTooltip`（全局存在时）；`Unit` post-call 与光环挂钩仍只用 GameTooltip。`OnTooltipSetHyperlink`、`SetHyperlink`、`SetMountBySpellID` 挂钩和 `OnTooltipCleared`／`OnHide` 清标记对两者各装一次；`Install` 仍由 `Tooltip.initialized` 保证只执行一次。无目录记录的法术改为按 `journal:<spellID>` 签名去重，同一提示上链接挂钩、post-call、脚本多次触发只出一组行。
4. **原生来源**：新增可选目标标志 `NS.Target.nativeSourceLines`（Forever 为 true）。无目录记录时，`CollectionState:GetNativeSource(spellID)` 读 `C_MountJournal.GetMountInfoExtraByID(mountID)` 第 3 位（creatureDisplayInfoID, description, **source**, isSelfMount, mountTypeID —— 与探针 `mount()` 中 `extra = read("C_MountJournal.GetMountInfoExtraByID", id)` 的调用一致），只接受非受限、含可见字符的字符串。`Common/Tooltip.lua` 按 `|n`／换行拆分、去首尾空白、跳过去掉颜色码后为空的行（`||` 转义不拆，最多 8 行），第一行绿色、其余浅灰（与目录来源行同色），原文保留。适用悬停单位、链接、法术、ItemRef；坐骑收藏面板（`SetMountBySpellID` 标记或 owner 链）内不显示。有目录记录时只走目录来源（目录优先）。来源为空时什么都不加，不编造。状态行被设置隐藏或未知时，来源行仍可单独显示。
5. **证据表**（`Forever/Target.lua` `capabilities`）：新增 `nativeSourceText="unverified"`（两只已拥有样本坐骑来源为空，其余坐骑待 `/ypg mountsources` 取证）；`mountHyperlink`、`auraSpellID`、`tooltipDataProcessor` 由 `unverified` 改为 `candidate`（依据本次截图：链接为 `spell:`、他人坐骑光环产生了状态行）。
6. **探针**：`YiboProgressForeverProbe` 0.1.0→0.1.1。原 `/ypg mounts` 每行已保存完整的 `GetMountInfoExtraByID` 元组，但每页 100 条、需翻页、无汇总。新增 `/ypg mountsources`：一次遍历全部 `GetMountIDs`，每个坐骑存一行紧凑记录 `{mountID, name, spellID, sourceType(info 第 6 位), isCollected(info 第 11 位), description, source(extra 第 2／3 位), infoStatus, extraStatus, types}`，单个样本、不分页，聊天输出「共 N 个坐骑，M 个有非空来源，K 个有非空描述」。只计真正返回的含可见字符的字符串，`<nil>`／`<restricted>`／`<error>` 标记不计。字段位置语义仍未验证。沿用探针已有的存档结构（schema 1、最多 18 个样本、`/ypg report` 导出最新样本）。
7. 版本：Forever 0.1.1（`Forever/Target.lua` + TOC，Notes 同步说明来源文字）；Mists 1.0.6（`Mists/Target.lua` + TOC）；CHANGELOG 中英；`ReleaseProfiles` `ValidationState` 改为 `forever-0.1.1-dev-client-partial-20261213`／`mists-1.0.6-status-text-shared-change-client-pending-20261213`。

### 9.3 AGENTS.md 收尾项

- 适用：YiboMounts／Forever（功能修复）与 Mists（共享文案）；`YiboProgressForeverProbe`（非发布）。
- 清单与加载名：不变（`YiboMounts_Forever.toc`／`YiboMounts_Mists.toc` → 玩家包 `YiboMounts.toc`）；未增删加载文件。
- 误目标写库保护、Core 就绪与版本检查、存档身份：不变。新增挂钩全部在 `Tooltip:Initialize()` 之内，误客户端、无 Core 时不安装（测试覆盖 ItemRefTooltip 挂钩数为 0）。
- 单次初始化：重复 `ADDON_LOADED`／`PLAYER_LOGIN` 不增加 GameTooltip 或 ItemRefTooltip 的挂钩（已测）。
- 旧文件覆盖：没有新增或移动文件，覆盖链不变。
- Mists 行为：两个新标志 Mists 都未设置，新分支只在 Forever 生效；Mists 唯一可见变化是状态行文字。
- Core 公共能力：没有新的接入或迁移；新文案走既有 `Core.Locale` 注册（`MOUNT_NAME_FORMAT` 中英参数一致）。

### 9.4 离线结果（2026-12-13）

| 检查 | 结果 |
| --- | --- |
| `ForeverSpec.lua` | 237 项通过（原 181）。新增：悬停单位名称行（中英文、受限／空名称不显示、名称不单独出现、链接／法术不加名称）、ItemRefTooltip（各路径只出一次、不串到 GameTooltip、OnHide 清标记后可重绘、不接受 Unit 数据、无关提示不处理、缺 ItemRefTooltip 仍可用）、原生来源（`|n`／换行拆分、颜色码原样保留、空白／受限跳过、`||` 不拆、来源单独显示、面板内不显示、API 报错或缺失、目录优先、标志关闭时与 Mists 一致）、状态为纯状态词。变异检查：去掉 ItemRef、关闭两个标志、名称行不限路径、去掉 `journal:` 签名去重，测试都会失败。 |
| Mists 全部测试 | 通过；`RunLuaSmokeTests`、4 个单独 smoke、`MountsManifestSpec`、`LanguageSpec` 18、`BehaviorSpec` 87、`CatalogValidationSmoke` 6、`TocHintCheck` 1133 的输出与改动前逐字相同（唯一差异为 Python 耗时行） |
| 探针离线检查（临时脚本，已删除） | `/ypg mountsources` 4 个模拟坐骑：有来源 1、有描述 1、受限记为 `<restricted>`、出错行记为 `<error>`，原文保留，中文汇总输出，`/ypg mounts` 行为不变 |
| `luac -p`（三份 TOC＋探针 TOC＋测试，共 39 个文件） | 0 失败 |
| `Tools/Test-LuaSyntax.ps1 -Addon YiboMounts` | 23 个文件／3 个 TOC，通过 |
| `Tools/Build-ReleasePackages.ps1 -Addon YiboMounts -Target Forever -ValidateOnly` | 0.1.1／16001 通过 |
| 同上 `-Target Mists` | 1.0.6／50504 通过；`Builds/` 文件数不变（187） |
| `Check-Localization.py --addon YiboMounts` | 4114 个候选（不变：zhCN 删 1 增 1），未知 key 0；改动代码无中文硬编码 |
| `_NonRelease/ForeverBatch/Integration.lua` | 失败于 Builds 预览断言「realm choice in preview does not filter the current-character main page」；把探针还原为 0.1.0 原文后同样失败，与本次改动无关，未处理 |

### 9.5 待测（无限客户端，0.1.1）

1. 悬停骑坐骑的他人：先「坐骑：<名称>」，可能有来源行，再「已拥有」或「未拥有」；无重复。
2. 点击聊天坐骑链接（ItemRefTooltip）：出现状态（以及客户端提供的来源），只出一次；关闭后再点仍正常。鼠标悬停同一链接（GameTooltip）也正常。
3. 来源：先运行 `/ypg mountsources`，看有多少坐骑有非空来源；挑一个有来源的坐骑，在链接或他人坐骑提示中对照原生收藏面板的来源文字。
4. 「已拥有」：悬停骑着已拥有坐骑（如天蓝傲爪）的他人，或点击已拥有坐骑的链接。
5. 坐骑收藏面板内不加任何行（含来源）。
6. 设置开关、完整退出、`/ymt`（0.1.0 未单独报告的项）。
7. MoP 1.0.6：状态行只显示「已拥有」「未拥有」，其它与 1.0.5 相同。

**状态：Forever 0.1.1 代码完成、离线通过、实机部分通过（0.1.0 的 1、4、7、8、9 与「未拥有」），缺陷 A／B 的修复与来源显示待实机。不可发布。**


## 2026-12-13 Review

User confirmed EUI target and party/raid frame hover works in their test. The two observed mounts may come from the 388 bundle; this remains user-reported and unverified. Plan a China-specific source category for regional promotions, game-time rewards and store items, preserving evidence and region. NPC sources should retain location and faction or reputation when known for future filtering. Future product direction: extend the collection guide to toys and pets; no implementation in this change.

The unfinished generator inferred unavailable status from missing/commented data and marked community records verified. Those inferences were removed; absence or old-client removal does not establish Forever availability. The generator and source transformations still require review before generating and loading a catalog. Previous claims about unavailable mounts are leads only.

## 2026-12-13 Forever 0.1.2 来源目录

生成器改用覆盖报告的完整解析器。按无限服客户端样本匹配法术 ID，离线目录记录 139 只。82 只显示附「社区资料」标记的 ATT 来源，2 只显示国服官网确认的礼包来源。剩余 55 只保留在审查数据，游戏中继续按原生坐骑 API 显示可读信息。未收录、注释和历史可用性标记均不作为本服可获得性的结论。

国服来源用 `china_exclusive` 分类并保存地区、途径和证据。天蓝傲爪随天裔英雄礼包提供，天裔史诗礼包也包含这只坐骑。资深冒险者的忠诚伙伴是史诗礼包额外内容。历史 388 元档位仅作证据记录。见[国服官方礼包页](https://wow.blizzard.cn/forever/)和[礼包档位报道](https://news.17173.com/content/09142026/222013487.shtml)。

NPC 地点、所属阵营和声望按已知数据保留。两条没有地点的军需商人记录保留阵营和声望 ID，中文名称缺失时沿用已有名称或 ID。后续可按 NPC、阵营或来源整理。藏品图鉴扩展到玩具和宠物仍为产品规划。

用户确认 EUI 目标头像和团队框架悬停正常。该证据来自目录接入前的客户端测试。0.1.2 已通过 237 项 Forever 模拟检查、Mists Lua 回归、目录校验及两端统一构建 ValidateOnly。待实机检查来源与 NPC 路径、礼包来源、聊天链接、原生面板和覆盖恢复。

Forever 源清单仍为 `YiboMounts_Forever.toc`，玩家包默认 `YiboMounts.toc`。Mists 保留 `YiboMounts_Mists.toc`。目录写入原有 Forever 数据文件位置，构建读取同一加载链。加载入口、客户端身份检查、Core 就绪及 API13／localization:1 检查、单次初始化和存档名保持原约定。未新增 Core 公共能力接入、事件或入口。旧文件覆盖与存档恢复沿用既有路径，本版本实机待验。


2026-12-13，Forever 0.2.0 补入官网确认的鬼灵熊传承奖励，当前 85／139 只有来源。Tooltip 只显示坐骑获取途径，查询证据留在目录。原 55 只缺口及复核结果见[补查清单](Forever-source-gaps-2026-12-13.md)。未改入口、目标保护、Core 能力要求或存档。Forever 237 项、MoP Lua 及统一构建离线通过，实机仍待测。
