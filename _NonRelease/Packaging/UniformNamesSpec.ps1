#Requires -Version 7.2
# Naming spec for every registered addon x target (Tools/ReleaseProfiles.psd1).
# Expected names are computed from each plan and the registry, not hard-coded.
$ErrorActionPreference='Stop'
$workspacePath=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
. (Join-Path $workspacePath 'Tools/Release.Common.ps1')
$config=Import-PowerShellDataFile (Join-Path $workspacePath 'Tools/ReleaseProfiles.psd1')
$builder=Join-Path $workspacePath 'Tools/Build-ReleasePackages.ps1'
$script:checks=0
function Assert-True($Condition,[string]$Message) { $script:checks++; if(-not $Condition) {throw $Message} }
function Assert-Throws([scriptblock]$Action,[string]$Message) {
    $threw=$false;try { & $Action | Out-Null } catch {$threw=$true};Assert-True $threw $Message
}
$plans=@()
$pairs=0
foreach($addon in ($config.Addons.Keys | Sort-Object)) {
    $definition=$config.Addons[$addon]
    $sourceLabel=(@($definition.Targets.Keys | ForEach-Object { $config.Targets[$_].Slug } | Sort-Object -Unique) -join '-')
    foreach($target in ($definition.Targets.Keys | Sort-Object)) {
        $pairs++
        $slug=$config.Targets[$target].Slug
        $plan=& $builder -Addon $addon -Target $target -ValidateOnly
        $playerPlan=& $builder -Addon $addon -Target $target -Channel Player -ValidateOnly
        $githubPlan=& $builder -Addon $addon -Target $target -Channel GitHub -ValidateOnly
        Assert-True ($null -eq $plan.GitHub) "Default build generated a GitHub package: $addon/$target"
        $packageVersion=$plan.Version
        if($null -ne $plan.APIVersion -and -not $definition.VersionIncludesAPI) {$packageVersion+="-api$($plan.APIVersion)"}
        $expected="$addon-$slug-v$packageVersion.zip"
        Assert-True ((Split-Path $plan.CurseForge -Leaf) -ceq $expected) "Wrong install name: $addon/$target"
        Assert-True ($plan.Player -ceq $plan.CurseForge) "Player and CurseForge differ: $addon/$target"
        Assert-True ($playerPlan.Player -ceq $plan.Player -and $playerPlan.CurseForge -ceq $plan.CurseForge -and $null -eq $playerPlan.GitHub) "-Channel Player differs from CurseForge: $addon/$target"
        Assert-True ($plan.CurseForge -notmatch '-curseforge\.zip$') "Legacy channel suffix in new name: $addon/$target"
        Assert-True ($null -eq $githubPlan.Player -and $null -eq $githubPlan.CurseForge) "GitHub channel selected an install package: $addon/$target"
        Assert-True ((Split-Path $githubPlan.GitHub -Leaf) -cmatch ('^'+$addon+'-'+$sourceLabel+'-v[0-9][0-9A-Za-z.+-]*-src\.[0-9a-f]{12}-github\.zip$')) "Wrong source name: $addon/$target"
        if(-not $definition.ContainsKey('APIPattern')) {
            Assert-True ($null -eq $plan.APIVersion -and $plan.CurseForge -notmatch '-api\d+') "Dependency API leaked into own version: $addon/$target"
        }
        $plans+=$plan
        $plans+=$githubPlan
    }
    # Per-addon wrapper entry points (where present) dispatch to the same Mists package.
    $wrapper=Join-Path $workspacePath "$addon/_NonRelease/Tools/Build-ReleasePackages.ps1"
    if(-not (Test-Path -LiteralPath $wrapper)) {$wrapper=Join-Path $workspacePath "$addon/_NonRelease/Tools/Build-CurseForgePackage.ps1"}
    if((Test-Path -LiteralPath $wrapper) -and $definition.Targets.ContainsKey('Mists')) {
        $wrapped=& $wrapper -ValidateOnly
        $direct=@($plans | Where-Object { $_.Addon -eq $addon -and $_.Target -eq 'Mists' -and $_.CurseForge })[0]
        Assert-True ($wrapped.CurseForge -ceq $direct.CurseForge) "Wrapper differs from root builder: $addon"
    }
}
$installNames=@($plans.CurseForge | Where-Object { $_ })
$sourceNames=@($plans.GitHub | Where-Object { $_ })
Assert-True ($installNames.Count -eq $pairs) 'Every addon x target must expose one install package plan'
Assert-True (@($installNames|Select-Object -Unique).Count -eq $pairs) 'Install package names collided'
foreach($oldName in @('YiboBeastPaths','YiboQuestBlocker')) {
    Assert-Throws { & $builder -Addon $oldName -Target Mists -ValidateOnly } "Old technical name must not build as an addon: $oldName"
}
$rep=Join-Path $workspacePath 'YiboReputation/_NonRelease/Tools/Build-ReleasePackages.ps1'
$cf=& $rep -Channel CurseForge -ValidateOnly
$player=& $rep -Channel Player -ValidateOnly
$gh=& $rep -Channel GitHub -ValidateOnly
Assert-True ($null -eq $cf.GitHub -and $null -eq $gh.CurseForge -and $player.Player -ceq $cf.CurseForge) 'Wrapper channel selection'
Assert-True ($cf.SourceSHA256 -eq $gh.SourceSHA256) 'Source hash differs across channels'
Assert-Throws { & $rep -Target Retail -ValidateOnly } 'Unconfigured target must fail'
Assert-Throws { & $rep -Version 9.9.9 -ValidateOnly } 'Explicit version mismatch must fail'
$hash='a'*64
$sourceTargets=@(@{slug='mists';gameVersionNames=@('5.5.4');interface=@(50504)})
$name=Get-YiboPackageNames -Addon YiboMail -Slug mists -Version 1.2.15-api1 -PublicAPI 1 -VersionIncludesAPI $true -SourceHash $hash -SourceTargets $sourceTargets
Assert-True ($name.CurseForge -notmatch '-api1-api1') 'Duplicate API suffix'
Assert-True ($name.Player -ceq 'YiboMail-mists-v1.2.15-api1.zip' -and $name.CurseForge -ceq $name.Player) 'Player key and CurseForge alias'
Assert-Throws { Get-YiboPackageNames -Addon YiboMail -Slug mists -Version 1.2.15-api2 -PublicAPI 1 -VersionIncludesAPI $true -SourceHash $hash -SourceTargets $sourceTargets } 'Mismatched API suffix'
Assert-Throws { Get-YiboPackageNames -Addon YiboReputation -Slug mists -Version 1.7.1-api13 -PublicAPI $null -VersionIncludesAPI $false -SourceHash $hash -SourceTargets $sourceTargets } 'Undeclared API suffix'
Assert-Throws { Get-YiboPackageNames -Addon '../bad' -Slug mists -Version 1.7.1 -SourceHash $hash -SourceTargets $sourceTargets } 'Unsafe filename input'

