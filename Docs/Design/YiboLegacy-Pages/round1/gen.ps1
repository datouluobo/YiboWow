[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot

$common = @"
High-fidelity UI concept screenshot of a World of Warcraft addon window, Chinese interface. Preserve the existing YiboCore flat dark teal visual identity: background #050B0F, window chrome #091B20, alternating flat row fills #06171B and #0D282B, thin muted teal rules #1F6B6E, primary text #E6F5F7, secondary text #A4C3C8, accent green #20E070, amber #E0B040 for waiting/near, muted blue #5AA0E0 for candidates, gray for unknown/not scanned. Flat, dense, practical game-addon table, NOT a web dashboard: no cards with shadows, no giant icons, no side stripes, no gradients, no decorative backgrounds. Small 18-20px WoW-style item/class icons only. Adjacent rows and panels share a single 1px divider line, never double borders. Crisp, accurate, readable Chinese text; single-line rows, no clipped text. Window header: "[Yibo] 传承助手" with small subtitle "账号传承总览", right side "排序：最近登录", "设置", "×". Left Core navigation column (compact): 总览, 角色, 构筑, 制造, 邮件, 行动中心, 传承助手 (selected, flat green tint), 仓库. Characters on this account (example data, use WoW class colors on names): 霜叶 (法师, 当前), 星灯 (圣骑士), 暮光 (盗贼), 云帆 (德鲁伊). Account Legacy points: 账号已获 32 / 65 点. Each character can invest at most 16 points. Small caption outside window top-left: "
"@

$dirs = [ordered]@{
  'A-挑战矩阵' = @"
YiboLegacy 最终形态 A · 挑战矩阵 · 待确认". Wide landscape window. Inside content: business tabs row "挑战 | 配点 | 奖励" with 挑战 active. Toolbar: search box "搜索挑战或地区", dropdown "全部分类", toggle button "待获点", right summary "已获 32 项 · 待获 33 项". One dense matrix table, header: "传承挑战 | 分类 | 账号状态 | 霜叶 | 星灯 | 暮光 | 云帆". Thin category section bars "专业", "冒险", "地下城". Rows example: "炼金达到 225 | 专业 | 待获点 | 210 / 225 (amber, marked 最接近) | 92 / 225 | 未学习 (gray) | 未采集 (gray)"; "裁缝达到 150 | 专业 | 待获点 | 未学习 | 138 / 150 | 40 / 150 | 未采集"; "探索者：贫瘠之地 | 冒险 | 待获点 | 还差 3 处 | 还差 9 处 | 还差 1 处 (amber, 最接近) | 未采集"; "达到 40 级 | 冒险 | 已获点 (green) | 已达成 | 38 / 40 | 40 ✓ | 22 / 40"; "通关 哀嚎洞穴 | 地下城 | 待获点 | 已达成 | 进度待确认 (gray ?) | 未开放 | 未采集". Each cell shows a thin inline progress bar under numbers. Bottom single line: "离线角色显示最近采集 · 灰色为未采集或待确认".
"@
  'B-下一步行动' = @"
YiboLegacy 最终形态 B · 下一步行动 · 待确认". Wide landscape window. Content: tabs "挑战 | 下一步 | 配点 | 奖励" with 下一步 active. Top compact band: big but tasteful number "32 / 65" with label "账号传承点", a thin segmented progress bar with reward markers at 15, 25, 40, 55 (15 and 25 reached green, next marker 40 highlighted amber "还差 8 点 · 下一个奖励"). Below, a list titled "离完成最近的挑战" with single-line rows: rank number, challenge name, best character with class-colored name, remaining condition, collected time. Rows: "1 | 探索者：贫瘠之地 | 暮光 | 还差 1 处地点 | 采集于 今天 17:40"; "2 | 炼金达到 225 | 霜叶 | 还差 15 点技能 | 当前"; "3 | 达到 40 级 | 星灯 | 还差 2 级 | 采集于 昨天 22:10"; "4 | 裁缝达到 150 | 星灯 | 还差 12 点技能 | 采集于 昨天 22:10"; "5 | 通关 哀嚎洞穴 | 账号级 · 角色进度待确认 (gray ?) | 未知 | —". Right narrow column "现在登录谁？" listing each character with count: "霜叶 · 当前 · 可推进 4 项", "暮光 · 可推进 3 项", "星灯 · 可推进 3 项", "云帆 · 未采集". Small footer "推荐只比较同口径进度 · 并列一起展示".
"@
  'C-配点对比' = @"
YiboLegacy 最终形态 C · 多角色配点对比 · 待确认". Wide landscape window. Content tabs "挑战 | 配点 | 奖励" with 配点 active. Four equal vertical character columns side by side (霜叶, 星灯, 暮光, 云帆), each column header: class icon, class-colored name, "已用 14 · 可用 2" style text and a thin 16-segment pip bar. Under each header, compact miniature legacy trait tree: 3 short branches of small round nodes connected by thin lines, filled nodes green with rank numbers like "2/3", empty nodes dim outline. Data: 霜叶 已用 14 · 可用 2; 星灯 已用 16 · 可用 0 (marked 已满, green); 暮光 已用 9 · 可用 7 (amber); 云帆 未采集 (whole column grayed with text "未采集 · 登录该角色后采集"). Below trees, each column lists 3 single-line chosen talents e.g. "充裕 2级", "专业 3级", "迅捷 1级". Column footer "采集于 今天 17:40" small gray. Top-right toggle "仅看当前角色". Footer line "实际加点请在游戏原生传承面板中完成".
"@
  'D-奖励进度' = @"
YiboLegacy 最终形态 D · 奖励进度 · 待确认". Wide landscape window. Content tabs "挑战 | 配点 | 奖励" with 奖励 active. Top: a single horizontal reward track spanning width, 0 to 65 points, current marker at 32 labeled "账号已获 32 点". Four reward milestones at 15, 25, 40, 55, each with a small square WoW-style reward icon (mount, title scroll, toy, cloak), names "奖励一 · 15 点", "奖励二 · 25 点", "奖励三 · 40 点", "奖励四 · 55 点". 15 and 25 are green "已达门槛", 40 amber "还差 8 点", 55 dim "还差 23 点". Below, a dense table: "奖励 | 门槛 | 状态 | 领取" rows with "棘齿城领取" note and "已收藏" for collected ones. Bottom section, single line per character: "角色配点上限 16 · 霜叶 14/16 · 星灯 16/16 已满 · 暮光 9/16 · 云帆 未采集", stated separately from the account reward track. Small note: "角色配满后仍可继续完成挑战解锁奖励".
"@
  'E-地区对比' = @"
YiboLegacy 最终形态 E · 探索地区对比 · 待确认". Wide landscape window. Content tabs "挑战 | 配点 | 奖励" with 挑战 active, toolbar with search box containing typed text "贫瘠" and dropdown "冒险", toggle "按地区对比" active. Left part: table "地区 | 霜叶 | 星灯 | 暮光 | 云帆", rows of Kalimdor zones: "贫瘠之地 · 12 处地点 | 还差 3 | 还差 9 | 还差 1 (amber 最接近) | 未采集", "灰谷 · 10 处 | 已完成 green | 还差 4 | 还差 6 | 未采集", "石爪山脉 · 9 处 | 还差 5 | 还差 9 | 还差 2 | 未采集", "千针石林 · 8 处 | 还差 8 | 还差 8 | 还差 3 | 未采集". Each cell has a tiny progress bar. Row 贫瘠之地 is selected. Right detail pane for "贫瘠之地 · 暮光" listing remaining location names with small map pin glyph: "棘齿城附近：商业之路" etc, plus a minimal stylized flat dark map thumbnail of the zone with 1 unexplored spot outlined in amber. Footer "探索者挑战按地区汇总 · 点开角色查看缺少地点".
"@
  'F-一体化总览' = @"
YiboLegacy 最终形态 F · 一体化总览 · 待确认". Very wide landscape window, everything on one page without tabs. Top compact summary band across content: "账号已获 32 / 65 点" with thin progress bar and reward markers 15/25/40/55, then four compact character chips in one row "霜叶 当前 14/16", "星灯 16/16 已满", "暮光 9/16", "云帆 未采集". Below split two columns sharing a single divider: left 62% is the challenge matrix "传承挑战 | 账号 | 霜叶 | 星灯 | 暮光 | 云帆" with 8 single-line rows across categories (专业, 冒险, 地下城, PvP) showing numbers like 210/225, 还差 3 处, 已达成, 未采集; right 38% is "下一步" list of 5 single-line recommendations with class-colored character names and remaining conditions, plus a small "顺路提示 · 当前地图 贫瘠之地：2 项可推进" line at bottom. Dense, everything visible at once, no scrolling.
"@
  'G-悬停预览' = @"
YiboLegacy 最终形态 G · 悬停预览 · 待确认". Landscape image showing only a compact read-only tooltip popup on a dark background (no main window, no left navigation, ignore window header instructions). Popup title band single line: "传承助手" left, right "账号 32 / 65 点 · 下一奖励还差 8 点". Thin progress bar with markers 15/25/40/55. One thin column header "角色 | 配点 | 可推进 | 最接近". Four single-line rows: "霜叶 · 当前 | 14/16 | 4 项 | 炼金达到 225 还差 15"; "星灯 | 16/16 已满 | 3 项 | 达到 40 级 还差 2 级"; "暮光 | 9/16 | 3 项 | 贫瘠之地 还差 1 处"; "云帆 | 未采集 (gray) | — | —". Footer plain small line "左键打开传承助手". No buttons, no checkboxes, read-only.
"@
}

$jobs = foreach ($k in $dirs.Keys) {
  $prompt = (($common + $dirs[$k]) -replace '"', "'" -replace '[\r\n]+', ' ' -replace '\|', '/' -replace '[<>&^%]', ' ').Trim()
  Start-Job -ArgumentList $k, $prompt, $D -ScriptBlock {
    param($k, $prompt, $D)
    [Console]::OutputEncoding = [Text.Encoding]::UTF8
    $aspect = if ($k -like 'G-*') { '3:2' } else { '16:9' }
    $out = alma image generate --aspect $aspect $prompt 2>&1 | ForEach-Object { "$_" }
    $p = ($out | Where-Object { $_ -match '\.(png|jpg|jpeg|webp)\s*$' } | Select-Object -Last 1)
    $p = "$p".Trim()
    if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "$k.png") -Force; "OK $k" } else { "FAIL $k :: $($out -join ' / ')" }
  }
}
$jobs | Wait-Job | Receive-Job
$jobs | Remove-Job
