local _, Addon = ...

-- Aggregations for the pages: totals, growth, series, streak, composition,
-- heatmap and weapon bars. Pure reads over Index (account-owned appearances,
-- hide visuals excluded, temporary ownership excluded) and Journal (growth).
-- Results are fresh tables; the overview snapshot is memoized per
-- (index revision, journal revision, addon revision, day).
--
-- Install boundary: the journal only knows acquisitions after the baseline
-- (first index build). Days before the install day are never given counts:
-- series points before it carry beforeInstall = true and nil values, and a
-- previous period that started before install is flagged incomplete.
local Stats = {}
Addon.Stats = Stats

local DAY = 86400
Stats.SPARKLINE_DAYS = 90
Stats.RANGES = { ["7d"] = 7, ["30d"] = 30, ["90d"] = 90 }
Stats.MAX_SERIES_DAYS = 3660

local function DateTable(stamp) return Addon.Collection:DateTable(stamp) end
local function MakeTime(fields) return Addon.Collection:MakeTime(fields) end

-- Start of the local day containing stamp, shifted by offsetDays. Falls back
-- to UTC day arithmetic when the calendar helpers are unavailable.
local function DayStart(stamp, offsetDays)
    offsetDays = offsetDays or 0
    local t = DateTable(stamp)
    if t then
        local value = MakeTime({ year = t.year, month = t.month, day = t.day + offsetDays, hour = 0, min = 0, sec = 0 })
        if value then return value end
    end
    return stamp - stamp % DAY + offsetDays * DAY
end
Stats.DayStart = DayStart

local function MonthStart(stamp, offsetMonths)
    local t = DateTable(stamp)
    if t then
        local value = MakeTime({ year = t.year, month = t.month + (offsetMonths or 0), day = 1, hour = 0, min = 0, sec = 0 })
        if value then return value end
    end
    return nil
end

-- Local-calendar boundaries:
-- { now, today, yesterday, week (Monday), lastWeek, month, lastMonth, dayKey }.
-- Previous periods cover the same elapsed span ("to date") so deltas compare
-- like with like: yesterday up to the same clock time, last week up to the
-- same weekday offset, last month up to the same day-of-month offset.
function Stats:GetPeriods(now)
    now = now or Addon:Now()
    if not now then return nil end
    local t = DateTable(now)
    local today = DayStart(now)
    local wday = t and t.wday or (math.floor(today / DAY) + 4) % 7 + 1 -- 1970-01-01 was a Thursday
    local sinceMonday = (wday + 5) % 7
    local week = DayStart(now, -sinceMonday)
    local month = MonthStart(now, 0) or DayStart(now, -((t and t.day or 1) - 1))
    local lastMonth = MonthStart(now, -1) or (month - 30 * DAY)
    local elapsed = now - today
    local periods = {
        now = now, today = today, week = week, month = month,
        yesterday = DayStart(now, -1), lastWeek = DayStart(now, -sinceMonday - 7), lastMonth = lastMonth,
        dayKey = t and (t.year * 10000 + t.month * 100 + t.day) or math.floor(today / DAY),
    }
    periods.yesterdayEnd = math.min(periods.yesterday + elapsed, today)
    periods.lastWeekEnd = math.min(periods.lastWeek + (now - week), week)
    periods.lastMonthEnd = math.min(lastMonth + (now - month), month)
    return periods
end

-- Totals of permanently owned, non-hidden appearances:
-- { ready, total, armor, weapon, other, sources, temporary, unknown,
--   categoriesUnlocked, unavailableCategories }.
-- sources = permanently owned sources behind the counted appearances.
-- Before the index is ready: { ready = false } (show unknown, not zero).
function Stats:GetTotals()
    local Index, Catalog = Addon.Index, Addon.Catalog
    if not Index:IsReady() then return { ready = false } end
    local totals = { ready = true, total = 0, armor = 0, weapon = 0, other = 0, sources = 0, temporary = 0,
        unknown = 0, categoriesUnlocked = 0, unavailableCategories = 0 }
    for categoryID in pairs(Index:GetStatus().failedCategories) do
        totals.unavailableCategories = totals.unavailableCategories + 1
    end
    for _, categoryID in ipairs(Index:GetCategoryIDs()) do
        local counts = Index:GetCategoryCounts(categoryID)
        if counts then
            local group = Catalog:GetGroup(categoryID)
            totals[group] = (totals[group] or 0) + counts.owned
            totals.total = totals.total + counts.owned
            totals.sources = totals.sources + counts.sources
            totals.temporary = totals.temporary + counts.temporary
            totals.unknown = totals.unknown + counts.unknown
            if counts.owned > 0 then totals.categoriesUnlocked = totals.categoriesUnlocked + 1 end
        end
    end
    return totals
