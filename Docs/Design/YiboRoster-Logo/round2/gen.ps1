[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot
$ref = (Resolve-Path (Join-Path $D '..\..\..\..\YiboNPCInteract\Media\YiboNPCInteractIcon-512.png')).Path
$common = "Game addon icon. Match the reference image's style EXACTLY: same hollow bright turquoise hexagonal ring frame with thin dark outlines on inner and outer edges, transparent inside the ring (no backing plate), same hand-painted WoW icon look, thick dark outlines, soft simple shading. VERY SIMPLE: one bold chunky subject, at most 3 main colors, large shapes, no small details, no patterns, no text. Must be instantly readable at 32px. Subject fills about 70% of the ring interior. Transparent or flat solid magenta #FF00FF background. Subject: "
# grok 第 1 次常把环内填黑、或只画一个物件；重试时追加此后缀
$tail = " IMPORTANT: the area inside the hexagon ring around the subject is the SAME flat magenta #FF00FF as outside, never black, never dark fill. Draw EVERY object listed, exactly the count stated."
# grok 带参考图时会照抄参考图主体（人像 + 护手），不带参考图又只画空环；$env:REPLACE=1 时追加此句
$replace = " Use the reference ONLY for the ring frame and painting style. REPLACE its subject completely: do NOT draw any person, bust, head, body, hand, glove, gauntlet or cursor."
$dirs = [ordered]@{
  # A 棋子编队进化
  'A1' = 'three chunky chess pawn pieces in a tight V formation: the front center pawn is clearly larger and polished silver, the left rear pawn deep royal blue, the right rear pawn warm gold. Each pawn has a big round head and a wide simple base, clearly separated by dark outlines, no overlap hiding shapes. Nothing else.'
  'A2' = 'a small chess formation: one large polished silver chess knight piece (horse head) in front at center, with two smaller chess pawns behind it on the left and right, one deep royal blue and one warm gold. Bold simple shapes, clear dark outlines. Nothing else.'
  # C 战术棋盘进化：减格子、放大棋子和箭头
  'C1' = 'one large polished silver chess knight piece standing on a single thick square wooden tile, with one bold chunky curved gold arrow arcing from the knight to the right. Only one tile, no grid, no board. Big simple shapes.'
  'C2' = 'a small tilted wooden tactics board with only a 2x2 grid of big warm brown and cream squares, one large polished silver chess knight piece on the left square, and one big chunky gold arrow pointing to the right square. Chunky shapes, very few details.'
  # E 定位三盾进化：三盾等大、符号更粗，避免只剩绿十字
  'E1' = 'EXACTLY THREE separate heraldic kite shields of EQUAL size standing side by side in a row and slightly overlapping: left shield steel blue with a silver shield emblem, center shield ivory cream with a bold green cross, right shield crimson red with a silver sword emblem. Three shields, not one. Nothing else.'
  'E2' = 'one single heraldic kite shield divided into three vertical sections by thick gold borders: left section steel blue with a silver shield emblem, center section ivory with a green cross, right section crimson with a silver sword. Big bold emblems, chunky gold rim. Nothing else.'
  # 新方向
  # G 武器架：三件不同职业武器竖放在一起，表达多职业阵容
  'G' = 'EXACTLY THREE weapons standing upright, fanned out like a bouquet: in the center a straight steel longsword pointing up, on the left a tall wooden wizard staff topped with a glowing blue crystal, on the right a curved wooden hunting bow. Three separate weapons clearly visible. No heart, no shield. Nothing else.'
  # H 三顶头盔：坦克板甲盔、法师尖帽、游侠兜帽并排，表达阵容（避开人像头肩）
  'H' = 'EXACTLY THREE empty helmets/hats in a row: center front and larger is a polished silver knight great helm with a visor slit, left is a deep royal blue pointed wizard hat with a wide brim, right is a green leather hunter hood. Three headgear items only, no weapons, no faces. Nothing else.'
  # I 角色卡扇形：三张卡片展开，各带一个职业色宝石，表达名册/阵容规划
  'I' = 'three upright playing cards fanned out like a hand of cards, each card has a thick gold frame and a single large colored gem in its center: left card blue gem, center card red gem, right card green gem. Plain card faces, no text, no pictures. Nothing else.'
}
# 2026-12-10 默认 gpt-image-2.5 额度用尽（429 usage_limit_reached）。用户指定：A/C/E 进化版用 gpt-image-2.6，新方向 G/H/I 用 grok-imagine-image
# 随后 gpt-image-2.6 及全部 GPT 系模型同样 429，用户改为全部用 grok-imagine-image
$models = @{}
$defaultModel = 'mwr5ct9hei20uw2kkbd:grok-imagine-image'
# grok 有时直接复制参考图内容（人像 + 护手）；$env:NOREF=1 时不带参考图，改用文字描述环
$ringText = "Frame: a HOLLOW bright turquoise hexagonal ring (flat-sided, pointy top) with thin dark outlines on both edges; inside the ring is empty, same flat magenta background shows through. "
$only = if ($env:KEYS) { $env:KEYS.Split(',') } else { $dirs.Keys }
foreach ($k in $only) {
  $m = if ($models[$k]) { $models[$k] } else { $defaultModel }
  $prompt = $common + $dirs[$k] + $(if ($env:TAIL) { $tail } else { '' }) + $(if ($env:REPLACE) { $replace } else { '' })
  if ($env:SUBJFIRST) {
    # 第 5 次尝试：不带参考图，主体放在提示词开头，环与风格放后面
    $p = alma image generate --model $m --aspect 1:1 ("Hand-painted World of Warcraft style game icon showing " + $dirs[$k] + " This subject is centered inside a hollow bright turquoise hexagonal ring frame (pointy top, thin dark outlines on both edges), the subject fills about 70% of the ring. Thick dark outlines, soft shading, chunky shapes, at most 3 main colors, no text. Whole background including inside the ring is flat solid magenta #FF00FF.") 2>&1 | Where-Object { $_ -is [string] } | Select-Object -Last 1
  } elseif ($env:NOREF) {
    $p = alma image generate --model $m --aspect 1:1 ($ringText + $prompt.Replace("Match the reference image's style EXACTLY: same hollow", "Hand-painted World of Warcraft item icon style with a hollow")) 2>&1 | Where-Object { $_ -is [string] } | Select-Object -Last 1
  } else {
    $p = alma image generate --model $m --aspect 1:1 --reference $ref $prompt 2>&1 | Where-Object { $_ -is [string] } | Select-Object -Last 1
  }
  $p = "$p".Trim()
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "raw-$k.png") -Force; "OK $k ($m)" } else { "FAIL $k ($m) :: $p" }
}
