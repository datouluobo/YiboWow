# 05 Forever 首版适配清单

[返回索引](../README.md)

首版只做 Forever。测试环境：现有 EllesmereUI 全套，**另装 Details（2026-12-25 已从 MoP 客户端复制同版本 #Details.20261015.15339.172，含 Forever 用的 Details_Camelot.toc / Interface 16001）**。三个插件都选“默认常驻在屏幕上”的，套用后不用触发战斗或副本就能看到效果。

> DBM 计时条原本在列，因需要进副本或手动触发才出现、测试困难，2026-12-25 改为 Questie 任务追踪；DBM 移到 M3 推广阶段。

下文的 `文件:行` 均指本机 `_forever_/Interface/AddOns/` 下的已安装源码（2026-12-25 核对，只读）。适配器源码头部注释列出同样的依据。

## 首版适配器（0.1.3 最终）

三个插件、五个适配器（设置页五行，按对方插件名再按 id 排序）。`verified` 与 `revision` 取自 `Adapters/*.lua`。

|适配器（id）|已验证版本|方法|revision|会改什么|套用后是否需重载|
|---|---|---|---|---|---|
|Details! 伤害统计（`details`）|#Details.20261015.15339.172|skin|1|每次登录注册 “Yibo” 皮肤（Details 未加载完时带 `no_cache`）；套用时把已打开窗口切过去。皮肤内容：窗口底色与标题栏跟随底板、行材质 `Yibo 光面`、行底 `track` 色、行高/行距、条透明度 80%、名字用正文字体、数字用 `Yibo 数字`；条颜色按设置（职业色 `texture_class_colors`，或青绿 `fixed_texture_color`）；专精图标关闭（`use_spec_icons = false`，Forever 专精图标 id 是受限值）|否|
|Details! 伤害统计 · 深度皮肤（`details-deep`）|#Details.20261015.15339.172|overlay|1|只对 Yibo 皮肤窗口：标题圆点、圆角统计条、80%→53% 透明度渐变|否|
|EllesmereUI（`ellesmere`）|10.2.3|config|5|当前配置的强调色；单位框、资源条、团队/小队、姓名板、经验/声望条材质改 `Yibo 渐变`；圆角（条 5、图标 6）；玩家/目标/焦点血/能量分隔线 `borderPowerSeam`；团队/小队选中描边为强调色；聊天底色跟随底板、页签下划线 `activeUnderlineColorMode = "accent"`。键与门控见 [Docs/08](08-EllesmereUI外观接入.md)|否（有刷新入口时即时生效；缺刷新入口或刷新出错时提示重载）|
|Questie 任务追踪（`questie`）|12.22.0|config|1|追踪框背景开关/颜色（跟随底板）、边框开关、四种字体（0.1.1 起不改字号）|否|
|Questie 任务追踪 · 深度皮肤（`questie-deep`）|12.22.0|overlay|1|只在屏幕上叠加：标题圆点、区域标题调暗、完成勾、目标进度细条|否|

- 套用成功后存 `revision` 与对方版本（`hostVersion`）；EllesmereUI 另有 `AppliedHere`（换配置后状态为「已套用在其他配置」）。规则见 04「升级与重新套用」、06「状态与按钮」。
- 下文各节是首版调研时的依据和确切键路径；EllesmereUI 的完整键集以 08 为准。

## Details（skin）

|用途|接口|依据|
|---|---|---|
|注册皮肤|`Details:InstallSkin("Yibo", skin)`，每次登录在 `PLAYER_LOGIN` 做|`Details/functions/skins.lua:8`；不带 `no_cache` 时 Details 把皮肤表存进自己的 `installed_skins_cache`（`skins.lua:23-31`），下次登录窗口在 YiboUI 加载前就能用缓存皮肤（`frames/window_main.lua:6597` `WaitForSkin`）|
|切换窗口|`instance:ChangeSkin("Yibo")`，只对 `IsEnabled()` 的窗口|`frames/window_main.lua:6617`；`classes/class_instance.lua:1288` `ListInstances`、`:1443` `IsEnabled`|
|备份/还原|套用前 `instance:ExportSkin()` 存进 `YiboUIForeverDB.backup.details.instances[id]`；还原用 `instance:ApplySavedSkin(style)`，位置保留当前值|`classes/class_instance.lua:2518`、`:2581`；`Details.preset_version`（`frames/window_options2.lua:29`）不满足时退回 `ChangeSkin(原皮肤名)`|
|数字字体|`row_info.texts[2..4].font.face` = Barlow，名字（`texts[1]`）用正文字体|`functions/rowtexts.lua:124`、`:539`|

