[Console]::OutputEncoding = [Text.Encoding]::UTF8
$D = $PSScriptRoot
$common = "Game addon icon in hand-painted World of Warcraft item icon style, thick dark outlines, soft volumetric shading, chunky readable shapes. Frame: a HOLLOW bright turquoise/teal hexagonal ring (flat-sided, pointy top), with thin dark outlines on both its outer and inner edges; the inside of the ring is EMPTY with no backing plate - the background shows through. The main subject sits centered inside the ring and slightly overlaps the ring edge. Entire background is flat solid pure magenta #FF00FF, no gradient, no texture, no shadow on background. No text, no letters. Subject must stay readable at 32px with clearly separated colors. Subject: "
$dirs = [ordered]@{
  'A' = 'a small glowing legacy talent tree: a stylized golden-bronze tree trunk branching into five round gem nodes; three nodes lit bright amber, two nodes dim grey-blue (unspent points). Represents a talent/legacy tree with allocated points.'
  'B' = 'three abstract simple humanoid bust silhouettes standing side by side and slightly staggered (front one larger), colored ivory, warm brown leather, and steel blue, each with a small gold star badge above its head. Represents comparing multiple characters on one account.'
  'C' = 'one steel-gauntleted hand passing a burning torch with a bright orange-gold flame to another hand reaching from the other side. Represents legacy passed on between characters.'
  'D' = 'an open ancient leather-bound tome with parchment pages; rising from the pages a glowing golden branching tree emblem with small gem nodes. Represents the legacy record / challenge book.'
  'E' = 'a heraldic kite shield in deep royal blue with a golden family-tree crest emblem in the center and a small laurel at the bottom. Represents account-wide heritage and rewards.'
  'F' = 'a golden laurel wreath circling a large faceted amber gem, with two small abstract ivory humanoid silhouettes below the gem facing each other. Represents account legacy points shared across characters.'
}
foreach ($k in $dirs.Keys) {
  $p = alma image generate --aspect 1:1 ($common + $dirs[$k]) 2>&1 | Where-Object { $_ -is [string] } | Select-Object -Last 1
  $p = "$p".Trim()
  if ($p -and (Test-Path $p)) { Copy-Item $p (Join-Path $D "raw-$k.png") -Force; "OK $k" } else { "FAIL $k :: $p" }
}
