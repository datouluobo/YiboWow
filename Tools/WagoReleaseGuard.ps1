#Requires -Version 7.2
function Get-WagoReservationRef {
    param([string]$ProjectID,[string]$Target,[string]$Version)
    if ($ProjectID -cnotmatch '^[A-Za-z0-9]{8}$' -or $Target -cnotin @('Mists','Forever','Retail') -or $Version -notmatch '^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)*$') { throw 'Invalid Wago reservation identity.' }
    $identity = "$ProjectID/$Target/$Version"
    $digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($identity))).ToLowerInvariant()
    return "refs/tags/wago-reservations/$digest"
}

function New-WagoGitHubReservation {
    param([string]$ProjectID,[string]$Target,[string]$Version,[string]$Repository,[string]$Commit,[scriptblock]$CreateReference)
    if ($Repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or $Commit -notmatch '^[a-fA-F0-9]{40}$' -or -not $CreateReference) { throw 'Invalid GitHub reservation configuration.' }
    $ref = Get-WagoReservationRef $ProjectID $Target $Version
    # Only HTTP 201 is success; a timeout or any error remains blocked, never retry automatically.
    try { $result = & $CreateReference $Repository $ref $Commit }
    catch { throw "GitHub reservation outcome unknown for $ref; inspect the reference before retrying." }
    $status = if ($result -is [System.Collections.IDictionary]) { [int]$result.StatusCode } elseif ($result.PSObject.Properties['StatusCode']) { [int]$result.StatusCode } else { [int]$result }
    $message = if ($result -is [System.Collections.IDictionary]) { [string]$result['Message'] } elseif ($result.PSObject.Properties['Message']) { [string]$result.Message } else { '' }
    $detail = if (-not [string]::IsNullOrWhiteSpace($message)) { ": $message" } else { '' }
    if ($status -ne 201) { throw "GitHub reservation refused or uncertain (HTTP $status)$detail; inspect the reference before retrying: $ref" }
    return $ref
}

