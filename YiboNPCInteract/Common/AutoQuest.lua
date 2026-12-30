local YQB = _G.YNI
local Core = _G.YiboCore

-- Automatic quest accept and turn-in (product plan §3, §4 rules 1-5, C7, C8,
-- C11, C12).
--
-- Two account-wide switches, both off by default.  Only menus that hold
-- nothing but quests are handled: completable quests are turned in first,
-- then available quests that are not blocked are accepted, one quest at a
-- time through its own detail page.  A quest page opened directly (no menu
-- in this interaction) is handled the same way.  Mixed menus (quests with
-- gossip options or services) are left alone in this step.
--
-- Unresolved choices, money costs and confirmations always stop at the
-- native UI.  Holding Shift when the interaction starts makes it manual.  A
-- loaded automatic accept/turn-in addon makes YNI yield.  Blocking always
-- wins: blocked quests are never selected, accepted or turned in here, and
-- the existing reject/abandon handling is not touched.
local Auto = {}
YQB.AutoQuest = Auto

local MAX_ACTIONS = 24
-- After our own accept or turn-in the client may close the dialog and show
-- the NPC's list again a moment later; the same interaction continues then.
-- The same window bounds how long one selection stays outstanding while its
-- quest page has not arrived yet.
local CONTINUE_WINDOW = 5

local session
local frame
local trace = false

-- ---------------------------------------------------------------------------
-- Guarded client access
-- ---------------------------------------------------------------------------

local function Native(name)
    local api = YQB.NativeQuestAPI
    return type(api) == "table" and type(api[name]) == "function" and api[name] or nil
end

local function Global(name)
    local fn = _G[name]
    return type(fn) == "function" and fn or nil
end

local function Invoke(fn, ...)
    if not fn then return false end
    local ok, a, b = pcall(fn, ...)
    if ok then return true, a, b end
    return false
end

local function Read(fn, ...)
    local ok, a, b = Invoke(fn, ...)
    if ok then return a, b end
end

local function Now()
    local value = Read(Global("GetTime"))
    return tonumber(value) or 0
end

local function After(callback)
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0, callback)
    else
        callback()
    end
end

local function UnitGuid(unit)
    local guid = Read(Global("UnitGUID"), unit)
    if type(guid) == "string" and guid ~= "" then return guid end
end

-- Quest pages name their giver "questnpc" (Blizzard QuestFrame, Questie and
-- Leatrix all read that unit there); after the native GossipFrame closed,
-- "npc" may already be gone when the page arrives.  Shared and escort quests
-- report another player: never automated.
local function NPCGuid()
    local guid = UnitGuid("npc") or UnitGuid("questnpc")
    if guid and not guid:match("^Player%-") then return guid end
end

local function ShiftDown()
    return Read(Global("IsShiftKeyDown")) and true or false
end

-- A dialog, or a service window (merchant, bank, trainer, flight map) opened
-- from the same NPC: both keep the interaction open (2026-12-02).  Frame
-- lists are owned by the shared collector (Common/NPCInteraction.lua).
local function DialogOpen()
    local Interaction = YQB.NPCInteraction
    return Interaction.DialogShown() or Interaction.ServiceShown()
end

local function CurrentQuestID()
    local id = tonumber(Read(Native("GetQuestID") or Global("GetQuestID")))
    return id and id > 0 and id or nil
end

local function NotifyPanel()
    if YQB.NPCPanel and YQB.NPCPanel.Refresh then pcall(YQB.NPCPanel.Refresh) end
end

-- ---------------------------------------------------------------------------
-- Debug trace (/yni debug, session only)
-- ---------------------------------------------------------------------------

-- One compact chat line per decision.  Keys are fixed localized texts under
-- DEBUG.*; arguments are quest IDs, counts and short state codes only.  A
-- reason argument given as { key, detail } is resolved to its DEBUG.* text
-- here, so nothing is formatted while the trace is off.
local function Trace(key, ...)
    if not trace then return end
    local args = { ... }
    for index = 1, select("#", ...) do
        local value = args[index]
        if type(value) == "table" then
            local ok, text = pcall(YQB.T, "DEBUG." .. tostring(value[1]), value[2])
            args[index] = ok and text or tostring(value[1])
        end
    end
    local ok, line = pcall(YQB.T, "DEBUG." .. key, unpack(args, 1, select("#", ...)))
    if not ok or type(line) ~= "string" then return end
    local prefix = YQB.T("DEBUG.PREFIX")
    if Core and Core.Print then
        Core:Print(prefix .. line)
    elseif DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(prefix .. line)
    end
end

function Auto.SetTrace(enabled)
    trace = enabled == true
    return trace
end

function Auto.IsTracing()
    return trace
end

-- ---------------------------------------------------------------------------
-- Third-party automation (plan §3.3, C7)
-- ---------------------------------------------------------------------------

-- Known automatic accept/turn-in addons.  A loaded addon is treated as
-- active unless a read-only probe of its live options says its automation is
-- off.  Nothing of the other addon is changed.
local function OptionFlag(value)
    if value == true or value == "On" or value == 1 then return true end
    if value == false or value == "Off" or value == 0 then return false end
end

local THIRD_PARTY = {
    -- !Pig ships auto accept/turn-in off (Config/Default.lua) and stores the
    -- live switches in PIGA.Interaction.AutoJierenwu / AutoJiaorenwu.
    { addon = "!Pig", label = "!Pig", active = function()
        local db = _G.PIGA
        local interaction = type(db) == "table" and db.Interaction
        if type(interaction) ~= "table" then return nil end
        local accept, turnIn = OptionFlag(interaction.AutoJierenwu), OptionFlag(interaction.AutoJiaorenwu)
        if accept == nil and turnIn == nil then return nil end
        return accept == true or turnIn == true
    end },
    -- NDui QuickQuest: C.db.Misc.AutoQuest (Plugins/QuickQuest.lua:22-24);
    -- C = ns[2] exported as _G.NDui (Init.lua:140); C.db is NDuiDB or the
    -- active NDuiPDB profile (Core/GUI.lua:666/672).
    { addon = "NDui", label = "NDui QuickQuest", active = function()
        local ns = _G.NDui
        local config = type(ns) == "table" and ns[2]
        local db = type(config) == "table" and config.db
        local misc = type(db) == "table" and db.Misc
        if type(misc) == "table" then return OptionFlag(misc.AutoQuest) end
    end },
    -- Questie: profile.autoAccept.enabled / profile.autocomplete
    -- (Modules/Auto/AutoQuesting.lua:16,61).
    { addon = "Questie", label = "Questie", active = function()
        local questie = _G.Questie
        local profile = type(questie) == "table" and type(questie.db) == "table" and questie.db.profile
        if type(profile) ~= "table" then return nil end
        local acceptTable = type(profile.autoAccept) == "table" and profile.autoAccept or nil
        local accept = acceptTable and OptionFlag(acceptTable.enabled) or nil
        local complete = OptionFlag(profile.autocomplete)
        if accept == nil and complete == nil then return nil end
        return accept == true or complete == true
    end },
    { addon = "Leatrix_Plus", label = "Leatrix Plus", active = function()
        local db = _G.LeaPlusDB
        if type(db) == "table" then return OptionFlag(db.AutomateQuests) end
    end },
    { addon = "Blitz", label = "Blitz" },
}

