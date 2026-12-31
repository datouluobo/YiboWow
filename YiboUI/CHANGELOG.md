# YiboUI 开发记录

玩家可见的更新说明见 `ReleaseNotes.yaml`；本文件只记开发。

## Forever 0.2.1 — 2027-01-01

- 设置面板按分组说明、列标题及状态详情的实际文字高度排版，适配项使用交替行色。

## Forever 0.2.0（2026-12-27）

- EllesmereUI 墨玉青拆分游戏面板、菜单与弹窗、鼠标提示、背包与银行的备份与还原。三档主题色用 `jadeLevel` 保存，切档只更新已套用项，迁移时保留手改值。
- Details 条色独立调用 `RefreshBarColor`；战斗中合并选择，脱战处理套用与还原后复核状态。
- 游戏面板直边与补弧分开绘制；角色装备页按宿主身份识别模型和侧栏底图，分别关联并撤销公共遮罩。实机范围见 [墨玉青记录](Docs/11-Forever墨玉青.md)。

## Forever 0.1.5（2026-12-27）

- 默认底板 `Style.panelPreset` 改为 `clear`（无底）；存档里已有 `panelPreset` 的不变。
- EllesmereUI 圆角 +1：条 6、图标 7（`Style.ellesmere`），适配器 revision 6，已套用的登录时自动重套一次。
- Spec 280（新增默认底板用例；其余用例固定旧默认 `solid` 以保持原断言）。旧文件覆盖：0.1.4 → 0.1.5 不增删文件。

## Forever 0.1.4（2026-12-26，首次公开发布）

0.1.3 未对外发布，其内容连同之后的入口通道（Broker／小地图）与正式图标一并作为 0.1.4 首发；玩家更新说明只保留 0.1.4 一条有效记录（0.1.0–0.1.3 为内部版本）。

## Forever 0.1.3（2026-12-26，内部版本，未发布）

定位定为风格化插件（统一外观层），先发第一版；底板默认档、字号间距、圆角定稿移到下一版（Docs/07「下一版（0.2.x）」）。发布前还要实机过的项目见 Docs/07「0.1.3 发布候选」，上架资料见 Docs/09。

- 设置入口：声明 `supportsBroker`（`settings-entry:3`，已在 :4 门槛内），Core 有 `settings-entry:5`（Forever 0.18.0）时再声明 `supportsMinimap`；「页面与入口」的 Yibo UI 行出现 Broker 与小地图勾选，默认关闭。Spec 增加入口定义检查。
- 插件列表图标：新增 `Media/YiboUIIcon-128.tga`，TOC `## IconTexture` 指向它（需完整重启游戏）。
- 正式图标（2026-12-26）：N1a 画笔 + 系列六边形环，由 `Docs/Design/YiboUI-Logo/export-final.cjs` 导出全部尺寸与 `YiboUILogo`，登记系列 Manifest（external）；替换原程序占位图，路径不变；`GenerateMedia.py` 不再生成图标。
### 内容

0.1.2 之后的提交（`git log --oneline 8dd3eef..49d1850 -- YiboUI Tools`）：

