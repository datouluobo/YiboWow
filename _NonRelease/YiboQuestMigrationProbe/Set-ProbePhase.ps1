[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Mists', 'Forever')][string]$Target,
    [Parameter(Mandatory)][ValidateSet('Seed', 'Bridge')][string]$Phase
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$clients = Import-PowerShellDataFile (Join-Path $repo 'Tools/ClientPaths.psd1')
$root = if ($Target -eq 'Mists') { $clients.Mop } else { $clients.Forever }
$exe = if ($Target -eq 'Mists') { 'WowClassic.exe' } else { 'Wow.exe' }
$clientExe = Join-Path $root $exe
if (-not (Test-Path -LiteralPath $clientExe -PathType Leaf)) { throw "Client not found: $clientExe" }
$addonsRoot = Join-Path $root 'Interface/AddOns'
$sourceRoot = Split-Path -Parent $PSScriptRoot
$legacy = 'YiboQuestLegacyProbe'
$names = @($legacy, 'YiboQuestMigrationProbe')
$existingProbe = $false
foreach ($name in $names) {
    $destination = Join-Path $addonsRoot $name
    $source = Join-Path $sourceRoot $name
    $item = Get-Item -LiteralPath $destination -Force -ErrorAction SilentlyContinue
    if ($item) { $existingProbe = $true }
    if ($item -and ($item.LinkType -ne 'Junction' -or $item.Target -ne $source)) {
        throw "Unexpected existing directory: $destination"
    }
}

if ($existingProbe -and (Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($exe)) -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -eq $clientExe })) {
    throw "Fully exit $Target before switching the probe TOC."
}

$toc = Join-Path (Join-Path $sourceRoot $legacy) ("${legacy}_${Target}.toc")
$content = [IO.File]::ReadAllText($toc)
if ($Phase -eq 'Seed') {
    $content = $content.Replace('X-Yibo-Probe-Phase: bridge', 'X-Yibo-Probe-Phase: seed').Replace('LoadOnDemand: 1', 'LoadOnDemand: 0').Replace('Bridge.lua', 'Legacy.lua')
} else {
    $content = $content.Replace('X-Yibo-Probe-Phase: seed', 'X-Yibo-Probe-Phase: bridge').Replace('LoadOnDemand: 0', 'LoadOnDemand: 1').Replace('Legacy.lua', 'Bridge.lua')
}
[IO.File]::WriteAllText($toc, $content)
foreach ($name in $names) {
    $destination = Join-Path $addonsRoot $name
    $source = Join-Path $sourceRoot $name
    if (-not (Get-Item -LiteralPath $destination -Force -ErrorAction SilentlyContinue)) {
        New-Item -ItemType Junction -Path $destination -Target $source | Out-Null
    }
    [pscustomobject]@{ Target = $Target; Phase = $Phase; Date = (Get-Date -Format 'yyyy-MM-dd'); Client = $destination; Source = $source }
}
