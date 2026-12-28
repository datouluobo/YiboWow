local Addon = _G.YiboVault
local Layout = {}
local GRID_OVERSCAN_ROWS, GRID_MINIMUM_VISIBLE_ROWS = 2, 6
Addon.StorageLayout = Layout

function Layout:PlaceOccupancy(parent, labels, left, top, availableWidth, accentIndex)
    local theme = Addon.Core.UITheme
    local cells = parent.occupancyCells or {}
    parent.occupancyCells = cells
    local height, gap = 24, theme.Space.sm
    local x, y = 0, 0
    for index, label in ipairs(labels) do
        local cell = cells[index]
        if not cell then
            cell = theme:CreateText(parent, theme.Font.assist, theme.Colors.text)
            cells[index] = cell
        end
        local width = theme:MeasureText(theme.Font.assist, label) + 2
        if x > 0 and x + width > availableWidth then x, y = 0, y + height end
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", parent, "TOPLEFT", left + x, -top - y)
        cell:SetSize(width, height)
        cell:SetText(label)
        cell:SetTextColor(unpack(index == accentIndex and theme.Colors.accent or theme.Colors.text))
        cell:Show()
        x = x + width + gap
    end
    for index = #labels + 1, #cells do cells[index]:Hide() end
    return #labels > 0 and y + height or 0
end

function Layout:GridColumns(width, size, gap, inset)
    local usable = math.max(size, width - 2 * inset)
    return math.max(1, math.floor((usable + gap) / (size + gap)))
end

function Layout:GridOffset(width, columns, column, size, gap, inset, spread)
    if columns <= 1 then return inset end
    local pitch = spread and math.max(0, width - 2 * inset - size) / (columns - 1) or size + gap
    return inset + math.floor((column - 1) * pitch + 0.5)
end

function Layout:GridHeight(count, columns, rowHeight, inset)
    return 2 * inset + math.ceil(count / columns) * rowHeight
end

function Layout:HideCellTooltip(cell)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(cell) then
        GameTooltip._yiboVaultGuildKey = nil
        GameTooltip:Hide()
    end
end

function Layout:ClearReusedCellTooltip(cell, previous, record)
    if previous and (not record or previous.sourceID ~= record.sourceID
        or previous.itemID ~= record.itemID or previous.itemLink ~= record.itemLink) then
        self:HideCellTooltip(cell)
    end
end

function Layout:HideGridCells(cells, first)
    for index = first or 1, #cells do
        local cell = cells[index]
        cell.slotIndex = nil
        cell:Hide()
    end
end

function Layout:RenderGrid(scroll, content, cells, count, geometry, create, update, availableWidth)
    local size, gap, inset, rowHeight = geometry.size, geometry.gap, geometry.inset, geometry.rowHeight
    local columns = self:GridColumns(availableWidth, size, gap, inset)
    local contentHeight = self:GridHeight(count, columns, rowHeight, inset)
    local width = _G.YiboCore.AccountView:GetScrollSurfaceWidth(
        { surfaceAvailableWidth = availableWidth }, scroll, contentHeight, 0)
    if width < availableWidth then
        columns = self:GridColumns(width, size, gap, inset)
        contentHeight = self:GridHeight(count, columns, rowHeight, inset)
    end
    local spread = count >= columns
    local viewportHeight = scroll:GetHeight() or 0
    -- A shrinking result can still have the old scroll offset until Core's scrollbar refresh.
    local scrollTop = math.max(0, math.min(scroll:GetVerticalScroll() or 0, contentHeight - viewportHeight))
    local firstRow = math.max(1, math.floor(scrollTop / rowHeight) + 1 - GRID_OVERSCAN_ROWS)
    local lastRow = math.min(math.ceil(count / columns),
        math.ceil((scrollTop + math.max(viewportHeight, rowHeight * GRID_MINIMUM_VISIBLE_ROWS)) / rowHeight) + GRID_OVERSCAN_ROWS)
    local index = 0
    for row = firstRow, lastRow do
        for column = 1, columns do
            local slot = (row - 1) * columns + column
            if slot > count then break end
            index = index + 1
            local cell = cells[index] or create(content)
            cells[index], cell.slotIndex = cell, slot
            update(cell, slot)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", content, "TOPLEFT",
                self:GridOffset(width, columns, column, size, gap, inset, spread),
                -inset - (row - 1) * rowHeight)
            cell:Show()
        end
    end
    self:HideGridCells(cells, index + 1)
    content:SetSize(width, math.max(1, contentHeight))
    scroll:SetContentHeight(contentHeight)