- 047d1a7：EUI 小队框架刷新补调 `ns.ReloadPartyFrames`（团队设置页同样先 `ReloadFrames` 再 `ReloadPartyFrames`），修小队框套用后无变化；Details Yibo 皮肤关专精图标 `use_spec_icons = false`（Forever 上专精图标 id 是受限值，`DF:GetSpecInfoFromSpecIcon` 查表报错），行首显示职业图标。
- 8aa439f：Details 未加载完（`Details.IsLoaded()` 为假）时注册皮肤带 `no_cache`，只在本次会话注册，下次调用再进缓存；注册失败时报出原因。
- 9470114、82123ed：EllesmereUI 圆角改用 `Style.ellesmere`（条 5、图标 6；Details/Questie 深度皮肤仍是 `Style.deep` 2/3）；新材质 `Media/YiboBarGradient.tga`（LSM「Yibo 渐变」），EUI 所有写材质的键改用它；玩家/目标/焦点开 `borderPowerSeam`（血/能量分隔线，只在能量条贴着血条且有边框时）；聊天 `chat.activeUnderlineColorMode = "accent"`，刷新加 `ECHAT.ApplyTabAppearance`。适配器 revision 3 → 4 → 5，已套用的登录时自动重套。
- c0ea2c9：新状态 `elsewhere`「已套用在其他配置」：EllesmereUI 适配器的 `AppliedHere` 比对套用时的配置名与当前配置；按钮仍是「还原」，全部还原包含它；切底板、条颜色和登录升级都跳过它。
- 06197b1：设置「条颜色」职业色／青绿，存 `db.barColorMode`，只作用于 Details（Yibo 皮肤 `texture_class_colors`＋`fixed_texture_color`，已套用窗口用 Details 的 `SetBarSettings` 即时刷新）；切换时 `Registry:Reapply`。
- a306f7a：套用时记录对方插件版本 `db.hostVersion[id]`（TOC `Version`）；版本变了显示 `updated`「插件已更新」，按钮「重新套用」（新操作 `reapply` ＝ 先还原再套用）；0.1.2 及更早已套用的在登录时由 `Registry:RecordHostVersions` 以当时版本为基线；还原清除记录。设置页「清除数据」说明后加卸载提示（`SETTINGS.UNINSTALL_NOTE`）。
- f9a4f8a：插件图标 `Media/YiboUIIcon.tga`（64×64，`GenerateMedia.py` 生成），设置页注册时带 `icon`。
- 49d1850：版本 0.1.3（TOC、`Bootstrap.lua`），ReleaseNotes 新增 0.1.3（含卸载提示），ReleaseProfiles 状态 `forever-0.1.3-first-release-candidate`。
- 文档提交 cdddcec、add1610：0.1.2 之后实机结果、01 原则 6（不改布局）、卸载未还原的实测结果。
- Core 侧（main d7954af，YiboCore Forever 0.18.0）：Forever 目录（`Forever/Metadata.lua`、`Data/AddonCatalog.lua`）登记 YiboUI，图标同为 `YiboUIIcon`。YiboUI 仍只要求 API16；Core 较旧时 `RegisterEntry` 不注册，没有小地图/图标栏入口，设置页照常可从导航进入。

### 收尾核对（AGENTS.md「TOC 与运行入口」）

|项目|记录|
|---|---|
|适用插件／目标|YiboUI / Forever（唯一目标）|
|采用清单与实际加载名|不变：源码 `YiboUI_Forever.toc` → 玩家包 `YiboUI.toc`；TOC 只改版本号，Lua 文件未增删|
|误目标写库保护|不变|
|Core 就绪及版本检查|不变（API 16、localization:1、settings-workbench:2）；设置入口仍另需 `settings-entry:4`、`addon-availability:1` 与 Core 目录登记（YiboCore Forever 0.18.0 起有）|
|单次初始化|不变；`RecordHostVersions` 与升级重套只在 `Lifecycle:OnLogin`（`loggedIn` 守卫）里执行一次|
|存档身份|不变，`schema = 1`；新增可选键 `barColorMode`、`hostVersion`，缺失时按默认（职业色／登录补基线），无需迁移|
|旧文件覆盖|0.1.2 → 0.1.3 新增 `Media/YiboBarGradient.tga`、`Media/YiboUIIcon.tga`，无删除或改名|
|构建引用|`Build-ReleasePackages.ps1 -Addon YiboUI -Target Forever -ValidateOnly` 通过（0.1.3）；新 TGA 由构建器按 `Media/*.tga` 自动收|
|已验|`lua YiboUI/_NonRelease/Spec.lua` 274 项通过；`Tools/ReleaseNotes.py check --addon YiboUI --target Forever --version 0.1.3` 通过；`Tools/Check-Localization.py --addon YiboUI` 0 未知键（18 个候选）|
|待验（实机）|Docs/07「0.1.3 发布候选」：Core 0.18.0 下的入口与图标、条颜色、5 人副本性能；「插件已更新」只有 Spec 覆盖|

