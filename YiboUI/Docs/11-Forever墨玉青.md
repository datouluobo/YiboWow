# Forever 第二稿 · 墨玉青

本机 EUI 10.2.5。核对 `EUI_BlizzardSkin_Options`、`EUI_Appearance_Adapters_Skins` 和 `EUI_Bags_Options`，只使用常驻模块，不加载 Options；游戏面板补弧独立挂在 UIParent。`Style.jade` 的三档配色与 `Style.ellesmere` 的圆角独立于聊天底板。原 EUI 项 revision 不变，以下四项单独迁移。

| 独立项 | 存储与生效 |
| --- | --- |
| 游戏面板 | `EllesmereUIDB` 账号共享。Core 的 `BlizzWindowSkinsKilled`、`GetBlizzWindowStyle` 门控；`blizzWindowBackground`、`blizzWindowModernDefault`、`blizzWinBorder*`、`blizzWinAccentBar`、`blizzWinCornerRadius`。默认图集边切 solid；WindowEngine 的 `RefreshStyles/Borders/Looks`。保留旧 Modern 混用及 `blizzWindowLegacyBackgrounds`，不迁移拾取边框。ESC 属此项；共用窗口皮肤的第三方也可能跟随。按各窗口实际 Shell 判定圆角。 |
| 菜单与弹窗 | 账号 `reskinPopupsMenus`，只改 `popupMenuBorder*`，下次显示生效。TooltipSkin 读取 RESKIN 常量绘制底色，无独立底色键。 |
| 鼠标提示 | 账号 `customTooltips`，`tooltipBgColor/Opacity`、`tooltipBorder*`、仅 solid 的 `tooltipRoundedCorners`。`SyncAuraTooltipSkin`，普通提示重新悬停。 |
| 背包与银行 | `profiles[name].addons.EllesmereUIBags`，核对 `_bagsDB.profile`、`enhancedBags`、`PadUIStandDown`；`bagBgColor` 实色覆盖、`bagBgOpacity=95`、暂停背景渐变。Shared 的 `ApplyWindowBackground` 分别刷新背包和银行。图集与叠色两层透明度不等同单层。同步组或覆盖占用时跳过；先还原再建立同步组。 |

按键保存原值和写入值；只回退仍相等的键，nil 还原为缺省。账号项切配置仍共享，背包按原配置还原。主开关关闭后允许还原；模块不可用时保留备份。刷新失败提示重载。Core 工作台按返回高度滚动，行说明按换行实测高度累加。

## 主题色等级

`YiboUIForeverDB.jadeLevel` 独立保存。未选或无效时取浓郁；上表数值为浓郁。三档都保留窗口 8、浮层 6，不改布局。菜单与弹窗仅边线，背包与银行仅底色，提示有底色和边线，游戏面板还含可用的强调条。

| 等级 | 底色 / 不透明度 | 边线 / 不透明度 | 窗口强调条 |
| --- | --- | --- | --- |
| 轻度 light | #111416 / 88% | #77958F / 74% | #879493 |
| 标准 standard | #0D1919 / 92% | #56AC95 / 82% | #719E94 |
| 浓郁 rich（第二稿配色） | #091615 / 95% | #3DD6A3 / 90% | #3DD6A3 |

切档仅对状态为 applied 的四项原位更新，战斗中拒绝切档。旧 revision 1 登录迁移至游戏面板 3、其他项 2：按键名匹配原快照，只更新仍等于上次写入的键；仅在原边色和透明度仍受管、线宽缺省时追加宽度备份。非当前配置、同步/覆盖冲突、停用、待重载等跳过；恢复可写后再点当前档或重新登录，宿主更新须先确认重新套用。未套用项仅在以后套用时读取等级。

底板预设与等级无关。Details 统计条颜色仅调用 `RefreshBarColor`，战斗中合并到最后一次选择，脱战先处理已有套用/还原队列，再检查是否仍已套用。未套用或没有可更新的 Yibo 窗口分别提示，不重套皮肤。

