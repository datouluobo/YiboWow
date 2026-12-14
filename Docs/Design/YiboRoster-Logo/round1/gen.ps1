[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot
$ref = (Resolve-Path (Join-Path $D '..\..\..\..\YiboNPCInteract\Media\YiboNPCInteractIcon-512.png')).Path
$common = "Game addon icon. Match the reference image's style EXACTLY: same hollow bright turquoise hexagonal ring frame with thin dark outlines on inner and outer edges, transparent inside the ring (no backing plate), same hand-painted WoW icon look, thick dark outlines, soft simple shading. VERY SIMPLE: one bold chunky subject, at most 3 main colors, large shapes, no small details, no patterns, no text. Must be instantly readable at 24px. Subject fills about 70% of the ring interior. Transparent or flat solid magenta #FF00FF background. Subject: "
$dirs = [ordered]@{
  # A 棋子编队：三枚棋子成队形，表达多角色阵容
  'A' = 'three chunky chess pawn pieces standing in a V formation, the front center pawn larger and polished silver, the two rear pawns smaller, one deep royal blue and one warm gold. Simple smooth shapes, no board, nothing else.'
  # B 阵型战旗：一面竖旗，三条色带代表坦克/治疗/输出分工
  'B' = 'one vertical war banner on a dark wooden pole with a gold spear tip, the cloth banner hangs down with a swallowtail bottom and is split into three bold vertical stripes: royal blue, ivory cream, crimson red. Plain flat stripes, no emblem, no text. Nothing else.'
  # C 战术棋盘：一块倾斜的方格棋盘上一枚棋子和一条粗箭头，表达规划/部署
  'C' = 'a small square wooden tactics board seen slightly from above with a simple 3x3 grid of warm brown and cream squares, one large silver chess knight piece standing on it, and one bold curved gold arrow pointing to an empty square. Chunky shapes.'
  # D 拼图分工：三块拼图咬合，表达各角色分工拼成整体
  # 首次生成只出了齿轮，2026-12-10 改写：明确拼图凸耳形状并禁止齿轮
  'D' = 'three big chunky JIGSAW PUZZLE PIECES (classic puzzle shape with round knobs and round sockets on the sides) fitted together into one compact cluster: one royal blue, one warm gold, one ivory cream. Smooth glossy painted pieces with clear dark seams between them. NOT a gear, no cog, no teeth. Nothing else.'
  # E 定位三盾：三面小盾一排，分别带盾/十字/剑符号，表达坦克/治疗/输出阵容
  'E' = 'three small heraldic kite shields in a tight overlapping row, center one larger: left shield steel blue with a simple silver shield mark, center shield ivory with a bold green cross, right shield crimson with a simple silver sword. Big simple shapes, no other details.'
  # F 骑士棋子 + 齿轮：单个战术棋子，底座嵌一枚齿轮，表达规划与专业分工
  # 首次生成只出了齿轮，2026-12-10 改写：骑士棋子为绝对主体，齿轮缩小放右下角
  # 第 2 次生成成了铃铛，第 3 次去掉齿轮，只描述骑士棋子本身
  'F' = 'a single big chess knight piece: a stylized horse head and neck carved in polished silver steel, sitting on a round royal blue pedestal base with a thin gold rim. Side view, horse head facing left, mane as a few bold ridges. Exactly like a classic chess knight figurine. Only this one chess piece, nothing else.'
}
$only = if ($env:KEYS) { $env:KEYS.Split(',') } else { $dirs.Keys }
foreach ($k in $only) {
  $p = alma image generate --aspect 1:1 --reference $ref ($common + $dirs[$k]) 2>&1 | Where-Object { $_ -is [string] } | Select-Object -Last 1
  $p = "$p".Trim()
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "raw-$k.png") -Force; "OK $k" } else { "FAIL $k :: $p" }
}
