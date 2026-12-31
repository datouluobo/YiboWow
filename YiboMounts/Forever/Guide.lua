local _, NS = ...
local Guide, Core = NS.Guide, _G.YiboCore
local theme = Core and Core.UITheme
local columns = { "total", "collected", "uncollected", "unknown" }
local icon = "Interface\\AddOns\\YiboMounts\\Media\\YiboMountsIcon"

local function place(control, parent, x, y, width, height)
    control:ClearAllPoints()
    control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    control:SetSize(math.max(1, width), height)
end

local function text(parent, align)
    local label = theme:CreateText(parent, theme.Font.body, theme.Colors.text, align or "LEFT")
    label:SetWordWrap(false)
    return label
end

function Guide:CloseMenus()
    for _, box in ipairs(self.boxes) do box.menu:Hide() end
end

local function createFilter(parent, group)
    local options = {}
    for _, key in ipairs(Guide.options[group]) do
        options[#options + 1] = {
            title = Guide:Label(group, key),
            isSelected = function() return Guide.filter[group][key] == true end,
            setSelected = function(value) Guide.filter[group][key] = value or nil end,
        }
    end
    local box = theme:CreateMultiSelectDropdown(parent, 132, options)
    box.label:SetWordWrap(false)
    box:SetSummary(NS:L("GUIDE_" .. group:upper()))
    box:SetOnSelectionChanged(function() Guide.offsets.book = 0; Guide:Draw() end)
    local menu = box.menu
    menu:SetClampedToScreen(true)
    menu:HookScript("OnShow", function(control)
        Guide.search:ClearFocus()
        box:SetText(box.guideCaption)
        control:SetWidth(math.max(196, box:GetWidth()))
        pcall(control.RegisterEvent, control, "GLOBAL_MOUSE_DOWN")
        if control.EnableKeyboard and control.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
            control:EnableKeyboard(true)
            control:SetPropagateKeyboardInput(true)
        end
    end)
    menu:HookScript("OnHide", function(control) pcall(control.UnregisterEvent, control, "GLOBAL_MOUSE_DOWN") end)
    menu:HookScript("OnEvent", function(control, event)
        if event == "GLOBAL_MOUSE_DOWN" and not control:IsMouseOver() and not box:IsMouseOver() then control:Hide() end
    end)
    menu:HookScript("OnKeyDown", function(control, key)
        if InCombatLockdown and InCombatLockdown() then control:Hide(); return end
        if control.SetPropagateKeyboardInput then control:SetPropagateKeyboardInput(key ~= "ESCAPE") end
        if key == "ESCAPE" then control:Hide() end
    end)
    return box
end

function Guide:Create(parent)
    self:Snapshot()
    self.parent, self.boxes, self.slots, self.lines = parent, {}, {}, {}
    self.tabs = theme:CreateBusinessTabs(parent, {
        { id = "book", title = NS:L("SETTINGS_TITLE") }, { id = "stats", title = NS:L("GUIDE_STATS") },
    }, function(tab)
        self:CloseMenus()
        self.tab = tab
        self:Draw()
    end)
    self.back = theme:CreateButton(parent, 120, "")
    self.back:SetScript("OnClick", function()
        self:CloseMenus()
        if self.detail then self.detail = nil
        elseif self.saved then
            self.filter, self.offsets.book, self.focus = self.saved.filter, self.saved.offset, self.saved.focus
            self.saved = nil
        else self.tab, self.drilled = "stats", false end
        self:Draw()
    end)
    self.tools = CreateFrame("Frame", nil, parent)
    local function setQuery(value)
        if self.filter.query == value then return end
        self.filter.query, self.offsets.book = value, 0
        self:Draw()
    end
    self.search = theme:CreateInput(self.tools, { clearable = true, placeholder = NS:L("GUIDE_SEARCH"),
        OnChanged = setQuery,
        clearButtonOptions = { OnClear = function() setQuery("") end } })
    for i, group in ipairs(self.dimensions) do self.boxes[i] = createFilter(self.tools, group) end
    self.reset = theme:CreateButton(self.tools, 72, NS:L("GUIDE_RESET"))
    self.reset:SetScript("OnClick", function() self:CloseMenus(); self:Reset(); self:Draw() end)
    self.summary = text(parent)
    self.scroll = theme:CreateScrollFrame(parent)
    self.body = CreateFrame("Frame", nil, self.scroll)
    self.body:SetSize(1, 1)
    self.scroll:SetScrollChild(self.body)
    self.description = text(self.body)
    self.description:SetWordWrap(true)
    self.description:SetJustifyV("TOP")
    self.scroll:HookScript("OnVerticalScroll", function(_, y)
        if not self.drawing and self.mode then self.offsets[self.mode] = y; self:BindGrid() end
    end)
    parent:HookScript("OnHide", function()
        self.visible = false
        self:CloseMenus()
        self:Release()
        self.snapshot = nil
    end)
end

