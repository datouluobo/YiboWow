#Requires -Version 7.2
# Player-facing release notes for distribution channels (CurseForge, Wago).
# Reads <Addon>/ReleaseNotes.yaml through Tools/ReleaseNotes.py, never the
# developer CHANGELOG.md.  Output is one Markdown document: English first,
# then Simplified Chinese, covering only the given target and version.
# A record without entries yields the standard "internal improvements" line.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$AddonRoot,
    [Parameter(Mandatory)][ValidateSet('Mists','Forever','Retail')][string]$Target,
    [Parameter(Mandatory)][string]$Version
)
$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^\d+(\.\d+)*(-[A-Za-z0-9.]+)?$') { throw "Unsupported version: $Version" }
$addonPath = (Resolve-Path -LiteralPath $AddonRoot).Path
$addon = Split-Path -Leaf $addonPath
$workspace = Split-Path -Parent $addonPath
$tool = Join-Path $PSScriptRoot 'ReleaseNotes.py'
$python = (Get-Command python -ErrorAction SilentlyContinue) ?? (Get-Command python3 -ErrorAction Stop)

$sections = foreach ($lang in 'en', 'zh') {
    # Write through a UTF-8 file: console capture would use the OEM code page.
    $tmp = [IO.Path]::GetTempFileName()
    try {
        $out = & $python.Source $tool --root $workspace markdown --addon $addon --target $Target --from none --to $Version --lang $lang --out $tmp
        if ($LASTEXITCODE -ne 0) { throw "ReleaseNotes.py markdown failed for $addon $Target $Version ($lang): $out" }
        $text = [IO.File]::ReadAllText($tmp, [Text.UTF8Encoding]::new($false)) -replace "`r`n", "`n"
    } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
    # Keep only the block for this exact version.
    $blocks = [regex]::Matches($text, '(?ms)^## (?<ver>[^\s(]+)[^\n]*\n.*?(?=^## |\z)')
    $block = @($blocks | Where-Object { $_.Groups['ver'].Value -ceq $Version })
    if ($block.Count -ne 1) { throw "ReleaseNotes.yaml has no single $Target $Version record for $addon." }
    $block[0].Value.Trim()
}
"$($sections[0])`n`n---`n`n$($sections[1])`n"
