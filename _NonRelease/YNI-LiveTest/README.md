# YiboNPCInteract 源码实机测试

适用 Mists 与 Forever。用于在日常客户端直接测试工作树源码，不经过打包。

`Set-LiveDev.ps1 -Target <Mists|Forever> -Action <Install|Restore|Status>`：

- **Install**：要求游戏完全退出。备份 `WTF/Account/*/SavedVariables` 中的 YiboCore／YiboQuestBlocker 存档到客户端根目录的 `_YiboNPCInteractDevTest/BeforeTest`，记录 SHA256。原 `AddOns/YiboQuestBlocker` 联接移到备份目录，改为两个联接：`YiboQuestBlocker → 仓库 YiboNPCInteract/Transition`（仅迁移桥接），`YiboNPCInteract → 仓库 YiboNPCInteract`。
- **Restore**：要求游戏完全退出。删除这两个联接（只删联接，不动仓库源码），放回原 YQB 联接。新档 `YiboNPCInteract.lua` 移到 `_YiboNPCInteractDevTest-<时间>` 归档；旧档哈希变化时用备份还原。
- **Status**：只读，显示当前联接和存档。

## 记录

2026-12-01 Mists 与 Forever 已执行 Install。Mists 备份 8 份存档，Forever 备份 4 份，原联接已保存。Core 联接仍指向仓库工作树（1.16.0／0.6.0，API15）。

2026-12-01 用户实测两端迁移正常：页面名「NPC交互」，`/yni` 可用，MoP 13 条规则和开关读回；无限旧档本来没有任务规则。改名提示、重载与完整重登未单独回报。发现窗口标题仍显示 Core owner 名 `YiboQuestBlocker`，已改为注册元数据 `displayName`（Core `GetHeaderIdentity`），待 `/reload` 复核。

2026-12-01 用户确认：双端改名提示框首次正常弹出，重载后不再出现；标题已显示 `YiboNPCInteract`。改名与迁移（开发顺序第 2 步）两端源码实机通过。
