## YiboNPCInteract — NPC Interaction & Quest Blocker

Formerly **YiboQuestBlocker**. Block quests per character or account-wide, and let NPC interactions handle the routine clicks: quest turn-in and pickup, single dialogue lines and service shortcuts.

**Hold Shift when opening an NPC dialogue to skip automation for that interaction.** Quest blocking still applies.

### NPC panel and quest blocking

- A panel beside the NPC dialogue or quest window lists every quest your characters have seen from that NPC, shared across the account and kept between sessions.
- Hover a quest to see which characters completed it; block it for the current character or for the whole account right there.
- `/yni` opens the account window: review blocklists across characters, add quests from your log or by ID.
- Auto-reject and auto-abandon can be enabled separately. A pause button in the title bar stops processing and keeps your rules.

### Quest automation, dialogue and services

- **Auto-accept and auto turn-in** are separate options, both off by default. They share one **automation priority** list with the services (1 is highest). Reward choices, payments and extra confirmations are left to you.
- **NPC priorities** save up to five quest, dialogue or service actions per NPC; the first one that can run is used.
- **Service shortcuts** (on by default) open a lone vendor, bank, auction house, trainer, flight master or innkeeper option directly. Purchases, training, flights and hearthstone binding stay manual.
- **Single dialogue** lines are chosen automatically when the NPC has no quests.
- Chat explains every automatic service or dialogue choice, so you always know which rule acted.

### Addon compatibility

When a known addon's quest or dialogue automation is active, YiboNPCInteract lets it handle those actions and tells you what it handed over. Quest blocking keeps working.

### Requirements

Install **YiboCore** separately and pick the file for your client.

| Client | YiboNPCInteract | Minimum YiboCore |
| --- | --- | --- |
| Mists of Pandaria Classic (5.5.4) | 4.0.8 | 1.16.0 |
| WoW Forever (1.60.1) | 1.0.6 | 0.6.0 |

---

## YiboNPCInteract — NPC 交互与任务屏蔽

原名 **YiboQuestBlocker**。按角色或全账号屏蔽任务，并在与 NPC 对话时自动处理例行点击：交付和接取任务、唯一对话、服务直达。

**打开 NPC 对话时按住 Shift，可跳过本次自动化。** 任务屏蔽仍然生效。

### NPC 面板与任务屏蔽

- NPC 对话框或任务窗口旁的面板，列出账号内各角色从这个 NPC 遇到过的任务，账号共用、跨会话保留。
- 悬停可查看哪些角色已完成；可直接勾选「本角色屏蔽」或「全局屏蔽」。
- `/yni` 打开账号窗口，集中查看各角色的屏蔽规则，从任务日志或按任务 ID 添加。
- 自动拒绝、自动放弃可分别开启；标题栏的暂停按钮可暂停处理，规则保留。

### 自动接交、对话与服务

- **自动接取、自动交付**分别开启，默认关闭，与各项服务共用一个「自动化优先级」列表（1 最高）。选择奖励、支付金币和额外确认由你操作。
- **NPC 优先级**：每个 NPC 最多保存五项任务、对话或服务操作，按顺序执行第一项可执行的。
- **服务直达**（默认开启）：只有一个商店、银行、拍卖行、训练师、飞行管理员或旅店选项时直接打开。购买、学习、飞行和绑定炉石由你操作。
- NPC 没有任务、只有一条普通对话时**自动选择**。
- 每次自动打开服务或选择对话，聊天栏都会说明是哪条规则。

### 插件兼容

检测到已知插件开启了自动接交或自动对话时，会把对应操作交给它，并说明交出了哪些功能；任务屏蔽照常生效。

### 运行需求

请单独安装 **YiboCore**，并下载与客户端对应的文件。

| 客户端 | YiboNPCInteract | 最低 YiboCore |
| --- | --- | --- |
| 熊猫人之谜怀旧服（5.5.4） | 4.0.8 | 1.16.0 |
| 魔兽世界无限服（1.60.1） | 1.0.6 | 0.6.0 |
