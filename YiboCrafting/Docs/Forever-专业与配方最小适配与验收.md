# Forever 专业与配方最小适配

## 2026-12-29 开发验收：Forever 0.6.0 自动扫描内存

用户确认 MoP 1.6.0 没问题，Forever 0.6.0 本轮功能暂未发现问题，内存通常 27M、偶尔超过 70M。角标由 Vault 会话修复。以上是本次改动前的反馈，不代替专项或发布验收。

仅改 Forever/Scanner.lua 的事件排队扫描：477 条 × 两遍 × 两个 API 原本生成 1908 份逐行诊断摘要，追踪只保留末 24 条。自动扫描跳过这两种摘要，仍保护调用、检查限制值、验证归属与两遍一致性、失败保留快照。手动扫描和 `/ycr report` 重扫仍走原诊断。无运行时 GC、缓存扩容或存档变化。

### 离线复现

仓库根目录 `lua.exe _NonRelease/CraftingForever/Smoke.lua --memory`。Windows Lua 5.1.5，实际 Core 与 Crafting Forever TOC、71139 目录 2529 条，模拟单角色及 API、帧、计时器，裁缝 197 的 477 条全量合成已学，名称为 Recipe+ID，无玩家存档。模拟帧同名锚点覆盖以免累计 SetPoint 历史。以下 Git Bash 对照在两个新进程中只切换扫描器：

```bash
for r in 598df54 work; do
  (if test "$r" = work; then cat YiboCrafting/Forever/Scanner.lua; else git show "$r":YiboCrafting/Forever/Scanner.lua; fi) |
    lua.exe -e 'local load=loadfile; local s=io.read("*a"); loadfile=function(p) if p=="YiboCrafting/Forever/Scanner.lua" then return assert(loadstring(s,"@"..p)) end return load(p) end; arg={[1]="--memory"}; dofile("_NonRelease/CraftingForever/Smoke.lua")'
done
```

仅离线暂停自动回收，记录计数差／次数作为分配估计，恢复并完整回收两次后与组前比较保留量。单位 KiB，首次单次，其余每组 5 次。包含夹具和 Core，非独立插件内存、客户端峰值或帧耗时。

|操作|分配/次 前 → 后|组净保留 前 → 后|
|---|---:|---:|
|关闭窗口、空闲排空计时器|0 → 0|0 → 0|
|首次专业开关|1736.9 → 645.0|184.6 → 182.6|
|重复专业开关，账号页关闭|1524.2 → 674.0|0.1 → 0.1|
|主动 report|1514.2 → 1514.2|0.1 → 0.1|
|首次机会评估，含索引|1017.3 → 1017.2|779.0 → 779.0|
|重复机会评估|28.3 → 28.3|0 → 0|
|376 次教学物品格事件，375 次角标回调|774.1 → 774.1|0.1 → 0.1|
|完整矩阵刷新|1553.7 → 1553.7|9.1 → 9.1|
|搜索一对：半人马护蹄、item:274490|1388.1 → 1388.1|0.1 → 0.1|
|矩阵打开时专业开关，首组|4627.9 → 3777.7|26.2 → 24.4|

重复扫描分配下降 55.8%，该组离线计时 28.2 → 10.0 ms/次。矩阵打开时连做六组，修后第 5、30 次回收后整堆 9213.5、9212.3 KiB，未见与次数成比例的保留。机会以模拟调用方经 Core.Contracts 调 Evaluate（四个物品需求返回三条），角标从 Core.Events 发布 VAULT_ITEM_CELL_CHANGED_V1 到 Crafting 绑定；未运行真实 TaskHub 调度或 Vault 页面。其余路径未证实异常保留，不推断 70M 原因。

### 复测与范围

同客户端、角色、插件组合和内存读数工具，重载后关窗静置 60 秒；账号页关闭、打开完整矩阵各重复开关本人同一专业 5 次，每次等状态更新。再交替搜索上述两项并清空、滚动矩阵、带四需求变更背包、查看仓储配方角标。记录每阶段峰值、卡顿、关窗静置 1/5 分钟读数，重复观察基线是否持续上移；不强制回收。诊断另测 `/ycr report`。修后实机性能、帧耗时和既有专项待验。

Foundation `86a4258b66f7c937a2cacb40cc99e6942f1f607a`，无例外。P1 通过（上述自动扫描对照）；B1、U1 不适用（无资产、交互变化）；U2 通过（离线异常、受限、缺 API、重复事件与恢复，Forever Smoke 192 项）；D1 通过（合成数据，本地输出计数，存储不变）；R1 未验证（实机待测，离线 ForeverActionTargetsSpec 28、双端 OpportunitiesSpec 126、DEV039 回放、Forever ValidateOnly 通过）；S1 不适用（未发版）。职责仍在 Forever，复用原 Core 能力，未改契约、共享代码、加载链、API 门槛、存档身份或迁移关系，无新增接入项。MoP 本轮仅登记反馈及机会回归。

## 2026-12-06 成品查询与配方详情

MoP 1.3.1、Forever 0.3.1 工作树完成成品名／ID／链接搜索、账号学习筛选和可滚动配方详情。账号「均确认未学」须有至少一名适用角色，且每名适用角色均有明确未学记录。主窗的账号计算包含当前 Core 范围内尚无 Crafting 快照的角色。无限服的矩阵和悬停各自沿用原有显示准入，详情列出已学和未学的观察时间。MoP 从固定 70032 数据重新生成 5275 项配方，5265 项带直接材料，4 项有可引用的教学物品关系。荣誉兑换价格取自归档证据。

- 加载与存档保留现有 `YiboCrafting_Mists.toc`／`YiboCrafting_Forever.toc`，单目标包均加载 `YiboCrafting.toc`。写库前校验实际客户端、Core 就绪、API 和能力，初始化保持幂等。两端最低 API14，MoP 使用 `item-resolver:1`，Forever 使用 `item-resolver:2`，启动显式核对物品解析及请求方法。存档仍为 `YiboCraftingDB`／`YiboCraftingForeverDB`，schema 沿用。运行路径都在原清单内，旧文件残留引用已按双端加载清单核对。
- Forever 实际清单回放 148 项，MoP 实际清单的查询与详情回放、Core 名称接入、6001 条搜索及制造目标等专项通过。双端统一构建预检和临时 ZIP 校验通过，MoP 15 个、Forever 11 个 Lua 引用与源码逐字节一致。MoP 的历史夹具 `CoreAdaptation`、`Smoke` 在改动前后均有既有失败，本轮功能使用实际 Core 和 Crafting 清单另行回放。
- 待实机核对中英文、链接输入、服务器范围、窄窗口详情及长清单滚动、保留旧文件覆盖、完整退出恢复。当前为代码完成和专项离线通过，版本沿用，发行验收待办。

## 2026-11-11 Forever 0.1.4 配方悬停矩阵

按 MoP 图 6 显示专业分组、配方行和角色列。复用本目标配方快照及 Core 专业档案，通过服务器范围和列分页显示角色。悬停独立保存会话内的角色、专业、学习状态及配方名／ID 筛选，最多显示六条配方并提示完整列表入口。已观察到学习为真时显示「已学」，其余格子暂显示 `?`，等待本服明确未学样本。主窗的原有筛选仍按当前角色工作。

职责限 Forever 悬停。复用 CAP-002 输入、CAP-004 托管页和分页、CAP-007 GUID、CAP-009 语言和 CAP-011 专业档案。API13 与能力门槛沿用，补查公开分页和 Core 文案方法。源码 `YiboCrafting_Forever.toc`、包内唯一 `YiboCrafting.toc`（16001）。技术名、目录、`YiboCraftingForeverDB` schema1、错目标保护、Core 就绪及单次初始化保持。清单只更新版本，引用、旧文件覆盖边界保持。统一构建器登记 Forever 候选目标。

Forever 模拟 108 项覆盖两角色格子、专业分组、名称／ID 查询、学习状态和六条结果上限。Mists 构建预检及 Forever 候选构建通过。候选位于 `_NonRelease/CraftingForever/RecipeMatrixCandidate-20261111`。真实排版、切角色、覆盖安装及退出恢复待实机。

## 2026-11-09 配方筛选与 MoP 界面对齐

Forever **0.1.3** 在 Core 托管主窗口加入配方名称／ID 搜索、专业和学习状态筛选。筛选条件相交，计数以当前角色的已观察记录为分母。搜索可清除，切换条件回到列表顶部。筛选为会话状态，专业档案短暂不可用时保留专业选择。悬停使用同一快照和预览列配置，不继承主窗口临时筛选。

本次涉及 Forever 的页面、资源和 Core 启动能力检查。复用 CAP-002 输入及清除控件、CAP-004 下拉和窗口、CAP-009 owner 语言资源。最低 API13，新增 `basic-input:1` 与控件方法检查，保留 `profession-profile:1` 和既有能力。能力检查在写库前完成，旧 Core 提示升级。筛选不写库，不由缺失条目推断未学。

技术名及安装目录仍为 `YiboCrafting`。源码使用 `YiboCrafting_Forever.toc`，Forever 候选包仅含默认 `YiboCrafting.toc`，Interface16001，依赖 `YiboCore`，保持 `YiboCraftingForeverDB` 和 schema 1。Mists 加载链和 `YiboCraftingDB` 保持原状。TOC 只调整版本，引用、初始化顺序和幂等守卫保持原状；无 XML 或额外间接加载。模拟覆盖误目标不写库、Core 晚就绪与重复初始化、旧档读取。尚无旧 Forever 正式包；源码目录中可能残留优先选择的 `*_Forever.toc`，候选包用独立目录验收，实机干净安装及本版重登待验。

