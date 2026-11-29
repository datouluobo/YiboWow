local name, transition = ...
local oldName = "YiboQuestBlocker"
local Core = _G.YiboCore
local addons = C_AddOns
local target = addons.GetAddOnMetadata(name, "X-Yibo-Transition-Target")
local project = ({ Mists = WOW_PROJECT_MISTS_CLASSIC, Forever = WOW_PROJECT_CAMELOT })[target]
if not project or WOW_PROJECT_ID ~= project then return end

local owner = name .. "Transition"
if Core and Core.Locale and Core.Locale.Register and Core.Locale.Get then
    Core.Locale:Register(owner, "zh", {
        ["LEGACY_ENTRY"] = "检测到旧版任务屏蔽的业务入口。请退出游戏并重新安装完整的改名过渡包。",
        ["LEGACY_LOAD"] = "旧任务屏蔽设置暂时无法读取（%s）。请检查旧迁移入口是否启用。原设置已保留。",
    })
    Core.Locale:Register(owner, "en", {
        ["LEGACY_ENTRY"] = "The old Quest Blocker business entry is still installed. Exit WoW and reinstall the complete rename transition package.",
        ["LEGACY_LOAD"] = "The old Quest Blocker settings could not be read (%s). Check whether the migration entry is enabled. Your old settings were kept.",
    })
end

local function Report(key, ...)
    if Core and Core.Print and Core.Locale and Core.Locale.Get then
        Core:Print(Core.Locale:Get(owner, key, ...))
    end
end

local function IsBridge()
    return addons.GetAddOnMetadata(oldName, "X-Yibo-Transition-Target") == target
        and addons.GetAddOnMetadata(oldName, "X-Yibo-Transition-For") == name
end

local hasOld = addons.GetAddOnInfo(oldName) ~= nil
if hasOld and not IsBridge() then
    Report("LEGACY_ENTRY")
    return
end
transition.allowed = true

local key = addons.GetAddOnMetadata(name, "X-Yibo-Transition-Store")
local state
local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for field, item in pairs(value) do result[field] = Copy(item) end
    return result
end

function transition.EnsureStore()
    if state == "ready" or _G[key] ~= nil or not hasOld then return true end
    if state then return false, state end
    state = "pending"

    C_Timer.After(0, function()
        local _, reason = addons.LoadAddOn(oldName)
        C_Timer.After(0, function()
            local bridge = _G.YiboQuestBlockerTransitionBridge
            if not bridge or bridge.target ~= target or bridge.destination ~= name
                or (bridge.snapshot ~= nil and type(bridge.snapshot) ~= "table") then
                state = "failed"
                Report("LEGACY_LOAD", tostring(reason or "bridge"))
            else
                _G[key] = Copy(bridge.snapshot)
                state = "ready"
            end
            if state == "ready" then
                YQB.Initialize()
            else
                Core.Events:Unregister("CORE_READY", YQB)
                Core.Events:Unregister("CHARACTER_UPDATED", YQB)
            end
        end)
    end)
    return false, state
end
