[Console]::OutputEncoding = [Text.Encoding]::UTF8
# 第 4 轮（第 3 轮为纯分析）：用户选 R1 规划板 + 锁、R2 供料闭环、R1R2 融合（2026-12-10）
# GPT 系仍限额，沿用 grok；grok 带参考图易照抄参考主体，故只生成主体（品红底、无外框），由 compose.cjs 合成到系列环
$D = Split-Path -Parent $MyInvocation.MyCommand.Path
$m = 'mwr5ct9hei20uw2kkbd:grok-imagine-image'
$style = " ONE single compact object, centered, seen from the front with slight top-down tilt. Hand-painted World of Warcraft item icon style, thick dark outlines, soft volumetric shading, chunky simple shapes, large clear forms, at most 3 or 4 main colors, no tiny details, no text, no letters, no numbers. NO frame, NO border, NO ring, NO circle around it. The whole background is flat solid pure magenta #FF00FF."
$dirs = [ordered]@{
  # R1 规划板 + 锁：结果表的缩影（每行一个角色、两格专业）+ 锁定
  'R1a' = 'Game icon of a thick square wooden planning board with a dark iron rim. On it a neat grid of 3 rows and 2 columns of square sockets, each socket holds a smooth colored gem tile: blue, gold, green, red, purple, blue. A small shiny gold padlock is clasped onto the top-left tile.'
  'R1b' = 'Game icon of an upright rectangular slate tablet in dark stone with a gold metal frame, carved with 3 horizontal rows; each row has two rounded colored gem slots (left and right). A big shiny gold padlock hangs from the right edge of the tablet, locking one row.'
  # R2 供料闭环：采矿镐 → 锻造锤，首尾相接成循环
  'R2a' = 'Game icon of a mining pickaxe and a blacksmith hammer arranged head-to-tail in a circle so together they form a closed round loop, like a recycling cycle: the pickaxe handle curves into the hammer head and the hammer handle curves into the pickaxe head. Steel heads, warm wooden handles, small gold arrow tips showing the flow direction.'
  'R2b' = 'Game icon of two thick curved gold arrows chasing each other in a circle forming a cycle loop; the left arrow carries a steel mining pickaxe head at its tip, the right arrow carries a steel blacksmith hammer head at its tip. In the center a single chunky raw orange ore nugget.'
  # R1R2 融合：规划板的槽里放专业符号 + 锁
  'M1'  = 'Game icon of a thick square wooden planning board with a dark iron rim and a grid of 2 columns by 3 rows of square slots. The slots contain small chunky profession symbols on colored tiles: a pickaxe, a hammer, a potion flask, a leather hide, a gear, a herb leaf. A shiny gold padlock is clasped onto one slot.'
  'M2'  = 'Game icon of a wooden planning board with 2 rows. In each row a left tile and a right tile linked by a short bold gold arrow pointing right: top row a pickaxe tile arrow to a hammer tile, bottom row a skinning knife tile arrow to a leather hide tile. A shiny gold padlock is clasped on the board corner.'
  # 用户 2026-12-10 选 R1a、M2，要求去掉锁头
  # 第 1 次（无锁写法里出现 "No lock"）生成成了字母 W，改为不提锁，只正面描述
  'R1an' = 'Game icon of a thick square wooden planning board with a dark iron rim. On it a neat grid of 3 rows and 2 columns of square sockets, each socket holds a smooth colored gem tile: blue, gold, green, red, purple, blue. All six tiles are plain and fully visible.'
  'M2n'  = 'Game icon of a wooden planning board with 2 rows. In each row a left tile and a right tile linked by a short bold gold arrow pointing right: top row a pickaxe tile arrow to a hammer tile, bottom row a skinning knife tile arrow to a leather hide tile. No lock, no padlock anywhere.'
}
$only = if ($env:KEYS) { $env:KEYS.Split(',') } else { $dirs.Keys }
foreach ($k in $only) {
  $out = & alma image generate --model $m --aspect 1:1 ($dirs[$k] + $style) 2>&1 | ForEach-Object { "$_" }
  $p = ($out | Where-Object { $_ -match '\.png\s*$' } | Select-Object -Last 1)
  if ($p) { $p = $p.Trim() }
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "subj-$k.png") -Force; "OK $k" } else { "FAIL $k :: " + ($out | Select-Object -Last 1) }
}
