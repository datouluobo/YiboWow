-- /yao on|off|retry|help, with and without Core.
local messages = {}
SlashCmdList = {}
YiboCore = nil; GetLocale = function() return "zhCN" end
local cleared, scans, retries, toggles = 0, 0, 0, 0
YiboAutoOpen = {
    db = { enabled = true },
    runtime = { quarantined = { [7] = true } },
    Print = function(_, message) messages[#messages + 1] = message end,
    Database = { EnsureInitialized = function() end },
    Queue = { Clear = function() cleared = cleared + 1 end },
    Refresh = function() scans = scans + 1 end,
    RetryAll = function(self) retries = retries + 1; self.runtime.quarantined = {} end,
}
function YiboAutoOpen:ToggleEnabled()
    toggles = toggles + 1
    self.db.enabled = not self.db.enabled
    if self.db.enabled then self:Refresh() else self.Queue:Clear() end
end
dofile("YiboAutoOpen/Locale.lua")
dofile("YiboAutoOpen/Commands.lua")
local Run = SlashCmdList.YIBOAUTOOPEN
local function Last() return messages[#messages] end

-- Without Core (Mists standalone).
Run("off")
assert(YiboAutoOpen.db.enabled == false and cleared == 1, "/yao off must pause without Core")
assert(Last():find("已暂停"), "/yao off must confirm")
Run("OFF")
assert(toggles == 1 and Last():find("已经是暂停"), "/yao off twice must not toggle back")
Run("on")
assert(YiboAutoOpen.db.enabled == true and scans == 1, "/yao on must resume and rescan")
assert(Last():find("已恢复"))
Run("on")
assert(toggles == 2 and Last():find("已经在运行"), "/yao on twice must not toggle")

Run("retry")
assert(retries == 1 and next(YiboAutoOpen.runtime.quarantined) == nil, "/yao retry must clear quarantine")
assert(Last():find("已清除"))
YiboAutoOpen.db.enabled = false
Run("retry")
assert(Last():find("/yao on"), "/yao retry while paused must say how to resume")
YiboAutoOpen.db.enabled = true

local before = #messages
Run("help")
local helpText = table.concat(messages, "\n", before + 1)
for _, command in ipairs({ "/yao on", "/yao off", "/yao retry", "/yao add", "/yao del", "/yao list", "/yao status", "/yao help" }) do
    assert(helpText:find(command, 1, true), "help must list " .. command)
end
before = #messages
Run("")
assert(#messages > before and messages[before + 1]:find("可用命令"), "an empty command shows help")

-- With Core: on/off go through CoreIntegration so the entry icon refreshes.
local integrationCalls = {}
YiboAutoOpen.CoreIntegration = { SetEnabled = function(_, enabled)
    integrationCalls[#integrationCalls + 1] = enabled
    if YiboAutoOpen.db.enabled == enabled then return false end
    YiboAutoOpen:ToggleEnabled(); return true
end }
Run("off")
assert(integrationCalls[1] == false and YiboAutoOpen.db.enabled == false, "/yao off must use CoreIntegration when present")
Run("on")
assert(integrationCalls[2] == true and YiboAutoOpen.db.enabled == true)

print("Toggle commands spec passed")
