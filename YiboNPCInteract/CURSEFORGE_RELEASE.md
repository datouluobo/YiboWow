# YiboNPCInteract · 首个改名版本 / First release under the new name

| Client / 客户端 | YiboNPCInteract | Minimum YiboCore / 最低版本 |
| --- | --- | --- |
| Mists of Pandaria Classic (5.5.4) / 熊猫人之谜怀旧服 | 4.0.5 | 1.16.0 |
| WoW Forever (1.60.1) / 魔兽世界无限服 | 1.0.3 | 0.6.0 |

## What's new

- One automation priority list ranks turning in quests, accepting quests and the services together (1 is highest). The default order keeps quests first, so nothing changes until you reorder. Quest switches sit beside their rows, and switched-off items stay in the list, greyed.
- Fixed auto-accept stalling when an NPC offers new quests after you manually claim a quest reward.
- YiboQuestBlocker is now YiboNPCInteract. Update from the same project to import your existing blocklists and settings on first login. The old addon folder contains the migration bridge. Remove it after the in-game migration notice. Open YiboNPCInteract with `/yni`. The old `/yqb` command still works during the transition.
- The NPC panel shows quests your characters have encountered, including which characters completed them. Set character or account-wide blocks from the panel.
- Auto-accept and auto turn-in can be enabled separately and are both off by default. Set up to five priorities per NPC for quests, dialogue, and services. Service shortcuts are on by default.
- Hold Shift when opening NPC dialogue to skip automation for that interaction. Quest blocking still applies.

## 更新内容

- 交付任务、接取任务与各项服务合并为同一个「自动化优先级」列表（1 最高）。默认仍先处理任务，调整顺序前行为不变。任务开关位于对应行旁，关闭的项保留在列表中并置灰。
- 修复手动领取任务奖励后，NPC 刷出的后续任务未自动接取的问题。
- YiboQuestBlocker 更名为 YiboNPCInteract。沿用原项目更新，首次登录自动导入已有屏蔽规则和设置。旧插件目录内含迁移入口，看到游戏内迁移提示后可移除。使用 `/yni` 打开插件，过渡期仍可使用 `/yqb`。
- NPC 面板记录各角色遇到过的任务和完成情况，可以直接为当前角色或全账号屏蔽指定任务。
- 自动接取与自动交付可以分别开启，默认均关闭。每个 NPC 可设置最多五项任务、对话或服务优先操作。服务直达默认开启。
- 打开 NPC 对话时按住 Shift 可跳过本次自动化，任务屏蔽仍然生效。
