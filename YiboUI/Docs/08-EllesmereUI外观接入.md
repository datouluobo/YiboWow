# 08 EllesmereUI 外观接入（C 方向）

[返回索引](../README.md)

目标：让 EllesmereUI（EUI 10.2.3）自己的框体看得出 Yibo 风格，而不只是强调色和几根条的材质。核对日期 2026-12-26，路径相对 `Interface/AddOns/`，玩家配置为 `露露-右布局`。

## 1. EUI 的“外观”系统

### 1.1 加载方式：只在设置面板打开时存在

- `EllesmereUIOptions/EllesmereUIOptions.toc`：`## LoadOnDemand: 1`，“Loads on demand when you open EllesmereUI options”。外观相关文件 `EUI_Appearance_Looks.lua`、`_Themes.lua`、`_Theme.lua`、`_Icons.lua`、`_Bars.lua`、`_Windows.lua` 与 4 个 `EUI_Appearance_Adapters_*.lua` 都在这个 TOC 里（适配器在所有模块设置文件之后加载）。
- `EUI_Appearance_Looks.lua:22-23` 定义 `EllesmereUI._Looks`（下划线前缀＝内部表），文件头 `:11-15`：“Nothing here is saved, and nothing runs while the panel is closed.”
- 真正写键的 pick 函数也在设置插件里，例如 `ns.UF_PickFrameBorderStyle`（`EUI_UnitFrames_Options.lua:48`）、`ns.ABO_PickCornerRadius`（`ActionBars_Options/BarAppearance_Options.lua:49`）、`ns.CDMO_PickCornerRadius`（`CooldownManager_Options/BarsPage_Options.lua:59`）、`ns.NPO_PickPlateRadius`（`Nameplates_Options/DisplayLayout_Options.lua:141`）、`ns.RFO_PickBorderStyle`（`RaidFrames_Options/FramesPages_Options.lua:354`）。设置面板没打开过时这些函数都不存在。
- `EllesmereUI.BlizzStyle`（外观门控用的“模块是否在 EUI 样式”）同样在设置插件里定义（`EUI_Style_Options.lua:733-734`）。

### 1.2 Looks 引擎

- `Looks.Register(def)`（`EUI_Appearance_Looks.lua:141`）：`{ tab, id, folder, style, profile, instances, refresh, controls = { <ctl> = { instances?, get, keys, set, skip?, supports? } } }`。
- 控件（`:57-68`）：`radius`、`crop`、`borderStyle`、`borderSize`、`borderColor`、`shape`、`texture`，加上 Bars 页 radius 齿轮里的 `corners`（圆角位掩码，默认 15）。页签（`:113-131`）：icons（radius/borderColor/borderStyle/borderSize/shape/crop）、bars（radius/borderStyle/borderSize/borderColor/texture，齿轮 corners）、windows（radius/borderStyle/borderSize/borderColor）。
- `Looks.SetAll(tab, ctl, value)`（`:605`）：对每个可用模块（`Available`，`:155`）的每个实例过门控 `Gate`（`:512`：另一种样式 → 跳过；`supports` 不支持 → 跳过；`skip` 给出原因 → 跳过；键被专精/条件覆盖占用 → 跳过，`Looks.BuildCaptured` `:305`），只给与目标值不同的实例写，写前按 `keys` 记原值（仅内存，`Looks.Undo` `:710`），然后在下一帧调各模块的 `refresh`（`Flush`）。
- 覆盖占用的判断：`profile.specOverrides[*].values[*]` 与 `profile.condOverrides[*].values[*]` 里的键名为 `<folder>\31<path…>\30<key>`（`:28-30`、`:262-312`），键本身、它的上级表或下级键被占用都算。

### 1.3 Themes

- `EUI_Appearance_Themes.lua:65-90` 的 `THEMES` 是**文件内局部表**：Clean、Soft、Pixels、Nightfall（`night`）、Class、Bold。每个主题只是每个页签每个控件一个值，切换时通过 `Looks` 的 pick 批量写入，并在各模块配置里存 `_themeBank`（`:32`、`:10-18`）。
- 没有注册自定义主题的接口：`THEMES` 不外露，`Themes.Switch(id)`（`:1383`）只认内置 id。也就是说不能把“Yibo”定义成 EUI 主题。

