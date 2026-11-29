local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local checker = Harness.Checker("QuestBlocker Forever")
local check = checker.Check

local daily = { questID = 21, title = "Daily", frequency = 1 }
local weekly = { questID = 22, title = "Weekly", frequency = 2 }
local unknown = { questID = 23, title = "Unknown" }
local normal = { questID = 24, title = "Ordinary", frequency = 0 }
local rows = { { isHeader = true }, daily, weekly, unknown, normal }
local currentID, currentTitle = 6502, "Drakefire Amulet"
local accepted = {}
local function Configure(env)
    env.Enum = env.Enum or {}
    env.Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
    env.GetQuestID = function() return currentID end
    env.GetTitleText = function() return currentTitle end
    env.C_GossipInfo.GetAvailableQuests = function()
        return { { questID = 6502, title = "Drakefire Amulet" }, { questID = 31, title = "Optional" },
            { questID = daily.questID, title = daily.title } }
    end
    env.C_QuestLog.GetNumQuestLogEntries = function() return #rows end
    env.C_QuestLog.GetInfo = function(index) return rows[index] end
    env.C_QuestLog.IsComplete = function(id) return id == weekly.questID end
    env.C_QuestLog.IsRepeatableQuest = function() return false end
    env.C_QuestLog.IsOnQuest = function(id)
        if accepted[id] then return true end
        for _, row in ipairs(rows) do if row.questID == id then return true end end
        return false
    end
    env.C_QuestLog.GetTitleForQuestID = function(id)
        for _, row in ipairs(rows) do if row.questID == id then return row.title end end
    end
end

local function Boot(client, locale, saved)
    return Harness.Boot({
        client = client, locale = locale, coreRoot = "YiboCore",
        coreManifest = "YiboCore_" .. client .. ".toc", configure = Configure,
        addons = { { root = "YiboQuestBlocker", name = "YiboQuestBlocker",
            manifest = "YiboQuestBlocker_Forever.toc", saved = saved } },
    })
end

for _, locale in ipairs({ "zhCN", "enUS" }) do
    local result = Boot("Forever", locale, { YiboQuestBlockerDB = { marker = "mists" } })
    local env, yqb = result.env, result.env.YQB; print(yqb.initialized,Harness.Serialize(result.counts))
    check(yqb.initialized and result.counts.RegisterPage == 1 and result.counts.RegisterBusinessEntry == 1, "single startup " .. locale)
    check(env.YiboQuestBlockerDB.marker == "mists" and yqb.GetDatabase() == env.YiboQuestBlockerForeverDB, "isolated store")
    check(yqb.GetProcessMode() == "notify" and yqb.GetLevelFilterExpr() == "", "Forever defaults")
    check(yqb.Initialize() and result.counts.RegisterPage == 1, "repeat init")
    local log = yqb.ReadQuestLog()
    check(#log == 4 and log[1].isDaily and log[2].isWeekly and log[2].isComplete, "native log projection")
    check(log[3].isRecurring == nil and log[4].isRecurring == false, "unknown differs from ordinary")
    check(#yqb.GetCurrentQuestList() == 3, "hide ready-to-turn-in")
    result.Event("GOSSIP_SHOW")
    check(#yqb.GetQuestOffers() == 2, "offers exclude current log")
    yqb.AddBlock(6502, "global", "Drakefire Amulet")
    check(yqb.GetBlockScope(6502) == "global" and yqb.GetQuestProtection(6502), "protected rule stored and identified")
    check(yqb.GetQuestName(6502) == "Drakefire Amulet", "unaccepted title retained")
    yqb.SetProcessMode("paused")
    check(not yqb.SetProcessMode("direct") and yqb.IsProcessingPaused(), "no unverified automatic mode")
    yqb.SetProcessMode("notify")
    result.Event("QUEST_DETAIL")
    result.Event("GOSSIP_CLOSED")
    check(#yqb.GetQuestOffers() == 1, "single quest survives gossip-to-detail transition")
    result.Event("QUEST_FINISHED")
    check(#yqb.GetQuestOffers() == 0, "close clears session")
    result.Event("QUEST_ACCEPT_CONFIRM", "Party member", "Shared", 41)
    check(yqb.GetQuestOffers()[1].id == 41, "share uses event ID")
    accepted[41] = true
    result.Event("QUEST_ACCEPTED", 41)
    check(#yqb.GetQuestOffers() == 0, "accepted no longer offered")
    accepted[41] = nil
    result.Core.AccountView:ShowPage("quest-blocker")
    result.Flush()
    check(not result.Core.AccountView._pages["quest-blocker"].lastError and #env.TEST_ERRORS == 0, "account window renders")
    local nextSession = Boot("Forever", locale, { YiboQuestBlockerForeverDB = Harness.Copy(yqb.GetDatabase()) })
    check(nextSession.env.YQB.GetBlockScope(6502) == "global", "rule survives reload")
end

local wrong = Boot("Mists", "enUS", { YiboQuestBlockerForeverDB = { marker = "forever" } })
check(not wrong.env.YQB.initialized and wrong.env.YiboQuestBlockerForeverDB.marker == "forever"
    and wrong.counts.RegisterPage == 0, "wrong client does not initialize")

os.exit(checker.Report() and 0 or 1)