Forever 102 项模拟通过，包含组合筛选、清除、预览、中英文会话、能力缺失、旧存档与大型列表。Mists Core 接入及搜索专项通过；旧 Mists Smoke 的同步定时器夹具栈溢出在仓库 HEAD 也可复现。工作区语言报告已检查，Crafting 的三个未知引用为词法检查未识别的共享 `Locales/Interface.lua` 键，已核对双语定义和模拟取值。Mists 统一构建预检与 Forever 临时 profile 构建通过，解包核对 17 项、7 个运行 Lua 与源码字节一致。候选包位于 `_NonRelease/CraftingForever/Candidate-20261109/`，SHA256 为 `DBB1211BA614C350E6EAE14D92767B6273F07EE7A832EE9A8B310EE0F9623112`。

实机使用已保存的专业记录进 `/ycr`，补核搜索、清除、两个下拉、悬停与窗口布局；中文输入法及手动语言模式留集中回归。0.1.2 的多专业、已学对照和恢复沿用已有证据，明确未学和学习变化仍待自然样本。

## 0.1.2 及之前的记录

日期：2026-10-20；最近更新：2026-10-24。状态：**档案与页面部分实机通过；0.1.2配方归属补修离线通过，待实机复验**。

| 目标 | 版本／清单 | 存档 |
| --- | --- | --- |
| Core Forever | 0.2.0／API13，YiboCore_Forever.toc | YiboCoreForeverDB，专业档案由Core拥有 |
| Crafting Forever | 0.1.2，YiboCrafting_Forever.toc，Interface16001 | YiboCraftingForeverDB，schema1 |
| Mists | Core1.12.7／API13、Crafting1.2.1，原清单 | 原库与模块集合 |

## 最小范围与所有权

Core先提供真实需要的当前角色专业名称、稳定skillLineID及技能等级，详见[专业档案契约](../../YiboCore/Docs/Forever-专业档案契约.md)。Crafting只拥有配方观察：当前角色、当前本人专业窗口中可读的recipeID、名称、明确learned布尔值和观察时间。学习状态与可制造、材料数量、冷却及营地设施要求分别处理；本版不推断后四者，也不执行制造、学习、打开或关闭专业窗口。

不加载MoP配方／分类目录、IsPlayerSpell扫描、GoalTargets或旧跨角色业务页面。Mists共享文件仅增加目标保护；目标层与当前中英文资源复用，新增资源在Forever/Locale.lua按owner注册。没有跨业务依赖、私有存档访问或目标占位服务。

## 本人列表与采集

来源核对于2026-10-20：[Forever专业工具源码](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_Professions.lua)、[配方与专业结构](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua)及[生成的接口声明](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua)。列表枚举还需本机GetAllRecipeIDs运行结果核对；既有探针中的函数存在不等于本轮业务已验证。

- 进入世界、收到TRADE_SKILL_SHOW且原生ProfessionsFrame可见才扫描；要求IsTradeSkillReady明确true，链接／公会／公会成员／NPC列表检查均明确false。能力缺失保持未确认，不放宽本人来源条件。
- 当前BaseProfessionInfo的parentProfessionID或professionID必须精确匹配Core已知专业ID；不按名称关联。每条配方先核对GetProfessionInfoByRecipeID；专业元数据不匹配时，以IsRecipeInSkillLine对当前子／父技能线的明确布尔结果确定归属，明确无关项跳过，不确定时保留旧快照并停止。采样前后professionID／父ID／sourceCounter及当前GUID保持一致。
- 读取GetAllRecipeIDs和逐条GetRecipeInfo，验证连续列表、重复／非法ID、名称、明确learned状态、secret及dummy标记；虚拟条目不存为配方。连续两次候选一致后原子提交。缺字段、nil信息、错误、异专业或中途切换均保留旧批次。
- 全空结果不证明专业没有配方。覆盖始终为部分观察；过滤、折叠或未列出的项目保留旧事实并显示上次快照，不由缺失推出未学。明确返回learned=false才保存未学；已学变化可覆盖该配方的旧事实。
- 关闭专业／离开世界取消排队任务，旧快照不再标为新鲜。Source变化使未执行任务失效；高频列表／学习事件合并采样。Core专业移除后，该专业旧配方留存但不准入当前视图，也不能授权扫描。

## 独立保存、Core和页面

保存范围为 `clientScope={target="Forever",projectID=18,scope="current-character",rulesetState="unknown"}`。以Core GUID、professionID、recipeID关联，不使用名称或列表位置。库只保存配方事实，不复制专业档案；查询返回副本且只允许当前GUID。未来schema、异范围或非法结构在修改前拒绝，不导入Mists库。默认Mists清单若强制加载到Forever，在初始化写库前停止。

最低Core Forever0.2.0／API13，显式检查profession-profile:1、data-domains:1、events:1、localization:1、character-name-format:1、character-identity:1、characters:1、character-cleanup:2、account-view:2、account-entry:2、account-preview-characters:1、account-character-admission:1、account-surface-budget:2及实际方法。旧Core0.1.0缺少专业能力时提示升级并在建库前停止，无本地平行专业采集。

本次复用CAP-001／004／007／009／010，新增专业档案能力记CAP-011。没有输入、物品解析或跨业务查询调用，CAP-002／003／005本目标不适用；原Mists要求保持。

Core页面crafting显示当前角色、专业名称与技能等级、配方、学习及数据状态；Core统一管理字段、角色准入、入口和窗口。滚动使用Core控件，按视口复用行，3003项快照不一次创建3003组控件；主窗及悬停复用同一快照。当前没有额外业务设置，独立入口三通道默认关闭。关于页加入当前目标说明。

新增三字母命令 `/ycr`，注册前已全工作区检查SLASH；未与其它插件冲突，独立探针使用/yct。`/ycr`打开，`/ycr scan`刷新并输出状态，`/ycr status`仅输出状态；0.1.1增加 `/ycr report` 只读采样并展示可复制诊断；无旧别名。共享语言由Core管理，新资源无中文硬编码。

角色清理注册Core v2；取消该角色排队扫描，历史删除回放保留删除之后的新事实；清理其它角色不应影响当前采集。不会自动清理玩家历史。真实SavedVariables位于无限客户端WTF对应YiboCrafting.lua，表名YiboCraftingForeverDB。

## 离线证据

- CraftingForever Smoke **76项通过**，加载真实Core／Crafting清单；涵盖七专业位／副专业ID、正负学习事实、变化、过滤遗漏、本人来源四种拒绝、就绪、重复／空／失败／secret／异专业、保存恢复、清理回放、旧Core／缺能力、错目标、四语言、同源预览及3003条行复用。
- Crafting原7组测试全部通过：CoreAdaptation、CoreNameIntegration、GoalTargets、RecipeScanScheduling、RecipeStateScanner、SearchPerformance、Smoke；MoP原采集、控件、业务目标和扫描保留。
- Core69、Currency60、Mail69、Reputation91、Vault2874通过。Core／Crafting四清单70个Lua文件语法通过；Core Mists1.12.7／Crafting Mists1.2.1构建ValidateOnly通过，无新包或上传。
- 本地化报告生成并查看：Core545资源缺英文／参数差异均0；6个既有未知key均AutoOpen。Crafting原165条候选未在本次扩大迁移；新Forever文件无中文硬编码，四语言模拟不代替客户端布局验收。

## 待实机与发布状态

2026-10-20用户截图（2024e3d1）：0.1.0窗口与专业档案展示通过，制皮26/75与原生一致；另显示剥皮83/150、急救38/75、钓鱼1/75、烹饪1/75，尚未逐项原生对照。本人制皮窗口已打开，但配方读取报错、无配方行，属于实机阻断，不能记为配方采集通过。

0.1.1仅补充定位证据，未放宽采集校验、未宣称根因已修复。重载后保持本人制皮窗口打开，执行 `/ycr report`，Ctrl+C复制报告。报告包含最近一次扫描的失败阶段、配方ID、最多24条API返回摘要及关键接口可用性；每张表最多12个字段、字符串最多160字符，限制值先脱敏。报告仅存会话，不新增SavedVariables或普通入口；不执行制造、不改变原生过滤。诊断界面和可复制内容仍需实机验证。

修复后再验证：学习一门专业后，先在Core角色档案核对名称和技能等级，再正常打开本人原生专业窗口，用 `/ycr`／`/ycr scan` 对照已有配方。确认至少一个已学与一个API明确列出的未学项目；原生界面没有负样本时保持待测，不能凭缺失补造未学。

后续验证：专业升级与新配方、过滤不丢历史、切换／关闭／重开、本人与链接／公会来源、重载及完整退出恢复、语言／入口／预览及MoP共享改动回归。特殊专业、完整目录、材料／产物／冷却、制造场所与账号共享不在本版声明内。

当前新增TOC、Core专业文件及Crafting目标文件，首次验证应完整重启客户端。仍无插件级Forever发行配置，**尚不可发布**；统一状态见[无限服台账](../../Docs/无限服适配与发布验收台账.md)。

