local Addon, Core = _G.YiboCrafting, _G.YiboCore
if not (Core and Core.UITheme) then return end
local function L(key, ...)
    local fullKey = "UI." .. key
    return Core.Locale:Get("YiboCrafting", fullKey, ...)
end
local Theme = Core.UITheme
local Matrix = {}
Addon.RecipeMatrix = Matrix

local ID = "crafting"
local C = Theme.Colors
local H = Theme.Table.rowHeight
local function Label(parent, size, color, justify)
    return Theme:CreateText(parent, size or Theme.Font.body, color or C.text, justify or "LEFT")
end

local function SetColor(text, color)
    text:SetTextColor(color[1], color[2], color[3])
end

-- Width of the panels' Core pixel border in UI units.  Content sits exactly
-- inside it, so insets use one border and budgets use two.
local function BorderPixel(panel)
    return Theme:GetPixelSize(panel, 1)
end

local function Panel(parent)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Theme:ApplyPixelBackdrop(frame)
    frame:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], C.panel[4])
    frame:SetBackdropBorderColor(C.matrixLine[1], C.matrixLine[2], C.matrixLine[3], C.matrixLine[4])
    return frame
end

local function MatrixCharacterWidth()
    -- Status cells fit their two-character values. Long names wrap in headers
    -- instead of widening every character column.
    return math.ceil(Theme:MeasureText(Theme.Font.assist, L("NAME_WIDTH")) + Theme.Table.cellInset * 2 + Theme.Table.iconTextRasterTolerance)
end

local function MatrixCharacterMinWidth()
    -- Two-character status values stay readable; long character names wrap.
    return math.ceil(Theme:MeasureText(Theme.Font.assist, L("NAME_MIN_WIDTH")) + Theme.Table.cellInset * 2 + Theme.Table.iconTextRasterTolerance)
end

local function Row(parent, index)
    local row = parent.rows[index]
    if row then return row end
    row = CreateFrame("Button", nil, parent.body, "BackdropTemplate")
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.name = Label(row)
    row.meta = Label(row, Theme.Font.assist, C.muted)
    row.cells = {}
    -- The row's only line is its bottom rule; Core keeps it one physical pixel.
    row.rule = row:CreateTexture(nil, "OVERLAY")
    row.rule:SetPoint("BOTTOMLEFT"); row.rule:SetPoint("BOTTOMRIGHT")
    Theme:ApplyPixelRule(row.rule, "horizontal", { color = C.matrixLine })
    parent.rows[index] = row
    return row
end

local function ClearRows(panel, from)
    for index = from, #panel.rows do panel.rows[index]:Hide() end
end

local function PositionScroll(panel, top, absoluteTop)
    Theme:SetPixelAnchor(panel.scroll, function()
        local px = BorderPixel(panel)
        panel.scroll:ClearAllPoints()
        panel.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", px, -(absoluteTop and top or top + px))
        panel.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -px, px)
    end)
end

-- Scroll over the complete catalog while retaining only enough row frames for
-- the visible viewport. The scroll child still has the full catalog height.
local function RenderVisibleRows(panel, items, totalHeight, paint)
    panel.visibleItems = items
    panel.paintVisible = paint
    local lastFirst, lastLast
    panel.renderVisible = function(force)
        local offset = panel.scroll:GetVerticalScroll() or 0
        local height = math.max(1, panel.scroll:GetHeight() or 1)
        local maxOffset = math.max(0, totalHeight - height)
        if offset > maxOffset then
            offset = maxOffset
            panel.scroll:SetVerticalScroll(offset)
        end
        local low, high = 1, #panel.visibleItems
        while low <= high do
            local middle = math.floor((low + high) / 2)
            local item = panel.visibleItems[middle]
            if item.top + item.height <= offset then low = middle + 1
            else high = middle - 1 end
        end
        if panel.onVisibleRange then panel.onVisibleRange(low) end
        local last = low - 1
        for index = low, #panel.visibleItems do
            local item = panel.visibleItems[index]
            if item.top > offset + height + H then break end
            last = index
        end
        if not force and low == lastFirst and last == lastLast then return end
        lastFirst, lastLast = low, last
        local count = 0
        for index = low, last do
            local item = panel.visibleItems[index]
            count = count + 1
            local row = Row(panel, count)
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, -item.top)
            row:SetSize(panel.contentWidth, item.height)
            panel.paintVisible(row, item, index)
            row:Show()
        end
        ClearRows(panel, count + 1)
    end
    panel.body:SetSize(math.max(1, panel.contentWidth), math.max(1, totalHeight))
    panel.scroll:SetContentHeight(totalHeight)
    panel.renderVisible()
    panel.scroll:RefreshScrollbar()
