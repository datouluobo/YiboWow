-- Shared building blocks for the Core settings workbench (settings-workbench:2).
-- Every Core settings page is a renderer that lays out pooled rows through a
-- Form cursor.  Rows are pooled per (slot, kind) so switching pages never
-- creates new frames once each page has been shown, and every label, input and
-- button is measured instead of placed at a fixed percentage of the width.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local FOREVER = Core.Target and Core.Target:GetID() == "Forever"
local Helpers = AccountView._internal
local AddText = Helpers.AddText
local CreateChromeButton = Helpers.CreateChromeButton

local Kit = {}
AccountView._settingsKit = Kit
Kit.GAP = Theme.Space.xs
Kit.LABEL_GAP = Theme.Space.sm
Kit.ROW = Theme.Size.standard
Kit.LIST_ROW = Theme.Size.compact
Kit.factories = {}
Kit.headingColor = COLORS.controlEdge and COLORS.text or COLORS.accent

-- Keep the stored check visible without fading the disabled label twice.
function Kit:SetCheckEnabled(check, enabled, disabledAlpha)
    check:SetEnabled(enabled)
    if COLORS.controlEdge then
        check.disableHoverAccent = not enabled
        check.box:SetAlpha(enabled and 1 or disabledAlpha)
        check.label:SetTextColor(unpack(enabled and COLORS.text or COLORS.muted))
    else
        check:SetAlpha(enabled and 1 or disabledAlpha)
    end
end

function Kit:BindListHover(row)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.055)
    row:SetHighlightTexture(hover)
    row.listHover = hover
end

function Kit:SetListSelection(row, selected, dimmed)
    row.marker:SetShown(selected)
    row:SetBackdropColor(unpack(selected and COLORS.selected or { 0, 0, 0, 0 }))
    if COLORS.controlEdge then row.listHover:SetAlpha((selected or dimmed) and 0 or 1) end
end

function Kit:Measure(text, size)
    return Theme:MeasureText(size or Theme.Font.body, text or "")
end

function Kit:RegisterKind(kind, factory)
    self.factories[kind] = factory
end

function Kit:Row(parent, index, kind)
    local pool = parent.rowPools[index] or {}
    parent.rowPools[index] = pool
    local previous = parent.rows[index]
    if previous and previous.controlType ~= kind then previous:Hide() end
    local row = pool[kind]
    if not row then
        local factory = self.factories[kind]
        if not factory then error("unknown settings row kind: " .. tostring(kind)) end
        row = factory(parent.content)
        pool[kind] = row
    end
    parent.rows[index] = row
    row.controlType = kind
    return row
end

-- The settings target that is currently on screen, after legacy aliases.
function Kit:CurrentTarget()
    return AccountView:NormalizeSettingsTarget(AccountView.settingsTargetPageID or "general")
end

-- Class-coloured "|cff…|r" fragment for one-line list rows.
function Kit:Colorize(text, color)
    local r, g, b = color[1] or 1, color[2] or 1, color[3] or 1
    return string.format("|cff%02x%02x%02x%s|r", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), tostring(text or ""))
end

-- Commits an edit box on Enter or focus loss, reverts on Escape.  Unchanged
-- text never saves or re-renders; invalid text stays editable and reports
-- through onError instead of silently reverting.
function Kit:BindCommit(input, getSaved, commit, validate, form, onError)
    local function ShowError(message)
        local edge = COLORS.controlEdge and (input:HasFocus() and COLORS.accent or COLORS.controlEdge)
        input:SetBackdropBorderColor(unpack(message and COLORS.danger or edge or COLORS.lineSoft))
        if onError then onError(message) end
    end
    ShowError(nil)
    local function Save(control)
        local text = control:GetText() or ""
        local ok, normalized, problem = true, text, nil
        if validate then ok, normalized, problem = validate(text) end
        if not ok then ShowError(problem or Core:Text("SETTINGS.FILTER_INVALID")); return end
        local saved = getSaved() or ""
        if normalized == saved then
            ShowError(nil)
            if text ~= normalized then control:SetText(normalized) end
            return
        end
        local committed, result = commit(normalized)
        if committed == false then ShowError(result); return end
        ShowError(nil)
        control:SetText(type(result) == "string" and result or normalized)
        if form then form:RefreshIfCurrent() end
    end
    input:SetScript("OnEnterPressed", function(control) Save(control); control:ClearFocus() end)
    input:SetScript("OnEditFocusLost", function(control) Save(control) end)
    input:SetScript("OnEscapePressed", function(control)
        control:SetText(getSaved() or "")
        ShowError(nil)
        control:ClearFocus()
    end)
