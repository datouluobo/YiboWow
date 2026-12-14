# 猎宠图志 / Hunter Pet Almanac

![猎宠图志 Logo](Media/YiboHunterPetsLogo.png)

[当前改版进度](Docs/改版进度.md)

技术名 `YiboHunterPets`，三端统一显示名「猎宠图志」（繁中「獵寵圖誌」）／Hunter Pet Almanac。详见[产品与多端实施方案](../Docs/猎人宠物助手-产品与多端实施方案.md)。

## Mists／Retail 2.0.0

路线功能「隐兽寻踪」／Hunter Pet Routes 承接 `YiboBeastPaths` 1.11.0。路线可独立使用，离线兽栏与维护需要满足要求的 YiboCore（最低 API14）。用 `/ypt` 切换路线，`/ypt stable` 查看离线兽栏，`/ypt debug` 打开维护。过渡期 `/ybp` 仍可用。

从旧版更新时，选对应客户端的双目录安装包，首次登录同时启用「猎宠图志」与「猎宠图志（存档交接）」。确认导入并退出游戏保存后，可以移除旧插件目录 `YiboBeastPaths`。两个安装包均已通过离线回归，等待客户端与 CurseForge App 验收。[验收清单](Docs/Mists与Retail承接回归清单.md)

## Forever 1.0.2

用 `/ypt` 或在 Core「目标与进度」侧栏中打开。猎人角色登录后自动建档；其他职业也能打开，查看各猎人的记录。

- **技能总表。** 31 项技能、152 个等级，按技能分组。组头写技能名、来源（训练师／野外）和可学族系。每个等级一行：等级、要求（宠物等级 · 训练点）、猎人（已学／未学／待确认）、随身、兽栏 1、兽栏 2、去哪学、追踪。
- **宠物三列。** 每格显示这只宠物对该等级的状态：已会、可教、需 N 级、需 N 点、猎人未学、猎人待确认、—（族系学不了）、空、未读取。列头显示宠物名、族系、等级、剩余训练点（只有随身宠物有）和读取时间。随身宠物实时读取；兽栏宠物来自最近一次打开兽栏的记录，按 `slotID` 从小到大排为兽栏 1、兽栏 2。
- **去哪学。** 训练师技能写「宠物训练师」。野外技能写「N 只野兽」，点开后列出全部野兽：名字、族系、等级范围、区域、坐标、精英／稀有，在玩家当前区域的加「当前区域」并用强调色。可切换按等级／按区域排序。
- **过滤。** 顶部可切换猎人。搜索（技能名、野兽名、区域名），来源、猎人、宠物（选中某只宠物时只显示该族系能学的）、宠物状态（可教／差等级或训练点／已会）、宠物等级（不高于所选宠物），只看追踪。过滤组合生效；结果为空时说明是哪项过滤导致的，并提供「清除过滤」。过滤状态按账号保存。
- **追踪。** 每个等级可选「猎人学会」或「教给 某只宠物」。宠物只能选该猎人自己记录中的宠物，族系学不了的不出现在选项里。按 `petNumber` 识别，换宠不改变对象。
- **悬停。** 只列有追踪项的猎人（最多 20 名）。每项一行「技能等级 · 对象 · 下一步」，猎人未学时下面列出全部野兽或「宠物训练师」。下一步依次为：猎人未学 → 召出该宠物 → 宠物需 N 级 → 需 N 点 → 去「训练野兽」教 → 已完成。没有追踪项时只显示一句引导。内容长时纵向滚动，宽度按最长一行测量。
- **野外 Tooltip。** 只对猎人显示。目录中的野兽每个可教等级一行：未学绿色「可学：…」、已学灰色「已学：…」、待确认白色「可教：…（待确认）」，追踪中的等级改为强调色并加「追踪」前缀；攻速白色「攻速 2.0 秒（即时）」。不在目录里的野兽只显示攻速。五项显示内容在「设置 → 猎宠图志 → 业务设置」中分别开关，默认全开。
- **地图（可选）。** 运行时检测，不声明 `OptionalDeps`，不读写它们的存档，所有调用都用 `pcall` 包住。每只野兽一个「标注」按钮，发送到设置「地图」分区勾选的提供者：TomTom（或提供同名替身的 Waypoint Tracker）路径点，坐标 0–1、非持久；WaypointUI 导航，坐标 0–100，会替换当前导航；HandyNotes 图层，世界地图和小地图显示该等级的全部野兽（发 `HandyNotes_NotifyUpdate`；只注册一次，HandyNotes 晚加载时在 `ADDON_LOADED` 补注册）。未安装的提供者在设置中禁用并标「未安装」；没有可用提供者时不显示按钮，只显示区域和坐标。展开面板上的「清除导航 (N)」只移除本插件本次放置的路径点、导航和图层，不动玩家或其他插件设置的标记。
- 小地图、Broker 和内置信息条默认全关，可在 Core「设置 → 页面与入口」开启。教授仍在游戏的「训练野兽」中操作。