end

local function Counted(entry) return not entry.temporary end
local function IsNew(entry) return entry.newAppearance == true and not entry.temporary end

-- Growth from the journal (permanent entries only):
-- { ready, today, week, month, todaySources, weekSources, monthSources,
--   previous = { today, week, month } (nil when that period started before
--   install), delta = { today, week, month } (nil likewise), last }.
-- today/week/month count new appearances; *Sources count collected sources.
function Stats:GetGrowth(now)
    local periods = self:GetPeriods(now)
    local growth = { today = 0, week = 0, month = 0, todaySources = 0, weekSources = 0, monthSources = 0,
        previous = {}, delta = {} }
    if not periods then growth.ready = false; return growth end
    growth.ready = Addon.Journal:IsReady()
    local baseline = Addon.Journal:GetBaseline()
    local installDay = baseline and DayStart(baseline.at) or nil
    local previous = { today = 0, week = 0, month = 0 }
    Addon.Journal:ForEach(function(entry)
        if not Counted(entry) then return end
        local at, new = entry.at, IsNew(entry)
        if at >= periods.month then
            growth.monthSources = growth.monthSources + 1
            if new then growth.month = growth.month + 1 end
        end
        if at >= periods.week then
            growth.weekSources = growth.weekSources + 1
            if new then growth.week = growth.week + 1 end
        end
        if at >= periods.today then
            growth.todaySources = growth.todaySources + 1
            if new then growth.today = growth.today + 1 end
        end
        if new then
            if at >= periods.yesterday and at < periods.yesterdayEnd then previous.today = previous.today + 1 end
            if at >= periods.lastWeek and at < periods.lastWeekEnd then previous.week = previous.week + 1 end
            if at >= periods.lastMonth and at < periods.lastMonthEnd then previous.month = previous.month + 1 end
        end
        if not growth.last or at > growth.last then growth.last = at end
    end)
    -- Rolled-up days (Journal rollup) are disjoint from the entries, so the
    -- sums equal a full journal. A "to date" cut of a previous period that
    -- falls inside a rolled-up day with new appearances cannot be split
    -- (no clock times): that previous period is reported incomplete (nil),
    -- like one that started before install, never as an understated count.
    local partial = {}
    local cuts = { today = periods.yesterdayEnd, week = periods.lastWeekEnd, month = periods.lastMonthEnd }
    Addon.Journal:ForEachDay(function(day, n, s)
        if day >= periods.month then growth.monthSources, growth.month = growth.monthSources + s, growth.month + n end
        if day >= periods.week then growth.weekSources, growth.week = growth.weekSources + s, growth.week + n end
        if day >= periods.today then growth.todaySources, growth.today = growth.todaySources + s, growth.today + n end
        local dayEnd = DayStart(day, 1)
        if day >= periods.yesterday and dayEnd <= periods.yesterdayEnd then previous.today = previous.today + n end
        if day >= periods.lastWeek and dayEnd <= periods.lastWeekEnd then previous.week = previous.week + n end
        if day >= periods.lastMonth and dayEnd <= periods.lastMonthEnd then previous.month = previous.month + n end
        if n > 0 then
            for key, cut in pairs(cuts) do
                if day < cut and cut < dayEnd then partial[key] = true end
            end
        end
    end)
    local starts = { today = periods.yesterday, week = periods.lastWeek, month = periods.lastMonth }
    for key, start in pairs(starts) do
        if installDay and start >= installDay and not partial[key] then
            growth.previous[key] = previous[key]
            growth.delta[key] = growth[key] - previous[key]
        end
    end
    return growth
end

