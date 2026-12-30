local YQB = _G.YNI
local Core = _G.YiboCore

-- Shared NPC interaction collector (product plan §3.1 / §3.2).
--
-- Records the quests offered by the NPC the player is talking to, as the
-- client showed them before any blocking: every read goes through
-- YQB.NativeQuestAPI, captured by the target quest-log adapter before the
-- quest handling wrappers are installed.  The interaction context lives in
-- memory only.  It survives the dialog closing (gossip -> quest page
-- switches), is replaced by another NPC, and is cleared on a character
-- change or a loading screen.  Creatures, vehicles and game objects also
-- feed the account-wide NPC catalog (Common/NPCCatalog.lua, plan §3.2); the
-- panel rows merge that catalog with the live menu.  Row status is never
-- stored: it is computed for the current character when the panel asks.
local Interaction = {}
YQB.NPCInteraction = Interaction

local context
local listeners = {}
local frame
-- Quest IDs the client reported as repeatable/daily/weekly this session
-- (menus and quest pages), so a turn-in after the quest left the log is
-- still recognized.
local recurring = {}

local function Native(name)
    local api = YQB.NativeQuestAPI
    return api and type(api[name]) == "function" and api[name] or nil
end

local function Call(name, ...)
    local fn = Native(name)
    if not fn then return nil end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

local function ValidID(id)
    id = tonumber(id)
    return id and id > 0 and id or nil
end

-- Creature and vehicle GUIDs carry the creature ID in the sixth field:
-- Creature-0-[server]-[instance]-[zone]-[npcID]-[spawn].  Other unit kinds
-- (game objects, players for item-started quests) have no NPC ID.
function Interaction.ParseNPCID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

-- "npc" is expected to stay readable while a merchant, bank, trainer or
-- flight map opened by the NPC is shown; every read is guarded.
local function UnitValue(fn, unit)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, unit)
    if ok then return value end
end

local function ReadNPC()
    local guid = UnitValue(UnitGUID, "npc")
    local name = UnitValue(UnitName, "npc")
    if type(guid) ~= "string" or guid == "" then guid = nil end
    if type(name) ~= "string" or name == "" then name = nil end
    if not (guid or name) then return nil end
    -- Item-started quests report the player as "npc": no NPC name to show.
    if guid and guid:match("^Player%-") then name = nil end
    local npcID = Interaction.ParseNPCID(guid)
    -- Spawns of the same creature (or game object) are the same NPC for the
    -- panel; that key is also the persisted catalog key.
    local key, kind, id = YQB.NPCCatalog.KeyForGUID(guid)
    local identity = key or guid or ("name:" .. name)
    return { identity = identity, guid = guid, npcID = npcID, name = name, key = key, kind = kind, id = id }
end

local function Notify()
    for _, callback in ipairs(listeners) do pcall(callback) end
end

local function NewContext(npc)
    return { identity = npc.identity, guid = npc.guid, npcID = npc.npcID, name = npc.name, key = npc.key,
        kind = npc.kind, id = npc.id, rows = {}, byID = {} }
end

-- Repeatable flag from what the client offers: explicit repeatable booleans,
-- and the menu frequency where the target adapter can interpret it.
local function Recurring(repeatable, frequency)
    if repeatable == true or repeatable == 1 then return true end
    if frequency ~= nil and YQB.IsRecurringFrequency then
        local ok, recurring = pcall(YQB.IsRecurringFrequency, frequency)
        if ok and recurring then return true end
    end
    return false
end

local function LiveRecurring(id)
    if not YQB.IsQuestRecurring then return false end
    local ok, recurring = pcall(YQB.IsQuestRecurring, id)
    return ok and recurring == true
end