## 数据来源

`Forever/Data.lua` 由 `_NonRelease/Tools/Generate-ForeverPetData.py` 生成，不手改。按 Tamed → AllTheThings → 客户端数据表 → pfQuest 取值；上游提交号写在 `_NonRelease/Tools/Generate-ForeverPetData.sources.txt`。下载缓存放在 `_NonRelease/Tools/cache/`（已忽略），每次运行结束删除。生成前先核对探针实测的等级、训练点、教学法术、族系（畏缩、爪击 2、自然护甲）和野兽名字（2042、1997），对不上就停止。

| 内容 | 当前数据（客户端 1.60.1.71309） |
| --- | --- |
| 等级 | 152 个，宠物等级全有；训练点 117 个有，35 个打开「训练野兽」后补 |
| 族系 | 18 个猎人族系，含 CreatureFamily ID、图标文件 ID（兽栏 `icon` 映射族系用）和三语名称 |
| 可学族系 | 每个等级一个族系集合。优先 Tamed `learned_by`，没有时用客户端 `SkillLineAbility` 的族系技能线（270 = 全部族系）。两者不一致的写进来源文件：爪击 Tamed 多鳄鱼，畏缩客户端为全部族系，俯冲 1 和尖啸 Tamed 多蝙蝠／猛禽，均按 Tamed |
| 野兽 | 370 只会教技能的野兽全部有三语名字（pfQuest）；368 只有族系、等级、区域，2 只（7446、8393）没有 Tamed 资料。精英／稀有标记来自 Tamed，坐标为 Tamed 0–100 比例，每只最多 8 个代表点，第一个是离出生点中心最近的点 |

游戏内读到的等级和训练点会覆盖目录。鼠标指向时读到的野兽名字优先于打包名字；与打包名字不同时按客户端语言记在存档 `liveNames` 中，供下次修数据。来源与许可见 [NOTICE.txt](NOTICE.txt) 和[数据源调研](../Docs/猎宠图志-宠物数据源与许可调研.md)。

## 加载与验证

- 适用目标为 Forever，Interface 16001。源码默认 `YiboHunterPets.toc` 只加载缺目标提示，`YiboHunterPets_Forever.toc` 加载本目标。统一构建器把后者输出为玩家安装的 `YiboHunterPets.toc`，包内附 `NOTICE.txt`。
- 入口在注册前检查客户端产品、Core 就绪、API15，以及 `localization:1`、`characters:1`、`character-name-format:1`、`character-cleanup:2`、`account-view:2`、`account-entry:2`、`settings-workbench:2`、`basic-input:1`、`pixel-line:1`。误目标在写库前返回；单次初始化。`RequiredDeps: YiboCore`。
- **账号级存档** `## SavedVariables: YiboHunterPetsForeverDB`（原为每角色）：`version = 1`；`characters[Core 角色 ID]` 只为猎人建立，含 `known`（猎人掌握快照）、`trainer`（游戏内读到的等级和训练点）、`tracked`（追踪对象）、`pets`（`active`、`stable[slotID]`、`stableAt`、`seen`）；`settings.tooltip` 五项开关、`settings.filters` 过滤；`liveNames`。读取失败或只读到一部分时不清空已存值。1.0.0 未发布，本机 0.1.0 存档均为空，不做迁移。注册为 Core `CharacterCleanup` 数据所有者，Core 删除角色缓存时同步删除该猎人记录。
- **兽栏读取。** 只在 `PET_STABLE_SHOW` 之后、`PET_STABLE_CLOSED` 之前读取 `C_StableInfo.GetStabledPetList()`，开窗读两次，`PET_STABLE_UPDATE` 后再延迟读两次。不使用 `IsAtStableMaster`（关窗时不可靠）。整栏读取失败时保留上一次记录。`petAbilities` 按法术 ID 列表读取，其中非数字项会把这只宠物的技能列表标为不完整，未学的等级显示「待确认」。兽栏槽位是否已解锁没有可靠 API，只显示「空」或「未读取」，不推断「未解锁」。
- 离线测试 `_NonRelease/Tests/TrackingSpec.lua`（在仓库根目录用 Lua 5.1 运行）：生成数据形状、两名猎人和一名非猎人的账号存档、兽栏读取与失败保留、按族系的宠物状态、每项过滤单独与组合、空结果原因与持久化、展开列出全部野兽、两种追踪及换宠、悬停（只含猎人、全部野兽）、Tooltip 颜色和五项开关、TomTom／WaypointUI／HandyNotes 有无与重复注册保护、设置面板、页面与悬停无 `lastError`、重载恢复、误目标与旧 Core 拦截。
- 实机待验，见[改版进度](Docs/改版进度.md#接下来)。
