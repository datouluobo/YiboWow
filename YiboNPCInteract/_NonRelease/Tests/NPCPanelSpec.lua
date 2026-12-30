-- YiboNPCInteract NPC attached panel (plan §5 step 3).  Run from the repository root with Lua 5.1:
--   lua YiboNPCInteract/_NonRelease/Tests/NPCPanelSpec.lua
-- Boots the workspace Core and the YiboNPCInteract source TOC of each target in
-- the business release harness, with GossipFrame/QuestFrame as real fixture
-- frames and an "npc" unit that only exists during an interaction.
local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local PANEL_ID = "YiboNPCInteract.npc"
local NPC_A = "Creature-0-4800-0-12-1001-0000AAAA01"
local NPC_A2 = "Creature-0-4800-0-12-1001-0000AAAA02"
local NPC_B = "Creature-0-4800-0-12-2002-0000BBBB01"
local NPC_C = "Creature-0-4800-0-12-4004-0000DDDD01"
local OBJECT = "GameObject-0-4800-0-12-3003-0000CCCC01"

local function Configure(client, extra)
    extra = extra or {}
    return function(env)
        getmetatable(env.UIParent).__index.GetRegions = function() return end
        -- Catalog scenarios: another character in a later session.
        if extra.guid then env.TEST_GUID = extra.guid end
        env.TEST_PLAYER_NAME = extra.playerName
        -- "npc" exists only while talking to someone; the player keeps its GUID.
        env.UnitGUID = function(unit)
            if unit == "npc" then return env.TEST_NPC_GUID end
            return env.TEST_GUID
        end
        local playerName = env.UnitName
        env.UnitName = function(unit)
            if unit == "npc" then return env.TEST_NPC_NAME end
            if unit == "player" and env.TEST_PLAYER_NAME then return env.TEST_PLAYER_NAME end
            return playerName(unit)
        end
        -- Quest log: ordered list of { id, title, complete }.
        env.TEST_LOG = {}
        local function Find(id)
            for index, entry in ipairs(env.TEST_LOG) do if entry.id == id then return entry, index end end
        end
        env.TEST_FIND = Find
        env.GetNumQuestLogEntries = function() return #env.TEST_LOG end
        env.GetQuestLogIndexByID = function(id) local _, index = Find(id); return index or 0 end
        env.GetQuestLogTitle = function(index)
            local entry = env.TEST_LOG[index]
            if not entry then return nil end
            return entry.title, 10, 0, false, false, entry.complete and 1 or nil, 1, entry.id
        end
        env.Enum = env.Enum or {}
        env.Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
        env.C_QuestLog.GetNumQuestLogEntries = function() return #env.TEST_LOG end
        env.C_QuestLog.GetInfo = function(index)
            local entry = env.TEST_LOG[index]
            return entry and { questID = entry.id, title = entry.title, frequency = 0, level = 10 }
        end
        env.C_QuestLog.IsOnQuest = function(id) return Find(id) ~= nil end
        env.TEST_REPEATABLE, env.TEST_FLAGGED = {}, {}
        env.C_QuestLog.IsRepeatableQuest = function(id) return env.TEST_REPEATABLE[id] == true end
        env.C_QuestLog.IsQuestFlaggedCompleted = function(id) return env.TEST_FLAGGED[id] == true end
        env.C_QuestLog.GetTitleForQuestID = function(id) local entry = Find(id); return entry and entry.title end
        if client == "Forever" then
            env.C_QuestLog.IsComplete = function(id) local entry = Find(id); return entry ~= nil and entry.complete == true end
        end
        -- Gossip and greeting lists as the client provides them.
        env.TEST_AVAILABLE, env.TEST_ACTIVE = {}, {}
        env.C_GossipInfo.GetAvailableQuests = function()
            local list = {}
            for index, quest in ipairs(env.TEST_AVAILABLE) do list[index] = { questID = quest.id, title = quest.title } end
            return list
        end
        env.C_GossipInfo.GetActiveQuests = function()
            local list = {}
            for index, quest in ipairs(env.TEST_ACTIVE) do
                list[index] = { questID = quest.id, title = quest.title, isComplete = quest.complete == true }
            end
            return list
        end
        env.C_GossipInfo.SelectAvailableQuest = function(id) env.TEST_PICKED = id end
        -- Gossip options (empty unless a scenario sets them) and the
        -- selections automation makes.
        env.TEST_OPTIONS, env.TEST_SELECTED = {}, {}
        env.C_GossipInfo.GetOptions = function()
            local list = {}
            for index, option in ipairs(env.TEST_OPTIONS) do
                list[index] = { gossipOptionID = option.id, name = option.name, icon = option.icon,
                    orderIndex = index - 1, flags = 0, status = 0 }
            end
            return list
        end
        env.C_GossipInfo.SelectOption = function(id) env.TEST_SELECTED[#env.TEST_SELECTED + 1] = id end
        env.GetNumAvailableQuests = function() return #env.TEST_AVAILABLE end
        env.GetAvailableTitle = function(index) return env.TEST_AVAILABLE[index].title end
        env.GetAvailableQuestInfo = function(index)
            local quest = env.TEST_AVAILABLE[index]
            return false, 0, false, false, quest and quest.id
        end
        env.SelectAvailableQuest = function(index) env.TEST_PICKED = env.TEST_AVAILABLE[index].id end
        env.GetNumActiveQuests = function() return #env.TEST_ACTIVE end
        env.GetActiveTitle = function(index) local quest = env.TEST_ACTIVE[index]; return quest.title, quest.complete == true end
        env.GetActiveQuestID = function(index) return env.TEST_ACTIVE[index].id end
        env.TEST_DETAIL = {}
        env.GetQuestID = function() return env.TEST_DETAIL.id or 0 end
        env.GetTitleText = function() return env.TEST_DETAIL.title or "" end
        env.StaticPopupDialogs = {}
        env.StaticPopup_Show = function(key, text, _, data) env.TEST_POPUP = { key = key, text = text, data = data } end
        -- Native dialog frames (hidden until an interaction starts).
        for _, name in ipairs({ "GossipFrame", "QuestFrame" }) do
            local frame = env.CreateFrame("Frame", name, env.UIParent)
            frame:SetSize(384, 512)
            frame:Hide()
        end
        -- Service windows (2026-12-02).  FlightMapFrame is left out: it does
        -- not exist on every client and Core resolves it late.
        for _, name in ipairs({ "MerchantFrame", "BankFrame", "ClassTrainerFrame", "TaxiFrame", "AuctionHouseFrame", "AuctionFrame" }) do
            local frame = env.CreateFrame("Frame", name, env.UIParent)
            frame:SetSize(name == "MerchantFrame" and 680 or 384, 512)
            frame:Hide()
        end
    end
end

local registerCalls
local function AfterCore(env, Core)
    registerCalls = 0
    local original = Core.AttachedPanel.Register
    Core.AttachedPanel.Register = function(self, id, ...)
        if id == PANEL_ID then registerCalls = registerCalls + 1 end
        return original(self, id, ...)
    end
end

-- extra (catalog scenarios): saved (YNI store), coreSaved, guid, playerName.
local function Boot(client, locale, afterCore, extra)
    extra = extra or {}
    local store = client == "Forever" and "YiboNPCInteractForeverDB" or "YiboNPCInteractDB"
    return Harness.Boot({
        client = client, locale = locale or "zhCN", coreRoot = "YiboCore", coreManifest = "YiboCore_" .. client .. ".toc",
        configure = Configure(client, extra), afterCore = afterCore or AfterCore,
        addon = "YiboNPCInteract", registrationOwner = "YiboQuestBlocker", addonRoot = "YiboNPCInteract",
        addonManifest = "YiboNPCInteract_" .. client .. ".toc",
        saved = extra.saved and { [store] = extra.saved } or nil, coreSaved = extra.coreSaved,
    })
end

local function Rows(handle)
    local result = {}
    for _, child in ipairs(handle:GetContent().children) do
        if child.questID and child:IsShown() then result[#result + 1] = child end
    end
    table.sort(result, function(a, b) return a.points[1][5] > b.points[1][5] end)
    return result
end

local function RowFor(handle, id)
    for _, row in ipairs(Rows(handle)) do if row.questID == id then return row end end
end

local function Click(control) control:GetScript("OnClick")(control) end

local function TooltipText(env)
    local parts = {}
    for _, line in ipairs(env.GameTooltip.lines or {}) do parts[#parts + 1] = tostring(line.text) end
    return table.concat(parts, "|")
end

-- One booted session with dialog helpers for the catalog scenarios.
local function Session(result)
    local s = { result = result, env = result.env, yni = result.env.YNI, Core = result.Core }
    s.handle = result.Core.AttachedPanel:Get(PANEL_ID)
    s.T = s.yni.T
    function s.Menu(available, active, log)
        s.env.TEST_AVAILABLE, s.env.TEST_ACTIVE, s.env.TEST_LOG = available or {}, active or {}, log or {}
    end
    function s.Open(guid, name)
        s.env.TEST_NPC_GUID, s.env.TEST_NPC_NAME = guid, name
        s.env.GossipFrame:Show()
        result.Event("GOSSIP_SHOW")
    end
    function s.Close()
        s.env.GossipFrame:Hide()
        s.env.QuestFrame:Hide()
        result.Event("GOSSIP_CLOSED")
        result.Event("QUEST_FINISHED")
        s.env.TEST_NPC_GUID, s.env.TEST_NPC_NAME = nil, nil
        result.Flush()
        -- A later dialog starts a new interaction (no resume window).
        result.Event("PLAYER_ENTERING_WORLD", false, false)
    end
    function s.Status(id)
        local row = RowFor(s.handle, id)
        return row and row.status:GetText()
    end
    function s.Order()
        local ids = {}
        for _, row in ipairs(Rows(s.handle)) do ids[#ids + 1] = tostring(row.questID) end
        return table.concat(ids, ",")
    end
    function s.TurnIn(id)
        for index = #s.env.TEST_LOG, 1, -1 do
            if s.env.TEST_LOG[index].id == id then table.remove(s.env.TEST_LOG, index) end
        end
        result.Event("QUEST_TURNED_IN", id, 0, 0)
        result.Flush()
    end
    function s.Character()
        return s.yni.GetDatabase().characterData[s.yni.GetCurrentCharacterID()]
    end
    return s
end

local function StoreNames(client)
    if client == "Forever" then return "YiboNPCInteractForeverDB", "YiboCoreForeverDB" end
    return "YiboNPCInteractDB", "YiboCoreDB"
end

-- Account NPC catalog (plan §3.2, user decision 2026-12-02).
local function RunCatalog(client, check)
    local NPC_Q = "Creature-0-4800-0-12-5005-0000EEEE01"
    local BOARD = "GameObject-0-4800-0-12-7007-0000FFFF01"
    local storeName, coreName = StoreNames(client)

    do
        local s = Session(Boot(client))
        local now, reads = 1000, 0
        s.env.GetServerTime = function() return now end
        s.env.C_DateAndTime = { GetSecondsUntilDailyReset = function() return now < 1100 and 1100 - now or 86400 end }
        s.yni.NativeQuestAPI.QuestIsDaily = function() return true end
        local status = s.yni.NPCInteraction.ExternalStatus
        check(status() == "SETTINGS.DB_ABSENT", "QuestieDB absent")
        s.env.TEST_LOADED.QuestieDB = true
        local metadata = { ["X-Contract-Version"] = "7" }
        s.env.TEST_META.QuestieDB = metadata
        local refused, ready = 0, false
        local lib = {
            contractVersion = 7,
            Npc = { GetAllIds = function() return { 5005 } end, Exists = function(id) return id == 5005 end,
                questStarts = function() return { 911, 912, 912 } end },
            Quest = { GetAllIds = function() return ready and { 912 } or {} end, name = function() return "External" end },
        }
        s.env.GetLibQuestieDB = function(version, owner)
            reads = reads + 1
            if version ~= lib.contractVersion or owner ~= "YiboNPCInteract" then refused = refused + 1; return end
            return lib
        end
        check(status() == "SETTINGS.DB_OFF", "QuestieDB disabled is not connected")
        s.Menu({}, { { id = 911, title = "Daily" } }); s.Open(NPC_Q, "Keeper")
        check(reads == 0 and not s.Status(912), "external disabled by default")
        s.yni.SetProcessingOption("externalQuests", true)
        check(status() == "SETTINGS.DB_WAIT" and not s.Status(912), "empty data not connected")
        ready = true
        s.result.Event("GOSSIP_SHOW")
        check(status() == "SETTINGS.DB_CONNECTED" and s.Status(912) and refused == 0, "contract 7 without probing 8")
        metadata["X-Contract-Version"] = "6"
        check(status() == "SETTINGS.DB_INCOMPATIBLE" and refused == 0, "unsupported version not requested")
        metadata["X-Contract-Version"], lib.contractVersion = "8", 8
        local name = lib.Quest.name
        lib.Quest.name = nil
        check(status() == "SETTINGS.DB_INCOMPATIBLE", "API shape checked")
        lib.Quest.name = function() error("not ready") end
        check(status() == "SETTINGS.DB_WAIT", "unreadable data not connected")
        lib.Quest.name = name
        s.result.Event("GOSSIP_SHOW")
        check(status() == "SETTINGS.DB_CONNECTED" and refused == 0, "contract 8 recovered on same getter")
        local view = s.Core.AccountView
        view:ShowSettings("quest-blocker"); s.result.Flush()
        local section, toggle
        for _, row in ipairs(view.frame.instances.settings.rows) do
            if row.yqbSettings and row.yqbSettings:IsShown() then section = row.yqbSettings.automationSection end
        end
        for index, option in ipairs(s.yni.AutomationOptions) do
            if option.key == "externalQuests" then toggle = section.checks[index] end
        end
        check(section.connection:GetText() == s.T("SETTINGS.DB_CONNECTED", 8), "settings show active contract")
        ready = false
        toggle.hooks.OnUpdate[1](toggle, 2)
        check(section.connection:GetText() == s.T("SETTINGS.DB_WAIT") and not s.Status(912), "settings detect lost data")
        ready = true
        toggle.hooks.OnUpdate[1](toggle, 2)
        check(section.connection:GetText() == s.T("SETTINGS.DB_CONNECTED", 8) and #toggle.hooks.OnUpdate == 1,
            "visible settings recover without duplicate watchers")
        check(s.Status(912) == s.T("NPC.STATUS_EXTERNAL") and #Rows(s.handle) == 2
            and not s.yni.NPCCatalog.Get("npc:5005").quests[912], "external leads deduplicated, not persisted")
        local fold
        for _, child in ipairs(s.handle:GetContent().children) do
            if child.label and child.label:GetText():find(s.T("NPC.STATUS_EXTERNAL"), 1, true) then fold = child end
        end
        fold:GetScript("OnMouseUp")(fold)
        check(not s.Status(912) and s.Status(911), "fold only external leads")
        fold:GetScript("OnMouseUp")(fold)
        check(s.Status(912) == s.T("NPC.STATUS_EXTERNAL"), "expand external leads")
        s.env.GetLibQuestieDB = function() error("not ready") end
        s.result.Event("GOSSIP_SHOW")
        check(not s.Status(912) and s.Status(911), "provider unavailable: native rows only")
        s.env.TEST_DETAIL = { id = 911, title = "Daily" }
        s.env.QuestFrame:Show(); s.result.Event("QUEST_COMPLETE")
        check(s.Status(911) ~= s.T("NPC.STATUS_CYCLE"), "page alone is not confirmation")
        s.TurnIn(911)
        check(s.Status(911) == s.T("NPC.STATUS_CYCLE"), "confirmed daily shown for current cycle")
        now = 1101; s.Menu(); s.result.Event("GOSSIP_SHOW")
        check(s.Status(911) ~= s.T("NPC.STATUS_CYCLE"), "actual reset expires daily")
        s.Close()
    end

    do
        local function SettingsFilter(session)
            local view = session.Core.AccountView
            view:ShowSettings("quest-blocker"); session.result.Flush()
            for _, row in ipairs(view.frame.instances.settings.rows) do
                if row.yqbSettings and row.yqbSettings:IsShown() then
                    return row.yqbSettings.panelSection.hideCompleted
                end
            end
        end
        local s = Session(Boot(client))
        local setting = SettingsFilter(s)
        check(setting:IsShown() and not setting:GetChecked() and setting.label:GetText() == s.T("NPC.HIDE_COMPLETED"),
            "localized settings filter defaults off without an NPC")
        Click(setting)
        check(setting:GetChecked() and s.env[storeName].settings.panel.hideCompleted, "settings persists without NPC")
        s.Menu({}, { { id = 915, title = "Only", complete = true } })
        s.Open(NPC_Q, "Keeper")
        s.TurnIn(915)
        local toggle
        for _, child in ipairs(s.handle:GetContent().children) do
            if child.label and child.label:GetText() == s.T("NPC.HIDE_COMPLETED") then toggle = child end
        end
        check(toggle:GetChecked() and #Rows(s.handle) == 0, "first NPC inherits settings filter")
        Click(toggle)
        check(not setting:GetChecked() and #Rows(s.handle) == 1, "panel immediately clears settings and restores history")
        Click(setting)
        check(toggle:GetChecked() and #Rows(s.handle) == 0 and toggle:IsShown(), "settings immediately hides last history row and checks panel")
        local saved = Harness.Copy(s.env[storeName])
        Click(toggle)
        check(s.Status(915) == s.T("NPC.STATUS_DONE"), "last history row can be restored")
        s.Close()
        local restored = Session(Boot(client, nil, nil, { saved = saved }))
        check(restored.yni.GetPanelSettings().hideCompleted == true, "independent panel preference survives reload")
        check(SettingsFilter(restored):GetChecked(), "settings reflects saved filter after reload")
    end

    -- Session 1, first character.
    local a = Session(Boot(client))
    local T = a.T
    local db = a.yni.GetDatabase()
    local firstID = a.yni.GetCurrentCharacterID()
    check(type(db.npcCatalog) == "table" and next(db.npcCatalog) == nil, "catalog: missing catalog becomes empty")
    a.env.TEST_REPEATABLE[903] = true
    a.Menu({ { id = 901, title = "Alpha" }, { id = 902, title = "Bravo" }, { id = 903, title = "Charlie" } },
        { { id = 904, title = "Delta" } }, { { id = 904, title = "Delta" } })
    a.Open(NPC_Q, "Keeper")
    local entry = db.npcCatalog["npc:5005"]
    local count = 0
    for _ in pairs(entry and entry.quests or {}) do count = count + 1 end
    check(entry and count == 4 and entry.name == "Keeper" and entry.npcID == 5005 and entry.kind == "npc"
        and type(entry.seenAt) == "number" and entry.quests[901].title == "Alpha"
        and type(entry.quests[901].firstSeen) == "number" and type(entry.quests[901].lastSeen) == "number",
        "catalog: gossip available + active quests recorded under npc:<id>")
    check(entry and entry.quests[903].repeatable == true and not entry.quests[901].repeatable, "catalog: repeatable quests flagged")
    -- Accept and turn in 901 (normal) and 903 (repeatable).
    for _, id in ipairs({ 901, 903 }) do
        table.insert(a.env.TEST_LOG, { id = id, title = id == 901 and "Alpha" or "Charlie", complete = true })
        a.result.Event("QUEST_ACCEPTED", id)
        a.TurnIn(id)
    end
    local completed = a.Character().completed
    check(type(completed) == "table" and type(completed[901]) == "number" and completed[903] == nil,
        "catalog: turn-in records a normal quest, not a repeatable one")
    check(a.Status(901) == T("NPC.STATUS_DONE") and RowFor(a.handle, 901).statusColor == a.Core.UITheme.Colors.success,
        "catalog: turned-in quest reads completed in the success colour")
    a.Close()
    -- The menu no longer lists 901/903/904: they stay with statuses.
    a.Menu({ { id = 902, title = "Bravo" } }, {}, { { id = 904, title = "Delta" } })
    a.Open(NPC_Q, "Keeper")
    check(#Rows(a.handle) == 4 and a.Status(902) == T("NPC.STATUS_NOT_TAKEN") and a.Status(904) == T("NPC.STATUS_ACTIVE")
        and a.Status(901) == T("NPC.STATUS_DONE") and a.Status(903) == T("NPC.STATUS_NOT_TAKEN"),
        "catalog: quests missing from the menu stay as 已完成/已接/未接")
    -- Block checkbox on a 已完成 row writes the rule.
    Click(RowFor(a.handle, 901).character)
    check(a.Character().blocked[901] == true and RowFor(a.handle, 901).character:GetChecked(), "catalog: block tick on a completed row writes the rule")
    Click(RowFor(a.handle, 903).global)
    check(db.globalBlocked[903] ~= nil and RowFor(a.handle, 903).global:GetChecked(), "catalog: global tick on a 未接 row writes the rule")
    Click(RowFor(a.handle, 903).global)
    a.Close()
    -- A directly opened quest page lists the whole catalog, current first.
    a.Menu({}, {}, { { id = 904, title = "Delta" } })
    a.env.TEST_NPC_GUID, a.env.TEST_NPC_NAME = NPC_Q, "Keeper"
    a.env.TEST_DETAIL = { id = 904, title = "Delta" }
    a.env.QuestFrame:Show()
    a.result.Event("QUEST_PROGRESS")
    check(#Rows(a.handle) == 4 and a.Order():match("^904,") ~= nil and a.yni.NPCInteraction.GetNPC().single,
        "catalog: single quest page shows the whole catalog with the current quest first")
    a.Close()
    -- Game objects are persisted under obj:<id>; players and unknown kinds are not.
    a.Menu({ { id = 950, title = "Wanted" } })
    a.Open(BOARD, "Wanted Board")
    check(db.npcCatalog["obj:7007"] and db.npcCatalog["obj:7007"].kind == "obj" and db.npcCatalog["obj:7007"].quests[950],
        "catalog: GameObject GUID persisted as obj:<id>")
    a.Close()
    local before = 0
    for _ in pairs(db.npcCatalog) do before = before + 1 end
    for _, guid in ipairs({ "Player-4800-0ABCDEF9", "Pet-0-4800-0-12-8008-0000AAAA01" }) do
        a.Menu({ { id = 960, title = "Item quest" } })
        a.Open(guid, "Someone")
        check(#Rows(a.handle) == 1, "catalog: session-only interaction still lists its quest (" .. guid:match("^%a+") .. ")")
        a.Close()
    end
    local after, leaked = 0, false
    for _, value in pairs(db.npcCatalog) do
        after = after + 1
        if value.quests[960] then leaked = true end
    end
    check(after == before and not leaked, "catalog: Player and unknown GUIDs are not persisted")
    check(not a.handle.errorReported and #a.env.TEST_ERRORS == 0, "catalog: no Lua errors in session 1")

    -- Session 2, same character: the saved catalog is shown for the same NPC.
    local b = Session(Boot(client, nil, nil, { saved = Harness.Copy(a.env[storeName]), coreSaved = Harness.Copy(a.env[coreName]) }))
    check(b.yni.GetCurrentCharacterID() == firstID, "catalog: new session is the same character")
    b.Menu({}, {}, {})
    b.Open(NPC_Q, "Keeper")
    check(#Rows(b.handle) == 4 and b.Status(901) == T("NPC.STATUS_DONE") and b.Status(902) == T("NPC.STATUS_NOT_TAKEN")
        and b.Status(904) == T("NPC.STATUS_NOT_TAKEN"), "catalog: persists across sessions and is shown for the same NPC")
    b.Close()

    -- Session 3, a second character of the account.
    local c = Session(Boot(client, nil, nil, { saved = Harness.Copy(b.env[storeName]), coreSaved = Harness.Copy(b.env[coreName]),
        guid = "Player-4800-0BBBBBB2", playerName = "Secondalt" }))
    local cdb = c.yni.GetDatabase()
    local secondID = c.yni.GetCurrentCharacterID()
    check(secondID ~= firstID and c.Character() and c.Character().completed == nil, "catalog: second character has no completion records")
    c.Menu({ { id = 901, title = "Alpha" } }, {}, {})
    c.Open(NPC_Q, "Keeper")
    local alpha = RowFor(c.handle, 901)
    check(c.Status(901) == T("NPC.STATUS_OTHER_DONE") and alpha.statusColor == c.Core.UITheme.Colors.muted,
        "catalog: second character sees 其他角色已完成 in the muted colour")
    alpha:GetScript("OnEnter")(alpha)
    local tooltip = TooltipText(c.env)
    local firstName = c.yni.NPCCatalog.FormatCharacters({ firstID })[1]
    check(firstName ~= nil and tooltip:find(T("NPC.TOOLTIP_COMPLETED_BY", firstName), 1, true) ~= nil
        and tooltip:find("ID: 901", 1, true) and tooltip:find(T("NPC.TOOLTIP_OFFERED"), 1, true),
        "catalog: tooltip lists the first character and keeps 本次可接")
    alpha:GetScript("OnLeave")(alpha)
    c.Close()
    -- The client's own completion flag counts without a record.
    c.env.TEST_FLAGGED[902] = true
    c.Menu({}, {}, {})
    c.Open(NPC_Q, "Keeper")
    check(c.Status(902) == T("NPC.STATUS_DONE") and c.Character().completed == nil, "catalog: client flag shows 已完成 without a record")
    c.Close()
    -- Group order (status merge 2026-12-02, intentionally changed from
    -- "906,908,907,903,904,901,902"): 可交, 未接 (offered now first), 已接,
    -- 其他角色已完成, 已完成; by title.
    c.Menu({ { id = 908, title = "Echo" } }, { { id = 906, title = "Foxtrot", complete = true }, { id = 907, title = "Golf" } },
        { { id = 906, title = "Foxtrot", complete = true }, { id = 907, title = "Golf" } })
    c.Open(NPC_Q, "Keeper")
    check(c.Order() == "906,908,903,904,907,901,902", "catalog: group order and title order (" .. c.Order() .. ")")
    local filter, mainFilter = nil, cdb.filters.hideComplete
    for _, child in ipairs(c.handle:GetContent().children) do
        if child.label and child.label:GetText() == T("NPC.HIDE_COMPLETED") then filter = child end
    end
    check(filter and not filter:GetChecked() and not cdb.settings.panel.hideCompleted, "panel filter off by default")
    Click(filter)
    check(c.Order() == "906,908,903,904,907,901" and filter:GetChecked() and cdb.filters.hideComplete == mainFilter,
        "only current character history hidden, live and alt rows retained")
    check(#c.yni.NPCInteraction.GetRows() == 7, "panel filtering does not mutate catalog or live rows")
    Click(filter)
    check(c.Order() == "906,908,903,904,907,901,902", "unhide restores completed row")
    local echo = RowFor(c.handle, 908)
    echo:GetScript("OnEnter")(echo)
    local echoTip = TooltipText(c.env)
    echo:GetScript("OnLeave")(echo)
    local charlie = RowFor(c.handle, 903)
    charlie:GetScript("OnEnter")(charlie)
    local charlieTip = TooltipText(c.env)
    charlie:GetScript("OnLeave")(charlie)
    check(echo.statusColor == c.Core.UITheme.Colors.accent and charlie.statusColor == c.Core.UITheme.Colors.accent
        and echoTip:find(T("NPC.TOOLTIP_OFFERED"), 1, true) and charlieTip:find(T("NPC.TOOLTIP_NOT_OFFERED"), 1, true)
        and not charlieTip:find(T("NPC.TOOLTIP_OFFERED"), 1, true),
        "status merge: 未接 accent, tooltip 本次可接 / 本次未提供")
    -- A turn-in is recorded for this character only.
    c.TurnIn(906)
    check(type(c.Character().completed[906]) == "number" and not cdb.characterData[firstID].completed[906],
        "catalog: turn-in records completion for the current character only")
    c.Close()
    -- Character cleanup removes that character's completion records.
    local impact = c.Core.CharacterCleanup:GetImpact(firstID)
    local owner = impact and impact.owners and impact.owners.YiboQuestBlocker
    check(owner and owner.detail == T("PAGE.CLEANUP_DETAIL_COMPLETED", 1, 1), "catalog: cleanup impact counts completion records")
    local deleted = c.Core.CharacterCleanup:Delete(firstID)
    check(deleted and cdb.characterData[firstID] == nil and type(c.Character().completed[906]) == "number",
        "catalog: character cleanup deletes only that character's records")
    c.Menu({ { id = 901, title = "Alpha" } }, {}, {})
    c.Open(NPC_Q, "Keeper")
    check(c.Status(901) == T("NPC.STATUS_NOT_TAKEN"), "catalog: removed character no longer marks quests")
    c.Close()

    -- Data & cache: the danger button asks first, then wipes catalog + completed.
    local view = c.Core.AccountView
    view:ShowSettings("quest-blocker")
    c.result.Flush()
    local settings
    for _, row in ipairs(view.frame.instances.settings.rows) do
        if row.yqbSettings and row.yqbSettings:IsShown() then settings = row.yqbSettings end
    end
    local section = settings and settings.dataSection
    local button = section and section.clearButton
    local lowest = true
    for _, other in ipairs({ "blockingSection", "automationSection", "panelSection", "adapterSection" }) do
        local frame = settings and settings[other]
        if frame and frame:IsShown() and frame.points[1][5] <= section.points[1][5] then lowest = false end
    end
    check(button and button.kind == "danger" and button.label:GetText() == T("SETTINGS.CLEAR_CATALOG") and lowest,
        "catalog: clear button is a danger button at the end of 数据与缓存")
    c.env.TEST_POPUP = nil
    if button then Click(button) end
    check(c.env.TEST_POPUP and next(cdb.npcCatalog) ~= nil and c.Character().completed ~= nil,
        "catalog: clear asks for confirmation before wiping")
    local popup = c.env.TEST_POPUP and c.env.StaticPopupDialogs[c.env.TEST_POPUP.key]
    check(popup and popup.button1 == T("SETTINGS.CLEAR_CATALOG_ACCEPT") and c.env.TEST_POPUP.text == T("SETTINGS.CLEAR_CATALOG_CONFIRM"),
        "catalog: confirmation uses the localized text")
    if popup then popup.OnAccept(nil, c.env.TEST_POPUP.data) end
    local anyCompleted = false
    for _, data in pairs(cdb.characterData) do if data.completed then anyCompleted = true end end
    check(next(cdb.npcCatalog) == nil and not anyCompleted and c.Character().blocked ~= nil,
        "catalog: confirmed clear wipes catalog and completion records, keeps rules")

    -- Caps: least recently seen quests and NPCs are dropped.
    local clock = 1000
    c.env.time = function() clock = clock + 1; return clock end
    c.yni.NPCCatalog.limits = { quests = 3, npcs = 2 }
    for id = 1101, 1104 do
        c.Menu({ { id = id, title = "Cap " .. id } })
        c.Open("Creature-0-4800-0-12-6001-0000AAAA01", "Capper")
        c.Close()
    end
    local capped = cdb.npcCatalog["npc:6001"]
    check(capped and capped.quests[1101] == nil and capped.quests[1102] and capped.quests[1104], "catalog: per-NPC quest cap drops the oldest")
    for _, npc in ipairs({ "6002", "6003" }) do
        c.Menu({ { id = 1200 + tonumber(npc), title = "N" .. npc } })
        c.Open("Creature-0-4800-0-12-" .. npc .. "-0000AAAA01", "N" .. npc)
        c.Close()
    end
    local npcs = 0
    for _ in pairs(cdb.npcCatalog) do npcs = npcs + 1 end
    check(npcs == 2 and cdb.npcCatalog["npc:6001"] == nil and cdb.npcCatalog["npc:6003"], "catalog: NPC cap drops the least recently seen NPC")
    check(not c.handle.errorReported and #c.env.TEST_ERRORS == 0, "catalog: no Lua errors")
end

-- Service windows as hosts (user report 2026-12-02): an innkeeper whose
-- saved priority opens the merchant closed the gossip and the panel with it.
local function SavedRows(handle)
    local result = {}
    for _, child in ipairs(handle:GetContent().children) do
        if child.kind == "missing" and child:IsShown() then result[#result + 1] = child end
    end
    return result
end

local function RunServices(client, check)
    local NPC_INN = "Creature-0-4800-0-12-8800-0000EEEE01"
    local s = Session(Boot(client))
    local env, yni, T, result = s.env, s.yni, s.T, s.result
    local handle, gap = s.handle, s.Core.UITheme.Geometry.attached.hostGap
    local merchant, gossip = env.MerchantFrame, env.GossipFrame
    local function AboveCorner(host)
        local p = handle.button.points[1]
        return handle.button:IsShown() and handle:GetHost() == host and p and p[1] == "BOTTOMRIGHT" and p[2] == host
            and p[3] == "TOPRIGHT" and p[4] == 0 and p[5] == gap
    end
    check(handle.spec.hosts[4] == "MerchantFrame" and handle.spec.hosts[5] == "BankFrame"
        and handle.spec.hosts[6] == "ClassTrainerFrame" and handle.spec.hosts[7] == "TaxiFrame"
        and handle.spec.hosts[8] == "FlightMapFrame" and handle.spec.hosts[9] == "AuctionHouseFrame"
        and handle.spec.hosts[10] == "AuctionFrame", "services: native service windows are hosts")

    -- First visit: quest + shop + innkeeper; save 「商店」 as priority 1.
    s.Menu({ { id = 811, title = "Inn Errand" } })
    env.TEST_OPTIONS = { { id = 9001, name = "Let me browse your goods.", icon = 132060 },
        { id = 9002, name = "Make this inn your home.", icon = 132052 } }
    s.Open(NPC_INN, "Innkeeper")
    local vendor
    for _, option in ipairs(yni.NPCInteraction.GetOptions()) do if option.type == "vendor" then vendor = option end end
    check(vendor and yni.NPCChoices.Add("npc:8800", { kind = "option", option = vendor }), "services: shop saved as priority 1")
    s.Close()
    env.TEST_SELECTED = {}

    -- Next visit: the priority opens the merchant; the gossip closes in the
    -- same frame.
    s.Open(NPC_INN, "Innkeeper")
    check(#env.TEST_SELECTED == 1 and env.TEST_SELECTED[1] == 9001, "services: saved priority selects the shop")
    gossip:Hide()
    result.Event("GOSSIP_CLOSED")
    merchant:Show()
    result.Event("MERCHANT_SHOW")
    result.Flush()
    check(yni.NPCInteraction.HasNPC() and yni.NPCInteraction.IsAvailable() and yni.NPCInteraction.GetService() == "vendor",
        "merchant after gossip keeps the NPC context")
    check(AboveCorner(merchant), "button shows above MerchantFrame's top-right corner")
    check(handle:IsExpanded() and handle:GetPanel():IsShown() and handle:GetPanel().title:GetText() == "Innkeeper",
        "panel stays open beside the merchant with the NPC title")
    check(RowFor(handle, 811) ~= nil and s.Status(811) == T("NPC.STATUS_NOT_TAKEN"), "merchant panel lists the NPC's quests")
    local saved = SavedRows(handle)
    check(#saved == 1 and saved[1].fullText == T("NPC.SAVED_ENTRY", "Let me browse your goods.")
        and saved[1].auto.rank == 1, "merchant panel lists the saved priority as 「已保存：…」 with its rank")
    saved[1]:GetScript("OnEnter")(saved[1])
    check(TooltipText(env):find(T("NPC.TOOLTIP_SAVED_SERVICE"), 1, true) ~= nil, "saved row tooltip explains the service window")
    saved[1]:GetScript("OnLeave")(saved[1])
    check(#env.TEST_SELECTED == 1 and env.TEST_PICKED == nil, "automation does not act on the service window")
    merchant:Hide()
    result.Event("MERCHANT_CLOSED")
    s.env.TEST_NPC_GUID, s.env.TEST_NPC_NAME = nil, nil
    result.Flush()
    check(not handle.button:IsShown() and not handle:GetPanel():IsShown() and not yni.NPCInteraction.IsAvailable()
        and yni.NPCInteraction.GetService() == nil, "MERCHANT_CLOSED ends the interaction and closes the panel")
    result.Event("PLAYER_ENTERING_WORLD", false, false)

    -- Shortcut path: the merchant opens without any gossip this interaction.
    env.TEST_NPC_GUID, env.TEST_NPC_NAME = NPC_INN, "Innkeeper"
    merchant:Show()
    result.Event("MERCHANT_SHOW")
    check(AboveCorner(merchant) and handle:IsExpanded(), "direct merchant without gossip shows the button and panel")
    saved = SavedRows(handle)
    check(RowFor(handle, 811) ~= nil and #saved == 1 and saved[1].auto.rank == 1,
        "direct merchant lists catalog quests and the saved priority")
    -- A host OnHide hook dropped by a skin: the close event alone ends it.
    merchant.shown = false
    result.Event("MERCHANT_CLOSED")
    env.TEST_NPC_GUID, env.TEST_NPC_NAME = nil, nil
    result.Flush()
    check(not handle.button:IsShown() and not handle:GetPanel():IsShown(), "MERCHANT_CLOSED closes the panel without the hide hook")
    result.Event("PLAYER_ENTERING_WORLD", false, false)

    -- Bank, trainer and flight map: one case each.  The bank opens before
    -- the gossip's close event (the window must count as the interaction);
    -- the trainer opens after the gossip close already settled (resume
    -- within the window); the flight map opens directly.
    local cases = {
        { "BankFrame", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "banker", "before" },
        { "ClassTrainerFrame", "TRAINER_SHOW", "TRAINER_CLOSED", "trainer", "after" },
        { "TaxiFrame", "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "taxi" },
        { "AuctionHouseFrame", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "auction", "after" },
        { "AuctionFrame", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "auction" },
    }
    for _, case in ipairs(cases) do
        local frameName, openEvent, closeEvent, kind, order = case[1], case[2], case[3], case[4], case[5]
        local host = env[frameName]
        s.Menu({})
        env.TEST_OPTIONS = {}
        if order then
            s.Open(NPC_INN, "Innkeeper")
        else
            env.TEST_NPC_GUID, env.TEST_NPC_NAME = NPC_INN, "Innkeeper"
        end
        if order == "before" then
            host:Show()
            result.Event(openEvent)
            gossip:Hide()
            result.Event("GOSSIP_CLOSED")
            result.Flush()
        else
            if order == "after" then
                gossip:Hide()
                result.Event("GOSSIP_CLOSED")
                result.Flush()
            end
            host:Show()
            result.Event(openEvent)
            result.Flush()
        end
        check(AboveCorner(host) and handle:IsExpanded() and yni.NPCInteraction.GetService() == kind
            and RowFor(handle, 811) ~= nil and #SavedRows(handle) == 1, frameName .. " is a panel host with the NPC content")
        host:Hide()
        result.Event(closeEvent)
        env.TEST_NPC_GUID, env.TEST_NPC_NAME = nil, nil
        result.Flush()
        check(not handle.button:IsShown() and not handle:GetPanel():IsShown(), closeEvent .. " closes the panel")
        result.Event("PLAYER_ENTERING_WORLD", false, false)
    end
    -- The service shortcut consumes the only live option on an otherwise empty banker.
    local banker = "Creature-0-4800-0-12-43819-0000EEEE02"
    local bank = env.BankFrame
    env.TEST_OPTIONS = { { id = 87822, name = "我想要查看一下我的储物箱。", icon = 132050 } }
    env.TEST_SELECTED = {}
    s.Open(banker, "柯尔斯蒂·韦斯特米尔")
    check(env.TEST_SELECTED[1] == 87822 and handle:IsExpanded(), "bank option is selected while its gossip panel is available")
    bank:Show()
    result.Event("BANKFRAME_OPENED")
    gossip:Hide()
    result.Event("GOSSIP_CLOSED")
    result.Flush()
    check(bank:IsShown() and yni.NPCInteraction.GetService() == "banker"
        and not handle.button:IsShown() and not handle:GetPanel():IsShown(),
        "empty NPC panel and button hide after the bank shortcut")
    bank:Hide()
    result.Event("BANKFRAME_CLOSED")
    s.Close()
    s.Open(banker, "柯尔斯蒂·韦斯特米尔")
    check(handle:IsExpanded() and handle:GetPanel():IsShown(), "the next gossip still uses the saved expansion default")
    s.Close()
    check(not handle.errorReported and #env.TEST_ERRORS == 0, "services: no Lua errors")
end

local function Run(client)
    local checker = Harness.Checker("NPCPanel " .. client)
    local check = checker.Check
    local result = Boot(client)
    local env, yni, Core = result.env, result.env.YNI, result.Core
    local T = yni.T
    local gossip, quest = env.GossipFrame, env.QuestFrame

    local function Talk(guid, name)
        env.TEST_NPC_GUID, env.TEST_NPC_NAME = guid, name
    end
    local function OpenGossip(guid, name)
        Talk(guid, name)
        gossip:Show()
        result.Event("GOSSIP_SHOW")
    end
    local function CloseGossip()
        gossip:Hide()
        result.Event("GOSSIP_CLOSED")
        Talk(nil, nil)
        result.Flush()
    end
    local function StatusOf(handle, id)
        local row = RowFor(handle, id)
        return row and row.status:GetText()
    end

    check(yni.initialized and registerCalls == 1, "initialized and panel registered once")
    check(yni.Initialize() and registerCalls == 1, "repeat Initialize does not register again")
    yni.NPCPanel.Initialize()
    local handle = Core.AttachedPanel:Get(PANEL_ID)
    check(handle and yni.NPCPanel.GetHandle() == handle and registerCalls == 1, "panel handle is stable")
    -- Step 4 (plan §3.1 item 4): the panel follows the NPC dialog, no keep.
    check(handle.spec.keepOnHostHide == nil and handle.spec.addonName == "YiboNPCInteract"
        and handle.spec.hosts[1] == "GossipFrame" and handle.spec.hosts[2] == "QuestFrame"
        and handle.spec.icon:find("^Interface\\AddOns\\YiboNPCInteract\\Media\\") ~= nil, "registration declares hosts and icon without keep")
    check(not handle.button:IsShown(), "no button without an interaction")

    -- Gossip with available + active quests; one quest is blocked and the live
    -- list is filtered by another layer: the panel still reads the native list.
    env.TEST_LOG = { { id = 102, title = "Active One" }, { id = 103, title = "Ready One", complete = true } }
    env.TEST_AVAILABLE = { { id = 101, title = "Offer One" }, { id = 104, title = "Blocked Offer" } }
    env.TEST_ACTIVE = { { id = 102, title = "Active One" }, { id = 103, title = "Ready One", complete = true } }
    yni.AddBlock(104, "char", "Blocked Offer")
    yni.SetProcessingOption("autoReject", true)
    local native = env.C_GossipInfo.GetAvailableQuests
    env.C_GossipInfo.GetAvailableQuests = function()
        local list = {}
        for _, row in ipairs(native()) do if not yni.IsQuestBlocked(row.questID) then list[#list + 1] = row end end
        return list
    end
    OpenGossip(NPC_A, "Quartermaster")
    check(handle.button:IsShown() and handle:GetHost() == gossip, "button shows beside GossipFrame with an NPC")
    -- Intentionally changed 2026-12-02 (Core attached-panel placement): the
    -- button sits above the host's top-right corner (was TOPLEFT -> TOPRIGHT).
    check(handle.button.points[1][2] == gossip and handle.button.points[1][1] == "BOTTOMRIGHT"
        and handle.button.points[1][3] == "TOPRIGHT", "button anchored above the host's top-right corner")
    -- Step 4 (plan §3.1 item 5): the default "keep last state" starts open.
    check(handle:IsExpanded() and handle:GetPanel():IsShown(), "default expansion opens the panel")
    check(handle:GetPanel().title:GetText() == "Quartermaster", "title is the NPC name")
    local rows = Rows(handle)
    check(#rows == 4, "gossip available + active rows listed")
    check(StatusOf(handle, 101) == T("NPC.STATUS_NOT_TAKEN") and StatusOf(handle, 102) == T("NPC.STATUS_ACTIVE")
        and StatusOf(handle, 103) == T("NPC.STATUS_COMPLETE"), "available/active/complete statuses")
    local available = RowFor(handle, 101)
    check(available.statusColor == Core.UITheme.Colors.accent and RowFor(handle, 102).statusColor == Core.UITheme.Colors.muted
        and RowFor(handle, 103).statusColor == Core.UITheme.Colors.success, "status colours use Theme tokens")
    local blocked = RowFor(handle, 104)
    check(blocked and blocked.character:GetChecked() and not blocked.global:GetChecked(), "blocked quest listed unfiltered and ticked")
    check(#env.C_GossipInfo.GetAvailableQuests() == 1, "live list was filtered while the panel kept the native list")
    env.C_GossipInfo.GetAvailableQuests = native
    check(available.name:GetText() == "Offer One" and available.questTitle == "Offer One", "quest name shown")
    available:GetScript("OnEnter")(available)
    local lines = env.GameTooltip.lines or {}
    local tooltip = {}
    for _, line in ipairs(lines) do tooltip[#tooltip + 1] = tostring(line.text) end
    tooltip = table.concat(tooltip, "|")
    -- 2026-12-02 status merge: 可接 is 未接 plus the tooltip line 本次可接.
    check(tooltip:find("Offer One", 1, true) and tooltip:find("ID: 101", 1, true)
        and tooltip:find(T("NPC.STATUS_NOT_TAKEN"), 1, true) and tooltip:find(T("NPC.TOOLTIP_OFFERED"), 1, true),
        "row tooltip has full name, ID, status and 本次可接")
    available:GetScript("OnLeave")(available)

    -- Ticking both scopes goes through the rule API and persists.
    Click(available.character)
    local db = yni.GetDatabase()
    local character = db.characterData[yni.GetCurrentCharacterID()]
    check(character.blocked[101] == true and not db.globalBlocked[101], "character tick stores a character rule")
    check(RowFor(handle, 101).character:GetChecked(), "character checkbox refreshed after rule change")
    Click(RowFor(handle, 101).global)
    check(db.globalBlocked[101] == true and RowFor(handle, 101).global:GetChecked(), "global tick stores a global rule")
    check(yni.GetQuestName(101) == "Offer One", "rule remembers the quest title")
    Click(RowFor(handle, 101).character)
    check(not character.blocked[101] and db.globalBlocked[101] and not RowFor(handle, 101).character:GetChecked(),
        "unticking character removes only that scope")
    Click(RowFor(handle, 101).global)
    check(not db.globalBlocked[101] and not RowFor(handle, 101).global:GetChecked(), "unticking global removes it")
    yni.AddBlock(102, "global", "Active One")
    check(RowFor(handle, 102).global:GetChecked(), "rule added elsewhere refreshes the open panel")
    yni.RemoveBlock(102, "global")
    check(not RowFor(handle, 102).global:GetChecked(), "rule removed elsewhere refreshes the open panel")
    local before, childCount = #Rows(handle), #handle:GetContent().children
    for _ = 1, 3 do result.Event("GOSSIP_SHOW") end
    check(#Rows(handle) == before and #handle:GetContent().children == childCount, "repeated renders reuse rows")

    if client == "Forever" then
        env.TEST_AVAILABLE[#env.TEST_AVAILABLE + 1] = { id = 6502, title = "Drakefire Amulet" }
        result.Event("GOSSIP_SHOW")
        local protected = RowFor(handle, 6502)
        env.TEST_POPUP = nil
        Click(protected.global)
        check(env.TEST_POPUP and not db.globalBlocked[6502] and not RowFor(handle, 6502).global:GetChecked(),
            "protected quest asks for confirmation before the rule")
        env.StaticPopupDialogs[env.TEST_POPUP.key].OnAccept(nil, env.TEST_POPUP.data)
        check(db.globalBlocked[6502] == true and RowFor(handle, 6502).global:GetChecked(), "confirmed protected rule ticks after confirm")
        Click(RowFor(handle, 6502).global)
        check(not db.globalBlocked[6502], "protected rule removed without confirmation")
        table.remove(env.TEST_AVAILABLE)
        result.Event("GOSSIP_SHOW")
    end

    -- Status follows QUEST_ACCEPTED and turn-in.
    table.insert(env.TEST_LOG, { id = 101, title = "Offer One" })
    result.Event("QUEST_ACCEPTED", 101)
    result.Flush()
    check(StatusOf(handle, 101) == T("NPC.STATUS_ACTIVE"), "accepted quest becomes accepted")
    env.TEST_FIND(101).complete = true
    result.Event("QUEST_LOG_UPDATE")
    result.Flush()
    check(StatusOf(handle, 101) == T("NPC.STATUS_COMPLETE"), "completed objectives become ready after log update")
    table.remove(env.TEST_LOG, #env.TEST_LOG)
    result.Event("QUEST_TURNED_IN", 101, 0, 0)
    result.Flush()
    -- 2026-12-02 (plan §3.2): the NPC catalog keeps the turned-in quest as
    -- 已完成 instead of dropping it (was: "turned-in quest leaves the list").
    -- Forever also keeps the protected quest 6502 seen above as a catalog row.
    local extra = client == "Forever" and 1 or 0
    check(StatusOf(handle, 101) == T("NPC.STATUS_DONE") and #Rows(handle) == 4 + extra, "turned-in quest stays listed as completed")

    -- Gossip -> detail of the same NPC keeps the menu; closing keeps the panel.
    env.TEST_DETAIL = { id = 104, title = "Blocked Offer" }
    gossip:Hide()
    result.Event("GOSSIP_CLOSED")
    quest:Show()
    result.Event("QUEST_DETAIL")
    result.Flush()
    check(#Rows(handle) == 4 + extra and handle:GetHost() == quest and handle.button:IsShown(), "detail from the menu keeps the NPC list")
    quest:Hide()
    result.Event("QUEST_FINISHED")
    Talk(nil, nil)
    result.Flush()
    -- Step 4: the panel closes with the dialog; the context stays in memory.
    check(not handle:IsDetached() and not handle:GetPanel():IsShown()
        and yni.NPCInteraction.HasNPC(), "host hide closes the panel and keeps the context")
    table.insert(env.TEST_LOG, { id = 104, title = "Blocked Offer" })
    result.Event("QUEST_ACCEPTED", 104)
    result.Flush()
    local accepted
    for _, row in ipairs(yni.NPCInteraction.GetRows()) do if row.id == 104 then accepted = row.status end end
    check(accepted == "active", "context updates status after QUEST_ACCEPTED")
    table.remove(env.TEST_LOG)

    -- Another NPC opening a single quest detail replaces the context.
    env.TEST_DETAIL = { id = 201, title = "Single Detail" }
    Talk(NPC_B, "Courier")
    quest:Show()
    result.Event("QUEST_DETAIL")
    check(not handle:IsDetached() and handle:IsExpanded() and #Rows(handle) == 1 and RowFor(handle, 201)
        and StatusOf(handle, 201) == T("NPC.STATUS_NOT_TAKEN"), "single QUEST_DETAIL of a new NPC shows only that quest")
    check(handle:GetPanel().title:GetText() == "Courier" and yni.NPCInteraction.GetNPC().npcID == 2002
        and yni.NPCInteraction.GetNPC().single, "new NPC context replaced the old one")
    quest:Hide()
    result.Event("QUEST_FINISHED")
    Talk(nil, nil)
    result.Flush()

    -- Greeting path (QuestFrame), including active quests by ID.
    env.TEST_LOG = { { id = 302, title = "Greeting Active", complete = true } }
    env.TEST_AVAILABLE = { { id = 301, title = "Greeting Offer" } }
    env.TEST_ACTIVE = { { id = 302, title = "Greeting Active", complete = true } }
    Talk(NPC_A, "Quartermaster")
    quest:Show()
    result.Event("QUEST_GREETING")
    -- 2026-12-02: the earlier catalog quests of this NPC (101-104) are listed
    -- too (was: exactly 2 rows).
    check(#Rows(handle) == 6 + extra and StatusOf(handle, 301) == T("NPC.STATUS_NOT_TAKEN")
        and StatusOf(handle, 302) == T("NPC.STATUS_COMPLETE"), "QUEST_GREETING lists available and active quests")
    quest:Hide()
    result.Event("QUEST_FINISHED")
    Talk(nil, nil)
    result.Flush()

    -- A different spawn of the same creature is the same NPC; after the
    -- interaction ended a new one starts fresh.
    env.TEST_AVAILABLE, env.TEST_ACTIVE = { { id = 401, title = "Fresh" } }, {}
    OpenGossip(NPC_A2, "Quartermaster")
    -- 2026-12-02: the live list starts fresh; earlier offers of this NPC stay
    -- as catalog rows that are no longer 可接 (was: exactly 1 row).
    check(StatusOf(handle, 401) == T("NPC.STATUS_NOT_TAKEN") and StatusOf(handle, 301) == T("NPC.STATUS_NOT_TAKEN"),
        "new interaction starts a fresh list")
    CloseGossip()
    check(not handle:GetPanel():IsShown() and yni.NPCInteraction.HasNPC(), "panel closes with the dialog")
    gossip:Show()
    check(not handle.button:IsShown() and not handle:GetPanel():IsShown(), "ended interaction offers no button on a dialog without an NPC")
    gossip:Hide()
    Core.Events:Fire("CHARACTER_ID_CHANGED", "Player-0-OLD", yni.GetCurrentCharacterID())
    check(not yni.NPCInteraction.HasNPC() and not handle:GetPanel():IsShown(), "CHARACTER_ID_CHANGED clears the context")

    OpenGossip(NPC_A, "Quartermaster")
    check(handle:IsExpanded() and RowFor(handle, 401) ~= nil, "expansion preference reopens the panel on the next NPC")
    CloseGossip()
    result.Event("PLAYER_ENTERING_WORLD", false, false)
    result.Flush()
    check(not yni.NPCInteraction.HasNPC() and not handle:GetPanel():IsShown(), "loading screen clears the context")

    -- Generic NPC without quests: button shown, empty text in the panel.
    -- 2026-12-02: a never-seen NPC (NPC_B now has catalog quests).
    env.TEST_AVAILABLE, env.TEST_ACTIVE = {}, {}
    OpenGossip(NPC_C, "Innkeeper")
    check(handle.button:IsShown() and handle:IsExpanded() and #Rows(handle) == 0
        and handle:GetPanel().empty:IsShown() and handle:GetPanel().empty:GetText() == T("NPC.EMPTY"), "generic NPC shows the empty text")
    CloseGossip()
    -- Non-creature interaction: no NPC ID, still handled.
    check(yni.NPCInteraction.ParseNPCID(OBJECT) == nil and yni.NPCInteraction.ParseNPCID(NPC_B) == 2002
        and yni.NPCInteraction.ParseNPCID("Vehicle-0-1-2-3-555-0") == 555 and yni.NPCInteraction.ParseNPCID(nil) == nil,
        "creature ID parsing ignores other GUID kinds")
    env.TEST_AVAILABLE = { { id = 501, title = "Object quest" } }
    OpenGossip(OBJECT, "Wanted Board")
    check(#Rows(handle) == 1 and yni.NPCInteraction.GetNPC().npcID == nil, "non-creature interaction still lists quests")
    CloseGossip()

    -- DialogueUI: native frames stay hidden, DUIQuestFrame is the dialog
    -- (user test 2026-12-01).  The button must attach to it.
    local dui = env.CreateFrame("Frame", "DUIQuestFrame", env.UIParent)
    dui:SetSize(300, 400)
    dui:Hide()
    result.Event("ADDON_LOADED", "DialogueUI")
    result.Flush()
    check(handle.spec.hosts[3] == "DUIQuestFrame", "DialogueUI frame is a declared host")
    env.TEST_AVAILABLE, env.TEST_ACTIVE = { { id = 701, title = "Replacement dialog quest" } }, {}
    Talk(NPC_B, "Innkeeper")
    dui:Show()
    result.Event("GOSSIP_SHOW")
    check(handle.button:IsShown() and handle:GetHost() == dui and StatusOf(handle, 701) == T("NPC.STATUS_NOT_TAKEN"),
        "button and rows show beside DialogueUI's frame")
    dui:Hide()
    result.Event("GOSSIP_CLOSED")
    Talk(nil, nil)
    result.Flush()
    check(not handle.button:IsShown() and not handle:GetPanel():IsShown(), "panel closes with DialogueUI's frame")

    -- DialogueUI GhostCatcher (DialogueUI.lua 2441-2464): OnShow resets the
    -- OnHide script, and hiding sets it to nil.  In WoW, SetScript drops all
    -- HookScript hooks of that handler; model that here.
    function dui:SetScript(name, fn) self.scripts[name] = fn; self.hooks[name] = nil end
    local function DuiOnHide(self) self:SetScript("OnHide", nil) end
    -- Its OnShow script comes from the XML mixin at creation (before any
    -- hook), so only OnHide is replaced at runtime.
    dui.scripts.OnShow = function(self) self:SetScript("OnHide", DuiOnHide) end
    local function DuiCycle(label, closeEvent, wipeWhileHiding)
        dui:SetScript("OnHide", wipeWhileHiding and DuiOnHide or nil)
        Talk(NPC_B, "Innkeeper")
        dui:Show()
        result.Event("GOSSIP_SHOW")
        if not handle:IsExpanded() then handle:Expand() end
        check(handle.button:IsShown() and handle:GetPanel():IsShown() and handle:GetHost() == dui,
            label .. ": panel open beside DialogueUI")
        if not wipeWhileHiding then dui.scripts.OnHide = nil end
        dui:Hide()
        if closeEvent then result.Event(closeEvent) end
        Talk(nil, nil)
        result.Flush()
        check(not handle.button:IsShown() and not handle:GetPanel():IsShown(), label .. ": button and panel close")
    end
    -- Hooks wiped on show: the re-installed OnHide hook alone closes it.
    DuiCycle("hooks wiped on show #1")
    DuiCycle("hooks wiped on show #2")
    -- Hooks wiped while hiding: only the close event can tell.
    DuiCycle("hooks wiped while hiding, GOSSIP_CLOSED #1", "GOSSIP_CLOSED", true)
    DuiCycle("hooks wiped while hiding, QUEST_FINISHED #2", "QUEST_FINISHED", true)
    check(handle.wantExpanded == true, "DialogueUI closes keep the expansion preference")
    -- A close event while the next dialog is already shown changes nothing.
    Talk(NPC_B, "Innkeeper")
    dui:Show()
    result.Event("GOSSIP_SHOW")
    result.Event("QUEST_FINISHED")
    result.Flush()
    check(handle.button:IsShown() and handle:GetPanel():IsShown(), "close event with the dialog still shown keeps the panel")
    dui:Hide(); result.Event("GOSSIP_CLOSED"); Talk(nil, nil); result.Flush()

    -- Disabled panel hides everything.
    yni.NPCPanel.SetEnabled(false)
    OpenGossip(NPC_A, "Quartermaster")
    check(not handle.button:IsShown() and not handle:GetPanel():IsShown(), "disabled panel stays hidden")
    yni.NPCPanel.SetEnabled(true)
    CloseGossip()
    check(not handle.errorReported and #env.TEST_ERRORS == 0, "no render or Lua errors")

    RunCatalog(client, check)
    RunServices(client, check)

    -- English layout uses the English keys.
    local english = Boot(client, "enUS")
    local enHandle = english.Core.AttachedPanel:Get(PANEL_ID)
    english.env.TEST_AVAILABLE = { { id = 601, title = "Offer" } }
    english.env.TEST_NPC_GUID, english.env.TEST_NPC_NAME = NPC_A, "Quartermaster"
    english.env.GossipFrame:Show()
    english.Event("GOSSIP_SHOW")
    -- Step 4: the first-ever default opens the panel without a click.
    check(enHandle:IsExpanded(), "English panel opens by default")
    local enRow = RowFor(enHandle, 601)
    check(enRow and enRow.status:GetText() == "Not taken" and not enHandle.errorReported, "English rows render")

    -- API14 Core (or missing capability) prints the upgrade text and stops.
    for _, variant in ipairs({ "api", "capability" }) do
        local old = Boot(client, "enUS", function(_, Core)
            if variant == "api" then Core.API_VERSION = 14 else Core.Capabilities._items["attached-panel"] = nil end
        end)
        check(not old.env.YNI.initialized and old.counts.RegisterPage == 0
            and not old.Core.AttachedPanel:Get(PANEL_ID)
            and Harness.HasMessage(old.env, { "API 15" }), "older Core (" .. variant .. ") reports upgrade and does not initialize")
    end
    return checker.Report()
end

local ok = true
for _, client in ipairs({ "Mists", "Forever" }) do
    if not Run(client) then ok = false end
end
os.exit(ok and 0 or 1)
