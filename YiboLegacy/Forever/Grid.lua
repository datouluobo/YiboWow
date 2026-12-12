local _, Addon = ...
-- One dense table renderer for every Legacy surface. Layout, colours, rules,
-- headers, scrolling, column paging and the current-character outline all come
-- from Core; this file only maps view-model cells onto those primitives.
local Grid = {}
Addon.Grid = Grid
local function T(...) return Addon.Text(...) end

local stateColors = {
    earned = "accent", done = "accent", conditionDone = "accent", explored = "accent", reached = "accent",
    collected = "accent", current = "accent", pending = "text", progress = "text", unexplored = "text",
    text = "text", claimAt = "warning", conditionOpen = "muted", unscanned = "muted", na = "muted",
    noCharacter = "muted", notOpen = "muted", unconfirmed = "muted", unlearned = "muted", locked = "muted",
}

function Grid.Color(state)
    local theme = Addon.core.UITheme
    return theme.Colors[stateColors[state] or "text"]
end

local function Paint(text, color)
    text:SetTextColor(color[1], color[2], color[3])
end

function Grid.SetClassIcon(texture, class)
    local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        texture:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        texture:SetTexCoord(unpack(coords))
    end
    texture:SetShown(coords ~= nil)
    return coords ~= nil
end

-- Native file/texture icon (achievement, item, spell) with the standard
-- inner crop that removes the baked-in icon border.
function Grid.SetIcon(texture, icon)
    if icon then
        texture:SetTexture(icon)
        texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    texture:SetShown(icon ~= nil)
    return icon ~= nil
end

-- Row/band icon size and the width it adds before the label.
Grid.ICON = 18
function Grid.IconWidth(row)
    return (row.classIcon or row.icon) and Grid.ICON + Addon.core.UITheme.Table.iconTextGap + 2 or 0
end

-- Class icons in character headers come from Core (`character-header-icon:1`,
-- required at startup).
function Grid.HeaderIcons()
    return true
end

function Grid.Create(parent)
    local theme = Addon.core.UITheme
    local grid = CreateFrame("Frame", nil, parent)
    grid.header = CreateFrame("Frame", nil, grid)
    grid.header:SetPoint("TOPLEFT"); grid.header:SetPoint("TOPRIGHT")
    grid.headerCells = {}
    grid.scroll = theme:CreateScrollFrame(grid)
    grid.body = CreateFrame("Frame", nil, grid.scroll)
    grid.scroll:SetScrollChild(grid.body)
    grid.scroll:BindScrollbarGutter(grid.header)
    grid.rows = {}
    grid.empty = theme:CreateText(grid, theme.Font.body, theme.Colors.muted, "CENTER")
    grid.empty:SetPoint("TOPLEFT", grid.header, "BOTTOMLEFT", 0, -theme.Space.md)
    grid.empty:SetPoint("TOPRIGHT", grid.header, "BOTTOMRIGHT", 0, -theme.Space.md)
    grid.empty:SetHeight(theme.Table.rowHeight)
    grid.footer = theme:CreateText(grid, theme.Font.assist, theme.Colors.muted)
    grid.footer:SetPoint("BOTTOMLEFT"); grid.footer:SetPoint("BOTTOMRIGHT")
    grid.footer:SetHeight(theme.Table.rowHeight)
    return grid
end

local function CreateCell(row)
    local theme = Addon.core.UITheme
    local cell = CreateFrame("Button", nil, row)
    cell.text = theme:CreateText(cell, theme.Font.assist, theme.Colors.text, "CENTER")
    cell.barBack = cell:CreateTexture(nil, "ARTWORK")
    cell.bar = cell:CreateTexture(nil, "OVERLAY")
    cell.marker = cell:CreateTexture(nil, "OVERLAY")
    cell.marker:SetSize(6, 6)
    cell.marker:SetPoint("TOPLEFT", 3, -3)
    cell.marks = {}
    cell.nodes = {}
    cell:SetScript("OnClick", function(self) if self.action then self.action() end end)
    return cell
