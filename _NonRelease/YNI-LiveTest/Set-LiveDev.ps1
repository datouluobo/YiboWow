[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Mists','Forever')][string]$Target,
    [ValidateSet('Install','Restore','Status')][string]$Action = 'Install'
)
# Live client test for the YiboNPCInteract rename (source junctions, not packages).
# Install: back up the old source junction and Yibo saves, then link
#   AddOns\YiboQuestBlocker -> repo YiboNPCInteract\Transition (migration bridge only)
#   AddOns\YiboNPCInteract  -> repo YiboNPCInteract
# Restore: put the original YiboQuestBlocker junction back, archive the new
#   save, restore old saves only if their hash changed. Never deletes saves.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$config = Import-PowerShellDataFile (Join-Path $repo 'Tools/ClientPaths.psd1')
$root = [IO.Path]::GetFullPath($(if ($Target -eq 'Forever') { $config.Forever } else { $config.Mop })).TrimEnd('\')
$addons = Join-Path $root 'Interface\AddOns'
$account = Join-Path $root 'WTF\Account'
$backup = Join-Path $root '_YiboNPCInteractDevTest'
$manifestPath = Join-Path $backup 'BackupManifest.json'
$oldPath = Join-Path $addons 'YiboQuestBlocker'
$newPath = Join-Path $addons 'YiboNPCInteract'
$original = Join-Path $backup 'OriginalYiboQuestBlocker'
$oldSource = Join-Path $repo 'YiboQuestBlocker'
$bridgeSource = Join-Path $repo 'YiboNPCInteract\Transition'
$newSource = Join-Path $repo 'YiboNPCInteract'

function Get-LinkTarget($Path) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if (-not $item) { return $null }
    if ($item.LinkType -ne 'Junction') { return '<not-a-junction>' }
    return [IO.Path]::GetFullPath([string]$item.Target).TrimEnd('\')
}
function Read-SaveFiles {
    Get-ChildItem -LiteralPath $account -Recurse -File |
        Where-Object Name -Match '^Yibo(QuestBlocker|NPCInteract|Core)\.lua(\.bak)?$'
}

if ($Action -eq 'Status') {
    [pscustomobject]@{
        Target = $Target
        YiboQuestBlocker = Get-LinkTarget $oldPath
        YiboNPCInteract = Get-LinkTarget $newPath
        Backup = (Test-Path -LiteralPath $manifestPath)
        Saves = @(Read-SaveFiles | ForEach-Object { $_.FullName.Substring($account.Length + 1) })
    }
    return
}

$running = Get-Process -Name Wow,WowClassic,WowT,WowB -ErrorAction SilentlyContinue | Where-Object Path
if ($running) { throw 'Fully exit every WoW client before changing AddOns links.' }
if (-not (Test-Path -LiteralPath $addons -PathType Container)) { throw "AddOns not found: $addons" }

if ($Action -eq 'Install') {
    if (Test-Path -LiteralPath $backup) { throw "Dev test backup already exists, run Restore first: $backup" }
    if ((Get-LinkTarget $oldPath) -ine $oldSource.TrimEnd('\')) { throw "Expected $oldPath to be a junction to $oldSource" }
    if (Test-Path -LiteralPath $newPath) { throw "Already present: $newPath" }
    foreach ($file in @((Join-Path $bridgeSource "YiboQuestBlocker_$Target.toc"), (Join-Path $bridgeSource 'Bridge.lua'),
        (Join-Path $newSource "YiboNPCInteract_$Target.toc"))) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing source file: $file" }
    }
    $files = @(Read-SaveFiles)
    if ($files.Name -match '^YiboNPCInteract\.lua$') { throw 'A YiboNPCInteract save already exists; first-import test would be skipped.' }
    [void][IO.Directory]::CreateDirectory($backup)
    $saves = foreach ($file in $files) {
        $relative = $file.FullName.Substring($account.Length + 1)
        $copy = Join-Path $backup "BeforeTest\WTF\$relative"
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $copy))
        Copy-Item -LiteralPath $file.FullName -Destination $copy
        $hash = (Get-FileHash -LiteralPath $file.FullName).Hash
        if ((Get-FileHash -LiteralPath $copy).Hash -ne $hash) { throw "Backup hash mismatch: $relative" }
        [pscustomobject]@{ Relative = $relative; Backup = $copy; SHA256 = $hash }
    }
    [pscustomobject]@{ Target = $Target; Client = $root; OriginalTarget = $oldSource; InstalledAt = (Get-Date).ToString('s'); Saves = @($saves) } |
        ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8
    [IO.Directory]::Move($oldPath, $original)
    try {
        New-Item -ItemType Junction -Path $oldPath -Target $bridgeSource | Out-Null
        New-Item -ItemType Junction -Path $newPath -Target $newSource | Out-Null
    } catch {
        if (Test-Path -LiteralPath $newPath) { (Get-Item -LiteralPath $newPath -Force).Delete() }
        if (Test-Path -LiteralPath $oldPath) { (Get-Item -LiteralPath $oldPath -Force).Delete() }
        [IO.Directory]::Move($original, $oldPath)
        throw
    }
    [pscustomobject]@{ Target = $Target; YiboQuestBlocker = Get-LinkTarget $oldPath; YiboNPCInteract = Get-LinkTarget $newPath
        OriginalSaved = Get-LinkTarget $original; SaveCopies = @($saves).Count; Backup = $backup }
    return
}