function Guide:DrawTools(width, top)
    local h = theme.Size.standard
    place(self.tools, self.parent, self.inset, top, width, h)
    local w = math.max(80, math.min(144, math.floor((width - 270) / 3)))
    local x = width - 76 - (w + 5) * 3
    place(self.search, self.tools, 0, 0, x - 5, h)
    self.search:SetValue(self.filter.query)
    local selected = {}
    for i, box in ipairs(self.boxes) do
        place(box, self.tools, x, 0, w, h)
        box:RefreshSummary()
        x = x + w + 5
        local group = self.dimensions[i]
        local n = 0
        for _, key in ipairs(self.options[group]) do
            if self.filter[group][key] then
                n = n + 1
                selected[#selected + 1] = { group = group, key = key, title = self:Label(group, key) }
            end
        end
        box.guideCaption = NS:L("GUIDE_" .. group:upper()) .. (n > 0 and (" " .. n) or "")
        box:SetText(box.guideCaption)
        box:SetState(n > 0 and "selected" or "default")
    end
    place(self.reset, self.tools, width - 76, 0, 76, h)
    local count = #self.results
    local label = string.format(NS:L("GUIDE_COUNT"), count, #self.snapshot.rows)
    if count == 0 then label = label .. "   " .. NS:L("GUIDE_EMPTY") end
    local ink = theme.Colors.text
    local number = string.format("|cff%02x%02x%02x", math.floor(ink[1] * 255 + 0.5),
        math.floor(ink[2] * 255 + 0.5), math.floor(ink[3] * 255 + 0.5))
    local styled = label:gsub("%d+", number .. "%0|r", 2)
    self.summary:SetText(styled)
    self.chips = self.chips or {}
    for _, chip in ipairs(self.chips) do chip:Hide() end
    x = theme:MeasureText(theme.Font.body, label) + 14
    for i, item in ipairs(selected) do
        local title = item.title .. " ×"
        local size = theme:MeasureText(theme.Font.body, title) + 14
        if x + size > width then break end
        local chip = self.chips[i] or theme:CreateButton(self.tools, size, "", "secondary")
        self.chips[i] = chip
        place(chip, self.tools, x, h + 5, size, 22)
        chip:SetText(title)
        chip:SetScript("OnClick", function()
            self.filter[item.group][item.key] = nil
            self.offsets.book = 0
            self:Draw()
        end)
        chip:Show()
        x = x + size + 4
    end
end

local function drill(item, key)
    Guide:Reset()
    for group, values in pairs(item.filter) do
        for value in pairs(values) do Guide.filter[group][value] = true end
    end
    if key ~= "total" then Guide.filter.states[key] = true end
    Guide.tab, Guide.detail, Guide.drilled = "book", nil, true
    Guide:Draw()
end

function Guide:DrawStats(width, rows)
    local cell = math.floor(width * 0.145)
    local left = width - 5 * cell
    for index, item in ipairs(rows) do
        local line = self.lines[index]
        if not line then
            line = { title = theme:CreateButton(self.body, 1, ""), ratio = text(self.body, "CENTER"), cells = {} }
            for i = 1, 4 do line.cells[i] = theme:CreateButton(self.body, 1, "", "secondary") end
            self.lines[index] = line
        end
        local y, section = (index - 1) * 32, not item.header and not item.counts
        place(line.title, self.body, 0, y, section and width or left - 3, 29)
        line.title:SetText((section and (self.collapsed[item.group] and "+  " or "-  ") or "") .. item.title)
        line.title:SetScript("OnClick", function()
            if section then self.collapsed[item.group] = not self.collapsed[item.group]; self:Draw()
            elseif item.counts then drill(item, "total") end
        end)
        local colors = theme.Colors
        line.title.label:SetTextColor(unpack(section and colors.accent or item.header and colors.muted or colors.text))
        line.title:Show()
        if not section then
            line.item = item
            for i, key in ipairs(columns) do
                local button = line.cells[i]
                place(button, self.body, left + (i - 1) * cell, y, cell - 3, 29)
                button:SetText(item.header and self:Label("states", key) or tostring(item.counts[key]))
                button.label:SetTextColor(unpack((item.header or item.counts[key] == 0) and colors.muted or self:StateColor(key)))
                button:SetScript("OnClick", function() if item.counts then drill(item, key) end end)
                button:Show()
            end
            place(line.ratio, self.body, left + cell * 4, y, cell, 29)
            line.ratio:SetText(item.header and NS:L("GUIDE_RATIO") or (item.counts.total == 0 and "—" or
                string.format("%.1f%%", 100 * item.counts.collected / item.counts.total)))
            line.ratio:SetTextColor(unpack((item.header or item.counts.total == 0) and colors.muted or colors.text))
            line.ratio:Show()
        end
    end
    return #rows * 32
end

function Guide:Draw()
    if not self.visible or self.drawing then return end
    self.drawing = true
    local snapshot = self:Snapshot()
    local inset, width = self.inset, self.width - self.inset * 2
    local mode = self.tab == "stats" and "stats" or self.detail and "detail" or "book"
    self.mode = mode
    if mode ~= "book" then self:CloseMenus(); self:Release() end
    for _, line in ipairs(self.lines) do
        line.title:Hide(); line.ratio:Hide(); line.item = nil
        for _, button in ipairs(line.cells) do button:Hide() end
    end
    self.description:Hide()
    self.tabs:Show()
    self.tabs:SetActive(self.tab)
    self.tools:SetShown(mode == "book")
    local top = inset + self.tabs:GetHeight() + 6
    place(self.back, self.parent, inset + width - 144, inset, 144, theme.Size.action)
    self.back:SetShown(mode == "detail" or mode == "book" and (self.saved or self.drilled) and true or false)
    self.back:SetText(NS:L(mode == "detail" and "GUIDE_BACK" or self.saved and "GUIDE_RESTORE" or "GUIDE_STATS"))
    local toolsTop = top
    if mode == "book" then top = top + theme.Size.standard + 2 end
    local viewport = math.max(1, self.height - top - 30 - inset)
    -- Fixed-size viewport: Core only adjusts right anchors, not SetSize.
    local function widthFor(contentHeight)
        if viewport > 1 and contentHeight > viewport + 1 then return width - theme.Geometry.scrollbarGutter end
        return width
    end
    local height, bodyWidth, totals = 1, width, snapshot.totals
    if mode == "book" then
        height, bodyWidth = self:GridHeight(width, widthFor)
        self:DrawTools(width, toolsTop)
    elseif mode == "stats" then
        local rows = self:Breakdown()
        table.insert(rows, 1, { title = NS:L("GUIDE_CATEGORY"), header = true })
        bodyWidth = widthFor(#rows * 32)
        height = self:DrawStats(bodyWidth, rows)
        self.summary:SetText(NS:L("GUIDE_NOTE"))
    else
        local row = snapshot.byID[self.detail]
        self.summary:SetText(row and row.name or "")
        self.description:SetWidth(bodyWidth)
        local standing = row and self:Standing(row)
        self.description:SetText(row and ((standing and (standing .. "\n") or "") .. row.detail) or NS:L("GUIDE_MISSING"))
        self.description:Show()
        height = math.ceil(self.description:GetStringHeight()) + 16
        bodyWidth = widthFor(height)
        if bodyWidth < width then
            self.description:SetWidth(bodyWidth)
            height = math.ceil(self.description:GetStringHeight()) + 16
        end
        place(self.description, self.body, 0, 0, bodyWidth, height)
    end
    if totals.total == 0 then self.summary:SetText(NS:L("GUIDE_MISSING")) end
    local summaryColor = mode == "detail" and snapshot.byID[self.detail] and theme.Colors.accent
        or theme.Colors.muted
    self.summary:SetTextColor(unpack(summaryColor))
    place(self.summary, self.parent, inset, top, width, 28)
    top = top + 30
    self.scroll:Show()
    place(self.scroll, self.parent, inset, top, bodyWidth, viewport)
    self.body:SetSize(bodyWidth, height)
    self.scroll:SetContentHeight(height)
    self.scroll:SetVerticalScroll(math.min(self.offsets[mode] or 0, math.max(0, height - viewport)))
    self.drawing = false
    self:BindGrid()
end

function Guide:Refresh(parent, context)
    self.visible = true
    self.inset = theme.Geometry.mainInset
    self.width = context.surfaceAvailableWidth or parent:GetWidth()
    self.height = context.surfaceAvailableHeight or parent:GetHeight()
    self:Draw()
end

function Guide:Supported()
    return Core:HasCapability("account-view", 2) and Core:HasCapability("account-entry", 2)
        and Core:HasCapability("settings-workbench", 2) and Core:HasCapability("basic-input", 1)
        and Core.Entry.RegisterBusinessEntry and Core.AccountView.RegisterPage and Core.AccountView.NotifyPageChanged
        and Core.AccountView.Toggle and theme.CreateMultiSelectDropdown and theme.CreateInput and theme.CreateBusinessTabs
        and theme.CreateScrollFrame and theme.CreateButton and theme.CreateText
end

function Guide:Register(settings)
    if not self.page then
        local page, err = Core.AccountView:RegisterPage(NS.NAME, {
            id = self.id, title = settings.title, icon = icon, settings = settings,
            defaultEnabled = true, previewEnabled = false, characterFilter = false,
            ShowScopeBar = function() return false end,
            Create = function(parent) self:Create(parent) end,
            Refresh = function(parent, context) self:Refresh(parent, context) end,
        })
        if not page then return nil, err end
        self.page = page
    end
    return Core.Entry:RegisterBusinessEntry(NS.NAME, {
        id = NS.NAME, pageID = self.id, brokerName = NS.NAME, text = settings.title, icon = icon,
        defaultChannels = { minimap = false, broker = false, builtinBar = false },
    })
end
