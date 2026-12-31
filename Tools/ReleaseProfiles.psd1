@{
    SchemaVersion = 1
    # A configured target preserves an existing package baseline; it is not client acceptance.
    Targets = @{
        Retail = @{ Slug = 'retail'; Directory = 'Retail' }
        Mists = @{ Slug = 'mists'; Directory = 'Mists' }
        TBC = @{ Slug = 'tbc'; Directory = 'TBC' }
        ClassicEra = @{ Slug = 'classic-era'; Directory = 'ClassicEra' }
        Titan = @{ Slug = 'titan'; Directory = 'Titan' }
        Forever = @{ Slug = 'forever'; Directory = 'Forever' }
    }
    Addons = @{
        YiboHunterPets = @{
            VersionFile = 'Forever/Bootstrap.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCoreFile = 'Forever/Bootstrap.lua'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @('NOTICE.txt')
            TransitionRoots = @{
                YiboBeastPaths = @{
                    Targets = @{
                        Mists = @{
                            SourceToc = 'Transition/YiboBeastPaths_Mists.toc'
                            LoadToc = 'YiboBeastPaths.toc'
                            IncludeSourceToc = $true
                        }
                        Retail = @{
                            SourceToc = 'Transition/YiboBeastPaths_Mainline.toc'
                            LoadToc = 'YiboBeastPaths.toc'
                            IncludeSourceToc = $true
                        }
                    }
                }
            }
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboHunterPets_Mists.toc'
                    LoadToc = 'YiboHunterPets.toc'
                    VersionFile = 'Paths/Transition.lua'
                    VersionPattern = '^ns\.VERSION\s*=\s*"([^"]+)"'
                    RequiredCoreFile = 'Stable/OfflinePetCoreGate.lua'
                    RequiredCorePattern = 'core:CheckAPIVersion\((\d+)\)'
                    ResourceDirectories = @('Assets/ExtractedRoutes/Overlays', 'Assets/ReferencePets/Textures', 'Assets/ReferencePets/TooltipTextures')
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-2.1.1-scope-tested-20261226'
                }
                Retail = @{
                    SourceToc = 'YiboHunterPets_Mainline.toc'
                    LoadToc = 'YiboHunterPets.toc'
                    VersionFile = 'Paths/Transition.lua'
                    VersionPattern = '^ns\.VERSION\s*=\s*"([^"]+)"'
                    RequiredCoreFile = 'Stable/OfflinePetCoreGate.lua'
                    RequiredCorePattern = 'core:CheckAPIVersion\((\d+)\)'
                    ResourceDirectories = @('Assets/ExtractedRoutes/Overlays', 'Assets/ReferencePets/Textures', 'Assets/ReferencePets/TooltipTextures')
                    Interfaces = @(120107)
                    CurseForgeFlavor = 'retail'
                    CurseForgeVersionNames = @('12.1.7')
                    LuaVersion = '5.1'
                    ValidationState = 'retail-2.1.1-scope-tested-20261226'
                }
                Forever = @{
                    SourceToc = 'YiboHunterPets_Forever.toc'
                    LoadToc = 'YiboHunterPets.toc'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-1.1.1-scope-tested-20261226'
                }
            }
        }
        YiboLegacy = @{
            VersionFile = 'Forever/Bootstrap.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCoreFile = 'Forever/Bootstrap.lua'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Forever = @{
                    SourceToc = 'YiboLegacy_Forever.toc'
                    LoadToc = 'YiboLegacy.toc'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.3.0-offline-pass-client-pending-20261221'
                }
            }
        }
        YiboAltoBoss = @{
            VersionFile = 'Mists/Target.lua'
            VersionPattern = '^YAB\.Version\s*=\s*"([^"]+)"'
            RequiredCoreFile = 'Mists/CoreRequirements.lua'
            RequiredCorePattern = 'Core:CheckAPIVersion\((\d+)\)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboAltoBoss_Mists.toc'
                    LoadToc = 'YiboAltoBoss.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-2.8.7-multi-target-client-pending'
                }
                Forever = @{
                    SourceToc = 'YiboAltoBoss_Forever.toc'
                    LoadToc = 'YiboAltoBoss.toc'
                    VersionFile = 'Forever/Target.lua'
                    RequiredCoreFile = 'Forever/Target.lua'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.3.0-normal-dungeon-progress-client-pending'
                }
            }
        }
        YiboAutoOpen = @{
            VersionFile = 'Bootstrap.lua'
            VersionPattern = '^Addon\.NAME, Addon\.VERSION\s*=\s*"YiboAutoOpen",\s*"([^"]+)"'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboAutoOpen_Mists.toc'
                    LoadToc = 'YiboAutoOpen.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-1.2.11-entry-candidate-20261206'
                }
                Forever = @{
                    SourceToc = 'YiboAutoOpen_Forever.toc'
                    LoadToc = 'YiboAutoOpen.toc'
                    VersionFile = 'Forever/Target.lua'
                    RequiredCoreFile = 'Forever/Target.lua'
                    RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
                    VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.1.4-entry-candidate-20261206'
                }
            }
        }
        YiboBuilds = @{
            VersionFile = 'Bootstrap.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboBuilds_Mists.toc'
                    LoadToc = 'YiboBuilds.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'existing-mists-baseline'
                }
                Forever = @{
                    SourceToc = 'YiboBuilds_Forever.toc'
                    LoadToc = 'YiboBuilds.toc'
                    VersionFile = 'Forever/Namespace.lua'
                    VersionPattern = '^local Addon = \{ NAME = "YiboBuilds", VERSION = "([^"]+)"'
                    RequiredCoreFile = 'Forever/Bootstrap.lua'
                    RequiredCorePattern = 'core:CheckAPIVersion\((\d+)\)'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.1.20-realm-scope-client-pending-20261111'
                }
            }
        }
        YiboCore = @{
            VersionFile = 'Bootstrap.lua'
            VersionPattern = '^Core\.VERSION\s*=\s*"([^"]+)"'
            APIFile = 'Bootstrap.lua'
            APIPattern = '^Core\.API_VERSION\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @('Libs/UPSTREAM.md', 'Libs/Ace3-LICENSE.txt', 'Libs/LDB-LICENSE.txt')
            Targets = @{
                Retail = @{
                    SourceToc = 'YiboCore_Mainline.toc'
                    LoadToc = 'YiboCore.toc'
                    VersionFile = 'Retail/Target.lua'
                    Interfaces = @(120107)
                    CurseForgeFlavor = 'retail'
                    CurseForgeVersionNames = @('12.1.7')
                    LuaVersion = '5.1'
                    ValidationState = 'retail-0.13.7-user-source-tested-20261215'
                }
                Mists = @{
                    SourceToc = 'YiboCore_Mists.toc'
                    LoadToc = 'YiboCore.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-1.26.5-character-archive-offline-pass-client-pending-20261215'
                }
                Forever = @{
                    SourceToc = 'YiboCore_Forever.toc'
                    LoadToc = 'YiboCore.toc'
                    VersionFile = 'Forever/Target.lua'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.16.7-mounts-metadata-client-pending-20261217'
                }
            }
        }
        YiboCrafting = @{
            VersionFile = 'Namespace.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCoreFile = 'Bootstrap.lua'
            RequiredCorePattern = 'Core:CheckAPIVersion\((\d+)\)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboCrafting_Mists.toc'
                    LoadToc = 'YiboCrafting.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'existing-mists-baseline'
                }
                Forever = @{
                    SourceToc = 'YiboCrafting_Forever.toc'
                    LoadToc = 'YiboCrafting.toc'
                    Interfaces = @(16001)
                    VersionFile = 'Forever/Namespace.lua'
                    VersionPattern = '^local Addon=.*VERSION="([^"]+)"'
                    RequiredCoreFile = 'Forever/Bootstrap.lua'
                    RequiredCorePattern = 'core:CheckAPIVersion\((\d+)\)'
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.3.0-recipe-catalog-offline-pass-client-pending-20261129'
                }
            }
        }
        YiboCurrency = @{
            VersionFile = 'Mists/Bootstrap.lua'
            VersionPattern = '^Addon\.NAME, Addon\.VERSION\s*=\s*"YiboCurrency",\s*"([^"]+)"'
            RequiredCoreFile = 'CoreIntegration.lua'
            RequiredCorePattern = 'Core:CheckAPIVersion\((\d+)\)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboCurrency_Mists.toc'
                    LoadToc = 'YiboCurrency.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-1.1.4-source-layout-confirmed-package-client-pending-20261128'
                }
                Forever = @{
                    SourceToc = 'YiboCurrency_Forever.toc'
                    LoadToc = 'YiboCurrency.toc'
                    VersionFile = 'Forever/Namespace.lua'
                    VersionPattern = '^local Addon = \{ NAME = "YiboCurrency", VERSION = "([^"]+)"'
                    RequiredCoreFile = 'Forever/Bootstrap.lua'
                    RequiredCorePattern = 'core:CheckAPIVersion\((\d+)\)'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.2.1-source-layout-confirmed-package-client-pending-20261128'
                }
            }
        }
        YiboLegendary = @{
            VersionFile = 'Bootstrap.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboLegendary.toc'
                    LoadToc = 'YiboLegendary.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'existing-mists-baseline'
                }
            }
        }
        YiboMail = @{
            VersionFile = 'Namespace.lua'
            VersionPattern = '^Addon\.NAME, Addon\.VERSION, Addon\.API_VERSION\s*=\s*"YiboMail",\s*"([^"]+)"'
            APIPattern = '^Addon\.NAME, Addon\.VERSION, Addon\.API_VERSION\s*=\s*"YiboMail",\s*"[^"]+",\s*(\d+)'
            APIFile = 'Namespace.lua'
            SourceVersionIncludesAPI = $true
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $true
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboMail_Mists.toc'
                    LoadToc = 'YiboMail.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-1.5.0-api1-mail-transit-client-pending-20261124'
                }
                Forever = @{
                    SourceToc = 'YiboMail_Forever.toc'
                    LoadToc = 'YiboMail.toc'
                    Interfaces = @(16001)
                    VersionFile = 'Forever/Target.lua'
                    VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
                    RequiredCoreFile = 'Forever/Target.lua'
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.4.0-api1-mail-transit-client-pending-20261124'
                }
            }
        }
        YiboMounts = @{
            VersionFile = 'Mists/Target.lua'
            VersionPattern = '^\s*version\s*=\s*"([^"]+)"'
            RequiredCoreFile = 'Common/CoreIntegration.lua'
            RequiredCorePattern = 'Core:CheckAPIVersion\((\d+)\)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboMounts_Mists.toc'
                    LoadToc = 'YiboMounts.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-1.1.1-entry-channels-user-tested-20261226'
                }
                Forever = @{
                    SourceToc = 'YiboMounts_Forever.toc'
                    LoadToc = 'YiboMounts.toc'
                    VersionFile = 'Forever/Target.lua'
                    VersionPattern = '^\s*version\s*=\s*"([^"]+)"'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.3.3-entry-channels-user-tested-20261226'
                }
            }
        }
        YiboNPCInteract = @{
            VersionFile = 'Mists/Target.lua'
            VersionPattern = '^\s*version\s*=\s*"([^"]+)"'
            RequiredCoreFile = 'Common/Bootstrap.lua'
            RequiredCorePattern = '^local REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            # Rename transition (YiboQuestBlocker -> YiboNPCInteract, C1/C2). Each target package
            # also emits the old folder holding only that target's load-on-demand bridge.
            # Remove when the transition period ends (YiboNPCInteract product plan, C9).
            TransitionRoots = @{
                YiboQuestBlocker = @{
                    Targets = @{
                        Mists = @{ SourceToc = 'Transition/YiboQuestBlocker_Mists.toc'; LoadToc = 'YiboQuestBlocker.toc' }
                        Forever = @{ SourceToc = 'Transition/YiboQuestBlocker_Forever.toc'; LoadToc = 'YiboQuestBlocker.toc' }
                    }
                }
            }
            Targets = @{
                Forever = @{
                    SourceToc = 'YiboNPCInteract_Forever.toc'
                    LoadToc = 'YiboNPCInteract.toc'
                    VersionFile = 'Forever/Target.lua'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'offline-client-pending'
                }
                Mists = @{
                    SourceToc = 'YiboNPCInteract_Mists.toc'
                    LoadToc = 'YiboNPCInteract.toc'
                    VersionFile = 'Mists/Target.lua'
                    VersionPattern = '(?m)^\s*version\s*=\s*"([^"]+)"'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'existing-mists-baseline'
                }
            }
        }
        YiboReputation = @{
            VersionFile = 'Mists/Bootstrap.lua'
            VersionPattern = '^Addon\.NAME, Addon\.VERSION\s*=\s*"YiboReputation",\s*"([^"]+)"'
            RequiredCoreFile = 'Mists/CoreIntegration.lua'
            RequiredCorePattern = '^local REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboReputation_Mists.toc'
                    LoadToc = 'YiboReputation.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-reputation-watch-offline-pass-client-pending-20261213'
                }
                Forever = @{
                    SourceToc = 'YiboReputation_Forever.toc'
                    LoadToc = 'YiboReputation.toc'
                    VersionFile = 'Forever/Namespace.lua'
                    VersionPattern = '^local Addon = \{ NAME = "YiboReputation", VERSION = "([^"]+)"'
                    RequiredCoreFile = 'Forever/Bootstrap.lua'
                    RequiredCorePattern = 'core:CheckAPIVersion\((\d+)\)'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-reputation-watch-offline-pass-client-pending-20261213'
                }
            }
        }
        YiboRoster = @{
            VersionFile = 'Forever/Bootstrap.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCoreFile = 'Forever/Bootstrap.lua'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Forever = @{
                    SourceToc = 'YiboRoster_Forever.toc'
                    LoadToc = 'YiboRoster.toc'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.2.0-client-pending-20261211'
                }
            }
        }
        YiboTransmog = @{
            VersionFile = 'Common/Namespace.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCoreFile = 'Common/Namespace.lua'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Retail = @{
                    VersionFile = 'Retail/Bootstrap.lua'
                    SourceToc = 'YiboTransmog_Mainline.toc'
                    LoadToc = 'YiboTransmog.toc'
                    Interfaces = @(120107)
                    CurseForgeFlavor = 'retail'
                    CurseForgeVersionNames = @('12.1.7')
                    LuaVersion = '5.1'
                    ValidationState = 'retail-0.3.0-crafting-offline-20261227'
                }
                Mists = @{
                    VersionFile = 'Mists/Bootstrap.lua'
                    SourceToc = 'YiboTransmog_Mists.toc'
                    LoadToc = 'YiboTransmog.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-0.3.3-vault-client-tested-20261229'
                }
                Forever = @{
                    SourceToc = 'YiboTransmog_Forever.toc'
                    LoadToc = 'YiboTransmog.toc'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.4.3-vault-client-tested-20261229'
                }
            }
        }
        YiboTaskHub = @{
            VersionFile = 'Namespace.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboTaskHub_Mists.toc'
                    LoadToc = 'YiboTaskHub.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-1.1.2-needs-feed-client-tested-20261229'
                }
                Forever = @{
                    VersionFile = 'Forever/Bootstrap.lua'
                    SourceToc = 'YiboTaskHub_Forever.toc'
                    LoadToc = 'YiboTaskHub.toc'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-1.1.2-needs-feed-client-tested-20261229'
                }
            }
        }
        YiboTodo = @{
            VersionFile = 'Namespace.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboTodo_Mists.toc'
                    LoadToc = 'YiboTodo.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'existing-mists-baseline'
                }
                Forever = @{
                    VersionFile = 'Forever/Bootstrap.lua'
                    SourceToc = 'YiboTodo_Forever.toc'
                    LoadToc = 'YiboTodo.toc'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.1.1-unreleased-client-pending'
                }
            }
        }
        YiboUI = @{
            VersionFile = 'Bootstrap.lua'
            VersionPattern = '^Addon\.VERSION\s*=\s*"([^"]+)"'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $false
            ResourceDirectories = @('Media')
            # The builder copies only *.tga from ResourceDirectories; font and licenses are listed here.
            ExtraFiles = @('Media/Fonts/BarlowSemiCondensed-SemiBold.ttf', 'Media/Fonts/OFL.txt', 'Libs/UPSTREAM.md', 'Libs/Ace3-LICENSE.txt', 'Libs/LibSharedMedia-3.0/LICENSE.txt')
            Targets = @{
                Forever = @{
                    SourceToc = 'YiboUI_Forever.toc'
                    LoadToc = 'YiboUI.toc'
                    Interfaces = @(16001)
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.2.0-ink-jade-20261227'
                }
            }
        }
        YiboVault = @{
            VersionFile = 'Namespace.lua'
            VersionPattern = '^Addon\.RELEASE_VERSION\s*=\s*"([^"]+)"'
            APIPattern = '^Addon\.API_VERSION\s*=\s*(\d+)'
            APIFile = 'Namespace.lua'
            RequiredCoreFile = 'Namespace.lua'
            RequiredCorePattern = '^Addon\.REQUIRED_CORE_API\s*=\s*(\d+)'
            VersionIncludesAPI = $true
            ResourceDirectories = @('Media')
            ExtraFiles = @()
            Targets = @{
                Mists = @{
                    SourceToc = 'YiboVault_Mists.toc'
                    LoadToc = 'YiboVault.toc'
                    Interfaces = @(50504)
                    CurseForgeFlavor = 'mists'
                    CurseForgeVersionNames = @('5.5.4')
                    LuaVersion = '5.1'
                    ValidationState = 'mists-1.5.0-api1-storage-browse-client-pending-20261127'
                }
                Forever = @{
                    SourceToc = 'YiboVault_Forever.toc'
                    LoadToc = 'YiboVault.toc'
                    Interfaces = @(16001)
                    VersionFile = 'Forever/Target.lua'
                    CurseForgeFlavor = 'forever'
                    CurseForgeVersionNames = @('1.60.1')
                    LuaVersion = '5.1'
                    ValidationState = 'forever-0.9.0-api1-storage-browse-and-entry-client-pending-20261127'
                }
            }
        }
    }
}
