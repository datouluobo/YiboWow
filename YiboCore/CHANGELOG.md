# YiboCore 更新日志

## Forever 0.21.0 — 2027-01-01

- 账号主窗统一导航分组、主次页签和表格层级；设置与浮层统一输入焦点和选中态配色。公开 API 保持 16。

## 0.20.0（无限服）· API16 — 2026-12-30 · DEV-020

- 角色档案「休息」扩展为「状态」，并列显示休息、帐篷减益及三类增益。补查帐篷有害光环，增益离线冻结。新增被动记录的在线时间列。见[字段参考](Docs/三端角色档案字段参考.md)。

## 1.29.0（MoP）/ 0.19.0（无限服）· API16 — 2026-12-29（候选）

- 双端悬浮框 Alt 工具栏移入首行；配合 Builds 的角色属性模板，调整描边列宽。

- 手动新建、复制、一键模板和动态框默认居中，旧位置保留。一键读数模板默认紧凑、战斗常亮；混合范围保留身份，尊重全局及单框设置。

- 悬浮框 · 内容支持读数来源提供的一键模板。创建前校验整组项目，自动启用并选中独立框，重复使用保留编辑。

## 1.28.1（MoP）/ 0.18.1（无限服）/ 0.15.1（正式服）· API16 — 2026-12-26

- 内容与 1.28.0／0.18.0／0.15.0 相同。Wago 上已有同号的 12-19／20 旧候选包（不含 12-26 的入口改动与 YiboUI 登记），重复版本保护拦下了上传；升补丁号两平台重发，让版本号和内容一致。

## 1.28.0（MoP）/ 0.18.0（无限服）/ 0.15.0（正式服）· API16 — 已发布（2026-12-26，CurseForge）

1.27.0／0.17.0／0.14.0 已于 2026-12-19 发布（CurseForge、Wago），此后的改动记在这里。

- 悬浮动态框（如行动中心中枢）的行更好读：「为 某某」里的角色名按职业着色，NPC 名、地点名以强调色显示（以前这类行在无限服全是白字）。
- 修复无限服上收缩图标的右键菜单点了没反应（2026-12-19 实机反馈）：菜单判断「点在菜单外」时用了旧的全局函数 MouseIsOver，无限服没有它（或调用即报错），于是在菜单里按下鼠标也被当成点在外面，菜单在按下时就关闭，松开时的点击不再执行。现改用框体自身的 IsMouseOver，并把「点外面关闭」推迟一帧判断，点菜单项总能执行；行动中心中枢行的右键菜单同样修复。
- 右键菜单改为一整块面板：每项一行（24 像素高、16 号字、左对齐），悬停整行浅色高亮并在左侧显示强调色竖条，不可用项变灰，「展开」与设置类选项之间有分隔线；不再是一排带边框的按钮。
- 展开的悬浮框悬停即显示「编辑摆放」和「收缩」两个小按钮：位于框顶角外侧、朝屏幕中央的一边，不遮挡内容；鼠标移到按钮上不会消失，离开框和按钮约 0.3 秒后隐藏，提示中写明用途。只对可点击的动态框（如行动中心中枢，未开鼠标穿透）悬停显示；鼠标穿透的框（含所有项目框）仍按住 Alt 显示。战斗中不显示「编辑摆放」，编辑摆放时都不显示。取代原先 Alt 时框内右上角的两个小图标。
- 无限服目录登记 Yibo UI（统一外观，`Forever/Metadata.lua`、`Data/AddonCatalog.lua`，optional-core，仅 Forever）：「关于」页和帮助页列出它，它的设置入口可加到小地图／图标栏（`Core.Addons:IsSupported("YiboUI")` 之前为假，设置入口注册被拒）。不改公共接口。
- 设置类入口也能放小地图（2026-12-26 用户截图：自动开包、坐骑图鉴、Yibo UI 在「页面与入口」缺小地图／Broker 勾选）：新增 `settings-entry:5`，`RegisterSettingsEntry` 可选声明 `supportsMinimap = true`。Core 认领 `minimap-frame`（`YiboCoreMinimapEntry_<id>`），「页面与入口」显示小地图勾选（默认关），勾选后用设置页图标创建按钮，悬停显示主题提示、左键执行入口动作、右键打开设置。未声明的入口仍拒绝小地图。API16 不变。见 `Docs/API-v13-入口三通道与内置条.md`；`_NonRelease/Tests/SettingsEntryMinimapSpec.lua`。
- 开发者：`floating-display:2`，FeedRow 新增可选 `forWhom`（受益角色 ID）与 `emphasis`（文字中要强调的一段），见 `Docs/API-v16-悬浮显示与统一项目菜单.md` §1.0。

English: Floating feed rows (such as the Action Hub) now show "for <character>" names in class colour and highlight NPC or place names. Fixed the collapsed icon's right-click menu doing nothing on Forever (the outside-click check used the missing global MouseIsOver, so every press closed the menu before the click); the Action Hub row menu had the same fix. Menus are now one panel of 24 px rows with hover highlight and a separator. Hovering an interactive expanded frame shows Edit layout and Collapse buttons beside its top corner (click-through frames: hold Alt). Developers: `floating-display:2` adds optional FeedRow `forWhom` and `emphasis`.

## 1.27.0（MoP）/ 0.17.0（无限服）/ 0.14.0（正式服）· API16 — 已发布（2026-12-19）

- 新增 NPC 位置记录：打开商人、训练师、银行、飞行管理员或与 NPC 对话时，记下该 NPC 所在的地图和位置，账号内共享，供以后的行动中心等功能查询。同一 NPC 在不同地点出现时最多保留 5 处。
- 为悬浮显示预留账号设置存储，暂无界面变化。
- 新增玩家更新说明：插件更新后，账号第一次登录时弹出一个小窗，汇总各 Yibo 插件从上次看过的版本到当前版本的说明（每插件最多 5 个版本，战斗中延后到脱战）；全新安装和新装的插件不弹窗。侧栏「帮助与信息」新增「更新说明」页面可随时回看。说明数据由各插件安装包自带，已看过的版本按账号记在 Core 存档中（不升级存档结构）。见 [玩家更新说明规范](../Docs/玩家更新说明规范.md)。
- 项目操作菜单：中键、Ctrl＋左键或右上角按钮（由 ＋ 改为 ...）现在弹出项目操作菜单，可在其中「加入行动中心…」或「固定到屏幕」，已加入的项目显示「在行动中心查看」。手势不再「再按一次取消」，移除目标请在行动中心操作。原有设置保持不变。
- 开发者：`business-item-actions:5`，Bind 新增可选 `payloads`（如 `pin`），可用性按操作判断，v1～v4 调用兼容。见 [API-v16-悬浮显示与统一项目菜单](Docs/API-v16-悬浮显示与统一项目菜单.md)。
- 开发者：API16 提供 `npc-locations:1` 和 Core 服务 `npc.locations` v1（`Get`／`FindOnMap`／`GetRevision`），存档 schema 13。见 [API-v16-NPC位置服务](Docs/API-v16-NPC位置服务.md)。
- 悬浮显示（MoP 实测后修正，2026-12-18）：
  - 行动中心等插件提供的动态框在没有内容时也会显示：收缩时显示图标，展开时显示标题和「暂无可做的事」。此前 0 行的动态框展开后整框隐藏。屏幕左右两侧的动态框默认离边缘更远，不再被竖排动作条挡住。
  - 编辑摆放新增框间磁吸（边缘和中线，8 像素，Shift 关闭）、把项目拖进另一个框、拖到框外新建「新悬浮框 N」、把整个框拖到另一个框上停留 0.3 秒合并。都可撤销；被拖空的框在点「完成」时删除。动态框不参与合并、不接收项目。
  - 「指定角色」和「跟随当前角色」现在能区分：指定角色的项目总是显示角色名，跟随当前显示「当前」，账号显示「账号」；角色名设为「从不」时保留一个小色块。按住 Alt 的明细和设置中的项目列表也写明范围。
  - 更快进入编辑摆放：按住 Alt 时框右上角的锁按钮、收缩图标的右键菜单（展开／编辑摆放／设置）、命令 `/yco float edit`。
  - 设置中的「添加项目」改为每个数据来源一个页签，页签内按分组列出项目，可搜索、按角色筛选，每行选择范围（指定角色／跟随当前／账号）后直接添加。
  - 按住 Alt 可以直接拖动悬浮框（含行动中心中枢等动态框和收缩后的小图标）移动，不必进入编辑摆放；松手时同样贴屏幕边缘和其他框（按住 Shift 不贴），位置立即保存。拖动中松开 Alt 即放下；战斗中不能拖动。不移动的点击照旧（点行、点图标展开）。
  - 收缩图标尺寸可在 16–64 像素之间调整（原 20–32），设置中改为滑条，拖动时实时预览；角标和提示点随图标一起缩放。
  - 开发者：新增 `Core.FloatingFrames:SetAppearance(frameID, key, value)` 与 `GetAppearance(frameID, key)`，供业务插件调整自己框的外观，见 API 文档 §1.1。
  - 设置「悬浮显示」拆为两页：「悬浮框 · 内容」管理框和项目，「悬浮框 · 外观」专门调外观。外观页先选「全局默认」或某个框（含行动中心），全部外观和显示条件直接列出，分为文字与背景、布局、收缩与图标、显示条件，不再藏在「使用全局默认」后面。沿用全局默认的项变灰显示默认值，可直接修改；改过的项旁有「重置」。内容页每个框有「外观设置…」直达外观页，收缩图标的右键菜单新增「外观…」。
  - 收缩图标可以自定义：在「收缩与图标」中预览当前图标（按所选大小），从图标列表选择或输入图标 ID，也可改回自动；尺寸滑条拖动时屏幕上的图标和预览同时变化，并可一键在游戏中收缩／展开该框查看效果。
  - 行动中心等动态框收缩后默认显示插件自己的图标（如行动中心图标），不再随第一行内容变化；插件图标完整显示，不再被裁边。
  - 开发者：`floating-settings:1`，`Core.FloatingSettings:BuildAppearanceEditor(parent, frameID, options)` 让业务设置复用同一组外观控件，`OpenAppearance(frameID)`／`FF:OpenAppearanceSettings(frameID)` 深链到外观页，`FF:ResolveCollapsedIcon(frameID, automatic)` 返回收缩图标；`SetAppearance(frameID, "collapseIcon", false)` 表示明确使用自动图标。见 API 文档 §1.3。
  - 收缩图标的悬停提示重新排版：去掉标题行；按「此处／当前角色／其他角色」分组，分组名用小号灰字；其他角色的名字放在行首，按职业着色，数量高亮；需注意的行带与展开框相同的标记；数值和倒计时右对齐；最多 8 行，其余显示「还有 N 项」；三行操作说明合成一行小号灰字（「左键展开 · 右键菜单 · Alt+拖动移动」），战斗中不显示拖动说明。
  - 展开的动态框中，其他角色的名字同样按职业着色并放在行首（此前为灰色），分组名改小、改灰，分组之间留出间距。
  - 修复悬浮框文字发虚：正文从 12 号改为与账号窗口相同的 16 号，字号一律取整；行、内边距和框的屏幕位置对齐到物理像素（此前按 UI 缩放后行位置落在半像素上，文字被重新采样）；默认描边改为「无」（保留阴影），小号中文不再糊边。已保存的位置和外观不变；手动设过描边的框保持原样。

