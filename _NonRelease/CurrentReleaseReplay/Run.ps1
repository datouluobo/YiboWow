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
        if ($isBundle) { & (Join-Path $repo 'Tools\Build-ReleasePackages.ps1') -Addon $name -OutputRoot $out | Out-Null }
        else { & (Join-Path $repo 'Tools\Build-ReleasePackages.ps1') -Addon $name -Target $Target -OutputRoot $out | Out-Null }
        $zip = Get-ChildItem $out -Filter "$name-$(if ($isBundle) { $addonSlug } else { $slug })-v*-curseforge.zip" | Select-Object -First 1
        if (-not $zip) { throw "builder produced no $name $Target package" }
        return $zip
    }
    function Expand([IO.FileInfo]$zip, [string]$dir) {
        New-Item -ItemType Directory $dir -Force | Out-Null
        Expand-Archive -Path $zip.FullName -DestinationPath $dir -Force
    }
    $coreZip = Build 'YiboCore'
    Expand $coreZip (Join-Path $temp 'Core')
    $addonZip = if ($Addon -eq 'YiboCore') { $coreZip } else { Build $Addon }
    Expand $addonZip (Join-Path $temp 'Clean')
    $newVersion = [regex]::Match($addonZip.Name, '-v(.+?)-curseforge\.zip$').Groups[1].Value
    Write-Host "Built $($addonZip.Name) with $($coreZip.Name)"

    $overlayArgs = @()
    if (-not $NoOverlay) {
        $candidates = @(Get-ChildItem (Join-Path $repo 'Builds'), (Join-Path $repo "Builds\Archive\$Addon") -Filter "$Addon-$addonSlug-v*-curseforge.zip" -ErrorAction SilentlyContinue |
            Where-Object { [regex]::Match($_.Name, '-v(.+?)-curseforge\.zip$').Groups[1].Value -ne $newVersion })
        $start = if ($From) { $candidates | Where-Object { $_.Name -like "$Addon-$addonSlug-v$From-*curseforge.zip" -or $_.Name -eq "$Addon-$addonSlug-v$From-curseforge.zip" } | Select-Object -First 1 }
                 else { $candidates | Sort-Object LastWriteTime -Descending | Select-Object -First 1 }
        if (-not $start) { throw "no archived $Addon $Target upgrade start package found (use -From or -NoOverlay)" }
        $fromVersion = [regex]::Match($start.Name, '-v(.+?)-curseforge\.zip$').Groups[1].Value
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
