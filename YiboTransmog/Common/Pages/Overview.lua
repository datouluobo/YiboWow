local _, Addon = ...

-- 总览: account totals and change only (design round 2, confirmed). No
-- filters, no recent list, no milestone (rejected 2026-12-10), no share
-- button (Core has no `share-card` capability yet). Every chart is a Core
-- `charts:1` widget; this module only maps Stats data to chart data.
local Pages = Addon.Pages
local Overview = { titleKey = "TAB.OVERVIEW" }
Pages:RegisterTab("overview", Overview)

Overview.RANGES = { "7d", "30d", "all" }
Overview.BLOCKS = { "kpi", "trend", "sources", "armor", "heatmap", "weapons" }
local KPI_HEIGHT, TREND_HEIGHT, COMPOSITION_HEIGHT = 128, 190, 96
local HEAT_ROW = 24

local function T(key, ...) return Addon:T(key, ...) end

function Overview.Create(view)
    local theme = Pages:Theme()
    local frame = view.frame
    view.range = "30d"
    view.blocks = {}
    local empty = T("OVERVIEW.EMPTY")
    view.total = theme:CreateChartKPI(frame, { emptyText = empty, valueSize = 30, sparklineHeight = 26 })
    view.spark = theme:CreateChartSparkline(view.total:GetSparklineHost(), { emptyText = "" })
    view.today = theme:CreateChartKPI(frame, { emptyText = empty })
    view.week = theme:CreateChartKPI(frame, { emptyText = empty })
    view.month = theme:CreateChartKPI(frame, { emptyText = empty })
    view.blocks.kpi = { view.total, view.today, view.week, view.month }

    view.trendPanel = Pages:CreatePanel(frame)
    view.trend = theme:CreateChartColumnLine(view.trendPanel, { emptyText = T("OVERVIEW.TREND_EMPTY") })
    view.rangeButtons = {}
    for index, range in ipairs(Overview.RANGES) do
        local label = T("OVERVIEW.RANGE_" .. string.upper(range))
        local button = theme:CreateButton(view.trendPanel, theme:MeasureText(theme.Font.body, label) + theme.Space.md * 2, label, "view")
        button:SetHeight(theme.Size.compact)
        button:SetScript("OnClick", function()
            view.range = range
            Pages:Notify()
        end)
        view.rangeButtons[index] = button
    end
    view.blocks.trend = view.trend

    view.compositionPanel = Pages:CreatePanel(frame)
    view.sourcesLabel = theme:CreateText(view.compositionPanel, theme.Font.assist, theme.Colors.muted)
    view.sources = theme:CreateChartComposition(view.compositionPanel, { emptyText = T("OVERVIEW.NOT_READY"),
        otherLabel = T("ARMOR.OTHER") })
    view.armorLabel = theme:CreateText(view.compositionPanel, theme.Font.assist, theme.Colors.muted)
    view.armor = theme:CreateChartComposition(view.compositionPanel, { emptyText = T("OVERVIEW.NOT_READY"), maxSegments = 7 })
    view.blocks.sources, view.blocks.armor = view.sources, view.armor

    view.heatPanel = Pages:CreatePanel(frame)
    view.heatmap = theme:CreateChartHeatmap(view.heatPanel, { emptyText = T("OVERVIEW.NOT_READY"), rowHeight = HEAT_ROW,
        labelWidth = 84, totalLabel = T("OVERVIEW.TOTAL") })
    view.heatLegend = theme:CreateText(view.heatPanel, theme.Font.meta, theme.Colors.muted, "RIGHT")
    view.blocks.heatmap = view.heatmap

    view.weaponPanel = Pages:CreatePanel(frame)
    view.weaponLeftLabel = theme:CreateText(view.weaponPanel, theme.Font.assist, theme.Colors.muted)
    view.weaponLeft = theme:CreateChartBarList(view.weaponPanel, { emptyText = T("OVERVIEW.NOT_READY"), rowHeight = 22 })
    view.weaponRightLabel = theme:CreateText(view.weaponPanel, theme.Font.assist, theme.Colors.muted)
    view.weaponRight = theme:CreateChartBarList(view.weaponPanel, { emptyText = T("OVERVIEW.NOT_READY"), rowHeight = 22 })
    view.weaponNote = theme:CreateText(view.weaponPanel, theme.Font.meta, theme.Colors.muted)
    view.blocks.weapons = { view.weaponLeft, view.weaponRight }