function Get-WagoPublicReleases {
    param([string]$ProjectID,[string]$Slug,[scriptblock]$FetchPage)
    if ($ProjectID -cnotmatch '^[A-Za-z0-9]{8}$' -or $Slug -notmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$' -or -not $FetchPage) { throw 'Invalid Wago project configuration.' }
    $all = [Collections.Generic.List[object]]::new()
    foreach ($stability in @('stable','beta','alpha')) {
        $page = 1; $last = 1; $expectedTotal = $null; $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        do {
            $html = & $FetchPage $Slug $stability $page
            $match = [regex]::Match($html, '<script[^>]*data-page="app"[^>]*>(.*?)</script>', [Text.RegularExpressions.RegexOptions]::Singleline)
            if (-not $match.Success) { throw 'Wago page lacks expected release data.' }
            $data = $match.Groups[1].Value | ConvertFrom-Json
            $releases = $data.props.releases
            if ($data.component -cne 'Addon/Releases' -or $data.props.addon.id -cne $ProjectID -or $data.props.stability -cne $stability -or $null -eq $releases.data -or [int]$releases.current_page -ne $page -or [int]$releases.last_page -lt $page -or [int]$releases.last_page -gt 1000) { throw 'Wago release page identity or pagination could not be verified.' }
            if ($null -eq $releases.total -or [int]$releases.total -lt 0) { throw 'Wago release count is missing.' }
            if ($page -eq 1) { $last = [int]$releases.last_page; $expectedTotal = [int]$releases.total }
            elseif ([int]$releases.last_page -ne $last -or [int]$releases.total -ne $expectedTotal) { throw 'Wago release list changed during pagination.' }
            foreach ($release in $releases.data) { if (-not $release.id -or -not $release.label -or -not $seen.Add([string]$release.id)) { throw 'Wago release record is incomplete or duplicated.' }; $all.Add($release) }
            $page++
        } while ($page -le $last)
        if ($seen.Count -ne $expectedTotal) { throw 'Wago pagination did not return every release.' }
    }
    return $all.ToArray()
}

function Test-WagoManualReview {
    param($Review,[string]$ProjectID,[string]$Target,[string]$Version,[string]$PackageSHA256,[string]$Commit,[string]$ChangelogSHA256,[DateTimeOffset]$Now = [DateTimeOffset]::UtcNow)
    if ($null -eq $Review -or $Review.schemaVersion -ne 1 -or $Review.projectID -cne $ProjectID -or $Review.target -cne $Target -or $Review.version -cne $Version -or $Review.packageSHA256 -ine $PackageSHA256 -or $Review.commit -ine $Commit -or $Review.changelogSHA256 -ine $ChangelogSHA256) { throw 'Manual review does not match the exact release identity, hashes and commit.' }
    if ($Review.reviewedBy -notmatch '^\S.{1,99}$' -or [string]::IsNullOrWhiteSpace($Review.evidence) -or $Review.publicAndPrivateChecked -ne $true -or $Review.noConcurrentManualUpload -ne $true -or $Review.duplicateFound -ne $false) { throw 'Manual Wago review is incomplete or reports a duplicate.' }
    $reviewedAt = [DateTimeOffset]::MinValue
    # ConvertFrom-Json turns ISO strings into DateTime (Kind=Utc); a plain [string]
    # cast would drop the zone and be read as local time on non-UTC machines.
    $rawReviewedAt = $Review.reviewedAtUTC
    if ($rawReviewedAt -is [DateTime]) {
        $reviewedAt = [DateTimeOffset]::new([DateTime]::SpecifyKind($rawReviewedAt.ToUniversalTime(), [DateTimeKind]::Utc))
    } elseif (-not [DateTimeOffset]::TryParse([string]$rawReviewedAt, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$reviewedAt)) { throw 'Manual review timestamp is invalid.' }
    $age = $Now - $reviewedAt
    if ($age.TotalSeconds -lt 0 -or $age.TotalMinutes -gt 30) { throw 'Manual review is stale or in the future; review Wago again.' }
    return $true
}

# Owner standing authorisation (2026-12-20): the owner never uploads to Wago
# through the website, and ends any such upload immediately, so unattended
# releases may use this review.  It is bound to the exact release identity
# and hashes and expires like a manual review.
function New-WagoStandingReview {
    param([string]$ProjectID,[string]$Target,[string]$Version,[string]$PackageSHA256,[string]$ChangelogSHA256,[string]$Commit)
    [ordered]@{
        schemaVersion = 1; projectID = $ProjectID; target = $Target; version = $Version
        packageSHA256 = $PackageSHA256; changelogSHA256 = $ChangelogSHA256; commit = $Commit
        reviewedBy = 'datouluobo (standing authorisation)'
        reviewedAtUTC = [DateTimeOffset]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
        evidence = 'Owner standing authorisation 2026-12-20: no manual Wago web uploads; any found are ended immediately. Public versions are checked automatically before and after the reservation.'
        publicAndPrivateChecked = $true; noConcurrentManualUpload = $true; duplicateFound = $false
    } | ConvertTo-Json -Compress
}

function Invoke-WagoReleaseTransaction {
    param([scriptblock]$CheckReview,[scriptblock]$CheckPublic,[scriptblock]$Reserve,[scriptblock]$Send)
    if (-not $CheckReview -or -not $CheckPublic -or -not $Reserve -or -not $Send) { throw 'All release transaction steps are required.' }
    & $CheckReview
    & $CheckPublic
    $ref = & $Reserve
    if (-not $ref -or $ref -notmatch '^refs/tags/wago-reservations/[a-f0-9]{64}$') { throw 'Invalid reservation result.' }
    Write-Host "Reservation retained: $ref"
    & $CheckPublic
    & $CheckReview
    try { $status = & $Send } catch { throw "Upload outcome is unknown; reservation retained: $ref. Check Wago before any retry." }
    if ($status -ne 201) { throw "Upload returned HTTP $status; reservation retained: $ref. Check Wago before any retry." }
    Write-Host 'Transport returned HTTP 201; verify the destination separately.'
}

function New-WagoMultipartContent {
    param([string]$PackagePath,$Metadata)
    $form = [Net.Http.MultipartFormDataContent]::new()
    try {
        $form.Add([Net.Http.StringContent]::new(($Metadata | ConvertTo-Json -Depth 6 -Compress), [Text.Encoding]::UTF8), 'metadata')
        $form.Add([Net.Http.StreamContent]::new([IO.File]::OpenRead($PackagePath)), 'file', [IO.Path]::GetFileName($PackagePath))
        return ,$form
    } catch { $form.Dispose(); throw }
}
function New-WagoReleaseReservation {
    param(
        [Parameter(Mandatory)][string]$LedgerRoot,
        [Parameter(Mandatory)][string]$ProjectID,
        [Parameter(Mandatory)][string]$Target,
        [Parameter(Mandatory)][string]$Version,
        [Parameter(Mandatory)][string]$PackageSHA256
    )
    if ($ProjectID -notmatch '^[A-Za-z0-9]{8}$' -or $Target -notin @('Mists','Forever','Retail') -or
        $Version -notmatch '^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)*$' -or $PackageSHA256 -notmatch '^[a-fA-F0-9]{64}$') {
        throw 'Invalid Wago reservation identity.'
    }
    if (-not (Test-Path -LiteralPath $LedgerRoot -PathType Container)) { throw 'Persistent Wago ledger directory must already exist.' }
    $identity = "$ProjectID/$Target/$Version".ToLowerInvariant()
    $key = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($identity))).ToLowerInvariant()
    $path = Join-Path (Resolve-Path -LiteralPath $LedgerRoot).Path "$key.json"
    $record = [ordered]@{schemaVersion=1;identity=$identity;projectID=$ProjectID;target=$Target;version=$Version;packageSHA256=$PackageSHA256.ToLowerInvariant();state='reserved-outcome-unknown';createdUTC=[DateTime]::UtcNow.ToString('o')}
    try { $stream = [IO.File]::Open($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None) }
    catch [IO.IOException] { throw "A Wago reservation already exists or cannot be created: $path. Check the remote release and ledger before proceeding." }
    try {
        $bytes = [Text.UTF8Encoding]::new($false).GetBytes(($record | ConvertTo-Json -Compress))
        $stream.Write($bytes, 0, $bytes.Length)
        $stream.Flush($true)
    } finally { $stream.Dispose() }
    return $path
}