### 1.4 结论：选 (b)

- (a) 调 EUI 的 Looks/Theme：只有设置面板加载后才存在，是带下划线的内部表；`Themes` 不接受新主题；用它必须替玩家 `LoadAddOn("EllesmereUIOptions")`（加载整套设置界面、framepool、搜索，代价大，也不是玩家行为），且写入会混进 EUI 自己的内存 Undo 和 `_themeBank`。不用。
- (b) 按 Looks 适配器同样的门控与键表，直接写当前配置里那几个键，再调**模块自己**发布的刷新函数（都在常驻模块里，不依赖设置插件）。备份/还原走 YiboUI 自己的 `Registry.ApplyTargets/RevertTargets`。**采用。**
- 只选“写单个键”的控件（圆角、材质、颜色），不用 Border Style／Border Size 这类 pick（它们顺带重置偏移、尺寸、颜色等一串键，见 `EUI_UnitFrames_Options.lua:48-58`，镜像这些副作用风险大，而 EUI 默认边框本来就是 Yibo 要的样子，见 §3）。

## 2. 各模块外观控件一览（EUI 自己写什么、怎么刷新）

|模块（Looks id）|文件:行|控件|写的键（相对模块配置）|门控|刷新|
|---|---|---|---|---|---|
|单位框（bars `unitframes`）|`EUI_Appearance_Adapters_Frames.lua:292-595`|radius|`player/target/focus.cornerRadius`；boss 仅 `borderCustom`；施法条 `<unit>.castbarCornerRadius`；职业点 `player.classPowerCornerRadius`|边框样式可圆（`RoundedStyleOK`：solid/glow/shadow，`EllesmereUI_RoundedCorners.lua:148,181`）；施法条开着（`:188-196`）；单位框来源是 EUI（`:147-150`）|`ns.ReloadFrames` / `_G._EUF_ReloadFrames`（`EllesmereUIUnitFrames/EUI_UnitFrames_OptionsSetup.lua:152-158`）；职业点需 `_toggleClassPower` 重建|
| | |corners|`cornerMask`|同上| |
| | |borderStyle / borderSize / borderColor|`borderTexture` 及偏移、`borderColor`、`borderAlpha`、`borderSize(Px)`、渐变键（`:206-211`）；pick 在 `EUI_UnitFrames_Options.lua:48-150`| | |
| | |texture|`<unit>.healthBarTexture`（boss/小框只写已有自己值的）|`supports`：`sm:` 前缀恒支持（`:84-91`）| |
|单位框光环（icons `ufauras`）|`:597-768`|radius|`player/target/focus/boss.auraBorderCornerRadius`|`auraBorderTexture` 可圆|同单位框|
|团队/小队（bars `raidframes`）|`:961-1129`|radius / corners|`cornerRadius` / `cornerMask`；小队**自定义分区且已存值**时 `party_<key>`（`:876-900` PartyCustom/PartyHas/PartyWriter）|`borderTexture` 可圆|`ns.ReloadFrames`（`EllesmereUIRaidFrames/EUI_RaidFrames_Reload.lua:261`）|
| | |texture|`healthBarTexture`、`party_healthBarTexture`（同上规则）| | |
| | |borderStyle/Size/Color|`RF_STYLE_KEYS` 等（`:926-933`）| | |
|团队光环（icons `rfauras`）|`:1231-1313`|radius|基础 `debuffBorderCornerRadius`；Debuff Manager 图块、Buff Manager 指示器各自的 `borderCornerRadius`／`indBorderCornerRadius`（只写已有自己值的）|样式可圆；管理器分叉生效时跳过|`ns.ReloadFrames` + `DMP_RefreshPreview` + `_ERF_BMRefresh`|
|动作条按钮（icons `actionbars`）|`EUI_Appearance_Adapters_ActionCDM.lua:193-283`|radius|`bars[<key>].borderCornerRadius`（key＝Bar1..10、Stance、Pet：`BAR_DROPDOWN_ORDER` 去掉 `VISIBILITY_ONLY`，`EUI_ActionBars_Options.lua:77-82`）|非自定义形状、样式可圆、`ResolveBorderThickness(s) > 0`（`:177-182`）|`EAB:ApplyBordersForBar(key)`（radius 只需 borders，`:136-143`；`EllesmereUIActionBars/EUI_ActionBars_Apply.lua:38`）|
| | |borderStyle/Size/Color/shape/crop|`ns.ABO_PICK_KEYS`（`BarAppearance_Options.lua:34-47`，shape 会改字号和偏移）| | |
|经验/声望条（bars `actionbars-data`）|`:343-438`|texture|`bars.XPBar/RepBar/FavorBar.barTexture`|`useBlizzardDataBars` 时跳过|`ns.ApplyDataBarLayout(key)`（`EllesmereUIActionBars/EUI_ActionBars_DataBars.lua:379`）|
| | |radius / border*|`ABO_DATA_BAR_PICK_KEYS`（`MenuBagsRepPage_Options.lua:57-63`）|radius 另有 XP 美术条门控| |
|冷却管理器（icons `cdm`）|`:487-592`|radius|`cdmBars.bars[i].borderCornerRadius`（`CDMO_IsSyncBar`：非 ghost、非 focuskick，`BarsPage_Options.lua:54-56`）|非自定义形状、样式可圆|`ns.RefreshCDMIconAppearance(key)`（`EllesmereUICooldownManager/EUI_CDM_Icons.lua:1402`）+ `ns.CDM_SwingSweepSync`（`EUI_CDM_ForeverSwingSweep.lua:171`）|
|追踪条（bars `cdm-tbb`）|`:653-744`|radius/border/texture|`EllesmereUIDB.spellAssignments` 下（配置外）| |`_ECME_Apply` + `BuildTrackedBuffBars`|
|姓名板（bars `nameplates`）|`EUI_Appearance_Adapters_Plates.lua:127-333`|radius / corners|`cornerRadius` / `cornerMask`|`wrapBorderCastbar` 关；自定义边框时样式可圆（`:119-125`）；未设值读 `ns.defaults`（`:84-91`）|`ns.RefreshBorder` + `ns.RefreshCastBorder`（`EllesmereUINameplates/EUI_Nameplates_PlatePool.lua:692,742`）|
| | |texture|`healthBarTexture`、`castBarTexture`| |`ns.RefreshAllSettings`（`:980`）+ 友方板 `ApplyHealthBarTexture`／`ApplyCastBarTexture`（`EUI_Nameplates_Styles.lua:963,1093`；同 `EUI_Nameplates_Options.lua:175-181`）|
|姓名板光环（icons `nameplates`）|`:335-549`|radius/crop/border|按种类 `debuffIconCornerRadius` 等|“Default” 样式跟随板子| |
|资源/施法条（bars `resourcebars`）|`:551-657`|borderColor / texture|`ERB_PickBarTexture`、`ERB_PickBorderColor`| |`_ERB_Apply`|
|伤害统计、大秘境（bars/windows）|`:755-1053`|radius/border/texture|各自键| | |
|鼠标提示、弹窗、窗口皮肤、计时条（windows/bars，BlizzardSkin）|`EUI_Appearance_Adapters_Skins.lua:729-900`|radius/border|账号级（`theme = false`，文件头 `:22-29`：“a profile's theme never writes what every profile shares”）| | |
|聊天、任务追踪、组队查找（windows）|`:959-1060`|radius/border|`chat.panelCornerRadius`、`panelBorder*`，经设置插件的 `Look()` 表写| |`ECHAT.ApplyExtendedBackground`|
|数据条模块、拾取掷骰、战复（bars/icons）|`:121-700`|各自| | | |
|聊天底色（不在 Looks 里）|`EllesmereUIChat/EllesmereUIChat.lua:69-73`（默认 `bgAlpha 0.65`、`bgR 0.03` 等），`:517-523`|—|`chat.bgR/bgG/bgB/bgAlpha`|—|`ECHAT.ApplyBackground()`（设置页同样调用，`EUI_Chat_Options.lua:80-84,172-173`）|

