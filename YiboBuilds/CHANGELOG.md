## Forever 0.5.1 — 2027-01-01

- 装备与天赋接入统一页签；按最高位数预留等级列，天赋搜索框为命中数和跳转按钮留位。

## Mists 1.7.0 / Forever 0.5.0 — 2026-12-29 本地候选 / Local candidates

- Forever：同一会话、角色和天赋方向下，进战受限字段沿用最近有效值，脱战重采。用户确认进战显示修复有效，范围仅限该反馈。
- Mists：模板按专精保存属性清单，防护战士切换后显示格挡、躲闪和招架等防御属性。
- 双端最低 YiboCore API15；手动添加属性需 API16，一键建框需配套模板版 Core。

- 修复 MoP 法术暴击，施法与治疗自动槽展示精通效果，自动命中区分总值、等级折算和原始等级。旧模板沿用短标签和新读数。

- 配套 Core「悬浮框 · 内容」可一键创建角色属性框，Forever 自动 1–6 跟随当前角色与天赋。

- DEV-011／015 第一轮：按专精或天赋配置保存当前属性和时间，支持 Core 悬浮框的自动与固定读数。见[实施与待验](Docs/角色属性与悬浮监控.md)。
- B-005：角色下拉、预览及制造角色使用短名，角色身份提示用原名。

### English

- Both clients save timestamped stat readings per specialization or talent setup. Character lists, previews and crafter details use custom short names. Manual display items require YiboCore API16; the addon minimum remains API15. One-click setup requires a Core build with frame templates.
- Mists saves template lists by specialization, shows defensive stats for Protection warriors and distinguishes spell critical chance, mastery effects and hit rating conversions.
- Forever retains valid readings for the same character and talent setup when combat restricts sampling, then samples again after combat. The user confirmed the combat-entry fix only.

## Forever 0.4.0 — 已发布（用户确认，日期未提供）

- 当前构筑的装备详情里，附魔候选行可用中键（或项目菜单）→「加入行动中心」，一键添加「给这件装备附上这个附魔」。装备快照中的永久附魔与该配方一致即完成；换下装备时需求暂停；没有快照时显示待核实，不算完成。
- 配方与附魔效果的对应来自同版本客户端 DB2（`Forever/Data/EnchantEffects.lua`，生成脚本 `_NonRelease/Tools/GenerateForeverEnchantEffects.py`）。宝石、护甲片和备用构筑在无限服暂不支持加入。
- 需要 YiboCore API16（business-item-actions:5）；Core 较旧时只停用这一功能，插件最低要求仍为 API15。

## Mists 1.6.7 / Forever 0.3.7 — 2026-12-16

- MoP 角色列表随内容区加宽。短角色名也会为职业图标、服务器和等级保留间距，长角色名和服务器继续按文字实测取宽。窄窗仍切换为角色下拉。
- Forever 背包变化只触发当前构筑已打开的装备增强详情刷新，更新可用候选和随身材料。穿戴变化继续触发装备快照采集。
- 双端校正英文页面标题回归测试及版本说明。

## Mists 1.6.6 / Forever 0.3.6 — 2026-12-09

- 精简自动保存说明与设置页文案。两端继续要求 YiboCore API15 和各目标声明的能力。

## Mists 1.6.5 / Forever 0.3.5 — 2026-12-07

- 装备提升通过可选的 YiboCrafting 显示成品制造角色，点击可打开配方与材料详情。
- Forever 将装备提升移到人偶右侧，支持独立滚动。窄窗口用角色下拉腾出空间，单栏时点击装备进入详情。

## Mists 1.6.4 / Forever 0.3.4 — 角色名单 ↔ 下拉改用 Core（2026-12-03，实机待验）

- 窄窗时角色名单与角色下拉的切换改用 Core 自适应单选的角色类型（`adaptive-choice:2`），行为不变：宽时名单、窄时职业色角色下拉，选择保持一致。
- 需要 Core API15 和 `adaptive-choice:2`。缺少该能力时提示升级并在写库前停止。

## Mists 1.6.2 / Forever 0.3.2 — 构筑与护甲片来源（2026-11-26）

- Forever 恢复主副构筑快照、装备保存、可交互人偶、槽位附魔和四种构筑悬停视图，保留 Core 统一窗口。
- Forever 根据本服数据识别 15 种制皮护甲片，包含高级和新增护甲片，显示来源物品图标、名称及原生效果。
- MoP 人偶角标和详情显示对应护甲片及制皮来源，修复装备悬停误用备用专精设置的问题。

