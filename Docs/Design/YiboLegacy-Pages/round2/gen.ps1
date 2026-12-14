[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot
$ref = Join-Path $D '..\round1\A-挑战矩阵.png'

$common = @"
High-fidelity UI concept screenshot of a World of Warcraft addon window, Chinese interface. Use the reference image ONLY for visual style, window chrome, colors, fonts and the overall frame; do NOT copy its table content. Flat dark teal YiboCore identity: background #050B0F, chrome #091B20, alternating flat row fills #06171B and #0D282B, thin muted teal rules #1F6B6E, text #E6F5F7, secondary #A4C3C8, accent green #20E070, amber #E0B040 for near/waiting, gray for not scanned / unknown / not applicable. Flat dense practical game-addon table, NOT a web dashboard: no shadow cards, no gradients, no giant icons, no decorative backgrounds. Small 18-20px WoW-style icons only. Adjacent rows and panels share ONE 1px divider, never double borders. Crisp accurate readable Chinese text, single-line rows, nothing clipped. STRICT GRID: every value sits exactly under its own column header; columns align perfectly in every row.
FIXED FRAME (identical in every page of this set): Window header left WoW logo, '[Yibo] 传承助手', divider, small '账号传承总览'; right '排序：最近登录 ▾', '设置', '×'. Far-left Core navigation column: 总览, 角色, 构筑, 制造, 邮件, 行动中心, 传承助手 (selected, flat green tint), 仓库.
Next, a CHARACTER COLUMN about 250px wide: top '账号已获 32 / 65 点' (32 green) and small gray '每个角色最多可投入 16 点'; heading '本账号的角色'; four character rows, each with square class icon, class-colored name, small second line: 霜叶 (mage blue) '法师 · 当前' (当前 green) and right '14/16'; 星灯 (paladin pink) '圣骑士 · 昨天 22:10' right '16/16'; 暮光 (rogue yellow) '盗贼 · 今天 17:40' right '9/16'; 云帆 (druid orange) '德鲁伊 · 未采集' right gray '—'. Bottom of character column small toggle '仅看当前角色' (off).
Right CONTENT AREA: top business tabs exactly three: '挑战 | 配点 | 奖励'.
Small caption outside window top-left: '
"@

$challengeBar = @"
Under the tabs, a second-level compact segmented sub-tab row for challenge categories, each with earned/total count: '全部 32/65 | 职业 5/9 | 专业 11/24 | 冒险 8/14 | 地下城 6/10 | 团本 0/4 | PvP 2/4'. Right of it toggle '待获点 / 全部' and a small search box '搜索挑战或地区'. 
"@

$dirs = [ordered]@{
  '01-挑战-全部' = @"
YiboLegacy v2 · 01 挑战·全部 · 待确认'. Tab 挑战 active. $challengeBar Sub-tab 全部 active, toggle shows 待获点. Content: pending challenges grouped by category, each category a thin section bar with count and a right link '查看 专业 ›'. Under each bar only the 2-3 most advanced pending rows, compact table header '传承挑战 | 霜叶 | 星灯 | 暮光 | 云帆'. 职业 bar '职业 · 待获 4': row '盗贼达到 40 级 | — | — | 37 / 40 | —'. 专业 bar '专业 · 待获 13': '炼金达到 225 | 210 / 225 | 92 / 225 | 未学习 | 未采集'; '裁缝达到 150 | 未学习 | 138 / 150 | 40 / 150 | 未采集'. 冒险 bar '冒险 · 待获 6': '探索者：贫瘠之地 | 还差 3 处 | 还差 9 处 | 还差 1 处 | 未采集'. 地下城 bar '地下城 · 待获 4': '通关 哀嚎洞穴 | 已完成 | 进度待确认 | 未完成 | 未采集'. 团本 bar '团本 · 待获 4 · 12月10日开放' grayed lock. PvP bar '待获 2'. Thin progress bars under numeric values, amber tag '最接近' on 37/40 and 还差 1 处. Bottom pager line '另有 18 项 · 在分类中查看全部'.
"@
  '02-挑战-职业' = @"
YiboLegacy v2 · 02 挑战·职业 · 待确认'. Tab 挑战 active. $challengeBar Sub-tab 职业 active, toggle 全部. Class challenges are level milestones per class, shown as a CLASS × MILESTONE grid, not per-character columns. Table header '职业 | 本账号角色 | 达到 20 级 | 达到 40 级 | 达到 60 级'. Rows with class icons and class-colored names: '法师 | 霜叶 Lv38 | 已获点 ✓ green | 38 / 40 amber | 待获点'; '圣骑士 | 星灯 Lv40 | 已获点 | 已获点 | 待获点'; '盗贼 | 暮光 Lv37 | 已获点 | 37 / 40 amber 最接近 | 待获点'; '德鲁伊 | 云帆 未采集 | 已获点 | 未采集 gray | 未采集 gray'; '战士 | 无角色 gray | 待获点 | 待获点 | 待获点'; '猎人 | 无角色 | 已获点 | 待获点 | 待获点'; rows for 术士, 牧师, 萨满 similar with 无角色. Milestone cells are small pills: green filled '已获点', amber progress text, dim outline '待获点'. Footer '职业等级来自各角色自身等级 · 无角色的职业可新建角色推进'.
"@
  '03-挑战-专业' = @"
YiboLegacy v2 · 03 挑战·专业 · 待确认'. Tab 挑战 active. $challengeBar Sub-tab 专业 active, toggle 全部. Professions shown one row per profession with tier ladder, not one row per challenge. Table header '专业 | 账号档位 75 · 150 · 225 · 300 | 霜叶 | 星灯 | 暮光 | 云帆'. Account tier column shows 4 small step pips per profession: green filled = 已获点, outline = 待获点, next tier outlined amber. Character cells show current skill number with tiny bar toward next tier and gray '未学习' / '未采集'. Rows with profession icons: '炼金 | ●●○○ next 225 | 210 amber 最接近 | 92 | 未学习 | 未采集'; '裁缝 | ●○○○ next 150 | 未学习 | 138 | 40 | 未采集'; '附魔 | ●●●○ next 300 | 未学习 | 未学习 | 268 | 未采集'; '锻造 | ●●○○ | 未学习 | 205 | 未学习 | 未采集'; '制皮 | ○○○○ | 未学习 | 未学习 | 未学习 | 未采集'; '采矿 | ●●●○ | 未学习 | 255 | 未学习 | 未采集'; '草药学 | ●●○○ | 182 | 未学习 | 未学习 | 未采集'; '剥皮 | ●○○○ | 未学习 | 未学习 | 120 | 未采集'. Footer '已获点档位对所有角色生效 · 角色进度为最近采集'.
"@
  '04-挑战-冒险' = @"
YiboLegacy v2 · 04 挑战·冒险 · 待确认'. Tab 挑战 active. $challengeBar Sub-tab 冒险 active, toggle 全部. Region comparison for explorer challenges. Table header '地区 | 账号状态 | 霜叶 | 星灯 | 暮光 | 云帆'. Rows: '贫瘠之地 · 12 处 | 待获点 | 还差 3 | 还差 9 | 还差 1 amber 最接近 | 未采集'; '灰谷 · 10 处 | 已获点 green | 已完成 | 还差 4 | 还差 6 | 未采集'; '石爪山脉 · 9 处 | 待获点 | 还差 5 | 还差 9 | 还差 2 | 未采集'; '千针石林 · 8 处 | 待获点 | 还差 8 | 还差 8 | 还差 3 | 未采集'. Each cell has tiny bar. The 暮光 cell of 贫瘠之地 is selected and expanded inline as a full-width detail strip below that row: '贫瘠之地 · 暮光还差 1 处：' followed by a small map pin and '商业之路'; a second gray line '已探索 11 / 12 · 采集于 今天 17:40'. Below the table a thin section bar '其他冒险' with 2 single-line rows: '完成 100 个任务 | 已获点 | 132 | 88 | 101 | 未采集' and '完成 200 个任务 | 待获点 | 132 / 200 | 88 / 200 | 101 / 200 | 未采集'.
"@
  '05-挑战-地下城' = @"
YiboLegacy v2 · 05 挑战·地下城 · 待确认'. Tab 挑战 active. $challengeBar Sub-tab 地下城 active, toggle 全部. Completion checklist grid. Table header '地下城 | 等级 | 账号状态 | 霜叶 | 星灯 | 暮光 | 云帆'. Rows with small dungeon icons: '怒焰裂谷 | 13-18 | 已获点 | 已完成 | 已完成 | 已完成 | 未采集'; '死亡矿井 | 17-26 | 已获点 | 已完成 | 已完成 | 未完成 | 未采集'; '哀嚎洞穴 | 17-24 | 待获点 | 已完成 | 进度待确认 gray ? | 未完成 | 未采集'; '影牙城堡 | 22-30 | 已获点 | 未完成 | 已完成 | 未完成 | 未采集'; '黑暗深渊 | 24-32 | 待获点 | 未完成 | 未完成 | 未完成 | 未采集'; '剃刀沼泽 | 29-38 | 待获点 | 未完成 | 已完成 | 未完成 | 未采集'; '血色修道院 | 26-45 | 已获点 | 已完成 | 已完成 | 已完成 | 未采集'. Status cells use compact glyph + text: green arrow-circle 已完成, dim dash 未完成, gray question 进度待确认, gray 未采集. Footer '账号已获点后不影响查看各角色进度 · 完成者无法区分时显示账号已获点'.
"@
  '06-挑战-团本' = @"
YiboLegacy v2 · 06 挑战·团本 · 待确认'. Tab 挑战 active. $challengeBar Sub-tab 团本 active. A notice band across top of content in amber: '首批团队副本将于 12月10日 开放 · 当前不可推进'. Table header '团队副本 / 首领 | 账号状态 | 霜叶 | 星灯 | 暮光 | 云帆'. Raid group rows with lock icons: '熔火之心 | 未开放 · 12月10日 | 未开放 | 未开放 | 未开放 | 未采集', expanded child rows indented for bosses '鲁西弗隆', '玛格曼达', '拉格纳罗斯' all gray 未开放; '奥妮克希亚的巢穴 | 未开放 · 12月10日 | ...'; '祖尔格拉布 | 未开放 · 待公布 | ...'; 'PvP' not here. Everything muted gray but readable, not empty. Footer '开放后按首领显示各角色击杀进度'.
"@
  '07-挑战-PvP' = @"
YiboLegacy v2 · 07 挑战·PvP · 待确认'. Tab 挑战 active. $challengeBar Sub-tab PvP active, toggle 全部. Table header 'PvP 挑战 | 账号状态 | 霜叶 | 星灯 | 暮光 | 云帆'. Rows: '荣誉击杀 100 | 已获点 | 132 | 61 / 100 | 100 ✓ | 未采集'; '荣誉击杀 1000 | 待获点 | 132 / 1000 | 61 / 1000 | 412 / 1000 amber 最接近 | 未采集'; '战歌峡谷 胜利 10 场 | 已获点 | 3 / 10 | 10 ✓ | 7 / 10 | 未采集'; '阿拉希盆地 胜利 10 场 | 待获点 | 进度待确认 gray | 进度待确认 | 进度待确认 | 未采集'. Thin bars under counts. Footer '条件归属待实机核对的项目标为进度待确认'.
"@
  '08-配点' = @"
YiboLegacy v2 · 08 配点 · 待确认'. Tab 配点 active (no sub-tab row). Content shows each character's currently committed legacy traits side by side as four equal columns matching the character column order: 霜叶, 星灯, 暮光, 云帆. Column header: class-colored name, '已用 14 · 可用 2' and a 16-segment pip bar. Below each header a compact mini legacy tree: 3 short vertical branches of small round nodes connected by thin lines, filled green nodes with rank text like '2/3', empty nodes dim outlines. Below the tree, chosen traits as single-line list: '充裕 2级', '专业 3级', '迅捷 1级'. Data: 霜叶 已用 14 · 可用 2; 星灯 已用 16 · 可用 0 with green '已满'; 暮光 已用 9 · 可用 7 (可用 amber); 云帆 column grayed '未采集 · 登录该角色后采集'. Column footer small gray '采集于 今天 17:40' etc. Content footer '实际加点、退点在游戏原生传承面板中完成'. In the left character column, rows also show 已用/16 numbers consistent.
"@
  '09-奖励' = @"
YiboLegacy v2 · 09 奖励 · 待确认'. Tab 奖励 active (no sub-tab row). Top: horizontal account reward track 0 to 65, current marker at 32 labeled '账号已获 32 点'. Four milestones at 15, 25, 40, 55 with small square WoW reward icons. 15 and 25 green '已达门槛', 40 amber '还差 8 点', 55 dim '还差 23 点'. Below a compact table header '奖励 | 门槛 | 状态 | 领取': '奖励一：坐骑 | 15 点 | 已达门槛 | 已收藏 green'; '奖励二：头衔 | 25 点 | 已达门槛 | 待领取 · 棘齿城 amber'; '奖励三：玩具 | 40 点 | 还差 8 点 | —'; '奖励四：披风 | 55 点 | 还差 23 点 | —'. Footer note '奖励按账号累计获点解锁 · 与角色 16 点配点上限分开计算'.
"@
  '10-悬停' = @"
YiboLegacy v2 · 10 悬停预览 · 待确认'. IGNORE the fixed frame, navigation and character column: show ONLY a compact read-only tooltip popup on dark surrounding, same colors and fonts. Popup title band single line: '传承助手' left, right '账号 32 / 65 点 · 下一奖励还差 8 点'. Thin progress bar with markers 15/25/40/55. One thin column header '角色 | 配点 | 最接近的挑战'. Four single-line rows with class icons and class-colored names: '霜叶 · 当前 | 14/16 · 可用 2 | 炼金达到 225 · 还差 15'; '星灯 | 16/16 已满 | 荣誉击杀 100 · 还差 39'; '暮光 | 9/16 · 可用 7 amber | 贫瘠之地 · 还差 1 处'; '云帆 | 未采集 gray | —'. Then a single small line '待获点：职业 4 · 专业 13 · 冒险 6 · 地下城 4 · 团本 4 · PvP 2'. Footer plain small '左键打开传承助手'. No buttons, read-only.
"@
}

$jobs = foreach ($k in $dirs.Keys) {
  $prompt = (($common + $dirs[$k]) -replace '"', "'" -replace '[\r\n]+', ' ' -replace '\|', '/' -replace '[<>&^%]', ' ').Trim()
  Start-Job -ArgumentList $k, $prompt, $D, $ref -ScriptBlock {
    param($k, $prompt, $D, $ref)
    [Console]::OutputEncoding = [Text.Encoding]::UTF8
    $aspect = if ($k -like '10-*') { '3:2' } else { '16:9' }
    $out = alma image generate --aspect $aspect --reference $ref $prompt 2>&1 | ForEach-Object { "$_" }
    $p = ($out | Where-Object { $_ -match '\.(png|jpg|jpeg|webp)\s*$' } | Select-Object -Last 1)
    if (-not $p) {
      $out = alma image generate --aspect $aspect $prompt 2>&1 | ForEach-Object { "$_" }
      $p = ($out | Where-Object { $_ -match '\.(png|jpg|jpeg|webp)\s*$' } | Select-Object -Last 1)
    }
    $p = "$p".Trim()
    if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "$k.png") -Force; "OK $k" } else { "FAIL $k :: $($out -join ' / ')" }
  }
}
$jobs | Wait-Job | Receive-Job
$jobs | Remove-Job
