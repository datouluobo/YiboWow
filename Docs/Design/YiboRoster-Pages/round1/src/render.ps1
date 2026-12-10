# 用无头 Chrome 把 src/*.html 渲染为上级目录的 PNG（1400×860）
$ErrorActionPreference = 'Stop'
$src = $PSScriptRoot
$out = Split-Path $src -Parent
$chrome = "C:\Program Files\Google\Chrome\Application\chrome.exe"
Get-ChildItem $src -Filter *.html | ForEach-Object {
  $png = Join-Path $out ($_.BaseName + '.png')
  & $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1400,860 "--screenshot=$png" ("file:///" + $_.FullName.Replace('\','/')) 2>$null | Out-Null
}
