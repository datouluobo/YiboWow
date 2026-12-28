# 物品总览装备角标（未发布）

Vault 拥有库存与格子生命周期。Mists 的 `UpdateItemCell` 和 Forever 的 `PaintGrid` 均通过 `StorageLayout` 绑定普通浏览和分组搜索的实际按钮，不依赖悬停。Forever 的首次绘制、晚注册、物品晚到和隐藏释放见[双端回放](../../YiboVault/Docs/Forever-当前角色物品最小适配.md)。沿用 API15、`events:1`，在 `ItemHooks:Install` 订阅一次同步消息 `VAULT_ITEM_CELL_CHANGED_V1(button, itemID, onCorner?)`，随后发 `ITEM_CELL_LISTENER_READY_V1` 请求重放。Vault 晚加载则由首次绑定触发。无 V1 发布方时不影响其他提示。订阅与插件同会话；隐藏或空格的 nil ID 释放物品、回调和角标，不写存档。

- 使用 `Crafting:Icon` → `Hints:Describe().accountState`，不按当前角色能否穿戴判断。确切来源绿勾、同外观其他来源黄圈、未收藏红叉，未知、临时和无外观留空。沿用 `merchantBadge`、`badgeCorner` 及物品数据和收藏事件重绘。
- `onCorner(button, corner)` 仅协调数量；左上角时数量移到右上，释放传 nil。配方格不抢制造标记的位置；换回装备后下一帧复核左上避让。右下角上移避开固定装等。V1 仅传 ID，不区分同 ID 的链接变体，不提供装等位置接口。
- 根目录 Lua 5.1 运行 `YiboTransmog/_NonRelease/Tests/HintsSpec.lua`，其中 `VaultCases.lua` 用真实 Core 总线和模拟客户端检查晚注册重放、重复安装、跨甲、收藏更新、开关、复用、数量和释放。另用 `YiboVault/_NonRelease/Tests/StoragePageCreateSpec.lua` 的实际页面与配方夹具联合 MoP 幻化加载链，回放装备 → 配方 → 搜索装备 → 隐藏/重显。
- 共享模块，无 TOC、初始化保护、存档或版本变化。MoP 实机待验：普通浏览与搜索切换、快速滚动、换角色、四角在不同缩放下与装等/数量的间距、重载后偏好恢复。离线回放不代表客户端验收。
