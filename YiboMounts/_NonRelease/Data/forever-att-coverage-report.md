# Forever 坐骑 × ATT 覆盖报告（非发布研究材料）

生成：2026-12-12T18:26:27Z，工具 `YiboMounts/_NonRelease/Tools/att_forever_mount_report.py`。本文件和同目录 `forever-att-coverage.json` 只作目录生成前的研究依据，不是运行时数据，未修改插件代码或 Forever 目录。

## 数据来源与固定版本

- ATT：[ATTWoWAddon/AllTheThings@715ebd74ac58](https://github.com/ATTWoWAddon/AllTheThings/tree/715ebd74ac58b852ee6fe3d1162e8c69843ad45a)（完整 SHA `715ebd74ac58b852ee6fe3d1162e8c69843ad45a`），读取已编译库 `db/Camelot`（Forever）；`db/Vanilla` 与 `.contrib/.db/forever` 只用于解释缺口。
- 编译库用 Lua 5.1 加桩载入，加载错误 0 个；出现的构造器：Achievement, AchievementCriteria, Category, CharacterClass, CharacterUnlockSpell, CurrencyClass, CustomHeader, Encounter, Ensemble, Expansion, Exploration, Faction, Filter, FlightPath, HQT, Header, Instance, Item, ItemSource, Map, Mount, NPC, Object, PVPRank, Profession, Quest, QuestObjective, Recipe, Species, Spell, Title, Toy。坐骑只用 `mnt(spellID, {itemID=…})`（CreateMount）表示；编译后坐骑教学物品不会再以裸 `i(itemID)` 出现（本次核对，139 个客户端坐骑的教学物品在编译库中都没有作为普通 `i()` 出现）。
- wago.tools：build `1.60.1.71346`（与客户端样本 1.60.1 / 71346 完全一致），使用的表：Mount-zhCN, Mount-enUS, UiMap-zhCN, Creature-zhCN, ChrClasses-zhCN, Faction-zhCN, ItemEffect-zhCN, ItemXItemEffect-zhCN；Mount 表 144 行。
- 客户端：`_NonRelease/YiboProgressForeverProbe/Samples/2026-12-13-mountsources-summary.json`（probe 0.1.1 `/ypg mountsources`，project 18，zhCN），139 行；来源文字非空 0，描述非空 0。

## 许可

ATT 仓库 LICENSE 为 **MIT License**（Copyright (c) 2026 AllTheThings WoW Addon）。MIT 允许复制、修改与再分发，但要求在副本或实质部分中保留版权与许可声明。按本仓库约定：发布包不直接打包 ATT 原始数据；若以后从 ATT 生成目录，应生成为自有格式的事实（ID、类型、地点），保留来源固定提交，并在插件文档/致谢中附 MIT 声明，再决定是否需要在包内放 LICENSE 副本。

## 总数

| 项目 | 数量 |
| --- | ---: |
| 客户端坐骑（139 行样本） | 139 |
| ATT 覆盖（按 spellID） | 86 |
| 　其中单一来源 | 77 |
| 　其中多来源（ambiguous） | 9 |
| 缺失（ATT Forever 编译库无条目） | 53 |
| ATT 有、客户端无 | 0 |
| ATT `mnt()` 出现次数 / 不同 spellID | 104 / 86 |

### 已覆盖：ATT 顶层分类

| 顶层分类 | 坐骑数 |
| --- | ---: |
| 区域 | 74 |
| 地下城与团队副本 | 4 |
| 角色/职业 | 3 |
| PvP | 2 |
| 促销 | 2 |
| 资料片特色 | 1 |

### 已覆盖：推导来源类型（多来源按各类型分别计）

| 类型 | 坐骑数 |
| --- | ---: |
| 声望商人（`reputation_vendor`） | 59 |
| 商人（`vendor`） | 15 |
| 任务（`quest`） | 7 |
| 职业（`class_reward`） | 2 |
| PvP 商人（`pvp_vendor`） | 2 |
| 促销（`promotion`） | 2 |
| 首领掉落（`boss_drop`） | 1 |

### 缺失原因分组

| 原因 | 数量 |
| --- | ---: |
| Forever 新增、ATT 未收录（`forever_new_untracked`） | 20 |
| 仅经典旧世 ATT 有来源（`vanilla_only`） | 13 |
| 经典旧世即从未实装（`vanilla_nyi`） | 12 |
| ATT 源码已写但被注释（未开放/待上线）（`att_contrib_commented`） | 7 |
| 旧 ID、各库均未收录（`legacy_untracked`） | 1 |

## 139 个客户端坐骑明细

状态：covered＝ATT 恰有一处来源；ambiguous＝ATT 有多处来源（见“路径摘要”多条，用 ‖ 分隔）；missing＝ATT Forever 编译库没有该 spellID。

| spellID | mountID | 名称 | ATT 分类 | 路径摘要 | 关键 ID / 条件 | 状态 |
| ---: | ---: | --- | --- | --- | --- | --- |
| 458 | 6 | 棕马 | 区域·声望商人 | 卡利姆多 > 尘泥沼泽 > 商人 > NPC 4885 (Gregor MacVince <Horse Breeder>) ‖ 东部王国 > 艾尔文森林 > 商人 > NPC 384 (Katie Hunter <Horse Breeder>) ‖ 东部王国 > 希尔斯布莱德丘陵 > 商人 > NPC 2357 (Merideth Carlson <Horse Breeder>) ‖ 东部王国 > 湿地 > 商人 > NPC 1460 (Unger Statforth <Horse Breeder>) | item5656; npc4885; 声望暴风城崇拜; 联盟 ‖ item5656; npc384; 声望暴风城崇拜; 联盟 ‖ item5656; npc2357; 声望暴风城崇拜; 联盟 ‖ item5656; npc1460; 声望暴风城崇拜; 联盟 | ambiguous |
| 459 | 7 | 灰狼 | — | 经典旧世 ATT 归为从未实装 | 教学物品 1134 | missing |
| 468 | 8 | 白马 | — | 经典旧世 ATT 归为从未实装 | 无教学物品 | missing |
| 470 | 9 | 黑马 | 区域·声望商人 | 东部王国 > 湿地 > 商人 > NPC 1460 (Unger Statforth <Horse Breeder>) | item2411; npc1460; 声望暴风城崇拜; 联盟 | covered |
| 472 | 11 | 杂色马 | 区域·声望商人 | 卡利姆多 > 尘泥沼泽 > 商人 > NPC 4885 (Gregor MacVince <Horse Breeder>) ‖ 东部王国 > 艾尔文森林 > 商人 > NPC 384 (Katie Hunter <Horse Breeder>) ‖ 东部王国 > 希尔斯布莱德丘陵 > 商人 > NPC 2357 (Merideth Carlson <Horse Breeder>) ‖ 东部王国 > 湿地 > 商人 > NPC 1460 (Unger Statforth <Horse Breeder>) | item2414; npc4885; 声望暴风城崇拜; 联盟 ‖ item2414; npc384; 声望暴风城崇拜; 联盟 ‖ item2414; npc2357; 声望暴风城崇拜; 联盟 ‖ item2414; npc1460; 声望暴风城崇拜; 联盟 | ambiguous |
| 578 | 12 | 黑狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item1041; npc3362; 声望奥格瑞玛崇拜; 部落; awp16001 | covered |
| 579 | 13 | 赤狼 | — | 经典旧世 ATT 归为从未实装 | 无教学物品 | missing |
| 580 | 14 | 大型森林狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item1132; npc3362; 声望奥格瑞玛崇拜; 部落 | covered |
| 581 | 15 | 冬狼 | — | 经典旧世 ATT 归为从未实装 | 教学物品 1133 | missing |
| 5784 | 17 | 召唤地狱战马 | 区域·任务 / 角色/职业·职业 | 职业 术士 > 坐骑 ‖ 卡利姆多 > 贫瘠之地 > 任务 > 任务 4490 (Summon Felsteed (2/2)) | 职业术士 ‖ npc6251; quest4490; 职业术士 | ambiguous |
| 6648 | 18 | 栗色马 | 区域·声望商人 | 卡利姆多 > 尘泥沼泽 > 商人 > NPC 4885 (Gregor MacVince <Horse Breeder>) ‖ 东部王国 > 艾尔文森林 > 商人 > NPC 384 (Katie Hunter <Horse Breeder>) ‖ 东部王国 > 希尔斯布莱德丘陵 > 商人 > NPC 2357 (Merideth Carlson <Horse Breeder>) ‖ 东部王国 > 湿地 > 商人 > NPC 1460 (Unger Statforth <Horse Breeder>) | item5655; npc4885; 声望暴风城崇拜; 联盟 ‖ item5655; npc384; 声望暴风城崇拜; 联盟 ‖ item5655; npc2357; 声望暴风城崇拜; 联盟 ‖ item5655; npc1460; 声望暴风城崇拜; 联盟 | ambiguous |
| 6653 | 19 | 恐狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item5665; npc3362; 声望奥格瑞玛崇拜; 部落 | covered |
| 6654 | 20 | 棕狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item5668; npc3362; 声望奥格瑞玛崇拜; 部落 | covered |
| 6777 | 21 | 灰山羊 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 1261 (Veron Amberstill <Ram Breeder>) | item5864; npc1261; 声望铁炉堡崇拜; 联盟 | covered |
| 6896 | 22 | 黑山羊 | — | 经典旧世 ATT 归为从未实装 | 教学物品 5874 | missing |
| 6898 | 24 | 白山羊 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 1261 (Veron Amberstill <Ram Breeder>) | item5873; npc1261; 声望铁炉堡崇拜; 联盟 | covered |
| 6899 | 25 | 棕山羊 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 1261 (Veron Amberstill <Ram Breeder>) | item5872; npc1261; 声望铁炉堡崇拜; 联盟 | covered |
| 8394 | 26 | 条纹霜刃豹 | 区域·声望商人 | 卡利姆多 > 达纳苏斯 > 商人 > NPC 4730 (Lelanai <Saber Handler>) | item8631; npc4730; 声望达纳苏斯崇拜; 联盟 | covered |
| 8395 | 27 | 绿色迅猛龙 | 区域·声望商人 | 卡利姆多 > 杜隆塔尔 > 商人 > NPC 7952 (Zjolnir <Raptor Handler>) | item8588; npc7952; 声望暗矛巨魔崇拜; 部落 | covered |
| 8980 | 28 | 骸骨战马 | — | 经典旧世 ATT 归为从未实装 | 教学物品 8583 | missing |
| 10789 | 31 | 斑点霜刃豹 | 区域·声望商人 | 卡利姆多 > 达纳苏斯 > 商人 > NPC 4730 (Lelanai <Saber Handler>) | item8632; npc4730; 声望达纳苏斯崇拜; 联盟 | covered |
| 10790 | 32 | 黑纹虎 | — | 经典旧世 ATT 归为从未实装 | 教学物品 8630 | missing |
| 10793 | 34 | 条纹夜刃豹 | 区域·声望商人 | 卡利姆多 > 达纳苏斯 > 商人 > NPC 4730 (Lelanai <Saber Handler>) | item8629; npc4730; 声望达纳苏斯崇拜; 联盟 | covered |
| 10795 | 35 | 白色迅猛龙 | — | 经典旧世 ATT 归为从未实装 | 无教学物品 | missing |
| 10796 | 36 | 青色迅猛龙 | 区域·声望商人 | 卡利姆多 > 杜隆塔尔 > 商人 > NPC 7952 (Zjolnir <Raptor Handler>) | item8591; npc7952; 声望暗矛巨魔崇拜; 部落 | covered |
| 10799 | 38 | 紫色迅猛龙 | 区域·声望商人 | 卡利姆多 > 杜隆塔尔 > 商人 > NPC 7952 (Zjolnir <Raptor Handler>) | item8592; npc7952; 声望暗矛巨魔崇拜; 部落 | covered |
| 10873 | 39 | 红色机械陆行鸟 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 7955 (Milli Featherwhistle <Mechanostrider Merchant>) | item8563; npc7955; 声望诺莫瑞根流亡者崇拜; 联盟 | covered |
| 10969 | 40 | 蓝色机械陆行鸟 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 7955 (Milli Featherwhistle <Mechanostrider Merchant>) | item8595; npc7955; 声望诺莫瑞根流亡者崇拜; 联盟 | covered |
| 13819 | 41 | 军马 | 区域·任务 / 角色/职业·职业 | 职业 圣骑士 > 坐骑 ‖ 东部王国 > 暴风城 > 任务 > 任务 1661 (The Tome of Nobility) | 种族人类/矮人; 职业圣骑士 ‖ npc6171; quest1661; 种族人类/矮人; 职业圣骑士 | ambiguous |
| 15779 | 42 | 白色机械陆行鸟 | — | 经典旧世 ATT 有来源（区域 > 东部王国 > 丹莫罗），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 13326 | missing |
| 15780 | 43 | 绿色机械陆行鸟 | — | 经典旧世 ATT 归为从未实装 | 无教学物品 | missing |
| 16055 | 45 | 夜刃豹 | — | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 达纳苏斯），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 12303 | missing |
| 16056 | 46 | 霜刃豹 | — | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 达纳苏斯），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 12302 | missing |
| 16080 | 50 | 赤狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item12330; npc3362; 声望奥格瑞玛崇拜; 部落; u=2(从游戏中移除); rwp10400 | covered |
| 16081 | 51 | 冰狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item12351; npc3362; 声望奥格瑞玛崇拜; 部落; u=2(从游戏中移除); rwp10400 | covered |
| 16082 | 52 | 褐色马 | — | 经典旧世 ATT 有来源（区域 > 东部王国 > 艾尔文森林），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 12354,16339 | missing |
| 16083 | 53 | 白马 | — | 经典旧世 ATT 有来源（区域 > 东部王国 > 艾尔文森林），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 12353 | missing |
| 16084 | 54 | 杂斑红色迅猛龙 | — | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 杜隆塔尔），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 8586 | missing |
| 17229 | 55 | 冬泉霜刃豹 | 区域·声望商人 | 卡利姆多 > 冬泉谷 > 商人 > NPC 10618 (Rivern Frostwind <Wintersaber Trainer>) | item13086; npc10618; 声望冬刃豹训练师崇拜; 联盟 | covered |
| 17450 | 56 | 白色迅猛龙 | — | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 杜隆塔尔），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 13317 | missing |
| 17453 | 57 | 绿色机械陆行鸟 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 7955 (Milli Featherwhistle <Mechanostrider Merchant>) | item13321; npc7955; 声望诺莫瑞根流亡者崇拜; 联盟 | covered |
| 17454 | 58 | 未涂色的机械陆行鸟 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 7955 (Milli Featherwhistle <Mechanostrider Merchant>) | item13322; npc7955; 声望诺莫瑞根流亡者崇拜; 联盟 | covered |
| 17459 | 62 | 冰蓝色机械陆行鸟 | — | 经典旧世 ATT 有来源（区域 > 东部王国 > 丹莫罗），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 13327 | missing |
| 17460 | 63 | 霜山羊 | — | 经典旧世 ATT 有来源（区域 > 东部王国 > 丹莫罗），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 13329 | missing |
| 17461 | 64 | 黑山羊 | — | 经典旧世 ATT 有来源（区域 > 东部王国 > 丹莫罗），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 13328 | missing |
| 17462 | 65 | 红色骸骨军马 | 区域·声望商人 | 东部王国 > 提瑞斯法林地 > 商人 > NPC 4731 (Zachariah Post <Undead Horse Merchant>) | item13331; npc4731; 声望幽暗城崇拜; 部落 | covered |
| 17463 | 66 | 蓝色骸骨军马 | 区域·声望商人 | 东部王国 > 提瑞斯法林地 > 商人 > NPC 4731 (Zachariah Post <Undead Horse Merchant>) | item13332; npc4731; 声望幽暗城崇拜; 部落 | covered |
| 17464 | 67 | 棕色骸骨军马 | 区域·声望商人 | 东部王国 > 提瑞斯法林地 > 商人 > NPC 4731 (Zachariah Post <Undead Horse Merchant>) | item13333; npc4731; 声望幽暗城崇拜; 部落 | covered |
| 17465 | 68 | 绿色骸骨战马 | 区域·声望商人 | 东部王国 > 提瑞斯法林地 > 商人 > NPC 4731 (Zachariah Post <Undead Horse Merchant>) | item13334; npc4731; 声望幽暗城崇拜; 部落 | covered |
| 17481 | 69 | 瑞文戴尔的死亡战马 | 地下城与团队副本·首领掉落 | 副本 Stratholme > 后门 > 首领 Baron Rivendare [npc 10440] | item13335; npc10440 | covered |
| 18363 | 70 | 科多兽坐骑 | — | 经典旧世 ATT 归为从未实装 | 教学物品 14062 | missing |
| 18989 | 71 | 灰色科多兽 | 区域·声望商人 | 卡利姆多 > 莫高雷 > 商人 > NPC 3685 (Harb Clawhoof <Kodo Mounts>) | item15277; npc3685; 声望雷霆崖崇拜; 部落 | covered |
| 18990 | 72 | 棕色科多兽 | 区域·声望商人 | 卡利姆多 > 莫高雷 > 商人 > NPC 3685 (Harb Clawhoof <Kodo Mounts>) | item15290; npc3685; 声望雷霆崖崇拜; 部落 | covered |
| 18991 | 73 | 绿色科多兽 | — | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 莫高雷），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 15292 | missing |
| 18992 | 74 | 蓝色科多兽 | — | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 莫高雷），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 | 教学物品 15293 | missing |
| 22717 | 75 | 黑色战驹 | 区域·商人 | 东部王国 > 暴风城 > 商人 > NPC 12783 (Lieutenant Karter <Mount Vendor>) | item18241; npc12783; 价100金; 联盟 | covered |
| 22718 | 76 | 黑色作战科多兽 | 区域·商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 12796 (Raider Bork <War Mount Quartermaster> [WRATH+] / Raider Bork <Mount Quartermaster>) | item18247; npc12796; 部落 | covered |
| 22719 | 77 | 黑色作战机械陆行鸟 | 区域·商人 | 东部王国 > 暴风城 > 商人 > NPC 12783 (Lieutenant Karter <Mount Vendor>) | item18243; npc12783; 价100金; 联盟 | covered |
| 22720 | 78 | 黑色战羊 | 区域·商人 | 东部王国 > 暴风城 > 商人 > NPC 12783 (Lieutenant Karter <Mount Vendor>) | item18244; npc12783; 价100金; 联盟 | covered |
| 22721 | 79 | 黑色作战迅猛龙 | 区域·商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 12796 (Raider Bork <War Mount Quartermaster> [WRATH+] / Raider Bork <Mount Quartermaster>) | item18246; npc12796; 部落 | covered |
| 22722 | 80 | 红色骷髅战马 | 区域·商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 12796 (Raider Bork <War Mount Quartermaster> [WRATH+] / Raider Bork <Mount Quartermaster>) | item18248; npc12796; 部落 | covered |
| 22723 | 81 | 黑色战豹 | 区域·商人 | 东部王国 > 暴风城 > 商人 > NPC 12783 (Lieutenant Karter <Mount Vendor>) | item18242; npc12783; 价100金; 联盟 | covered |
| 22724 | 82 | 黑色战狼 | 区域·商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 12796 (Raider Bork <War Mount Quartermaster> [WRATH+] / Raider Bork <Mount Quartermaster>) | item18245; npc12796; 部落 | covered |
| 23161 | 83 | 召唤恐惧战马 | 地下城与团队副本·任务 | 副本 Dire Maul > 任务 > 任务 7631 (Dreadsteed of Xoroth) | npc14436; quest7631; 职业术士 | covered |
| 23214 | 84 | 战马 | 地下城与团队副本·任务 | 副本 Scholomance > 任务 > 任务 7647 (Judgment and Redemption) | npc928; quest7647; 联盟; 种族人类/矮人; 职业圣骑士 | covered |
| 23219 | 85 | 迅捷雾刃豹 | 区域·声望商人 | 卡利姆多 > 达纳苏斯 > 商人 > NPC 4730 (Lelanai <Saber Handler>) | item18767; npc4730; 声望达纳苏斯崇拜; 联盟 | covered |
| 23221 | 87 | 迅捷霜刃豹 | 区域·声望商人 | 卡利姆多 > 达纳苏斯 > 商人 > NPC 4730 (Lelanai <Saber Handler>) | item18766; npc4730; 声望达纳苏斯崇拜; 联盟 | covered |
| 23222 | 88 | 迅捷黄色机械陆行鸟 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 7955 (Milli Featherwhistle <Mechanostrider Merchant>) | item18774; npc7955; 声望诺莫瑞根流亡者崇拜; 联盟 | covered |
| 23223 | 89 | 迅捷白色机械陆行鸟 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 7955 (Milli Featherwhistle <Mechanostrider Merchant>) | item18773; npc7955; 声望诺莫瑞根流亡者崇拜; 联盟 | covered |
| 23225 | 90 | 迅捷绿色机械陆行鸟 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 7955 (Milli Featherwhistle <Mechanostrider Merchant>) | item18772; npc7955; 声望诺莫瑞根流亡者崇拜; 联盟 | covered |
| 23227 | 91 | 迅捷褐色马 | 区域·声望商人 | 卡利姆多 > 尘泥沼泽 > 商人 > NPC 4885 (Gregor MacVince <Horse Breeder>) ‖ 东部王国 > 艾尔文森林 > 商人 > NPC 384 (Katie Hunter <Horse Breeder>) ‖ 东部王国 > 希尔斯布莱德丘陵 > 商人 > NPC 2357 (Merideth Carlson <Horse Breeder>) | item18776; npc4885; 声望暴风城崇拜; 联盟 ‖ item18776; npc384; 声望暴风城崇拜; 联盟 ‖ item18776; npc2357; 声望暴风城崇拜; 联盟 | ambiguous |
| 23228 | 92 | 迅捷白马 | 区域·声望商人 | 卡利姆多 > 尘泥沼泽 > 商人 > NPC 4885 (Gregor MacVince <Horse Breeder>) ‖ 东部王国 > 艾尔文森林 > 商人 > NPC 384 (Katie Hunter <Horse Breeder>) ‖ 东部王国 > 希尔斯布莱德丘陵 > 商人 > NPC 2357 (Merideth Carlson <Horse Breeder>) | item18778; npc4885; 声望暴风城崇拜; 联盟 ‖ item18778; npc384; 声望暴风城崇拜; 联盟 ‖ item18778; npc2357; 声望暴风城崇拜; 联盟 | ambiguous |
| 23229 | 93 | 迅捷棕马 | 区域·声望商人 | 卡利姆多 > 尘泥沼泽 > 商人 > NPC 4885 (Gregor MacVince <Horse Breeder>) ‖ 东部王国 > 艾尔文森林 > 商人 > NPC 384 (Katie Hunter <Horse Breeder>) ‖ 东部王国 > 希尔斯布莱德丘陵 > 商人 > NPC 2357 (Merideth Carlson <Horse Breeder>) | item18777; npc4885; 声望暴风城崇拜; 联盟 ‖ item18777; npc384; 声望暴风城崇拜; 联盟 ‖ item18777; npc2357; 声望暴风城崇拜; 联盟 | ambiguous |
| 23238 | 94 | 迅捷棕山羊 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 1261 (Veron Amberstill <Ram Breeder>) | item18786; npc1261; 声望铁炉堡崇拜; 联盟 | covered |
| 23239 | 95 | 迅捷灰山羊 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 1261 (Veron Amberstill <Ram Breeder>) | item18787; npc1261; 声望铁炉堡崇拜; 联盟 | covered |
| 23240 | 96 | 迅捷白山羊 | 区域·声望商人 | 东部王国 > 丹莫罗 > 商人 > NPC 1261 (Veron Amberstill <Ram Breeder>) | item18785; npc1261; 声望铁炉堡崇拜; 联盟 | covered |
| 23241 | 97 | 迅捷蓝色迅猛龙 | 区域·声望商人 | 卡利姆多 > 杜隆塔尔 > 商人 > NPC 7952 (Zjolnir <Raptor Handler>) | item18788; npc7952; 声望暗矛巨魔崇拜; 部落 | covered |
| 23242 | 98 | 迅捷绿色迅猛龙 | 区域·声望商人 | 卡利姆多 > 杜隆塔尔 > 商人 > NPC 7952 (Zjolnir <Raptor Handler>) | item18789; npc7952; 声望暗矛巨魔崇拜; 部落 | covered |
| 23243 | 99 | 迅捷橙色迅猛龙 | 区域·声望商人 | 卡利姆多 > 杜隆塔尔 > 商人 > NPC 7952 (Zjolnir <Raptor Handler>) | item18790; npc7952; 声望暗矛巨魔崇拜; 部落 | covered |
| 23246 | 100 | 紫色骷髅战马 | 区域·声望商人 | 东部王国 > 提瑞斯法林地 > 商人 > NPC 4731 (Zachariah Post <Undead Horse Merchant>) | item18791; npc4731; 声望幽暗城崇拜; 部落 | covered |
| 23247 | 101 | 迅捷白色科多兽 | 区域·声望商人 | 卡利姆多 > 莫高雷 > 商人 > NPC 3685 (Harb Clawhoof <Kodo Mounts>) | item18793; npc3685; 声望雷霆崖崇拜; 部落 | covered |
| 23248 | 102 | 大型灰色科多兽 | 区域·声望商人 | 卡利姆多 > 莫高雷 > 商人 > NPC 3685 (Harb Clawhoof <Kodo Mounts>) | item18795; npc3685; 声望雷霆崖崇拜; 部落 | covered |
| 23249 | 103 | 大型棕色科多兽 | 区域·声望商人 | 卡利姆多 > 莫高雷 > 商人 > NPC 3685 (Harb Clawhoof <Kodo Mounts>) | item18794; npc3685; 声望雷霆崖崇拜; 部落 | covered |
| 23250 | 104 | 迅捷棕狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item18796; npc3362; 声望奥格瑞玛崇拜; 部落 | covered |
| 23251 | 105 | 迅捷森林狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item18797; npc3362; 声望奥格瑞玛崇拜; 部落 | covered |
| 23252 | 106 | 迅捷灰狼 | 区域·声望商人 | 卡利姆多 > 奥格瑞玛 > 商人 > NPC 3362 (Ogunaro Wolfrunner <Kennel Master>) | item18798; npc3362; 声望奥格瑞玛崇拜; 部落 | covered |
| 23338 | 107 | 迅捷雷刃豹 | 区域·声望商人 | 卡利姆多 > 达纳苏斯 > 商人 > NPC 4730 (Lelanai <Saber Handler>) | item18902; npc4730; 声望达纳苏斯崇拜; 联盟 | covered |
| 23509 | 108 | 霜狼嗥叫者 | PvP·PvP 商人 | 战场 > 奥特兰克山谷 > 商人 > NPC 13218 (Grunnda Wolfheart <Frostwolf Supply Officer>) | item19029; npc13218; 部落 | covered |
| 23510 | 109 | 雷矛军用坐骑 | PvP·PvP 商人 | 战场 > 奥特兰克山谷 > 商人 > NPC 13216 (Gaelden Hammersmith <Stormpike Supply Officer>) | item19030; npc13216; 联盟 | covered |
| 24242 | 110 | 拉扎什迅猛龙 | — | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/zul'gurub.lua | 教学物品 19872 | missing |
| 24252 | 111 | 迅捷祖利安猛虎 | — | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/zul'gurub.lua | 教学物品 19902 | missing |
| 25863 | 116 | 召唤黑色其拉作战坦克 | — | 经典旧世 ATT 归为从未实装 | 无教学物品 | missing |
| 25953 | 117 | 召唤蓝色其拉作战坦克 | — | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/temple of ahn'qiraj.lua | 教学物品 21218 | missing |
| 26054 | 118 | 召唤红色其拉作战坦克 | — | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/temple of ahn'qiraj.lua | 教学物品 21321 | missing |
| 26055 | 119 | 召唤黄色其拉作战坦克 | — | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/temple of ahn'qiraj.lua | 教学物品 21324 | missing |
| 26056 | 120 | 召唤绿色其拉作战坦克 | — | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/temple of ahn'qiraj.lua | 教学物品 21323 | missing |
| 26655 | 121 | 召唤黑色其拉作战坦克 | — | 经典旧世 ATT 归为从未实装 | 无教学物品 | missing |
| 30174 | 125 | 骑乘乌龟 | — | 经典旧世 ATT 有来源（促销 > 集换式卡牌游戏 > 坐骑），标记 u=1(从未实施 [NYI])，Forever ATT 未收录 | 教学物品 23720 | missing |
| 64659 | 311 | 毒皮暴掠龙 | 区域·声望商人 | 卡利姆多 > 安戈洛环形山 > 商人 > NPC 11701 (Mor'vek <Ravasaur Trainers>) | item46102; npc11701; 声望暴掠龙训练师崇拜; 部落 | covered |
| 436329 | 2864 | 金色猎豹 | — | 旧版 ID，有教学物品但 ATT 各库均未收录 | 教学物品 216570 | missing |
| 1277329 | 2918 | 绿色骷髅战马 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 265838 | missing |
| 1277330 | 2919 | 黑暗骷髅战马 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 265839 | missing |
| 1277336 | 2920 | 紫色骷髅战马 | 角色/职业·任务 | 任务 > 任务 99211 (An Epic Ride (Undead)) | item265840; npc4731; quest99211; 种族亡灵 | covered |
| 1279399 | 2923 | 召唤战马 | 区域·任务 | 东部王国 > 提瑞斯法林地 > 任务 > 任务 94971 (A Paladin's Steed) | npc246378; quest94971; 种族亡灵; 职业圣骑士 | covered |
| 1286011 | 2952 | 迅捷苍穹疾风陆行鸟 | 区域·商人 | 泽风岛 > 商人 > NPC 265756 (Genn Fairweather) | item269671; npc265756 | covered |
| 1286021 | 2953 | 迅捷帝王疾风陆行鸟 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 269673 | missing |
| 1286022 | 2954 | 迅捷风暴疾风陆行鸟 | 区域·商人 | 泽风岛 > 商人 > NPC 265756 (Genn Fairweather) | item269678; npc265756 | covered |
| 1286024 | 2955 | 苍穹疾风陆行鸟 | 区域·商人 | 泽风岛 > 商人 > NPC 265756 (Genn Fairweather) | item269681; npc265756 | covered |
| 1286025 | 2957 | 帝王疾风陆行鸟 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 269682 | missing |
| 1286026 | 2958 | 风暴疾风陆行鸟 | 区域·商人 | 泽风岛 > 商人 > NPC 265756 (Genn Fairweather) | item269683; npc265756 | covered |
| 1294897 | 2995 | 条纹晨刃豹 | 区域·声望商人 | 卡利姆多 > 达纳苏斯 > 商人 > NPC 4730 (Lelanai <Saber Handler>) | item274706; npc4730; 声望达纳苏斯崇拜; 联盟; awp16001 | covered |
| 1295387 | 2996 | 赭色骷髅战马 | 区域·声望商人 | 东部王国 > 提瑞斯法林地 > 商人 > NPC 4731 (Zachariah Post <Undead Horse Merchant>) | item274799; npc4731; 声望幽暗城崇拜; 部落; awp16001 | covered |
| 1295678 | 2997 | 赭色疾风陆行鸟 | 区域·商人 | 泽风岛 > 商人 > NPC 265756 (Genn Fairweather) | item274930; npc265756 | covered |
| 1295683 | 2998 | 迅捷赭色疾风陆行鸟 | 区域·商人 | 泽风岛 > 商人 > NPC 265756 (Genn Fairweather) | item274933; npc265756 | covered |
| 1296534 | 3001 | 召唤被遗忘者战马 | 地下城与团队副本·任务 | 副本 Scholomance > 任务 > 任务 97185 (Justice and Retribution) | npc246378; quest97185; 种族亡灵; 职业圣骑士 | covered |
| 1298450 | 3037 | 白色科多兽 | 区域·声望商人 | 卡利姆多 > 莫高雷 > 商人 > NPC 3685 (Harb Clawhoof <Kodo Mounts>) | item275993; npc3685; 声望雷霆崖崇拜; 部落; awp16001 | covered |
| 1298496 | 3038 | 黑色骸骨军马 | 区域·声望商人 | 东部王国 > 提瑞斯法林地 > 商人 > NPC 4731 (Zachariah Post <Undead Horse Merchant>) | item276063; npc4731; 声望幽暗城崇拜; 部落; awp16001 | covered |
| 1301636 | 3067 | 载货科多兽 | 资料片特色·声望商人 | 贸易物流 > 商人 > NPC 256736 (Huey Sunnydale <Mule Handler>) ‖ 贸易物流 > 商人 > NPC 256400 (Okamache <Kodo Handler>) | item262766; npc256736; 价货币3402×6000; 声望艾泽拉斯贸易局崇拜; 联盟 ‖ item262766; npc256400; 价货币3402×6000; 声望杜隆塔尔补给后勤部崇拜; 部落 | ambiguous |
| 1302661 | 3085 | 鬼灵熊 | — | ATT 源码已写但被注释（内容未开放/待上线）：zones/kalimdor/the barrens.lua | 教学物品 277718 | missing |
| 1303075 | 3089 | 淡紫色科多兽 | 区域·商人 | 卡利姆多 > 石爪山脉 > 商人 > NPC 269152 (Tylana Clawhoof <Kodo Mounts>) | item277960; npc269152; 部落 | covered |
| 1303215 | 3090 | 运货的科多兽 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 277984 | missing |
| 1309208 | 3111 | 天蓝傲爪 ✔ | 促销·促销 | 典藏版 > 魔兽世界：无限 > 英雄礼包 | item280544; u=3(战网点数) | covered |
| 1309268 | 3115 | 黑色典狱官刃豹坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280577 | missing |
| 1309270 | 3116 | 棕色典狱官刃豹坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280578 | missing |
| 1309271 | 3117 | 灰色典狱官刃豹坐骑 | 区域·声望商人 | 卡利姆多 > 冬泉谷 > 商人 > NPC 266861 (Nelanna Keeneye <Quartermaster>) | item280579; npc266861; 价200金; 声望守望者崇拜 | covered |
| 1309272 | 3118 | 白色典狱官刃豹坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280580 | missing |
| 1309346 | 3120 | 黑色魔暴龙坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280583 | missing |
| 1309347 | 3121 | 蓝色魔暴龙坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280584 | missing |
| 1309348 | 3122 | 绿色魔暴龙坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280585 | missing |
| 1309349 | 3123 | 紫色魔暴龙坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280586 | missing |
| 1309350 | 3124 | 白色魔暴龙坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280587 | missing |
| 1309377 | 3126 | 黑色德鲁伊驼鹿坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280600 | missing |
| 1309379 | 3127 | 白色德鲁伊驼鹿坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280601 | missing |
| 1309380 | 3128 | 绿色德鲁伊驼鹿坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280602 | missing |
| 1309381 | 3129 | 灰色德鲁伊驼鹿坐骑 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 280603 | missing |
| 1309405 | 3130 | 资深冒险者的忠诚伙伴 ✔ | 促销·促销 | 典藏版 > 魔兽世界：无限 > 史诗礼包 | item280611; u=3(战网点数) | covered |
| 1321200 | 3167 | 翠绿海龟 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 286724 | missing |
| 1321221 | 3168 | 绯红雄鸡 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 286727 | missing |
| 1321233 | 3169 | 鬼灵狼群 | — | Forever 新增 ID，ATT 尚未收录 | 教学物品 286756 | missing |

✔＝样本角色已收藏（mountID 3111、3130）。

## 缺失清单与可能原因

| spellID | mountID | 名称 | 英文名 | wago Flags | 教学物品 | 可能原因 |
| ---: | ---: | --- | --- | ---: | --- | --- |
| 459 | 7 | 灰狼 | Gray Wolf | 64 | 1134 | 经典旧世 ATT 归为从未实装 |
| 468 | 8 | 白马 | White Stallion | 64 | — | 经典旧世 ATT 归为从未实装 |
| 579 | 13 | 赤狼 | Red Wolf | 64 | — | 经典旧世 ATT 归为从未实装 |
| 581 | 15 | 冬狼 | Winter Wolf | 64 | 1133 | 经典旧世 ATT 归为从未实装 |
| 6896 | 22 | 黑山羊 | Black Ram | 64 | 5874 | 经典旧世 ATT 归为从未实装 |
| 8980 | 28 | 骸骨战马 | Skeletal Horse | 64 | 8583 | 经典旧世 ATT 归为从未实装 |
| 10790 | 32 | 黑纹虎 | Tiger | 64 | 8630 | 经典旧世 ATT 归为从未实装 |
| 10795 | 35 | 白色迅猛龙 | Ivory Raptor | 64 | — | 经典旧世 ATT 归为从未实装 |
| 15779 | 42 | 白色机械陆行鸟 | White Mechanostrider | 64 | 13326 | 经典旧世 ATT 有来源（区域 > 东部王国 > 丹莫罗），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 15780 | 43 | 绿色机械陆行鸟 | Green Mechanostrider | 64 | — | 经典旧世 ATT 归为从未实装 |
| 16055 | 45 | 夜刃豹 | Nightsaber | 64 | 12303 | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 达纳苏斯），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 16056 | 46 | 霜刃豹 | Frostsaber | 64 | 12302 | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 达纳苏斯），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 16082 | 52 | 褐色马 | Palomino Stallion | 64 | 12354,16339 | 经典旧世 ATT 有来源（区域 > 东部王国 > 艾尔文森林），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 16083 | 53 | 白马 | White Stallion | 64 | 12353 | 经典旧世 ATT 有来源（区域 > 东部王国 > 艾尔文森林），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 16084 | 54 | 杂斑红色迅猛龙 | Mottled Red Raptor | 64 | 8586 | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 杜隆塔尔），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 17450 | 56 | 白色迅猛龙 | Ivory Raptor | 64 | 13317 | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 杜隆塔尔），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 17459 | 62 | 冰蓝色机械陆行鸟 | Icy Blue Mechanostrider | 64 | 13327 | 经典旧世 ATT 有来源（区域 > 东部王国 > 丹莫罗），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 17460 | 63 | 霜山羊 | Frost Ram | 64 | 13329 | 经典旧世 ATT 有来源（区域 > 东部王国 > 丹莫罗），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 17461 | 64 | 黑山羊 | Black Ram | 64 | 13328 | 经典旧世 ATT 有来源（区域 > 东部王国 > 丹莫罗），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 18363 | 70 | 科多兽坐骑 | Riding Kodo | 64 | 14062 | 经典旧世 ATT 归为从未实装 |
| 18991 | 73 | 绿色科多兽 | Green Kodo | 64 | 15292 | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 莫高雷），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 18992 | 74 | 蓝色科多兽 | Teal Kodo | 64 | 15293 | 经典旧世 ATT 有来源（区域 > 卡利姆多 > 莫高雷），标记 rwp10400, u=2(从游戏中移除)，Forever ATT 未收录 |
| 24242 | 110 | 拉扎什迅猛龙 | Swift Razzashi Raptor | 64 | 19872 | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/zul'gurub.lua |
| 24252 | 111 | 迅捷祖利安猛虎 | Swift Zulian Tiger | 64 | 19902 | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/zul'gurub.lua |
| 25863 | 116 | 召唤黑色其拉作战坦克 | Summon Black Qiraji Battle Tank | 64 | — | 经典旧世 ATT 归为从未实装 |
| 25953 | 117 | 召唤蓝色其拉作战坦克 | Summon Blue Qiraji Battle Tank | 0 | 21218 | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/temple of ahn'qiraj.lua |
| 26054 | 118 | 召唤红色其拉作战坦克 | Summon Red Qiraji Battle Tank | 0 | 21321 | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/temple of ahn'qiraj.lua |
| 26055 | 119 | 召唤黄色其拉作战坦克 | Summon Yellow Qiraji Battle Tank | 0 | 21324 | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/temple of ahn'qiraj.lua |
| 26056 | 120 | 召唤绿色其拉作战坦克 | Summon Green Qiraji Battle Tank | 0 | 21323 | ATT 源码已写但被注释（内容未开放/待上线）：dungeons & raids/temple of ahn'qiraj.lua |
| 26655 | 121 | 召唤黑色其拉作战坦克 | Summon Black Qiraji Battle Tank | 64 | — | 经典旧世 ATT 归为从未实装 |
| 30174 | 125 | 骑乘乌龟 | Riding Turtle | 2112 | 23720 | 经典旧世 ATT 有来源（促销 > 集换式卡牌游戏 > 坐骑），标记 u=1(从未实施 [NYI])，Forever ATT 未收录 |
| 436329 | 2864 | 金色猎豹 | Golden Sabercat | 0 | 216570 | 旧版 ID，有教学物品但 ATT 各库均未收录 |
| 1277329 | 2918 | 绿色骷髅战马 | Green Skeletal Horse | 0 | 265838 | Forever 新增 ID，ATT 尚未收录 |
| 1277330 | 2919 | 黑暗骷髅战马 | Dark Skeletal Horse | 0 | 265839 | Forever 新增 ID，ATT 尚未收录 |
| 1286021 | 2953 | 迅捷帝王疾风陆行鸟 | Swift Regal Galestrider | 0 | 269673 | Forever 新增 ID，ATT 尚未收录 |
| 1286025 | 2957 | 帝王疾风陆行鸟 | Regal Galestrider | 0 | 269682 | Forever 新增 ID，ATT 尚未收录 |
| 1302661 | 3085 | 鬼灵熊 | Spectral Bear | 0 | 277718 | ATT 源码已写但被注释（内容未开放/待上线）：zones/kalimdor/the barrens.lua |
| 1303215 | 3090 | 运货的科多兽 | Caravan Kodo | 0 | 277984 | Forever 新增 ID，ATT 尚未收录 |
| 1309268 | 3115 | 黑色典狱官刃豹坐骑 | Black Warden Saber Mount | 64 | 280577 | Forever 新增 ID，ATT 尚未收录 |
| 1309270 | 3116 | 棕色典狱官刃豹坐骑 | Brown Warden Saber Mount | 64 | 280578 | Forever 新增 ID，ATT 尚未收录 |
| 1309272 | 3118 | 白色典狱官刃豹坐骑 | White Warden Saber Mount | 64 | 280580 | Forever 新增 ID，ATT 尚未收录 |
| 1309346 | 3120 | 黑色魔暴龙坐骑 | Black Devilsaur Mount | 64 | 280583 | Forever 新增 ID，ATT 尚未收录 |
| 1309347 | 3121 | 蓝色魔暴龙坐骑 | Blue Devilsaur Mount | 64 | 280584 | Forever 新增 ID，ATT 尚未收录 |
| 1309348 | 3122 | 绿色魔暴龙坐骑 | Green Devilsaur Mount | 64 | 280585 | Forever 新增 ID，ATT 尚未收录 |
| 1309349 | 3123 | 紫色魔暴龙坐骑 | Purple Devilsaur Mount | 64 | 280586 | Forever 新增 ID，ATT 尚未收录 |
| 1309350 | 3124 | 白色魔暴龙坐骑 | White Devilsaur Mount | 64 | 280587 | Forever 新增 ID，ATT 尚未收录 |
| 1309377 | 3126 | 黑色德鲁伊驼鹿坐骑 | Black Druid Moose Mount | 64 | 280600 | Forever 新增 ID，ATT 尚未收录 |
| 1309379 | 3127 | 白色德鲁伊驼鹿坐骑 | White Druid Moose Mount | 64 | 280601 | Forever 新增 ID，ATT 尚未收录 |
| 1309380 | 3128 | 绿色德鲁伊驼鹿坐骑 | Green Druid Moose Mount | 64 | 280602 | Forever 新增 ID，ATT 尚未收录 |
| 1309381 | 3129 | 灰色德鲁伊驼鹿坐骑 | Gray Druid Moose Mount | 64 | 280603 | Forever 新增 ID，ATT 尚未收录 |
| 1321200 | 3167 | 翠绿海龟 | Verdant Sea Turtle | 64 | 286724 | Forever 新增 ID，ATT 尚未收录 |
| 1321221 | 3168 | 绯红雄鸡 | Crimson Rooster | 64 | 286727 | Forever 新增 ID，ATT 尚未收录 |
| 1321233 | 3169 | 鬼灵狼群 | Spectral Wolf Pack | 1088 | 286756 | Forever 新增 ID，ATT 尚未收录 |

## 数据质量备注

- 客户端 `C_MountJournal` 在 build 71346 对全部 139 只返回空来源文字和空描述；wago Mount 表 `SourceText_lang` / `Description_lang` 同样为空，`SourceTypeEnum` 全为 -1，而客户端 `sourceType` 只对 spell 470（=3）与 30174（=9）非零。客户端来源字段不可作为来源依据。
- wago `Flags` 分布：已覆盖 {'0': 72, '4': 8, '64': 6}；缺失 {'0': 11, '1088': 1, '2112': 1, '64': 40}。缺失项明显集中于 Flags=64，但字段语义未经验证，报告不据此下结论。
- wago Mount 表比客户端多 5 行（客户端未返回）：1290805/2971 Translocation；1292482/2978 迅捷海加尔雄鹿；1309246/3112 [PH] Purple Prideclaw；1309248/3113 [PH] Brown Prideclaw；1309250/3114 [PH] White Blue Prideclaw。其中 [PH] 为占位名。
- 客户端存在同名不同 ID：白马×2（468,16083）；赤狼×2（579,16080）；黑山羊×2（6896,17461）；白色迅猛龙×2（10795,17450）；绿色机械陆行鸟×2（15780,17453）；紫色骷髅战马×2（23246,1277336）；召唤黑色其拉作战坦克×2（25863,26655）。目录必须以 spellID/mountID 为键，不能以名称匹配。
- 名称解析：区域名来自 wago UiMap zhCN；ATT 头部名优先 ATT zhCN 本地化，缺失时用工具内置的暴雪界面常量译名；该 build 的 wago Creature 表只含少量生物，NPC/任务/首领名大多取自 ATT contrib 源码注释（英文），仍需人工译名或客户端取名。
- ATT 多来源（ambiguous）多为同一坐骑由多个阵营/主城商人出售，属于正常多来源，不是数据冲突；目录生成时应保留全部来源或按阵营拆分。
- ATT 中 `u`（不可获得阶段）与 `awp/rwp`（新增/移除补丁）标记已原样记录在 JSON `markers`；Forever 特有新增条目多带 `awp=16001`。
- 已覆盖但带 `u` 标记（ATT 认为不可获得/付费等）的坐骑，目录生成时不能直接标为可获得：16080 赤狼（u=2(从游戏中移除); rwp10400）；16081 冰狼（u=2(从游戏中移除); rwp10400）；1309208 天蓝傲爪（u=3(战网点数)）；1309405 资深冒险者的忠诚伙伴（u=3(战网点数)）。

## 复现

```
python YiboMounts/_NonRelease/Tools/att_forever_mount_report.py --sha 715ebd74ac58b852ee6fe3d1162e8c69843ad45a --build 1.60.1.71346
```

缓存目录 `YiboMounts/_NonRelease/Data/att-cache/`（已在 `YiboMounts/.gitignore` 忽略）；加 `--offline` 只用缓存。
