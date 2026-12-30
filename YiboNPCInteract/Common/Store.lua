local YQB = _G.YNI
local Core = _G.YiboCore
local db, currentID

local function ApplyLegacyMode(runtime, mode)
    runtime.paused = mode == "paused"
    if runtime.paused then mode = YQB.Target.defaultMode end
    runtime.autoReject = mode == "direct"
    runtime.autoAbandon = mode == "abandon" or (mode == "direct" and YQB.Target.legacyDirectAbandons == true)
end

function YQB.MergeTables(target, source)
    target = type(target) == "table" and target or {}
    if type(source) ~= "table" then return target end
    for key, value in pairs(source) do
        if type(value) == "table" then
            target[key] = YQB.MergeTables(type(target[key]) == "table" and target[key] or nil, value)
        elseif target[key] == nil then
            target[key] = value
        elseif type(value) == "boolean" then
            target[key] = target[key] or value
        end
    end
    return target
end

function YQB.BindCurrentCharacter()
    local id = Core.Characters:GetCurrentID()
    if not id then return end
    if currentID and currentID ~= id and db.characterData[currentID] then
        db.characterData[id] = YQB.MergeTables(db.characterData[id], db.characterData[currentID])
        db.characterData[currentID] = nil
    end
    currentID, YQB.curCharacterID = id, id
    db.characterData[id] = db.characterData[id] or { blocked = {}, cache = {} }
end

function YQB.InitializeStore()
    db = _G[YQB.Target.savedVariable] or {}
    if YQB.MigrateDatabase then YQB.MigrateDatabase(db) end
    db.globalBlocked = db.globalBlocked or {}
    db.globalCache = db.globalCache or {}
    db.characterData = db.characterData or {}
    db.settings = db.settings or {}
    db.settings.previewColumns = db.settings.previewColumns or { global = true, characters = true }
    db.settings.groupExpanded = db.settings.groupExpanded or { blocked = true, current = true }
    db.settings.runtime = db.settings.runtime or {}
    local runtime = db.settings.runtime
    if runtime.autoReject == nil and runtime.autoAbandon == nil and runtime.paused == nil then
        local mode = runtime.processMode
        if mode ~= "direct" and mode ~= "abandon" and mode ~= "paused" and mode ~= "notify" then
            mode = YQB.Target.defaultMode
        end
        ApplyLegacyMode(runtime, mode)
    end
    -- NPC automation (plan §3, C8/C12): two account-wide switches, off by
    -- default.  Only missing values are filled; saved choices are kept.
    if type(runtime.autoAccept) ~= "boolean" then runtime.autoAccept = false end
    runtime.highestValue = runtime.highestValue == true
    runtime.externalQuests = runtime.externalQuests == true
    if type(runtime.autoTurnIn) ~= "boolean" then runtime.autoTurnIn = false end
    -- 服务直达 (plan §3, C4/C12): its own switch, on by default; only a
    -- missing value becomes true.
    if type(runtime.serviceShortcut) ~= "boolean" then runtime.serviceShortcut = true end
    if type(runtime.autoSingleDialogue) ~= "boolean" then runtime.autoSingleDialogue = true end
    -- Chat notice for automatic service / dialogue choices (2026-12-20 UX):
    -- on by default; only a missing value is filled.
    if type(runtime.reportAutomation) ~= "boolean" then runtime.reportAutomation = true end
    YQB.MigrateAutomationOrder(runtime)
    -- Attached panel expansion default (plan §3.1 item 5).
    local panel = type(db.settings.panel) == "table" and db.settings.panel or {}
    if panel.defaultState ~= "open" and panel.defaultState ~= "closed" and panel.defaultState ~= "last" then
        panel.defaultState = "last"
    end
    panel.hideCompleted = panel.hideCompleted == true
    if type(panel.lastExpanded) ~= "boolean" then panel.lastExpanded = true end
    db.settings.panel = panel
    db.filters = db.filters or { showDaily = true, showNormal = true, hideComplete = true }
    if db.filters.reportChat == nil then db.filters.reportChat = true end
    if db.filters.levelExpr == nil then db.filters.levelExpr = YQB.Target.defaultLevel end
    db.diagnostics = type(db.diagnostics) == "table" and db.diagnostics or {}
    -- Account-wide NPC quest catalog (plan §3.2, Common/NPCCatalog.lua).
    -- Missing becomes empty; per-character completion records are created on
    -- the first turn-in.
    if type(db.npcCatalog) ~= "table" then db.npcCatalog = {} end
    -- Account-wide per-NPC option priority (plan §3.4, Common/NPCChoices.lua).
    -- A single choice saved before 2026-12-02 becomes a one-element list.
    if type(db.npcChoices) ~= "table" then db.npcChoices = {} end
    for key, value in pairs(db.npcChoices) do
        if type(value) == "table" and type(value.list) ~= "table" and value.kind ~= nil then
            db.npcChoices[key] = { list = { value } }
        end
    end
    db.schemaVersion = YQB.Target.schemaVersion or 3
    _G[YQB.Target.savedVariable] = db
    YQB.BindCurrentCharacter()
    Core.Events:Register("CHARACTER_ID_CHANGED", "YiboNPCInteract", function(_, oldID, newID)
        local oldData = db.characterData[oldID]
        if oldData then
            db.characterData[newID] = YQB.MergeTables(db.characterData[newID], oldData)
            db.characterData[oldID] = nil
        end
        if currentID == oldID then YQB.BindCurrentCharacter() end
        YQB.NotifyCorePageChanged()
    end)
    YQB.PREFIX = YQB.T("CHAT.PREFIX")
    YQB.PREFIX_ERR, YQB.PREFIX_INFO = YQB.PREFIX, YQB.PREFIX
