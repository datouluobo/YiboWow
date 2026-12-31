local _, Addon = ...

-- Account-wide class comparison built from one native scan per class.
-- Click a sampled class to expand its counts and reasons by category.
local Pages = Addon.Pages
local Characters = { titleKey = "TAB.CHARACTERS" }
Pages:RegisterTab("characters", Characters)

local ROW = 30
local DETAIL_ROW = 24
local COLUMNS = { "NAME", "ARMOR", "USABLE", "COUNT", "OBSERVED" }

local function T(key, ...) return Addon:T(key, ...) end

function Characters.Create(view)
    local theme = Pages:Theme()
    local frame = view.frame
    view.expanded = {}
    view.summary = theme:CreateText(frame, theme.Font.assist, theme.Colors.muted)
    view.header = CreateFrame("Frame", nil, frame)
    view.columns = {}
    for _, key in ipairs(COLUMNS) do
        local text = theme:CreateText(view.header, theme.Font.assist, theme.Colors.muted)
        text:SetText(T("CHARACTERS.COL_" .. key))
        view.columns[#view.columns + 1] = text
    end
    view.rowPool = Pages:NewPool(function()
        local row = CreateFrame("Button", nil, frame)
        row.background = row:CreateTexture(nil, "BACKGROUND")
        row.background:SetAllPoints()
        row.cells = {}
        for index = 1, #view.columns do row.cells[index] = theme:CreateText(row, theme.Font.body, theme.Colors.text) end
        row.bar = theme:CreateChartBarList(row, { labelWidth = 0, valueWidth = 1, rowHeight = ROW, emptyText = "" })
        row:SetScript("OnClick", function(control)
            if not control.class then return end
            view.expanded[control.class] = not view.expanded[control.class] or nil
            Pages:Notify()
        end)
        return row
    end)
    view.detailPool = Pages:NewPool(function()
        local line = CreateFrame("Frame", nil, frame)
        line.cells = {}
        for index = 1, 3 do
            line.cells[index] = theme:CreateText(line, theme.Font.assist, theme.Colors.text)
        end
        return line
    end)
end

-- Row model -------------------------------------------------------------------

local function ArmorText(class)
    local maximum = Addon.Rules:GetMaxArmorSubclass(class, math.huge)
    if not maximum then return Pages:Unknown() end
    local column = Addon.Catalog:GetArmorColumns()[maximum]
    return column and T(column.labelKey) or Pages:Unknown()
end

function Characters.BuildRows()
    local rows, usage = {}, Addon.CharacterUsage:GetByClass()
    for _, class in ipairs(Addon.Rules:GetClasses()) do
        rows[#rows + 1] = { class = class, usage = usage[class] }
    end
    return rows
end

function Characters.RowCells(row)
    local usage = row.usage
    local name = Addon.Collection:GetClassName(row.class)
    local armor = ArmorText(row.class)
    local count, observed = T("CHARACTERS.NOT_SCANNED"), ""
    if usage then
        count = Addon.CharacterUsage:HasAccountTotal(usage) and T("CHARACTERS.COUNT", usage.usable, usage.owned)
            or T("CHARACTERS.LEGACY_COUNT", usage.usable)
        if usage.partial then count = count .. " " .. T("CHARACTERS.PARTIAL") end
        observed = usage.freshness == "current" and T("CHARACTERS.CURRENT")
            or T("CHARACTERS.OBSERVED", Pages:FormatDate(usage.observedAt))
    end
    return { name, armor, "", count, observed }
end

-- Expanded detail: per category { label, "usable / owned", reasons text }.
function Characters.DetailLines(usage)
    local lines = {}
    local hasAccountTotal = Addon.CharacterUsage:HasAccountTotal(usage)
    for _, entry in ipairs(Addon.Catalog:GetCategories()) do
        local cell = usage.categories[entry.id]
        if cell and cell.owned > 0 then
            local reasons = {}
            for _, reason in ipairs(Addon.CharacterUsage.REASONS) do
                local count = cell.unusable[reason]
                if count and count > 0 then reasons[#reasons + 1] = T("CHARACTERS.REASON", T("REASON." .. string.upper(reason)), count) end
            end
            local missing = cell.owned - cell.usable
            local reasonText = #reasons > 0 and table.concat(reasons, " · ")
                or (missing > 0 and T("CHARACTERS.REASON_UNKNOWN", missing) or "")
            local count = hasAccountTotal and T("CHARACTERS.COUNT", cell.usable, cell.owned) or tostring(cell.usable)
            lines[#lines + 1] = { T(entry.labelKey), count, reasonText }
        end
    end
    return lines
end

-- Refresh ------------------------------------------------------------------------

local function Widths(width)
    local armor, count, observed = 72, 140, 120
    local name = math.max(120, math.floor(width * 0.22))
    local bar = math.max(80, width - name - armor - count - observed)
    return { name, armor, bar, count, observed }
end

function Characters.SummaryText()
    local totals = Addon.Stats:GetTotals()
    return totals.ready and T("CHARACTERS.SUMMARY", totals.total) or T("CHARACTERS.SUMMARY_UNKNOWN")
end

function Characters.Refresh(view, _, width)
    local theme = Pages:Theme()
    local rows = Characters.BuildRows()
    view.summary:ClearAllPoints()
    view.summary:SetPoint("TOPLEFT", view.frame, "TOPLEFT", theme.Space.xs, 0)
    view.summary:SetSize(math.max(1, width - theme.Space.xs), theme.Size.standard)
    view.summary:SetText(Characters.SummaryText())
    local y = theme.Size.standard + theme.Space.sm
    local widths = Widths(width)
    view.header:ClearAllPoints(); view.header:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
    view.header:SetSize(width, DETAIL_ROW)
    local x = theme.Space.xs
    for index, text in ipairs(view.columns) do
        text:ClearAllPoints(); text:SetPoint("TOPLEFT", view.header, "TOPLEFT", x, 0)
        text:SetSize(widths[index] - theme.Space.xs, DETAIL_ROW)
        x = x + widths[index]
    end
    y = y + DETAIL_ROW
    Pages:Begin(view.rowPool); Pages:Begin(view.detailPool)
    view.rendered = {}
    for index, row in ipairs(rows) do
        local frame = Pages:Acquire(view.rowPool)
        frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
        frame:SetSize(width, ROW)
        local selected = Addon.Target.id == "Forever" and row.usage and view.expanded[row.class]
        frame.background:SetColorTexture(Pages.RGB(selected and theme.Colors.selected or theme:GetDataRowColor(index)))
        frame.class = row.usage and row.class or nil
        local cells = Characters.RowCells(row)
        x = theme.Space.xs
        for column, cell in ipairs(frame.cells) do
            cell:ClearAllPoints(); cell:SetPoint("TOPLEFT", frame, "TOPLEFT", x, 0)
            cell:SetSize(widths[column] - theme.Space.xs, ROW)
            cell:SetText(cells[column])
            if column == 1 then cell:SetTextColor(Addon.Core.Characters:GetDisplayColor(row))
            elseif column == 4 and not row.usage then cell:SetTextColor(Pages.RGB(theme.Colors.muted))
            else cell:SetTextColor(Pages.RGB(theme.Colors.text)) end
            x = x + widths[column]
        end
        local barX = widths[1] + widths[2]
        Pages:PlaceChart(frame.bar, frame, barX, 0, widths[3] - theme.Space.xs, ROW)
        frame.bar:SetData(Addon.CharacterUsage:HasAccountTotal(row.usage)
            and { rows = { { label = "", value = row.usage.usable } }, max = row.usage.owned } or nil)
        view.rendered[#view.rendered + 1] = { class = row.class, cells = cells, scanned = row.usage ~= nil }
        y = y + ROW
        if row.usage and view.expanded[row.class] then
            for _, detail in ipairs(Characters.DetailLines(row.usage)) do
                local line = Pages:Acquire(view.detailPool)
                line:ClearAllPoints(); line:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
                line:SetSize(width, DETAIL_ROW)
                local dx = widths[1] * 0.25
                local detailWidths = { widths[1] * 0.75 + widths[2], widths[4], width }
                for column, cell in ipairs(line.cells) do
                    cell:ClearAllPoints(); cell:SetPoint("TOPLEFT", line, "TOPLEFT", dx, 0)
                    cell:SetSize(math.max(1, math.min(detailWidths[column], width - dx)), DETAIL_ROW)
                    cell:SetText(detail[column])
                    cell:SetTextColor(Pages.RGB(column == 3 and theme.Colors.muted or theme.Colors.text))
                    dx = dx + detailWidths[column]
                end
                y = y + DETAIL_ROW
            end
        end
    end
    Pages:Finish(view.rowPool); Pages:Finish(view.detailPool)
    return y + theme.Space.sm
end
