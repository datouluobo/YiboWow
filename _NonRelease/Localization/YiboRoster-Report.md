# Core 系列本地化静态检查

范围：TOC 实际加载的 Lua；排除注释、非发布文件和语言资源。候选项需要人工判断，布局风险不代表已确认缺陷。

Core 中文资源 763 项；缺英文 0；未知 key 0；格式参数不一致 0；重复 key 0。

| 插件 | 发布 Lua | 硬编码候选 | Core 语言引用 |
|---|---:|---:|---:|
| YiboRoster | 19 | 0 | 5 |

区域覆盖度须按验收清单加权评估；上表字符串数量不是覆盖百分比。

## 资源问题

- missingEnglish: []
- extraEnglish: []
- duplicateKeys: []
- formatMismatch: []
- unknownKeys: []

## 硬编码候选

无中文硬编码候选。

## 缺目标提示（规则豁免）

规则：`<Addon>/Common/TocHint.lua` 仅由默认 `<Addon>.toc` 加载（且该 TOC 只加载此文件、未声明 Hint 以外的目标），代码与统一模板一致时整体豁免；见 `Docs/多版本目标与发行标识规范.md` §2.2。

- `YiboRoster/Common/TocHint.lua`

## 已审查例外


## 静态目录人工核对

核对稳定 ID、显示名称资源及动态 API 名称边界：

- `YiboRoster/Forever/Catalog.lua`

## 固定尺寸布局人工复核

逐项结合英文预览检查自然宽度、换行与高度；实际客户端才可确认通过。

- `YiboRoster/Forever/CellEditor.lua:57`
- `YiboRoster/Forever/CellEditor.lua:174`
- `YiboRoster/Forever/CellEditor.lua:188`
- `YiboRoster/Forever/CellEditor.lua:221`
- `YiboRoster/Forever/ConditionEditor.lua:123`
- `YiboRoster/Forever/ConditionEditor.lua:249`
- `YiboRoster/Forever/ConditionEditor.lua:309`
- `YiboRoster/Forever/ConditionEditor.lua:375`
- `YiboRoster/Forever/DetailPanel.lua:44`
- `YiboRoster/Forever/DetailPanel.lua:49`
- `YiboRoster/Forever/DetailPanel.lua:65`
- `YiboRoster/Forever/DetailPanel.lua:66`
- `YiboRoster/Forever/PlanPage.lua:73`
- `YiboRoster/Forever/PlanPage.lua:83`
- `YiboRoster/Forever/ResultGrid.lua:66`
- `YiboRoster/Forever/ResultGrid.lua:109`
- `YiboRoster/Forever/SavedList.lua:26`
- `YiboRoster/Forever/Suggestions.lua:137`
- `YiboRoster/Forever/Widgets.lua:98`
- `YiboRoster/Forever/Widgets.lua:99`
- `YiboRoster/Forever/Widgets.lua:100`
- `YiboRoster/Forever/Widgets.lua:101`
- `YiboRoster/Forever/Widgets.lua:103`
- `YiboRoster/Forever/Widgets.lua:279`
