<#
.SYNOPSIS
  Link every runnable Yibo addon into the local game clients, from one of the two worktrees.

.DESCRIPTION
  Two worktrees, two branches (see Tools/ClientPaths.psd1):
    Main   E:\Development\YiboWow         branch main         default source for every addon
    YiboUI E:\Development\YiboWow-YiboUI  branch codex/yiboui YiboUI development

  -Profile Main   (default) every addon links to the Main worktree. Addons that only exist in
                  the YiboUI worktree (YiboUI itself) still link there.
  -Profile YiboUI the addons in ClientPaths.YiboUIAddons (YiboUI + YiboCore) link to the YiboUI
                  worktree, everything else stays on Main. Switch back with -Profile Main.

  Which clients get an addon follows its target manifests: _Mists.toc -> MoP, _Forever.toc ->
  Forever, _Mainline.toc -> Retail; addons without target manifests use their ## Interface list.
  Existing junctions that point into either worktree (or an old YiboWow-* worktree) are re-pointed.
  Real folders and junctions pointing anywhere else are never touched: the run stops before any
  change. Yibo junctions in a client that the plan does not cover are reported as 'Unmanaged'.

.EXAMPLE
  powershell -File Tools/Link-ClientAddons.ps1 -WhatIf
  powershell -File Tools/Link-ClientAddons.ps1 -Profile YiboUI
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Main', 'YiboUI')]
    [string]$Profile = 'Main',
    [ValidateSet('MoP', 'Forever', 'Retail')]
    [string[]]$Client = @('MoP', 'Forever', 'Retail'),
    [string]$ConfigPath,
    # Rename-migration bridges: linking them would trigger migrations, keep them out by default.
    [string[]]$Exclude = @('YiboBeastPaths', 'YiboQuestBlocker')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# Windows PowerShell 5.1 leaves $PSScriptRoot empty inside param defaults; resolve here.
$scriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not $ConfigPath) { $ConfigPath = Join-Path $scriptRoot 'ClientPaths.psd1' }
$config = Import-PowerShellDataFile -LiteralPath $ConfigPath

