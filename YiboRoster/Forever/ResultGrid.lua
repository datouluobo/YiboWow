local _, Addon = ...
-- Result table: fixed column widths per layout mode, a 16px state slot at
-- the left of every changeable cell (lock / must change / fixed / empty), an
-- amber "was" badge for cells that change the current state, a "new" badge
-- on new characters, a selected-row highlight, the legend row and the Core
-- row pager. Clicking a cell opens the cell editor.
local Model, W = Addon.Model, Addon.Widgets
local Grid = {}
Addon.Grid = Grid

local function T(key, ...) return Addon:T(key, ...) end
local function Theme() return Addon.core.UITheme end
local Color = W.Color

-- Column weights. Profession columns share the remaining weight.
local WIDE = { char = 18, race = 11, class = 9, build = 15, role = 7, solo = 7, prof = 33 }
local COMPACT = { char = 26, class = 12, build = 18, prof = 44 }

local function Columns(compact)
    local weights = compact and COMPACT or WIDE
    local list = { { id = "char", weight = weights.char } }
    if not compact then list[#list + 1] = { id = "race", weight = weights.race } end
    list[#list + 1] = { id = "class", weight = weights.class }
    list[#list + 1] = { id = "build", weight = weights.build }
    if not compact then
        list[#list + 1] = { id = "role", weight = weights.role }
        list[#list + 1] = { id = "solo", weight = weights.solo }
    end
    local slots = Addon.professionSlots
    for slot = 1, slots do list[#list + 1] = { id = "prof" .. slot, weight = weights.prof / slots } end
    return list
end
Grid.Columns = Columns

local function HeaderText(id)
    if id == "char" then return T("colCharacter") end
    if id == "role" then return T("colRole") end
    if id == "solo" then return T("colSolo") end
    return Addon.Format.FieldLabel(id)
end

-------------------------------------------------------------------------------
-- Frames
-------------------------------------------------------------------------------

local function CreateCell(row)
    local theme = Theme()
    local cell = CreateFrame("Button", nil, row)
    cell:SetHeight(W.ROW_H)
    cell.glyph = W.StateGlyph(cell)
    cell.glyph:SetPoint("LEFT", cell, "LEFT", 8, 0)
    cell.value = W.Text(cell, theme.Font.body)
    cell.badge = W.Badge(cell)
    cell.highlight = cell:CreateTexture(nil, "HIGHLIGHT")
    cell.highlight:SetAllPoints()
    cell.highlight:SetColorTexture(1, 1, 1, 0.05)
    return cell
end

local function CreateRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(W.ROW_H)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.marker = row:CreateTexture(nil, "ARTWORK")
    row.marker:SetPoint("TOPLEFT"); row.marker:SetPoint("BOTTOMLEFT"); row.marker:SetWidth(3)
    row.rule = Theme():CreatePixelRule(row, "horizontal", { color = Theme().Colors.lineSoft })
    row.rule:SetPoint("BOTTOMLEFT"); row.rule:SetPoint("BOTTOMRIGHT")
    row.cells = {}
    return row
end

function Grid.Create(parent)
    local theme = Theme()
    local grid = CreateFrame("Frame", nil, parent)
    grid.header = CreateFrame("Frame", nil, grid)
    grid.header:SetHeight(W.TABLE_HEAD_H)
    grid.header.bg = grid.header:CreateTexture(nil, "BACKGROUND")
    grid.header.bg:SetAllPoints()
    grid.header.bg:SetColorTexture(Color(theme.Colors.toolbar))
    grid.header.rule = theme:CreatePixelRule(grid.header, "horizontal", { color = theme.Colors.lineSoft })
    grid.header.rule:SetPoint("BOTTOMLEFT"); grid.header.rule:SetPoint("BOTTOMRIGHT")
    grid.headerLabels = {}
    grid.body = CreateFrame("Frame", nil, grid)
    grid.rows = W.Pool(grid.body, CreateRow)
    grid.empty = W.Text(grid.body, theme.Font.body, theme.Colors.muted, "CENTER")
    grid.empty:SetWordWrap(true)
    -- Legend row with the Core pager at its right edge.
    grid.legend = CreateFrame("Frame", nil, grid)
    grid.legend:SetHeight(W.LEGEND_H)
    grid.legend.rule = theme:CreatePixelRule(grid.legend, "horizontal", { color = theme.Colors.lineSoft })
    grid.legend.rule:SetPoint("TOPLEFT"); grid.legend.rule:SetPoint("TOPRIGHT")
    grid.legendItems = {}
    local function Item(state, key)
        local item = CreateFrame("Frame", nil, grid.legend)
        item:SetHeight(W.LEGEND_H)
        if state == "changed" then
            item.badge = W.Badge(item)
            item.badge:SetPoint("LEFT", item, "LEFT", 0, 0)
        else
            item.glyph = W.StateGlyph(item)
            item.glyph:SetPoint("LEFT", item, "LEFT", 0, 0)
        end
        item.label = W.Text(item, theme.Font.meta, theme.Colors.muted)
        item.legendState, item.key = state, key
        grid.legendItems[#grid.legendItems + 1] = item
    end
    Item("lock", "legendLock"); Item("must", "legendMust"); Item("free", "legendFree")
    Item("fixed", "legendFixed"); Item("changed", "legendChanged")
    grid.hint = W.Text(grid.legend, theme.Font.meta, theme.Colors.muted, "RIGHT")
    grid.pagerAnchor = CreateFrame("Frame", nil, grid.legend)
    grid.pagerAnchor:SetSize(1, theme.Size.compact)
    return grid
end

-------------------------------------------------------------------------------
-- Cell content
-------------------------------------------------------------------------------

-- Change of a cell relative to the current state, from the view's changes.
local function ChangeFor(view, key, field, value)
    if not view then return nil end
    for _, change in ipairs(view.changes or {}) do
        if change.char == key then
            local matches = change.field == field or (Model.IsProfField(field) and Model.IsProfField(change.field or "")
                and change.to ~= nil and change.to == value)
            if matches and ((change.cost or 0) > 0 or change.kind == "race") and change.from then return change end
        end
    end
    return nil
end

local function PaintCell(cell, ctx, key, field)
    local theme, C, S = Theme(), W.Colors(), Addon.Session
    local plan = ctx.plan
    local char = Model.GetCharacter(plan, key)
    local value = S.DisplayValue(key, field)
    local state, _, implicit = S.CellState(key, field)
    if char.missing then state = "fixed" end
    cell.glyph:SetGlyph(state)
    cell.glyph:Show()
    local text = Addon.Format.Value(field, value)
    -- A profession with branches is never shown as a bare peer of them
    -- (B-002): the kept current value says the branch is not set yet, any
    -- other parent (an older plan's lock) means any branch.
    if Model.IsProfField(field) and value ~= nil then
        local kept = false
        for _, slot in ipairs(Model.ProfFields(Addon.professionSlots)) do
            if char.existing and char.current and char.current[slot] == value then kept = true end
        end
        text = kept and Addon.Format.NodeCurrent(value) or Addon.Format.NodeChoice(value)
    end
    local textColor = state == "fixed" and C.muted or C.text
    local unknownProf = char.existing and char.profUnknown and Model.IsProfField(field) and value == nil
    if field == "build" and value == nil and char.existing and not ctx.view then
        text, textColor = T("valueUnknownBuild"), C.muted
    end
    if state == "must" then textColor = C.red end
    cell.value:SetText(unknownProf and T("notScanned") or text)
    cell.value:SetTextColor(Color(unknownProf and C.muted or textColor))
    cell.value:ClearAllPoints()
    cell.value:SetPoint("LEFT", cell.glyph, "RIGHT", 6, 0)
    local room = cell:GetWidth() - (8 + W.SLOT + 6) - 6
    local badges = 0
    cell.badge:Hide()
    local change = char.existing and ChangeFor(ctx.view, key, field, value)
    local excluded = #Model.GetExcluded(plan, key, field)
    if change then
        local short = Model.IsProfField(field) and Addon.Format.NodeShort(change.from) or Addon.Format.Value(field, change.from)
        badges = cell.badge:Set(T("wasBadge", short), "was") + 6
    elseif state == "must" and excluded > 0 then
        badges = cell.badge:Set(T("excludedCount", excluded), "red") + 6
    end
    local textWidth = math.min(W.Measure(theme.Font.body, cell.value:GetText()), math.max(10, room - badges))
    cell.value:SetWidth(textWidth)
    if badges > 0 then
        cell.badge:ClearAllPoints(); cell.badge:SetPoint("LEFT", cell.value, "RIGHT", 6, 0); cell.badge:Show()
    end
    -- Tooltip: state in words (colour is never the only carrier).
    local stateKey = state == "lock" and "legendLock" or state == "must" and "legendMust"
        or state == "fixed" and "legendFixed" or "legendFree"
    local lines = { T("cellTooltipState", T(stateKey)) }
    if change then lines[#lines + 1] = T("cellTooltipWas", Addon.Format.Value(field, change.from)) end
    if excluded > 0 then lines[#lines + 1] = T("excludedTitle", excluded) end
    if implicit then lines[#lines + 1] = T("chipKeepExisting") end
    if unknownProf then lines[#lines + 1] = T("notScannedNote") end
    theme:BindTooltip(cell, Addon.Format.CharacterPlain(plan, key) .. " · " .. Addon.Format.FieldLabel(field), lines)
    cell:SetScript("OnClick", function(self)
        S.Select(key)
        if Addon.CellEditor then Addon.CellEditor.Open(key, field, self) end
    end)
end

local function PaintCharacter(cell, ctx, key)
    local theme = Theme()
    local plan = ctx.plan
    local char = Model.GetCharacter(plan, key)
    cell.glyph:Hide()
    local name, color = Addon.Format.Character(plan, key)
    cell.value:SetText(name)
    cell.value:SetTextColor(Color(color))
    cell.value:ClearAllPoints(); cell.value:SetPoint("LEFT", cell, "LEFT", 10, 0)
    cell.badge:Hide()
    local badgeWidth = 0
    if not char.existing then
        badgeWidth = cell.badge:Set(T("newBadge"), "new") + 6
    elseif char.missing then
        badgeWidth = cell.badge:Set(T("missingCharacter"), "muted") + 6
        cell.value:SetText(char.missingName or "")
    elseif char.profUnknown then
        badgeWidth = cell.badge:Set(T("notScanned"), "muted") + 6
    end
    local room = cell:GetWidth() - 16 - badgeWidth
    cell.value:SetWidth(math.max(10, math.min(W.Measure(theme.Font.body, cell.value:GetText()), room)))
    if badgeWidth > 0 then
        cell.badge:ClearAllPoints()
        if cell.value:GetText() ~= "" then cell.badge:SetPoint("LEFT", cell.value, "RIGHT", 6, 0)
        else cell.badge:SetPoint("LEFT", cell, "LEFT", 10, 0) end
        cell.badge:Show()
    end
    theme:ClearTooltip(cell)
    cell:SetScript("OnClick", function() Addon.Session.Select(key) end)
end

local function PaintDerived(cell, ctx, key, id)
    local C = W.Colors()
    local view = ctx.view
    local row = view and view.characters[key]
    local build = row and { role = row.role, solo = row.solo }
    if not build then
        local value = Addon.Session.DisplayValue(key, "build")
        build = value and Model.IndexCatalog(Addon.Catalogs.Forever).builds[value]
    end
    cell.glyph:Hide(); cell.badge:Hide()
    cell.value:ClearAllPoints(); cell.value:SetPoint("LEFT", cell, "LEFT", 10, 0)
    local text, color = T("valueNone"), C.muted
    if build then
        if id == "role" then text, color = Addon.Format.Role(build.role), C.text
        else
            local solo = build.solo or 0
            text = Addon.Format.TierShort(solo)
            color = solo >= 2 and C.ok or (solo == 1 and C.text or C.muted)
        end
    end
    cell.value:SetText(text); cell.value:SetTextColor(Color(color))
    cell.value:SetWidth(math.max(10, cell:GetWidth() - 14))
    Theme():ClearTooltip(cell)
    cell:SetScript("OnClick", function() Addon.Session.Select(key) end)
end

-------------------------------------------------------------------------------
-- Render
-------------------------------------------------------------------------------

-- opts: { width, height, compact, plan, view, pageID }
function Grid.Render(grid, opts)
    local theme, C, S = Theme(), W.Colors(), Addon.Session
    local width, plan = opts.width, opts.plan
    grid:SetSize(width, opts.height)
    local columns = Columns(opts.compact)
    local total = 0
    for _, column in ipairs(columns) do total = total + column.weight end
    local x = 0
    for _, column in ipairs(columns) do
        column.x = x
        column.width = math.floor(width * column.weight / total)
        x = x + column.width
    end
    columns[#columns].width = width - columns[#columns].x
    grid.columns = columns

    -- Header
    grid.header:ClearAllPoints()
    grid.header:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, 0)
    grid.header:SetWidth(width)
    for _, label in ipairs(grid.headerLabels) do label:Hide() end
    for i, column in ipairs(columns) do
        local label = grid.headerLabels[i]
        if not label then
            label = W.Text(grid.header, theme.Font.assist, theme.Colors.muted)
            grid.headerLabels[i] = label
        end
        label:SetText(HeaderText(column.id))
        label:ClearAllPoints(); label:SetPoint("LEFT", grid.header, "LEFT", column.x + 10, 0)
        label:SetWidth(math.max(10, column.width - 12))
        label:Show()
    end

    -- Body and pagination: Core row pager over the same slice.
    local bodyHeight = math.max(W.ROW_H, opts.height - W.TABLE_HEAD_H - W.LEGEND_H)
    grid.body:ClearAllPoints()
    grid.body:SetPoint("TOPLEFT", grid.header, "BOTTOMLEFT", 0, 0)
    grid.body:SetSize(width, bodyHeight)
    local keys = {}
    for _, char in ipairs(plan.characters) do keys[#keys + 1] = char.key end
    local accountView = Addon.core.AccountView
    local visible, info = accountView:GetColumnPage(opts.pageID, "rows", keys, bodyHeight, 0, W.ROW_H, "")
    grid.pageInfo = info
    grid.rows:Begin()
    grid.empty:SetShown(#keys == 0)
    if #keys == 0 then
        grid.empty:ClearAllPoints(); grid.empty:SetPoint("TOPLEFT", grid.body, "TOPLEFT", 12, -12)
        grid.empty:SetSize(width - 24, 60)
        grid.empty:SetText(T("noCharacters"))
    end
    local ctx = { plan = plan, view = opts.view }
    for index, key in ipairs(visible) do
        local row = grid.rows:Take()
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", grid.body, "TOPLEFT", 0, -(index - 1) * W.ROW_H)
        row:SetWidth(width)
        local selected = S.state.selected == key
        local fill = selected and C.selected or theme:GetDataRowColor((info.first or 1) + index - 1)
        row.bg:SetColorTexture(Color(fill))
        row.marker:SetColorTexture(Color(C.accent))
        row.marker:SetShown(selected)
        row.key = key
        for _, cell in ipairs(row.cells) do cell:Hide() end
        for i, column in ipairs(columns) do
            local cell = row.cells[i]
            if not cell then
                cell = CreateCell(row)
                row.cells[i] = cell
            end
            cell:ClearAllPoints(); cell:SetPoint("TOPLEFT", row, "TOPLEFT", column.x, 0)
            cell:SetSize(column.width, W.ROW_H)
            cell:Show()
            cell.field = column.id
            if column.id == "char" then PaintCharacter(cell, ctx, key)
            elseif column.id == "role" or column.id == "solo" then PaintDerived(cell, ctx, key, column.id)
            else PaintCell(cell, ctx, key, column.id) end
        end
    end

    -- Legend and pager
    grid.legend:ClearAllPoints()
    grid.legend:SetPoint("TOPLEFT", grid.body, "BOTTOMLEFT", 0, 0)
    grid.legend:SetWidth(width)
    local lx = 12
    for _, item in ipairs(grid.legendItems) do
        item:Show()
        local iconWidth
        if item.badge then
            iconWidth = item.badge:Set(T("wasBadge", "..."), "was")
        else
            item.glyph:SetGlyph(item.legendState); iconWidth = W.SLOT
        end
        item.label:SetText(T(item.key))
        item.label:ClearAllPoints(); item.label:SetPoint("LEFT", item, "LEFT", iconWidth + 5, 0)
        local labelWidth = W.Measure(theme.Font.meta, T(item.key))
        item.label:SetWidth(labelWidth)
        item:SetWidth(iconWidth + 5 + labelWidth)
        item:ClearAllPoints(); item:SetPoint("LEFT", grid.legend, "LEFT", lx, 0)
        lx = lx + item:GetWidth() + 18
    end
    grid.pagerAnchor:ClearAllPoints()
    grid.pagerAnchor:SetPoint("RIGHT", grid.legend, "RIGHT", -8, 0)
    accountView:UpdateColumnPager(grid.legend, opts.pageID, "rows", info, grid.pagerAnchor, T("pagerNoun"))
    local pagerWidth = info.pages > 1 and accountView:GetColumnPagerWidth(T("pagerNoun"), info.total) or 0
    local hintRoom = width - lx - pagerWidth - 24
    local hintWidth = W.Measure(theme.Font.meta, T("legendHint"))
    grid.hint:SetText(T("legendHint"))
    grid.hint:SetShown(hintRoom >= hintWidth)
    grid.hint:ClearAllPoints(); grid.hint:SetPoint("RIGHT", grid.legend, "RIGHT", -(pagerWidth + 16), 0)
    grid.hint:SetWidth(hintWidth)
    return info
end
