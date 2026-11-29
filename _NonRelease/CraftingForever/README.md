# Crafting Forever 模拟验证

运行 `lua _NonRelease/CraftingForever/Smoke.lua`：76项通过，真实Core与Crafting清单、模拟WoW API／帧。包含七专业位、配方学习事实及3003条快照的可见行复用。不会操作真实游戏或读写玩家SavedVariables。范围与待实机项见[实施与验收](../../YiboCrafting/Docs/Forever-专业与配方最小适配与验收.md)。

0.1.1增加诊断回归：失败配方定位、缺失API、所属专业返回、限制值脱敏、失败保留快照、报告窗口复用及24条追踪上限。实机0.1.0配方采集失败仍待报告定位，模拟通过不代表已修复。

2026-11-28 双端共用矩阵后，Forever 源码清单模拟为 120 项。可给 `Smoke.lua` 传入已对账的 Forever SavedVariables 文件路径，增加 5 项只读回放，验证 763 条观察和明确未学、缺观察分列显示。只在独立 Lua 进程读取文件，回放不保存、打印或提交玩家存档。
