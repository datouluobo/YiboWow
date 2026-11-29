local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local base, overlay, client = arg[1], arg[2], arg[3]
local old, new = "YiboQuestBlocker", "YiboNPCInteract"
local suffix = client == "Forever" and "ForeverDB" or "DB"
local oldStore, newStore = old .. suffix, new .. suffix
local check = Harness.Checker(client .. " transition ZIP")

local function Boot(addon, root, saved, bridgeMode, coreSaved, actualTarget)
    actualTarget = actualTarget or client
    local loads = 0
    local result = Harness.Boot({
        client = actualTarget, coreRoot = "YiboCore", coreManifest = "YiboCore_" .. actualTarget .. ".toc",
        addon = addon, addonRoot = root, saved = saved, coreSaved = coreSaved,
        configure = function(env)
            env.Enum = env.Enum or {}
            env.Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
            env.GetQuestID = function() return nil end
            env.GetTitleText = function() return "" end
            env.C_QuestLog.IsComplete = function() return false end
            env.C_QuestLog.IsRepeatableQuest = function() return false end
            env.C_QuestLog.IsOnQuest = function() return false end
            env.C_QuestLog.GetTitleForQuestID = function() return nil end
            if bridgeMode == "absent" then return end
            local metadata = { Title = old }
            if bridgeMode ~= "legacy" then
                metadata["X-Yibo-Transition-Target"] = client
                metadata["X-Yibo-Transition-For"] = new
            end
            env.TEST_META[old] = metadata
            env.C_AddOns.LoadAddOn = function(name)
                assert(name == old and bridgeMode ~= "legacy")
                loads = loads + 1
                if bridgeMode == "disabled" then return false, "DISABLED" end
                env.C_Timer.After(0, function()
                    setfenv(assert(loadfile(overlay .. "/" .. old .. "/Bridge.lua")), env)(old, {})
                    env[oldStore] = saved[oldStore]
                    for _, frame in ipairs(env.TEST_FRAMES) do
                        if frame.events and frame.events.ADDON_LOADED and frame.scripts.OnEvent then
                            frame.scripts.OnEvent(frame, "ADDON_LOADED", old)
                        end
                    end
                end)
                return true
            end
        end,
    })
    result.Flush(12)
    return result, loads
end

local legacy = Boot(old, base .. "/" .. old, {}, "absent")
assert(legacy.env.YQB.initialized, table.concat(legacy.env.TEST_MESSAGES, " | ") .. table.concat(legacy.env.TEST_ERRORS, " | "))
local yqb = legacy.env.YQB
local oldDB = yqb.GetDatabase()
oldDB.marker = "old"
oldDB.globalBlocked[901] = "Test"
oldDB.characterData[yqb.curCharacterID].blocked[902] = "Character Test"
oldDB.settings.runtime.paused = true
oldDB.settings.runtime.autoReject = false
oldDB.settings.runtime.autoAbandon = true
oldDB.filters.reportChat = false
oldDB.settings.previewColumns.characters = false
local coreStore = client == "Forever" and "YiboCoreForeverDB" or "YiboCoreDB"
local coreSaved = legacy.env[coreStore]

local migrated, loads = Boot(new, overlay .. "/" .. new, { [oldStore] = oldDB }, "bridge", Harness.Copy(coreSaved))
local db = assert(migrated.env[newStore])
check.Check(loads == 1 and migrated.env.YQB.initialized, "old bridge loaded once and business initialized")
check.Check(db == migrated.env.YQB.GetDatabase() and db ~= oldDB and db.marker == "old", "exact store handoff")
check.Check(db.settings ~= oldDB.settings and db.globalBlocked[901] == "Test"
    and db.characterData[yqb.curCharacterID].blocked[902] == "Character Test", "nested rules survive")
check.Check(db.settings.runtime.paused and db.settings.runtime.autoReject == false and db.settings.runtime.autoAbandon
    and db.filters.reportChat == false and db.settings.previewColumns.characters == false, "settings survive")
check.Check(migrated.Core.AccountView._pages["quest-blocker"] ~= nil and migrated.env.SLASH_YQB1 == "/yqb", "stable page and command")
migrated.env.YQB.Initialize()
db.marker = "new"
check.Check(oldDB.marker == "old", "old store kept independently")

local restored, reloads = Boot(new, overlay .. "/" .. new, { [oldStore] = oldDB, [newStore] = Harness.Copy(db) }, "bridge")
check.Check(reloads == 0 and restored.env.YQB.initialized and restored.env[newStore].marker == "new", "new store wins across sessions")
local stale, staleLoads = Boot(new, overlay .. "/" .. new, {}, "legacy")
check.Check(staleLoads == 0 and not stale.env.YQB and stale.env[newStore] == nil, "untouched old business TOC blocks new runtime")
local disabled, disabledLoads = Boot(new, overlay .. "/" .. new, {}, "disabled")
check.Check(disabledLoads == 1 and not disabled.env.YQB.initialized and disabled.env[newStore] == nil, "disabled bridge does not create replacement store")
local clean = Boot(new, overlay .. "/" .. new, {}, "bridge")
check.Check(clean.env.YQB.initialized and clean.env[newStore] ~= nil, "unseeded install initializes normally")
local wrong, wrongLoads = Boot(new, overlay .. "/" .. new, {}, "bridge", nil, client == "Mists" and "Forever" or "Mists")
check.Check(wrongLoads == 0 and not wrong.env.YQB and wrong.env[newStore] == nil, "wrong client does not run business")
if arg[4] then
    local savedFile = {}
    setfenv(assert(loadfile(arg[4])), savedFile)()
    local fromDisk = assert(savedFile[oldStore])
    local upgraded, bridgeLoads = Boot(new, overlay .. "/" .. new, savedFile, "bridge")
    local imported = upgraded.env[newStore]
    check.Check(bridgeLoads == 1 and upgraded.env.YQB.initialized and imported ~= fromDisk
        and imported.transitionTest == fromDisk.transitionTest and imported.globalBlocked[910001] == true
        and imported.settings.runtime.paused and imported.settings.runtime.autoReject == false
        and imported.filters.reportChat == false, "unchanged App test store imported by installed Alpha")
end
assert(check.Report())
