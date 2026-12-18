-- business-item-actions:5 unified item operations menu (UI/ItemActionsMenu.lua
-- + UI/BusinessItemActions.lua). Boots the real target manifests and drives
-- fake `action.demands` and `display.readings` providers through the real
-- Core.Contracts / Core.FloatingReadings. Covers: v1-v4 style bindings get a
-- menu with only actionCenter; both operations; only pin; none (click passes
-- through); the three gesture modes only open the menu; secure Ctrl-left
-- rules unchanged; Action Center add / configure / locate from the menu; no
-- toggle-cancel; pin submenu checks / add / remove / new frame / limits;
-- current-character scope choice; tooltip lines; invalid bindings.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/ItemActionsMenuSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local GUID = "Player-Menu-1"
local function Configure(env)
    env.TEST_GUID = GUID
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
local function Has(list, text)
    for _, value in ipairs(list) do if value == text then return true end end
    return false
end
local function Click(menu, text, level)
    local row = menu:FindRow(text, level)
    assert(row, "menu row missing: " .. tostring(text) .. " in {" .. table.concat(Texts(menu, level), "|") .. "}")
    if level == 1 and row.entry.kind == "submenu" then row.scripts.OnEnter(row) end
    row.scripts.OnClick(row)
    return row
end
local function Row(menu, text, level) return menu:FindRow(text, level) end

