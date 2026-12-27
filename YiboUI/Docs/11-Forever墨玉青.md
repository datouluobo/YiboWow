# Forever 第二稿 · 墨玉青

本机 EUI 10.2.5。核对 `EUI_BlizzardSkin_Options`、`EUI_Appearance_Adapters_Skins` 和 `EUI_Bags_Options`，只使用常驻模块，不加载 Options、不挂框体。`Style.ellesmere` 的 #091615 / 95%、青绿边线、窗口 8 / 浮层 6 独立于聊天底板。沿用原 EUI 项和 revision，已有套用不扩权。

| 独立项 | 存储与生效 |
| --- | --- |
| 游戏面板 | `EllesmereUIDB` 账号共享。Core 的 `BlizzWindowSkinsKilled`、`GetBlizzWindowStyle` 门控；`blizzWindowBackground`、`blizzWindowModernDefault`、`blizzWinBorder*`、`blizzWinAccentBar`、`blizzWinCornerRadius`。默认图集边切 solid；WindowEngine 的 `RefreshStyles/Borders/Looks`。保留旧 Modern 混用及 `blizzWindowLegacyBackgrounds`，不迁移拾取边框。ESC 属此项；共用窗口皮肤的第三方也可能跟随。角色等部分窗口固定方角。 |
| 菜单与弹窗 | 账号 `reskinPopupsMenus`，只改 `popupMenuBorder*`，下次显示生效。TooltipSkin 读取 RESKIN 常量绘制底色，无独立底色键。 |
| 鼠标提示 | 账号 `customTooltips`，`tooltipBgColor/Opacity`、`tooltipBorder*`、仅 solid 的 `tooltipRoundedCorners`。`SyncAuraTooltipSkin`，普通提示重新悬停。 |
| 背包与银行 | `profiles[name].addons.EllesmereUIBags`，核对 `_bagsDB.profile`、`enhancedBags`、`PadUIStandDown`；`bagBgColor` 实色覆盖、`bagBgOpacity=95`、暂停背景渐变。Shared 的 `ApplyWindowBackground` 分别刷新背包和银行。图集与叠色两层透明度不等同单层。同步组或覆盖占用时跳过；先还原再建立同步组。 |

按键保存原值和写入值；只回退仍相等的键，nil 还原为缺省。账号项切配置仍共享，背包按原配置还原。主开关关闭后允许还原；模块不可用时保留备份。刷新失败提示重载。Core 工作台按返回高度滚动，行说明按换行实测高度累加。

后续等级建议：一级仅配色，二级加入圆角和强调条，三级仅在有独立可撤销接口时扩展细节。本稿固定第二稿令牌，不新增控件。

验证：Lua 5.1 Spec、Forever ValidateOnly；未改入口、存档、依赖及版本。实机待验：中英文滚动到底、各项分别开关、品质色与旧背景例外、切配置、重载及退出再登录后还原。