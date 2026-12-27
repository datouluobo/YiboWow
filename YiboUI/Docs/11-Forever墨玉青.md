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

### 本次收尾

仅 YiboUI Forever 0.1.5 适配器内的 EUI 专有几何，Core 无对应宿主能力；不增加公共接口或变更语言键。沿用 `YiboUI_Forever.toc`（安装包 `YiboUI.toc`）、16001、CAMELOT 误目标写库保护、Core 就绪/API16 与 localization:1、settings-workbench:2、单次登录和 `YiboUIForeverDB`。加载链与构建引用未变，没有新增运行文件或覆盖残留。Lua 5.1 Spec 验证输出贴图位置、面积、半径 4/8/10 px、地图位和停用还原；Forever ValidateOnly 仅验证构建，均不是客户端渲染证据。未升版、未发布。