本次Core公共能力复核：诊断按钮复用Core.UITheme，文案使用现有localization:1 owner资源；专业域、角色标识、清理及账号页面调用契约不变，无新增公共能力迁移。

2026-10-23集中准备：76项目标回归再次通过，新增7个目标同载及3组探针的联合验证268项通过。本轮未取得 `/ycr report` 实机返回，配方失败尚未定位或修复。新增独立[成长与收藏探针 (探针 TOC)](../../_NonRelease/YiboProgressForeverProbe/YiboProgressForeverProbe.toc)在 `/ypg cooldown` 同时记录准备/本人来源标志、BaseProfessionInfo、全部/筛选ID及配方/归属原始多返回，可与0.1.1诊断交叉核对；不改变正式Scanner校验或业务版本。按[集中批次F01](../../Docs/无限服-集中开发与测试批次-2026-10-23.md)一次打开本人窗口取证；新探针72项通过，实机待测。无正式业务运行diff或Core契约/接入变化。

## 2026-10-24集中实机初始页面

2026-10-24 B01/Crafting页面反馈：用户未按本轮步骤打开原生专业窗口，截图显示YiboCrafting v0.1.1、当前角色天堂-CAMWOW CN1 Realm 2 PvE；专业档案列出制皮33/75、剥皮83/150、急救38/75、钓鱼1/75、烹饪1/75。状态为“专业窗口已关闭，显示上次观察的配方。”，配方表头可见但无数据行。登记0.1.1页面与五项专业档案展示，不将数值判为已与原生专业逐项对照，也不将空配方或关闭提示判为配方采集阻断已修复。原配方失败继续保留，B02一次打开本人专业窗口时采/ycr report、原生对照及/ypg cooldown。证据：`F:/Temp/User/codex-clipboard-4fff5a87-9bf2-440e-a815-4c92135f733d.png`。下一步B01货币总览页面。

## 2026-10-24制皮配方失败复现

2026-10-24 B02失败复现：用户反馈Crafting只能看到急救，看不到其它专业。截图同时显示本人原生制皮窗口33/75及多项制皮配方，Crafting0.1.1顶部制皮33/75一致；插件状态为“配方读取失败或内容变化，已保留上次快照。”，当前可见行均为急救配方，数据状态“上次快照”，包含已学／未学行。制皮当前等级33/75原生对照通过；制皮配方读取失败复现，未将急救历史行误认成成功采集的制皮，也不因页面可滚动推断完整数据库仅有急救。其它专业是否分别失败仍须各自证据。未见用户提供Lua异常，不将业务失败状态等同Lua异常。检查现有Scanner与/ycr report实现：报告会在原生窗口保持打开时重扫，输出state/detail及API原始返回，须先获取报告定位实际失败点，不放宽本人来源／专业匹配／原子保存校验。证据：`F:/Temp/User/codex-clipboard-ff241c96-a4e0-404e-8a3e-2b0b04d05492.png`。下一步保持当前制皮窗口打开执行/ycr report复制完整报告；运行代码与客户端载荷未改。

## 2026-10-24诊断首报窗口关闭状态

2026-10-24 B02诊断报告首次返回：YiboCrafting Forever0.1.1；state=closed、detail=context、inWorld=true open=false；GetAllRecipeIDs/GetRecipeInfo/GetProfessionInfoByRecipeID/GetBaseProfessionInfo/IsRecipeInSkillLine均function。无API调用trace，故本次/ycr report触发的重扫在Context窗口检查前段停止，不能据此定位先前制皮配方失败点，也不能把API存在判为返回正确。代码核对：open由TRADE_SKILL_SHOW/CLOSE事件设置，Context还要求ProfessionsFrame可见；report会先重扫并重置trace，可能覆盖先前失败信息。实际窗口是否已关闭、事件状态是否不同步尚未区分，不责归用户操作，不判根因。下一步重新打开本人制皮并保持可见，不按Esc关闭，直接聊天/ycr report；若仍closed且原生窗口确实可见，则按窗口状态同步缺陷继续排查。原始报告按本段完整保留；未修改运行代码或载荷。

## 2026-10-24跨专业配方归属补修

2026-10-24 B02配方专业匹配补修（Forever0.1.2，待实机）：用户0.1.1报告state=error、open=true，失败于recipe_profession:461692 expected=165；该ID配方名称“合成戈多克食人魔装”、learned=false，GetProfessionInfoByRecipeID返回parent197/child2948（裁缝），此前正常记录返回parent165/child2945（制皮）。证明原扫描在专业元数据不匹配时整批拒绝，未证明该配方一定不属于制皮。补修对元数据不匹配项调用IsRecipeInSkillLine(recipeID, 当前childID)，明确false后再查当前parentID（两ID相同时只查一次）；任一true时按当前本人专业收录，均false时仅排除该项，未知／受限／缺API／异常仍停止整批并保留旧快照。未硬编码461692或165、197等业务样本ID。两次采集及来源一致性检查保持；全排除后仍pending，不写已知空；已有历史观察按原部分快照规则保留。报告trace增加第二参数，便于实机核对技能线结果。函数签名核对Forever生成文档：https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua#L944 。原报告附件C:/Users/Administrator/.codex/attachments/ce5b6240-6923-4b03-bcb8-9982007f9062/已粘贴的文本.txt不含新增运行脚本指令。

离线：Crafting专项92项通过（含实际失败形状、共用配方child/parent归属、明确异专业、查询失败／非布尔／受限、缺API、两遍变化、全排除保留）；七业务三探针联合268项通过；Mists positive-cache Smoke与RecipeStateScanner通过；Scanner/Namespace语法通过。本地化报告已生成并查看：缺英文0、参数差异0，6个既有未知key均在AutoOpen旧CoreIntegration，本次无玩家可见资源新增。初次新测试夹具曾因模拟重复专业ID导致profile拒绝，修正夹具后专项通过，不将失败首跑隐去为运行修复缺陷。

迁移／Core审查：职责单元原已在Forever/Scanner.lua，无新增共用客户端分支或未迁移职责；只改该目标Scanner、Namespace和Forever TOC版本，Mists加载链与版本不变。继续使用Core0.2.0/API13、profession-profile:1、公开当前角色身份与既有Locale/UI/存储边界；无Core调用接入变化或遗漏，无需更新公共能力迁移条目。SavedVariables/schema不变，未直接访问其它业务插件；旧文件不会新增加载引用，干净／保留旧文件覆盖的正式发行验收仍待。运行文件只有原位修改，不删除或新增加载路径。

部署：Forever YiboCrafting仍为指向仓库YiboCrafting的Junction，已核对；无需复制到Vault或恢复任一独立测试目录。已加载游戏内仍可能为0.1.1；由于本次TOC版本变更，下一步完整退出再启动，核对页面0.1.2后打开本人制皮复验并采/ycr report。未主动操作客户端/WTF，也未自动重载。代码补修与离线通过不解除实机阻断，0.1.2继续待实机，不可发布。

## 2026-10-24 0.1.2剥皮正向样本

2026-10-24 B02/0.1.2首次复验截图：页面版本YiboCrafting0.1.2，用户当前原生打开剥皮窗口86/150，插件专业档案剥皮86/150一致。原生“营地椅子”可见，插件剥皮同名行标“已学／本次已观察”；另有捕兽者工作台与野外指南未学、本次已观察。制皮多条配方行已可见，但均标“上次快照”，证明已有制皮历史观察存在，不据此关闭先前当前制皮采集失败场景。插件状态已为“已采集当前专业可读的配方；尚不代表完整目录，未显示的项目不判为未学。”，无前次配方失败提示。登记0.1.2剥皮等级86/150与营地椅子已学正向样本通过，暂不将原生未显示项的未学状态或全部专业／配方判通过。证据：`F:/Temp/User/codex-clipboard-6574ab00-040d-46f9-9cb2-2c3ad2a04d78.png`。下一步仅切回本人制皮，不reload、不手动刷新，观察状态及原生可见已学配方对应行是否为本次已观察，补原失败场景直接证据。


2026-10-24 B02目标差异补充：用户明确指出“剥皮的配方是无限服特有的，其它游戏版本剥皮是没有制造配方的”。按本次范围记录Forever剥皮制造配方为已取得原生正向样本的目标特性；其它目标保持既有专业规则，本次不得因Forever样本扩展MoP剥皮制造能力，跨版本全局结论不另作未经取证的外推。当前实现已通过Forever本人专业档案及原生窗口／API采集，无新增跨目标剥皮白名单。用户补图仍为原生剥皮86/150、营地椅子；插件剥皮行本次已观察、制皮行上次快照，与前次同场景复用，不追加为制皮实时采集通过。证据：`F:/Temp/User/codex-clipboard-b1f543d5-467b-4314-b789-9b2144674647.png`。下一步切换原生制皮窗口后复验，不重复剥皮已通过样本。

## 2026-10-24 0.1.2制皮失败场景复验

2026-10-24 B02/0.1.2制皮原失败场景直接复验：用户按不手动刷新、切回本人制皮步骤提供截图。原生制皮33/75、营地帐篷可见；插件Crafting0.1.2专业档案制皮33/75，状态为已采集当前专业可读配方，无先前读取失败提示。当前可见制皮未学行均由上次快照变为本次已观察，剥皮营地椅子等行转为上次快照。登记制皮原先整批失败在本场景已不复现，切换专业后的新旧快照标记行为通过；不据截图未显示的营地帐篷插件行推定该已学状态已对照，不判全部专业／配方／恢复验收通过。原生未显示的未学配方仍待明确原生样本核对。证据：`F:/Temp/User/codex-clipboard-6bc559fa-ff1b-4e5f-9de8-928379fbf13a.png`。下一步仅在插件列表向上滚动找到营地帐篷，与原生已学正向样本同屏对照，无需制作、重载或手动刷新。

