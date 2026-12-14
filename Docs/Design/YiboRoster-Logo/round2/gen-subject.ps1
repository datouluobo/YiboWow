[Console]::OutputEncoding = [Text.Encoding]::UTF8
# 第 2 轮 E1/G/H 专用：grok 在“三件并列”上反复失败（只画一件 / 照抄参考图 / 只画空环，见 raw-*-try*.png）。
# 改为只生成主体（无外框、纯品红底），再由 compose.cjs 合成到从 YiboCore 母版提取的系列六边形环中。
$D = Split-Path -Parent $MyInvocation.MyCommand.Path
$m = 'mwr5ct9hei20uw2kkbd:grok-imagine-image'
$style = " Hand-painted World of Warcraft item icon style, thick dark outlines, soft volumetric shading, chunky simple shapes, at most 3 main colors, no small details, no text. NO frame, NO border, NO ring, NO circle around it. The whole background is flat solid pure magenta #FF00FF."
$dirs = [ordered]@{
  'E1' = 'Game icon of EXACTLY THREE separate heraldic kite shields of equal size standing side by side in a row and slightly overlapping: left shield steel blue with a silver shield emblem, center shield ivory cream with a bold green cross, right shield crimson red with a silver sword emblem.'
  'G'  = 'Game icon of EXACTLY THREE weapons standing upright, fanned out like a bouquet: in the center a straight steel longsword pointing up, on the left a tall wooden wizard staff topped with a glowing blue crystal, on the right a curved wooden hunting bow.'
  'H'  = 'Game icon of EXACTLY THREE empty headgear items in a row: center front and larger is a polished silver knight great helm with a visor slit, left is a deep royal blue pointed wizard hat, right is a green leather hunter hood. No faces, no heads.'
}
$only = if ($env:KEYS) { $env:KEYS.Split(',') } else { $dirs.Keys }
foreach ($k in $only) {
  $out = & alma image generate --model $m --aspect 1:1 ($dirs[$k] + $style) 2>&1 | ForEach-Object { "$_" }
  $p = ($out | Where-Object { $_ -match '\.png\s*$' } | Select-Object -Last 1)
  if ($p) { $p = $p.Trim() }
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "subj-$k.png") -Force; "OK $k" } else { "FAIL $k :: " + ($out | Select-Object -Last 1) }
}
