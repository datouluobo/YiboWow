-- Forever target identity. Lifecycle stops before opening any saved data
-- when the running client is not WoW Forever (WOW_PROJECT_CAMELOT).
local Addon = _G.YiboUI
Addon.Target = {
    id = "Forever",
    savedVariable = "YiboUIForeverDB",
    dbTarget = "forever",
}

function Addon.Target:MatchesClient()
    return type(WOW_PROJECT_CAMELOT) == "number" and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
end
