# 02 架构与 Core 协作

[返回索引](../README.md)

## 加载与身份

- 安装目录与技术名 `YiboUI`，`## RequiredDeps: YiboCore`，标题 `|cff20e070[Yibo]|r UI`。
- 按 [多版本目标规范 §2.1](../../Docs/多版本目标与发行标识规范.md)：源码默认 `YiboUI.toc` 只加载缺目标提示；目标清单 `YiboUI_Mists.toc`、`YiboUI_Forever.toc`；玩家包只输出所选目标的 `YiboUI.toc`。
- 存档 `YiboUIMistsDB` / `YiboUIForeverDB`，带目标标识，不跨端导入。
- 不注册 Slash 命令（设置入口走 Core 工作台）。如后续确需命令，按仓库规则申请三字母并登记。

## 目录

|目录|放什么|
|---|---|
|`Common/`|HUD 绘制、布局计算、场景状态机、区域管理、设置页、语言|
|`Mists/Target.lua`|身份校验、读数方式（可读数值）、职业资源映射、施法 API、原生框体名单|
|`Forever/Target.lua`|身份校验、读数方式（受限值直通原生 StatusBar）、职业资源映射、施法 API、原生框体名单|

两端差异只出现在 Target.lua，Common 只消费 Target 提供的稳定接口（例如 `Target:BindHealth(bar, unit)`）。

## 读数分级（两端核心差异）

探针证据见旧分支 13、14、15 号文档：Forever 的当前生命、资源、吸收、预疗在战斗内外都受限，只能原样交给原生 StatusBar；Mists 全部可读。

|能力|Mists|Forever|
|---|---|---|
|生命/资源条填充|可读值|受限值直通 `StatusBar:SetValue`，上限可读|
|数字文本|当前值、百分比|只用客户端允许的格式化（实测前不显示数字）|
|按血量判断（低血）|可用|**不可用**，不写任何依赖阈值的逻辑|
|吸收盾|可读值|后置，实测前不做|

Common 不得对 Forever 的读数做比较、运算、格式化或存档。

## Core 依赖（只用 main 上已有能力，MVP 不改 Core）

|能力|用途|
|---|---|
|API ≥ 16|基线|
|`localization:1`|双语|
|`settings-workbench:2`、`settings-entry:4`|设置页与入口|
|`addon-availability:1`|识别已加载的界面插件|
|`target-features:1`|目标功能门控|

HUD 的颜色在 YiboUI 内部定义，不依赖 `ui-theme`（`ui-theme` 只在旧分支上，未进 main）。以后要把 Yibo 窗口主题交给 Core 时，按 Core 收归流程另开任务。

## 生命周期

1. 校验实际客户端身份，失败即停，不写库。
2. 等 Core 就绪，检查 API 与能力；不足则提示升级 Core，不写库。
3. 读取档案，按使用方式创建 HUD（只创建一次，后续复用）。
4. 进入世界后执行区域识别（见 05），战斗中延后到脱战。
5. 切到“关闭”：隐藏 HUD、注销 HUD 事件、恢复本插件改过的原生框体。

初始化、事件、设置页注册必须可重复调用而不重复生效。
