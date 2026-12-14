[Console]::OutputEncoding = [Text.Encoding]::UTF8
# YiboTransmog 第 1 轮（2026-12-10）：只生成主体（品红底、无外框），由 compose.cjs 合成到系列六边形环（同 YiboRoster round4 做法）
# 用法：$env:MODEL='...'; $env:KEYS='A,B'; .\gen-subject.ps1
$D = Split-Path -Parent $MyInvocation.MyCommand.Path
$m = if ($env:MODEL) { $env:MODEL } else { 'mwr5ct9hei20uw2kkbd:gpt-image-2.5' }
$style = " ONE single compact object, centered, seen from the front with slight top-down tilt. Hand-painted World of Warcraft item icon style, thick dark outlines, soft volumetric shading, chunky simple shapes, large clear forms, at most 3 or 4 main colors, no tiny details, no text, no letters, no numbers. NO frame, NO border, NO ring, NO circle around it. The whole background is flat solid pure magenta #FF00FF."
# 长风格后缀会把 D/E 拉向“经典物品”（钱袋、宝箱、药水，见 raw-*-try*），STYLE=short 时用短后缀
if ($env:STYLE -eq 'short') { $style = ' Hand-painted World of Warcraft game icon style, thick dark outlines, chunky simple shapes, no text. Flat solid magenta #FF00FF background.' }
$dirs = [ordered]@{
  # 第 4 次（短后缀）仍跑偏：D 出狮盾 + 剑、E 出角盔（raw-*-try4-*）。第 5 次用调试时成功出衣柜的极短写法
  'D5' = 'Game icon of one steel armor shoulder pauldron wrapped by a violet magic swirl. Flat magenta background.'
  'E5' = 'Game icon of a tall narrow wooden wardrobe closet with open doors, three shirts hanging inside. Flat magenta background.'
  # A 衣架胸甲：衣橱 / 收藏的最直接意象
  'A' = 'Game icon of a medieval chest armor tunic hanging on a simple curved wooden coat hanger. The tunic is rich royal purple cloth with gold trim at the collar and hem, a wide brown leather belt. A few small bright violet arcane sparkles around it.'
  # B 幻化镜：WoW 幻化师的魔镜，镜面映出发光的胸甲剪影
  'B' = 'Game icon of an ornate standing oval mirror with a thick gold frame and short claw feet. The mirror surface glows swirling violet and purple arcane magic, and inside the glass is a bright glowing silhouette of a chest armor tunic.'
  # C 一分为二的胸甲：左半钢板甲、右半紫布袍，中缝魔法流光 —— 外观正在改变
  'C' = 'Game icon of a single chest armor piece split vertically down the middle: the left half is polished steel plate armor, the right half is flowing royal purple cloth robe with gold trim. A bright glowing violet arcane seam runs down the center where the two halves meet, like the armor is transforming.'
  # D 肩甲 + 魔法漩涡：WoW 幻化最有辨识度的部位
  # 第 1 次出成了钱袋（raw-D-try1-bag.png），改为明确“盔甲肩甲、不是包袋”
  # 第 2 次写了否定词反而出宝箱（raw-D-try2-chest.png），第 3 次只写正面描述
  'D' = 'Game icon of a knight armor shoulder pauldron: three overlapping curved polished steel plates stacked like fish scales, gold edging, one large round steel dome on top with a gold spike. A bright violet magic swirl wraps around the pauldron.'
  # E 打开的衣柜：一排衣物，收藏柜
  # 第 1 次出成了宝箱（raw-E-try1-chest.png，与 YiboAutoOpen 撞），改为“高的直立衣柜、不是箱子”
  # 第 2 次写了否定词反而出药水瓶（raw-E-try2-potion.png），第 3 次只写正面描述
  'E' = 'Game icon of a tall narrow wooden wardrobe closet standing upright on short legs, its two tall doors open wide to the left and right. Inside, three shirts hang on hangers from a rail: blue shirt, purple shirt, red shirt.'
  # F 头盔 + 魔杖：幻化 = 魔法改变装备外观
  'F' = 'Game icon of a steel knight helmet with a plume, and a small glowing violet magic wand touching it diagonally from the upper right, releasing a burst of violet arcane sparkles that turns half of the helmet purple.'
}
$only = if ($env:KEYS) { $env:KEYS.Split(',') } else { $dirs.Keys }
foreach ($k in $only) {
  $prompt = if ($k -match '5$') { $dirs[$k] } else { $dirs[$k] + $style }
  $out = & alma image generate --model $m --aspect 1:1 $prompt 2>&1 | ForEach-Object { "$_" }
  $p = ($out | Where-Object { $_ -match '\.png\s*$' } | Select-Object -Last 1)
  if ($p) { $p = $p.Trim() }
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "subj-$k.png") -Force; "OK $k" } else { "FAIL $k :: " + ($out | Select-Object -Last 2) }
}
