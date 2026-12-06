local _, addon = ...
_G.YNI = addon or {}
_G.YNI.Target = {
    id = "Forever",
    version = "1.0.3",
    supported = type(WOW_PROJECT_CAMELOT) == "number" and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT,
    savedVariable = "YiboNPCInteractForeverDB",
    legacySavedVariable = "YiboQuestBlockerForeverDB",
    schemaVersion = 1,
    defaultLevel = "",
    defaultMode = "notify",
}
