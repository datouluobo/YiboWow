local _, Addon = ...

-- 记录: acquisition timeline grouped by local day, newest first. Each day
-- header carries its new-appearance count; each line shows time, item (quality
-- color, name loaded on demand), slot, source type, acquisition kind and the
-- Core character. Everything owned before install is one 「安装前已收集」 group with
-- a count only (no fabricated dates). Filters: time range, source, character.
local Pages = Addon.Pages
local Journal = { titleKey = "TAB.JOURNAL" }
Pages:RegisterTab("journal", Journal)

Journal.LIMIT = 300
Journal.RANGES = { "7d", "30d", "all" }
local ROW, DAY_ROW = 26, 30
local COLUMNS = { "JOURNAL.COL_TIME", "COLLECTION.COL_NAME", "JOURNAL.COL_SLOT", "COLLECTION.COL_SOURCE_TYPE",
    "JOURNAL.COL_KIND", "JOURNAL.COL_CHARACTER" }

local function T(key, ...) return Addon:T(key, ...) end

function Journal.Create(view)
    local theme = Pages:Theme()
    local frame = view.frame
    view.state = { range = "30d", sourceType = nil, characterID = nil }
    view.range = Pages:CreateDropdown(frame, 120, function(value) view.state.range = value; Pages:Notify() end)
    view.source = Pages:CreateDropdown(frame, 140, function(value)
        view.state.sourceType = value ~= "all" and value or nil; Pages:Notify()
    end)
    view.character = Pages:CreateDropdown(frame, 180, function(value)
        view.state.characterID = value ~= "all" and value or nil; Pages:Notify()
    end)
    view.summary = theme:CreateText(frame, theme.Font.assist, theme.Colors.muted)
    view.header = CreateFrame("Frame", nil, frame)
    view.header.cells = {}
    for index, key in ipairs(COLUMNS) do
        local cell = theme:CreateText(view.header, theme.Font.assist, theme.Colors.muted)
        cell:SetText(T(key))
        view.header.cells[index] = cell
    end
    view.dayPool = Pages:NewPool(function()
        local day = CreateFrame("Frame", nil, frame)
        day.background = day:CreateTexture(nil, "BACKGROUND")
        day.background:SetAllPoints()
        day.label = theme:CreateText(day, theme.Font.section, theme.Colors.text)
        day.count = theme:CreateText(day, theme.Font.assist, theme.Colors.accent, "RIGHT")
        return day
    end)
    view.rowPool = Pages:NewPool(function()
        local row = CreateFrame("Button", nil, frame)
        row.cells = {}
        for index in ipairs(COLUMNS) do row.cells[index] = theme:CreateText(row, theme.Font.body, theme.Colors.text) end
        if Addon.Target.id == "Forever" then
            local hover = row:CreateTexture(nil, "HIGHLIGHT")
            hover:SetAllPoints()
            hover:SetColorTexture(1, 1, 1, 0.055)
        end
        row:SetScript("OnEnter", function(control)
            if control.itemID then Addon.Collection:ShowItemTooltip(control, control.itemID, control.note) end
        end)
        row:SetScript("OnLeave", function() Addon.Collection:HideTooltip() end)
        return row
    end)
    view.empty = theme:CreateText(frame, theme.Font.body, theme.Colors.muted, "CENTER")
end

-- Model -------------------------------------------------------------------------

function Journal.Since(range)
    local periods = Addon.Stats:GetPeriods()
    if not periods or range == "all" then return nil end
    local days = range == "7d" and 7 or 30
    return Addon.Stats.DayStart(periods.today, -(days - 1))
end

