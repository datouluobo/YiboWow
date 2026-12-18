#Requires -Version 7.2
$ErrorActionPreference='Stop'
. (Join-Path (Resolve-Path (Join-Path $PSScriptRoot '../..')) 'Tools/WagoReleaseGuard.ps1')
$script:events=[Collections.Generic.List[string]]::new()
$ref='refs/tags/wago-reservations/' + ('a'*64)
$review={ $script:events.Add('review') }
$public={ $script:events.Add('public') }
$reserve={ $script:events.Add('reserve'); $ref }
$send={ $script:events.Add('send'); 201 }
Invoke-WagoReleaseTransaction $review $public $reserve $send
if (($script:events -join ',') -cne 'review,public,reserve,public,review,send') { throw "Unexpected transaction order: $($script:events -join ',')" }
function Expect-Stop([scriptblock]$Review,[scriptblock]$Public,[scriptblock]$Reserve,[scriptblock]$Send,[string]$Expected) {
    $script:events.Clear(); $blocked=$false
    try { Invoke-WagoReleaseTransaction $Review $Public $Reserve $Send } catch { $blocked=$true }
    if (-not $blocked -or ($script:events -join ',') -cne $Expected) { throw "Unexpected stop: $($script:events -join ',')" }
}
Expect-Stop { $script:events.Add('review'); throw 'stale review' } $public $reserve $send 'review'
Expect-Stop $review { $script:events.Add('public'); throw 'duplicate' } $reserve $send 'review,public'
Expect-Stop $review $public { $script:events.Add('reserve'); throw 'duplicate reservation' } $send 'review,public,reserve'
$script:publicCount=0
$duplicateAfter={ $script:events.Add('public'); $script:publicCount++; if ($script:publicCount -eq 2) { throw 'late duplicate' } }
Expect-Stop $review $duplicateAfter $reserve $send 'review,public,reserve,public'
Expect-Stop $review $public $reserve { $script:events.Add('send'); throw 'timeout' } 'review,public,reserve,public,review,send'
Expect-Stop $review $public $reserve { $script:events.Add('send'); 500 } 'review,public,reserve,public,review,send'
$fixturePath=Join-Path ([IO.Path]::GetTempPath()) ('wago-multipart-fixture-' + [guid]::NewGuid().ToString('N') + '.zip')
[IO.File]::WriteAllText($fixturePath, 'test-package-content')
$form=New-WagoMultipartContent $fixturePath ([ordered]@{label='test';stability='alpha';changelog='test';supported_mop_patches=@('5.5.4')})
try {
    $body=$form.ReadAsStringAsync().GetAwaiter().GetResult()
    if ($body -notmatch 'name="?metadata"?' -or $body -notmatch 'name="?file"?' -or $body -notmatch 'test-package-content' -or $body -notmatch 'supported_mop_patches') { throw 'Multipart fixture is missing required content.' }
} finally { $form.Dispose() }
Write-Host 'PASS: simulated release transaction success, stale review, duplicate, late duplicate, reservation conflict, timeout and server error.'
