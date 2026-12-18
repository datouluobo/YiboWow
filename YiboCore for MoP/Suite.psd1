@{
    # One CurseForge project, one Suite package per game target.  Suite
    # versions are independent per target; component versions are their own.
    # Components must equal every addon registered for the target in
    # Tools/ReleaseProfiles.psd1 (old technical names are not components).
    Name = 'Yibo-Addon-Suite'
    Title = 'Yibo Addon Suite - Account QoL Addons'
    Targets = @{
        Mists = @{
            Version = '1.4.0'
            Addons = @(
                'YiboAltoBoss', 'YiboAutoOpen', 'YiboBuilds', 'YiboCore', 'YiboCrafting',
                'YiboCurrency', 'YiboHunterPets', 'YiboLegendary', 'YiboMail', 'YiboMounts',
                'YiboNPCInteract', 'YiboReputation', 'YiboTaskHub', 'YiboTodo', 'YiboTransmog',
                'YiboVault'
            )
        }
        Forever = @{
            Version = '1.2.0'
            Addons = @(
                'YiboAltoBoss', 'YiboAutoOpen', 'YiboBuilds', 'YiboCore', 'YiboCrafting',
                'YiboCurrency', 'YiboHunterPets', 'YiboLegacy', 'YiboMail', 'YiboMounts',
                'YiboNPCInteract', 'YiboReputation', 'YiboRoster', 'YiboTaskHub', 'YiboTransmog',
                'YiboVault'
            )
        }
    }
}
