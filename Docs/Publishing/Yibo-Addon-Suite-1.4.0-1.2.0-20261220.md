# Yibo Addon Suite Mists 1.4.0 / Forever 1.2.0 发布记录

日期：2026-12-20。状态：**已上传 CurseForge**（HTTP 200），等待 CF 审核；审核通过后自动发布（releaseType=release，isMarkedForManualRelease=false）。Wago 未发布。

## 产物

| 目标 | 文件 | 组件 | 大小 | ZIP SHA256 | CF Game Version | CF 文件 ID |
| --- | --- | --- | --- | --- | --- | --- |
| Mists | `Builds/Yibo-Addon-Suite-mists-v1.4.0.zip` | 16 | 27846024 | `abc9b84a243c1f3a646af0725cc56aae3507378f00ee6228838fae0da8b8a569` | 5.5.4 | 10466754 |
| Forever | `Builds/Yibo-Addon-Suite-forever-v1.2.0.zip` | 16 | 26949693 | `c4e40c4aa0ea8e3ada270ad5af9d49a749a8e0af0483ef58093f76c9d114ccaf` | 1.60.1 | 10466757 |

- CF 项目：1750521（slug `yibocore-for-mop-account-qol-addons`）。
- 源码快照摘要：Mists `b25a32f3ba5fb7ecccb971c62e70c02f8b082c432a124bb73687ad6b9344dab0`，Forever `d095c903eedd420647bbc16e8b3aa6b1ec0bd9f575d448d6ed73057fad3ab96a`。
- 发布资料：`YiboCore for MoP/Releases/mists-v1.4.0/`、`forever-v1.2.0/`（提交 05c3cb0）。组件版本见各自 `CHANGELOG.md`。
- 本批新组件：YiboAutoOpen 1.2.13 / 0.1.6，YiboNPCInteract 4.0.8 / 1.0.6。
- 排除的改名过渡旧目录：Mists YiboHunterPets→YiboBeastPaths、YiboNPCInteract→YiboQuestBlocker；Forever YiboNPCInteract→YiboQuestBlocker。

## 上传方式

`curseforge-release-publish.yml` 不支持整合包，本次在本机用 `CURSEFORGE_API_TOKEN` 直接调用 `https://wow.curseforge.com/api/projects/1750521/upload-file`。元数据格式与 `Publish-CurseForgePackage.ps1` 相同；changelog 使用各目标 `CURSEFORGE_CHANGELOG.md`（组件版本表，沿用 2026-11-22 整合包做法）。

## 检查

- 打包前双端 `Build-Suite.ps1 -ValidateOnly` 通过（FullBuildReady=True）；正式构建内置逐文件 ZIP 校验通过。
- 未做实机验证；CF 同时管理整合包与单体的行为仍未验证（见 INSTALL）。
