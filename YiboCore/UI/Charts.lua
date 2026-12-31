local Core = _G.YiboCore
local Theme = Core.UITheme
local forever = Core.Target and Core.Target.GetID and Core.Target:GetID() == "Forever"

-- Chart widgets (`charts:1`, UI guideline 16).  Every widget owns region
-- pools: SetData acquires what it needs and hides the rest, so repeated
-- refreshes reuse regions instead of leaking them.  Colors come only from
-- Theme.Colors.chart; categorical slots are assigned per key through the
-- category registry below, never by rank.

local floor, ceil, max, min, abs = math.floor, math.ceil, math.max, math.min, math.abs

local function RGBA(color, alpha)
    return color[1], color[2], color[3], alpha or color[4] or 1
end

local function FormatNumber(value)
    if type(value) ~= "number" then return tostring(value or "") end
    if value == floor(value) then return string.format("%d", value) end
    return string.format("%.1f", value)
end

---------------------------------------------------------------------------
-- Category registry
---------------------------------------------------------------------------

Theme.ChartCategories = Theme.ChartCategories or {}

local function NormalizeKey(key)
    local number = tonumber(key)
    if number then return number end
    return key
end

function Theme:RegisterChartCategory(domain, key, slot)
    if domain == nil or key == nil then return end
    local map = self.ChartCategories[domain]
    if not map then
        map = {}
        self.ChartCategories[domain] = map
    end
    map[NormalizeKey(key)] = slot
end

function Theme:GetChartCategorySlot(domain, key)
    local map = self.ChartCategories[domain]
    local slot = map and key ~= nil and map[NormalizeKey(key)]
    if not slot or not self.Colors.chart[slot] then slot = "unknown" end
    return slot
end

function Theme:GetChartCategoryColor(domain, key)
    return RGBA(self.Colors.chart[self:GetChartCategorySlot(domain, key)])
end

for key, slot in pairs({ [2] = "c1", [4] = "c2", [3] = "c3", [8] = "c4", [1] = "c5", [7] = "c6", [10] = "c7", unknown = "unknown" }) do
    Theme:RegisterChartCategory("transmog-source", key, slot)
end

