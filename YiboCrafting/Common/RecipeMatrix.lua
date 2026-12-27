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

function Matrix:GetRecipeCharacterWidths(context, characters, detailWidth)
    local statusWidth = detailWidth or 0
    for _, key in pairs(stateKeys) do
        statusWidth = math.max(statusWidth, Theme:MeasureText(Theme.Font.assist, L(key)) + Theme.Table.cellInset * 2)
    end
    local widths, total = {}, 0
    for _, character in ipairs(characters) do
        local width = math.max(statusWidth, Theme:GetCharacterMatrixColumnWidth(context, { character }, { compact = true }))
        widths[character.id] = width
        total = total + width
    end
    return widths, total
end

function Matrix:AccountState(entry, characters, getState)
    local unlearned, pending = false, false
    for _, character in ipairs(characters) do
        local status = getState(entry, character.id)
        if status == "learned" then return "account-learned" end
        if status == "unlearned" then unlearned = true
        elseif status ~= "not-applicable" then pending = true end
    end
    return unlearned and not pending and "account-unlearned" or "account-unknown"
end

function Matrix:StatusOptions(allValue)
    return {
        { value = allValue, label = L("ALL_STATES") },
        { value = "account-learned", label = L("ACCOUNT_LEARNED") },
        { value = "account-unlearned", label = L("ACCOUNT_UNLEARNED") },
        { value = "account-unknown", label = L("ACCOUNT_UNKNOWN") },
        { value = "learned", label = L("HAS_LEARNED") },
        { value = "unlearned", label = L("HAS_UNLEARNED") },
        { value = "unknown", label = L("HAS_UNKNOWN") },
    }
end

local sourceKinds = {
    { id = "trainer", label = "SOURCE_TRAINER" },
    { id = "vendor", label = "SOURCE_VENDOR" },
    { id = "quest", label = "SOURCE_QUEST" },
}