-- Persists what this NPC offered.  Session-only NPCs (players, unknown GUID
-- kinds) are never stored.
local function RecordCatalog(npc, quests)
    if not npc.key or #quests == 0 then return end
    local list = {}
    for _, quest in ipairs(quests) do
        list[#list + 1] = { id = quest.id, title = quest.title, repeatable = quest.repeatable or LiveRecurring(quest.id) }
    end
    YQB.NPCCatalog.Record({ key = npc.key, name = npc.name, kind = npc.kind, id = npc.id }, list)
end

-- The same open interaction keeps its context (a quest detail opened from
-- the menu keeps the menu).  Another NPC, or a new interaction after the
-- previous one ended, starts a fresh context.
local RESUME_WINDOW = 5

local function ContextFor(npc)
    if context and context.identity == npc.identity then
        -- Reopening the same NPC shortly after accepting or turning in (the
        -- client closes the dialog after each one) keeps the rows, so quests
        -- accepted in this visit stay listed as 已接.
        local recent = context.endedAt and GetTime and (GetTime() - context.endedAt) <= RESUME_WINDOW
        if not context.ended or (recent and context.questChanged) then
            context.ended, context.endedAt, context.questChanged = nil, nil, nil
            context.name = npc.name or context.name
            context.guid = npc.guid or context.guid
            context.closeTicket = nil
            return context
        end
    end
    context = NewContext(npc)
    return context
end

-- Gossip -> quest detail closes one native frame and opens the other in the
-- same frame, in either event order.  The interaction only ends when no
-- dialog is open on the next frame.  A service window opened from the same
-- NPC (merchant, bank, trainer, flight map; user report 2026-12-02: the
-- innkeeper's saved priority opened the merchant and the panel vanished) is
-- part of the interaction too.  Load-on-demand frames may not exist yet;
-- FlightMapFrame only exists on clients that ship it.
Interaction.DIALOG_FRAMES = { "GossipFrame", "QuestFrame", "DUIQuestFrame" }
Interaction.SERVICE_FRAMES = {
    "MerchantFrame", "BankFrame", "ClassTrainerFrame", "TaxiFrame", "FlightMapFrame", "AuctionHouseFrame", "AuctionFrame",
}

local function AnyShown(names)
    for _, name in ipairs(names) do
        local host = _G[name]
        if type(host) == "table" and type(host.IsShown) == "function" and host:IsShown() then return true end
    end
    return false
end

function Interaction.DialogShown() return AnyShown(Interaction.DIALOG_FRAMES) end
function Interaction.ServiceShown() return AnyShown(Interaction.SERVICE_FRAMES) end

local function DialogOpen()
    return Interaction.DialogShown() or Interaction.ServiceShown()
end

-- Service windows: open events start or keep the NPC context; close events
-- take the same next-frame close path as the dialogs.
local SERVICE_OPEN = {
    MERCHANT_SHOW = "vendor", BANKFRAME_OPENED = "banker", TRAINER_SHOW = "trainer", TAXIMAP_OPENED = "taxi",
    AUCTION_HOUSE_SHOW = "auction",
}
local SERVICE_CLOSE = {}
Interaction.SERVICE_CLOSE_EVENTS = { "MERCHANT_CLOSED", "BANKFRAME_CLOSED", "TRAINER_CLOSED", "TAXIMAP_CLOSED", "AUCTION_HOUSE_CLOSED" }
for _, event in ipairs(Interaction.SERVICE_CLOSE_EVENTS) do SERVICE_CLOSE[event] = true end

-- Service events are registered guarded: a client that does not know one
-- of them raises on RegisterEvent, which must not stop the others.
function Interaction.RegisterOptional(target, event)
    return pcall(target.RegisterEvent, target, event) == true
end

local function InteractionClosed()
    if not context then return end
    local ticket = {}
    context.closeTicket = ticket
    local closing = context
    local function Finish()
        if closing.closeTicket ~= ticket then return end
        closing.closeTicket = nil
        if not DialogOpen() then
            closing.ended = true
            closing.endedAt = GetTime and GetTime() or nil
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Finish) else Finish() end
end

-- A service window of this NPC.  Opened from the menu (priority list or
-- 服务直达) it keeps the interaction's context and rows; opened directly (the
-- client skipped the menu) it starts one, so the panel still lists the NPC's
-- catalog quests and saved priority list.  The gossip menu is gone, so its
-- options are dropped: saved entries show as 已保存 rows.  The window's open
-- event may arrive a frame after GOSSIP_CLOSED settled the close; the same
-- NPC within the resume window continues the interaction.
local function ServiceOpened(kind)
    local npc = ReadNPC()
    if not npc then return end
    if context and context.identity == npc.identity and context.ended and context.endedAt and GetTime
        and (GetTime() - context.endedAt) <= RESUME_WINDOW then
        context.ended, context.endedAt = nil, nil
    end
    local target = ContextFor(npc)
    target.service, target.options = kind, {}
    return true
end