local function IsLoaded(addonName)
    if type(C_AddOns) == "table" and type(C_AddOns.IsAddOnLoaded) == "function" then
        return Read(C_AddOns.IsAddOnLoaded, addonName) == true
    end
    return Read(Global("IsAddOnLoaded"), addonName) == true
end
-- Shared with the Mists compatibility list (Mists/QuestHandling.lua).
Auto.IsAddOnLoaded = IsLoaded

local function FirstActive(list)
    for _, entry in ipairs(list) do
        if IsLoaded(entry.addon) then
            local active
            if entry.active then
                local ok, result = pcall(entry.active)
                if ok then active = result end
            end
            if active ~= false then return entry.label end
        end
    end
end

-- Label of the first loaded and active automatic accept/turn-in addon, or nil.
function Auto.GetYield()
    return FirstActive(THIRD_PARTY)
end

-- Automatic gossip selection of other addons (plan §3.4, §7.1).  Judged
-- separately from the quest yield: it only stops YNI's gossip options and
-- services (saved option choices and 服务直达), never its quest handling.
local function NDuiQuickQuest()
    local ns = _G.NDui
    local config = type(ns) == "table" and ns[2]
    local db = type(config) == "table" and config.db
    local misc = type(db) == "table" and db.Misc
    if type(misc) == "table" then return OptionFlag(misc.AutoQuest) end
end

local DIALOGUE_THIRD_PARTY = {
    -- !Pig: PIGA.Interaction.AutoDialogue (Config/Default.lua:50, default
    -- true) selects the only option of a quest-less menu, or the configured
    -- AutoDialogueIndex (General/Interaction/AutoDialogue.lua:81-95).
    { addon = "!Pig", label = "!Pig", active = function()
        local db = _G.PIGA
        local interaction = type(db) == "table" and db.Interaction
        if type(interaction) ~= "table" then return nil end
        return OptionFlag(interaction.AutoDialogue)
    end },
    -- NDui QuickQuest selects the only option of a quest-less menu while
    -- C.db.Misc.AutoQuest is on (Plugins/QuickQuest.lua:50-53, 241-256).
    { addon = "NDui", label = "NDui QuickQuest", active = NDuiQuickQuest },
    -- Leatrix Plus "Automate gossip": LeaPlusDB.AutomateGossip
    -- (Leatrix_Plus.lua:16445/16808); selects the only option with Alt, and
    -- without Alt for its vendor/banker NPC list (Leatrix_Plus.lua:6969-6974,
    -- 7036-7063).
    { addon = "Leatrix_Plus", label = "Leatrix Plus", active = function()
        local db = _G.LeaPlusDB
        if type(db) == "table" then return OptionFlag(db.AutomateGossip) end
    end },
}

-- Label of the first loaded addon whose automatic gossip is on, or nil.
function Auto.GetDialogueYield()
    return FirstActive(DIALOGUE_THIRD_PARTY)
end

-- ---------------------------------------------------------------------------
-- Interaction session
-- ---------------------------------------------------------------------------

local function NewSession(guid)
    return {
        guid = guid, manual = ShiftDown(), actions = 0,
        processed = { turnIn = {}, accept = {} }, done = {},
    }
end

local function NPCLabel(guid)
    local Interaction = YQB.NPCInteraction
    local id = Interaction and Interaction.ParseNPCID and Interaction.ParseNPCID(guid)
    return tostring(id or "-")
end

-- One selected quest whose page has not arrived yet.  It stays outstanding
-- across repeated list events and a closing dialog for CONTINUE_WINDOW
-- seconds; after that it no longer blocks the interaction.
local function Outstanding(current)
    local expected = current.expected
    if not expected then return nil end
    if expected.at and Now() - expected.at > CONTINUE_WINDOW then return nil, expected end
    return expected
end

-- The first dialog frame of an interaction decides whether it is manual.
local function Begin(guid)
    if session and session.guid == guid then
        if not session.ended then
            session.closeTicket = nil
            return session
        end
        -- The NPC's list returning shortly after an accept or turn-in, or the
        -- page of an outstanding selection arriving late, continues the same
        -- interaction.  A manual interaction stays manual; an automatic one
        -- becomes manual if Shift is held now.
        if session.continueUntil and Now() <= session.continueUntil then
            session.ended, session.continueUntil, session.closeTicket, session.questChanged = nil, nil, nil, nil
            -- With one quest left the NPC skips its list and opens that
            -- quest's page directly (user trace 2026-12-02: 6th of 6 quests
            -- reported "page not ours").  Until a list shows again, a page
            -- in the resumed interaction counts as a direct page.
            session.resumedDirect = true
            Trace("SESSION_RESUME")
            if ShiftDown() and not session.manual then
                session.manual = true
                Trace("SESSION_MANUAL")
                NotifyPanel()
            end
            return session
        end
    end
    local manual = session and not session.ended and session.manual
    session = NewSession(guid)
    Trace("SESSION_NEW", NPCLabel(guid))
    if session.manual then Trace("SESSION_MANUAL") end
    if session.manual or manual then NotifyPanel() end
    return session
end

-- Gossip -> quest frame switches close one dialog and open the other in the
-- same frame; the interaction ends only when no dialog is open next frame.
local function Closed()
    local current = session
    if not current or current.ended then return end
    local ticket = {}
    current.closeTicket = ticket
    After(function()
        if current.closeTicket ~= ticket then return end
        current.closeTicket = nil
        if DialogOpen() then return end
        current.ended = true
        if not current.halted and not current.manual and (current.awaiting or Outstanding(current)) then
            -- After our accept/turn-in the list may come back; after our
            -- selection the quest page may arrive once the gossip closed
            -- (user test 2026-12-01).  Both continue this interaction.
            current.continueUntil = Now() + CONTINUE_WINDOW
        end
        -- A manual interaction stays manual when the same NPC's list comes
        -- back right after the player's own accept or turn-in (user test,
        -- 2026-12-01): releasing Shift must not resume automation mid-visit.
        -- A plain close (Esc / goodbye) ends it; the next visit is automatic.
        if current.manual and current.questChanged then current.continueUntil = Now() + CONTINUE_WINDOW end
        if current.continueUntil then
            Trace("CLOSED_CONTINUE", CONTINUE_WINDOW)
        else
            Trace("CLOSED")
        end
        if current.manual and session == current then NotifyPanel() end
    end)
