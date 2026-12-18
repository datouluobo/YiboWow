-- Shared startup for both targets. The target Bootstrap has already proven
-- the client identity; this checks Core (API, capabilities, readiness)
-- before the target store is opened, then starts each module exactly once.
local Addon = _G.YiboTaskHub
local Lifecycle = {}
Addon.Lifecycle = Lifecycle

-- Returns Core or nil + startup text key.
function Lifecycle:CheckCore()
    local core = _G.YiboCore
    if not (core and type(core.CheckAPIVersion) == "function" and type(core.HasCapability) == "function") then return nil, "CORE_REQUIRED" end
    if not core:CheckAPIVersion(Addon.REQUIRED_CORE_API) then return nil, "CORE_REQUIRED" end
    for name, version in pairs(Addon.REQUIRED_CAPABILITIES) do
        if not core:HasCapability(name, version) then return nil, "CORE_REQUIRED" end
    end
    for _, group in ipairs({ { core, "RegisterAddon", "IsInitialized" }, { core.Locale, "Get", "Register" },
        { core.Contracts, "Register", "Unregister", "List", "Call", "NotifyChanged" }, { core.Events, "Register", "Unregister" },
        { core.Characters, "GetCurrentID", "Get" }, { core.Defaults, "Copy" }, { core.Client, "ReadLocation" } }) do
        if type(group[1]) ~= "table" then return nil, "CORE_REQUIRED" end
        for index = 2, #group do if type(group[1][group[index]]) ~= "function" then return nil, "CORE_REQUIRED" end end
    end
    return core
end

local function Fail(key)
    if Lifecycle.reported then return false end
    Lifecycle.reported = key
    Addon.startupBlocked = key
    Addon:PrintStartupMessage(key)
    return false
end

-- Initialize(target): target = { id = "Mists"|"Forever", savedVariable, modules? }.
-- Idempotent; returns true once running.
function Lifecycle:Initialize(target)
    if Addon.initialized then return true end
    if self.failed then return false end
    local core, key = self:CheckCore()
    if not core then self.failed = true; return Fail(key) end
    if not core:IsInitialized() then
        -- Core finishes on its own ADDON_LOADED; wait for CORE_READY once.
        if not self.waiting then
            self.waiting = true
            core.Events:Register("CORE_READY", Lifecycle, function() Lifecycle:Initialize(target) end)
        end
        return false
    end
    if self.waiting then core.Events:Unregister("CORE_READY", Lifecycle); self.waiting = nil end
    Addon.Core, Addon.target = core, target.id
    local registered, registerErr = core:RegisterAddon(Addon.NAME, { version = Addon.VERSION, requiredAPI = Addon.REQUIRED_CORE_API })
    if not registered then self.failed = true; Addon:Print(registerErr); return false end
    local db, dbErr = Addon.Database:Initialize(target.savedVariable)
    if not db then self.failed = true; Addon:Print(dbErr); return false end
    local ok, err = Addon.Needs:Initialize()
    if not ok then self.failed = true; Addon:Print(err or Addon:T("ERROR.NEEDS_SERVICE")); return false end
    for _, module in ipairs(target.modules or {}) do
        local started, moduleErr = module:Initialize()
        if not started then
            Addon.Needs:Shutdown()
            self.failed = true; Addon:Print(moduleErr or Addon:T("ERROR.MODULE")); return false
        end
    end
    Addon.Snooze:ResetSession()
    Addon.Snooze:Cleanup()
    Addon.Context:Start()
    Addon.Opportunities:Start()
    Addon.Notify:Start()
    Addon.HubPanel:Start()
    local fed, feedErr = Addon.HubFeed:Start()
    if not fed then Addon:Print(Addon:T("ERROR.HUB_FEED", tostring(feedErr))) end
    Addon.Settings:Register()
    local summarized, summaryErr = Addon.Summary:Register()
    if not summarized then Addon:Print(Addon:T("ERROR.SUMMARY", tostring(summaryErr))) end
    Addon.initialized = true
    self:ShowFirstRunNotice()
    return true
end

-- One-time notice (redo plan §9): old goals are not kept.
function Lifecycle:ShowFirstRunNotice()
    local notices = Addon.db.notices
    if notices.rewrite100 then return false end
    notices.rewrite100 = Addon:Now()
    Addon:Print(Addon:T("NOTICE.REWRITE"))
    return true
end

function Lifecycle:Status()
    local snapshot = Addon.Opportunities:GetSnapshot()
    local needs, notes = #Addon.Needs:List(), #Addon.Needs:ListNotes()
    return Addon:T("STATUS.LINE", needs, notes, #Addon.Opportunities.order, snapshot.total)
end

function Lifecycle:Command(message)
    if not Addon.initialized then
        Addon:PrintStartupMessage(Addon.startupBlocked or "CORE_NOT_READY")
        return
    end
    local command = string.lower((message or ""):match("^%s*(%S*)") or "")
    if command == "refresh" then
        Addon.Needs:InvalidateSource()
        Addon.Context:Queue("refresh", { all = true })
        Addon:Print(self:Status())
        return
    end
    if command == "status" then Addon:Print(self:Status()); return end
    -- /yth opens the hub panel; /yth needs | interests | now selects a tab.
    local tab = ({ needs = "needs", interests = "interests", now = "now" })[command]
    if not Addon.HubPanel:Open(tab) then Addon:Print(self:Status()) end
end
