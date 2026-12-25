# 05 Forever 首版适配清单

[返回索引](../README.md)

首版只做 Forever。测试环境：现有 EllesmereUI 全套，**另装 Details（2026-12-25 已从 MoP 客户端复制同版本 #Details.20261015.15339.172，含 Forever 用的 Details_Camelot.toc / Interface 16001）**。三个插件都选“默认常驻在屏幕上”的，套用后不用触发战斗或副本就能看到效果。

> DBM 计时条原本在列，因需要进副本或手动触发才出现、测试困难，2026-12-25 改为 Questie 任务追踪；DBM 移到 M3 推广阶段。

下文的 `文件:行` 均指本机 `_forever_/Interface/AddOns/` 下的已安装源码（2026-12-25 核对，只读）。适配器源码头部注释列出同样的依据。

## 首版三个插件

|插件|已验证版本|方法|会改什么|套用后是否需重载|
|---|---|---|---|---|
|EllesmereUI（UnitFrames、ResourceBars 子模块）|10.2.3|config|当前配置的强调色；单位框生命条材质；资源条材质|否（有刷新入口时即时生效；子模块未发布刷新入口时提示重载）|
|Details|#Details.20261015.15339.172|skin|注册 “Yibo” 皮肤并把已打开窗口切过去|否|
|Questie 任务追踪|12.22.0|config|追踪框背景开关/颜色、边框开关、四种字体与字号|否|

## Details（skin）

|用途|接口|依据|
|---|---|---|
|注册皮肤|`Details:InstallSkin("Yibo", skin)`，每次登录在 `PLAYER_LOGIN` 做|`Details/functions/skins.lua:8`；不带 `no_cache` 时 Details 把皮肤表存进自己的 `installed_skins_cache`（`skins.lua:23-31`），下次登录窗口在 YiboUI 加载前就能用缓存皮肤（`frames/window_main.lua:6597` `WaitForSkin`）|
|切换窗口|`instance:ChangeSkin("Yibo")`，只对 `IsEnabled()` 的窗口|`frames/window_main.lua:6617`；`classes/class_instance.lua:1288` `ListInstances`、`:1443` `IsEnabled`|
|备份/还原|套用前 `instance:ExportSkin()` 存进 `YiboUIForeverDB.backup.details.instances[id]`；还原用 `instance:ApplySavedSkin(style)`，位置保留当前值|`classes/class_instance.lua:2518`、`:2581`；`Details.preset_version`（`frames/window_options2.lua:29`）不满足时退回 `ChangeSkin(原皮肤名)`|
|数字字体|`row_info.texts[2..4].font.face` = Barlow，名字（`texts[1]`）用正文字体|`functions/rowtexts.lua:124`、`:539`|

- 能改：窗口底色（`panel` 令牌）、标题栏文字、行材质 `Yibo 光面`、行背景 `track` 色、行高/行距、条透明度 80%，**保留职业色**（`texture_class_colors = true`），数字用 Barlow。
- 不能改：统计条的横向渐变（Details 行只有单一材质加着色，渐变 80%→53% 做不到），圆角（Details 的圆角是它自己的开关，首版不动）。
- 东亚计数（万/亿，`functions/util.lua:1403` `GetNumericalSystem() ~= 1`）时数字也用正文字体，因为 Barlow 没有中文字形。
- `ChangeSkin` 会把窗口的外观键整体重置为皮肤值（`classes/include_instance.lua:68`），这是 Details 的正常行为；位置、自动隐藏等在 `instance_skin_ignored_values`（`include_instance.lua:38-65`）中的键不受影响。还原时用导出的完整外观写回。
- 玩家在套用后自己换了别的皮肤：还原时该窗口保留玩家的选择。

## Questie 任务追踪（config）

根表：`Questie.db.profile`（`Questie/Questie.lua:35`，AceDB `QuestieConfig`）。

