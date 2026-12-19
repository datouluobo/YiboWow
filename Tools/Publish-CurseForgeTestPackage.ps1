#Requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Package,
    [Parameter(Mandatory)][string]$AddonRoot,
    [Parameter(Mandatory)][string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($env:CURSEFORGE_API_TOKEN)) { throw 'CURSEFORGE_API_TOKEN is unavailable.' }
$config = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'CurseForgeProjects.psd1')
$project = $config.YiboCore
$projectID = [int]$project.ID
if ($projectID -ne 1653084 -or $project.Slug -cne 'yibocore') { throw 'YiboCore CurseForge project mapping failed its safety check.' }
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Output directory already exists; choose a new directory.' }

$candidateDirectory = Join-Path $OutputDirectory 'candidate'
& (Join-Path $PSScriptRoot 'Test-CurseForgePreflight.ps1') `
    -Package $Package -AddonRoot $AddonRoot -Target Mists `
    -OutputDirectory $candidateDirectory -MarkForManualRelease
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw 'CurseForge candidate preflight failed.' }

$metadataPath = Join-Path $candidateDirectory 'curseforge-metadata.json'
$candidatePackage = Join-Path $candidateDirectory ([IO.Path]::GetFileName($Package))
$metadata = Get-Content -LiteralPath $metadataPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($metadata.displayName -cne 'YiboCore-mists-v1.28.0-api16' -or
    @($metadata.gameVersionNames).Count -ne 1 -or $metadata.gameVersionNames[0] -cne '5.5.4' -or
    $metadata.releaseType -cne 'release' -or -not $metadata.isMarkedForManualRelease) {
    throw 'Upload metadata does not match the one-file YiboCore Mists test.'
}

$headers = @{ 'X-Api-Token' = $env:CURSEFORGE_API_TOKEN; Accept = 'application/json' }
$filesUri = "https://wow.curseforge.com/api/projects/$projectID/files?index=0&pageSize=100"
try {
    $filesResponse = Invoke-WebRequest -Method Get -Uri $filesUri -Headers $headers -SkipHttpErrorCheck
} catch {
    throw 'Could not query existing CurseForge project files; no upload was attempted.'
}
if ([int]$filesResponse.StatusCode -ne 200) {
    throw "Existing-file check failed (HTTP $([int]$filesResponse.StatusCode)); no upload was attempted."
}
try { $existingJson = $filesResponse.Content | ConvertFrom-Json } catch {
    throw 'Existing-file response was not valid JSON; no upload was attempted.'
}
if ($null -eq $existingJson -or [string]::IsNullOrWhiteSpace($filesResponse.Content)) {
    throw 'Existing-file response was empty; no upload was attempted.'
}
$duplicatePattern = '(?i)YiboCore-mists-v1\.28\.0-api16(?:\.zip)?'
if ($filesResponse.Content -match $duplicatePattern) {
    throw 'YiboCore Mists 1.28.0 already appears in the CurseForge project file list; no upload was attempted.'
}

$packageHash = (Get-FileHash -LiteralPath $candidatePackage -Algorithm SHA256).Hash.ToLowerInvariant()
$uploadUri = "https://wow.curseforge.com/api/projects/$projectID/upload-file"
$form = @{
    metadata = ($metadata | ConvertTo-Json -Depth 12 -Compress)
    file = Get-Item -LiteralPath $candidatePackage
}
try {
    $uploadResponse = Invoke-WebRequest -Method Post -Uri $uploadUri -Headers $headers -Form $form -SkipHttpErrorCheck
} catch {
    $report = [ordered]@{ addon='YiboCore'; target='Mists'; version='1.28.0'; packageSHA256=$packageHash; uploadOutcome='unknown-after-request'; uploadPerformed=$true }
    [IO.File]::WriteAllText((Join-Path $OutputDirectory 'curseforge-upload-report.json'), ($report | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
    throw 'Upload request failed after it was sent; outcome may be unknown. Check CurseForge files before retrying.'
}
if ([int]$uploadResponse.StatusCode -lt 200 -or [int]$uploadResponse.StatusCode -ge 300) {
    throw "CurseForge upload rejected the request (HTTP $([int]$uploadResponse.StatusCode)). No retry was attempted."
}
try { $uploadResult = $uploadResponse.Content | ConvertFrom-Json } catch {
    throw 'CurseForge returned success status but an unreadable response; check the project before retrying.'
}
if ($null -eq $uploadResult.id) { throw 'CurseForge accepted the request without returning a file ID; check the project before retrying.' }

$report = [ordered]@{
    addon = 'YiboCore'
    target = 'Mists'
    version = '1.28.0'
    projectID = $projectID
    curseForgeFileID = $uploadResult.id
    httpStatus = [int]$uploadResponse.StatusCode
    packageFile = [IO.Path]::GetFileName($candidatePackage)
    packageSHA256 = $packageHash
    gameVersionNames = @('5.5.4')
    releaseType = 'release'
    manualReleaseAfterApproval = $true
    uploadPerformed = $true
}
$reportPath = Join-Path $OutputDirectory 'curseforge-upload-report.json'
[IO.File]::WriteAllText($reportPath, ($report | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
Copy-Item -LiteralPath $metadataPath -Destination (Join-Path $OutputDirectory 'curseforge-metadata.json')
$report | ConvertTo-Json -Depth 8 | Write-Host
