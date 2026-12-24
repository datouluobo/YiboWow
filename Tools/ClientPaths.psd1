@{
    # Local client roots; update here when a client is moved or Blizzard renames a directory.
    # 2026-12-25 verified on this machine (Wow.exe / WowClassic.exe present):
    Mop = 'C:\Program Files (x86)\WoW Mists Classic\World of Warcraft\_classic_'
    Forever = 'C:\Program Files (x86)\WoW Forever\World of Warcraft\_forever_'
    Retail = 'D:\Program\World of Warcraft\_retail_'

    # Two git worktrees, two branches (2026-12-25):
    #   Main   = E:\Development\YiboWow        -> branch main (default link source for every addon)
    #   YiboUI = E:\Development\YiboWow-YiboUI -> branch codex/yiboui (YiboUI development)
    # Tools/Link-ClientAddons.ps1 -Profile decides which worktree the clients load.
    Worktrees = @{
        Main = 'E:\Development\YiboWow'
        YiboUI = 'E:\Development\YiboWow-YiboUI'
    }
    # Addons taken from the YiboUI worktree under -Profile YiboUI. YiboCore is included because
    # codex/yiboui changes Core (theme, API16); the whole client must load one Core.
    YiboUIAddons = @('YiboUI', 'YiboCore')
}