-- Consecutive local days with at least one new appearance, ending today (or
-- yesterday when today has none yet). { days, includesToday, lastDay }.
function Stats:GetStreak(now)
    local periods = self:GetPeriods(now)
    if not periods then return { days = 0, includesToday = false } end
    local days = {}
    Addon.Journal:ForEach(function(entry)
        if IsNew(entry) then days[DayStart(entry.at)] = true end
    end)
    -- Rolled-up days; a streak cannot reach into the folded `older` total
    -- (more than Store.MAX_DAILY_DAYS days of history back).
    Addon.Journal:ForEachDay(function(day, n) if n > 0 then days[day] = true end end)
    local includesToday = days[periods.today] == true
    local cursor = includesToday and periods.today or periods.yesterday
    local count, last = 0, nil
    while days[cursor] do
        count = count + 1
        last = last or cursor
        cursor = DayStart(cursor, -1)
    end
    return { days = count, includesToday = includesToday, lastDay = last }
end

-- Daily and cumulative series. range: "7d" | "30d" | "90d" | "all" or a
-- number of days. Returns
-- { range, days, installDay, anchored, points = { { dayStart, appearances,
--   sources, cumulative, beforeInstall }, ... } } oldest first.
-- "all" starts at the install day (baseline), or at the oldest kept rollup
-- day once older days were folded into journal.older (no per-day data
-- before it). Points before the install day have beforeInstall = true and
-- nil counts; points inside the folded span (only for explicit ranges longer
-- than Store.MAX_DAILY_DAYS) have folded = true and nil counts. cumulative
-- is the counted total at the end of that day: anchored to the live index
-- total when the index is ready (anchored = true), otherwise baseline +
-- journal (nil without a baseline).
function Stats:GetSeries(range, now)
    local periods = self:GetPeriods(now)
    if not periods then return nil, "time" end
    local Journal = Addon.Journal
    local baseline = Journal:GetBaseline()
    local installDay = baseline and DayStart(baseline.at) or nil
    local olderN, olderS = Journal:GetOlder()
    local coverage = installDay
    if (olderN > 0 or olderS > 0) and installDay then
        coverage = math.max(installDay, Journal:GetOldestDay() or installDay)
    end
    local days
    if range == "all" then
        if not installDay then return { range = range, days = 0, points = {} } end
        days = 1
        local cursor = coverage
        while cursor < periods.today and days < self.MAX_SERIES_DAYS do
            cursor = DayStart(cursor, 1); days = days + 1
        end
    else
        days = self.RANGES[range] or tonumber(range) or 30
        days = math.max(1, math.min(self.MAX_SERIES_DAYS, math.floor(days)))
    end
    local points, index = {}, {}
    for offset = days - 1, 0, -1 do
        local start = DayStart(periods.today, -offset)
        local before = installDay == nil or start < installDay
        local folded = not before and start < coverage
        local point = { dayStart = start, beforeInstall = before or nil, folded = folded or nil }
        if not before and not folded then point.appearances, point.sources = 0, 0 end
        points[#points + 1] = point
        index[start] = point
    end
    local first = points[1].dayStart
    local newAfter = {} -- new appearances on each day (for back-anchoring)
    local journalNew = Journal:GetRolledNewAfterBaseline()
    Journal:ForEach(function(entry)
        if not Counted(entry) then return end
        local new = IsNew(entry)
        if new and Journal:IsAfterBaseline(entry) then journalNew = journalNew + 1 end
        if entry.at < first then return end
        local day = DayStart(entry.at)
        local point = index[day]
        if point and point.appearances then
            point.sources = point.sources + 1
            if new then point.appearances = point.appearances + 1 end
        end
        if new then newAfter[day] = (newAfter[day] or 0) + 1 end
    end)
    Journal:ForEachDay(function(day, n, s)
        if day < first then return end
        local point = index[day]
        if point and point.appearances then
            point.sources, point.appearances = point.sources + s, point.appearances + n
        end
        newAfter[day] = (newAfter[day] or 0) + n
    end)
    -- Cumulative totals.
    local totals = self:GetTotals()
    local anchored = totals.ready == true
    local endTotal
    if anchored then endTotal = totals.total
    elseif baseline then endTotal = baseline.appearances + journalNew end
    if endTotal then
        local running = endTotal
        for position = #points, 1, -1 do
            local point = points[position]
            if point.beforeInstall or point.folded then break end
            point.cumulative = math.max(0, running)
            running = running - (newAfter[point.dayStart] or 0)
        end
    end
    return { range = range, days = days, installDay = installDay, coverageStart = coverage, anchored = anchored,
        points = points }
end

-- Compatibility shape for the status line / older callers:
-- { { dayStart, appearances, sources }, ... } for the last `days` days.
function Stats:GetTrend(days, now)
    local series = self:GetSeries(tonumber(days) or 30, now)
    return series and series.points or {}
end

-- 90-day cumulative sparkline:
-- { days = 90, leading, values = { cumulative, ... }, first, last, installDay }.
-- leading = number of days before install at the start of the window (no
-- values are fabricated for them); values covers the remaining days,
-- contiguous, oldest first. values is empty without a cumulative anchor.
function Stats:GetSparkline(now)
    local series = self:GetSeries(self.SPARKLINE_DAYS, now)
    if not series then return nil, "time" end
    local values, leading = {}, 0
    for _, point in ipairs(series.points) do
        if point.beforeInstall then leading = leading + 1
        elseif point.cumulative then values[#values + 1] = point.cumulative end
    end
    return { days = #series.points, leading = leading, values = values, first = values[1],
        last = values[#values], installDay = series.installDay }
end

-- Owned appearances by source type of their owned source:
-- { { sourceType, labelKey, count }, ... } descending; sourceType 0 = unknown.
function Stats:GetSourceComposition()
    local Index, Catalog = Addon.Index, Addon.Catalog
    local counts = {}
    if not Index:ForEachVisual(function(_, visual)
        if visual.s == "owned" and not visual.h then
            local key = visual.t or 0
            counts[key] = (counts[key] or 0) + 1
        end
    end) then return nil, "not-ready" end
    local list = {}
    for sourceType, count in pairs(counts) do
        list[#list + 1] = { sourceType = sourceType, count = count,
            labelKey = sourceType == 0 and "SOURCE.UNKNOWN" or Catalog:GetSourceTypeLabelKey(sourceType) }
    end
    table.sort(list, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.sourceType < b.sourceType end)
    return list
end

-- Owned armor-typed appearances by armor column:
-- { cloth, leather, mail, plate, other, unknown } plus common (back/shirt/tabard).
function Stats:GetArmorComposition()
    local Index, Catalog = Addon.Index, Addon.Catalog
    local result = { cloth = 0, leather = 0, mail = 0, plate = 0, other = 0, unknown = 0, common = 0 }
    if not Index:ForEachVisual(function(_, visual)
        if visual.s == "owned" and not visual.h then
            local kind = Catalog:GetKind(visual.c)
            if kind == "armorTyped" then
                local column = Catalog:GetArmorColumn(visual.a) or "unknown"
                result[column] = result[column] + 1
            elseif kind == "common" then result.common = result.common + 1 end
        end
    end) then return nil, "not-ready" end
    return result
end

-- Heatmap rows (Catalog:GetHeatmapRows order):
-- { { id, categoryID, labelKey, span, cells = { cloth = {count, week}, … ,
--     other = {…}, unknown = {…} } | nil, total = {count, week} }, ... }
-- span rows (back/shirt/tabard) carry only total.
function Stats:GetHeatmap(now)
    local Index, Catalog = Addon.Index, Addon.Catalog
    if not Index:IsReady() then return nil, "not-ready" end
    local rows, byCategory = Catalog:GetHeatmapRows(), {}
    for _, row in ipairs(rows) do
        row.total = { count = 0, week = 0 }
        if not row.span then
            row.cells = {}
            for _, column in ipairs(Catalog:GetArmorColumns()) do row.cells[column.id] = { count = 0, week = 0 } end
            row.cells.other, row.cells.unknown = { count = 0, week = 0 }, { count = 0, week = 0 }
        end
        byCategory[row.categoryID] = row
    end
    Index:ForEachVisual(function(_, visual)
        local row = byCategory[visual.c]
        if row and visual.s == "owned" and not visual.h then
            row.total.count = row.total.count + 1
            if row.cells then
                local cell = row.cells[Catalog:GetArmorColumn(visual.a) or "unknown"]
                cell.count = cell.count + 1
            end
        end
    end)
    local periods = self:GetPeriods(now)
    if periods then
        Addon.Journal:ForEach(function(entry)
            local row = byCategory[entry.categoryID]
            if row and IsNew(entry) and entry.at >= periods.week then
                row.total.week = row.total.week + 1
                if row.cells then
                    local cell = row.cells[Catalog:GetArmorColumn(entry.armorSubclass) or "unknown"]
                    cell.week = cell.week + 1
                end
            end
        end)
    end
    return rows
end

-- Weapon bars: { { categoryID, labelKey, kind, count, week, unavailable }, ... }
-- in catalog order, plus groups = { { id, labelKey, count }, ... }.
function Stats:GetWeaponBars(now)
    local Index, Catalog = Addon.Index, Addon.Catalog
    if not Index:IsReady() then return nil, "not-ready" end
    local bars, byCategory = {}, {}
    for _, entry in ipairs(Catalog:GetCategoriesByGroup("weapon")) do
        local bar = { categoryID = entry.id, labelKey = entry.labelKey, kind = entry.kind, count = 0, week = 0 }
        local counts = Index:GetCategoryCounts(entry.id)
        if counts then bar.count = counts.owned else bar.count, bar.unavailable = nil, true end
        bars[#bars + 1], byCategory[entry.id] = bar, bar
    end
    local periods = self:GetPeriods(now)
    if periods then
        Addon.Journal:ForEach(function(entry)
            local bar = byCategory[entry.categoryID]
            if bar and IsNew(entry) and entry.at >= periods.week then bar.week = bar.week + 1 end
        end)
    end
    local groups = {}
    for _, group in ipairs(Catalog:GetWeaponGroups()) do
        local count = 0
        for _, bar in ipairs(bars) do if bar.kind == group.id and bar.count then count = count + bar.count end end
        groups[#groups + 1] = { id = group.id, labelKey = group.labelKey, count = count }
    end
    return bars, groups
end

-- Per-category rows for the collection tree:
-- { { categoryID, labelKey, group, kind, owned, sources, temporary, unknown,
--     currentUsable, unavailable }, ... } in catalog order.
function Stats:GetCategoryRows()
    local Index, Catalog = Addon.Index, Addon.Catalog
    if not Index:IsReady() then return nil, "not-ready" end
    local rows = {}
    for _, entry in ipairs(Catalog:GetCategories()) do
        local counts = Index:GetCategoryCounts(entry.id)
        rows[#rows + 1] = { categoryID = entry.id, labelKey = entry.labelKey, group = entry.group, kind = entry.kind,
            owned = counts and counts.owned or nil, sources = counts and counts.sources or nil,
            temporary = counts and counts.temporary or nil,
            unknown = counts and counts.unknown or nil, currentUsable = counts and counts.currentUsable or nil,
            unavailable = counts == nil or nil }
    end
    return rows
end

-- Overview snapshot (everything the overview page renders), memoized.
-- { ready, revision, totals, growth, streak, series = { ["7d"], ["30d"],
--   all }, sparkline, sources, armor, heatmap, weapons, weaponGroups,
--   baseline }
function Stats:GetOverview(now)
    local periods = self:GetPeriods(now)
    local key = table.concat({ Addon.Index.revision, Addon.Journal:GetRevision(), Addon:GetRevision(),
        periods and periods.dayKey or 0 }, ":")
    -- 0.1.4: the cached snapshot is returned as is (read-only for callers);
    -- a deep copy per call was the main per-refresh garbage source.
    if self.cache and self.cacheKey == key and not now then return self.cache end
    local overview = { ready = Addon.Index:IsReady(), revision = Addon:GetRevision(), totals = self:GetTotals(),
        growth = self:GetGrowth(now), streak = self:GetStreak(now), baseline = Addon.Journal:GetBaseline(),
        series = { ["7d"] = self:GetSeries("7d", now), ["30d"] = self:GetSeries("30d", now),
            all = self:GetSeries("all", now) },
        sparkline = self:GetSparkline(now) }
    if overview.ready then
        overview.sources = self:GetSourceComposition()
        overview.armor = self:GetArmorComposition()
        overview.heatmap = self:GetHeatmap(now)
        overview.weapons, overview.weaponGroups = self:GetWeaponBars(now)
    end
    if not now then self.cache, self.cacheKey = overview, key end
    return overview
end