小地图、背包没有 Looks 适配器（Looks 覆盖范围就是上表）。

## 3. 玩家配置现状（`露露-右布局`，只读）

- 单位框、团队框、动作条、冷却管理器：边框键都没存，用默认值——`borderTexture = "solid"`、`borderSize = 1`、`borderColor = {0,0,0}`（`EllesmereUIUnitFrames.lua:500-506` 等；`EllesmereUIRaidFrames.lua:542-551`；`EllesmereUIActionBars.lua:678-682`），圆角 0。即**已经是黑色 1px 实线边**，正是 Docs/03 图标“黑色 1px 内边”；看不出 Yibo 的差别主要在**直角**。
- 团队框目标高亮 `targetBorderColor` 默认白色（`EllesmereUIRaidFrames.lua:685-688`）。
- 小队所有分区都是“自定义”（`partySyncSections.* = false`），`party_healthBarTexture = "atrocity"` 已存，`party_cornerRadius`、`party_targetBorderColor` 未存 → 小队读团队值。
- 姓名板 `healthBarTexture`、`castBarTexture` 未存（默认 `"none"` 纯色），`wrapBorderCastbar` 默认关。
- 聊天 `bgAlpha = 0`（玩家已手动去底）；YiboUI 存档的底板为 `clear`。
- 专精覆盖只占用 `EllesmereUIResourceBars primary.textFormat`，条件覆盖只占用团队光环的位置/尺寸/数量；与本次写的键都不冲突（仍按 §1.2 规则检查）。