end

-- KPI data ------------------------------------------------------------------

-- Daily average and best day of the current month from the 30-day series.
local function MonthStats(overview, periods)
    local series = overview.series and overview.series["30d"]
    if not (series and periods) then return nil end
    local days, best, bestDay = 0, 0, nil
    for _, point in ipairs(series.points or {}) do
        if point.dayStart >= periods.month and not point.beforeInstall then
            days = days + 1
            if (point.appearances or 0) > best then best, bestDay = point.appearances, point.dayStart end
        end
    end
    if days == 0 then return nil end
    return (overview.growth.month or 0) / days, best, bestDay
end

local function GrowthKPI(overview, key, lines)
    local growth = overview.growth
    local data = { title = T("OVERVIEW.KPI_" .. string.upper(key)), lines = lines }
    -- No baseline yet (first build not finished): growth has no starting
    -- point, so it is unknown rather than 0.
    if not growth.ready or not overview.baseline then data.value = Pages:Unknown(); return data end
    data.value = growth[key]
    local delta = growth.delta and growth.delta[key]
    if delta ~= nil then data.delta = { value = delta, label = T("OVERVIEW.VS_" .. string.upper(key)) }
    else table.insert(lines, 1, T("OVERVIEW.NO_PREVIOUS")) end
    return data
end

function Overview.BuildKPIs(overview, periods)
    local totals = overview.totals
    local total = { title = T("OVERVIEW.KPI_TOTAL"), lines = {} }
    if totals.ready then
        total.value = totals.total
        total.lines[1] = T("OVERVIEW.TOTAL_SPLIT", totals.armor, totals.weapon, totals.sources)
        if totals.temporary > 0 or totals.unknown > 0 then
            total.lines[2] = T("OVERVIEW.TOTAL_UNCERTAIN", totals.temporary, totals.unknown)
        end
    else
        total.value = Pages:Unknown()
        total.lines[1] = Pages:IndexStateText()
    end
    local growth = overview.growth
    local known = growth.ready and overview.baseline ~= nil
    local today = GrowthKPI(overview, "today", { known and T("OVERVIEW.SOURCES_LINE", growth.todaySources) or nil })
    local streak = overview.streak or {}
    local week = GrowthKPI(overview, "week", { known and T("OVERVIEW.STREAK", streak.days or 0) or nil })
    local average, best, bestDay = MonthStats(overview, periods)
    local monthLines = {}
    if average then
        monthLines[1] = best > 0 and T("OVERVIEW.MONTH_LINE", average, Pages:FormatDate(bestDay), best)
            or T("OVERVIEW.MONTH_AVERAGE", average)
    end
    local month = GrowthKPI(overview, "month", monthLines)
    return total, today, week, month
end

