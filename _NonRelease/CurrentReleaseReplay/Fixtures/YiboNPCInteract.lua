-- Empty quest log for packaged startup. TransitionSpec exercises the old-name bridge separately.
return {
    registrationOwner = "YiboQuestBlocker",
    Setup = function(env)
        env.Enum = env.Enum or {}
        env.Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
        env.GetQuestID = function() return nil end
        env.GetTitleText = function() return "" end
        env.C_QuestLog.IsComplete = function() return false end
        env.C_QuestLog.IsRepeatableQuest = function() return false end
        env.C_QuestLog.IsOnQuest = function() return false end
        env.C_QuestLog.GetTitleForQuestID = function() return nil end
    end,
}