## 4. Yibo → EUI 映射（本次写入）

尺寸换算同 Docs/03 与 `Style.lua`：2560 宽基准 × 0.75 ≈ 1080p UI 单位。

|Docs/03|EUI 模块|键|值|门控（与 EUI 自己一致）|
|---|---|---|---|---|
|强调色 #3DD6A3|当前配置|`euiAccent`|`{useClass=false, custom}`|（revision 1，不变）|
|条材质 Yibo 光面|单位框、资源条、团队/小队|`healthBarTexture` 等|`sm:Yibo 光面`|（revision 1–2，不变）|
|条材质|姓名板|`healthBarTexture`、`castBarTexture`|`sm:Yibo 光面`|无|
|条材质|经验/声望/宅邸好感条|`bars.<XPBar/RepBar/FavorBar>.barTexture`|`sm:Yibo 光面`|`useBlizzardDataBars` 关、该条表存在|
|条圆角 3px@2560 ≈ 2|单位框 player/target/focus|`<unit>.cornerRadius`|2|单位框来源是 EUI、`borderTexture` 可圆|
|同上|单位框 boss|`boss.cornerRadius`|2|另加 `borderCustom == true`|
|同上|施法条 player/target/focus/boss/pet|`<unit>.castbarCornerRadius`|2|施法条开着、施法条样式（自定义边框时它的样式，否则 solid）可圆|
|同上|团队格子|`cornerRadius`|2|`borderTexture` 可圆|
|同上|小队格子|`party_cornerRadius`|2|`indicators` 分区自定义**且**已存值（否则小队读团队值，自动跟随）；小队自己的样式可圆|
|同上|姓名板|`cornerRadius`|2|`wrapBorderCastbar` 关；自定义边框时其样式可圆|
|图标圆角 4px@2560 ≈ 3|动作条 Bar1–10、姿态、宠物|`bars.<key>.borderCornerRadius`|3|`squareIcons` 下才生效（EUI 自己判断）；非自定义形状、样式可圆、边框粗细 > 0|
|同上|冷却管理器图标条|`cdmBars.bars[i].borderCornerRadius`|3|同步条（非 ghost、非 focuskick）、非自定义形状、样式可圆|
|同上|单位框光环 player/target/focus/boss|`<unit>.auraBorderCornerRadius`|3|`auraBorderTexture` 可圆|
|同上|团队光环（基础 debuff 图标）|`debuffBorderCornerRadius`|3|`debuffBorderTexture` 可圆|
|选中＝强调色|团队格子目标高亮|`targetBorderColor`|强调色 rgb|无；小队同上规则写 `party_targetBorderColor`|
|大面板底板（A 三档）|聊天|`chat.bgR/bgG/bgB`、`chat.bgAlpha`|面板色 rgb；`alpha` 跟 `Style:GetPanelPreset()`（深色 0.78／浅透 0.40／无底 0）|无|
|黑色 1px 内边|单位框、团队框、动作条、冷却管理器|—|**不写**|EUI 默认已是黑色 1px 实线（§3）|