-- Trend data: drops days before install (never drawn as 0).
function Overview.BuildTrend(series)
    local data = { columns = {}, line = {}, xLabels = {}, highlightLast = true }
    if not series then return data end
    local points = {}
    for _, point in ipairs(series.points or {}) do
        if not point.beforeInstall and not point.folded then points[#points + 1] = point end
    end
    local hasLine = true
    for index, point in ipairs(points) do
        data.columns[index] = point.appearances or 0
        if point.cumulative == nil then hasLine = false end
        data.line[index] = point.cumulative
    end
    if not hasLine then data.line = {} end
    local count = #points
    if count > 0 then
        data.xLabels[#data.xLabels + 1] = { index = 1, text = Pages:FormatDate(points[1].dayStart) }
        if count >= 5 then
            local middle = math.floor((count + 1) / 2)
            data.xLabels[#data.xLabels + 1] = { index = middle, text = Pages:FormatDate(points[middle].dayStart) }
        end
        if count > 1 then data.xLabels[#data.xLabels + 1] = { index = count, text = T("OVERVIEW.TODAY") } end
    end
    return data
end

function Overview.BuildSources(list)
    if not list then return nil end
    local segments = {}
    for _, entry in ipairs(list) do
        segments[#segments + 1] = { key = entry.sourceType == 0 and "unknown" or entry.sourceType,
            label = T(entry.labelKey), value = entry.count }
    end
    return { domain = "transmog-source", segments = segments }
end

function Overview.BuildArmor(armor)
    if not armor then return nil end
    local segments = {}
    for _, key in ipairs({ "cloth", "leather", "mail", "plate", "common", "other", "unknown" }) do
        if (armor[key] or 0) > 0 then
            segments[#segments + 1] = { key = key, label = T("ARMOR." .. string.upper(key)), value = armor[key] }
        end
    end
    return { domain = Pages.ARMOR_DOMAIN, segments = segments }
end

-- Heatmap: armor columns plus 其他 / 未知 only when they hold appearances, so
-- no count is silently dropped. Span rows (back/shirt/tabard) show their
-- total and weekly delta as the span note.
function Overview.BuildHeatmap(rows)
    if not rows then return nil end
    local keys = { "cloth", "leather", "mail", "plate" }
    local extra = { other = false, unknown = false }
    for _, row in ipairs(rows) do
        if row.cells then
            for key in pairs(extra) do if row.cells[key].count > 0 then extra[key] = true end end
        end
    end
    if extra.other then keys[#keys + 1] = "other" end
    if extra.unknown then keys[#keys + 1] = "unknown" end
    local data = { columns = {}, rows = {}, totals = true }
    for index, key in ipairs(keys) do data.columns[index] = T("ARMOR." .. string.upper(key)) end
    for _, row in ipairs(rows) do
        local out = { label = T(row.labelKey) }
        if row.span then
            out.span = true
            out.spanNote = row.total.week > 0 and T("OVERVIEW.SPAN_NOTE_WEEK", row.total.count, row.total.week)
                or T("OVERVIEW.SPAN_NOTE", row.total.count)
        else
            out.values, out.deltas = {}, {}
            for index, key in ipairs(keys) do
                out.values[index], out.deltas[index] = row.cells[key].count, row.cells[key].week
            end
        end
        data.rows[#data.rows + 1] = out
    end
    data.keys = keys
    return data
end

-- Two bar lists (单手与副手 | 双手与远程), each sorted descending. Bars whose
-- category list failed to read are left out and named in the note as unknown.
function Overview.BuildWeapons(bars)
    if not bars then return nil end
    local left, right, unknown = { rows = {} }, { rows = {} }, {}
    local top = 0
    for _, bar in ipairs(bars) do
        if bar.unavailable or bar.count == nil then
            unknown[#unknown + 1] = T(bar.labelKey)
        else
            local label = T(bar.labelKey)
            if bar.week > 0 then label = T("OVERVIEW.BAR_WEEK", label, bar.week) end
            local target = (bar.kind == "oneHand" or bar.kind == "offHand") and left or right
            target.rows[#target.rows + 1] = { label = label, value = bar.count, order = #target.rows }
            top = math.max(top, bar.count)
        end
    end
    for _, list in ipairs({ left, right }) do
        table.sort(list.rows, function(a, b)
            if a.value ~= b.value then return a.value > b.value end
            return a.order < b.order
        end)
        list.max = top
    end
    return left, right, unknown
end

-- Refresh ---------------------------------------------------------------------

local function PlaceKPIs(view, overview, periods, width, y)
    local theme = Pages:Theme()
    local gap = theme.Space.sm
    local total, today, week, month = Overview.BuildKPIs(overview, periods)
    local bigWidth = math.floor(width * 0.34)
    local smallWidth = math.floor((width - bigWidth - gap * 3) / 3)
    Pages:PlaceChart(view.total, view.frame, 0, y, bigWidth, KPI_HEIGHT)
    view.total:SetData(total)
    local host = view.total:GetSparklineHost()
    host:SetPoint("BOTTOMLEFT", view.total:GetFrame(), "BOTTOMLEFT", bigWidth * 0.45, theme.Space.xs)
    host:SetWidth(bigWidth * 0.55 - theme.Space.xs)
    view.spark:GetFrame():SetAllPoints(host)
    view.spark:GetFrame():SetSize(bigWidth * 0.55 - theme.Space.xs, 26)
    local spark = overview.sparkline
    view.spark:SetData({ values = spark and spark.values or {} })
    local x = bigWidth + gap
    for _, pair in ipairs({ { view.today, today }, { view.week, week }, { view.month, month } }) do
        Pages:PlaceChart(pair[1], view.frame, x, y, smallWidth, KPI_HEIGHT)
        pair[1]:SetData(pair[2])
        x = x + smallWidth + gap
    end
    view.kpiData = { total = total, today = today, week = week, month = month }
    return y + KPI_HEIGHT
end

local function PlaceTrend(view, overview, x, y, width)
    local theme = Pages:Theme()
    local panel = view.trendPanel
    panel:SetParent(view.frame)
    Pages:PlacePanel(panel, x, y, width, TREND_HEIGHT, T("OVERVIEW.TREND"), T("OVERVIEW.TREND_NOTE"))
    local right = width - Pages.PANEL_PAD
    for index = #Overview.RANGES, 1, -1 do
        local button = view.rangeButtons[index]
        button:ClearAllPoints()
        button:SetPoint("TOPRIGHT", panel, "TOPLEFT", right, -Pages.PANEL_PAD + 4)
        button:SetState(Overview.RANGES[index] == view.range and "selected" or "default")
        right = right - button:GetWidth()
    end
    local chartTop = Pages.PANEL_HEADER
    Pages:PlaceChart(view.trend, panel, Pages.PANEL_PAD, chartTop, width - Pages.PANEL_PAD * 2,
        TREND_HEIGHT - chartTop - Pages.PANEL_PAD)
    local series = overview.series and overview.series[view.range]
    view.trendData = Overview.BuildTrend(series)
    view.trend:SetData(view.trendData)
    return y + TREND_HEIGHT
end

local function PlaceComposition(view, overview, x, y, width)
    local theme = Pages:Theme()
    local panel = view.compositionPanel
    local inner = width - Pages.PANEL_PAD * 2
    local height = Pages.PANEL_HEADER + (20 + COMPOSITION_HEIGHT + theme.Space.sm) * 2 + Pages.PANEL_PAD
    Pages:PlacePanel(panel, x, y, width, height, T("OVERVIEW.COMPOSITION"), T("OVERVIEW.COMPOSITION_NOTE"))
    local cy = Pages.PANEL_HEADER
    local totals = overview.totals
    view.sourcesLabel:ClearAllPoints(); view.sourcesLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", Pages.PANEL_PAD, -cy)
    view.sourcesLabel:SetSize(inner, 20)
    view.sourcesLabel:SetText(T("OVERVIEW.SOURCES_TITLE"))
    cy = cy + 20
    Pages:PlaceChart(view.sources, panel, Pages.PANEL_PAD, cy, inner, COMPOSITION_HEIGHT)
    view.sourcesData = Overview.BuildSources(overview.sources)
    view.sources:SetData(view.sourcesData)
    cy = cy + COMPOSITION_HEIGHT + theme.Space.sm
    view.armorLabel:ClearAllPoints(); view.armorLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", Pages.PANEL_PAD, -cy)
    view.armorLabel:SetSize(inner, 20)
    view.armorLabel:SetText(totals.ready and T("OVERVIEW.ARMOR_TITLE", totals.armor) or T("OVERVIEW.ARMOR_TITLE_UNKNOWN"))
    cy = cy + 20
    Pages:PlaceChart(view.armor, panel, Pages.PANEL_PAD, cy, inner, COMPOSITION_HEIGHT)
    view.armorData = Overview.BuildArmor(overview.armor)
    view.armor:SetData(view.armorData)
    return y + height
end

local function PlaceHeatmap(view, overview, x, y, width)
    local theme = Pages:Theme()
    local panel = view.heatPanel
    local data = Overview.BuildHeatmap(overview.heatmap)
    view.heatData = data
    local rows = data and (#data.rows + 2) or 3
    local height = Pages.PANEL_HEADER + rows * HEAT_ROW + Pages.PANEL_PAD + 4
    local totals = overview.totals
    Pages:PlacePanel(panel, x, y, width, height, T("OVERVIEW.HEATMAP"),
        totals.ready and T("OVERVIEW.HEATMAP_NOTE", totals.armor) or Pages:IndexStateText())
    view.heatLegend:ClearAllPoints()
    view.heatLegend:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -Pages.PANEL_PAD, -Pages.PANEL_PAD + 2)
    view.heatLegend:SetSize(math.max(1, width * 0.4), 20)
    view.heatLegend:SetText(T("OVERVIEW.HEAT_LEGEND"))
    Pages:PlaceChart(view.heatmap, panel, Pages.PANEL_PAD, Pages.PANEL_HEADER, width - Pages.PANEL_PAD * 2, rows * HEAT_ROW)
    view.heatmap:SetData(data)
    return y + height
end

local function PlaceWeapons(view, overview, x, y, width)
    local theme = Pages:Theme()
    local panel = view.weaponPanel
    local left, right, unknown = Overview.BuildWeapons(overview.weapons)
    view.weaponData = { left = left, right = right, unknown = unknown }
    local rows = math.max(left and #left.rows or 1, right and #right.rows or 1, 1)
    local listHeight = rows * 22
    local noteHeight = (unknown and #unknown > 0) and 20 or 0
    local height = Pages.PANEL_HEADER + 20 + listHeight + noteHeight + Pages.PANEL_PAD + 4
    local totals = overview.totals
    local groups = {}
    for _, group in ipairs(overview.weaponGroups or {}) do groups[#groups + 1] = T(group.labelKey) .. " " .. group.count end
    Pages:PlacePanel(panel, x, y, width, height, totals.ready and T("OVERVIEW.WEAPONS", totals.weapon) or T("OVERVIEW.WEAPONS_UNKNOWN"),
        table.concat(groups, " · "))
    local inner = width - Pages.PANEL_PAD * 2
    local half = math.floor((inner - theme.Space.md) / 2)
    local top = Pages.PANEL_HEADER
    view.weaponLeftLabel:ClearAllPoints(); view.weaponLeftLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", Pages.PANEL_PAD, -top)
    view.weaponLeftLabel:SetSize(half, 20); view.weaponLeftLabel:SetText(T("OVERVIEW.WEAPONS_LEFT"))
    view.weaponRightLabel:ClearAllPoints()
    view.weaponRightLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", Pages.PANEL_PAD + half + theme.Space.md, -top)
    view.weaponRightLabel:SetSize(half, 20); view.weaponRightLabel:SetText(T("OVERVIEW.WEAPONS_RIGHT"))
    Pages:PlaceChart(view.weaponLeft, panel, Pages.PANEL_PAD, top + 20, half, listHeight)
    Pages:PlaceChart(view.weaponRight, panel, Pages.PANEL_PAD + half + theme.Space.md, top + 20, half, listHeight)
    view.weaponLeft:SetData(left)
    view.weaponRight:SetData(right)
    view.weaponNote:ClearAllPoints()
    view.weaponNote:SetPoint("TOPLEFT", panel, "TOPLEFT", Pages.PANEL_PAD, -(top + 20 + listHeight))
    view.weaponNote:SetSize(inner, 20)
    view.weaponNote:SetShown(noteHeight > 0)
    view.weaponNote:SetText(noteHeight > 0 and T("OVERVIEW.WEAPONS_UNREADABLE", table.concat(unknown, T("COMMON.LIST_SEPARATOR"))) or "")
    return y + height
end

-- Returns the content height.
function Overview.Refresh(view, _, width)
    local theme = Pages:Theme()
    local overview = Addon.Stats:GetOverview()
    local periods = Addon.Stats:GetPeriods()
    view.overview = overview
    local gap = theme.Space.sm
    local y = PlaceKPIs(view, overview, periods, width, 0) + gap
    local wide = width >= 860
    if wide then
        local leftWidth = math.floor((width - gap) * 0.56)
        local rightWidth = width - leftWidth - gap
        local leftBottom = PlaceTrend(view, overview, 0, y, leftWidth)
        leftBottom = PlaceHeatmap(view, overview, 0, leftBottom + gap, leftWidth)
        local rightBottom = PlaceComposition(view, overview, leftWidth + gap, y, rightWidth)
        rightBottom = PlaceWeapons(view, overview, leftWidth + gap, rightBottom + gap, rightWidth)
        y = math.max(leftBottom, rightBottom)
    else
        y = PlaceTrend(view, overview, 0, y, width) + gap
        y = PlaceComposition(view, overview, 0, y, width) + gap
        y = PlaceHeatmap(view, overview, 0, y, width) + gap
        y = PlaceWeapons(view, overview, 0, y, width)
    end
    return y + gap
end
