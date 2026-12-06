**YiboQuestBlocker is now YiboNPCInteract.** Update through this same CurseForge project. Your existing quest blocklists and settings are imported the first time you log in after updating. Once the in-game notice confirms the migration, you can remove the old `YiboQuestBlocker` addon folder. Use `/yni` to open the addon. `/yqb` still works during the transition.

**Hold Shift when opening an NPC dialogue to skip automation for that interaction.** Quest pickup, turn-in, dialogue choices, and service shortcuts stay manual. Quest blocking still applies.

## NPC panel and quest blocking

Open the panel beside the NPC dialogue or quest window to see the quests your characters have encountered from that NPC. The list is shared across your characters and kept between sessions. Hover over a quest to see which characters have completed it, or block it directly for the current character or across your account.

Use `/yni` to review blocklists across characters, add a quest from your quest log, or enter a quest ID. **Auto-reject** and **Auto-abandon** can be enabled separately in YiboCore Settings. Use the pause button in the account window’s title bar to pause processing while keeping your rules and settings.

## Quest automation, dialogue, and services

- **Auto-accept and auto turn-in** are separate options and both are off by default. They follow one **automation priority** list in YiboCore Settings, where turning in quests, accepting quests and each service are ranked together (1 is highest). By default ready quests are turned in first, then unblocked quests are accepted, then services by their rank. Switched-off items keep their place, greyed. Reward choices, payments, and extra confirmations are left to you.
- **NPC priorities** let you save up to five quest, dialogue, or service actions per NPC. The addon picks the first available action that meets its conditions. For example, put a quest turn-in before opening the shop so the shop opens when that quest isn’t ready to turn in, or rank the shop above "Turn in quests" for one NPC only.
- **Service shortcuts** are on by default. If the NPC offers no quests and the menu contains one recognized service option, the addon can open it directly even when ordinary dialogue is also present. Purchases, deposits and withdrawals, training, flight destinations, and hearthstone binding stay manual.

## Addon compatibility

When YiboNPCInteract detects active quest or dialogue automation from a known addon, it lets that addon handle the corresponding actions. Quest blocking has separate controls. Check **NPC Automation** in YiboCore Settings for details.

## Requirements

Install and enable **YiboCore** separately. Choose the files for your game client.

| Game client | YiboNPCInteract | Minimum YiboCore |
| --- | --- | --- |
| Mists of Pandaria Classic (5.5.4) | 4.0.4 | 1.16.0 |
| WoW Forever (1.60.1) | 1.0.2 | 0.6.0 |

[Download YiboCore](https://www.curseforge.com/wow/addons/yibocore)

---

**YiboQuestBlocker 现已更名为 YiboNPCInteract。** 在原 CurseForge 项目正常更新即可。更新后首次登录会自动导入已有的任务屏蔽规则和设置。看到游戏内的迁移完成提示后，就可以移除旧的 `YiboQuestBlocker` 插件目录。使用 `/yni` 打开插件，过渡期内 `/yqb` 仍可使用。

**打开 NPC 对话时按住 Shift，可跳过本次自动化。** 本次交互的任务接取、交付、对话选择和服务直达均由你手动处理。任务屏蔽仍然生效。

## NPC 面板与任务屏蔽

打开 NPC 对话框或任务窗口旁的面板，即可查看账号内各角色从这个 NPC 遇到过的任务。记录由同一账号的角色共用，退出游戏后仍会保留。悬停任务可查看哪些角色已完成，也可以直接勾选「本角色屏蔽」或「全局屏蔽」。

输入 `/yni` 可集中查看各角色的屏蔽规则，从任务日志添加任务，或输入任务 ID。在 YiboCore 设置中，**自动拒绝**和**自动放弃**可以分别开启。点击账号窗口标题栏的暂停按钮可暂停处理，已有规则和设置会保留。

## 自动接交、对话与服务

- **自动接取和自动交付**可分别开启，默认均关闭。两者与各项服务共用 YiboCore 设置中的「自动化优先级」列表（1 最高），可任意排序。默认先交付可交任务，再接取未屏蔽的任务，然后按序号打开服务。关闭的项保留位置并置灰。需要选择奖励、支付金币或额外确认时，由你继续操作。
- **NPC 优先级**可为每个 NPC 保存最多五项任务、对话或服务操作。插件按顺序执行当前可用且满足条件的第一项。例如把「交付任务」排在「打开商店」前面，任务可交时优先交付，否则打开商店；也可以只为某个 NPC 把商店排在「交付任务」之前。
- **服务直达**默认开启。NPC 菜单没有任务且只有一个可识别的服务选项时，即使还有普通对话，也可以直接打开该服务。购买、存取、学习技能、选择航线和绑定炉石仍由你操作。

## 插件兼容性

检测到已知插件开启了自动接交或自动对话时，YiboNPCInteract 会让出相应操作。任务屏蔽由独立开关控制。可在 YiboCore 设置的「NPC 自动化」中查看详情。

## 运行需求

请单独安装并启用 **YiboCore**，并下载与你的游戏客户端对应的文件。

| 游戏客户端 | YiboNPCInteract | 最低 YiboCore 版本 |
| --- | --- | --- |
| 熊猫人之谜怀旧服（5.5.4） | 4.0.4 | 1.16.0 |
| 魔兽世界无限服（1.60.1） | 1.0.2 | 0.6.0 |

[下载 YiboCore](https://www.curseforge.com/wow/addons/yibocore)
