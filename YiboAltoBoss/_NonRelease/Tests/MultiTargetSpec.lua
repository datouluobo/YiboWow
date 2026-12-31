local BootCore = dofile("_NonRelease/CoreForever/Harness.lua")
local checks = 0
local function Check(value, label)
    checks = checks + 1
    assert(value, label)
end

local function Boot(forever, manifest, configure, saved)
    local e, core, fire, flush, load = BootCore(forever)
    getmetatable(e.UIParent).__index.GetRegions = function() end
    e.TEST_GUID = "Player-Test-1"
    e.GetServerTime = function() return 200000 end
    e.WOW_PROJECT_MISTS_CLASSIC = 19
    if not forever then
        e.GetInstanceInfo = function() return nil, "none" end
        getmetatable(e.UIParent).__index.UnregisterAllEvents = function(frame) frame.events = {} end
    end
    e.YiboAltoBossForeverDB = saved
    e.YiboAltoBossDB = { sentinel = "mists" }
    fire("ADDON_LOADED")
    if configure then configure(e, core) end
    local packageRoot = manifest == "YiboAltoBoss_Mists" and arg[1] or manifest == "YiboAltoBoss_Forever" and arg[2]
    local root = packageRoot and (packageRoot .. "/") or "YiboAltoBoss/"
    if packageRoot then manifest = "YiboAltoBoss" end
    for line in io.lines(root .. manifest .. ".toc") do
        local version = line:match("^## Version:%s*(%S+)")
        if version then e.TEST_TOC_VERSION = version end
        if line:match("%.lua$") then load(root .. line:gsub("\\", "/"), "YiboAltoBoss") end
    end
    fire("ADDON_LOADED", "YiboAltoBoss")
    fire("PLAYER_LOGIN")
    flush()
    return e, core, fire, flush
end

local e, core, fire, flush = Boot(true, "YiboAltoBoss_Forever", function(env)
    env.GetInstanceInfo = function() return "Eastern Kingdoms", "none", 0 end
    env.GetNumSavedInstances = function() error("unexpected instance acquisition") end
    env.CombatLogGetCurrentEventInfo = function() error("unexpected combat acquisition") end
end)
local addon = e.YAB
-- The expected version comes from the TOC that was actually loaded, so a version bump never breaks this check.
Check(e.TEST_TOC_VERSION and addon.initialized and addon.Version == e.TEST_TOC_VERSION,
    "Forever initializes through its actual TOC and reports the TOC version")
Check(e.YiboAltoBossDB.sentinel == "mists" and not e.YiboAltoBossDB.settings, "old Mists store is untouched")
Check(core.AccountView._pages["alto-custom"] and core.AccountView._pages["alto-lockouts"]
    and not core.AccountView._pages["alto-boss"], "only enabled business pages are registered")
Check(next(addon.Store.db.instances) == nil and next(addon.Store.db.instanceSnapshots) == nil, "starts with unknown instance coverage")
local entry = core.Entry.businessEntries.yab
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
fire("UPDATE_INSTANCE_INFO")
fire("COMBAT_LOG_EVENT_UNFILTERED")
Check(entry and core.Entry.businessEntries.yab == entry and not next(addon.Store.db.instanceSnapshots),
    "duplicate login and unrelated events outside the dungeon do not register or create progress")
local encounterListeners = 0
for _, frame in ipairs(e.TEST_FRAMES) do
    if frame.events and frame.events.ENCOUNTER_END then encounterListeners = encounterListeners + 1 end
end
Check(encounterListeners == 1, "Forever registers one encounter listener")

e.SlashCmdList.YIBOALTOBOSS("")
flush()
local view = core.AccountView
local panel = view.frame.instances["alto-custom"]
Check(panel and panel.empty:GetText() == addon.Text("FOREVER.ADD_TARGETS"), "custom page displays empty directory state")
Check(view._pages["alto-custom"].title == addon.Text("FOREVER.TITLE")
    and panel.businessTabs.buttons.custom.label:GetText() == addon.Text("UI.CUSTOM_TARGETS"),
    "module title and inner tab use their distinct localized labels")