## Forever 0.1.2（2026-12-26，未发布）

C 方向：EllesmereUI 自身采用 Yibo 外观。实机清单见 Docs/07「0.1.2 EllesmereUI 外观（C）实机清单」。

### 内容

- 0.1.1 之后已提交、本版一并发布：Details 底板三档改用 Details 自己的设置函数推到窗口（bf44399）；Details 深度皮肤改用单个 9 宫格圆角遮罩，避开 3 个遮罩上限（7edbb8b）；EllesmereUI 团队/小队框架生命条材质（bf44399）；适配器 `revision` 与登录时 `Registry:UpgradeApplied`（105dcb8）。
- 调研 EUI 外观系统（Docs/08）：`EllesmereUI._Looks`／`_Themes` 与全部 pick 函数都在 LoadOnDemand 的 EllesmereUIOptions 里，Themes 不接受自定义主题，因此不调用它们；适配器按 Looks 同样的门控写单个键，再调常驻模块自己发布的刷新函数。
- `Adapters/EllesmereUI.lua` revision 3（同一个适配器 id，旧安装自动升级）：单位框／施法条／团队格子／小队（自定义分区且已存值）／姓名板 `cornerRadius` 2；动作条、冷却管理器、单位框光环、团队 debuff 图标圆角 3（`Style.deep.iconRadius`，4px@2560）；姓名板 `healthBarTexture`／`castBarTexture`、经验/声望/宅邸条 `barTexture` 为 `sm:Yibo 光面`；团队 `targetBorderColor`（小队同规则）为强调色；聊天 `chat.bgR/G/B/bgAlpha` 跟随底板预设（切换底板由 `Registry:Reapply` 先还原再套用）。专精/条件覆盖占用的键跳过。
- Detect：新模块（动作条、冷却管理器、姓名板、聊天）及 `RoundedStyleOK`、`_PARTY_KEY_SECTION` 缺失 → `outdated`，不写。刷新出错或缺失 → 「需重载」，不报错。
- 本地化：5 个新 Touches 键（中英），底板说明提到 EllesmereUI 聊天框。
- 版本 0.1.2（TOC、`Bootstrap.lua`），ReleaseNotes 新增 0.1.2，ReleaseProfiles 状态 `forever-0.1.2-eui-look-unreleased-client-pending`。

### 收尾核对（AGENTS.md「TOC 与运行入口」）

|项目|记录|
|---|---|
|适用插件／目标|YiboUI / Forever（唯一目标）|
|采用清单与实际加载名|不变：源码 `YiboUI_Forever.toc` → 玩家包 `YiboUI.toc`；未增删文件|
|误目标写库保护|不变|
|Core 就绪及版本检查|不变（API 16、localization:1、settings-workbench:2）|
|单次初始化|不变；升级重套用只在 `Lifecycle:OnLogin`（`loggedIn` 守卫）里执行一次|
|存档身份|不变，`schema = 1`；`revision.ellesmere` 2 → 3 由 `UpgradeApplied` 处理，无需迁移|
|旧文件覆盖|0.1.1 → 0.1.2 不增删文件|
|构建引用|`Build-ReleasePackages.ps1 -Addon YiboUI -Target Forever -ValidateOnly` 通过（0.1.2）|
|已验|`lua YiboUI/_NonRelease/Spec.lua` 252 项通过（原 191 项保留，EUI 升级用例的版本号改为 3）；`luac -p`；`Tools/ReleaseNotes.py check --addon YiboUI --target Forever --version 0.1.2`；`Tools/Check-Localization.py --addon YiboUI` 0 未知键（17 个候选同 0.1.1）；按玩家 EUI 存档只读试算目标键 48 个|
|待验（实机）|Docs/07「0.1.2 EllesmereUI 外观（C）实机清单」11 条；各模块刷新函数在 EUI 设置面板未打开时的即时效果|

