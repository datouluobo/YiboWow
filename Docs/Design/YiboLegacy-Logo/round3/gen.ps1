[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot
$src = (Resolve-Path (Join-Path $D '..\round2\raw-C2.png')).Path
$keep = "Keep the exact same style, the same hollow turquoise hexagonal ring frame, the same transparent background and the same overall composition (one vertical torch held by a silver steel gauntlet on the left-bottom and a bare hand on the right-top, handing over). Goal: readable at 24-32px. Thick dark outlines, chunky simplified shapes, no small details, no text. Changes: "
$dirs = [ordered]@{
  'C2a' = 'make the flame about 40% bigger and brighter (bright yellow core, orange edge), make the torch handle a darker deep brown, and leave a clear visible gap between the gauntlet and the bare hand so they do not touch.'
  'C2b' = 'simplify both hands into chunky mitten-like shapes with fingers merged into simple blocks; gauntlet becomes a plain bright silver block with one dark band, bare hand stays warm skin tone. Separate them vertically with a visible gap. Flame bigger.'
  'C2c' = 'make the torch bigger, filling more of the ring, with a large simple teardrop flame in bright orange-gold; change the bare hand into a hand in a deep blue cloth sleeve so the two hands have strongly different colors (silver vs blue), with clear separation between them.'
}
foreach ($k in $dirs.Keys) {
  $p = alma image edit $src ($keep + $dirs[$k]) 2>&1 | Where-Object { $_ -is [string] } | Select-Object -Last 1
  $p = "$p".Trim()
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "raw-$k.png") -Force; "OK $k" } else { "FAIL $k :: $p" }
}