end

-- One spent trait node: spell icon, name and one pip per rank.
local function NodeLine(cell, index)
    local line = cell.nodes[index]
    if line then return line end
    local theme = Addon.core.UITheme
    line = CreateFrame("Frame", nil, cell)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(20, 20); line.icon:SetPoint("LEFT", 0, 0)
    line.text = theme:CreateText(line, theme.Font.assist, theme.Colors.text)
    line.text:SetWordWrap(false)
    line.pips = {}
    line:EnableMouse(true)
    cell.nodes[index] = line
    return line
end

local function PaintNodes(cell, nodes, width, inset)
    local theme = Addon.core.UITheme
    local colors = theme.Colors
    local height = Addon.Panels.NODE_HEIGHT
    for index, node in ipairs(nodes or {}) do
        local line = NodeLine(cell, index)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", cell, "TOPLEFT", inset, -4 - (index - 1) * height)
        line:SetSize(math.max(1, width - inset * 2), height)
        local hasIcon = Grid.SetIcon(line.icon, node.icon)
        local textLeft = hasIcon and 24 or 0
        line.text:ClearAllPoints()
        line.text:SetPoint("TOPLEFT", line, "TOPLEFT", textLeft, 0)
        line.text:SetPoint("TOPRIGHT", line, "TOPRIGHT", 0, 0)
        line.text:SetHeight(18)
        line.text:SetJustifyH("LEFT")
        line.text:SetText(node.text or "")
        line.icon:ClearAllPoints(); line.icon:SetPoint("TOPLEFT", line, "TOPLEFT", 0, -2)
        local ranks = node.maxRanks or node.rank or 0
        for pip = 1, math.max(ranks, #line.pips) do
            local mark = line.pips[pip]
            if pip <= ranks then
                mark = mark or line:CreateTexture(nil, "OVERLAY")
                line.pips[pip] = mark
                local fill = pip <= (node.rank or 0) and colors.accent or colors.lineSoft
                mark:ClearAllPoints(); mark:SetPoint("TOPLEFT", line, "TOPLEFT", textLeft + (pip - 1) * 10, -21)
                mark:SetSize(8, 4)
                mark:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
                mark:Show()
            elseif mark then
                mark:Hide()
            end
        end
        if node.spell and GameTooltip.SetSpellByID then
            line:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if not pcall(GameTooltip.SetSpellByID, GameTooltip, node.spell) then GameTooltip:AddLine(node.text or "") end
                GameTooltip:Show()
            end)
            line:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        else
            line:SetScript("OnEnter", nil); line:SetScript("OnLeave", nil)
        end
        line:Show()
    end
    for index = #(nodes or {}) + 1, #cell.nodes do cell.nodes[index]:Hide() end
end

local function Marks(cell, count)
    for index = #cell.marks + 1, count do cell.marks[index] = cell:CreateTexture(nil, "OVERLAY") end
    for index = count + 1, #cell.marks do cell.marks[index]:Hide() end
end

