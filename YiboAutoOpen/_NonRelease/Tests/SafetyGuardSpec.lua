-- Loot roll windows and the optional pause-in-instance setting.
-- Earlier specs in the runner leave fake sensitive frames behind.
for _, name in ipairs({ "MerchantFrame", "BankFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "AuctionFrame", "GuildBankFrame", "VoidStorageFrame", "GroupLootFrame2", "GroupLootFrame4" }) do _G[name] = nil end
local inInstance, rollShown, inCombat = false, false, false
IsInInstance = function() return inInstance, inInstance and "party" or "none" end
InCombatLockdown = function() return inCombat end
UnitIsDeadOrGhost = function() return false end
UnitInVehicle = function() return false end
UnitCastingInfo = function() return nil end
UnitChannelInfo = function() return nil end
LootFrame = nil
GroupLootFrame1 = nil
GroupLootFrame3 = { IsShown = function() return rollShown end }

YiboAutoOpen = {
    runtime = { loggedIn = true, sensitiveFrames = {} },
    db = { enabled = true, minFreeSlots = 5, pauseInInstance = false },
    BagAdapter = { GetGenericFreeSlots = function() return 20, true end },
}
dofile("YiboAutoOpen/Safety.lua")
local Safety = YiboAutoOpen.Safety

do local ok, why = Safety:CanRun(); assert(ok, "nothing blocks by default: " .. tostring(why)) end

rollShown = true
local ok, reason = Safety:CanRun()
assert(not ok and reason == "LOOT_ROLL", "an open loot roll window must pause opening")
rollShown = false

inInstance = true
assert(Safety:CanRun(), "instances do not pause opening while the setting is off")
YiboAutoOpen.db.pauseInInstance = true
ok, reason = Safety:CanRun()
assert(not ok and reason == "IN_INSTANCE", "instances pause opening when the setting is on")
inCombat = true
ok, reason = Safety:CanRun()
assert(reason == "IN_INSTANCE", "the instance pause is reported before transient combat")
inCombat = false
inInstance = false
assert(Safety:CanRun(), "leaving the instance resumes opening")

-- Older clients return 1/nil instead of booleans.
IsInInstance = function() return 1, "raid" end
ok, reason = Safety:CanRun()
assert(not ok and reason == "IN_INSTANCE", "numeric IsInInstance results are recognised")
IsInInstance = nil
assert(Safety:CanRun(), "a missing IsInInstance API never blocks opening")

-- Queue polls while a roll window is open instead of waiting for an event.
local scheduled = {}
C_Timer = { After = function(delay, fn) scheduled[#scheduled + 1] = delay end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
GetTime = function() return 10 end
YiboAutoOpen.runtime = { initialized = true, loggedIn = true, queueState = "IDLE", generation = 0, deferredScanGeneration = 0, quarantined = {}, failures = {}, warned = {}, sensitiveFrames = {}, candidateQueue = {}, candidateSet = {} }
YiboAutoOpen.db.catalog = { entries = { [7] = true } }
YiboAutoOpen.BagAdapter.FindEligibleItems = function() return { { bag = 0, slot = 1, item = { itemID = 7 } } } end
YiboAutoOpen.BagAdapter.FindItemByID = function() return 0, 1, { itemID = 7 } end
YiboAutoOpen.NotifyIssue = function() end
rollShown = true
if not YiboAutoOpen.T then dofile("YiboAutoOpen/Locale.lua") end
dofile("YiboAutoOpen/Queue.lua")
YiboAutoOpen.Queue:ProcessNext()
assert(YiboAutoOpen.runtime.queueState == "WAITING_READY" and YiboAutoOpen.runtime.pauseReason == "LOOT_ROLL", "loot rolls wait instead of a hard pause")
assert(scheduled[#scheduled] == 1.0, "loot rolls schedule a follow-up scan")
rollShown = false
GroupLootFrame3, C_Timer = nil, nil

print("Safety guard spec passed")
