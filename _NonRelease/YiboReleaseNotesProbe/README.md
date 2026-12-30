# YiboReleaseNotesProbe · 源码联接更新说明

开发环境常驻数据插件，Forever / Mists，无命令、无入口、无存档。只用本目录；旧测试夹具不得同时启用。按[玩家更新说明规范](../../Docs/玩家更新说明规范.md) §7，升版仍须在同次改动中维护目标 TOC 和双语 `ReleaseNotes.yaml`（无可见变化写空版本）。自动化生成的是游戏数据，不替作者编写文案。

## 本机步骤（仓库根目录，PowerShell 7、Python 3 + PyYAML）

1. `python -B _NonRelease/YiboReleaseNotesProbe/Sync.py`。按 `Tools/ReleaseProfiles.psd1` 的 Addons/Targets/SourceToc 取各目标真实版本，含单目标默认清单，不收迁移桥。调用 `Tools/ReleaseNotes.py` 的校验、目标过滤、最近五版和 Lua 输出。两端均生成成功后才逐文件替换有变化的 `Generated/*.lua`，本目录忽略规则排除生成物。
2. 本机已安装本地 `post-commit`。每次主工作区 main 提交后重读**工作树**，包括未提交的相关编辑。其他工作区或分支不运行。提交前预览、拉取、切换版本或生成失败修正后手动运行步骤 1；失败会在提交输出中报错，不撤销已完成的提交。Git 钩子不随克隆传播。重装先查 `git config --get core.hooksPath` 和 `git rev-parse --git-path hooks/post-commit`，已有配置或文件时停下，不覆盖。当前本地文件内容如下（LF、可执行）：

```sh
#!/bin/sh
[ "$(git rev-parse --show-toplevel)" = 'E:/Development/YiboWow' ] || exit 0
[ "$(git symbolic-ref -q HEAD)" = refs/heads/main ] || exit 0
python -B _NonRelease/YiboReleaseNotesProbe/Sync.py || {
    echo 'YiboReleaseNotesProbe: sync failed after commit; fix the inputs and rerun Sync.py.' >&2
    exit 1
}
```

3. `pwsh -NoProfile -File _NonRelease/YiboReleaseNotesProbe/Link.ps1 -WhatIf`。确认仅两端本插件 Create / Verified 后去掉 `-WhatIf` 执行。包装器读取 `Tools/ClientPaths.psd1`，用临时配置和兄弟目录排除表限定 `Tools/Link-ClientAddons.ps1`；其他联接显示 Unmanaged 是预期行为。停用时在插件列表关闭本插件，停止自动同步只移除经核对仍为上述内容的本地钩子。彻底解除只断开同名 Junction，保留源码和 WTF。
4. 首次新增插件、改 TOC 或升版后完整退出并重启游戏，启用 YiboCore 和「开发更新说明」。仅更新已发现的 Lua 内容可 `/reload`。进入世界约 5 秒后按 Core 规则判断，战斗延后。全新存档、已看过、新装单插件或空更新可能不弹。随时在账号主窗口「帮助与信息 → 更新说明」回看。

## 加载与验证

默认清单只提示；`_Forever.toc` / `_Mists.toc` 以同名目录加载各自数据与共享 `Common/Publish.lua`。误目标按项目 ID 停止。声明 Core 依赖，只投递格式 1 数据，不调用 Core API，无最低 API 门槛；Core 不支持时忽略。私有表在登录及插件加载时只投递已加载、非提示、版本匹配的插件，不替换包内数据。单次注册，无轮询。没有历史加载路径、业务初始化、数据库迁移或发行构建引用。

- `git hook run post-commit` 检查同步；`git check-ignore -v _NonRelease/YiboReleaseNotesProbe/Generated/*.lua` 检查隔离。
- Lua 5.1：`lua _NonRelease/YiboReleaseNotesProbe/Check.lua "<客户端根>/Interface/AddOns" Forever`，另一端传 `Mists`。从实际联接读取目标清单和每个插件版本，模拟登录、未加载、晚加载、错版、误目标与 Core 读后决策。另跑 `lua YiboCore/_NonRelease/Tests/ReleaseNotesSpec.lua` 和 `python -B -m unittest discover -s Tools/Tests -p test_release_notes.py`。
- 2026-12-30，Foundation `b140e23737214e70f089b5b5e5f9be0760b385bb`：P1、D1 通过（本地正式生成器 → Core，仅读开发文件）；U2 离线通过（两端重复同步、错版与未加载过滤）；R1 两端联接与 Lua 5.1 回放通过，客户端实机未验证；B1、U1、S1 不适用（无新品牌素材、交互界面或发布）。
