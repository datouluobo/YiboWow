# 猎宠图志、幻化助手与坐骑图鉴玩家包（2026-12-26）

源码 `04c9aac`，本轮功能用户实测通过，统一构建、包内版本、更新说明及 ZIP 完整性检查通过。已对照本机归档的猎宠双端 2.0.1、幻化三端和坐骑无限端旧包检查覆盖后残留清单。猎宠无限端缺旧包。未验证实际安装、退出恢复与渠道更新。以下为本地构建记录，渠道结果另记。

| 玩家包 | 最低 Core API | SHA256 |
| --- | --- | --- |
| YiboHunterPets-forever-v1.1.1.zip | 15 | ad131efecf5667fe51b35ad3975c965617853eaec37698530ae13f444420bf10 |
| YiboHunterPets-mists-v2.1.1.zip | 14 | bf479c718b2d04fc12296dbd540a2c363776b831a0e8e5d54b8a434f9fef93c7 |
| YiboHunterPets-retail-v2.1.1.zip | 14 | 607450f06ec53568a063c4dd988ad8b8ce8d71871f74561982da9186a26921d3 |
| YiboMounts-forever-v0.3.2.zip | 15 | ffe246ac86a196e5e902b6f501eae32faea65f520a91c095762063e18237c3f1 |
| YiboTransmog-forever-v0.3.1.zip | 15 | 45e852037cce411a69e48d069b1fa1a4e1db7311f2e07ea90977e6836c9c95b4 |
| YiboTransmog-mists-v0.2.1.zip | 15 | e154f56180d2ee11fa5115a55e1f6293b648f0cf89ab5fc6c7b5e7239d2dcceb |
| YiboTransmog-retail-v0.2.1.zip | 15 | 293619ea9dddf75e01d47edefc5714dd7642fa1f4eab1c5aa7258810fa59137d |

## YiboHunterPets Forever 1.1.1


### Improved

- Beast tooltips make it easier to spot pets you already own.
- Find unlearned wild skills in the By zone tab.

---


### 优化

- 优化野兽提示，已拥有的宠物更容易辨认。
- 在「按区域」中查看尚未学习的野外技能。

## YiboHunterPets Mists 2.1.1


### Improved

- Beast tooltips make it easier to spot pets you already own.
- Compare matching pets across all hunters and see display IDs in pet details.

---


### 优化

- 优化野兽提示，已拥有的宠物更容易辨认。
- 在「全部猎人」中对照同外观宠物，详情可查看外观 ID。

## YiboHunterPets Retail 2.1.1


### Improved

- Beast tooltips make it easier to spot pets you already own.
- Compare matching pets across all hunters and see display IDs in pet details.

---


### 优化

- 优化野兽提示，已拥有的宠物更容易辨认。
- 在「全部猎人」中对照同外观宠物，详情可查看外观 ID。

## YiboMounts Forever 0.3.2


### Improved

- Shortened vendor hints for the Brown Horse and other mounts to reduce wrapping.
- Vendor hints group sellers and show only sources for your faction.

---


### 优化

- 缩短棕马等坐骑的商人提示，减少换行。
- 合并同一坐骑的商人，只显示本阵营可用的来源。

## YiboTransmog Forever 0.3.1


### Improved

- Move gear badges in settings and spot new looks, shared looks and collected sources.
- Daily collection history separates total entries, new looks and new sources.

### Fixed

- Fixed gear badges in DungeonsForever appearing only after hovering.

---


### 优化

- 装备角标区分新外观、同外观和已收集来源，可在设置中切换位置。
- 入藏记录按天列出总数、新外观和新来源。

### 修复

- 修复无限副本手册中部分装备需鼠标划过才显示角标的问题。

## YiboTransmog Mists 0.2.1


### Improved

- Move gear badges in settings and spot new looks, shared looks and collected sources.
- Daily collection history separates total entries, new looks and new sources.

### Fixed

- Fixed inconsistent collection badges on some gear.

---


### 优化

- 装备角标区分新外观、同外观和已收集来源，可在设置中切换位置。
- 入藏记录按天列出总数、新外观和新来源。

### 修复

- 修复部分装备的收藏角标显示不稳定的问题。

## YiboTransmog Retail 0.2.1


### Improved

- Move gear badges in settings and spot new looks, shared looks and collected sources.
- Daily collection history separates total entries, new looks and new sources.

### Fixed

- Fixed inconsistent collection badges on some gear.

---


### 优化

- 装备角标区分新外观、同外观和已收集来源，可在设置中切换位置。
- 入藏记录按天列出总数、新外观和新来源。

### 修复

- 修复部分装备的收藏角标显示不稳定的问题。

## 2026-12-26 渠道回执

CurseForge 通过 Publish-CurseForgePackage.ps1 上传，7 个文件均返回 HTTP 200，SHA256 与上表相符，release，审核通过后自动发布。公开文件页脚本请求为 HTTP 403，尚未核实公开下载。配套 Core 公开列表已有三端 API16。

| 玩家包 | 项目 | 游戏版本 | CF 文件 |
| --- | --- | --- | --- |
| YiboHunterPets-forever-v1.1.1.zip | 1575919 | 1.60.1 | [10604729](https://www.curseforge.com/wow/addons/yibobeastpaths/files/10604729) |
| YiboHunterPets-mists-v2.1.1.zip | 1575919 | 5.5.4 | [10604730](https://www.curseforge.com/wow/addons/yibobeastpaths/files/10604730) |
| YiboHunterPets-retail-v2.1.1.zip | 1575919 | 12.1.7 | [10604732](https://www.curseforge.com/wow/addons/yibobeastpaths/files/10604732) |
| YiboMounts-forever-v0.3.2.zip | 1691244 | 1.60.1 | [10604734](https://www.curseforge.com/wow/addons/yibomounts/files/10604734) |
| YiboTransmog-forever-v0.3.1.zip | 1865770 | 1.60.1 | [10604735](https://www.curseforge.com/wow/addons/yibotransmog-transmog-collection/files/10604735) |
| YiboTransmog-mists-v0.2.1.zip | 1865770 | 5.5.4 | [10604736](https://www.curseforge.com/wow/addons/yibotransmog-transmog-collection/files/10604736) |
| YiboTransmog-retail-v0.2.1.zip | 1865770 | 12.1.7 / 12.2.0 | [10604737](https://www.curseforge.com/wow/addons/yibotransmog-transmog-collection/files/10604737) |

Wago 7 包预检均因缺少项目映射停止，未发出上传请求。作者 datouluobo 的公开列表未见这三个项目，需取得对应项目 ID 和 slug。