## 2026-10-24营地帐篷已学正向对照

2026-10-24 B02/0.1.2制皮已学正向样本：用户同屏截图显示本人原生制皮33/75，营地帐篷可选择且有制作按钮和材料需求；Crafting0.1.2对应“制皮／营地帐篷”行明确“已学／本次已观察”，状态为当前专业可读配方已采集。营地帐篷名称、已学和当前观察状态对照通过，结合上一截图制皮失败场景已复验，关闭该具体配方采集阻断的复现项；其它专业、明确未学原生对照、学习变化、过滤遗漏、关闭恢复及跨角色等继续待验，不判整插件测试完成。周围未学行不因未在原生显示而判学习状态准确。证据：`F:/Temp/User/codex-clipboard-5a78b41a-febe-4af3-acf0-46b0c2f1817e.png`。下一步保持本人专业窗口打开，用既有/ypg cooldown再/ypg report取原始专业／配方／冷却输入，复用同次窗口操作；未有真实冷却对象时仍标待样本，不要求制造。

## 2026-10-24专业／冷却原始报告审查

2026-10-24 B02专业／冷却探针报告：用户提交YiboProgressForeverProbe0.1.0 cooldown样本1/session29，build1.60.1.70450、Interface16001、project18、zhCN，原生IsTradeSkillReady=true、linked/guild/guildMember/NPC均false。GetBaseProfessionInfo返回professionID165、skill33/max75、sourceCounter7；GetAllRecipeIDs592项、GetFilteredRecipeIDs11项，列表结构未截断，但此事实不等同业务全目录已验证。详细行仅第1页100条，其中专业归属165共100、learned=true10／false90；100条GetRecipeCooldown均返回nil,false,0,0，未取得正向配方冷却。大量SPELL_UPDATE_COOLDOWN事件仅为原始法术事件，不据此认定专业周期，也不把nil当成业务已完成或无冷却。Todo F04/B13仍待真实对象及前后／到期／重置样本，当前无需制造或逐页强行补采。过滤与全部ID差异解释为可见范围不同的原始事实，不能用原生当前未显示项证明未学状态正确。原始附件C:/Users/Administrator/.codex/attachments/fc7a8973-b57b-4c5a-84f2-e9d7c140f5ce/已粘贴的文本.txt含观察者GUID与事件，保留在附件，不原样复制入仓库；脱敏统计保存_NonRelease/ForeverBatch/Parsed-CurrentCooldownReport.json（仅技术计数、返回形状，已省略角色身份／事件）。本次仅按字面表数据解析，未执行附件Lua。下一步尝试原生过滤器的未学视图，固定一条同名配方核对插件未学／本次已观察；无该过滤选项则记录条件后继续其它专业。

## 2026-10-24未学原生对照待条件

2026-10-24 B02未学配方对照条件反馈：用户明确无限服过滤器看不到未学配方，截图原生制皮过滤菜单仅见提高技能、材料齐备、栏位及其子项，无未学习入口。记录当前客户端／窗口无法通过该过滤器取得明确未学原生样本，跳过此取证路径；未学状态准确性继续待条件，不判通过或不适用，也不因API learned=false与原生未显示直接判已验证。保留既有已学正向和专业切换结果；不要求用户为测试学习、购买或制造。证据：`F:/Temp/User/codex-clipboard-fb583a2a-c3e2-4ad5-bc3b-b97969febe91.png`。后续遇自然可见的训练师／配方书等明确未学来源，再固定稳定ID作对照。下一步切到本人原生烹饪窗口并看Crafting当前专业与已学行，验证另一副专业；学习变化与保存恢复仍分别待测。

## 2026-10-26烹饪等级与切换

2026-10-26 B02/0.1.2烹饪初步复验：用户按切换本人原生烹饪步骤提供同屏截图，原生烹饪1/75与Crafting0.1.2档案烹饪1/75一致；插件无读取失败提示，当前可见行均为烹饪且标本次已观察。原生左侧可见烧烤狼肉、草药烘蛋、接野猪肉（具体名称以客户端原文为准）、滑皮鲭鱼、闪亮小鱼等已学列表，以及选中的基础营火工具包；插件当前滚动位置展示另一批未学配方，不能据此判已学正向对照完成或学习状态错误。登记烹饪等级与专业切换／当前观察行为通过；未学原生对照仍受过滤器条件限制。证据：`F:/Temp/User/codex-clipboard-01d40c15-b0f6-4793-9ffd-7f4a3a9f985c.png`。下一步选择原生“闪亮小鱼”，在插件列表滚动找到同名行，同屏核对已学／本次已观察；不制作、不刷新。跨日期客户端build尚未重新采样，不推定本次已核对新build。

## 2026-10-26烹饪已学正向对照

2026-10-26 B02/0.1.2烹饪已学正向对照：用户同屏截图原生烹饪1/75，当前选中闪亮小鱼，可见配方详情、材料不足和烹饪用火要求；原生列表亦有滑皮鲭鱼。Crafting0.1.2同名闪亮小鱼、滑皮鲭鱼均标已学／本次已观察，烹饪档案1/75与原生一致。登记两条名称／已学／当前观察正向对照通过；材料不足、缺烹饪用火仅为原生可制作条件，不把其当未学，也不新增Crafting可制造能力验收。其余未学行仍未取得原生对照，保持待条件。证据：`F:/Temp/User/codex-clipboard-23474343-79e9-4525-872a-4bf8486aae1a.png`。下一步本人急救窗口，核对等级及原生可见已学绷带与插件同名行；不制作、不手动刷新。

## 2026-10-26急救正向对照

2026-10-26 B02/0.1.2急救正向对照：用户同屏截图原生急救38/75、亚麻绷带已在原生列表且选中；Crafting0.1.2档案急救38/75，同名亚麻绷带明确已学／本次已观察，当前状态为已采集当前专业可读配方，无读取失败提示。登记急救等级、专业切换与亚麻绷带已学正向样本通过。不据其它未学绷带行未在原生列表显示而判未学准确性通过；未制作，不新增学习变化或制造验证。证据：`F:/Temp/User/codex-clipboard-6f91b207-b705-4ec2-a1b5-206bf6c28c5b.png`。下一步查看本人钓鱼入口／原生窗口并与Crafting档案等级对照；是否存在钓鱼制造配方按本目标实际窗口记录，不由其它客户端推定，没有配方窗口时说明实际界面而非要求制造。

## 2026-10-26钓鱼空已学列表与未学目录边界

2026-10-26 B02/0.1.2钓鱼等级与未学目录观察：用户说明当前角色没有钓鱼配方，且其它专业也读到未学项。截图原生钓鱼1/75、搜索框无输入，列表显示“你当前的搜索条件没有任何结果。”；Crafting档案钓鱼1/75一致，钓鱼鱼缸／钓鱼架／钓鱼小屋均标未学／本次已观察，其它专业行标上次快照。登记钓鱼等级与专业切换标记通过；用户当前无已学钓鱼配方反馈按实际范围保留，不将原生空过滤列表扩展为客户端不存在这些目录条目。

当前Scanner枚举GetAllRecipeIDs并保存明确learned布尔值，因此能展示原生已学列表以外的API目录项；此前制皮592全ID／11过滤ID报告亦支持目录与原生显示集合不同。未学条目没有被判为已学，当前不因这项观察擅自更改功能为只显示已学，也不删除历史数据。但API目录／learned=false不证明本服可学习、可获取、来源或完整性；未学准确性独立原生样本仍待条件，不能用“原生没显示”代替对照。钓鱼没有已学正向样本，记待条件，不要求制造／学习。证据：`F:/Temp/User/codex-clipboard-032aef9f-0763-4791-a2e6-232f3cd501be.png`。下一步只关闭原生专业窗口保留插件，观察已有行转为上次快照、数据不清空及状态提示；保存／重启恢复仍并入B15。

## 2026-10-26关闭窗口与本阶段收尾

2026-10-26 B02/0.1.2关闭专业窗口反馈：用户按仅关闭左侧原生专业窗口步骤提供截图，Crafting0.1.2仍显示专业档案与原有配方，状态明确“专业窗口已关闭，显示上次观察的配方。”；原本钓鱼本次已观察行均转为上次快照，当前可见烹饪、剥皮行亦为上次快照，已学／未学标记保留。登记关闭后可见记录不清空、陈旧标记及状态提示通过，不以可见行证明全库逐条一致，也不外推reload或完整退出持久化通过。证据：`F:/Temp/User/codex-clipboard-81df5c4e-edc1-4f6f-acd6-151421b187ad.png`。

B02当前阶段收尾：制皮33/75及营地帐篷、Forever剥皮86/150及营地椅子、烹饪1/75及闪亮小鱼／滑皮鲭鱼、急救38/75及亚麻绷带原生对照通过；钓鱼1/75与空已学列表／未学目录观察已记录；专业切换和关闭标记通过。明确未学原生样本、自然学习／专业等级变化、来源切换其它边界及保存恢复继续待验；真实冷却周期待样本，不判Crafting整插件测试完成。先继续可独立执行的B03天赋取证，B15统一做已采数据恢复，不重复安排本次关闭动作。下一步打开原生天赋并/ybf scan、/ybf report复制原始节点报告，无需洗点、加点或购买。

