_G.YiboTodo = nil
local clock = 1725105600
GetServerTime = function() return clock end
time = GetServerTime
GetGameTime = function() return 12, 0 end
date = function() return "2024-09-01" end
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end

dofile("YiboTodo/Namespace.lua")
dofile("YiboTodo/Database.lua")
dofile("YiboTodo/Catalog/MonitoringGroupCatalog.lua")
dofile("YiboTodo/Catalog/DailyActivityCatalog_MoP.lua")
dofile("YiboTodo/Catalog/DailyActivityCatalog_Legacy.lua")
dofile("YiboTodo/Model/Schedule.lua")
dofile("YiboTodo/Model/Snapshot.lua")
dofile("YiboTodo/Providers/Registry.lua")
dofile("YiboTodo/Providers/DailyQuest.lua")
dofile("YiboTodo/Settings.lua")

local Addon = _G.YiboTodo
_G.YiboTodoDB = {}
Addon.Database:Initialize()
Addon.Core = {
    Characters = {
        GetAll = function() return { { id = "cook", level = 90 }, { id = "remote", level = 90 } } end,
        GetCurrent = function() return { id = "cook" } end,
        -- Core character-directory cache read used by Model/Snapshot.
        GetAllCached = function(self, ...) return self.GetAll(self, ...) end,
    },
    -- Settings catalog labels resolve through Core localization:1.
    Locale = (function()
        if not _G.YiboCore then dofile("YiboCore/Bootstrap.lua"); dofile("YiboCore/Util/Defaults.lua") end
        dofile("YiboCore/_NonRelease/Tests/LoadLocale.lua")
        dofile("YiboTodo/Locale.lua")
        return _G.YiboCore.Locale
    end)(),
    DataDomains = {
        Get = function()
            return { state = "known", data = { primaryProfessions = { [1] = { id = 171, name = "炼金", skillLevel = 600 } } } }
        end,
    },
}

local provider = Addon.Database:GetProvider("cook", "daily-quest", true)
provider.cookingDays = { ["2024-08-31"] = { state = "completed", observedAt = clock - 86400 } }
provider.activityDays = {}
for _, activityID in ipairs({ "ctm.cooking-daily", "wlk.cooking-daily", "tbc.cooking-daily" }) do
    provider.activityDays[activityID] = { ["2024-08-31"] = { state = "completed", observedAt = clock - 86400 } }
end

local character = assert(Addon.Snapshot:GetCharacter("cook"))
local cooking = character.monitoringProjects["cooking-daily"]
assert(#cooking == 4, "cooking column projects CTM, MoP, WLK, and TBC entries")
assert(cooking[1].groupID == "mop.halfhill.cooking-daily" and cooking[2].groupID == "ctm.cooking-daily" and cooking[3].groupID == "wlk.cooking-daily" and cooking[4].groupID == "tbc.cooking-daily", "equal-status cooking entries follow their stable catalog order")
assert(cooking[1].state == "actionable" and cooking[2].state == "actionable" and cooking[3].state == "actionable" and cooking[4].state == "actionable", "daily activities without prerequisites reset to actionable on a new server day")
local remote = assert(Addon.Snapshot:GetCharacter("remote"))
assert(remote.cookingProjects[1].state == "unknown", "an unobserved remote character is not reset without daily history")
print("YiboTodo legacy daily projection smoke passed")
local currentReads, originalCurrent = 0, Addon.Core.Characters.GetCurrent
Addon.Core.Characters.GetCurrent = function(...) currentReads = currentReads + 1; return originalCurrent(...) end
Addon.Snapshot.dirty = true
Addon.Snapshot:Build()
assert(currentReads == 1, "one current identity read per complete multi-character snapshot build")
assert(Addon.Snapshot:GetCharacter("remote").cookingProjects[1].state == "unknown", "remote observation remains unknown")
print("YiboTodo snapshot identity batching passed")
