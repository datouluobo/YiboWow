if _G.YAB and _G.YAB.CoreReady == false then return end
local Core = _G.YiboCore
local YAB = _G.YAB
local Theme = Core.UITheme
local C = Theme.Colors
local forever = Core.Target and Core.Target.GetID and Core.Target:GetID() == "Forever"

local TAB_H = Theme.Geometry.mainInset + Theme.Size.action + Theme.Space.xs
local CELL_W = 88
local ROW_H = 24

function YAB.GetBusinessTabHeight() return TAB_H end

function YAB.CreateBusinessTabs(parent, active)
    local destinations = {}
    for _, tab in ipairs(YAB.BusinessTabs) do destinations[tab.id] = tab.page end
    local tabs = Theme:CreateBusinessTabs(parent, YAB.BusinessTabs, function(id)
        local pageID = destinations[id]
        YAB.SetAccountBusinessPage(pageID)
        Core.AccountView:ShowPage(pageID)
    end)
    tabs:SetActive(active)
    return tabs
end

local function Text(parent, size, color, justify)
    return Theme:CreateText(parent, size or Theme.Font.body, color or C.text, justify or "LEFT")
end

local function CharacterInfo(key)
    local identity = YAB.GetCharacterIdentity(key)
    return YAB.FormatCharacterName(key, "current"), identity and identity.realm or "", identity and identity.class
end

local function CharacterColor(key)
    local _, _, class = CharacterInfo(key)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return color or C.text
end

local function Release(pool, start)
    for index = start or 1, #pool do pool[index]:Hide() end
end

local function HeaderCell(instance, index, x, width, title, secondary, inset)
    local header = instance.headers[index] or Theme:CreateMatrixHeader(instance.header)
    instance.headers[index] = header
    header:SetWidth(width)
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", x, 0)
    Theme:SetMatrixHeader(header, title, { secondary = secondary, inset = inset })
    header:Show()
    return header
end

local function ShowStatusTooltip(cell)
    local column = cell.progressColumn
    local view = cell.progressView
    local lines = view.tooltip(cell.progressCharacter, column, cell:GetParent().preview)
    if view.goalActions and Core.BusinessItemActions then
        lines = Core.BusinessItemActions:TooltipLines(lines, cell)
    end
    Theme:ShowTooltip(cell, cell.tooltipTitle, lines)
end

local function StatusCell(parent, index, x, column, charKey, definition, view, width, data)
    local cell = parent.cells[index] or CreateFrame("Button", nil, parent, "BackdropTemplate")
    parent.cells[index] = cell
    cell:Show()
    cell:SetSize(width, ROW_H)
    cell:SetPoint("TOPLEFT", x, 0)
    cell:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    -- Cells in one row touch horizontally (rows keep a 2-unit gap), so each
    -- cell owns its top, bottom and right edge and only the first draws left.
    Theme:CreatePixelBorder(cell, { color = C.matrixLine, sides = { top = true, right = true, bottom = true, left = index == 1 } })
    local status, label
    if data then status, label = data.status, data.label else status, label = view.status(charKey, column) end
    local color = status == "clear" and C.success or (status == "locked" or status == "progress") and C.accent or C.muted
    cell:SetBackdropColor(color[1] * 0.18, color[2] * 0.18, color[3] * 0.18, 0.95)
    cell.text = cell.text or Text(cell, Theme.Font.body, color, "CENTER")
    if forever then cell.text:SetTextColor(color[1], color[2], color[3]) end
    cell.text:SetAllPoints()
    cell.text:SetText(label)
    cell.progressView, cell.progressCharacter, cell.progressColumn = view, charKey, column
    Theme:BindTooltip(cell, column.plannedCatalogID and column.name or nil)
    cell:SetScript("OnEnter", ShowStatusTooltip)
    if view.goalActions and Core.BusinessItemActions then Core.BusinessItemActions:Unbind(cell) end
    if view.goalActions and YAB.GoalTargets and YAB.GoalTargets.ref then
        if definition then YAB.GoalTargets:Bind(cell, charKey, { catalogID = definition.id, difficultyID = column.plannedDifficultyID or column.difficultyID, scope = "all", encounterIDs = {} }, nil, true) end
    end
    if view.activate then
        if not parent.preview and view.canActivate(charKey) then
            cell:SetScript("OnClick", function() view.activate(charKey, column) end)
        else
            cell:SetScript("OnClick", nil)
        end
    end
end

function YAB.CreateProgressPage(parent, view)
    parent:SetClipsChildren(true)
    parent.businessTabs = YAB.CreateBusinessTabs(parent, view.tab)
    parent.header = CreateFrame("Frame", nil, parent)
    parent.header:SetHeight(Theme.Table.headerHeight)
    parent.scroll = Theme:CreateScrollFrame(parent); parent.scroll:BindScrollbarGutter(parent.header)
    parent.body = CreateFrame("Frame", nil, parent.scroll); parent.scroll:SetScrollChild(parent.body)
    parent.headers, parent.rows = {}, {}
    if view.empty or view.compactEmpty then
        parent.empty = Text(parent.body, Theme.Font.body, C.muted)
        parent.empty:SetPoint("TOPLEFT", 6, -4)
    end
    return parent