end

function Auto.Clear()
    local manual = session and session.manual
    session = nil
    if manual then NotifyPanel() end
end

-- Why automation does not run for this step, or nil when it may.
local function Blocked(current, step)
    if not current then return "SKIP_NONE" end
    if current.manual then return "SKIP_MANUAL" end
    if current.halted then return "SKIP_HALTED" end
    if current.actions >= MAX_ACTIONS then return "SKIP_LIMIT" end
    local yield = Auto.GetYield()
    if yield then return "SKIP_YIELD", yield end
    if YQB.IsProcessingPaused and YQB.IsProcessingPaused() then return "SKIP_PAUSED" end
    if step == "accept" then
        if not YQB.IsAutoAcceptEnabled() then return "SKIP_OFF_ACCEPT" end
    elseif not YQB.IsAutoTurnInEnabled() then
        return "SKIP_OFF_TURN_IN"
    end
end

local function Interacting()
    local guid = NPCGuid()
    -- Shared and escort quests report another player as "npc"; only the
    -- player's own NPC and object interactions are automated.
    if not guid or guid:match("^Player%-") then return nil end
    return Begin(guid)
end

-- ---------------------------------------------------------------------------
-- Menus
-- ---------------------------------------------------------------------------

local function GossipOptionCount()
    local getOptions = Native("GetGossipOptions")
    if getOptions then
        local options = Read(getOptions)
        if type(options) == "table" then return #options end
        return nil
    end
    local count = tonumber(Read(Native("GetNumGossipOptions") or Global("GetNumGossipOptions")))
    return count
end

local function Select(current, kind, step, quest)
    current.processed[step][quest.id] = true
    current.questHandled = true
    current.actions = current.actions + 1
    current.expected = { id = quest.id, step = step, at = Now() }
    local name
    if kind == "gossip" then
        name = step == "turnIn" and "SelectGossipActiveQuest" or "SelectGossipAvailableQuest"
    else
        name = step == "turnIn" and "SelectActiveQuest" or "SelectAvailableQuest"
    end
    local argument = kind == "gossip" and quest.id or quest.index
    if argument == nil or not Invoke(Native(name), argument) then
        current.expected = nil
        Trace("SELECT_FAILED", quest.id)
        return
    end
    Trace(step == "turnIn" and "SELECT_TURN_IN" or "SELECT_ACCEPT", quest.id)
    return true
end

-- ---------------------------------------------------------------------------
-- Gossip options, services and the per-NPC priority list (plan §3.4, §4)
-- ---------------------------------------------------------------------------

-- Why no gossip option or service may be chosen now, or nil.  `shortcut`:
-- the option is a service picked by 服务直达 (not by a priority entry), so
-- that switch must be on.  The quest yield does not apply here; the
-- dialogue yield does not apply to quests.
local NoticeDialogueYield
local function DialogueBlocked(current, shortcut)
    if current.actions >= MAX_ACTIONS then return "SKIP_LIMIT" end
    local yield = Auto.GetDialogueYield()
    if yield then
        -- Tell the player only when YNI itself would have acted: not paused,
        -- and 服务直达 on for a shortcut service.
        local paused = YQB.IsProcessingPaused and YQB.IsProcessingPaused()
        if not paused and (not shortcut or YQB.IsServiceShortcutEnabled()) then
            NoticeDialogueYield("SKIP_DIALOGUE_YIELD", yield)
        end
        return "SKIP_DIALOGUE_YIELD", yield
    end
    if YQB.IsProcessingPaused and YQB.IsProcessingPaused() then return "SKIP_PAUSED" end
    if shortcut and not YQB.IsServiceShortcutEnabled() then return "SKIP_OFF_SERVICE" end
end

-- One automatic option per interaction (rule 5).  A new gossip layer
-- arrives as another GOSSIP_SHOW of the same open interaction and is left
-- alone.  A service window it opens keeps the interaction open until that
-- window closes too (2026-12-02); nothing is chosen while it is shown.
local TRACE_TYPES = {
    gossip = "TYPE_GOSSIP", vendor = "TYPE_VENDOR", banker = "TYPE_BANKER", trainer = "TYPE_TRAINER",
    auction = "TYPE_AUCTION", taxi = "TYPE_TAXI", binder = "TYPE_BINDER", other = "TYPE_OTHER",
}
-- Only selects the option, which opens the window (shop, bank, trainer,
-- flight map, innkeeper).  Learning, resetting, flight paths, binding and
-- every confirmation stay with the player.
-- Chat notice (2026-12-20 UX): every automatic service or dialogue choice
-- says which rule chose it; the first one of a login also says that Shift
-- skips automation.  Quests are not reported here: the client already
-- prints accepted / completed quests.
local shiftHintShown, yieldNoticeShown = false, {}

local function OptionLabel(option)
    local text = type(option.text) == "string" and option.text ~= "" and option.text or YQB.T("NPC.UNNAMED_OPTION")
    return text
end

local function NoticeChoice(option, traceKey, rank)
    local message
    if traceKey == "SERVICE_OPEN" then
        local key = YQB.NPCChoices.TYPE_LABEL_KEYS[option.type] or "NPC.OPTION_TYPE_OTHER"
        message = YQB.T("NOTICE.SERVICE", YQB.T(key))
    elseif traceKey == "PRIORITY_OPTION" then
        message = YQB.T("NOTICE.PRIORITY", rank or 0, OptionLabel(option))
    else
        message = YQB.T("NOTICE.SINGLE_DIALOGUE", OptionLabel(option))
    end
    if not shiftHintShown then message = message .. " " .. YQB.T("NOTICE.SHIFT_HINT") end
    if YQB.ReportAutomation(message) then shiftHintShown = true end
end

-- Once per login and addon: another addon's auto-dialogue stopped a service
-- or dialogue choice YNI would have made.  The panel state line and the
-- settings note keep showing it; this line only makes it noticeable.
function NoticeDialogueYield(reason, detail)
    if reason ~= "SKIP_DIALOGUE_YIELD" or not detail or yieldNoticeShown[detail] then return end
    if YQB.ReportAutomation(YQB.T("NOTICE.DIALOGUE_YIELDED", detail)) then yieldNoticeShown[detail] = true end
