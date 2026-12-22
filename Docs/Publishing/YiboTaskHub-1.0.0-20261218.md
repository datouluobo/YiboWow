# YiboTaskHub 1.0.0（Mists＋Forever，Core API16）发布草稿

日期：2026-12-18。状态：**草稿，未构建，未发布**。代码完成，离线测试通过；MoP 与 Forever 实机测试待进行。本文先备好发布前要核对的事项与更新说明，实际产物、哈希和检查结果在构建后补填。

## 发布前提

- **这是不兼容更新。** 行动中心按 [行动中心重做方案](../行动中心-重做方案.md) 重写，旧目标不迁移（2026-12-17 用户决定；旧版 0.6.0～0.7.1 只有约 44 次下载）。
- 需要 **YiboCore API16**：Mists 1.27.0、Forever 0.17.0。按 [CurseForge 发布流程](CurseForge发布流程.md) 的发布顺序规则，Core 必须先于本插件在每个渠道上架。
- 首批机会来源依赖的业务插件版本（均需 Core API16，可选，缺少时只少对应提醒）：YiboMail 1.9.0-api1／0.8.0-api1、YiboVault 1.7.0-api1／0.11.0-api1、YiboCrafting 1.5.0／0.5.0、YiboCurrency 1.2.0／0.3.0、YiboTodo 1.5.0（仅 Mists；日常、周常、专业冷却，大号登录后中枢即有内容）。

## 产物（构建后补填）

| 目标 | 文件 | 版本 | Interface | 最低 Core | 大小 | ZIP SHA256 |
| --- | --- | --- | --- | --- | --- | --- |
| Mists | `Builds/YiboTaskHub-mists-v1.0.0.zip` | 1.0.0 | 50504 | API16 | 待补 | 待补 |
| Forever | `Builds/YiboTaskHub-forever-v1.0.0.zip` | 1.0.0 | 16001 | API16 | 待补 | 待补 |

2026-12-18 统一构建器 `-ValidateOnly` 两个目标均通过，包名为上表中性名称，未生成文件。上一发行版 `YiboTaskHub-mists-v0.7.0-curseforge.zip`（见 [0.7.0 记录](YiboTaskHub-0.7.0-20261122.md)）是覆盖测试的起点；Forever 是首次发布。

## 发布前检查清单

- [ ] MoP 实机：干净安装；从 0.7.0 覆盖安装且保留旧文件，确认旧文件不被加载、只出现一次「旧目标不会保留」提示、旧存档 `YiboTaskHubDB` 未被改写。
- [ ] Forever 实机：干净安装；中枢框、`/yth` 面板、汇总页、菜单「加入行动中心」。
- [ ] 两端：配旧 Core（API15）时提示升级并停止，不建存档。
- [ ] 两端：误装到其它客户端时停止且不建存档。
- [ ] 性能门槛（重做方案 8.2）：野外拾取时合计平均每秒低于 1 ms，进图和开窗单次低于 16 ms。
- [ ] 构建并补填上表；源码摘要与 ValidateOnly 一致。
- [ ] CurseForge：现有项目「YiboTaskHub - Action Hub」上传 Mists 与 Forever 两个文件，各自只选对应客户端。
- [ ] **Wago：TaskHub 项目尚未创建，需用户在 Wago 后台新建（Custom Addon Creation），登记项目 ID 到 [多平台发布任务清单](多平台发布任务清单.md)，再上传同一份 ZIP。**
- [ ] 项目说明（CF／Wago）同步更新为新的「需求、关注、机会」介绍，写明需要 YiboCore API16，不写具体版本号。

## 更新说明（CF 与 Wago 通用，英文在前）

```markdown
## English

**This is an incompatible rewrite. Goals from earlier versions are not kept — please add them again from the business addon pages.**

- New Action Hub on screen: a collapsible hub that shows what is worth doing right now — here, for the current character, and for your other characters. Left-click puts a map pin or opens the source; right-click to snooze or ignore.
- Needs, interests and opportunities: add needs from any Yibo addon's item menu (middle-click by default). Turn interest types on or off in the hub panel (`/yth`).
- Suggested routes for each need (buy → learn → craft → collect → send), worked out on the fly from your other Yibo addons.
- Notes: simple text reminders, optionally tied to a character.
- Account summary page in the YiboCore window: all characters sorted by what is most worth logging in for, plus all notes.
- Quiet by default: the hub starts collapsed with a badge; chat messages only for high-priority items.
- Now available for both Mists of Pandaria Classic and WoW Forever.
- Requires YiboCore API 16 (YiboCore 1.27.0 for MoP, 0.17.0 for Forever).

## 简体中文

**这是不兼容更新，旧版本的目标不会保留，请从各业务插件页面重新添加。**

- 全新的屏幕中枢：可收缩，随时显示现在值得做的事，分「此处」「当前角色」「其他角色」三组。左键在地图上标点或打开来源，右键可稍后提醒或忽略。
- 需求、关注与机会：在任一 Yibo 插件的项目菜单（默认中键）里加入需求；在中枢面板（`/yth`）里开关各类关注。
- 每个需求的建议路线（买 → 学 → 做 → 取 → 寄），由其它 Yibo 插件即时给出。
- 备忘：简单的文字提醒，可指定角色。
- YiboCore 账号窗口新增汇总页：全部角色按「最值得登录」排序，另有全部备忘。
- 默认安静：中枢默认收缩为图标加角标，只有高优先级事项才在聊天框提示。
- 同时支持熊猫人之谜怀旧服与无限服。
- 需要 YiboCore API 16（熊猫人之谜 1.27.0，无限服 0.17.0）。
```
