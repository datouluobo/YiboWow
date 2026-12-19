# Core 1.28.0／0.18.0／0.15.0 与 TaskHub 1.1.0：本地候选包（2026-12-19）

状态：**本地候选包，未上传任何渠道**。源码提交 `94a16f1`（已推送 `origin/main`），统一构建器正式构建（`-Channel Player`，中性包名），构建校验通过；同目标旧包已按规则归档。离线回归 152 份通过（`YiboHunterPets/_NonRelease/Tests/RouteTransitionSpec.lua` 需传入安装路径参数，不属于离线回归）；**实机验收未完成**。

上一版 Core 1.27.0／0.17.0／0.14.0 与 TaskHub 1.0.0 已于 2026-12-19 发布（CurseForge、Wago）。

## 本版内容

- Core：悬浮动态框行着色（`floating-display:2`，FeedRow `forWhom`／`emphasis`）；修复无限服右键菜单点了没反应；菜单改为扁平行；展开的悬浮框悬停显示「编辑摆放」「收缩」；玩家更新说明窗口与账号页（`Runtime/ReleaseNotes.lua`、`UI/ReleaseNotes.lua`、`UI/AccountPages/ReleaseNotes.lua`）。
- TaskHub 1.1.0：「此处」行不再重复地点；受益角色与 NPC 名交给 Core 着色；中枢行右键菜单修复；设置侧栏不再出现两条「行动中心」。

## 产物

| 插件 | 目标 | 文件 | 字节 | SHA256 |
| --- | --- | --- | --- | --- |
| YiboCore | Mists | `YiboCore-mists-v1.28.0-api16.zip` | 1744321 | `BD8FE1960DBFD2AAA29BCF9AC4DDD77331C58548C00DC931F62FE47F365ECB6D` |
| YiboCore | Forever | `YiboCore-forever-v0.18.0-api16.zip` | 1741146 | `AE55B2C4C8B0A640366991A0DAC37387A74DF63D419A1C78AD5E9808475FC077` |
| YiboCore | Retail | `YiboCore-retail-v0.15.0-api16.zip` | 1738589 | `82B6A50BEFDE8DF5DF345F09E3BEAE6EC63E08C14518E5E1FD86CB2A979E4E49` |
| YiboTaskHub | Mists | `YiboTaskHub-mists-v1.1.0.zip` | 1885776 | `520F219848F9505235E2100B85653ED750065A74A7D0A81C7532EB0262BFA505` |
| YiboTaskHub | Forever | `YiboTaskHub-forever-v1.1.0.zip` | 1884257 | `CE3E2DDB3BEB0CFD58B877A8ABF29BD7E489CDC7D2FEFE2B19D60A38A976209A` |

## 上传前

- [ ] 实机：右键菜单四项可点、悬停按钮位置、中枢行着色、更新说明窗口首次登录弹出与账号页。
- [ ] 顺序：Core 三端先，TaskHub 后。TaskHub 1.1.0 在旧 Core（1.27.0／0.17.0）上仍能运行，只是没有新着色与菜单样式。
