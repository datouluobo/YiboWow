local Addon, Core = _G.YiboCurrency, _G.YiboCore
if not (Core and Core.UITheme and Core.UITheme.Table) then return end
local Theme = Core.UITheme
local PAGE_ID = "currency"
local ROW_HEIGHT = Theme.Table.rowHeight
local MISTS_LABEL_CHARACTERS = Addon.IsMistsClient and Addon:IsMistsClient() and 4

local function Text(parent, justify) return Theme:CreateText(parent, Theme.Font.body, Theme.Colors.text, justify or "LEFT") end
-- Core already applied this page's GetEligibleCharacters rule in BuildContext.
local function Eligible(characters) return characters or {} end
local function DisplayName(character)
    return Core.Characters:FormatName(character, { nameMode = "short", realmMode = "full" }) or Addon:T("UI.UNKNOWN_CHARACTER")
end
local function EntryTitle(entry, preview)
    return preview and entry.preservePreviewLabel and entry.shortTitle or entry.title
end
local function IconText(entry, size, preview)
    size = size or 16
    return "|T" .. tostring(Addon:GetIcon(entry)) .. ":" .. size .. ":" .. size .. ":0:0|t " .. EntryTitle(entry, preview)
end
local function EntryColumnWidth(entry, iconSize, fontSize, preview)
    -- This matrix subtracts its own cell padding from the column width.
    local width = Theme:GetIconTextColumnWidth(iconSize, fontSize, EntryTitle(entry, preview), MISTS_LABEL_CHARACTERS)
    return math.max(52, width - Theme.Table.cellPadding + Theme.Space.sm)
end
local function CharacterColor(character)
    local color = RAID_CLASS_COLORS and character and RAID_CLASS_COLORS[character.class or ""]
    return color and { color.r, color.g, color.b } or Theme.Colors.text
end
local function CharacterColumnWidths(characters, context, entries, projection)
    local widths, total, widest = {}, 0, 0
    for _, character in ipairs(characters) do
        local width = Theme:GetCharacterMatrixColumnWidth(context, { character }, { compact = true })
        for _, entry in ipairs(entries) do
            local value, state = Addon:ProjectionValue(projection, character, entry)
            local text = Addon:FormatLimitCell(value, state, entry, Addon.FormatCell)
            width = math.max(width, Theme:MeasureText(Theme.Font.body, text) + Theme.Space.sm)
        end
        widths[character.id] = width
        total = total + width
        widest = math.max(widest, width)
    end
    return widths, total, widest
end
local function MainFixedWidths(entries, characters, projection, preview)
    local currencyWidth = Theme:MeasureText(Theme.Font.body, Addon:T("CURRENCY.CURRENCY_219994")) + Theme.Space.sm
    for _, entry in ipairs(entries or {}) do currencyWidth = math.max(currencyWidth, EntryColumnWidth(entry, 16, Theme.Font.body, preview)) end
    local totalWidth = Theme:MeasureText(Theme.Font.body, Addon:T("CURRENCY.TOTAL_3AF1AC")) + Theme.Space.sm
    for _, entry in ipairs(entries or {}) do
        local total = Addon:ProjectionTotal(projection, characters or {}, entry)
        local text = Addon:FormatProjectionTotal(total, entry)
        totalWidth = math.max(totalWidth, Theme:MeasureText(Theme.Font.body, text) + Theme.Space.sm)
    end
    return currencyWidth, totalWidth
end
local function StateColor(kind)
    if kind == "unknown" or kind == "na" or kind == "bank" then return Theme.Colors.muted end
    return Theme.Colors.text
end
local function ValueColor(value, state, entry)
    local kind = Addon:ValueState(value, state)
    if kind == "known" then
        local limitState = Addon.GetLimitState and Addon:GetLimitState(value, entry)
        if limitState == "capped" then return Theme.Colors.limitReached or { 1.00, 0.42, 0.36 } end
        if limitState == "near-cap" then return Theme.Colors.warning or { 0.96, 0.70, 0.25 } end
    end
    return StateColor(kind)
