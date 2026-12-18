#Requires -Version 7.2
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
. (Join-Path $root 'Tools/Release.Common.ps1')
$config = Import-PowerShellDataFile (Join-Path $root 'Tools/ReleaseProfiles.psd1')
$dir = Join-Path $PSScriptRoot ('ArchiveNeutral-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $dir)
try {
$names = @('YiboCore-mists-v1.0.0-api15-curseforge.zip', 'YiboCore-mists-v1.0.1-api15.zip', 'YiboCore-forever-v1.0.0-api15.zip', 'YiboCore-retail-v1.0.0-api15-curseforge.zip', 'YiboCore-mists-v1.0.0-src.abcdef123456-github.zip')
foreach ($name in $names) { [IO.File]::WriteAllText((Join-Path $dir $name), 'fixture') }
$final = Join-Path $dir 'YiboCore-mists-v1.0.2-api15.zip'
$temp = "$final.building-test"
[IO.File]::WriteAllText($temp, 'new')
$profile = [pscustomobject]@{Addon='YiboCore';Target='Mists';Config=$config}
$count = Publish-YiboPackages $dir $profile @([pscustomobject]@{Channel='Player';Final=$final;Temporary=$temp})
if ($count -ne 2) { throw "Expected 2 archived packages, got $count" }
foreach ($name in $names[0..1]) { if (-not (Test-Path -LiteralPath (Join-Path $dir "Archive/YiboCore/$name"))) { throw "Missing archive: $name" } }
foreach ($name in $names[2..4]) { if (-not (Test-Path -LiteralPath (Join-Path $dir $name))) { throw "Unrelated package moved: $name" } }
if (-not (Test-Path -LiteralPath $final)) { throw 'Final package missing' }
$suiteDir = Join-Path $dir 'suite'
[void](New-Item -ItemType Directory -Path $suiteDir)
foreach ($name in @('Yibo-Addon-Suite-mists-v1.0.0-curseforge.zip','Yibo-Addon-Suite-forever-v1.0.0.zip')) { [IO.File]::WriteAllText((Join-Path $suiteDir $name), 'fixture') }
$suiteFinal = Join-Path $suiteDir 'Yibo-Addon-Suite-mists-v1.1.0.zip'
[IO.File]::WriteAllText("$suiteFinal.building", 'new')
$suiteProfile = [pscustomobject]@{Addon='Yibo-Addon-Suite';Target='Mists';Config=$config}
$suiteCount = Publish-YiboPackages $suiteDir $suiteProfile @([pscustomobject]@{Channel='Player';Final=$suiteFinal;Temporary="$suiteFinal.building"})
if ($suiteCount -ne 1 -or -not (Test-Path -LiteralPath (Join-Path $suiteDir 'Yibo-Addon-Suite-forever-v1.0.0.zip'))) { throw 'Suite target isolation failed' }
# The legacy 'CurseForge' artifact channel must keep the same archive selection.
$aliasDir = Join-Path $dir 'alias'
[void](New-Item -ItemType Directory -Path $aliasDir)
foreach ($name in @('YiboCore-mists-v1.0.0-api15.zip', 'YiboCore-forever-v1.0.0-api15.zip')) { [IO.File]::WriteAllText((Join-Path $aliasDir $name), 'fixture') }
$aliasFinal = Join-Path $aliasDir 'YiboCore-mists-v1.0.1-api15.zip'
[IO.File]::WriteAllText("$aliasFinal.building", 'new')
$aliasCount = Publish-YiboPackages $aliasDir $profile @([pscustomobject]@{Channel='CurseForge';Final=$aliasFinal;Temporary="$aliasFinal.building"})
if ($aliasCount -ne 1 -or -not (Test-Path -LiteralPath (Join-Path $aliasDir 'YiboCore-forever-v1.0.0-api15.zip'))) { throw 'CurseForge channel alias archive selection differs' }
Write-Output 'PASS: old and neutral same-target packages archived; other targets and source retained; Player and CurseForge channels archive identically.'
} finally {
    # Remove this run's fixture directory on success and failure.
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
}
