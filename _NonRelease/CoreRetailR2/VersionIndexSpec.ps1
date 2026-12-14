#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$workspace = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
. (Join-Path $workspace 'Tools/Release.Common.ps1')
$configuration = Import-PowerShellDataFile -LiteralPath (Join-Path $workspace 'Tools/ReleaseProfiles.psd1')
$checks = 0
function Check($condition, $label) { $script:checks++; if (-not $condition) { throw $label } }
function Reject($callback, $label) {
    $rejected = $false
    try { & $callback | Out-Null } catch { $rejected = $true }
    Check $rejected $label
}
$bundle = @{
    SupportedTargets = @('Mists', 'Retail')
    SourceTocs = @('YiboBeastPaths.toc', 'YiboBeastPaths_Mainline.toc', 'YiboBeastPaths_Mists.toc')
    TocTargets = @('Retail', 'Retail', 'Mists')
    Interfaces = @(120105, 120105, 50504)
    HintToc = 'YiboBeastPaths.toc'
    HintInterfaces = @(120105, 50504)
}
$root = Join-Path $workspace 'YiboBeastPaths'
$expected = (Read-YiboRequiredValue ([IO.File]::ReadAllText((Join-Path $root 'YiboBeastPaths.toc'))) '^## Version:[ ]*([^\r\n]+)' 'source version').TrimStart('v','V')
Check ((Get-YiboLegacyIndexedVersion $root $bundle 'Retail') -eq $expected) 'Retail selects explicitly mapped default/Mainline bundle versions'
Check ((Get-YiboLegacyIndexedVersion $root $bundle 'Mists') -eq $expected) 'Mists keeps existing bundle version'
Check ($null -eq (Get-YiboLegacyIndexedVersion $root $bundle 'Forever')) 'Unmapped Forever does not fall back to legacy default'
$retailQuery = [pscustomobject]@{ Config = $configuration; Target = 'Retail'; Interfaces = @(120105) }
$index = Get-YiboPackagedAddonVersions $workspace $retailQuery
Check ($index.YiboHunterPets -eq '2.0.0' -and -not $index.Contains('YiboBeastPaths')) 'Retail indexes renamed addon and excludes the transition root'
foreach ($target in @('Mists','Forever')) {
    $profile = Get-YiboReleaseProfile $workspace 'YiboCore' $target
    $versions = Get-YiboPackagedAddonVersions $workspace $profile
    $version = if ($target -eq 'Mists') { '2.0.0' } else { '1.0.2' }
    Check ($versions.YiboHunterPets -eq $version) 'Each target indexes its declared HunterPets version'
    Check (-not $versions.Contains('YiboBeastPaths')) 'The old addon is absent from the new release index'
}
$broken = $bundle.Clone(); $broken.TocTargets = @('Retail')
Reject { Get-YiboLegacyIndexedVersion $root $broken 'Retail' } 'Incomplete mapping rejected'
$broken = $bundle.Clone(); $broken.Interfaces = @(1,1,1)
Reject { Get-YiboLegacyIndexedVersion $root $broken 'Retail' } 'Source Interface drift rejected'
$broken = $bundle.Clone(); $broken.SourceTocs = @('../YiboCore/YiboCore.toc','YiboBeastPaths_Mainline.toc','YiboBeastPaths_Mists.toc')
Reject { Get-YiboLegacyIndexedVersion $root $broken 'Retail' } 'Escaping bundle directory rejected'
Write-Output "CoreRetailR2 VersionIndexSpec passed: $checks checks (declarative source versions; no publication or runtime compatibility claim)"