English: Core now remembers where NPCs stand when you open a merchant, trainer, bank, flight master or gossip window, shared account-wide for upcoming features such as the Action Center (up to 5 locations per NPC). Storage for floating displays is reserved with no visible change yet. After addon updates, the first login on an account shows a small window with the release notes of each Yibo addon since the version you last saw (up to 5 versions per addon, deferred until combat ends); fresh installs and newly added addons stay silent, and Help & Information › Release Notes shows them any time. Item gestures (middle-click, Ctrl-click, or the top-right "..." button) now open an item actions menu offering Add to Action Center and Pin to screen; gestures no longer remove targets. Developers: `business-item-actions:5` adds optional `payloads` and per-operation availability. API16 adds `npc-locations:1` and the Core service `npc.locations` v1; saved data moves to schema 13. Floating displays: feed frames (such as the Action Center hub) now stay visible with no rows ("Nothing to do right now") and side-anchored feeds start clear of vertical action bars; layout editing adds frame-to-frame snapping, dragging items between frames or out into a new frame, and merging whole frames, all undoable; item rows always show whether they follow the current character, are pinned to a character, or are account-wide; Alt lock button, the collapsed icon's right-click menu and `/yco float edit` open layout editing; Add items in settings now has one tab per data source with a per-row scope choice. Hold Alt and drag any floating frame (feed frames and collapsed icons included) to move it without entering layout editing; it snaps like layout editing (Shift skips), saves at once, drops when Alt is released and is disabled in combat; plain clicks keep working. The collapsed icon size now ranges 16-64 px on a live-preview slider, with the badge scaling along. Developers: `FloatingFrames:SetAppearance(frameID, key, value)` / `GetAppearance(frameID, key)`. Floating display settings are now two pages: Floating · Content (frames and items) and Floating · Appearance, where you pick Global defaults or a frame (including the Action Center) and every appearance and display-condition control is shown directly; settings that follow the global default are dimmed but editable, changed ones get a Reset button. Each frame links to its appearance, and the collapsed icon's right-click menu adds Appearance.... The collapsed icon can be chosen from the icon list or by ID, with a live preview at the chosen size; feed frames such as the Action Center default to their addon's own icon, drawn uncropped. Developers: `floating-settings:1` (`Core.FloatingSettings:BuildAppearanceEditor`, `OpenAppearance`, `FF:OpenAppearanceSettings`, `FF:ResolveCollapsedIcon`). The collapsed icon tooltip is regrouped: no title line, small muted section headers, other characters' names first in class colour with counts highlighted, attention markers, right-aligned values, at most 8 rows plus "N more", and one small footer line (the drag hint is dropped in combat). Expanded feed rows class-colour other characters too. Fixed blurry floating text: body text is now 16 (Theme body, was 12) at whole-number sizes, rows and frame positions snap to physical pixels, and the default outline is None (shadow kept).

## 0.16.7（无限服）· API15 — 2026-12-17

- 补登坐骑图鉴的无限服目标可用性，修复其设置入口无法注册、坐骑提示不启动的问题。

## 1.26.6（MoP）/ 0.16.6（无限服）/ 0.13.8（正式服）· API15 — 2026-12-16

- 在「设置 › 字段与悬停」拖动字段名左侧的手柄可调整顺序。把手在鼠标移入时高亮，拖动时以青绿色显示。松手后立即应用并保存，主表和悬停按同一顺序显示各自的字段。可在「全部」跨组拖动，也可在组内调整。恢复默认时一并恢复字段顺序。

## 0.13.7（正式服）· API15 — 2026-12-15

- 正式服清单补充 12.1.7 和 12.2.0 的 Interface 声明，保留已有 12.1.5 声明。

## 1.26.5（MoP）/ 0.16.5（无限服）/ 0.13.6（正式服）· API15 — 2026-12-15

- 正式服角色档案补上装等。三端默认显示角色当前穿戴装备的原生平均装等，旧记录登录后补采。
- 统一主专业 1／2 的列名和悬停信息。正式服补专业与地点，MoP 和正式服可选当前专精，并分别增加挑战模式和 M+ 评分摘要。
- MoP 和正式服新增「PvP 评级」，默认显示本赛季 3v3 个人评分。可在字段设置切换玩法，悬停可查看各组别。离线角色沿用同赛季最后一次采集的评分。
- 无限服新增「军衔」，显示本赛季军衔等级和称号，悬停可查看下一级晋升进度。离线角色沿用同赛季最后一次采集的军衔。
- 无限服角色档案的帐篷减益按实测在离线期间继续倒计时，到期后不再显示图标。

English: The character archive defaults to equipped average item level on all three clients. Retail gains profession and location snapshots. MoP and Retail gain optional active specialization and dungeon progress columns, plus current-season PvP ratings with a selectable bracket. Forever gains seasonal PvP rank, title, and progress toward the next rank. The camp tent cooldown continues counting down offline, and its icon is hidden after expiry.

## 1.26.4（MoP）· API15 — 2026-12-12

- 提供 `charts:1` 公共图表能力，包括统一图表配色和六种图表控件。

English: Adds the shared `charts:1` capability, including chart colors and six chart widgets.

## 0.16.4（无限服）· API15 — 2026-12-12

- 提供 `charts:1` 公共图表能力，供幻化助手的总览和角色页使用。
- 幻化助手注册后显示在账号窗口的「收藏与图鉴」组。

English: Adds the shared `charts:1` capability and lists YiboTransmog under Collections when it registers its page.

## 1.26.2（MoP）/ 0.16.2（无限服）/ 0.13.4（正式服）· API15 — 2026-12-10

- 账号主窗口按页面用途归组，业务页在组内按插件技术名排序，空组自动隐藏。侧栏展开和收起使用相同顺序。
- 阵容规划注册到「账号与角色」组，页面由 YiboRoster 注册后显示。

English: The account sidebar groups pages by purpose, sorts business pages within each group by addon name, and hides empty groups. Expanded and collapsed navigation use the same order. YiboRoster appears under Account & Characters when it registers its page.

## 1.26.1（MoP）/ 0.16.1（无限服）/ 0.13.3（正式服）· API15 — 2026-12-09

- 精简中英文的账号窗口、入口、快捷操作与排序说明，并修正系统排序设置的导航路径。
- 角色档案的离线帐篷提示显示记录时的剩余时间。

English: Shortened the bilingual help for the account window, launcher, shortcuts, and sorting. Corrected the navigation path to system sorting settings. The offline camp tent tooltip shows the remaining time from the last recorded snapshot.