end

---------------------------------------------------------------------------
-- Built-in row kinds
---------------------------------------------------------------------------
Kit:RegisterKind("heading", function(content)
    local text = AddText(content, "GameFontNormal", nil, COLORS.text)
    text:SetWordWrap(true)
    return text
end)

Kit:RegisterKind("check", function(content)
    return Theme:CreateCheckbox(content, "")
end)

Kit:RegisterKind("button", function(content)
    return CreateChromeButton(content, 100, Theme.Size.standard, "")
end)

Kit:RegisterKind("dropdown", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = AddText(row, "GameFontNormalSmall", nil, COLORS.muted)
    row.dropdown = Theme:CreateDropdown(row, 180, {})
    return row
end)

Kit:RegisterKind("slider", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = AddText(row, "GameFontNormalSmall", nil, COLORS.muted)
    row.slider = Theme:CreateValueSlider(row, 200, {})
    return row
end)

Kit:RegisterKind("input", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = AddText(row, "GameFontNormalSmall", nil, COLORS.muted)
    row.input = Theme:CreateInput(row, { width = 160, maxLetters = 64 })
    row.input:SetHeight(Theme.Size.standard)
    row.error = Theme:CreateText(row, Theme.Font.assist, COLORS.danger, "LEFT")
    row.error:Hide()
    return row
end)

Kit:RegisterKind("rule", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(1)
    row.line = Theme:CreatePixelRule(row, "horizontal", { color = COLORS.lineSoft })
    row.line:SetPoint("LEFT", 0, 0)
    row.line:SetPoint("RIGHT", 0, 0)
    return row
end)

-- A one-line table header: labels positioned by the caller.
Kit:RegisterKind("table-header", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.compact)
    row.labels = {}
    row.rule = Theme:CreatePixelRule(row, "horizontal", { color = COLORS.lineSoft })
    row.rule:SetPoint("BOTTOMLEFT", 0, 0)
    row.rule:SetPoint("BOTTOMRIGHT", 0, 0)
    return row
end)

-- A selectable list row (master list of a master-detail page).
Kit:RegisterKind("list-row", function(content)
    local row = CreateFrame("Button", nil, content, "BackdropTemplate")
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    row:SetHeight(Theme.Size.compact)
    row.marker = Theme:CreatePixelRule(row, "vertical", { color = COLORS.accent, pixels = 2 })
    row.marker:SetPoint("TOPLEFT", 0, -3)
    row.marker:SetPoint("BOTTOMLEFT", 0, 3)
    row.number = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "RIGHT")
    row.name = Theme:CreateText(row, Theme.Font.body, COLORS.text, "LEFT")
    row.meta = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "RIGHT")
    Kit:BindListHover(row)
    return row
end)

---------------------------------------------------------------------------
-- Form cursor
---------------------------------------------------------------------------
local Form = {}
Form.__index = Form
Kit.Form = Form

function Kit:Begin(parent, targetID)
    local root = { parent = parent, index = 0, anchors = {}, targetID = targetID }
    local form = setmetatable({ root = root, x0 = 2, width = math.max(1, (parent.content:GetWidth() or 600) - 4), y = 0 }, Form)
    return form
end

function Form:Take(kind)
    local root = self.root
    root.index = root.index + 1
    return Kit:Row(root.parent, root.index, kind)
end

function Form:At(row, x, y, width, height)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.x0 + (x or 0), -(y or self.y))
    if width then row:SetWidth(width) end
    if height then row:SetHeight(height) end
    row:Show()
    return row
end

function Form:Advance(height, gap)
    self.y = self.y + (height or 0) + (gap or Kit.GAP)
    self.controlEnd = gap == nil and self.y or nil
end

function Form:Space(height)
    self.y = self.y + (height or Theme.Space.xs)
end

function Form:Sub(x, width)
    return setmetatable({ root = self.root, x0 = self.x0 + (x or 0), width = math.max(1, width or self.width), y = self.y,
        labelWidth = self.labelWidth }, Form)
end

