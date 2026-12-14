# TocHintCheck（离线检查，非游戏探针）

用来检查各插件的缺目标提示 `<Addon>/Common/TocHint.lua`。这里只有离线测试夹具，没有 TOC，不联接到客户端（见《非发布探针命名与组织规范》：“离线测试夹具……按其所属测试/验证分类存放”）。规则见 `Docs/多版本目标与发行标识规范.md` §2.2。

| 文件 | 内容 | 运行（仓库根目录） |
| --- | --- | --- |
| `Spec.lua` | 15 个提示在 zhCN／zhTW／enUS／frFR／无 GetLocale 时各只输出一条，语言与句式正确，不写全局；无聊天框时不报错。还检查默认 TOC 只加载提示、目标 TOC 不加载提示 | `"C:\Program Files (x86)\Lua\5.1\lua.exe" _NonRelease/TocHintCheck/Spec.lua` |
| `RuleSpec.py` | `Tools/Check-Localization.py` 的规则豁免：15 个模板文件可以豁免；追加业务语句、建帧、第三种语言、改变语言选择、第二条输出、目标 TOC 加载、默认 TOC 加载其它文件，都会被拒绝 | `python _NonRelease/TocHintCheck/RuleSpec.py` |

2026-12-10 结果：Spec 1037 项、RuleSpec 23 项，全部通过。加入 YiboTransmog 后（同日）：Spec 1073 项、RuleSpec 24 项，全部通过。
