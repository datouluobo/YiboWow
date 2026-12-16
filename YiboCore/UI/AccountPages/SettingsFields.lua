-- Core settings page 字段与悬停 (settings-workbench:2).
-- The page list opens field checklists or shared row/column layout settings.
-- Hover switches retain their stored choice while the main field is hidden.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local Settings = Helpers.Settings
local Kit = AccountView._settingsKit

local BOX = 16
local GRIP = 19
local FIELD_NAME_X = GRIP + Theme.Space.xxs
local LIST_MIN, LIST_MAX, DETAIL_MIN = 168, 280, 280
local PANE_GAP = Theme.Space.lg
local LAYOUTS_ID = "core:fields-layouts"

Kit:RegisterKind("fields-divider", function(content)
    local row = CreateFrame("Frame", nil, content)
    row.line = Theme:CreatePixelRule(row, "vertical", { color = COLORS.lineSoft })
    row.line:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    return row
end)

local function Divider(form, x, top, bottom, key)
    local row = form:Take("fields-divider")
    row.settingKey = key
    form:At(row, x, top, 1, bottom - top)
end

Kit:RegisterKind("choice-row", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    row.label:SetWordWrap(false)
    row.choice = Theme:CreateAdaptiveChoice(row, { dropdownMinWidth = 140, dropdownMaxWidth = 280 })
    return row
end)

local function PaintGrip(grip, dragging)
    grip:SetBackdropColor(unpack(dragging and COLORS.selected or COLORS.chrome))
    grip:SetBackdropBorderColor(unpack(dragging and COLORS.accent or COLORS.lineSoft))
    for _, bar in ipairs(grip.bars) do
        bar:SetColorTexture(unpack(dragging and COLORS.accent or COLORS.muted))
    end
end

Kit:RegisterKind("field-row", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.compact)
    row.title = Theme:CreateText(row, Theme.Font.body, COLORS.text, "LEFT")
    row.title:SetWordWrap(false)
    row.main = Theme:CreateCheckbox(row, ""); row.main.label:Hide()
    row.hover = Theme:CreateCheckbox(row, ""); row.hover.label:Hide()
    row.mainDash = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "CENTER")
    row.hoverDash = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "CENTER")
    row.grip = CreateFrame("Button", nil, row, "BackdropTemplate")
    row.grip:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.grip:SetSize(GRIP, 22)
    row.grip:EnableMouse(true)
    row.grip:RegisterForDrag("LeftButton")
    Theme:ApplyPixelBackdrop(row.grip)
    row.grip.bars = {}
    for y = -4, 4, 4 do
        local bar = Theme:CreatePixelRule(row.grip, "horizontal", { pixels = 2 })
        bar:SetWidth(10)
        bar:SetPoint("CENTER", 0, y)
        row.grip.bars[#row.grip.bars + 1] = bar
    end
    local highlight = row.grip:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 0.16)
    row.grip:SetHighlightTexture(highlight)
    PaintGrip(row.grip, false)
    row.insertion = Theme:CreatePixelRule(row, "horizontal", { color = COLORS.accent, pixels = 2 })
    row.insertion:Hide()
    row:EnableMouse(true)
    return row
end)

---------------------------------------------------------------------------
-- Field model: one shape for Character Archive and business pages.
---------------------------------------------------------------------------
local function ArchiveModel()
    local archive = Helpers.ArchiveSettings()
    local items = {}
    for _, field in ipairs(Core.Fields:GetByConsumer("character-archive")) do
        local current = field
        items[#items + 1] = {
            id = current.id, title = current.title, group = current.group, orderable = current.id ~= "character.identity",
            GetMain = function() return Helpers.ArchiveFieldVisible(current, false) end,
            SetMain = function(value) archive.fields[current.id] = value == true end,
            GetHover = function() return Helpers.ArchiveFieldVisible(current, true) end,
            SetHover = function(value) archive.previewFields[current.id] = value == true end,
        }
    end
    return {
        id = "characters", title = Core:Text("CORE.CHARACTER_ARCHIVE"), items = items, hoverEnabled = true, orderEnabled = true,
        Reset = function()
            AccountView:ResetFieldOrder("characters")
            for key in pairs(archive.fields) do archive.fields[key] = nil end
            for key in pairs(archive.previewFields) do archive.previewFields[key] = nil end
            archive.preferences.pvpMode = nil
        end,
    }
