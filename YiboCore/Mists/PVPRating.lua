local Core = _G.YiboCore

-- The Mists conquest pane queries 2v2, 3v3, 5v5 and rated battlegrounds by button index.
Core._private.RegisterPVPRating({
    { id = "2v2", bracket = 1, label = "ARCHIVE.PVP_2V2" },
    { id = "3v3", bracket = 2, label = "ARCHIVE.PVP_3V3" },
    { id = "5v5", bracket = 3, label = "ARCHIVE.PVP_5V5" },
    { id = "rbg", bracket = 4, label = "ARCHIVE.PVP_RBG" },
}, GetCurrentArenaSeason, GetPersonalRatedInfo, RequestRatedInfo)