end

local function ChooseOption(current, option, traceKey, rank)
    local key = YQB.NPCCatalog.KeyForGUID(current.guid)
    if not rank and YQB.NPCChoices.AutomaticDisabled(key, option.type) then return end
    current.actions, current.choiceDone = current.actions + 1, true
    if not YQB.NPCChoices.SelectOption(option) then
        Trace("OPTION_FAILED", tostring(option.id or option.index or "-"))
        return
    end
    if not rank then YQB.NPCChoices.AutomaticHit(key, option) end
    NoticeChoice(option, traceKey, rank)
    local typeText = { TRACE_TYPES[option.type] or "TYPE_OTHER" }
    if rank then
        Trace(traceKey, rank, tostring(option.id or option.index or "-"), typeText)
    else
        Trace(traceKey, tostring(option.id or option.index or "-"), typeText)
    end
    return true
end

-- The next quest of a step this interaction may still handle: a completable,
-- unblocked active quest (turnIn) or an unblocked offer (accept), each once.
local function NextQuest(current, step, available, active)
    if step == "turnIn" then
        for _, quest in ipairs(active) do
            if quest.isComplete and not current.processed.turnIn[quest.id] and not YQB.IsQuestBlocked(quest.id) then
                return quest
            end
        end
        return nil
    end
    for _, quest in ipairs(available) do
        if not current.processed.accept[quest.id] and not YQB.IsQuestBlocked(quest.id) then return quest end
    end
end

local function FindQuest(list, id)
    local found, count = nil, 0
    for _, quest in ipairs(list) do
        if quest.id == id then found, count = quest, count + 1 end
    end
    if count == 1 then return found end
    return nil, count
end