## 2026-11-27 配方样本与双端矩阵边界

只读核对本机 Forever schema 1 存档。样本包含 1 名角色、5 个专业和 763 条配方观察。用专业 ID 与配方 ID 比对 MoP 固定候选目录 `mop-5.5.4.70032-r5`，结果如下。

| 专业 ID | Forever 观察 | 已学 | API 明确返回未学 | 同专业同 ID 与 MoP 重合 |
| --- | ---: | ---: | ---: | ---: |
| 129 | 32 | 3 | 29 | 13 |
| 165 | 593 | 8 | 585 | 230 |
| 185 | 132 | 4 | 128 | 81 |
| 356 | 3 | 0 | 3 | 0 |
| 393 | 3 | 1 | 2 | 0 |
| 合计 | 763 | 16 | 747 | 324 |

324 条匹配在 MoP 目录都有产物 ID，现有 Forever 快照只保存配方 ID、名称、学习标记与观察时间，配对结果无法验证 Forever 产物关系。样本只有一名角色，尚无同专业跨角色的本机对照。API 明确返回 false、无观察，以及本服可取得性是三个独立事实。

双端矩阵可以共用筛选、行列及分页，候选集合、状态和产物关系由各端提供。Forever 先使用观察到的配方，用缺失状态保留未知，MoP 候选只用于离线比对。制造次数及持有成品目标仍需 Forever 的相应证据。此次保留采集与存档，未改变运行代码。现有 Forever 实际清单模拟 118 项通过。

## 2026-11-27 Forever 配方离线对账

本轮只读复用上节的 Forever 角色快照（5 个专业，763 条）和现有 [候选生成器](../../_NonRelease/YiboCraftingStage0Probe/Tests/BuildCandidateCatalog.py) 的产物、材料投影。使用构建 `1.60.1.71139` 的 DB2，按根专业与配方 ID 关联。另对已观测样本核对原始技能线，避免沿用 MoP 生成器的 rank-high 筛选时丢掉 `44953`（Winter Boots）和 `1255241`（Cleansing Stew）。两条在 Forever 均有技能线、产物和材料。DungeonsForever 本机主插件 2.0.23、专业模块 2.0.3 的静态资料仅作交叉参考，学习来源表标记构建 `1.60.1.70685`。未修改正式目录、扫描或存档，未生成发布包。

### 未命中条目

制皮 `165` 的 **半人马护蹄 `1294289`** 是唯一未命中的学习来源索引条目。本机快照为 `learned=false`。构建 71139 的制皮技能线记录为 `60362`，制造效果记录为 `1315569`，成品为 **`274490`**。每次消耗 **厚皮 `4304` ×12、粗丝线 `8343` ×2**。教学物品为 **图样：半人马护蹄 `274491`**，要求制皮 165，`ItemXItemEffect` 将其链接到 `ItemEffect` 记录 `233894`，教学效果指向 `1294289`。