## 四角细线排查（本机 Forever EUI 10.2.5）

截图好友和角色面板的弧线较细。`EUI_BlizzardSkin_WindowEngine.lua:861` 以默认一步交给 `EUI_BlizzardSkin_TooltipSkin.lua` 的 `_resolveConfiguredBorder` / `_applyConfiguredBorder`。`EllesmereUI_PixelPerfect.lua:1520,1564` 中 thin 为 1、normal 为 2，精确宽度仅在步数与材质匹配时生效。`EllesmereUI_RoundedCorners.lua:66` 的 solid 是九切片填充减去内遮罩，非四条线直接拼接；提示另走 `_ttRound` 整像素宽度。1 px 加原 65% 不透明度，在缩放和弧边部分覆盖处可能显得断续，不能凭截图认定遮罩有缺口。

### 直边 1、圆弧 2 物理像素试验（游戏面板 revision 3）

- 三档普通 solid 窗口共用 `thin` 和 `1|1|solid`。从 revision 2 升级时，步数和精确宽度须同时仍受管才一起更新，保留原备份。所有共享该设置的窗口都会得到 1 px 基线。菜单、提示缺少同样的窗口壳状态，仍按 revision 2 普通线宽 2 px 处理。
- 本机两个模块 10.2.5：`WindowEngine` 的 `HandRoundBorder`、`RoundShell` 把实际环、半径和角位写入 `WSkin.FFD`。只读已有记录和 `PP.GetBorders`，不调用分配状态的 GetFFD。仅 `CharacterFrame`、`FriendsFrame`、`SocialUIFrame`、`WorldMapFrame` 尝试补弧。地图 `WindowPacks:7217` 按画布避让，位 1/2/4/8 为左上、右上、左下、右下；最大化或缺少判定跳过。
- 按 `RoundedCorners.Fit` 用短边限制半径，`k=有效缩放/PP.perfect`。外半径 R 为 UI 半径乘 k；已有内孔从 1 px 开始，内孔半径先在 UI 单位取整再乘 k。每个角只填内孔中距外弧圆心至少 R−2 的部分，逐物理像素 4×4 采样，贴图复用。独立 UIParent 层每 50 ms 同步位置、层级和透明度，移动时可能短暂滞后；不接收鼠标。还原立即隐藏并停表，重载释放。
- 战斗、受保护或禁止访问、窗口关闭、手改受管轮廓、非普通环、偏移/置后、宿主版本不符、尺寸不足或 R 不在 (2,32] 时跳过补弧。其他窗口也只有共用基线。实机需确认优先三窗是否触发保护、地图切任务栏/最大化、移动遮挡、三档、不同缩放下四角接缝和直边、切配置、关闭与重登还原；特别检查战斗污染和残影。

### 角色左下角漏底排查（revision 3，未改绘制）

