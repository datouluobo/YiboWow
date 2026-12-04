-- Core settings page 字段与悬停 (settings-workbench:2).
-- Left: every page that has fields, with "主表 n/m · 悬停 k".  Right: the
-- selected page's optional layout mode, a group filter, and one checklist
-- with 主表 / 悬停 columns.  Hover is a projection of the main table (UI
-- guideline §12): a hover switch is disabled while the field is off in the
-- main table, and its stored choice is kept.  Fields whose IsAvailable()
-- returns false are already absent from GetFieldDefinitions.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local Settings = Helpers.Settings
local Kit = AccountView._settingsKit

local BOX = 16
local CELL_PAD = 16
local LIST_MIN, LIST_MAX, DETAIL_MIN = 168, 280, 280

Kit:RegisterKind("choice-row", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    row.label:SetWordWrap(false)
    row.choice = Theme:CreateAdaptiveChoice(row, { dropdownMinWidth = 140, dropdownMaxWidth = 280 })
    return row
end)

Kit:RegisterKind("field-row", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.compact)
    row.title = Theme:CreateText(row, Theme.Font.body, COLORS.text, "LEFT")
    row.title:SetWordWrap(false)
    row.main = Theme:CreateCheckbox(row, ""); row.main.label:Hide()
    row.hover = Theme:CreateCheckbox(row, ""); row.hover.label:Hide()
    row.mainDash = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "CENTER")
    row.hoverDash = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "CENTER")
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
            id = current.id, title = current.title, group = current.group,
            GetMain = function() return Helpers.ArchiveFieldVisible(current, false) end,
            SetMain = function(value) archive.fields[current.id] = value == true end,
            GetHover = function() return Helpers.ArchiveFieldVisible(current, true) end,
            SetHover = function(value) archive.previewFields[current.id] = value == true end,
        }
    end
    return {
        id = "characters", title = Core:Text("CORE.CHARACTER_ARCHIVE"), items = items, hoverEnabled = true,
        Reset = function()
            for key in pairs(archive.fields) do archive.fields[key] = nil end
            for key in pairs(archive.previewFields) do archive.previewFields[key] = nil end
        end,
    }
end

