local Addon = _G.YiboAutoOpen
Addon.DEFAULTS = {
    schemaVersion = 1, catalogVersion = 1, confirmSourceVersion = 2, enabled = true, scanExistingOnLogin = true,
    bindConfirmFollowCursor = true, pauseInInstance = false, minFreeSlots = 5, notificationMode = "issues",
    confirmSourceOrder = { "auto-open-catalog" },
    confirmSourceEntries = {
        ["auto-open-catalog"] = { kind = "catalog", label = "SOURCE.CATALOG" },
    },
}
Addon.LIMITS = { minFreeSlots = { min = 1, max = 20 }, listPageSize = 20, maxRetries = 2, operationTimeout = 2.0, retryBackoff = 15, worldRetryWindow = 20, worldReadyRetryDelays = { 0.5, 2.0, 5.0, 10.0 } }
