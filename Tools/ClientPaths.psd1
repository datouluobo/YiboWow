@{
    # Local client roots; update here when a client is moved or Blizzard renames a directory.
    # 2026-12-25 verified on this machine (Wow.exe / WowClassic.exe present):
    Mop = 'C:\Program Files (x86)\WoW Mists Classic\World of Warcraft\_classic_'
    Forever = 'C:\Program Files (x86)\WoW Forever\World of Warcraft\_forever_'
    Retail = 'D:\Program\World of Warcraft\_retail_'

    # Git worktrees (2026-12-26):
    #   Main   = E:\Development\YiboWow        -> branch main (every addon, including YiboUI since
    #            the yiboui-redesign merge; YiboUI is developed on main from now on)
    #   YiboUI = E:\Development\YiboWow-YiboUI -> branch codex/yiboui (old YiboUI, paused; only used
    #            with -Profile YiboUI)
    # Tools/Link-ClientAddons.ps1 -Profile decides which worktree the clients load.
    Worktrees = @{
        Main = 'E:\Development\YiboWow'
        YiboUI = 'E:\Development\YiboWow-YiboUI'
    }
    # Addons taken from the YiboUI worktree under -Profile YiboUI. YiboCore is included because
    # codex/yiboui changes Core (theme, API16); the whole client must load one Core.
    YiboUIAddons = @('YiboUI', 'YiboCore')
}
