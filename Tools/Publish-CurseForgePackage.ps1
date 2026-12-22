#Requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Package,
    [Parameter(Mandatory)][string]$AddonRoot,
    [Parameter(Mandatory)][ValidateSet('Mists','Forever','Retail')][string]$Target,
    [Parameter(Mandatory)][string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($env:CURSEFORGE_API_TOKEN)) { throw 'CURSEFORGE_API_TOKEN is unavailable.' }
$config = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'CurseForgeProjects.psd1')
$addonPath = (Resolve-Path -LiteralPath $AddonRoot).Path
$addon = Split-Path -Leaf $addonPath
if (-not $config.ContainsKey($addon)) { throw "No CurseForge project mapping exists for $addon." }
$project = $config[$addon]
$projectID = [int]$project.ID
if ($projectID -le 0 -or $project.Slug -notmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$') { throw 'CurseForge project mapping is invalid.' }
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Output directory already exists; choose a new directory.' }

$candidateDirectory = Join-Path $OutputDirectory 'candidate'
& (Join-Path $PSScriptRoot 'Test-CurseForgePreflight.ps1') `
    -Package $Package -AddonRoot $addonPath -Target $Target `
    -OutputDirectory $candidateDirectory
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw 'CurseForge candidate preflight failed.' }

$metadataPath = Join-Path $candidateDirectory 'curseforge-metadata.json'
$preflightReport = Get-Content -LiteralPath (Join-Path $candidateDirectory 'preflight-report.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$candidatePackage = Join-Path $candidateDirectory ([IO.Path]::GetFileName($Package))
$metadata = Get-Content -LiteralPath $metadataPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($metadata.releaseType -cne 'release' -or $metadata.isMarkedForManualRelease -ne $false) {
    throw 'CurseForge upload metadata must use release type and publish automatically after moderation.'
}
$expectedPrefix = "${addon}-$($Target.ToLowerInvariant())-v"
if ([IO.Path]::GetFileNameWithoutExtension($candidatePackage) -cnotmatch ('^' + [regex]::Escape($expectedPrefix))) {
    throw 'Package filename does not match the addon and target.'
}

$headers = @{ 'X-Api-Token' = $env:CURSEFORGE_API_TOKEN; Accept = 'application/json' }
$packageHash = (Get-FileHash -LiteralPath $candidatePackage -Algorithm SHA256).Hash.ToLowerInvariant()
$uploadUri = "https://wow.curseforge.com/api/projects/$projectID/upload-file"
$form = @{ metadata = ($metadata | ConvertTo-Json -Depth 12 -Compress); file = Get-Item -LiteralPath $candidatePackage }
try {
    $response = Invoke-WebRequest -Method Post -Uri $uploadUri -Headers $headers -Form $form -SkipHttpErrorCheck
} catch {
    $report = [ordered]@{ addon=$addon; target=$Target; projectID=$projectID; packageSHA256=$packageHash; uploadOutcome='unknown-after-request'; uploadPerformed=$true }
    if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) { New-Item -ItemType Directory -Path $OutputDirectory | Out-Null }
    [IO.File]::WriteAllText((Join-Path $OutputDirectory 'curseforge-upload-report.json'), ($report | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
    throw 'Upload request failed after it was sent; outcome may be unknown. Check CurseForge files before retrying.'
}
if ([int]$response.StatusCode -lt 200 -or [int]$response.StatusCode -ge 300) { throw "CurseForge upload rejected the request (HTTP $([int]$response.StatusCode)). No retry was attempted." }
try { $uploaded = $response.Content | ConvertFrom-Json } catch { throw 'CurseForge returned success status but an unreadable response; check project files before retrying.' }
if ($null -eq $uploaded.id) { throw 'CurseForge accepted the request without a file ID; check project files before retrying.' }

if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) { New-Item -ItemType Directory -Path $OutputDirectory | Out-Null }
$report = [ordered]@{
    addon = $addon
    target = $Target
    version = [string]$preflightReport.version
    projectID = $projectID
    curseForgeFileID = $uploaded.id
    httpStatus = [int]$response.StatusCode
    packageFile = [IO.Path]::GetFileName($candidatePackage)
    packageSHA256 = $packageHash
    gameVersionNames = @($metadata.gameVersionNames)
    releaseType = [string]$metadata.releaseType
    manualReleaseAfterApproval = [bool]$metadata.isMarkedForManualRelease
    uploadPerformed = $true
}
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'curseforge-upload-report.json'), ($report | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
Copy-Item -LiteralPath $metadataPath -Destination (Join-Path $OutputDirectory 'curseforge-metadata.json')
$report | ConvertTo-Json -Depth 8 | Write-Host