- 任一键被专精覆盖或条件覆盖占用就跳过（EUI 同样跳过），所有模块都按此检查。
- 值已等于目标值的键照样记备份并写入（结果不变）；还原时写回原值，同样不变。
- 离线按玩家存档只读试算（2026-12-26）：48 个键——单位框材质 5、圆角/光环/施法条 10、资源条 1、团队/小队 5、动作条 12（Bar1–10、姿态、宠物）＋数据条 3、冷却管理器 4、姓名板 3、聊天 4，外加强调色 1（`target.castbarCornerRadius` 等是否写取决于运行时合并默认值后的施法条开关）。

## 5. 跳过及原因

|项目|原因|
|---|---|
|Border Style／Border Size／Border Color（单位框、团队框、动作条、冷却管理器）|默认已是黑色 1px 实线；这些 pick 顺带改偏移、尺寸、Show Behind、渐变等一串键，镜像风险大，收益为零|
|Corner Radius Sides（`cornerMask`）|保持 EUI 默认四角（15）|
|职业点圆角 `classPowerCornerRadius`|职业点在建造时取圆角，EUI 要靠 `_toggleClassPower` 重建，而它还会改 `classPowerStyle`／`showClassPowerBar`（`EUI_Appearance_Adapters_Frames.lua:252-271`）|
|Debuff Manager 图块、Buff Manager 指示器的圆角|只有存了自己值的才需要写，且在管理器覆盖分叉里；基础图标覆盖了绝大多数情况|
|图标形状、裁切（shape／crop）|shape 会改快捷键/数量字号与偏移（`ABO_PickButtonShape`），违反“不改字号与布局”|
|追踪条、伤害统计、大秘境、拾取掷骰、战复、数据条模块|配置不在 profile（追踪条在 `spellAssignments`）或屏幕占用小；下一轮按需要加|
|鼠标提示、弹窗、窗口皮肤、计时条|账号级设置，所有配置共用，EUI 自己的主题也不写（`theme = false`）；YiboUI 还原按“套用时的配置”，不适合账号级键|
|聊天面板圆角/边框 `panelCornerRadius`、`panelBorder*`|经设置插件的 `Look()` 表写入，常驻模块里没有对应 pick；只做底色|
|Dark Mode（Nightfall 主题的 `dark`）|多个模块一起改生命条颜色，EUI 自己的关闭路径都还原不了混合状态（`EUI_Appearance_Themes.lua:129-133`），且会改职业色|
|字体、字号、位置、尺寸、布局|按约定不改（字体原因见 Docs/05）|

## 6. 刷新

套用、还原（仍是同一配置时）和切换底板后，按已加载模块调用：

|模块|调用|缺失时|
|---|---|---|
|强调色|`EllesmereUI.RefreshAccent()`|`outdated`（Detect 拦截）|
|单位框|`_G._EUF_ReloadFrames()`|结果“需重载”|
|资源条|`_G._ERB_Apply()`|“需重载”|
|团队/小队|`_ModuleNS.EllesmereUIRaidFrames.ReloadFrames()`|“需重载”|
|动作条|`ns.EAB:ApplyBordersForBar(key)`（每个写过的条）+ `ns.ApplyDataBarLayout(key)`（数据条）|`outdated`|
|冷却管理器|`ns.RefreshCDMIconAppearance(key)`（每个写过的条）+ `ns.CDM_SwingSweepSync()`|`outdated`|
|姓名板|`ns.RefreshBorder()`、`ns.RefreshCastBorder()`、`ns.RefreshAllSettings()`、友方板两个材质函数|`outdated`|
|聊天|`ns.ECHAT.ApplyBackground()`|`outdated`|

新模块（动作条、冷却管理器、姓名板、聊天）缺少上面的函数或配置表类型不对时按 `outdated` 处理，不写任何键。

## 7. 版本升级

`revision = 3`。已在 0.1.1／0.1.2 预览里套用过 EllesmereUI 的（存档 `revision.ellesmere` 为 nil 或 2），登录时 `Registry:UpgradeApplied` 先按旧备份还原，再按新键集套用一次，聊天框提示“已按新版本重新套用”。切换底板时 `Registry:Reapply` 同样先还原再套用，聊天框底色跟着变。

## 8. 已知限制

