# Render the overview page at the Core wide window size 1400x900
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$out = Split-Path -Parent $src
$chrome = "C:\Program Files\Google\Chrome\Application\chrome.exe"
Get-ChildItem $src -Filter *.html | ForEach-Object {
  $url = "file:///" + $_.FullName.Replace('\','/')
  & $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1400,900 ("--screenshot=" + (Join-Path $out ($_.BaseName + ".png"))) $url 2>$null | Out-Null
}
