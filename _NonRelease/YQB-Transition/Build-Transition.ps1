#Requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory)][ValidateSet('Mists','Forever')][string]$Target)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $repo 'Tools/Release.Common.ps1')
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$old = 'YiboQuestBlocker'
$new = 'YiboNPCInteract'
$profile = Get-YiboReleaseProfile $repo $old $Target
$version = if ($Target -eq 'Mists') { '3.3.1-alpha.1' } else { '0.2.1-alpha.1' }
$interface = $profile.Interfaces[0]
$suffix = if ($Target -eq 'Forever') { 'ForeverDB' } else { 'DB' }
$oldStore = "$old$suffix"
$newStore = "$new$suffix"
$oldToc = @"
## Interface: $interface
## Title: |cff20e070[Yibo]|r YiboQuestBlocker Migration
## Title-zhCN: |cff20e070[Yibo]|r YiboQuestBlocker 设置迁移
## Title-zhTW: |cff20e070[Yibo]|r YiboQuestBlocker 設定遷移
## Version: $version
## SavedVariables: $oldStore
## LoadOnDemand: 1
## X-Yibo-Transition-Target: $Target
## X-Yibo-Transition-For: $new

Bridge.lua
"@
$newToc = $profile.TocText.Replace("AddOns\$old\", "AddOns\$new\").Replace(" $old", " $new")
$newToc = $newToc -replace '(?m)^## Version:[^\r\n]+', "## Version: $version"
$newToc = $newToc -replace '(?m)^## SavedVariables:[^\r\n]+', "## SavedVariables: $newStore"
$metadata = @('## LoadOnDemand: 0',"## X-Yibo-Transition-Target: $Target","## X-Yibo-Transition-Store: $newStore",'','Gate.lua','') -join [char]10
$newToc = $newToc -replace '(?m)^## LoadOnDemand: 0\s*', $metadata

$entries = @(
    [pscustomobject]@{ Relative = "$old/$old.toc"; Content = $oldToc; Source = $null }
    [pscustomobject]@{ Relative = "$old/Bridge.lua"; Content = $null; Source = Join-Path $PSScriptRoot 'Bridge.lua' }
    [pscustomobject]@{ Relative = "$new/$new.toc"; Content = $newToc; Source = $null }
    [pscustomobject]@{ Relative = "$new/Gate.lua"; Content = $null; Source = Join-Path $PSScriptRoot 'Gate.lua' }
)
foreach ($entry in Get-YiboTocEntries $profile) {
    $code = [IO.File]::ReadAllText($entry.Source)
    $code = $code.Replace("AddOns\\$old\\", "AddOns\\$new\\")
    if ($entry.Relative -eq "$Target/Target.lua") {
        $code = $code.Replace($oldStore, $newStore)
        $code = $code.Replace('version = "' + $profile.Version + '"', 'version = "' + $version + '"')
    }
    if ($entry.Relative -eq 'Common/Bootstrap.lua') {
        $code = $code.Replace('local ADDON_NAME = ...', 'local ADDON_NAME, transition = ...')
        $hook = @('        local ready, state = transition.EnsureStore()','        if not ready then return false, state end','        YQB.InitializeStore()') -join [char]10
        if (-not $code.Contains('        YQB.InitializeStore()')) { throw 'Store startup anchor missing' }
        $code = $code.Replace('        YQB.InitializeStore()', $hook)
    }
    $guard = 'if not select(2, ...).allowed then return end'
    $entries += [pscustomobject]@{ Relative = "$new/$($entry.Relative)"; Content = $guard + [char]10 + $code; Source = $null }
}
foreach ($directory in $profile.Definition.ResourceDirectories) {
    foreach ($file in Get-ChildItem (Join-Path $profile.Root $directory) -File -Filter '*.tga') {
        $entries += [pscustomobject]@{ Relative = "$new/$directory/$($file.Name)"; Content = $null; Source = $file.FullName }
    }
}
$index = @{}
foreach ($entry in $entries) {
    if ($index.ContainsKey($entry.Relative)) { throw "Duplicate entry: $($entry.Relative)" }
    $index[$entry.Relative] = $entry
}
foreach ($root in @($old, $new)) {
    $toc = $index["$root/$root.toc"].Content
    if ($toc -notmatch "(?m)^## Interface: $interface\s*$") { throw "Wrong Interface on $root" }
    foreach ($line in $toc -split '\r?\n') {
        $member = $line.Trim().Replace('\', '/')
        if ($member -and -not $member.StartsWith('#') -and -not $index.ContainsKey("$root/$member")) {
            throw "Missing TOC entry: $root/$member"
        }
    }
}
if ($newToc -notmatch '(?m)^Gate\.lua\r?\n') { throw 'Missing gated business entry' }
Test-YiboLuaEntries $entries $profile.Client.LuaVersion
$output = Join-Path $PSScriptRoot 'Candidates'
[void][IO.Directory]::CreateDirectory($output)
$file = Join-Path $output "$new-$($profile.Slug)-$version.zip"
if (Test-Path -LiteralPath $file) { throw "Candidate already exists: $file" }
$zip = [IO.Compression.ZipFile]::Open($file, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($entry in $entries) {
        if ($null -eq $entry.Content) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $entry.Source, $entry.Relative)
        } else {
            $member = $zip.CreateEntry($entry.Relative)
            $writer = [IO.StreamWriter]::new($member.Open(), [Text.UTF8Encoding]::new($false))
            try { $writer.Write($entry.Content) } finally { $writer.Dispose() }
        }
    }
} finally { $zip.Dispose() }
$archive = [IO.Compression.ZipFile]::OpenRead($file)
try {
    if ($archive.Entries.Count -ne $entries.Count -or
        @($archive.Entries | Where-Object { $_.FullName -match '\.toc$' }).Count -ne 2 -or
        @($archive.Entries | Where-Object FullName -like "$old/*").Count -ne 2) {
        throw 'Unexpected package contents'
    }
} finally { $archive.Dispose() }
Get-FileHash -LiteralPath $file -Algorithm SHA256
