-- Lua 5.1, repository root. Saved totals and in-memory samples have separate lifetimes.
local db = { characters = { A = {}, B = {} } }
local addon = { Store = { db = db } }
YiboReputation = addon
local now, day, week = 1000, 2000, 88400
GetServerTime = function() return now end
C_DateAndTime = {
    GetSecondsUntilDailyReset = function() return day - now end,
    GetSecondsUntilWeeklyReset = function() return week - now end,
}
local function reload() dofile("YiboReputation/Common/Gains.lua") end
local function sample(value, scope, id)
    id = id or "A"
    addon.Gains:Observe(id, db.characters[id], { [72] = { value }, [73] = { 100 } },
        function(row) return row[1], scope or "ordinary" end)
end
local checks = 0
local function check(session, daily, weekly, id, key)
    id, key = id or "A", key or 72
    local d, w = addon.Gains:Periods(id, key)
    checks = checks + 1
    assert(addon.Gains:Session(id, key) == session and d == daily and w == weekly, "case " .. checks)
end
reload()
sample(2900); check(0, 0, 0)
sample(3150); sample(3150); check(250, 250, 250)
check(0, 0, 0, "A", 73)
sample(2500); check(-400, -400, -400)
reload(); check(nil, -400, -400)
sample(4000); check(0, -400, -400)
sample(4200); check(200, -200, -200)
sample(100, nil, "B"); check(0, 0, 0, "B"); check(nil, -200, -200)
sample(5000); check(0, -200, -200)
now, day = 2000, 88400
check(0, nil, -200)
sample(5100); check(100, 0, -100)
sample(5150); check(150, 50, -50)
now, day, week = 88400, 174800, 693200
sample(5200); check(200, 0, 0)
sample(5190); check(190, -10, -10)
local api = C_DateAndTime
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() error("unavailable") end }
sample(5200); check(200, nil, nil)
C_DateAndTime = api
sample(5250); check(250, -10, -10)
sample(9000, "guild:new"); check(0, 0, 0)
sample(8990, "guild:new"); check(-10, -10, -10)
sample(nil); check(nil, -10, -10)
sample(8000, "guild:new"); check(-10, -10, -10)
addon.Gains:Interrupt("A"); check(nil, -10, -10)
sample(7000, "guild:new"); check(-10, -10, -10)
db.characters.A.gains[72].week = { net = "broken", reset = week }
check(-10, -10, nil)
addon.Gains:Forget("A"); db.characters.A = {}; check(nil, nil, nil)
print("PASS: " .. checks .. " gain scenarios")