## Forever 0.1.1（2026-12-25，未发布）

- 修：Details 深度皮肤套用报“遮罩数量已达上限（3）”。四个角遮罩改为一个 9 宫格圆角遮罩，填充只挂 2 个遮罩；遮罩调用加 pcall 保护；Spec 夹具模拟 3 个上限。

A 底板三档 + B 深度皮肤，一起实机测（Docs/07「0.1.1 A＋B 实机清单」）。

### 内容

- A（f433054）：设置页「底板」深色／浅透／无底，切换后对已套用的适配器先还原再套用（`Registry:Reapply`），选项存 `YiboUIForeverDB.panelPreset`。
- Questie config 适配器不再写四个字号键（5a89737），备份 9 个键。
- 旧版（`codex/yiboui`，schema 2、target `Forever`、带 `profiles`）存档直接丢弃，不再阻止启动（ccb5aad）。
- 新方法 `overlay`（Docs/04「overlay 规则」）：`Registry` 接受 overlay；套用只记 `applied`，不建 `backup`／`written`；`Registry:Reattach` 在 `Lifecycle:OnLogin` 重新挂上已套用的 overlay；`Registry:Guard` 包住钩子体，出错时暂停并提示一次，不影响对方刷新。同一插件的多个适配器按 id 排序。
- 新适配器 `questie-deep`（`Adapters/QuestieDeep.lua`）与 `details-deep`（`Adapters/DetailsDeep.lua`）。挂点、做了什么、没做及原因见 Docs/05。
- 新素材（`GenerateMedia.py` 生成，2 的幂 TGA）：`YiboDot`（32²）、`YiboCheck`（32²）、`YiboMaskGradient`（256×16）、`YiboCornerTL/TR/BL/BR`（16²）。不注册到 LSM，只给 overlay 用；构建器按 `Media/*.tga` 自动打包。
- 版本 0.1.1（TOC、`Bootstrap.lua`），ReleaseNotes 新增 0.1.1，ReleaseProfiles 状态 `forever-0.1.1-presets-deepskin-unreleased-client-pending`。

### 收尾核对（AGENTS.md「TOC 与运行入口」）

|项目|记录|
|---|---|
|适用插件／目标|YiboUI / Forever（唯一目标）|
|采用清单与实际加载名|不变：源码 `YiboUI_Forever.toc` → 玩家包 `YiboUI.toc`；新增 `Adapters/DetailsDeep.lua`、`Adapters/QuestieDeep.lua`（在 Settings 之前加载）|
|误目标写库保护|不变；overlay 只在 `Addon.initialized` 之后由玩家或 OnLogin 触发|
|Core 就绪及版本检查|不变（API 16、localization:1、settings-workbench:2）|
|单次初始化|适配器注册幂等（Spec 覆盖重复加载 QuestieDeep.lua）；钩子每个适配器只装一次（`hooked` 标记），重复套用不重复挂|
|存档身份|不变，`schema = 1`；overlay 只多一个 `applied[id]` 键，旧存档无需迁移|
|旧文件覆盖|0.1.0 → 0.1.1 只新增文件，无删除或改名，覆盖安装不留会被重复执行的旧文件|
|构建引用|`Build-ReleasePackages.ps1 -Addon YiboUI -Target Forever -ValidateOnly` 通过（0.1.1）|
|已验|`lua YiboUI/_NonRelease/Spec.lua` 181 项通过（原 105 项全部保留，其中注册数从 3 改为 5）；`luac -p` 全部 Lua；`Tools/ReleaseNotes.py check --addon YiboUI --target Forever --version 0.1.1` 通过；`Tools/Check-Localization.py --addon YiboUI` 0 未知键（17 个候选与 0.1.0 相同：启动期诊断、LSM 媒体名、库代码）|
|待验（实机）|Docs/07「0.1.1 A＋B 实机清单」13 条；圆角遮罩与渐变遮罩在 Details 行上的实际效果；Questie 勾的位置（长标题）|

## Forever 0.1.0（2026-12-25，未发布）