Check(panel.businessTabs.activeID == "custom" and panel.businessTabs.activeGap:IsShown(), "custom has the shared active marker")
for _, width in ipairs({ 360, 820 }) do
    local page = view._pages["alto-custom"]
    local context = view:BuildContext(page)
    context.surfaceAvailableWidth = width
    page.Refresh(panel, context)
    Check(panel.scroll.points[1][3] == "TOPLEFT" and panel.empty:IsShown() and panel.empty:GetWidth() <= width
        and panel.body:GetHeight() >= panel.empty:GetStringHeight() + 4, "empty guidance fits directly below tabs")
end
panel.businessTabs.buttons.lockouts:Fire("OnClick")
flush()
local tabs = view.frame.instances["alto-lockouts"].businessTabs
Check(view.activePageID == "alto-lockouts" and tabs.activeID == "lockouts"
    and addon.GetAccountBusinessPageID() == "alto-lockouts", "shared tab switches the hosted page and updates the entry destination")
tabs.buttons.custom:Fire("OnClick")
flush()
Check(view.activePageID == "alto-custom", "custom tab returns to its page")
view:ShowSettings("alto-custom")
flush()
local editor
for _, frame in ipairs(e.TEST_FRAMES) do
    if frame.yabSettingsPanel then editor = frame.yabSettingsPanel; break end
end
Check(editor and editor.npcInput, "Core settings opens shared target editor")
editor.npcInput:SetValue("123")
for _, button in ipairs(e.TEST_FRAMES) do
    if button:GetParent() == editor.custom and button.label and button.label:GetText() == addon.Text("UI.ADD") then
        button.scripts.OnClick(button)
        break
    end
end
Check(addon.Store.db.customTargets["123"].key == "custom:123", "editing stores a stable target key")
view:ShowPage("alto-custom")
flush()
Check(panel.scroll.points[1][3] == "BOTTOMLEFT" and panel.headers[1]:IsShown() and not panel.empty:IsShown(), "matrix header restored after adding target")
local cell = panel.rows[1].cells[1]
Check(cell.text:GetText() == addon.Text("FOREVER.NOT_MARKED"), "never observed is shown as unmarked")
cell.scripts.OnClick(cell)
flush()
local id = core.Characters:GetCurrentID()
Check(addon.Store:Mark(id, "custom:123").source == "manual", "click records the current Core character")
Check(cell.text:GetText() == addon.Text("FOREVER.MANUAL_MARK"), "record renders immediately")
view.frame:Hide()
Check(view:ShowPreview("alto-custom", e.Minimap), "Core preview opens")
local preview = view.frame.instances["alto-custom"].rows[1].cells[1]
Check(preview.text:GetText() == cell.text:GetText() and preview.scripts.OnClick == nil, "preview uses the same record and has no write action")
view:HidePreview()
local saved = core.Defaults:Copy(e.YiboAltoBossForeverDB)
view:ShowPage("alto-custom")
cell = view.frame.instances["alto-custom"].rows[1].cells[1]
cell.scripts.OnClick(cell)
Check(not addon.Store:Mark(id, "custom:123"), "second click revokes the mark")
view:Toggle("alto-lockouts")
flush()
local instances = view.frame.instances["alto-lockouts"]
Check(instances and instances.empty:GetText() == addon.Text("FOREVER.NO_INSTANCE_DATA"), "instance page distinguishes uncollected state")

local lockout = { key = "41:2", bossCount = 2, bosses = { { killed = true }, {} }, resetAt = 200001 }
Check(addon.InstanceProgress:Status({ lockouts = {} }, lockout, 200000) == "unknown", "partial coverage does not imply open")
Check(addon.InstanceProgress:Status({ lockouts = {}, coverage = "complete" }, lockout, 200000) == "open", "confirmed coverage can show open")
local snapshot = { lockouts = { [lockout.key] = lockout }, coverage = "complete" }
Check(addon.InstanceProgress:Status(snapshot, lockout, 200000) == "locked", "normalized lockout renders")
Check(addon.InstanceProgress:Status(snapshot, lockout, 200002) == "unknown", "expired lockout is not shown as current")
local observedRun = { lockouts = {}, runs = { [lockout.key] = { bossCount = 2, bosses = { { killed = true } } } } }
Check(addon.InstanceProgress:Status(observedRun, lockout, 200000) == "progress", "unlocked current run is separate from saved lockouts")

local function Stockade()
    return "The Stockade", "party", 1, "Normal", 5, 0, false, 34, 5, nil, false
end