-- Renders independent sections side by side when every one keeps at least
-- `minWidth` (measured by the caller from its labels and controls); one
-- after another otherwise.  Each section is a complete semantic group
-- (heading, controls, notes) and never splits across columns.  Returns the
-- number of columns used.
function Form:Sections(minWidth, renderers)
    local list = {}
    for _, render in ipairs(renderers) do if render then list[#list + 1] = render end end
    local count, gap = #list, Theme.Space.lg
    if count < 2 or self.width < count * minWidth + (count - 1) * gap then
        for _, render in ipairs(list) do render(self) end
        return 1
    end
    local width = math.floor((self.width - (count - 1) * gap) / count)
    local top, subs = self.y, {}
    for index, render in ipairs(list) do
        local sub = self:Sub((index - 1) * (width + gap), width)
        sub.y = top
        render(sub)
        subs[index] = sub
    end
    self:Join(unpack(subs))
    return count
end

function Form:Join(...)
    for index = 1, select("#", ...) do
        local sub = select(index, ...)
        if sub and sub.y > self.y then self.y = sub.y end
    end
end

function Form:Anchor(key)
    if key then self.root.anchors[key] = self.y end
end

-- Aligns the controls of label/control rows that follow.  The label column
-- is the widest label plus a gap, but never so wide that the control would
-- drop below a usable width (the row then stacks instead).
function Form:LabelWidth(labels, minimumControl)
    local widest = 0
    for _, label in ipairs(labels or {}) do widest = math.max(widest, Kit:Measure(label, Theme.Font.assist)) end
    local width = widest + Kit.LABEL_GAP
    if width + (minimumControl or 140) > self.width then width = nil end
    self.labelWidth = width
    return width
end

function Form:RefreshIfCurrent()
    local parent, target = self.root.parent, self.root.targetID
    -- Losing focus while settings are being hidden must still commit an edit,
    -- but must not rebuild the page the user is in the middle of leaving.
    if parent:IsShown() and AccountView.activePageID == "settings" and Kit:CurrentTarget() == target then
        AccountView:RefreshPage()
    end
end

function Form:Heading(text, key, color)
    if self.y > 0 then self.y = self.y + (FOREVER and Theme.Space.xxs or Theme.Space.xs) end
    self:Anchor(key)
    local row = self:Take("heading")
    Theme:ApplyTextStyle(row, Theme.Font.body)
    row:SetWordWrap(true)
    row:SetText(text or "")
    row:SetTextColor(unpack(color or Kit.headingColor))
    self:At(row, 0, self.y, self.width)
    local height = math.max(Theme.Size.compact, row:GetStringHeight() or 0)
    row:SetHeight(height)
    self:Advance(height, Theme.Space.xxs)
    return row
end

function Form:Note(text, color)
    if FOREVER and self.controlEnd == self.y then
        self.y = self.y - Kit.GAP + Theme.Space.xxs
    end
    local row = self:Take("heading")
    Theme:ApplyTextStyle(row, Theme.Font.assist)
    row:SetWordWrap(true)
    row:SetText(text or "")
    row:SetTextColor(unpack(color or COLORS.muted))
    self:At(row, 0, self.y, self.width)
    local height = math.max(20, (row:GetStringHeight() or 0) + 4)
    row:SetHeight(height)
    self:Advance(height, Theme.Space.xxs)
    return row
end

function Form:Rule()
    local row = self:Take("rule")
    self:At(row, 0, self.y + Theme.Space.xxs, self.width, 1)
    self:Advance(1 + Theme.Space.xxs * 2, 0)
    return row
end

function Form:Check(label, checked, onChange, options)
    options = options or {}
    local row = self:Take(options.kind or "check")
    local enabled = options.disabled ~= true
    Kit:SetCheckEnabled(row, enabled, 0.55)
    row.label:SetWordWrap(true)
    row.label:SetWidth(math.max(40, self.width - 24))
    row.label:SetText(label or "")
    row:SetChecked(checked == true)
    row.settingKey = options.key
    row:SetScript("OnClick", function(control)
        if not control:IsEnabled() then return end
        control:SetChecked(not control:GetChecked())
        onChange(control:GetChecked())
        AccountView:RefreshPage()
    end)
    local height = math.max(Kit.ROW, (row.label:GetStringHeight() or 0) + 8)
    self:At(row, 0, self.y, self.width, height)
    self:Advance(height)
    return row
end

-- Short, related switches flow side by side and wrap as whole items (each
-- box keeps its label); one per line when the pane is narrow.
function Form:Checks(items)
    local x, placed = 0, {}
    for _, item in ipairs(items) do
        local row = self:Take("check")
        local width = math.min(self.width, Kit:Measure(item.label) + 28 + Theme.Space.md)
        if x > 0 and x + width > self.width then self:Advance(Kit.ROW); x = 0 end
        local enabled = item.disabled ~= true
        Kit:SetCheckEnabled(row, enabled, 0.55)
        row.label:SetWordWrap(false); row.label:SetWidth(math.max(1, width - 24)); row.label:SetText(item.label)
        row:SetChecked(item.checked == true)
        row.settingKey = item.key
        local onChange = item.onChange
        row:SetScript("OnClick", function(control)
            if not control:IsEnabled() then return end
            control:SetChecked(not control:GetChecked())
            onChange(control:GetChecked())
            AccountView:RefreshPage()
        end)
        self:At(row, x, self.y, width, Kit.ROW)
        x = x + width + Kit.GAP
        placed[#placed + 1] = row
    end
    if #placed > 0 then self:Advance(Kit.ROW) end
    return placed
end

-- Places a label and a control either side by side (aligned to the label
-- column) or stacked when they cannot share one line.
local function LabelLayout(form, row, label, controlWidth)
    local labelWidth = form.labelWidth or (Kit:Measure(label, Theme.Font.assist) + Kit.LABEL_GAP)
    local stacked = labelWidth + controlWidth > form.width
    row.label:SetText(label or "")
    row.label:SetWordWrap(false)
    row.label:ClearAllPoints()
    if stacked then
        row.label:SetPoint("TOPLEFT", 0, 0)
        row.label:SetWidth(form.width)
        row.label:SetHeight(20)
        return 0, -20, 20 + Kit.ROW, math.min(controlWidth, form.width)
    end
    row.label:SetPoint("TOPLEFT", 0, 0)
    row.label:SetWidth(math.max(1, labelWidth - Kit.LABEL_GAP))
    row.label:SetHeight(Kit.ROW)
    return labelWidth, 0, Kit.ROW, controlWidth
end

function Form:Dropdown(label, value, options, onChange, settings)
    settings = settings or {}
    local row = self:Take(settings.kind or "dropdown")
    local enabled = settings.disabled ~= true
    local optionWidth = 0
    for _, option in ipairs(options) do optionWidth = math.max(optionWidth, Kit:Measure(option.label)) end
    local width = math.max(settings.minWidth or 140, optionWidth + 40)
    if settings.maxWidth then width = math.min(width, settings.maxWidth) end
    local x, y, height, controlWidth = LabelLayout(self, row, label, width)
    row.dropdown:ClearAllPoints()
    row.dropdown:SetPoint("TOPLEFT", x, y)
    row.dropdown:SetSize(controlWidth, Kit.ROW)
    row.dropdown:SetEnabled(enabled)
    row.dropdown:SetState(enabled and "default" or "disabled")
    row.dropdown:SetOptions(options)
    row.dropdown:SetValue(value)
    row.dropdown:SetOnValueChanged(function(nextValue, option)
        onChange(nextValue, option)
        AccountView:RefreshPage()
    end)
    row:SetAlpha((enabled or COLORS.controlEdge) and 1 or 0.65)
    row.settingKey = settings.key
    self:At(row, 0, self.y, self.width, height)
    self:Advance(height)
    return row
end

function Form:Input(label, value, onCommit, settings)
    settings = settings or {}
    local row = self:Take("input")
    local width = settings.width or 160
    local x, y, height, controlWidth = LabelLayout(self, row, label, width)
    row.input:ClearAllPoints()
    row.input:SetPoint("TOPLEFT", x, y)
    row.input:SetSize(controlWidth, Kit.ROW)
    if row.input.placeholder then row.input.placeholder:SetText(settings.placeholder or "") end
    local saved = value or ""
    if not row.input:HasFocus() then row.input:SetText(saved) end
    if row.input.placeholder then row.input.placeholder:SetShown((row.input:GetText() or "") == "") end
    row.error:ClearAllPoints()
    row.error:SetPoint("LEFT", row.input, "RIGHT", Kit.GAP, 0)
    row.error:SetWidth(math.max(1, self.width - x - controlWidth - Kit.GAP))
    row.settingKey = settings.key
    Kit:BindCommit(row.input, function() return saved end, function(normalized)
        local committed, result = onCommit(normalized)
        if committed ~= false then saved = type(result) == "string" and result or normalized end
        return committed, result
    end, settings.validate, self, function(message)
        row.error:SetText(message or "")
        row.error:SetShown(message ~= nil)
    end)
    self:At(row, 0, self.y, self.width, height)
    self:Advance(height)
    return row
end

-- Label + horizontal value slider (Theme:CreateValueSlider).  settings:
-- min, max, step, format, key, onPreview(value) while dragging (live, no
-- page rebuild), maxWidth, kind (a registered row kind built like "slider";
-- Check / Dropdown accept the same `kind` option).  onCommit(value) runs once on release and then
-- re-renders the page.
function Form:Slider(label, value, onCommit, settings)
    settings = settings or {}
    local row = self:Take(settings.kind or "slider")
    local width = math.min(settings.maxWidth or 220, self.width)
    local x, y, height, controlWidth = LabelLayout(self, row, label, width)
    local slider = row.slider
    slider:ClearAllPoints()
    slider:SetPoint("TOPLEFT", x, y)
    slider:SetSize(controlWidth, Kit.ROW)
    slider:Configure({ min = settings.min, max = settings.max, step = settings.step, value = value, format = settings.format,
        onChange = settings.onPreview,
        onCommit = function(nextValue)
            onCommit(nextValue)
            AccountView:RefreshPage()
        end })
    row.settingKey = settings.key
    self:At(row, 0, self.y, self.width, height)
    self:Advance(height)
    return row
end

-- Ordinary buttons wrap. A right-aligned toolbar shares one row.
function Form:Buttons(items, rightAligned)
    local x, placed, widths = 0, {}, {}
    if rightAligned then
        local total, count = 0, 0
        for _, item in ipairs(items) do
            if item then
                local width = Kit:Measure(item.label) + Theme.Space.md
                widths[item], total, count = width, total + width, count + 1
            end
        end
        local available = self.width - math.max(0, count - 1) * Kit.GAP
        local scale = total > available and available / total or 1
        for item, width in pairs(widths) do widths[item] = width * scale end
        x = math.max(0, available - total)
    end
    for _, item in ipairs(items) do
        if item then
            local row = self:Take("button")
            local width = widths[item] or math.min(self.width, math.max(item.minWidth or 88, Kit:Measure(item.label) + 28))
            if not rightAligned and x > 0 and x + width > self.width then
                self:Advance(Kit.ROW)
                x = 0
            end
            row.kind = item.kind or "secondary"
            row:SetText(item.label)
            local enabled = item.disabled ~= true
            row:SetEnabled(enabled)
            row:EnableMouse(enabled)
            row:SetState(enabled and (item.selected and "selected" or "default") or "disabled")
            row.settingKey = item.key
            if item.hint then Theme:BindTooltip(row, item.label, { item.hint }) else Theme:ClearTooltip(row) end
            local onClick = item.onClick
            row:SetScript("OnClick", function(control)
                if control.state == "disabled" then return end
                onClick(control)
            end)
            self:At(row, x, self.y, width, Kit.ROW)
            x = x + width + Kit.GAP
            placed[#placed + 1] = row
        end
    end
    if #placed > 0 then self:Advance(Kit.ROW) end
    return placed
end

-- Simple pager under a list.  Returns the clamped page.
function Form:Pager(page, total, onChange)
    if total <= 1 then return 1 end
    page = math.max(1, math.min(page, total))
    self:Buttons({
        { label = Core:Text("SETTINGS.PAGE_PREV"), disabled = page <= 1, onClick = function() onChange(page - 1) end, key = "page-prev", minWidth = 64 },
        { label = Core:Text("SETTINGS.PAGE_NEXT"), disabled = page >= total, onClick = function() onChange(page + 1) end, key = "page-next", minWidth = 64 },
    })
    self:Note(Core:Text("SETTINGS.PAGE_STATUS", page, total))
    return page
end

-- Hides every pooled row the page did not use and publishes the measured
-- content height (stale pooled frames must never extend the scroll range).
function Kit:Finish(form)
    local root = form.root
    local parent = root.parent
    for stale = root.index + 1, #parent.rows do
        local row = parent.rows[stale]
        for _, key in ipairs({ "dropdown", "sort" }) do
            local control = row[key]
            if control and control.menu then control.menu:Hide() end
        end
        if row.choice and row.choice.dropdown and row.choice.dropdown.menu then row.choice.dropdown.menu:Hide() end
        row:Hide()
    end
    local height = form.y + 8
    parent.settingsContentHeight = height
    parent.content:SetHeight(math.max(height, parent.scroll:GetHeight() or 1))
    parent.scroll:SetContentHeight(height)
    return height
end
