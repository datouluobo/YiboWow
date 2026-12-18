# YiboCore API v16 · NPC 位置服务（`npc-locations:1`、`npc.locations` v1）

2026-12-17 · Core Mists 1.27.0 / Forever 0.17.0 / Retail 0.14.0，API16，schema 13 · 状态：**代码完成，三端离线通过；实机待验；未发布** · 台账：[CAP-024](Core-公共能力迁移台账.md#cap-024-npc-位置服务-npc-locations1)

设计来源：[Core 悬浮显示设计方案 3.9](Core-悬浮显示设计方案.md#39-npc-位置服务-npclocations-v1)；实施计划：[文件级实施计划 C14](../../Docs/悬浮显示与行动中心重做-文件级实施计划.md)。

## 职责

「某个 NPC 在哪」是与业务无关的中性事实。Core 统一采集并以只读服务提供，业务插件只查询，不各自保存坐标。

- **Core 负责**：游戏内自采、账号级保存、合并与上限、静态数据组的按需加载接口、查询与变化通知、清除。
- **业务插件负责**：决定关心哪些 NPC（例如图纸商人、声望商人），以及如何展示。Core 不判断 NPC 的业务含义。
- 数据属于账号级、各客户端分开（各目标自己的 SavedVariables）。删除角色不影响此数据。

## 数据来源与优先级

| 来源 | 内容 | 状态 |
| --- | --- | --- |
| 游戏内自采（`source = "self"`） | 打开商人、训练师、银行、飞行管理员或与 NPC 对话时，记录 NPC ID、名称、`uiMapID`、玩家坐标、类别、观察时间 | 本版提供 |
| 静态数据（`source = "static"`） | 按 `uiMapID` 分组的「NPC ID → 坐标」表，首次查询该地图时加载 | 只提供注册接口；本版不附带任何静态表 |

结果中自采点排在前面；与某个自采点同图且距离不超过 0.02 的静态点不再返回。

### 自采规则

| 事件 | `kind` |
| --- | --- |
| `MERCHANT_SHOW` | `vendor` |
| `TRAINER_SHOW` | `trainer` |
| `BANKFRAME_OPENED` | `banker` |
| `TAXIMAP_OPENED` | `taxi` |
| `GOSSIP_SHOW` | `gossip` |

- 只收 GUID 为 `Creature-…` 的单位，NPC ID 取 GUID 第 6 段。玩家、宠物、载具、游戏对象一律忽略。
- 坐标为玩家当时在 `C_Map.GetBestMapForUnit("player")` 地图上的比例坐标（0–1），四舍五入到 4 位小数；不保存世界坐标。读不到地图或坐标（API 缺失、副本内、返回 nil 或私密值）时不记录，不报错。原生读取经目标 `Client` 绑定（`ReadInteractionNPC`），客户端差异只在 `Mists/`、`Forever/`、`Retail/Client.lua`。
- 同一 NPC：新点与已有点同图且距离 ≤ 0.02 时，替换最近的那个点并更新观察时间；否则追加。每个 NPC 最多保留 5 个点，超出时丢弃最旧的点。
- `gossip` 不会覆盖已记录的更具体类别（同一 NPC 常先弹对话再打开商人窗口）。
- 写入合并到下一帧：同一帧内的多个事件只提交一次、只发一次变化通知。

### 保存结构（schema 13）

```lua
db.npcLocations = {
    version = 1,
    byNPC = {
        [npcID] = { name = "本地化名称", kind = "vendor",
            points = { { uiMapID = 85, x = 0.5123, y = 0.7001, observedAt = 1792339474, kind = "vendor" } } },
    },
}
```

迁移 13 在缺失时创建该表，已有表不覆盖。每次加载时做类型归一化：非法 NPC ID、坐标越界或缺少地图的点被丢弃，其余保留；超过 5 个点的按时间保留最新 5 个。

## 接口

### 服务（跨插件使用）

```lua
local descriptor = Core.Contracts:Resolve("npc.locations", { major = 1 })
local result, code = Core.Contracts:Call("MyAddon", descriptor, "FindOnMap", { uiMapID = 85, kinds = { "vendor" } })
```

服务由 Core 自身以 owner `YiboCore`、providerID `YiboCore:npc-locations`、`kind = "service"`、版本 `{ major = 1, minor = 0 }` 注册，在 `CORE_READY` 之后可解析。

| 方法 | 请求 | 返回 |
| --- | --- | --- |
| `Get` | `{ npcIDs, uiMapIDs? }` | `{ [npcID] = { name?, kind?, points = { { uiMapID, x, y, source, observedAt?, kind? } } } }`；没有位置的 NPC 不出现。`uiMapIDs` 只用于先加载这些地图的静态组 |
| `FindOnMap` | `{ uiMapID, npcIDs?, kinds? }` | 按 `npcID` 升序的列表 `{ { npcID, name?, kind?, points } }`，只含该地图上的点。`kinds` 按点的类别过滤；`npcIDs` 限定只查这些 NPC。缺少 `uiMapID` 返回 `nil, "invalid-map"` |
| `GetRevision` | `{}` | `{ revision }`；自采数据每次提交或清除时递增，供消费方失效缓存 |

变化通知：每次提交后 Core 调用 `Contracts:NotifyChanged`，消费方通过 `BUSINESS_CONTRACT_CHANGED` 收到 `{ npcIDs, uiMapIDs, revision }`（两个列表均升序）。

### Core 内部直接调用

`Core.NPCLocations:Get(request)`、`:FindOnMap(request)`、`:GetRevision()`（返回数字）与服务同义；另有：

| 方法 | 说明 |
| --- | --- |
| `Clear()` | 清空全部自采数据并丢弃待写入项；有数据时递增修订并通知。静态组不受影响 |
| `RegisterStaticGroup(uiMapID, loader)` | 登记某地图的静态数据加载函数。`loader()` 返回 `{ [npcID] = { kind?, points = { {x, y} 或 {x=, y=} } } }`；首次查询该地图时调用一次。同一地图换用另一函数返回 `nil, "static-group-conflict"` |
| `CountSelfCollected()` | 已自采的 NPC 数 |

返回值都是副本，修改不影响 Core 的存档。

## 默认与失败行为

- 没有数据时 `Get` 返回空表，`FindOnMap` 返回空列表，不是错误。
- 静态加载函数出错或返回非表时按空组处理，并且不会重复加载。
- Core 尚未就绪时不采集；服务尚未注册时 `Resolve` 返回 `nil, "unavailable"`，消费方按能力缺失处理，基础功能照常。

## 版本要求

```lua
if not (Core:CheckAPIVersion(16) and Core:HasCapability("npc-locations", 1)) then
    -- 提示升级 YiboCore，只停用依赖 NPC 位置的功能
end
local descriptor = Core.Contracts:Resolve("npc.locations", { major = 1 })
```

## 已接入

- YiboCrafting Mists 1.5.0／Forever 0.5.0（2026-12-18，离线通过，实机待验）：行动中心机会来源「本区商人在卖未学图纸」使用 `FindOnMap`、`Get`、`GetRevision` 与变化通知；`npc-locations:1` 为可选依赖，缺少时只提示「本区有商人」，不给坐标。
- YiboTaskHub 1.0（离线通过）：中枢左键地图标点时，对没有坐标的 NPC 用 `Get` 查位置。

计划中的消费方：YiboReputation 声望商人、YiboNPCInteract NPC 记录。各插件在后续阶段接入时更新本节和台账。

## 验证

- `lua YiboCore/_NonRelease/Tests/NPCLocationsSpec.lua`：按 Mists／Forever／Retail 三份真实清单启动，共 216 项。覆盖五个事件分别记录及类别、非生物 GUID 与读不到坐标时忽略、4 位小数、近点替换／远点与异图追加／上限 5／丢弃最旧、同帧合并写入与单次通知、`gossip` 不覆盖具体类别、`Get`／`FindOnMap`（`npcIDs`、`kinds`）／`GetRevision` 直接与服务调用、返回副本、静态组按需加载一次与自采优先、`Clear`、服务可解析与重复注册幂等、迁移 13 在新存档与已有存档上幂等、畸形表归一化，以及缺少 `GetPlayerMapPosition` 或 `C_Map` 时不记录。
- 实机待验：三端五类窗口的实际 GUID 与坐标、副本内无坐标、重载与完整退出后保存。

## 设置入口

「清除自采 NPC 位置…」放在 Core 设置「悬浮显示」页（`UI/AccountPages/SettingsFloating.lua`）底部的「数据」分区。Core 没有独立的账号级「数据与清理」页（角色页的「数据与缓存」只针对选中角色），而自采位置是悬浮显示与行动中心中枢共用的账号级数据，所以放在这里。按钮旁显示已记录的 NPC 数，没有数据时置灰；点击后经统一确认（`Core.ItemConfirmation`）再调用 `Clear()`。

## 尚未包含

- pfDB 静态表：行动中心 R2 生成。