## 1.26.0（MoP）/ 0.16.0（无限服）· API15 — 2026-12-08

- 角色档案新增可选的「骑术」列。MoP 显示档位简称，悬停显示全名和数值；无限服显示技能等级。读数按角色保存，满档后直接沿用存档。
- MoP 新增可选的「飞行许可」列，使用原生图标分别展示寒冷天气飞行、飞行大师执照、四风的智慧和云端翔龙骑术。修正 MoP 种族头像的图集名称。
- 金币列按当前视图压缩。只要有非零余额不足 1 金，各角色就显示完整金额；所有非零余额至少 1 金时只显示金币。

English: The optional Riding column shows abbreviated tiers in MoP and skill values in Forever. MoP also gets an optional Flight Permits column with individual game icons and corrected race portraits. The gold column displays the full balance whenever a visible character has a nonzero balance under one gold, and shows gold only when every positive balance is at least one gold.

## 1.25.1（MoP）/ 0.15.2（无限服）/ 0.13.2（正式服）· API15 — 2026-12-08

- 角色档案显示种族与职业图标，调整数字颜色、间距和列宽；等级小数反映经验进度，满级显示整数，装等大于 50 保留一位小数。
- 双倍经验百分比保留一位小数。无限服天赋等级暂不可读时保留本次会话读数；未知等级按基础速度估算并在提示中说明。

English: Character Archive adds race and class icons and improves its numeric layout. Levels show experience progress, capped levels remain integers, and item levels above 50 show one decimal. Rested XP percentages show one decimal; Forever retains the session's talent rank when temporarily unavailable and labels base-rate estimates when the rank is unknown.

## 0.15.1（无限服）· API15 — 2026-12-07

- 修复角色档案紧凑预览里的帐篷减益提示。带绿色减益的角色可在「休息」整格查看剩余时间。

English: The compact Character Archive preview now shows the camp tent cooldown when hovering over the Rest cell of a character with the debuff.

## 1.25.0（MoP）· API15 — 2026-12-07

- 修复升级后角色档案的等级与双倍经验同步，并将双倍经验与休息状态分列。
- 主表与悬停预览按内容测宽，地点显示地图与子区域，金币以原生图标按面额对齐。角色档案与字段设置共用列序。

English: Character Archive updates level and rested experience together after leveling up. Rested XP and resting status have separate columns, locations include subzones, and the main table and hover preview size their columns to the content and align coin denominations across rows.

## 0.15.0（无限服）· API15 — 2026-12-07

- 修复升级后角色档案等级与双倍经验不同步，并在读取旧快照时校正滞后的档案等级。
- 双倍经验与休息状态分列。休息格有帐篷减益时悬停显示剩余时间，在线使用游戏减益计时，离线显示下线前记录。
- 角色档案和字段设置采用同一列序。主表与悬停预览按内容测宽，地点显示地图与子区域，金币使用原生硬币图标并按面额对齐。

English: Character Archive synchronizes level and rested experience after leveling up. Rested XP and resting status have separate columns, with the camp tent timer shown on the Rest cell. Columns are sized to their contents, locations include subzones, and coin denominations align across rows.

## 1.24.1（MoP）/ 0.14.1（无限服）/ 0.13.1（正式服）· API15 — 2026-12-07

- 角色矩阵支持按短名和本列内容测宽，分页可定位当前角色。
- 角色档案调整双倍经验指标和休息图标，无限服额外显示帐篷减益及剩余时间。

## 1.24.0（MoP）/ 0.14.0（无限服）/ 0.13.0（正式服）· API15 — 2026-12-06（实机待验）

- 汇总各端的角色档案与设置布局改进。无限服另含离线双倍经验估算、原生好友关系及 EllesmereUI 好友列表适配。
- 继续使用 API15，三端存档格式为 schema 12。

English: This minor release bundles archive and settings layout updates across all three clients. Forever also adds offline rested XP estimates, native friend relationships, and EllesmereUI friends-list support. API 15 and schema 12 remain in use.

## 0.13.4（无限服）· API15 — 2026-12-05（待实机对照）

- 角色档案的双倍经验统一显示为百分比，提示保留「当前估算」文字。重登读取游戏实值，双倍经验变化和下线时更新记录，下一段离线从最新记录与下线时间开始估算。

English: Character Archive shows rested XP as a plain percentage and labels estimates in the tooltip. Logging in reads the actual XP. XP changes and logout refresh the recorded amount used for the next offline estimate.

## 0.13.3（无限服）· API15 — 2026-12-05（待实机）

- 角色档案按下线时已记录的双倍经验、休息状态、离线时间及「精神抖擞」等级显示 `≈N%`。提示同时列出上次记录和当前估算。当前角色继续显示实际值。
- `rested-xp:2` 提供只读的 `EstimateOffline`，保留 `rested-xp:1` 的记录值接口。

English: Character Archive estimates offline rested XP and marks it with `≈`. The tooltip shows both the recorded and estimated amounts. The current character still shows its actual rested XP. `rested-xp:2` adds the read-only `EstimateOffline` method.

## 0.13.2（无限服）· API15 — 2026-12-05（待实机）

- `friend-presence:2` 提供原生好友关系、直接添加角色的默认密语目标和本角色规则集。原生好友列表和 EllesmereUI 环境使用同一数据源。

## 0.13.1（无限服）· API15 — 2026-12-05（未发布）

- EllesmereUI 10.0.7 的自建好友列表现在也能显示「无限 - 规则集 - 阵营」。标签显示在原有地点和备注前，继续由 Core 常规设置的「显示好友当前所在信息」控制。

English: EllesmereUI 10.0.7's Custom Friends List now shows Forever, ruleset and faction before the original location and note. The existing Core setting controls both lists.

## 1.23.0（MoP）/ 0.13.0（无限服）/ 0.12.0（正式服）· API15 — 2026-12-05（未发布）

- **角色档案：金币和双倍经验不再标「上次」或「~」。** 离线角色的数值本来就是上次登录时记下的，单元格直接显示 `3金`、`42%`。记录时间仍在双倍经验的悬停提示里。`0%`（有数据，双倍为 0）和空白（从未记录、满级或关闭经验）仍然区分。
- **角色档案：没满级的角色下线在旅店或城市时，双倍经验前显示休息图标（Zzz）。** 用的是人物头像上那个休息图标，三个客户端都自带。当前角色按实时休息状态显示，离开旅店立即消失；离线角色按最后一次记录。满级、关闭经验或从未记录的角色不显示。图标放在双倍经验格，因为它说明的就是「正在积累双倍」，和百分比一起读最直观；地点格较窄，放图标会挤掉地名。
- **设置 › 字段与悬停：字段清单改为自动多列。** 每格是「字段名｜主表｜悬停」，列数按实际宽度和最长字段名测量得出（中英文分别测量），窗口越宽列越多，窄窗口回到单列，不会出现横向滚动或裁切。按组查看全部时保留组标题，每组从上往下、再从左往右排。主表关闭时悬停置灰、仅悬停字段、全选／全不选／恢复默认的行为不变。
- **设置 › 页面与入口：页面多时自动分成并排的几块**，每块有自己的表头，不再一长列配一大片空白；窄窗口仍是一张表。
- **设置 › 常规、窗口：分区按宽度并排。** 常规里「语言」和「悬停」并排，「集成」和「添加到行动中心」并排；窗口里「窗口尺寸」和「重置」并排。宽度不足时自动上下排列。
- **设置 › 常规：好友信息被其他插件遮住时会提示。** 无限服上 EllesmereUI 10.0.7 的「自定义好友列表」会把暴雪好友列表设为透明，并在上面画自己的行，所以 Core 写在暴雪好友卡片上的「无限 - 普通 - 联盟」看不到。开关仍保持你的选择；被遮住时开关下方会说明原因，以及关掉那个列表即可恢复显示。好友信息的读取本身没有变化，与自己服务器名为空无关。
- API15、存档 schema 12 不变。