## Mists 1.6.1 / Forever 0.3.1 — 统一账号窗口（2026-11-25）

- 构筑页面适配 Core 的统一账号窗口及自定义尺寸。MoP 紧凑页为装备和天赋保留更多内容高度，无限服将天赋筛选与搜索结果压缩到同一行并按可用高度调整天赋节点。

## Mists 1.6.0 / Forever 0.2.0 — Core 像素线（2026-11-22）

- 构筑页面板、装备与宝石图标框、详情行、天赋／雕文底线、悬停装备矩阵及 Forever 天赋树格改由 Core 绘制 1 物理像素线；UI 缩放变化后即时刷新。
- 两端最低要求 YiboCore API14（Mists 1.13.0 / Forever 0.3.0）及 `pixel-line:1`；旧 Core 下提示升级并停止。存档与 `/ybb` 不变。
- Mists：Core 校验通过后才补齐 `YiboBuildsDB` 默认设置，旧 Core 下存档保持原样；误装到无限服客户端时提示安装对应客户端版本（此前静默停止）。Forever 包不受影响。

## 1.5.3 — 装备品质边框刷新（2026-10-31）

- 物品品质信息异步到达后，自动重绘装备悬停边框；进世界稳定后重新采集当前装备。

## 1.5.2 — 性能优化（2026-10-30）

- 合并装备快照采样调度，保留最新请求原因、部位集合和稳定采样行为。
- MoP 实机回归通过；配置与装备记录格式不变。

## 1.5.1 — 2026-10-24

- 排除未切割原石，背包与可制作列表只保留可镶嵌成品。
- 普通红、黄、蓝和棱彩孔均可选择普通成品宝石；保留多彩和染煞孔的专用限制。
- 固定多孔装备的原生孔序，空孔、镶嵌与替换宝石时保持孔索引一致；额外孔排列在原生孔之后。
- 待应用宝石面板与装备提示孔序一致；人偶左右装备的孔均从装备向中间排列。
- 宝石候选、孔序读取与对应静态目录归入 Mists，误装 Forever 时停止 Mists 初始化。

## 1.5.0 — 2026-10-16

- 修复同一附魔卷轴关联多条效果记录时显示多个不同数值候选的问题；按物品实际使用法术筛选，保留装备快照识别目录。
- 统一要求 Core1.12.5 / API13 及所需能力；不足或未就绪时停止页面、操作与采集初始化。
- 页面、悬停、字段、装备确认与状态、行动目标及诊断输出接入账号语言服务。
- 主窗口与预览角色名使用 Core 公共格式化，保留角色ID作为业务关联键。
- 预览字段读取返回副本，写入校验稳定字段ID；缓存清理处理别名与延后删除，保留墓碑之后的有效新观察。
- 用户已确认Core适配正常，并确认重载后每张附魔卷轴只显示对应的一个附魔。

# Changelog

## Unreleased — Business goals（2026-10-10）

- Supported gem and enchant candidates can become character-specific goals tied to the observed equipment instance; completion requires the enhancement to be observed on that same item.
- Replaced or unidentified equipment leaves the goal pending or paused instead of reporting completion. Requires Core API v12 / `business-item-actions:1` and a compatible TaskHub; client verification remains pending.

## 1.4.2 — 2026-10-08

- Refresh worn equipment when reopening the page or opening an active equipment detail, so stale observations do not hide bag belt buckle candidates or installed tinkers.
- Preserve UTF-8 text when normalizing engineering tooltips; recognize colored and spaced Synapse Springs / Goblin Glider use descriptions, with explicit spell IDs taking priority.
- 重新打开页面或打开当前装备详情时重采穿戴装备，避免旧观测导致背包腰带扣候选缺失或已安装工程强化显示过时。
- 修复工程提示文本规整破坏中文字节的问题，兼容带颜色与空格的神经弹簧、地精滑翔器使用描述，并优先使用明确法术 ID。
- Collect only the equipment, talents or glyphs affected by an event; combine burst scopes and suppress unchanged snapshot notifications.
- Preserve the delayed equipment confirmation when glyph or talent events overlap.
- Replace the permanent model gesture label with a one-time first-open tip; require YiboCore API v10.


## 1.4.1

- Show the latest observed equipment in the account matrix when a build has not yet been confirmed.
- Reject obviously incomplete equipment captures so they cannot replace a valid saved snapshot.
- 在账号矩阵中显示尚未确认的最新装备观测，避免角色看起来全身空栏。
- 拒绝明显不完整的装备采集，防止覆盖有效快照。

## 1.4.0

