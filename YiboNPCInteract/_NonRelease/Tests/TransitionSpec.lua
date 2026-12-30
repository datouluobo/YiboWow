-- YiboNPCInteract rename transition replay (port of _NonRelease/YQB-Transition/Test-Transition.lua).
-- Run from the repository root with Lua 5.1:
--   lua YiboNPCInteract/_NonRelease/Tests/TransitionSpec.lua
--       source mode: old business = untouched YiboQuestBlocker/ source, new = YiboNPCInteract/
--       target TOC, bridge = YiboNPCInteract/Transition/<target TOC>.
--   lua YiboNPCInteract/_NonRelease/Tests/TransitionSpec.lua --mists <AddOnsDir> --forever <AddOnsDir>
--       package mode: each AddOnsDir holds unzipped YiboNPCInteract/ and YiboQuestBlocker/ roots
--       (optionally overlaid on an old release with its files kept).
-- The old store is always produced by the untouched YiboQuestBlocker/ source of the same target.
local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local OLD, NEW, OWNER = "YiboQuestBlocker", "YiboNPCInteract", "YiboQuestBlocker"

local packages, explicit = {}, false
do
    local index = 1
    while arg[index] do
        local flag, value = arg[index], arg[index + 1]
        value = value and (value:gsub("\\", "/"):gsub("/+$", ""))
        if flag == "--mists" then packages.Mists = value
        elseif flag == "--forever" then packages.Forever = value
        else error("unknown argument " .. tostring(flag)) end
        explicit = true
        index = index + 2
    end
end

local function Layout(client)
    local dir = packages[client]
    if dir then
        return {
            label = client .. " package", packaged = true,
            newRoot = dir .. "/" .. NEW, newManifest = nil,
            bridgeRoot = dir .. "/" .. OLD, bridgeManifest = OLD .. ".toc",
        }
    end
    return {
        label = client .. " source", packaged = false,
        newRoot = NEW, newManifest = NEW .. "_" .. client .. ".toc",
        bridgeRoot = NEW .. "/Transition", bridgeManifest = OLD .. "_" .. client .. ".toc",
    }
end

local function Contains(list, text)
    for _, message in ipairs(list) do
        if tostring(message):find(text, 1, true) then return true end
    end
    return false
end

local function Without(value, field)
    local copy = Harness.Copy(value)
    copy[field] = nil
    return copy
end

