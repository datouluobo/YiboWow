-- Core item operations menu (business-item-actions:5) against the TaskHub 1.0
-- needs store (action.demands v1.1), plus the needs lifecycle driven by an
-- action.targets source. Also covers the Ctrl+left / middle / menu settings
-- modes (formerly ItemActionSettingsSpec).
-- Run from workspace root with Lua 5.1: lua _NonRelease/TaskGoalIntegration/GoalsSpec.lua
local F = dofile("_NonRelease/TaskGoalIntegration/Fixture.lua")
local Core, Hub, Needs, Actions, Menu, Equal = F.Core, F.Hub, F.Needs, F.Actions, F.Menu, F.Equal
F.Register("Spec")
local calls, fresh, complete = 0, true, false
local provider = { name = "action.targets", kind = "provider", providerID = "Spec:targets", version = { major = 1, minor = 0 }, methods = {
    Normalize = function(r)
        local i = Core.Defaults:Copy(r.intent)
        if i.objectID == "invalid" then return nil, "bad-object" end
        if not i.scope or not i.scope.characterID then return { needsConfiguration = true, fields = {} } end
        i.scope.mode = "character"
        i.repeatPolicy = i.repeatPolicy or "once"
        return { intent = i, title = i.objectID, identity = i.objectID .. ":" .. i.scope.characterID .. ":" .. i.repeatPolicy }
    end,
    Evaluate = function(r)
        calls = calls + 1
        local result = { sourceEpoch = "epoch:1", revision = 1, evaluations = {} }
        for _, g in ipairs(r.goals) do
            result.evaluations[g.id] = { task = { title = g.title, state = complete and "completed" or "active",
                readiness = complete and "not-applicable" or "actionable", temporal = { kind = "daily" },
                freshness = { state = fresh and "known" or "stale", observedAt = F.clock } } }
        end
        return result
    end,
} }
local ref = assert(Core.Contracts:Register("Spec", provider))
local function Intent(name, policy, id) return { providerID = "Spec:targets", targetType = "test", objectID = name, scope = { mode = "character", characterID = id or "C" }, conditions = {}, repeatPolicy = policy or "once" } end
local function State(id) return Needs:Get(id).state end
local function Invalidate() Needs:InvalidateSource("Spec:targets") end