- Automatically save active specialization equipment on logout, reload, and normal exit; preserve the outgoing specialization's last observed equipment when switching.
- Show item levels on equipment icons using the Vault font, outline, color, and bottom-right placement; exclude shirts and tabards.
- Support bag engineering scopes on MoP ranged weapons and apply bag enhancements through secure candidate buttons.
- Restore compatible replacement enchant candidates on already enchanted equipment and retain the native replacement confirmation.
- Place ordinary enchants nearest equipment and engineering effects farther out when both exist; place ranged weapon scopes nearest equipment.
- Fix clicking the same equipped item again to close its upgrade panel.

### 中文更新日志

- 小退、重载和正常退出时自动保存当前专精装备；切换专精时保存上一专精最近观测的装备。
- 装备图标装等统一采用物品仓库的字体、描边、淡紫色和右下角位置，衬衣与战袍除外。
- 支持 MoP 远程武器的背包工程瞄准镜，并通过候选行安全按钮直接施加背包装备增强。
- 恢复已有附魔装备的兼容覆盖候选，覆盖施加保留游戏原生确认。
- 普通附魔与工程同时存在时，普通附魔靠近装备、工程靠外；远程武器瞄准镜靠近装备。
- 修复再次点击同一装备无法关闭提升面板的问题。

## 1.3.1

- Show each character's item level beside their name in the hover equipment matrix.
- Recover the average item level from saved equipment slots when older snapshots lack an aggregate value.
- Read the equipped average item level through the available MoP Classic client API.

### 中文更新日志

- 在悬停装备矩阵的角色名后显示装等。
- 旧装备快照缺少总装等时，依据已保存的装备槽位计算。
- 兼容客户端可用的平均装等接口。

## 1.3.0

- Added a per-item equipment upgrade panel in place of the talent and glyph area.
- Added live bag gem, enchant, engineering, and profession candidates with target checks.
- Added direct gem application and equipment-targeted enhancement actions from the panel.
- Added actionable candidate cards with icons, hover feedback, and pending-gem state.
- Restored installed gem icons and refined empty socket presentation.

### 中文更新日志

- 增加单件装备提升面板，打开时替换天赋与雕文内容区。
- 按实际装备目标列出背包宝石、附魔、工程和专业候选。
- 在面板内应用宝石，并将附魔与装备增强直接指定到当前装备格。
- 为可直接使用的候选增加图标卡片、悬停反馈及宝石待应用状态。
- 恢复已镶宝石图标，调整空孔显示。

## 1.2.0

- Added equipment enhancement detection for gems, belt buckles, blacksmith sockets, enchants, and engineering effects.
- Added versioned MoP enchant and engineering catalogs with equipment tooltips.
- Fixed missing and duplicated socket rows, including blacksmith-added sockets and Sha-touched weapon sockets.
- Refined equipment and socket icon sizing, alignment, and socket requirement borders.

### 中文更新日志

- 增加宝石、腰带扣、锻造孔、附魔和工程强化的装备识别与状态显示。
- 增加 MoP 附魔和工程强化目录及装备 Tooltip。
- 修复孔位遗漏与重复显示，包括锻造额外孔和染煞武器孔。
- 调整装备与孔位图标的尺寸、对齐和孔位要求边框。

## 1.1.0

- Added persistent current/backup equipment and specialization mode switching.
- Added the character equipment matrix for comparing equipment across characters and slots.
- Added equipment quality borders, item levels, low-contrast empty slots, and changed-equipment markers.
- Added configurable equipment preview fields and adaptive matrix spacing.
- Refined the four local mode buttons and equipment tooltips.

### 中文更新日志

- 增加当前/备用装备与当前/备用专精的持久化切换。
- 增加角色装备矩阵，支持按角色和装备部位进行对比。
- 增加装备品质边框、装等、低对比度空槽和装备变更角标。
- 增加装备悬停字段配置与自适应矩阵间距。
- 优化四个模式按钮和装备 Tooltip。

## 1.0.0

- Initial MoP Classic release.
- Added account build overview, hover preview, character workbench, equipment snapshots, talents, and glyphs.
- Added automatic observation after equipment changes and saved/change status for the build-equipment action.

## 历史版本

### 1.0.0

- MoP Classic 首个版本。
- 提供账号构筑总览、悬停预览、单角色工作台、装备快照、天赋与雕文展示。
- 装备变更后自动采集观测快照，并显示构筑装备的保存与变更状态。

## 1.5.4 Mists — 2026-11-17
- Mists目标清单与共享加载链更新，补发目标专用包。
- Forever功能范围不变；本版本不代表旧文件覆盖实机通过。