-- Paints one model cell inside an x/width slot of a row.
local function PaintCell(cell, model, width, height, options)
    local theme = Addon.core.UITheme
    local colors = theme.Colors
    cell:ClearAllPoints()
    cell:SetPoint("TOPLEFT", cell:GetParent(), "TOPLEFT", options.x, 0)
    cell:SetSize(math.max(1, width), height)
    local exploration = model.unit == "places"
    local nearest = model.nearest == true and (not exploration or model.ratio > 0)
    local color = nearest and colors.warning or Grid.Color(model.state)
    local justify = options.justify or (model.lines and "LEFT") or "CENTER"
    cell.text:ClearAllPoints()
    cell.text:SetJustifyH(justify)
    cell.text:SetWordWrap(model.lines ~= nil)
    cell.text:SetJustifyV(model.lines and "TOP" or "MIDDLE")
    local inset = theme.Table.cellPadding
    local textBottom = (model.segments or model.pips) and 12 or ((model.ratio and (model.state == "progress" or model.state == "done")) and 5 or 0)
    if model.lines then
        cell.text:SetPoint("TOPLEFT", inset, -4); cell.text:SetPoint("BOTTOMRIGHT", -inset, 4)
        cell.text:SetText(table.concat(model.lines, "\n"))
    else
        cell.text:SetPoint("TOPLEFT", inset, 0); cell.text:SetPoint("BOTTOMRIGHT", -inset, textBottom)
        cell.text:SetText(not exploration and model.text or "")
    end
    if model.class then cell.text:SetTextColor(theme:GetCharacterNameColor(model.class)) else Paint(cell.text, color) end
    if model.nodes then cell.text:SetText("") end
    PaintNodes(cell, model.nodes, width, inset)
    local done = model.state == "done" and model.ratio ~= nil
    local showBar = (model.state == "progress" and model.ratio ~= nil) or done
    cell.barBack:SetShown(showBar and not exploration)
    cell.bar:SetShown(showBar)
    if exploration and done then
        if not cell.check then
            cell.check = cell:CreateTexture(nil, "OVERLAY")
            cell.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            cell.check:SetSize(14, 14)
            cell.check:SetPoint("RIGHT", -inset, 0)
        end
        cell.check:Show()
    elseif cell.check then
        cell.check:Hide()
    end
    if exploration then
        local barWidth = math.max(1, width - inset * 2 - 18)
        local color = nearest and colors.warning or colors.accent
        local fill = math.max(1, barWidth * model.ratio)
        if model.ratio == 0 then
            color, fill = colors.lineSoft, math.min(9, barWidth)
        end
        cell.bar:ClearAllPoints()
        cell.bar:SetPoint(model.ratio == 0 and "CENTER" or "LEFT", model.ratio == 0 and -9 or inset, 0)
        cell.bar:SetSize(fill, model.ratio == 0 and 2 or 4)
        cell.bar:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    elseif showBar then
        local barWidth = math.max(1, width - inset * 2)
        cell.barBack:ClearAllPoints(); cell.barBack:SetPoint("BOTTOMLEFT", inset, 3); cell.barBack:SetSize(barWidth, 3)
        cell.barBack:SetColorTexture(colors.lineSoft[1], colors.lineSoft[2], colors.lineSoft[3], colors.lineSoft[4])
        cell.bar:ClearAllPoints(); cell.bar:SetPoint("BOTTOMLEFT", inset, 3)
        cell.bar:SetSize(math.max(1, barWidth * math.min(1, model.ratio)), 3)
        local barColor = nearest and colors.warning or colors.accent
        cell.bar:SetColorTexture(barColor[1], barColor[2], barColor[3], done and 0.7 or 1)
    end
    -- The amber marker is a shape as well as a colour (PRODUCT.md principle 4).
    cell.marker:SetShown(nearest and not exploration)
    if nearest and not exploration then cell.marker:SetColorTexture(colors.warning[1], colors.warning[2], colors.warning[3], 1) end
    local count = (model.segments and model.segments[2]) or (model.pips and #model.pips) or 0
    Marks(cell, count)
    if count > 0 then
        local gap = 2
        local markWidth = math.max(2, math.min(model.pips and 14 or 8, (width - inset * 2 - gap * (count - 1)) / count))
        local total = markWidth * count + gap * (count - 1)
        local left = justify == "LEFT" and inset or (width - total) / 2
        for index = 1, count do
            local mark = cell.marks[index]
            local fill
            if model.pips then
                local pip = model.pips[index]
                fill = pip == "earned" and colors.accent or (pip == "next" and colors.warning or colors.lineSoft)
            else
                fill = index <= model.segments[1] and colors.accent or colors.lineSoft
            end
            mark:ClearAllPoints(); mark:SetPoint("BOTTOMLEFT", left + (index - 1) * (markWidth + gap), 4)
            mark:SetSize(markWidth, 5)
            mark:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
            mark:Show()
        end
    end
    cell.action = options.action
    cell:EnableMouse(options.action ~= nil or options.tooltip ~= nil)
    if options.tooltip then theme:BindTooltip(cell, options.tooltip.title, options.tooltip.lines)
    else theme:ClearTooltip(cell) end
    cell:Show()
end

local function GetRow(grid, index)
    local row = grid.rows[index]
    if row then return row end
    local theme = Addon.core.UITheme
    row = CreateFrame("Button", nil, grid.body, "BackdropTemplate")
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(Grid.ICON, Grid.ICON)
    row.label = theme:CreateText(row, theme.Font.body, theme.Colors.text)
    row.text = theme:CreateText(row, theme.Font.body, theme.Colors.text)
    row.chevron = theme:CreateText(row, theme.Font.body, theme.Colors.muted, "RIGHT")
    row.chevron:SetText("›")
    row.cells, row.dims = {}, {}
    row.rule = row:CreateTexture(nil, "OVERLAY")
    row.rule:SetPoint("BOTTOMLEFT"); row.rule:SetPoint("BOTTOMRIGHT")
    theme:ApplyPixelRule(row.rule, "horizontal", { color = theme.Colors.matrixLine })
    row:SetScript("OnClick", function(self) if self.action then self.action() end end)
    grid.rows[index] = row
    return row
end

local function Measure(size, text)
    return Addon.core.UITheme:MeasureText(size, text)
end

-- Resolves column widths. Character columns share one width and page through
-- Core when the complete roster does not fit beside the label column.
local function Columns(grid, model, context, width, options)
    local theme, view = Addon.core.UITheme, Addon.core.AccountView
    local insets = theme.Table.cellPadding * 2 + theme.Table.iconTextRasterTolerance
    local fixed, fixedTotal = {}, 0
    for index, title in ipairs(model.columns or {}) do
        local widest = Measure(theme.Font.assist, title)
        for _, row in ipairs(model.rows) do
            local cell = row.fixed and row.fixed[index]
            if cell then widest = math.max(widest, Measure(theme.Font.assist, cell.text or ""), cell.pips and #cell.pips * 16 or 0) end
        end
        fixed[index] = math.ceil(widest + insets)
        fixedTotal = fixedTotal + fixed[index]
    end
    local labelMinimum = Measure(theme.Font.body, model.labelTitle or "")
    for _, row in ipairs(model.rows) do
        if row.kind == "row" and row.label then
            labelMinimum = math.max(labelMinimum, Measure(theme.Font.body, row.label) + Grid.IconWidth(row) + (row.indent and 12 or 0))
        end
    end
    labelMinimum = math.ceil(math.min(labelMinimum + insets, options.labelMax or math.max(120, width * 0.42)))
    local characters, info, characterWidth = model.characters or {}, nil, 0
    if #characters > 0 then
        local minimum = Measure(theme.Font.assist, T("state_unconfirmed"))
        for _, row in ipairs(model.rows) do
            for _, cell in pairs(row.cells or {}) do
                local text = (cell.lines or cell.nodes or cell.unit == "places") and "" or cell.text or ""
                minimum = math.max(minimum, Measure(theme.Font.assist, text))
                for _, line in ipairs(cell.lines or {}) do minimum = math.max(minimum, Measure(theme.Font.assist, line)) end
                for _, node in ipairs(cell.nodes or {}) do
                    minimum = math.max(minimum, Measure(theme.Font.assist, node.text or "") + (node.icon and 24 or 0))
                end
            end
        end
        minimum = math.ceil(math.min(minimum + insets, options.cellMax or 200))
        local preferred = math.max(minimum, theme:GetCharacterMatrixColumnWidth(context, characters, { classIcon = Grid.HeaderIcons() }))
        characterWidth = view:FitRepeatedColumnWidth(width, labelMinimum + fixedTotal, #characters, preferred, minimum)
        characters, info = view:GetColumnPage(Addon.pageID, options.pageKey, characters, width, labelMinimum + fixedTotal, characterWidth)
    end
    local label = math.max(labelMinimum, width - fixedTotal - characterWidth * #characters)
    return { label = label, fixed = fixed, characters = characters, characterWidth = characterWidth, info = info,
        total = label + fixedTotal + characterWidth * #characters }
end

local function HeaderCell(grid, index)
    local theme = Addon.core.UITheme
    local header = grid.headerCells[index] or theme:CreateMatrixHeader(grid.header)
    grid.headerCells[index] = header
    return header
end

local function LayoutExplorationDetail(grid, data, width)
    local theme = Addon.core.UITheme
    local detail = grid.detail
    if not detail then
        detail = CreateFrame("Frame", nil, grid.body)
        detail:SetFrameLevel(grid.body:GetFrameLevel() + 2)
        detail.title = theme:CreateText(detail, theme.Font.body, theme.Colors.text)
        detail.summary = theme:CreateText(detail, theme.Font.assist, theme.Colors.muted)
        detail.locations = theme:CreateText(detail, theme.Font.assist, theme.Colors.text)
        detail.date = theme:CreateText(detail, theme.Font.assist, theme.Colors.muted)
        detail.tiles = {}
        grid.detail = detail
    end
    local inset, gap = theme.Space.md, theme.Space.md
    local contentWidth = math.max(1, width - inset * 2)
    local art = data.mapArt
    local stacked = art and contentWidth < 440
    local mapWidth, mapHeight = 0, 0
    if art then
        mapWidth = math.min(248, 170 * art.width / art.height, stacked and contentWidth or contentWidth * 0.38)
        mapHeight = mapWidth * art.height / art.width
    end
    local textWidth = art and not stacked and contentWidth - mapWidth - gap or contentWidth
    local top = inset
    local function Line(fontString, value)
        fontString:SetShown(value ~= nil and value ~= "")
        if not value or value == "" then return end
        fontString:ClearAllPoints()
        fontString:SetPoint("TOPLEFT", detail, "TOPLEFT", inset, -top)
        fontString:SetWidth(textWidth)
        fontString:SetHeight(0)
        fontString:SetWordWrap(true)
        fontString:SetNonSpaceWrap(true)
        fontString:SetText(value)
        local height = math.ceil(fontString:GetStringHeight())
        fontString:SetHeight(height)
        top = top + height + theme.Space.xs
    end
    Line(detail.title, data.text)
    Line(detail.summary, data.summary)
    Line(detail.locations, data.locations)
    Line(detail.date, data.completedOn)
    local count = art and #art.textures or 0
    if art then
        local scale = mapWidth / art.width
        local left = stacked and inset or width - inset - mapWidth
        local mapTop = stacked and top or inset
        for index, textureID in ipairs(art.textures) do
            local tile = detail.tiles[index] or detail:CreateTexture(nil, "ARTWORK")
            detail.tiles[index] = tile
            local x = (index - 1) % art.columns * art.tileWidth
            local y = math.floor((index - 1) / art.columns) * art.tileHeight
            local tileWidth = math.min(art.tileWidth, art.width - x)
            local tileHeight = math.min(art.tileHeight, art.height - y)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", detail, "TOPLEFT", left + x * scale, -mapTop - y * scale)
            tile:SetSize(tileWidth * scale, tileHeight * scale)
            tile:SetTexture(textureID)
            tile:SetTexCoord(0, tileWidth / art.tileWidth, 0, tileHeight / art.tileHeight)
            tile:Show()
        end
        top = math.max(top, mapTop + mapHeight)
    end
    for index = count + 1, #detail.tiles do detail.tiles[index]:Hide() end
    return math.ceil(top + inset)
end

-- model: { labelTitle, columns, characters, rows, footer, dimColumns, emptyText }
-- options: { pageKey, width, height, context, pagerParent, pagerAnchor, onAction }
function Grid.Render(grid, model, options)
    local theme, view = Addon.core.UITheme, Addon.core.AccountView
    local colors = theme.Colors
    local context = options.context
    local rowHeight = theme.Table.rowHeight
    local footerHeight = model.footer and rowHeight or 0
    local headerHeight = #(model.characters or {}) > 0 and theme:GetCharacterHeaderHeight(context) or theme.Table.headerHeight
    local bodyHeight, expanded = 0, nil
    if grid.detail then grid.detail:Hide() end
    for _, row in ipairs(model.rows) do
        if row.kind == "detail" then
            expanded = row
        else
            row.height = row.height or (row.kind == "band" and theme.Table.groupHeight)
                or (row.kind == "subband" and 22) or rowHeight
            bodyHeight = bodyHeight + row.height
        end
    end
    local detailHeight = expanded and LayoutExplorationDetail(grid, expanded, options.width) or 0
    grid:SetSize(options.width, options.height)
    local width = view:GetScrollSurfaceWidth({ surfaceAvailableWidth = options.width }, grid, bodyHeight + detailHeight, headerHeight + footerHeight)
    if expanded then
        expanded.height = width == options.width and detailHeight or LayoutExplorationDetail(grid, expanded, width)
        bodyHeight = bodyHeight + expanded.height
    end
    local layout = Columns(grid, model, context, width, options)
    grid.layout = layout
    -- Header strip.
    grid.header:SetHeight(headerHeight)
    local cells, x = 0, 0
    local function Header(title, cellWidth, justify)
        cells = cells + 1
        local header = HeaderCell(grid, cells)
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", grid.header, "TOPLEFT", x, 0); header:SetWidth(cellWidth)
        theme:SetMatrixHeader(header, title, { justify = justify, height = headerHeight })
        theme:ClearTooltip(header)
        x = x + cellWidth
        return header
    end
    Header(model.labelTitle or "", layout.label, "LEFT")
    for index, title in ipairs(model.columns or {}) do Header(title, layout.fixed[index]) end
    local characterX, currentX, currentHeader = x, nil, nil
    local currentID = Addon.core.Characters:GetCurrentID()
    for _, character in ipairs(layout.characters) do
        cells = cells + 1
        local header = HeaderCell(grid, cells)
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", grid.header, "TOPLEFT", x, 0); header:SetWidth(layout.characterWidth)
        theme:SetCharacterHeader(header, character, context, { nameMode = "short", classIcon = Grid.HeaderIcons() })
        if character.id == currentID then currentX, currentHeader = x, header end
        x = x + layout.characterWidth
    end
    for index = cells + 1, #grid.headerCells do grid.headerCells[index]:Hide() end
    -- Core's gutter wrapper records every SetPoint; clear first so refreshes
    -- replace the anchors instead of accumulating them.
    grid.scroll:ClearAllPoints()
    grid.scroll:SetPoint("TOPLEFT", grid.header, "BOTTOMLEFT")
    grid.scroll:SetPoint("BOTTOMRIGHT", grid, "BOTTOMRIGHT", 0, footerHeight)
    -- Body rows.
    grid.body:SetSize(math.max(1, width), math.max(1, bodyHeight))
    local top, columnWidths = 0, {}
    for index = 1, #layout.characters do columnWidths[index] = layout.characterWidth end
    for index, model_row in ipairs(model.rows) do
        local row = GetRow(grid, index)
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", grid.body, "TOPLEFT", 0, -top)
        row:SetSize(math.max(1, width), model_row.height)
        Grid.PaintRow(row, model_row, layout, model, options, index, characterX)
        if model_row == expanded then
            grid.detail:ClearAllPoints()
            grid.detail:SetAllPoints(row)
            grid.detail:Show()
        end
        theme:ApplyDataColumnTints(row, model_row.kind == "row" and columnWidths or {}, model_row.height, characterX)
        row:Show()
        top = top + model_row.height
    end
    for index = #model.rows + 1, #grid.rows do grid.rows[index]:Hide() end
    grid.scroll:SetContentHeight(bodyHeight)
    grid.empty:SetText(model.emptyText or T("empty"))
    grid.empty:SetShown(#model.rows == 0)
    grid.footer:SetText(model.footer or "")
    grid.footer:SetShown(model.footer ~= nil)
    grid.outline = grid.outline or theme:CreateCurrentCharacterOutline(grid)
    theme:UpdateCurrentCharacterColumnOutline(grid.outline, currentHeader, grid.scroll, 0, layout.characterWidth,
        currentHeader ~= nil and not options.preview, currentX)
    if options.pagerParent then
        view:UpdateColumnPager(options.pagerParent, Addon.pageID, options.pageKey,
            #layout.characters > 0 and layout.info or nil, options.pagerAnchor, T("characters"))
    end
    return layout
end

local function HideRowParts(row)
    row.icon:Hide(); row.label:Hide(); row.text:Hide(); row.chevron:Hide()
    for _, cell in ipairs(row.cells) do cell:Hide() end
    for _, dim in ipairs(row.dims) do dim:Hide() end
end

function Grid.PaintRow(row, data, layout, model, options, index, characterX)
    local theme = Addon.core.UITheme
    local colors = theme.Colors
    HideRowParts(row)
    row.action = nil
    theme:ClearTooltip(row)
    local height = data.height
    if data.kind == "detail" then
        row:SetBackdropColor(unpack(colors.selected))
        return
    end
    if data.kind ~= "row" then
        -- Section rows follow the Core table section style (toolbar fill,
        -- body text, whole row as the hit target) instead of carrying a
        -- separate button; a category link shows only a muted chevron.
        local more = data.kind == "more"
        local fill = (data.kind == "subband" or more) and theme:GetDataRowColor(index) or colors.toolbar
        row:SetBackdropColor(fill[1], fill[2], fill[3], fill[4] or 1)
        local linked = data.link and options.onAction
        local left = theme.Table.cellPadding + (more and 12 or 0)
        -- Category bands carry their native category icon before the title.
        if data.kind == "band" and Grid.SetIcon(row.icon, data.icon) then
            row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", left, 0)
            row.icon:SetDesaturated(data.muted == true)
            left = left + Grid.ICON + theme.Table.iconTextGap + 2
        end
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", left, 0)
        row.text:SetPoint("TOPRIGHT", linked and -(theme.Table.cellPadding + 16) or -theme.Table.cellPadding, 0)
        row.text:SetHeight(height)
        theme:ApplyTextStyle(row.text, (data.kind == "subband" or more) and theme.Font.assist or theme.Font.body)
        row.text:SetText(data.text or "")
        local color = data.kind == "notice" and colors.warning
            or (more and colors.accent)
            or ((data.muted or data.kind == "subband") and colors.muted or colors.text)
        Paint(row.text, color)
        row.text:Show()
        if linked then
            row.chevron:ClearAllPoints(); row.chevron:SetPoint("RIGHT", -theme.Table.cellPadding, 0)
            row.chevron:SetSize(12, height); row.chevron:Show()
            row.action = function() options.onAction({ kind = "category", group = data.link }) end
            theme:BindTooltip(row, T("viewCategory", T(data.link)))
        end
        if data.challenge and options.onAction then
            row.action = function() options.onAction({ kind = "challenge", challenge = data.challenge }) end
        end
        return
    end
    local fill = theme:GetDataRowColor(index)
    row:SetBackdropColor(fill[1], fill[2], fill[3], fill[4] or 1)
    local left = theme.Table.cellPadding + (data.indent and 12 or 0)
    row.icon:SetDesaturated(false)
    if data.classIcon and Grid.SetClassIcon(row.icon, data.classIcon) then
        row.icon:SetSize(Grid.ICON, Grid.ICON)
        row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", left, 0)
        left = left + Grid.IconWidth(data)
    elseif Grid.SetIcon(row.icon, data.icon) then
        -- Native challenge / reward icon; an earned challenge is desaturated
        -- so pending rows keep the colour.
        row.icon:SetSize(Grid.ICON, Grid.ICON)
        row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", left, 0)
        row.icon:SetDesaturated(data.earned == true)
        left = left + Grid.IconWidth(data)
    end
    row.label:ClearAllPoints(); row.label:SetPoint("LEFT", left, 0)
    row.label:SetSize(math.max(1, layout.label - left - theme.Table.cellPadding), height)
    row.label:SetText(data.label or "")
    if data.classIcon then row.label:SetTextColor(theme:GetCharacterNameColor(data.classIcon))
    else Paint(row.label, (data.indent or data.earned) and colors.muted or colors.text) end
    row.label:Show()
    local challenge = data.challenge
    local completedOn = data.region and Addon.View.ExplorationDate(data.region.completedOn)
    if data.itemID then
        -- Reward rows show the game's own item tooltip.
        row.item = { itemID = data.itemID, name = data.label }
        row:SetScript("OnEnter", Addon.Panels.ShowItemTooltip)
        row:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end
    if challenge then
        local lines = {}
        if challenge.description and challenge.description ~= "" then lines[#lines + 1] = challenge.description end
        if challenge.areas and challenge.completedOn then lines[#lines + 1] = Addon.View.ExplorationDate(challenge.completedOn) end
        if options.canOpen then lines[#lines + 1] = { text = T("clickOpen"), color = colors.muted } end
        theme:BindTooltip(row, challenge.title, lines)
        if options.onAction and options.canOpen then
            row.action = function() options.onAction({ kind = "challenge", challenge = challenge }) end
        end
    elseif completedOn then
        theme:BindTooltip(row, data.region.name, { completedOn })
    end
    local slot, x = 0, layout.label
    local function Next(model_cell, cellWidth, extra)
        slot = slot + 1
        local cell = row.cells[slot] or CreateCell(row)
        row.cells[slot] = cell
        extra = extra or {}
        extra.x = x
        PaintCell(cell, model_cell, cellWidth, height, extra)
        x = x + cellWidth
        return cell
    end
    for column, cellWidth in ipairs(layout.fixed) do
        Next((data.fixed and data.fixed[column]) or Addon.View.Cell("na"), cellWidth)
    end
    if #layout.characters > 0 then
        if data.merged then
            Next(data.merged, layout.characterWidth * #layout.characters)
        else
            for _, character in ipairs(layout.characters) do
                local model_cell = (data.cells and data.cells[character.id]) or Addon.View.Cell("na")
                local action, tooltip
                if model_cell.expandKey and options.onAction then
                    local key = model_cell.expandKey
                    action = function() options.onAction({ kind = "expand", key = key }) end
                end
                if model_cell.unit == "places" then
                    local lines = { Addon.View.ExplorationSummary(model_cell) }
                    if model_cell.state == "done" and completedOn then lines[#lines + 1] = completedOn end
                    if action then lines[#lines + 1] = T(model_cell.selected and "collapse" or "expand") end
                    tooltip = { title = Addon.View.Name(character), lines = lines }
                elseif model_cell.at then
                    tooltip = { title = Addon.View.Name(character), lines = { T("lastSeen", Addon.View.FormatTime(model_cell.at)) } }
                end
                Next(model_cell, layout.characterWidth, { action = action, tooltip = tooltip })
            end
        end
    end
    -- A never-scanned character is greyed as a whole column, never filled in.
    local dims = 0
    for position, character in ipairs(layout.characters) do
        if model.dimColumns and model.dimColumns[character.id] then
            dims = dims + 1
            local dim = row.dims[dims] or row:CreateTexture(nil, "ARTWORK", nil, 1)
            row.dims[dims] = dim
            dim:ClearAllPoints()
            dim:SetPoint("TOPLEFT", row, "TOPLEFT", characterX + (position - 1) * layout.characterWidth, 0)
            dim:SetSize(layout.characterWidth, height)
            dim:SetColorTexture(colors.bg[1], colors.bg[2], colors.bg[3], 0.55)
            dim:Show()
        end
    end
end