$sourceName=Get-YiboPackageNames -Addon YiboCore -Slug mists -Version 1.12.6 -PublicAPI 13 -VersionIncludesAPI $false -SourceHash $hash -SourceTargets $sourceTargets
Assert-True ($sourceName.GitHub -eq ('YiboCore-mists-v1.12.6-api13-src.'+$hash.Substring(0,12)+'-github.zip')) 'Source target or addon/API version missing'
$multi=@(@{slug='retail';gameVersionNames=@('12.0.7');interface=@(120007)},$sourceTargets[0],$sourceTargets[0])
Assert-True ((Get-YiboSourceTargetLabel $multi) -eq 'mists-retail') 'Source full-target sorting/deduplication'
Assert-True ((Get-YiboSourceTargetLabel @($multi[1],$multi[0])) -eq (Get-YiboSourceTargetLabel $multi)) 'Selected build target must not change source name'
Assert-Throws { Get-YiboSourceTargetLabel @(@{slug='../bad';gameVersionNames=@('5.5.4');interface=@(50504)}) } 'Unsafe target slug accepted'
Assert-True ((Get-YiboSourceTargetLabel @(@{slug='mists';gameVersionNames=@();interface=@()})) -eq 'mists') 'Source target label must not require patch or Interface metadata'

# Archive fixtures live in a per-run directory that is removed on success and failure.
$fixtures=Join-Path $PSScriptRoot ('Archive-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $fixtures)
try {
    foreach($fixtureName in @('YiboReputation-v1.7.1-curseforge.zip','YiboReputation-mists-v1.7.2.zip','YiboReputation-retail-v0.1.0-curseforge.zip','YiboReputation-src.old-github.zip')) {
        Set-Content -LiteralPath (Join-Path $fixtures $fixtureName) -Value 'fixture'
    }
    $profile=[pscustomobject]@{Addon='YiboReputation';Target='Mists';Config=$config}
    $final=Join-Path $fixtures 'YiboReputation-mists-v1.7.3.zip'
    $temp=$final+'.building-test';Set-Content -LiteralPath $temp -Value 'new fixture'
    $moved=Publish-YiboPackages $fixtures $profile @([pscustomobject]@{Channel='Player';Final=$final;Temporary=$temp})
    Assert-True ($moved -eq 2) 'Only the selected target install stream (legacy and neutral) must be archived'
    Assert-True (Test-Path (Join-Path $fixtures 'YiboReputation-retail-v0.1.0-curseforge.zip')) 'Other target was archived'
    Assert-True (Test-Path (Join-Path $fixtures 'YiboReputation-src.old-github.zip')) 'Unselected source channel was archived'
    Assert-True (Test-Path (Join-Path $fixtures 'Archive/YiboReputation/YiboReputation-v1.7.1-curseforge.zip')) 'Legacy install was not archived'
    Assert-True (Test-Path (Join-Path $fixtures 'Archive/YiboReputation/YiboReputation-mists-v1.7.2.zip')) 'Neutral install was not archived'
    Assert-True ((Get-Content -LiteralPath $final -Raw).Trim() -eq 'new fixture') 'New artifact not published'
    $conflict=Join-Path $fixtures 'Conflict';[void](New-Item -ItemType Directory -Path (Join-Path $conflict 'Archive/YiboReputation') -Force)
    Set-Content (Join-Path $conflict 'YiboReputation-v1.7.1-curseforge.zip') 'old'
    Set-Content (Join-Path $conflict 'Archive/YiboReputation/YiboReputation-v1.7.1-curseforge.zip') 'archive'
    $newFinal=Join-Path $conflict 'YiboReputation-mists-v1.7.3.zip'
    Set-Content ($newFinal+'.building-test') 'intermediate'
    Assert-Throws { Publish-YiboPackages $conflict $profile @([pscustomobject]@{Channel='CurseForge';Final=$newFinal;Temporary=($newFinal+'.building-test')}) } 'Archive conflict must fail'
    Assert-True (Test-Path (Join-Path $conflict 'YiboReputation-v1.7.1-curseforge.zip')) 'Conflict moved old package'
    Assert-True (-not (Test-Path $newFinal)) 'Conflict published a partial package'
} finally {
    if (Test-Path -LiteralPath $fixtures) { Remove-Item -LiteralPath $fixtures -Recurse -Force }
}
$plans | Select-Object Addon,Target,Version,APIVersion,Player,CurseForge,GitHub | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'UniformNames-Report.json')
Write-Output "PASS: $script:checks checks; $pairs addon x target install names (Player = CurseForge), API rules, channel selection and archive isolation"
