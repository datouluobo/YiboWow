# YiboTodo Forever 0.1.0 角色范围编辑器

状态：本地代码与离线验证完成，实机待验。共享台账有并行编辑，本次证据单列。

- 新建自定义、预置用 Core 当前 GUID 写固定名单；缺失时禁止按当前角色保存。再次编辑按固定名单展示，换号不重新绑定。指定名单在草稿中单独保留；全选是当前名单快照，全部符合条件则动态计算。
- 仍使用 schema 1 的 limited、selected、shared、done；旧计划未设置 limited 仍不限角色。单人隐藏完成方式但保留共享键。人数按页面角色、最低等级和已知专业计算；新建零适用提示并阻止保存，已有计划可保留待满足条件。
- 仅改 Forever 内部编辑与校验，沿用 Core API16、角色和专业档案、现有行动机会契约。MoP、加载、初始化与数据迁移未改。

## 离线证据

- Lua 5.1 ForeverSpec：100 项通过。实际编辑按钮、模拟 GUID 缺失与切换、旧范围、共享进度、提醒、双语、输入法与焦点。582×456 检查 12、20 人，800×540 检查 20 人，控件矩形无越界或交叠；50 人滚至末项，全选与清空覆盖屏外。
- `python -B _NonRelease/DEV039/Replay.py` 退出 0。
- `Tools/Build-ReleasePackages.ps1 -Addon YiboTodo -Target Forever -Channel Both -ValidateOnly` 通过，Interface 16001，YiboTodo_Forever.toc → YiboTodo.toc，源码 SHA256 `f745a42be27495c7b72c47b6e8c8e43e1f1af23bc720082a8ba8d81e5b1d294f`。

## 实机待验

- 中英文不同缩放、长双名和短名悬停、窄窗口名单及滚轮、下拉和输入法焦点；模拟矩形不代表字体实绘。
- 双角色实际登录、重载后核对固定范围与动态资格，检查专业档案和等级过滤、旧共享计划完成／撤销及行动中心提醒。未发布。