-- { days = { { dayStart, newCount, entries = { ... } } }, preInstall, total, truncated }
function Journal.BuildModel(state)
    local options = { limit = Journal.LIMIT + 1, since = Journal.Since(state.range), sourceType = state.sourceType,
        characterID = state.characterID }
    local entries = Addon.Journal:List(options)
    local truncated = #entries > Journal.LIMIT
    if truncated then entries[#entries] = nil end
    local days, byDay = {}, {}
    for _, entry in ipairs(entries) do
        local dayStart = Addon.Stats.DayStart(entry.at)
        local day = byDay[dayStart]
        if not day then
            day = { dayStart = dayStart, newCount = 0, entries = {} }
            byDay[dayStart] = day
            days[#days + 1] = day
        end
        day.entries[#day.entries + 1] = entry
        if entry.newAppearance == true then day.newCount = day.newCount + 1 end
    end
    -- The install bucket belongs to every unfiltered "all" view only; filters
    -- by source or character cannot apply to undated appearances.
    local preInstall
    if state.range == "all" and not state.sourceType and not state.characterID then
        preInstall = Addon.Journal:GetPreInstall()
    end
    return { days = days, preInstall = preInstall, total = #entries, truncated = truncated }
end

function Journal.EntryCells(entry)
    local category = entry.categoryID and Addon.Catalog:Get(entry.categoryID)
    local name = Pages:ItemName(entry.itemID)
    local characterText = entry.characterID and Pages:CharacterLabel(entry.characterID) or Pages:Unknown()
    local kind = entry.newAppearance == true and T("JOURNAL.NEW") or T("JOURNAL.NEW_SOURCE")
    local note
    if entry.detected then note = T("JOURNAL.DETECTED")
    elseif entry.via == "chat" and (not entry.sourceType or entry.sourceType == 0) then note = T("JOURNAL.CHAT") end
    return {
        Pages:FormatDate(entry.at, "time"),
        name.text,
        category and T(category.labelKey) or Pages:Unknown(),
        Pages:SourceLabel(entry.sourceType),
        kind,
        characterText,
    }, name, note
end

local function CharacterOptions()
    local options = { { value = "all", label = T("JOURNAL.CHARACTER_ALL") } }
    local seen = {}
    Addon.Journal:ForEach(function(entry)
        local id = entry.characterID
        if id and not seen[id] then
            seen[id] = true
            local label = Pages:CharacterLabel(id)
            options[#options + 1] = { value = id, label = label }
        end
    end)
    table.sort(options, function(a, b)
        if a.value == "all" then return true elseif b.value == "all" then return false end
        return a.label < b.label
    end)
    return options
end

-- Refresh ----------------------------------------------------------------------------

local function Toolbar(view, width)
    local theme = Pages:Theme()
    local ranges = {}
    for _, range in ipairs(Journal.RANGES) do ranges[#ranges + 1] = { value = range, label = T("JOURNAL.RANGE_" .. string.upper(range)) } end
    local sources = { { value = "all", label = T("COLLECTION.SOURCE_ALL") } }
    for _, source in ipairs(Addon.Catalog:GetSourceTypes()) do sources[#sources + 1] = { value = source.id, label = T(source.labelKey) } end
    local x, y = 0, 0
    for _, pair in ipairs({ { view.range, ranges, view.state.range }, { view.source, sources, view.state.sourceType or "all" },
        { view.character, CharacterOptions(), view.state.characterID or "all" } }) do
        local dropdown = pair[1]
        if x > 0 and x + dropdown:GetWidth() > width then x, y = 0, y + theme.Size.standard + theme.Space.xs end
        dropdown:SetOptions(pair[2]); dropdown:SetValue(pair[3])
        dropdown:ClearAllPoints(); dropdown:SetPoint("TOPLEFT", view.frame, "TOPLEFT", x, -y)
        x = x + dropdown:GetWidth() + theme.Space.xs
    end
    return y + theme.Size.standard + theme.Space.sm
end

local function DayHeader(view, y, width, label, count)
    local theme = Pages:Theme()
    local day = Pages:Acquire(view.dayPool)
    day:ClearAllPoints(); day:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
    day:SetSize(width, DAY_ROW)
    day.background:SetColorTexture(Pages.RGB(theme.Colors.toolbar))
    day.label:ClearAllPoints(); day.label:SetPoint("LEFT", day, "LEFT", theme.Space.xs, 0)
    day.label:SetSize(width * 0.4, DAY_ROW); day.label:SetText(label)
    day.count:ClearAllPoints(); day.count:SetPoint("RIGHT", day, "RIGHT", -theme.Space.xs, 0)
    day.count:SetSize(width * 0.58, DAY_ROW); day.count:SetText(count)
    return y + DAY_ROW
end

local function LayoutColumns(row, widths, inset)
    local x = 0
    for column, cell in ipairs(row.cells) do
        local padding = math.min(inset, widths[column] / 2)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", row, "TOPLEFT", x + padding, 0)
        cell:SetSize(widths[column] - padding - (column == #widths and 18 or 0), ROW)
        x = x + widths[column]
    end
end

function Journal.Refresh(view, _, width)
    local theme = Pages:Theme()
    local y = Toolbar(view, width)
    local model = Journal.BuildModel(view.state)
    view.model = model
    view.summary:ClearAllPoints(); view.summary:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
    view.summary:SetSize(width, 20)
    local summary = T("JOURNAL.SUMMARY", model.total)
    if model.truncated then summary = summary .. " · " .. T("JOURNAL.TRUNCATED", Journal.LIMIT) end
    view.summary:SetText(summary)
    y = y + 20 + theme.Space.xxs
    Pages:Begin(view.dayPool); Pages:Begin(view.rowPool)
    view.renderedDays, view.renderedRows = {}, {}
    local scale = math.min(1, width / 640)
    local widths = { 64 * scale, width - 528 * scale, 96 * scale, 120 * scale, 104 * scale, 144 * scale }
    view.header:SetShown(#model.days > 0)
    if #model.days > 0 then
        view.header:ClearAllPoints()
        view.header:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
        view.header:SetSize(width, ROW)
        LayoutColumns(view.header, widths, theme.Space.xs)
        y = y + ROW
    end
    for _, day in ipairs(model.days) do
        local label = Pages:FormatDate(day.dayStart) .. " " .. Pages:Weekday(day.dayStart)
        local count = T("JOURNAL.DAY_COUNT", #day.entries, day.newCount, #day.entries - day.newCount)
        y = DayHeader(view, y, width, label, count)
        view.renderedDays[#view.renderedDays + 1] = { label = label, count = count, newCount = day.newCount }
        for _, entry in ipairs(day.entries) do
            local row = Pages:Acquire(view.rowPool)
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
            row:SetSize(width, ROW)
            row.itemID = entry.itemID
            Addon.ItemHooks:BindPageRow(row, row.itemID)
            local cells, name, note = Journal.EntryCells(entry)
            row.note = note
            LayoutColumns(row, widths, theme.Space.xs)
            for column, cell in ipairs(row.cells) do
                cell:SetText(cells[column])
                if column == 2 then cell:SetTextColor(name.r, name.g, name.b)
                elseif column == 6 and entry.characterID then
                    local _, r, g, b = Pages:CharacterLabel(entry.characterID)
                    cell:SetTextColor(r, g, b)
                else cell:SetTextColor(Pages.RGB(column == 1 and theme.Colors.muted or theme.Colors.text)) end
            end
            view.renderedRows[#view.renderedRows + 1] = { id = entry.id, cells = cells }
            y = y + ROW
        end
    end
    if model.preInstall then
        local pre = model.preInstall
        local label = T("JOURNAL.PRE_INSTALL")
        local count = T("JOURNAL.PRE_INSTALL_COUNT", pre.appearances, Pages:FormatDate(pre.installedAt))
        y = DayHeader(view, y, width, label, count)
        view.renderedDays[#view.renderedDays + 1] = { label = label, count = count, preInstall = true }
    end
    Pages:Finish(view.dayPool); Pages:Finish(view.rowPool)
    local empty = #model.days == 0 and not model.preInstall
    view.empty:SetShown(empty)
    if empty then
        view.empty:ClearAllPoints(); view.empty:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
        view.empty:SetSize(width, ROW * 2)
        view.empty:SetText(Addon.Journal:GetBaseline() and T("JOURNAL.EMPTY") or T("JOURNAL.EMPTY_NO_BASELINE"))
        y = y + ROW * 2
    end
    return y + theme.Space.sm
end