-- Store: empty start, add, dedup, copies, revision, failures.
Equal(#Needs:List(), 0, "new store empty")
Equal(Needs:Evaluate(), 0, "empty store queries no source")
local a = assert(Needs:Add(Intent("one")))
Equal(#Needs:List(), 1)
Equal(assert(Needs:Add(Intent("one"))).id, a.id, "dedup")
Equal(assert(Needs:Add(Intent("one"))).existing, true)
local copy = Needs:List(); copy[1].state = "removed"; Equal(State(a.id), "active", "defensive copy")
Equal(Needs:Update(a.id, Needs:Get(a.id).revision + 1, { state = "paused" }), nil, "stale edit rejected")
Equal(Needs:Add(Intent("invalid")), nil, "failure leaves store untouched")
Equal(#Needs:List(), 1)
-- Evaluation through action.targets.
Equal(Needs:Evaluate(), 1); Equal(calls, 1, "one source call")
Equal(Needs:Evaluate(), 0); Equal(calls, 1, "cached query")
assert(Needs:Pause(a.id))
Equal(Needs:Evaluate(), 0); Equal(calls, 1, "paused need is not evaluated")
assert(Needs:Resume(a.id))
fresh = false; Invalidate(); Equal(F.Task(a.id).freshness.state, "stale", "stale evidence evaluated")
complete = true; Invalidate(); F.Task(a.id)
Equal(State(a.id), "active", "stale cannot complete")
fresh = true; Invalidate(); F.Task(a.id)
Equal(State(a.id), "completed", "fresh completion moves once need to completed")
Equal(Needs:Get(a.id).completedAt ~= nil, true, "completion time recorded")
complete = false; Invalidate(); Needs:Evaluate()
Equal(State(a.id), "completed", "once stays complete")
local dup = Needs:Add(Intent("one"))
Equal(dup.id, a.id, "completed duplicate returns the existing need"); Equal(dup.state, "completed")
local saved = Needs:Get(a.id)
Equal(Needs:Update(a.id, saved.revision, { state = "active" }), nil, "reopen explicit")
assert(Needs:Update(a.id, saved.revision, { state = "active", reopen = true }))
Equal(State(a.id), "active", "reopened")
local recurring = assert(Needs:Add(Intent("daily", "recurring")))
complete = true; Invalidate(); Equal(F.Task(recurring.id).state, "completed", "recurring source completes the cycle")
Equal(State(recurring.id), "active", "recurring retains its need")
local maintain = assert(Needs:Add(Intent("stock", "maintain")))
Equal(F.Task(maintain.id).state, "completed"); Equal(State(maintain.id), "active", "maintain retains its need")
complete = false; Invalidate(); Equal(F.Task(maintain.id).state, "active", "maintain shortage reopens work")
-- Source lifecycle: missing / major-incompatible sources keep needs unverified.
assert(Core.Contracts:Unregister("Spec", ref))
local task, evaluation = F.Task(recurring.id)
Equal(task, nil); Equal(evaluation.unavailable and evaluation.reason, "source-missing", "missing source retains needs as unavailable")
Equal(State(recurring.id), "active", "missing source keeps the need")
local incompatible = Core.Defaults:Copy({ name = "action.targets", kind = "provider", providerID = "Spec:targets", version = { major = 2, minor = 0 } })
incompatible.methods = provider.methods
local badRef = assert(Core.Contracts:Register("Spec", incompatible))
Equal(select(2, F.Task(recurring.id)).reason, "source-missing", "major-incompatible source is not called")
assert(Core.Contracts:Unregister("Spec", badRef))
ref = assert(Core.Contracts:Register("Spec", provider))
Equal(F.Task(recurring.id).readiness, "actionable", "late source resumes")
saved = Needs:Get(recurring.id); assert(Needs:Update(saved.id, saved.revision, { intent = saved.intent }))
Equal(Needs:Get(recurring.id).revision, saved.revision + 1, "explicit revalidation bumps revision")
-- Twenty character needs share exactly one source batch.
for i = 1, 20 do
    local id = "many:" .. i
    F.characters[#F.characters + 1] = { id = id, name = id, realm = "test" }
    assert(Needs:Add(Intent("twenty", "recurring", id)))
end
local before = calls
Equal(Needs:Evaluate(), 1, "one source batch"); Equal(calls, before + 1, "one source batch for 20 characters")
Equal(Needs:Evaluate(), 0); Equal(calls, before + 1, "repeat evaluation cached")

-- Core menu: the gesture opens the menu; the menu adds; added items offer view.
local control = CreateFrame("Button")
local intent = Intent("gesture")
assert(Actions:Bind(control, { owner = "Spec", GetIntent = function() return intent end, reservedButtons = { LeftButton = true } }))
Equal(Actions:Handle(control, "LeftButton"), false, "original click preserved")
local count = #Needs:List()
Equal(Actions:Handle(control, "MiddleButton"), true, "default middle")
Equal(Menu:IsShown(), true, "middle opens the item operations menu")
Equal(#Needs:List(), count, "gesture alone adds nothing")
F.MenuClick(F.ADD)
Equal(#Needs:List(), count + 1, "menu item adds need")
Equal(Actions:Handle(control, "MiddleButton"), true, "second gesture opens menu again")
Equal(#Needs:List(), count + 1, "second gesture never removes the need")
Equal(F.HasRow(F.ADD), false, "added item no longer offers add")
Equal(F.located, nil, "opening the menu does not locate")
F.MenuClick(F.VIEW)
Equal(F.located, Needs:Lookup(intent).id, "added need offers view / Locate")
F.located = nil
Actions:Invoke(control)
Equal(F.located ~= nil, true, "explicit Invoke locates the existing need")
F.located = nil
Equal(Actions:SetGesture({ button = "LeftButton", ctrl = true }), nil, "reserved conflict")
assert(Actions:SetGesture({ button = "Button4", ctrl = true }))
IsControlKeyDown = function() return true end
Equal(Actions:Handle(control, "Button4"), true, "configured gesture")
Menu:Hide()
intent = Intent("recycled", nil, "D")
assert(Actions:Bind(control, { owner = "Spec", GetIntent = function() return intent end }))
control.yiboItemMenu.scripts.OnClick(); F.MenuClick(F.ADD)
Equal(Needs:Lookup(intent) ~= nil and Needs:Get(Needs:Lookup(intent).id).intent.scope.characterID, "D", "menu gets current context")
Actions:Unbind(control); Equal(Actions:Handle(control, "Button4"), false, "unbound safe")
IsControlKeyDown = function() return false end
local menuButton = control.yiboItemMenu; Actions:Bind(control, { owner = "Spec", GetIntent = function() return Intent("new") end })
Equal(control.yiboItemMenu, menuButton, "reuse menu button, no allocation leak")
-- Exact Lookup and deferred lookups.
local exact = assert(Needs:Add(Intent("exact", "recurring")))
Equal(Needs:Lookup(Intent("exact", "recurring")).id, exact.id, "public exact lookup")
Equal(Needs:Lookup(Intent("exact", "once")), nil, "different completion mode must not mark added")
local lookups, originalLookup = 0, Needs.Lookup
Needs.Lookup = function(self, ...) lookups = lookups + 1; return originalLookup(self, ...) end
Actions:Bind(control, { owner = "Spec", GetIntent = function() return Intent("exact", "recurring") end })
Equal(lookups, 0, "binding performs no per-cell lookup")
Equal(control.yiboItemMenu.shown, false, "menu button hidden at rest")
assert(Actions:SetOptions({ mode = "menu" }))
GetMouseFocus = function() return control end
Actions:RefreshHover()
Equal(lookups, 0, "hover shows the ... button without a lookup")
Equal(control.yiboItemMenu.label.text, "...", "hover button is ASCII ...")
control.yiboItemMenu.scripts.OnClick()
Equal(lookups, 1, "lookup deferred until the menu opens")
local viewRow = Menu:FindRow(F.VIEW, 1)
Equal(viewRow ~= nil and viewRow.check.shown, true, "menu reflects the exact need with the native check texture")
Menu:Hide()
GetMouseFocus = function() return nil end
Actions:RefreshHover()
F.FlushTimers(); for _, t in ipairs(F.timers) do t.fn() end; F.timers = {}
Equal(control.yiboItemMenu.shown, false, "menu button closes after hover")
Needs.Lookup = originalLookup
assert(Actions:SetOptions({ mode = "middle" }))

-- LookupItems membership markers (broader than exact identity).
local member = assert(Needs:Add(Intent("membership", "once", "C")))
local partialIntent = { providerID = "Spec:targets", objectID = "membership", scope = { mode = "character", characterID = "C" } }
Actions:Bind(control, { owner = "Spec", GetIntent = function() return partialIntent end })
Actions:RefreshMarkers()
Equal(control.yiboGoalMarkerH.shown, true, "added item has a persistent corner marker")
Equal(control.yiboItemMenu.shown, false, "persistent marker does not require the menu button")
partialIntent.scope.characterID = "D"; Actions:Bind(control, { owner = "Spec", GetIntent = function() return partialIntent end })
Equal(control.yiboGoalMarkerH.shown, false, "recycled control clears the previous marker immediately")
Actions:RefreshMarkers(); Equal(control.yiboGoalMarkerH.shown, false, "another character is not marked")
partialIntent.scope.characterID = nil; Actions:RefreshMarkers()
Equal(control.yiboGoalMarkerH.shown, true, "character-free row reflects item membership")
assert(Needs:Pause(member.id))
Actions:RefreshMarkers(); Equal(Actions.bindings[control].itemStatus.paused, 1, "paused need remains visibly added")
Equal(control.yiboGoalMarkerH.shown, true)
assert(Needs:Remove(member.id))
Actions:RefreshMarkers(); Equal(control.yiboGoalMarkerH.shown, false, "removal clears the marker")
F.configuring = nil
local countBefore = #Needs:List()
Actions:Invoke(control, { keepOpen = true })
Equal(F.configuring, nil, "incomplete keepOpen add does not open configuration")
Equal(Actions.bindings[control].needsConfiguration, true, "incomplete add marks the binding")
Equal(#Needs:List(), countBefore, "incomplete add cannot fake a saved need")
Actions:Invoke(control)
Equal(F.configuring and F.configuring.objectID, "membership", "incomplete add opens Configure with the intent")
local markerCalls, oldItems = 0, Needs.LookupItems
Needs.LookupItems = function(self, ...) markerCalls = markerCalls + 1; return oldItems(self, ...) end
F.FlushTimers(); markerCalls = 0
for _ = 1, 5 do Actions:Bind(control, { owner = "Spec", GetIntent = function() return Intent("gesture") end }) end
local markerTimers = 0
for _, timer in ipairs(F.timers) do if timer.delay == 0 then markerTimers = markerTimers + 1 end end
Equal(markerTimers, 1, "many bindings schedule one membership batch")
F.FlushTimers(); Equal(markerCalls, 1, "one service call covers visible bindings")
Needs.LookupItems = oldItems
Actions:Unbind(control); Equal(control.yiboGoalMarkerH.shown, false, "unbinding hides the marker")
-- Completed needs clear the marker but stay countable.
local done = assert(Needs:Add(Intent("finish", "once", "C")))
Actions:Bind(control, { owner = "Spec", GetIntent = function() return Intent("finish") end })
Actions:RefreshMarkers(); Equal(control.yiboGoalMarkerH.shown, true, "active need marked")
complete = true; Invalidate(); Needs:Evaluate()
Equal(State(done.id), "completed", "evaluation completes the need")
Actions:RefreshMarkers()
Equal(control.yiboGoalMarkerH.shown, false, "completed need clears the marker")
Equal(Actions.bindings[control].itemStatus.completed, 1, "completed need remains countable")
complete = false

-- Settings modes (menu / middle / Ctrl+left), markers style, combat, migration.
local ctrlType, configurations = nil, 0
local settingsControl = CreateFrame("Button")
local settingsIntent = Intent("settings")
Actions:Bind(settingsControl, { owner = "Spec", GetIntent = function() return settingsIntent end,
    reservedButtons = { LeftButton = true }, ConfigureCtrlLeft = function(enabled)
        ctrlType = enabled and "" or nil; configurations = configurations + 1; return true
    end })
assert(Actions:SetOptions({ mode = "menu" }))
Equal(Actions:Matches("MiddleButton"), false, "button-only mode disables middle")
Actions:ShowMenu(settingsControl); Equal(settingsControl.yiboItemMenu.shown, true, "button-only mode shows the menu button")
assert(Actions:SetOptions({ mode = "middle" }))
Actions:ShowMenu(settingsControl); Equal(settingsControl.yiboItemMenu.shown, false, "middle mode hides the menu button")
Equal(Actions:Matches("MiddleButton"), true, "middle mode enables middle")
Equal(Actions:Matches("LeftButton"), false, "middle mode disables Ctrl-left")
assert(Actions:SetOptions({ mode = "ctrlLeft" }))
IsControlKeyDown = function() return true end
Equal(ctrlType, "", "source disables protected Ctrl-left fallback before dispatch")
Equal(Actions:Matches("MiddleButton"), false, "Ctrl-left mode disables middle")
Equal(Actions:Matches("LeftButton"), true, "Ctrl-left mode enables exact chord")
Equal(Actions:Handle(settingsControl, "LeftButton"), true, "explicit safe chord consumes original action")
Equal(Actions:GetGesture().ctrl, true, "public gesture reports selected chord")
Equal(F.HasRow(F.ADD), true, "Ctrl-left opens the item operations menu")
F.MenuClick(F.ADD)
Equal(Needs:Lookup(settingsIntent) ~= nil, true, "Ctrl-left menu adds need")
Equal(Actions:Handle(settingsControl, "LeftButton"), true, "second Ctrl-left handled")
Equal(Needs:Lookup(settingsIntent) ~= nil, true, "second Ctrl-left keeps the need (no toggle-cancel)")
Equal(F.HasRow(F.VIEW), true, "second Ctrl-left offers view")
Menu:Hide()
IsAltKeyDown = function() return true end
Equal(Actions:Matches("LeftButton"), false, "extra modifier preserves original behavior")
IsAltKeyDown = function() return false end
local unsafe = CreateFrame("Button")
Actions:Bind(unsafe, { owner = "Spec", GetIntent = function() return settingsIntent end, reservedButtons = { LeftButton = true } })
Equal(Actions:Handle(unsafe, "LeftButton"), false, "undeclared protected chord stays reserved")
assert(Actions:SetOptions({ mode = "middle" }))
Equal(ctrlType, nil, "other mode restores original Ctrl-left attributes")
Equal(configurations > 2, true, "live bindings reconfigure on mode change")
IsControlKeyDown = function() return false end
settingsControl.yiboGoalMarkerH.SetColorTexture = function(self, ...) self.color = { ... } end
Actions:SetMarker(settingsControl, { count = 1, active = 1, paused = 0, completed = 0 })
assert(Actions:SetOptions({ markerStyle = "dot" }))
Equal(settingsControl.yiboGoalMarkerH.width, 6, "dot uses compact round footprint")
Equal(settingsControl.yiboGoalMarkerV.height, 6, "dot shares round footprint")
Equal(settingsControl.yiboGoalMarkerH.color[2], Core.UITheme.Colors.accent[2], "dot uses teal")
Equal(settingsControl.yiboGoalMarkerH.shown, true, "style switch preserves membership")
assert(Actions:SetOptions({ markerStyle = "corner" }))
Equal(settingsControl.yiboGoalMarkerH.width, 8, "corner retains original shape")
Equal(settingsControl.yiboGoalMarkerH.color[1], Core.UITheme.Colors.goalAdded[1], "corner uses gold")
Actions:SetMarker(settingsControl, nil); Equal(settingsControl.yiboGoalMarkerH.shown, false, "removed membership hides either style")
InCombatLockdown = function() return true end
Equal(Actions:SetOptions({ mode = "ctrlLeft" }), nil, "combat rejects protected reconfiguration")
Equal(Actions:GetOptions().mode, "middle", "combat rejection preserves saved mode")
InCombatLockdown = function() return false end
Equal(Actions:SetOptions({ mode = "invalid" }), nil, "invalid mode rejected")
Equal(Actions:SetOptions({ markerStyle = "invalid" }), nil, "invalid marker style rejected")
local settings = Core.Database:GetDB().settings
local savedActions, savedGesture = settings.businessItemActions, settings.businessItemGesture
settings.businessItemActions = nil
settings.businessItemGesture = { button = "Button4", ctrl = false, alt = false, shift = false }
Equal(Actions:GetOptions().mode, "custom", "existing custom gesture is preserved during migration")
Equal(Actions:GetOptions().markerStyle, "corner", "migration retains gold corner default")
settings.businessItemActions, settings.businessItemGesture = savedActions, savedGesture

-- TaskHub missing: markers clear and the add path is safe.
Actions:Bind(control, { owner = "Spec", GetIntent = function() return Intent("exact", "recurring") end })
Actions:RefreshMarkers(); Equal(control.yiboGoalMarkerH.shown, true, "marker visible before TaskHub removal")
Core.Contracts:Unregister(Hub.NAME, Needs.ref)
Actions:RefreshMarkers(); Equal(control.yiboGoalMarkerH.shown, false, "missing TaskHub clears membership feedback")
Equal(Actions:Invoke(control), nil, "TaskHub missing safe")
F.Done("GoalsSpec")
