Set-StrictMode -Version Latest
Add-Type -AssemblyName 'System.IO.Compression.FileSystem'

function Get-YiboRelativePath {
    param([string]$Base, [string]$Path)
    $basePath = [IO.Path]::GetFullPath($Base).TrimEnd([char[]]'\/')
    $fullPath = [IO.Path]::GetFullPath($Path)
    if ($fullPath.StartsWith($basePath + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        return $fullPath.Substring($basePath.Length + 1).Replace('\', '/')
    }
    if ($fullPath.Equals($basePath, [StringComparison]::OrdinalIgnoreCase)) {
        return ''
    }
    $baseUri = [Uri]($basePath + '/')
    $targetUri = [Uri]$fullPath
    return [Uri]::UnescapeDataString($baseUri.MakeRelativeUri($targetUri).ToString()).Replace('\', '/')
}

function Resolve-YiboSourceFile {
    param([string]$Root, [string]$Relative)
    if ([IO.Path]::IsPathRooted($Relative)) { throw "Absolute source path is not allowed: $Relative" }
    $rootPath = [IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')
    $path = [IO.Path]::GetFullPath((Join-Path $rootPath $Relative))
    if (-not $path.StartsWith($rootPath + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Source path escapes addon root: $Relative"
    }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Source file is missing: $Relative" }
    $item = Get-Item -LiteralPath $path
    while ($item.FullName -ne $rootPath) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Source link is not allowed: $Relative" }
        $item = Get-Item -LiteralPath (Split-Path $item.FullName -Parent)
    }
    return $path
}

function Read-YiboRequiredValue {
    param([string]$Text, [string]$Pattern, [string]$Label)
    $matches = [regex]::Matches($Text, $Pattern, [Text.RegularExpressions.RegexOptions]::Multiline)
    if ($matches.Count -ne 1) { throw "Expected one $Label declaration; found $($matches.Count)." }
    return $matches[0].Groups[1].Value.Trim()
}

function Get-YiboReleaseProfile {
    param([string]$WorkspaceRoot, [string]$Addon, [string]$Target)
    $config = Import-PowerShellDataFile -LiteralPath (Join-Path $PSScriptRoot 'ReleaseProfiles.psd1')
    if ($config.SchemaVersion -ne 1) { throw 'Unsupported release profile schema.' }
    if (-not $config.Targets.ContainsKey($Target)) { throw "Unknown product target: $Target" }
    if (-not $config.Addons.ContainsKey($Addon)) { throw "Addon has not joined the shared packager: $Addon" }
    $addonProfile = $config.Addons[$Addon]
    if (-not $addonProfile.Targets.ContainsKey($Target)) {
        throw "No verified build profile for $Addon / $Target. Register its source TOC, Interface and client metadata first."
    }
    $targetProfile = $addonProfile.Targets[$Target]
    $targetID = @($config.Targets.Keys | Where-Object { $_ -ieq $Target })[0]
    $addonID = @($config.Addons.Keys | Where-Object { $_ -ieq $Addon })[0]
    $root = [IO.Path]::GetFullPath((Join-Path $WorkspaceRoot $addonID))
    $standardToc = if ($targetID -eq 'Retail') { "${addonID}_Mainline.toc" } else { "${addonID}_${targetID}.toc" }
    if ($targetProfile.SourceToc -cne $standardToc -and
        -not ($targetID -eq 'Mists' -and $targetProfile.SourceToc -ceq "$addonID.toc")) {
        throw "Source TOC must follow the product naming standard: $standardToc"
    }
    $tocPath = Resolve-YiboSourceFile $root $targetProfile.SourceToc
    if ($targetID -eq 'Retail') {
        if (Test-Path -LiteralPath (Join-Path $root "${addonID}_Retail.toc")) {
            throw 'Retail source must use only the measured Mainline TOC; remove the redundant Retail TOC after review.'
        }
        if ($targetProfile.ContainsKey('DevelopmentToc')) {
            throw 'Retail must use one Mainline source TOC without a DevelopmentToc alias.'
        }
    }
    if ($targetProfile.LoadToc -cne "$addonID.toc") { throw 'Independent packages must use the default addon TOC name.' }
    $tocText = [IO.File]::ReadAllText($tocPath)
    if ($targetProfile.ContainsKey('DevelopmentToc')) {
        $developmentPath = Resolve-YiboSourceFile $root $targetProfile.DevelopmentToc
        if ([IO.File]::ReadAllText($developmentPath) -cne $tocText) {
            throw 'Native development TOC must exactly match its authoritative source TOC.'
        }
    }
    $interfaceText = Read-YiboRequiredValue $tocText '^## Interface:\s*([^\r\n]+)' 'TOC Interface'
    $interfaces = @($interfaceText.Split(',') | ForEach-Object { [int]$_.Trim() } | Sort-Object -Unique)
    $expected = @($targetProfile.Interfaces | Sort-Object -Unique)
    if (($interfaces -join ',') -ne ($expected -join ',')) { throw "TOC Interface does not match profile: $Addon / $targetID" }
    $versionFile = if ($targetProfile.ContainsKey('VersionFile')) { $targetProfile.VersionFile } else { $addonProfile.VersionFile }
    $versionText = [IO.File]::ReadAllText((Resolve-YiboSourceFile $root $versionFile))
    $versionPattern = if ($targetProfile.ContainsKey('VersionPattern')) { $targetProfile.VersionPattern } else { $addonProfile.VersionPattern }
    $releaseVersion = Read-YiboRequiredValue $versionText $versionPattern 'source version'
    $sourceVersionText = [IO.File]::ReadAllText((Resolve-YiboSourceFile $root $addonProfile.VersionFile))
    $sourceVersion = Read-YiboRequiredValue $sourceVersionText $addonProfile.VersionPattern 'source archive version'
    $apiVersion = if ($addonProfile.ContainsKey('APIPattern')) {
        $apiText = if ($addonProfile.ContainsKey('APIFile')) {
            [IO.File]::ReadAllText((Resolve-YiboSourceFile $root $addonProfile.APIFile))
        } else { $versionText }
        [int](Read-YiboRequiredValue $apiText $addonProfile.APIPattern 'source API version')
    } else { $null }
    $sourceIncludesAPI = $addonProfile.ContainsKey('SourceVersionIncludesAPI') -and $addonProfile.SourceVersionIncludesAPI
    if ($addonProfile.VersionIncludesAPI -and $null -eq $apiVersion) { throw 'An API-bearing version requires an explicit public API declaration.' }
    $version = if ($addonProfile.VersionIncludesAPI -and -not $sourceIncludesAPI) { "$releaseVersion-api$apiVersion" } else { $releaseVersion }
    if ($addonProfile.VersionIncludesAPI -and -not $sourceIncludesAPI) { $sourceVersion += "-api$apiVersion" }
    if ($addonProfile.VersionIncludesAPI -and $version -notmatch ("-api" + $apiVersion + '$')) { throw 'Source version and public API suffix differ.' }
    $tocVersion = Read-YiboRequiredValue $tocText '^## Version:\s*([^\r\n]+)' 'TOC version'
    if ($tocVersion -ne $version) { throw "TOC version '$tocVersion' does not match source version '$version'." }
    if ($version -notmatch '^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)*$') { throw "Unsafe package version: $version" }
    $requiredPattern = if ($targetProfile.ContainsKey('RequiredCorePattern')) { $targetProfile.RequiredCorePattern } else { $addonProfile['RequiredCorePattern'] }
    $requiredFile = if ($targetProfile.ContainsKey('RequiredCoreFile')) { $targetProfile.RequiredCoreFile } else { $addonProfile['RequiredCoreFile'] }
    $requiredCoreAPI = if ($requiredPattern) {
        $requiredText = if ($requiredFile) { [IO.File]::ReadAllText((Resolve-YiboSourceFile $root $requiredFile)) } else { $versionText }
        [int](Read-YiboRequiredValue $requiredText $requiredPattern 'required Core API')
    } else { $null }
    return [pscustomobject]@{
        Config = $config; Addon = $addonID; Target = $targetID; Root = $root
        Definition = $addonProfile; Client = $targetProfile; Slug = $config.Targets[$targetID].Slug
        TocPath = $tocPath; TocText = $tocText; Version = $version; SourceVersion = $sourceVersion; APIVersion = $apiVersion
        RequiredCoreAPI = $requiredCoreAPI; Interfaces = $interfaces
    }
}

function Get-YiboSourceTargetLabel {
    param([object[]]$SourceTargets)
    if (-not $SourceTargets.Count) { throw 'Source package needs explicit game targets.' }
    $labels = foreach ($target in $SourceTargets) {
        $slug = [string]$target.slug
        if ($slug -notmatch '^[a-z]+(?:-[a-z]+)*$') { throw 'Invalid source target slug.' }
        $slug
    }
    return (@($labels | Sort-Object -Unique) -join '-')
}

function Get-YiboPackageNames {
    param([string]$Addon, [string]$Slug, [string]$Version, $PublicAPI, [bool]$VersionIncludesAPI, [string]$SourceHash, [object[]]$SourceTargets, [string]$SourceVersion)
    if ($Addon -notmatch '^Yibo[A-Za-z]+$' -or $Slug -notmatch '^[a-z]+(?:-[a-z]+)*$' -or
        $Version -notmatch '^\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)*$' -or $SourceHash -notmatch '^[0-9a-f]{64}$') {
        throw 'Invalid package name inputs.'
    }
    $packageVersion = $Version
    if ($null -ne $PublicAPI) {
        if ([int]$PublicAPI -lt 1) { throw 'Public API version must be positive.' }
        if ($VersionIncludesAPI) {
            if ($Version -notmatch ("-api" + [int]$PublicAPI + '$')) { throw 'Version contains a different public API suffix.' }
        } else { $packageVersion += "-api$PublicAPI" }
    } elseif ($VersionIncludesAPI -or $Version -match '-api\d+') {
        throw 'API suffix requires an explicit public API declaration.'
    }
    $sourceTargetLabel = Get-YiboSourceTargetLabel $SourceTargets
    if (-not $SourceVersion) { $SourceVersion = $Version }
    if ($SourceVersion -notmatch '^\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)*$') { throw 'Invalid source archive version.' }
    $sourcePackageVersion = $SourceVersion
    if ($null -ne $PublicAPI -and -not $VersionIncludesAPI) { $sourcePackageVersion += "-api$PublicAPI" }
    $playerName = "$Addon-$Slug-v$packageVersion.zip"
    # Player is the preferred key for the target installation package; CurseForge is a compatible alias.
    return [pscustomobject]@{
        Player = $playerName
        CurseForge = $playerName
        GitHub = "$Addon-$sourceTargetLabel-v$sourcePackageVersion-src.$($SourceHash.Substring(0, 12))-github.zip"
    }
}

function Get-YiboTocEntries {
    param($Profile)
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($line in ($Profile.TocText -split '\r?\n')) {
        $relative = $line.Trim().Replace('\', '/')
        if (-not $relative -or $relative.StartsWith('#')) { continue }
        if ($relative -match '[\[\]]' -or $relative -notmatch '\.lua$') {
            throw "Shared packager currently accepts static Lua TOC entries only: $relative"
        }
        $source = Resolve-YiboSourceFile $Profile.Root $relative
        $relative = (Get-YiboRelativePath $Profile.Root $source).Replace('\', '/')
        foreach ($id in $Profile.Config.Targets.Keys) {
            if ($id -ne $Profile.Target -and $relative.StartsWith($Profile.Config.Targets[$id].Directory + '/', [StringComparison]::OrdinalIgnoreCase)) {
                throw "TOC loads another product target: $relative"
            }
        }
        if ($relative -match '(^|/)(?:_NonRelease|Tests|Builds|dist|tmp|\.git)/') { throw "TOC loads non-release content: $relative" }
        if (-not $seen.Add($relative)) { throw "Duplicate TOC entry: $relative" }
        [pscustomobject]@{ Relative = $relative; Source = $source; Content = $null }
    }
}

function Get-YiboTransitionRoots {
    # Registered rename-transition roots (technical-name rename procedure in Docs). Each root is
    # emitted as a second top-level folder of the current target package and holds only the
    # entries listed by its source TOC. Profiles without TransitionRoots return nothing.
    param($Profile)
    if (-not $Profile.Definition.ContainsKey('TransitionRoots')) { return }
    foreach ($rootName in ($Profile.Definition.TransitionRoots.Keys | Sort-Object)) {
        $definition = $Profile.Definition.TransitionRoots[$rootName]
        if (-not $definition.Targets.ContainsKey($Profile.Target)) { continue }
        $targetDefinition = $definition.Targets[$Profile.Target]
        if ($rootName -cnotmatch '^Yibo[A-Za-z]+$' -or $rootName -ieq $Profile.Addon) { throw "Invalid transition root: $rootName" }
        if ($targetDefinition.LoadToc -cne "$rootName.toc") { throw "Transition root must load its default TOC: $rootName" }
        $tocPath = Resolve-YiboSourceFile $Profile.Root $targetDefinition.SourceToc
        $tocRelative = Get-YiboRelativePath $Profile.Root $tocPath
        $tocDirectory = [IO.Path]::GetDirectoryName($tocRelative.Replace('/', [IO.Path]::DirectorySeparatorChar))
        if (-not $tocDirectory) { throw "Transition source TOC must live in its own source directory: $rootName" }
        $tocText = [IO.File]::ReadAllText($tocPath)
        $interfaceText = Read-YiboRequiredValue $tocText '^## Interface:\s*([^\r\n]+)' 'transition TOC Interface'
        $interfaces = @($interfaceText.Split(',') | ForEach-Object { [int]$_.Trim() } | Sort-Object -Unique)
        if (($interfaces -join ',') -ne ($Profile.Interfaces -join ',')) { throw "Transition TOC Interface does not match target: $rootName / $($Profile.Target)" }
        $version = Read-YiboRequiredValue $tocText '^## Version:\s*([^\r\n]+)' 'transition TOC version'
        if ($version -ne $Profile.Version) { throw "Transition TOC version '$version' does not match package version '$($Profile.Version)': $rootName" }
        $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $entries = @([pscustomobject]@{ Relative = $targetDefinition.LoadToc; Source = $tocPath; Content = $null; ArchiveRoot = $rootName })
        if ($targetDefinition.ContainsKey('IncludeSourceToc') -and $targetDefinition.IncludeSourceToc) {
            $suffix = if ($Profile.Target -eq 'Retail') { 'Mainline' } else { $Profile.Target }
            $sourceName = [IO.Path]::GetFileName($tocPath)
            if ($sourceName -cne "${rootName}_$suffix.toc") { throw "Invalid transition TOC for retained target selection: $sourceName" }
            $entries += [pscustomobject]@{ Relative = $sourceName; Source = $tocPath; Content = $null; ArchiveRoot = $rootName }
        }
        foreach ($line in ($tocText -split '\r?\n')) {
            $relative = $line.Trim().Replace('\', '/')
            if (-not $relative -or $relative.StartsWith('#')) { continue }
            if ($relative -match '[\[\]]' -or $relative -notmatch '\.lua$' -or $relative.Contains('/')) {
                throw "Transition roots accept static top-level Lua TOC entries only: $rootName/$relative"
            }
            if (-not $seen.Add($relative)) { throw "Duplicate transition TOC entry: $rootName/$relative" }
            $source = Resolve-YiboSourceFile $Profile.Root (Join-Path $tocDirectory $relative)
            $entries += [pscustomobject]@{ Relative = $relative; Source = $source; Content = $null; ArchiveRoot = $rootName }
        }
        if ($seen.Count -eq 0) { throw "Transition TOC loads nothing: $rootName" }
        [pscustomobject]@{
            Root = $rootName; SourceToc = $tocRelative; SourceDirectory = $tocDirectory.Replace('\', '/')
            LoadToc = $targetDefinition.LoadToc; Version = $version; Interfaces = $interfaces; Entries = $entries
        }
    }
}

function Get-YiboPublicEntries {
    param([string]$Root)
    foreach ($file in (Get-ChildItem -LiteralPath $Root -Recurse -File | Sort-Object FullName)) {
        $relative = (Get-YiboRelativePath $Root $file.FullName).Replace('\', '/')
        if ($relative -match '(^|/)(?:_NonRelease|\.git|\.svn|\.hg|Builds|dist|tmp|__pycache__|\.pytest_cache)/' -or
            $file.Name -in @('AGENTS.md', '_audit_worklist.tsv') -or $file.Extension -in @('.pyc', '.pyo') -or $file.Name -match '\.building(?:-|$)') { continue }
        [pscustomobject]@{ Relative = $relative; Source = (Resolve-YiboSourceFile $Root $relative); Content = $null }
    }
}

function Get-YiboSourceDigest {
    param([object[]]$Entries)
    $lines = foreach ($entry in ($Entries | Sort-Object Relative)) {
        "{0}  {1}" -f (Get-FileHash -LiteralPath $entry.Source -Algorithm SHA256).Hash.ToLowerInvariant(), $entry.Relative
    }
    $bytes = [Text.Encoding]::UTF8.GetBytes(($lines -join "`n"))
    $sha = [Security.Cryptography.SHA256]::Create()
    $hash = $sha.ComputeHash($bytes)
    return ([BitConverter]::ToString($hash).Replace('-', '')).ToLowerInvariant()
}

function Get-YiboLegacyIndexedVersion {
    param([string]$Root, $Definition, [string]$Target)
    if ($Target -notin $Definition.SupportedTargets) { return $null }
    if ($Definition.SourceTocs.Count -ne $Definition.TocTargets.Count -or
        $Definition.SourceTocs.Count -ne $Definition.Interfaces.Count -or
        (@($Definition.TocTargets | Sort-Object -Unique) -join ',') -ne (@($Definition.SupportedTargets | Sort-Object -Unique) -join ',')) {
        throw 'Legacy version index requires an exact declared target/TOC mapping.'
    }
    $versions = @()
    for ($index = 0; $index -lt $Definition.SourceTocs.Count; $index++) {
        $source = Resolve-YiboSourceFile $Root $Definition.SourceTocs[$index]
        $text = [IO.File]::ReadAllText($source)
        if ($Definition.HintToc -and $Definition.SourceTocs[$index] -eq $Definition.HintToc) {
            $hintInterfaces = (Read-YiboRequiredValue $text '^## Interface:\s*([^\r\n]+)' 'indexed hint Interface').Split(',') | ForEach-Object { [int]$_.Trim() }
            if ((@($hintInterfaces | Sort-Object -Unique) -join ',') -ne (@($Definition.HintInterfaces | Sort-Object -Unique) -join ',')) { throw 'Indexed hint Interface differs from the declared targets.' }
            $versions += (Read-YiboRequiredValue $text '^## Version:\s*([^\r\n]+)' 'indexed hint version').TrimStart('v', 'V')
            continue
        }
        $interface = [int](Read-YiboRequiredValue $text '^## Interface:\s*(\d+)\s*$' 'indexed legacy Interface')
        if ($interface -ne $Definition.Interfaces[$index]) { throw 'Legacy version index Interface differs from its declared bundle mapping.' }
        $versions += (Read-YiboRequiredValue $text '^## Version:\s*([^\r\n]+)' 'indexed legacy version').TrimStart('v', 'V')
    }
    $unique = @($versions | Select-Object -Unique)
    if ($unique.Count -ne 1) { throw 'Legacy version index TOC versions differ.' }
    # This is the bundle's declared source version, not current-client runtime compatibility.
    return $unique[0]
}

function Get-YiboPackagedAddonVersions {
    param([string]$WorkspaceRoot, $Profile)
    $versions = [ordered]@{}
    $transitionOnly = @{}
    foreach ($addon in $Profile.Config.Addons.Values) {
        if (-not $addon.ContainsKey('TransitionRoots')) { continue }
        foreach ($root in $addon.TransitionRoots.Keys) {
            if ($addon.TransitionRoots[$root].Targets.ContainsKey($Profile.Target)) { $transitionOnly[$root] = $true }
        }
    }
    foreach ($directory in (Get-ChildItem -LiteralPath $WorkspaceRoot -Directory -Filter 'Yibo*' | Sort-Object Name)) {
        if ($directory.Name -eq 'YiboCore' -or $transitionOnly.ContainsKey($directory.Name)) { continue }
        if ($Profile.Config.ContainsKey('LegacyBundles') -and $Profile.Config.LegacyBundles.ContainsKey($directory.Name)) {
            $version = Get-YiboLegacyIndexedVersion $directory.FullName $Profile.Config.LegacyBundles[$directory.Name] $Profile.Target
            if ($null -ne $version) { $versions[$directory.Name] = $version }
            continue
        }
        $toc = $null
        if ($Profile.Config.Addons.ContainsKey($directory.Name) -and $Profile.Config.Addons[$directory.Name].Targets.ContainsKey($Profile.Target)) {
            $toc = Join-Path $directory.FullName $Profile.Config.Addons[$directory.Name].Targets[$Profile.Target].SourceToc
        } else {
            $toc = Join-Path $directory.FullName ($directory.Name + '_' + $Profile.Target + '.toc')
            if (-not (Test-Path -LiteralPath $toc -PathType Leaf) -and $Profile.Target -eq 'Mists') { $toc = Join-Path $directory.FullName ($directory.Name + '.toc') }
        }
        if (-not $toc -or -not (Test-Path -LiteralPath $toc -PathType Leaf)) { continue }
        $text = [IO.File]::ReadAllText($toc)
        if ($Profile.Target -eq 'Mists' -and $text -notmatch '(?m)^## Interface:\s*5\d{4}(?:\s|,|$)') { continue }
        if ($Profile.Target -ne 'Mists') {
            $interfaceText = Read-YiboRequiredValue $text '^## Interface:\s*([^\r\n]+)' 'indexed addon interface'
            $interfaces = @($interfaceText.Split(',') | ForEach-Object { [int]$_.Trim() })
            if (-not @($interfaces | Where-Object { $_ -in $Profile.Interfaces }).Count) { continue }
        }
        $versions[$directory.Name] = (Read-YiboRequiredValue $text '^## Version:\s*([^\r\n]+)' 'indexed addon version').TrimStart('v', 'V')
    }
    return $versions
}

function Test-YiboLuaEntries {
    param([object[]]$Entries, [string]$LuaVersion)
    $compiler = Get-Command 'luac' -ErrorAction SilentlyContinue
    if (-not $compiler) { throw "Lua $LuaVersion compiler is required for package validation." }
    $version = (& $compiler.Source -v 2>&1 | Out-String)
    if ($version -notmatch ('Lua ' + [regex]::Escape($LuaVersion) + '(?:\.|\s)')) { throw "Expected Lua $LuaVersion, found: $version" }
    foreach ($entry in $Entries) {
        if (-not $entry.Relative.EndsWith('.lua', [StringComparison]::OrdinalIgnoreCase)) { continue }
        if ($null -ne $entry.Content) {
            # Piping into a native process depends on the host's $OutputEncoding
            # and can prepend bytes luac rejects; compile a BOM-less temp file.
            $temporary = [IO.Path]::Combine([IO.Path]::GetTempPath(), [IO.Path]::GetRandomFileName() + '.lua')
            try {
                [IO.File]::WriteAllText($temporary, [string]$entry.Content, (New-Object Text.UTF8Encoding($false)))
                $diagnostic = (& $compiler.Source -p $temporary 2>&1 | Out-String)
            } finally { Remove-Item -LiteralPath $temporary -Force -ErrorAction SilentlyContinue }
        }
        else { $diagnostic = (& $compiler.Source -p $entry.Source 2>&1 | Out-String) }
        if ($LASTEXITCODE -ne 0) { throw "Lua syntax failed for $($entry.Relative): $diagnostic" }
    }
}

function New-YiboPackage {
    param([string]$Path, [string]$Addon, [object[]]$Entries)
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $stream = [IO.File]::Open($Path, [IO.FileMode]::CreateNew)
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create, $false)
        try {
            foreach ($entry in $Entries) {
                # Entries default to the addon root; registered transition entries carry their own root.
                $root = $Addon
                $explicitRoot = $entry.PSObject.Properties['ArchiveRoot']
                if ($explicitRoot -and $explicitRoot.Value) {
                    $root = [string]$explicitRoot.Value
                    if ($root -cnotmatch '^Yibo[A-Za-z]+$') { throw "Invalid archive root: $root" }
                }
                $relative = [string]$entry.Relative
                if (-not $relative -or [IO.Path]::IsPathRooted($relative) -or $relative.StartsWith('/') -or
                    $relative.Replace('\', '/') -match '(^|/)\.\.?(/|$)') { throw "Archive entry escapes its root: $root/$relative" }
                $name = "$root/$relative"
                if (-not $names.Add($name)) { throw "Duplicate archive entry: $name" }
                if ($null -eq $entry.Content) {
                    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $entry.Source, $name, [IO.Compression.CompressionLevel]::Optimal)
                } else {
                    $zipEntry = $zip.CreateEntry($name, [IO.Compression.CompressionLevel]::Optimal)
                    $writer = [IO.StreamWriter]::new($zipEntry.Open(), [Text.UTF8Encoding]::new($false))
                    try { $writer.Write($entry.Content) } finally { $writer.Dispose() }
                }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    $readZip = [IO.Compression.ZipFile]::OpenRead($Path)
    try {
        if ($readZip.Entries.Count -ne $Entries.Count) { throw "Archive file count mismatch: $Path" }
        foreach ($entry in $readZip.Entries) {
            if (-not $names.Contains($entry.FullName)) { throw "Unexpected archive entry: $($entry.FullName)" }
        }
    } finally { $readZip.Dispose() }
}

function Publish-YiboPackages {
    param([string]$OutputRoot, $Profile, [object[]]$Artifacts)
    $outputPath = [IO.Path]::GetFullPath($OutputRoot).TrimEnd([char[]]'\/')
    $archiveRoot = [IO.Path]::GetFullPath((Join-Path (Join-Path $outputPath 'Archive') $Profile.Addon))
    if (-not $archiveRoot.StartsWith($outputPath + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid archive root.' }
    $oldFiles = [Collections.Generic.List[object]]::new()
    foreach ($file in (Get-ChildItem -LiteralPath $outputPath -File -Filter ($Profile.Addon + '-*.zip'))) {
        $selected = $false
        foreach ($artifact in $Artifacts) {
            if ($artifact.Channel -eq 'GitHub' -and $file.Name.EndsWith('-github.zip')) { $selected = $true }
            if ($artifact.Channel -in @('Player', 'CurseForge') -and -not $file.Name.EndsWith('-github.zip', [StringComparison]::OrdinalIgnoreCase)) {
                $fileTarget = $null
                foreach ($id in $Profile.Config.Targets.Keys) {
                    $slug = $Profile.Config.Targets[$id].Slug
                    $prefix = $Profile.Addon + '-' + $slug + '-v'
                    $modernPattern = '^' + [regex]::Escape($prefix) + '\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)*\.zip$'
                    if ($file.Name -match $modernPattern -or
                        $file.Name.EndsWith('-' + $slug + '-curseforge.zip', [StringComparison]::OrdinalIgnoreCase)) { $fileTarget = $id; break }
                }
                if ($file.Name -match ('^' + [regex]::Escape($Profile.Addon) + '-universal-v\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)*\.zip$') -or
                    $file.Name.EndsWith('-universal-curseforge.zip', [StringComparison]::OrdinalIgnoreCase)) { $fileTarget = 'Universal' }
                $legacyPattern = '^' + [regex]::Escape($Profile.Addon) + '-v\d+\.\d+(?:\.\d+)?(?:-(?:test|alpha|beta|rc)(?:[.-][0-9A-Za-z]+)*)?(?:-api\d+)?-curseforge\.zip$'
                if ($null -eq $fileTarget -and $file.Name -match $legacyPattern) {
                    $fileTarget = if ($Profile.Config.ContainsKey('LegacyBundles') -and $Profile.Config.LegacyBundles.ContainsKey($Profile.Addon)) { 'Universal' } else { 'Mists' }
                }
                if ($fileTarget -eq $Profile.Target) { $selected = $true }
            }
        }
        if ($selected) {
            $destination = Join-Path $archiveRoot $file.Name
            if (Test-Path -LiteralPath $destination) { throw "Archive package already exists: $destination" }
            $oldFiles.Add([pscustomobject]@{ Source = $file.FullName; Destination = $destination })
        }
    }
    foreach ($artifact in $Artifacts) {
        foreach ($path in @($artifact.Final, $artifact.Temporary)) {
            if ((Split-Path ([IO.Path]::GetFullPath($path)) -Parent) -ine $outputPath) { throw "Artifact path is outside OutputRoot: $path" }
        }
        if (Test-Path -LiteralPath $artifact.Final) { throw "Package already exists: $($artifact.Final)" }
        if (-not (Test-Path -LiteralPath $artifact.Temporary -PathType Leaf)) { throw "Completed package is missing: $($artifact.Temporary)" }
    }
    $moved = [Collections.Generic.List[object]]::new()
    $published = [Collections.Generic.List[object]]::new()
    try {
        if ($oldFiles.Count) { [void](New-Item -ItemType Directory -Path $archiveRoot -Force) }
        foreach ($move in $oldFiles) { Move-Item -LiteralPath $move.Source -Destination $move.Destination; $moved.Add($move) }
        foreach ($artifact in $Artifacts) { Move-Item -LiteralPath $artifact.Temporary -Destination $artifact.Final; $published.Add($artifact) }
    } catch {
        $failure = $_
        $rollbackErrors = [Collections.Generic.List[string]]::new()
        for ($i = $published.Count - 1; $i -ge 0; $i--) {
            try { Move-Item -LiteralPath $published[$i].Final -Destination $published[$i].Temporary }
            catch { $rollbackErrors.Add("$($published[$i].Final): $($_.Exception.Message)") }
        }
        for ($i = $moved.Count - 1; $i -ge 0; $i--) {
            try { Move-Item -LiteralPath $moved[$i].Destination -Destination $moved[$i].Source }
            catch { $rollbackErrors.Add("$($moved[$i].Destination): $($_.Exception.Message)") }
        }
        if ($rollbackErrors.Count) { throw "Publication failed: $failure. Rollback incomplete: $($rollbackErrors -join '; ')" }
        throw $failure
    }
    return $moved.Count
}