-- Rule 2 (选项优先级): one priority entry, judged on this menu.  Returns
-- a runner when the entry matches exactly one item and passes its own
-- conditions; otherwise nil after tracing why it was skipped.
local function PriorityRunner(current, kind, rank, entry, available, active, options)
    if entry.kind == "option" then
        local matches = YQB.NPCChoices.MatchOptions(entry, options)
        if #matches == 0 then return Trace("PRIORITY_MISSING", rank) end
        if #matches > 1 then return Trace("PRIORITY_AMBIGUOUS", rank, #matches) end
        local reason, detail = DialogueBlocked(current, false)
        if reason then return Trace("PRIORITY_SKIP", rank, { reason, detail }) end
        return function() return ChooseOption(current, matches[1], "PRIORITY_OPTION", rank) end
    end
    -- 交付任务 / 接取任务 for this NPC (2026-12-05): every quest of that step,
    -- one at a time.  Unlike a single-quest entry it is not the one automatic
    -- choice of the interaction: the list returning after each quest runs this
    -- entry again until no quest of the step is left, then the next rank (for
    -- example the NPC's shop) decides.  Bounded by the per-quest processed
    -- sets and MAX_ACTIONS.
    local step = YQB.NPCChoices.QuestStep(entry.kind)
    if step then
        local reason, detail = Blocked(current, step)
        if reason then return Trace("PRIORITY_SKIP", rank, { reason, detail }) end
        local quest = NextQuest(current, step, available, active)
        if not quest then return Trace("PRIORITY_MISSING", rank) end
        return function()
            Trace("PRIORITY_MATCH", rank)
            return Select(current, kind, step, quest)
        end
    end
    local id = tonumber(entry.questID)
    local step = entry.kind
    local quest, count = FindQuest(step == "turnIn" and active or available, id)
    if not quest then
        if (count or 0) > 1 then return Trace("PRIORITY_AMBIGUOUS", rank, count) end
        return Trace("PRIORITY_MISSING", rank)
    end
    if step == "turnIn" and not quest.isComplete then return Trace("PRIORITY_NOT_READY", rank, id) end
    if YQB.IsQuestBlocked(id) then return Trace("PRIORITY_BLOCKED", rank, id) end
    local reason, detail = Blocked(current, step)
    if reason then return Trace("PRIORITY_SKIP", rank, { reason, detail }) end
    return function()
        Trace("PRIORITY_MATCH", rank)
        current.choiceDone = true
        return Select(current, kind, step, quest)
    end
end

-- Takes the first entry, in rank order, that can run; true when one ran.
local function HandlePriority(current, kind, list, available, active, options)
    for rank, entry in ipairs(list) do
        local run = not entry.disabled and PriorityRunner(current, kind, rank, entry, available, active, options)
        if run then
            if run() then YQB.NPCChoices.Hit(YQB.NPCCatalog.KeyForGUID(current.guid), entry) end
            return true
        end
    end
    -- Do not re-open a disabled action via single-option or global defaults.
    for _, entry in ipairs(list) do
        if entry.disabled then return true end
    end
    Trace("PRIORITY_NONE", #list)
    return false
end

-- The options of one service kind in this menu: the first one and the count.
local function ServiceOptions(options, kind)
    local service, matches = nil, 0
    for _, option in ipairs(options or {}) do
        if option.type == kind then
            service, matches = option, matches + 1
        end
    end
    return service, matches
end

-- /yni debug: one line per gossip option with the raw client fields, so
-- unrecognised services (e.g. the weapon master) can be reported and added
-- to NPCChoices.ICON_TYPES.  Runs before any skip, Shift included.
local function TraceOptions(kind)
    if not trace or kind ~= "gossip" then return end
    for position, option in ipairs(YQB.NPCChoices.ReadOptions() or {}) do
        local raw = option.raw or {}
        Trace("OPTION_RAW", position, option.text, tostring(raw.id), tostring(raw.icon), tostring(raw.type),
            tostring(raw.flags), tostring(raw.status), tostring(raw.overrideIconID),
            { TRACE_TYPES[option.type] or "TYPE_OTHER" })
    end
end

-- Capture one complete, quest-free menu at a time, never a bare index.
-- Reject legacy, partial and ambiguous menus even during recording.
local function ConfirmationVisible()
    if QuestFrame and QuestFrame.dialog then return true end
    local visible = Global("StaticPopup_Visible")
    if visible then
        for _, name in ipairs({ "CONFIRM_COMPLETE_EXPENSIVE_QUEST", "CONFIRM_ACCEPT_PVP_QUEST", "GOSSIP_CONFIRM" }) do
            local ok, shown = pcall(visible, name)
            if not ok or shown then return true end
        end
    end
    return false
end

local function PathMenu()
    if ConfirmationVisible() then return end
    local available, active = Read(Native("GetAvailableQuests")), Read(Native("GetActiveQuests"))
    if type(available) ~= "table" or next(available) or type(active) ~= "table" or next(active) then return end
    local options = YQB.NPCChoices.ReadOptions()
    if not options or #options == 0 or #options > 32 then return end
    local seen = {}
    for _, option in ipairs(options) do
        if not option.id or seen[option.id] or not option.autoDialogue or option.text == ""
            or option.raw.flags ~= 0 or option.raw.status ~= 0 or option.unsafe then return end
        seen[option.id] = true
    end
    return options
end

local function SameMenu(options, step)
    if type(step) ~= "table" or type(step.menu) ~= "table" or #options ~= #step.menu then return false end
    for i, option in ipairs(options) do
        local saved = step.menu[i]
        if type(saved) ~= "table" or saved.id ~= option.id or saved.text ~= option.text
            or saved.icon ~= option.raw.icon or saved.type ~= option.raw.type or saved.override ~= option.raw.overrideIconID then return false end
    end
    return true
end

function Auto.RecordStep(command, index)
    local current = session
    if not current or current.ended or current.halted or not current.manual or NPCGuid() ~= current.guid then return "CMD.INVALID" end
    if command == "cancel" then current.draft = nil; return "CMD.CANCEL" end
    local key = YQB.NPCCatalog.KeyForGUID(current.guid)
    local options = PathMenu()
    local draft = current.draft or {}
    if not key or not options or not current.gossip or not YQB.NPCInteraction.DialogShown() then return "CMD.INVALID" end
    if command == "save" then
        if #draft < 2 or not SameMenu(options, draft[#draft]) then return "CMD.INVALID" end
        YQB.NPCChoices.SavePath(key, draft)
        current.draft = nil
        return "CMD.SAVED"
    end
    if not options[index] or #draft >= 5 then return "CMD.INVALID" end
    for _, previous in ipairs(draft) do if SameMenu(options, previous) then return "CMD.INVALID" end end
    local step = { menu = {}, target = options[index].id }
    for i, option in ipairs(options) do
        step.menu[i] = { id = option.id, text = option.text, icon = option.raw.icon,
            type = option.raw.type, override = option.raw.overrideIconID }
    end
    draft[#draft + 1] = step
    current.draft = draft
    return "CMD.ADDED"
end

local function FollowPath(current, key, path)
    local options = PathMenu()
    local index = current.pathIndex or 1
    local steps = type(path) == "table" and path.steps
    current.choiceDone, current.halted = true, true
    if not options or not current.gossip or ShiftDown() or DialogueBlocked(current, false)
        or type(steps) ~= "table" or #steps < 2 or #steps > 5 or path.disabled
        or (current.path and current.path ~= path) or not SameMenu(options, steps[index]) then return end
    for _, option in ipairs(options) do
        if option.id == steps[index].target then
            current.path, current.pathIndex = path, index + 1
            current.actions = current.actions + 1
            if YQB.NPCChoices.SelectOption(option) then
                current.halted = index == #steps
                YQB.NPCChoices.Hit(key, path)
                YQB.ReportAutomation(YQB.T("NOTICE.PATH", index, #steps, option.text))
            end
            return
        end
    end
end

local function HandleList(kind)
    local current = Interacting()
    if not current then return end
    current.gossip = kind == "gossip"
    TraceOptions(kind)
    current.listSeen, current.resumedDirect = true, nil
    if current.rewardPending then
        current.rewardList = kind
        return
    end
    current.rewardList = nil
    -- A repeated list for the same interaction (the client may send
    -- GOSSIP_SHOW again before or after our selection) keeps the selection
    -- outstanding: its page is still coming, and a second quest must not be
    -- selected meanwhile (user test 2026-12-01).
    local outstanding, stale = Outstanding(current)
    if outstanding then
        Trace("LIST_WAIT", outstanding.id)
        return
    end
    if stale then Trace("WAIT_EXPIRED", stale.id) end
    current.expected, current.afterTurnIn, current.awaiting = nil, nil, nil
    if current.manual or current.halted then
        Trace("LIST_SKIP", { current.manual and "SKIP_MANUAL" or "SKIP_HALTED" })
        return
    end
    local key = YQB.NPCCatalog.KeyForGUID(current.guid)
    local path = YQB.NPCChoices.Path(key)
    if current.path or (path and not current.choiceDone) then
        if type(path) ~= "table" or (current.path and path.disabled) then current.halted = true; return end
        if not path.disabled then return FollowPath(current, key, path) end
    end
    -- Plan §4 rule 5: after the one automatic choice of this interaction
    -- (a gossip option, a service or the saved quest action) the next layer
    -- is left to the player.
    if current.choiceDone then
        Trace("CHOICE_LAYER")
        return
    end
    local Interaction = YQB.NPCInteraction
    local available, active, options, questOnly
    if kind == "gossip" then
        available, active = Interaction.ReadGossipQuests()
        options = YQB.NPCChoices.ReadOptions()
        -- Clients without readable options: only a count of zero is a
        -- quest-only menu; anything else cannot be judged.
        if options == nil and GossipOptionCount() == 0 then options = {} end
        questOnly = options ~= nil and #options == 0
    else
        available, active = Interaction.ReadGreetingQuests()
        options = {}
        -- Every greeting row must be tied to a quest ID, otherwise the menu
        -- cannot be judged.
        questOnly = (tonumber(Read(Native("GetNumActiveQuests"))) or 0) == #active
            and (tonumber(Read(Native("GetNumAvailableQuests"))) or 0) == #available
    end
    Trace("LIST", { kind == "gossip" and "KIND_GOSSIP" or "KIND_GREETING" }, #available, #active,
        { questOnly and "QUEST_ONLY" or "MIXED" })
    -- Rule 2: the NPC's priority list; the first entry that can run decides
    -- alone.  When none can, continue with the account order and menu defaults.
    local list = key and YQB.NPCChoices.GetList(key) or {}
    if #list > 0 and HandlePriority(current, kind, list, available, active, options) then return end
    if path and path.disabled then return end
    -- Rule 3 (2026-12-05, unified automation priority): walk the account
    -- list (交付任务, 接取任务 and the ranked services, 1 = highest) and run
    -- the first item that can act on this menu.  The default list
    -- { turnIn, accept, <old service ranks> } is the former "quests first,
    -- then ranked services" rule.  Disabled items (switch off, yield, Shift
    -- handled above) are skipped.  A service waits while a quest item ranked
    -- above it still has quests of its kind in the menu, also quests that
    -- cannot run now (not completable, blocked, switch off): the player sees
    -- them instead of a service window.  This keeps a mixed menu with a
    -- blocked or unfinished quest open, as before.
    local quests = #available + #active
    local claimed, serviceGate = {}, false
    for rank, item in ipairs(YQB.GetAutomationOrder()) do
        if YQB.IsAutomationQuestItem(item) then
            local pending = item == "turnIn" and #active or #available
            if pending > 0 then claimed[#claimed + 1] = item end
            local reason, detail = Blocked(current, item)
            if reason then
                if pending > 0 then Trace("ORDER_SKIP", rank, { item == "turnIn" and "ITEM_TURN_IN" or "ITEM_ACCEPT" },
                    { reason, detail }) end
            else
                local quest = NextQuest(current, item, available, active)
                if quest then
                    if not questOnly then Trace("ORDER_QUEST", rank, #(options or {})) end
                    return Select(current, kind, item, quest)
                end
            end
        elseif options and #options > 0 and not serviceGate then
            local service, matches = ServiceOptions(options, item)
            if service then
                -- The dialogue gate (服务直达 off, pause, dialogue yield, limit)
                -- is the same for every service: none can open, and quest
                -- items ranked lower still run (a disabled item is skipped).
                local reason, detail = DialogueBlocked(current, true)
                if reason then
                    serviceGate = true
                    Trace("SERVICE_SKIP", { reason, detail })
                elseif #claimed > 0 then
                    return Trace("SERVICE_WAIT_QUESTS", rank, quests)
                elseif matches > 1 then
                    return Trace("SERVICE_RANK_AMBIGUOUS", matches)
                else
                    return ChooseOption(current, service, "SERVICE_OPEN")
                end
            end
        end
    end
    if serviceGate then return end
    -- No ranked item ran. Apply the default dialogue and service rules.
    if options and quests == 0 and #options > 0 then
        if #options == 1 and options[1].autoDialogue and not current.questHandled
            and YQB.GetRuntimeSettings().autoSingleDialogue then
            local reason, detail = DialogueBlocked(current, false)
            if reason then return Trace("OPTION_PLAIN_SKIP", { reason, detail }) end
            return ChooseOption(current, options[1], "OPTION_PLAIN")
        end
        local service, services, others = nil, 0, 0
        for _, option in ipairs(options) do
            if YQB.NPCChoices.SERVICES[option.type] then
                service, services = option, services + 1
            elseif option.type ~= "gossip" then
                others = others + 1
            end
        end
        if services == 1 and others == 0 then
            -- After quest automation, only a shop on its own can open.
            if current.questHandled and (#options ~= 1 or service.type ~= "vendor") then
                return Trace("SERVICE_AFTER_QUEST")
            end
            local reason, detail = DialogueBlocked(current, true)
            if reason then return Trace("SERVICE_SKIP", { reason, detail }) end
            return ChooseOption(current, service, "SERVICE_OPEN")
        end
        if services + others > 0 then Trace("SERVICE_NOT_SINGLE", services, others) end
    end
    if quests == 0 then
        if options and #options > 0 and not questOnly then Trace("NEEDS_CHOICE", #options) end
        return
    end
    Trace("LIST_DONE")
end

-- ---------------------------------------------------------------------------
-- Quest pages
-- ---------------------------------------------------------------------------

-- Our own selection, or a quest page the client opened directly (no menu in
-- this interaction, or the NPC offering a follow-up after our turn-in).  A
-- page for another quest than the one we selected stops the interaction.
local function Owns(current, id, step)
    local expected = Outstanding(current)
    if expected then
        -- Selecting an available quest can open its turn-in page directly.
        if expected.id == id and (expected.step == step or step == "turnIn") then return true end
        current.halted = true
        Trace("PAGE_OTHER", id, expected.id)
        return false
    end
    -- After the one automatic choice of this interaction only the chosen
    -- quest's own pages are handled (plan §4 rule 5): no follow-up offer,
    -- and no quest page behind a chosen gossip option.
    if current.choiceDone then
        Trace("PAGE_NOT_OURS", id)
        return false
    end
    if step == "accept" and (not current.listSeen or current.afterTurnIn == true or current.resumedDirect) then return true end
    if step == "turnIn" and (not current.listSeen or current.resumedDirect) then return true end
    Trace("PAGE_NOT_OURS", id)
    return false
end

-- Common gate of the three quest pages; returns the session and quest ID.
local function PageGate(step, event)
    local current = Interacting()
    if not current then
        Trace("PAGE_NO_NPC", event)
        return
    end
    current.gossip = false
    if current.path then current.halted = true end
    current.rewardList = nil
    if current.rewardPending then return end
    if current.manual or current.halted then
        Trace("PAGE_SKIP", event, { current.manual and "SKIP_MANUAL" or "SKIP_HALTED" })
        return
    end
    local id = CurrentQuestID()
    if not id then
        Trace("PAGE_NO_ID", event)
        return
    end
    if not Owns(current, id, step) then return end
    local reason, detail = Blocked(current, step)
    if reason then
        Trace("PAGE_SKIP", event, { reason, detail })
        return
    end
    if YQB.IsQuestBlocked(id) then
        Trace("PAGE_BLOCKED", id)
        return
    end
    return current, id
end

local function Detail()
    local current, id = PageGate("accept", "QUEST_DETAIL")
    if not current or current.done["accept:" .. id] then return end
    -- Quests the client already accepted on its own only need the frame closed.
    if Read(Global("QuestGetAutoAccept")) then
        Trace("ACCEPT_AUTO", id)
        return
    end
    current.done["accept:" .. id], current.processed.accept[id] = true, true
    current.questHandled = true
    current.actions, current.awaiting, current.expected = current.actions + 1, true, nil
    Trace("ACCEPT", id)
    Invoke(Global("AcceptQuest"))
end

local function Progress()
    local current, id = PageGate("turnIn", "QUEST_PROGRESS")
    if not current or current.done["complete:" .. id] then return end
    if ShiftDown() or ConfirmationVisible() or Read(Global("GetQuestMoneyToGet")) ~= 0 then
        current.halted = true
        return
    end
    if not Read(Global("IsQuestCompletable")) then
        current.halted = true
        Trace("HALT_INCOMPLETE", id)
        return
    end
    current.done["complete:" .. id], current.processed.turnIn[id] = true, true
    current.actions = current.actions + 1
    current.expected = { id = id, step = "turnIn", at = Now() }
    Trace("COMPLETE", id)
    Invoke(Global("CompleteQuest"))
end

-- Only the native reward link retains the specific item variant. Core's
-- item-resolver:2 accepts IDs and does not expose vendor prices.
local function HighestValue(count)
    if not YQB.GetRuntimeSettings().highestValue or count > 32 then return end
    local info = Global("GetItemInfo") or C_Item and C_Item.GetItemInfo
    local best, highest, tied
    for index = 1, count do
        local link = Read(Global("GetQuestItemLink"), "choice", index)
        if type(link) ~= "string" or not link:match("item:%d+") then return end
        local ok, name, _, quantity = pcall(GetQuestItemInfo, "choice", index)
        if not ok or not name or type(quantity) ~= "number" or quantity < 1 or quantity % 1 ~= 0 then return end
        local loaded, item, _, _, _, _, _, _, _, _, _, price = pcall(info, link)
        if not loaded or not item or type(price) ~= "number" or price < 0 or price % 1 ~= 0 then return end
        local total = price * quantity
        if not highest or total > highest then
            best, highest, tied = index, total, false
        elseif total == highest then
            tied = true
        end
    end
    if not tied then return best end
end

-- Both native QuestInfo variants use this handler for selection/highlight only.
-- Never simulate a button click or retry after the player takes control.
local function PreselectReward(id, count)
    local index = HighestValue(count)
    local info, rewards, highlight = QuestInfoFrame, QuestInfoRewardsFrame, QuestInfoItemHighlight
    if not index or not QuestFrameRewardPanel or not QuestFrameRewardPanel:IsVisible()
        or not info or info.questLog or not rewards or info.rewardsFrame ~= rewards
        or not rewards:IsVisible() or not rewards.RewardButtons or not highlight
        or highlight:IsShown() or info.itemChoice ~= 0 or CurrentQuestID() ~= id then return end
    for i = 1, count do
        local button = rewards.RewardButtons[i]
        if not button or not button:IsVisible() or button.type ~= "choice" or button.objectType ~= "item"
            or button:GetID() ~= i or (button.questID and button.questID ~= id) then return end
    end
    local selectItem = Global("QuestInfoItem_OnClick")
    if selectItem then selectItem(rewards.RewardButtons[index]) end
end

-- DialogueUI 1.0.7 e: a second gamepad selection of the same index can
-- click Complete. Never dispatch a click, retry a selection or touch both UIs.
local observedDialogue
local function ObserveDialogue(frame)
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if not IsLoaded("DialogueUI") or metadata("DialogueUI", "Version") ~= "1.0.7 e"
        or type(frame.SelectRewardChoice) ~= "function" then return end
    if observedDialogue == frame then return true end
    -- A hand selection can be cleared by a rebuild between timer callbacks.
    -- Observe once per host, without retaining a visit or replacing its scripts.
    local function Cancel()
        if session and session.selection and session.selection.frame == frame then
            session.selection = nil
        end
    end
    frame:HookScript("OnHide", Cancel)
    hooksecurefunc(frame, "SelectRewardChoice", Cancel)
    observedDialogue = frame
    return true
end

local function DialogueReady(frame, id, count)
    if frame.handler ~= "HandleQuestComplete" or frame.questID ~= id or frame.chooseItems ~= true
        or frame.deferredEvent or frame.isGameLoading or frame.settingsDirty or not frame.itemButtonPool
        or frame.rewardChoiceID ~= nil or frame.requireGossipConfirm then return end
    -- QUEST_ITEM_UPDATE queues a full rebuild after >0.5s. The updater can
    -- remain shown after completion, or retain a stale t while hidden.
    local updater = frame.rewardUpdator
    if updater and updater.t ~= nil and updater:IsShown() then return end
    local buttons = frame.itemButtonPool:GetObjectsByPredicate(function(button)
        return button.type == "choice" and button:IsShown()
    end)
    if #buttons ~= count then return end
    local seen = {}
    for _, button in ipairs(buttons) do
        local i = button.index
        if type(i) ~= "number" or i < 1 or i > count or i % 1 ~= 0 or seen[i]
            or button.objectType ~= "item" or not button:IsVisible() then return end
        local link = GetQuestItemLink("choice", i)
        local _, _, quantity = GetQuestItemInfo("choice", i)
        if type(link) ~= "string" or not button.itemID or button.itemID ~= tonumber(link:match("item:(%d+)"))
            or button.rewardAmount ~= quantity then return end
        seen[i] = true
    end
    return HighestValue(count)
end

local function ScheduleReward(current, id, count)
    if not YQB.GetRuntimeSettings().highestValue then return end
    if not DUIQuestFrame and not IsLoaded("DialogueUI") then return PreselectReward(id, count) end
    -- A previously visible replacement must not turn into a native fallback
    -- when the player closes it during the wait.
    local host = DUIQuestFrame and DUIQuestFrame:IsVisible() and DUIQuestFrame
    if host and host.rewardChoiceID ~= nil then return end
    local ticket = { frame = DUIQuestFrame, stable = 0 }
    if ticket.frame then ObserveDialogue(ticket.frame) end
    current.selection = ticket
    local function Attempt(round)
        if session ~= current or current.selection ~= ticket or current.ended or current.rewardPending ~= id
            or NPCGuid() ~= current.guid or CurrentQuestID() ~= id or Blocked(current, "turnIn")
            or ShiftDown() or ConfirmationVisible() or YQB.IsQuestBlocked(id)
            or GetQuestMoneyToGet() ~= 0 or GetNumQuestChoices() ~= count then return end
        local frame = DUIQuestFrame
        local native = QuestFrameRewardPanel and QuestFrameRewardPanel:IsVisible()
        if native and ((QuestInfoFrame and QuestInfoFrame.itemChoice ~= 0)
            or (QuestInfoItemHighlight and QuestInfoItemHighlight:IsShown())) then return end
        if host and (frame ~= host or not host:IsVisible()) then return end
        if frame and frame:IsVisible() then host = frame end
        if host then
            if host.rewardChoiceID ~= nil or (host.questID and host.questID ~= id)
                or host.requireGossipConfirm or not ObserveDialogue(host) then return end
            ticket.frame = host
            local index = DialogueReady(host, id, count)
            -- Require a quiet 0.6s with the same winner. Never repair a later
            -- reset: it cannot reliably be distinguished from player input.
            ticket.stable = index and index == ticket.index and ticket.stable + 1 or 0
            ticket.index = index
            if ticket.stable >= 6 then
                if current.selection ~= ticket or not host:IsVisible() or host.questID ~= id
                    or CurrentQuestID() ~= id or host.rewardChoiceID ~= nil then return end
                current.selection = nil
                host:SelectRewardChoice(index, false)
                Trace("DUI_CHOICE", id, tostring(host.rewardChoiceID or "-"), round)
                return
            end
        elseif round >= 5 and native and (not frame or (not frame.deferredEvent and not frame.isGameLoading)) then
            current.selection = nil
            return PreselectReward(id, count)
        end
        if round >= 30 then
            current.selection = nil
            Trace("DUI_CHOICE", id, "-", round)
            return
        end
        C_Timer.After(round < 5 and not host and 0.05 or 0.1, function() Invoke(Attempt, round + 1) end)
    end
    -- Let the replacement's QUEST_COMPLETE handler finish before choosing a host.
    C_Timer.After(0, function() Invoke(Attempt, 1) end)
end

local function Reward()
    local current, id = PageGate("turnIn", "QUEST_COMPLETE")
    if not current or current.done["reward:" .. id] then return end
    local choices = Read(Global("GetNumQuestChoices"))
    local money = Read(Global("GetQuestMoneyToGet"))
    local safe = type(choices) == "number" and choices >= 0 and choices % 1 == 0 and money == 0
        and not ShiftDown() and not ConfirmationVisible()
    if not safe or choices > 1 or not Global("GetQuestReward") then
        -- Set pending first: even a reentrant QUEST_COMPLETE must leave the choice alone.
        current.rewardPending, current.expected, current.awaiting = id, nil, nil
        current.questHandled = true
        if safe and choices > 1 then Invoke(ScheduleReward, current, id, choices) end
        Trace("HALT_REWARD", id, tostring(choices or "?"), tostring(money or "?"))
        return
    end
    current.done["reward:" .. id], current.processed.turnIn[id] = true, true
    current.questHandled = true
    current.actions, current.awaiting, current.expected, current.afterTurnIn = current.actions + 1, true, nil, true
    Trace("REWARD", id)
    -- A guaranteed reward has no choice index (0); 1 selects the sole optional reward.
    Invoke(Global("GetQuestReward"), choices)
end

-- ---------------------------------------------------------------------------
-- Events and state
-- ---------------------------------------------------------------------------

local SERVICE_CLOSE = {}
for _, event in ipairs(YQB.NPCInteraction.SERVICE_CLOSE_EVENTS) do SERVICE_CLOSE[event] = true end

local function ResumeAfterReward(current, id)
    current.rewardPending = nil
    current.done["reward:" .. id], current.processed.turnIn[id] = true, true
    current.awaiting, current.afterTurnIn = true, true
    local kind = current.rewardList
    if not kind then return end
    -- The refreshed list can arrive before the turn-in confirmation. Read it
    -- again unless a newer list or quest page has already handled the visit.
    After(function()
        if session == current and not current.ended and current.rewardList == kind
            and NPCGuid() == current.guid and YQB.NPCInteraction.DialogShown() then
            HandleList(kind)
        end
    end)
end

function Auto.OnEvent(event, id)
    if session and session.selection then
        if event == "QUEST_COMPLETE" and CurrentQuestID() == session.rewardPending then
            session.selection.stable = 0
        else
            session.selection = nil
        end
    end
    if event == "GOSSIP_SHOW" then
        HandleList("gossip")
    elseif event == "QUEST_GREETING" then
        HandleList("greeting")
    elseif event == "QUEST_DETAIL" then
        Detail()
    elseif event == "QUEST_PROGRESS" then
        Progress()
    elseif event == "QUEST_COMPLETE" then
        Reward()
    elseif event == "GOSSIP_CLOSED" or event == "QUEST_FINISHED" or SERVICE_CLOSE[event] then
        -- Service windows only end the interaction (next-frame check, no
        -- dialog or service window shown); nothing is selected or accepted.
        Closed()
    elseif event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" then
        if session and not session.ended then
            session.questChanged = true
            if event == "QUEST_TURNED_IN" and id and session.rewardPending == id then
                ResumeAfterReward(session, id)
            end
        elseif session and session.manual and session.ended then
            -- Accept/turn-in reported after the close was settled.
            session.questChanged = true
            session.continueUntil = Now() + CONTINUE_WINDOW
        end
    elseif event == "QUEST_ACCEPT_CONFIRM" or event == "GOSSIP_CONFIRM" then
        if session then session.halted = true end
    elseif event == "PLAYER_ENTERING_WORLD" then
        Auto.Clear()
    end
    -- QUEST_ACCEPT_CONFIRM is never confirmed automatically.
end

function Auto.Start()
    if frame then return end
    frame = CreateFrame("Frame")
    for _, event in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
        "GOSSIP_CLOSED", "QUEST_FINISHED", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD" }) do
        frame:RegisterEvent(event)
    end
    for _, event in ipairs({ "QUEST_ACCEPT_CONFIRM", "GOSSIP_CONFIRM" }) do
        YQB.NPCInteraction.RegisterOptional(frame, event)
    end
    for event in pairs(SERVICE_CLOSE) do YQB.NPCInteraction.RegisterOptional(frame, event) end
    frame:SetScript("OnEvent", function(_, event, ...) Auto.OnEvent(event, ...) end)
    Core.Events:Register("CHARACTER_ID_CHANGED", Auto, Auto.Clear)
end

function Auto.IsManual()
    return session ~= nil and not session.ended and session.manual == true
end

-- One muted line for the NPC panel (plan §3.4 item 1): the three switches,
-- or manual / paused / yielded.  The dialogue yield is reported after the
-- quest part because it is judged separately.
function Auto.GetStateText()
    if Auto.IsManual() then return YQB.T("NPC.AUTO_MANUAL") end
    if YQB.IsProcessingPaused() then return YQB.T("NPC.AUTO_PAUSED") end
    local runtime = YQB.GetRuntimeSettings()
    local function State(value) return YQB.T(value == true and "NPC.AUTO_ON" or "NPC.AUTO_OFF") end
    local yield = Auto.GetYield()
    local text = yield and YQB.T("NPC.AUTO_YIELDED", yield)
        or YQB.T("NPC.AUTO_STATE", State(runtime.autoAccept), State(runtime.autoTurnIn))
    local dialogue = Auto.GetDialogueYield()
    local service = dialogue and YQB.T("NPC.DIALOGUE_YIELDED", dialogue)
        or YQB.T("NPC.SERVICE_STATE", State(runtime.serviceShortcut))
    return text .. YQB.T("NPC.STATE_SEPARATOR") .. service
end
