# 05 Forever 首版适配清单

[返回索引](../README.md)

首版只做 Forever。测试环境：现有 EllesmereUI 全套，**另装 Details 的 Forever 版本**。三个插件都选“默认常驻在屏幕上”的，套用后不用触发战斗或副本就能看到效果。

> DBM 计时条原本在列，因需要进副本或手动触发才出现、测试困难，2026-12-25 改为 Questie 任务追踪；DBM 移到 M3 推广阶段。

## 首版三个插件

|插件|已知版本|方法|会改什么|入口依据（已在本机源码核对）|
|---|---|---|---|---|
|EllesmereUI（含 UnitFrames、ResourceBars、ActionBars 等子模块）|10.2.3|config|全局强调色 `EllesmereUIDB.accentColor`；各模块的条材质、字体（走 LSM 名称）|`EllesmereUI.lua` 读 `accentColor`；`EllesmereUI.lua` / `EllesmereUI_Profiles.lua` 用 `LSM:Fetch("statusbar")`|
|Details|装后核对|skin|注册 “Yibo” 皮肤：窗口底色、标题栏、行材质、字体、边框|`Details/functions/skins.lua` 的 `InstallSkin`（MoP 版已核对，Forever 版装后核对）|
|Questie 任务追踪|12.22.0|config|追踪框背景色 `trackerBackdropColor`、背景开关 `trackerBackdropEnabled`、边框开关 `trackerBorderEnabled`、四种字体 `trackerFontHeader/Quest/Objective/Zone`（LSM 名称）及字号；**不改**位置、尺寸、排序、显示内容|`Questie.db.profile.tracker*`（已在本机源码核对）|

## EllesmereUI 的具体键

M1 开工时先读 EllesmereUI 存档结构，把“强调色、每个模块的条材质名、字体名”的确切键路径填进本表，再写适配器。只改这些键，不动布局、尺寸、开关。

|模块|键路径|
|---|---|
|全局强调色|`EllesmereUIDB.accentColor`|
|单位框条材质|待查|
|资源条材质|待查|
|字体|待查|

## 预期效果

套用后在同一屏幕上：EllesmereUI 的头像/资源条/动作条强调色、Details 统计窗口、Questie 任务追踪框，使用同一底色、同一强调色、同一条材质和字体。

## 注意

- EllesmereUI 有自己的任务追踪模块（EllesmereUIQuestTracker）。M1 开工时先确认实际显示的是 Questie 追踪还是 EUI 追踪；若 Questie 追踪被关闭，测试时在 Questie 设置里打开，适配器不替玩家开关。

## 首版不做

DBM、AllTheThings、Auctionator、HandyNotes、WaypointUI 等暂不适配。M2 后按“屏幕占用大小 × 使用频率”排序再加。