-- Heat level 0 (none) or 1..5 for a value against ascending thresholds.
local DEFAULT_THRESHOLDS = { 3, 7, 12, 18 }
function Theme:GetChartHeatLevel(value, thresholds)
    value = tonumber(value) or 0
    if value <= 0 then return 0 end
    thresholds = thresholds or DEFAULT_THRESHOLDS
    for index, limit in ipairs(thresholds) do
        if value < limit then return index end
    end
    return min(#thresholds + 1, 5)
end

---------------------------------------------------------------------------
-- Shared chart base: pools, primitives, empty state
---------------------------------------------------------------------------

local Chart = {}
Chart.__index = Chart

local function NewPool(create)
    return { items = {}, used = 0, create = create }
end

local function Acquire(pool)
    pool.used = pool.used + 1
    local item = pool.items[pool.used]
    if not item then
        item = pool.create()
        pool.items[pool.used] = item
    end
    item:ClearAllPoints()
    item:Show()
    return item
end

local function NewChart(class, parent, opts, width, height)
    opts = opts or {}
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(opts.width or width, opts.height or height)
    local chart = setmetatable({ frame = frame, opts = opts }, class)
    chart.pools = {
        texture = NewPool(function() return frame:CreateTexture(nil, "ARTWORK") end),
        text = NewPool(function() return Theme:CreateText(frame, Theme.Font.assist, Theme.Colors.text) end),
        line = NewPool(function()
            if type(frame.CreateLine) == "function" then return frame:CreateLine(nil, "ARTWORK") end
            return frame:CreateTexture(nil, "ARTWORK")
        end),
    }
    chart.supportsLines = type(frame.CreateLine) == "function"
    chart.emptyText = Theme:CreateText(frame, Theme.Font.assist, Theme.Colors.muted, "CENTER")
    chart.emptyText:SetPoint("CENTER")
    chart.emptyText:SetText(opts.emptyText or "—")
    chart.emptyText:Hide()
    return chart
end

function Chart:GetFrame() return self.frame end

-- Number of pooled regions ever created (shown or hidden).
function Chart:GetRegionCount()
    local count = 0
    for _, pool in pairs(self.pools) do count = count + #pool.items end
    return count
end

-- Number of pooled regions used by the last SetData.
function Chart:GetUsedRegionCount()
    local count = 0
    for _, pool in pairs(self.pools) do count = count + pool.used end
    return count
end

function Chart:IsEmpty()
    return self.empty == true
end

function Chart:SetData(data)
    self.data = data
    for _, pool in pairs(self.pools) do pool.used = 0 end
    local empty = data == nil or self:CheckEmpty(data)
    self.empty = empty
    self.emptyText:SetText(self.opts.emptyText or "—")
    self.emptyText:SetShown(empty)
    if not empty then self:Render(data) end
    for _, pool in pairs(self.pools) do
        for index = pool.used + 1, #pool.items do pool.items[index]:Hide() end
    end
    return self
end

function Chart:Size()
    return self.frame:GetWidth() or 0, self.frame:GetHeight() or 0
end

-- Solid rectangle anchored by its top-left corner (y grows downward).
function Chart:Rect(x, y, width, height, color, alpha, layer)
    local texture = Acquire(self.pools.texture)
    if texture.SetDrawLayer then texture:SetDrawLayer(layer or "ARTWORK") end
    texture:SetColorTexture(RGBA(color, alpha))
    texture:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    texture:SetSize(max(0.001, width), max(0.001, height))
    return texture
end

function Chart:Text(value, size, color, justify)
    local text = Acquire(self.pools.text)
    text:SetFont(STANDARD_TEXT_FONT, size or Theme.Font.assist)
    text:SetJustifyH(justify or "LEFT")
    text:SetTextColor(RGBA(color or Theme.Colors.text))
    text:SetText(value ~= nil and tostring(value) or "")
    return text
end

-- Segment in bottom-left coordinates.  Without CreateLine, axis-aligned
-- segments become thin textures and diagonals degrade to a point marker.
function Chart:Line(x1, y1, x2, y2, color, thickness, alpha)
    thickness = thickness or 1.5
    local line = Acquire(self.pools.line)
    line:SetColorTexture(RGBA(color, alpha))
    if self.supportsLines then
        line:SetStartPoint("BOTTOMLEFT", self.frame, x1, y1)
        line:SetEndPoint("BOTTOMLEFT", self.frame, x2, y2)
        line:SetThickness(thickness)
    elseif abs(y2 - y1) < 0.5 then
        line:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", min(x1, x2), y1 - thickness / 2)
        line:SetSize(max(thickness, abs(x2 - x1)), thickness)
    elseif abs(x2 - x1) < 0.5 then
        line:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", x1 - thickness / 2, min(y1, y2))
        line:SetSize(thickness, abs(y2 - y1))
    else
        line:SetPoint("CENTER", self.frame, "BOTTOMLEFT", x2, y2)
        line:SetSize(thickness + 1, thickness + 1)
    end
    return line
end

-- Horizontal dashed rule in bottom-left coordinates.
function Chart:DashedRule(x, y, width, color)
    local dash, gap = 4, 4
    local cursor = 0
    while cursor < width do
        local length = min(dash, width - cursor)
        local texture = Acquire(self.pools.texture)
        if texture.SetDrawLayer then texture:SetDrawLayer("BACKGROUND") end
        texture:SetColorTexture(RGBA(color))
        texture:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", x + cursor, y)
        texture:SetSize(length, 1)
        cursor = cursor + dash + gap
    end
end

function Chart:Dot(x, y, size, color)
    local texture = Acquire(self.pools.texture)
    if texture.SetDrawLayer then texture:SetDrawLayer("OVERLAY") end
    texture:SetColorTexture(RGBA(color))
    texture:SetPoint("CENTER", self.frame, "BOTTOMLEFT", x, y)
    texture:SetSize(size, size)
    return texture
end

local function Class()
    local class = setmetatable({}, { __index = Chart })
    class.__index = class
    return class
end

---------------------------------------------------------------------------
-- KPI
---------------------------------------------------------------------------

local KPI = Class()

function KPI:CheckEmpty(data)
    return data.title == nil and data.value == nil
end

local function DeltaText(delta)
    local value = tonumber(delta.value) or 0
    local chart = Theme.Colors.chart
    local text, color
    if value > 0 then
        text, color = "↑ +" .. FormatNumber(value), chart.up
    elseif value < 0 then
        text, color = "↓ -" .. FormatNumber(-value), chart.down
    else
        text, color = "±0", Theme.Colors.muted
    end
    if delta.label and delta.label ~= "" then text = text .. " " .. tostring(delta.label) end
    return text, color
end

function KPI:Render(data)
    local pad = Theme.Space.xs
    local y = pad
    if data.title then
        local title = self:Text(data.title, Theme.Font.assist, Theme.Colors.muted)
        title:SetPoint("TOPLEFT", self.frame, "TOPLEFT", pad, -y)
        y = y + Theme.Font.assist + Theme.Space.xxs
    end
    local valueSize = self.opts.valueSize or 24
    local value = self:Text(FormatNumber(data.value), valueSize, Theme.Colors.text)
    value:SetPoint("TOPLEFT", self.frame, "TOPLEFT", pad, -y)
    if type(data.delta) == "table" then
        local text, color = DeltaText(data.delta)
        local delta = self:Text(text, Theme.Font.meta, color)
        delta:SetPoint("BOTTOMLEFT", value, "BOTTOMRIGHT", Theme.Space.xs, 2)
        self.deltaText = delta
    else
        self.deltaText = nil
    end
    y = y + valueSize + Theme.Space.xxs
    for _, line in ipairs(data.lines or {}) do
        local text = self:Text(line, Theme.Font.meta, Theme.Colors.muted)
        text:SetPoint("TOPLEFT", self.frame, "TOPLEFT", pad, -y)
        y = y + Theme.Font.meta + 2
    end
end

-- Child frame reserved for a sparkline beneath the KPI text.
function KPI:GetSparklineHost()
    if not self.sparklineHost then
        local host = CreateFrame("Frame", nil, self.frame)
        host:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", Theme.Space.xs, Theme.Space.xs)
        host:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -Theme.Space.xs, Theme.Space.xs)
        host:SetHeight(self.opts.sparklineHeight or 24)
        self.sparklineHost = host
    end
    return self.sparklineHost