end

function YQB.GetDatabase() return db end
function YQB.GetCurrentCharacterID() return currentID end

function YQB.PersistDB()
    _G[YQB.Target.savedVariable] = db
end

function YQB.IsChatReportingEnabled() return not not db.filters.reportChat end

function YQB.ReportMessage(message)
    if message and YQB.IsChatReportingEnabled() then
        DEFAULT_CHAT_FRAME:AddMessage(YQB.PREFIX .. " " .. message)
    end
end

function YQB.AddDiagnostic(result, questID, detail)
    local entries = db.diagnostics
    entries[#entries + 1] = { at = time and time() or 0, result = result, questID = questID, detail = detail }
    while #entries > 30 do table.remove(entries, 1) end
end

function YQB.GetDiagnostics() return db.diagnostics end
function YQB.ClearDiagnostics()
    wipe(db.diagnostics)
    YQB.NotifyCorePageChanged()
end

function YQB.GetRuntimeSettings() return db.settings.runtime end

-- ---------------------------------------------------------------------------
-- Unified automation priority (2026-12-05, user feedback: the priority is the
-- order of NPC automation as a whole, quests included)
-- ---------------------------------------------------------------------------
-- runtime.automationOrder is one account-wide ordered list of item IDs:
--   "turnIn" (交付任务), "accept" (接取任务) and the service kinds of
--   NPCChoices.SERVICE_TYPES.  Index 1 is the highest priority.
-- The two quest items are always ranked.  A service may be left unranked
-- (默认): it then only opens through the single-service default rule, exactly
-- as before.  The default list { "turnIn", "accept" } reproduces the old
-- hard-coded "quests first, then services" order, so nothing changes until
-- the player reorders.
YQB.AUTOMATION_QUEST_ITEMS = { "turnIn", "accept" }

local function IsQuestItem(item) return item == "turnIn" or item == "accept" end
YQB.IsAutomationQuestItem = IsQuestItem

local function IsAutomationItem(item)
    return IsQuestItem(item) or (YQB.NPCChoices ~= nil and YQB.NPCChoices.SERVICES[item] == true)
end

-- Every item in display order of their kind: quest items, then services.
function YQB.GetAutomationItems()
    local items = {}
    for _, item in ipairs(YQB.AUTOMATION_QUEST_ITEMS) do items[#items + 1] = item end
    for _, kind in ipairs(YQB.NPCChoices.SERVICE_TYPES) do items[#items + 1] = kind end
    return items
end

-- Sanitizes runtime.automationOrder, building it once from the pre-2026-12-05
-- shape: the implicit "turn in, then accept" rule followed by the saved global
-- service ranks (runtime.serviceOrder, removed afterwards).  Idempotent: a
-- valid list is kept as is; unknown or duplicate IDs are dropped and a
-- missing quest item is put back at its default place.
function YQB.MigrateAutomationOrder(runtime)
    local source = runtime.automationOrder
    local migrated = type(source) ~= "table"
    if migrated then
        source = { "turnIn", "accept" }
        for _, kind in ipairs(type(runtime.serviceOrder) == "table" and runtime.serviceOrder or {}) do
            source[#source + 1] = kind
        end
    end
    local order, seen = {}, {}
    for _, item in ipairs(source) do
        if type(item) == "string" and IsAutomationItem(item) and not seen[item] then
            order[#order + 1], seen[item] = item, true
        end
    end
    -- A quest item lost from a damaged list returns at its default place:
    -- turn-in first, accept right after turn-in.
    if not seen.turnIn then table.insert(order, 1, "turnIn"); seen.turnIn = true end
    if not seen.accept then
        local at = 1
        for index, item in ipairs(order) do if item == "turnIn" then at = index + 1 end end
        table.insert(order, at, "accept")
    end
    runtime.automationOrder = order
    runtime.serviceOrder = nil
    return order, migrated
end

function YQB.GetAutomationOrder() return db.settings.runtime.automationOrder end

-- Rank (1 = highest) of an item, or nil for an unranked service.
function YQB.GetAutomationRank(item)
    for index, assigned in ipairs(db.settings.runtime.automationOrder) do
        if assigned == item then return index end
    end
end

-- Moves an item to a rank; rank 0 unranks a service (quest items are always
-- ranked).  Out-of-range ranks are clamped.  Returns true on a change.
function YQB.SetAutomationRank(item, rank)
    rank = tonumber(rank)
    if not (IsAutomationItem(item) and rank) then return false end
    if rank <= 0 and IsQuestItem(item) then return false end
    local order = db.settings.runtime.automationOrder
    for index, assigned in ipairs(order) do
        if assigned == item then
            table.remove(order, index)
            break
        end
    end
    if rank > 0 then table.insert(order, math.min(math.floor(rank), #order + 1), item) end
    YQB.PersistDB()
    if YQB.NPCPanel and YQB.NPCPanel.Refresh then pcall(YQB.NPCPanel.Refresh) end
    return true
end

-- Whether the switch owning an item is on (disabled items stay in the list,
-- greyed, and are skipped when the menu is handled).
function YQB.IsAutomationItemEnabled(item)
    local runtime = db.settings.runtime
    if item == "turnIn" then return runtime.autoTurnIn == true end
    if item == "accept" then return runtime.autoAccept == true end
    return runtime.serviceShortcut == true
end

function YQB.IsProcessingPaused() return db.settings.runtime.paused == true end
function YQB.IsAutoRejectEnabled() return not YQB.IsProcessingPaused() and db.settings.runtime.autoReject == true end
function YQB.IsAutoAbandonEnabled() return not YQB.IsProcessingPaused() and db.settings.runtime.autoAbandon == true end

function YQB.GetProcessMode()
    if YQB.IsProcessingPaused() then return "paused" end
    if YQB.IsAutoRejectEnabled() then return "direct" end
    if YQB.IsAutoAbandonEnabled() then return "abandon" end
    return "notify"
end

local function NotifyProcessingChanged(wasPaused)
    db.settings.runtime.processMode = YQB.GetProcessMode()
    if YQB.OnModeChanged then YQB.OnModeChanged() end
    if wasPaused ~= YQB.IsProcessingPaused() then YQB.CoreIntegration:RefreshEntryIcon() end
    YQB.NotifyCorePageChanged()
end

function YQB.IsAutoAcceptEnabled() return not YQB.IsProcessingPaused() and db.settings.runtime.autoAccept == true end
function YQB.IsAutoTurnInEnabled() return not YQB.IsProcessingPaused() and db.settings.runtime.autoTurnIn == true end

function YQB.IsServiceShortcutEnabled() return not YQB.IsProcessingPaused() and db.settings.runtime.serviceShortcut == true end

local PROCESSING_KEYS = { highestValue = true, externalQuests = true, autoReject = true, autoAbandon = true, paused = true, autoAccept = true, autoTurnIn = true,
    serviceShortcut = true, autoSingleDialogue = true, reportAutomation = true }

function YQB.IsAutomationReportEnabled() return db.settings.runtime.reportAutomation == true end

-- One chat line about an automatic service / dialogue choice, with its own
-- switch (separate from the block-rule report).  Returns true when printed.
function YQB.ReportAutomation(message)
    if not message or not YQB.IsAutomationReportEnabled() or not DEFAULT_CHAT_FRAME then return false end
    DEFAULT_CHAT_FRAME:AddMessage(YQB.PREFIX .. message)
    return true
end

local PANEL_STATES = { open = true, closed = true, last = true }

function YQB.GetPanelSettings() return db.settings.panel end

function YQB.SetPanelDefaultState(state)
    if not PANEL_STATES[state] then return false end
    db.settings.panel.defaultState = state
    YQB.PersistDB()
    return true
end

-- Only user toggles (entry button / ×) record the last state.
function YQB.SetPanelLastExpanded(expanded)
    db.settings.panel.lastExpanded = expanded == true
    YQB.PersistDB()
end

function YQB.GetPanelDefaultExpanded()
    local panel = db.settings.panel
    if panel.defaultState == "open" then return true end
    if panel.defaultState == "closed" then return false end
    return panel.lastExpanded ~= false
end

function YQB.SetProcessingOption(key, enabled)
    if not PROCESSING_KEYS[key] then return false end
    local wasPaused = YQB.IsProcessingPaused()
    db.settings.runtime[key] = enabled == true
    NotifyProcessingChanged(wasPaused)
    return true
end

function YQB.SetProcessMode(mode)
    if mode == "paused" then return YQB.SetProcessingOption("paused", true) end
    if mode ~= "direct" and mode ~= "abandon" and mode ~= "notify" then return false end
    local wasPaused = YQB.IsProcessingPaused()
    ApplyLegacyMode(db.settings.runtime, mode)
    NotifyProcessingChanged(wasPaused)
    return true
end
