# YiboUI 开发记录

玩家可见的更新说明见 `ReleaseNotes.yaml`；本文件只记开发。

## Forever 0.1.0（2026-12-25，未发布）

M0 骨架 + M1 三个适配器（Docs/07）。

### 内容

- 加载链：默认 `YiboUI.toc` 只加载 `Common/TocHint.lua`；`YiboUI_Forever.toc` 依次加载 Libs → Bootstrap → Forever/Target → Locales → Style → Media → Registry → Adapters（Details、EllesmereUI、Questie）→ Settings → Lifecycle。
- LibSharedMedia：注册 `Yibo 光面`、`Yibo 纯色`（statusbar）、`Yibo 细边`（border）、`Yibo 数字`（Barlow Semi Condensed SemiBold，全语言）。
- 适配器注册表、备份与还原、战斗延后、需重载状态；Core 设置工作台中的 Yibo UI 页；首次登录提示一次。
- 适配器依据与确切键路径见 `Docs/05-Forever首版适配清单.md`。

### 收尾核对（AGENTS.md「TOC 与运行入口」）

|项目|记录|
|---|---|
|适用插件／目标|YiboUI / Forever（唯一目标）|
|采用清单与实际加载名|源码 `YiboUI_Forever.toc`（Interface 16001）；玩家包输出 `YiboUI/YiboUI.toc`。源码默认 `YiboUI.toc` 只含 TocHint，不进玩家包（构建器实测包内容已核对）|
|误目标写库保护|`Forever/Target.lua` 用 `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` 判断；`Lifecycle:Start` 在打开 `YiboUIForeverDB` 前停止并打印提示；媒体注册、语言注册同样按身份门控。离线 Spec 覆盖|
|Core 就绪及版本检查|`Core:IsInitialized()`（未就绪时只挂一个 `CORE_READY` 监听）、API ≥ 16、`localization:1`、`settings-workbench:2`，并检查所调用的 Core 方法存在；不满足时停止且不建存档。设置入口另需 `settings-entry:4`、`addon-availability:1` 与 Core 目录登记（目前未登记，入口不注册）。离线 Spec 覆盖 API 15、缺能力、缺 Core、Core 晚就绪|
|单次初始化|`Addon.initialized` 守卫 `ADDON_LOADED`／`CORE_READY`／`PLAYER_LOGIN` 重复触发；`RegisterAddon`、`RegisterSettingsPanel`、首次提示各一次；LSM 与适配器注册可重复调用不重复。离线 Spec 覆盖|
|存档身份|`YiboUIForeverDB`，`schema = 1`、`target = "forever"`；其它目标或更新 schema 的存档不改动并停止|
|旧文件覆盖|首个版本，无旧包，不适用|
|构建引用|`Tools/ReleaseProfiles.psd1` 新增 YiboUI（仅 Forever，`forever-0.1.0-m1-unreleased-client-pending`）；字体与许可证经 `ExtraFiles` 进包（构建器只自动收 `Media/*.tga`）。`Build-ReleasePackages.ps1 -Addon YiboUI -Target Forever -ValidateOnly` 通过；临时目录实打包核对了包内文件后已删除|
|已验|`lua YiboUI/_NonRelease/Spec.lua` 94 项通过；`luac -p` 全部 Lua；`Tools/ReleaseNotes.py check` 通过；`Tools/Check-Localization.py --addon YiboUI` 无未知键，剩余候选为启动期诊断（按 TaskHub 同类做法）、LSM 媒体名和库代码|
|待验（实机）|Docs/07 M0 验收与 M1 六条；Details 皮肤缓存跨登录；EllesmereUI 强调色与材质即时刷新；Questie 追踪框刷新；中英文客户端文案|

### Core 公共能力接入（本次触及）

- 语言服务 `localization:1`：已接入（Locales/zh.lua、en.lua）。
- 设置工作台 `settings-workbench:2`：已接入（settings-only 面板）。
- 设置入口 `settings-entry:4` / 插件可用性 `addon-availability:1`：代码已按规则写好（三通道默认关闭），因 YiboUI 不在 Core 的 Forever 插件目录中而不生效；需 Core 侧登记，另行处理。
