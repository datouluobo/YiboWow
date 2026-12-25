# Yibo UI · 设计索引

分支 `yiboui-redesign`，2026-12-25 重写。旧分支 `codex/yiboui` 的文档和代码、本分支 6d1b1b2 的 HUD 方案全部作废，不作依据。

## 一句话

功能全用现有插件，Yibo UI 只负责让它们**看起来像一家人**：统一配色、材质、边框和字体。

## 阅读顺序

1. [定位与边界](Docs/01-定位与边界.md)
2. [产品形态与架构](Docs/02-产品形态与架构.md)
3. [Yibo 风格规范](Docs/03-风格规范.md)
4. [适配器规范](Docs/04-适配器规范.md)
5. [Forever 首版适配清单](Docs/05-Forever首版适配清单.md)
6. [设置页、套用与还原](Docs/06-设置页套用与还原.md)
7. [里程碑与实机验收](Docs/07-里程碑与实机验收.md)
8. [EllesmereUI 外观接入](Docs/08-EllesmereUI外观接入.md)

## 已拍板（2026-12-25）

- 不做整套 UI，不自绘单位框、动作条等任何功能组件。
- 保留各插件的功能、交互和布局，只统一外观。
- 先只做 Forever 一端，验证通过再推广到 Mists、Retail。

## 当前状态（2026-12-26，Forever 0.1.2）

|项目|状态|
|---|---|
|C EllesmereUI 外观（revision 3：圆角、图标圆角、姓名板/数据条材质、团队目标高亮、聊天底色随底板；已套用的登录时自动升级）|代码完成，离线自检 252 项通过，**实机待验**（07「0.1.2 EllesmereUI 外观（C）实机清单」）；调研与映射见 Docs/08|
|实机已过（2026-12-26 用户）|Details 与 Questie 套用、两项深度皮肤、底板三档|
|M0 骨架（清单、身份校验、Core 检查、存档、LSM 素材、设置页）|代码完成，离线自检通过，**实机待验**|
|M1 三个适配器（Details skin、Questie config、EllesmereUI config）|代码完成；0.1.0 实机套用三项无报错（05 末尾），其余**实机待验**|
|A 底板三档（深色／浅透／无底，设置页即时切换）|代码完成，离线自检通过，**实机待验**|
|B 深度皮肤（overlay：Questie 追踪框、Details）|代码完成，离线自检通过，**实机待验**；与 A 一起测（07「0.1.1 A＋B 实机清单」）|
|统一构建器 `-ValidateOnly`（YiboUI / Forever 0.1.2）|通过|
|发布|未发布；ReleaseProfiles 状态 `forever-0.1.2-eui-look-unreleased-client-pending`|

- 离线自检：仓库根目录运行 `lua YiboUI/_NonRelease/Spec.lua`（本机 `C:\Program Files (x86)\Lua\5.1\lua.exe`）。离线结果不代替实机验收（07）。
- 重新生成条材质：`python YiboUI/_NonRelease/GenerateMedia.py`。
- 深度皮肤是独立的两行（「Questie 任务追踪 · 深度皮肤」「Details! 伤害统计 · 深度皮肤」），可单独套用/还原；Details 深度皮肤只作用于已切到 Yibo 皮肤的窗口。
- 已知限制：
  - 不内置中文字体，中文用游戏字体；`Yibo 数字` 只用于数字。
  - EllesmereUI 的字体不改（原因见 05）；边框样式/粗细、图标形状、账号级的鼠标提示与窗口皮肤也不改（原因见 08 §5）。
  - YiboUI 未登记在 Core 的 Forever 插件目录（`YiboCore/Forever/Metadata.lua`）里，Core 会拒绝它的设置入口（小地图／Broker／内置条），所以只能从 Yibo 设置左侧导航进入 Yibo UI 页。登记需要改 Core，不在本次范围；代码在登记后会自动注册入口（三个通道默认关闭）。
  - 不注册 Slash 命令。