构建 70685 已有该法术名称、制造效果和图样，却没有该法术的 `SkillLineAbility` 行。71139 已出现该行，这是可证的目录差异。DungeonsForever 未提供生成器，无法确认它漏收的具体筛选条件。Wowhead 把凄凉之地的 Molkar 与 Gorhak 列为卖家，评论中也有曾购买却无法学习的报告。商人、当前报价与本服学习结果仍需本端核对。 [旧构建技能线](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.70685) · [当前构建技能线](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71139) · [图样及商人线索](https://www.wowhead.com/forever/item%3D274491/pattern-centaur-hoofwarmers)

### 命中条目统计

以下分母为命中 DungeonsForever 学习来源索引的 762 条配方。每条在 71139 DB2 都有唯一制作产物 ID，且该 ID 在 `Item` 表存在。每条都有唯一的一组正数材料 ID 与数量。要求 `ItemSparse` 中同时能查到名称时，覆盖如下。中英文两份导出给出相同覆盖数。

| 专业 | 命中 | 成品有名称 | 材料全有名称 | DB2 支持学法 | DB2 支持学法且成品和材料全有名称 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 急救 | 32 | 32 | 32 | 17 | 17 |
| 制皮 | 592 | 482 | 569 | 469 | 394 |
| 烹饪 | 132 | 130 | 130 | 120 | 119 |
| 钓鱼 | 3 | 3 | 3 | 2 | 2 |
| 剥皮 | 3 | 3 | 3 | 2 | 2 |
| **合计** | **762** | **650** | **737** | **610** | **534** |

- **产物与材料**。649 条的成品和所有材料名称都能查到。112 条成品在 `Item` 有 ID、在本次两份 `ItemSparse` 导出缺行。25 条配方涉及 9 个缺名称的材料 ID。DungeonsForever 静态配方表中可逐项比的 667 条，成品 ID 与材料 ID／数量全部一致。
- **学习来源**。610 条有本构建静态证据，包括 599 条连接到具名教学图纸、11 条的技能线标记为按技能自动授予（`AcquireMethod=1`），两组无重叠。610 条都有成品 ID 和材料 ID／数量，其中 534 条还具备完整名称，与上表一致。图纸链接证明物品教授哪个法术，图纸的卖家、掉落、前置与当前可获得性分别核对。
- **交叉参考**。DungeonsForever 为 677 条标记至少一种条件明确且确认的路径，其中 581 条的教学图纸与当前 DB2 相符，108 条带训练师路径（97 条列出 NPC ID），两组有重叠。本轮没有独立的同构建训练师服务表或已验证的训练师／任务样本，单凭这些路径不升级为 Yibo 已确认来源。其余 152 条没有本轮采用的 DB2 学法证据，允许保留待核状态。

### 复核输入

- 产物取 `SpellEffect` 的制作效果 24／157 和正数 `EffectItemType`，材料取 `SpellReagents` 的物品和数量。教学物品以 `ItemXItemEffect → ItemEffect` 的直接学习关系或 `SpellEffect` 学习效果／`SpellLearnSpell` 链为证，只计具名配方类物品。自动授予使用技能线枚举。 [产物 CSV](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139) · [材料 CSV](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71139) · [物品 CSV](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71139) · [技能线枚举](https://main.trinitycore.net/d3/dd1/dbcenums_8h_source)
- 现有 71139 DB2 缓存中用于关联的 `SpellEffect`、`SkillLineAbility`、`ItemEffect`、`ItemXItemEffect` 与 `Item` 已通过同构建重新下载的字节核对。新增导出中，`SpellReagents` 的 SHA-256 为 `be6e987755f7097348eb072073ae3175b3d56016f43f90615a081d33d6affff6`。外部学习表的 SHA-256 为 `6b28e2317f2fc9a99efa0a5f7d639ffea6cdc8bd4bb40ad5a610a637d48aba41`。本轮仓库落档只记录脱敏统计与配方事实。

## 2026-11-28 双端跨角色配方矩阵

- 只读重放 71139 对账使用的 schema 1 本机快照。矩阵收录 5 个专业的 763 条观察，16 条已学、747 条明确未学。制皮 2152 为已学，半人马护蹄 1294289 为未学。快照只有一名真实角色，第二列用合成角色验证缺失 2152 显示「？」且只命中未知筛选。DB2 产物、材料、学法及可取得性不参与运行时学习状态判定。
- 双端从 `Common/RecipeMatrix.lua` 共用配方名／ID 和状态筛选、专业分组、状态文字与颜色、角色表头、分页和行复用。无限服主窗与悬停均从当前服务器范围和角色准入内的观察取配方并集。冲突观察按 GUID 分列，历史观察标明上次快照，已确认移除的专业退出该角色的配方数据。主窗与悬停的临时筛选分别保留，悬停应用 Core 字段配置。MoP 主窗保留已验的配方对照，可点「角色矩阵」切换，点「配方对照」返回。MoP 继续使用本端目录、法术快照和既有制造目标入口，无限服制造目标留待后续。
- 源码清单为 `YiboCrafting_Mists.toc`（50504）与 `YiboCrafting_Forever.toc`（16001），源码默认 `YiboCrafting.toc` 仅提示，单目标包的构建清单名为 `YiboCrafting.toc`。MoP 页适配移至 `Mists/AccountPage.lua`，旧根路径与历史空操作文件不被现行 TOC 引用，无 XML 或间接加载。技术名与安装目录均为 `YiboCrafting`，两端分别沿用 `YiboCraftingDB` schema 2 和 `YiboCraftingForeverDB` schema 1。按实测目标保护、Core 就绪、API14 和所需能力在业务写库前检查。Forever 新增已存在的 `pixel-line:1` 及共用矩阵方法检查。实际清单回放覆盖误目标停止、单次初始化与旧档读取。
- 复用 Core 的角色名称和表头（CAP-001／004）、输入（CAP-002）、双语 owner 资源（CAP-009）、物理像素线（CAP-013）及紧凑布局（CAP-014）。Forever 延用公开专业档案（CAP-011），MoP 已有物品及制造目标调用（CAP-003／005／008）经目标适配保留。Core 契约版本沿用。
- Forever 实际源码清单 120 项模拟、加载本机存档后 125 项通过。MoP 实际清单回放通过主窗切换、学习单元格、启动与旧档；CoreAdaptation、SearchPerformance、采集及制造目标专项通过。MoP 旧 CoreNameIntegration 和 Smoke 在未改动的 HEAD 同样启动断言失败。两端统一构建 `ValidateOnly` 通过，已查看语言报告，双语资源无缺英文或格式参数差异。旧根路径残留仅核对加载引用。此次沿用 MoP 1.3.0／Forever 0.2.0 源码版本，无新包。
- 实机待测。由于 TOC 加载路径有变，两端完整退出重开后查看主窗与悬停。MoP 核对两种主视图切换与已学入口，Forever 核对同一配方的三态、离线角色及切页，并在退出重登后核对原快照。真实保留旧文件覆盖、完整退出恢复和新版本发布状态继续待验。


### 2026-11-28 源码实机截图

- MoP 1.3.0 主窗显示配方对照、5297 条配方和「角色矩阵」按钮。悬停在「所有服务器」范围显示 5 名角色及 6／367 条附魔配方。同一行能同时显示不同角色的已学与未学，已有目标手势提示可见。
- Forever 0.2.0 主窗显示 763／763 条已记录配方及 5 门专业技能。悬停显示 5／763 条配方。两个界面中亚麻绷带显示已学，丝质绷带显示未学，当前角色表头以省略号截短。
- 本次截图确认双端主窗和悬停可显示、可见条目的状态一致。MoP 主窗矩阵切换及目标操作、Forever 第二角色的未知格与分页、双端保留旧文件覆盖及完整退出恢复仍待实机证据。

### 无限服角色表头列宽修正

Forever 0.2.0 工作树的主窗和悬停改用 Core 实测角色显示名宽度，并以该宽度作为列宽下限。横向空间不足时由 Core 分页，表头与配方单元格继续使用同一列宽。复用 CAP-001／004／014 的公开方法并在写库前检查方法可用，Core API14 与既有能力版本沿用。此次未修改清单、初始化流程及存档。Forever 124 项源码模拟和 129 项含旧档回放通过，双端构建预检及 MoP CoreAdaptation 通过。2026-11-28 用户确认重载后主窗和悬停的角色名均完整显示，本项实机通过。制造目标留待后续，本轮未打包。

## 2026-11-28 无限服专业配方资料

- 以客户端构建 1.60.1.71139 的 DB2 为基础，按根专业 ID 和配方 ID 生成 12 个专业的 2529 条资料。2311 条有成品 ID，2494 条有唯一可用的材料及数量，2012 条有教学物品，33 条有技能等级自动授予。附魔可只有材料和学法。资料未命中或存在多组材料时保留缺项，避免将未知显示为零材料。根职业技能「毒药」属于单独角色技能，本次 12 个专业范围未纳入。
- DungeonsForever（yuanyuande，主插件 2.0.23／专业模块 2.0.3）的 2549 条参考记录有 2527 条按同专业同 ID 命中。可比成品 1952 条一致，材料 1947 条一致、5 条有差异，以本服 71139 DB2 为准。1795 条至少有一个教学物品 ID 一致。仅取参考表中有明确条件标记的来源，保留 458 条配方的训练师线索。经本端教学关系校验，842 条配方附有商人线索，84 条配方附有任务线索，均保留待复核标记。 [DF 项目](https://www.wowforeveraddon.com/addon/dungeonsforever/)
- Wowhead Forever 逐项核对吉尔吉斯、玛格拉姆的 12 张图纸，经 DB2 将图纸 ID 连接到配方，补 24 条按声望区分的商人线索。例如半人马护蹄 1294289 的图样 274491，Molkar 提示为尊敬／15 个图腾，Gorhak 为崇拜／60 个图腾。攻略资料只作取得路径参考，当前库存、报价和角色能否学习仍需游戏确认。 [吉尔吉斯军需官](https://www.wowhead.com/forever/guide/reputation/gelkis-clan-centaur-quests-quartermaster-rewards) · [玛格拉姆军需官](https://www.wowhead.com/forever/guide/reputation/magram-clan-centaur-quests-quartermaster-rewards) · [半人马护蹄图样](https://www.wowhead.com/forever/item=274491/pattern-centaur-hoofwarmers)
- 主窗与悬停的已显示配方行可查看资料 Tooltip。物品名称按需复用 Core ItemResolver，游戏暂未返回时显示物品 ID。目录只补资料，角色学习状态和矩阵候选仍依赖观察快照。制造目标留待后续。运行时没有 DF 依赖或网络请求。
- [生成器](../../_NonRelease/YiboCraftingStage0Probe/Tools/BuildForeverRecipeCatalog.py) 的 `--db2` 接受一个或多个含同构建 CSV 的目录，`--df-data` 接受已安装 DF 专业模块的数据目录，`--output` 可指定复现用文件。目录头部记录 8 个 DB2 和 2 个 DF 输入的 SHA-256。输出按专业及配方排序，已验证重新生成的字节一致。 [技能线](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71139) · [成品效果](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139) · [材料](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71139)
- Forever 0.2.0 源码 `YiboCrafting_Forever.toc`（16001）新增目标专属目录及 Tooltip，构建输出名为 `YiboCrafting.toc`。源码默认提示清单及 Mists 1.3.0（50504）没有引用新增文件。无 XML 或历史路径复用。技术名与目录维持 `YiboCrafting`，Forever 存档 `YiboCraftingForeverDB` schema 1 与 MoP 存档 `YiboCraftingDB` schema 2 沿用。启动在写库前检查目标、Core 就绪和 API14，新增公开 `item-resolver:1`／GetInfo（CAP-003）及 UITheme:ShowTooltip（CAP-004）检查，语言复用 CAP-009。实际清单回放覆盖误装、缺能力、单次初始化和旧档读取。已静态核对旧文件保留时的清单引用。
- 含本机旧档的实测数据回放 136 项通过，763 条观察均关联到成品和材料，原配方名称、学习状态和界面数量保留。双端构建预检与 MoP 清单回放通过。已核对本地化报告，新增 Tooltip 文案中英文完整、格式参数一致，报告误报的共享 UI 键逐项核过。实机需完整退出重启以读取新增 TOC 引用，进一步核对配方 Tooltip、物品名称与商人提示。实际覆盖及完整退出恢复待验，本轮无新包。

### 成品图标和物品链接

Forever 0.2.0 主窗和悬停在配方名前显示成品图标。已知单一成品的 2311 条配方均有同端构建 71139 的图标，取 `Item.IconFileDataID` 或唯一的默认外观图标。图标悬停显示原生物品提示。普通点击打开物品链接，Shift＋点击按游戏原生规则插入聊天链接。物品链接尚未缓存时显示原生物品提示。只提供附魔效果等无成品项保留配方名和原有配方提示。

沿用 CAP-003 ItemResolver:GetInfo 取得原生链接，复用既有 API14 门槛和运行清单。构建输入哈希增加 `ItemAppearance` 与 `ItemModifiedAppearance`，目录按生成器重新生成。真实清单和旧档共 141 项回放通过，涵盖实际成品 ID 与图标、物品提示、普通和修饰键链接及隐藏字段清理。双端构建预检通过。2026-11-28 用户确认重载后主窗与悬停成品图标均正常，点击可打开物品链接，Shift＋点击可将链接插入聊天。本项实机通过。制造目标留待后续，本轮未打包。

### 双端共用成品图标和链接

MoP 1.3.0／Forever 0.2.0 工作树从 `Common/RecipeProduct.lua` 共用成品图标绘制、原生物品提示、普通点击打开物品链接和 Shift＋点击插入聊天。各端继续提供本端成品 ID 与图标。MoP 配方对照、矩阵及既有专业详情沿用原选择逻辑，成品按钮的中键、Ctrl＋左键和「+」菜单先走原制造目标适配。无限服制造目标留待后续。

两个源码目标清单 `YiboCrafting_Mists.toc`（50504）及 `YiboCrafting_Forever.toc`（16001）各加载共享文件一次，玩家包构建输出名仍为 `YiboCrafting.toc`。默认提示清单与历史文件无共享模块引用，无 XML 间接加载。两端技术名、目录、存档及既有 schema 沿用，误目标保护、Core 就绪与 API14 检查仍在写库前执行。复用 CAP-003 的 `item-resolver:1`／GetInfo，MoP 补上实际方法检查。MoP 的 CAP-005／008 目标提供方、动作内容及能力门槛沿用。无新增语言字段。

Forever 含旧档回放 141 项通过，MoP 实际源码清单回放与 CoreAdaptation、搜索、附魔和跨服目标专项通过。成品交互专项经真实 MoP 目标绑定核对普通点击、聊天链接、中键、Ctrl＋左键、菜单及行复用。双端统一构建预检通过，未打包。由于清单增加共享文件，两端实机需完整退出重开，再核对物品提示与链接，MoP 另核对原制造目标交互。实际覆盖与完整退出保存恢复待验。

2026-11-28 截图反馈后，玩家提示中的训练师、商人和任务线索采用通用标签，训练师线索收为单行，移除 NPC 编号列表。成品、材料及待复核标记沿用。含旧档回放 143 项及 Forever 构建预检通过。2026-11-28 用户确认文案已更新，截图显示通用商人标签、教学物品和待复核标记。

厚丝质绷带 7929 的教学物品 16112 已按 Forever 数据库的出售列表交叉核对。商人 2805 为阿拉希高地的 Deneb Walker，13476 为尘泥沼泽的 Balai Lok'Wein。当前服务器的货单、库存、购买权限及实际学习仍待游戏确认。商人复核以原生窗口中对应物品为证，购买和学习分别登记。 [Forever 手册的出售列表](https://www.wowhead.com/forever/item=16112/manual-heavy-silk-bandage)

### 配方来源交叉核对

2026-11-28 按用户确认的口径，两份无限服参考数据一致即可去掉「待复核」。训练师按同专业、同配方和训练来源核对，结论限来源类型。商人和任务分别按教学物品 ID 与 NPC／任务 ID 匹配，同时要求 71139 DB2 的教学关系成立。核对通过的关系与未匹配的线索按条显示。目前核对通过 22 条配方的训练师来源、178 对教学物品和商人、3 对教学物品和任务。未匹配到同端资料或字段有差异的条目保留待复核。出处记录在[交叉核对输入](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json)，生成器拒绝把缺少本地对应关系的记录写成已核对。

丝质绷带 7928 的同端专业表标为训练师来源。厚丝质绷带 7929 与魔纹绷带 10840 的两本手册在同端资料中均有 2805、13476 两个出售 NPC。两类结果均在矩阵 Tooltip 去掉待复核。此次不登记即时库存、价格或玩家权限。 [无限服急救目录](https://www.wowhead.com/forever/skill=129/first-aid) · [厚丝质绷带手册](https://www.wowhead.com/forever/item=16112/manual-heavy-silk-bandage) · [魔纹绷带手册](https://www.wowhead.com/forever/item=16113/manual-mageweave-bandage)

Forever 源码版本、TOC、存档和能力门槛沿用。复用 CAP-003 解析物品与 CAP-009 中英文文案，制造目标留待后续。真实旧档回放 146 项、Forever 构建预检通过，游戏内重载后的文案待复验。本轮未打包。

2026-11-28 用户确认重载后，厚丝质绷带的两条商人提示均已去掉「待复核」，该项实机通过。

继续对照同端资料，新增匹配 144 对教学物品与商人、4 对教学物品与任务。累计 322 对商人、7 对任务、22 条训练师来源去掉标记。其余 1305 对商人、88 对任务、436 条训练师线索仍保留标记。主要新增批次包括暴风城烹饪商人、红脊山专业商人、木喉要塞及海加尔山商人。出处和匹配 ID 保存在[交叉核对输入](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json)。 [肯多尔·卡邦卡](https://www.wowhead.com/forever/npc=340/kendor-kabonka) · [木喉要塞军需官](https://www.wowhead.com/forever/guide/reputation/timbermaw-hold-quests-quartermaster-rewards)

中文提示例如「教学物品 《手册：厚丝质绷带》」，商人及任务行采用同样的物品格式，保留游戏原名中的冒号。书名和《》均按 Core 读取的物品品质着色，物品名暂不可用时显示 ID。此次 Forever 将 CAP-003 能力门槛提升到 `item-resolver:2`，API14 与存档沿用。现存 763 条观察逐条回放，148 项通过，双端构建预检通过。2026-11-28 用户确认重载后技能书的《》与物品品质色均显示正常，本项实机通过。本轮未打包。

2026-11-28 继续核对剩余来源。新增 94 对商人与教学物品、14 对任务与教学物品，累计通过 416 对商人、21 对任务、22 条训练师来源。仍待核对 1211 对商人、74 对任务、436 条训练师来源。商人按同端 NPC 货单或物品出售列表和 ID 匹配，任务按同端任务奖励与教学物品匹配。本轮优先覆盖烹饪商人、灰谷与菲拉斯等地的专业货单，以及西部荒野、洛克莫丹、湿地的烹饪奖励和锻造、制皮任务。仅更新有对应证据的来源，保留其他待复核标记。 [凯尔希·杨斯的货单](https://www.wowhead.com/forever/npc=2664/kelsey-yance) · [猪肝馅饼任务](https://www.wowhead.com/forever/quest=22/goretusk-liver-pie) · [暗纹面罩任务](https://www.wowhead.com/forever/quest=3402/the-undermarket)

本批只改交叉核对输入和生成目录。生成结果逐字节复现，Forever 实际源码清单及旧档回放 148 项、构建预检通过。新版来源提示待重载实机复验，未打包。

## 2026-11-28 无限服主窗浏览全专业目录

Forever 0.2.0 主窗默认合并 12 个专业的 2529 条目录配方与角色观察。即使账号角色未学裁缝，也可选裁缝并按客户端配方名或 ID 搜索暗纹面罩（12086）。目录行使用客户端法术名，暂缺名称时显示配方 ID。勾选「仅看账号已观察」可按当前账号视图范围只看观察过的配方，悬停沿用观察摘要。现有观察明确记录已学与未学；缺观察显示「？」，由 Core 确认角色没有该专业时显示「—」。MoP 1.3.0 主窗已有全目录浏览，沿用既有流程。

全目录合并与专业适用性判定在 `Forever/`，共用矩阵增加「—」的显示。复用 Core 专业档案、账号视图、复选框及语言服务，Forever 沿用 API14 及现有能力版本，启动检查新增使用的控件及文字测量方法。两端继续使用原目标清单与存档，误目标保护及幂等注册沿用现有入口。无文件迁移或新增清单引用。

含 763 条实际观察的 Forever 回放共 155 项通过，覆盖目录去重、暗纹面罩搜索、无角色范围、学习状态和观察筛选。MoP 实际源码清单回放及 Core 接入回归、双端构建预检通过。2026-11-28 用户确认重载后，未学裁缝的角色可以搜索暗纹面罩，「仅看账号已观察」筛选正常，这两项实机通过。覆盖安装和完整退出恢复沿用既有待验项。本轮未打包。

### 新一批配方来源核对

2026-11-28 新增核对通过 46 对商人和教学物品、40 对任务和教学物品、11 条配方的训练师来源。商人样本包括炼金商人和维恩·月瞥的裁缝图样，任务样本包括君王板甲、精制秘银和蛮皮图样，训练师样本来自裁缝和炼金。同一配方可同时有已核对与待复核的来源。逐项证据和 ID 见[交叉核对输入](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json)。[裁缝配方来源](https://www.wowhead.com/forever/guide/professions/tailoring-overview-trainer-locations-recipes) · [炼金配方来源](https://www.wowhead.com/forever/guide/professions/alchemy-overview-trainer-locations-recipes) · [君王板甲护肩任务](https://www.wowhead.com/forever/quest=7659/imperial-plate-shoulders)

本轮去掉 97 个标记。重新统计生成目录，剩余 **1624 个标记，涉及 1058 条配方**。其中商人 1165 对、任务 34 对，训练师来源按每条配方一行计 425 条。累计交叉核对通过 462 对商人、61 对任务、33 条训练师来源。Forever 含旧档的 155 项离线回放及构建预检通过，新一批来源提示待重载复验。只更新来源数据，未打包。

### 剩余任务奖励核对与商人实机取证

2026-11-28 先逐一核对剩余 34 对任务奖励。对照 Wowhead 无限服任务奖励栏和教学物品链接的实际 ID，34 对均吻合。随后从同端专业升级表中确认 27 对商人与教学物品，以及 89 条训练师来源。训练师按专业与配方匹配，确认的是该配方可由专业训练师教授。共去掉 150 个标记。逐项记录见[交叉核对输入](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json)。[制皮任务奖励](https://www.wowhead.com/forever/quest=92817/leather-technique) · [锻造来源表](https://www.wowhead.com/forever/profession-leveling-guides/blacksmithing?guide=3) · [工程来源表](https://www.wowhead.com/forever/profession-leveling-guides/engineering)

生成目录还剩 **1474 个标记，涉及 929 条配方**。商人 1138 对，任务 0 对，训练师 336 条。累计交叉核对通过 489 对商人、95 对任务、122 条训练师来源。目录可逐字节复现，155 项含旧档回放及 Forever 构建预检通过，更新后的游戏提示待重载复验，未打包。

「商人出售」包括使用「商人青睐」兑换的教学物品。无限服原生货单截图若能确定 NPC 与教学物品，即可作为对应出售关系的实机证据，无需另找网页交叉核对。价格和货币在画面上清楚可辨时，也可一起登记实际兑换条件。同一 NPC 有多页货单时按截图可见条目登记，角色当前声望或阵营看不到的条目继续按原证据处理。本批尚无新增用户货单截图。

### 赤脊山三角路口游戏货单

2026-11-28 用户在赤脊山三角路口提交 21 张截图，覆盖当前指向的 7 名艾泽拉斯贸易局商人和纺织补给篮。按页记录每对 NPC 与教学物品及货币价格。截图证据确认 313 对目录教学物品，309 对用商人青睐，4 对用金银币。其中 159 对去掉待复核标记，147 对补充实机证据，7 对补为新的卖家来源。按实际货单排除专业认证、材料、工具和其它商品。阿林希亚第 3 页及第 2 页 3 个截断的英文名称缺少可确认画面，未外推到其它 NPC。截图页号、文件名和商品 ID 见[来源证据](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json)。[纺织补给篮 NPC 编号](https://www.wowdb.cn/forever/npc-256741.html)

凯尔茜·桑登同时出售青睐冰沙食谱和银币鼠尾鱼食谱。截图中烤鼠尾鱼为 5 银、美味鼠尾鱼为 50 银。纺织补给篮新增亚麻材料包图样 1 银 50 铜、毛纺材料包图样 2 银 50 铜。跑点表更新对应价格和实机状态，配方提示继续使用既有商人出售格式。

当前剩余 **1315 个标记，涉及 911 条配方**。商人 979 对，其中青睐 189 对、其它 790 对。训练师 336 条，任务 0 对。含旧档回放 157 项、目录生成复现及 Forever 构建预检通过。货单关系已有实机证据，更新后的插件提示待重载验收，未打包。

### 铁炉堡和暴风城实机货单

2026-11-28 用户提交 12 张无限服实机截图。11 张商人货单按实际 NPC 和教学物品确认 44 对金银币出售来源，39 对去掉待复核，另 5 对补充实机价格。格雷塔的训练窗口确认 6 条可训练制皮配方，其中月光长靴、鱼人鳞片鞋、黑皮战靴和黑色雏龙便鞋也有钢轴奶奶出售的图样。训练来源和图样来源同时保留。商人价格与拍摄坐标按截图登记，埃瑞克本次仅覆盖第 2 页。证据见[来源输入](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json)。

当前剩余 **1270 个标记，涉及 904 条配方**。商人 940 对，其中青睐 189 对、其它 751 对。训练师 330 条，任务 0 对。157 项含旧档回放和无限服构建预检通过，更新后的插件提示待重载验收，未打包。

### 商人货单与训练师记录交叉核对

2026-11-29 新确认 644 对商人和教学物品，其中商人青睐 186 对、其它 458 对，并确认 264 条配方可由专业训练师教授。已有的用户截图直接作为实机证据。商人按已记录的 NPC 和物品匹配，海加尔山和赞达拉的部分货单用客户端唯一对应的英文物品名关联 ID。训练师按 NPC 与教授的法术 ID 匹配，每条配方保留一处实际观察作为出处。仅登记可获取的来源，价格、购买资格和库存继续按各自证据处理。[交叉核对输入](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json) · [Aisarra Nightmeadow 货单](https://www.wowhead.com/forever/npc=264797/aisarra-nightmeadow) · [Rin'wosho 货单](https://outof.games/realms/forever/npc/14921-rinwosho-the-trader/)

数据包含 Efficient Games 的玩家采集记录，按配方目录筛选并关联。记录覆盖 `1.60.1.70790` 至 `1.60.1.71139` 的多个无限服构建，逐组保留实际构建和出处。[Efficient Games](https://efficient.games) · [EG Link 数据](https://github.com/JIVESCORP/eg-link-output-wowf/tree/62b0bbc6786fb719ace03c57b39f3255e908f06f/data/wowf) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

剩余 **362 个待复核标记，涉及 275 条配方**。商人 296 对，其中青睐 3 对、其它 293 对。训练师 66 条，任务 0 对。目录生成逐字节复现，157 项含旧档回放和 Forever 构建预检通过。本批来源已保存，游戏内提示待重载复验，本轮未打包。

### 商人跑点去重与版本来源复核

2026-11-29 继续匹配同端商人货单和训练表，新增确认 213 对商人及 40 条训练师来源。海加尔山 Aisarra Nightmeadow 的 20 对余项对上完整货单。普通商人按 NPC 与教学物品 ID 对照两份目录，附魔与专精训练按专业、训练表及客户端配方名匹配。旧赛季货单、青睐图纸的上线前后差异和部分工程专精的训练／图纸冲突继续待复核。核对结果用于确认来源，价格和库存按原证据处理。[逐项证据](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json) · [海加尔山货单](https://foreverquestlog.com/npcs/264797/) · [附魔训练表](https://www.wowhead.com/forever/npc=11073/annora)

从目录排除 13 对 Happy Camper（277945）测试服商人来源，保留对应蓝图及配方。插件目录剩余 **96 个待复核标记，涉及 71 条配方**，其中商人 70 对、训练师 26 条、任务 0 对。跑点表移除已有实机货单截图的 19 名商人以及相关建议路线、配方明细和替代 NPC；截图证据继续保存在来源输入。过滤后的跑点表剩余 69 对商人来源待核，其中青睐 2 对。目录逐字节复现，158 项含旧档回放和 Forever 构建预检通过，插件提示待实机重载复验，未打包。[Happy Camper 版本标记](https://www.wowhead.com/forever/npc=277945/happy-camper) · [测试服货单](https://warcraft.wiki.gg/wiki/Happy_Camper)

### 专门训练来源与旧赛季货单复核

2026-11-29 新增确认 5 对商人来源、8 条训练师来源。包括安多洛夫的两张锻造图样、变色治疗药水的 5 个条目、制造秘银杆设计图的工程配方和安诺拉的两项胸甲附魔。根据已有售书证据与训练师职业误配，删除铁转金、秘银转真银的 2 条采矿训练线索。按明确点名的 3 张图纸排除对应的诺莫瑞根旧赛季出售关系，保留配方与教学物品。[逐项证据](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeSourceEvidence.json) · [变色治疗药水训练表](https://questing.wiki/wow-forever/npcs/1937/training/) · [转化配方误配](https://questing.wiki/wow-forever/professions/alchemy/) · [诺莫瑞根来源勘误](https://www.curseforge.com/wow/addons/craftsmart/files/9711384/additional-files)

目录剩余 **78 个待复核标记，涉及 53 条配方**。商人 62 对，过滤后的跑点表保留 61 对，继续排除 19 名已拍过货单的商人。剩余 16 条训练线索均属工程专精，现有资料同时出现训练和图纸记录，保留待复核标记。商人未决线索主要为诺莫瑞根旧赛季货单、六座主城补给官的版本差异、合剂兑换货币和两张青睐图纸的上线变动。159 项含旧档回放、生成复现及 Forever 构建预检通过，游戏内提示待重载验收，未打包。[工程专精来源表](https://www.wowhead.com/forever/guide/professions/engineering-overview-trainer-locations-recipes) · [青睐图纸的上线报告](https://www.wowhead.com/forever/item=264221/schematic-gnomish-army-knife)

2026-11-29 继续核对工程专精来源，依据专精配方表和训练师清单确认 15 条训练来源，保留对应图纸来源。剩余 63 个待复核标记，其中商人 62 对、训练师 1 条。含旧档的 159 项离线回放和 Forever 构建预检通过。跑点表仍为上一轮结果，本轮继续核对后统一整理。[工程专精配方表](https://www.hardcorehelper.com/forever/guides/engineering-specializations)

2026-11-29 复核剩余来源时发现旧赛季供应官货单包含符文物品，部分目录仍将其与无限服商人资料合并；Jornah 的位置及货单在资料之间存在冲突，相关 24 对暂保留待复核。地精火箭靴同时存在技能书与旧训练师记录，正式服训练来源暂未确认。[供应官历史货单](https://foreverbase.org/en/db/npc/214070/) · [Jornah 无限服位置](https://warcraft.wiki.gg/wiki/Jornah) · [地精火箭靴图纸](https://foreverdb.net/item/7192)

2026-11-29 剩余工程图纸复核：结构图 221336 在同端资料中指向千针石林的 Maximillian，但货单标为「出售物品有变化」，仍需正式服货单确认。地精火箭靴既有旧训练清单，也有无限服图纸来源，保留训练待复核标记。[图纸 221336](https://www.wowhead.com/forever/item=221336/schematic-goblin-mining-helmet) · [地精火箭靴图纸](https://foreverdb.net/item/7192)

### 配方悬停与名称目录

2026-11-29 每个教学物品只显示一次，下方列出商人的「地图 - 姓名」及适用的声望、兑换要求，任务奖励也归在对应教学物品下。技能 1 点的配方显示「学习此专业时一并学会」，更高门槛直接显示所需技能点数。来源核对状态保留 63 个待复核标记。

全目录涉及 289 名商人，其中 288 名有姓名和地图，Namdo Bizzfizzle 的地图待确认。物品名称依次使用客户端缓存、同构建名称表及明确标注的名称参考。目录覆盖 4204 个同构建物品名称，吸血鬼披巾、图样和其拉丝绸卷的 3 个名称采用探索赛季同 ID 参考。其余 545 个物品由 Core 向客户端请求名称，无法读取时显示「物品名称待确认」及 ID。名称资料仅用于展示。 [名称输入](../../_NonRelease/YiboCraftingStage0Probe/Tools/ForeverRecipeDisplayNames.json) · [吸血鬼披巾、图样和材料的名称参考](https://www.wowhead.com/classic/cn/item=234241)

生成目录时，`--db2` 同时提供 71139 的英文 `ItemSparse.csv` 和简中 `ItemSparse.zhCN.csv` 所在目录。悬停沿用已声明的 Core `item-resolver:2`，名称返回时刷新当前行的 tooltip。164 项含旧档回放、目录逐字节复现和 Forever 构建预检通过。重载后待实测喷毒软靴、唤魔者的束带、吸血鬼披巾和劣质磨刀石的悬停，本轮未打包。

### 塞拉摩岛商人实机货单

2026-11-29，海伦妮亚·奥德恩（4897）位于尘泥沼泽的塞拉摩岛，截图中的玩家坐标为（66, 52）。商人第 2 页确认出售烤迅猛龙肉食谱 50 银、神秘杂烩食谱 30 银、鱼人鳞片护腕图样 28 银。这三条出售关系已在目录中。跑点表已移除该商人，当前仍有 61 对商人来源待核。
