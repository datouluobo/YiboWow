# YiboBuilds

MoP **1.6.7** 与无限服 **0.4.0**（用户确认已发布，未提供发布日期）为本轮版本基线，两端均要求 YiboCore API15、`adaptive-choice:2` 及各目标声明的其他能力。当前功能与实机验收见[更新日志](CHANGELOG.md)和[无限服验收台账](../Docs/无限服适配与发布验收台账.md)。

## 当前角色属性（开发中，双端未发版）

在新版 Core「设置 → 悬浮框 · 内容」点击「一键创建：角色属性」，自动启用显示并选中独立框，Mists 随当前专精切换清单，在「项目」内增删、上下移动或恢复当前配置默认项目；Forever 保留按天赋方向变化的自动槽。重复点击保留编辑。也可只添加需要的固定属性。详见[读数与验收](Docs/角色属性与悬浮监控.md)。

## MoP

YiboBuilds is a character-build viewer for MoP Classic. It stores and shows talents, glyphs, equipment, gems, and enchants for every character on the account.

## Features

- Current / backup specialization overview for account characters
- Hover preview with up to 20 eligible characters
- Character workbench with equipment model, talents, and glyphs
- Equipment upgrade panel with live gem, enchant, engineering, and profession candidates
- Direct gem socketing and equipment-targeted enhancement actions
- Separate equipment snapshots for each talent slot
- Automatically save active equipment on logout, reload, or exit; preserve the outgoing specialization's last observation when switching
- Equipment hover borders refresh when the client finishes loading cached item quality
- Click equipment to open its upgrade panel; click the same item again to close it
- Equipment icons show item levels, excluding shirts and tabards

## Requirements

- MoP Classic
- YiboCore API15 with the required capabilities checked at startup

## Chinese

YiboBuilds 是用于 MoP Classic 的账号角色构筑查看器，记录并展示账号角色的天赋、雕文、装备、宝石和附魔。

### 功能

- 按角色显示当前或备用专精构筑
- 悬停预览最多显示 20 名符合条件的角色
- 单角色工作台展示装备人偶、天赋和雕文
- 装备提升面板显示实时宝石、附魔、工程及专业候选
- 同时启用 YiboCrafting 时，装备提升的「账号制造」列出已确认学会对应成品配方的角色。点「查看配方」打开材料详情并预选制造角色，启用 YiboVault 后可看到库存和缺口。[覆盖范围与验收](../YiboCrafting/Docs/Builds装备提升联动.md)
- 在面板内镶嵌宝石，并直接对当前装备施加增强
- 每个天赋槽位独立保存装备快照
- 小退、重载或退出时自动保存当前专精装备；切换专精时保存上一专精最近一次观测的装备
- 装备品质信息到达后自动刷新悬停边框，避免首次预览保留灰色边框
- 点击装备打开提升面板，再次点击同一装备关闭；点击其它装备切换提升目标
- 装备图标按物品仓库样式在右下角显示淡紫色描边装等，衬衣和战袍除外；空栏位或装等未知时不显示数值

### 依赖

- MoP Classic
- YiboCore API15，启动时检查所需能力

## 无限服 / Forever

在账号视图查看已采集角色的当前／备用构筑、装备快照和本服原生天赋树。装备支持手动保存，在切换配置和退出时保留相应的装备快照。人偶和装备提升可查看附魔、护甲片及可用候选，也可选接入 YiboCrafting 的账号制造与材料详情。

View collected characters’ current and backup builds, saved equipment, and Forever talent trees. Equipment details show enchants, armor kits, and available enhancement candidates, with optional YiboCrafting recipe and material details.

`/ybb` 打开构筑页面，`/ybb scan` 刷新当前角色装备。宝石与雕文功能见 MoP 目标。参见[无限服实施与验收](Docs/Forever-当前角色装备最小适配与验收.md)。

## 历史记录


### MoP 行动中心主动添加（2026-10-10 工作树）

支持实际宝石／附魔候选；目标绑定具体装备实例，实际应用才完成，换装暂停；无GUID保持待核实。

构筑与目标增强统一要求 Core API13 / business-item-actions:1，全部能力检查通过后才注册页面与采集；不足时明确提示升级并停止初始化。

实际契约、自动化与客户端待验收范围见 [实施与验证](../Docs/行动中心-主动添加实施与验证.md)。

### 图标资源（2026-10-14）

当前图标为 `Media/YiboBuildsIcon`：默认TGA为64px，插件列表使用128px TGA；PNG提供16/24/32/64/128/512/1024px，母版为312px透明位图。版本、统一缩放和验证范围见[系列资源记录](../Docs/Design/Yibo系列Logo-20261014/README.md)。

![YiboBuilds 图标](Media/YiboBuildsIcon-128.png)

### Core API13 适配（2026-10-15 工作树）

页面、字段、悬停、装备操作、目标提示及 Slash 输出接入 Core 账号语言；公共角色名使用 FormatName。缓存所有者接入 character-cleanup:2。Builds 1.5.0：Core适配与附魔候选修复均已获得用户实测确认。离线验证与真实客户端待验范围见[接入记录](Docs/Core-API13-接入说明.md)。

### Forever 装备最小版 0.1.0

首版范围为当前角色穿戴装备、独立 `YiboBuildsForeverDB`、Core 主窗口与同源预览。该版本的实机确认及发行范围见[发行记录](../Docs/Publishing/YiboBuilds-Forever-0.1.0-20261106.md)。