local function AddRow(target, id, title, source, activeComplete)
    id = ValidID(id)
    if not id then return end
    local row = target.byID[id]
    if not row then
        row = { id = id }
        target.byID[id] = row
        target.rows[#target.rows + 1] = row
    end
    if type(title) == "string" and title ~= "" then row.title = title end
    -- A quest seen as active stays active until it is turned in.
    if source == "active" or row.source ~= "active" then row.source = source end
    if source == "active" then row.activeComplete = activeComplete == true end
end

-- Unfiltered gossip lists: { id, title } and { id, title, isComplete }.
function Interaction.ReadGossipQuests()
    local available, active = {}, {}
    for _, quest in ipairs(Call("GetAvailableQuests") or {}) do
        local id = type(quest) == "table" and ValidID(quest.questID)
        if id then
            available[#available + 1] = { id = id, title = quest.title, repeatable = Recurring(quest.repeatable, quest.frequency) }
        end
    end
    for _, quest in ipairs(Call("GetActiveQuests") or {}) do
        local id = type(quest) == "table" and ValidID(quest.questID)
        if id then
            active[#active + 1] = { id = id, title = quest.title, isComplete = quest.isComplete == true,
                repeatable = Recurring(quest.repeatable, quest.frequency) }
        end
    end
    return available, active
end

function Interaction.ReadGreetingQuests()
    local available, active = {}, {}
    for index = 1, tonumber(Call("GetNumAvailableQuests")) or 0 do
        local _, frequency, repeatable, _, id = Call("GetAvailableQuestInfo", index)
        id = ValidID(id)
        if id then
            available[#available + 1] = { id = id, title = Call("GetAvailableTitle", index), index = index,
                repeatable = Recurring(repeatable, frequency) }
        end
    end
    -- Without GetActiveQuestID an active greeting row cannot be tied to a
    -- quest ID; such rows are left out rather than guessed from the title.
    if Native("GetActiveQuestID") then
        for index = 1, tonumber(Call("GetNumActiveQuests")) or 0 do
            local id = ValidID(Call("GetActiveQuestID", index))
            local title, isComplete = Call("GetActiveTitle", index)
            if id then active[#active + 1] = { id = id, title = title, isComplete = isComplete == true or isComplete == 1, index = index } end
        end
    end
    return available, active
end

function Interaction.ReadCurrentQuest()
    local id = ValidID(Call("GetQuestID"))
    if not id then return nil end
    return id, Call("GetTitleText")
end

local function CollectList(available, active)
    local npc = ReadNPC()
    if not npc then return end
    local target = ContextFor(npc)
    -- The NPC menu omits quests already accepted from it but not yet
    -- complete; merge instead of replacing so they stay listed as 已接
    -- (user test 2026-12-02).  Rows that are no longer offered and not in
    -- the log (declined or abandoned elsewhere) are dropped.
    local offered = {}
    for _, quest in ipairs(available) do offered[quest.id] = true end
    for _, quest in ipairs(active) do offered[quest.id] = true end
    for index = #target.rows, 1, -1 do
        local row = target.rows[index]
        if not offered[row.id] and not YQB.GetQuestLogState(row.id) then
            target.byID[row.id] = nil
            table.remove(target.rows, index)
        end
    end
    target.single, target.current = nil, nil
    local seen = {}
    for _, quest in ipairs(available) do
        AddRow(target, quest.id, quest.title, "available")
        seen[#seen + 1] = quest
    end
    for _, quest in ipairs(active) do
        AddRow(target, quest.id, quest.title, "active", quest.isComplete)
        seen[#seen + 1] = quest
    end
    for _, quest in ipairs(seen) do if quest.repeatable then recurring[quest.id] = true end end
    RecordCatalog(npc, seen)
    return true
end

-- A quest detail, progress or reward page.  Opened directly (no menu in
-- this interaction) the live context holds only that quest; the panel lists
-- the NPC's catalog behind it with that quest first.
-- Daily completions are session facts, not permanent completion flags.
local daily = {}
function Interaction.ClearDaily()
    daily = {}
    if context then context.dailyPage = nil end
end

local function Positive(fn)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn)
    if ok and type(value) == "number" and value > 0 and value % 1 == 0 then return value end
end

local function Cycle()
    local now = Positive(GetServerTime)
    local remaining = Positive(C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset) or Positive(GetQuestResetTime)
    if now and remaining and remaining <= 90000 then return now + remaining end
end

local function RecordDaily(id)
    local page = context and context.dailyPage
    if not page or page.id ~= id then return end
    context.dailyPage = nil
    local reset = Cycle()
    if not reset or math.abs(reset - page.reset) > 2 or page.character ~= YQB.GetCurrentCharacterID() then return end
    daily[id] = page
end

local function CollectSingle(event)
    local npc = ReadNPC()
    if not npc then return end
    local id, title = Interaction.ReadCurrentQuest()
    local target = ContextFor(npc)
    if #target.rows == 0 then target.single = true end
    if target.single then target.current = id end
    if id then
        AddRow(target, id, title, event == "QUEST_DETAIL" and "available" or "active")
        local isDaily, weekly = Call("QuestIsDaily"), Call("QuestIsWeekly")
        target.dailyPage = nil
        local repeatable = isDaily == true or isDaily == 1 or weekly
        if event == "QUEST_COMPLETE" and target.key and target.npcID and (isDaily == true or isDaily == 1)
            and weekly ~= true and weekly ~= 1 then
            local reset, character = Cycle(), YQB.GetCurrentCharacterID()
            if reset and character then target.dailyPage = { id = id, key = target.key, character = character, reset = reset } end
        end
        -- The log frequency is only readable while the quest is in the log;
        -- remember it for the turn-in that removes it.
        repeatable = repeatable == true or repeatable == 1 or LiveRecurring(id)
        if repeatable then recurring[id] = true end
        RecordCatalog(npc, { { id = id, title = title, repeatable = repeatable } })
    end
    return true
end

local function QuestAccepted(id)
    local row = context and context.byID[ValidID(id) or 0]
    if not row then return false end
    row.source, row.activeComplete = "active", false
    context.questChanged = true
    return true
end

-- Non-repeatable turn-ins are recorded for the current character, whatever
-- NPC took them; repeatable ones keep their status on the live client only.
local function RecordTurnIn(id)
    id = ValidID(id)
    if not id then return false end
    local repeatable = recurring[id] or LiveRecurring(id)
        or YQB.NPCCatalog.IsRepeatable(id, context and context.key)
    return YQB.NPCCatalog.RecordCompletion(id, repeatable)
end

local function QuestTurnedIn(id)
    id = ValidID(id)
    if id then RecordDaily(id) end
    local recorded = RecordTurnIn(id)
    local row = context and id and context.byID[id]
    if not row then return recorded and context ~= nil end
    context.questChanged = true
    -- Turned in: no longer available, accepted or ready for this NPC.  A
    -- repeatable quest returns with the next menu from the client.
    context.byID[id] = nil
    for index = #context.rows, 1, -1 do
        if context.rows[index] == row then table.remove(context.rows, index) end
    end
    return true
end

function Interaction.Clear()
    if not context then return end
    context = nil
    Notify()
end

local pendingLog
local function ScheduleLogRefresh()
    if not context or pendingLog then return end
    local ticket = {}
    pendingLog = ticket
    if not (C_Timer and C_Timer.After) then
        pendingLog = nil
        Notify()
        return
    end
    C_Timer.After(0, function()
        if pendingLog ~= ticket then return end
        pendingLog = nil
        if context then Notify() end
    end)
end

function Interaction.OnEvent(event, ...)
    local changed
    if event == "GOSSIP_SHOW" then
        changed = CollectList(Interaction.ReadGossipQuests())
        -- The menu's gossip options and services (plan §3.4), unfiltered,
        -- for the panel's 对话与服务 section.  Display only.
        if changed and context then context.options, context.service = YQB.NPCChoices.ReadOptions() or {}, nil end
    elseif event == "QUEST_GREETING" then
        changed = CollectList(Interaction.ReadGreetingQuests())
        if changed and context then context.options, context.service = {}, nil end
    elseif SERVICE_OPEN[event] then
        changed = ServiceOpened(SERVICE_OPEN[event])
    elseif SERVICE_CLOSE[event] then
        InteractionClosed()
    elseif event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
        changed = CollectSingle(event)
        if changed and context then context.service = nil end
    elseif event == "QUEST_ACCEPTED" then
        local first, second = ...
        -- Forever passes the quest ID first; older clients pass (logIndex, questID).
        changed = QuestAccepted(second or first)
        ScheduleLogRefresh()
    elseif event == "QUEST_TURNED_IN" then
        changed = QuestTurnedIn(...)
    elseif event == "QUEST_LOG_UPDATE" then
        ScheduleLogRefresh()
    elseif event == "GOSSIP_CLOSED" or event == "QUEST_FINISHED" then
        InteractionClosed()
    elseif event == "PLAYER_ENTERING_WORLD" then
        Interaction.Clear()
    end
    if changed then Notify() end
end

function Interaction.Start()
    if frame then return end
    frame = CreateFrame("Frame")
    for _, event in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
        "GOSSIP_CLOSED", "QUEST_FINISHED", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE",
        "PLAYER_ENTERING_WORLD" }) do
        frame:RegisterEvent(event)
    end
    for event in pairs(SERVICE_OPEN) do Interaction.RegisterOptional(frame, event) end
    for event in pairs(SERVICE_CLOSE) do Interaction.RegisterOptional(frame, event) end
    frame:SetScript("OnEvent", function(_, event, ...) Interaction.OnEvent(event, ...) end)
    Core.Events:Register("CHARACTER_ID_CHANGED", Interaction, function()
        Interaction.ClearDaily()
        Interaction.Clear()
    end)
end

function Interaction.AddListener(callback)
    for _, existing in ipairs(listeners) do if existing == callback then return end end
    listeners[#listeners + 1] = callback
end

function Interaction.HasNPC()
    return context ~= nil
end

-- True while the client exposes an "npc" unit.  The host frame is shown by
-- Blizzard's own handler before this collector sees the dialog event, so the
-- panel button must not wait for the context of the new interaction.
function Interaction.HasInteractionUnit()
    return ReadNPC() ~= nil
end

-- The entry button is offered for the current interaction (or one whose
-- dialog is still switching between gossip and quest frames).  The panel
-- closes with the dialog, so an ended interaction offers nothing.
function Interaction.IsAvailable()
    return ReadNPC() ~= nil or (context ~= nil and not context.ended)
end

function Interaction.GetNPC()
    if not context then return nil end
    return { name = context.name, npcID = context.npcID, guid = context.guid, key = context.key,
        single = context.single == true }
end

-- Gossip options of the current menu (see Common/NPCChoices.ReadOptions).
function Interaction.GetOptions()
    return context and context.options or {}
end

-- Service window kind while the
-- interaction shows one instead of a gossip menu, or nil.
function Interaction.GetService()
    return context and not context.ended and context.service or nil
end

-- Status for the current character.  Live rows (this interaction's menu or
-- quest page): available = offered and not in the log; active = in the log,
-- objectives not done; complete = in the log and done (or flagged complete by
-- the NPC menu).  Otherwise (plan §3.2): done = the client flag or this
-- character's record (a live offer wins: repeatable quests come back);
-- otherDone = not done here but recorded by another character, also when
-- offered now (the tooltip still says 本次可接), so the player can block it;
-- notTaken (未接) = not in the log and not done here, whether offered now or
-- known from the catalog only (merged 2026-12-02; the row's `offered` flag
-- tells them apart).
function Interaction.GetQuestStatus(row)
    local inLog, complete = YQB.GetQuestLogState(row.id)
    if inLog then return complete and "complete" or "active" end
    if row.source == "active" then return row.activeComplete and "complete" or "active" end
    local offered = row.source == "available"
    local done, others = YQB.NPCCatalog.GetCompletion(row.id, row.repeatable)
    if done and not offered then return "done" end
    if not done and #others > 0 then return "otherDone" end
    return "notTaken"
end

local GROUP = { complete = 1, notTaken = 2, active = 3, otherDone = 4, cycle = 5, done = 6, external = 7 }

local function Title(id, title)
    return title or YQB.ReadQuestTitle(id) or YQB.GetQuestName(id)
end

-- Asking contract 7 for 8 schedules a player warning even inside pcall.
-- Negotiate from the TOC, never from the deprecated global or addon version.
local function Connect()
    if not YQB.AutoQuest.IsAddOnLoaded("QuestieDB") then return "SETTINGS.DB_ABSENT" end
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = tonumber(metadata("QuestieDB", "X-Contract-Version"))
    if version ~= 7 and version ~= 8 then return "SETTINGS.DB_INCOMPATIBLE" end
    if not YQB.GetRuntimeSettings().externalQuests then return "SETTINGS.DB_OFF" end
    if type(GetLibQuestieDB) ~= "function" then return "SETTINGS.DB_WAIT" end
    local lib = GetLibQuestieDB(version, "YiboNPCInteract")
    if not lib then return "SETTINGS.DB_WAIT" end
    local npc, quest = lib.Npc, lib.Quest
    if lib.contractVersion ~= version or not npc or not quest or type(npc.Exists) ~= "function"
        or type(npc.questStarts) ~= "function" or type(quest.name) ~= "function"
        or type(npc.GetAllIds) ~= "function" or type(quest.GetAllIds) ~= "function" then
        return "SETTINGS.DB_INCOMPATIBLE"
    end
    -- These are shared read-only indexes. Probe one row, not the entire catalog.
    local n, q = npc.GetAllIds()[1], quest.GetAllIds()[1]
    if not ValidID(n) or not ValidID(q) or npc.Exists(n) ~= true then return "SETTINGS.DB_WAIT" end
    if context and context.npcID and npc.Exists(context.npcID) then n = context.npcID end
    local starts = npc.questStarts(n)
    if starts ~= nil and (type(starts) ~= "table" or (next(starts) and not ValidID(starts[1]))) then
        return "SETTINGS.DB_WAIT"
    end
    local name = quest.name(q)
    if type(name) ~= "string" or name == "" then
        return "SETTINGS.DB_WAIT"
    end
    return "SETTINGS.DB_CONNECTED", lib
end

function Interaction.ExternalStatus()
    local ok, key, lib = pcall(Connect)
    if not ok then return "SETTINGS.DB_WAIT" end
    return key, lib
end

local function ExternalQuests(npcID, listed)
    local _, library = Interaction.ExternalStatus()
    if not library or not library.Npc.Exists(npcID) then return end
    local ids = library.Npc.questStarts(npcID)
    if type(ids) ~= "table" then return end
    local rows = {}
    for index, id in ipairs(ids) do
        if index > 200 then break end
        if type(id) == "number" and id > 0 and id % 1 == 0 and not listed[id] then
            local name = library.Quest.name(id)
            if type(name) == "string" and name ~= "" then rows[id] = name end
        end
    end
    return rows
end

-- Rows = live menu merged with the NPC's catalog.  Order: 可交, 未接 (offered
-- now first), 已接, 其他角色已完成, 已完成; by title within a group.  A
-- directly opened quest page puts its quest first.  Display only: automation
-- never reads these rows.
function Interaction.GetRows()
    local result = {}
    if not context then return result end
    local listed = {}
    local entry = YQB.NPCCatalog.Get(context.key)
    local function Repeatable(id)
        local record = entry and entry.quests[id]
        return recurring[id] == true or (type(record) == "table" and record.repeatable == true)
    end
    local reset = next(daily) and Cycle()
    for id, page in pairs(daily) do
        if not reset or math.abs(page.reset - reset) > 2 or page.character ~= YQB.GetCurrentCharacterID() then daily[id] = nil end
    end
    local function Add(row, title)
        local repeatable = Repeatable(row.id)
        local status = Interaction.GetQuestStatus({ id = row.id, source = row.source, activeComplete = row.activeComplete,
            repeatable = repeatable })
        if row.source == "available" then daily[row.id] = nil end
        if not row.source and daily[row.id] and daily[row.id].key == context.key then status = "cycle" end
        local _, others = YQB.NPCCatalog.GetCompletion(row.id, repeatable)
        result[#result + 1] = { id = row.id, title = Title(row.id, title), status = status, others = others,
            offered = row.source == "available" and (status == "otherDone" or status == "notTaken") or false,
            current = context.current == row.id or nil }
        listed[row.id] = true
    end
    for _, row in ipairs(context.rows) do Add(row, row.title) end
    if entry then
        for id, record in pairs(entry.quests) do
            if not listed[id] and type(record) == "table" then Add({ id = id }, record.title) end
        end
    end
    if YQB.GetRuntimeSettings().externalQuests and context.npcID and type(GetLibQuestieDB) == "function" then
        local ok, leads = pcall(ExternalQuests, context.npcID, listed)
        if ok and leads then
            for id, name in pairs(leads) do
                if not YQB.GetQuestLogState(id) and not YQB.NPCCatalog.IsFlaggedCompleted(id) then
                    result[#result + 1] = { id = id, title = name, status = "external", others = {} }
                end
            end
        end
    end
    table.sort(result, function(a, b)
        if (a.current or false) ~= (b.current or false) then return a.current == true end
        local ga, gb = GROUP[a.status] or 9, GROUP[b.status] or 9
        if ga ~= gb then return ga < gb end
        if a.status == "notTaken" and a.offered ~= b.offered then return a.offered == true end
        local ta, tb = tostring(a.title or ""), tostring(b.title or "")
        if ta ~= tb then return ta < tb end
        return a.id < b.id
    end)
    return result
end
