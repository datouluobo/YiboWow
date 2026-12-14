local _, ns = ...
ns.YBP_TARGET = "Retail"
ns.FLAVOR = "retail"
ns.OfflinePetInfoEvent = "PET_INFO_UPDATE"
ns.ROUTE_NODE_FALLBACK_ATLAS = "VignetteKill"
function ns.IsExpectedClient()
    return type(_G.WOW_PROJECT_MAINLINE) == "number"
        and _G.WOW_PROJECT_ID == _G.WOW_PROJECT_MAINLINE
end
ns.YBP_TARGET_OK = ns.IsExpectedClient()