end

function Theme:CreateChartKPI(parent, opts)
    return NewChart(KPI, parent, opts, 200, 120)
end

---------------------------------------------------------------------------
-- Sparkline
---------------------------------------------------------------------------

local Sparkline = Class()

function Sparkline:CheckEmpty(data)
    return type(data.values) ~= "table" or #data.values == 0
end

function Sparkline:Render(data)
    local values = data.values
    local width, height = self:Size()
    local pad = 3
    local low, high = math.huge, -math.huge
    for _, value in ipairs(values) do
        value = tonumber(value) or 0
        low, high = min(low, value), max(high, value)
    end
    local count = #values
    local color = self.opts.color or Theme.Colors.chart.c1
    local function Point(index)
        local value = tonumber(values[index]) or 0
        local x = count > 1 and pad + (index - 1) / (count - 1) * (width - pad * 2) or width - pad
        local y = high > low and pad + (value - low) / (high - low) * (height - pad * 2) or height / 2
        return x, y
    end
    local px, py = Point(1)
    for index = 2, count do
        local x, y = Point(index)
        self:Line(px, py, x, y, color, 1.5)
        px, py = x, y
    end
    self:Dot(px, py, 4, color)
end

function Theme:CreateChartSparkline(parent, opts)
    return NewChart(Sparkline, parent, opts, 120, 24)
end

---------------------------------------------------------------------------
-- Bar list
---------------------------------------------------------------------------

local BarList = Class()

function BarList:CheckEmpty(data)
    return type(data.rows) ~= "table" or #data.rows == 0
end