M0 骨架 + M1 三个适配器（Docs/07）。

### 内容

- 加载链：默认 `YiboUI.toc` 只加载 `Common/TocHint.lua`；`YiboUI_Forever.toc` 依次加载 Libs → Bootstrap → Forever/Target → Locales → Style → Media → Registry → Adapters（Details、EllesmereUI、Questie）→ Settings → Lifecycle。
- LibSharedMedia：注册 `Yibo 光面`、`Yibo 纯色`（statusbar）、`Yibo 细边`（border）、`Yibo 数字`（Barlow Semi Condensed SemiBold，全语言）。
- 适配器注册表、备份与还原、战斗延后、需重载状态；Core 设置工作台中的 Yibo UI 页；首次登录提示一次。
- 适配器依据与确切键路径见 `Docs/05-Forever首版适配清单.md`。

### 收尾核对（AGENTS.md「TOC 与运行入口」）

|项目|记录|
|---|---|
|适用插件／目标|YiboUI / Forever（唯一目标）|
|采用清单与实际加载名|源码 `YiboUI_Forever.toc`（Interface 16001）；玩家包输出 `YiboUI/YiboUI.toc`。源码默认 `YiboUI.toc` 只含 TocHint，不进玩家包（构建器实测包内容已核对）|
|误目标写库保护|`Forever/Target.lua` 用 `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` 判断；`Lifecycle:Start` 在打开 `YiboUIForeverDB` 前停止并打印提示；媒体注册、语言注册同样按身份门控。离线 Spec 覆盖|
|Core 就绪及版本检查|`Core:IsInitialized()`（未就绪时只挂一个 `CORE_READY` 监听）、API ≥ 16、`localization:1`、`settings-workbench:2`，并检查所调用的 Core 方法存在；不满足时停止且不建存档。设置入口另需 `settings-entry:4`、`addon-availability:1` 与 Core 目录登记（目前未登记，入口不注册）。离线 Spec 覆盖 API 15、缺能力、缺 Core、Core 晚就绪|
|单次初始化|`Addon.initialized` 守卫 `ADDON_LOADED`／`CORE_READY`／`PLAYER_LOGIN` 重复触发；`RegisterAddon`、`RegisterSettingsPanel`、首次提示各一次；LSM 与适配器注册可重复调用不重复。离线 Spec 覆盖|
|存档身份|`YiboUIForeverDB`，`schema = 1`、`target = "forever"`；其它目标或更新 schema 的存档不改动并停止|
|旧文件覆盖|首个版本，无旧包，不适用|
|构建引用|`Tools/ReleaseProfiles.psd1` 新增 YiboUI（仅 Forever，`forever-0.1.0-m1-unreleased-client-pending`）；字体与许可证经 `ExtraFiles` 进包（构建器只自动收 `Media/*.tga`）。`Build-ReleasePackages.ps1 -Addon YiboUI -Target Forever -ValidateOnly` 通过；临时目录实打包核对了包内文件后已删除|
|已验|`lua YiboUI/_NonRelease/Spec.lua` 97 项通过；`luac -p` 全部 Lua；`Tools/ReleaseNotes.py check` 通过；`Tools/Check-Localization.py --addon YiboUI` 无未知键，剩余候选为启动期诊断（按 TaskHub 同类做法）、LSM 媒体名和库代码|
|待验（实机）|Docs/07 M0 验收与 M1 六条；Details 皮肤缓存跨登录；EllesmereUI 强调色与材质即时刷新；Questie 追踪框刷新；中英文客户端文案|

### Core 公共能力接入（本次触及）

- 语言服务 `localization:1`：已接入（Locales/zh.lua、en.lua）。
- 设置工作台 `settings-workbench:2`：已接入（settings-only 面板）。
- 设置入口 `settings-entry:4` / 插件可用性 `addon-availability:1`：代码已按规则写好（三通道默认关闭），因 YiboUI 不在 Core 的 Forever 插件目录中而不生效；需 Core 侧登记，另行处理。