local function PageModel(page)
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
                    defaultPreviewVisible = field.defaultPreviewVisible,
                    GetHover = HoverGetter(field), SetHover = HoverSetter(field) }
            end
        end
    end
    return {
        id = page.id, title = page.title, page = page, items = items, hoverEnabled = hoverEnabled, viewModes = page.viewModes,
        Reset = function()
            Settings().fields[page.id] = nil
            Settings().pageViewModes[page.id] = nil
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
    local models = { ArchiveModel() }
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
        if #model.items > 0 or model.viewModes then models[#models + 1] = model end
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

local function ChecklistColumns(form, model)
    local mainLabel, hoverLabel = Core:Text("CORE.TABLE"), Core:Text("CORE.HOVER")
    local mainWidth = math.max(BOX, Kit:Measure(mainLabel, Theme.Font.assist)) + CELL_PAD
    local hoverWidth = model.hoverEnabled and (math.max(BOX, Kit:Measure(hoverLabel, Theme.Font.assist)) + CELL_PAD) or 0
    local titleWidth = math.max(1, form.width - mainWidth - hoverWidth)
    return { title = titleWidth, main = { x = titleWidth, width = mainWidth },
        hover = { x = titleWidth + mainWidth, width = hoverWidth }, total = titleWidth + mainWidth + hoverWidth }
end

local function ChecklistHeader(form, columns, model)
    local row = form:Take("table-header")
    local labels = {
        { Core:Text("SETTINGS.FIELDS_COL_FIELD"), 0, columns.title, "LEFT" },
        { Core:Text("CORE.TABLE"), columns.main.x, columns.main.width, "CENTER" },
    }
    if model.hoverEnabled then labels[3] = { Core:Text("CORE.HOVER"), columns.hover.x, columns.hover.width, "CENTER" } end
    for index, item in ipairs(labels) do
        local label = row.labels[index] or Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
        row.labels[index] = label
        label:ClearAllPoints(); label:SetPoint("LEFT", item[2], 0); label:SetWidth(item[3])
        label:SetJustifyH(item[4]); label:SetWordWrap(false); label:SetText(item[1]); label:Show()
    end
    for index = #labels + 1, #row.labels do row.labels[index]:Hide() end
    row.settingKey = "fields.header"
    form:At(row, 0, form.y, columns.total, Theme.Size.compact)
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

local function FieldRow(form, item, columns, model)
    local row = form:Take("field-row")
    row.fieldID, row.pageID = item.id, model.id
    row.settingKey = "fields:" .. model.id .. ":" .. item.id
    row.title:ClearAllPoints(); row.title:SetPoint("LEFT", 0, 0); row.title:SetWidth(math.max(1, columns.title - Kit.GAP))
    row.title:SetText(item.title)
    Theme:BindTooltip(row, item.title, item.hoverOnly and { Core:Text("SETTINGS.FIELDS_HOVER_ONLY") } or nil)
    row.mainDash:Hide(); row.hoverDash:Hide()
    local mainOn = item.hoverOnly or item.GetMain()
    if item.hoverOnly then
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
    form:At(row, 0, form.y, columns.total, Kit.LIST_ROW)
    form:Advance(Kit.LIST_ROW, 2)
    return row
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
    if model.viewModes then
        local options = {}
        for _, mode in ipairs(model.viewModes) do options[#options + 1] = { value = mode.id, label = mode.title } end
        local pageID = model.id
        ChoiceRow(form, Core:Text("SETTINGS.FIELDS_LAYOUT"), options, AccountView:GetPageViewMode(pageID, model.viewModes),
            function(mode) AccountView:SetPageViewMode(pageID, mode) end, "fields.layout")
    end
    local groups = GroupOptions(model)
    local valid = state.group == "all"
    for _, option in ipairs(groups or {}) do if option.value == state.group then valid = true end end
    if not valid or not groups then state.group = "all" end
    if groups then
        ChoiceRow(form, Core:Text("SETTINGS.FIELDS_GROUP_LABEL"), groups, state.group, function(value) state.group = value end, "fields.group")
    end
    local visible = {}
    for _, item in ipairs(model.items) do
        if state.group == "all" or item.group == state.group then visible[#visible + 1] = item end
    end
    if #model.items == 0 then
        form:Note(Core:Text("SETTINGS.FIELDS_NONE"))
    else
        local columns = ChecklistColumns(form, model)
        ChecklistHeader(form, columns, model)
        for _, item in ipairs(visible) do FieldRow(form, item, columns, model) end
        if model.hoverEnabled then form:Note(Core:Text("SETTINGS.FIELDS_HOVER_RULE")) end
    end
    form:Space(Theme.Space.xs)
    local function Bulk(value)
        for _, item in ipairs(visible) do
            if item.SetMain then item.SetMain(value) end
            if item.SetHover then item.SetHover(value) end
        end
        AccountView:RefreshPage()
    end
    form:Buttons({
        #visible > 0 and { label = Core:Text("SETTINGS.FIELDS_ALL"), key = "fields.all", onClick = function() Bulk(true) end } or false,
        #visible > 0 and { label = Core:Text("SETTINGS.FIELDS_NONE_BUTTON"), key = "fields.none", onClick = function() Bulk(false) end } or false,
        { label = Core:Text("SETTINGS.RESTORE_DEFAULTS"), key = "fields.reset", onClick = function() model.Reset(); AccountView:RefreshPage() end },
    })
    form:Note(Core:Text(state.group == "all" and "SETTINGS.FIELDS_BULK_NOTE" or "SETTINGS.FIELDS_BULK_GROUP_NOTE"))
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
    Theme:BindTooltip(row, model.title, { meta })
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
        selected = byID[state.selected] or models[1]
        if selected.id ~= state.selected then state.group = "all" end
        state.selected = selected.id
        local listWidth = ListWidth(models)
        local stacked = form.width < listWidth + DETAIL_MIN + Theme.Space.md
        if stacked then
            -- Narrow pane: the page list becomes one adaptive choice.
            local options = {}
            for _, model in ipairs(models) do
                options[#options + 1] = { value = model.id, label = model.title .. " · " .. MetaText(model) }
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
        local detail = form:Sub(listWidth + Theme.Space.md, form.width - listWidth - Theme.Space.md)
        detail.y = top
        Detail(detail, selected, state)
        form:Join(list, detail)
    end,
}