end

local function PageModel(page)
    local supportsOrder = AccountView:SupportsFieldOrder(page)
    if supportsOrder and page.GetFieldOrderDefinitions then
        return {
            id = page.id, title = page.title, viewModes = page.viewModes, orderOnly = true, orderEnabled = true,
            items = AccountView:GetFieldDefinitions(page.id, true),
            Reset = function() AccountView:ResetFieldOrder(page.id) end,
        }
    end
    local hoverEnabled = page.previewEnabled and type(page.SetPreviewFieldVisible) == "function"
    local items = {}
    local function HoverGetter(field)
        return function() return Helpers.GetPreviewFieldVisible(page, field) end
    end
    local function HoverSetter(field)
        return function(value) page.SetPreviewFieldVisible(field.id, value == true) end
    end
    for _, field in ipairs(AccountView:GetFieldDefinitions(page.id)) do
        local current = field
        local item = {
            id = current.id, title = current.title, group = current.group, defaultVisible = current.defaultVisible,
            orderable = supportsOrder == true and current.orderable ~= false,
            defaultPreviewVisible = current.defaultPreviewVisible,
            GetMain = function() return AccountView:GetFieldVisible(page.id, current) end,
            SetMain = function(value)
                local fields = Settings().fields
                fields[page.id] = fields[page.id] or {}
                fields[page.id][current.id] = value == true
            end,
        }
        if hoverEnabled and current.preview ~= false then item.GetHover, item.SetHover = HoverGetter(current), HoverSetter(current) end
        items[#items + 1] = item
    end
    -- Fields the page only offers in hover: no main-table column to follow.
    if hoverEnabled and type(page.GetPreviewFieldDefinitions) == "function" then
        local ok, extra = pcall(page.GetPreviewFieldDefinitions)
        for _, field in ipairs(ok and type(extra) == "table" and extra or {}) do
            if type(field) == "table" and type(field.id) == "string" and type(field.title) == "string" then
                items[#items + 1] = { id = field.id, title = field.title, group = field.group, hoverOnly = true,
                    orderable = supportsOrder == true and field.orderable ~= false,
                    defaultPreviewVisible = field.defaultPreviewVisible,
                    GetHover = HoverGetter(field), SetHover = HoverSetter(field) }
            end
        end
    end
    return {
        id = page.id, title = page.title, page = page, items = items, hoverEnabled = hoverEnabled,
        viewModes = page.viewModes, orderEnabled = supportsOrder,
        Reset = function()
            AccountView:ResetFieldOrder(page.id)
            Settings().fields[page.id] = nil
            -- Core does not own business hover storage: pages may supply
            -- ResetPreviewFields(); otherwise declared defaults are applied.
            if type(page.ResetPreviewFields) == "function" then
                pcall(page.ResetPreviewFields)
            elseif hoverEnabled then
                for _, item in ipairs(items) do
                    if item.SetHover and item.defaultPreviewVisible ~= nil then item.SetHover(item.defaultPreviewVisible == true) end
                end
            end
        end,
    }
end

local function Models()
    local models, layouts = { ArchiveModel() }, {}
    local pages = {}
    for _, page in ipairs(AccountView._pageOrder) do
        if not page.internal then pages[#pages + 1] = page end
    end
    table.sort(pages, function(left, right)
        if left.addonName ~= right.addonName then return tostring(left.addonName) < tostring(right.addonName) end
        return left.id < right.id
    end)
    for _, page in ipairs(pages) do
        local model = PageModel(page)
        if #model.items > 0 then models[#models + 1] = model end
        if model.viewModes then layouts[#layouts + 1] = model end
    end
    if #layouts > 0 then
        table.insert(models, 1, { id = LAYOUTS_ID, title = Core:Text("SETTINGS.FIELDS_LAYOUTS"), layouts = layouts })
    end
    return models
end

local function EffectiveHover(item)
    if not item.GetHover then return false end
    return item.GetHover() and (item.hoverOnly or item.GetMain())
end

local function Counts(model)
    local main, total, hover = 0, 0, 0
    for _, item in ipairs(model.items) do
        if not item.hoverOnly then
            total = total + 1
            if item.GetMain() then main = main + 1 end
        end
        if EffectiveHover(item) then hover = hover + 1 end
    end
    return main, total, hover
end

local function MetaText(model)
    if model.layouts or model.orderOnly then return "" end
    local main, total, hover = Counts(model)
    if not model.hoverEnabled then return Core:Text("SETTINGS.FIELDS_META_MAIN", main, total) end
    return Core:Text("SETTINGS.FIELDS_META", main, total, hover)
end

local function State(parent)
    parent.fieldsState = parent.fieldsState or { selected = nil, group = "all" }
    return parent.fieldsState
end

---------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------
local function ChoiceRow(form, label, options, value, onSelect, key)
    local row = form:Take("choice-row")
    local labelWidth = Kit:Measure(label, Theme.Font.assist) + Kit.LABEL_GAP
    row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 0, 0)
    row.label:SetWidth(labelWidth - Kit.LABEL_GAP); row.label:SetHeight(Kit.ROW); row.label:SetText(label)
    row.choice:SetOptions(options); row.choice:SetValue(value)
    row.choice:SetOnValueChanged(function(nextValue, option) onSelect(nextValue, option); AccountView:RefreshPage() end)
    local available = form.width - labelWidth
    local stacked = available < 140
    row.choice:ClearAllPoints()
    local _, _, height
    if stacked then
        row.label:SetHeight(20)
        row.choice:SetPoint("TOPLEFT", 0, -20)
        _, _, height = row.choice:Layout(form.width)
        height = 20 + height
    else
        row.choice:SetPoint("TOPLEFT", labelWidth, 0)
        _, _, height = row.choice:Layout(available)
    end
    row.settingKey = key
    row:Show(); row.choice:Show()
    form:At(row, 0, form.y, form.width, height)
    form:Advance(height)
    return row
end

-- One checklist cell is "field name | 主表 | 悬停" as a single semantic group.
-- The checklist flows those cells into as many columns as the measured pane
-- width allows: the title part is the widest visible field name (capped, the
-- tooltip keeps the full name), the switch parts are their measured headers.
local TITLE_CAP = 200
local COLUMN_GAP = Theme.Space.lg
local SWITCH_PAD = 10     -- around a centred checkbox inside a flowed cell

local function CellMetrics(model, items)
    local mainWidth = model.orderOnly and 0 or (math.max(BOX, Kit:Measure(Core:Text("CORE.TABLE"), Theme.Font.assist)) + SWITCH_PAD)
    local hoverWidth = model.hoverEnabled and (math.max(BOX, Kit:Measure(Core:Text("CORE.HOVER"), Theme.Font.assist)) + SWITCH_PAD) or 0
    local titleWidth = Kit:Measure(Core:Text("SETTINGS.FIELDS_COL_FIELD"), Theme.Font.assist)
    for _, item in ipairs(items) do titleWidth = math.max(titleWidth, Kit:Measure(item.title)) end
    titleWidth = math.min(TITLE_CAP, titleWidth + Kit.GAP)
    return titleWidth + GRIP, mainWidth, hoverWidth
end

-- Column count for `count` cells of the measured metrics in `width`.
-- Never more columns than cells; extra width is shared by the columns so
-- names get room before the right side is left empty.
local function FlowLayout(width, count, titleWidth, mainWidth, hoverWidth)
    local cell = titleWidth + mainWidth + hoverWidth
    local columns = math.max(1, math.floor((width + COLUMN_GAP) / (cell + COLUMN_GAP)))
    columns = math.min(columns, math.max(1, count))
    local columnWidth = columns == 1 and width or math.floor((width - COLUMN_GAP * (columns - 1)) / columns)
    local title = math.max(1, columnWidth - mainWidth - hoverWidth)
    return columns, columnWidth, {
        title = title, main = { x = title, width = mainWidth },
        hover = { x = title + mainWidth, width = hoverWidth }, total = columnWidth,
    }
end
AccountView._internal.FieldsFlowLayout = FlowLayout

-- One header strip with "字段 | 主表 | 悬停" repeated over every flow column.
local function ChecklistHeader(form, columns, model, count, columnWidth)
    local row = form:Take("table-header")
    local labels = {}
    for column = 1, count do
        local x = (column - 1) * (columnWidth + COLUMN_GAP)
        labels[#labels + 1] = { Core:Text("SETTINGS.FIELDS_COL_FIELD"), x + FIELD_NAME_X,
            math.max(1, columns.title - FIELD_NAME_X), "LEFT" }
        if not model.orderOnly then labels[#labels + 1] = { Core:Text("CORE.TABLE"), x + columns.main.x, columns.main.width, "CENTER" } end
        if model.hoverEnabled then labels[#labels + 1] = { Core:Text("CORE.HOVER"), x + columns.hover.x, columns.hover.width, "CENTER" } end
    end
    for index, item in ipairs(labels) do
        local label = row.labels[index] or Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
        row.labels[index] = label
        label:ClearAllPoints(); label:SetPoint("LEFT", item[2], 0); label:SetWidth(item[3])
        label:SetJustifyH(item[4]); label:SetWordWrap(false); label:SetText(item[1]); label:Show()
    end
    for index = #labels + 1, #row.labels do row.labels[index]:Hide() end
    row.settingKey = "fields.header"
    row.flowColumns = count
    form:At(row, 0, form.y, count * columnWidth + (count - 1) * COLUMN_GAP, Theme.Size.compact)
    form:Advance(Theme.Size.compact, Theme.Space.xxs)
end

local function PlaceBox(box, column)
    box:ClearAllPoints()
    box:SetPoint("LEFT", column.x + math.floor((column.width - BOX) / 2), 0)
    box:SetSize(BOX, Theme.Size.compact)
end

local function Dash(text, column)
    text:ClearAllPoints(); text:SetPoint("LEFT", column.x, 0); text:SetWidth(column.width)
    text:SetText("—"); text:Show()
end

local function FieldRow(form, item, columns, model, x, y)
    local row = form:Take("field-row")
    row.fieldID, row.pageID = item.id, model.id
    row.settingKey = "fields:" .. model.id .. ":" .. item.id
    row.title:ClearAllPoints(); row.title:SetPoint("LEFT", FIELD_NAME_X, 0)
    row.title:SetWidth(math.max(1, columns.title - GRIP - Kit.GAP))
    row.title:SetText(item.title)
    Theme:BindTooltip(row, item.title, item.hoverOnly and { Core:Text("SETTINGS.FIELDS_HOVER_ONLY") } or nil)
    row.mainDash:Hide(); row.hoverDash:Hide()
    local mainOn = model.orderOnly or item.hoverOnly or item.GetMain()
    if model.orderOnly then
        row.main:Hide()
    elseif item.hoverOnly then
        row.main:Hide(); Dash(row.mainDash, columns.main)
    else
        PlaceBox(row.main, columns.main)
        row.main:SetChecked(mainOn); row.main:SetEnabled(true); row.main:SetAlpha(1)
        row.main:SetScript("OnClick", function(control)
            item.SetMain(not control:GetChecked())
            AccountView:RefreshPage()
        end)
        row.main:Show()
    end
    if not model.hoverEnabled then
        row.hover:Hide()
    elseif not item.GetHover then
        row.hover:Hide(); Dash(row.hoverDash, columns.hover)
    else
        PlaceBox(row.hover, columns.hover)
        -- Disabled while the main column is off; the stored choice is kept
        -- and shows again (checked) when the field returns to the table.
        row.hover:SetChecked(item.GetHover())
        row.hover:SetEnabled(mainOn)
        row.hover:SetAlpha(mainOn and 1 or 0.4)
        row.hover:SetScript("OnClick", function(control)
            if not control:IsEnabled() then return end
            item.SetHover(not control:GetChecked())
            AccountView:RefreshPage()
        end)
        row.hover:Show()
    end
    row.title:SetTextColor(unpack(mainOn and COLORS.text or COLORS.muted))
    row.fieldX, row.fieldY = form.x0 + x, y
    form:At(row, x or 0, y or form.y, columns.total, Kit.LIST_ROW)
    return row
end

-- Group heading inside the checklist ("全部" view of a grouped page).
Kit:RegisterKind("field-group", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(20)
    row.label = Theme:CreateText(row, Theme.Font.assist, COLORS.accent, "LEFT")
    row.label:SetPoint("LEFT", 0, 0)
    row.label:SetWordWrap(false)
    return row
end)

-- Splits the visible items into consecutive group runs, keeping item order.
-- Group headings appear only when the page has two or more groups and the
-- filter shows all of them.
local function GroupRuns(items, showHeadings)
    local runs, run = {}, nil
    for _, item in ipairs(items) do
        local key = showHeadings and type(item.group) == "string" and item.group ~= "" and item.group or ""
        if not run or run.key ~= key then
            run = { key = key, title = key ~= "" and key or nil, items = {} }
            runs[#runs + 1] = run
        end
        run.items[#run.items + 1] = item
    end
    return runs
end

local function BindFieldDrag(form, model, items, rows)
    local parent = form.root.parent
    local scroll = parent.scroll
    local source, target, after
    local sortable, targets = {}, {}
    for index, row in ipairs(rows) do
        if items[index].orderable ~= false then
            sortable[#sortable + 1] = items[index]
            targets[#targets + 1] = row
        end
    end
    local function SetTarget(row, below)
        if row == target and below == after then return end
        if target then target.insertion:Hide() end
        target, after = row, below
        if not row then return end
        local edge = after and "BOTTOM" or "TOP"
        row.insertion:ClearAllPoints()
        row.insertion:SetPoint(edge .. "LEFT", row, edge .. "LEFT", 0, 0)
        row.insertion:SetPoint(edge .. "RIGHT", row, edge .. "RIGHT", 0, 0)
        row.insertion:Show()
    end
    local function Update(elapsed)
        local scale = scroll:GetEffectiveScale()
        local x, y = Core.Client:ReadCursorPosition()
        if not (x and y and scale and scale > 0) then SetTarget(); return end
        x, y = x / scale, y / scale
        local left, right, top, bottom = scroll:GetLeft(), scroll:GetRight(), scroll:GetTop(), scroll:GetBottom()
        if not (left and right and top and bottom) or x < left or x > right or y < bottom or y > top then
            SetTarget()
            return
        end
        if elapsed then
            local delta = y > top - 18 and -1 or (y < bottom + 18 and 1 or 0)
            if delta ~= 0 then
                local range = scroll.scrollRange or scroll:GetVerticalScrollRange() or 0
                scroll:SetVerticalScroll(math.max(0, math.min(range,
                    scroll:GetVerticalScroll() + delta * elapsed * 240)))
            end
        end
        local columnX, contentY = x - left, top - y + scroll:GetVerticalScroll()
        for _, row in ipairs(targets) do
            local offset = contentY - row.fieldY
            if row ~= source and row:IsVisible()
                and columnX >= row.fieldX and columnX <= row.fieldX + row:GetWidth()
                and offset >= -1 and offset <= row:GetHeight() + 1 then
                SetTarget(row, offset > row:GetHeight() / 2)
                return
            end
        end
        SetTarget()
    end
    local function Cancel()
        if not source then return end
        source.grip:SetScript("OnUpdate", nil)
        PaintGrip(source.grip, false)
        source = nil
        SetTarget()
    end
    parent.cancelFieldDrag = Cancel
    for index, row in ipairs(rows) do
        local grip = row.grip
        grip:SetShown(#sortable > 1 and items[index].orderable ~= false)
        Theme:BindTooltip(grip, Core:Text("SETTINGS.FIELDS_DRAG"))
        grip:SetScript("OnDragStart", function(control)
            Cancel()
            source = row
            if GameTooltip:IsOwned(control) then GameTooltip:Hide() end
            PaintGrip(control, true)
            control:SetScript("OnUpdate", function(_, elapsed) Update(elapsed) end)
            Update()
        end)
        grip:SetScript("OnDragStop", function()
            if source ~= row then return end
            Update()
            local targetID, placeAfter = target and target.fieldID, after
            Cancel()
            if targetID then AccountView:MoveField(model.id, model.items, sortable, row.fieldID, targetID, placeAfter) end
        end)
        grip:SetScript("OnHide", Cancel)
    end
end

-- Lays the cells of each run out column-major (reading down, then across),
-- so a group reads like a list and its heading spans the columns it uses.
local function Checklist(form, model, items, showHeadings)
    local titleWidth, mainWidth, hoverWidth = CellMetrics(model, items)
    local runs = GroupRuns(items, showHeadings)
    local largest = 0
    for _, run in ipairs(runs) do largest = math.max(largest, #run.items) end
    local count, columnWidth, columns = FlowLayout(form.width, largest, titleWidth, mainWidth, hoverWidth)
    -- Column-major filling can leave trailing columns empty (21 items in 8
    -- columns need 3 rows, which fill only 7); balance to the used count so
    -- the spare width goes to the names instead of an empty column.
    local used = math.ceil(largest / math.max(1, math.ceil(largest / count)))
    if used < count then count, columnWidth, columns = FlowLayout(form.width, used, titleWidth, mainWidth, hoverWidth) end
    local headerTop = form.y
    ChecklistHeader(form, columns, model, count, columnWidth)
    for column = 1, count - 1 do
        Divider(form, column * (columnWidth + COLUMN_GAP) - COLUMN_GAP / 2,
            headerTop, form.y, "fields.headerDivider")
    end
    local step = Kit.LIST_ROW + 2
    local fieldRows = {}
    for _, run in ipairs(runs) do
        if run.title then
            local heading = form:Take("field-group")
            heading.label:SetWidth(form.width); heading.label:SetText(run.title)
            heading.settingKey = "fields.groupHeading:" .. run.title
            form:At(heading, 0, form.y, form.width, 20)
            form:Advance(20, 2)
        end
        local rows = math.ceil(#run.items / count)
        local top = form.y
        for index, item in ipairs(run.items) do
            local column = math.floor((index - 1) / rows)
            local line = (index - 1) % rows
            local row = FieldRow(form, item, columns, model, column * (columnWidth + COLUMN_GAP), top + line * step)
            row.flowColumn, row.flowLine = column + 1, line + 1
            fieldRows[#fieldRows + 1] = row
        end
        form.y = top + rows * step
        local usedColumns = math.ceil(#run.items / rows)
        for column = 1, usedColumns - 1 do
            Divider(form, column * (columnWidth + COLUMN_GAP) - COLUMN_GAP / 2,
                top, form.y - 2, "fields.columnDivider")
        end
        form:Space(Theme.Space.xxs)
    end
    BindFieldDrag(form, model, items, fieldRows)
    return count
end

local function GroupOptions(model)
    local order, seen, counts = {}, {}, {}
    for _, item in ipairs(model.items) do
        if type(item.group) == "string" and item.group ~= "" then
            if not seen[item.group] then seen[item.group] = true; order[#order + 1] = item.group end
            counts[item.group] = (counts[item.group] or 0) + 1
        end
    end
    if #order < 2 then return nil end
    local options = { { value = "all", label = Core:Text("SETTINGS.FIELDS_GROUP_ALL", #model.items) } }
    for _, group in ipairs(order) do options[#options + 1] = { value = group, label = Core:Text("SETTINGS.FIELDS_GROUP", group, counts[group]) } end
    return options
end

local function Detail(form, model, state)
    if model.layouts then
        for _, layout in ipairs(model.layouts) do
            local options, pageID = {}, layout.id
            for _, mode in ipairs(layout.viewModes) do
                options[#options + 1] = { value = mode.id, label = mode.title }
            end
            ChoiceRow(form, layout.title, options, AccountView:GetPageViewMode(pageID, layout.viewModes),
                function(mode) AccountView:SetPageViewMode(pageID, mode) end, "fields.layout:" .. pageID)
        end
        return
    end
    local groups = GroupOptions(model)
    local valid = state.group == "all"
    for _, option in ipairs(groups or {}) do if option.value == state.group then valid = true end end
    if not valid or not groups then state.group = "all" end
    local visible = {}
    local ordered = model.orderEnabled and AccountView:OrderFields(model.id, model.items) or model.items
    for _, item in ipairs(ordered) do
        if state.group == "all" or item.group == state.group then visible[#visible + 1] = item end
    end
    if #visible == 0 then
        form:Note(Core:Text("SETTINGS.FIELDS_NONE"))
        return
    end
    local function Bulk(value)
        for _, item in ipairs(visible) do
            if item.SetMain then item.SetMain(value) end
            if item.SetHover then item.SetHover(value) end
        end
        AccountView:RefreshPage()
    end
    local groupHint = state.group ~= "all" and Core:Text("SETTINGS.FIELDS_BULK_GROUP_NOTE") or nil
    local buttons = {}
    if not model.orderOnly then
        buttons[1] = { label = Core:Text("SETTINGS.FIELDS_ALL"), key = "fields.all", hint = groupHint, onClick = function() Bulk(true) end }
        buttons[2] = { label = Core:Text("SETTINGS.FIELDS_NONE_BUTTON"), key = "fields.none", hint = groupHint, onClick = function() Bulk(false) end }
    end
    buttons[#buttons + 1] = { label = Core:Text("SETTINGS.FIELDS_RESET"), key = "fields.reset",
        hint = groupHint and Core:Text("SETTINGS.FIELDS_RESET_PAGE"), onClick = function() model.Reset(); AccountView:RefreshPage() end }
    form:Buttons(buttons, true)
    if groups then
        ChoiceRow(form, Core:Text("SETTINGS.FIELDS_GROUP_LABEL"), groups, state.group, function(value) state.group = value end, "fields.group")
    end
    local ratingModes = model.id == "characters" and Core._private.ArchiveRatingModes
    if ratingModes then
        local options = {}
        for _, mode in ipairs(ratingModes.options) do
            options[#options + 1] = { value = mode.id, label = Core:Text(mode.label) }
        end
        ChoiceRow(form, Core:Text("ARCHIVE.PVP_DISPLAY_MODE"), options, ratingModes.Get(), ratingModes.Set, "fields.archive.pvp-mode")
    end
    Checklist(form, model, visible, groups ~= nil and state.group == "all")
end

local function ListRow(form, model, selected, width)
    local row = form:Take("list-row")
    local meta = MetaText(model)
    local metaWidth = math.min(math.floor(width * 0.6), Kit:Measure(meta, Theme.Font.assist) + 4)
    row.number:SetText(""); row.number:ClearAllPoints(); row.number:SetPoint("LEFT", 0, 0); row.number:SetWidth(1)
    row.meta:ClearAllPoints(); row.meta:SetPoint("RIGHT", -6, 0); row.meta:SetWidth(metaWidth)
    row.meta:SetText(meta); row.meta:SetTextColor(unpack(COLORS.muted))
    row.name:ClearAllPoints(); row.name:SetPoint("LEFT", 8, 0); row.name:SetPoint("RIGHT", row.meta, "LEFT", -Kit.GAP, 0)
    row.name:SetText(model.title)
    row.name:SetTextColor(unpack(selected and COLORS.accent or COLORS.text))
    row.marker:SetShown(selected)
    row:SetBackdropColor(unpack(selected and COLORS.selected or { 0, 0, 0, 0 }))
    row:SetAlpha(1)
    row.pageID = model.id
    row.settingKey = "fields.page:" .. model.id
    Theme:BindTooltip(row, model.title, meta ~= "" and { meta } or nil)
    form:At(row, 0, form.y, width, Kit.LIST_ROW)
    form:Advance(Kit.LIST_ROW, 2)
    return row
end

local function ListWidth(models)
    local widest = 0
    for _, model in ipairs(models) do
        widest = math.max(widest, Kit:Measure(model.title) + Kit:Measure(MetaText(model), Theme.Font.assist) + Kit.GAP + 20)
    end
    return math.max(LIST_MIN, math.min(LIST_MAX, widest))
end

Kit.pages.fields = {
    titleKey = "SETTINGS.NAV_FIELDS",
    Render = function(form, parent)
        local state = State(parent)
        local models = Models()
        local byID, selected = {}, nil
        for _, model in ipairs(models) do byID[model.id] = model end
        selected = byID[state.selected] or byID.characters
        if selected.id ~= state.selected then state.group = "all" end
        state.selected = selected.id
        local listWidth = ListWidth(models)
        local stacked = form.width < listWidth + DETAIL_MIN + PANE_GAP
        if stacked then
            -- Narrow pane: the page list becomes one adaptive choice.
            local options = {}
            for _, model in ipairs(models) do
                local meta = MetaText(model)
                options[#options + 1] = { value = model.id, label = meta ~= "" and model.title .. " · " .. meta or model.title }
            end
            ChoiceRow(form, Core:Text("SETTINGS.FIELDS_PAGE"), options, selected.id,
                function(value) state.selected = value; state.group = "all" end, "fields.pageChoice")
            form:Rule()
            Detail(form, selected, state)
            return
        end
        local top = form.y
        local list = form:Sub(0, listWidth)
        for _, model in ipairs(models) do
            local row = ListRow(list, model, model.id == selected.id, listWidth)
            row:SetScript("OnClick", function(control)
                if state.selected ~= control.pageID then state.selected = control.pageID; state.group = "all" end
                AccountView:RefreshPage()
            end)
        end
        local detail = form:Sub(listWidth + PANE_GAP, form.width - listWidth - PANE_GAP)
        detail.y = top
        Detail(detail, selected, state)
        Divider(form, listWidth + PANE_GAP / 2, top, math.max(list.y, detail.y), "fields.paneDivider")
        form:Join(list, detail)
    end,
}
