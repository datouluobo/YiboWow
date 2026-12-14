[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot
# YiboTransmog 第 2 轮（2026-12-10）：用户选 B、C。B 只放大（复用 round1/subj-B.png，不重新生成）；
# C 拆成板甲 C1 / 布甲 C2（左破旧、右高端）；G 为 B+C 融合；H 为 45 度斜看的镜子：镜外破板甲、镜内高端板甲
# 用法：powershell -ExecutionPolicy Bypass -File gen-subject.ps1   （可设 $env:KEYS='C1,H'）
# NOTE (ASCII on purpose): file has no BOM; PowerShell 5.1 reads it as GBK and some UTF-8 Chinese comment lines swallow the following line.
# First run lost "$D = ..." (images not copied); keep code lines after ASCII lines. Run: powershell -ExecutionPolicy Bypass -File gen-subject.ps1
$m = if ($env:MODEL) { $env:MODEL } else { 'mwr5ct9hei20uw2kkbd:gpt-image-2.5' }
$style = " ONE single compact object, centered. Hand-painted World of Warcraft item icon style, thick dark outlines, soft volumetric shading, chunky simple shapes, large clear forms, at most 3 or 4 main colors, no tiny details, no text, no letters, no numbers. NO frame, NO border, NO ring, NO circle around it. The whole background is flat solid pure magenta #FF00FF."
$dirs = [ordered]@{
  # C1 板甲：左半破旧生锈、右半史诗级，中缝紫色奥术光
  'C1' = 'Game icon of a single plate armor chest piece seen from the front, split vertically down the middle into two very different halves. The LEFT half is old battered iron plate: dull brown rust, dents, cracks, a broken edge. The RIGHT half is gleaming epic plate armor: polished bright silver with ornate gold trim and a glowing violet gem. A bright glowing violet arcane seam runs down the center line where the two halves meet.'
  # C2 布甲：左半破布、右半高端法袍
  'C2' = 'Game icon of a single cloth robe tunic seen from the front, split vertically down the middle into two very different halves. The LEFT half is shabby ragged cloth: faded dull brown, torn frayed edges, a patch and holes. The RIGHT half is a luxurious epic mage robe: rich royal purple silk with thick gold embroidery and a glowing violet rune. A bright glowing violet arcane seam runs down the center line where the two halves meet.'
  # G B+C 融合：B 的金框魔镜，镜面里是 C1 那件半破半史诗的板甲
  'G' = 'Game icon of an ornate standing oval magic mirror with a very thick gold frame and short claw feet, seen straight from the front. Inside the glass, on a swirling violet arcane background, is a plate armor chest piece whose left half is rusty battered iron and whose right half is gleaming silver and gold epic plate, divided by a bright violet glowing seam.'
  # H 45 度：镜外破板甲，镜内映出高端板甲
  'H' = 'Game icon in three-quarter view, seen from 45 degrees to the side: an ornate gold-framed standing oval mirror turned at an angle, and right in front of it a rusty battered dented iron plate chest armor on a small stand. In the mirror the reflection of that same armor is transformed into gleaming epic plate armor, polished silver with gold trim, glowing with violet arcane light. Both the real rusty armor and its glorious reflection are clearly visible.'
}
# C2 第 1 次被长风格后缀带成红药水（raw-C2-try1-potion.png，第 1 轮 D/E 同样问题），C2s 用短写法
$dirs['C2s'] = 'Game icon of a cloth mage robe split down the middle: left half ragged torn brown rags, right half luxurious purple and gold epic robe, glowing violet seam in the center. Hand-painted World of Warcraft icon style. Flat magenta background.'
$only = if ($env:KEYS) { $env:KEYS.Split(',') } else { $dirs.Keys }
foreach ($k in $only) {
  $prompt = if ($k -match 's$') { $dirs[$k] } else { $dirs[$k] + $style }
  $out = & alma image generate --model $m --aspect 1:1 $prompt 2>&1 | ForEach-Object { "$_" }
  $p = ($out | Where-Object { $_ -match '\.png\s*$' } | Select-Object -Last 1)
  if ($p) { $p = $p.Trim() }
  # 退出码非 0 但已生成文件时也接受（round1 D5 遇到过）
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "subj-$k.png") -Force; "OK $k" } else { "FAIL $k :: " + ($out | Select-Object -Last 2) }
}