English: Character Archive no longer adds "Last" to rested XP or "~" to gold for offline characters; values are always the last recorded ones, and the tooltip still shows the recording time. 0% (captured, no rested XP) stays distinct from blank (never captured, max level, XP off). Characters below max level that were resting (inn or city) show the player-frame "Zzz" rest icon before their rested XP; the current character uses the live resting state. Fields & hover now flows its checklist ("field | Table | Hover") into as many columns as the measured width and longest name allow (zh/en), with group headings, and no horizontal overflow. Pages & entries splits a long table into side-by-side blocks when wide. General and Window place their sections side by side when they fit. General now explains when another addon (EllesmereUI's Custom Friends List on Forever) covers Blizzard's friends list, which is why the friend presence label was not visible. API 15 and schema 12 are unchanged.

## 0.12.2（无限服）· API15 — 2026-12-05（未发布）

- 中文显示名统一为「多角色总管」。
- 「关于」页加入传承助手的 CurseForge 链接，NPC交互采用业务页面的显示名。首领追踪在「关于」和「帮助」页采用同一中文名。

English: Adds the CurseForge link for Legacy to About and uses the same NPC Interact title as the addon page. The Chinese Core and Boss Tracker display names are consistent across the affected surfaces.

## 0.12.1（无限服）· API15 — 2026-12-05（未发布）

- 配套 YiboLegacy 0.1.5。在无限服识别传承助手，业务插件连接后在 Core 帮助页显示入口说明。
- 沿用 API15、`YiboCoreForeverDB` 与 schema 12。

English: Pairs with YiboLegacy 0.1.5. Core recognizes Legacy on Forever and shows its Help entry once the addon connects. API 15 and saved-data schema 12 are unchanged.

## 1.22.0（MoP）/ 0.12.0（无限服）/ 0.11.0（正式服）· API15 · settings-workbench:2 — 2026-12-04（未发布）

- **设置拆为七页。** Core 常规设置现在依次为：常规、窗口、角色、排序与过滤、页面与入口、字段与悬停、信息条。点击分组标题「Core 常规设置」打开「常规」。业务插件的设置页仍排在后面，顺序不变。
- **「页面与入口」改成一张开关表**：页面｜显示｜小地图｜Broker｜内置条。Core 在第一行，业务页面按插件名排序。关闭「显示」会同时隐藏该页面的导航和所有入口，各入口的勾选保留（置灰）。没有独立入口的页面不再显示三个无效开关，只显示一行说明。内置信息条关闭时，「内置条」一列置灰，并提供「前往信息条设置」按钮。只有业务设置、没有账号页面的插件列在表格下方。「恢复默认」会显示全部页面，并把每个入口恢复为插件自带的默认通道；信息条的开关、外观和顺序不变。列宽按文字实际宽度计算，英文客户端和窄窗口下表头不再被截断。
- **「字段与悬停」改成「页面列表 + 字段清单」。** 左侧列出有字段的页面，每行标注「主表 n/m · 悬停 k」。右侧显示所选页面的布局方式（如有）、字段分组筛选（两个以上分组时出现），以及「字段｜主表｜悬停」清单，下方是「全选／全不选／恢复默认」；选了分组时，批量操作只作用于该分组。悬停只能显示主表中开着的字段：主表关闭时，悬停开关置灰，原来的选择保留，重新打开主表后恢复。窗口较窄时，左侧列表改为一个页面选择框。旧的页面 × 字段大矩阵已删除。
- **角色档案的「档案筛选」和「含隐藏角色」移到角色档案页的工具栏。** 这两项只在本次打开窗口期间有效，所以不再放在设置里。筛选后没有角色时，提示文字会指向工具栏。等级筛选仍是账号设置，位于「排序与过滤」。
- **旧链接继续可用。** 其他插件跳转到旧设置页 ID（`core`、`sorting`、`filters`、`display`）时，会打开对应的新页面。要打开的设置页已经不存在时（例如插件被禁用），回到「常规」，不再显示空白。业务插件的设置区创建出错时，显示错误占位并在聊天框提示一次，其他设置页照常使用。
- 业务插件在设置窗口打开期间加载或卸载，「页面与入口」和「字段与悬停」会立即更新。
- 新增能力 `settings-workbench:2`；业务插件注册接口不变，无需修改。[接入说明](Docs/API-v6-业务插件增量接入指南.md#11-settings-workbench2core-1220012001100api15-不变2026-12-04)

English: Core settings are now seven pages: General, Window, Characters, Order & filters, Pages & entries, Fields & hover, Entry bar. Pages & entries is a single switch table (Page | Show | Minimap | Broker | Bar). Turning Show off hides the page's navigation and every entry, and keeps the entry choices. Pages without their own entry show a note instead of dead switches. When the entry bar is off, the Bar column is disabled and a button opens the bar settings. Settings-only addons are listed under the table. Restore defaults shows every page and returns each entry to the channels its addon registered, leaving the bar untouched. Column widths are measured from the text. Fields & hover is a page list ("Table n/m · Hover k") plus a checklist for the selected page with Table and Hover columns, an optional layout picker, a group filter, and Select all / Select none / Restore defaults. Hover is always a subset of the table: a hover switch is disabled while its table field is off, and its choice is kept. The old page × field matrix is gone. Character Archive's profile filter and Include hidden moved to the archive page's toolbar (session-only); its empty message now points there. Old deep-link IDs (core, sorting, filters, display) still work. A missing target falls back to General. A business settings panel that errors shows a placeholder. New capability `settings-workbench:2`; registration APIs are unchanged.

## 1.21.0（MoP）/ 0.11.0（无限服）/ 0.10.0（正式服）· API15 · schema 12 — 2026-12-04（未发布）

- **角色排序统一为「系统排序 + 页面独立排序」。** 所有页面默认跟随系统排序（在「设置 › 角色与排序」中设置）。业务页面可以在标题栏的排序菜单里单独选择排序；之后系统排序再变化，这个页面也不受影响。标题栏现在会写明当前状态：「角色排序：跟随系统（最近登录 ↓）」或「角色排序：等级 ↓ · 本页」。菜单第一项是「跟随系统（当前：…）」；窗口较窄时文字会缩短，完整说明在鼠标提示里。
- **修复：在概览或角色档案的标题栏选择排序，会悄悄改掉所有页面的默认排序。** 这两个页面现在固定使用系统排序，菜单里只有「跟随系统」和「在设置中修改系统排序…」。
- **修复：切到独立排序时，页面会悄悄复制当时的「当前角色置顶」，以后在设置里改置顶对这个页面无效，也没有地方能改。** 现在「当前角色置顶」只在系统排序中设置，所有页面都跟随它。
- **修复：在页面菜单里选了与系统排序相同的值，页面就被悄悄冻结成独立排序。** 现在选中与系统相同的值时，页面仍是跟随系统。
- 「设置 › 角色与排序」新增「页面独立排序」列表：列出所有使用独立排序的页面（包括暂时未加载插件的页面），可以逐个「恢复跟随系统」，也可以「全部恢复跟随系统」。这是最小版本，后续会重新设计。
- **旧存档自动整理（schema 12）。** 写成「跟随」的旧记录、无效记录和概览／角色档案的记录改为跟随系统；有效的独立排序保留，去掉其中的置顶设置，缺少方向时用该排序的默认方向（名称升序，其余降序）；与当前系统排序相同的独立排序自动改为跟随系统。整理可重复执行，结果不变。
- 新增 `character-order:1`（`Core.CharacterOrder`）：唯一的排序解析接口，以及 `CHARACTER_ORDER_CHANGED` 通知（系统或自定义顺序变化时为 `"*"`，页面独立排序变化时为页面 ID）。原有 `AccountView` 排序接口保持兼容；删除了没有调用方的 `CycleCharacterSort`。角色档案不再重复排序。[接口](Docs/API-v15-统一角色排序.md)

English: Character order is now "system order + optional per-page order". Every page follows the system order (Settings › Characters & sorting) unless you pick an order from that page's title-bar menu. The title bar shows "Character order: System (Last login ↓)" or "Character order: Level ↓ · This page", shortened in narrow windows. Fixes: Overview and Character Archive silently rewrote the default order (they now always follow the system and offer a shortcut to Settings); switching a page to its own order froze a hidden copy of "Pin current character" (pin is now system-only); picking the system's own value froze a hidden page copy (it now stays "follow"). Settings lists pages with their own order, each with "Follow system", plus "Make every page follow system". Schema 12 cleans old page records (invalid → follow, pin dropped, missing direction → that mode's default, identical to the current system → follow); idempotent. New `character-order:1` (`Core.CharacterOrder`) and `CHARACTER_ORDER_CHANGED`; existing AccountView sort APIs stay compatible.

## 1.20.0（MoP）/ 0.10.0（无限服）/ 0.9.0（正式服）· API15 — 2026-12-04（未发布）

- **修复：设置 ›「角色与排序」的「默认角色排序」「排序方向」「当前角色置顶」点击无效。** 这三个控件引用的辅助函数只在另一个文件内可见，点击即报错：下拉框显示了「自定义」，实际没有保存，切换页面后又变回原值。现在三项都会保存，切换页面、重开窗口和重载后保持不变。
- **修复：双倍经验只显示当前角色。** 无限服在下线过程中读到的经验条为空（经验 0／0、双倍经验 0、不在休息），这份数据覆盖了下线前的正确快照，所以其他角色的格子全部为空。现在下线时读到这种不可能的数据会保留上一份正确快照，只更新下线时间。已被旧版写成空值的角色，下次登录后恢复显示「上次 N%」，旧的空快照也不会生成错误的校准样本。
- **各客户端功能声明。** 三个客户端分别声明自己有哪些游戏功能（考古、急救、公会银行、幻化、天赋等），对照表见[各客户端版本功能清单](Docs/各客户端版本功能清单.md)。角色档案的列、悬停预览、字段选择和档案筛选都按声明自动调整：**无限服不再出现「考古」**，正式服不会出现「急救」。以前保存的列显示设置不受影响，当前客户端没有的列会被忽略，但设置不会删除。
- **副专业列按客户端和实际数据生成。** 无限服原生有 2 个主专业位和 5 个副专业位：采集到钓鱼、烹饪、急救以外的副专业时，自动新增一列，列名用游戏里的名称。MoP 仍显示考古（默认隐藏）、钓鱼、烹饪、急救。
- **只为某个插件存在的功能，在该插件不可用时隐藏。** 「添加到行动中心」（YiboTaskHub，目前只支持 MoP）：物品上的 `+` 按钮、添加手势、提示中的手势说明和设置里的整块选项，只在行动中心加载时出现，行动中心稍后加载时会自动出现。没有行动中心时，中键或 Ctrl+左键 不再被拦截。帮助页只显示已连接插件的卡片；删除角色缓存的确认中，不再列出从未安装的插件。
- 新增 `target-features:1`（`Core.Target:Has` 等）和 `addon-availability:1`（`Core.Addons`）；`fields:2` 支持字段声明 `requires`；`business-item-actions:4` 新增 `IsAvailable()`。API 和存档 schema 不变。[接口](Docs/API-v15-目标功能声明与插件可用性.md)

English: Fixes the Characters & sorting controls (default sort, direction, pin current character), which errored on click so "Custom" was never saved and reverted after a page switch. Fixes Rested XP showing only for the online character: Forever reported an empty XP bar while logging out, which overwrote each character's last good snapshot; implausible teardown reads are now ignored and only the logout time is stamped. Each client now declares its game features (see the feature list document); archive columns, hover, field pickers and filters follow automatically, so Forever no longer shows Archaeology and Retail never shows First Aid. Saved column choices are kept and ignored where a column does not exist. Forever builds extra secondary-profession columns from captured data. Action Center surfaces (item "+" button, add gesture, tooltip line, settings block) appear only while a compatible Action Center is loaded; help cards and cleanup text list only available addons. New `target-features:1`, `addon-availability:1`, `fields:2` (`requires`) and `business-item-actions:4`. API stays 15; schema unchanged.

## 1.19.0（MoP）/ 0.9.0（无限服）/ 0.8.0（正式服）· API15 — 2026-12-04（未发布）

- **角色档案新增「双倍经验」列（阶段 1）。** 当前角色显示实时百分比（双倍经验 ÷ 本级经验条），其他角色显示「上次 42%」；把鼠标移到格子上，可看到记录时间（如「记录于 今天 17:40」）以及记录时是否在休息。未正常下线的角色会注明时间按最后一次快照计。这一阶段不估算离线期间积累的双倍经验。从未采集的角色留空，不显示 0%；满级或关闭经验获取的角色留空；当前视图全是这类角色时整列隐藏。主表默认显示，悬停预览默认不显示。
- Core 现在按角色 GUID 保存双倍经验快照（服务器时间），在进入世界、经验或双倍经验变化、休息状态变化、升级、换区域时更新，每 5 分钟定时保存一次，下线时记录下线时间。每次正式登录还会记下一条校准样本（每个角色最多保留 20 条），供阶段 2 推算离线积累速度和上限；无限服顺带记录「精神抖擞」的等级。
- 新增只读能力 `rested-xp:1`（`Core.Rested:GetSnapshot`／`GetCalibrationSamples`／`Describe`）。档案字段新增两个可选回调：`IsApplicable`（视图里没有任何角色适用时隐藏该列）和 `GetTooltip`（主窗口格子提示）。存档 schema 不变。[方案与接口](Docs/Core-双倍经验-三阶段方案.md)

English: Adds a Rested XP column to the character archive (stage 1). The current character shows a live percentage of this level's XP bar; other characters show "Last 42%", with the recording time and resting state in the tooltip and a note when no clean logout was recorded. Offline gains are not estimated yet. Never-captured characters stay blank (not 0%), as do max-level and XP-disabled ones, and the column hides when every character in view is capped. Shown in the main table; off in the hover preview by default. Core stores a per-character snapshot (server time) on world entry, XP/rested/resting changes, level-up, zone change, every 5 minutes, and at logout, and records up to 20 calibration samples per character at each login for stage 2. New read-only capability `rested-xp:1`; archive fields gain optional `IsApplicable` and `GetTooltip`. API stays 15; schema unchanged.

## 1.18.1（MoP）/ 0.8.1（无限服）/ 0.7.1（正式服）· API15 — 2026-12-04（未发布）

- **无服务器名角色的名字与设置页修复。** 0.8.0 开始登记的无限服角色没有服务器名，角色档案的姓名格因此显示「—」。「设置 › 角色与排序」打开即报错；该页的「删除缓存」按钮也从未生效，重载后角色还在。现在每条角色记录都显示名字，设置页正常打开，删除会走与角色档案相同的确认，并在重载后保持。
- `character-name-format:2`：`FormatName` 缺名称时显示「未知角色」，缺服务器时只省略服务器，不再返回空值；参数写错时仍返回错误码。新增 `character-display-name:1`：`Characters:DisplayName` 总返回可直接显示的名字，`Characters:GetDisplayColor` 返回职业色。Core 自身的档案、设置、删除确认、角色表头与列宽都已改用它。[接口](Docs/API-v8-公共名称格式化.md#2026-12-04-character-name-format2-与-character-display-name1core-1181--081--071api15-不变)
- 角色表头复用为普通列（例如传承助手切到「地下城」）时，不再残留上一个角色的职业图标。

English: Fixes Forever characters without a realm (registered since 0.8.0): their archive name showed "—", Settings › Characters & sorting failed to open, and its Delete cache button never deleted anything. Every record is now named, the section renders, and deleting uses the archive's confirmation and persists across reloads. `character-name-format:2` degrades on missing data instead of returning nil; new `character-display-name:1` (`Characters:DisplayName`, `GetDisplayColor`) always returns a label. Pooled character headers reused for plain columns no longer keep a stale class icon. API stays 15.

## 1.18.0（MoP）/ 0.8.0（无限服）/ 0.7.0（正式服）· API15 — 2026-12-03（未发布）

- **无限服新角色不进角色目录的修复。** 无限服客户端（约 11-21 起）对 `GetRealmName()` 返回空字符串，Core 把它当作「尚未读取」，从此不再登记新角色、也不再刷新已有角色的等级和最近登录时间；所有业务插件因此都看不到新建的角色。现在无限服允许没有服务器名：角色仍以 GUID 唯一识别，新角色的服务器为空，已有角色保留上次读到的服务器。客户端读不到服务器时，服务器范围只提供「全部」，新旧角色在同一个名单里。MoP／正式服仍要求服务器名。
- 新增 `character-header-icon:1`：角色表头可选在职业色名字前显示职业图标（`SetCharacterHeader(..., { classIcon = true })`），列宽由 `GetCharacterMatrixColumnWidth(context, characters, { classIcon = true })` 一并预留。未传该选项的表头不变。首个使用方：YiboLegacy 0.1.4。
- `adaptive-choice:2`：自适应单选新增角色类型（`kind = "character"`），用于「宽时角色名单、窄时角色下拉」。Core 负责当前值、回调、角色样式分页下拉和名单／下拉的切换判断，业务页面只画自己的名单行。YiboBuilds、YiboVault、YiboMail 已迁移。v1 分段按钮行为不变。[接口](Docs/API-v15-自适应单选.md)

English: Fixes Forever characters missing from the roster: the client now returns an empty realm name, which Core treated as "not yet read", so new characters were never registered and existing ones stopped refreshing. Forever now accepts a realmless identity (GUID-keyed); existing characters keep their last observed realm, and the realm scope offers only "All" while the client reports no realm. Adds `character-header-icon:1` (opt-in class icon in character headers) and `adaptive-choice:2` (character kind: page roster when wide, Core character dropdown when narrow), adopted by YiboBuilds, YiboVault and YiboMail. API stays 15.

## 1.17.0（MoP）/ 0.7.0（无限服）/ 0.6.0（正式服）· API15 — 2026-12-03（未发布）

- 新增自适应单选 `adaptive-choice:1`（`Theme:CreateAdaptiveChoice`）：同一组选项宽度够时显示为分段按钮，放不下时自动改为下拉框，标签不截断，与角色列的「放得下就展开、放不下再收起」一致。首个使用方为 YiboLegacy 挑战分类。API 版本不变，已有插件不受影响。[接口](Docs/API-v15-自适应单选.md)

English: Adds `adaptive-choice:1` (`Theme:CreateAdaptiveChoice`): one single-choice list rendered as segmented buttons while every label fits and as a Core dropdown when it does not, without clipping. First consumer: YiboLegacy challenge categories. API stays 15; existing addons are unaffected.

## 1.16.3（MoP）/ 0.6.3（无限服）/ 0.5.3（正式服）· API15 — 2026-12-02（未发布）

- 三端补丁升版。好友所在信息继续使用 `friend-presence:1`。

## 1.16.2（MoP）/ 0.6.2（无限服）/ 0.5.2（正式服）· API15 — 2026-12-02（未发布）

- 常规设置新增「显示好友当前所在信息」。O 键好友行显示 `无限 - PVE - 部落` 格式的角色资料，跟随好友正在玩的客户端。新增 `friend-presence:1`。

## 1.16.1（MoP）/ 0.6.1（无限服）/ 0.5.1（正式服）· API15 — 2026-12-02（未发布）

- MoP 和无限服的「关于」与「帮助」同步 YiboNPCInteract 的名称与功能。帮助说明 `/yni`、NPC 面板、优先级及按住 Shift 跳过本次自动化。正式服的页面继续按客户端支持范围显示插件。
- English — About and Help now describe YiboNPCInteract on Mists and Forever. Help covers `/yni`, the NPC panel, priorities, and holding Shift to skip automation for the current interaction.

## 1.16.0（MoP）/ 0.6.0（无限服）/ 0.5.0（正式服）· API15 — 2026-12-01（开发中，未发布）

- 新增附着面板 `attached-panel:1`：业务插件可在暴雪原生窗口旁放置入口按钮和展开面板，跟随宿主移动和关闭，可在宿主关闭后保留。首个使用方为 YiboNPCInteract 的 NPC 对话面板。
- 包含此前未发布的 1.15.0 / 0.5.0 / 0.4.0 候选内容。API14 业务插件不受影响。
- 2026-12-02：附着面板入口按钮改到宿主窗口右上角（关闭键）正上方，多个按钮向左排列，宿主被换皮插件向左右加宽时不再被挤出屏幕；宿主上方放不下时仍放在侧边。展开面板直接贴在宿主旁。
- 2026-12-02：新增 `account-title-control:1`：业务页面通过 `context:SetTitleBarControl` 放置的紧凑控件，现在也显示在主窗口标题栏（窗口自身的排序/设置/关闭按钮左侧），不再只限悬停预览；标题按控件宽度降低层级，不会重叠；切换页面时自动清除。API 版本不变。首个使用方为 YiboNPCInteract 的暂停按钮。

English: Adds attached panels (`attached-panel:1`, API15): an entry button and expandable panel beside a native Blizzard window that follow the host and can outlive it. First consumer: YiboNPCInteract. The entry buttons sit above the host's top-right corner (stacking leftwards) and fall back to the side when there is no room above; the panel opens directly beside the host. Adds `account-title-control:1`: a page's compact title-bar control (`context:SetTitleBarControl`) now also appears in the main window, left of the window controls, with the title shortened instead of overlapped. Includes the unreleased 1.15.0 / 0.5.0 / 0.4.0 candidates; API14 addons are unaffected.

## 开发中 — 2026-11-19（未发布）

- 角色档案金币列按完整金额调整宽度，修复碎银铜币及历史标记被截断；主表和悬停预览复用相同宽度规则。Forever 实机确认，中英及其它目标离线回归通过。

## Forever 0.2.1 / API13 — 2026-11-05

无限服首批正式版本，适用于客户端1.60.1（Interface16001）。

- 提供GUID角色目录、身份/位置与专业档案、统一账号窗口和设置工作台。
- 按无限服原生规则显示完整双名，保留角色短名、排序与角色过滤。
- 提供Core小地图/Broker入口、可选内置信息条和同源账号悬停预览。
- 保存主表/悬停等级过滤、语言和窗口偏好，支持重载与完整退出后恢复。
- 修复英文档案列宽和导航边界；支持跟随客户端、手动中文与English。
- 使用独立YiboCoreForeverDB；保留现有存档与角色GUID。业务插件按各自Forever版本安装。

English: First Forever release for client 1.60.1 / Interface16001. Provides the GUID character directory, full two-part names, identity/location and profession profiles, shared account window/settings, managed entries and preview tooltips. Keeps character preferences, level filters, language and window settings across UI reloads and client restarts. Includes English archive width and navigation fixes. Uses the isolated YiboCoreForeverDB store. Public API remains 13.

## 1.12.13 — MoP 角色档案与导航布局修复（2026-11-05）

- 角色档案按可见列计算最小宽度，避免恢复旧窗口尺寸后英文列超出右侧。
- 按实际导航条目计算窗口最小高度，避免底部按钮超出窗口。
- 包含 1.12.12 的主表与悬停等级过滤保存修复。

## 1.12.12 — 角色档案等级过滤保存修复（2026-11-03）

- 主表与悬停等级过滤保存到账号设置，关闭窗口、返回页面和重载后继续保留。
- 保留回车／失焦保存、非法输入回退与 Esc 取消行为。
- 用户确认本次问题已修复；三目标中英文离线专项及统一构建校验通过。本次版本更新范围为 Mists，API13 与 SavedVariables 身份保持不变。

## 1.12.11 — 账号视图与角色筛选修复（2026-10-31）

- Core 默认业务页的等级过滤保存在账号设置中，关闭窗口和重载后继续保留。
- 统一角色档案行／账号矩阵列的当前角色外框生命周期；修复物品标记在页面刷新后恢复不一致的问题。
- 设置工作台增加返回导航历史，档案过滤改为窗口会话状态。
- 本次安装包范围为 Mists；API13 与 SavedVariables 身份保持不变。

## 1.12.10 — 账号与数据处理性能维护（2026-10-30）

- 降低原生领域采集、数据提交、账号身份读取及设置页构建的重复复制与扫描。
- 保持 API13、公开查询隔离、SavedVariables 与业务页面完整上下文契约不变。
- 包含 Core 目录当前已确认改动；Retail 与 Forever 不在本次安装包范围内。

## 1.12.8 — 日历查询保护（2026-10-22）

- API13新增 `calendar-day-query:1`，提供服务器当天日历快照与异常多年月份基准校正；无效日期、读取失败及部分数据保持未知。
- Todo1.2.4和AltoBoss2.8.3配套接入；活动规则与完成存档继续由业务插件管理。
- 离线回归通过；2021年异常来源仍待复现观察，完整结束边界及安装包客户端验收保留待验。包在本地生成，渠道发布另行记录。

English: Adds calendar-day-query:1 on API13 to validate realm dates and repair stale multi-year calendar anchors. Used by Todo 1.2.4 and AltoBoss 2.8.3. The original source of the stale anchor remains under observation.

## 1.12.7 — 业务入口设置路由（2026-10-18）

- 业务 Broker、小地图及内置信息条入口右键直接打开对应业务页面的设置项；Core 入口继续打开“显示与入口”。
- 公共 API 保持 13，未增加业务插件依赖。

## 1.12.6 — 统一矩阵预算（2026-10-16）

- 提供 `account-surface-budget:2`：按最终窗口高度统一计算滚动槽与可用列宽，完整自然宽度优先，达到屏幕安全边界后才分页；兼容既有 v1 页面。
- 主窗口与入口悬停共用尺寸声明、宽度精度和分页基础设施；六个业务插件已接入。
- 相关离线回归通过；用户已确认本轮实机检查无问题。当前仅更新工作树版本，尚未提交或打包发布。

## 1.12.5 / API13 — 2026-10-16

- 发布 character-cleanup:2，持久记录动态缓存所有者，保留禁用期间待清理历史。
- Delete提供deletedAt／deletionID／replay上下文；旧两参数回调继续兼容。Builds1.5.0使用该能力处理延后回放与新观察保留。
- 仅发布该项通用清理能力；API13及现有业务数据归属保持该提交基线。契约见 Docs/API-v13-角色清理v2.md。


## 未发布 — 货币数据归属迁移（2026-10-15）

- 停止货币采集、CurrencyCatalog及静态金币字段；旧economy／economy-items与profile投影冻结保留，Currency0.9.1工作树接管新采集和存储。
- 新增character-archive-providers:1，档案经通用Provider批量读取业务字段，缺失／冲突／异常隔离，静态字段兼容。
- character-cleanup:2持久化动态所有者，禁用期间pending记录不被软上限裁掉；Delete第三参数区分直接删除与旧墓碑回放，旧消费者兼容。
- 配套版本与离线／客户端验证边界见Currency货币数据归属迁移记录；未清理玩家旧数据，客户端待验收。


## 1.12.4 / API v13（2026-10-15）

- 工作树新增 `account-dynamic-fields:1`：账号字段可由只读回调动态提供，静态注册保持兼容；Currency0.10.0用于自定义代币主表／悬停设置。详见 Docs/API-v13-动态账号字段.md，客户端待验。
- 修复旧物品代币容器兼容路径丢失随身数量，读取失败保持未知。Currency数量／API13专项、名称／契约及入口回归通过；完整性能回归仍受既有AltoBoss断言阻断。

- 停止加载声望业务数据域，不再采集声望或创建声望目录注册接口；采集与新权威存储转由 YiboReputation 1.7.1 负责。
- 保留历史声望域记录及通用 DataDomains:Get 读取，供业务插件逐角色一次性导入；没有清空旧数据或双写新快照。
- 角色缓存删除协调纳入 Reputation，支持插件未加载时的 pending 清理。通用 API13 能力不变。
- Core 与 Reputation 需配套升级；旧版 Reputation 只能看到冻结的历史快照。迁移与静态检查证据见 YiboReputation/Docs/声望数据归属迁移-实施与验收记录.md，客户端待验收。

## 1.12.3 / API v13（2026-10-15）

- 统一设置工作台传递预览字段分组，声明 `account-preview-field-groups:1`；未提供分组的页面行为保持。
- AltoBoss 2.7.0 的固定副本预览选择接入此能力；Core不保存副本业务状态。
- 运行时版本与TOC一致。语法／语言静态检查通过，中文／英文客户端菜单验收待完成。

## 1.12.1 / API v13（2026-10-13，工作树）

- 新增 `account-preview-characters:1`：页面可通过 `previewCharacterLimit = false` 保留全部有效悬停角色，或声明数量上限；原有页面默认前20名行为保持兼容。
- Core 继续统一角色准入、范围、排序、屏幕安全高度和定位，业务页面按实际内容申请尺寸。首个消费者为 Mail 1.2.13；中英文24角色、服务器筛选及默认数量回归通过，客户端待验收。契约见 `Docs/API-v13-悬停角色范围.md`。

## 1.12.0 / API v13（2026-10-12）

本次按用户要求提交、推送并生成双渠道安装包；真实英文客户端与尚未完成的实机检查继续保留在验收记录中。

- 内置 LDB，新增 account-entry:2 / builtin-entry-bar:3；三处入口独立选择、信息条两层开关、宽度换行与安全高度分页，schema11 保留旧入口选择。详见 Docs/API-v13-入口三通道与内置条.md；1133项专项通过，实机待验收。

- 新增 localization:1、532 对中英文资源与稳定会话语言；账号偏好支持跟随客户端 / 中文 / English，保存后由玩家主动重载生效。
- Core 账号页面、设置、入口、公共控件、帮助、状态和确认文案接入语言资源；英文宽度、说明换行与设置语义组按内容适配。
- 内置元数据在数据库恢复后统一更新；原生专业名称按稳定技能 ID 匹配，历史快照与自定义文本不改写。
- 新增非发布 /ylp 预览探针、缺失报告、发布前静态检查与 API 契约。保留旧 API；业务插件尚未迁移。
- 175 项语言检查、当前206项语言布局检查（入口布局另由1133项专项覆盖）与相关回归通过；真实中英文客户端、字体与手动重载交互待验收。

## 1.11.0 / API v12 — 已发布（2026-10-11）

主动添加菜单的已加入勾选改用 WoW 原生纹理，避免中文客户端字体缺少✓字符时显示空方块；未加入仍显示 ASCII ＋，金色折角与手势保持原行为。

新增 business-item-actions:1、可配全局手势与统一项目菜单；复用公开 Contracts，不承接业务数据。契约及客户端待验收项见 Docs/API-v12-业务项目主动添加.md。

项目 ＋／✓ 改为悬停显示并位于控件内部；Bind 不逐格查询 Task，悬停时才经规范化身份查询当前目标；项目与菜单间移动保留入口，离开后关闭。新增行为仍要求 API12 / business-item-actions:1。

已加入项目常驻金黄色折角，由 action.demands v1.1 批量查询并按帧合并刷新；悬停说明目标数量和状态。添加手势保持主窗口与悬停，再次手势取消对应目标且不导航，缺参数提示点＋补充；显式菜单保留配置与定位。

## 未发布 — 任务链性能修复（2026-10-10）

- 2026-10-10 性能修复：新增 character-identity:1 身份投影，避免任务链高频查询深复制完整角色领域数据；默认完整查询保持兼容。契约见 [轻量角色身份](Docs/API-v11-轻量角色身份.md)。

详见 [性能修复记录](../Docs/任务链-性能异常修复-2026-10-10.md)。

## 1.10.0（工作树，2026-10-09，未发布）

- 新增 account-surface-budget:1：在页面尺寸测量前提供扣除窗口壳及安全边界的 surfaceAvailableHeight，悬停同时考虑入口上下空间。TaskHub 0.2.1 用最终压缩行数申请高度，契约见 [视图可用高度](Docs/API-v11-视图可用高度.md)；保持既有页面接口兼容。
- API v11 / `business-providers:1` 扩展 Contracts:Register(kind=provider) 与 List，按能力、主版本和稳定来源标识聚合。
- 多来源枚举按 providerID 排序；保持既有单 Service、隔离调用、注销和生命周期事件兼容，明确 Service／Provider 机制冲突。
- 新增 account-character-admission:1：Core 隐藏角色和默认页面等级筛选实际变化后发 ACCOUNT_VIEW_CHARACTERS_CHANGED，窗口外消费者及时重读准入；相同设置不广播。首个消费者 TaskHub 0.2.0，见 [契约](Docs/API-v11-角色准入通知.md)。
- ContractsSpec 90 项、现有服务与名称回归通过；名称测试改为拒绝 API_VERSION+1，保留 v10 兼容覆盖。
- Todo 两项任务输出、TaskHub 主页面和 O4 展示已接入；原集成 133 项及新增展示 86 项通过，0.1.1 主页面外观获用户确认，新增客户端行为待验收。Core 仍不接管业务判断。契约见 `Docs/API-v11-跨业务Provider.md`。

## 1.9.0（2026-10-08）

- 渠道包 v1.9.0-api10 合并 api9 与 api10，未独立发布 v1.8.0-api9；业务插件后续追赶须同批补齐两代适用项并分别验收，详见公共能力迁移台账。
- API v10 / `account-view:2` 提供页面首次打开泡泡提示；按页面 ID 保存已显示状态，只在主视图首次进入时显示。
- 概览、构筑模型、待办设置与声望监控的低频说明改为首次打开提示；完整说明收入帮助页。
- 契约见 `Docs/API-v10-首次打开界面提示.md`；Builds、Reputation、Todo 最低 Core API 提高至 v10。

## 1.8.0（随 1.9.0 发布，2026-10-08）

- API v9 新增最小 `business-services:1`，提供 Service 注册、版本发现、调用副本隔离、异常隔离及注销通知；完整行动中心 Provider 仍待实现。
- 页面变化通知同帧合并，执行前复核可见页面；空旧档案兼容路径不复制角色数据。
- ItemResolver 只在有请求时轮询，同一 ID 共享加载，等待者异常独立处理。
- 契约与验证见 `Docs/API-v9-业务服务与刷新.md` 和 CAP-003／005。


## 1.7.1

- `item-picker:2` 提供批量物品确认与保留输入配置；支持分隔输入、连续拖放、去重、整批加载及失效回调取消。
- YiboMail 1.1.0 接入批量确认；单物品控件的默认行为与 API v7 调用保持兼容。公共 API 保持 v8。

## 1.7.1

- 公共 API 升至 v8，新增 `character-name-format:1` 与 `Characters:FormatName(identity, options)`，支持原名／自定义短名、同服省略服务器及完整名称，也可格式化目录外联系人。
- Core 的共享表头、完整身份提示、名称测量、角色档案与设置标签统一接入；旧 GetDisplayName、业务名称覆盖与服务器副标题行为保持兼容。
- 公共能力迁移台账记录 Core 已提供与业务待接入范围，业务插件后续修改对应显示时逐步接入。

## 1.6.2

- 新增统一帮助页面，并补充 Yibo 插件目录中的 Mail、Vault 与 Crafting 信息。

## 1.6.1

- 公共 API 升至 v7，保持 v5/v6 接口兼容；新增基础输入、物品解析与可配置选择操作栏。
- 支持 ID、链接和显式名称候选，统一请求合并、超时、重试及过期回调取消。
- 物品确认统一托管，选择器支持分页候选、拖放模式和扩展操作，操作组支持自适应换行、等宽按钮与滚动条间距。
- 与 YiboCurrency 0.9.1 同批提供；已通过自动化及 Lua 5.1 语法检查，用户反馈各插件运行正常。

## 1.5.4

- 公会状态变化时刷新当前角色身份；公会 API 暂时未返回名称但角色仍在公会时，保留已知公会名。Public API 仍为 v6。
- 补全 Vault 在插件目录与角色缓存清理中的识别；优化账号页尺寸保存和交互式悬停预览的窗口行为。

## 1.5.3

- 修复 AltoBoss 悬停预览因重复回调续期关闭抑制、导致鼠标离开后延迟不稳定的问题。
- 统一战斗期间窗口与悬停预览的关闭及脱战恢复行为；AltoBoss 设置入口改由 Core 工作台承载。

## 1.5.2

- 战斗开始时通过安全状态驱动隐藏整个账号主窗口，避免含受保护控件的页面无法由关闭按钮或 Esc 关闭。
- 支持业务页面隐藏不适用的设置导航项，并补充悬停预览字段配置能力。
- 增强物品数量读取的客户端 API 兼容性，并补充 YiboBuilds、YiboMounts 的 Core 目录信息。

## 1.5.1

- 为业务设置面板增加局部刷新回调，避免短列表操作重建整个设置工作台。

## 1.5.0

- 重构统一设置工作台的“显示与入口”：Core、角色档案与业务插件按同一列结构集中配置页面显示、独立入口、主表字段与悬停字段。
- 角色档案字段改为直接在统一表格中多选配置，不再使用独立的展开区域。
- 统一入口、页面选项与字段下拉的列宽和对齐；长字段摘要不再因窄列被截断。
- 拆分账号视图的内置页面实现，保持既有 Public API v6 和数据库 Schema v10 兼容。

## 1.4.1

- “关于”页将 YiboBeastPaths 归入“可选接入插件”，并优先显示插件提供的本地化名称。
- 统一版本格式化，避免已带 `v` 前缀的插件版本显示为重复的 `vv`。

## 1.4

- Public API 升至 v6，同时完整保留 v5 接口。
- 新增 `RegisterSettingsPanel`、`UnregisterSettingsPanel` 与 `GetRegisteredSettingsPanels`，让不需要账号页或入口的插件可接入统一设置工作台；面板按插件技术名排序。
- 设置工作台可承载独立业务面板，导航高度与面板切换保持正确；业务面板与账号页按插件技术名统一排序。
- 设置页进入战斗时由安全状态处理器自动隐藏；战斗中的页面切换与刷新会在脱战后执行，兼容含安全动作控件的业务页面。
- 改进 Broker 悬停预览的交互与关闭判定，避免原生提示层遮挡预览控件或残留预览窗口。
- 声望领域兼容多种好友度 API，并保留实际声望型标题数据。

## 1.2.3

- 在“显示与入口”中新增“主窗口打开时仍显示悬停预览”开关，默认关闭以保持既有行为。
- 统一账号主界面与悬停预览的标题身份、插件图标、角色列头、24/22/30px 行高、1px 网格、数据行斑马纹，以及带 5px 角标的当前角色行列框；所有服务器范围显示服务器副标题，列框严格裁切在滚动视口内。
- 修复跨页面切换后矩阵沿用旧宽度、双行服务器列头被裁切、紧凑页面导航溢出、任务屏蔽悬停过宽及传说之路悬停误隐藏标题身份；移除角色数量与排序方式的重复摘要行。
- 统一所有业务 Broker 与小地图预览的自动关闭判定；修复滚动矩阵控件在裁切区外可能阻止预览关闭的问题，并让右键业务入口直接进入对应设置页。

## 1.2.0

- 重构统一设置工作台：角色过滤收口至“角色与排序”；Core 与业务插件的页面、入口和字段集中至“显示与入口”。
- 新增 Core 入口四态模式与共享入口下拉菜单；关闭 Core Broker 不再影响业务插件的独立 Broker 入口。
- 新增插件目录、运行时安装/启用/连接状态，以及发布包内生成的子插件版本清单。
- 数据库 Schema 升至 v9，并兼容迁移既有 Broker 与小地图入口设置。

## 1.1.1

- 当前角色改用统一的强调描边标识，保留账号表原有的状态色和斑马纹可读性。
- 为业务账号页面提供共享的当前角色描边主题辅助函数。

## 1.1

- 升级统一账号视图的矩阵尺寸与角色列分页：完整角色列优先扩展至屏幕安全边界，再启用分页。
- 压缩账号视图、表格与悬停预览的共享间距；分页控件移至窗口标题栏，避免挤占业务数据列。
- 改进服务器范围选择器、滚动条状态和业务设置页切换时的控件清理。
- 发布脚本改为先构建临时包，成功后归档旧 Core 包再原子替换，避免打包失败时丢失旧包。

## 0.6.0

- Public API 升至 v5，数据库 Schema 升至 v7；v4 页面、入口和角色档案 API 在 0.6.x 继续可用。
- 新增数据领域注册与领域存储：身份、经济、声望、专业、装备、地点和专精按各自事件采集，并独立保存状态、更新时间、schema 版本与 revision。
- 新增 `DATA_DOMAIN_UPDATED` 数据变化协议；旧 `CHARACTER_PROFILE_UPDATED` 由兼容适配器继续提供。
- `Profile:RefreshCurrent()` 收缩为领域调度与旧采集器适配，不再直接耦合 Core 中性事实的采集实现。
- 新增资源与字段注册表；角色档案和悬停投影从注册字段自动生成，旧字段设置会映射到稳定的 `character.*` ID。

## 0.5.0

- 统一 Core 大小 Logo：小图采用高辨识度的六边形环核，大图保留可扩展的机械面板细节。
- 关于页的 Core 与系列插件 Logo 统一提升至 72px，首页标题直接显示当前版本号。

- 数据库 Schema 升至 v6，新增跨插件缓存角色删除协调记录。
- Core 角色档案支持逐个删除离线角色缓存，并同步清理身份、档案、别名、隐藏和自定义排序引用。
- 新增角色数据所有者契约、未加载插件延迟重试和 legacy 缓存防复活检查。
- 当前登录角色受到 UI 与数据层双重删除保护；删除明确不可撤销且不影响账号共享数据。
- 统一角色排序改为结构化设置，支持真正按最后登录时间排序、名称、等级和账号自定义顺序。
- 新增通用默认排序与业务页面独立覆盖、升降序和当前角色置顶。
- 主窗口、业务摘要与悬停预览统一在业务准入后排序，预览从同一结果截取前 20 名角色。
- 数据库 Schema 升至 v5；旧 `seen` 顺序迁移为自定义顺序，避免升级后角色排列突变。
- 角色临时 ID 升级为正式 GUID 时同步迁移自定义顺序和隐藏状态。

## 0.4.0

- Core API 升至 v4，新增由角色目录与业务快照准入共同派生的服务器范围模式。
- 服务器范围在每次构建页面与悬停预览时动态生成，当前服务器置首，随后为其它有业务快照的服务器与“所有服务器”。
- 业务插件不再复制或保存服务器清单，只需声明 `scope.mode = "realms"` 与 `HasCharacterSnapshot(character)`。

## 0.3.1

- 补充业务页面角色准入回调与页面范围 `scope` context。
- 统一页面、入口、Broker 与小地图资源的注册、冲突诊断和生命周期。
- 落地统一账号视图预览投影、概览行动预算、设置入口及 Core-only 回归清单。

## 0.3.0

- 引入 API v3 与多插件统一入口、账号视图协作协议。
- 保持 v2 调用在兼容期内可用。

设置布局迭代：显示与入口拆为通用／页面与入口／信息条页签；业务入口按高度分页，无字段时压缩空行；增加信息条外框、背景配色、透明度与按钮调序，保存稳定入口 ID，支持恢复默认。

2026-10-12 设置修正：通用和信息条提升为 Core 常规设置独立页面；显示与入口专门管理页面、入口与字段，取消嵌套页签。控件统一高度及行距，表单与普通按钮收紧宽度，通道宽度根据中英文文本计算。分页改为上一页／下一页与总数，列表补齐仅有业务设置的插件。

2026-10-12 本轮调整：点击 Core 常规设置直接显示语言与悬停，信息条与窗口等导航缩进为下一级。显示与入口完整展示注册的业务页面与独立设置，每个插件30高单行、38行距、共享表头，字段下拉仅显示数量；列表纵向滚动。builtin-entry-bar:3 增加图标拖拽调序，取消拖拽不改顺序，拖拽松开不触发打开页面；条与调序下拉统一使用去作者前缀的页面名称。Core 公共能力变化仅涉及 CAP-004／CAP-009，业务源码与接入范围未变。1133项入口专项、58项语言布局与532对资源严格检查通过；客户端交互仍待验收。

2026-10-12 文案与高度调整：Core 子页面统一导航按钮和文字锚点，信息条与其它子项对齐；设置隐藏重复页说明，入口表移除重复提示、注册数量与底部提示，保留字段表头、操作控件及必要风险确认。语言、重载、信息条拖拽与仅设置状态同步精简中英文。帮助页复用关于页高度规则，并优先读取关于页保存高度，覆盖旧帮助小窗口高度。1133项入口专项、61项布局（含子项对齐、帮助／关于默认及保存高度一致）、175项语言契约通过；532对资源严格静态检查无异常，客户端待验收。能力版本与业务接入范围未变。

2026-10-12 角色设置布局：信息条移至角色与排序、显示与入口之间；去掉三个导航资源文字内的前导空格，缩进统一由导航锚点控制。默认排序改下拉，操作按钮按文案宽度，业务等级过滤按宽度两至三列；角色档案过滤控件恢复分栏，等级输入固定120宽。Core 等级与短名输入改为既有 Theme:CreateInput（CAP-002 / basic-input:1），保留校验、回车保存、失焦保存和取消。仅 Core 消费实现接入变化，业务插件状态不变，无公共能力升版。206项布局覆盖中英文620／1200宽度、12业务过滤、共享输入与表达式保存、导航顺序与缩进；1133项入口专项通过。532对资源严格检查无异常，游戏内布局待验收。
