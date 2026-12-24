# Yibo 系列 Logo 资源

状态：已完成。2026-10-14 已按确认清单整理 15 个插件的资源。

当前 Logo、图标及已确认母版统一放在各插件 `Media/` 根目录，使用稳定文件名；历史使用版本位于各自 `Media/v1/`、`v2/` 等目录，原始路径见各目录 `Archive.json`。正式 Lua、TOC、README 与打包脚本同步使用当前路径。

本目录保留已确认总览 `ApprovedOverview.png`、实际尺寸预览 `NativeSizePreview.png`、导出清单 `Manifest.json` 和验证结果 `Validation.md`。正式母版以各插件 `Media/<Addon>Icon-master.png` 为准。

PNG：16/24/32/64/128/512/1024；TGA：16/32/64/128/512/1024；默认 PNG 为128px、默认游戏 TGA 为64px。512/1024 展示图由312px位图母版插值导出。

导出：`python Tools/Export-YiboIcons.py`；校验：`python Tools/Check-YiboIconAssets.py`。这两个工具不会重建已清理的过渡图，也不会修改历史版本。

### 2026-12-10 更新：登记新插件、两种导出管线

- 本机已安装 Pillow 13.0.0（`python -m pip install pillow`），两个工具可直接运行。
- `Manifest.json` 现登记 18 个插件：原 15 个 + `YiboNPCInteract`（2026-12-02）、`YiboLegacy`（2026-12-03）、`YiboRoster`（2026-12-10）。
- 每个插件带 `pipeline` 字段：
  - `master`（原 15 个）：由 `Export-YiboIcons.py` 从 312px `-master.png` 用 Lanczos 导出，规则不变。
  - `external`（新 3 个）：由各自 `Docs/Design/<Addon>-Logo/export-final.cjs` 从 1024 母版导出（小尺寸 P2 处理，YNI 为直接 Lanczos），312 master 是导出结果而非源图。`Export-YiboIcons.py` **不会**重导这些插件，只登记到 Manifest，供校验工具统一检查；Manifest 中记录 `design`、`exporter`、`designed`。
- `Export-YiboIcons.py` 新增参数：`--only A,B`（只导出指定插件，external 会被跳过并提示）、`--manifest-only`（只重写 Manifest 与预览，不导出任何资源）。不带参数时仍导出全部 master 插件，会覆盖它们的 Media 当前文件，使用前确认。
- `NativeSizePreview.png` 改为从各插件 Media 当前文件生成（即客户端实际加载的图），列出全部 18 个。
- `Check-YiboIconAssets.py`：遍历 Manifest 全部插件；加载提示 TOC（`X-Yibo-Target: Hint` 或只加载 `TocHint.lua`）与 `Transition/` 过渡 TOC 允许不带 `IconTexture`，其余 TOC 必须指向本插件 128px 图标（此前脚本遇到提示 TOC 会直接报错）；无 README 的插件跳过 README 检查；external 插件额外检查导出脚本存在。
- 2026-12-10 校验结果见 `Validation.md`：18 套 / 234 个尺寸文件通过，31 个 TOC 图标正确，16 个提示/过渡 TOC 无图标，50 处 Lua 纹理引用可解析。登记过程只运行了 `--manifest-only`，所有插件 Media 文件哈希未变。

### 2026-12-10 更新：登记 YiboTransmog

- `Manifest.json` 现登记 19 个插件：新增 `YiboTransmog`（`external`，`Docs/Design/YiboTransmog-Logo/export-final.cjs`）。该插件用两套同构图母版：≤128px 与 312 master 取小图专用简化版，512/1024 与 Logo 取完整材质版（见其设计记录）。
- 只运行了 `Export-YiboIcons.py --manifest-only`，其他插件 Media 未动。`Check-YiboIconAssets.py` 通过：19 套 / 247 个尺寸文件，32 个 TOC 图标正确，17 个提示/过渡 TOC 无图标，51 处 Lua 纹理引用可解析。

整理清单与执行记录位于 `_NonRelease/_Archive/LogoOrganization-20261014/`。
