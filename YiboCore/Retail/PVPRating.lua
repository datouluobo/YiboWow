local Core = _G.YiboCore

-- Rated bracket IDs from the Mainline conquest pane (CONQUEST_BRACKET_INDEXES).
Core._private.RegisterPVPRating({
    { id = "2v2", bracket = 1, label = "ARCHIVE.PVP_2V2" },
    { id = "3v3", bracket = 2, label = "ARCHIVE.PVP_3V3" },
    { id = "rbg", bracket = 4, label = "ARCHIVE.PVP_RBG" },
    { id = "shuffle", bracket = 7, label = "ARCHIVE.PVP_SHUFFLE" },
    { id = "blitz", bracket = 9, label = "ARCHIVE.PVP_BLITZ" },
}, GetCurrentArenaSeason, GetPersonalRatedInfo, RequestRatedInfo, true)
