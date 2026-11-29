-- YiboQuestBlocker 3.2.0 Mists packaged replay against published Core Mists 1.13.0.
-- Run from repo root: lua _NonRelease/YiboQuestBlockerRelease-20261122/PackagedReplay.lua [source]
local Spec = dofile("_NonRelease/BusinessReleaseHarness-20261122/Spec.lua")
local ALT = "Player-4800-00000002"
local ok = Spec({
    addon = "YiboQuestBlocker", version = "3.2.0", dir = "_NonRelease/YQB-MultiTarget",
    roots = {
        { "clean", "_NonRelease/YQB-MultiTarget/Clean-Mists/YiboQuestBlocker" },
        { "overlay313", "_NonRelease/YQB-MultiTarget/Overlay-313/YiboQuestBlocker" },
        { "overlay320", "_NonRelease/YQB-MultiTarget/Overlay-320/YiboQuestBlocker" },
    },
    savedVariables = { "YiboQuestBlockerDB" }, createdOnFresh = { "YiboQuestBlockerDB" }, pageID = "quest-blocker",
    previousStore = function()
        return { YiboQuestBlockerDB = { schemaVersion = 3, marker = "qb-keep",
            globalBlocked = { [31337] = true }, globalCache = { [31337] = { title = "Kept quest" } },
            characterData = { [ALT] = { blocked = { [777] = true }, cache = {} } },
            filters = { showDaily = true, showNormal = true, hideComplete = true, reportChat = true, autoAbandon = false, levelExpr = "85" },
            settings = { previewColumns = { global = true, characters = false }, runtime = { processMode = "abandon" } },
            diagnostics = {} } }
    end,
    preserved = function(env)
        local db = env.YiboQuestBlockerDB; if db and db.marker and env.YQB and env.YQB.initialized then print(Spec and dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua").Serialize(db)) end
        return type(db) == "table" and db.marker == "qb-keep" and db.globalBlocked[31337] == true
            and db.characterData[ALT] and db.characterData[ALT].blocked[777] == true
            and db.filters.levelExpr == "85" and db.settings.previewColumns.characters == false
            and db.settings.runtime.processMode == "abandon"
    end,
    initialized = function(env) return env.YQB and env.YQB.CoreCompatible == true and env.YQB.CoreIntegration and env.YQB.CoreIntegration.initialized == true end,
    reinitialize = function(env) return env.YQB.CoreIntegration:Initialize() end,
    upgradePatterns = { "API 14", "API v14" },
})
os.exit(ok and 0 or 1)
