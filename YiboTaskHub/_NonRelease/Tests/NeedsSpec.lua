-- NeedsSpec: Common/Needs.lua through the real Core item operations menu
-- (UI/ItemActionsMenu.lua + UI/BusinessItemActions.lua, "加入行动中心").
-- Covers Add / Configure / Locate / Lookup / LookupItems / Update with
-- revision, normalized-intent dedupe, pause/resume/remove, evaluation via
-- action.targets (cached, invalidated, missing source), once-needs completing,
-- character-ID rename, and notes CRUD.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/NeedsSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("NeedsSpec")
local Check = C.Check

local GUID = "Player-Hub-1"
local function Configure(env)
    env.GetMouseFocus = function() return env.TEST_FOCUS end
    env.GetMouseFoci = function() return { env.TEST_FOCUS } end
    env.TEST_KEYS = { ctrl = false, alt = false, shift = false }
    env.IsControlKeyDown = function() return env.TEST_KEYS.ctrl end
    env.IsAltKeyDown = function() return env.TEST_KEYS.alt end
    env.IsShiftKeyDown = function() return env.TEST_KEYS.shift end
end
local function Texts(menu, level)
    local list = {}
    for _, row in ipairs(menu:GetRows(level)) do list[#list + 1] = row.entry.kind == "separator" and "--" or row.text end
    return list
end
local function Has(list, text) for _, v in ipairs(list) do if v == text then return true end end; return false end
local function Click(menu, text, level)
    local row = menu:FindRow(text, level)
    assert(row, "menu row missing: " .. tostring(text) .. " in {" .. table.concat(Texts(menu, level), "|") .. "}")
    row.scripts.OnClick(row)
end
local function Last(env) return env.TEST_MESSAGES[#env.TEST_MESSAGES] or "" end

for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target, { guid = GUID, configure = Configure })
    local env, core, addon = hub.env, hub.core, hub.addon
    local Needs = addon.Needs
    local actions, Menu = core.BusinessItemActions, core.ItemActionsMenu
    local T = function(key, ...) return core:Text(key, ...) end
    local ADD, VIEW = T("ITEM_ACTIONS.ADD_TO_ACTION_CENTER"), T("ITEM_ACTIONS.VIEW_IN_ACTION_CENTER")
    local L = function(key, ...) return addon:T(key, ...) end
    H.Owner(core, "FixtureSource")
    actions:SetOptions({ mode = "middle" })
    local function Control() local c = env.CreateFrame("Button", nil, env.UIParent); c:Show(); return c end

    -- Source missing: Add reports the source is not ready.
    local early = Needs:Add({ providerID = "FixtureSource:items", objectID = 1, scope = { mode = "character", characterID = GUID } })
    Check(early == nil, target .. ": add without source fails")
    Check(select(2, Needs:Add({ providerID = "FixtureSource:items", objectID = 1 })) == L("NEEDS.SOURCE_NOT_READY"), target .. ": localized not-ready")

    local source = H.Targets(hub, "FixtureSource", "FixtureSource:items")
    local intent = { providerID = "FixtureSource:items", objectID = 2589, scope = { mode = "character", characterID = GUID }, conditions = { count = 20 } }
    local control = Control()
    Check(actions:Bind(control, { owner = "FixtureSource", GetIntent = function() return intent end, label = "Linen" }) == true, target .. ": bind")
    Check(actions:IsAvailable(control), target .. ": action center operation available through TaskHub")

    -- Menu add.
    Check(actions:Handle(control, "MiddleButton") == true and Menu:IsShown(), target .. ": gesture opens menu")
    Check(Has(Texts(Menu, 1), ADD), target .. ": menu offers add")
    Click(Menu, ADD, 1)
    local list = Needs:List()
    Check(#list == 1 and list[1].state == "active" and list[1].title == "Item 2589", target .. ": menu add created one need")
    Check(list[1].intent.conditions.count == 20 and list[1].identity == "FixtureSource:items:2589:" .. GUID, target .. ": normalized intent and identity stored")
    Check(Last(env):find("Item 2589", 1, true), target .. ": Core reports the add with the item name")
    local saved = env[hub.sv].needs
    Check(saved.byID[list[1].id] and saved.revision == 1, target .. ": persisted in the target store")

    -- Menu after add: view (Lookup) -> Locate.
    actions:Handle(control, "MiddleButton")
    Check(Has(Texts(Menu, 1), VIEW) and not Has(Texts(Menu, 1), ADD), target .. ": existing need shows view")
    Click(Menu, VIEW, 1)
    Check(addon.HubPanel:IsShown() and addon.HubPanel.tab == "needs" and addon.HubPanel.focusNeed == list[1].id, target .. ": locate opens the hub panel on the need")
    addon.HubPanel:Close()
    local panelHooks = { ConfigureNeed = addon.Hooks.ConfigureNeed, LocateNeed = addon.Hooks.LocateNeed }
    addon.Hooks.ConfigureNeed, addon.Hooks.LocateNeed = nil, nil
    actions:Handle(control, "MiddleButton"); Click(Menu, VIEW, 1)
    Check(Last(env):find("Item 2589", 1, true), target .. ": locate prints the need without a panel")
    local located
    addon.Hooks.LocateNeed = function(id) located = id; return true end
    actions:Handle(control, "MiddleButton"); Click(Menu, VIEW, 1)
    Check(located == list[1].id, target .. ": locate uses the hub hook when present")
    addon.Hooks.LocateNeed = nil

    -- Dedupe on normalized identity: a differently spelled intent is the same need.
    local variant = { providerID = "FixtureSource:items", objectID = 2589, scope = { mode = "character", characterID = GUID }, conditions = { count = "5" }, title = "x" }
    local again = Needs:Add(variant)
    Check(again.existing == true and again.id == list[1].id and #Needs:List() == 1, target .. ": normalized duplicate returns existing")
    local direct = actions:Invoke(control)
    Check(direct.existing and #Needs:List() == 1, target .. ": Invoke on existing does not duplicate")
    Check(Needs:Lookup(variant).id == list[1].id, target .. ": Lookup matches normalized identity")

    -- Identity fallback when the source returns none.
    local plain = H.Targets(hub, "FixtureSource", "FixtureSource:plain", { noIdentity = true })
    local p1 = Needs:Add({ providerID = "FixtureSource:plain", objectID = 7, scope = { mode = "character", characterID = GUID }, title = "a" })
    local p2 = Needs:Add({ providerID = "FixtureSource:plain", objectID = 7, scope = { mode = "character", characterID = GUID }, title = "b" })
    Check(p1.id and p2.existing and p2.id == p1.id, target .. ": normalized-intent fallback identity dedupes")
    Needs:Remove(p1.id); plain.unregister()

    -- Configure: missing parameters.
    local partial = { providerID = "FixtureSource:items", objectID = 3, scope = { mode = "character", characterID = GUID }, conditions = { missing = true } }
    local configControl = Control()
    actions:Bind(configControl, { owner = "FixtureSource", GetIntent = function() return partial end })
    local before = #env.TEST_MESSAGES
    actions:Handle(configControl, "MiddleButton"); Click(Menu, ADD, 1)
    Check(#Needs:List() == 1 and actions.bindings[configControl].needsConfiguration == true, target .. ": needsConfiguration adds nothing")
    local configured = false
    for i = before + 1, #env.TEST_MESSAGES do if env.TEST_MESSAGES[i]:find(L("NEEDS.CONFIGURE_UNAVAILABLE"), 1, true) then configured = true end end
    Check(configured and Needs.pendingConfiguration and Needs.pendingConfiguration.objectID == 3, target .. ": Configure keeps the intent and explains")
    local hooked
    addon.Hooks.ConfigureNeed = function(value) hooked = value; return true end
    actions:Invoke(configControl)
    Check(hooked and hooked.objectID == 3, target .. ": Configure forwards to the panel hook")
    addon.Hooks.ConfigureNeed, addon.Hooks.LocateNeed = panelHooks.ConfigureNeed, panelHooks.LocateNeed
    actions:Invoke(configControl)
    Check(addon.HubPanel:IsShown() and addon.HubPanel.tab == "needs" and addon.HubPanel.pending and addon.HubPanel.pending.intent.objectID == 3,
        target .. ": Configure opens the hub panel with the pending intent")
    addon.HubPanel.pending = nil; addon.HubPanel:Close()

    -- One-click add: a source that lists every missing field with a default
    -- is completed by the defaults, so the menu add needs no form.
    local defaultsCalls = 0
    local defaults = assert(core.Contracts:Register("FixtureSource", { kind = "provider", name = "action.targets", providerID = "FixtureSource:defaults",
        version = { major = 1, minor = 1 }, methods = {
            GetEntry = function() return { title = "Defaults", pageID = "x" } end,
            Normalize = function(request)
                defaultsCalls = defaultsCalls + 1
                local i, c = request.intent, request.intent.conditions or {}
                local fields = { { id = "level", kind = "select", default = 7, options = { { value = 7, label = "Seven" }, { value = 8, label = "Eight" } } },
                    { id = "mode", kind = "select", default = "once", options = { { value = "once", label = "Once" } } } }
                if i.objectID == 99 then fields[3] = { id = "pick", kind = "select", options = { { value = 1, label = "One" } } } end
                if not c.level or not c.mode or (i.objectID == 99 and not c.pick) then return { needsConfiguration = true, fields = fields } end
                return { intent = { providerID = "FixtureSource:defaults", objectID = i.objectID, scope = { mode = "character", characterID = i.scope.characterID },
                    conditions = { level = c.level, mode = c.mode, pick = c.pick }, repeatPolicy = "once" },
                    identity = "defaults:" .. i.objectID, title = "Rep " .. i.objectID .. " L" .. c.level }
            end,
            Evaluate = function() return { evaluations = {} } end } }))
    local defaultIntent = { providerID = "FixtureSource:defaults", objectID = 5, scope = { mode = "character", characterID = GUID }, conditions = {} }
    local defaultControl = Control()
    local frameMethods = getmetatable(defaultControl).__index
    frameMethods.IsMouseOver = frameMethods.IsMouseOver or function() return false end
    actions:Bind(defaultControl, { owner = "FixtureSource", GetIntent = function() return defaultIntent end })
    addon.Hooks.ConfigureNeed = function() error("one-click add must not open the form") end
    actions:Handle(defaultControl, "MiddleButton"); Click(Menu, ADD, 1)
    local instant = Needs:Lookup(defaultIntent)
    Check(instant and Needs:Get(instant.id).intent.conditions.level == 7 and Needs:Get(instant.id).intent.conditions.mode == "once",
        target .. ": menu add completes with source defaults, no form")
    Check(not actions.bindings[defaultControl].needsConfiguration and addon.HubPanel.pending == nil, target .. ": no configure, no pending form")
    local direct = Needs:Add({ providerID = "FixtureSource:defaults", objectID = 6, scope = { mode = "character", characterID = GUID }, conditions = {} })
    Check(direct.id and direct.title == "Rep 6 L7" and direct.message == L("NEEDS.ADDED", "Rep 6 L7"), target .. ": Add reports the titled confirmation")
    Check(Needs:Add({ providerID = "FixtureSource:defaults", objectID = 99, scope = { mode = "character", characterID = GUID }, conditions = {} }).needsConfiguration == true,
        target .. ": a field without default still asks")
    Check(Needs:Add({ providerID = "FixtureSource:defaults", objectID = 7, scope = { mode = "character" }, conditions = {} }).needsConfiguration == true,
        target .. ": defaults never invent a character")
    Check(Needs.ApplyDefaults({ conditions = { level = 8 }, scope = { characterID = GUID } }, { fields = { { id = "level", default = 7 } } }) == nil,
        target .. ": defaults never overwrite a provided value")
    actions:Unbind(defaultControl)
    addon.Hooks.ConfigureNeed = panelHooks.ConfigureNeed
    for _, need in ipairs(Needs:List({ providerID = "FixtureSource:defaults" })) do Needs:Remove(need.id) end
    core.Contracts:Unregister("FixtureSource", defaults)

    -- LookupItems: markers (broader than identity).
    local items = Needs:LookupItems({ { providerID = "FixtureSource:items", objectID = 2589 },
        { providerID = "FixtureSource:items", objectID = 2589, scope = { characterID = "Other" } },
        { providerID = "FixtureSource:items", objectID = 9 } })
    Check(items.items[1].count == 1 and items.items[1].active == 1 and items.items[2].count == 0 and items.items[3].count == 0,
        target .. ": LookupItems counts by object and character")
    actions:RefreshMarkers()
    Check(control.yiboGoalMarkerH and control.yiboGoalMarkerH:IsShown(), target .. ": real Core marker shown for the added item")

    -- Update with revision.
    local need = Needs:Get(list[1].id)
    Check(select(2, Needs:Update(need.id, need.revision + 5, { state = "paused" })) == L("NEEDS.STALE"), target .. ": stale revision refused")
    local ref = core.Contracts:Resolve("action.demands", { major = 1 })
    local updated = core.Contracts:Call("FixtureSource", ref, "Update", { id = need.id, revision = need.revision, patch = { state = "paused" } })
    Check(updated and updated.revision == need.revision + 1 and Needs:Get(need.id).state == "paused", target .. ": Update over the contract pauses")
    Check(Needs:LookupItems({ { providerID = "FixtureSource:items", objectID = 2589 } }).items[1].paused == 1, target .. ": paused counted")
    Check(Needs:Resume(need.id) and Needs:Get(need.id).state == "active", target .. ": resume")
    Check(Needs:Pause(need.id) and Needs:Get(need.id).state == "paused", target .. ": pause helper")
    Needs:Resume(need.id)
    local re = Needs:Get(need.id)
    local changed = Needs:Update(re.id, re.revision, { intent = { providerID = "FixtureSource:items", objectID = 2589,
        scope = { mode = "character", characterID = GUID }, conditions = { count = 40 } } })
    Check(changed and Needs:Get(re.id).intent.conditions.count == 40, target .. ": intent edit re-normalizes")
    local other = Needs:Add({ providerID = "FixtureSource:items", objectID = 777, scope = { mode = "character", characterID = GUID } })
    local o = Needs:Get(other.id)
    Check(select(2, Needs:Update(o.id, o.revision, { intent = intent })) == L("NEEDS.DUPLICATE"), target .. ": edit into a duplicate refused")
    Check(select(2, Needs:Update(o.id, o.revision, { state = "bogus" })) == "invalid-state", target .. ": invalid state refused")

    -- Evaluation via action.targets: grouped, cached, invalidated.
    local calls = Needs:Evaluate()
    Check(calls == 1 and source.evaluates == 1, target .. ": one Evaluate per source")
    Check(Needs:GetEvaluation(re.id).task.state == "active", target .. ": evaluation stored in memory")
    Check(env[hub.sv].needs.byID[re.id].evaluation == nil, target .. ": evaluation not persisted")
    Check(Needs:Evaluate() == 0 and source.evaluates == 1, target .. ": unchanged needs use the cache")
    Needs:Pause(o.id)
    Check(Needs:Evaluate() == 1 and source.evaluates == 2, target .. ": need change re-evaluates the source")
    core.Contracts:NotifyChanged("FixtureSource", source.ref, {})
    Check(Needs:Evaluate() == 1, target .. ": source change re-evaluates")
    -- once-need completes.
    source.completed[2589] = true
    core.Contracts:NotifyChanged("FixtureSource", source.ref, {})
    Needs:Evaluate()
    Check(Needs:Get(re.id).state == "completed", target .. ": once need completes from known evidence")
    source.restarts = {}
    Check(select(2, Needs:Resume(re.id)) == nil and Needs:Get(re.id).state == "active", target .. ": resume reopens explicitly")
    Check(#source.restarts == 1 and source.restarts[1] == true, target .. ": reopen re-normalizes with restart = true (new baseline)")
    local c = Needs:Get(re.id)
    Needs:Evaluate()
    local completed = Needs:Get(re.id)
    Check(completed.state == "completed", target .. ": completes again")
    Check(select(2, Needs:Update(completed.id, completed.revision, { state = "active" })) == L("NEEDS.REOPEN_CONFIRM"), target .. ": reopen needs confirmation")
    source.completed[2589] = nil
    -- Pause -> resume is not a re-run: no restart.
    local paused = Needs:Add({ providerID = "FixtureSource:items", objectID = 31, scope = { mode = "character", characterID = GUID } })
    Needs:Pause(paused.id); source.restarts = {}
    Needs:Resume(paused.id)
    Check(Needs:Get(paused.id).state == "active" and #source.restarts == 0, target .. ": resume of a paused need keeps the baseline")
    Needs:Remove(paused.id)
    -- Missing source: a completed need cannot be reopened (no new baseline).
    source.unregister()
    Check(select(2, Needs:Resume(re.id)) == L("NEEDS.SOURCE_NOT_READY") and Needs:Get(re.id).state == "completed",
        target .. ": reopen without the source is refused")
    source = H.Targets(hub, "FixtureSource", "FixtureSource:items")
    Needs:Resume(re.id)
    source.unregister()
    Check(Needs:Evaluate() == 0 and Needs:GetEvaluation(re.id).unavailable == true and Needs:Get(re.id), target .. ": missing source keeps need, unavailable")
    Check(select(2, Needs:Add({ providerID = "FixtureSource:items", objectID = 5, scope = { mode = "character", characterID = GUID } })) == L("NEEDS.SOURCE_NOT_READY"),
        target .. ": add without source refused")
    source = H.Targets(hub, "FixtureSource", "FixtureSource:items")
    Check(Needs:Evaluate() == 1 and source.evaluates == 1 and not Needs:GetEvaluation(re.id).unavailable, target .. ": late source evaluates")

    -- Change notification to Core's markers and subscribers.
    local heard = {}
    local token = Needs:Subscribe(function(reason) heard[#heard + 1] = reason end)
    local notified = 0
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", "spec", function(_, d) if d.name == "action.demands" then notified = notified + 1 end end)

    -- Remove.
    local cur = Needs:Get(re.id)
    Check(Needs:Update(cur.id, cur.revision, { state = "removed" }).removed and Needs:Get(cur.id) == nil, target .. ": remove deletes")
    Check(heard[#heard] == "need-removed" and notified == 1, target .. ": removal notifies subscribers and Core")
    Check(Needs:Lookup(intent) == nil, target .. ": removed need no longer found")
    Check(Needs:Remove("need:missing") == nil, target .. ": removing unknown fails")
    Needs:Unsubscribe(token)

    -- Character ID change rewrites scopes.
    local moved = Needs:Add({ providerID = "FixtureSource:items", objectID = 42, scope = { mode = "character", characterID = "Old-1" } })
    core.Events:Fire("CHARACTER_ID_CHANGED", "Old-1", "New-1")
    Check(Needs:Get(moved.id).intent.scope.characterID == "New-1", target .. ": character ID change follows")

    -- Notes.
    Check(select(2, Needs:AddNote("   ")) == L("NOTES.EMPTY"), target .. ": empty note refused")
    Check(select(2, Needs:AddNote("buy bread", "Nobody")) == L("NOTES.CHARACTER_NOT_FOUND"), target .. ": unknown character refused")
    local n1 = Needs:AddNote("  buy bread  ")
    local n2 = Needs:AddNote("train riding", GUID)
    Check(n1 and n2 and Needs:GetNote(n1.id).text == "buy bread" and Needs:GetNote(n2.id).characterID == GUID, target .. ": notes created, trimmed")
    Check(#Needs:ListNotes() == 2 and #Needs:ListNotes({ characterID = GUID }) == 1, target .. ": notes listed by character")
    local mixed = Needs:AddNote("备忘abc 123")
    Check(mixed and Needs:GetNote(mixed.id).text == "备忘abc 123", target .. ": note text accepts Chinese, letters and digits")
    Needs:RemoveNote(mixed.id)
    Check(Needs:SetNoteDone(n1.id, true) and Needs:GetNote(n1.id).done == true and Needs:GetNote(n1.id).doneAt, target .. ": manual done")
    Check(#Needs:ListNotes({ includeDone = false }) == 1, target .. ": open notes filter")
    Check(Needs:UpdateNote(n2.id, { text = "train flying", characterID = false }) and Needs:GetNote(n2.id).characterID == nil
        and Needs:GetNote(n2.id).text == "train flying", target .. ": note edit and clear character")
    Check(Needs:RemoveNote(n1.id) and Needs:GetNote(n1.id) == nil and Needs:RemoveNote(n1.id) == nil, target .. ": note delete")
    Check(env[hub.sv].notes.byID[n2.id].text == "train flying", target .. ": notes persisted in the target store")
    local evaluatesBefore = source.evaluates
    Needs:Evaluate()
    Check(source.evaluates - evaluatesBefore <= 1, target .. ": notes never reach a source")
    for _, item in ipairs(Needs:List()) do Check(not item.id:find("^note:"), target .. ": notes are not needs") end

    -- Query over the contract.
    local query = core.Contracts:Call("FixtureSource", ref, "Query", {})
    Check(query and type(query.needs) == "table" and query.revision == env[hub.sv].needs.revision, target .. ": Query returns needs and revision")
    local copy = query.needs[1]; copy.title = "mutated"
    Check(Needs:Get(copy.id).title ~= "mutated", target .. ": contract results are copies")
end

C.Done()
