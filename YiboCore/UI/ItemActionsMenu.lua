local Core = _G.YiboCore
-- Unified item operations menu (`business-item-actions:5`, design §4).
-- Core-internal registry of operations plus the single reused menu frame.
-- Business addons only bind a control once (UI/BusinessItemActions.lua) and
-- supply payload callbacks; every operation, its text, order and look is
-- owned here so the menu stays consistent. The registry is not public API.
--
-- Operation definition:
--   id          stable ASCII id ("actionCenter", "pin")
--   payloadKey  key in the binding's payloads table
--   order       sort order in the menu
--   IsAvailable()                      global readiness (contract present)
--   Resolve(raw, binding)              optional: normalize the payload; nil drops the operation
--   Accepts(payload, binding)          optional: per-item readiness
--   Describe(payload)                  optional: { characterID?, label? } for the title row
--   GetState(payload, binding, ctx)    state for checks (added / pinned frames)
--   BuildMenu(payload, binding, menu, state)  adds rows through the builder
--
-- Glyphs: checked rows use WoW's native UI-CheckBox-Check texture; the
-- submenu arrow is ASCII ">" and the hover button is ASCII "...". Chinese
-- client fonts lack many symbol glyphs (✓ ▸ ⋯) and draw empty squares.
local Menu = Core.ItemActionsMenu or {}
Core.ItemActionsMenu = Menu
Menu.operations = Menu.operations or {}
Menu.CHECK_TEXTURE = "Interface\\Buttons\\UI-CheckBox-Check"
Menu.ROW_HEIGHT = 22
Menu.SEPARATOR_HEIGHT = 7
Menu.MIN_WIDTH = 140

---------------------------------------------------------------------------
-- Registry
---------------------------------------------------------------------------
function Menu:Register(op)
    if type(op) ~= "table" or type(op.id) ~= "string" or not op.id:match("^[%w_]+$") or type(op.payloadKey) ~= "string"
        or type(op.IsAvailable) ~= "function" or type(op.BuildMenu) ~= "function" then
        return nil, "invalid-operation"
    end
    op.order = tonumber(op.order) or 100
    for index, existing in ipairs(self.operations) do
        if existing.id == op.id then table.remove(self.operations, index); break end
    end
    self.operations[#self.operations + 1] = op
    table.sort(self.operations, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.id < b.id
    end)
    return true
end

function Menu:Get(id)
    for _, op in ipairs(self.operations) do if op.id == id then return op end end
end

-- Payload keys a binding may supply (Bind validates against this list).
function Menu:IsPayloadKey(key)
    for _, op in ipairs(self.operations) do if op.payloadKey == key then return true end end
    return false
end

local function CallPayload(binding, key)
    local payloads = binding and binding.payloads
    local fn = payloads and payloads[key]
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn)
    if ok then return value end
    return nil
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
    return nil
end

-- Any operation globally ready (contract present), regardless of binding.
function Menu:AnyReady()
    for _, op in ipairs(self.operations) do
        if SafeCall(op.IsAvailable) then return true end
    end
    return false
end

-- Payload for one operation, or nil when that operation does not apply.
function Menu:Payload(binding, op)
    if not binding or not SafeCall(op.IsAvailable) then return nil end
    local payload = CallPayload(binding, op.payloadKey)
    if payload == nil then return nil end
    if op.Resolve then payload = SafeCall(op.Resolve, payload, binding) end
    if payload == nil then return nil end
    if op.Accepts and not SafeCall(op.Accepts, payload, binding) then return nil end
    return payload
end

