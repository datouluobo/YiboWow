# TargetFeatures：按目标逐个检查 Core（离线）

2026-12-04 建立。本目录只有离线工具，没有游戏 TOC，不部署到客户端。

- `Spec.lua`：依次用 `YiboCore_Forever.toc`、`YiboCore_Mists.toc`、`YiboCore_Mainline.toc` 这三个真实清单，在模拟客户端中加载 Core，检查以下内容：
  - 已注册的档案字段和数据域与 `Expected/<Target>.lua` 完全一致；
  - 所有声明了 `requires` 的字段，在本目标都满足功能声明；
  - 各目标副专业条目都有对应字段，或者因功能或数据域不存在而缺席；
  - `YiboCore/Docs/各客户端版本功能清单.md` 与三份 `Target.lua` 双向一致；
  - Forever 和 Retail 没有考古，Retail 没有急救；
  - 目标数据文件不是互相复制；
  - 已保存的列设置读取时忽略不存在的字段，但设置本身保留；
  - Forever 能按采集到的数据动态生成副专业列，重载后仍在。
- `Expected/<Target>.lua`：各目标的预期基线。**改功能声明或字段时，同时更新文档、`Target.lua` 和这里。**
- 运行：在仓库根目录执行 `lua _NonRelease/TargetFeatures/Spec.lua`。配套的静态检查是 `python Tools/Check-TargetFeatures.py`，Core 统一构建器的 `-ValidateOnly` 会自动运行它。

所有数据都在内存中，不读取或修改玩家的 WTF。离线通过不代表实机通过。
