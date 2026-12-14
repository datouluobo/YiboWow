# Core 系列本地化静态检查

范围：TOC 实际加载的 Lua；排除注释、非发布文件和语言资源。候选项需要人工判断，布局风险不代表已确认缺陷。

Core 中文资源 597 项；缺英文 0；未知 key 0；格式参数不一致 0；重复 key 0。

| 插件 | 发布 Lua | 硬编码候选 | Core 语言引用 |
|---|---:|---:|---:|
| YiboNPCInteract | 25 | 0 | 103 |

区域覆盖度须按验收清单加权评估；上表字符串数量不是覆盖百分比。

## 资源问题

- missingEnglish: []
- extraEnglish: []
- duplicateKeys: []
- formatMismatch: []
- unknownKeys: []

## 硬编码候选

无中文硬编码候选。

## 已审查例外

- `YiboNPCInteract/Common/TocHint.lua:3` Missing-target hint uses client language before Core can initialize.
- `YiboNPCInteract/Mists/Migrations.lua:109` Legacy levelOp value read only while migrating saved settings; preserve the stored token.
- `YiboNPCInteract/Mists/Migrations.lua:111` Legacy levelOp value read only while migrating saved settings; preserve the stored token.
- `YiboNPCInteract/Mists/Migrations.lua:113` Legacy levelOp value read only while migrating saved settings; preserve the stored token.
- `YiboNPCInteract/Mists/Migrations.lua:115` Legacy levelOp value read only while migrating saved settings; preserve the stored token.

## 静态目录人工核对

核对稳定 ID、显示名称资源及动态 API 名称边界：

- `YiboNPCInteract/Common/NPCCatalog.lua`

## 固定尺寸布局人工复核

逐项结合英文预览检查自然宽度、换行与高度；实际客户端才可确认通过。

- `YiboNPCInteract/Common/AccountPage.lua:381`
- `YiboNPCInteract/Common/AccountPage.lua:387`
- `YiboNPCInteract/Common/AccountPage.lua:415`
- `YiboNPCInteract/Common/AccountPage.lua:431`
- `YiboNPCInteract/Common/AccountPage.lua:451`
- `YiboNPCInteract/Common/AccountPage.lua:457`
