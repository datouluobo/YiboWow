-- HubFreshStartSpec: YiboTaskHub 1.0 target manifests, stores and startup
-- gates (redo plan §9, implementation plan §3.1/§3.3).
--   * Mists/Forever load only their own chain; default TOC is hint-only.
--   * New stores YiboTaskHubMistsDB / YiboTaskHubForeverDB; the old
--     YiboTaskHubDB is neither read nor modified.
--   * Wrong client / outdated Core stop before any store is created,
--     with a localized upgrade print.
--   * First-run notice exactly once; idempotent initialization.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/HubFreshStartSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("HubFreshStartSpec")
local Check = C.Check

local function Read(path)
    local file = assert(io.open(path, "rb")); local text = file:read("*a"); file:close(); return text
end
local function Count(list, needle)
    local n = 0
    for _, value in ipairs(list) do if tostring(value):find(needle, 1, true) then n = n + 1 end end
    return n
end
local function Deep(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do if not Deep(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

---------------------------------------------------------------------------
-- Manifests
---------------------------------------------------------------------------
local hint = Read("YiboTaskHub/YiboTaskHub.toc")
Check(not hint:find("SavedVariables", 1, true), "default TOC declares no SavedVariables")
Check(hint:find("X-Yibo-Target: Hint", 1, true), "default TOC is the hint")
local hintFiles = {}
for line in hint:gmatch("[^\r\n]+") do if line:match("%.lua$") then hintFiles[#hintFiles + 1] = line end end
Check(#hintFiles == 1 and hintFiles[1] == "Common/TocHint.lua", "default TOC loads only Common/TocHint.lua")
local deleted = { "HUD.lua", "Reminders.lua", "Displays.lua", "GoalEditor.lua", "TargetsPage.lua", "TargetTabs.lua", "TaskActions.lua",
    "Preview.lua", "Snapshot.lua", "Presentation.lua", "AccountPage.lua", "Settings.lua", "Common/GoalEditor.lua", "Common/TargetsPage.lua",
    "Goals.lua", "GoalContracts.lua", "Common/Goals.lua", "Contracts.lua", "CoreIntegration.lua", "Bootstrap.lua", "BossTargets.lua" }
for _, target in ipairs({ "Mists", "Forever" }) do
    local toc = Read("YiboTaskHub/YiboTaskHub_" .. target .. ".toc")
    Check(toc:find("## Version: 1.0.0", 1, true), target .. ": version 1.0.0")
    Check(not toc:find("YiboTaskHubDB\n", 1, true) and not toc:find("YiboTaskHubDB\r", 1, true) and not toc:match("YiboTaskHubDB%s*$"),
        target .. ": TOC never lists the old store")
    Check(not toc:find("TocHint", 1, true), target .. ": target TOC does not load the hint")
    for _, file in ipairs(deleted) do
        local listed = false
        for line in toc:gmatch("[^\r\n]+") do if line == file then listed = true end end
        Check(not listed, target .. ": old file " .. file .. " is not in the load chain")
    end
end
Check(Read("YiboTaskHub/YiboTaskHub_Mists.toc"):find("Interface: 50504", 1, true), "Mists Interface 50504")
Check(Read("YiboTaskHub/YiboTaskHub_Forever.toc"):find("Interface: 16001", 1, true), "Forever Interface 16001")
Check(Read("YiboTaskHub/YiboTaskHub_Forever.toc"):find("Mists/", 1, true) == nil, "Forever loads no Mists file")

---------------------------------------------------------------------------
-- Fresh start on each target
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever" }) do
    local legacy = { schemaVersion = 4, goals = { byID = { ["goal:1"] = { id = "goal:1", title = "old" } }, revision = 9, nextID = 1 },
        settings = { hudEnabled = true }, sentinel = "legacy" }
    local legacyCopy = { schemaVersion = 4, goals = { byID = { ["goal:1"] = { id = "goal:1", title = "old" } }, revision = 9, nextID = 1 },
        settings = { hudEnabled = true }, sentinel = "legacy" }
    -- Any read of the old global is a failure: wrap the environment.
    local hub = H.Boot(target, { legacy = legacy })
    local addon, env, core = hub.addon, hub.env, hub.core
    Check(hub.tocVersion == "1.0.0" and addon.VERSION == hub.tocVersion, target .. ": runtime version matches TOC")
    Check(hub.tocSaved == (target == "Forever" and "YiboTaskHubForeverDB" or "YiboTaskHubMistsDB"), target .. ": TOC declares the target store")
    Check(addon.initialized == true and addon.target == target, target .. ": initialized for " .. target)
    local db = env[hub.sv]
    Check(type(db) == "table" and db.schemaVersion == 1 and addon.db == db, target .. ": new store created with schema 1")
    Check(db.goals == nil and next(db.needs.byID) == nil, target .. ": no goals migrated into the new store")
    Check(Deep(env.YiboTaskHubDB, legacyCopy) and env.YiboTaskHubDB == legacy, target .. ": old YiboTaskHubDB untouched")
    Check(Count(env.TEST_MESSAGES, addon:T("NOTICE.REWRITE")) == 1 and db.notices.rewrite100, target .. ": first-run notice once")
    Check(core.Contracts:Resolve("action.demands", { major = 1, minMinor = 1 }) ~= nil, target .. ": action.demands v1.1 registered")
    Check(core.Addons:IsFeatureAvailable("action-center"), target .. ": Core action-center feature available")
    local boss = core.Contracts:Resolve("task.boss-targets", { major = 1 })
    Check((boss ~= nil) == (target == "Mists"), target .. ": task.boss-targets only on Mists")
    for _, path in ipairs(hub.loaded) do
        Check(not path:find("TocHint", 1, true), target .. ": hint not executed by the target chain")
    end
    -- Idempotent: repeated ADDON_LOADED/Start does not double-register.
    local listeners = #core.Events._listeners.BUSINESS_CONTRACT_REGISTERED
    hub.event("ADDON_LOADED", "YiboTaskHub"); addon.Start(); addon.Lifecycle:Initialize({ id = target, savedVariable = hub.sv })
    Check(#core.Events._listeners.BUSINESS_CONTRACT_REGISTERED == listeners, target .. ": repeated start registers nothing")
    Check(Count(env.TEST_MESSAGES, addon:T("NOTICE.REWRITE")) == 1, target .. ": notice still once")
    -- Single listener for the shared context events.
    local listeners2 = 0
    for index = hub.coreFrames + 1, #env.TEST_FRAMES do
        local frame = env.TEST_FRAMES[index]
        if frame.events and frame.events.BAG_UPDATE_DELAYED then listeners2 = listeners2 + 1 end
    end
    Check(listeners2 == 1, target .. ": one BAG_UPDATE_DELAYED listener")

    -- Reload with the saved store: notice not repeated, data kept.
    local needs = core.Contracts:Resolve("action.demands", { major = 1 })
    Check(needs, target .. ": demands resolvable")
    local saved = env[hub.sv]
    saved.notes.byID["note:1"] = { id = "note:1", text = "keep", done = false, revision = 1, createdAt = 1, updatedAt = 1 }
    saved.notes.nextID = 1
    local second = H.Boot(target, { saved = saved, legacy = legacy })
    Check(second.addon.initialized and Count(second.env.TEST_MESSAGES, second.addon:T("NOTICE.REWRITE")) == 0, target .. ": reload shows no notice")
    Check(second.addon.Needs:GetNote("note:1").text == "keep", target .. ": reload keeps notes")
    Check(Deep(second.env.YiboTaskHubDB, legacyCopy), target .. ": reload leaves old store untouched")

    -- Newer schema stops before writing.
    local newer = { schemaVersion = 99, marker = true }
    local third = H.Boot(target, { saved = newer })
    Check(not third.addon.initialized and third.env[third.sv] == newer and newer.needs == nil, target .. ": newer schema refused without writes")
end

---------------------------------------------------------------------------
-- Wrong client: stop before any store exists.
---------------------------------------------------------------------------
do
    local hub = H.Boot("Mists", { projectID = 18, legacy = { sentinel = "legacy" } })
    Check(not hub.addon.initialized and hub.addon.startupBlocked == "WRONG_CLIENT", "Mists package on Forever client stops")
    Check(hub.env.YiboTaskHubMistsDB == nil and hub.env.YiboTaskHubDB.sentinel == "legacy" and hub.env.YiboTaskHubDB.needs == nil,
        "wrong client creates no store")
    Check(Count(hub.env.TEST_MESSAGES, hub.addon:GetStartupText("WRONG_CLIENT")) == 1, "wrong client prints once")
    Check(hub.core.Contracts:Resolve("action.demands", { major = 1 }) == nil, "wrong client registers no service")
    hub.event("ADDON_LOADED", "YiboTaskHub")
    Check(Count(hub.env.TEST_MESSAGES, hub.addon:GetStartupText("WRONG_CLIENT")) == 1, "wrong client message not repeated")
    hub.env.SlashCmdList.YIBOTASKHUB("")
    Check(Count(hub.env.TEST_MESSAGES, hub.addon:GetStartupText("WRONG_CLIENT")) == 2, "slash command explains the stop")
end
do
    local hub = H.Boot("Forever", { projectID = 19 })
    Check(not hub.addon.initialized and hub.env.YiboTaskHubForeverDB == nil, "Forever package on Mists client stops before writes")
end

---------------------------------------------------------------------------
-- Outdated Core: API or capability below requirement.
---------------------------------------------------------------------------
for _, case in ipairs({
    { label = "API 15", patch = function(core) core.API_VERSION = 15 end },
    { label = "floating-display missing", patch = function(core)
        local has = core.HasCapability
        core.HasCapability = function(self, name, version) if name == "floating-display" then return false end; return has(self, name, version) end
    end },
    { label = "business-item-actions 4", patch = function(core)
        local has = core.HasCapability
        core.HasCapability = function(self, name, version) if name == "business-item-actions" then return (version or 1) <= 4 end; return has(self, name, version) end
    end },
    { label = "business-providers missing", patch = function(core)
        local has = core.HasCapability
        core.HasCapability = function(self, name, version) if name == "business-providers" then return false end; return has(self, name, version) end
    end },
}) do
    for _, language in ipairs({ "zhCN", "enUS" }) do
        local hub = H.Boot("Mists", { configure = function(env, core) case.patch(core); env.GetLocale = function() return language end end })
        Check(not hub.addon.initialized and hub.env.YiboTaskHubMistsDB == nil, case.label .. "/" .. language .. ": stops before the store")
        local text = hub.addon:GetStartupText("CORE_REQUIRED")
        Check(Count(hub.env.TEST_MESSAGES, text) == 1, case.label .. "/" .. language .. ": upgrade message printed once")
        Check((language == "zhCN") == (text:find("请升级", 1, true) ~= nil), case.label .. "/" .. language .. ": message localized")
        Check(hub.core.Contracts:Resolve("action.demands", { major = 1 }) == nil, case.label .. ": no service registered")
    end
end

---------------------------------------------------------------------------
-- Core not yet initialized when TaskHub loads: waits for CORE_READY once.
---------------------------------------------------------------------------
do
    local hub = H.Boot("Forever", { skipLoaded = true })
    local core = hub.core
    local real = core.IsInitialized
    core.IsInitialized = function() return false end
    hub.event("ADDON_LOADED", "YiboTaskHub")
    hub.event("ADDON_LOADED", "YiboTaskHub")
    Check(not hub.addon.initialized and hub.env.YiboTaskHubForeverDB == nil, "Core pending: no store yet")
    core.IsInitialized = real
    core.Events:FireIsolated("CORE_READY", core.VERSION)
    Check(hub.addon.initialized and hub.env.YiboTaskHubForeverDB ~= nil, "CORE_READY completes initialization")
    Check(#(core.Events._listeners.CORE_READY or {}) >= 0 and not hub.addon.Lifecycle.waiting, "CORE_READY wait released")
end

C.Done()