e.GetInstanceInfo = function() return "Non-normal dungeon", "party", 2, "Heroic", 5, 0, false, 36 end
fire("PLAYER_ENTERING_WORLD")
fire("ENCOUNTER_END", 2756, "Targorr the Dread", 1, 5, 1, {})
Check(not addon.Store.db.instanceSnapshots[id], "non-normal instances cannot create visit progress")
e.GetInstanceInfo = Stockade
fire("PLAYER_ENTERING_WORLD", false, false)
flush()
local instanceSnapshot = addon.Store.db.instanceSnapshots[id]
local run = instanceSnapshot.runs["34:1"]
local function HoverLines(cell)
    Check(cell.tooltipLines == nil, "page refresh does not build or retain tooltip lines")
    local original, lines = core.UITheme.ShowTooltip
    core.UITheme.ShowTooltip = function(_, owner, _, value)
        Check(owner == cell, "tooltip belongs to the hovered cell")
        lines = value
    end
    cell:GetScript("OnEnter")(cell)
    core.UITheme.ShowTooltip = original
    return lines
end
local stockadeCell = instances.rows[1].cells[1]
Check(run.enteredAt == 200000 and run.bossCount == 5 and not next(instanceSnapshot.lockouts),
    "entry creates a five-encounter visit with no lockout")
Check(stockadeCell.text:GetText() == addon.Text("LOCKOUT.CURRENT_RUN", "0/5"),
    "entry renders visit progress through the account page")

-- Successful encounter-end arguments and order from the Forever Stockade sample.
fire("ENCOUNTER_END", 2756, "Targorr the Dread", 1, 5, 1, {})
fire("ENCOUNTER_END", 2756, "Targorr the Dread", 1, 5, 1, {})
fire("ENCOUNTER_END", 9999, "Other boss", 1, 5, 1, {})
flush()
local stockadeLines = HoverLines(stockadeCell)
Check(stockadeCell.text:GetText() == addon.Text("LOCKOUT.CURRENT_RUN", "1/5")
    and stockadeLines[3].label == "Targorr the Dread"
    and stockadeLines[3].value == addon.Text("TP.KILLED")
    and stockadeLines[4].value == addon.Text("TP.UNKNOWN"),
    "duplicate and unknown encounters do not change the count; tooltip distinguishes killed and unknown")
fire("ENCOUNTER_END", 2759, "Dextren Ward", 1, 5, 1, {})
fire("ENCOUNTER_END", 2757, "Kam Deepfury", 1, 5, 1, {})
fire("ENCOUNTER_END", 2758, "Hamhock", 1, 5, 1, {})
fire("ENCOUNTER_END", 2760, "Bazil Thredd", 1, 5, 0, {})
flush()
Check(stockadeCell.text:GetText() == addon.Text("LOCKOUT.CURRENT_RUN", "4/5") and #run.bosses == 4,
    "failed final encounter leaves the kill unknown")
fire("ENCOUNTER_END", 2760, "Bazil Thredd", 1, 5, 1, {})
flush()
Check(stockadeCell.text:GetText() == addon.Text("LOCKOUT.CURRENT_RUN", addon.Text("LOCKOUT.CLEAR"))
    and HoverLines(stockadeCell)[7].value == addon.Text("TP.KILLED"), "successful retry completes the run and tooltip")

local reloadedDB = core.Defaults:Copy(addon.Store.db)
local reloaded, reloadedCore, reloadedFire = Boot(true, "YiboAltoBoss_Forever", function(env)
    env.GetInstanceInfo = Stockade
end, reloadedDB)
local reloadedSnapshot = reloadedDB.instanceSnapshots[reloadedCore.Characters:GetCurrentID()]
local reloadedRun = reloadedSnapshot.runs["34:1"]
reloadedFire("PLAYER_ENTERING_WORLD", false, true)
Check(reloaded.YAB.initialized and reloadedSnapshot.runs["34:1"] == reloadedRun and reloadedRun.bosses[5].killed,
    "reload inside retains the current visit")

