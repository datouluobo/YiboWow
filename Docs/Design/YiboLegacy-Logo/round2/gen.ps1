[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot
$ref = (Resolve-Path (Join-Path $D '..\..\..\..\YiboNPCInteract\Media\YiboNPCInteractIcon-512.png')).Path
$common = "Game addon icon. Match the reference image's style EXACTLY: same hollow bright turquoise hexagonal ring frame with thin dark outlines on inner and outer edges, transparent inside the ring (no backing plate), same hand-painted WoW icon look, thick dark outlines, soft simple shading. VERY SIMPLE: one bold chunky subject, at most 3 main colors, large shapes, no small details, no patterns, no text. Must be instantly readable at 24px. Subject fills about 70% of the ring interior. Transparent or flat solid magenta #FF00FF background. Subject: "
$dirs = [ordered]@{
  'B1' = 'two simple abstract humanoid bust silhouettes (round head + rounded shoulders, no face details), slightly overlapping: front one ivory cream, back one steel blue, offset up-right. Nothing else.'
  'B2' = 'three simple abstract humanoid bust silhouettes side by side, center one larger and ivory cream, left one warm brown, right one steel blue, smooth plain shapes with no clothing details. One single small gold star above the center head. Nothing else.'
  'B3' = 'one large simple ivory cream humanoid bust silhouette in front, with a second identical silhouette directly behind it offset to the upper right, colored deep royal blue, like a stacked echo. Plain smooth shapes, no details.'
  'C1' = 'a single wooden torch held diagonally, with a big bright orange-gold flame at the top, one simple silver steel gauntlet gripping the handle at the bottom. Torch and flame fully inside the ring. Nothing else.'
  'C2' = 'one vertical wooden torch with a big bright orange-gold flame, gripped by two hands at the same time: a silver steel gauntlet from the left holding the lower handle and a simple bare hand from the right holding just above it - the moment of handing over. Compact vertical composition, fully inside the ring.'
  'C3' = 'two wooden torches crossing in an X shape, the left torch has a big bright orange-gold flame and its flame is lighting the right torch, which has a smaller new flame. Simple chunky shapes, fully inside the ring. No hands.'
}
foreach ($k in $dirs.Keys) {
  $p = alma image generate --aspect 1:1 --reference $ref ($common + $dirs[$k]) 2>&1 | Where-Object { $_ -is [string] } | Select-Object -Last 1
  $p = "$p".Trim()
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "raw-$k.png") -Force; "OK $k" } else { "FAIL $k :: $p" }
}
