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

Wago 项目由作者在后台创建，项目映射见 `Tools/WagoProjects.psd1`。自动上传工作流已成功发布 6 个包：HunterPets Mists／Retail／Forever、Mounts Forever、Transmog Forever／Mists（发布工作流分别为 51825414529、51825418208、51826039308、51825422578、51825426619、51825430251）。HunterPets Forever 的首次候选任务卡在 checkout，取消后重建并成功发布；旧任务 51824947899 已取消。

Transmog Retail 0.2.1 未上传：Wago 项目已存在同版本的 Mists 发布，发布脚本按项目级版本重复规则阻止上传（工作流 51825434250）。需决定如何给同一 Wago 项目安排不同客户端包的唯一版本，再补发 Retail；未绕过重复保护。

2026-12-26 补发 YiboTransmog Retail 0.2.2，仅发布 Wago；CurseForge 继续保持 0.2.1。正式服包只声明 12.1.7（Interface 120107），12.2.0 待正式客户端更新后再评估。统一构建器验证和打包通过，包 SHA256 `0b05ec94590df8350b4b94a1c8053e126186b1a29192cb909c47f7d18d6a3fa5`，源码提交 `5f0d247dde0b1798a6efb3ec62852ecacc292965`，Wago 上传工作流 51829023955 成功。
