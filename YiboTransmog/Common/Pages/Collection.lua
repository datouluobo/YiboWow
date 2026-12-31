local _, Addon = ...

-- 收藏: which appearances of a category are collected. Left: category tree
-- (all, armor slots, weapons) with owned counts. Right: toolbar filters and
-- the owned-appearance list (item name in quality color, sources behind the
-- appearance, source type, first acquisition), paged. Names load on demand
-- for visible rows only; the name search covers names already loaded and
-- requests the rest of the filtered set (bounded per refresh).
local Pages = Addon.Pages
local Collection = { titleKey = "TAB.COLLECTION" }
Pages:RegisterTab("collection", Collection)

Collection.PAGE_SIZE = 40
Collection.SEARCH_REQUEST_LIMIT = 200
local ROW = 26
local TREE_WIDTH = 188

local function T(key, ...) return Addon:T(key, ...) end

local function Lower(text) return string.lower(text or "") end

function Collection.Create(view)
    local theme = Pages:Theme()
    local frame = view.frame
    view.state = { categoryID = nil, group = nil, sourceType = nil, quality = nil, armorColumn = nil,
        usable = nil, query = "", page = 1 }
    view.tree = CreateFrame("Frame", nil, frame)
    view.treePool = Pages:NewPool(function()
        local button = theme:CreateButton(view.tree, TREE_WIDTH, "", "character")
        button:SetHeight(ROW)
        button.count = theme:CreateText(button, theme.Font.assist, theme.Colors.muted, "RIGHT")
        button.count:SetPoint("RIGHT", -theme.Space.xs, 0)
        button.count:SetSize(56, ROW)
        button.label:ClearAllPoints()
        button.label:SetPoint("LEFT", theme.Space.sm, 0)
        button.label:SetPoint("RIGHT", button.count, "LEFT", -4, 0)
        return button
    end)
    view.headerPool = Pages:NewPool(function()
        return theme:CreateText(view.tree, theme.Font.assist, theme.Colors.muted)
    end)
    local function Changed()
        view.state.page = 1
        Pages:Notify()
    end
    view.search = theme:CreateInput(frame, { width = 200, height = theme.Size.standard, maxLetters = 60, clearable = true,
        placeholder = T("COLLECTION.SEARCH"), OnChanged = function(text)
            view.state.query = Lower(text)
            Changed()
        end })
    view.source = Pages:CreateDropdown(frame, 140, function(value) view.state.sourceType = value ~= "all" and value or nil; Changed() end)
    view.quality = Pages:CreateDropdown(frame, 120, function(value) view.state.quality = value ~= "all" and value or nil; Changed() end)
    view.armor = Pages:CreateDropdown(frame, 120, function(value) view.state.armorColumn = value ~= "all" and value or nil; Changed() end)
    view.usable = Pages:CreateDropdown(frame, 150, function(value) view.state.usable = value ~= "all" and value or nil; Changed() end)
    view.summary = theme:CreateText(frame, theme.Font.assist, theme.Colors.muted)
    view.header = CreateFrame("Frame", nil, frame)
    view.columns = {}
    for _, key in ipairs({ "NAME", "SOURCES", "SOURCE_TYPE", "FIRST" }) do
        local text = theme:CreateText(view.header, theme.Font.assist, theme.Colors.muted)
        text:SetText(T("COLLECTION.COL_" .. key))
        view.columns[#view.columns + 1] = text
    end
    view.rowPool = Pages:NewPool(function()
        local row = CreateFrame("Button", nil, frame)
        row:SetHeight(ROW)
        row.background = row:CreateTexture(nil, "BACKGROUND")
        row.background:SetAllPoints()
        row.cells = {}
        for index = 1, 4 do row.cells[index] = theme:CreateText(row, theme.Font.body, theme.Colors.text) end
        if Addon.Target.id == "Forever" then
            local hover = row:CreateTexture(nil, "HIGHLIGHT")
            hover:SetAllPoints()
            hover:SetColorTexture(1, 1, 1, 0.055)
        end
        row:SetScript("OnEnter", function(control)
            if control.itemID then Addon.Collection:ShowItemTooltip(control, control.itemID) end
        end)
        row:SetScript("OnLeave", function() Addon.Collection:HideTooltip() end)
        return row
    end)
    view.empty = theme:CreateText(frame, theme.Font.body, theme.Colors.muted, "CENTER")
    view.prev = theme:CreateButton(frame, 72, T("COLLECTION.PREV"), "secondary")
    view.next = theme:CreateButton(frame, 72, T("COLLECTION.NEXT"), "secondary")
    view.pageText = theme:CreateText(frame, theme.Font.assist, theme.Colors.muted, "CENTER")
    view.prev:SetScript("OnClick", function() view.state.page = math.max(1, view.state.page - 1); Pages:Notify() end)
    view.next:SetScript("OnClick", function() view.state.page = view.state.page + 1; Pages:Notify() end)
end

-- Tree -------------------------------------------------------------------------

-- Tree model: { { header = labelKey } | { id, categoryID?, group?, label, count } }.
function Collection.BuildTree(rows, totals)
    local tree = { { id = "all", label = T("COLLECTION.ALL"), count = totals.ready and totals.total or nil } }
    for _, group in ipairs({ "armor", "weapon" }) do
        tree[#tree + 1] = { header = T("GROUP." .. string.upper(group)),
            count = totals.ready and totals[group] or nil, group = group }
        for _, row in ipairs(rows or {}) do
            if row.group == group then
                tree[#tree + 1] = { id = "c" .. row.categoryID, categoryID = row.categoryID, label = T(row.labelKey),
                    count = row.owned, unavailable = row.unavailable }
            end
        end
    end
    return tree
end

local function LayoutTree(view, tree, y)
    local theme = Pages:Theme()
    Pages:Begin(view.treePool); Pages:Begin(view.headerPool)
    local state, top = view.state, 0
    for _, item in ipairs(tree) do
        if item.header then
            local text = Pages:Acquire(view.headerPool)
            text:ClearAllPoints(); text:SetPoint("TOPLEFT", view.tree, "TOPLEFT", theme.Space.xs, -top - 4)
            text:SetSize(TREE_WIDTH - theme.Space.xs, ROW - 4)
            text:SetText(item.header .. "  " .. Pages:Count(item.count))
            top = top + ROW
        else
            local button = Pages:Acquire(view.treePool)
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", view.tree, "TOPLEFT", 0, -top)
            button:SetSize(TREE_WIDTH, ROW)
            button:SetText(item.label)
            button.count:SetText(Pages:Count(item.count))
            local selected = (item.id == "all" and not state.categoryID) or (item.categoryID and item.categoryID == state.categoryID)
            button:SetState(selected and "selected" or "default")
            local active = Addon.Target.id == "Forever" and selected
            button.label:SetTextColor(Pages.RGB(active and theme.Colors.accent or theme.Colors.text))
            if Addon.Target.id == "Forever" then
                button.count:SetTextColor(Pages.RGB(active and theme.Colors.text or theme.Colors.muted))
            end
            button.item = item
            button:SetScript("OnClick", function(control)
                state.categoryID = control.item.categoryID
                state.page = 1
                if not (state.categoryID and Addon.Catalog:IsArmorTyped(state.categoryID)) then state.armorColumn = nil end
                Pages:Notify()
            end)
            top = top + ROW
        end
    end
    Pages:Finish(view.treePool); Pages:Finish(view.headerPool)
    view.tree:ClearAllPoints(); view.tree:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
    view.tree:SetSize(TREE_WIDTH, top)
    return top
end

-- Filters -----------------------------------------------------------------------

-- Dropdown option lists. Options only cover data this target can read: the
-- 「可用于」 filter offers the logged-in character (native flag) because other
-- characters' per-appearance usability is not observable.
function Collection.BuildOptions(state)
    local sources = { { value = "all", label = T("COLLECTION.SOURCE_ALL") } }
    for _, source in ipairs(Addon.Catalog:GetSourceTypes()) do
        sources[#sources + 1] = { value = source.id, label = T(source.labelKey) }
    end
    sources[#sources + 1] = { value = 0, label = T("SOURCE.UNKNOWN") }
    local qualities = { { value = "all", label = T("COLLECTION.QUALITY_ALL") } }
    for quality = 0, 5 do qualities[#qualities + 1] = { value = quality, label = T("QUALITY." .. quality) } end
    local armor = { { value = "all", label = T("COLLECTION.ARMOR_ALL") } }
    for _, column in ipairs(Addon.Catalog:GetArmorColumns()) do
        armor[#armor + 1] = { value = column.id, label = T(column.labelKey) }
    end
    armor[#armor + 1] = { value = "other", label = T("ARMOR.OTHER") }
    local usable = { { value = "all", label = T("COLLECTION.USABLE_ALL") },
        { value = "current", label = T("COLLECTION.USABLE_CURRENT") } }
    return { source = sources, quality = qualities, armor = armor, usable = usable,
        armorShown = state.categoryID ~= nil and Addon.Catalog:IsArmorTyped(state.categoryID) }
end

-- Filtered owned list plus first-acquisition facts.
function Collection.Query(state)
    local list, reason = Addon.Index:ListOwned({ categoryID = state.categoryID, armorColumn = state.armorColumn })
    if not list then return nil, reason end
    local first = Addon.Journal:GetFirstAcquisitions()
    local result, requested, pending = {}, 0, 0
    for _, row in ipairs(list) do
        local keep = true
        if state.sourceType ~= nil then keep = (row.sourceType or 0) == state.sourceType end
        if keep and state.quality ~= nil then keep = row.quality == state.quality end
        if keep and state.usable == "current" then
            if Addon.Target.characterUsableFlag then keep = row.currentUsable == true
            else keep = row.currentCollected == true end
        end
        if keep and state.query ~= "" then
            local display = row.itemID and Addon.Collection:GetItemDisplay(row.itemID)
            if display and display.loaded then
                keep = string.find(Lower(display.name), state.query, 1, true) ~= nil
            else
                if display and not display.failed then pending = pending + 1 end
                requested = requested + 1
                keep = false
                if requested > Collection.SEARCH_REQUEST_LIMIT then break end
            end
        end
        if keep then
            row.first = first[row.visualID]
            result[#result + 1] = row
        end
    end
    return result, nil, pending
end

local function PlaceDropdown(dropdown, options, value, parent, x, y)
    dropdown:SetOptions(options)
    dropdown:SetValue(value == nil and "all" or value)
    dropdown:ClearAllPoints(); dropdown:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    dropdown:Show()
    return x + dropdown:GetWidth() + Pages:Theme().Space.xs
end

local function LayoutToolbar(view, x, y, width)
    local theme = Pages:Theme()
    local options = Collection.BuildOptions(view.state)
    view.options = options
    view.search:ClearAllPoints(); view.search:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -y)
    local searchWidth = math.max(120, math.min(220, width - 140 - 120 - 150 - (options.armorShown and 120 or 0) - theme.Space.xs * 4))
    view.search:SetSize(searchWidth, theme.Size.standard)
    local cx = x + searchWidth + theme.Space.xs
    local cy = y
    local function Next(dropdown, list, value)
        if cx + dropdown:GetWidth() > x + width then cx, cy = x, cy + theme.Size.standard + theme.Space.xs end
        cx = PlaceDropdown(dropdown, list, value, view.frame, cx, cy)
    end
    Next(view.source, options.source, view.state.sourceType)
    Next(view.quality, options.quality, view.state.quality)
    if options.armorShown then Next(view.armor, options.armor, view.state.armorColumn) else view.armor:Hide() end
    Next(view.usable, options.usable, view.state.usable)
    return cy + theme.Size.standard + theme.Space.sm
end

-- Rows ---------------------------------------------------------------------------

function Collection.FirstText(row, preInstall)
    if not row.first then return T("COLLECTION.BEFORE_INSTALL") end
    return T("COLLECTION.FIRST", Pages:FormatDate(row.first.at), Pages:SourceLabel(row.first.sourceType))
end

local function ColumnWidths(width)
    local sources, sourceType, first = 72, 120, 190
    return { math.max(120, width - sources - sourceType - first), sources, sourceType, first }
end

local function LayoutRows(view, rows, x, y, width)
    local theme = Pages:Theme()
    local widths = ColumnWidths(width)
    view.header:ClearAllPoints(); view.header:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -y)
    view.header:SetSize(width, ROW)
    local cx = theme.Space.xs
    for index, text in ipairs(view.columns) do
        text:ClearAllPoints(); text:SetPoint("TOPLEFT", view.header, "TOPLEFT", cx, 0)
        text:SetSize(widths[index] - theme.Space.xs, ROW)
        cx = cx + widths[index]
    end
    y = y + ROW
    Pages:Begin(view.rowPool)
    view.visibleRows = {}
    for index, row in ipairs(rows) do
        local frame = Pages:Acquire(view.rowPool)
        frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -y)
        frame:SetSize(width, ROW)
        frame.background:SetColorTexture(Pages.RGB(theme:GetDataRowColor(index)))
        frame.itemID = row.itemID
        Addon.ItemHooks:BindPageRow(frame, frame.itemID)
        local name = Pages:ItemName(row.itemID)
        local values = { name.text, tostring(row.sourceCount or 1), Pages:SourceLabel(row.sourceType), Collection.FirstText(row) }
        cx = theme.Space.xs
        for column, cell in ipairs(frame.cells) do
            cell:ClearAllPoints(); cell:SetPoint("TOPLEFT", frame, "TOPLEFT", cx, 0)
            cell:SetSize(widths[column] - theme.Space.xs - (column == #widths and 18 or 0), ROW)
            cell:SetText(values[column])
            if column == 1 then cell:SetTextColor(name.r, name.g, name.b)
            else cell:SetTextColor(Pages.RGB(column == 4 and not row.first and theme.Colors.muted or theme.Colors.text)) end
            cx = cx + widths[column]
        end
        view.visibleRows[#view.visibleRows + 1] = { visualID = row.visualID, cells = values, nameState = name.state }
        y = y + ROW
    end
    Pages:Finish(view.rowPool)
    return y
end

function Collection.Refresh(view, _, width)
    local theme = Pages:Theme()
    local state = view.state
    local totals = Addon.Stats:GetTotals()
    local categoryRows = Addon.Stats:GetCategoryRows()
    view.treeModel = Collection.BuildTree(categoryRows, totals)
    local treeHeight = LayoutTree(view, view.treeModel, 0)
    local x = TREE_WIDTH + theme.Space.md
    local rightWidth = math.max(1, width - x)
    local y = LayoutToolbar(view, x, 0, rightWidth)
    view.summary:ClearAllPoints(); view.summary:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -y)
    view.summary:SetSize(rightWidth, 20)
    y = y + 20 + theme.Space.xxs
    view.prev:Hide(); view.next:Hide(); view.pageText:Hide()
    local rows, reason, pending = Collection.Query(state)
    if not rows then
        view.result = { ready = false, reason = reason }
        view.summary:SetText(Pages:IndexStateText())
        Pages:Begin(view.rowPool); Pages:Finish(view.rowPool)
        view.header:Hide()
        view.empty:ClearAllPoints(); view.empty:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -y)
        view.empty:SetSize(rightWidth, ROW * 2); view.empty:SetText(Pages:IndexStateText()); view.empty:Show()
        return math.max(treeHeight, y + ROW * 2)
    end
    view.header:Show()
    local pages = math.max(1, math.ceil(#rows / Collection.PAGE_SIZE))
    state.page = math.max(1, math.min(state.page, pages))
    local first = (state.page - 1) * Collection.PAGE_SIZE + 1
    local slice = {}
    for index = first, math.min(#rows, first + Collection.PAGE_SIZE - 1) do slice[#slice + 1] = rows[index] end
    local summary = T("COLLECTION.SUMMARY", #rows)
    if pending and pending > 0 then summary = summary .. " · " .. T("COLLECTION.NAMES_LOADING", pending) end
    view.summary:SetText(summary)
    view.result = { ready = true, count = #rows, pages = pages, pending = pending }
    view.empty:SetShown(#rows == 0)
    if #rows == 0 then
        view.empty:ClearAllPoints(); view.empty:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -(y + ROW))
        view.empty:SetSize(rightWidth, ROW * 2); view.empty:SetText(T("COLLECTION.EMPTY"))
    end
    y = LayoutRows(view, slice, x, y, rightWidth)
    if #rows == 0 then y = y + ROW * 2 end
    if pages > 1 then
        y = y + theme.Space.xs
        view.prev:ClearAllPoints(); view.prev:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -y)
        view.pageText:ClearAllPoints(); view.pageText:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x + 80, -y)
        view.pageText:SetSize(120, theme.Size.standard)
        view.pageText:SetText(T("COLLECTION.PAGE", state.page, pages))
        view.next:ClearAllPoints(); view.next:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x + 208, -y)
        view.prev:SetState(state.page > 1 and "default" or "disabled")
        view.next:SetState(state.page < pages and "default" or "disabled")
        view.prev:Show(); view.next:Show(); view.pageText:Show()
        y = y + theme.Size.standard
    end
    return math.max(treeHeight, y) + theme.Space.sm
end
