-- YiboNPCInteract automatic accept/turn-in (plan §5 step 4).  Run from the repository root with Lua 5.1:
--   lua YiboNPCInteract/_NonRelease/Tests/AutomationSpec.lua
-- Boots the workspace Core and the YiboNPCInteract source TOC of each target in
-- the business release harness.  A small scripted client answers the quest
-- calls (select, CompleteQuest, GetQuestReward, AcceptQuest) with the native
-- frame and event sequence, so whole interactions are replayed.
local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local PANEL_ID = "YiboNPCInteract.npc"
local NPC_A = "Creature-0-4800-0-12-1001-0000AAAA01"
local NPC_B = "Creature-0-4800-0-12-2002-0000BBBB01"

local function Configure(client)
    return function(env)
        getmetatable(env.UIParent).__index.GetRegions = function() return end
        env.UnitGUID = function(unit)
            if unit == "npc" then return env.TEST_NPC_GUID end
            -- Quest pages also expose their giver as "questnpc".
            if unit == "questnpc" then return env.TEST_QUESTNPC_GUID end
            return env.TEST_GUID
        end
        local playerName = env.UnitName
        env.UnitName = function(unit)
            if unit == "npc" then return env.TEST_NPC_NAME end
            return playerName(unit)
        end
        env.TEST_SHIFT = false
        env.IsShiftKeyDown = function() return env.TEST_SHIFT end
        -- Controllable clock (the fixture's GetTime is a constant 100).
        env.TEST_NOW = 100
        env.GetTime = function() return env.TEST_NOW end
        env.TEST_CALLS, env.TEST_QUEUE = {}, {}
        local function Record(name, value)
            env.TEST_CALLS[#env.TEST_CALLS + 1] = name .. ":" .. tostring(value)
            env.TEST_QUEUE[#env.TEST_QUEUE + 1] = { name = name, value = value }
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
        env.C_QuestLog.IsRepeatableQuest = function() return false end
        env.C_QuestLog.GetTitleForQuestID = function(id) local entry = Find(id); return entry and entry.title end
        if client == "Forever" then
            env.C_QuestLog.IsComplete = function(id) local entry = Find(id); return entry ~= nil and entry.complete == true end
        end
        -- NPC menu as the client provides it.
        env.TEST_AVAILABLE, env.TEST_ACTIVE, env.TEST_OPTIONS = {}, {}, {}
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
        env.C_GossipInfo.GetOptions = function()
            local list = {}
            for index, name in ipairs(env.TEST_OPTIONS) do list[index] = { name = name, gossipOptionID = index } end
            return list
        end
        env.C_GossipInfo.SelectAvailableQuest = function(id) Record("SelectAvailable", id) end
        env.C_GossipInfo.SelectActiveQuest = function(id) Record("SelectActive", id) end
        env.GetNumAvailableQuests = function() return #env.TEST_AVAILABLE end
        env.GetAvailableTitle = function(index) return env.TEST_AVAILABLE[index].title end
        env.GetAvailableQuestInfo = function(index)
            local quest = env.TEST_AVAILABLE[index]
            return false, 0, false, false, quest and quest.id
        end
        env.GetNumActiveQuests = function() return #env.TEST_ACTIVE end
        env.GetActiveTitle = function(index) local quest = env.TEST_ACTIVE[index]; return quest.title, quest.complete == true end
        env.GetActiveQuestID = function(index) return env.TEST_ACTIVE[index].id end
        env.SelectAvailableQuest = function(index) Record("SelectAvailable", env.TEST_AVAILABLE[index].id) end
        env.SelectActiveQuest = function(index) Record("SelectActive", env.TEST_ACTIVE[index].id) end
        -- Quest pages.
        env.TEST_DETAIL = {}
        env.GetQuestID = function() return env.TEST_DETAIL.id or 0 end
        env.GetTitleText = function() return env.TEST_DETAIL.title or "" end
        env.IsQuestCompletable = function() local entry = Find(env.TEST_DETAIL.id or 0); return entry ~= nil and entry.complete == true end
        env.GetNumQuestChoices = function() return env.TEST_DETAIL.choices or 0 end
        env.GetQuestMoneyToGet = function() return env.TEST_DETAIL.money or 0 end
        env.AcceptQuest = function() Record("AcceptQuest", env.TEST_DETAIL.id) end
        env.CompleteQuest = function() Record("CompleteQuest", env.TEST_DETAIL.id) end
        env.GetQuestReward = function(choice) Record("GetQuestReward", env.TEST_DETAIL.id .. "/" .. tostring(choice)) end
        env.ConfirmAcceptQuest = function() Record("ConfirmAcceptQuest", env.TEST_DETAIL.id) end
        env.DeclineQuest = function() Record("DeclineQuest", env.TEST_DETAIL.id) end
        env.StaticPopupDialogs = {}
        for _, name in ipairs({ "GossipFrame", "QuestFrame" }) do
            local frame = env.CreateFrame("Frame", name, env.UIParent)
            frame:SetSize(384, 512)
            frame:Hide()
        end
    end
end

local function Boot(client, saved, locale)
    return Harness.Boot({
        client = client, locale = locale or "zhCN", coreRoot = "YiboCore", coreManifest = "YiboCore_" .. client .. ".toc",
        configure = Configure(client), saved = saved,
        addon = "YiboNPCInteract", registrationOwner = "YiboQuestBlocker", addonRoot = "YiboNPCInteract",
        addonManifest = "YiboNPCInteract_" .. client .. ".toc",
    })
end

local function StoreName(client)
    return client == "Forever" and "YiboNPCInteractForeverDB" or "YiboNPCInteractDB"
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end

local function Remove(list, id)
    for index = #list, 1, -1 do if list[index].id == id then table.remove(list, index) end end
end

local function Has(list, value)
    for _, item in ipairs(list) do if item == value then return true end end
    return false
end

local function Run(client)
    local checker = Harness.Checker("Automation " .. client)
    local check = checker.Check
    local result = Boot(client)
    local env, yni, Core = result.env, result.env.YNI, result.Core
    local gossip, quest = env.GossipFrame, env.QuestFrame
    local handle = Core.AttachedPanel:Get(PANEL_ID)
    local quests = {}

    -- Fixture quests: id -> { title, choices, money }.
    local function Define(id, title, extra)
        quests[id] = { id = id, title = title, choices = extra and extra.choices, money = extra and extra.money }
    end
    local function ShowPage(id, event)
        local def = quests[id] or { id = id, title = "Quest " .. id }
        env.TEST_DETAIL = { id = id, title = def.title, choices = def.choices, money = def.money }
        if not quest:IsShown() then quest:Show() end
        result.Event(event)
    end
    local function ReturnToList()
        result.Flush()
        -- Like the live client (user trace 2026-12-02): with exactly one
        -- quest left the NPC opens that quest's detail page directly.
        if env.TEST_DIRECT_LAST and #env.TEST_AVAILABLE == 1 and #env.TEST_ACTIVE + #env.TEST_OPTIONS == 0 then
            ShowPage(env.TEST_AVAILABLE[1].id, "QUEST_DETAIL")
            return
        end
        if #env.TEST_AVAILABLE + #env.TEST_ACTIVE + #env.TEST_OPTIONS > 0 then
            gossip:Show()
            result.Event("GOSSIP_SHOW")
        end
    end
    -- The scripted client: answers each recorded call in order.
    local function Pump()
        local steps = 0
        while #env.TEST_QUEUE > 0 and steps < 60 do
            steps = steps + 1
            local call = table.remove(env.TEST_QUEUE, 1)
            if call.name == "SelectActive" or call.name == "SelectAvailable" then
                gossip:Hide()
                result.Event("GOSSIP_CLOSED")
                local entry = env.TEST_FIND(call.value)
                if call.name == "SelectAvailable" then ShowPage(call.value, "QUEST_DETAIL")
                elseif entry and entry.complete then ShowPage(call.value, "QUEST_PROGRESS")
                else ShowPage(call.value, "QUEST_PROGRESS") end
            elseif call.name == "CompleteQuest" then
                ShowPage(call.value, "QUEST_COMPLETE")
            elseif call.name == "GetQuestReward" then
                local chosen = tonumber(call.value:match("/(%d+)$"))
                assert(chosen and chosen <= env.GetNumQuestChoices() and (chosen > 0 or env.GetNumQuestChoices() == 0))
                local id = env.TEST_DETAIL.id
                local _, index = env.TEST_FIND(id)
                if index then table.remove(env.TEST_LOG, index) end
                Remove(env.TEST_ACTIVE, id)
                quest:Hide()
                result.Event("QUEST_FINISHED")
                result.Event("QUEST_TURNED_IN", id, 0, 0)
                ReturnToList()
            elseif call.name == "AcceptQuest" then
                local id = env.TEST_DETAIL.id
                table.insert(env.TEST_LOG, { id = id, title = env.TEST_DETAIL.title })
                Remove(env.TEST_AVAILABLE, id)
                quest:Hide()
                result.Event("QUEST_FINISHED")
                result.Event("QUEST_ACCEPTED", id)
                ReturnToList()
            end
        end
        return steps
    end
    local function Reset()
        env.TEST_CALLS, env.TEST_QUEUE = {}, {}
    end
    local function Close()
        if gossip:IsShown() then gossip:Hide(); result.Event("GOSSIP_CLOSED") end
        if quest:IsShown() then quest:Hide(); result.Event("QUEST_FINISHED") end
        env.TEST_NPC_GUID, env.TEST_NPC_NAME, env.TEST_QUESTNPC_GUID = nil, nil, nil
        result.Flush()
        -- Each case is a separate visit: move past the continue window.
        env.TEST_NOW = env.TEST_NOW + 60
    end
    local function Talk(guid, name)
        env.TEST_NPC_GUID, env.TEST_NPC_NAME = guid, name
    end
    local function OpenGossip(guid)
        Talk(guid or NPC_A, "Quartermaster")
        gossip:Show()
        result.Event("GOSSIP_SHOW")
        return Pump()
    end
    local function OpenGreeting(guid)
        Talk(guid or NPC_A, "Quartermaster")
        quest:Show()
        result.Event("QUEST_GREETING")
        return Pump()
    end
    local function Setup(log, available, active, options)
        env.TEST_LOG, env.TEST_AVAILABLE, env.TEST_ACTIVE, env.TEST_OPTIONS = log, available, active, options or {}
        Reset()
    end
    local function Set(key, value) yni.SetProcessingOption(key, value) end
    local function Calls() return table.concat(env.TEST_CALLS, ",") end

    Define(101, "Ready A")
    Define(102, "Offer B")
    Define(103, "Blocked C")
    Define(104, "Ready Choice", { choices = 3 })
    Define(105, "Ready Paid", { money = 500 })
    Define(106, "Ready One Reward", { choices = 1 })
    Define(31752, "Blingtron 4000")

    local function StandardMenu()
        Setup({ { id = 101, title = "Ready A", complete = true } },
            { { id = 102, title = "Offer B" }, { id = 103, title = "Blocked C" } },
            { { id = 101, title = "Ready A", complete = true } })
    end

    -- Defaults: both switches off, nothing happens.
    local runtime = yni.GetRuntimeSettings()
    check(runtime.autoAccept == false and runtime.autoTurnIn == false, "automation switches default to off")
    check(not yni.IsAutoAcceptEnabled() and not yni.IsAutoTurnInEnabled(), "defaults report disabled")
    yni.AddBlock(103, "char", "Blocked C")
    StandardMenu()
    OpenGossip()
    check(#env.TEST_CALLS == 0, "defaults off: no automatic action")
    Close()

    -- Quest-only NPC: turn in A, accept B, never touch blocked C, no loop.
    Set("autoAccept", true)
    Set("autoTurnIn", true)
    StandardMenu()
    local steps = OpenGossip()
    check(Calls() == "SelectActive:101,CompleteQuest:101,GetQuestReward:101/0,SelectAvailable:102,AcceptQuest:102",
        "quest-only gossip: A turned in, then B accepted (" .. Calls() .. ")")
    check(not Has(env.TEST_CALLS, "SelectAvailable:103") and not env.TEST_FIND(103) and steps < 60,
        "blocked C untouched and no loop")
    check(env.TEST_FIND(102) ~= nil and not env.TEST_FIND(101), "log reflects the turn-in and the accept")
    local before = #env.TEST_CALLS
    result.Event("GOSSIP_SHOW")
    Pump()
    check(#env.TEST_CALLS == before, "repeated menu of the same interaction does not act again")
    Close()

    -- User test 2026-12-01 (stall): the client repeats GOSSIP_SHOW around our
    -- selection and delivers the quest page late.  One selection stays
    -- outstanding until its page arrives.
    Setup({}, { { id = 102, title = "Offer B" } }, {})
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    result.Event("GOSSIP_SHOW")
    check(Calls() == "SelectAvailable:102", "duplicate list before the page: one selection (" .. Calls() .. ")")
    env.TEST_QUEUE = {}
    gossip:Hide(); result.Event("GOSSIP_CLOSED")
    result.Flush()
    ShowPage(102, "QUEST_DETAIL")
    Pump()
    check(Calls() == "SelectAvailable:102,AcceptQuest:102", "late page after a duplicate list is accepted (" .. Calls() .. ")")
    Close()
    -- Duplicate list after the selection, page in the same interaction.
    Setup({}, { { id = 102, title = "Offer B" } }, {})
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    env.TEST_QUEUE = {}
    gossip:Hide(); result.Event("GOSSIP_CLOSED")
    gossip:Show(); result.Event("GOSSIP_SHOW")
    check(Calls() == "SelectAvailable:102", "duplicate list after the selection does not select again (" .. Calls() .. ")")
    gossip:Hide(); result.Event("GOSSIP_CLOSED")
    ShowPage(102, "QUEST_DETAIL")
    Pump()
    check(Calls() == "SelectAvailable:102,AcceptQuest:102", "page after a duplicate list is accepted (" .. Calls() .. ")")
    Close()
    -- Two available quests and a duplicate list: never two selections.
    Define(107, "Offer D")
    Setup({}, { { id = 102, title = "Offer B" }, { id = 107, title = "Offer D" } }, {})
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    result.Event("GOSSIP_SHOW")
    check(Calls() == "SelectAvailable:102", "two quests + duplicate list: no second selection (" .. Calls() .. ")")
    Pump()
    check(Calls() == "SelectAvailable:102,AcceptQuest:102,SelectAvailable:107,AcceptQuest:107",
        "two quests: both accepted in turn (" .. Calls() .. ")")
    Close()
    -- The "npc" unit is gone when the late page arrives; "questnpc" names it.
    Setup({}, { { id = 102, title = "Offer B" } }, {})
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    env.TEST_QUEUE = {}
    gossip:Hide(); result.Event("GOSSIP_CLOSED")
    env.TEST_NPC_GUID, env.TEST_QUESTNPC_GUID = nil, NPC_A
    result.Flush()
    ShowPage(102, "QUEST_DETAIL")
    Pump()
    check(Calls() == "SelectAvailable:102,AcceptQuest:102", "late page with only questnpc is accepted (" .. Calls() .. ")")
    Close()
    -- An outstanding selection survives the close: a page for another
    -- quest is not ours and is left alone.
    Setup({}, { { id = 102, title = "Offer B" } }, {})
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    env.TEST_QUEUE = {}
    gossip:Hide(); result.Event("GOSSIP_CLOSED")
    result.Flush()
    ShowPage(107, "QUEST_DETAIL")
    Pump()
    check(Calls() == "SelectAvailable:102", "outstanding selection kept through the close: other page not accepted (" .. Calls() .. ")")
    Close()
    -- A selection whose page never came stops blocking after the window.
    Setup({}, { { id = 102, title = "Offer B" }, { id = 107, title = "Offer D" } }, {})
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    env.TEST_QUEUE = {}
    env.TEST_NOW = env.TEST_NOW + 10
    result.Event("GOSSIP_SHOW")
    check(Calls() == "SelectAvailable:102,SelectAvailable:107", "stale selection no longer blocks the list (" .. Calls() .. ")")
    env.TEST_QUEUE = {}
    Close()

    -- /yni debug: session-only trace of the decisions, localized lines.
    check(not yni.AutoQuest.IsTracing(), "debug trace is off by default")
    local accountToggles = 0
    local toggle = Core.AccountView.Toggle
    Core.AccountView.Toggle = function(...) accountToggles = accountToggles + 1 end
    env.SlashCmdList.YNI("")
    check(accountToggles == 1 and not yni.AutoQuest.IsTracing(), "/yni without arguments still opens the page")
    local mark = #env.TEST_MESSAGES
    env.SlashCmdList.YNI(" Debug ")
    check(yni.AutoQuest.IsTracing() and accountToggles == 1 and env.TEST_MESSAGES[mark + 1]
        and env.TEST_MESSAGES[mark + 1]:find(yni.T("DEBUG.ON"), 1, true), "/yni debug turns the trace on and says so")
    Core.AccountView.Toggle = toggle
    mark = #env.TEST_MESSAGES
    Setup({}, { { id = 102, title = "Offer B" } }, {})
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    result.Event("GOSSIP_SHOW")
    Pump()
    local traced = {}
    for index = mark + 1, #env.TEST_MESSAGES do traced[#traced + 1] = env.TEST_MESSAGES[index] end
    local function Traced(text)
        for _, line in ipairs(traced) do if line:find(text, 1, true) then return true end end
        return false
    end
    check(Traced(yni.T("DEBUG.SELECT_ACCEPT", 102)) and Traced(yni.T("DEBUG.LIST_WAIT", 102))
        and Traced(yni.T("DEBUG.ACCEPT", 102)) and Traced(yni.T("DEBUG.PREFIX")),
        "trace lists selection, repeated-list wait and accept")
    local clean = true
    for _, line in ipairs(traced) do if line:find("%[YiboNPCInteract:") then clean = false end end
    check(clean and #traced <= 12, "trace lines are localized and compact (" .. #traced .. ")")
    Close()
    env.SlashCmdList.YNI("debug")
    check(not yni.AutoQuest.IsTracing(), "/yni debug again turns the trace off")
    mark = #env.TEST_MESSAGES
    StandardMenu()
    OpenGossip()
    local leaked = false
    for index = mark + 1, #env.TEST_MESSAGES do
        if env.TEST_MESSAGES[index]:find(yni.T("DEBUG.PREFIX"), 1, true) then leaked = true end
    end
    check(not leaked, "no trace output while off")
    Close()

    -- Same flow through QUEST_GREETING (native list indexes).
    StandardMenu()
    OpenGreeting()
    check(Calls() == "SelectActive:101,CompleteQuest:101,GetQuestReward:101/0,SelectAvailable:102,AcceptQuest:102",
        "quest-only greeting: A then B (" .. Calls() .. ")")
    Close()

    -- Live Blingtron trace: selecting the available quest opens its reward page directly.
    for _, autoTurnIn in ipairs({ true, false }) do
        Set("autoTurnIn", autoTurnIn)
        Setup({}, { { id = 31752, title = "Blingtron 4000" } }, {}, { "Let's get started!" })
        Talk(NPC_B, "Blingtron 4000")
        gossip:Show()
        result.Event("GOSSIP_SHOW")
        env.TEST_QUEUE = {}
        gossip:Hide(); result.Event("GOSSIP_CLOSED")
        env.TEST_AVAILABLE = {}
        ShowPage(31752, "QUEST_COMPLETE")
        Pump()
        local expected = autoTurnIn and "SelectAvailable:31752,GetQuestReward:31752/0" or "SelectAvailable:31752"
        check(Calls() == expected and quest:IsShown() == not autoTurnIn,
            "Blingtron's reward page follows the auto turn-in switch (" .. Calls() .. ")")
        Close()
    end
    Set("autoTurnIn", true)

    -- Reward rules: one reward choice completes; several choices or money stop.
    Setup({ { id = 106, title = "Ready One Reward", complete = true } }, {}, { { id = 106, title = "Ready One Reward", complete = true } })
    OpenGossip()
    check(Has(env.TEST_CALLS, "GetQuestReward:106/1"), "single reward choice is taken")
    Close()
    Setup({ { id = 104, title = "Ready Choice", complete = true } }, { { id = 102, title = "Offer B" } },
        { { id = 104, title = "Ready Choice", complete = true } })
    OpenGossip()
    check(Has(env.TEST_CALLS, "CompleteQuest:104") and not Calls():find("GetQuestReward:", 1, true)
        and quest:IsShown(), "multiple reward choices stop at the native reward page")
    check(not Has(env.TEST_CALLS, "SelectAvailable:102"), "stopped interaction does not continue with other quests")
    Close()

    do
        local prices, qty = { 20, 11, 10 }, { 1, 2, 1 }
        env.GetQuestItemInfo = function(_, i) return "Reward", 10, qty[i] end
        env.GetQuestItemLink = function(_, i) return "item:" .. i end
        env.GetItemInfo = function(link)
            return "Reward", link, 1, 1, 1, "", "", 1, "", 10, prices[tonumber(link:match("%d+"))]
        end
        local selected, highlighted, selections, claims = 0, nil, 0, 0
        local claim = env.GetQuestReward
        env.GetQuestReward = function(...) claims = claims + 1; return claim(...) end
        local function Visible() return quest:IsShown() end
        local buttons = {}
        for i = 1, 3 do
            buttons[i] = { type = "choice", objectType = "item", IsVisible = Visible,
                questID = client == "Forever" and 104 or nil, GetID = function() return i end }
        end
        local rewards = { RewardButtons = buttons, IsVisible = Visible }
        env.QuestInfoRewardsFrame = rewards
        env.QuestInfoItemHighlight = { IsShown = function() return highlighted ~= nil end }
        local function Choose(button)
            selections = selections + 1
            highlighted = button
            env.QuestInfoFrame.itemChoice = button:GetID()
        end
        local function Replay(label, expected, prepare)
            local ready = { id = 104, title = "Ready Choice", complete = true }
            Setup({ ready }, {}, { ready })
            selected, highlighted, selections = 0, nil, 0
            env.QuestFrameRewardPanel = { IsVisible = Visible }
            env.QuestInfoFrame = { rewardsFrame = rewards, itemChoice = 0 }
            env.QuestInfoItem_OnClick = Choose
            if prepare then prepare() end
            OpenGossip()
            check(selections == (expected and 1 or 0) and env.QuestInfoFrame.itemChoice == (expected or selected)
                and highlighted == buttons[expected or selected], label .. ": " .. Calls())
            if expected then
                check(quest:IsShown(), "preselection leaves reward window open")
                result.Event("QUEST_COMPLETE")
                check(selections == 1, "duplicate completion does not reselect")
                Choose(buttons[1])
                result.Event("QUEST_COMPLETE"); result.Flush()
                check(selections == 2 and env.QuestInfoFrame.itemChoice == 1 and highlighted == buttons[1],
                    "manual change survives another completion event")
            end
            Close()
            check(claims == 0, label .. ": zero GetQuestReward calls")
        end
        Replay("explicit opt-in required")
        Set("highestValue", true)
        Replay("stack value beats unit value", 2)
        Replay("existing choice preserved", nil, function()
            selected, highlighted, env.QuestInfoFrame.itemChoice = 3, buttons[3], 3
        end)
        Replay("reward panel not ready", nil, function() env.QuestFrameRewardPanel = nil end)
        Replay("missing selection handler", nil, function() env.QuestInfoItem_OnClick = nil end)
        Replay("quest log is not the native offer", nil, function() env.QuestInfoFrame.questLog = true end)
        buttons[2].objectType = "currency"; Replay("non-item choice"); buttons[2].objectType = "item"
        buttons[2].GetID = function() return 3 end; Replay("wrong button index"); buttons[2].GetID = function() return 2 end
        local cost = env.GetQuestMoneyToGet
        env.GetQuestMoneyToGet = function() error("unavailable") end
        Replay("unreadable money cannot authorize reward")
        env.GetQuestMoneyToGet = cost
        Talk(NPC_A, "Quartermaster"); Reset()
        quest.dialog = {}; ShowPage(104, "QUEST_COMPLETE")
        check(Calls() == "", "native confirmation blocks direct reward page")
        quest.dialog = nil; Close()
        prices[1] = 22; Replay("tied maximum")
        prices[1] = 20; prices[3] = nil; Replay("uncached candidate")
        prices[3] = 10; qty[1] = nil; Replay("missing quantity")
        qty[1] = 1; env.TEST_SHIFT = true; Replay("manual interaction"); env.TEST_SHIFT = false
        env.TEST_LOADED["NDui"] = true; Replay("third-party ownership"); env.TEST_LOADED["NDui"] = nil
        env.StaticPopup_Visible = function() return true end; Replay("pending confirmation"); env.StaticPopup_Visible = nil
        Define(104, "Ready Choice", { choices = 3, money = 500 }); Replay("paid choices")
        Define(104, "Ready Choice", { choices = 3 })
        -- Mirror DialogueUI 1.0.7 e's dangerous same-index gamepad branch.
        local function Dialogue(label, expected, change, manualClicks)
            local clicks, visible, pool = 0, false, {}
            local function Shown() return visible end
            for i = 1, 3 do
                pool[i] = { type = "choice", objectType = "item", index = i, itemID = i,
                    rewardAmount = qty[i], IsVisible = Shown, IsShown = Shown }
            end
            local frame = { handler = "HandleQuestComplete", questID = 104, chooseItems = true,
                IsVisible = Shown, IsShown = Shown, itemButtonPool = {} }
            function frame.itemButtonPool:GetObjectsByPredicate(predicate)
                local found = {}
                for _, button in ipairs(pool) do if predicate(button) then found[#found + 1] = button end end
                return found
            end
            function frame:HookScript(name, fn) self[name] = fn end
            function frame:SelectRewardChoice(i)
                clicks = clicks + 1
                if self.rewardChoiceID == i then env.GetQuestReward(i) end
                self.rewardChoiceID = i
            end
            env.TEST_LOADED.DialogueUI = true
            env.TEST_META.DialogueUI = { Version = "1.0.7 e" }
            env.DUIQuestFrame = frame
            env.QuestFrameRewardPanel = { IsVisible = Visible }
            env.QuestInfoFrame = { rewardsFrame = rewards, itemChoice = 0 }
            highlighted, selections = nil, 0
            Talk(NPC_A, "Quartermaster"); Reset(); ShowPage(104, "QUEST_COMPLETE")
            result.Flush(1)
            visible = true
            if change then change(frame, pool) end
            result.Flush(35)
            check(clicks == (expected and 1 or manualClicks or 0) and selections == 0 and (not expected or frame.rewardChoiceID == 2),
                "DialogueUI: " .. label)
            if expected then
                result.Event("QUEST_COMPLETE"); result.Flush(6)
                check(clicks == 1 and frame.rewardChoiceID == 2, "no second gamepad selection")
                frame:SelectRewardChoice(1); result.Event("QUEST_COMPLETE"); result.Flush(6)
                check(clicks == 2 and frame.rewardChoiceID == 1, "DialogueUI manual change retained")
            end
            visible = false; env.DUIQuestFrame = nil; env.TEST_SHIFT = false
            Close()
            check(claims == 0, "DialogueUI zero claims: " .. label)
        end
        Dialogue("delayed replacement wins over native", true)
        Dialogue("replacement alone", true, function() env.QuestFrameRewardPanel = nil end)
        -- One Flush round advances one timer generation, not wall-clock time.
        Dialogue("QUEST_ITEM_UPDATE rebuild clears early selection", true, function(frame)
            result.Flush(2)
            frame.rewardUpdator = { t = 0, IsShown = function() return true end }
            result.Flush(5)
            frame.rewardUpdator.t = 0 -- second update restarts DialogueUI's delay
            result.Flush(6)
            frame.rewardUpdator.t, frame.rewardChoiceID = nil, nil
        end)
        Dialogue("late vendor price", true, function()
            prices[2] = nil; result.Flush(10); prices[2] = 11
        end)
        Dialogue("late buttons", true, function(_, pool)
            pool[2].itemID = nil; result.Flush(10); pool[2].itemID = 2
        end)
        Dialogue("repeat completion rebuild", true, function(frame)
            result.Flush(3); result.Event("QUEST_COMPLETE"); frame.rewardChoiceID = nil
        end)
        Dialogue("loading beyond original wait", true, function(frame)
            frame.isGameLoading = true; result.Flush(8); frame.isGameLoading = nil
        end)
        Dialogue("pending update times out", false, function(frame)
            frame.rewardUpdator = { t = 0, IsShown = function() return true end }
        end)
        Dialogue("manual choice erased between samples stays manual", false, function(frame)
            result.Flush(2); frame:SelectRewardChoice(1); frame.rewardChoiceID = nil
        end, 1)
        Dialogue("hide and reopen between samples", false, function(frame)
            result.Flush(3); frame:OnHide()
        end)
        Dialogue("late close", false, function() result.Flush(4); result.Event("QUEST_FINISHED") end)
        Dialogue("late switch", false, function() result.Flush(4); env.TEST_DETAIL.id = 105 end)
        Dialogue("same choice already selected", false, function(frame) frame.rewardChoiceID = 2 end)
        Dialogue("other choice already selected", false, function(frame) frame.rewardChoiceID = 1 end)
        Dialogue("native hand selection", false, function() env.QuestInfoFrame.itemChoice = 1 end)
        Dialogue("closed", false, function() result.Event("QUEST_FINISHED") end)
        Dialogue("quest changed", false, function() env.TEST_DETAIL.id = 105 end)
        Dialogue("stale page", false, function(frame) frame.questID = 105 end)
        Dialogue("wrong handler", false, function(frame) frame.handler = "HandleQuestDetail" end)
        Dialogue("wrong item", false, function(_, pool) pool[2].itemID = 33 end)
        Dialogue("duplicate index", false, function(_, pool) pool[2].index = 1 end)
        Dialogue("missing button", false, function(_, pool) pool[3] = nil end)
        Dialogue("shift during delay", false, function() env.TEST_SHIFT = true end)
        Dialogue("fee during delay", false, function() env.TEST_DETAIL.money = 1 end)
        Dialogue("unverified handler version", false, function() env.TEST_META.DialogueUI.Version = "new" end)
        Dialogue("hidden while waiting", false, function(frame)
            frame.deferredEvent = "QUEST_COMPLETE"; result.Flush(1)
            frame.deferredEvent = nil; frame.IsVisible = function() return false end
        end)
        Dialogue("paused during delay", false, function() Set("paused", true) end)
        Set("paused", false)
        Dialogue("takeover during delay", false, function() env.TEST_LOADED.NDui = true end)
        env.TEST_LOADED.NDui = nil
        Dialogue("confirmation during delay", false, function() env.StaticPopup_Visible = function() return true end end)
        env.StaticPopup_Visible = nil
        -- Installed but not replacing the UI (e.g. disabled in instances).
        env.QuestInfoFrame = { rewardsFrame = rewards, itemChoice = 0 }
        selections, highlighted = 0, nil
        Talk(NPC_A, "Quartermaster"); Reset(); ShowPage(104, "QUEST_COMPLETE")
        result.Flush(6)
        check(selections == 1 and highlighted == buttons[2] and claims == 0, "inactive replacement leaves native preselection")
        Close()
        env.TEST_LOADED.DialogueUI, env.TEST_META.DialogueUI = nil, nil
        env.GetQuestReward = claim
        env.QuestInfoFrame, env.QuestInfoRewardsFrame, env.QuestInfoItemHighlight = nil, nil, nil
        env.QuestFrameRewardPanel, env.QuestInfoItem_OnClick = nil, nil
        Set("highestValue", false)
    end

    -- A reward chosen by the player can unlock two quests that weren't in the original list.
    for _, listFirst in ipairs({ false, true }) do
        Define(107, "Offer D")
        Setup({ { id = 104, title = "Ready Choice", complete = true } }, {},
            { { id = 104, title = "Ready Choice", complete = true } })
        OpenGossip()
        quest:Hide(); result.Event("QUEST_FINISHED")
        env.TEST_LOG, env.TEST_ACTIVE = {}, {}
        env.TEST_AVAILABLE = { { id = 102, title = "Offer B" }, { id = 107, title = "Offer D" } }
        if listFirst then
            gossip:Show(); result.Event("GOSSIP_SHOW")
            result.Event("QUEST_TURNED_IN", 101)
            result.Flush()
            check(Calls() == "SelectActive:104,CompleteQuest:104", "an unrelated turn-in does not resume the reward page")
        else
            result.Flush()
        end
        result.Event("QUEST_TURNED_IN", 104)
        if not listFirst then gossip:Show(); result.Event("GOSSIP_SHOW") end
        result.Flush()
        Pump()
        check(Calls() == "SelectActive:104,CompleteQuest:104,SelectAvailable:102,AcceptQuest:102,SelectAvailable:107,AcceptQuest:107",
            "manual reward then refreshed list: both newly unlocked quests accepted (" .. Calls() .. ")")
        Close()
    end

    Setup({ { id = 105, title = "Ready Paid", complete = true } }, {}, { { id = 105, title = "Ready Paid", complete = true } })
    OpenGossip()
    check(not Calls():find("GetQuestReward:", 1, true), "money cost stops at the native reward page")
    Close()

    -- Single switch: only the matching step runs.
    Set("autoAccept", false)
    StandardMenu()
    OpenGossip()
    check(Calls() == "SelectActive:101,CompleteQuest:101,GetQuestReward:101/0", "auto turn-in only (" .. Calls() .. ")")
    Close()
    Set("autoAccept", true)
    Set("autoTurnIn", false)
    StandardMenu()
    OpenGossip()
    check(Calls() == "SelectAvailable:102,AcceptQuest:102", "auto-accept only (" .. Calls() .. ")")
    Close()
    Set("autoTurnIn", true)

    -- Mixed menu: quests plus a gossip option -> quests first (2026-12-02), option untouched.
    StandardMenu()
    env.TEST_OPTIONS = { "Let me browse your goods." }
    OpenGossip()
    check(Calls() == "SelectActive:101,CompleteQuest:101,GetQuestReward:101/0,SelectAvailable:102,AcceptQuest:102", "mixed menu: quests first, option untouched (" .. Calls() .. ")")
    Close()
    -- User report 2026-12-02 (历史学家): one offered quest + one chat line,
    -- no priority list -> the quest is accepted, the chat line untouched.
    Setup({}, { { id = 102, title = "Offer B" } }, {}, { "Tell me more about the family." })
    OpenGossip()
    check(Calls() == "SelectAvailable:102,AcceptQuest:102", "one quest + one chat line: quest accepted (" .. Calls() .. ")")
    Close()

    -- Direct QUEST_DETAIL: accept when allowed, never a blocked quest.
    Setup({}, {}, {})
    Talk(NPC_B, "Courier")
    ShowPage(102, "QUEST_DETAIL")
    Pump()
    check(Calls() == "AcceptQuest:102", "direct QUEST_DETAIL accepted (" .. Calls() .. ")")
    Close()
    Setup({}, {}, {})
    Talk(NPC_B, "Courier")
    ShowPage(103, "QUEST_DETAIL")
    Pump()
    check(not Has(env.TEST_CALLS, "AcceptQuest:103"), "direct QUEST_DETAIL of a blocked quest not accepted")
    Close()
    -- Direct QUEST_PROGRESS / QUEST_COMPLETE turn in under the same rules.
    Setup({ { id = 101, title = "Ready A", complete = true } }, {}, {})
    Talk(NPC_B, "Courier")
    ShowPage(101, "QUEST_PROGRESS")
    Pump()
    check(Calls() == "CompleteQuest:101,GetQuestReward:101/0", "direct progress page turned in (" .. Calls() .. ")")
    Close()
    -- QUEST_ACCEPT_CONFIRM (shared quest) is never confirmed.
    Setup({}, {}, {})
    Talk(NPC_B, "Courier")
    env.TEST_DETAIL = { id = 102, title = "Offer B" }
    result.Event("QUEST_ACCEPT_CONFIRM", "Friend", "Offer B", 102)
    Pump()
    check(#env.TEST_CALLS == 0, "QUEST_ACCEPT_CONFIRM not confirmed")
    Close()

    -- User trace 2026-12-02: six quests; after five accepts the NPC opens the
    -- last quest's page directly instead of its list.  All six are accepted.
    do
        local six = {}
        for id = 801, 806 do Define(id, "Order " .. id); six[#six + 1] = { id = id, title = "Order " .. id } end
        Setup({}, six, {})
        env.TEST_DIRECT_LAST = true
        OpenGossip()
        env.TEST_DIRECT_LAST = nil
        local accepted = 0
        for _, call in ipairs(env.TEST_CALLS) do if call:match("^AcceptQuest:") then accepted = accepted + 1 end end
        check(accepted == 6 and Calls():find("AcceptQuest:806", 1, true) ~= nil, "six quests: last one opened directly is accepted")
        -- The panel also lists this NPC's earlier catalog quests (plan §3.2,
        -- 2026-12-02); the six accepted here must all read 已接.
        local rows = yni.NPCInteraction.GetRows()
        local activeRows = 0
        for _, row in ipairs(rows) do
            if row.id >= 801 and row.id <= 806 and row.status == "active" then activeRows = activeRows + 1 end
        end
        check(activeRows == 6, "panel keeps quests accepted in this visit as 已接")
        Close()
    end

    -- Shift at the start: manual for this interaction only.
    StandardMenu()
    env.TEST_SHIFT = true
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    env.TEST_SHIFT = false
    Pump()
    check(#env.TEST_CALLS == 0 and yni.AutoQuest.IsManual(), "Shift: no action for the interaction")
    check(handle:IsExpanded() and handle:GetPanel():IsShown(), "panel open during the manual interaction")
    local stateText = yni.AutoQuest.GetStateText()
    check(stateText == yni.T("NPC.AUTO_MANUAL"), "panel state reads manual")
    -- The player opens a quest themselves: still nothing automatic.
    gossip:Hide(); result.Event("GOSSIP_CLOSED")
    ShowPage(102, "QUEST_DETAIL")
    Pump()
    check(#env.TEST_CALLS == 0, "Shift interaction stays manual on quest pages")
    -- User test 2026-12-01: the player releases Shift and accepts a quest by
    -- hand; the NPC's list returning must stay manual (no auto accept of the rest).
    quest:Hide(); result.Event("QUEST_FINISHED")
    result.Event("QUEST_ACCEPTED", 102)
    result.Flush()
    gossip:Show(); result.Event("GOSSIP_SHOW")
    Pump()
    check(#env.TEST_CALLS == 0 and yni.AutoQuest.IsManual(), "manual visit stays manual when the list returns")
    Close()
    check(not yni.AutoQuest.IsManual(), "manual state ends when the dialog closes")
    StandardMenu()
    OpenGossip()
    check(Calls() == "SelectActive:101,CompleteQuest:101,GetQuestReward:101/0,SelectAvailable:102,AcceptQuest:102",
        "next interaction is automatic again")
    Close()

    -- Paused disables automation.
    Set("paused", true)
    StandardMenu()
    OpenGossip()
    check(#env.TEST_CALLS == 0 and not yni.IsAutoAcceptEnabled(), "paused: no automatic action")
    check(yni.AutoQuest.GetStateText() == yni.T("NPC.AUTO_PAUSED"), "panel state reads paused")
    Close()
    Set("paused", false)

    -- Third-party automation loaded: yield.
    env.TEST_LOADED["!Pig"] = true
    env.PIGA = { Interaction = { AutoDialogue = true, AutoJierenwu = false, AutoJiaorenwu = false } }
    check(yni.AutoQuest.GetYield() == nil, "!Pig with auto accept/turn-in off does not take over")
    env.PIGA.Interaction.AutoJiaorenwu = true
    check(yni.AutoQuest.GetYield() == "!Pig", "!Pig with auto turn-in on takes over")
    env.PIGA = nil
    -- NDui QuickQuest (C.db.Misc.AutoQuest via _G.NDui[2]) and Questie
    -- (profile.autoAccept.enabled / profile.autocomplete), verified against
    -- their installed sources.
    env.TEST_LOADED["!Pig"] = nil
    env.TEST_LOADED["NDui"] = true
    env.NDui = { {}, { db = { Misc = { AutoQuest = false } } } }
    check(yni.AutoQuest.GetYield() == nil, "NDui with QuickQuest off does not take over")
    env.NDui[2].db.Misc.AutoQuest = true
    check(yni.AutoQuest.GetYield() == "NDui QuickQuest", "NDui with QuickQuest on takes over")
    env.TEST_LOADED["NDui"], env.NDui = nil, nil
    env.TEST_LOADED["Questie"] = true
    env.Questie = { db = { profile = { autoAccept = { enabled = false }, autocomplete = false } } }
    check(yni.AutoQuest.GetYield() == nil, "Questie with auto accept/complete off does not take over")
    env.Questie.db.profile.autocomplete = true
    check(yni.AutoQuest.GetYield() == "Questie", "Questie with auto complete on takes over")
    env.TEST_LOADED["Questie"], env.Questie = nil, nil
    env.TEST_LOADED["!Pig"] = true
    StandardMenu()
    OpenGossip()
    check(#env.TEST_CALLS == 0 and yni.AutoQuest.GetYield() == "!Pig", "third-party automation: YNI yields")
    -- Step 5 (intentional): the line also reports 服务直达 / the dialogue
    -- yield; !Pig without readable settings yields both.
    check(yni.AutoQuest.GetStateText() == yni.T("NPC.AUTO_YIELDED", "!Pig") .. yni.T("NPC.STATE_SEPARATOR")
        .. yni.T("NPC.DIALOGUE_YIELDED", "!Pig"), "panel state names the addon")
    Close()
    env.TEST_LOADED["!Pig"] = nil
    env.TEST_LOADED["Leatrix_Plus"] = true
    env.LeaPlusDB = { AutomateQuests = "Off" }
    check(yni.AutoQuest.GetYield() == nil, "Leatrix Plus with quest automation off does not take over")
    env.LeaPlusDB.AutomateQuests = "On"
    check(yni.AutoQuest.GetYield() == "Leatrix Plus", "Leatrix Plus with quest automation on takes over")
    env.TEST_LOADED["Leatrix_Plus"], env.LeaPlusDB = nil, nil

    -- Panel state line text when on.
    StandardMenu()
    Set("autoTurnIn", false)
    Talk(NPC_A, "Quartermaster")
    gossip:Show()
    result.Event("GOSSIP_SHOW")
    Pump()
    local line = yni.AutoQuest.GetStateText()
    -- Step 5 (intentional): 服务直达 (default on) follows the two switches.
    check(line == yni.T("NPC.AUTO_STATE", yni.T("NPC.AUTO_ON"), yni.T("NPC.AUTO_OFF")) .. yni.T("NPC.STATE_SEPARATOR")
        .. yni.T("NPC.SERVICE_STATE", yni.T("NPC.AUTO_ON")), "state line shows both switches")
    local shownLine
    for _, child in ipairs(handle:GetContent().children) do
        if child.GetText and child:GetText() == line and child:IsShown() then shownLine = child end
    end
    check(shownLine ~= nil and shownLine.textColor and shownLine.textColor[1] == Core.UITheme.Colors.muted[1],
        "panel renders the muted state line")
    Close()
    Set("autoTurnIn", true)

    -- Panel follows the host and the expansion default.
    check(handle.spec.keepOnHostHide == nil, "panel registered without keepOnHostHide")
    local panelSettings = yni.GetPanelSettings()
    check(panelSettings.defaultState == "last" and panelSettings.lastExpanded == true, "panel default is keep-last, first open")
    Set("autoAccept", false); Set("autoTurnIn", false)
    StandardMenu()
    OpenGossip()
    check(handle:IsExpanded(), "first interaction opens the panel")
    Close()
    check(not handle:GetPanel():IsShown() and not handle:IsDetached(), "panel closes with the NPC frame")
    check(panelSettings.lastExpanded == true, "host hide does not overwrite the last state")
    OpenGossip()
    handle.button:GetScript("OnClick")(handle.button)
    check(not handle:IsExpanded() and panelSettings.lastExpanded == false, "entry button collapse records closed")
    Close()
    check(panelSettings.lastExpanded == false, "closing the dialog keeps the recorded state")
    OpenGossip()
    check(not handle:IsExpanded(), "last state closed: next NPC keeps it closed")
    handle.button:GetScript("OnClick")(handle.button)
    check(handle:IsExpanded() and panelSettings.lastExpanded == true, "entry button expand records open")
    local closeButton = handle:GetPanel().close
    closeButton:GetScript("OnClick")(closeButton)
    check(not handle:IsExpanded() and panelSettings.lastExpanded == false, "× records closed")
    Close()
    yni.SetPanelDefaultState("open")
    OpenGossip()
    check(handle:IsExpanded(), "default open: panel opens even after a closed last state")
    Close()
    yni.SetPanelDefaultState("closed")
    handle.button:Show()
    OpenGossip()
    check(not handle:IsExpanded() and handle.button:IsShown(), "default closed: only the button shows")
    Close()
    yni.SetPanelDefaultState("last")
    -- Gossip -> quest page inside one interaction keeps the player's choice.
    OpenGossip()
    handle.button:GetScript("OnClick")(handle.button)
    gossip:Hide(); result.Event("GOSSIP_CLOSED")
    ShowPage(102, "QUEST_DETAIL")
    result.Flush()
    check(handle:IsExpanded() and handle:GetHost() == quest, "switching to the quest page keeps the open panel")
    Close()

    -- Settings workbench: section, checkboxes, yield note and dropdown persist.
    local view = Core.AccountView
    view:ShowSettings("quest-blocker")
    result.Flush()
    local settings
    for _, row in ipairs(view.frame.instances.settings.rows) do
        if row.yqbSettings and row.yqbSettings:IsShown() then settings = row.yqbSettings end
    end
    -- 2026-12-20 (intentional): a fifth switch, 在聊天栏说明自动操作.
    check(settings and settings.automationSection and #settings.automationSection.checks == 7
        and settings.panelSection and settings.panelSection.dropdown, "settings render automation and panel sections")
    if settings then
        local checks = settings.automationSection.checks
        -- 2026-12-05: the quest switches sit in their rows of the automation
        -- priority list, labelled by the item (greyed with 已关闭 while off).
        local rows = settings.automationSection.orderRows
        check(rows.accept.toggle == checks[1] and rows.turnIn.toggle == checks[2]
            and checks[1].label:GetText() == yni.T("SETTINGS.ORDER_ITEM_OFF", yni.T("SETTINGS.ORDER_ACCEPT"))
            and checks[2].label:GetText() == yni.T("SETTINGS.ORDER_ITEM_OFF", yni.T("SETTINGS.ORDER_TURN_IN"))
            and checks[3].label:GetText() == yni.T("SETTINGS.SERVICE_SHORTCUT"),
            "checkbox labels: quest switches are the list rows, 服务直达 on the heading line")
        checks[1]:GetScript("OnClick")(checks[1])
        check(runtime.autoAccept == true and not runtime.autoTurnIn, "accept checkbox toggles only autoAccept")
        checks[2]:GetScript("OnClick")(checks[2])
        check(runtime.autoTurnIn == true, "turn-in checkbox toggles autoTurnIn")
        local dropdown = settings.panelSection.dropdown
        check(dropdown.value == "last" and #dropdown.options == 3 and dropdown.options[1].label == yni.T("SETTINGS.PANEL_OPEN")
            and dropdown.options[2].label == yni.T("SETTINGS.PANEL_CLOSED") and dropdown.options[3].label == yni.T("SETTINGS.PANEL_LAST"),
            "dropdown lists open/closed/last")
        dropdown.menu.buttons[2]:GetScript("OnClick")(dropdown.menu.buttons[2])
        check(panelSettings.defaultState == "closed", "dropdown stores the default")
        check(not settings.automationSection.yieldText:IsShown(), "no yield note without third-party automation")
        env.TEST_LOADED["NDui"] = true
        view:ShowSettings("quest-blocker")
        result.Flush()
        -- Step 5 (intentional): NDui QuickQuest also selects gossip, so the
        -- dialogue yield is a second line.
        check(settings.automationSection.yieldText:IsShown()
            and settings.automationSection.yieldText:GetText() == yni.T("SETTINGS.AUTOMATION_YIELD", "NDui QuickQuest")
                .. "\n" .. yni.T("SETTINGS.DIALOGUE_YIELD", "NDui QuickQuest"),
            "settings show the yield reason")
        -- 2026-12-20 UX: the priority rows name the addon handling them.
        local rows = settings.automationSection.orderRows
        check(rows.accept.yielded == "NDui QuickQuest" and rows.vendor.yielded == "NDui QuickQuest"
            and rows.accept.label:GetText() == yni.T("SETTINGS.ORDER_ITEM_YIELDED", yni.T("SETTINGS.ORDER_ACCEPT"), "NDui QuickQuest")
            and rows.vendor.label:GetText() == yni.T("SETTINGS.ORDER_ITEM_YIELDED", yni.T("NPC.OPTION_TYPE_VENDOR"), "NDui QuickQuest"),
            "priority rows show which addon handles them")
        env.TEST_LOADED["NDui"] = nil
        view:ShowSettings("quest-blocker")
        result.Flush()
        check(rows.accept.yielded == nil and rows.vendor.yielded == nil
            and rows.vendor.label:GetText() == yni.T("NPC.OPTION_TYPE_VENDOR"), "rows drop the addon once it is gone")
        local report = settings.automationSection.checks[5]
        check(report:IsShown() and report.label:GetText() == yni.T("SETTINGS.REPORT_AUTOMATION") and runtime.reportAutomation == true,
            "chat notice switch shown, on by default")
        report:GetScript("OnClick")(report)
        check(runtime.reportAutomation == false, "chat notice switch toggles reportAutomation")
        report:GetScript("OnClick")(report)
    end
    check(not handle.errorReported and #env.TEST_ERRORS == 0, "no render or Lua errors")

    -- Persistence: a new session reads the saved switches and panel state.
    yni.SetPanelDefaultState("last")
    yni.SetPanelLastExpanded(false)
    local saved = Copy(env[StoreName(client)])
    local next = Boot(client, { [StoreName(client)] = saved })
    local nextYni = next.env.YNI
    local nextRuntime = nextYni.GetRuntimeSettings()
    check(nextRuntime.autoAccept == true and nextRuntime.autoTurnIn == true
        and nextYni.GetPanelSettings().defaultState == "last" and nextYni.GetPanelSettings().lastExpanded == false,
        "settings persist across sessions")
    local nextHandle = next.Core.AttachedPanel:Get(PANEL_ID)
    next.env.TEST_NPC_GUID, next.env.TEST_NPC_NAME = NPC_A, "Quartermaster"
    next.env.GossipFrame:Show()
    next.Event("GOSSIP_SHOW")
    check(nextHandle.button:IsShown() and not nextHandle:IsExpanded(), "last closed state survives a new session")

    -- Old store migration: missing switches become false, saved values kept.
    local old = { schemaVersion = client == "Forever" and 1 or 3, settings = { runtime = { autoReject = true, autoAbandon = false, paused = false } } }
    local migrated = Boot(client, { [StoreName(client)] = old })
    local migratedRuntime = migrated.env.YNI.GetRuntimeSettings()
    check(migratedRuntime.autoAccept == false and migratedRuntime.autoTurnIn == false and migratedRuntime.autoReject == true
        and migrated.env.YNI.GetPanelSettings().defaultState == "last" and migrated.env.YNI.GetPanelSettings().lastExpanded == true,
        "old store gains false defaults and keeps its switches")
    local kept = Boot(client, { [StoreName(client)] = { schemaVersion = client == "Forever" and 1 or 3,
        settings = { runtime = { autoAccept = true, autoTurnIn = false }, panel = { defaultState = "open", lastExpanded = false } } } })
    local keptRuntime = kept.env.YNI.GetRuntimeSettings()
    check(keptRuntime.autoAccept == true and keptRuntime.autoTurnIn == false
        and kept.env.YNI.GetPanelSettings().defaultState == "open" and kept.env.YNI.GetPanelSettings().lastExpanded == false,
        "migration never flips saved user values")
    return checker.Report()
end

local ok = true
for _, client in ipairs({ "Mists", "Forever" }) do
    if not Run(client) then ok = false end
end
os.exit(ok and 0 or 1)
