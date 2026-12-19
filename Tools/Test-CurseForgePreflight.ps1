#Requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Package,
    [Parameter(Mandatory)][string]$AddonRoot,
    [Parameter(Mandatory)][ValidateSet('Mists','Forever','Retail')][string]$Target,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [switch]$MarkForManualRelease
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($env:CURSEFORGE_API_TOKEN)) { throw 'CURSEFORGE_API_TOKEN is unavailable.' }
if (-not (Test-Path -LiteralPath $Package -PathType Leaf)) { throw 'Candidate ZIP was not found.' }
if (-not (Test-Path -LiteralPath $AddonRoot -PathType Container)) { throw 'Addon source directory was not found.' }
$packagePath = (Resolve-Path -LiteralPath $Package).Path
$addonPath = (Resolve-Path -LiteralPath $AddonRoot).Path
if ([IO.Path]::GetExtension($packagePath) -ine '.zip') { throw 'Candidate must be a ZIP player package.' }
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Output directory already exists; choose a new candidate directory.' }

Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($packagePath)
try {
    $manifestEntries = @($archive.Entries | Where-Object { $_.FullName -match '^[^/]+/YiboReleaseManifest\.json$' })
    if ($manifestEntries.Count -ne 1) { throw 'Expected exactly one packaged YiboReleaseManifest.json.' }
    $reader = [IO.StreamReader]::new($manifestEntries[0].Open())
    try { $manifest = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
} finally { $archive.Dispose() }

$addon = [string]$manifest.addon
if ($addon -notmatch '^Yibo[A-Za-z0-9]+$' -or $manifest.channel -cne 'Player' -or $manifest.target -cne $Target -or
    $manifestEntries[0].FullName -cne "$addon/YiboReleaseManifest.json") {
    throw 'Package identity, channel, or target does not match the requested preflight.'
}
$targetRecords = @($manifest.registeredTargets | Where-Object { $_.target -ceq $Target })
if ($targetRecords.Count -ne 1) { throw 'Package target metadata is missing or ambiguous.' }
$targetRecord = $targetRecords[0]
$patches = @($targetRecord.gameVersionNames | ForEach-Object { [string]$_ } | Where-Object { $_ })
$cfPatches = @($manifest.curseForge.gameVersionNames | ForEach-Object { [string]$_ } | Where-Object { $_ })
if (-not $patches.Count -or -not $cfPatches.Count -or (@(Compare-Object -ReferenceObject ($patches | Sort-Object -Unique) -DifferenceObject ($cfPatches | Sort-Object -Unique)).Count -gt 0)) {
    throw 'CurseForge game version metadata is missing or inconsistent in the package manifest.'
}
if ($manifest.curseForge.flavor -cnotin @('mists','forever','retail')) { throw 'CurseForge flavor is invalid.' }

# Validate the author token with a read-only request. This workflow never calls an upload endpoint.
$headers = @{ 'X-Api-Token' = $env:CURSEFORGE_API_TOKEN; Accept = 'application/json' }
try {
    $response = Invoke-WebRequest -Method Get -Uri 'https://wow.curseforge.com/api/game/versions' -Headers $headers -SkipHttpErrorCheck
} catch {
    throw 'CurseForge token check could not reach the read-only game-version endpoint.'
}
if ([int]$response.StatusCode -ne 200) { throw "CurseForge token check failed (HTTP $([int]$response.StatusCode))." }
try { $versionData = $response.Content | ConvertFrom-Json } catch { throw 'CurseForge game-version response was not valid JSON.' }
if ($null -ne $versionData.PSObject.Properties['data']) { $versionData = $versionData.data }
$availableNames = @($versionData | ForEach-Object { [string]$_.name } | Where-Object { $_ } | Sort-Object -Unique)
if (-not $availableNames.Count) { throw 'CurseForge returned no game-version names to validate.' }
$missingPatches = @($patches | Where-Object { $_ -cnotin $availableNames })
if ($missingPatches.Count) { throw "CurseForge does not recognize configured game versions: $($missingPatches -join ', ')." }

$changelogPath = Join-Path $addonPath 'CHANGELOG.md'
if (-not (Test-Path -LiteralPath $changelogPath -PathType Leaf)) { throw 'Addon CHANGELOG.md is missing.' }
$changelogText = [IO.File]::ReadAllText($changelogPath, [Text.Encoding]::UTF8)
$version = [string]$targetRecord.version
$sections = [regex]::Matches($changelogText, '(?ms)^## (?<heading>[^\r\n]+)\r?\n(?<body>.*?)(?=^## |\z)')
$versionPattern = '(?<![0-9.])' + [regex]::Escape($version) + '(?![0-9.])'
$matching = @($sections | Where-Object { $_.Groups['heading'].Value -match $versionPattern })
if (-not $matching.Count) { throw "No changelog section matches target version $version." }
$heading = $matching[0].Groups['heading'].Value -replace '\s*[—-]\s*未发布\s*$', ''
$changelog = "## $heading`n`n$($matching[0].Groups['body'].Value.Trim())`n"
if ([string]::IsNullOrWhiteSpace($changelog)) { throw 'Target changelog section is empty.' }

$fileLabel = [IO.Path]::GetFileNameWithoutExtension($packagePath)
$metadata = [ordered]@{
    changelog = $changelog
    changelogType = 'markdown'
    displayName = $fileLabel
    gameVersionNames = $patches
    releaseType = 'release'
    isMarkedForManualRelease = $MarkForManualRelease.IsPresent
}
$packageHash = (Get-FileHash -LiteralPath $packagePath -Algorithm SHA256).Hash.ToLowerInvariant()
New-Item -ItemType Directory -Path $OutputDirectory | Out-Null
$candidatePackage = Join-Path $OutputDirectory ([IO.Path]::GetFileName($packagePath))
Copy-Item -LiteralPath $packagePath -Destination $candidatePackage
$metadataPath = Join-Path $OutputDirectory 'curseforge-metadata.json'
[IO.File]::WriteAllText($metadataPath, ($metadata | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'changelog.md'), $changelog, [Text.UTF8Encoding]::new($false))
$report = [ordered]@{
    addon = $addon
    target = $Target
    version = $version
    packageFile = [IO.Path]::GetFileName($candidatePackage)
    packageSHA256 = $packageHash
    curseForgeFlavor = [string]$manifest.curseForge.flavor
    gameVersionNames = $patches
    tokenCheck = 'passed-read-only-game-versions-request'
    metadataFile = 'curseforge-metadata.json'
    uploadPerformed = $false
}
$reportPath = Join-Path $OutputDirectory 'preflight-report.json'
[IO.File]::WriteAllText($reportPath, ($report | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
$report | ConvertTo-Json -Depth 8 | Write-Host