# Restore
if (-not (Test-Path -LiteralPath $manifestPath)) { throw "No dev test backup: $backup" }
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
if ($manifest.Target -ne $Target -or $manifest.Client -ne $root) { throw 'Backup does not match this client.' }
if ((Get-LinkTarget $original) -ine $oldSource.TrimEnd('\')) { throw "Original junction missing: $original" }
if ((Get-LinkTarget $oldPath) -ine $bridgeSource.TrimEnd('\')) { throw "Unexpected $oldPath; not the dev bridge junction." }
if ((Get-LinkTarget $newPath) -ine $newSource.TrimEnd('\')) { throw "Unexpected $newPath; not the dev junction." }
$after = Join-Path $root ('_YiboNPCInteractDevTest-' + (Get-Date).ToString('yyyyMMdd-HHmmss'))
[void][IO.Directory]::CreateDirectory($after)
# Removing a junction removes only the link, never the repository source.
(Get-Item -LiteralPath $oldPath -Force).Delete()
(Get-Item -LiteralPath $newPath -Force).Delete()
[IO.Directory]::Move($original, $oldPath)
foreach ($file in @(Read-SaveFiles | Where-Object Name -Match '^YiboNPCInteract\.lua(\.bak)?$')) {
    $relative = $file.FullName.Substring($account.Length + 1)
    $archived = Join-Path $after "WTF\$relative"
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $archived))
    [IO.File]::Move($file.FullName, $archived)
}
foreach ($row in $manifest.Saves | Where-Object Relative -Match '\\YiboQuestBlocker\.lua(\.bak)?$') {
    $live = Join-Path $account $row.Relative
    if (-not (Test-Path -LiteralPath $live) -or (Get-FileHash -LiteralPath $live).Hash -ne $row.SHA256) {
        Copy-Item -LiteralPath $row.Backup -Destination $live -Force
    }
    if ((Get-FileHash -LiteralPath $live).Hash -ne $row.SHA256) { throw "Restored-save mismatch: $($row.Relative)" }
}
[IO.File]::Move($manifestPath, (Join-Path $after 'BackupManifest.json'))
Move-Item -LiteralPath (Join-Path $backup 'BeforeTest') -Destination (Join-Path $after 'BeforeTest')
# The emptied backup root is removed so the next Install can start fresh.
if (-not (Get-ChildItem -LiteralPath $backup -Force)) { Remove-Item -LiteralPath $backup }
[pscustomobject]@{ Target = $Target; YiboQuestBlocker = Get-LinkTarget $oldPath; Evidence = $after }