-- Ordered { op, payload } list of operations available for this binding.
function Menu:Collect(binding)
    local result = {}
    for _, op in ipairs(self.operations) do
        local payload = self:Payload(binding, op)
        if payload ~= nil then result[#result + 1] = { op = op, payload = payload } end
    end
    return result
end

function Menu:AnyAvailable(binding)
    for _, op in ipairs(self.operations) do
        if self:Payload(binding, op) ~= nil then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Builder
---------------------------------------------------------------------------
local Builder = {}
Builder.__index = Builder
local function NewBuilder(context) return setmetatable({ entries = {}, context = context }, Builder) end

function Builder:Item(spec)
    spec.kind = "item"
    self.entries[#self.entries + 1] = spec
    return spec
end

function Builder:Title(text)
    self.entries[#self.entries + 1] = { kind = "title", text = text, disabled = true }
end

function Builder:Separator()
    local last = self.entries[#self.entries]
    if last and last.kind ~= "separator" then self.entries[#self.entries + 1] = { kind = "separator" } end
end

function Builder:Submenu(spec, build)
    local sub = NewBuilder(self.context)
    build(sub)
    local last = sub.entries[#sub.entries]
    if last and last.kind == "separator" then sub.entries[#sub.entries] = nil end
    spec.kind, spec.entries = "submenu", sub.entries
    self.entries[#self.entries + 1] = spec
    return spec
end

---------------------------------------------------------------------------
-- Title row "角色 · 项目"
---------------------------------------------------------------------------
local function CharacterName(characterID)
    if type(characterID) ~= "string" or characterID == "" or not (Core.Characters and Core.Characters.Get) then return nil end
    local ok, character = pcall(Core.Characters.Get, Core.Characters, characterID)
    if not ok or type(character) ~= "table" then return nil end
    local name = character.name
    if Core.Characters.GetDisplayName then
        local okName, short = pcall(Core.Characters.GetDisplayName, Core.Characters, character, "short")
        if okName and type(short) == "string" and short ~= "" then name = short end
    end
    return type(name) == "string" and name ~= "" and name or nil
end
Menu.CharacterName = CharacterName

local function BindingLabel(binding)
    local label = binding.label
    if type(label) == "function" then label = SafeCall(label) end
    return type(label) == "string" and label ~= "" and label or nil
end

function Menu:TitleText(binding, available)
    local characterID, label = nil, BindingLabel(binding)
    for _, entry in ipairs(available) do
        local info = entry.op.Describe and SafeCall(entry.op.Describe, entry.payload)
        if type(info) == "table" then
            characterID = characterID or info.characterID
            if not label and type(info.label) == "string" and info.label ~= "" then label = info.label end
        end
    end
    local name = CharacterName(characterID)
    if name and label then return Core:Text("ITEM_ACTIONS.TITLE", name, label) end
    return name or label
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local function Color(color) return color[1], color[2], color[3], color[4] or 1 end

local function CreatePanel(name, parent)
    local Theme = Core.UITheme
    local frame = CreateFrame("Frame", name, parent, "BackdropTemplate")
    if Theme and Theme.ApplyPixelBackdrop then
        Theme:ApplyPixelBackdrop(frame)
        if frame.SetBackdropColor then frame:SetBackdropColor(Color(Theme.Colors.panel)) end
        if frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(Color(Theme.Colors.line)) end
    end
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    if frame.SetToplevel then frame:SetToplevel(true) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:EnableMouse(true)
    frame.rows = {}
    frame:Hide()
    return frame
end

function Menu:EnsureFrames()
    if self.frame then return self.frame end
    self.frame = CreatePanel("YiboCoreItemActionsMenu", UIParent)
    self.sub = CreatePanel(nil, self.frame)
    self.sub:SetFrameLevel((self.frame:GetFrameLevel() or 1) + 10)
    -- Escape (UISpecialFrames) or a parent hiding closes the menu.
    self.frame:SetScript("OnHide", function()
        if Menu.sub then Menu.sub:Hide() end
        Menu.context = nil
    end)
    if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = "YiboCoreItemActionsMenu" end
    -- A click anywhere else closes the menu. GLOBAL_MOUSE_DOWN precedes the
    -- AnyUp click that opened it, so the opening click never closes it.
    local watcher = CreateFrame("Frame")
    self.watcher = watcher
    pcall(watcher.RegisterEvent, watcher, "GLOBAL_MOUSE_DOWN")
    watcher:SetScript("OnEvent", function() Menu:OnGlobalMouseDown() end)
    return self.frame
end

local function Over(frame)
    return frame and frame.IsShown and frame:IsShown() and frame.IsMouseOver and frame:IsMouseOver() or false
end

function Menu:OnGlobalMouseDown()
    if not self.context then return end
    if Over(self.frame) or (self.context.openSub and Over(self.sub)) then return end
    local context = self.context
    if context and context.binding and Over(context.binding.menu) then return end
    self:Hide()
end

local function CreateRow(panel)
    local Theme = Core.UITheme
    local row = CreateFrame("Button", nil, panel)
    row:SetHeight(Menu.ROW_HEIGHT)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.08)
    row.highlight = highlight
    row.check = row:CreateTexture(nil, "OVERLAY")
    row.check:SetTexture(Menu.CHECK_TEXTURE)
    row.check:SetSize(16, 16); row.check:SetPoint("LEFT", 4, 0)
    row.check:SetVertexColor(Color(Theme.Colors.goalAdded))
    row.check:Hide()
    row.label = Theme:CreateText(row, Theme.Font.assist, Theme.Colors.text, "LEFT")
    row.label:SetPoint("LEFT", 22, 0); row.label:SetPoint("RIGHT", -16, 0)
    row.arrow = Theme:CreateText(row, Theme.Font.assist, Theme.Colors.muted, "RIGHT")
    row.arrow:SetPoint("RIGHT", -6, 0); row.arrow:SetText(">")
    row.rule = row:CreateTexture(nil, "ARTWORK")
    row.rule:SetHeight(1); row.rule:SetPoint("LEFT", 6, 0); row.rule:SetPoint("RIGHT", -6, 0)
    local forever = Core.Target and Core.Target:GetID() == "Forever"
    row.rule:SetColorTexture(Color(forever and Theme.Colors.lineSoft or Theme.Colors.line))
    row:RegisterForClicks("AnyUp")
    row:SetScript("OnClick", function(self) Menu:Activate(self) end)
    row:SetScript("OnEnter", function(self) Menu:OnRowEnter(self) end)
    return row
end

local function Measure(text)
    local Theme = Core.UITheme
    if Theme and Theme.MeasureText and UIParent then
        local ok, width = pcall(Theme.MeasureText, Theme, Theme.Font.assist, text)
        if ok and type(width) == "number" then return width end
    end
    return #tostring(text or "") * 7
end

function Menu:Render(panel, entries, level)
    local Theme = Core.UITheme
    local width, y = self.MIN_WIDTH, 4
    for _, entry in ipairs(entries) do
        if entry.text then width = math.max(width, Measure(entry.text) + 22 + 24) end
    end
    for _, row in ipairs(panel.rows) do row:Hide(); row.entry = nil end
    for index, entry in ipairs(entries) do
        local row = panel.rows[index] or CreateRow(panel)
        panel.rows[index] = row
        row.entry, row.level = entry, level
        local separator = entry.kind == "separator"
        local height = separator and self.SEPARATOR_HEIGHT or self.ROW_HEIGHT
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 4, -y); row:SetPoint("RIGHT", -4, 0)
        row:SetHeight(height)
        row.rule:SetShown(separator)
        row.label:SetShown(not separator)
        row.label:SetText(entry.text or "")
        local muted = entry.kind == "title" or entry.disabled
        row.label:SetTextColor(Color(muted and Theme.Colors.muted or Theme.Colors.text))
        row.check:SetShown(entry.checked == true)
        row.arrow:SetShown(entry.kind == "submenu")
        row.highlight:SetShown(not (separator or muted))
        row:SetEnabled(not (separator or muted))
        row:Show()
        y = y + height
    end
    panel:SetWidth(width)
    panel:SetHeight(y + 4)
end

local function FindEntry(entries, id)
    for _, entry in ipairs(entries or {}) do
        if entry.id == id then return entry end
    end
end

function Menu:Build(context)
    local root = NewBuilder(context)
    local available = self:Collect(context.binding)
    context.available = available
    if #available == 0 then return nil end
    local title = self:TitleText(context.binding, available)
    context.title = title
    if title then root:Title(title); root:Separator() end
    for index, entry in ipairs(available) do
        if index > 1 then root:Separator() end
        local state
        if entry.op.GetState then state = entry.op.GetState(entry.payload, context.binding, context) end
        entry.op.BuildMenu(entry.payload, context.binding, root, state)
    end
    local last = root.entries[#root.entries]
    if last and last.kind == "separator" then root.entries[#root.entries] = nil end
    return root.entries
end

-- Re-render the open menu (after a toggle or a scope choice), keeping the
-- open submenu open.
function Menu:Rebuild()
    local context = self.context
    if not context then return false end
    local entries = self:Build(context)
    if not entries then self:Hide(); return false end
    context.entries = entries
    self:Render(self.frame, entries, 1)
    if context.openSub then
        local entry = FindEntry(entries, context.openSub)
        if entry and entry.kind == "submenu" then self:OpenSubmenu(entry) else self.sub:Hide(); context.openSub = nil end
    end
    return true
end

local function Place(frame, anchor)
    frame:ClearAllPoints()
    local x, y
    if GetCursorPosition then x, y = GetCursorPosition() end
    if type(x) == "number" and type(y) == "number" then
        local scale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 2, y / scale - 2)
    elseif anchor then
        frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

-- Open(control, binding, anchor?) -> true when a menu with at least one
-- operation is shown. Anchored at the cursor; `anchor` is the fallback.
function Menu:Open(control, binding, anchor)
    if not binding then return false end
    self:EnsureFrames()
    if self.context then self:Hide() end
    local context = { control = control, binding = binding, state = {} }
    local entries = self:Build(context)
    if not entries then return false end
    context.entries = entries
    self.context = context
    self:Render(self.frame, entries, 1)
    self.sub:Hide()
    Place(self.frame, anchor or control)
    self.frame:Show()
    if self.frame.Raise then self.frame:Raise() end
    return true
end

-- Open state is tracked by the context (set on Open, cleared on Hide and by
-- the frame's OnHide), not by querying the frame.
function Menu:IsShown() return self.context ~= nil end
function Menu:GetContext() return self.context end

function Menu:Hide()
    if self.sub then self.sub:Hide() end
    if self.frame then self.frame:Hide() end
    self.context = nil
end

-- Close only when the open menu belongs to this control.
function Menu:HideFor(control)
    if self.context and self.context.control == control then self:Hide() end
end

function Menu:OpenSubmenu(entry)
    local context = self.context
    if not context then return end
    local parentRow
    for _, row in ipairs(self.frame.rows) do if row.entry == entry then parentRow = row end end
    context.openSub = entry.id
    self:Render(self.sub, entry.entries or {}, 2)
    self.sub:ClearAllPoints()
    if parentRow then self.sub:SetPoint("TOPLEFT", parentRow, "TOPRIGHT", 4, 4)
    else self.sub:SetPoint("TOPLEFT", self.frame, "TOPRIGHT", 2, 0) end
    self.sub:Show()
end

function Menu:OnRowEnter(row)
    local entry = row.entry
    if not entry or row.level ~= 1 then return end
    if entry.kind == "submenu" then self:OpenSubmenu(entry)
    elseif self.context and self.context.openSub and entry.kind ~= "separator" then
        self.sub:Hide()
        if self.context then self.context.openSub = nil end
    end
end

function Menu:Activate(row)
    local entry = row and row.entry
    if not entry or entry.disabled or entry.kind == "title" or entry.kind == "separator" then return end
    if entry.kind == "submenu" then self:OpenSubmenu(entry); return end
    if not entry.keepOpen then self:Hide() end
    if type(entry.onClick) == "function" then entry.onClick() end
    if entry.keepOpen and self:IsShown() then self:Rebuild() end
end

-- Shown rows of a level (1 = main, 2 = submenu): { text, entry, row }.
function Menu:GetRows(level)
    local panel = (level == 2) and self.sub or self.frame
    local result = {}
    if not (panel and self.context) or (level == 2 and not self.context.openSub) then return result end
    for _, row in ipairs(panel.rows) do
        if row.entry then
            result[#result + 1] = { text = row.entry.text, entry = row.entry, row = row }
        end
    end
    return result
end

function Menu:FindRow(text, level)
    for _, item in ipairs(self:GetRows(level)) do
        if item.text == text then return item.row end
    end
end

---------------------------------------------------------------------------
-- Operation: Action Center
---------------------------------------------------------------------------
local function ActionCenterReady()
    if not (Core.Addons and Core.Addons.IsFeatureAvailable) then
        -- Isolated loads without Runtime/Addons.lua: the contract itself.
        return Core.Contracts ~= nil and Core.Contracts:Resolve("action.demands", { major = 1 }) ~= nil
    end
    return Core.Addons:IsFeatureAvailable("action-center")
end
Menu.ActionCenterReady = ActionCenterReady

Menu:Register({
    id = "actionCenter", payloadKey = "actionCenter", order = 10,
    IsAvailable = ActionCenterReady,
    Resolve = function(intent) return type(intent) == "table" and intent or nil end,
    Describe = function(intent)
        local scope = intent.scope
        local characterID = type(scope) == "table" and scope.mode == "character" and scope.characterID or nil
        local label = intent.title or intent.label
        return { characterID = characterID, label = type(label) == "string" and label or nil }
    end,
    GetState = function(intent, binding)
        local ref = Core.Contracts:Resolve("action.demands", { major = 1 })
        if not ref then return {} end
        local existing = Core.Contracts:Call(binding.owner, ref, "Lookup", { intent = intent })
        return { existing = type(existing) == "table" and existing or nil }
    end,
    BuildMenu = function(intent, binding, menu, state)
        local control = menu.context.control
        if state and state.existing then
            local id = state.existing.id
            menu:Item({ id = "actionCenter.locate", text = Core:Text("ITEM_ACTIONS.VIEW_IN_ACTION_CENTER"), checked = true,
                onClick = function()
                    local ref = Core.Contracts:Resolve("action.demands", { major = 1 })
                    if not ref then Core:Print(Core:Text("CORE.ACTION_CENTER_IS_NOT_READY_ENABLE_A")); return end
                    local current = CallPayload(binding, "actionCenter")
                    if not current then return end
                    local existing = Core.Contracts:Call(binding.owner, ref, "Lookup", { intent = current })
                    if existing and existing.id == id then Core.Contracts:Call(binding.owner, ref, "Locate", { id = id }) end
                end })
        else
            menu:Item({ id = "actionCenter.add", text = Core:Text("ITEM_ACTIONS.ADD_TO_ACTION_CENTER"),
                onClick = function() Core.BusinessItemActions:Invoke(control) end })
        end
    end,
})

---------------------------------------------------------------------------
-- Operation: pin to a floating frame
---------------------------------------------------------------------------
local function Readings() return Core.FloatingReadings end

local function Providers()
    local R = Readings()
    if not R then return nil end
    if not R._started then R:DiscoverProviders() end
    return R._providers
end

local function IsCurrentCharacter(ref)
    local R = Readings()
    return ref.scope.kind == "character" and R and ref.scope.characterID == R:GetCurrentCharacterID() or false
end

local function WithScope(ref, scope)
    local copy = Core.Defaults:Copy(ref)
    copy.scope = scope
    return copy
end

-- Item frames in list order: { id, name, indices = { [refKey] = index } }.
local function ItemFrames()
    local R = Readings()
    local display = R and R:Sanitize()
    local result = {}
    if not display then return result end
    for _, id in ipairs(display.frameOrder) do
        local frame = display.frames[id]
        if type(frame) == "table" and not R.IsFeedFrame(frame) then
            local indices = {}
            for index, item in ipairs(frame.items or {}) do
                local key = R.RefKey(item.ref)
                if key then indices[key] = index end
            end
            result[#result + 1] = { id = id, name = frame.name, indices = indices }
        end
    end
    return result
end

-- The ref keys that count as "this item": the specified ref, plus its
-- "current" variant when the ref names the current character.
local function Variants(ref)
    local R = Readings()
    local list = { R.RefKey(ref) }
    if IsCurrentCharacter(ref) then list[#list + 1] = R.RefKey(WithScope(ref, { kind = "current" })) end
    return list
end

local function PinnedFrames(ref)
    local keys, result = Variants(ref), {}
    for _, frame in ipairs(ItemFrames()) do
        for _, key in ipairs(keys) do
            if frame.indices[key] then result[#result + 1] = frame; break end
        end
    end
    return result
end

-- Names of the item frames that already hold this binding's PinRef.
function Menu:PinnedFrameNames(binding)
    local R = Readings()
    if not R then return {} end
    local raw = CallPayload(binding, "pin")
    local ref = raw ~= nil and (R.NormalizeRef(raw)) or nil
    if not ref then return {} end
    local names = {}
    for _, frame in ipairs(PinnedFrames(ref)) do names[#names + 1] = frame.name end
    return names
end

local PIN_ERRORS = {
    ["frame-limit"] = { "ITEM_ACTIONS.PIN_FRAME_LIMIT", "frames" },
    ["item-limit"] = { "ITEM_ACTIONS.PIN_ITEM_LIMIT", "itemsPerFrame" },
    ["total-limit"] = { "ITEM_ACTIONS.PIN_TOTAL_LIMIT", "items" },
}
local function ReportPinError(code)
    local R = Readings()
    local known = PIN_ERRORS[code]
    if known then Core:Print(Core:Text(known[1], R.LIMITS[known[2]]))
    else Core:Print(Core:Text("ITEM_ACTIONS.PIN_FAILED", tostring(code or "?"))) end
end
Menu.ReportPinError = ReportPinError

local function ChosenRef(ref, context)
    if IsCurrentCharacter(ref) and context.state.pinScope == "current" then
        return WithScope(ref, { kind = "current" })
    end
    return ref
end

local function PinLabel(context)
    local label = BindingLabel(context.binding)
    return label and { title = label } or nil
end

local function TogglePin(ref, frameID, context)
    local R = Readings()
    local frame
    for _, candidate in ipairs(ItemFrames()) do if candidate.id == frameID then frame = candidate end end
    if not frame then return end
    local indices = {}
    for _, key in ipairs(Variants(ref)) do
        if frame.indices[key] then indices[#indices + 1] = frame.indices[key] end
    end
    if #indices > 0 then
        table.sort(indices, function(a, b) return a > b end)
        for _, index in ipairs(indices) do R:RemoveItem(frameID, index) end
        return
    end
    local ok, code = R:AddItem(frameID, ChosenRef(ref, context), PinLabel(context))
    if not ok and code ~= "duplicate" then ReportPinError(code) end
end

local function NewFrame(ref, context)
    local R = Readings()
    local count = #ItemFrames()
    if count >= R.LIMITS.frames then ReportPinError("frame-limit"); return end
    local name = Core:Text("ITEM_ACTIONS.NEW_FRAME_NAME", count + 1)
    local frameID, code = R:CreateFrame(name)
    if not frameID then ReportPinError(code); return end
    local ok, addCode = R:AddItem(frameID, ChosenRef(ref, context), PinLabel(context))
    if not ok then
        R:DeleteFrame(frameID)
        ReportPinError(addCode)
        return
    end
    Core:Print(Core:Text("ITEM_ACTIONS.PINNED_TO_NEW_FRAME", name))
    return frameID
end

Menu:Register({
    id = "pin", payloadKey = "pin", order = 20,
    IsAvailable = function()
        local providers = Providers()
        return providers ~= nil and next(providers) ~= nil
    end,
    Resolve = function(raw)
        local R = Readings()
        return R and (R.NormalizeRef(raw)) or nil
    end,
    Accepts = function(ref)
        local providers = Providers()
        return providers ~= nil and providers[ref.providerID] ~= nil
    end,
    Describe = function(ref)
        return { characterID = ref.scope.kind == "character" and ref.scope.characterID or nil }
    end,
    GetState = function(ref)
        local pinned = {}
        for _, frame in ipairs(PinnedFrames(ref)) do pinned[frame.id] = true end
        local frames = {}
        for _, frame in ipairs(ItemFrames()) do frames[#frames + 1] = { id = frame.id, name = frame.name, pinned = pinned[frame.id] == true } end
        local chooseScope = IsCurrentCharacter(ref)
        return { frames = frames, chooseScope = chooseScope,
            characterName = chooseScope and (CharacterName(ref.scope.characterID) or ref.scope.characterID) or nil }
    end,
    BuildMenu = function(ref, binding, menu, state)
        local context = menu.context
        -- A virtual row can change between rendering the submenu and clicking it.
        local function Current()
            local current = CallPayload(binding, "pin")
            return current and Readings().RefKey(current) == Readings().RefKey(ref)
        end
        menu:Submenu({ id = "pin", text = Core:Text("ITEM_ACTIONS.PIN") }, function(sub)
            if state.chooseScope then
                local current = context.state.pinScope == "current"
                sub:Item({ id = "pin.scope.specified", text = Core:Text("ITEM_ACTIONS.PIN_SPECIFIED", state.characterName),
                    checked = not current, radio = true, keepOpen = true,
                    onClick = function() context.state.pinScope = "specified" end })
                sub:Item({ id = "pin.scope.current", text = Core:Text("ITEM_ACTIONS.PIN_FOLLOW_CURRENT"),
                    checked = current, radio = true, keepOpen = true,
                    onClick = function() context.state.pinScope = "current" end })
                sub:Separator()
            end
            for _, frame in ipairs(state.frames) do
                local frameID = frame.id
                sub:Item({ id = "pin.frame." .. frameID, text = frame.name, checked = frame.pinned, keepOpen = true,
                    onClick = function() if Current() then TogglePin(ref, frameID, context) end end })
            end
            sub:Separator()
            sub:Item({ id = "pin.new", text = Core:Text("ITEM_ACTIONS.NEW_FRAME"),
                onClick = function() if Current() then NewFrame(ref, context) end end })
        end)
    end,
})