|键|写入值|依据|
|---|---|---|
|`trackerBackdropEnabled`、`currentBackdropEnabled`|`true`|`Modules/Options/QuestieOptionsDefaults.lua:116-117`；Questie 自己的开关同时写两者（`NativeOptions/NativeOptionsTracker.lua:906-909`），调整大小时用 `current*` 恢复 `tracker*`（`NativeOptionsTracker.lua:807`、`Modules/Tracker/TrackerBaseFrame.lua:509`）|
|`trackerBackdropColor`|`panel` 令牌 `{r,g,b,a}`|`QuestieOptionsDefaults.lua:147`、`NativeOptionsTracker.lua:978`|
|`trackerBorderEnabled`、`currentBorderEnabled`|`false`（Docs/03 条和面板不加描边）|`QuestieOptionsDefaults.lua:118-119`、`NativeOptionsTracker.lua:931-932`|
|`trackerFontHeader`、`trackerFontZone`、`trackerFontQuest`、`trackerFontObjective`|正文字体的 LSM 名称（中文客户端为 `聊天`，其它为 LSM 默认字体）|`QuestieOptionsDefaults.lua:138-144`；读取处 `Modules/Tracker/LinePool/TrackerLine.lua:217-226`、`TrackerHeaderFrame.lua:201`|

- 刷新：`QuestieLoader:ImportModule("QuestieTracker"):Update()`（`Modules/Libs/QuestieLoader.lua:171`，`Modules/Tracker/QuestieTracker.lua:875`，`:976-979` 刷新标题、底板并重置行字体）；Questie 自己的字体选项也调用它（`NativeOptionsTracker.lua:1016-1122`）。战斗中 Questie 自己会跳过刷新，YiboUI 的套用本身也排到脱战。
- 不碰：位置、尺寸、排序、显示内容、快捷键、淡出（`TrackerLocation`、`trackerHeightRatio`、`trackerZoneSort`、`trackerbind*`、`trackerBackdropFader` 等）和描边 `trackerFontOutline`。
- 不能改：边框材质、背景材质（`TrackerBaseFrame.lua:49-55` 写死 `UI-Tooltip-Border`），只能开关。

## EllesmereUI（config）

**EllesmereUI 的 Skinning API**（`EllesmereUI/SKINNING_API.md`，`EllesmereUI.RegisterSkin`）是反方向的：让第三方插件的窗口换上 EUI 主题，不能把别的风格套到 EUI 自己身上，所以不用于本适配器。

根表：`EllesmereUIDB.profiles[<套用时的当前配置>]`。各子模块的 `db.profile` 就是 `profiles[name].addons[<模块目录名>]`（`EllesmereUI/EllesmereUI_Lite.lua:344-367`，结构说明见 `EllesmereUI/EllesmereUI_Profiles.lua:683-694`）。

|模块|键路径（相对上面的根表）|写入值|依据|
|---|---|---|---|
|强调色|`euiAccent`|`{ useClass = false, custom = {r,g,b} }`（`accent` #3DD6A3）|`EllesmereUI/EllesmereUI_UICore.lua:726-751`（`SetActiveProfileAccent`）、`:767-789`（解析顺序）；刷新 `EllesmereUI.RefreshAccent()`（`:797`）|
|单位框条材质|`addons.EllesmereUIUnitFrames.healthBarTexture`；`addons.EllesmereUIUnitFrames.player/target/focus.healthBarTexture`；`boss`、`targettarget`、`focustarget`、`pet` 中**已有自己值且不是 `inherit`** 的 `healthBarTexture`|`"sm:Yibo 光面"`|`EllesmereUIUnitFrames/EllesmereUIUnitFrames.lua:249`、`:1689-1696`、`:1736-1743`；EUI 自己的外观页写同样的键（`EllesmereUIOptions/EUI_Appearance_Adapters_Frames.lua:138-140`、`:551-581`）；`sm:` 前缀走 LSM（`EllesmereUI/EllesmereUI.lua:3267-3290`）；刷新 `_G._EUF_ReloadFrames()`（`EllesmereUIUnitFrames/EUI_UnitFrames_OptionsSetup.lua:152-158`）|
|资源条材质|`addons.EllesmereUIResourceBars.general.barTexture`；`splitTex == true` 时另写 `health.barTexture`、`primary.barTexture`|`"sm:Yibo 光面"`|`EllesmereUIResourceBars/EUI_ResourceBars_Defaults.lua:566-571`；`EUI_ResourceBars_Build.lua:466`、`:672`；刷新 `_G._ERB_Apply()`（`EUI_ResourceBars_Events.lua:664-672`）|
|字体|**不改**|—|见下|

