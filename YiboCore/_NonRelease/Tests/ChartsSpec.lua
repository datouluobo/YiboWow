-- Offline contract for `charts:1` (2026-12-10): chart category registry and
-- the six Core chart widgets.  Every widget reuses pooled regions across
-- SetData calls and shows opts.emptyText when there is nothing to draw.
-- Run from the repository root:
--   lua YiboCore/_NonRelease/Tests/ChartsSpec.lua
local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local failures, checks = {}, 0
local function Check(value, label)
    checks = checks + 1
    if not value then failures[#failures + 1] = label end
    return value
end

local function SameColor(color, r, g, b, a)
    return r == color[1] and g == color[2] and b == color[3] and a == (color[4] or 1)
end

local function Range(count, step)
    local list = {}
    for index = 1, count do list[index] = index * (step or 1) end
    return list
end

local function Rows(count)
    local rows = {}
    for index = 1, count do rows[index] = { label = "Row " .. index, value = index - 1 } end
    return rows
end

local function Segments(count)
    local list = {}
    for index = 1, count do list[index] = { key = index, label = "S" .. index, value = 10 + index } end
    return list
end

local function HeatRows(rowCount, columnCount)
    local rows = {}
    for row = 1, rowCount do
        local values, deltas = {}, {}
        for column = 1, columnCount do values[column] = (row * column) % 20; deltas[column] = column % 2 end
        rows[row] = { label = "R" .. row, values = values, deltas = deltas }
    end
    rows[#rows + 1] = { label = "Span", span = true, spanNote = "n/a" }
    return rows
end

for _, client in ipairs({ "Mists", "Forever", "Retail" }) do
    local manifest = ({ Mists = "YiboCore_Mists.toc", Forever = "YiboCore_Forever.toc", Retail = "YiboCore_Mainline.toc" })[client]
    local result = Harness.Boot({ client = client, coreRoot = "YiboCore", coreManifest = manifest })
    local env, Core = result.env, result.Core
    local Theme = Core.UITheme
    local chart = Theme.Colors.chart
    local label = client .. ": "

    -- Registry.
    for key, slot in pairs({ [2] = "c1", [4] = "c2", [3] = "c3", [8] = "c4", [1] = "c5", [7] = "c6", [10] = "c7", unknown = "unknown" }) do
        Check(SameColor(chart[slot], Theme:GetChartCategoryColor("transmog-source", key)),
            label .. "transmog-source " .. tostring(key) .. " -> " .. slot)
    end
    Check(SameColor(chart.unknown, Theme:GetChartCategoryColor("transmog-source", 99)), label .. "unregistered key -> unknown")
    Check(SameColor(chart.unknown, Theme:GetChartCategoryColor("no-domain", 2)), label .. "unknown domain -> unknown")
    Theme:RegisterChartCategory("spec", "alpha", "c8")
    Check(SameColor(chart.c8, Theme:GetChartCategoryColor("spec", "alpha")), label .. "registered custom key")
    Check(Theme:GetChartHeatLevel(0) == 0 and Theme:GetChartHeatLevel(2) == 1 and Theme:GetChartHeatLevel(3) == 2
        and Theme:GetChartHeatLevel(12) == 4 and Theme:GetChartHeatLevel(30) == 5, label .. "heat levels follow default thresholds")

    local parent = env.CreateFrame("Frame", nil, env.UIParent)
    local cases = {
        { name = "KPI", create = "CreateChartKPI",
          big = { title = "Collected", value = 120, delta = { value = 5, label = "week" }, lines = { "a", "b", "c" } },
          small = { title = "Collected", value = 3, delta = { value = -2 } },
          empty = {} },
        { name = "Sparkline", create = "CreateChartSparkline",
          big = { values = Range(30) }, small = { values = { 1, 4, 2 } }, empty = { values = {} } },
        { name = "BarList", create = "CreateChartBarList",
          big = { rows = Rows(12), columns = 2 }, small = { rows = Rows(3) }, empty = { rows = {} } },
        { name = "ColumnLine", create = "CreateChartColumnLine",
          big = { columns = Range(20), line = Range(20, 3), xLabels = { { index = 1, text = "W1" }, { index = 20, text = "W20" } }, highlightLast = true },
          small = { columns = { 2, 5 }, line = { 2, 7 } }, empty = { columns = {} } },
        { name = "Composition", create = "CreateChartComposition",
          big = { domain = "transmog-source", segments = Segments(9) },
          small = { domain = "transmog-source", segments = Segments(2) }, empty = { segments = {} } },
        { name = "Heatmap", create = "CreateChartHeatmap",
          big = { columns = { "A", "B", "C", "D", "E", "F" }, rows = HeatRows(8, 6), totals = true },
          small = { columns = { "A", "B" }, rows = HeatRows(1, 2) }, empty = { columns = { "A" }, rows = {} } },
    }

    for _, case in ipairs(cases) do
        local name = label .. case.name .. ": "
        Check(type(Theme[case.create]) == "function", name .. "constructor exists")
        local widget = Theme[case.create](Theme, parent, { emptyText = "Nothing yet" })
        Check(widget:GetFrame() ~= nil, name .. "GetFrame")
        widget:SetData(case.big)
        local bigCount = widget:GetRegionCount()
        Check(bigCount > 0 and not widget.emptyText:IsShown(), name .. "big data draws regions, no empty text")
        widget:SetData(case.small)
        local smallUsed = widget:GetUsedRegionCount()
        Check(widget:GetRegionCount() == bigCount and smallUsed <= bigCount, name .. "smaller data reuses pool")
        widget:SetData(case.big)
        Check(widget:GetRegionCount() == bigCount, name .. "repeat big data does not grow pool")
        for _ = 1, 5 do widget:SetData(case.small); widget:SetData(case.big) end
        Check(widget:GetRegionCount() == bigCount, name .. "alternating refreshes do not leak")
        widget:SetData(case.empty)
        Check(widget.emptyText:IsShown() and widget.emptyText:GetText() == "Nothing yet", name .. "empty data shows empty text")
        Check(widget:GetUsedRegionCount() == 0, name .. "empty data hides all pooled regions")
        local anyShown = false
        for _, pool in pairs(widget.pools) do
            for _, item in ipairs(pool.items) do if item.shown then anyShown = true end end
        end
        Check(not anyShown, name .. "no stale region remains visible")
        widget:SetData(case.small)
        Check(not widget.emptyText:IsShown(), name .. "data hides empty text again")
        case.widget = widget
    end

    -- KPI delta formatting and colors.
    local kpi = cases[1].widget
    kpi:SetData({ title = "T", value = 1, delta = { value = 4 } })
    Check(kpi.deltaText:GetText():find("↑ +4", 1, true) == 1 and kpi.deltaText.textColor[1] == chart.up[1], label .. "positive delta up arrow and color")
    kpi:SetData({ title = "T", value = 1, delta = { value = -3 } })
    Check(kpi.deltaText:GetText():find("↓ -3", 1, true) == 1 and kpi.deltaText.textColor[1] == chart.down[1], label .. "negative delta down arrow and color")
    kpi:SetData({ title = "T", value = 1, delta = { value = 0 } })
    Check(kpi.deltaText:GetText() == "±0" and kpi.deltaText.textColor[1] == Theme.Colors.muted[1], label .. "zero delta muted")
    Check(kpi:GetSparklineHost() == kpi:GetSparklineHost(), label .. "sparkline host is stable")

    -- Composition merges the tail into "other".
    local composition = cases[5].widget
    composition:SetData({ domain = "transmog-source", segments = Segments(9) })
    local segments = composition:GetSegments()
    local total = 0
    for _, segment in ipairs(segments) do total = total + segment.value end
    Check(#segments == 6 and segments[6].key == "other" and total == 9 * 10 + 45, label .. "composition merges >6 segments into other")

    Check(#env.TEST_ERRORS == 0, label .. "no Lua errors")
end

for _, failure in ipairs(failures) do print("  FAIL " .. failure) end
print(string.format("ChartsSpec: %d checks, %d failed", checks, #failures))
os.exit(#failures == 0 and 0 or 1)