function Normalize([string]$path) { [IO.Path]::GetFullPath($path).TrimEnd('\') }

$mainRoot = Normalize $config.Worktrees.Main
$uiRoot = Normalize $config.Worktrees.YiboUI
$uiAddons = @($config.YiboUIAddons)
$devParent = Split-Path -Parent $mainRoot
$clients = @{
    MoP = @{ Path = $config.Mop; Suffix = 'Mists'; Match = { param($i) $i -ge 50000 -and $i -lt 60000 } }
    Forever = @{ Path = $config.Forever; Suffix = 'Forever'; Match = { param($i) $i -ge 16000 -and $i -lt 17000 } }
    Retail = @{ Path = $config.Retail; Suffix = 'Mainline'; Match = { param($i) $i -ge 100000 } }
}

# A junction target we are allowed to re-point: inside either worktree or an old YiboWow* worktree.
function Test-ManagedTarget([string]$target) {
    $t = Normalize $target
    foreach ($root in @($mainRoot, $uiRoot)) { if ($t -like "$root\*") { return $true } }
    $leaf = Split-Path -Leaf (Split-Path -Parent $t)
    return ((Split-Path -Parent (Split-Path -Parent $t)) -ieq $devParent) -and ($leaf -like 'YiboWow*')
}

function Get-Addons([string]$root) {
    if (-not (Test-Path -LiteralPath $root)) { return @() }
    @(Get-ChildItem -LiteralPath $root -Directory -Filter 'Yibo*' |
        Where-Object { (Test-Path -LiteralPath (Join-Path $_.FullName ($_.Name + '.toc')) -PathType Leaf) -and
            ($Exclude -notcontains $_.Name) })
}

function Test-AppliesTo($addonDir, $clientInfo) {
    $name = $addonDir.Name
    $targetTocs = @(Get-ChildItem -LiteralPath $addonDir.FullName -File -Filter "$($name)_*.toc")
    if ($targetTocs.Count -gt 0) {
        return [bool](Test-Path -LiteralPath (Join-Path $addonDir.FullName "$($name)_$($clientInfo.Suffix).toc"))
    }
    $line = Select-String -LiteralPath (Join-Path $addonDir.FullName "$name.toc") -Pattern '^##\s*Interface:\s*(.+)$' |
        Select-Object -First 1
    if (-not $line) { return $false }
    foreach ($v in ($line.Matches[0].Groups[1].Value -split ',')) {
        $n = 0
        if ([int]::TryParse($v.Trim(), [ref]$n) -and (& $clientInfo.Match $n)) { return $true }
    }
    return $false
}

# Source for each addon name under the chosen profile.
$sources = @{}
foreach ($a in (Get-Addons $mainRoot)) { $sources[$a.Name] = $a }
foreach ($a in (Get-Addons $uiRoot)) {
    if (-not $sources.ContainsKey($a.Name) -or ($Profile -eq 'YiboUI' -and $uiAddons -contains $a.Name)) {
        $sources[$a.Name] = $a
    }
}
if ($sources.Count -eq 0) { throw "No runnable addons found in $mainRoot / $uiRoot" }

# Check every destination before making changes.
$plan = @()
foreach ($clientName in $Client) {
    $info = $clients[$clientName]
    if (-not $info.Path) { throw "ClientPaths.psd1 has no path for $clientName" }
    $clientRoot = Normalize $info.Path
    $hasClient = (Test-Path -LiteralPath (Join-Path $clientRoot 'Wow.exe') -PathType Leaf) -or
        (Test-Path -LiteralPath (Join-Path $clientRoot 'WowClassic.exe') -PathType Leaf)
    if (-not $hasClient) { throw "Client Wow.exe / WowClassic.exe not found: $clientRoot" }
    $addonsRoot = Join-Path $clientRoot 'Interface\AddOns'
    $existing = @{}
    if (Test-Path -LiteralPath $addonsRoot) {
        foreach ($item in Get-ChildItem -LiteralPath $addonsRoot -Force) { $existing[$item.Name] = $item }
    }
    $planned = @{}
    foreach ($name in ($sources.Keys | Sort-Object)) {
        $addon = $sources[$name]
        if (-not (Test-AppliesTo $addon $info)) { continue }
        $planned[$name] = $true
        $destination = Join-Path $addonsRoot $name
        $source = Normalize $addon.FullName
        $present = $existing[$name]
        $state = 'Create'
        if ($present) {
            if ($present.LinkType -ne 'Junction') { throw "Destination is a real folder, not a junction: $destination" }
            $target = [string]@($present.Target)[0]
            if ((Normalize $target) -ieq $source) { $state = 'Verified' }
            elseif (Test-ManagedTarget $target) { $state = 'Repoint' }
            else { throw "Junction points outside the Yibo worktrees, not touching it: $destination -> $target" }
        }
        $plan += [pscustomobject]@{
            Client = $clientName; Addon = $name; State = $state
            Worktree = $(if ($source -like "$uiRoot\*") { 'YiboUI' } else { 'Main' })
            Destination = $destination; Source = $source
        }
    }
    foreach ($item in $existing.Values) {
        if ($item.Name -like 'Yibo*' -and -not $planned[$item.Name] -and $item.LinkType -eq 'Junction') {
            $plan += [pscustomobject]@{
                Client = $clientName; Addon = $item.Name; State = 'Unmanaged'; Worktree = ''
                Destination = $item.FullName; Source = [string]@($item.Target)[0]
            }
        }
    }
}

foreach ($entry in $plan) {
    if ($entry.State -notin @('Create', 'Repoint')) { continue }
    if (-not $PSCmdlet.ShouldProcess($entry.Destination, "Junction -> $($entry.Source)")) { continue }
    $parent = Split-Path -Parent $entry.Destination
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    # Deleting a junction removes only the link, never the linked source folder.
    if ($entry.State -eq 'Repoint') { (Get-Item -LiteralPath $entry.Destination -Force).Delete() }
    New-Item -ItemType Junction -Path $entry.Destination -Target $entry.Source | Out-Null
    $entry.State = $(if ($entry.State -eq 'Repoint') { 'Repointed' } else { 'Created' })
}
$plan | Sort-Object Client, Addon | Format-Table Client, Addon, State, Worktree, Source -AutoSize