end
function Addon:CreateCurrencyPage(parent)
    parent.currencyToolbar = CreateFrame("Frame", nil, parent); parent.currencyToolbar.buttons = {}
    parent.currencyHeader = CreateFrame("Frame", nil, parent); parent.currencyHeader:SetClipsChildren(true)
    parent.currencyScroll = Theme:CreateScrollFrame(parent); parent.currencyScroll:BindScrollbarGutter(parent.currencyHeader)
    parent.currencyBody = CreateFrame("Frame", nil, parent.currencyScroll); parent.currencyScroll:SetScrollChild(parent.currencyBody)
    parent.currencyRows, parent.currencyHeaders = {}, {}
end

local function SetCell(cell, text, color, justify)
    cell:SetJustifyH(justify or "CENTER"); cell:SetWordWrap(false); cell:SetText(text); cell:SetTextColor(color[1], color[2], color[3])
end
local function AddEntryTooltip(row, character)
    local entry, characters = row.entry, row.tooltipCharacters or {}
    character = type(character) == "table" and character or row.tooltipCharacter
    if not entry then return end
    if Addon.ShowCurrencyDetail and Addon:ShowCurrencyDetail(row, character, entry) then return end
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR"); GameTooltip:ClearLines()
    GameTooltip:AddLine(entry.title, Theme.Colors.accent[1], Theme.Colors.accent[2], Theme.Colors.accent[3])
    local total = Addon:ProjectionTotal(row.projection, characters, entry)
    if entry.totalAllowed ~= false then
        GameTooltip:AddDoubleLine(Addon:T("CURRENCY.SCOPE_TOTAL_08CD4A"), Addon:FormatCompact({ quantity = total.quantity }, entry))
        if total.bankPending then GameTooltip:AddLine(Addon:T("CURRENCY.INCOMPLETE_PERSONAL_INVENTORY_87D2C2")) end
        if total.missing > 0 then GameTooltip:AddLine(Addon:T("CURRENCY.MISSING_DATA_DBC7DE")) end
    end
    if character then
        local value, state = Addon:ProjectionValue(row.projection, character, entry)
        local text, kind = Addon:FormatLimitCell(value, state, entry, Addon.FormatCell)
        if kind == "known" or (kind == "bank" and Addon.StateDescription) then
            text = Addon:FormatExact(value, entry)
        end
        GameTooltip:AddDoubleLine(DisplayName(character), text)
        if entry.source == "money" then Addon.GoldChanges:Tooltip(character.id, value, state) end
        local weekly = Addon.FormatWeeklyProgress and Addon:FormatWeeklyProgress(value, entry)
        if weekly then GameTooltip:AddLine(weekly, Theme.Colors.muted[1], Theme.Colors.muted[2], Theme.Colors.muted[3]) end
        if state ~= "known" and Addon.StateDescription then
            local detail = Addon:StateDescription(value, state)
            if detail then GameTooltip:AddLine(detail, Theme.Colors.muted[1], Theme.Colors.muted[2], Theme.Colors.muted[3]) end
        end
    end
    GameTooltip:Show()
end

-- Item operations hint under a bound cell.  business-item-actions:5 supplies
-- the gesture line ("中键：项目操作") and "已固定：…"; older Core keeps the
-- Action Center hint.
function Addon:AddItemActionHint(control)
    local actions = Core.BusinessItemActions
    if self.DisplayReadings and self.DisplayReadings.ref and type(actions.TooltipLines) == "function" then
        for _, line in ipairs(actions:TooltipLines({}, control)) do
            if line.kind == "text" and line.text then GameTooltip:AddLine(line.text, Theme.Colors.muted[1], Theme.Colors.muted[2], Theme.Colors.muted[3]) end
        end
    else
        GameTooltip:AddLine(Addon:T("UI.GOAL_HINT", actions:GestureLabel()))
    end
    GameTooltip:Show()
