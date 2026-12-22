#Requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Addon,
    [Parameter(Mandatory)][ValidateSet('Mists','Forever','Retail')][string]$Target,
    [Parameter(Mandatory)][string]$OutputRoot
)
$ErrorActionPreference = 'Stop'
if ($Addon -notmatch '^Yibo[A-Za-z0-9]+$') { throw 'Invalid addon name' }
$builder = Join-Path $PSScriptRoot 'Build-ReleasePackages.ps1'
$plan = & $builder -Addon $Addon -Target $Target -Channel Player -OutputRoot $OutputRoot -ValidateOnly
$plan | Format-List | Out-String | Write-Host
$result = & $builder -Addon $Addon -Target $Target -Channel Player -OutputRoot $OutputRoot
if ($result.Player -ne $plan.Player -or $result.SourceSHA256 -ne $plan.SourceSHA256) { throw 'Build differs from validation plan' }
if (-not (Test-Path -LiteralPath $result.Player -PathType Leaf)) { throw 'Expected player package missing' }
if ($result.Player -match '-curseforge\.zip$') { throw 'Player package must use neutral naming' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($result.Player)
try {
    $entry = $zip.GetEntry("$Addon/YiboReleaseManifest.json")
    if (-not $entry) { throw 'Package manifest missing' }
    $reader = [IO.StreamReader]::new($entry.Open())
    try { $manifest = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
    if ($manifest.addon -ne $Addon -or $manifest.target -ne $Target -or $manifest.channel -ne 'Player' -or $manifest.sourceSHA256 -ne $result.SourceSHA256) {
        throw 'Player package manifest does not match the build plan'
    }
} finally { $zip.Dispose() }
$result | Format-List | Out-String | Write-Host
Get-FileHash -LiteralPath $result.Player -Algorithm SHA256 | Format-List | Out-String | Write-Host
return $result
