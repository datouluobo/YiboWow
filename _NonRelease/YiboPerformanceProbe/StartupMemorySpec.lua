WOW_PROJECT_MISTS_CLASSIC, WOW_PROJECT_ID = 5, 5
local timer, handler, samples = nil, nil, 0
GetTime = function() return 1 end
UpdateAddOnMemoryUsage = function() end
GetAddOnMemoryUsage = function() samples = samples + 1; return 100 end
C_Timer = { After = function(_, f) timer = f end }
CreateFrame = function()
    return { RegisterEvent = function() end, UnregisterAllEvents = function() end,
        SetScript = function(_, _, f) handler = f end }
end
local original = function(_, value) return value, nil, "tail" end
YAB = { CoreReady = true, Version = "2.9.3", TargetCatalog = { Build = original } }
dofile("_NonRelease/YiboPerformanceProbe/StartupMemory.lua")
local first, middle, last = YAB.TargetCatalog:Build(17)
assert(first == 17 and middle == nil and last == "tail", "wrapper preserves return values")
assert(YiboPerformanceProbeStartupDB.calls["catalog.build"].calls == 1)
handler(nil, "PLAYER_LOGIN")
assert(timer and samples == 2)
timer()
assert(YAB.TargetCatalog.Build == original and YiboPerformanceProbeStartupDB.complete)
assert(samples == 3 and YiboPerformanceProbeStartupDB.events.PLAYER_LOGIN == 1)
WOW_PROJECT_ID = 1
YiboPerformanceProbeStartupDB = nil
dofile("_NonRelease/YiboPerformanceProbe/StartupMemory.lua")
assert(YiboPerformanceProbeStartupDB == nil, "wrong target does not write diagnostic data")
print("StartupMemorySpec passed")