end

local function ConfigureToolbar(parent, characters, entries)
    local toolbar = parent.currencyToolbar; toolbar:SetShown(true)
    local label = toolbar.label or Text(toolbar, "LEFT"); toolbar.label = label; label:ClearAllPoints(); label:SetPoint("LEFT", 0, 0)
    label:SetText(Addon:T("UI.DISPLAY_SUMMARY", #entries, #Addon:GetCatalog(), Addon:GetMonitoredCount(), #characters)); label:SetTextColor(Theme.Colors.muted[1], Theme.Colors.muted[2], Theme.Colors.muted[3]); label:Show()
    -- The page summary belongs to this toolbar, but all paging chrome belongs
    -- to Core at the matrix header. Hide any legacy controls retained by an
    -- already-created frame pool.
    for _, control in pairs(toolbar.buttons or {}) do control:Hide() end
end

local function HideEmptyHover(parent)
    if parent.currencyEmpty then parent.currencyEmpty:Hide() end
end

local function PinHeaderToDivider(header, inset)
    -- Single-line matrix headings use the full header box so the shared
    -- vertical-middle justification can place them at the visual center.
    header.label:ClearAllPoints(); header.label:SetPoint("TOPLEFT", header, "TOPLEFT", inset, 0); header.label:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -inset, 0)
end

local function RenderCurrencyTable(scroll, body, frames, entries, width, rowHeight, render)
    for index, entry in ipairs(entries) do
        local row = frames[index]
        if not row then
            row = CreateFrame("Button", nil, body, "BackdropTemplate")
            row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
            row.cells = {}
            frames[index] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(index - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -(index - 1) * rowHeight)
        row:SetHeight(rowHeight)
        local color = Theme:GetDataRowColor(index)
        row:SetBackdropColor(color[1], color[2], color[3], color[4] or 1)
        render(row, entry)
        row:Show()
    end
    for index = #entries + 1, #frames do frames[index]:Hide() end
    local height = #entries * rowHeight
    body:SetSize(width, math.max(1, height))
    scroll:SetContentHeight(height)
    return height
end

local function Layout(parent, context, columns, rows, preview, projection)
    HideEmptyHover(parent)
    local inset = Theme:GetMatrixInsets(preview); local headerHeight = Theme:GetCharacterHeaderHeight(context)
    parent.currencyToolbar:ClearAllPoints()
    if preview then parent.currencyToolbar:Hide()
    else parent.currencyToolbar:SetPoint("TOPLEFT", parent, "TOPLEFT", inset.left, -inset.top); parent.currencyToolbar:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset.right, -inset.top); parent.currencyToolbar:SetHeight(Theme.Size.compact); parent.currencyToolbar:Show() end
    parent.currencyHeader:ClearAllPoints()
    if preview then parent.currencyHeader:SetPoint("TOPLEFT", parent, "TOPLEFT", inset.left, -inset.top); parent.currencyHeader:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset.right, -inset.top)
    else parent.currencyHeader:SetPoint("TOPLEFT", parent.currencyToolbar, "BOTTOMLEFT", 0, -Theme.Space.xs); parent.currencyHeader:SetPoint("TOPRIGHT", parent.currencyToolbar, "BOTTOMRIGHT", 0, -Theme.Space.xs) end
    parent.currencyHeader:SetHeight(headerHeight); parent.currencyHeader:Show()
    parent.currencyScroll:ClearAllPoints(); parent.currencyScroll:SetPoint("TOPLEFT", parent.currencyHeader, "BOTTOMLEFT", 0, 0); parent.currencyScroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset.right, inset.bottom)
    local x, currentX, currentWidth, current = 0, nil, nil, Core.Characters:GetCurrent()
    for index, column in ipairs(columns) do
        column.x = x; local header = parent.currencyHeaders[index] or Theme:CreateMatrixHeader(parent.currencyHeader); parent.currencyHeaders[index] = header
        header:ClearAllPoints(); header:SetPoint("TOPLEFT", parent.currencyHeader, "TOPLEFT", x, 0); header:SetSize(column.width, headerHeight)
        if column.character then local updated, state = Addon:GetProjectionCharacterMeta(column.character, projection); Theme:SetCharacterHeader(header, column.character, context, { color=CharacterColor(column.character), updatedAt=updated, state=state, recovery=Addon:T("CURRENCY.LOG_IN_TO_SYNC_CURRENCY_AND_BANK_DATA_73D2FF") })
        else Theme:SetMatrixHeader(header, column.entry and IconText(column.entry, 16, preview) or column.title, { height=headerHeight, justify=column.justify or "LEFT", color=Theme.Colors.muted, inset=1 }); PinHeaderToDivider(header, 1); header:SetScript("OnEnter", nil); header:SetScript("OnLeave", nil) end
        if current and column.character and column.character.id == current.id then currentX, currentWidth = x, column.width end
        x = x + column.width
    end
    for index = #columns + 1, #parent.currencyHeaders do parent.currencyHeaders[index]:Hide() end
    RenderCurrencyTable(parent.currencyScroll, parent.currencyBody, parent.currencyRows, rows, x, ROW_HEIGHT, function(row, entry)
        if Core.Target and Core.Target.GetID and Core.Target:GetID() == "Forever" then
            if Theme.ApplyDataColumnTints then
                Theme:ApplyDataColumnTints(row, not preview and columns or nil, ROW_HEIGHT)
            end
            if not preview and Theme.CreatePixelBorder then
                row.currencyBorder = Theme:CreatePixelBorder(row, { color = Theme.Colors.matrixLine,
                    sides = { left = true, right = true, bottom = true } })
                row.currencyBorder:SetShown(true)
            elseif row.currencyBorder then
                row.currencyBorder:SetShown(false)
            end
        end
        row.preview = preview
        row.entry, row.tooltipCharacters, row.projection = entry, entry.tooltipCharacters or {}, projection
        for ci, column in ipairs(columns) do
            local cell = row.cells[ci] or Text(row, column.justify or "CENTER"); row.cells[ci] = cell; cell:ClearAllPoints(); cell:SetPoint("LEFT", row, "LEFT", column.x + Theme.Space.xs, 0); cell:SetWidth(column.width - Theme.Space.sm)
            if column.kind == "identity" then
                SetCell(cell, entry.character and DisplayName(entry.character) or Addon:T("CURRENCY.TOTAL_3AF1AC"), entry.character and CharacterColor(entry.character) or Theme.Colors.muted, "LEFT")
            elseif column.entry then
                if entry.kind == "total" then
                    local total = Addon:ProjectionTotal(projection, row.tooltipCharacters, column.entry)
                    SetCell(cell, Addon:FormatProjectionTotal(total, column.entry), total.complete and Theme.Colors.text or Theme.Colors.muted, "CENTER")
                else
                    local value, state = Addon:ProjectionValue(projection, entry.character, column.entry)
                    SetCell(cell, Addon:FormatLimitCell(value, state, column.entry, Addon.FormatCell), ValueColor(value, state, column.entry), "CENTER")
                end
            elseif column.kind == "currency" then
                SetCell(cell, IconText(entry, 16, preview), Theme.Colors.text, "LEFT")
            elseif column.kind == "total" then local total = Addon:ProjectionTotal(projection, row.tooltipCharacters or {}, entry); local text = Addon:FormatProjectionTotal(total, entry); SetCell(cell, text, total.complete and Theme.Colors.text or Theme.Colors.muted, "CENTER")
            else local value, state = Addon:ProjectionValue(projection, column.character, entry); local text, kind = Addon:FormatLimitCell(value, state, entry, Addon.FormatCell); SetCell(cell, text, ValueColor(value, state, entry), "CENTER") end
            cell:Show()
        end
        for ci = #columns + 1, #row.cells do row.cells[ci]:Hide() end
        for _, icon in pairs(row.icons or {}) do icon:Hide() end
        row:SetScript("OnEnter", AddEntryTooltip); if entry.kind then row:SetScript("OnEnter", nil) end; row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.goalHits = row.goalHits or {}
        for _, hit in pairs(row.goalHits) do hit:Hide(); if Core.BusinessItemActions then Core.BusinessItemActions:Unbind(hit) end end
        if entry.kind then
            for ci, column in ipairs(columns) do if column.entry then
                local selectedEntry = column.entry
                local hit = row.goalHits[ci] or CreateFrame("Button", nil, row); row.goalHits[ci] = hit
                hit:ClearAllPoints(); hit:SetAllPoints(row.cells[ci]); hit:SetFrameLevel(row:GetFrameLevel() + 2)
                hit.entry, hit.tooltipCharacters, hit.projection, hit.tooltipCharacter, hit.preview = selectedEntry, row.tooltipCharacters, projection, entry.character, preview
                hit:SetScript("OnEnter", AddEntryTooltip); hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
                hit:RegisterForClicks("RightButtonUp")
                hit:SetScript("OnClick", nil); hit:Show()
            end end
        end
        if not entry.kind then
            local readings = Addon.DisplayReadings and Addon.DisplayReadings.ref and not preview and Addon.DisplayReadings or nil
            for ci, column in ipairs(columns) do if column.character or column.kind == "currency" or (readings and column.kind == "total") then
                local hit = row.goalHits[ci] or CreateFrame("Button", nil, row); row.goalHits[ci] = hit
                hit:ClearAllPoints(); hit:SetAllPoints(row.cells[ci]); hit:SetFrameLevel(row:GetFrameLevel() + 2)
                local target = column.character
                hit.entry, hit.tooltipCharacters, hit.projection, hit.tooltipCharacter = nil, nil, nil, nil
                hit:RegisterForClicks("RightButtonUp"); hit:SetScript("OnClick", nil)
                local goals = Addon.GoalTargets and Addon.GoalTargets.ref and not preview and column.kind ~= "total" and (entry.source == "currency" or entry.source == "money")
                -- Character cells pin that character; the total cell pins the
                -- account total. The currency name cell has no single reading.
                local scopeID = column.kind == "total" and Addon.DisplayReadings.ACCOUNT_KEY or target and target.id
                local pinRef = readings and scopeID and readings:PinRef(entry, scopeID)
                local bound = (goals or pinRef) and Addon.GoalTargets:Bind(hit, entry.id, target and target.id, {
                    noIntent = not goals, label = entry.title,
                    pin = pinRef and function() return readings:PinRef(entry, scopeID) end })
                hit:SetScript("OnEnter", function()
                    AddEntryTooltip(row, target)
                    if bound then Addon:AddItemActionHint(hit) end
                end)
                hit:SetScript("OnLeave", function() GameTooltip:Hide() end); hit:Show()
            end end
        end
        Theme:UpdateCurrentCharacterRowOutline(row, entry.character and current and current.id == entry.character.id)
    end)
    parent.currencyScroll:RefreshScrollbar()
    Theme:UpdateCurrentCharacterColumnOutline(parent, parent.currencyHeader, parent.currencyScroll, currentX, currentWidth, currentX ~= nil)