- 能改：窗口底色（`panel` 令牌）、标题栏文字、行材质 `Yibo 光面`、行背景 `track` 色、行高/行距、条透明度 80%，数字用 Barlow。条颜色默认**保留职业色**（`texture_class_colors = true`）；0.1.3 起设置页「条颜色」选青绿时为 `texture_class_colors = false`＋`fixed_texture_color` 强调色，已套用窗口用 Details 的 `SetBarSettings`（`frames/window_main.lua:3896-3982`）即时刷新。
- 专精图标关闭（`use_spec_icons = false`，0.1.3）：Forever 上专精图标 id 是受限值，`DF:GetSpecInfoFromSpecIcon`（`Libs/DF/fw.lua:6016`，调用处 `classes/class_damage.lua:4155`）查表报错；行首改显示职业图标。
- 皮肤注册时机（0.1.3）：`Details.IsLoaded()` 为假时皮肤表带 `no_cache`，只注册到本次会话（`skins.lua:23-31`），下次调用再进缓存。
- skin 本身不能改：统计条的横向渐变（Details 行只有单一材质加着色，渐变 80%→53% 做不到），圆角（Details 的圆角是它自己的开关，首版不动）。这两项由 Details 深度皮肤（overlay）用遮罩做，见下文。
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

> 0.1.2（revision 3）起本适配器还写圆角、图标圆角、姓名板与经验/声望条材质、团队目标高亮和聊天底色。EUI 外观系统（Looks／Themes）调研、全部键路径、门控、刷新和跳过原因见 [Docs/08](08-EllesmereUI外观接入.md)。下表只列 revision 1–2 的键；0.1.3（revision 5）起表中写 `sm:Yibo 光面` 的材质键都改写 `sm:Yibo 渐变`。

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
- 覆盖范围：0.1.1 只有头像与资源条，revision 2 加团队/小队框架，revision 3 加动作条、冷却管理器、姓名板、聊天（Docs/08）。只有已加载的模块才会写入，未加载的模块键不碰。
- 还原写回套用时的那个配置，即使玩家之后切换了配置；当前配置不是那个配置时不触发刷新（切回时 EUI 自己会重建）。
- 子模块已加载但没发布刷新入口：结果为“需重载”。

## Questie 任务追踪 · 深度皮肤（overlay，0.1.1）

`Adapters/QuestieDeep.lua`，id `questie-deep`。与 config 适配器 `questie` 相互独立：可单独套用，也可以两个都套用；不写 `Questie.db` 的任何键。模块通过 `QuestieLoader:ImportModule` 取得；`Detect` 先查 `QuestieLoader._modules` 里有这个模块（`Modules/Libs/QuestieLoader.lua:11,182-187`，不存在的名字会被 ImportModule 新建成空表）。

|钩子（只用 hooksecurefunc）|依据|作用|
|---|---|---|
|`QuestieTracker:UpdateFormatting()`|`Modules/Tracker/QuestieTracker.lua:1057`；每次布局末尾调用（`:997` 折叠、`:1037` 完整布局），Questie 自己的选项页也直接调（`NativeOptionsTracker.lua:697-888`）。函数内先 `HideUnusedLines`（`LinePool/TrackerLinePool.lua:237`）再 `TrackerHeaderFrame:Update`（`TrackerHeaderFrame.lua:185`）|整池重画一遍|
|`TrackerLinePool.UpdateQuestLines(questId, quest)`|`LinePool/TrackerLinePool.lua:425`；战斗中只改目标文字的路径（`QuestieTracker.lua:1561-1566`，`QuestEventHandler.lua:662`）|进度细条在战斗中跟着计数走|

读取的数据：行池 `TrackerLinePool.GetLine(i)`（`:213`，250 行，`:37`），每行的 `mode`（`"zone"` / `"quest"` / `"objective"`，由 `LineBuilder.lua:51,112,206` 设）、`Quest`、`Objective`（`Collected` / `Needed`，`TrackerData.lua:299-306`）。标题图标 `TrackerHeaderFrame.headerFrame.questieIcon.texture`（`TrackerHeaderFrame.lua:40-49,113,180`）。

