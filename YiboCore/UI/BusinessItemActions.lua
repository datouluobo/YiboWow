local Core = _G.YiboCore
local Actions = { bindings = setmetatable({}, { __mode = "k" }), hoverBindingCount = 0 }
Core.BusinessItemActions = Actions
-- `business-item-actions:5`: one binding per control, one gesture, one item
-- operations menu (UI/ItemActionsMenu.lua). The gesture and the hover `...`
-- button open the menu; the menu lists every operation available for this
-- item (Action Center, pin to a floating frame). Availability is decided per
-- operation: with no operation available the gesture is not consumed and the
-- source control keeps its normal click (`addon-availability:1`). Bindings
-- are kept, so a late provider lights everything up without rebinding. The
-- added-target markers remain an Action Center feature (LookupItems).
local Menu = Core.ItemActionsMenu
-- Any operation globally ready (control-independent).
local function Available() return Menu:AnyReady() end
-- Any operation available for this binding's payloads.
local function BindingAvailable(binding) return binding ~= nil and Menu:AnyAvailable(binding) end
-- IsAvailable(control?) -> any operation available (for this control).
function Actions:IsAvailable(control)
    if control ~= nil then return BindingAvailable(self.bindings[control]) end
    return Available()
end
local function StableValue(value)
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for _, key in ipairs(keys) do parts[#parts + 1] = StableValue(key) .. "=" .. StableValue(value[key]) end
    return "{" .. table.concat(parts, ";") .. "}"
end
local function IntentKey(intent)
    if type(intent) ~= "table" or type(intent.scope) ~= "table" then return nil end
    return StableValue({ providerID = intent.providerID, targetType = intent.targetType, objectID = intent.objectID,
        scope = intent.scope, conditions = intent.conditions, repeatPolicy = intent.repeatPolicy })
end
local buttons = Core.Locale:Bind(function() return { LeftButton = Core:Text("CORE.LEFT_CLICK"), RightButton = Core:Text("CORE.RIGHT_CLICK"), MiddleButton = Core:Text("CORE.MIDDLE_CLICK"), Button4 = Core:Text("CORE.MOUSE_4"), Button5 = Core:Text("CORE.MOUSE_5") } end)
-- The hover button reads "...": ASCII renders in every client font, unlike
-- the "⋯" glyph that Chinese fonts draw as an empty square.
Actions.MENU_BUTTON_TEXT = "..."
local function Settings()
    local db = Core.Database:GetDB()
    db.settings.businessItemGesture = db.settings.businessItemGesture or { button = "MiddleButton", alt = false, ctrl = false, shift = false }
    return db.settings.businessItemGesture
end
function Actions:GetGesture()
    local mode = self:GetOptions().mode
    if mode == "middle" then return { button = "MiddleButton", ctrl = false, alt = false, shift = false } end
    if mode == "ctrlLeft" then return { button = "LeftButton", ctrl = true, alt = false, shift = false } end
    return Core.Defaults:Copy(Settings())
end
function Actions:GetOptions()
    local db, g = Core.Database:GetDB(), Settings()
    if not db.settings.businessItemActions then
        local mode = g.button == "MiddleButton" and not g.ctrl and not g.alt and not g.shift and "middle" or "custom"
        if g.button == "LeftButton" and g.ctrl and not g.alt and not g.shift then mode = "ctrlLeft" end
        db.settings.businessItemActions = { mode = mode, markerStyle = "corner" }
    end
    return Core.Defaults:Copy(db.settings.businessItemActions)
end
function Actions:SetOptions(options)
    if Core.Client:IsInCombat() then return nil, Core:Text("CORE.LEAVE_COMBAT_BEFORE_CHANGING_HOW_TARGETS_ARE") end
    local clean = self:GetOptions()
    if options.mode then
        if not ({ menu = true, middle = true, ctrlLeft = true, custom = true })[options.mode] then return nil, "invalid-mode" end
        clean.mode = options.mode
    end
    if options.markerStyle then
        if not ({ corner = true, dot = true })[options.markerStyle] then return nil, "invalid-style" end
        clean.markerStyle = options.markerStyle
    end
    for _, binding in pairs(self.bindings) do
        if binding.ConfigureCtrlLeft then binding.ctrlLeftSafe = binding.ConfigureCtrlLeft(clean.mode == "ctrlLeft") == true end
    end
    Core.Database:GetDB().settings.businessItemActions = clean
    Menu:Hide()
    for control, binding in pairs(self.bindings) do
        binding.needsConfiguration = nil
        if binding.menu then binding.menu:Hide() end
        self:SetMarker(control, binding.itemStatus)
    end
    Core.Events:FireIsolated("BUSINESS_ITEM_GESTURE_CHANGED", self:GetGesture())
    return true
end
function Actions:GestureLabel()
    local mode = self:GetOptions().mode
    if mode == "menu" then return Core:Text("CORE.TOP_RIGHT_BUTTON") end
    if mode == "middle" then return Core:Text("CORE.MIDDLE_CLICK") end
    if mode == "ctrlLeft" then return Core:Text("CORE.CTRL_CLICK") end
    local g, parts = Settings(), {}
    if g.ctrl then parts[#parts + 1] = "Ctrl" end
    if g.alt then parts[#parts + 1] = "Alt" end
    if g.shift then parts[#parts + 1] = "Shift" end
    parts[#parts + 1] = buttons[g.button]
    return table.concat(parts, "+")
end
local function Conflicts(binding, g)
    if g.button == "LeftButton" and g.ctrl and not g.alt and not g.shift and binding.ctrlLeftSafe then return false end
    -- A protected action can use wildcard modifiers. Reserve its entire
    -- physical button, so an insecure callback can never also cast/use it.
    return binding.reservedButtons and binding.reservedButtons[g.button] == true
end
function Actions:SetGesture(g)
    if Core.Client:IsInCombat() then return nil, Core:Text("CORE.LEAVE_COMBAT_BEFORE_CHANGING_HOW_TARGETS_ARE") end
    if type(g) ~= "table" or not buttons[g.button] then return nil, Core:Text("CORE.CHOOSE_A_VALID_MOUSE_BUTTON") end
    local clean = { button = g.button, alt = g.alt == true, ctrl = g.ctrl == true, shift = g.shift == true }
    for _, binding in pairs(self.bindings) do
        if Conflicts(binding, clean) then return nil, Core:Text("CORE.THIS_BINDING_CONFLICTS_WITH_A_BUSINESS_ACTION") end
    end
    Core.Database:GetDB().settings.businessItemGesture = clean
    local mode = clean.button == "MiddleButton" and not clean.ctrl and not clean.alt and not clean.shift and "middle" or "custom"
    self:SetOptions({ mode = mode })
    Core.Events:FireIsolated("BUSINESS_ITEM_GESTURE_CHANGED", clean)
    return true
end
function Actions:Matches(button)
    if not Available() then return false end
    local mode = self:GetOptions().mode
    if mode == "menu" then return false end
    local g = mode == "middle" and { button = "MiddleButton", alt = false, ctrl = false, shift = false }
        or mode == "ctrlLeft" and { button = "LeftButton", ctrl = true, alt = false, shift = false } or Settings()
    return g.button == button and g.alt == (IsAltKeyDown and IsAltKeyDown() or false)
        and g.ctrl == (IsControlKeyDown and IsControlKeyDown() or false)
        and g.shift == (IsShiftKeyDown and IsShiftKeyDown() or false)
end
-- The Action Center operation ("加入行动中心…" in the menu, and direct
-- callers). Adds the intent; missing parameters open Configure (or, with
-- keepOpen, mark the binding and keep the current surface); an existing
-- exact target is located. v5 has no remove path here: removal happens in
-- the Action Center itself.
function Actions:Invoke(control, options)
    local binding = self.bindings[control]
    if not binding then return nil, Core:Text("CORE.ITEM_IS_NO_LONGER_AVAILABLE") end
    local intent = binding.GetIntent and binding.GetIntent()
    if not intent then return nil, Core:Text("CORE.THIS_ITEM_HAS_NO_TARGET_TO_ADD") end
    local ref = Core.Contracts:Resolve("action.demands", { major = 1 })
    if not ref then Core:Print(Core:Text("CORE.ACTION_CENTER_IS_NOT_READY_ENABLE_A")); return nil, "unavailable" end
    local result, err = Core.Contracts:Call(binding.owner, ref, "Add", { intent = intent })
    if not result then Core:Print(err or Core:Text("CORE.ADD_FAILED")); return nil, err end
    if result.needsConfiguration then
        binding.needsConfiguration = true
        self:ShowMenu(control)
        if options and options.keepOpen then
            Core:Print(Core:Text("ITEM_ACTIONS.NEEDS_DETAILS"))
        else Core.Contracts:Call(binding.owner, ref, "Configure", { intent = intent }) end
    else
        -- Sources may return a localized `message` naming the added item; fall back to Core's generic text.
        local addedText = type(result.message) == "string" and result.message ~= "" and result.message or Core:Text("CORE.ADDED_TO_ACTION_CENTER")
        Core:Print(result.existing and ((options and options.keepOpen) and Core:Text("CORE.THIS_TARGET_IS_ALREADY_IN_ACTION_CENTER") or Core:Text("CORE.ADDED_LOCATING_TARGET")) or addedText)
        if result.existing and not (options and options.keepOpen) then Core.Contracts:Call(binding.owner, ref, "Locate", { id = result.id }) end
        self:ScheduleMarkers()
    end
    return result
end
-- OpenMenu(control) -> true when the item operations menu opened.
function Actions:OpenMenu(control)
    local binding = self.bindings[control]
    if not binding then return false end
    return Menu:Open(control, binding, binding.menu or control)
end
-- The gesture only opens the menu. It is consumed when it matches and any
-- operation is available for this item; otherwise the original click runs.
function Actions:Handle(control, button)
    local binding = self.bindings[control]
    if not binding or not self:Matches(button) then return false end
    if not BindingAvailable(binding) then return false end
    local g = self:GetGesture()
    if Conflicts(binding, g) then Core:Print(Core:Text("CORE.THIS_ADD_GESTURE_CONFLICTS_WITH_THE_ITEM")); return false end
    self:OpenMenu(control)
    return true
end
function Actions:RefreshMarkers()
    local ref = Core.Contracts:Resolve("action.demands", { major = 1, minMinor = 1 })
    local controls, intents, owner = {}, {}, nil
    for control, binding in pairs(self.bindings) do
        if binding.markerEnabled then
            local intent = binding.GetIntent and binding.GetIntent()
            if intent then
                controls[#controls + 1] = control; intents[#intents + 1] = intent; owner = owner or binding.owner
            else self:SetMarker(control, nil) end
        end
    end
    local result = ref and owner and Core.Contracts:Call(owner, ref, "LookupItems", { intents = intents })
    for i, control in ipairs(controls) do self:SetMarker(control, result and result.items and result.items[i]) end
end
function Actions:SetMarker(control, status)
    local binding = self.bindings[control]
    if not binding then return end
    binding.itemStatus = status
    -- Membership queries retain completion history for inspection. A persistent
    -- marker represents unfinished goals, including intentionally paused ones.
    local shown = status and ((status.active or 0) + (status.paused or 0)) > 0 or false
    if control.yiboGoalMarkerH then
        local dot = self:GetOptions().markerStyle == "dot"
        local h, v = control.yiboGoalMarkerH, control.yiboGoalMarkerV
        h:SetSize(dot and 6 or 8, dot and 4 or 2); v:SetSize(dot and 4 or 2, dot and 6 or 8)
        h:ClearAllPoints(); v:ClearAllPoints()
        h:SetPoint("BOTTOMLEFT", 1, dot and 2 or 1); v:SetPoint("BOTTOMLEFT", dot and 2 or 1, 1)
        local color = dot and Core.UITheme.Colors.accent or Core.UITheme.Colors.goalAdded
        h:SetColorTexture(unpack(color)); v:SetColorTexture(unpack(color))
        h:SetShown(shown); v:SetShown(shown)
    end
end
function Actions:ScheduleMarkers()
    if self.markersQueued then return end
    self.markersQueued = true
    local function Flush() Actions.markersQueued = false; Actions:RefreshMarkers() end
    if C_Timer and C_Timer.After then C_Timer.After(0, Flush) else Flush() end
end
-- TooltipLines(lines, control) -> copy of lines plus the gesture line
-- ("中键：项目操作") and, when the item is pinned, "已固定：<frames>". Lines
-- added by an earlier call are recognised and replaced, never stacked.
function Actions:TooltipLines(lines, control)
    local result = {}
    local previous = {}
    if control then
        for _, text in ipairs(control.yiboBusinessItemActionTooltipLines or {}) do previous[text] = true end
        if control.yiboBusinessItemActionTooltipLine then previous[control.yiboBusinessItemActionTooltipLine] = true end
    end
    for _, line in ipairs(lines or {}) do
        local isPreviousActionLine = type(line) == "table" and line.kind == "text" and previous[line.text] == true
        local isActionSpacer = type(line) == "table" and line.businessActionSpacer == true
        if not isPreviousActionLine and not isActionSpacer then result[#result + 1] = Core.Defaults:Copy(line) end
    end
    local binding = control and self.bindings[control]
    if not control then return result end
    control.yiboBusinessItemActionTooltipLine, control.yiboBusinessItemActionTooltipLines = nil, nil
    if not (binding and BindingAvailable(binding)) then return result end
    local mode = self:GetOptions().mode
    local actionLine = mode == "menu" and Core:Text("ITEM_ACTIONS.TOOLTIP_MENU")
        or Core:Text("ITEM_ACTIONS.TOOLTIP_GESTURE", self:GestureLabel())
    local compact = binding.compactTooltip
    local muted = compact and Core.UITheme.Colors.muted or nil
    if compact then result[#result + 1] = { kind = "spacer", businessActionSpacer = true } end
    result[#result + 1] = { kind = "text", text = actionLine, color = muted }
    local added = { actionLine }
    local names = Menu:PinnedFrameNames(binding)
    if #names > 0 then
        local pinnedLine = Core:Text("ITEM_ACTIONS.TOOLTIP_PINNED", table.concat(names, Core:Text("FLOATING.NAME_SEPARATOR")))
        result[#result + 1] = { kind = "text", text = pinnedLine, color = muted }
        added[#added + 1] = pinnedLine
    end
    control.yiboBusinessItemActionTooltipLine = actionLine
    control.yiboBusinessItemActionTooltipLines = added
    return result
end
-- Hover button: shown on hover in the "menu" (and legacy custom) mode, or
-- temporarily while an Action Center add still needs details.
local function HoverButtonWanted(binding, mode)
    return (mode == "menu" or mode == "custom" or binding.needsConfiguration == true) and BindingAvailable(binding)
end
function Actions:ShowMenu(control)
    local binding = self.bindings[control]
    if not binding then return end
    if self.hoverControl and self.hoverControl ~= control then
        local previous = self.bindings[self.hoverControl]
        if previous and previous.menu then previous.menu:Hide() end
    end
    self.hoverControl = control
    local status = binding.itemStatus
    if status and status.count > 0 and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(control) then
        GameTooltip:AddLine(Core:Text("FORMAT.ADDED_TARGETS", status.count, status.active, status.paused, status.completed), unpack(Core.UITheme.Colors.goalAdded))
        GameTooltip:Show()
    end
    if not binding.menu then return end
    if not HoverButtonWanted(binding, self:GetOptions().mode) then binding.menu:Hide(); return end
    binding.menu:SetText(self.MENU_BUTTON_TEXT)
    binding.menu:Show()
end
function Actions:RefreshHover()
    local focus, state = Core.Client:ReadMouseFocus()
    if state ~= "known" then
        if self.hoverControl then
            local binding = self.bindings[self.hoverControl]
            if binding and binding.menu then binding.menu:Hide() end
            self.hoverControl = nil
        end
        return
    end
    local control
    for _ = 1, 20 do
        if not focus then break end
        local source = focus.yiboActionSource or focus
        local binding = self.bindings[source]
        if binding and binding.menu and source:IsShown() then control = source; break end
        focus = focus.GetParent and focus:GetParent()
    end
    if control then
        local binding = self.bindings[control]
        local menuEnabled = HoverButtonWanted(binding, self:GetOptions().mode)
        if self.hoverControl ~= control or (menuEnabled and not binding.menu:IsShown()) then self:ShowMenu(control) end
    elseif self.hoverControl then
        local source = self.hoverControl
        local previous = self.bindings[source]
        if previous and previous.menu and (source:IsMouseOver() or previous.menu:IsMouseOver()) then return end
        if self.hoverLeavePending then return end
        self.hoverLeavePending = true
        local function Close()
            Actions.hoverLeavePending = nil
            if Actions.hoverControl ~= source then return end
            local binding = Actions.bindings[source]
            if binding and binding.menu and (source:IsMouseOver() or binding.menu:IsMouseOver()) then return end
            if binding and binding.menu then binding.menu:Hide() end
            Actions.hoverControl = nil
        end
        if C_Timer and C_Timer.After then C_Timer.After(0.12, Close) else Close() end
    end
end
function Actions:WatchHover()
    if not self.hoverFrame then
        self.hoverFrame = CreateFrame("Frame")
        local elapsed = 0
        self.hoverFrame:SetScript("OnUpdate", function(_, delta)
            elapsed = elapsed + delta
            if elapsed < 0.05 then return end
            elapsed = 0
            Actions:RefreshHover()
        end)
    end
    self.hoverFrame:Show()
end
function Actions:LeaveMenu(control)
    -- Crossing from the source control onto its child button must not close it.
    local function Close()
        local binding = Actions.bindings[control]
        if binding and binding.menu and not control:IsMouseOver() and not binding.menu:IsMouseOver() then binding.menu:Hide() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Close) else Close() end
end
-- Bind(control, { owner, GetIntent?, payloads?, ... }). v5 adds `payloads`:
-- a table of callbacks keyed by operation (`actionCenter`, `pin`). GetIntent
-- is payloads.actionCenter; either may be given (GetIntent wins). Bindings
-- with neither an intent nor any payload are invalid.
function Actions:Bind(control, options)
    if not control or type(options) ~= "table" or type(options.owner) ~= "string" then return nil, "invalid-binding" end
    if options.payloads ~= nil and type(options.payloads) ~= "table" then return nil, "invalid-binding" end
    if options.GetIntent ~= nil and type(options.GetIntent) ~= "function" then return nil, "invalid-binding" end
    local payloads, any = {}, false
    for key, fn in pairs(options.payloads or {}) do
        if type(key) ~= "string" or type(fn) ~= "function" then return nil, "invalid-binding" end
        payloads[key], any = fn, true
    end
    if options.GetIntent then payloads.actionCenter, any = options.GetIntent, true end
    if not any then return nil, "invalid-binding" end
    local GetIntent = payloads.actionCenter
    local previous = self.bindings[control]
    local intent = GetIntent and GetIntent()
    local intentKey = IntentKey(intent)
    local itemStatus = intentKey and previous and previous.intentKey == intentKey and previous.itemStatus or nil
    if previous and previous.menu then self.hoverBindingCount = self.hoverBindingCount - 1 end
    local binding = { owner = options.owner, GetIntent = GetIntent, payloads = payloads, label = options.label,
        markerEnabled = options.menu ~= false and GetIntent ~= nil, reservedButtons = options.reservedButtons or {}, menu = control.yiboItemMenu or (previous and previous.menu),
        intentKey = intentKey, itemStatus = itemStatus, ctrlLeftSafe = options.ctrlLeftSafe == true, ConfigureCtrlLeft = options.ConfigureCtrlLeft,
        compactTooltip = options.compactTooltip == true }
    if binding.ConfigureCtrlLeft then binding.ctrlLeftSafe = binding.ConfigureCtrlLeft(self:GetOptions().mode == "ctrlLeft") == true end
    self.bindings[control] = binding
    -- A page refresh rebinding the same control keeps an open menu, which
    -- now acts on the fresh callbacks; it closes if nothing is left.
    local open = Menu:GetContext()
    if open and open.control == control then
        open.binding = binding
        Menu:Rebuild()
    end
    if not control.yiboItemCleanup then
        control:HookScript("OnHide", function() Actions:Unbind(control) end)
        control.yiboItemCleanup = true
    end
    if options.menu == false then
        if control.yiboGoalMarkerH then control.yiboGoalMarkerH:Hide(); control.yiboGoalMarkerV:Hide() end
        if binding.menu then binding.menu:Hide() end
        binding.menu = nil
        if self.hoverControl == control then self.hoverControl = nil end
        if self.hoverBindingCount == 0 and self.hoverFrame then self.hoverFrame:Hide() end
        return true
    end
    if not control.yiboGoalMarkerH then
        local color = Core.UITheme.Colors.goalAdded
        control.yiboGoalMarkerH = control:CreateTexture(nil, "OVERLAY", nil, 7)
        control.yiboGoalMarkerV = control:CreateTexture(nil, "OVERLAY", nil, 7)
        control.yiboGoalMarkerH:SetSize(8, 2); control.yiboGoalMarkerV:SetSize(2, 8)
        for _, texture in ipairs({ control.yiboGoalMarkerH, control.yiboGoalMarkerV }) do
            texture:SetPoint("BOTTOMLEFT", 1, 1); texture:SetColorTexture(unpack(color)); texture:Hide()
        end
    end
    if not binding.menu then
        binding.menu = Core.UITheme:CreateButton(control, 16, self.MENU_BUTTON_TEXT)
        control.yiboItemMenu = binding.menu
        binding.menu.yiboActionSource = control
        binding.menu:SetSize(16, 16); binding.menu:SetPoint("TOPRIGHT", 0, 0)
        binding.menu:SetScript("OnClick", function() Actions:OpenMenu(control) end)
        Core.UITheme:BindTooltip(binding.menu, Core:Text("ITEM_ACTIONS.TITLE_PLAIN"), { { kind = "text", text = Core:Text("ITEM_ACTIONS.BUTTON_TOOLTIP") } })
    end
    binding.menu:SetText(self.MENU_BUTTON_TEXT)
    binding.menu:ClearAllPoints()
    if options.menuPlacement == "right" then binding.menu:SetPoint("TOPLEFT", control, "TOPRIGHT", 2, 0)
    else binding.menu:SetPoint("TOPRIGHT", control, "TOPRIGHT", 0, 0) end
    binding.menu:Hide()
    self.hoverBindingCount = self.hoverBindingCount + 1
    if binding.itemStatus then self:SetMarker(control, binding.itemStatus)
    elseif control.yiboGoalMarkerH then control.yiboGoalMarkerH:Hide(); control.yiboGoalMarkerV:Hide() end
    self:WatchHover()
    self:RefreshHover()
    self:ScheduleMarkers()
    -- Dispatch remains explicit at the source's existing handler. Hooking an
    -- arbitrary OnClick cannot consume its original business operation.
    return true, Conflicts(binding, self:GetGesture()) and "gesture-conflict" or nil
end
function Actions:Unbind(control)
    local binding = self.bindings[control]
    if binding and binding.menu then self.hoverBindingCount = self.hoverBindingCount - 1 end
    if binding and binding.ConfigureCtrlLeft and not (Core.Client:IsInCombat()) then binding.ConfigureCtrlLeft(false) end
    if binding and binding.menu then binding.menu:Hide() end
    Menu:HideFor(control)
    if control.yiboGoalMarkerH then control.yiboGoalMarkerH:Hide(); control.yiboGoalMarkerV:Hide() end
    self.bindings[control] = nil
    if self.hoverControl == control then self.hoverControl = nil end
    if self.hoverBindingCount == 0 and self.hoverFrame then self.hoverFrame:Hide() end
end
-- An open menu follows provider changes: rebuilt, or closed when no
-- operation is left. Hover buttons re-evaluate on the next hover.
local function RefreshOpenMenu()
    if Menu:IsShown() then Menu:Rebuild() end
    for _, binding in pairs(Actions.bindings) do
        if binding.menu and not BindingAvailable(binding) then
            binding.needsConfiguration = nil
            binding.menu:Hide()
        end
    end
end
for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
    Core.Events:Register(event, Actions, function(_, descriptor)
        if descriptor.name == "action.demands" then Actions:ScheduleMarkers() end
        if event ~= "BUSINESS_CONTRACT_CHANGED" and descriptor.name == "display.readings" then
            local R = Core.FloatingReadings
            if R and not R._started then R:DiscoverProviders() end
            RefreshOpenMenu()
        end
    end)
end
Core.Events:Register("ADDON_AVAILABILITY_CHANGED", Actions, function(_, change)
    if not (change and change.feature == "action-center") then return end
    if not change.available then
        for _, binding in pairs(Actions.bindings) do binding.needsConfiguration = nil end
    end
    RefreshOpenMenu()
    Actions:ScheduleMarkers()
end)
-- v5: unified item operations menu. Gestures and the hover `...` button open
-- the menu; availability is per operation (any available consumes the
-- gesture); Bind accepts `payloads`; the gesture no longer removes targets.
Core.Capabilities:Register("business-item-actions", 5)
