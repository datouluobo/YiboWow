local _, addon = ...
_G.YNI = addon or {}
_G.YNI.Target = {
    id = "Mists",
    version = "4.0.0",
    supported = type(WOW_PROJECT_MISTS_CLASSIC) == "number" and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC,
    savedVariable = "YiboNPCInteractDB",
    legacySavedVariable = "YiboQuestBlockerDB",
    realmScope = true,
    defaultLevel = "90",
    defaultMode = "direct",
    legacyDirectAbandons = true,
}