|做了|怎么做|
|---|---|
|标题前强调色圆点|标题行左侧的 Questie 图标贴图透明度设 0，在同一位置画 Yibo 圆点（`Media/YiboDot.tga`，强调色）。图标按钮本身保留，点击、拖动、Questie 的淡出（`TrackerFadeTicker.lua:52,102` 改的是按钮透明度）照常|
|区域标题调暗|区域文字被 Questie 包在 `|cFFC0C0C0` 里（`LineBuilder.lua:71,74`），`SetTextColor` 盖不过它，所以改该行文字的透明度（×0.8，`Style.deep.zoneAlpha`）。Questie 从不设行文字透明度，原值存内存，还原写回|
|可交付任务的勾|`quest:IsComplete() == 1` 或（`~= -1` 且 `isComplete`），与 `Sections/QuestSection.lua:267` 同一判断。勾（`Media/YiboCheck.tga`，强调色，等于任务字号）画在标题文字末尾后 3px；行宽本身不变|
|目标进度细条|只给 `Objective.Needed > 0` 且文字里有 `n/m` 的目标行。2px（3px@2560）强调色条 + 白 6% 轨道，贴在文字下方、占 Questie 给目标行留的 1px 行距（`LineBuilder.lua:228`），不挤下一行|
|跟随复用|每次重画遍历整个行池，按行的**当前** mode／数据决定显示；被隐藏或换成别的类型的行把叠加物收起，透明度写回。战斗中不新建子框体（行上可能挂着安全物品按钮），已建的进度条照常更新|

|没做|原因|
|---|---|
|等级数字单独成列、按难度上色、右对齐|Questie 把等级拼在标题文字里并整体上色（`TrackerData.lua:271-288` `GetColoredQuestName`），单独成列要替换它的标题文字或布局|
|目标计数右对齐、目标文字调暗|计数和颜色是 Questie 写在文字里的颜色码（`TrackerData.lua:305`），要拆文字就得替换它的文字和宽度计算|
|“✓ 交付”文字标签|中文“交付”要进本地化且宽度不定，可能压到右侧按钮；只画勾|
|区域标题加大字距、分隔线|FontString 不能调字距；分隔线要占行高，会改 Questie 的布局|
|“任务 34/40”标题改写|标题文字由 `TrackerHeaderFrame.lua:207,209` 每次重写，改写要替换函数|

## Details · 深度皮肤（overlay，0.1.1）

`Adapters/DetailsDeep.lua`，id `details-deep`。**只作用于 `instance.skin == "Yibo"` 的窗口**（先用 `details` skin 适配器切到 Yibo 皮肤）。玩家把窗口换成别的皮肤时叠加物立即撤下，换回 Yibo 时再挂上。

|钩子（只用 hooksecurefunc，挂在 Details 表上）|依据|
|---|---|
|`Details:InstanceRefreshRows(instance)`|`frames/window_main.lua:4181`；改条材质/颜色/透明度都会走它，`ChangeSkin`（`:6863`）和新建行（`CreateNewLine` 结尾，`:3413-3421`）也调。也会以 `Details:InstanceRefreshRows(instance)` 形式调用（self 为 Details），钩子取第二个参数|
|`Details:ChangeSkin(name)`|`frames/window_main.lua:6617`；结尾调 `ChangeIcon`（`:6951`）|
|`Details:ChangeIcon()`|`classes/class_instance.lua:3540`；团队/全部模式把属性图标锚在标题文字左边（`:3616`）|
|`Details:AttributeMenu()`|`frames/window_main.lua:7709`；创建并显示/隐藏标题文字（`:7779-7804`）|

窗口对象以 Details 为元表（`boot.lua:868`，`classes/class_instance.lua:51,2060`），挂在 Details 表上的后置钩子对所有窗口生效。

