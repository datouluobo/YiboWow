local _, ns = ...
ns.YBP_TARGET = "Mists"
ns.FLAVOR = "mists"
ns.ROUTE_NODE_FALLBACK_ATLAS = "VignetteKillElite"
function ns.IsExpectedClient()
    return type(_G.WOW_PROJECT_MISTS_CLASSIC) == "number"
        and _G.WOW_PROJECT_ID == _G.WOW_PROJECT_MISTS_CLASSIC
end
ns.YBP_TARGET_OK = ns.IsExpectedClient()
