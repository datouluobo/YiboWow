local YQB = _G.YNI

local DAILY_OVERRIDE_IDS = {
    [29433] = true,
    [91710] = true,
    [32642] = true,
    [32643] = true,
    [32645] = true,
    [32646] = true,
    [32647] = true,
    [32648] = true,
    [32649] = true,
    [32650] = true,
    [32653] = true,
    [32657] = true,
    [32658] = true,
    [32659] = true,
    [32942] = true,
    [32943] = true,
    [32944] = true,
    [32945] = true,
}
local function GetQuestFrequencyData(idx)
    local frequency = select(7, GetQuestLogTitle(idx))
    local isRecurring = frequency and frequency > 1
    local isDaily = frequency == 2
    return frequency, isRecurring, isDaily
end

local function GetQuestTypeFlags(questID, idx)
    local frequency, isRecurring, isDaily = GetQuestFrequencyData(idx)
    local isWeekly = frequency == 3
    local isRepeatable = false
    local isMonthly = false

    if DAILY_OVERRIDE_IDS[questID] then
        isDaily = true
        isRecurring = true
    end

    if QuestieDB then
        if QuestieDB.IsDailyQuest and QuestieDB.IsDailyQuest(questID) then
            isDaily = true
            isRecurring = true
        end
        if QuestieDB.IsWeeklyQuest and QuestieDB.IsWeeklyQuest(questID) then
            isWeekly = true
            isRecurring = true
        end
        if QuestieDB.IsRepeatable and QuestieDB.IsRepeatable(questID) then
            isRepeatable = true
            isRecurring = true
        end
        if QuestieDB.IsMonthlyQuest and QuestieDB.IsMonthlyQuest(questID) then
            isMonthly = true
            isRecurring = true
        end
        if QuestieDB.QueryQuestSingle then
            local questFlags = QuestieDB.QueryQuestSingle(questID, "questFlags") or 0
            local specialFlags = QuestieDB.QueryQuestSingle(questID, "specialFlags") or 0

            if questFlags > 0 then
                if QuestieDB.IsDailyQuest and QuestieDB.IsDailyQuest(questID) then
                    isDaily = true
                end
                if QuestieDB.IsWeeklyQuest and QuestieDB.IsWeeklyQuest(questID) then
                    isWeekly = true
                end
                if QuestieDB.IsMonthlyQuest and QuestieDB.IsMonthlyQuest(questID) then
                    isMonthly = true
                end
            end
            if specialFlags > 0 then
                isRepeatable = isRepeatable or (bit.band(specialFlags, 1) ~= 0)
            end
        end
    end

    return {
        frequency = frequency,
        isRecurring = isRecurring or isDaily or isWeekly or isMonthly or isRepeatable,
        isDaily = isDaily,
        isWeekly = isWeekly,
        isMonthly = isMonthly,
        isRepeatable = isRepeatable,
    }
end

