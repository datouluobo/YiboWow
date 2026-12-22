#Requires -Version 7.2
$ErrorActionPreference='Stop'
. (Join-Path (Resolve-Path (Join-Path $PSScriptRoot '../..')) 'Tools/WagoReleaseGuard.ps1')
function Assert-Blocked([scriptblock]$Action) {
    $blocked=$false
    try { & $Action | Out-Null } catch { $blocked=$true }
    if (-not $blocked) { throw 'Expected failure was not blocked.' }
}
$sha='a'*40
$created={param($repository,$ref,$commit) 201}
$duplicate={param($repository,$ref,$commit) 422}
$errorResponse={param($repository,$ref,$commit) throw 'timeout'}
$ref=New-WagoGitHubReservation '5NRgmz63' 'Mists' '1.2.3' 'datouluobo/YiboWow' $sha $created
if ($ref -ne (Get-WagoReservationRef '5NRgmz63' 'Mists' '1.2.3')) { throw 'Reservation identity unstable.' }
if ($ref -eq (Get-WagoReservationRef '5NRgmz63' 'Forever' '1.2.3')) { throw 'Target identities collided.' }
Assert-Blocked { New-WagoGitHubReservation '5NRgmz63' 'Mists' '1.2.3' 'datouluobo/YiboWow' $sha $duplicate }
Assert-Blocked { New-WagoGitHubReservation '5NRgmz63' 'Mists' '1.2.3' 'datouluobo/YiboWow' $sha $errorResponse }
$fetch={ param($slug,$stability,$page)
    $last=if($stability -eq 'stable'){2}else{1}
    $data=if($stability -eq 'stable'){@(@{id="id$page";label="release-$page"})}else{@()}
    $total=if($stability -eq 'stable'){2}else{0}
    $payload=@{component='Addon/Releases';props=@{addon=@{id='5NRgmz63'};stability=$stability;releases=@{current_page=$page;last_page=$last;total=$total;data=@($data)}}} | ConvertTo-Json -Depth 8 -Compress
    return "<script data-page=`"app`">$payload</script>"
}
$items=@(Get-WagoPublicReleases '5NRgmz63' 'yibocore-account-and-character-manager' $fetch)
if($items.Count -ne 2 -or $items[1].id -ne 'id2') { throw 'Pagination failed.' }
Assert-Blocked { Get-WagoPublicReleases 'different' 'yibocore-account-and-character-manager' $fetch }
Assert-Blocked { Get-WagoPublicReleases '5NRgmz63' 'yibocore-account-and-character-manager' {param($s,$t,$p) '<html>changed</html>'} }
$now=[DateTimeOffset]::UtcNow
$review=[pscustomobject]@{schemaVersion=1;projectID='5NRgmz63';target='Mists';version='1.2.3';packageSHA256=('b'*64);commit=$sha;changelogSHA256=('d'*64);reviewedBy='tester';evidence='backend review';publicAndPrivateChecked=$true;noConcurrentManualUpload=$true;duplicateFound=$false;reviewedAtUTC=$now.ToString('o')}
if (-not (Test-WagoManualReview $review '5NRgmz63' 'Mists' '1.2.3' ('b'*64) $sha ('d'*64) $now)) { throw 'Valid review rejected.' }
Assert-Blocked { Test-WagoManualReview $review '5NRgmz63' 'Mists' '1.2.3' ('c'*64) $sha ('d'*64) $now }
Assert-Blocked { Test-WagoManualReview $review '5NRgmz63' 'Mists' '1.2.3' ('b'*64) $sha ('e'*64) $now }
Assert-Blocked { Test-WagoManualReview $review '5NRgmz63' 'Mists' '1.2.3' ('b'*64) $sha ('d'*64) $now.AddMinutes(31) }
$review.duplicateFound=$true
Assert-Blocked { Test-WagoManualReview $review '5NRgmz63' 'Mists' '1.2.3' ('b'*64) $sha ('d'*64) $now }
$review.duplicateFound=$false; $review.noConcurrentManualUpload=$false
Assert-Blocked { Test-WagoManualReview $review '5NRgmz63' 'Mists' '1.2.3' ('b'*64) $sha ('d'*64) $now }
$review.noConcurrentManualUpload=$true; $review.publicAndPrivateChecked=$false
Assert-Blocked { Test-WagoManualReview $review '5NRgmz63' 'Mists' '1.2.3' ('b'*64) $sha ('d'*64) $now }
Write-Host 'PASS: reservation conflicts, Wago pagination, identity checks and exact, fresh manual review gates.'