local failed = false
-- Record every Lua file actually loaded so load sources are checked, not inferred.
local loadedPaths = {}
local nativeLoadfile = loadfile
loadfile = function(path, ...)
    loadedPaths[#loadedPaths + 1] = (tostring(path):gsub("\\", "/"))
    return nativeLoadfile(path, ...)
end
local function TakeLoaded()
    local list = loadedPaths
    loadedPaths = {}
    return list
end
local function Run(client)
    local layout = Layout(client)
    local check = Harness.Checker(layout.label .. " transition")
    local suffix = client == "Forever" and "ForeverDB" or "DB"
    local oldStore, newStore = OLD .. suffix, NEW .. suffix
    local coreStore = client == "Forever" and "YiboCoreForeverDB" or "YiboCoreDB"
    local bridgeFiles, bridgeMeta = Harness.ReadToc(layout.bridgeRoot .. "/" .. layout.bridgeManifest)
    local _, legacyMeta = Harness.ReadToc(OLD .. "/" .. OLD .. "_" .. client .. ".toc")

    check.Check(#bridgeFiles == 1 and bridgeFiles[1] == "Bridge.lua" and bridgeMeta.LoadOnDemand == "1"
        and bridgeMeta.SavedVariables == oldStore and bridgeMeta["X-Yibo-Transition-Target"] == client
        and bridgeMeta["X-Yibo-Transition-For"] == NEW, "bridge TOC declares only Bridge.lua, old store and transition metadata")

    -- bridgeMode: "absent" (no old folder), "bridge", "disabled" (bridge present but disabled), "legacy" (old business TOC)
    local function Boot(opts)
        local actualTarget = opts.actualTarget or client
        local loads = 0
        local result = Harness.Boot({
            client = actualTarget, locale = opts.locale, coreRoot = "YiboCore", coreManifest = "YiboCore_" .. actualTarget .. ".toc",
            addon = opts.addon or NEW, registrationOwner = OWNER,
            addonRoot = opts.root or layout.newRoot,
            addonManifest = opts.root and opts.manifest or (not opts.root and layout.newManifest) or nil,
            saved = opts.saved or {}, coreSaved = opts.coreSaved,
            configure = function(env)
                env.Enum = env.Enum or {}
                env.Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
                env.GetQuestID = function() return nil end
                env.GetTitleText = function() return "" end
                env.C_QuestLog.IsComplete = function() return false end
                env.C_QuestLog.IsRepeatableQuest = function() return false end
                env.C_QuestLog.IsOnQuest = function() return false end
                env.C_QuestLog.GetTitleForQuestID = function() return nil end
                env.TEST_POPUPS = {}
                if opts.popups ~= false then
                    env.StaticPopupDialogs = {}
                    env.StaticPopup_Show = function(key, text)
                        local dialog = { key = key, text = text }
                        env.TEST_POPUPS[#env.TEST_POPUPS + 1] = dialog
                        return dialog
                    end
                end
                local mode = opts.bridgeMode or "absent"
                if mode == "absent" then return end
                env.TEST_META[OLD] = mode == "legacy" and Harness.Copy(legacyMeta) or Harness.Copy(bridgeMeta)
                env.C_AddOns.LoadAddOn = function(name)
                    assert(name == OLD and mode ~= "legacy", "unexpected LoadAddOn " .. tostring(name))
                    loads = loads + 1
                    if mode == "disabled" then return false, "DISABLED" end
                    -- Client order: files, SavedVariables of the loaded TOC, ADDON_LOADED.
                    for _, file in ipairs(bridgeFiles) do
                        local chunk = assert(loadfile(layout.bridgeRoot .. "/" .. file))
                        setfenv(chunk, env)
                        chunk(OLD, {})
                    end
                    env[oldStore] = opts.disk and opts.disk[oldStore]
                    env.TEST_LOADED[OLD] = true
                    local frames = {}
                    for i, frame in ipairs(env.TEST_FRAMES) do frames[i] = frame end
                    for _, frame in ipairs(frames) do
                        if frame.events and frame.events.ADDON_LOADED and frame.scripts.OnEvent then
                            frame.scripts.OnEvent(frame, "ADDON_LOADED", OLD)
                        end
                    end
                    return true
                end
            end,
        })
        result.Flush(12)
        return result, loads
    end

    -- Old release data, produced by the untouched old business source of this target.
    local legacy = Boot({ addon = OLD, root = OLD, manifest = OLD .. "_" .. client .. ".toc" })
    local yqb = legacy.env.YQB
    assert(yqb and yqb.initialized, table.concat(legacy.env.TEST_MESSAGES, " | ") .. table.concat(legacy.env.TEST_ERRORS, " | "))
    local oldDB = yqb.GetDatabase()
    oldDB.marker = "old"
    oldDB.globalBlocked[901] = "Test"
    oldDB.characterData[yqb.curCharacterID].blocked[902] = "Character Test"
    oldDB.settings.runtime.paused = true
    oldDB.settings.runtime.autoReject = false
    oldDB.settings.runtime.autoAbandon = true
    oldDB.filters.reportChat = false
    oldDB.filters.showDaily = false
    oldDB.settings.previewColumns.characters = false
    local coreSaved = legacy.env[coreStore]
    local disk = { [oldStore] = oldDB }
    local before = Harness.Serialize(oldDB)

    -- First import.
    TakeLoaded()
    local migrated, loads = Boot({ bridgeMode = "bridge", disk = disk, coreSaved = Harness.Copy(coreSaved) })
    local sources, foreign = { business = 0, bridge = 0 }, {}
    for _, path in ipairs(TakeLoaded()) do
        if path == layout.bridgeRoot .. "/Bridge.lua" then sources.bridge = sources.bridge + 1
        elseif path:find(layout.newRoot .. "/", 1, true) == 1 then sources.business = sources.business + 1
        elseif path:find("YiboCore/", 1, true) ~= 1 and path:find("_NonRelease/", 1, true) ~= 1 then foreign[#foreign + 1] = path end
    end
    check.Check(sources.bridge == 1 and sources.business == #migrated.files and #foreign == 0,
        "only the new business TOC files and the bridge load (" .. table.concat(foreign, ", ") .. ")")
    local env = migrated.env
    local yni = env.YNI
    local db = env[newStore]
    check.Check(loads == 1 and yni and yni.initialized and db ~= nil, "bridge loaded once and business initialized")
    check.Check(db == yni.GetDatabase() and db ~= oldDB and db.settings ~= oldDB.settings
        and db.characterData ~= oldDB.characterData, "new store is a separate deep copy")
    -- Step 4 adds only missing defaults (automation off, panel "last"/open,
    -- empty NPC catalog); everything imported stays an exact copy.
    local imported = Without(db, "transition")
    local runtime, panel = imported.settings.runtime, imported.settings.panel
    local defaultsAdded = runtime.autoAccept == false and runtime.autoTurnIn == false
        and type(panel) == "table" and panel.defaultState == "last" and panel.lastExpanded == true
        and type(imported.npcCatalog) == "table" and next(imported.npcCatalog) == nil
        -- Step 5: 服务直达 on by default, empty per-NPC choices.
        and runtime.serviceShortcut == true and runtime.autoSingleDialogue == true
        -- 2026-12-20: chat notice for automatic choices, on by default.
        and runtime.reportAutomation == true and runtime.highestValue == false and runtime.externalQuests == false
        -- 2026-12-05: unified automation priority, default quests first.
        and runtime.serviceOrder == nil and type(runtime.automationOrder) == "table"
        and table.concat(runtime.automationOrder, ",") == "turnIn,accept"
        and type(imported.npcChoices) == "table" and next(imported.npcChoices) == nil
    runtime.autoAccept, runtime.autoTurnIn, imported.settings.panel, imported.npcCatalog = nil, nil, nil, nil
    runtime.serviceShortcut, runtime.automationOrder, imported.npcChoices = nil, nil, nil
    runtime.autoSingleDialogue, runtime.reportAutomation = nil, nil
    runtime.highestValue, runtime.externalQuests = nil, nil
    check.Check(defaultsAdded and Harness.Serialize(imported) == before, "exact deep copy of rules, settings, filters and preview columns")
    check.Check(db.globalBlocked[901] == "Test" and db.characterData[yni.curCharacterID].blocked[902] == "Character Test"
        and db.settings.runtime.paused and db.settings.runtime.autoReject == false and db.settings.runtime.autoAbandon
        and db.filters.reportChat == false and db.filters.showDaily == false
        and db.settings.previewColumns.characters == false, "account and character rules, switches and filters survive")
    check.Check(Harness.Serialize(oldDB) == before and env[oldStore] == oldDB, "old store untouched")
    check.Check(env.YQB == nil, "no old business code executed")
    check.Check(type(db.transition) == "table" and db.transition.from == OLD and type(db.transition.importedAt) == "number",
        "import recorded in new store")
    check.Check(#env.TEST_POPUPS == 1 and env.TEST_POPUPS[1].key == "YIBO_NPC_INTERACT_RENAMED"
        and env.TEST_POPUPS[1].text == yni.T("TRANSITION.RENAMED") and db.transition.noticePending == true,
        "rename notice shown once with localized text")
    local dialog = env.StaticPopupDialogs.YIBO_NPC_INTERACT_RENAMED
    check.Check(dialog and dialog.timeout == 0 and dialog.whileDead and dialog.hideOnEscape and dialog.button2 == nil,
        "native one-button popup definition")
    if dialog then dialog.OnAccept() end
    check.Check(type(db.transition) == "table" and db.transition.noticePending == false, "accepting the notice clears the pending flag")
    yni.Initialize()
    check.Check(#env.TEST_POPUPS == 1 and migrated.counts.RegisterAddon == 1 and migrated.counts.RegisterPage == 1
        and migrated.counts.RegisterBusinessEntry == 1 and migrated.counts.CleanupOwner == 1, "single registration counts after repeat init")
    local entry = migrated.Core.Entry.businessEntries.yqb
    check.Check(migrated.Core.AccountView._pages["quest-blocker"] ~= nil and entry and entry.addonName == OWNER
        and entry.pageID == "quest-blocker" and migrated.Core.Registry:Get(OWNER) ~= nil, "Core owner, page quest-blocker and entry yqb unchanged")
    check.Check(env.SLASH_YNI1 == "/yni" and env.SLASH_YNI2 == "/yqb" and type(env.SlashCmdList.YNI) == "function"
        and env.SLASH_YQB1 == nil, "/yni and /yqb alias registered once")
    check.Check(yni.PREFIX == yni.T("CHAT.PREFIX") and yni.T("PAGE.TITLE") == "NPC交互", "renamed display strings")
    db.marker = "new"
    check.Check(oldDB.marker == "old", "old store stays independent after new writes")

    -- Next session: new store wins, no bridge load, no second notice.
    local restored, reloads = Boot({ bridgeMode = "bridge", disk = disk, saved = { [newStore] = Harness.Copy(db) },
        coreSaved = Harness.Copy(coreSaved) })
    check.Check(reloads == 0 and restored.env.YNI.initialized and restored.env[newStore].marker == "new"
        and restored.env[oldStore] == nil, "new store wins across sessions without loading the bridge")
    check.Check(#restored.env.TEST_POPUPS == 0, "notice not shown again next session")
    local gone = Boot({ bridgeMode = "absent", saved = { [newStore] = Harness.Copy(db) }, coreSaved = Harness.Copy(coreSaved) })
    check.Check(gone.env.YNI.initialized and gone.env[newStore].marker == "new" and #gone.env.TEST_POPUPS == 0,
        "old folder deleted: new store read, no notice")

    -- Hidden (Escape) also clears; chat fallback when the popup is unavailable.
    local hidden = Boot({ bridgeMode = "bridge", disk = disk, coreSaved = Harness.Copy(coreSaved) })
    local hiddenDialog = hidden.env.StaticPopupDialogs.YIBO_NPC_INTERACT_RENAMED
    if hiddenDialog then hiddenDialog.OnHide() end
    local hiddenRecord = hidden.env[newStore] and hidden.env[newStore].transition
    check.Check(#hidden.env.TEST_POPUPS == 1 and type(hiddenRecord) == "table" and hiddenRecord.noticePending == false, "hiding the notice clears the flag")
    local chat = Boot({ bridgeMode = "bridge", disk = disk, popups = false, locale = "enUS", coreSaved = Harness.Copy(coreSaved) })
    local chatRecord = chat.env[newStore] and chat.env[newStore].transition
    check.Check(chat.env.YNI.initialized and type(chatRecord) == "table" and chatRecord.noticePending == false
        and Contains(chat.env.TEST_MESSAGES, chat.env.YNI.T("TRANSITION.RENAMED"))
        and chat.env.YNI.T("PAGE.TITLE") == "NPC Interact", "popup unavailable: one chat line and flag cleared")

    -- Old business TOC still selected: blocked before any business work.
    local stale, staleLoads = Boot({ bridgeMode = "legacy", disk = disk })
    check.Check(staleLoads == 0 and not stale.env.YNI.initialized and stale.env[newStore] == nil
        and stale.counts.RegisterAddon == 0 and stale.counts.RegisterPage == 0 and stale.env.SLASH_YNI1 == nil
        and Contains(stale.env.TEST_MESSAGES, stale.env.YNI.T("TRANSITION.LEGACY_ENTRY")), "old business TOC blocks new runtime with message")

    -- Bridge disabled: no replacement store.
    local disabled, disabledLoads = Boot({ bridgeMode = "disabled", disk = disk })
    check.Check(disabledLoads == 1 and not disabled.env.YNI.initialized and disabled.env[newStore] == nil
        and disabled.counts.RegisterPage == 0 and Contains(disabled.env.TEST_MESSAGES, disabled.env.YNI.T("TRANSITION.LEGACY_LOAD", "DISABLED")),
        "disabled bridge creates no replacement store and reports")

    -- Clean installs.
    local clean, cleanLoads = Boot({ bridgeMode = "absent" })
    check.Check(cleanLoads == 0 and clean.env.YNI.initialized and clean.env[newStore] ~= nil
        and clean.env[newStore].transition == nil and #clean.env.TEST_POPUPS == 0, "clean install without old folder: normal init, no notice")
    local fresh, freshLoads = Boot({ bridgeMode = "bridge", disk = {} })
    check.Check(freshLoads == 1 and fresh.env.YNI.initialized and fresh.env[newStore] ~= nil
        and fresh.env[newStore].transition == nil and #fresh.env.TEST_POPUPS == 0, "transition package without old store: normal init, no notice")

    -- Wrong client.
    local other = client == "Mists" and "Forever" or "Mists"
    local wrong, wrongLoads = Boot({ bridgeMode = "bridge", disk = disk, actualTarget = other })
    check.Check(wrongLoads == 0 and not wrong.env.YNI.initialized and wrong.env[newStore] == nil
        and wrong.counts.RegisterAddon == 0, "wrong client does not run business")
    local bridgeWrong = {}
    setmetatable(bridgeWrong, { __index = _G })
    bridgeWrong.WOW_PROJECT_MISTS_CLASSIC, bridgeWrong.WOW_PROJECT_CAMELOT = 19, 18
    bridgeWrong.WOW_PROJECT_ID = other == "Mists" and 19 or 18
    bridgeWrong.C_AddOns = { GetAddOnMetadata = function(_, key) return bridgeMeta[key] end }
    bridgeWrong.CreateFrame = function() error("bridge created a frame on the wrong client") end
    local chunk = assert(loadfile(layout.bridgeRoot .. "/Bridge.lua"))
    setfenv(chunk, bridgeWrong)
    check.Check(pcall(chunk, OLD, {}) and bridgeWrong.YiboQuestBlockerTransitionBridge == nil, "bridge is inert on the wrong client")

    failed = not check.Report() or failed
end

for _, client in ipairs({ "Mists", "Forever" }) do
    if not explicit or packages[client] then Run(client) end
end
os.exit(failed and 1 or 0)