function BarList:Render(data)
    local rows = data.rows
    local columns = data.columns == 2 and 2 or 1
    local width = self:Size()
    local gap = Theme.Space.md
    local rowHeight = self.opts.rowHeight or 22
    local columnWidth = (width - gap * (columns - 1)) / columns
    local perColumn = ceil(#rows / columns)
    local labelWidth = self.opts.labelWidth or floor(columnWidth * 0.38)
    local valueWidth = self.opts.valueWidth or 40
    local barWidth = max(1, columnWidth - labelWidth - valueWidth - Theme.Space.xs * 2)
    local top = data.max
    if not top then
        top = 0
        for _, row in ipairs(rows) do top = max(top, tonumber(row.value) or 0) end
    end
    local colors = Theme.Colors
    local fillColor = self.opts.color or colors.chart.c1
    for index, row in ipairs(rows) do
        local column = floor((index - 1) / perColumn)
        local line = (index - 1) % perColumn
        local x = column * (columnWidth + gap)
        local y = line * rowHeight
        local value = tonumber(row.value) or 0
        local zero = value <= 0
        local label = self:Text(row.label, Theme.Font.assist, zero and colors.muted or colors.text)
        label:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
        label:SetSize(labelWidth, rowHeight)
        local barX, barY = x + labelWidth + Theme.Space.xs, y + floor((rowHeight - 8) / 2)
        self:Rect(barX, barY, barWidth, 8, colors.lineSoft, 0.35, "BACKGROUND")
        if not zero and top > 0 then
            self:Rect(barX, barY, barWidth * min(1, value / top), 8, fillColor)
        end
        local number = self:Text(FormatNumber(value), Theme.Font.assist, zero and colors.muted or colors.text, "RIGHT")
        number:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x + columnWidth - valueWidth, -y)
        number:SetSize(valueWidth, rowHeight)
    end
    self.frame:SetHeight(self.opts.height or max(rowHeight, perColumn * rowHeight))
end

function Theme:CreateChartBarList(parent, opts)
    return NewChart(BarList, parent, opts, 320, 120)
end

---------------------------------------------------------------------------
-- Column + cumulative line
---------------------------------------------------------------------------

local ColumnLine = Class()

function ColumnLine:CheckEmpty(data)
    return type(data.columns) ~= "table" or #data.columns == 0
end

