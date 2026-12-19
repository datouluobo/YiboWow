-- Temporary, non-release login investigation. Values are global Lua heap
-- deltas, not exclusive per-addon allocation or retained memory.
if type(WOW_PROJECT_MISTS_CLASSIC) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_MISTS_CLASSIC then return end
local YAB = _G.YAB
if not YAB or YAB.CoreReady ~= true then return end
local started = GetTime()
local record = { version = 1, addonVersion = YAB.Version, calls = {}, events = {}, samples = {} }
YiboPerformanceProbeStartupDB = record
local hooks, active = {}, true
local function Heap() return collectgarbage("count") end
local function Sample(label)
    local update = UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
    local get = GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
    if not update or not get then return end
    update()
    record.samples[#record.samples + 1] = { label = label, seconds = GetTime() - started,
        addonKB = get("YiboAltoBoss"), heapKB = Heap() }
end
local function Finish(row, before, ...)
    local delta = Heap() - before
    row.calls = row.calls + 1
    row.netKB = row.netKB + delta
    if delta > row.maxKB then row.maxKB = delta end
    return ...
end
local function Wrap(object, key, label)
    if type(object) ~= "table" or type(object[key]) ~= "function" then return end
    local original = object[key]
    local row = { calls = 0, netKB = 0, maxKB = 0 }
    record.calls[label] = row
    local function wrapper(...)
        if not active then return original(...) end
        return Finish(row, Heap(), original(...))
    end
    object[key] = wrapper
    hooks[#hooks + 1] = { object = object, key = key, original = original, wrapper = wrapper }
end
Wrap(YAB.TargetCatalog, "Build", "catalog.build")
Wrap(YAB.TargetCatalog, "Query", "catalog.query")
Wrap(YAB.TargetCatalog, "Invalidate", "catalog.invalidate")
Wrap(YAB.TargetCatalogRuntime, "BuildInstances", "catalog.instances")
Wrap(YAB, "RefreshInstanceLockouts", "lockouts.refresh")
Wrap(YAB, "PersistDB", "database.persist")
Wrap(YAB, "SyncWorldBossQuestKillsIfNeeded", "boss.questSync")
Wrap(YAB.PlannedTargets, "Commit", "plans.commit")
Wrap(YAB.PlannedTargets, "Project", "plans.project")
Wrap(YAB.PlannedTargets, "Configuration", "plans.configuration")
Wrap(YAB.Holiday, "ObserveCurrent", "holiday.observe")
Wrap(YAB.Calendar, "IsOpen", "holiday.calendar")
local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "UPDATE_INSTANCE_INFO", "CALENDAR_UPDATE_EVENT_LIST", "QUEST_LOG_UPDATE" }) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event)
    if not active then return end
    record.events[event] = (record.events[event] or 0) + 1
    if event == "PLAYER_LOGIN" then
        Sample("login")
        C_Timer.After(30, function()
            if not active then return end
            Sample("30s")
            active = false
            for _, hook in ipairs(hooks) do
                if hook.object[hook.key] == hook.wrapper then hook.object[hook.key] = hook.original end
            end
            frame:UnregisterAllEvents()
            record.complete = true
            if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff20e070[Yibo]|r 登录内存采样完成，请正常退出游戏保存诊断记录。") end
        end)
    end
end)
Sample("probe-loaded")