- 用户实机反馈线宽已接近目标，角色左下角外仍有直角暗区。2000×1055 原图左上为原点，(1036,536) RGB 105/93/67，下一行 (1036,537) 为 183/163/136。截图是合成色，不能直接读出来源和透明度。
- 本机 10.2.5 `CharacterSheetForever:1475–1491,3908–3920` 的模型底图 `character-bg.png` 贴齐左、下边，随 PaperDollFrame 显隐。`WindowEngine:891–902,937–944` 把它记在 `FFD[d.atlasBorderFrame].windowLeftPaneBg`，不等于加入 `ShellLayers:319`。专业书 `WindowPacks:2186` 用普通壳。按截图估算模型区 388×447 px，`CoverFit` 左下 UV 约 (0,0.940)，本机素材 (0,968) RGBA 8/3/1/123，与暗区相符，尚未证实实机遮罩与叠层。宿主 `ShellRoundLayers` 会重写额外层并重跑现有遮罩，超出边界；独立补弧不能擦除下层。
- 使用本次源码重载，脱战同时打开角色的装备页和专业书，静止后执行 `/run YiboUI:ProbeCorners()`，回传聊天输出。再切到隐藏模型的页签复测，比较暗区是否随 `model` 消失。只读已有 FFD，不遍历框体、不定时采集。`BL` 从屏幕左下起算，`dBL` 相对壳左下，均为物理 px；`k` 为 px/UI 单位，`rUI` 为宿主半径键，`bits` 的 4 位是左下。`a` 为父层有效 alpha × 纹理 alpha，不含图片像素；`uv` 为纹理左下采样点。`model` 偏移近零、`masks=0 list=0` 且换页同步消失支持模型漏底；`?` 不等于零。`arc` 为实际补弧层位置，静止时偏移应接近零。`restricted` 跳过保护对象，`unreadable` 表示读取失败。
- Lua 5.1 Spec 370 项通过：实际输出中完全位于外圆之外的补弧格为 0（4/8/10 px 静态几何，不含客户端采样与拖动），模拟读出模型 0 遮罩、专业底板 2 遮罩和补弧偏移 (+1,−1)，覆盖战斗与保护跳过。Forever ValidateOnly 通过。实机诊断、漏层归属及外侧透明均待验。诊断沿用 YiboUI 命名空间与 Print，字段为开发调试数据，未加命令或设置。

### 角色模型底图裁切（revision 3，运行时）

- 修复前实机：左下 `model dBL=0,0 uv=0,.941 a=1 masks=0 list=0`，公共 bg/overlay/modern 均 `masks=1 list=1`，声望页暗角消失。用户授权仅给遗漏的装饰底图加可撤销关联。`k=1.251 rUI=8 bits=15`，按 1 px 边计算外半径 10.008 px，`RoundedCorners.Fit` 内半径取整为 7 UI。离线读取本机 `rounded-7.tga`（15×15），左下 7×7 内 6 个 texel 完全透明，对角前四点 alpha 0/0/255/255；`character-bg.png` (0,969) alpha 122，按上述覆盖率相乘为 0/0/122/122。仅验证素材，不等于屏幕像素或 GPU 插值。
- 在已套用且轮廓归属有效的 10.2.5 角色壳，验证模型来源、父级、素材、圆角和公共层登记，直接给零遮罩模型关联 bg 与 overlay 共有的唯一壳遮罩。沿用宿主实际内缩、九切片和锚点，不写遮罩、框体或列表，不复制素材。沿用 50 ms 刷新；换页、关闭、换遮罩、还原只解除自己的关联，EUI 接管同一关联则保留。战斗或保护期间不写，已有裁切可保留至安全时再处理；重载重新识别。已有其它遮罩不叠加。
- 右栏 `SidebarPanel` 为贴右下的黑色 0.2 背景，未取得实机遮罩证据；仅在 `PaperDollSidebarTabs` 的 TOP 锚点可读且指向纹理时输出 `sidebar dBR`（右下物理偏移），不改右栏。`CharacterSheetForever` 调用 `SetWindowBorderDetails(..., true)`，`WindowEngine:859` 对 solid 强制 alpha 1，`TooltipSkin:104` 覆盖配置 0.90，足以触发补弧色差保护；尚未确认实机第一处退出点。保留 1 px 直边、2 px 目标弧和半径；裁切不依赖补弧绘制成功。
- 复测：脱战 `/reload` 打开角色装备页，静止后 `/run YiboUI:ProbeCorners()`，预期 `model masks=1 list=0`、`clip=on`，左下外侧透出世界；回传 `arc=off:` 原因（如 `alpha:1.00/0.90`、`width`、`ring`）和右栏行。切声望再返回、关开、缩放、进出战斗后不重复。还原窗口适配后若模型仍显示且宿主未接管，应恢复 0，重新套用再验。实机新绘制及污染待验。
- Lua 5.1 Spec 390 项通过，含共享对象身份、换页和关闭、缩放换遮罩、保护与战斗、宿主接管、三遮罩、还原重套、强制不透明与右栏只读模拟；Forever ValidateOnly 通过。公共台账有并行修改，证据暂记此处。