end

function Layout:HideTabs(buttons, first)
    for index = first or 1, #buttons do
        local button = buttons[index]
        button.tabKey, button.tabEnabled = nil, false
        button:Hide()
    end
end

function Layout:TabColumns(tabs, width)
    local theme = _G.YiboCore.UITheme
    local preferred = 68
    for _, tab in ipairs(tabs) do
        preferred = math.max(preferred, theme:MeasureText(theme.Font.body, tab.label) + 16)
    end
    preferred = math.min(118, preferred)
    local capacity = math.max(1, math.floor(width / preferred))
    local rows = math.max(1, math.ceil(#tabs / capacity))
    local columns = math.max(1, math.ceil(#tabs / rows))
    return columns, math.min(preferred, width / columns)
end

function Layout:ShowGuildTabDropdown(dropdown, tabs, selected, width)
    local theme = _G.YiboCore.UITheme
    local options, label, preferred = {}, Addon:T("GUILD.SELECT_TAB"), 160
    local stale
    for _, tab in ipairs(tabs) do
        local caption = tab.label
        if not tab.enabled then caption = Addon:T("GUILD.TAB_UNSCANNED", caption) end
        options[#options + 1] = { value = tab.id, label = caption, disabled = not tab.enabled }
        if tab.id == selected then
            label = Addon:T("GUILD.TAB_SELECTION", caption)
            stale = tab.stale
        end
    end
    preferred = math.max(preferred, theme:MeasureText(theme.Font.body, label) + 30)
    dropdown:SetWidth(math.min(width, preferred))
    dropdown:SetOptions(options)
    dropdown:SetValue(selected)
    dropdown:SetText(label)
    dropdown.label:SetTextColor(unpack(stale and theme.Colors.muted or theme.Colors.text))
    dropdown:Show()
end

function Layout:PlaceTabs(buttons, tabs, selected, anchor, buttonWidth, columns, gap, height, top)
    for index, tab in ipairs(tabs) do
        local button = buttons[index]
        button.tabKey, button.tabEnabled = tab.id, tab.enabled == true
        button:SetEnabled(button.tabEnabled)
        button.label:SetText(tab.label)
        button:SetState(not button.tabEnabled and "disabled" or tab.id == selected and "selected" or "default")
        button:SetSize(buttonWidth, height)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT",
            ((index - 1) % columns) * buttonWidth, -top - math.floor((index - 1) / columns) * (height + gap))
        button:Show()
    end
    self:HideTabs(buttons, #tabs + 1)
end

function Layout:RenderSearch(grid, content, cells, headers, geometry, detailWidth, create, update)
    local Core = _G.YiboCore
    local Theme, rowHeight = Core.UITheme, geometry.rowHeight
    local inset, gap, size = geometry.inset, geometry.gap, geometry.size
    local headerHeight = Theme.Size.standard
    local function Measure(width)
        local columns = Layout:GridColumns(width, size, gap, inset)
        local height = inset
        for _, section in ipairs(geometry.sections) do
            section.top = height
            section.rows = math.ceil(section.count / columns)
            height = height + headerHeight + section.rows * rowHeight
        end
        return columns, height + inset
    end
    local columns, height = Measure(detailWidth)
    local width = Core.AccountView:GetScrollSurfaceWidth(
        { surfaceAvailableWidth = detailWidth }, grid, height, 0)
    if width < detailWidth then columns, height = Measure(width) end

    -- Keep slot indices dense: headings and incomplete rows never bind item buttons.
    local viewport = grid:GetHeight() or 0
    local top = math.max(0, math.min(grid:GetVerticalScroll() or 0, height - viewport))
    local used = 0
    for index, section in ipairs(geometry.sections) do
        local header = headers[index] or Theme:CreateText(content, Theme.Font.section, Theme.Colors.text, "LEFT")
        headers[index] = header
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT", content, "TOPLEFT", inset, -section.top)
        header:SetSize(width - 2 * inset, headerHeight)
        header:SetTextColor(Theme:GetCharacterNameColor(section.class))
        header:SetText(section.label)
        header:Show()
        local start = section.top + headerHeight
        local first = math.max(0, math.floor((top - start) / rowHeight) - 2)
        local last = math.min(section.rows, math.ceil((top + viewport - start) / rowHeight) + 2)
        for offset = first * columns, math.min(last * columns, section.count) - 1 do
            local slot = section.first + offset
            used = used + 1
            local cell = cells[used] or create(content)
            cells[used], cell.slotIndex = cell, slot
            update(cell, slot)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", content, "TOPLEFT",
                Layout:GridOffset(width, columns, offset % columns + 1, size, gap, inset, true),
                -start - math.floor(offset / columns) * rowHeight)
            cell:Show()
        end
    end
    for index = #geometry.sections + 1, #headers do headers[index]:Hide() end
    Layout:HideGridCells(cells, used + 1)
    content:SetSize(width, height)
    grid:SetContentHeight(height)
end

function Layout.PlaceCount(cell, corner)
    local point = corner == "TOPLEFT" and "TOPRIGHT" or "TOPLEFT"
    if cell.countPoint == point then return end
    cell.countPoint = point
    cell.count:ClearAllPoints()
    cell.count:SetPoint(point, point == "TOPLEFT" and 3 or -3, -2)
end

-- V1: live button, item ID (nil releases it), optional corner callback.
-- Keep frame references on the synchronous bus, never pass inventory records.
function Layout:PublishCell(cell, item)
    if not Layout.cellEvents then return end
    local id = item and item.itemID or nil
    if cell.publishedItemID == id then return end
    cell.publishedItemID = id
    Layout.cellEvents:Fire("VAULT_ITEM_CELL_CHANGED_V1", cell, id, Layout.PlaceCount)
end

local function ReplayCells(cells, itemID)
    local visible = false
    for _, cell in ipairs(cells) do
        if cell.publishedItemID and (not itemID or itemID == cell.publishedItemID) then
            visible = true
            Layout.cellEvents:Fire("VAULT_ITEM_CELL_CHANGED_V1", cell, cell.publishedItemID, Layout.PlaceCount)
        end
    end
    return visible
end

function Layout:WatchCells(cells)
    local Core = _G.YiboCore
    if Core.Events and Core.Events.Fire and Core.HasCapability and Core:HasCapability("events", 1) then
        self.cellEvents = Core.Events
        self.cellEvents:Register("ITEM_CELL_LISTENER_READY_V1", cells, function(owner) ReplayCells(owner) end)
    end
end

function Layout:ItemReady(cells, itemID)
    if not self.cellEvents then return true end -- metadata still needs a page refresh
    return ReplayCells(cells, itemID)
end

function Layout:InsetIcon(cell)
    local Theme = _G.YiboCore.UITheme
    -- The icon sits just inside the tile's one-pixel border; Core re-applies
    -- the inset whenever the pixel size changes.
    Theme:SetPixelAnchor(cell.icon, function()
        local px = Theme:GetPixelSize(cell, 1)
        cell.icon:ClearAllPoints(); cell.icon:SetPoint("TOPLEFT", px, -px); cell.icon:SetPoint("BOTTOMRIGHT", -px, px)
    end)
    cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

function Layout:ResultLabels(cell, result, geometry, size, name)
    local Theme = _G.YiboCore.UITheme
    if result then
        if not cell.itemLabel then
            cell.itemLabel = Theme:CreateText(cell, Theme.Font.body, Theme.Colors.text, "LEFT")
            cell.itemLabel:SetPoint("TOPLEFT", cell, "TOPRIGHT", Theme.Space.xs, 0)
            cell.sourceLabel = Theme:CreateText(cell, Theme.Font.assist, Theme.Colors.muted, "LEFT")
            cell.sourceLabel:SetPoint("BOTTOMLEFT", cell, "BOTTOMRIGHT", Theme.Space.xs, 0)
        end
        local width = geometry.size - size - Theme.Space.xs
        cell.itemLabel:SetSize(width, size / 2)
        cell.sourceLabel:SetSize(width, size / 2)
        cell.itemLabel:SetText(name)
        cell.sourceLabel:SetText(result.source)
        cell.itemLabel:Show()
        cell.sourceLabel:Show()
    elseif cell.itemLabel then
        cell.itemLabel:Hide()
        cell.sourceLabel:Hide()
    end
end
