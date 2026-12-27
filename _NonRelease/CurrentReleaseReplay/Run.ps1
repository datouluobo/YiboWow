# Current-build release replay (2026-12-10 replay policy; see 发布包约定.md「发布回放策略」).
# Builds Core and the addon from the working tree into a temporary directory with the
# unified builder, extracts a clean install, extracts the upgrade start package from
# Builds/ or Builds/Archive and then the new package over it (old files kept), runs
# Replay.lua, and removes the temporary directory. Nothing is committed or frozen.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File _NonRelease\CurrentReleaseReplay\Run.ps1 -Addon YiboBuilds -Target Forever
#   ... -From 0.3.3      # explicit upgrade start (default: newest archived package of another version)
#   ... -NoOverlay       # first release of a target: clean install only
param(
    [Parameter(Mandatory = $true)][string]$Addon,
    [Parameter(Mandatory = $true)][ValidateSet('Mists', 'Forever', 'Retail')][string]$Target,
    [string]$From,
    [switch]$NoOverlay,
    [switch]$KeepTemp
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$lua = 'C:\Program Files (x86)\Lua\5.1\lua.exe'
$slug = @{ Mists = 'mists'; Forever = 'forever'; Retail = 'retail' }[$Target]
# Legacy multi-TOC bundles (Tools/ReleaseProfiles.psd1 LegacyBundles, e.g. YiboBeastPaths) ship one
# 'universal' package; the client selects <Addon>_<Suffix>.toc, so the replay loads that manifest.
$profiles = Import-PowerShellDataFile (Join-Path $repo 'Tools\ReleaseProfiles.psd1')
$bundle = $Addon -ne 'YiboCore' -and $profiles.ContainsKey('LegacyBundles') -and $profiles.LegacyBundles.ContainsKey($Addon)
$addonSlug = if ($bundle) { 'universal' } else { $slug }
$env:YIBO_REPLAY_MANIFEST = if ($bundle) { "${Addon}_$(@{ Mists = 'Mists'; Retail = 'Mainline'; Forever = 'Forever' }[$Target]).toc" } else { '' }
$temp = Join-Path ([IO.Path]::GetTempPath()) ("YiboReplay-" + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $temp | Out-Null
$env:Path += ';C:\Program Files (x86)\Lua\5.1'
try {
    function Build([string]$name) {
        $out = Join-Path $temp "build-$name"
        $isBundle = $bundle -and $name -eq $Addon
        $params = @{ Addon = $name; OutputRoot = $out }
        if (-not $isBundle) { $params.Target = $Target }
        $plan = & (Join-Path $repo 'Tools/Build-ReleasePackages.ps1') @params
        if (-not $plan.Player) { throw "builder produced no $name $Target package" }
        return Get-Item -LiteralPath $plan.Player
    }
    function PlayerVersion([string]$filename) {
        # Current player packages and legacy -curseforge.zip, never source archives.
        $prefix = [regex]::Escape("$Addon-$addonSlug-v")
        if ($filename -like '*-github.zip') { return }
        if ($filename -match "^$prefix([0-9]+[.][0-9]+(?:[.][0-9]+)?(?:[-+][0-9A-Za-z.-]+)?)[.]zip$") {
            return $Matches[1] -replace '-curseforge$', ''
        }
    }
    function Expand([IO.FileInfo]$zip, [string]$dir) {
        New-Item -ItemType Directory $dir -Force | Out-Null
        Expand-Archive -Path $zip.FullName -DestinationPath $dir -Force
    }
    $coreZip = Build 'YiboCore'
    Expand $coreZip (Join-Path $temp 'Core')
    $addonZip = if ($Addon -eq 'YiboCore') { $coreZip } else { Build $Addon }
    Expand $addonZip (Join-Path $temp 'Clean')
    $newVersion = PlayerVersion $addonZip.Name
    if (-not $newVersion) { throw "unexpected player package: $($addonZip.Name)" }
    Write-Host "Built $($addonZip.Name) with $($coreZip.Name)"

    $overlayArgs = @()
    if (-not $NoOverlay) {
        $candidates = @(Get-ChildItem (Join-Path $repo 'Builds'), (Join-Path $repo "Builds/Archive/$Addon") -File -Filter "$Addon-$addonSlug-v*.zip" -ErrorAction SilentlyContinue |
            Where-Object {
                $version = PlayerVersion $_.Name
                $version -and $version -ne $newVersion -and (-not $From -or $version -eq $From -or $version -match ('^' + [regex]::Escape($From) + '-api[0-9]+$'))
            })
        $start = $candidates | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $start) { throw "no archived $Addon $Target upgrade start package found (use -From or -NoOverlay)" }
        $fromVersion = PlayerVersion $start.Name
        $overlay = Join-Path $temp 'Overlay'
        Expand $start $overlay
        Expand $addonZip $overlay   # new package over the old install; old-only files stay
        $old = Get-ChildItem (Join-Path $overlay $Addon) -Recurse -File | ForEach-Object { $_.FullName.Substring($overlay.Length + 1) }
        $new = Get-ChildItem (Join-Path $temp "Clean\$Addon") -Recurse -File | ForEach-Object { $_.FullName.Substring((Join-Path $temp 'Clean').Length + 1) }
        $residue = @($old | Where-Object { $new -notcontains $_ })
        Write-Host "Upgrade start $($start.Name): $($residue.Count) old-only file(s) remain after overlay"
        $residue | Where-Object { $_ -match '\.(toc|xml|lua)$' } | ForEach-Object { Write-Host "  residue $_" }
        $overlayArgs = @((Join-Path $overlay $Addon) -replace '\\', '/'), $fromVersion
    }
    Push-Location $repo
    try {
        & $lua '_NonRelease/CurrentReleaseReplay/Replay.lua' $Addon $Target ((Join-Path $temp 'Core\YiboCore') -replace '\\', '/') ((Join-Path $temp "Clean\$Addon") -replace '\\', '/') @overlayArgs
        $code = $LASTEXITCODE
    } finally { Pop-Location }
    exit $code
} finally {
    if ($KeepTemp) { Write-Host "Kept $temp" } else { Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue }
}