### 30bf2dd 实机失败与双侧裁切复测（取代上一轮预期）

- 装备页截图：`clip=art`，model dBL 与 sidebar dBR 都为 0,0，二者均 `masks=0 list=0`；bg、overlay、modern 均 1/1。旧实现已通过公共遮罩检查，却在要求完整 PNG 路径时退出，根本未挂左侧遮罩。`arc=off:alpha:1.00/0.90` 确认补弧保护生效，保持原样。
- 本机 `CharacterSheetForever` 用 `Interface\AddOns\EllesmereUIBlizzardSkin\Media\character-bg.png`，文件存在。宿主 `RoundedCorners.ArtOf` 分开读文件 ID 和路径。用数字 GetTexture、空 GetTextureFilePath 样本回放 30bf2dd 复现 `clip=art`；截图未记录实际返回形式，不能断言是数字还是路径差异。现仅按需打印 `texture`、`path` 类型与末段。
- 左侧仅取 atlas 宿主 FFD 的 `windowLeftPaneBg`，父框直属角色壳；右侧仅取 `PaperDollSidebarTabs` 的 TOP → TOP (0,4) 锚定对象，父框直属 `RightPaneHost`。两者必须为可见 BACKGROUND 纹理、铺满各自父框、同缩放贴壳底及对应外侧、未登记且无其它遮罩。独立借用同一公共遮罩，分别撤销。未改布局、遮罩本身、登记表或第三方文件。
- Lua 5.1 Spec 395 项通过（数字、无扩展名、错误锚点/图层/几何、双侧切页、换罩、关闭、还原重套及保护）；Forever ValidateOnly 通过。重读本机 rounded-7.tga 左右下向内四个对角 texel，alpha 均为 0/0/255/255；对应左底样点 122、右底 0.2×255=51，按遮罩相乘外角为 0、内侧分别保留 122 和 51。仅素材与模拟，不代表客户端实际合成。
- 脱战 `/reload`，打开装备页并展开右栏，执行 `/run YiboUI:ProbeCorners()`，预期 `clip=on sidebarClip=on`，model、sidebar 各 `masks=1 list=0`，两下角外透、内部底图正常。切声望返回、关开、缩放和脱战后复查；还原且未被宿主接管时应各为 0。若异常回传全行及两角截图。

### 754289a 角色装备面板双侧裁切｜局部实机通过

- 2026-12-27 17:02（UTC+8），用户反馈“这次显示对了”。实机截图显示，右栏展开时，角色装备面板左右下角的直角残影均已消失。
- 探针：`clip=on sidebarClip=on`，model、sidebar 各 `masks=1 list=0`，`texture=number:-3723 path=number:-3723`。`arc=off:alpha:1.00/0.90`，补弧未启用，不在本次验收范围内。
- 切页、关开、缩放、脱战、还原及污染检查仍待实测；本次不判定整版通过。

### 本次收尾

仅 YiboUI Forever 0.1.5 适配器内的 EUI 专有几何，Core 无对应宿主能力；不增加公共接口或变更语言键。沿用 `YiboUI_Forever.toc`（安装包 `YiboUI.toc`）、16001、CAMELOT 误目标写库保护、Core 就绪/API16 与 localization:1、settings-workbench:2、单次登录和 `YiboUIForeverDB`。加载链与构建引用未变，没有新增运行文件或覆盖残留。Lua 5.1 Spec 验证输出贴图位置、面积、半径 4/8/10 px、地图位和停用还原；Forever ValidateOnly 仅验证构建，均不是客户端渲染证据。未升版、未发布。