end

local function TransposedColumns(characters, entries, projection, context)
    local columns = { { kind = "identity", title = Addon:T("CURRENCY.CHARACTERS_6B2669"),
        width = Theme:GetCharacterRowHeaderWidth(false, context, characters), justify = "LEFT" } }
    for _, entry in ipairs(entries) do
        local width = EntryColumnWidth(entry, 16, Theme.Font.body, true)
        local total = Addon:ProjectionTotal(projection, characters, entry)
        width = math.max(width, Theme:MeasureText(Theme.Font.body, Addon:FormatProjectionTotal(total, entry)) + Theme.Space.sm)
        for _, character in ipairs(characters) do
            local value, state = Addon:ProjectionValue(projection, character, entry)
            width = math.max(width, Theme:MeasureText(Theme.Font.body, Addon:FormatLimitCell(value, state, entry, Addon.FormatCell)) + Theme.Space.sm)
        end
        columns[#columns + 1] = { entry = entry, width = width, justify = "CENTER" }
    end
    return columns
end

-- Action-center focus: the character page of the column pager that holds
-- characterID (the pager's own page state is moved, so the arrows agree).
local function FocusColumnPage(characterID, shown, pageInfo, recompute)
    local function Has(list) for _, character in ipairs(list) do if character.id == characterID then return true end end end
    if not characterID or Has(shown) or not pageInfo or (pageInfo.pages or 1) <= 1 then return shown, pageInfo end
    local pages = Core.AccountView:GetSettings().columnPages
    pages[PAGE_ID] = pages[PAGE_ID] or {}
    local original = pages[PAGE_ID].matrix
    for page = 1, pageInfo.pages do
        pages[PAGE_ID].matrix = page
        local visible, info = recompute()
        if Has(visible) then return visible, info end
    end
    pages[PAGE_ID].matrix = original
    return recompute()
end

-- Scrolls the focused currency row into view and marks it until the next render.
local function FocusRow(parent, entries, entryID)
    for index, entry in ipairs(entries) do
        if entry.id == entryID then
            local scroll, row = parent.currencyScroll, parent.currencyRows[index]
            local range = math.max(0, (scroll.contentHeight or #entries * ROW_HEIGHT) - (scroll:GetHeight() or 0))
            scroll:SetVerticalScroll(math.min(range, (index - 1) * ROW_HEIGHT))
            if row then
                local color = Theme.Colors.selected
                row:SetBackdropColor(color[1], color[2], color[3], color[4] or 1)
            end
            parent.focusedEntryID = entryID
            return true
        end
    end
    return false
end

function Addon:RefreshCurrencyPage(parent, context)
    local preview = context.preview == true
    local focus = not preview and self.pendingFocus or nil
    if focus then self.pendingFocus = nil end
    local characters = Eligible(context.characters)
    local entries = self:GetDisplayCatalog(preview, context)
    local projection = self:GetCurrencyProjection(context, characters, entries)
    if #entries == 0 then
        self:LayoutEmptyHover(parent, Addon:T("CURRENCY.NO_CURRENCIES_SELECTED_A32524"), Addon:T("CURRENCY.CHOOSE_MAIN_VIEW_OR_HOVER_CURRENCIES_IN_CORE_SETTINGS_D_E1E09E"))
        return
    end
    local inset = Theme:GetMatrixInsets(preview)
    local available = math.max(1, (tonumber(context.surfaceAvailableWidth) or parent:GetWidth() or 1) - inset.left - inset.right)
    local transposed = preview and context.viewMode == "character-rows"
    local rowCount = transposed and (#characters + 1) or #entries
    local fixedHeight = inset.top + inset.bottom + Theme:GetCharacterHeaderHeight(context)
        + (preview and 0 or Theme.Size.compact + Theme.Space.xs)
    available = math.max(1, Core.AccountView:GetScrollSurfaceWidth(context, parent, rowCount * ROW_HEIGHT, fixedHeight) - inset.left - inset.right)
    local columns, shown, pageInfo
    if transposed then
        columns = TransposedColumns(characters, entries, projection, context)
        local fieldColumns = {}; for i = 2, #columns do fieldColumns[#fieldColumns + 1] = columns[i] end
        local visible; visible, pageInfo = Core.AccountView:GetColumnPageByWidth(PAGE_ID, "hover-transpose", fieldColumns, available, columns[1].width, function(column) return column.width end)
        local identity = columns[1]; columns = { identity }; for _, column in ipairs(visible) do columns[#columns + 1] = column end
        local rows = { { kind = "total", tooltipCharacters = characters } }
        for _, character in ipairs(characters) do rows[#rows + 1] = { kind = "character", character = character, tooltipCharacters = characters } end
        Layout(parent, context, columns, rows, true, projection)
        Core.AccountView:UpdateColumnPager(parent, PAGE_ID, "hover-transpose", pageInfo, parent.currencyHeader, Addon:T("CURRENCY.CURRENCY_219994"))
        return
    end
    local currencyWidth, totalWidth = MainFixedWidths(entries, characters, projection, preview)
    local widths = CharacterColumnWidths(characters, context, entries, projection)
    if not preview then
        totalWidth = math.min(totalWidth, math.floor(available * 0.23))
        local maximum = math.max(1, available - currencyWidth - totalWidth)
        for id, width in pairs(widths) do widths[id] = math.min(width, maximum) end
    end
    shown, pageInfo = Core.AccountView:GetColumnPageByWidth(PAGE_ID, "matrix", characters, available,
        currencyWidth + totalWidth, function(character) return widths[character.id] end, Core.Characters:GetCurrentID())
    if not preview then ConfigureToolbar(parent, characters, entries) end
    if focus then
        shown, pageInfo = FocusColumnPage(focus.characterID, shown, pageInfo, function()
            return Core.AccountView:GetColumnPageByWidth(PAGE_ID, "matrix", characters, available,
                currencyWidth + totalWidth, function(character) return widths[character.id] end, Core.Characters:GetCurrentID())
        end)
    end
    columns = { { kind="currency", title=Addon:T("CURRENCY.CURRENCY_219994"), width=currencyWidth, justify="LEFT" }, { kind="total", title=Addon:T("CURRENCY.TOTAL_3AF1AC"), width=totalWidth, justify="CENTER" } }
    for _, character in ipairs(shown) do
        columns[#columns + 1] = { kind="character", character=character, width=widths[character.id], justify="CENTER" }
    end
    for _, entry in ipairs(entries) do entry.tooltipCharacters = characters end
    Layout(parent, context, columns, entries, preview, projection)
    Core.AccountView:UpdateColumnPager(parent, PAGE_ID, "matrix", pageInfo, parent.currencyHeader, Addon:T("CURRENCY.CHARACTERS_6B2669"))
    if focus then FocusRow(parent, entries, focus.entryID) end
end

-- Opens the main page on one currency row and one character column (action
-- center "openSource").  The focus is applied once by the next main-page
-- render; a hidden currency row still opens the page.  Returns false when
-- the page cannot open now (combat).
function Addon:FocusCurrencyPage(entryID, characterID)
    self.pendingFocus = { entryID = entryID, characterID = characterID }
    if Core.AccountView:Toggle(PAGE_ID) == false then self.pendingFocus = nil; return false end
    return true
end

function Addon:LayoutEmptyHover(parent, title, hint)
    local inset = Theme:GetMatrixInsets(true)
    parent.currencyToolbar:Hide(); parent.currencyHeader:Hide()
    parent.currencyScroll:ClearAllPoints(); parent.currencyScroll:SetPoint("TOPLEFT", parent, "TOPLEFT", inset.left, -inset.top); parent.currencyScroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset.right, inset.bottom)
    -- Do not reuse a matrix row for the empty state.  A row may already be a
    -- clickable table Button with cells and scripts, which makes state changes
    -- between the full matrix and the compact preview fragile.
    local empty = parent.currencyEmpty or CreateFrame("Frame", nil, parent.currencyBody); parent.currencyEmpty = empty
    empty:ClearAllPoints(); empty:SetPoint("TOPLEFT", parent.currencyBody, "TOPLEFT", 0, 0); empty:SetSize(420, 68)
    empty.title = empty.title or Text(empty, "LEFT"); empty.title:ClearAllPoints(); empty.title:SetPoint("TOPLEFT", empty, "TOPLEFT", 0, -8); empty.title:SetText(title); empty.title:SetTextColor(Theme.Colors.accent[1], Theme.Colors.accent[2], Theme.Colors.accent[3]); empty.title:Show()
    empty.hint = empty.hint or Theme:CreateText(empty, Theme.Font.assist, Theme.Colors.muted, "LEFT"); empty.hint:ClearAllPoints(); empty.hint:SetPoint("TOPLEFT", empty.title, "BOTTOMLEFT", 0, -8); empty.hint:SetWidth(400); empty.hint:SetWordWrap(true); empty.hint:SetText(hint); empty.hint:Show(); empty:Show()
    for index = 1, #parent.currencyRows do parent.currencyRows[index]:Hide() end
    for index = 1, #parent.currencyHeaders do parent.currencyHeaders[index]:Hide() end
    parent.currencyBody:SetSize(420, 68); parent.currencyScroll:SetContentHeight(68); parent.currencyScroll:RefreshScrollbar(); Theme:HideCurrentCharacterOutline(parent)
end

function Addon:GetCurrencySurfaceMetrics(context)
    local preview = context.preview == true
    local inset = Theme:GetMatrixInsets(preview)
    local characters, entries = Eligible(context.characters), self:GetDisplayCatalog(preview, context)
    local projection = self:GetCurrencyProjection(context, characters, entries)
    if #entries == 0 then
        return { minContentWidth = 420 + inset.left + inset.right, naturalContentWidth = 420 + inset.left + inset.right,
            minContentHeight = 68 + inset.top + inset.bottom, naturalContentHeight = 68 + inset.top + inset.bottom,
            horizontalOverflow = "none", verticalOverflow = "none" }
    end
    if preview and context.viewMode == "character-rows" then
        local columns = TransposedColumns(characters, entries, projection, context)
        local width = inset.left + inset.right
        local currencyWidth = columns[2] and columns[2].width or 0
        for index, column in ipairs(columns) do
            width = width + column.width
            if index > 1 then currencyWidth = math.max(currencyWidth, column.width) end
        end
        local fixedHeight = inset.top + Theme:GetCharacterHeaderHeight(context) + inset.bottom
        return { minContentWidth = columns[1].width + currencyWidth + inset.left + inset.right,
            naturalContentWidth = width, scrollContentHeight = (#characters + 1) * ROW_HEIGHT, scrollFixedHeight = fixedHeight, minContentHeight = fixedHeight + ROW_HEIGHT,
            naturalContentHeight = fixedHeight + (#characters + 1) * ROW_HEIGHT, horizontalOverflow = "paginate", verticalOverflow = "content" }
    end
    local currencyWidth, totalWidth = MainFixedWidths(entries, characters, projection, preview)
    local _, characterWidth, widest = CharacterColumnWidths(characters, context, entries, projection)
    local fixedHeight = inset.top + Theme:GetCharacterHeaderHeight(context) + inset.bottom
        + (preview and 0 or Theme.Size.compact + Theme.Space.xs)
    local minWidth = currencyWidth + totalWidth + widest + inset.left + inset.right
    if not preview then minWidth = math.max(420, minWidth) end
    return { minContentWidth = minWidth,
        naturalContentWidth = currencyWidth + totalWidth + characterWidth + inset.left + inset.right,
        scrollContentHeight = #entries * ROW_HEIGHT, scrollFixedHeight = fixedHeight,
        minContentHeight = fixedHeight + ROW_HEIGHT, naturalContentHeight = fixedHeight + math.min(#entries, 20) * ROW_HEIGHT,
        fixedLeftWidth = currencyWidth + totalWidth, fixedTopHeight = Theme:GetCharacterHeaderHeight(context),
        horizontalOverflow = "paginate", verticalOverflow = "content" }
end
