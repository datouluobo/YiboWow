[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot
# NOTE (ASCII): keep code lines after ASCII lines; PS 5.1 reads this BOM-less file as GBK.
# Round 4: small-size master. Reference = round3 S subject on magenta (ref-S.png, made by make-ref.cjs).
# Run: powershell -ExecutionPolicy Bypass -File gen-simple.ps1   (optional $env:KEYS='P1')
$m = if ($env:MODEL) { $env:MODEL } else { 'mwr5ct9hei20uw2kkbd:gpt-image-2.5' }
$ref = Join-Path $D 'ref-S.png'
$dirs = [ordered]@{
  'P1' = 'Redraw the chest armor from the reference image as a SIMPLIFIED small game icon, keeping the same front view, same silhouette and the same left/right split. Left half: old blue-grey iron plate, flat matte, with only ONE big dark crack. Right half: bright polished silver plate with thick gold trim and one violet gem. Between the halves: one thin straight bright violet glowing line. Use only big flat shapes with clear shading, very thick dark outline around the whole armor, no scratches, no rust spots, no small dents, no tiny details. Must stay readable at 32 pixels. Flat solid magenta #FF00FF background, nothing else.'
  'P2' = 'Simplified icon version of the reference chest armor for a 32 pixel game icon. Same front view and silhouette. Left half: plain blue-grey worn iron, lighter grey highlights, a single chipped notch on the shoulder. Right half: shiny silver and gold epic plate with a big violet gem in the chest. A narrow glowing violet seam down the middle. Chunky bold shapes, thick black outline, strong contrast between the dull grey left and the bright gold right, no texture noise. Flat solid magenta #FF00FF background.'
}
$only = if ($env:KEYS) { $env:KEYS.Split(',') } else { $dirs.Keys }
foreach ($k in $only) {
  $out = & alma image generate --model $m --aspect 1:1 --reference $ref $dirs[$k] 2>&1 | ForEach-Object { "$_" }
  $p = ($out | Where-Object { $_ -match '\.png\s*$' } | Select-Object -Last 1)
  if ($p) { $p = $p.Trim() }
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "subj-$k.png") -Force; "OK $k" } else { "FAIL $k :: " + ($out | Select-Object -Last 2) }
}
