[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Mists','Forever')][string]$Target,
    [ValidateSet('Install','Restore')][string]$Action = 'Install'
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$config = Import-PowerShellDataFile (Join-Path $repo 'Tools/ClientPaths.psd1')
$root = [IO.Path]::GetFullPath($(if ($Target -eq 'Forever') { $config.Forever } else { $config.Mop })).TrimEnd('\')
$running = Get-Process -Name Wow,WowClassic -ErrorAction SilentlyContinue | Where-Object Path
if ($running) { throw 'Fully exit both WoW clients before changing the AddOns directories.' }

$addons = Join-Path $root 'Interface/AddOns'
$backup = Join-Path $root '_YiboNPCInteractAlphaTest'
$oldPath = Join-Path $addons 'YiboQuestBlocker'
$newPath = Join-Path $addons 'YiboNPCInteract'
$oldSource = Join-Path $repo 'YiboQuestBlocker'
$original = Join-Path $backup 'OriginalYiboQuestBlocker'
$account = Join-Path $root 'WTF/Account'
$manifestPath = Join-Path $backup 'BackupManifest.json'

function Assert-OldLink($Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.LinkType -ne 'Junction' -or $item.Target -ne $oldSource) {
        throw "Unexpected source link: $Path"
    }
}
function Assert-Ordinary($Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item.PSIsContainer -or $item.LinkType) { throw "Not an ordinary directory: $Path" }
}
function Read-SaveFiles {
    Get-ChildItem -LiteralPath $account -Recurse -File |
        Where-Object Name -Match '^Yibo(QuestBlocker|NPCInteract|Core)\.lua(\.bak)?$'
}

foreach ($path in @($addons, $backup, $original, $oldPath, $newPath)) {
    if (-not [IO.Path]::GetFullPath($path).StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw "Outside intended client root: $path"
    }
}
Assert-Ordinary $addons
Assert-Ordinary (Split-Path -Parent $addons)

if ($Action -eq 'Restore') {
    Assert-Ordinary $backup
    Assert-OldLink $original
    Assert-Ordinary $oldPath
    Assert-Ordinary $newPath
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if ($manifest.Target -ne $Target -or $manifest.Client -ne $root) { throw 'Backup does not match the client.' }
    $afterFiles = @(Read-SaveFiles)
    foreach ($row in $manifest.Saves) {
        if ((Get-FileHash -LiteralPath $row.Backup).Hash -ne $row.SHA256) { throw "Backup hash mismatch: $($row.Relative)" }
    }
    $after = Join-Path $backup 'AfterTest'
    if (Test-Path -LiteralPath $after) { throw "Existing archive: $after" }
    [void][IO.Directory]::CreateDirectory($after)
    [IO.Directory]::Move($oldPath,(Join-Path $after 'YiboQuestBlocker'))
    [IO.Directory]::Move($newPath,(Join-Path $after 'YiboNPCInteract'))
    [IO.Directory]::Move($original,$oldPath)
    Assert-OldLink $oldPath
    foreach ($file in $afterFiles | Where-Object Name -Match '^Yibo(QuestBlocker|NPCInteract)\.lua(\.bak)?$') {
        $relative = $file.FullName.Substring($account.Length + 1)
        $archived = Join-Path $after "WTF\$relative"
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $archived))
        if ($file.Name -like 'YiboNPCInteract.*') {
            [IO.File]::Move($file.FullName,$archived)
        } else {
            Copy-Item -LiteralPath $file.FullName -Destination $archived
        }
    }
    foreach ($row in $manifest.Saves | Where-Object Relative -Match '\\YiboQuestBlocker\.lua(\.bak)?$') {
        $live = Join-Path $account $row.Relative
        if (-not (Test-Path -LiteralPath $live) -or (Get-FileHash -LiteralPath $live).Hash -ne $row.SHA256) {
            Copy-Item -LiteralPath $row.Backup -Destination $live -Force
        }
        if ((Get-FileHash -LiteralPath $live).Hash -ne $row.SHA256) { throw "Restored-save mismatch: $($row.Relative)" }
    }
    [pscustomobject]@{ Target=$Target; RestoredLink=$oldPath; Evidence=$after }
    return
}

if ((Test-Path -LiteralPath $backup) -or (Test-Path -LiteralPath $newPath)) { throw 'Test backup or new add-on already exists.' }
Assert-OldLink $oldPath
$files = @(Read-SaveFiles)
if (-not ($files.Name -contains 'YiboQuestBlocker.lua') -or ($files.Name -match '^YiboNPCInteract\.lua')) { throw 'Expected old settings and no previously migrated settings.' }
$test = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'CFAppTest/Manifest.json') -Raw | ConvertFrom-Json | Where-Object Target -eq $Target
$slug = $Target.ToLowerInvariant()
$zip = Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'Candidates') -Filter "YiboNPCInteract-$slug-*-alpha.1.zip"
$expectedHash = if ($Target -eq 'Forever') { '8115FE2E83CBB0FCAB53793DA3BD9826C3900FBA556380647EA4057D700CED76' } else { 'F88AC92429F25EC4344654C5825EE4E6AE2E7D9F6462442AFC0E5C411250D914' }
if ((Get-FileHash -LiteralPath $zip.FullName).Hash -ne $expectedHash) { throw 'Candidate ZIP does not match the approved Alpha.' }
$staged = Join-Path $backup 'Staged'
[void][IO.Directory]::CreateDirectory($staged)
Expand-Archive -LiteralPath $zip.FullName -DestinationPath $staged
$stagedOld = Join-Path $staged 'YiboQuestBlocker'
$stagedNew = Join-Path $staged 'YiboNPCInteract'
foreach ($directory in @($stagedOld,$stagedNew)) { Assert-Ordinary $directory }

$saves = foreach ($file in $files) {
    $relative = $file.FullName.Substring($account.Length + 1)
    $copy = Join-Path $backup "BeforeTest\WTF\$relative"
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $copy))
    Copy-Item -LiteralPath $file.FullName -Destination $copy
    $hash = (Get-FileHash -LiteralPath $file.FullName).Hash
    if ((Get-FileHash -LiteralPath $copy).Hash -ne $hash) { throw "Backup hash mismatch: $relative" }
    [pscustomobject]@{ Relative=$relative; Backup=$copy; SHA256=$hash }
}
[pscustomobject]@{ Target=$Target; Client=$root; OriginalLink=$original; OriginalTarget=$oldSource; AlphaFile=$test.AlphaFileId; AlphaSHA256=$expectedHash; Saves=@($saves) } |
    ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8

[IO.Directory]::Move($oldPath,$original)
try {
    [IO.Directory]::Move($stagedOld,$oldPath)
    [IO.Directory]::Move($stagedNew,$newPath)
} catch {
    if (Test-Path -LiteralPath $newPath) { [IO.Directory]::Move($newPath,$stagedNew) }
    if (Test-Path -LiteralPath $oldPath) { [IO.Directory]::Move($oldPath,$stagedOld) }
    [IO.Directory]::Move($original,$oldPath)
    throw
}
Assert-OldLink $original
Assert-Ordinary $oldPath
Assert-Ordinary $newPath
[pscustomobject]@{ Target=$Target; AlphaFile=$test.AlphaFileId; AddOns=$addons; SaveCopies=@($saves).Count; Backup=$backup }