function ColumnLine:Render(data)
    local columns, line = data.columns, data.line or {}
    local chart, colors = Theme.Colors.chart, Theme.Colors
    local width, height = self:Size()
    local left, right, top, bottom = self.opts.axisLeft or 32, self.opts.axisRight or 40, 8, 18
    local plotWidth, plotHeight = max(1, width - left - right), max(1, height - top - bottom)
    local columnMax, lineMax = 0, 0
    for _, value in ipairs(columns) do columnMax = max(columnMax, tonumber(value) or 0) end
    for _, value in ipairs(line) do lineMax = max(lineMax, tonumber(value) or 0) end
    if columnMax <= 0 then columnMax = 1 end
    if lineMax <= 0 then lineMax = 1 end

    -- Three dashed gridlines with paired axis labels (columns left, line right).
    for step = 1, 3 do
        local fraction = step / 3
        local y = bottom + plotHeight * fraction
        self:DashedRule(left, y, plotWidth, colors.matrixLine)
        local leftLabel = self:Text(FormatNumber(floor(columnMax * fraction + 0.5)), Theme.Font.meta, colors.muted, "RIGHT")
        leftLabel:SetPoint("RIGHT", self.frame, "BOTTOMLEFT", left - 4, y)
        local rightLabel = self:Text(FormatNumber(floor(lineMax * fraction + 0.5)), Theme.Font.meta, colors.muted, "LEFT")
        rightLabel:SetPoint("LEFT", self.frame, "BOTTOMLEFT", left + plotWidth + 4, y)
    end
    self:Line(left, bottom, left + plotWidth, bottom, colors.matrixLine, 1)

    local count = #columns
    local slot = plotWidth / count
    local barWidth = max(1, slot * 0.6)
    local highlightLast = data.highlightLast ~= false
    for index, value in ipairs(columns) do
        value = tonumber(value) or 0
        local barHeight = plotHeight * value / columnMax
        local x = left + (index - 1) * slot + (slot - barWidth) / 2
        local alpha = (highlightLast and index == count) and 1 or 0.38
        self:Rect(x, height - bottom - barHeight, barWidth, barHeight, chart.c1, alpha)
    end

    local px, py
    for index = 1, min(#line, count) do
        local x = left + (index - 0.5) * slot
        local y = bottom + plotHeight * (tonumber(line[index]) or 0) / lineMax
        if px then self:Line(px, py, x, y, chart.c2, 2) end
        px, py = x, y
    end
    if px then self:Dot(px, py, 5, chart.c2) end

    for _, label in ipairs(data.xLabels or {}) do
        local index = tonumber(label.index or label[1])
        if index and index >= 1 and index <= count then
            local text = self:Text(label.text or label[2], Theme.Font.meta, colors.muted, "CENTER")
            text:SetPoint("TOP", self.frame, "BOTTOMLEFT", left + (index - 0.5) * slot, bottom - 2)
        end
    end
end

function Theme:CreateChartColumnLine(parent, opts)
    return NewChart(ColumnLine, parent, opts, 360, 160)
end

---------------------------------------------------------------------------
-- Composition (100% stacked bar + legend)
---------------------------------------------------------------------------

local Composition = Class()

local function CompositionSegments(data, limit, otherLabel)
    local list = {}
    for index, segment in ipairs(data.segments or {}) do
        list[#list + 1] = { key = segment.key, label = segment.label, value = tonumber(segment.value) or 0, order = index }
    end
    table.sort(list, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.order < b.order
    end)
    local total = 0
    for _, segment in ipairs(list) do total = total + segment.value end
    if #list > limit then
        local kept = {}
        local other = { key = "other", label = otherLabel, value = 0, other = true }
        for index, segment in ipairs(list) do
            if index < limit then kept[#kept + 1] = segment else other.value = other.value + segment.value end
        end
        kept[#kept + 1] = other
        list = kept
    end
    return list, total
end

function Composition:CheckEmpty(data)
    local _, total = CompositionSegments(data, 1000, "")
    return total <= 0
end

-- Segments actually drawn by the last SetData (after "other" merging).
function Composition:GetSegments()
    return self.segments or {}
end

function Composition:Render(data)
    local segments, total = CompositionSegments(data, self.opts.maxSegments or 6, self.opts.otherLabel or Core:Text("CORE.CHART_OTHER"))
    self.segments = segments
    local chart, colors = Theme.Colors.chart, Theme.Colors
    local width = self:Size()
    local barHeight = self.opts.barHeight or 12
    local x = 0
    for index, segment in ipairs(segments) do
        if segment.other then
            segment.color = chart.other
        else
            segment.color = chart[Theme:GetChartCategorySlot(data.domain, segment.key)]
        end
        if segment.value > 0 then
            local segmentWidth = index == #segments and (width - x) or floor(width * segment.value / total + 0.5)
            self:Rect(x, 0, segmentWidth, barHeight, segment.color)
            x = x + segmentWidth
        end
    end

    local legendColumns = self.opts.legendColumns or 2
    local cellWidth = width / legendColumns
    local rowHeight = 20
    local y0 = barHeight + Theme.Space.xs
    for index, segment in ipairs(segments) do
        local column = (index - 1) % legendColumns
        local row = floor((index - 1) / legendColumns)
        local cx, cy = column * cellWidth, y0 + row * rowHeight
        self:Rect(cx, cy + 5, 10, 10, segment.color)
        local label = self:Text(segment.label or tostring(segment.key), Theme.Font.assist, colors.text)
        label:SetPoint("TOPLEFT", self.frame, "TOPLEFT", cx + 16, -cy)
        label:SetSize(max(1, cellWidth - 16 - 96), rowHeight)
        local count = self:Text(FormatNumber(segment.value), Theme.Font.assist, colors.text, "RIGHT")
        count:SetPoint("TOPLEFT", self.frame, "TOPLEFT", cx + cellWidth - 96, -cy)
        count:SetSize(48, rowHeight)
        local percent = self:Text(string.format("%d%%", floor(segment.value / total * 100 + 0.5)), Theme.Font.meta, colors.muted, "RIGHT")
        percent:SetPoint("TOPLEFT", self.frame, "TOPLEFT", cx + cellWidth - 48, -cy)
        percent:SetSize(44, rowHeight)
    end
end

function Theme:CreateChartComposition(parent, opts)
    return NewChart(Composition, parent, opts, 320, 100)
end

---------------------------------------------------------------------------
-- Heatmap
---------------------------------------------------------------------------

local Heatmap = Class()

function Heatmap:CheckEmpty(data)
    return type(data.rows) ~= "table" or #data.rows == 0
end

function Heatmap:Render(data)
    local columns, rows = data.columns or {}, data.rows
    local chart, colors = Theme.Colors.chart, Theme.Colors
    local width = self:Size()
    local labelWidth = self.opts.labelWidth or 96
    local rowHeight = self.opts.rowHeight or 24
    local count = max(1, #columns)
    local cellWidth = max(1, (width - labelWidth) / count)
    local thresholds = self.opts.thresholds or DEFAULT_THRESHOLDS
    local inset = 1

    for index, label in ipairs(columns) do
        local header = self:Text(label, Theme.Font.meta, colors.muted, "CENTER")
        header:SetPoint("TOPLEFT", self.frame, "TOPLEFT", labelWidth + (index - 1) * cellWidth, 0)
        header:SetSize(cellWidth, rowHeight)
    end

    local totals = {}
    local y = rowHeight
    for _, row in ipairs(rows) do
        local label = self:Text(row.label, Theme.Font.assist, colors.text)
        label:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, -y)
        label:SetSize(labelWidth - Theme.Space.xxs, rowHeight)
        if row.span then
            self:Rect(labelWidth + inset, y + inset, cellWidth * count - inset * 2, rowHeight - inset * 2, colors.lineSoft, 0.25)
            local note = self:Text(row.spanNote or "", Theme.Font.meta, colors.muted, "CENTER")
            note:SetPoint("TOPLEFT", self.frame, "TOPLEFT", labelWidth, -y)
            note:SetSize(cellWidth * count, rowHeight)
        else
            local values, deltas = row.values or {}, row.deltas or {}
            for index = 1, count do
                local value = tonumber(values[index]) or 0
                totals[index] = (totals[index] or 0) + value
                local x = labelWidth + (index - 1) * cellWidth
                local level = Theme:GetChartHeatLevel(value, thresholds)
                local textColor = colors.muted
                if level > 0 then
                    -- Keep light digits legible over the middle ramp on a panel.
                    local alpha = forever and level == 3 and 0.45 or nil
                    self:Rect(x + inset, y + inset, cellWidth - inset * 2, rowHeight - inset * 2, chart["ramp" .. level], alpha)
                    textColor = level >= 4 and colors.bg or colors.text
                end
                local text = self:Text(FormatNumber(value), Theme.Font.assist, textColor, "CENTER")
                text:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
                text:SetSize(cellWidth, rowHeight)
                local delta = tonumber(deltas[index])
                if delta and delta > 0 then
                    local mark = self:Text("+" .. FormatNumber(delta), Theme.Font.meta - 2, forever and level > 0 and textColor or chart.up, "RIGHT")
                    mark:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", x + cellWidth - 2, -y - 1)
                end
            end
        end
        y = y + rowHeight
    end

    if data.totals then
        self:Rect(0, y, width, 1, colors.matrixLine)
        local label = self:Text(self.opts.totalLabel or Core:Text("CORE.CHART_TOTAL"), Theme.Font.assist, colors.muted)
        label:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, -y)
        label:SetSize(labelWidth - Theme.Space.xxs, rowHeight)
        for index = 1, count do
            local total = self:Text(FormatNumber(totals[index] or 0), Theme.Font.assist, colors.text, "CENTER")
            total:SetPoint("TOPLEFT", self.frame, "TOPLEFT", labelWidth + (index - 1) * cellWidth, -y)
            total:SetSize(cellWidth, rowHeight)
        end
        y = y + rowHeight
    end
    self.frame:SetHeight(self.opts.height or y)
end

function Theme:CreateChartHeatmap(parent, opts)
    return NewChart(Heatmap, parent, opts, 420, 160)
end

Core.Capabilities:Register("charts", 1)