end

function YAB.RefreshProgressPage(instance, context, view, compact)
    if not (context and context.preview and view.empty) then YAB.SetAccountBusinessPage(view.id) end
    local inset = Theme:GetMatrixInsets(context and context.preview)
    local keys = YAB.GetAccountCharacterKeys(context)
    local allColumns = compact and compact.columns or view.columns(context)
    local tableTop = TAB_H + (compact and compact.filterRowHeight or 0)
    local compactEmpty = compact and #allColumns == 0
    local empty = compactEmpty or view.empty and (#allColumns == 0 or #keys == 0)
    local inline = forever and empty and not context.preview
    local headerHeight = inline and 0 or Theme.Table.headerHeight
    instance.businessTabs:SetActive(view.tab)
    instance.header:ClearAllPoints()
    instance.header:SetPoint("TOPLEFT", inset.left, -tableTop)
    instance.header:SetPoint("TOPRIGHT", -inset.right, -tableTop)
    instance.body:ClearAllPoints()
    instance.scroll:ClearAllPoints()
    instance.scroll:SetPoint("TOPLEFT", instance.header, inline and "TOPLEFT" or "BOTTOMLEFT", 0, 0)
    instance.scroll:SetPoint("BOTTOMRIGHT", instance, "BOTTOMRIGHT", -inset.right, inset.bottom)
    instance.body:SetPoint("TOPLEFT", instance.scroll, "TOPLEFT", 0, 0)
    local characterTitle = Core.Locale:Get("YiboAltoBoss", "UI.CHARACTER")
    local availableWidth = math.max(
        1,
        Core.AccountView:GetScrollSurfaceWidth(context, instance, inline and ROW_H or #keys * ROW_H,
            tableTop + headerHeight + inset.bottom) - inset.left - inset.right
    )
    local columns, pageInfo, charWidth
    local widths, titles, values, names = {}, {}, {}, {}
    local cellInset = compact and Theme.Geometry.compactColumnInset
    if compact then
        for index, key in ipairs(keys) do
            names[index] = YAB.FormatCharacterName(key, context.scope == "all" and "all" or "current")
        end
        charWidth = Theme:GetCompactColumnWidth(characterTitle, names)
        local widest = 0
        for _, column in ipairs(allColumns) do
            local samples, byCharacter = {}, {}
            local title = compact.title(column)
            for index, key in ipairs(keys) do
                local status, label = view.status(key, column)
                label = compact.label(status, label)
                samples[index], byCharacter[key] = label, { status = status, label = label }
            end
            local width = Theme:GetCompactColumnWidth(title, samples)
            widths[column], titles[column], values[column] = width, title, byCharacter
            widest = math.max(widest, width)
        end
        charWidth = math.min(charWidth, math.max(1, availableWidth - widest))
        for column, width in pairs(widths) do widths[column] = math.min(width, math.max(1, availableWidth - charWidth)) end
        columns, pageInfo = Core.AccountView:GetColumnPageByWidth(
            view.id, compact.pageKey, allColumns, availableWidth, charWidth, function(column) return widths[column] end
        )
    else
        charWidth = math.max(150, Theme:MeasureText(Theme.Font.body, characterTitle) + Theme.Space.lg * 2)
        columns, pageInfo = Core.AccountView:GetColumnPage(view.id, "instances", allColumns, availableWidth, charWidth, CELL_W)
    end
    local definitions = {}
    if view.goalActions and #keys > 0 and #columns > 0 and YAB.GoalTargets and YAB.GoalTargets.ref then
        for index, column in ipairs(columns) do
            -- Forever resolves goal-capable columns through its own adapter;
            -- Mists matches the column against the shared target catalog.
            local definition = view.goalDefinition and view.goalDefinition(column)
                or not view.goalDefinition and YAB.TargetCatalog:FindInstance(column.instanceID, column.plannedCatalogID)
            if definition then
                if column.plannedCatalogID or not column.difficultyID then
                    definitions[index] = definition
                else
                    for _, difficulty in ipairs(definition.difficulties) do
                        if difficulty.id == column.difficultyID then
                            definitions[index] = definition
                            break
                        end
                    end
                end
            end
        end
    end
    -- Pagination shares the tab row so no separate status strip interrupts
    -- the active tab's connection to the matrix header.
    Core.AccountView:UpdateColumnPager(instance, view.id, compact and compact.pageKey or "instances", pageInfo, instance.businessTabs, view.title())
    Release(instance.headers)
    if instance.empty then
        if inline then instance.empty:SetWordWrap(true) end
        instance.empty:SetText(compactEmpty and view.compactEmpty() or empty and view.empty(#allColumns == 0, context) or "")
        instance.empty:SetShown(empty == true)
        instance.empty:SetWidth(math.max(1, availableWidth - 12))
    end
    if not empty then
        HeaderCell(instance, 1, 0, charWidth, characterTitle, nil, cellInset)
    end
    local offsets, tableWidth = {}, charWidth
    for index, column in ipairs(empty and {} or columns) do
        local abbreviation = column.abbreviation or (view.tab == "lockouts" and "INST")
        local header = HeaderCell(
            instance,
            index + 1,
            tableWidth,
            widths[column] or CELL_W,
            titles[column] or column.shortName or column.name,
            not compact and abbreviation and ("(" .. abbreviation .. ")") or nil,
            cellInset
        )
        offsets[index] = tableWidth
        tableWidth = tableWidth + (widths[column] or CELL_W)
        Theme:BindTooltip(header, abbreviation and string.format("%s (%s)", column.name, abbreviation) or column.name)
    end
    local y = 0
    Release(instance.rows)
    for rowIndex, charKey in ipairs(empty and {} or keys) do
        local row = instance.rows[rowIndex] or CreateFrame("Frame", nil, instance.body)
        instance.rows[rowIndex] = row
        row:Show()
        row:SetHeight(ROW_H)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", 0, -y)
        row.cells = row.cells or {}
        row.preview = context and context.preview
        local name = names[rowIndex] or YAB.FormatCharacterName(charKey, context and context.scope == "all" and "all" or "current")
        row.label = row.label or Text(row, Theme.Font.body, C.text, "LEFT")
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", cellInset or Theme.Table.cellPadding, 0)
        row.label:SetWidth(math.max(1, charWidth - (cellInset or Theme.Table.cellPadding) * 2))
        row.label:SetText(name)
        if compact then
            row:EnableMouse(true)
            Theme:BindTooltip(row, name)
        elseif row.tooltipTitle then
            row:EnableMouse(false)
            Theme:ClearTooltip(row)
        end
        local color = CharacterColor(charKey)
        row.label:SetTextColor(color.r or color[1], color.g or color[2], color.b or color[3])
        for index, column in ipairs(columns) do
            StatusCell(row, index, offsets[index], column, charKey, definitions[index], view,
                widths[column] or CELL_W, values[column] and values[column][charKey])
        end
        Release(row.cells, #columns + 1)
        y = y + ROW_H
    end
    if inline then
        tableWidth = availableWidth
        y = math.max(ROW_H, math.ceil(instance.empty:GetStringHeight()) + Theme.Space.xs)
    elseif empty then y = ROW_H end
    Release(instance.rows, (empty and 0 or #keys) + 1)
    instance.body:SetSize(math.max(1, tableWidth), math.max(1, y))
    instance.scroll:SetContentHeight(math.max(1, y)); instance.scroll:RefreshScrollbar()
    instance.renderedContentHeight = tableTop + headerHeight
        + math.max(1, y) + inset.bottom
end

function YAB.GetProgressSurfaceMetrics(context, view)
    local columns = view.columns(context)
    local keys = YAB.GetAccountCharacterKeys(context)
    local inset = Theme:GetMatrixInsets(context and context.preview)
    local empty = view.empty and (#columns == 0 or #keys == 0)
    local charWidth = empty and 340 or 150
    local columnCount = empty and 0 or #columns
    local inline = forever and empty and not context.preview
    local fixed = TAB_H + (inline and 0 or Theme.Table.headerHeight) + inset.bottom
    local body = inline and ROW_H or #keys * ROW_H
    local height = fixed + math.max(ROW_H, body)
    return {
        naturalContentWidth = inset.left + charWidth + columnCount * CELL_W + inset.right,
        minContentWidth = inset.left + charWidth + math.min(1, columnCount) * CELL_W + inset.right,
        naturalContentHeight = height,
        minContentHeight = fixed + ROW_H,
        scrollContentHeight = body,
        scrollFixedHeight = fixed,
        fixedTopHeight = TAB_H,
        horizontalOverflow = "paginate",
        verticalOverflow = "content",
    }
end

-- Core calls this after the page has rendered.  Keeping the measurement in
-- the page makes the window height follow the actual character-row matrix,
-- including rows that were filtered or added after the first layout pass.
function YAB.GetProgressMeasuredHeight(instance, context, view)
    if instance and instance.renderedContentHeight then return instance.renderedContentHeight end
    return YAB.GetProgressSurfaceMetrics(context, view).naturalContentHeight
end

function YAB.GetProgressHoverMetrics(context, view)
    local metrics = YAB.GetProgressSurfaceMetrics(context, view)
    return {
        minWidth = metrics.minContentWidth + Theme.Geometry.shellBorder * 2,
        preferredWidth = metrics.naturalContentWidth + Theme.Geometry.shellBorder * 2,
        minHeight = metrics.minContentHeight + Theme.Geometry.titleBar + Theme.Geometry.shellBorder * 2,
        preferredHeight = metrics.naturalContentHeight + Theme.Geometry.titleBar + Theme.Geometry.shellBorder * 2,
        scrollContentHeight = metrics.scrollContentHeight, scrollFixedHeight = metrics.scrollFixedHeight,
        horizontalOverflow = "paginate",
        verticalOverflow = "content",
    }
end