function Matrix:CreateSourceFilters(parent, changed)
    local row = CreateFrame("Frame", nil, parent)
    local kinds = { { label = L("ALL_SOURCE_TYPES") } }
    for _, kind in ipairs(sourceKinds) do kinds[#kinds + 1] = { value = kind.id, label = L(kind.label) } end
    row.kind = Theme:CreateDropdown(row, nil, kinds)
    row.evidence = Theme:CreateDropdown(row, nil, {
        { label = L("ALL_SOURCE_EVIDENCE") },
        { value = "verified", label = L("SOURCE_VERIFIED") },
        { value = "review", label = L("SOURCE_REVIEW") },
    })
    local gap = Theme.Space.xs / 2
    row.kind:SetPoint("LEFT")
    row.kind:SetPoint("RIGHT", row, "CENTER", -gap, 0)
    row.evidence:SetPoint("LEFT", row, "CENTER", gap, 0)
    row.evidence:SetPoint("RIGHT")
    for _, control in ipairs({ row.kind, row.evidence }) do
        control:SetValue(nil)
        control:SetOnValueChanged(changed)
    end
    row:HookScript("OnHide", function()
        row.kind.menu:Hide()
        row.evidence.menu:Hide()
    end)
    return row
end

local function MatchesSource(entry, state)
    for _, kind in ipairs(sourceKinds) do
        if not state.sourceKind or kind.id == state.sourceKind then
            local verified, review = state.getSourceEvidence(entry, kind.id)
            if (state.sourceEvidence ~= "review" and verified) or (state.sourceEvidence ~= "verified" and review) then
                return true
            end
        end
    end
    return false
end

function Matrix:Filter(entries, characters, state, getState, matchesCategory, matchesExtra)
    local result = {}
    local input = (state.search or ""):match("^%s*(.-)%s*$")
    local query = input:lower()
    local linkQuery = query:find("|hitem:", 1, true) or query:match("^item:")
    local items = linkQuery and Core.ItemResolver:Parse(input)
    local itemID = items and items[1].itemID
    local function MatchesSearch(entry)
        if linkQuery then return itemID and matchesExtra and matchesExtra(entry, query, itemID) end
        return query == "" or entry.name:lower():find(query, 1, true)
            or tostring(entry.id):find(query, 1, true) or (matchesExtra and matchesExtra(entry, query))
    end
    local accountFilter = state.status and state.status:match("^account%-")
    local sourceFilter = state.sourceKind or state.sourceEvidence
    for _, entry in ipairs(entries) do
        if (not state.profession or entry.professionID == state.profession)
            and (not state.allowedProfessions or state.allowedProfessions[entry.professionID])
            and (not state.category or matchesCategory(entry, state.category))
            and (not sourceFilter or MatchesSource(entry, state)) and MatchesSearch(entry) then
            local matches = not state.status
            if accountFilter then
                matches = self:AccountState(entry, state.accountCharacters or characters, state.accountState or getState) == state.status
            elseif state.status then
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

function Matrix:CharacterName(character)
    return Core.Characters:FormatName(character, { nameMode = "short", realmMode = "omit" })
end

local function ManufacturerLines(entry, options)
    local lines = { { kind = "section", text = L("MANUFACTURERS") } }
    local context, names, manufacturers = options.context, {}, {}
    for _, character in ipairs(context.characters) do
        names[character.id] = Matrix:CharacterName(character)
    end
    for _, character in ipairs(options.crafters or context.characters) do
        if options.getState(entry, character.id) == "learned" then
            manufacturers[#manufacturers + 1] = character
            local name = names[character.id]
            local observation = options.observationText and options.observationText(entry, character.id)
            lines[#lines + 1] = observation and L("MANUFACTURER_OBSERVED", name, observation) or name
        end
    end
    if #lines == 1 then lines[2] = L("NO_CONFIRMED_MANUFACTURERS") end
    return lines, manufacturers, names
end

local function PaintDetails(panel, lines)
    local top = Theme.Space.xs
    panel.body:SetWidth(math.max(1, panel.scroll:GetWidth()))
    for index, line in ipairs(lines) do
        local label = panel.lines[index]
        if not label then
            label = Label(panel.body)
            label:SetWordWrap(true)
            panel.lines[index] = label
        end
        local kind = type(line) == "table" and line.kind
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", panel.body, "TOPLEFT", kind == "location" and Theme.Space.sm or 0, -top)
        label:SetPoint("TOPRIGHT", panel.body, "TOPRIGHT", 0, -top)
        label:SetText(kind and line.text or line)
        SetColor(label, kind == "section" and C.accent or kind == "location" and C.muted or C.text)
        label:Show()
        top = top + label:GetStringHeight() + (kind and Theme.Space.xxs or Theme.Space.xs)
    end
    for index = #lines + 1, #panel.lines do panel.lines[index]:Hide() end
    panel.body:SetHeight(top)
    panel.scroll:SetContentHeight(top)
end

local function CancelDetailRequests(panel)
    for _, request in ipairs(panel.requests) do request:Cancel() end
    panel.requests = {}
end

function Matrix:OpenDetails(parent, entry, options)
    local plan = Addon.MaterialPlan
    local host = parent.recipeDetailsHost or parent
    local list = parent.recipeListSurface
    local panel = parent.recipeDetails
    if not panel then
        panel = Panel(host)
        parent.recipeDetails = panel
        panel:SetAllPoints(host)
        if not list then panel:SetFrameStrata("DIALOG") end
        panel:SetBackdropColor(unpack(C.bg))
        panel:EnableMouse(true)
        local inset, gap = Theme.Space.sm, Theme.Space.xs
        local backLabel = L("BACK_TO_RECIPES")
        local back = Theme:CreateButton(panel, Theme:GetIconTextColumnWidth(0, Theme.Font.body, backLabel, 1), backLabel, "secondary")
        panel.back = back
        back:SetPoint("TOPLEFT", inset, -inset)
        back:SetScript("OnClick", function() panel:Hide() end)
        panel.title = Label(panel, Theme.Font.section)
        panel.title:SetPoint("TOPLEFT", back, "TOPRIGHT", gap, 0)
        panel.title:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -inset, -inset)
        panel.title:SetHeight(Theme.Size.standard)
        panel.title:SetWordWrap(true)
        panel.scroll = Theme:CreateScrollFrame(panel)
        plan:CreateControls(panel, back)
        panel.body = CreateFrame("Frame", nil, panel.scroll)
        panel.scroll:SetScrollChild(panel.body)
        panel.lines, panel.requests = {}, {}
        panel.scroll:HookScript("OnSizeChanged", function()
            if panel.detailLines then PaintDetails(panel, panel.detailLines) end
        end)
        panel:SetScript("OnHide", function()
            CancelDetailRequests(panel)
            plan:Close(panel)
            if Addon.RecipeActions and Addon.RecipeActions.detail == panel then Addon.RecipeActions.detail = nil end
            panel.renderDetails = nil
            panel.entry, panel.detailLines = nil, nil
            if list then
                list:Show()
                if parent.RestoreRecipeList and host:IsVisible() then parent:RestoreRecipeList() end
            end
        end)
        host:HookScript("OnHide", function() panel:Hide() end)
    end
    local previous = panel.entry
    local sameRecipe = previous and previous.id == entry.id and previous.professionID == entry.professionID
    CancelDetailRequests(panel)
    panel.entry = entry
    panel.title:SetText(entry.name)
    local makers, manufacturers, names = ManufacturerLines(entry, options)
    options.manufacturers, options.names = manufacturers, names
    plan:Configure(panel, panel.back, options, sameRecipe)
    if list then list:Hide() end
    panel:Show()
    if not sameRecipe then
        GameTooltip:Hide()
        panel.scroll:SetVerticalScroll(0)
    end
    local function Render(unresolved)
        if Addon.RecipeActions then Addon.RecipeActions:RefreshDetail(panel) end
        local lines = { unpack(makers) }
        options.appendDetails(lines, unresolved, function()
            plan:AppendLines(panel, lines, options.materials, options.itemName, unresolved)
        end)
        panel.detailLines = lines
        PaintDetails(panel, lines)
    end
    panel.renderDetails = Render
    local unresolved = {}
    Render(unresolved)
    for id in pairs(unresolved) do
        panel.requests[#panel.requests + 1] = Core.ItemResolver:Request(id, function(info)
            if info and info.name and panel.entry == entry then Render() end
        end)
    end
end

function Matrix:RefreshDetails(parent, entries, open)
    local panel = parent.recipeDetails
    local selected = panel and panel.entry
    if not selected then return end
    for _, entry in ipairs(entries) do
        if entry.id == selected.id and entry.professionID == selected.professionID then
            open(entry)
            return
        end
    end
    panel:Hide()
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
    local widths, totalWidth = self:GetRecipeCharacterWidths(context, characters, options.detailWidth)
    local headerHeight = 42
    local fixedHeight = options.fixedHeight + headerHeight
    local width = math.max(1, Core.AccountView:GetScrollSurfaceWidth(context, parent, bodyHeight, fixedHeight) - horizontalInsets - 2 * px)
    local recipeWidth = self:GetRecipeWidth()
    local currentID = Core.Characters:GetCurrentID()
    local function GetWidth(character) return widths[character.id] end
    if #entries > 0 and showStates and #characters > 1 and options.inlinePager
        and recipeWidth + totalWidth > width + 0.0001 then
        headerHeight = 72
        fixedHeight = options.fixedHeight + headerHeight
        width = math.max(1, Core.AccountView:GetScrollSurfaceWidth(context, parent, bodyHeight, fixedHeight) - horizontalInsets - 2 * px)
    end
    local shown, pageInfo = Core.AccountView:GetColumnPageByWidth(ID, options.pageKey, characters, width, recipeWidth, GetWidth, currentID)
    local displayCharacters = #entries > 0 and showStates and shown or {}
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
    local currentX, currentHeader
    local columnWidths, columnOffsets, x = {}, {}, recipeWidth
    for index, character in ipairs(displayCharacters) do
        local header = panel.header.cells[index] or Theme:CreateMatrixHeader(panel.header)
        panel.header.cells[index] = header
        local characterWidth = widths[character.id]
        columnWidths[index], columnOffsets[index] = characterWidth, x
        header:ClearAllPoints(); header:SetPoint("BOTTOMLEFT", panel.header, "BOTTOMLEFT", x, 0)
        header:SetWidth(characterWidth)
        Theme:SetCharacterHeader(header, character, context, { nameMode = "short" })
        if character.id == currentID then currentX, currentHeader = x, header end
        x = x + characterWidth
    end
    for index = #displayCharacters + 1, #panel.header.cells do panel.header.cells[index]:Hide() end
    if not panel.gutterBound then panel.scroll:BindScrollbarGutter(panel.header); panel.gutterBound = true end
    panel.currentOutline = panel.currentOutline or Theme:CreateCurrentCharacterOutline(panel)
    -- The header strip is taller than the character cells (pager row), so the
    -- outline starts at the current character's own header cell.
    Theme:UpdateCurrentCharacterColumnOutline(panel.currentOutline, currentHeader, panel.scroll,
        0, currentHeader and currentHeader:GetWidth(), currentX ~= nil, currentX)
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
            cell:ClearAllPoints(); cell:SetPoint("LEFT", row, "LEFT", columnOffsets[cellIndex], 0)
            cell:SetSize(columnWidths[cellIndex], rowHeight)
            local state = options.getState(entry, character.id)
            local text = options.showLearning and L(stateKeys[state]) or ""
            local detail = options.getDetail and options.getDetail(entry, character.id)
            if detail then
                if text == "" then text = detail
                elseif options.detailFirst then text = detail .. "\n" .. text
                else text = text .. "\n" .. detail end
            end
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