function YQB.ReadQuestLog()
    local rows = {}
    for index = 1, GetNumQuestLogEntries() do
        local title, level, _, isHeader, _, complete, _, questID = GetQuestLogTitle(index)
        if not title then break end
        if not isHeader and questID and questID > 0 then
            local row = GetQuestTypeFlags(questID, index)
            row.id, row.name, row.level = questID, title, level
            row.isComplete = complete and complete ~= 0 or false
            rows[#rows + 1] = row
        end
    end
    return rows
end

-- Repeatable/daily/weekly for the NPC catalog (plan §3.2): the client's
-- repeatable flag when it exists, otherwise the quest log frequency (only
-- known while the quest is in the log).  Callers guard with pcall.
function YQB.IsQuestRecurring(questID)
    if DAILY_OVERRIDE_IDS[questID] then return true end
    local repeatable = C_QuestLog and C_QuestLog.IsRepeatableQuest
    if type(repeatable) == "function" then
        local ok, value = pcall(repeatable, questID)
        if ok and value then return true end
    end
    local index = GetQuestLogIndexByID and GetQuestLogIndexByID(questID)
    if index and index > 0 then return GetQuestTypeFlags(questID, index).isRecurring == true end
    return false
end

-- Menu frequency (gossip quest info / GetAvailableQuestInfo).  The MoP log
-- numbers frequency from 1 (see GetQuestFrequencyData), so the menu value is
-- only interpreted with the client's own LE_QUEST_FREQUENCY_* constants;
-- without them it is ignored rather than guessed.
function YQB.IsRecurringFrequency(frequency)
    if type(frequency) ~= "number" then return false end
    local daily, weekly = _G.LE_QUEST_FREQUENCY_DAILY, _G.LE_QUEST_FREQUENCY_WEEKLY
    return (type(daily) == "number" and frequency == daily) or (type(weekly) == "number" and frequency == weekly)
end

function YQB.ReadQuestTitle(questID)
    local index = GetQuestLogIndexByID and GetQuestLogIndexByID(questID)
    return index and index > 0 and GetQuestLogTitle(index) or nil
end

-- Quest dialog APIs as the client provides them, captured before any wrapper
-- is installed.  The NPC panel judges the menu before blocking (product plan
-- §4.1), so Common/NPCInteraction.lua reads these, never the guarded globals.
local gossip = C_GossipInfo
YQB.NativeQuestAPI = {
    GetAvailableQuests = gossip and gossip.GetAvailableQuests,
    GetActiveQuests = gossip and gossip.GetActiveQuests,
    GetNumAvailableQuests = GetNumAvailableQuests,
    GetAvailableTitle = GetAvailableTitle,
    GetAvailableQuestInfo = GetAvailableQuestInfo,
    GetNumActiveQuests = GetNumActiveQuests,
    GetActiveTitle = GetActiveTitle,
    GetActiveQuestID = GetActiveQuestID,
    GetQuestID = GetQuestID,
    GetTitleText = GetTitleText,
    -- Quest page frequency for the NPC catalog's repeatable flag.
    QuestIsDaily = QuestIsDaily,
    QuestIsWeekly = QuestIsWeekly,
    -- Selection and menu reads for Common/AutoQuest.lua (plan §4), captured
    -- before the selection guards wrap them.  Gossip selects by quest ID,
    -- the greeting by native list index.
    GetGossipOptions = gossip and gossip.GetOptions,
    SelectGossipActiveQuest = gossip and gossip.SelectActiveQuest,
    SelectGossipAvailableQuest = gossip and gossip.SelectAvailableQuest,
    SelectActiveQuest = SelectActiveQuest,
    SelectAvailableQuest = SelectAvailableQuest,
    -- Gossip options and services (plan §3.4, §4; Common/NPCChoices.lua):
    -- C_GossipInfo.SelectOption(gossipOptionID), with the legacy
    -- GetGossipOptions / SelectGossipOption(index) pair as the fallback on
    -- clients without C_GossipInfo options.
    SelectGossipOption = gossip and gossip.SelectOption,
    LegacyGetGossipOptions = GetGossipOptions,
    LegacySelectGossipOption = SelectGossipOption,
}

-- inLog, complete.  The main page keeps its Mists text, so this adapter is
-- separate from Forever's YQB.IsQuestInLog.
function YQB.GetQuestLogState(questID)
    local index = GetQuestLogIndexByID and GetQuestLogIndexByID(questID)
    if not index or index <= 0 then return false end
    if C_QuestLog and C_QuestLog.IsComplete then
        local ok, complete = pcall(C_QuestLog.IsComplete, questID)
        if ok and complete ~= nil then return true, complete == true end
    end
    local complete = select(6, GetQuestLogTitle(index))
    return true, complete == 1 or complete == true
end

function YQB.IsQuestComplete(questID)
    local inLog, complete = YQB.GetQuestLogState(questID)
    return inLog and complete == true
end
