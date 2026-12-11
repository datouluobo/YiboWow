local _, Addon = ...

-- 角色: how many account appearances each character can use and why the rest
-- are unusable. Native usability is only readable for the logged-in
-- character, so every row is that character's last own scan ("采集于"); a
-- character never scanned shows 「未采集」, never 0. The bar's track is the
-- account total, the fill the usable count (Core bar list). Click a row to
-- expand per-category usable counts and the unusable reasons.
local Pages = Addon.Pages
local Characters = { titleKey = "TAB.CHARACTERS" }
Pages:RegisterTab("characters", Characters)

local ROW = 30
local DETAIL_ROW = 24
local REASONS = { "armor", "weapon", "level", "other" }

local function T(key, ...) return Addon:T(key, ...) end

function Characters.Create(view)
    local theme = Pages:Theme()
    local frame = view.frame
    view.expanded = {}
    view.classFilter = nil
    view.class = Pages:CreateDropdown(frame, 150, function(value)
        view.classFilter = value ~= "all" and value or nil
        Pages:Notify()
    end)
    view.summary = theme:CreateText(frame, theme.Font.assist, theme.Colors.muted)
    view.header = CreateFrame("Frame", nil, frame)
    view.columns = {}
    for _, key in ipairs({ "NAME", "LEVEL", "ARMOR", "USABLE", "COUNT", "OBSERVED" }) do
        local text = theme:CreateText(view.header, theme.Font.assist, theme.Colors.muted)
        text:SetText(T("CHARACTERS.COL_" .. key))
        view.columns[#view.columns + 1] = text
    end
    view.rowPool = Pages:NewPool(function()
        local row = CreateFrame("Button", nil, frame)
        row.background = row:CreateTexture(nil, "BACKGROUND")
        row.background:SetAllPoints()
        row.cells = {}
        for index = 1, 6 do row.cells[index] = theme:CreateText(row, theme.Font.body, theme.Colors.text) end
        row.bar = theme:CreateChartBarList(row, { labelWidth = 0, valueWidth = 1, rowHeight = ROW, emptyText = "" })
        row:SetScript("OnClick", function(control)
            if not control.characterID then return end
            view.expanded[control.characterID] = not view.expanded[control.characterID] or nil
            Pages:Notify()
        end)
        return row
    end)
    view.detailPool = Pages:NewPool(function()
        local line = CreateFrame("Frame", nil, frame)
        line.cells = {}
        for index = 1, 3 do line.cells[index] = theme:CreateText(line, theme.Font.assist, theme.Colors.text) end
        return line
    end)
    view.empty = theme:CreateText(frame, theme.Font.body, theme.Colors.muted, "CENTER")
end

-- Row model -------------------------------------------------------------------

local function ArmorText(class, level)
    local maximum = Addon.Rules:GetMaxArmorSubclass(class, level)
    if not maximum then return Pages:Unknown() end
    local column = Addon.Catalog:GetArmorColumns()[maximum]
    return column and T(column.labelKey) or Pages:Unknown()
end

-- One row per admitted character (Core scope and order); usage nil = 未采集.
function Characters.BuildRows(characters, classFilter)
    local rows, classes, seen = {}, {}, {}
    for _, character in ipairs(characters or {}) do
        local usage = Addon.CharacterUsage:Get(character.id)
        local class = character.class or (usage and usage.class)
        if class and not seen[class] then seen[class] = true; classes[#classes + 1] = class end
        if not classFilter or class == classFilter then
            local level = character.level or (usage and usage.level)
            rows[#rows + 1] = { characterID = character.id, character = character, usage = usage, class = class,
                level = level }
        end
    end
    table.sort(classes)
    return rows, classes
end

function Characters.RowCells(row)
    local usage = row.usage
    local name = Addon.Core.Characters:DisplayName(row.character)
    local level = type(row.level) == "number" and tostring(row.level) or Pages:Unknown()
    if not usage then
        return { name, level, ArmorText(row.class, row.level), "", T("CHARACTERS.NOT_SCANNED"), "" }
    end
    local count = T("CHARACTERS.COUNT", usage.usable, usage.owned)
    if usage.partial then count = count .. " " .. T("CHARACTERS.PARTIAL") end
    local observed = usage.freshness == "current" and T("CHARACTERS.CURRENT")
        or T("CHARACTERS.OBSERVED", Pages:FormatDate(usage.observedAt))
    return { name, level, ArmorText(row.class, row.level), "", count, observed }
end

-- Expanded detail: per category { label, "usable / owned", reasons text }.
function Characters.DetailLines(usage)
    local lines = {}
    for _, entry in ipairs(Addon.Catalog:GetCategories()) do
        local cell = usage.categories[entry.id]
        if cell and cell.owned > 0 then
            local reasons = {}
            for _, reason in ipairs(REASONS) do
                local count = cell.unusable[reason]
                if count and count > 0 then reasons[#reasons + 1] = T("CHARACTERS.REASON", T("REASON." .. string.upper(reason)), count) end
            end
            local missing = cell.owned - cell.usable
            local reasonText = #reasons > 0 and table.concat(reasons, " · ")
                or (missing > 0 and T("CHARACTERS.REASON_UNKNOWN", missing) or "")
            lines[#lines + 1] = { T(entry.labelKey), T("CHARACTERS.COUNT", cell.usable, cell.owned), reasonText }
        end
    end
    return lines
end

-- Refresh ------------------------------------------------------------------------

local function Widths(width)
    local level, armor, count, observed = 56, 72, 140, 120
    local name = math.max(120, math.floor(width * 0.22))
    local bar = math.max(80, width - name - level - armor - count - observed)
    return { name, level, armor, bar, count, observed }
end

function Characters.Refresh(view, context, width)
    local theme = Pages:Theme()
    local rows, classes = Characters.BuildRows(context.characters, view.classFilter)
    local options = { { value = "all", label = T("CHARACTERS.CLASS_ALL") } }
    for _, class in ipairs(classes) do options[#options + 1] = { value = class, label = Addon.Collection:GetClassName(class) } end
    view.class:SetOptions(options)
    view.class:SetValue(view.classFilter or "all")
    view.class:ClearAllPoints(); view.class:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, 0)
    local totals = Addon.Stats:GetTotals()
    view.summary:ClearAllPoints()
    view.summary:SetPoint("TOPLEFT", view.frame, "TOPLEFT", view.class:GetWidth() + theme.Space.sm, 0)
    view.summary:SetSize(math.max(1, width - view.class:GetWidth() - theme.Space.sm), theme.Size.standard)
    view.summary:SetText(totals.ready and T("CHARACTERS.SUMMARY", totals.total) or T("CHARACTERS.SUMMARY_UNKNOWN"))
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
        frame.background:SetColorTexture(Pages.RGB(theme:GetDataRowColor(index)))
        frame.characterID = row.usage and row.characterID or nil
        local cells = Characters.RowCells(row)
        x = theme.Space.xs
        for column, cell in ipairs(frame.cells) do
            cell:ClearAllPoints(); cell:SetPoint("TOPLEFT", frame, "TOPLEFT", x, 0)
            cell:SetSize(widths[column] - theme.Space.xs, ROW)
            cell:SetText(cells[column])
            if column == 1 then cell:SetTextColor(Addon.Core.Characters:GetDisplayColor(row.character))
            elseif column == 5 and not row.usage then cell:SetTextColor(Pages.RGB(theme.Colors.muted))
            else cell:SetTextColor(Pages.RGB(theme.Colors.text)) end
            x = x + widths[column]
        end
        local barX = widths[1] + widths[2] + widths[3]
        Pages:PlaceChart(frame.bar, frame, barX, 0, widths[4] - theme.Space.xs, ROW)
        local track = row.usage and row.usage.owned or (totals.ready and totals.total) or nil
        frame.bar:SetData(row.usage and { rows = { { label = "", value = row.usage.usable } }, max = track } or nil)
        view.rendered[#view.rendered + 1] = { characterID = row.characterID, cells = cells, scanned = row.usage ~= nil }
        y = y + ROW
        if row.usage and view.expanded[row.characterID] then
            for _, detail in ipairs(Characters.DetailLines(row.usage)) do
                local line = Pages:Acquire(view.detailPool)
                line:ClearAllPoints(); line:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
                line:SetSize(width, DETAIL_ROW)
                local dx = widths[1] * 0.25
                local detailWidths = { widths[1] * 0.75 + widths[2], widths[3] + 72, width }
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
    view.empty:SetShown(#rows == 0)
    if #rows == 0 then
        view.empty:ClearAllPoints(); view.empty:SetPoint("TOPLEFT", view.frame, "TOPLEFT", 0, -y)
        view.empty:SetSize(width, ROW * 2); view.empty:SetText(T("CHARACTERS.EMPTY"))
        y = y + ROW * 2
    end
    return y + theme.Space.sm
end
