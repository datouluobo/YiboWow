# Scope the repository linker to this probe, never the regular addon profile.
[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference = 'Stop'
$root = (Get-Item $PSScriptRoot).Parent.Parent.FullName
$config = Import-PowerShellDataFile (Join-Path $root 'Tools/ClientPaths.psd1')
$name = Split-Path $PSScriptRoot -Leaf
if ($root -ne $config.Worktrees.Main) { throw 'Run in the Main workspace only.' }
foreach ($client in $config.Forever, $config.Mop) {
    $addons = Join-Path $client 'Interface/AddOns'
    foreach ($item in Get-ChildItem -LiteralPath $addons -Force) {
        if ($item.Name -eq 'YiboReleaseNotesTest') { throw "Conflicting test addon: $item" }
        if ($item.Name -eq $name -and ($item.LinkType -ne 'Junction' -or $item.LinkTarget -ne $PSScriptRoot)) {
            throw "Conflicting destination: $item"
        }
    }
}
$source = Split-Path $PSScriptRoot -Parent
$exclude = @(foreach ($dir in Get-ChildItem -LiteralPath $source -Directory -Filter 'Yibo*') {
    if ($dir.Name -ne $name) { $dir.Name }
})
# The alternate root contains no addon directories.
$path = Join-Path ([IO.Path]::GetTempPath()) ("YiboNotes-$([guid]::NewGuid()).psd1")
try {
    function Quote($value) { "'" + $value.Replace("'", "''") + "'" }
    $settings = @"
@{
    MoP = $(Quote $config.Mop); Forever = $(Quote $config.Forever); Retail = $(Quote $config.Retail)
    Worktrees = @{ Main = $(Quote $source); YiboUI = $(Quote $path) }; YiboUIAddons = @()
}
"@
    [IO.File]::WriteAllText($path, $settings)
    & (Join-Path $root 'Tools/Link-ClientAddons.ps1') -ConfigPath $path -Profile Main `
        -Client Forever,MoP -Exclude $exclude -WhatIf:$WhatIfPreference
} finally {
    if (Test-Path $path) { Remove-Item -LiteralPath $path -WhatIf:$false }
}
