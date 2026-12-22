-- Shared fixture for the TaskGoalIntegration specs (TaskHub 1.0).
-- Loads the real Core modules the item menu needs (Contracts, Events,
-- ItemActionsMenu, BusinessItemActions, Characters naming) and the real
-- TaskHub 1.0 needs store (Database, Common/Needs, Mists/BossTargets), the
-- same way YiboTaskHub/_NonRelease/Tests/ActionIntegrationSpec.lua does.
-- Client APIs, the character roster, profession domains and frame geometry
-- are controlled inputs.
--
--   local F = dofile("_NonRelease/TaskGoalIntegration/Fixture.lua")
--   F.Equal(a, b, label); F.Done("SpecName")
--   F.clock (server time, mutable); F.Task(needID) evaluates and returns the task
local F = { clock = 100000, hour = 6, minute = 59, checks = 0 }
GetServerTime = function() return F.clock end
time, date = GetServerTime, os.date
GetGameTime = function() return F.hour, F.minute end
STANDARD_TEXT_FONT = "font"
SlashCmdList = {}
local function Frame(parent)
    local frame = { parent = parent, width = 1040, height = 420, scripts = {}, shown = true }
    function frame:SetSize(w, h) self.width, self.height = w, h end
    function frame:SetWidth(w) self.width = w end
    function frame:SetHeight(h) self.height = h end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:GetParent() return self.parent end
    function frame:SetPoint(...) self.point = { ... } end
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    function frame:GetScript(event) return self.scripts[event] end
    function frame:HookScript(event, callback) local old = self.scripts[event]; self.scripts[event] = function(...) if old then old(...) end; callback(...) end end
    function frame:SetText(text) self.text = text end
    function frame:SetShown(shown) self.shown = shown end
    function frame:IsShown() return self.shown end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:SetEnabled(enabled) self.enabled = enabled end
    function frame:SetBackdrop(value) self.backdrop = value end
    function frame:CreateFontString() return Frame(self) end
    function frame:CreateTexture() return Frame(self) end
    return setmetatable(frame, { __index = function(_, key)
        if key:match("^[A-Z]") then return function() end end
    end })
end
F.Frame = Frame
CreateFrame = function(_, _, parent) return Frame(parent) end
-- Core Theme:MeasureText creates its measuring FontString on UIParent.
UIParent = UIParent or Frame()

function F.Equal(a, b, label)
    F.checks = F.checks + 1
    if a ~= b then error((label or "value") .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2) end
end
function F.Done(name) print(name .. ": " .. F.checks .. " checks passed") end

dofile("YiboCore/Bootstrap.lua")
dofile("YiboCore/Util/Defaults.lua")
dofile("YiboCore/Runtime/Capabilities.lua")
dofile("YiboCore/_NonRelease/Tests/LoadLocale.lua")
dofile("YiboCore/Runtime/Events.lua")
dofile("YiboCore/Runtime/Registry.lua")
dofile("YiboCore/Runtime/Contracts.lua")
dofile("YiboCore/UI/Theme.lua")
InCombatLockdown = InCombatLockdown or function() return false end
dofile("_NonRelease/CoreIdentityDomainsR1/LoadClient.lua")
dofile("YiboCore/Runtime/ItemResolver.lua")
local Core = YiboCore
F.Core = Core
Core.IsInitialized = function() return true end
Core.Print = function() end
F.characters = { { id = "C", name = "星河", realm = "测试" }, { id = "D", name = "暮光", realm = "测试" },
    { id = "F", name = "云帆", realm = "测试" }, { id = "U", name = "未知", realm = "测试" } }
