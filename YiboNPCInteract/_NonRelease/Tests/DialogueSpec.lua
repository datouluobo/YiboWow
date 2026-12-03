-- YiboNPCInteract dialogue options, 服务直达 and per-NPC option priority
-- (plan §3.4, §4, §5 step 5).  Run from the repository root with Lua 5.1:
--   lua YiboNPCInteract/_NonRelease/Tests/DialogueSpec.lua
-- Boots the workspace Core and the YiboNPCInteract source TOC of each target in
-- the business release harness.  A scripted client answers gossip option and
-- quest calls with the native frame/event sequence; the cases follow the
-- example table of plan §4 row by row.
local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local PANEL_ID = "YiboNPCInteract.npc"
local NPC_A = "Creature-0-4800-0-12-1001-0000AAAA01"
local NPC_B = "Creature-0-4800-0-12-2002-0000BBBB01"
local NPC_C = "Creature-0-4800-0-12-3003-0000CCCC01"
local NPC_D = "Creature-0-4800-0-12-4004-0000DDDD01"
local VENDOR, BANKER, GOSSIP, TRAINER, INN = 132060, 132050, 132053, 132058, 132052

-- legacy: client without C_GossipInfo.GetOptions (GetGossipOptions /
-- SelectGossipOption(index) fallback).
local function Configure(client, legacy)
    return function(env)
        getmetatable(env.UIParent).__index.GetRegions = function() return end
        env.UnitGUID = function(unit)
            if unit == "npc" then return env.TEST_NPC_GUID end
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
        env.TEST_NOW = 100
        env.GetTime = function() return env.TEST_NOW end
        env.TEST_CALLS, env.TEST_QUEUE = {}, {}
        local function Record(name, value)
            env.TEST_CALLS[#env.TEST_CALLS + 1] = name .. ":" .. tostring(value)
            env.TEST_QUEUE[#env.TEST_QUEUE + 1] = { name = name, value = value }
        end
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
        -- Menu: quests plus options { id?, name, icon?, type?, flags? }.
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
        if legacy then
            env.C_GossipInfo.GetOptions, env.C_GossipInfo.SelectOption = nil, nil
            env.GetGossipOptions = function()
                local values = {}
                for _, option in ipairs(env.TEST_OPTIONS) do
                    values[#values + 1] = option.name
                    values[#values + 1] = option.type or "gossip"
                end
                return unpack(values)
            end
            env.SelectGossipOption = function(index) Record("SelectGossipOption", index) end
        else
            env.C_GossipInfo.GetOptions = function()
                local list = {}
                for index, option in ipairs(env.TEST_OPTIONS) do
                    list[index] = { gossipOptionID = option.id, name = option.name, icon = option.icon,
                        orderIndex = index - 1, flags = option.flags or 0, status = 0, type = option.type,
                        overrideIconID = option.overrideIconID }
                end
                return list
            end
            env.C_GossipInfo.SelectOption = function(id, _, confirm)
                Record("SelectOption", tostring(id) .. (confirm and "/confirm" or ""))
            end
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
        env.TEST_DETAIL = {}
        env.GetQuestID = function() return env.TEST_DETAIL.id or 0 end
        env.GetTitleText = function() return env.TEST_DETAIL.title or "" end
        env.IsQuestCompletable = function() local entry = Find(env.TEST_DETAIL.id or 0); return entry ~= nil and entry.complete == true end
        env.GetNumQuestChoices = function() return 0 end
        env.GetQuestMoneyToGet = function() return 0 end
        env.AcceptQuest = function() Record("AcceptQuest", env.TEST_DETAIL.id) end
        env.CompleteQuest = function() Record("CompleteQuest", env.TEST_DETAIL.id) end
        env.GetQuestReward = function(choice) Record("GetQuestReward", env.TEST_DETAIL.id .. "/" .. tostring(choice)) end
        -- Follow-up service calls 服务直达 must never make (learn, reset,
        -- flight path, bind, confirmations).
        for _, name in ipairs({ "BuyTrainerService", "ConfirmTalentWipe", "TakeTaxiNode", "ConfirmBinder",
            "AcceptXPLoss", "StaticPopup_OnClick" }) do
            env[name] = function() Record("Forbidden", name) end
        end
        env.StaticPopupDialogs = {}
        env.StaticPopup_Show = function(key, text, _, data) env.TEST_POPUP = { key = key, text = text, data = data } end
        for _, name in ipairs({ "GossipFrame", "QuestFrame" }) do
            local frame = env.CreateFrame("Frame", name, env.UIParent)
            frame:SetSize(384, 512)
            frame:Hide()
        end
    end
end

local function StoreName(client)
    return client == "Forever" and "YiboNPCInteractForeverDB" or "YiboNPCInteractDB"
end

local function Boot(client, saved, legacy)
    return Harness.Boot({
        client = client, locale = "zhCN", coreRoot = "YiboCore", coreManifest = "YiboCore_" .. client .. ".toc",
        configure = Configure(client, legacy), saved = saved and { [StoreName(client)] = saved } or nil,
        addon = "YiboNPCInteract", registrationOwner = "YiboQuestBlocker", addonRoot = "YiboNPCInteract",
        addonManifest = "YiboNPCInteract_" .. client .. ".toc",
    })
end

local function Remove(list, id)
    for index = #list, 1, -1 do if list[index].id == id then table.remove(list, index) end end
end

-- One booted session with the scripted client.
local function Session(result)
    local s = { result = result, env = result.env, yni = result.env.YNI, Core = result.Core }
    local env = s.env
    local gossip, quest = env.GossipFrame, env.QuestFrame
    s.handle = s.Core.AttachedPanel:Get(PANEL_ID)
    s.T = s.yni.T
    local function ShowPage(id, event)
        env.TEST_DETAIL = { id = id, title = "Quest " .. id }
        if not quest:IsShown() then quest:Show() end
        result.Event(event)
    end
    local function ReturnToList()
        result.Flush()
        if #env.TEST_AVAILABLE + #env.TEST_ACTIVE + #env.TEST_OPTIONS > 0 then
            gossip:Show()
            result.Event("GOSSIP_SHOW")
        end
    end
    function s.Pump()
        local steps = 0
        while #env.TEST_QUEUE > 0 and steps < 40 do
            steps = steps + 1
            local call = table.remove(env.TEST_QUEUE, 1)
            if call.name == "SelectOption" or call.name == "SelectGossipOption" then
                -- A service closes the gossip; a plain option shows the next
                -- layer when the case defines one.
                gossip:Hide()
                result.Event("GOSSIP_CLOSED")
                if env.TEST_NEXT_LAYER then
                    env.TEST_OPTIONS, env.TEST_NEXT_LAYER = env.TEST_NEXT_LAYER, nil
                    gossip:Show()
                    result.Event("GOSSIP_SHOW")
                end
            elseif call.name == "SelectActive" or call.name == "SelectAvailable" then
                gossip:Hide()
                result.Event("GOSSIP_CLOSED")
                ShowPage(call.value, call.name == "SelectAvailable" and "QUEST_DETAIL" or "QUEST_PROGRESS")
            elseif call.name == "CompleteQuest" then
                ShowPage(call.value, "QUEST_COMPLETE")
            elseif call.name == "GetQuestReward" then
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
    end
    function s.Menu(options, available, active, log)
        env.TEST_OPTIONS, env.TEST_AVAILABLE, env.TEST_ACTIVE, env.TEST_LOG = options or {}, available or {}, active or {}, log or {}
        env.TEST_CALLS, env.TEST_QUEUE = {}, {}
    end
    function s.Open(guid, shift)
        env.TEST_NPC_GUID, env.TEST_NPC_NAME = guid or NPC_A, "Merchant"
        env.TEST_SHIFT = shift == true
        gossip:Show()
        result.Event("GOSSIP_SHOW")
        env.TEST_SHIFT = false
        s.Pump()
    end
    function s.Close()
        if gossip:IsShown() then gossip:Hide(); result.Event("GOSSIP_CLOSED") end
        if quest:IsShown() then quest:Hide(); result.Event("QUEST_FINISHED") end
        env.TEST_NPC_GUID, env.TEST_NPC_NAME, env.TEST_QUESTNPC_GUID = nil, nil, nil
        result.Flush()
        env.TEST_NOW = env.TEST_NOW + 60
    end
    function s.Calls() return table.concat(env.TEST_CALLS, ",") end
    function s.Set(key, value) s.yni.SetProcessingOption(key, value) end
    function s.Add(key, choice) return s.yni.NPCChoices.Add(key, choice) end
    function s.List(key) return s.yni.NPCChoices.GetList(key) end
    -- Panel helpers: visible rows of each kind, section headers by title.
    function s.Children()
        local list = {}
        for _, child in ipairs(s.handle:GetContent().children) do
            if child:IsShown() then list[#list + 1] = child end
        end
        table.sort(list, function(a, b) return (a.points[1] and a.points[1][5] or 0) > (b.points[1] and b.points[1][5] or 0) end)
        return list
    end
    function s.OptionRows()
        local list = {}
        for _, child in ipairs(s.Children()) do
            if child.kind == "option" or child.kind == "missing" then list[#list + 1] = child end
        end
        return list
    end
    function s.QuestRow(id)
        for _, child in ipairs(s.Children()) do if child.questID == id then return child end end
    end
    function s.Header(title)
        for _, child in ipairs(s.Children()) do
            if child.label and child.auto and child.label:GetText() == title then return child end
        end
    end
    function s.Click(control) control:GetScript("OnClick")(control) end
    return s
end

local function Opt(id, name, icon, extra)
    local option = { id = id, name = name, icon = icon }
    for key, value in pairs(extra or {}) do option[key] = value end
    return option
end

local function Run(client)
    local checker = Harness.Checker("Dialogue " .. client)
    local check = checker.Check
    local s = Session(Boot(client))
    local env, yni, T = s.env, s.yni, s.T
    local db = yni.GetDatabase()
    local Choices = yni.NPCChoices
    local function AddOpt(key, id, text, kind) return s.Add(key, { kind = "option", option = { id = id, text = text, type = kind or "gossip" } }) end
    local function AddQuest(key, kind, id) return s.Add(key, { kind = kind, questID = id }) end
    local function Forbidden() return s.Calls():find("Forbidden", 1, true) ~= nil end

    -- Defaults and migration.
    local runtime = yni.GetRuntimeSettings()
    check(runtime.serviceShortcut == true and runtime.autoAccept == false and runtime.autoTurnIn == false,
        "服务直达 defaults on, quest switches off")
    check(type(db.npcChoices) == "table" and next(db.npcChoices) == nil, "npcChoices starts empty")

    -- Classification evidence: icon file IDs, texture paths, type strings.
    local Classify = Choices.Classify
    check(Classify({ icon = VENDOR }) == "vendor" and Classify({ icon = BANKER }) == "banker"
        and Classify({ icon = GOSSIP }) == "gossip", "icon file IDs classify vendor / banker / gossip")
    check(Classify({ icon = "Interface\\GossipFrame\\VendorGossipIcon" }) == "vendor"
        and Classify({ icon = "Interface/GossipFrame/BankerGossipIcon.blp" }) == "banker"
        and Classify({ type = "vendor" }) == "vendor" and Classify({ type = "banker" }) == "banker",
        "texture paths and legacy type strings classify too")
    check(Classify({ icon = TRAINER }) == "trainer" and Classify({ type = "trainer" }) == "trainer"
        and Classify({ type = "taxi" }) == "taxi" and Classify({ icon = INN }) == "binder"
        and Classify({ icon = "interface/gossipframe/bindergossipicon.blp" }) == "binder" and Classify({ type = "binder" }) == "binder",
        "trainer / taxi / binder classify from their icon IDs and type strings")
    check(Classify({ icon = TRAINER, type = "taxi" }) == "other" and Classify({ icon = GOSSIP, type = "trainer" }) == "other"
        and Classify({ icon = INN, flags = 1 }) == "other" and Classify({ icon = TRAINER, overrideIconID = INN }) == "other"
        and Classify({ icon = 132999 }) == "other" and Classify({ type = "battlemaster" }) == "other",
        "conflicting, flagged or unverified trainer/taxi/binder shapes are other")
    -- Forever flight master as captured in game 2026-12-02 (icon 132057, no type).
    check(Classify({ gossipOptionID = 96455, name = "我需要空运服务。", icon = 132057, flags = 0, status = 0 }) == "taxi",
        "Forever flight master icon 132057 classifies as taxi")
    check(Classify({ icon = VENDOR, type = "banker" }) == "other" and Classify({ icon = VENDOR, flags = 1 }) == "other"
        and Classify({}) == "other" and Classify(nil) == "other", "unknown, conflicting or flagged options are other")
    check(Choices.SERVICES.trainer and Choices.SERVICES.taxi and Choices.SERVICES.binder
        and Choices.SERVICES.auction and not Choices.SERVICES.gossip and not Choices.SERVICES.other,
        "服务直达 includes auction houses and excludes dialogue and unknown options")

    -- §4 row 1: only "看看你的商品", no quests -> shop opens with 服务直达 on.
    local SHOP = { Opt(501, "看看你的商品", VENDOR) }
    s.Menu(SHOP)
    s.Open()
    check(s.Calls() == "SelectOption:501", "single vendor option opened by 服务直达 (" .. s.Calls() .. ")")
    s.Close()
    s.Menu({ Opt(502, "我想存点东西", BANKER) })
    s.Open()
    check(s.Calls() == "SelectOption:502", "single personal bank option opened (" .. s.Calls() .. ")")
    s.Close()
    local fitch = "Creature-0-4800-0-12-8719-0000AAAA01"
    local auction = Opt(113771, "我要查看拍卖的物品。", 528409)
    s.Menu({ auction })
    s.Open(fitch)
    check(Choices.Classify(auction) == "auction" and s.Calls() == "SelectOption:113771",
        "Fitch's verified option opens the auction house (" .. s.Calls() .. ")")
    s.Close()
    s.Menu({ Opt(113771, auction.name, auction.icon, { flags = 1 }) })
    s.Open(fitch)
    check(#env.TEST_CALLS == 0, "a flagged auction option does not open automatically")
    s.Close()
    -- New services: trainer and innkeeper by icon (flight by type string in
    -- the legacy client below).  Only the window is opened.
    local TRAIN = { Opt(503, "训练我", TRAINER) }
    local INNKEEPER = { Opt(504, "把这家旅店设为我的家", INN) }
    s.Menu(TRAIN); s.Open()
    check(s.Calls() == "SelectOption:503", "single trainer option opened by 服务直达 (" .. s.Calls() .. ")")
    s.Close()
    s.Menu(INNKEEPER); s.Open()
    check(s.Calls() == "SelectOption:504" and not Forbidden(), "single innkeeper option opened, never binds (" .. s.Calls() .. ")")
    s.Close()
    s.Set("serviceShortcut", false)
    s.Menu(SHOP); s.Open()
    check(#env.TEST_CALLS == 0, "服务直达 off: shop not opened")
    s.Close()
    s.Menu(TRAIN); s.Open()
    check(#env.TEST_CALLS == 0, "服务直达 off: trainer not opened")
    s.Close()
    s.Set("serviceShortcut", true)
    s.Set("paused", true)
    s.Menu(SHOP); s.Open()
    check(#env.TEST_CALLS == 0 and not yni.IsServiceShortcutEnabled(), "paused: shop not opened")
    s.Close()
    s.Menu(INNKEEPER); s.Open()
    check(#env.TEST_CALLS == 0, "paused: innkeeper not opened")
    s.Close()
    s.Set("paused", false)
    s.Menu(SHOP); s.Open(NPC_A, true)
    check(#env.TEST_CALLS == 0, "Shift: shop not opened")
    s.Close()
    s.Menu(TRAIN); s.Open(NPC_A, true)
    check(#env.TEST_CALLS == 0, "Shift: trainer not opened")
    s.Close()
    env.TEST_LOADED["!Pig"] = true
    env.PIGA = { Interaction = { AutoDialogue = true, AutoJierenwu = false, AutoJiaorenwu = false } }
    s.Menu(SHOP); s.Open()
    check(#env.TEST_CALLS == 0 and yni.AutoQuest.GetDialogueYield() == "!Pig" and yni.AutoQuest.GetYield() == nil,
        "!Pig AutoDialogue on: YNI yields dialogue only")
    s.Close()
    s.Menu(INNKEEPER); s.Open()
    check(#env.TEST_CALLS == 0, "dialogue yield: innkeeper not opened")
    check(yni.AutoQuest.GetStateText():find(T("NPC.DIALOGUE_YIELDED", "!Pig"), 1, true) ~= nil,
        "panel state line names the dialogue yield")
    s.Close()
    -- Quests are not affected by the dialogue yield.
    s.Set("autoAccept", true)
    s.Menu({}, { { id = 601, title = "Offer" } })
    s.Open()
    check(s.Calls() == "SelectAvailable:601,AcceptQuest:601", "dialogue yield does not stop quest automation (" .. s.Calls() .. ")")
    s.Close()
    s.Set("autoAccept", false)
    env.PIGA.Interaction.AutoDialogue = false
    s.Menu(SHOP); s.Open()
    check(s.Calls() == "SelectOption:501", "!Pig with AutoDialogue off: shop opened")
    s.Close()
    env.TEST_LOADED["!Pig"], env.PIGA = nil, nil
    env.TEST_LOADED["Leatrix_Plus"] = true
    env.LeaPlusDB = { AutomateGossip = "On", AutomateQuests = "Off" }
    check(yni.AutoQuest.GetDialogueYield() == "Leatrix Plus" and yni.AutoQuest.GetYield() == nil,
        "Leatrix Plus automate gossip yields dialogue only")
    env.LeaPlusDB.AutomateGossip = "Off"
    check(yni.AutoQuest.GetDialogueYield() == nil, "Leatrix Plus with automate gossip off does not take over")
    env.TEST_LOADED["Leatrix_Plus"], env.LeaPlusDB = nil, nil
    -- Single plain dialogue needs a priority list; unknown services never open.
    s.Menu({ Opt(510, "告诉我关于这里的事", GOSSIP) })
    s.Open()
    check(#env.TEST_CALLS == 0, "single plain dialogue without a priority list: nothing")
    s.Close()
    s.Menu({ Opt(511, "带我去战场", 132051) })
    s.Open()
    check(#env.TEST_CALLS == 0, "single unknown service (battlemaster icon): nothing")
    s.Close()
    s.Menu({ Opt(512, "训练我", TRAINER, { flags = 1 }) })
    s.Open()
    check(#env.TEST_CALLS == 0, "flagged trainer option (other): nothing")
    s.Close()

    -- 2026-12-02 rule: no quests, exactly one service, the rest plain 对话.
    s.Menu({ Opt(513, "闲聊", GOSSIP), Opt(514, "看看你的商品", VENDOR) })
    s.Open()
    check(s.Calls() == "SelectOption:514", "service + one plain dialogue: service opened (" .. s.Calls() .. ")")
    s.Close()
    s.Menu({ Opt(513, "闲聊", GOSSIP), Opt(515, "再见", GOSSIP), Opt(516, "训练我", TRAINER) })
    s.Open()
    check(s.Calls() == "SelectOption:516", "service + two plain dialogues: service opened (" .. s.Calls() .. ")")
    s.Close()
    s.Menu({ Opt(514, "看看你的商品", VENDOR), Opt(517, "带我去战场", 132051) })
    s.Open()
    check(#env.TEST_CALLS == 0, "service + 其它服务: no shortcut")
    s.Close()
    s.Menu({ Opt(514, "看看你的商品", VENDOR), Opt(518, "我想存点东西", BANKER) })
    s.Open()
    check(#env.TEST_CALLS == 0, "two services: no shortcut")
    s.Close()
    s.Menu({ Opt(514, "看看你的商品", VENDOR), Opt(513, "闲聊", GOSSIP) }, { { id = 602, title = "Offer" } })
    s.Open()
    check(#env.TEST_CALLS == 0, "service + dialogue + a quest: no shortcut")
    s.Close()
    s.Set("serviceShortcut", false)
    s.Menu({ Opt(513, "闲聊", GOSSIP), Opt(514, "看看你的商品", VENDOR) })
    s.Open()
    check(#env.TEST_CALLS == 0, "service + dialogue with 服务直达 off: no shortcut")
    s.Close()
    s.Set("serviceShortcut", true)
    s.Menu({ Opt(513, "闲聊", GOSSIP), Opt(514, "看看你的商品", VENDOR) })
    s.Open(NPC_A, true)
    check(#env.TEST_CALLS == 0, "service + dialogue with Shift: no shortcut")
    s.Close()
    -- Weapon master (MoP 吴平 <武器大师>).  No local source names the
    -- training option's icon: an unmapped icon stays 其它服务 (no shortcut)
    -- and /yni debug prints the raw fields for the user to report.  When the
    -- client reports the trainer icon 132058 (DialogueUI GossipData_Icon.lua:13)
    -- or type "trainer" (NDui QuickQuest.lua:210) it is 训练师 and opens.
    local WM_ASK, WM_TRAIN = "其他的武器大师能教给我什么呢？", "我想进行一些武器方面的训练"
    local WM_UNKNOWN_ICON = 9990001 -- placeholder: the real client value is unknown
    yni.AutoQuest.SetTrace(true)
    local wmMark = #env.TEST_MESSAGES
    s.Menu({ Opt(519, WM_ASK, GOSSIP), Opt(520, WM_TRAIN, WM_UNKNOWN_ICON, { overrideIconID = 0 }) })
    s.Open()
    yni.AutoQuest.SetTrace(false)
    local wmTrace = table.concat(env.TEST_MESSAGES, "\n", wmMark + 1)
    check(#env.TEST_CALLS == 0 and Choices.Classify({ icon = WM_UNKNOWN_ICON }) == "other",
        "weapon master with an unmapped training icon: 其它服务, no shortcut")
    check(wmTrace:find(T("DEBUG.OPTION_RAW", 1, WM_ASK, "519", tostring(GOSSIP), "nil", "0", "0", "nil",
            T("DEBUG.TYPE_GOSSIP")), 1, true) ~= nil
        and wmTrace:find(T("DEBUG.OPTION_RAW", 2, WM_TRAIN, "520", tostring(WM_UNKNOWN_ICON), "nil", "0", "0", "0",
            T("DEBUG.TYPE_OTHER")), 1, true) ~= nil
        and wmTrace:find(T("DEBUG.SERVICE_NOT_SINGLE", 0, 1), 1, true) ~= nil
        and wmTrace:find(T("DEBUG.NEEDS_CHOICE", 2), 1, true) ~= nil,
        "/yni debug lists gossipOptionID, icon, type, flags, status, overrideIconID per option")
    s.Close()
    s.Menu({ Opt(519, WM_ASK, GOSSIP), Opt(520, WM_TRAIN, TRAINER) })
    s.Open()
    check(s.Calls() == "SelectOption:520" and not Forbidden(),
        "weapon master with trainer icon 132058: training opened, nothing learned (" .. s.Calls() .. ")")
    s.Close()
    s.Menu({ Opt(519, WM_ASK, GOSSIP), Opt(520, WM_TRAIN, nil, { type = "trainer" }) })
    s.Open()
    check(s.Calls() == "SelectOption:520", "weapon master with type trainer: training opened (" .. s.Calls() .. ")")
    s.Close()
    -- The icon table is the extension point: a reported icon added there
    -- classifies as 训练师 at once.
    Choices.ICON_TYPES[WM_UNKNOWN_ICON] = "trainer"
    s.Menu({ Opt(519, WM_ASK, GOSSIP), Opt(520, WM_TRAIN, WM_UNKNOWN_ICON) })
    s.Open()
    check(s.Calls() == "SelectOption:520", "icon added to ICON_TYPES: weapon master opens (" .. s.Calls() .. ")")
    s.Close()
    Choices.ICON_TYPES[WM_UNKNOWN_ICON] = nil
    -- Two services trace why the shortcut was not used.
    yni.AutoQuest.SetTrace(true)
    wmMark = #env.TEST_MESSAGES
    s.Menu({ Opt(514, "看看你的商品", VENDOR), Opt(518, "我想存点东西", BANKER), Opt(513, "闲聊", GOSSIP) })
    s.Open()
    yni.AutoQuest.SetTrace(false)
    check(table.concat(env.TEST_MESSAGES, "\n", wmMark + 1):find(T("DEBUG.SERVICE_NOT_SINGLE", 2, 0), 1, true) ~= nil,
        "debug trace explains two services: no shortcut")
    s.Close()

    -- §4 row 2: three plain options, one ranked.
    local THREE = { Opt(521, "第一句", GOSSIP), Opt(522, "第二句", GOSSIP), Opt(523, "第三句", GOSSIP) }
    s.Menu(THREE)
    s.Open(NPC_B)
    check(#env.TEST_CALLS == 0, "three options, no priority list: menu left")
    s.Close()
    check(AddOpt("npc:2002", 522, "第二句") and db.npcChoices["npc:2002"].list[1].optionID == 522
        and db.npcChoices["npc:2002"].list[1].kind == "option" and type(db.npcChoices["npc:2002"].list[1].savedAt) == "number",
        "adding an option stores ID, text, type, time as rank 1 of the list")
    s.Menu(THREE); s.Open(NPC_B)
    check(s.Calls() == "SelectOption:522", "rank 1 option chosen (" .. s.Calls() .. ")")
    s.Close()
    s.Menu({ THREE[3], THREE[2], THREE[1] }); s.Open(NPC_B)
    check(s.Calls() == "SelectOption:522", "rank 1 option chosen after reordering (" .. s.Calls() .. ")")
    s.Close()
    s.Menu({ THREE[1], THREE[3] }); s.Open(NPC_B)
    check(#env.TEST_CALLS == 0, "only entry missing from the menu: menu left")
    s.Close()
    -- Priority: rank 1 missing -> rank 2 executed.
    Choices.Clear("npc:2002")
    AddOpt("npc:2002", 529, "不在菜单里"); AddOpt("npc:2002", 523, "第三句")
    s.Menu(THREE); s.Open(NPC_B)
    check(s.Calls() == "SelectOption:523", "rank 1 missing: rank 2 executed (" .. s.Calls() .. ")")
    s.Close()
    -- Ambiguous rank 1 (no ID, text twice) -> rank 2.
    Choices.Clear("npc:2002")
    AddOpt("npc:2002", nil, "再说说"); AddOpt("npc:2002", 593, "别的")
    s.Menu({ Opt(591, "再说说", GOSSIP), Opt(592, "再说说", GOSSIP), Opt(593, "别的", GOSSIP) }); s.Open(NPC_B)
    check(s.Calls() == "SelectOption:593", "ambiguous rank 1 skipped: rank 2 executed (" .. s.Calls() .. ")")
    s.Close()
    s.Menu({ Opt(591, "再说说", GOSSIP), Opt(592, "再说说", GOSSIP) }); s.Open(NPC_B)
    check(#env.TEST_CALLS == 0, "ambiguous rank 1 and missing rank 2: menu left")
    s.Close()
    s.Menu({ Opt(591, "再说说", GOSSIP), Opt(594, "其它", GOSSIP) }); s.Open(NPC_B)
    check(s.Calls() == "SelectOption:591", "text-only entry matches a unique option (" .. s.Calls() .. ")")
    s.Close()
    -- One automatic option per interaction: the next layer is left alone,
    -- even when it offers the ranked option again or a single shop.
    Choices.Clear("npc:2002")
    AddOpt("npc:2002", 522, "第二句")
    s.Menu(THREE)
    env.TEST_NEXT_LAYER = { Opt(522, "第二句", GOSSIP), Opt(531, "看看你的商品", VENDOR) }
    s.Open(NPC_B)
    check(s.Calls() == "SelectOption:522" and #env.TEST_OPTIONS == 2, "one option per interaction: next layer untouched ("
        .. s.Calls() .. ")")
    -- GOSSIP_CONFIRM is never confirmed.
    s.result.Event("GOSSIP_CONFIRM", 522, "确认支付？", 1000)
    s.Pump()
    check(s.Calls() == "SelectOption:522", "GOSSIP_CONFIRM not confirmed")
    s.Close()
    -- A ranked service needs no 服务直达, also in a mixed menu.
    s.Set("serviceShortcut", false)
    Choices.Clear("npc:2002")
    AddOpt("npc:2002", 541, "看看你的商品", "vendor")
    s.Menu({ Opt(541, "看看你的商品", VENDOR), Opt(542, "闲聊", GOSSIP) }, { { id = 701, title = "Offer" } })
    s.Open(NPC_B)
    check(s.Calls() == "SelectOption:541", "ranked service in a mixed menu chosen with 服务直达 off (" .. s.Calls() .. ")")
    s.Close()
    s.Set("serviceShortcut", true)
    -- The single-service rule still applies when no list entry matched.
    s.Menu(TRAIN); s.Open(NPC_B)
    check(s.Calls() == "SelectOption:503", "list without a match: single trainer follows 服务直达 (" .. s.Calls() .. ")")
    s.Close()

    -- §4 row 3: a single completable quest (existing behaviour).
    s.Set("autoTurnIn", true)
    s.Menu({}, {}, { { id = 801, title = "Ready", complete = true } }, { { id = 801, title = "Ready", complete = true } })
    s.Open(NPC_C)
    check(s.Calls() == "SelectActive:801,CompleteQuest:801,GetQuestReward:801/0", "single ready quest turned in (" .. s.Calls() .. ")")
    s.Close()

    -- §4 row 5: blocked quest A + shop, no list: mixed, nothing.
    yni.AddBlock(811, "char", "Blocked A")
    s.Set("autoAccept", true)
    s.Menu({ Opt(551, "看看你的商品", VENDOR) }, { { id = 811, title = "Blocked A" } })
    s.Open(NPC_C)
    check(#env.TEST_CALLS == 0, "blocked quest + shop without a priority list: menu left")
    s.Close()
    -- Only entry: accept on a blocked quest -> nothing.
    AddQuest("npc:3003", "accept", 811)
    s.Menu({ Opt(551, "看看你的商品", VENDOR) }, { { id = 811, title = "Blocked A" } })
    s.Open(NPC_C)
    check(#env.TEST_CALLS == 0, "only entry accept on a blocked quest: nothing")
    s.Close()
    -- Rank 1 accept blocked -> rank 2 (the shop).
    AddOpt("npc:3003", 551, "看看你的商品", "vendor")
    s.Menu({ Opt(551, "看看你的商品", VENDOR) }, { { id = 811, title = "Blocked A" } })
    s.Open(NPC_C)
    check(s.Calls() == "SelectOption:551", "rank 1 accept blocked: rank 2 shop opened (" .. s.Calls() .. ")")
    s.Close()
    yni.RemoveBlock(811, "char")
    s.Menu({ Opt(551, "看看你的商品", VENDOR) }, { { id = 811, title = "Offer A" } })
    s.Open(NPC_C)
    check(s.Calls() == "SelectAvailable:811,AcceptQuest:811", "rank 1 accept allowed: only that quest (" .. s.Calls() .. ")")
    s.Close()

    -- §4 row 6: quest A + quest B + bank, list "1 交付 A, 2 接取 B".
    Choices.Clear("npc:3003")
    AddQuest("npc:3003", "turnIn", 821)
    local function RowSix(aComplete, withA)
        local active, log = {}, {}
        if withA then
            active[1] = { id = 821, title = "Ready A", complete = aComplete }
            log[1] = { id = 821, title = "Ready A", complete = aComplete }
        end
        s.Menu({ Opt(561, "我想存点东西", BANKER) }, { { id = 822, title = "Offer B" } }, active, log)
    end
    RowSix(true, true)
    s.Open(NPC_C)
    check(s.Calls() == "SelectActive:821,CompleteQuest:821,GetQuestReward:821/0",
        "rank 1 turn-in A: only A, list returning untouched (" .. s.Calls() .. ")")
    s.Close()
    RowSix(false, true)
    s.Open(NPC_C)
    check(s.Calls() == "SelectAvailable:822,AcceptQuest:822" and not s.Calls():find("561", 1, true), "only entry turn-in A not completable: quests first accepts B, bank untouched (" .. s.Calls() .. ")")
    s.Close()
    RowSix(true, false)
    s.Open(NPC_C)
    check(s.Calls() == "SelectAvailable:822,AcceptQuest:822", "only entry turn-in A missing: quests first accepts B (" .. s.Calls() .. ")")
    s.Close()
    s.Set("autoTurnIn", false)
    RowSix(true, true)
    s.Open(NPC_C)
    check(s.Calls() == "SelectAvailable:822,AcceptQuest:822" and not s.Calls():find("821", 1, true), "turn-in entry with auto turn-in off: A untouched, B accepted (" .. s.Calls() .. ")")
    s.Close()
    s.Set("autoTurnIn", true)
    AddQuest("npc:3003", "accept", 822)
    RowSix(false, true)
    s.Open(NPC_C)
    check(s.Calls() == "SelectAvailable:822,AcceptQuest:822", "rank 1 turn-in not completable: rank 2 accept B (" .. s.Calls() .. ")")
    s.Close()
    -- Mixed "1 交付 A, 2 商店", both cases.
    Choices.Clear("npc:3003")
    AddQuest("npc:3003", "turnIn", 821); AddOpt("npc:3003", 562, "看看你的商品", "vendor")
    local function Mixed(aComplete)
        s.Menu({ Opt(562, "看看你的商品", VENDOR), Opt(563, "闲聊", GOSSIP) }, {},
            { { id = 821, title = "Ready A", complete = aComplete } }, { { id = 821, title = "Ready A", complete = aComplete } })
    end
    Mixed(true); s.Open(NPC_C)
    check(s.Calls() == "SelectActive:821,CompleteQuest:821,GetQuestReward:821/0",
        "mixed 1 交付 A / 2 商店, A ready: only A turned in, shop not opened after (" .. s.Calls() .. ")")
    s.Close()
    Mixed(false); s.Open(NPC_C)
    check(s.Calls() == "SelectOption:562", "mixed 1 交付 A / 2 商店, A not ready: shop opened (" .. s.Calls() .. ")")
    s.Close()
    -- All entries fail -> menu left (also no single-service fallback for a
    -- menu with several options).
    s.Set("autoTurnIn", false)
    s.Menu({ Opt(564, "闲聊", GOSSIP), Opt(565, "再见", GOSSIP) }, {},
        { { id = 821, title = "Ready A", complete = true } }, { { id = 821, title = "Ready A", complete = true } })
    s.Open(NPC_C)
    check(#env.TEST_CALLS == 0, "every priority entry fails: menu left")
    s.Close()
    s.Set("autoTurnIn", true)
    -- Quest-only menus keep the step-4 behaviour (C11) without a list ...
    s.Menu({}, { { id = 831, title = "B" }, { id = 832, title = "C" } }, {}, {})
    s.Open(NPC_D)
    check(s.Calls() == "SelectAvailable:831,AcceptQuest:831,SelectAvailable:832,AcceptQuest:832",
        "quest-only menu still accepts all (" .. s.Calls() .. ")")
    s.Close()
    -- 2026-12-02 quests first: a list with no runnable entry falls back to the quests.
    AddQuest("npc:4004", "turnIn", 839)
    s.Menu({}, { { id = 833, title = "D" } }, {}, {})
    s.Open(NPC_D)
    check(s.Calls() == "SelectAvailable:833,AcceptQuest:833", "quest-only menu with an unmatched list: quests first (" .. s.Calls() .. ")")
    s.Close()
    Choices.Clear("npc:4004")

    -- Max 5 entries per NPC.
    for index = 1, 5 do AddOpt("npc:6006", 900 + index, "选项" .. index) end
    local added, reason = AddOpt("npc:6006", 906, "选项6")
    check(#s.List("npc:6006") == 5 and added == false and reason == "full" and Choices.IsFull("npc:6006"),
        "a sixth entry is refused (max 5)")
    check(select(2, AddOpt("npc:6006", 903, "选项3")) == "duplicate" or #s.List("npc:6006") == 5, "duplicate entry not added twice")
    Choices.RemoveAt("npc:6006", 2)
    local list = s.List("npc:6006")
    check(#list == 4 and list[1].optionID == 901 and list[2].optionID == 903 and list[4].optionID == 905,
        "removing rank 2 renumbers the rest")
    Choices.Clear("npc:6006")

    -- /yni debug traces which rank matched and why others were skipped.
    Choices.Clear("npc:2002")
    AddOpt("npc:2002", 529, "不在菜单里"); AddOpt("npc:2002", 523, "第三句")
    yni.AutoQuest.SetTrace(true)
    local mark = #env.TEST_MESSAGES
    s.Menu(THREE); s.Open(NPC_B)
    s.Close()
    s.Menu(SHOP); s.Open(NPC_D)
    s.Close()
    yni.AutoQuest.SetTrace(false)
    local traced = table.concat(env.TEST_MESSAGES, "\n", mark + 1)
    check(traced:find(T("DEBUG.PRIORITY_MISSING", 1), 1, true) ~= nil
        and traced:find(T("DEBUG.PRIORITY_OPTION", 2, "523", T("DEBUG.TYPE_GOSSIP")), 1, true) ~= nil
        and traced:find(T("DEBUG.SERVICE_OPEN", "501", T("DEBUG.TYPE_VENDOR")), 1, true) ~= nil
        and not traced:find("[YiboNPCInteract:", 1, true), "debug trace lists the skipped rank, the matched rank and 服务直达")

    -- Panel (§3.4): both sections, 优先级 append / remove / renumber.
    Choices.Clear("npc:2002")
    s.Menu({ Opt(571, "看看你的商品", VENDOR), Opt(572, "闲聊", GOSSIP), Opt(573, "训练我", TRAINER) },
        { { id = 841, title = "Offer" } },
        { { id = 842, title = "Ready", complete = true }, { id = 843, title = "Going" } },
        { { id = 842, title = "Ready", complete = true }, { id = 843, title = "Going" } })
    s.Set("autoAccept", false); s.Set("autoTurnIn", false)
    s.Open(NPC_B)
    check(#env.TEST_CALLS == 0, "mixed menu without a list: nothing")
    local dialogueHeader, questHeader = s.Header(T("NPC.SECTION_DIALOGUE")), s.Header(T("NPC.SECTION_QUESTS"))
    local options = s.OptionRows()
    check(dialogueHeader and questHeader and dialogueHeader.points[1][5] > questHeader.points[1][5]
        and dialogueHeader.auto:GetText() == T("NPC.COLUMN_PRIORITY") and questHeader.auto:GetText() == T("NPC.COLUMN_PRIORITY")
        and T("NPC.COLUMN_PRIORITY") == "优先级", "panel renders 对话与服务 above 任务, both with the 优先级 column")
    check(#options == 3 and options[1].name:GetText() == "看看你的商品" and options[1].status:GetText() == T("NPC.OPTION_TYPE_VENDOR")
        and options[2].status:GetText() == T("NPC.OPTION_TYPE_GOSSIP") and options[3].status:GetText() == "训练师",
        "option rows show text and type (训练师 label)")
    check(options[1].auto.kind == "secondary" and options[1].auto.label:GetText() == "" and options[1].auto.state == "default",
        "priority cell is a Core secondary button, empty when unranked")
    options[1]:GetScript("OnEnter")(options[1])
    local tip = {}
    for _, line in ipairs(env.GameTooltip.lines or {}) do tip[#tip + 1] = tostring(line.text) end
    check(table.concat(tip, "|"):find("看看你的商品", 1, true) ~= nil, "option tooltip shows the full text")
    options[1]:GetScript("OnLeave")(options[1])
    options[1].auto:GetScript("OnEnter")(options[1].auto)
    tip = {}
    for _, line in ipairs(env.GameTooltip.lines or {}) do tip[#tip + 1] = tostring(line.text) end
    check(table.concat(tip, "|"):find(T("NPC.TOOLTIP_PRIORITY"), 1, true) ~= nil
        and T("NPC.TOOLTIP_PRIORITY"):find("点击加入/移出优先级；按顺序取第一个可执行的项", 1, true) ~= nil,
        "priority tooltip explains add/remove and first runnable entry")
    options[1].auto:GetScript("OnLeave")(options[1].auto)
    check(s.QuestRow(842).auto.autoEnabled and s.QuestRow(841).auto.autoEnabled and not s.QuestRow(843).auto.autoEnabled
        and s.QuestRow(843).auto.state == "disabled", "quest 优先级 enabled for 可交 and offered 未接 only")
    s.Click(s.OptionRows()[2].auto)
    list = s.List("npc:2002")
    check(#list == 1 and list[1].kind == "option" and list[1].optionID == 572 and s.OptionRows()[2].auto.label:GetText() == "1"
        and s.OptionRows()[2].auto.state == "selected", "clicking an unranked option appends it as rank 1")
    s.Click(s.QuestRow(842).auto)
    list = s.List("npc:2002")
    check(#list == 2 and list[2].kind == "turnIn" and list[2].questID == 842 and s.QuestRow(842).auto.label:GetText() == "2"
        and s.OptionRows()[2].auto.label:GetText() == "1", "clicking 可交 appends turn-in as rank 2 (shared list)")
    s.Click(s.QuestRow(843).auto)
    check(#s.List("npc:2002") == 2, "disabled 优先级 (已接) does nothing")
    s.Click(s.QuestRow(841).auto)
    list = s.List("npc:2002")
    check(#list == 3 and list[3].kind == "accept" and list[3].questID == 841 and s.QuestRow(841).auto.label:GetText() == "3",
        "offered quest appends accept as rank 3")
    s.Click(s.OptionRows()[2].auto)
    list = s.List("npc:2002")
    check(#list == 2 and list[1].questID == 842 and s.QuestRow(842).auto.label:GetText() == "1"
        and s.QuestRow(841).auto.label:GetText() == "2" and s.OptionRows()[2].auto.label:GetText() == "",
        "clicking a ranked row removes it and renumbers")
    s.Click(s.OptionRows()[1].auto); s.Click(s.OptionRows()[2].auto)
    AddOpt("npc:2002", 598, "旧的对话")
    check(#s.List("npc:2002") == 5, "list filled to 5")
    s.Click(s.OptionRows()[3].auto)
    tip = {}
    for _, line in ipairs(env.GameTooltip.lines or {}) do tip[#tip + 1] = tostring(line.text) end
    check(#s.List("npc:2002") == 5 and s.OptionRows()[3].auto.label:GetText() == ""
        and table.concat(tip, "|"):find(T("NPC.TOOLTIP_PRIORITY_FULL"), 1, true) ~= nil,
        "full list: click ignored with a muted hint")
    options = s.OptionRows()
    local missing = options[4]
    check(missing and missing.kind == "missing" and missing.name:GetText() == T("NPC.SAVED_MISSING", "旧的对话")
        and missing.name.textColor and missing.name.textColor[1] == s.Core.UITheme.Colors.muted[1]
        and missing.auto.label:GetText() == "5", "本次未出现 row keeps its rank (5)")
    s.Click(missing.auto)
    check(#s.List("npc:2002") == 4 and #s.OptionRows() == 3, "clicking the 本次未出现 row removes it")
    s.Close()
    -- 本次未出现 at rank 1 on an NPC without catalog quests; renumber after.
    -- (Two plain dialogues: a shop + dialogue menu would now follow 服务直达
    -- once no list entry matches.)
    local NPC_E = "Creature-0-4800-0-12-5005-0000EEEE01"
    AddOpt("npc:5005", 599, "旧的对话")
    s.Menu({ Opt(574, "再见", GOSSIP), Opt(575, "闲聊", GOSSIP) })
    s.Open(NPC_E)
    options = s.OptionRows()
    check(#env.TEST_CALLS == 0 and options[3] and options[3].kind == "missing" and options[3].auto.label:GetText() == "1",
        "missing rank 1 row shown, nothing run")
    check(s.Header(T("NPC.SECTION_QUESTS")) == nil, "empty 任务 section is hidden")
    s.Click(options[2].auto)
    check(s.OptionRows()[2].auto.label:GetText() == "2" and s.OptionRows()[3].auto.label:GetText() == "1",
        "new entry appended after the missing one")
    s.Click(s.OptionRows()[3].auto)
    check(#s.List("npc:5005") == 1 and s.List("npc:5005")[1].optionID == 575 and s.OptionRows()[2].auto.label:GetText() == "1"
        and #s.OptionRows() == 2, "removing the missing row renumbers the rest")
    s.Close()
    -- Quests only: no 对话与服务 section.
    s.Menu({}, { { id = 851, title = "Only quest" } })
    s.Open(NPC_D)
    check(s.Header(T("NPC.SECTION_DIALOGUE")) == nil and s.Header(T("NPC.SECTION_QUESTS")) ~= nil, "empty 对话与服务 section is hidden")
    s.Close()
    local rows = yni.NPCInteraction.GetRows()
    check(rows[1] and rows[1].status == "notTaken", "merged status 未接 is computed")

    -- Persistence across sessions, then the clear button with confirm.
    Choices.Clear("npc:2002")
    AddOpt("npc:2002", 529, "不在菜单里"); AddOpt("npc:2002", 522, "第二句")
    local nextSession = Session(Boot(client, Harness.Copy(env[StoreName(client)])))
    local ndb = nextSession.yni.GetDatabase()
    local nlist = nextSession.yni.NPCChoices.GetList("npc:2002")
    check(#nlist == 2 and nlist[1].optionID == 529 and nlist[2].optionID == 522
        and ndb.npcChoices["npc:3003"] and #ndb.npcChoices["npc:3003"].list == 2, "priority lists persist across sessions in order")
    nextSession.Menu(THREE); nextSession.Open(NPC_B)
    check(nextSession.Calls() == "SelectOption:522", "saved list used in a new session")
    nextSession.Close()
    local view = nextSession.Core.AccountView
    view:ShowSettings("quest-blocker")
    nextSession.result.Flush()
    local settings
    for _, row in ipairs(view.frame.instances.settings.rows) do
        if row.yqbSettings and row.yqbSettings:IsShown() then settings = row.yqbSettings end
    end
    local checks = settings and settings.automationSection.checks
    check(checks and checks[3].label:GetText() == "服务直达" and checks[3]:GetChecked()
        and T("SETTINGS.SERVICE_SHORTCUT_HELP"):find("拍卖行", 1, true),
        "settings show the enabled shortcut and its help includes auction houses")
    if checks then
        local nextRuntime = nextSession.yni.GetRuntimeSettings()
        local accept, turnIn = nextRuntime.autoAccept, nextRuntime.autoTurnIn
        checks[3]:GetScript("OnClick")(checks[3])
        check(nextRuntime.serviceShortcut == false and nextRuntime.autoAccept == accept and nextRuntime.autoTurnIn == turnIn,
            "服务直达 checkbox toggles only its own switch")
    end
    local button = settings and settings.dataSection.clearChoicesButton
    check(button and button.kind == "danger" and button.label:GetText() == "清除 NPC 优先级"
        and settings.dataSection.clearButton, "second danger button 清除 NPC 优先级")
    nextSession.env.TEST_POPUP = nil
    if button then nextSession.Click(button) end
    check(nextSession.env.TEST_POPUP and nextSession.env.TEST_POPUP.text == T("SETTINGS.CLEAR_CHOICES_CONFIRM")
        and next(ndb.npcChoices) ~= nil, "clear priorities asks for confirmation first")
    local popup = nextSession.env.TEST_POPUP and nextSession.env.StaticPopupDialogs[nextSession.env.TEST_POPUP.key]
    if popup then popup.OnAccept(nil, nextSession.env.TEST_POPUP.data) end
    check(next(nextSession.yni.GetDatabase().npcChoices) == nil and next(ndb.npcCatalog) ~= nil,
        "confirmed clear wipes priorities and keeps the quest records")
    check(not nextSession.handle.errorReported and #nextSession.env.TEST_ERRORS == 0, "no Lua errors in the second session")

    -- Migration: an old store gains serviceShortcut = true; saved false kept;
    -- a single saved choice becomes a one-element list and still runs.
    local old = Boot(client, { schemaVersion = client == "Forever" and 1 or 3, settings = { runtime = { autoReject = true } } })
    local kept = Session(Boot(client, { schemaVersion = client == "Forever" and 1 or 3,
        settings = { runtime = { serviceShortcut = false } }, npcChoices = {
            ["npc:9"] = { kind = "accept", questID = 5, savedAt = 7 },
            ["npc:2002"] = { kind = "option", optionID = 523, optionText = "第三句", optionType = "gossip", savedAt = 8 } } }))
    local migrated = kept.yni.GetDatabase().npcChoices
    check(old.env.YNI.GetRuntimeSettings().serviceShortcut == true and type(old.env.YNI.GetDatabase().npcChoices) == "table"
        and kept.yni.GetRuntimeSettings().serviceShortcut == false, "migration: nil becomes true, saved values kept")
    check(type(migrated["npc:9"].list) == "table" and #migrated["npc:9"].list == 1 and migrated["npc:9"].list[1].questID == 5
        and migrated["npc:9"].list[1].savedAt == 7 and migrated["npc:9"].kind == nil and #migrated["npc:2002"].list == 1,
        "migration: single choice becomes a one-element list")
    kept.Menu(THREE); kept.Open(NPC_B)
    check(kept.Calls() == "SelectOption:523", "migrated single choice runs as rank 1 (" .. kept.Calls() .. ")")
    kept.Close()

    -- Clients without C_GossipInfo options: legacy index fallback, and the
    -- type strings "trainer" / "taxi" / "binder".
    local legacy = Session(Boot(client, nil, true))
    legacy.Menu({ { name = "Let me browse your goods.", type = "vendor" } })
    legacy.Open(NPC_A)
    check(legacy.Calls() == "SelectGossipOption:1", "legacy client: single vendor selected by index (" .. legacy.Calls() .. ")")
    legacy.Close()
    for _, kind in ipairs({ "trainer", "taxi", "binder" }) do
        legacy.Menu({ { name = "Service " .. kind, type = kind } })
        legacy.Open(NPC_A)
        check(legacy.Calls() == "SelectGossipOption:1", "legacy client: single " .. kind .. " opened (" .. legacy.Calls() .. ")")
        legacy.Close()
    end
    legacy.Menu({ { name = "Show me where I can fly.", type = "taxi" } })
    legacy.Open(NPC_A, true)
    check(#legacy.env.TEST_CALLS == 0, "legacy client: Shift keeps the flight master manual")
    legacy.Close()
    legacy.Set("serviceShortcut", false)
    legacy.Menu({ { name = "Show me where I can fly.", type = "taxi" } })
    legacy.Open(NPC_A)
    check(#legacy.env.TEST_CALLS == 0, "legacy client: 服务直达 off keeps the flight master manual")
    legacy.Close()
    legacy.Set("serviceShortcut", true)
    legacy.Menu({ { name = "Tell me more.", type = "gossip" } })
    legacy.Open(NPC_A)
    check(#legacy.env.TEST_CALLS == 0, "legacy client: plain gossip untouched")
    legacy.Close()
    check(not s.handle.errorReported and #env.TEST_ERRORS == 0 and #legacy.env.TEST_ERRORS == 0 and #kept.env.TEST_ERRORS == 0,
        "no render or Lua errors")
    return checker.Report()
end

local ok = true
for _, client in ipairs({ "Mists", "Forever" }) do
    if not Run(client) then ok = false end
end
os.exit(ok and 0 or 1)
