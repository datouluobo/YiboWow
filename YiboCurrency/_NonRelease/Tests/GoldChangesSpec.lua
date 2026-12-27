-- Shared clock, rollover and tooltip contract. Target scanners are exercised
-- separately in API13Spec and ForeverDiscoverySpec.
local now, daily, weekly = 1000000, 1000100, 1000100
GetServerTime = function() return now end
GetQuestResetTime = function() return daily - now end
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return weekly - now end }
YiboCore = { Characters = { GetCurrent = function() return { id = "A" } end } }
YiboCurrency = { T = function(_, key, text) return key .. (text or "") end }
local record, gold, balance = {}, nil, 10000000000
local function Load(initial, reload)
    dofile("YiboCurrency/Common/GoldChanges.lua")
    gold = YiboCurrency.GoldChanges
    gold:Enter(initial, reload)
end
local function Observe(delta)
    balance = balance + delta
    gold:Observe("A", record, balance)
end
local function Check(session, today, yesterday, week, last)
    local got = { gold:Values("A", balance) }
    local expected = { session, today, yesterday, week, last }
    for i = 1, 5 do assert(got[i] == expected[i], i .. ": " .. tostring(got[i]) .. " vs " .. tostring(expected[i])) end
end
Load(true, false)
Check(nil, nil, nil, nil, nil)
Observe(0)
Observe(-1)
Check(-1, -1, nil, -1, nil)
assert(not gold:Values("B", balance) and not gold:Values("A", balance + 1))
local lines = {}
GameTooltip = { AddLine = function(_, text) lines[#lines + 1] = text end,
    AddDoubleLine = function(_, _, text) lines[#lines + 1] = text end }
gold:Tooltip("A", { quantity = balance }, "known")
assert(lines[1]:find("SESSION_LOSS") and lines[1]:find("01 |TInterface") and lines[3]:find("UNAVAILABLE"))
lines = {}
gold:Tooltip("A", { quantity = balance }, "stale")
for i = 1, 5 do assert(lines[i]:find("UNAVAILABLE")) end
lines = {}
gold:Tooltip("B", { quantity = balance }, "known")
assert(#lines == 1 and lines[1] == "GOLD.OFFLINE")
Load(false, true)
Check(nil, nil, nil, nil, nil)
Observe(10102)
Check(10101, 10101, nil, 10101, nil)
Load(true, false)
Observe(0)
Check(0, 10101, nil, 10101, nil)
now, daily, weekly = daily, daily + 86400, weekly + 604800
Check(0, nil, 10101, nil, 10101)
Observe(-500)
Observe(1)
Check(-499, 1, 10101, 1, 10101)
now, daily = daily, daily + 86400
Observe(0)
Observe(-2)
Check(-501, -2, 1, -1, 10101)
GetQuestResetTime = function() error("missing clock") end
Observe(1)
Check(-500, nil, nil, 0, 10101)
C_DateAndTime.GetSecondsUntilDailyReset = function() return daily - now end
Observe(0)
Check(-500, -1, 1, 0, 10101)
now, daily, weekly = now + 1209600, daily + 1209600, weekly + 1209600
Observe(3)
Check(-497, nil, nil, nil, nil)
Observe(0)
Check(-497, 0, nil, 0, nil)
record.goldChanges.day.first = "bad"
record.goldChanges.week = false
Check(-497, nil, nil, nil, nil)
Observe(1)
Check(-496, nil, nil, nil, nil)
gold:Observe("A", record, -1)
gold:Observe("A", record, 0.5)
Check(-496, nil, nil, nil, nil)
print("GoldChangesSpec: session, reset windows, gaps, invalid data and copper tooltip passed")