- 冷却管理器的条按数组下标记路径（`cdmBars.bars[i]`）。套用后删除或重排了条再还原，下标可能对到另一条；还原仍只在“当前值等于写入值 3”时写回，最坏情况是某条圆角回到另一条的原值。
- 只写已加载模块。套用时没启用的模块，之后启用不会自动套用（重新点一次套用即可）。

## 7. 实机反馈（2026-12-26 02:15）

- 聊天底色跟底板三档变化：正常。
- 小队框架仍无变化。原因：刷新只调了 `ns.ReloadFrames`（只重画团队格子）；EUI 自己的团队设置页还会接着调 `ns.ReloadPartyFrames`（`EllesmereUIOptions/EUI_RaidFrames_Options.lua:668-676`）。已补上，小队材质/圆角/高亮现在会立即重画。
- 其余 C 方向改动“看不出变化”：圆角按 Docs/03 取 2（条）和 3（图标），在 1080p 下只有 2～3 像素，几乎看不出来；玩家的边框本就是黑色 1px，EUI 侧能动的外观项只剩圆角、材质、高亮色这几项。需要用户决定是否把圆角调大或接受 EUI 侧的变化上限。
- Details 套用报错 `Libs/DF/fw.lua:6016: attempted to index a table that cannot be indexed with secret keys`：Yibo 皮肤开了专精图标（`use_spec_icons`），Forever 上专精图标 id 是受限值，`DF:GetSpecInfoFromSpecIcon` 用它查表就报错（调用处 `classes/class_damage.lua:4155`）。皮肤里改为关闭专精图标，行首显示职业图标。

## 8. 圆角加大（2026-12-26 02:40，用户定）

- 用户：EllesmereUI 只做能做的，标题小圆点、页签下划线这类需要直接改框体的跳过。
- 实机 2/3 像素的圆角在 1080p 看不出来，EllesmereUI 改用 `Style.ellesmere`：条 4、图标 6（EUI 圆角上限 16）。Details/Questie 的深度皮肤仍用 `Style.deep`（2/3），没变。
- 适配器 revision 3 → 4，已套用的登录时自动按新圆角重套一次。
- 条背景暗度没做：只有团队/小队框架有 `bgDarkness`，单位框没有对应项，单独改团队框会和单位框不一致。

## 9. 按 v2 效果图补齐（2026-12-26 02:52，用户定）

- 用户：条圆角 5，图标 6 不变；效果图的关键是“条有渐变、血条/蓝条分开”；聊天频道页签下划线改青绿。
- 条渐变：新材质 `YiboBarGradient.tga`（LSM 名「Yibo 渐变」）= 顶部高光 + 同色系从左 80% 到右 100% 亮度的横向渐变。白底材质由插件按职业/能量色染色，所以任何颜色都变成“同色系渐变”。EllesmereUI 所有写材质的键改用它；Details 仍用「Yibo 光面」（它有自己的职业色渐变遮罩）。
  - 没用 EUI 自带的 `gradientEnabled`：它要求选一个固定终点色（或职业/强调色），血条会被拉向别的颜色；材质渐变不改玩家的配色模式。
- 血条/蓝条分开：开 EUI 的「Power Bar Seam」(`borderPowerSeam`，`EUI_UnitFrames_Power.lua:51-67`），在血条和能量条之间画一条边框色细线。只对玩家/目标/焦点里能量条贴着血条（above/below）、有边框的写。没用「分离能量条」(detached)：那会改位置和框体高度，越过“不改布局”。
- 聊天页签下划线：`chat.activeUnderlineColorMode = "accent"`（原 profile 是 class），刷新调 `ECHAT.ApplyTabAppearance`。
- 适配器 revision 4 → 5，已套用的登录自动重套。新贴图需要完整重启游戏，`/reload` 读不到。

## 10. 实机结论与后续（2026-12-26 03:10，用户）

- 实机：渐变材质、血/能量分隔线、青绿页签下划线、条圆角 5、图标圆角 6 都能看出效果，“还不错，后面可以微调”。
- 分离能量条：先不做，把当前这一版调好再说。要做也不由 YiboUI 自动写，见 Docs/01 原则 6。
- 待做设置：条颜色可选「职业色 / 固定主题色」。见 Docs/07「后续」。
