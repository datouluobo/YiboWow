#Requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Package,
    [Parameter(Mandatory)][ValidateSet('Mists','Forever','Retail')][string]$Target,
    [Parameter(Mandatory)][string]$ChangelogFile,
    [ValidateSet('stable','beta','alpha')][string]$Stability = 'stable',
    [string]$ExpectedSHA256,
    [string]$ReviewFile,
    [switch]$Upload
)
$ErrorActionPreference = 'Stop'
$packagePath = (Resolve-Path -LiteralPath $Package).Path
$changelog = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $ChangelogFile).Path, [Text.Encoding]::UTF8)
$changelogHash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($changelog))).ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($changelog)) { throw 'Changelog must not be empty.' }
if ([IO.Path]::GetExtension($packagePath) -ine '.zip') { throw 'Expected a ZIP player package.' }
$hash = (Get-FileHash -LiteralPath $packagePath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($ExpectedSHA256 -and $hash -ine $ExpectedSHA256) { throw 'Package SHA256 does not match the expected hash.' }
if ($Upload -and $ExpectedSHA256 -notmatch '^[a-fA-F0-9]{64}$') { throw 'Uploading requires the previously reviewed SHA256.' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($packagePath)
try {
    $entries = @($zip.Entries | Where-Object { $_.FullName -match '^[^/]+/YiboReleaseManifest\.json$' })
    if ($entries.Count -ne 1) { throw 'Expected exactly one player package manifest.' }
    $reader = [IO.StreamReader]::new($entries[0].Open())
    try { $manifest = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
} finally { $zip.Dispose() }
if ($manifest.addon -notmatch '^Yibo[A-Za-z0-9]+$' -or $entries[0].FullName -cne "$($manifest.addon)/YiboReleaseManifest.json" -or $manifest.channel -cne 'Player' -or $manifest.target -cne $Target) { throw 'Package identity, channel, or target mismatch.' }
$config = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'WagoProjects.psd1')
if (-not $config.ContainsKey($manifest.addon)) { throw 'No Wago project mapping for this addon.' }
$projectID = $config[$manifest.addon].ID
if ($projectID -notmatch '^[A-Za-z0-9]{8}$') { throw 'Invalid Wago project ID.' }
$registered = @($manifest.registeredTargets | Where-Object { $_.target -ceq $Target })
if ($registered.Count -ne 1 -or -not $registered[0].version -or -not $registered[0].gameVersionNames.Count) { throw 'Target version or patch metadata missing.' }
$targetData = $registered[0]
$api = Invoke-RestMethod -Uri 'https://addons.wago.io/api/data/game' -Headers @{Accept='application/json'}
$flavor = @{ Mists='mop'; Forever='forever'; Retail='retail' }[$Target]
$patches = @($targetData.gameVersionNames)
foreach ($patch in $patches) { if ($patch -cnotin @($api.patches.$flavor)) { throw "Wago does not recognize $Target patch: $patch" } }
$label = [IO.Path]::GetFileNameWithoutExtension($packagePath)
if ($label -notmatch ('^' + [regex]::Escape($manifest.addon) + '-' + [regex]::Escape($manifest.slug) + '-v' + [regex]::Escape($targetData.version) + '(?:-api\d+)?$')) { throw 'Package name does not match the manifest version and target.' }
. (Join-Path $PSScriptRoot 'WagoReleaseGuard.ps1')
$fetchPage = { param($slug,$stability,$page) (Invoke-WebRequest -Uri "https://addons.wago.io/addons/$slug/versions?stability=$stability&page=$page" -MaximumRedirection 0).Content }
$published = @(Get-WagoPublicReleases -ProjectID $projectID -Slug $config[$manifest.addon].Slug -FetchPage $fetchPage)
$versionPattern = '(?<![0-9.])v?' + [regex]::Escape($targetData.version) + '(?![0-9.])'
$duplicates = @($published | Where-Object { $_.label -match $versionPattern })
if ($duplicates.Count -and $Upload) { throw "Wago already has a public release matching version $($targetData.version): $(($duplicates.label) -join ', '). Inspect all targets before proceeding." }
$metadata = [ordered]@{ label=$label; stability=$Stability; changelog=$changelog }
$metadata["supported_${flavor}_patches"] = $patches
$reviewCommit = if ($env:CANDIDATE_COMMIT -match '^[a-fA-F0-9]{40}$') { $env:CANDIDATE_COMMIT } else { $env:GITHUB_SHA }
$reviewTemplate = [ordered]@{ schemaVersion=1; projectID=$projectID; target=$Target; version=$targetData.version; packageSHA256=$hash; changelogSHA256=$changelogHash; commit=$reviewCommit; reviewedBy=''; reviewedAtUTC=''; evidence=''; publicAndPrivateChecked=$false; noConcurrentManualUpload=$false; duplicateFound=$null }
$plan = [ordered]@{ addon=$manifest.addon; projectID=$projectID; target=$Target; version=$targetData.version; patches=$patches; label=$label; stability=$Stability; package=$packagePath; sha256=$hash; changelog=$changelog; existingPublicMatches=@($duplicates | ForEach-Object { $_.label }); reviewTemplate=$reviewTemplate; uploadRequested=[bool]$Upload }
$plan | ConvertTo-Json -Depth 8 | Write-Host
if (-not $Upload) { Write-Host 'Check only: no upload requested.'; return }
if ([string]::IsNullOrWhiteSpace($env:WAGO_API_TOKEN)) { throw 'WAGO_API_TOKEN is required for upload.' }
if ($env:GITHUB_REPOSITORY -cne 'datouluobo/YiboWow' -or $env:CANDIDATE_COMMIT -notmatch '^[a-fA-F0-9]{40}$' -or [string]::IsNullOrWhiteSpace($env:GH_RESERVATION_TOKEN)) { throw 'A GitHub Actions repository, candidate commit and reservation token are required for upload.' }
if ([string]::IsNullOrWhiteSpace($ReviewFile)) { throw 'A completed Wago manual review file is required.' }
$review = Get-Content -LiteralPath (Resolve-Path -LiteralPath $ReviewFile).Path -Raw -Encoding UTF8 | ConvertFrom-Json
Test-WagoManualReview -Review $review -ProjectID $projectID -Target $Target -Version $targetData.version -PackageSHA256 $hash -ChangelogSHA256 $changelogHash -Commit $env:CANDIDATE_COMMIT | Out-Null
if ((Get-FileHash -LiteralPath $packagePath -Algorithm SHA256).Hash -ine $hash) { throw 'Package changed after validation.' }
$reservationHeaders = @{Authorization="Bearer $env:GH_RESERVATION_TOKEN"; Accept='application/vnd.github+json'; 'X-GitHub-Api-Version'='2022-11-28'; 'User-Agent'='YiboWow-release-guard'}
$tokenUser = Invoke-RestMethod -Uri 'https://api.github.com/user' -Headers $reservationHeaders
$tokenRepository = Invoke-RestMethod -Uri "https://api.github.com/repos/$env:GITHUB_REPOSITORY" -Headers $reservationHeaders
if ($tokenUser.login -cne 'datouluobo' -or $tokenRepository.full_name -cne $env:GITHUB_REPOSITORY) { throw 'GitHub reservation token identity or repository does not match the configured owner and repository.' }
$tokenPermissions = $tokenRepository.permissions
Write-Host "Reservation token identity verified: $($tokenUser.login); repository push=$($tokenPermissions.push); admin=$($tokenPermissions.admin)."
if (-not $tokenPermissions.push) { throw 'GitHub reservation token does not have repository push access.' }
$createReference = { param($repository,$ref,$commit)
    $body = @{ref=$ref;sha=$commit} | ConvertTo-Json -Compress
    $r = Invoke-WebRequest -Method Post -Uri "https://api.github.com/repos/$repository/git/refs" -Headers $reservationHeaders -ContentType 'application/json' -Body $body -SkipHttpErrorCheck
    $message = ''
    if ($r.Content) {
        try { $message = [string](($r.Content | ConvertFrom-Json).message) }
        catch { $message = 'GitHub returned a non-JSON error response.' }
    }
    $accepted = [string]$r.Headers['X-Accepted-GitHub-Permissions']
    if ($accepted) { $message += "; required permissions: $accepted" }
    return @{ StatusCode = [int]$r.StatusCode; Message = $message }
}
$checkReview = { Test-WagoManualReview -Review $review -ProjectID $projectID -Target $Target -Version $targetData.version -PackageSHA256 $hash -ChangelogSHA256 $changelogHash -Commit $env:CANDIDATE_COMMIT | Out-Null }
$checkPublic = {
    $items = @(Get-WagoPublicReleases -ProjectID $projectID -Slug $config[$manifest.addon].Slug -FetchPage $fetchPage)
    if (@($items | Where-Object { $_.label -match $versionPattern }).Count) { throw 'Public Wago release already exists; inspect before proceeding.' }
}
$reserve = { New-WagoGitHubReservation -ProjectID $projectID -Target $Target -Version $targetData.version -Repository $env:GITHUB_REPOSITORY -Commit $env:CANDIDATE_COMMIT -CreateReference $createReference }
$send = {
  if ((Get-FileHash -LiteralPath $packagePath -Algorithm SHA256).Hash -ine $hash) { throw 'Package changed before upload.' }
  $client = [Net.Http.HttpClient]::new()
  $form = $null
  try {
    $client.DefaultRequestHeaders.Authorization = [Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $env:WAGO_API_TOKEN)
    $client.DefaultRequestHeaders.Accept.ParseAdd('application/json')
    $form = New-WagoMultipartContent -PackagePath $packagePath -Metadata $metadata
    $response = $client.PostAsync("https://addons.wago.io/api/projects/$projectID/version", $form).GetAwaiter().GetResult()
    try { return [int]$response.StatusCode } finally { $response.Dispose() }
  } finally { if ($form) { $form.Dispose() }; $client.Dispose() }
}
Invoke-WagoReleaseTransaction -CheckReview $checkReview -CheckPublic $checkPublic -Reserve $reserve -Send $send