end

local function BindVisibleRows(panel)
    panel.scroll:HookScript("OnVerticalScroll", function()
        GameTooltip:Hide()
        if panel.renderVisible then panel.renderVisible() end
    end)
    panel.scroll:HookScript("OnSizeChanged", function(scroll)
        local width = scroll:GetWidth()
        if panel.lastViewportWidth and panel.lastViewportWidth ~= width then Core.AccountView:NotifyPageChanged(ID) end
        panel.lastViewportWidth = width
        if panel.renderVisible then panel.renderVisible() end
    end)
end

local stateKeys = { learned = "LEARNED", unlearned = "UNLEARNED", unknown = "UNKNOWN_SYMBOL",
    ["not-applicable"] = "NOT_APPLICABLE_SYMBOL" }
local stateColors = { learned = C.accent, unlearned = C.muted, unknown = C.warning, ["not-applicable"] = C.muted }

function Matrix:GetRecipeWidth()
    return math.max(225, Theme:GetIconTextColumnWidth(23, Theme.Font.body, L("RECIPE_NAME"), 8))
end

function Matrix:GetCharacterWidth()
    return MatrixCharacterWidth()
end

function Matrix:Filter(entries, characters, state, getState, matchesCategory, matchesExtra)
    local result, query = {}, (state.search or ""):lower()
    for _, entry in ipairs(entries) do
        if (not state.profession or entry.professionID == state.profession)
            and (not state.category or matchesCategory(entry, state.category))
            and (query == "" or entry.name:lower():find(query, 1, true)
                or tostring(entry.id):find(query, 1, true) or (matchesExtra and matchesExtra(entry, query))) then
            local matches = not state.status
            if state.status then
                for _, character in ipairs(characters) do
                    if (not state.character or character.id == state.character) and getState(entry, character.id) == state.status then
                        matches = true
                        break
                    end
                end
            end
            if matches then result[#result + 1] = entry end
        end
    end
    return result
end

Matrix.Panel = Panel
Matrix.Row = Row
Matrix.ClearRows = ClearRows
Matrix.PositionScroll = PositionScroll
Matrix.RenderVisibleRows = RenderVisibleRows
Matrix.BindVisibleRows = BindVisibleRows

function Matrix:Create(parent)
    local panel = Panel(parent)
    panel.header = CreateFrame("Frame", nil, panel)
    panel.header.title = Label(panel.header, Theme.Font.assist, C.muted)
    panel.header.cells = {}
    panel.scroll = Theme:CreateScrollFrame(panel)
    panel.body = CreateFrame("Frame", nil, panel.scroll)
    panel.scroll:SetScrollChild(panel.body)
    panel.rows = {}
    BindVisibleRows(panel)
    panel.empty = Label(panel, Theme.Font.body, C.muted, "CENTER")
    panel.empty:SetPoint("CENTER")
    return panel
end

function Matrix:Render(parent, panel, context, entries, characters, options)
    local showStates = options.showLearning or options.getDetail ~= nil
    local inset = Theme:GetMatrixInsets(false)
    local px = BorderPixel(panel)
    local horizontalInsets = options.horizontalInsets or (inset.left + inset.right)
    local rowHeight = options.rowHeight or H
    local bodyHeight = #entries * rowHeight
    local minimumWidth = math.max(MatrixCharacterMinWidth(), options.minimumCharacterWidth or 0)
    local preferredWidth = math.max(minimumWidth, MatrixCharacterWidth())
    local headerHeight = 42
    local fixedHeight = options.fixedHeight + headerHeight
    local width = math.max(1, Core.AccountView:GetScrollSurfaceWidth(context, parent, bodyHeight, fixedHeight) - horizontalInsets - 2 * px)
    local recipeWidth = self:GetRecipeWidth()
    local characterWidth = Core.AccountView:FitRepeatedColumnWidth(
        width, recipeWidth, #characters, preferredWidth, minimumWidth)
    local shown, pageInfo = Core.AccountView:GetColumnPage(ID, options.pageKey, characters, width, recipeWidth, characterWidth)
    local displayCharacters = #entries > 0 and showStates and shown or {}
    if #displayCharacters > 0 and pageInfo and pageInfo.pages and pageInfo.pages > 1 and options.inlinePager then
        headerHeight = 72
        fixedHeight = options.fixedHeight + headerHeight
        width = math.max(1, Core.AccountView:GetScrollSurfaceWidth(context, parent, bodyHeight, fixedHeight) - horizontalInsets - 2 * px)
        characterWidth = Core.AccountView:FitRepeatedColumnWidth(width, recipeWidth, #characters, preferredWidth, minimumWidth)
        shown, pageInfo = Core.AccountView:GetColumnPage(ID, options.pageKey, characters, width, recipeWidth, characterWidth)
        displayCharacters = #entries > 0 and showStates and shown or {}
    end
    PositionScroll(panel, headerHeight)
    -- The header and the scroll share the same left border inset, so the
    -- outline's viewport x below stays equal to the header cell's x.
    Theme:SetPixelAnchor(panel.header, function()
        local inner = BorderPixel(panel)
        panel.header:ClearAllPoints(); panel.header:SetPoint("TOPLEFT", panel, "TOPLEFT", inner, -inner)
        panel.header:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -inner, -inner)
    end)
    panel.header:SetHeight(headerHeight)
    panel.header.title:ClearAllPoints(); panel.header.title:SetPoint("BOTTOMLEFT", panel.header, "BOTTOMLEFT", 8, 0)
    panel.header.title:SetSize(math.max(1, recipeWidth - 8), 42)
    panel.header.title:SetShown(options.showNames or options.showProfessions)
    for index, character in ipairs(displayCharacters) do
        local header = panel.header.cells[index] or Theme:CreateMatrixHeader(panel.header)
        panel.header.cells[index] = header
        header:ClearAllPoints(); header:SetPoint("BOTTOMLEFT", panel.header, "BOTTOMLEFT", recipeWidth + (index - 1) * characterWidth, 0)
        header:SetWidth(characterWidth)
        Theme:SetCharacterHeader(header, character, context, { nameMode = "short" })
    end
    for index = #displayCharacters + 1, #panel.header.cells do panel.header.cells[index]:Hide() end
    if not panel.gutterBound then panel.scroll:BindScrollbarGutter(panel.header); panel.gutterBound = true end
    panel.currentOutline = panel.currentOutline or Theme:CreateCurrentCharacterOutline(panel)
    local currentID = Core.Characters:GetCurrentID()
    local currentX, currentHeader
    for index, character in ipairs(displayCharacters) do
        if character.id == currentID then
            currentX, currentHeader = recipeWidth + (index - 1) * characterWidth, panel.header.cells[index]
        end
    end
    -- The header strip is taller than the character cells (pager row), so the
    -- outline starts at the current character's own header cell.
    Theme:UpdateCurrentCharacterColumnOutline(panel.currentOutline, currentHeader, panel.scroll,
        0, characterWidth, currentX ~= nil, currentX)
    -- Profession names live in the recipe column header instead of taking a
    -- separate row.  The header follows the profession of the first visible
    -- row; when several professions are listed, the first recipe of each
    -- profession also carries a small profession tag.
    local items, top, lastProfession, professionCount = {}, 0, nil, 0
    for _, entry in ipairs(entries) do
        local first = entry.professionID ~= lastProfession
        if first then lastProfession = entry.professionID; professionCount = professionCount + 1 end
        items[#items + 1] = { kind = "recipe", entry = entry, top = top, height = rowHeight, professionStart = first }
        top = top + rowHeight
    end
    local function SetProfessionHeader(firstIndex)
        local item = items[firstIndex] or items[1]
        local name = options.showProfessions and item and options.professionName(item.entry.professionID)
        panel.header.title:SetText(name and L("RECIPE_HEADER_PROFESSION", name) or L("RECIPE_NAME"))
    end
    panel.onVisibleRange = SetProfessionHeader
    SetProfessionHeader(1)
    panel.contentWidth = width
    local columnWidths = {}
    for ci = 1, #displayCharacters do columnWidths[ci] = characterWidth end
    RenderVisibleRows(panel, items, top, function(row, item, index)
        row.meta:Hide()
        local tag = options.showProfessions and professionCount > 1 and item.professionStart and options.professionName(item.entry.professionID)
        local tagWidth = 0
        if tag then
            row.meta:ClearAllPoints(); row.meta:SetPoint("RIGHT", row, "LEFT", recipeWidth - 6, 0)
            row.meta:SetText(tag); SetColor(row.meta, C.muted); row.meta:Show()
            tagWidth = math.ceil((row.meta:GetStringWidth() or 0) + 6)
        end
        local entry = item.entry
        Theme:ApplyDataColumnTints(row, columnWidths, rowHeight, recipeWidth)
        local fill = options.selectedKey ~= nil and options.selectedKey == entry.key and C.selected or Theme:GetDataRowColor(index)
        row:SetBackdropColor(unpack(fill))
        if options.paintRecipe then
            options.paintRecipe(row, entry, recipeWidth, tagWidth)
        else
            row.icon:Hide()
            row.name:ClearAllPoints()
            row.name:SetPoint("LEFT", 8, 0)
            row.name:SetWidth(math.max(1, recipeWidth - 16 - tagWidth))
            row.name:SetText(entry.name)
            row.name:SetShown(options.showNames)
        end
        for cellIndex, character in ipairs(displayCharacters) do
            local cell = row.cells[cellIndex] or Label(row, Theme.Font.assist, C.muted, "CENTER")
            row.cells[cellIndex] = cell
            cell:ClearAllPoints(); cell:SetPoint("LEFT", row, "LEFT", recipeWidth + (cellIndex - 1) * characterWidth, 0)
            cell:SetSize(characterWidth, rowHeight)
            local state = options.getState(entry, character.id)
            local text = options.showLearning and L(stateKeys[state]) or ""
            local detail = options.getDetail and options.getDetail(entry, character.id)
            if detail then text = text ~= "" and (text .. "\n" .. detail) or detail end
            cell:SetText(text)
            SetColor(cell, options.showLearning and stateColors[state] or C.muted)
            cell:Show()
        end
        for cellIndex = #displayCharacters + 1, #row.cells do row.cells[cellIndex]:Hide() end
        if options.bindCells then options.bindCells(row, entry, displayCharacters, recipeWidth) end
    end)
    panel.empty:SetWidth(math.max(1, width - 48))
    panel.empty:SetWordWrap(true)
    panel.empty:SetText(options.emptyText)
    panel.empty:SetShown(#entries == 0)
    Core.AccountView:UpdateColumnPager(parent, ID, options.pageKey,
        #displayCharacters > 0 and pageInfo or nil, panel.header, L("CHARACTERS"))
end