- 旧文档里的 `EllesmereUIDB.accentColor` 不是 UI 强调色：它只在“自定义颜色”主题下决定 EUI **设置面板**的颜色（`EllesmereUI/EllesmereUI.lua:256`、`:3205`）。实际强调色按配置存在 `euiAccent`，没有时回退到冻结的全局 `customAccentColor`。适配器只写当前配置的 `euiAccent`，不碰全局键。
- **字体跳过原因**：EUI 的字体是账号级 `EllesmereUIDB.fonts.global`，所有模块共用；在中文客户端，任何 LSM 字体都会覆盖 EUI 的中文回退字体（`EllesmereUI/EllesmereUI_Fonts.lua:268-310`），而 Barlow 没有中文字形，套上后中文会变成方块。等 YiboUI 带上中文字体后再加。
- 未适配：ActionBars、RaidFrames、Nameplates 等模块（首版只做头像与资源条）。只有已加载的模块才会写入，未加载的模块键不碰。
- 还原写回套用时的那个配置，即使玩家之后切换了配置；当前配置不是那个配置时不触发刷新（切回时 EUI 自己会重建）。
- 子模块已加载但没发布刷新入口：结果为“需重载”。

## 共同规则（Docs/04 的实现）

- `Detect()`：插件未加载 → `absent`；加载了但上面列出的函数或键类型对不上 → `outdated`（按钮置灰，悬停说明“已验证版本 X”），不写任何东西；`Detect` 本身出错也按 `outdated` 处理。
- 备份只存上表中的键：`YiboUIForeverDB.backup[id]` 存原值，`YiboUIForeverDB.written[id]` 存写入值。还原时当前值仍等于写入值才写回原值，否则保留玩家的修改，并在聊天框提示保留了几项。
- 套用过程中出错：已写入的键立即按备份回滚，不留下“已套用”记录。
- 战斗中点套用/还原：排到 `PLAYER_REGEN_ENABLED` 执行，执行后在聊天框打印结果。

## 字体说明

- 首版**不内置中文字体**（思源黑体体积太大）。中文文字继续用游戏字体：中文客户端选 LSM 的 `聊天`（`Fonts\ARHei.ttf`），其它客户端用 LSM 默认字体。
- `Yibo 数字`（Barlow Semi Condensed SemiBold）只用于纯数字文本（目前只有 Details 的数值列），在所有语言客户端都注册到 LSM。

## 预期效果

套用后在同一屏幕上：EllesmereUI 的强调色、头像生命条与资源条材质，Details 统计窗口，Questie 任务追踪框，使用同一底色、同一强调色、同一条材质。

## 注意

- 已核对（2026-12-25）：各角色 EllesmereUIQuestTracker 均停用、Questie 启用，实际显示的是 Questie 追踪框。适配器不替玩家开关任何模块。
- EllesmereUIDamageMeters 在多数角色启用，与 Details 同时存在时会有两套统计窗口。测试 Details 时由玩家自行决定保留哪个，适配器只换外观。

## 首版不做

DBM、AllTheThings、Auctionator、HandyNotes、WaypointUI 等暂不适配。M2 后按“屏幕占用大小 × 使用频率”排序再加。


## 实机反馈（2026-12-25 21:53）

- Details、EllesmereUI、Questie 三项套用均成功、无报错。
- Questie 字号被统一改成 10～12，原设置 16，字太小看不清。0.1.1 起不再改字号（属于玩家可读性偏好）；旧版已套用的，还原时备份里的 16 会写回。
- Questie 背景底板偏暗偏实，与 Docs/03“待调”一致，下一轮随底板方案一起改。