F.currentID = "C"
-- Real Core character naming (FormatName/DisplayName/...); only the data
-- accessors read the fixture roster.
dofile("YiboCore/Data/Characters.lua")
Core.Characters.GetAll = function() return Core.Defaults:Copy(F.characters) end
Core.Characters.GetAllCached = function() return Core.Defaults:Copy(F.characters) end
Core.Characters.GetCurrent = function() for _, c in ipairs(F.characters) do if c.id == F.currentID then return Core.Defaults:Copy(c) end end end
Core.Characters.GetCurrentID = function() return F.currentID end
Core.Characters.Get = function(_, id) for _, c in ipairs(F.characters) do if c.id == id then return Core.Defaults:Copy(c) end end end
F.domains = {
    C = { state = "known", data = { primaryProfessions = { { id = 197, skillLevel = 600, name = "裁缝" } } } },
    D = { state = "known", data = { primaryProfessions = { { id = 197, skillLevel = 600, name = "裁缝" } } } },
    F = { state = "known", data = { primaryProfessions = { { id = 171, skillLevel = 600, name = "炼金" } } } },
}
Core.DataDomains = { Get = function(_, id) return Core.Defaults:Copy(F.domains[id]) end }
F.pages = {}
Core.AccountView = {
    SetPageScope = function() end,
    RegisterPage = function(_, _, page) F.pages[page.id] = page; return page end,
    NotifyPageChanged = function() end,
    ShowPage = function(_, id) Core.lastPage = id end,
    GetVisibleCharacters = function() return Core.Defaults:Copy(F.characters) end,
}
Core.Entry = { RegisterBusinessEntry = function(_, _, definition) return definition end }
for name, version in pairs({ ["account-view"] = 2, ["character-name-format"] = 1, ["character-identity"] = 1,
    ["account-character-admission"] = 1, ["account-surface-budget"] = 1 }) do Core.Capabilities:Register(name, version) end

F.timers = {}
C_Timer = { After = function(delay, fn) F.timers[#F.timers + 1] = { delay = delay, fn = fn } end }
-- Runs every queued zero-delay timer (marker batches, change coalescing).
function F.FlushTimers()
    for _ = 1, 10 do
        local pending = F.timers; F.timers = {}
        local ran = false
        for _, timer in ipairs(pending) do
            if timer.delay == 0 then timer.fn(); ran = true else F.timers[#F.timers + 1] = timer end
        end
        if not ran then return end
    end
end
Core.Database = { db = { settings = {} }, GetDB = function(self) return self.db end }
dofile("YiboCore/UI/ItemActionsMenu.lua")
dofile("YiboCore/UI/BusinessItemActions.lua")
F.Actions, F.Menu = Core.BusinessItemActions, Core.ItemActionsMenu

-- Real TaskHub 1.0 needs store: action.demands v1.1 and, for Mists, the
-- task.boss-targets v1 projection that YiboAltoBoss PlannedTargets reads.
assert(loadfile("YiboTaskHub/Namespace.lua"))("YiboTaskHub", {})
dofile("YiboTaskHub/Locales/zh.lua")
dofile("YiboTaskHub/Locales/en.lua")
for _, file in ipairs({ "Database", "Common/Needs", "Mists/BossTargets" }) do dofile("YiboTaskHub/" .. file .. ".lua") end
local Hub = YiboTaskHub
Hub.Core = Core
assert(Hub.Database:Initialize("YiboTaskHubMistsDB"))
assert(Core:RegisterAddon(Hub.NAME, { version = "test", requiredAPI = 16 }))
assert(Hub.Needs:Initialize())
assert(Hub.BossTargets:Initialize())
F.Hub, F.Needs = Hub, Hub.Needs
-- The hub panel is a later slice; its Locate / Configure hooks are recorded.
Hub.Hooks.LocateNeed = function(id) F.located = id; return true end
Hub.Hooks.ConfigureNeed = function(intent) F.configuring = intent; return true end

function F.Register(owner, api) assert(Core:RegisterAddon(owner, { version = "test", requiredAPI = api or 12 })) end
-- Lets an owner addon resolve its own locale keys through Core.Locale.
function F.Localize(owner, files)
    local addon = assert(_G[owner])
    addon.T = function(_, key, ...) return Core.Locale:Get(owner, key, ...) end
    for _, file in ipairs(files) do dofile(owner .. "/Locales/" .. file .. ".lua") end
end

-- Need record as stored (state/revision/intent), or nil.
function F.Need(id) return F.Needs:Get(id) end
-- Evaluates through action.targets and returns this need's task (or nil).
-- invalidate = providerID forces that source to be called again even
-- without a change notification (controlled inputs changed under it).
function F.Task(id, invalidate)
    if invalidate then F.Needs:InvalidateSource(invalidate) end
    F.Needs:Evaluate()
    local evaluation = F.Needs:GetEvaluation(id)
    return evaluation and evaluation.task, evaluation
end

-- Clicks a row of the open item operations menu.
function F.MenuClick(text, level)
    local row = assert(F.Menu:FindRow(text, level or 1), "menu row missing: " .. tostring(text))
    row.scripts.OnClick(row)
end
F.ADD = Core:Text("ITEM_ACTIONS.ADD_TO_ACTION_CENTER")
F.VIEW = Core:Text("ITEM_ACTIONS.VIEW_IN_ACTION_CENTER")
function F.HasRow(text) return F.Menu:FindRow(text, 1) ~= nil end
return F
