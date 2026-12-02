local YQB = _G.YNI
local QuestLog = C_QuestLog
local Frequency = Enum and Enum.QuestFrequency

function YQB.CanReadQuestLog()
    return Frequency and QuestLog and QuestLog.GetInfo and QuestLog.GetNumQuestLogEntries
        and QuestLog.IsComplete and QuestLog.IsRepeatableQuest and QuestLog.IsOnQuest and QuestLog.GetTitleForQuestID
        and C_GossipInfo and C_GossipInfo.GetAvailableQuests and GetQuestID and GetTitleText
end

function YQB.ReadQuestTitle(id)
    return QuestLog.GetTitleForQuestID(id)
end

local function LogRow(info)
    if not info or info.isHeader or info.isHidden or not info.questID or info.questID <= 0 then return end
    local id = info.questID
    local frequency = info.frequency
    local repeatable = QuestLog.IsRepeatableQuest(id)
    local isRecurring
    if repeatable or frequency == Frequency.Daily or frequency == Frequency.Weekly
        or frequency == Frequency.ResetByScheduler then
        isRecurring = true
    elseif frequency == Frequency.Default then
        isRecurring = false
    end
    return {
        id = id, name = info.title, level = info.level,
        isComplete = QuestLog.IsComplete(id), isRecurring = isRecurring,
        isDaily = frequency == Frequency.Daily, isWeekly = frequency == Frequency.Weekly,
    }
end

function YQB.ReadQuestLog()
    local rows, hasCollapsed = {}, false
    for index = 1, QuestLog.GetNumQuestLogEntries() do
        local info = QuestLog.GetInfo(index)
        if info and info.isHeader and info.isCollapsed then hasCollapsed = true end
        local row = LogRow(info)
        if row then rows[#rows + 1] = row end
    end
    return rows, hasCollapsed
end

-- Repeatable/daily/weekly for the NPC catalog (plan §3.2).  Callers guard
-- with pcall.
function YQB.IsQuestRecurring(id)
    if QuestLog.IsRepeatableQuest(id) then return true end
    local index = QuestLog.GetLogIndexForQuestID and QuestLog.GetLogIndexForQuestID(id)
    if index then
        local row = LogRow(QuestLog.GetInfo(index))
        return row ~= nil and row.isRecurring == true
    end
    return false
end

-- Menu frequency (gossip quest info / GetAvailableQuestInfo) as the client's
-- Enum.QuestFrequency: anything but Default recurs.  Without the enum the
-- value is not interpreted.
function YQB.IsRecurringFrequency(frequency)
    local values = Enum and Enum.QuestFrequency
    if type(values) ~= "table" or type(frequency) ~= "number" then return false end
    return frequency == values.Daily or frequency == values.Weekly
        or (values.ResetByScheduler ~= nil and frequency == values.ResetByScheduler)
end

function YQB.IsQuestInLog(id)
    return QuestLog.IsOnQuest(id)
end

function YQB.IsQuestComplete(id)
    return QuestLog.IsOnQuest(id) == true and QuestLog.IsComplete(id) == true
end

-- inLog, complete (shared NPC panel adapter).
function YQB.GetQuestLogState(id)
    if not QuestLog.IsOnQuest(id) then return false end
    return true, QuestLog.IsComplete(id) == true
end

-- Quest dialog APIs as the client provides them, captured before
-- QuestReject.lua replaces C_GossipInfo and the greeting functions.  Both the
-- offer reports (YQB.ReadUnfilteredQuestOffers) and the NPC panel read these.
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