local previousDB = core.Defaults:Copy(addon.Store.db)
local previousRun = previousDB.instanceSnapshots[id].runs["34:1"]
previousRun.bosses = {
    { encounterID = 2756, name = "Targorr the Dread", killed = true }, { encounterID = 2757 },
    { encounterID = 2758 }, { encounterID = 2759 }, { encounterID = 2760 },
}
local _, _, previousFire = Boot(true, "YiboAltoBoss_Forever", function(env)
    env.GetInstanceInfo = Stockade
end, previousDB)
previousFire("PLAYER_ENTERING_WORLD", false, true)
previousFire("ENCOUNTER_END", 2757, "Kam Deepfury", 1, 5, 1, {})
Check(previousDB.instanceSnapshots[id].runs["34:1"] == previousRun and previousRun.bosses[1].killed
    and previousRun.bosses[2].killed and #previousRun.bosses == 5, "earlier Stockade-only visit keeps kills and fills the existing slot")

e.GetServerTime = function() return 200100 end
e.GetInstanceInfo = function() return "Eastern Kingdoms", "none", 0 end
fire("PLAYER_ENTERING_WORLD", false, false)
flush()
Check(run.leftAt == 200100 and stockadeCell.text:GetText() == addon.Text("LOCKOUT.LAST_RUN", addon.Text("LOCKOUT.CLEAR")),
    "leaving retains the latest progress without displaying it as active")
view.frame:Hide()
Check(view:ShowPreview("alto-lockouts", e.Minimap), "Core preview opens the instance page")
local previewCell = view.frame.instances["alto-lockouts"].rows[1].cells[1]
Check(previewCell.text:GetText() == stockadeCell.text:GetText()
    and HoverLines(previewCell)[7].value == addon.Text("TP.KILLED"), "preview projects the same visit and kills")
view:HidePreview()
local afterExit = core.Defaults:Copy(addon.Store.db)
local exitEnv, exitCore, exitFire = Boot(true, "YiboAltoBoss_Forever", function(env)
    env.GetInstanceInfo = function() return "Eastern Kingdoms", "none", 0 end
end, afterExit)
local exitSnapshot = exitEnv.YAB.Store.db.instanceSnapshots[exitCore.Characters:GetCurrentID()]
exitFire("PLAYER_ENTERING_WORLD", true, false)
Check(exitSnapshot.runs["34:1"].leftAt == 200100 and exitSnapshot.runs["34:1"].bosses[5].killed,
    "a reload outside restores the last visit")
e.GetInstanceInfo = Stockade
fire("PLAYER_ENTERING_WORLD", false, false)
Check(instanceSnapshot.runs["34:1"] ~= run and #instanceSnapshot.runs["34:1"].bosses == 0,
    "a later entry starts a separate observation without carrying old kills")

local secondStockade = instanceSnapshot.runs["34:1"]
e.GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
fire("PLAYER_ENTERING_WORLD", false, false)
local deadmines = instanceSnapshot.runs["36:1"]
Check(secondStockade.leftAt == 200100 and deadmines and not deadmines.bossCount and #deadmines.bosses == 0,
    "a new dungeon closes the prior visit and starts without a claimed encounter total")
e.GetServerTime = function() return 200200 end
fire("ENCOUNTER_END", 2741, "Rhahk'Zor", 1, 5, 0, {})
fire("ENCOUNTER_END", 2741, "Rhahk'Zor", 1, 5, 1, {})
fire("ENCOUNTER_END", 2741, "Rhahk'Zor", 1, 5, 1, {})
fire("ENCOUNTER_END", 9900, "New native encounter", 1, 5, 1, {})
Check(#deadmines.bosses == 2 and deadmines.bosses[2].encounterID == 9900 and not next(instanceSnapshot.lockouts),
    "a candidate dungeon records unique successes, including native IDs missing from the reference catalog")
view:Toggle("alto-lockouts")
flush()
local deadminesCell = instances.rows[1].cells[1]
local deadminesLines = HoverLines(deadminesCell)
Check(deadminesCell.text:GetText() == addon.Text("LOCKOUT.CURRENT_RUN", addon.Text("FOREVER.PENDING_KILLS", 2))
    and deadminesLines[3].label == "Rhahk'Zor"
    and deadminesLines[3].value == addon.Text("TP.KILLED")
    and deadminesLines[4].value == addon.Text("TP.UNKNOWN")
    and deadminesLines[#deadminesLines].label == "New native encounter",
    "candidate display lists observed and unresolved catalog entries without claiming a full clear")
Check(core.Locale.resources.YiboAltoBoss.zh["FOREVER.ENCOUNTER_2742"] == "斯尼德"
    and core.Locale.resources.YiboAltoBoss.en["FOREVER.ENCOUNTER_2742"] == "Sneed",
    "known candidate encounters have distinct Chinese and English names")
Check(secondStockade.observedAt == 200100 and deadmines.observedAt == 200200,
    "visits retain separate observation timestamps")

e.GetInstanceInfo = function() return "Dungeon missing from catalogue", "party", 1, "Normal", 5, 0, false, 9901 end
fire("PLAYER_ENTERING_WORLD", false, false)
fire("ENCOUNTER_END", 9902, "Future boss", 1, 5, 1, {})
Check(deadmines.leftAt and instanceSnapshot.runs["9901:1"].bosses[1].name == "Future boss",
    "map catalogue coverage is not required to record a native normal visit")
e.GetInstanceInfo = function() return "Eastern Kingdoms", "none", 0 end
fire("PLAYER_ENTERING_WORLD", false, false)
fire("ENCOUNTER_END", 9903, "Late event", 1, 5, 1, {})
Check(instanceSnapshot.runs["9901:1"].leftAt and #instanceSnapshot.runs["9901:1"].bosses == 1,
    "events outside a normal instance cannot add a kill")

local restored, restoredCore = Boot(true, "YiboAltoBoss_Forever", nil, saved)
local restoredID = restoredCore.Characters:GetCurrentID()
Check(restored.YAB.Store:Mark(restoredID, "custom:123").updatedAt == 200000, "saved mark restores")
Check(restored.YAB.Store:RemoveTarget(123) and not restored.YAB.Store:Mark(restoredID, "custom:123"), "target removal clears its marks")
for _, manifest in ipairs({ "YiboAltoBoss_Mists", "YiboAltoBoss" }) do
    local wrong = Boot(true, manifest)
    Check(not wrong.YiboAltoBossDB.settings and not wrong.YiboAltoBossForeverDB
        and not wrong.SlashCmdList.YIBOALTOBOSS, "wrong target or hint cannot initialize business")
end
local wrongForever = Boot(false, "YiboAltoBoss_Forever")
Check(not wrongForever.YiboAltoBossForeverDB and not wrongForever.SlashCmdList.YIBOALTOBOSS, "wrong Forever target stops before write")
local mists, mistsCore, mistsFire = Boot(false, "YiboAltoBoss_Mists", function(env)
    env.YiboAltoBossDB.settings = { normalInstanceLimit = 7, accountPage = "lockouts" }
    env.YiboAltoBossDB.customTargets = { ["456"] = { id = 456, name = "Existing target" } }
end)
Check(mists.YAB.CoreIntegration.initialized and mistsCore.AccountView._pages["alto-boss"]
    and mistsCore.AccountView._pages["alto-lockouts"], "Mists initializes its existing pages through the new TOC")
Check(mists.YiboAltoBossDB.settings.normalInstanceLimit == 7 and mists.YiboAltoBossDB.settings.accountPage == "lockouts"
    and mists.YiboAltoBossDB.customTargets["456"].name == "Existing target" and not mists.YiboAltoBossForeverDB,
    "existing Mists settings and custom targets survive the new manifest")
local mistsEntry = mistsCore.Entry.businessEntries.yab
mistsFire("ADDON_LOADED", "YiboAltoBoss")
mistsFire("PLAYER_LOGIN")
Check(mistsEntry and mistsCore.Entry.businessEntries.yab == mistsEntry, "Mists does not register twice")
local noCore = Boot(true, "YiboAltoBoss_Forever", function(_, core)
    core.IsInitialized = function() return false end
end)
Check(not noCore.YiboAltoBossForeverDB and not noCore.SlashCmdList.YIBOALTOBOSS, "unready Core stops before write")
local oldCore = Boot(true, "YiboAltoBoss_Forever", function(_, core)
    local hasCapability = core.HasCapability
    core.HasCapability = function(self, name, version)
        return name ~= "account-surface-budget" and hasCapability(self, name, version)
    end
end)
Check(not oldCore.YiboAltoBossForeverDB and not oldCore.SlashCmdList.YIBOALTOBOSS, "missing capability stops before write")
local api13Core = Boot(true, "YiboAltoBoss_Forever", function(_, core)
    core.CheckAPIVersion = function(_, minimum) return minimum <= 13 end
end)
Check(not api13Core.YiboAltoBossForeverDB and not api13Core.SlashCmdList.YIBOALTOBOSS, "API13 Core is refused by Forever before write")
print("MultiTargetSpec: " .. checks .. " checks passed")
