# Render the page at two Core window sizes: wide 1400x900, narrow 1000x760 (#narrow)
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$out = Split-Path -Parent $src
$chrome = "C:\Program Files\Google\Chrome\Application\chrome.exe"
Get-ChildItem $src -Filter *.html | ForEach-Object {
  $url = "file:///" + $_.FullName.Replace('\','/')
  & $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1400,900 ("--screenshot=" + (Join-Path $out ($_.BaseName + "-wide.png"))) $url 2>$null | Out-Null
  & $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1000,760 ("--screenshot=" + (Join-Path $out ($_.BaseName + "-narrow.png"))) ($url + "#narrow") 2>$null | Out-Null
}