-- Action Center fixture: Add / Lookup / Locate / Configure / LookupItems.
local function Hub(core)
    local hub = { goals = {}, calls = {}, located = nil, configured = nil }
    local function Key(intent) return tostring(intent.objectID) .. "@" .. tostring(intent.scope and intent.scope.characterID) end
    hub.ref = core.Contracts:Register("FixtureHub", { kind = "service", name = "action.demands", providerID = "FixtureHub:demands",
        version = { major = 1, minor = 1 }, methods = {
            Add = function(request)
                hub.calls[#hub.calls + 1] = "Add"
                local intent = request.intent
                if intent.conditions and intent.conditions.missing then return { needsConfiguration = true } end
                local key = Key(intent)
                if hub.goals[key] then return { id = hub.goals[key].id, existing = true } end
                hub.goals[key] = { id = "g" .. key, revision = 1 }
                return { id = hub.goals[key].id }
            end,
            Lookup = function(request)
                hub.calls[#hub.calls + 1] = "Lookup"
                local goal = hub.goals[Key(request.intent)]
                return goal and { id = goal.id, revision = goal.revision } or nil
            end,
            Update = function() hub.calls[#hub.calls + 1] = "Update"; return { ok = true } end,
            Locate = function(request) hub.calls[#hub.calls + 1] = "Locate"; hub.located = request.id; return true end,
            Configure = function(request) hub.calls[#hub.calls + 1] = "Configure"; hub.configured = request.intent; return true end,
            LookupItems = function(request)
                local items = {}
                for i, intent in ipairs(request.intents) do
                    items[i] = hub.goals[Key(intent)] and { count = 1, active = 1, paused = 0, completed = 0 } or { count = 0, active = 0, paused = 0, completed = 0 }
                end
                return { items = items }
            end,
        } })
    return hub
end

local function Readings(core, providerID)
    return core.Contracts:Register("FixtureSource", { kind = "provider", name = "display.readings", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = {
            Read = function(request) local list = {}; for i = 1, #request.refs do list[i] = { status = "ok", kind = "count", value = i } end; return { readings = list } end,
            Describe = function(request) local list = {}; for i = 1, #request.refs do list[i] = { title = "Thing" } end; return { items = list } end,
            Search = function() return { rows = {} } end,
        } })
end

local function Count(list, value)
    local n = 0
    for _, item in ipairs(list) do if item == value then n = n + 1 end end
    return n
end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event, flush = Boot(target, nil, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:HasCapability("business-item-actions", 5), target .. ": business-item-actions:5")
    local actions, Menu, R = core.BusinessItemActions, core.ItemActionsMenu, core.FloatingReadings
    local T = function(key, ...) return core:Text(key, ...) end
    local ADD, VIEW, PIN, NEW = T("ITEM_ACTIONS.ADD_TO_ACTION_CENTER"), T("ITEM_ACTIONS.VIEW_IN_ACTION_CENTER"), T("ITEM_ACTIONS.PIN"), T("ITEM_ACTIONS.NEW_FRAME")
    core:RegisterAddon("FixtureSource", {})
    core:RegisterAddon("FixtureHub", {})
    local function Messages() return env.TEST_MESSAGES end
    local function LastMessage() return env.TEST_MESSAGES[#env.TEST_MESSAGES] or "" end
    local function NewControl() local control = env.CreateFrame("Button", nil, env.UIParent); control:Show(); return control end

    -- 0. Bind validation: GetIntent or payloads; neither is invalid.
    local bare = NewControl()
    Check(select(2, actions:Bind(bare, { owner = "FixtureSource" })) == "invalid-binding", target .. ": neither GetIntent nor payloads is invalid")
    Check(select(2, actions:Bind(bare, { owner = "FixtureSource", payloads = {} })) == "invalid-binding", target .. ": empty payloads is invalid")
    Check(select(2, actions:Bind(bare, { owner = "FixtureSource", payloads = { pin = 3 } })) == "invalid-binding", target .. ": non-function payload is invalid")
    Check(select(2, actions:Bind(bare, { owner = "FixtureSource", payloads = "x" })) == "invalid-binding", target .. ": non-table payloads is invalid")
    Check(actions:Bind(bare, { owner = "FixtureSource", payloads = { pin = function() return nil end } }) == true, target .. ": payloads alone is a valid binding")
    actions:Unbind(bare)

    local intent = { providerID = "FixtureSource:targets", targetType = "item", objectID = 1, scope = { mode = "character", characterID = GUID } }
    local control = NewControl()
    Check(actions:Bind(control, { owner = "FixtureSource", GetIntent = function() return intent end, label = "Iron Ore" }) == true, target .. ": v1-v4 style bind")
    actions:SetOptions({ mode = "middle" })

    -- 1. No operation available: the click passes through.
    Check(not actions:IsAvailable() and not actions:IsAvailable(control), target .. ": nothing available without providers")
    Check(actions:Handle(control, "MiddleButton") == false and not Menu:IsShown(), target .. ": no operation -> click passes through")
    Check(#actions:TooltipLines({ { kind = "text", text = "Item" } }, control) == 1, target .. ": no tooltip gesture line without operations")

    -- 2. v1-v4 binding: menu with only actionCenter.
    local hub = Hub(core)
    Check(actions:IsAvailable(control), target .. ": actionCenter available")
    Check(actions:Handle(control, "LeftButton") == false, target .. ": unrelated button passes through")
    Check(actions:Handle(control, "MiddleButton") == true and Menu:IsShown(), target .. ": middle opens the menu")
    local texts = Texts(Menu, 1)
    Check(texts[1] == T("ITEM_ACTIONS.TITLE", "ProbeCharacter", "Iron Ore"), target .. ": title row 角色 · 项目: " .. tostring(texts[1]))
    Check(Has(texts, ADD) and not Has(texts, PIN), target .. ": only actionCenter for a v1-v4 binding")
    Check(#hub.goals == 0 and next(hub.goals) == nil and Count(hub.calls, "Add") == 0, target .. ": opening the menu adds nothing")
    Check(Menu.frame.points[1] and Menu.frame.points[1][1] == "TOPLEFT", target .. ": menu anchored")

    -- 3. actionCenter add, then locate (no toggle-cancel anywhere).
    Click(Menu, ADD, 1)
    Check(not Menu:IsShown(), target .. ": menu closes after an action")
    Check(next(hub.goals) ~= nil and LastMessage():find(T("CORE.ADDED_TO_ACTION_CENTER"), 1, true), target .. ": menu add adds")
    actions:Handle(control, "MiddleButton")
    texts = Texts(Menu, 1)
    Check(Has(texts, VIEW) and not Has(texts, ADD), target .. ": already added -> view item")
    Check(Row(Menu, VIEW, 1).check:IsShown(), target .. ": added state uses native check texture")
    Check(Row(Menu, VIEW, 1).check.texture == Menu.CHECK_TEXTURE, target .. ": check is UI-CheckBox-Check")
    Click(Menu, VIEW, 1)
    Check(hub.located == "g1@" .. GUID, target .. ": view locates the target")
    local updates = Count(hub.calls, "Update")
    for _ = 1, 3 do actions:Handle(control, "MiddleButton") end
    Menu:Hide()
    Check(Count(hub.calls, "Update") == updates and next(hub.goals) ~= nil, target .. ": repeated gestures never remove (no toggle-cancel)")

    -- 4. actionCenter configure: missing parameters open Configure.
    local partial = { providerID = "FixtureSource:targets", targetType = "item", objectID = 2, scope = { mode = "account" }, conditions = { missing = true } }
    local configControl = NewControl()
    actions:Bind(configControl, { owner = "FixtureSource", GetIntent = function() return partial end })
    actions:Handle(configControl, "MiddleButton")
    Check(Menu:GetRows(1)[1].text == ADD, target .. ": no title row when nothing identifies the item")
    Click(Menu, ADD, 1)
    Check(hub.configured and hub.configured.objectID == 2, target .. ": missing parameters -> Configure")
    Check(actions.bindings[configControl].needsConfiguration == true, target .. ": binding marked as needing details")

    -- 5. Three gesture modes only open the menu.
    local added = Count(hub.calls, "Add")
    actions:SetOptions({ mode = "ctrlLeft" })
    env.TEST_KEYS.ctrl = true
    Check(actions:Handle(control, "LeftButton") == true and Menu:IsShown() and Count(hub.calls, "Add") == added, target .. ": Ctrl-left only opens the menu")
    env.TEST_KEYS.alt = true
    Check(actions:Handle(control, "LeftButton") == false, target .. ": extra modifier passes through")
    env.TEST_KEYS.alt, env.TEST_KEYS.ctrl = false, false
    Menu:Hide()
    actions:SetOptions({ mode = "menu" })
    Check(not actions:Matches("MiddleButton") and actions:Handle(control, "MiddleButton") == false, target .. ": hover-button mode has no gesture")
    env.TEST_FOCUS = control
    actions:RefreshHover(); actions:ShowMenu(control)
    Check(control.yiboItemMenu.shown and control.yiboItemMenu.label.text == "...", target .. ": hover button shows ASCII ...")
    control.yiboItemMenu.scripts.OnClick()
    Check(Menu:IsShown() and Count(hub.calls, "Add") == added, target .. ": hover button only opens the menu")
    Menu:Hide()
    actions:SetOptions({ mode = "middle" })
    actions:ShowMenu(control)
    Check(not control.yiboItemMenu.shown, target .. ": hover button hidden in middle mode")
    env.TEST_SHIFT = nil
    env.TEST_KEYS.shift = true
    Check(actions:Handle(control, "LeftButton") == false and actions:Handle(control, "MiddleButton") == false, target .. ": Shift+click is never an item gesture")
    env.TEST_KEYS.shift = false

    -- 6. Secure Ctrl-left rules unchanged.
    local secure, configured = NewControl(), {}
    actions:Bind(secure, { owner = "FixtureSource", GetIntent = function() return intent end, reservedButtons = { LeftButton = true },
        ConfigureCtrlLeft = function(enabled) configured[#configured + 1] = enabled; return true end })
    local unsafe = NewControl()
    actions:Bind(unsafe, { owner = "FixtureSource", GetIntent = function() return intent end, reservedButtons = { LeftButton = true } })
    local safe = NewControl()
    actions:Bind(safe, { owner = "FixtureSource", GetIntent = function() return intent end, reservedButtons = { LeftButton = true }, ctrlLeftSafe = true })
    actions:SetOptions({ mode = "ctrlLeft" })
    Check(configured[#configured] == true, target .. ": ConfigureCtrlLeft(true) on entering ctrlLeft mode")
    env.TEST_KEYS.ctrl = true
    Check(actions:Handle(secure, "LeftButton") == true and Menu:IsShown(), target .. ": secure control with ConfigureCtrlLeft opens the menu")
    Menu:Hide()
    Check(actions:Handle(safe, "LeftButton") == true, target .. ": ctrlLeftSafe control opens the menu")
    Menu:Hide()
    Check(actions:Handle(unsafe, "LeftButton") == false and not Menu:IsShown(), target .. ": undeclared reserved Ctrl-left stays with the source")
    Check(LastMessage():find(T("CORE.THIS_ADD_GESTURE_CONFLICTS_WITH_THE_ITEM"), 1, true), target .. ": conflict message")
    env.TEST_KEYS.ctrl = false
    actions:SetOptions({ mode = "middle" })
    Check(configured[#configured] == false, target .. ": ConfigureCtrlLeft(false) on leaving ctrlLeft mode")
    actions:Unbind(secure); actions:Unbind(unsafe); actions:Unbind(safe)

    -- 7. Both operations; pin submenu, current-character scope choice.
    local readingsRef = Readings(core, "FixtureSource:readings")
    local pinRef = { providerID = "FixtureSource:readings", itemType = "thing", objectID = 7, scope = { kind = "character", characterID = GUID } }
    actions:Bind(control, { owner = "FixtureSource", GetIntent = function() return intent end, label = "Iron Ore",
        payloads = { pin = function() return pinRef end } })
    local f1 = assert(R:CreateFrame("Daily"))
    local f2 = assert(R:CreateFrame("Gear"))
    actions:Handle(control, "MiddleButton")
    texts = Texts(Menu, 1)
    Check(Has(texts, VIEW) and Has(texts, PIN), target .. ": both operations listed")
    local viewIndex, pinIndex
    for i, text in ipairs(texts) do if text == VIEW then viewIndex = i elseif text == PIN then pinIndex = i end end
    Check(viewIndex < pinIndex and texts[pinIndex - 1] == "--", target .. ": actionCenter before pin, separated")
    Check(Row(Menu, PIN, 1).arrow:IsShown() and Row(Menu, PIN, 1).arrow.text == ">", target .. ": submenu arrow is ASCII >")
    Row(Menu, PIN, 1).scripts.OnEnter(Row(Menu, PIN, 1))
    local sub = Texts(Menu, 2)
    local specified, follow = T("ITEM_ACTIONS.PIN_SPECIFIED", "ProbeCharacter"), T("ITEM_ACTIONS.PIN_FOLLOW_CURRENT")
    Check(sub[1] == specified and sub[2] == follow and sub[3] == "--", target .. ": current character -> scope choice on top: " .. table.concat(sub, "|"))
    Check(Row(Menu, specified, 2).check:IsShown() and not Row(Menu, follow, 2).check:IsShown(), target .. ": specified is the default")
    Check(Has(sub, "Daily") and Has(sub, "Gear") and sub[#sub] == NEW and sub[#sub - 1] == "--", target .. ": frames, separator, new frame")
    Check(not Row(Menu, "Daily", 2).check:IsShown(), target .. ": unpinned frame unchecked")
    -- add (specified)
    Click(Menu, "Daily", 2)
    Check(Menu:IsShown() and #R:FindRef(pinRef) == 1 and R:FindRef(pinRef)[1] == f1, target .. ": click pins into the frame, menu stays open")
    Check(Row(Menu, "Daily", 2) and Row(Menu, "Daily", 2).check:IsShown(), target .. ": pinned frame now checked")
    -- remove
    Click(Menu, "Daily", 2)
    Check(#R:FindRef(pinRef) == 0 and not Row(Menu, "Daily", 2).check:IsShown(), target .. ": second click removes")
    -- follow current character
    Click(Menu, follow, 2)
    Check(Row(Menu, follow, 2).check:IsShown() and not Row(Menu, specified, 2).check:IsShown(), target .. ": scope radio switches")
    Click(Menu, "Gear", 2)
    local currentRef = { providerID = pinRef.providerID, itemType = "thing", objectID = 7, scope = { kind = "current" } }
    Check(#R:FindRef(currentRef) == 1 and #R:FindRef(pinRef) == 0, target .. ": follow-current pins a current-scope ref")
    Check(Row(Menu, "Gear", 2).check:IsShown(), target .. ": current-scope pin counts as pinned for this character")
    Click(Menu, "Gear", 2)
    Check(#R:FindRef(currentRef) == 0, target .. ": current-scope pin removed by toggling")
    Click(Menu, specified, 2)
    Click(Menu, "Gear", 2)
    Menu:Hide()

    -- 8. Tooltip lines: gesture line and pinned line.
    local lines = actions:TooltipLines({ { kind = "text", text = "Item" } }, control)
    Check(#lines == 3 and lines[2].text == T("ITEM_ACTIONS.TOOLTIP_GESTURE", T("CORE.MIDDLE_CLICK")), target .. ": gesture line 中键：项目操作")
    Check(lines[3].text == T("ITEM_ACTIONS.TOOLTIP_PINNED", "Gear"), target .. ": pinned line lists frame names: " .. tostring(lines[3].text))
    local again = actions:TooltipLines(lines, control)
    Check(#again == 3, target .. ": repeated TooltipLines does not stack lines")
    R:AddItem(f1, pinRef)
    lines = actions:TooltipLines({ { kind = "text", text = "Item" } }, control)
    Check(lines[3].text == T("ITEM_ACTIONS.TOOLTIP_PINNED", "Daily" .. T("FLOATING.NAME_SEPARATOR") .. "Gear"), target .. ": all pinned frames listed in order")
    actions:SetOptions({ mode = "ctrlLeft" })
    Check(actions:TooltipLines({}, control)[1].text == T("ITEM_ACTIONS.TOOLTIP_GESTURE", T("CORE.CTRL_CLICK")), target .. ": Ctrl+左键：项目操作")
    actions:SetOptions({ mode = "menu" })
    Check(actions:TooltipLines({}, control)[1].text == T("ITEM_ACTIONS.TOOLTIP_MENU"), target .. ": menu mode tooltip text")
    actions:SetOptions({ mode = "middle" })
    local compactControl = NewControl()
    actions:Bind(compactControl, { owner = "FixtureSource", GetIntent = function() return intent end, compactTooltip = true })
    local compact = actions:TooltipLines({ { kind = "text", text = "Item" } }, compactControl)
    Check(#compact == 3 and compact[2].kind == "spacer" and compact[3].color == core.UITheme.Colors.muted, target .. ": compact tooltip keeps spacer and muted line")
    actions:Unbind(compactControl)
    R:RemoveItem(f1, 1); R:RemoveItem(f2, 1)
    Check(#actions:TooltipLines({}, control) == 1, target .. ": no pinned line once unpinned")

    -- 9. New frame: default name, item added, limits reported.
    actions:Handle(control, "MiddleButton")
    Row(Menu, PIN, 1).scripts.OnEnter(Row(Menu, PIN, 1))
    Click(Menu, NEW, 2)
    Check(not Menu:IsShown(), target .. ": new frame closes the menu")
    local order = R:GetFrameOrder()
    local newID = order[#order]
    local display = core.Database:GetDB().settings.floatingDisplay
    Check(display.frames[newID].name == T("ITEM_ACTIONS.NEW_FRAME_NAME", 3), target .. ": localized default name 新悬浮框 N: " .. tostring(display.frames[newID].name))
    Check(#R:FindRef(pinRef) == 1 and R:FindRef(pinRef)[1] == newID, target .. ": new frame holds the item")
    Check(LastMessage():find(display.frames[newID].name, 1, true), target .. ": short confirmation")
    -- frame limit
    while #R:GetFrameOrder() < R.LIMITS.frames do assert(R:CreateFrame()) end
    local frames = #R:GetFrameOrder()
    actions:Handle(control, "MiddleButton")
    Row(Menu, PIN, 1).scripts.OnEnter(Row(Menu, PIN, 1))
    Click(Menu, NEW, 2)
    Check(#R:GetFrameOrder() == frames and LastMessage():find(T("ITEM_ACTIONS.PIN_FRAME_LIMIT", R.LIMITS.frames), 1, true), target .. ": frame limit message: " .. LastMessage())
    -- per-frame item limit
    for i = 1, R.LIMITS.itemsPerFrame do
        R:AddItem(f2, { providerID = pinRef.providerID, itemType = "thing", objectID = 100 + i, scope = { kind = "account", key = "account" } })
    end
    actions:Handle(control, "MiddleButton")
    Row(Menu, PIN, 1).scripts.OnEnter(Row(Menu, PIN, 1))
    Click(Menu, "Gear", 2)
    Check(LastMessage():find(T("ITEM_ACTIONS.PIN_ITEM_LIMIT", R.LIMITS.itemsPerFrame), 1, true) and #R:FindRef(pinRef) == 1, target .. ": item limit message")
    -- total limit
    local filled = 0
    for _, id in ipairs(R:GetFrameOrder()) do
        if id ~= f1 then
            for i = 1, R.LIMITS.itemsPerFrame do
                if R:AddItem(id, { providerID = pinRef.providerID, itemType = "thing", objectID = 1000 + filled, scope = { kind = "account", key = "account" } }) then filled = filled + 1 end
            end
        end
    end
    Click(Menu, "Daily", 2)
    Check(LastMessage():find(T("ITEM_ACTIONS.PIN_TOTAL_LIMIT", R.LIMITS.items), 1, true), target .. ": total limit message: " .. LastMessage())
    Menu:Hide()

    -- 10. Only pin: Action Center gone; pin still opens the menu.
    core.Contracts:Unregister("FixtureHub", hub.ref); flush()
    Check(actions:Handle(control, "MiddleButton") == true, target .. ": pin alone keeps the gesture")
    texts = Texts(Menu, 1)
    Check(Has(texts, PIN) and not Has(texts, ADD) and not Has(texts, VIEW), target .. ": only pin listed")
    Menu:Hide()
    Check(actions:Handle(configControl, "MiddleButton") == false, target .. ": intent-only binding passes through without Action Center")

    -- 11. Not the current character: no scope choice; unknown provider: no pin.
    local other = { providerID = "FixtureSource:readings", itemType = "thing", objectID = 9, scope = { kind = "character", characterID = "Player-Other" } }
    local otherControl = NewControl()
    actions:Bind(otherControl, { owner = "FixtureSource", payloads = { pin = function() return other end } })
    actions:Handle(otherControl, "MiddleButton")
    Row(Menu, PIN, 1).scripts.OnEnter(Row(Menu, PIN, 1))
    Check(not Has(Texts(Menu, 2), follow) and Texts(Menu, 2)[1] == "Daily", target .. ": other character -> no scope choice")
    Menu:Hide()
    local foreign = NewControl()
    actions:Bind(foreign, { owner = "FixtureSource", payloads = { pin = function() return { providerID = "Nobody:readings", itemType = "thing", objectID = 1, scope = { kind = "current" } } end } })
    Check(actions:Handle(foreign, "MiddleButton") == false, target .. ": pin needs a registered provider for that providerID")
    local invalid = NewControl()
    actions:Bind(invalid, { owner = "FixtureSource", payloads = { pin = function() return { providerID = "bad" } end } })
    Check(actions:Handle(invalid, "MiddleButton") == false, target .. ": invalid PinRef -> pin unavailable")

    -- 12. Provider unregisters while the menu is open: menu closes.
    actions:Handle(control, "MiddleButton")
    Check(Menu:IsShown(), target .. ": menu open before unregister")
    core.Contracts:Unregister("FixtureSource", readingsRef); flush()
    Check(not Menu:IsShown() and actions:Handle(control, "MiddleButton") == false, target .. ": no operations left -> menu closed, click passes through")
    actions:Unbind(control)
    Check(#Messages() > 0, target .. ": feedback printed")
end

print("PASS item actions menu: " .. checks .. " checks")