|做了|怎么做|
|---|---|
|标题前强调色圆点|标题文字前若有属性图标（锚在标题上），图标顶点透明度设 0，圆点画在图标位置；没有图标时画在标题文字左侧 4px。Details 从不写这个图标的顶点色（只写贴图、坐标、大小、去色和框体透明度，`class_instance.lua:3569-3610`），原值存内存、还原写回。标题文字关闭时不画圆点|
|圆角统计条|行填充 `row.textura`（`window_main.lua:3256-3260`）和行底 `row.background`（`:3300-3302`）各加一个 9 宫格圆角矩形遮罩（`Media/YiboMaskRounded.tga`，`SetTextureSliceMargins` 2px＝3px@2560，`CLAMPTOWHITE`）。客户端一张贴图最多 3 个遮罩，填充只挂圆角＋渐变 2 个、行底 1 个；`AddMaskTexture` 用 pcall 保护，满了就保持方角不报错。遮罩在本客户端可用：EllesmereUI 同样做法（`EllesmereUI/EllesmereUI_RoundedCorners.lua:310,480`）|
|职业色渐变 80%→53%|不改颜色：填充上再加一个横向透明度遮罩（`Media/YiboMaskGradient.tga`），颜色仍由 Details 自己写（`SetBarColors`，`classes/class_damage.lua:4014-4034`；`InstanceRefreshRows` 读回再写，`window_main.lua:4345-4350`），所以刷新不会盖掉，也不会和 Details 抢颜色|

|没做|原因|
|---|---|
|对颜色用 `SetGradient`|Details 每次刷新都写 `SetVertexColor`，并在 `InstanceRefreshRows` 读回颜色再写（`:4348-4350`）；用 SetGradient 就得在每次写色后再覆盖一次，读回值还可能不是职业色。遮罩方案不碰颜色|
|圆点跟随标题自动隐藏的淡入淡出|Details 只对标题字体串做动画（`window_main.lua:4987-4992`），跟随要挂它的淡出系统；圆点仍按标题是否显示来显示/隐藏|
|标题“伤害 · 当前战斗 · 1:42”改写|标题文字由 Details 生成（`RefreshTitleBarText`，`:7632`），改写要替换函数|

## overlay 与底板三档（A）

- 两个深度皮肤都不画底板，也不读底板透明度：深色/浅透/无底三档下圆点、勾、进度细条、圆角和渐变都一样显示（离线 Spec 逐档检查 Questie）。
- 切换底板会对已套用的适配器先还原再套用（`Registry:Reapply`），overlay 也在其中：叠加物先撤下再按当前框体重画，不残留。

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

## 实机反馈（2026-12-26 00:20）

- A 三档底板切换正常；Details、EllesmereUI、Questie 套用/还原正常。
- Questie 深度皮肤生效：标题小圆点、可交付任务后的对勾可见。
- Details 深度皮肤套用失败：`Texture:AddMaskTexture(): Texture already has the maximum number of mask textures (3)`。原因：填充上挂了 4 个角遮罩＋1 个渐变遮罩，超过客户端上限 3。已改为单个 9 宫格圆角遮罩（同 EllesmereUI 做法），遮罩调用加保护；离线夹具也按上限 3 模拟。待复测。

## 实机反馈（2026-12-26 00:53）

- Details、Questie（含两项深度皮肤）看起来正常；Details 深度皮肤遮罩报错已消失。
- 浅透/无底只在 Questie 上明显，Details 窗口看不出变化。存档显示 Yibo 窗口 bg_alpha 已是 0.4，说明值写进去了，但画面没刷新或被别的底层盖住，根因未实机确认。处理：套用和切换底板后，再对 Yibo 皮肤窗口直接调用 Details 自己的 SetBackgroundColor / SetBackgroundAlpha / InstanceColor（class_instance.lua:2661,2677；window_main.lua:4730）。待复测；若仍无变化，需要看 Details 窗口里是哪一层在画深色底。
- EllesmereUI 效果仍不明显，队伍框架没变化：原适配器只改了单位框和资源条。已加团队与小队框架的生命条材质（EllesmereUIRaidFrames `healthBarTexture`，小队已单独存值时连同 `party_healthBarTexture`，刷新用 `ns.ReloadFrames`）。EllesmereUI 整体“更明显”的问题属于 C 方向，单独评估。

## 实机反馈（2026-12-26 01:13）

- Details 三档底板已生效。
- 小队框架套用后无变化。查存档：EllesmereUI 早在 0.1.1 就已套用，那次还没有团队/小队框架这一项；新代码只在“未套用 → 套用”时生效，已套用的不会重写，所以 `EllesmereUIRaidFrames.party_healthBarTexture` 仍是 `atrocity`（玩家的小队框架单独存了材质，读的就是这个键）。
- 修：适配器加 `revision`（EllesmereUI = 2）。登录时若已套用的版本低于当前版本，先还原再按新键集重新套用一次，并在聊天框提示“已按新版本重新套用”。以后适配器新增覆盖项都走这个机制。
