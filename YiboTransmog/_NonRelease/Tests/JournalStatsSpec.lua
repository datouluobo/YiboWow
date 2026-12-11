-- YiboTransmog journal / stats / store spec: SOURCE_REMOVED revokes, the
-- pre-install bucket never gets dates, growth periods with previous-period
-- deltas, streak, daily + cumulative series (7d / 30d / all), 90-day
-- sparkline, weekly heatmap delta, store schema validation (unknown schema →
-- stop without writing) and the wrong-target guard.
-- Run from the repository root: lua YiboTransmog/_NonRelease/Tests/JournalStatsSpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")
local DAY = 86400

local function World()
    local w = M.NewWorld()
    M.AddAppearance(w, 1, 100, { { id = 1001, itemID = 501, subclassID = 2, owned = true } }, { usable = true })
    M.AddAppearance(w, 4, 200, { { id = 2001, itemID = 502, subclassID = 2, owned = true, equipLoc = "INVTYPE_CHEST" } })
    -- Not owned yet: collected during the specs.
    for index = 1, 12 do
        M.AddAppearance(w, 1, 300 + index, { { id = 3000 + index, itemID = 600 + index, subclassID = 4 } })
    end
    M.AddAppearance(w, 3, 400, { { id = 4001, itemID = 700, subclassID = 1, equipLoc = "INVTYPE_CLOAK" },
        { id = 4002, itemID = 701, subclassID = 1, equipLoc = "INVTYPE_CLOAK" } })
    M.AddAppearance(w, 13, 500, { { id = 5001, itemID = 800, classID = 2, subclassID = 0, equipLoc = "INVTYPE_WEAPON" } })
    return w
end

-- Boots at `install` (local time) and returns addon, world.
local function Install(install)
    local world = World()
    local addon = M.Boot(world, nil, { now = install })
    M.check(addon:Initialize(), "initialize")
    M.RunTimers()
    return addon, world
end

local function Collect(world, sourceID, at)
    M.now = at
    world.owned[sourceID] = true
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", sourceID)
end

-- 1. Pre-install bucket: a count, an install stamp, no dates.
do
    local install = M.At(2026, 12, 1, 20)
    local addon = Install(install)
    local bucket = addon.Journal:GetPreInstall()
    M.equal(bucket.appearances, 2, "pre-install bucket holds the owned appearances")
    M.equal(bucket.installedAt, install, "bucket carries the install stamp only")
    M.equal(addon.Journal:GetCount(), 0, "no journal entries fabricated for pre-install items")
    local series = addon.Stats:GetSeries("7d", install + 3600)
    local before = 0
    for _, point in ipairs(series.points) do
        if point.beforeInstall then
            before = before + 1
            M.check(point.appearances == nil and point.cumulative == nil, "pre-install day has no fabricated value")
        end
    end
    M.equal(before, 6, "six of seven days lie before install")
    M.equal(series.points[7].cumulative, 2, "install day cumulative = baseline")
    M.equal(series.points[7].appearances, 0, "install day has zero new appearances")
    local all = addon.Stats:GetSeries("all", install + 3600)
    M.equal(all.days, 1, "'all' starts at the install day")
    -- The baseline is frozen once.
    addon.Index:Build("manual"); M.RunTimers()
    M.equal(addon.Journal:GetBaseline().at, install, "baseline not moved by rebuild")
    local growth = addon.Stats:GetGrowth(install + 3600)
    M.check(growth.previous.today == nil and growth.delta.today == nil, "no previous-day delta before install")
    M.check(growth.previous.week == nil and growth.previous.month == nil, "no previous week/month before install")
end

-- 2. Collection added during the first build is not counted twice.
do
    local world = World()
    local install = M.At(2026, 12, 1, 20)
    local addon = M.Boot(world, nil, { now = install, loggedIn = false })
    M.check(addon:Initialize(), "initialize before login")
    -- Native event before the index exists.
    Collect(world, 3001, install)
    local entry = addon.Journal:List()[1]
    M.check(entry and entry.newAppearance == true, "pre-build add journaled via native check")
    M.FireEvent("PLAYER_ENTERING_WORLD")
    M.RunTimers()
    M.equal(addon.Journal:GetBaseline().appearances, 3, "baseline includes the item collected during build")
    M.equal(addon.Journal:GetPreInstall().appearances, 2, "pre-install bucket excludes the dated entry")
    local series = addon.Stats:GetSeries("7d", install + 60)
    M.equal(series.points[7].cumulative, 3, "cumulative anchored to the live total, not baseline + journal")
end

-- 3. Journal revoke on SOURCE_REMOVED.
do
    local install = M.At(2026, 12, 1, 9)
    local addon, world = Install(install)
    Collect(world, 4001, install + 3600)
    Collect(world, 4002, install + 7200)
    local list = addon.Journal:List()
    M.equal(#list, 2, "two sources journaled")
    M.check(list[2].newAppearance == true and list[1].newAppearance == false, "first source is the new appearance")
    -- Refund the first: appearance still owned through the second, the flag moves.
    world.owned[4001] = nil
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_REMOVED", 4001)
    list = addon.Journal:List()
    M.equal(#list, 1, "refunded entry revoked")
    M.check(list[1].sourceID == 4002 and list[1].newAppearance == true, "new-appearance flag handed to the remaining source")
    M.equal(addon.Stats:GetGrowth(install + 8000).today, 1, "appearance still counted once today")
    -- Refund the second: no live entries, no negative growth.
    world.owned[4002] = nil
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_REMOVED", 4002)
    M.equal(addon.Journal:GetCount(), 0, "second refund revoked")
    local growth = addon.Stats:GetGrowth(install + 8000)
    M.equal(growth.today, 0, "growth back to zero, never negative")
    M.equal(addon.Stats:GetTotals().total, 2, "total back to baseline")
    -- Removal of a source never journaled (pre-install) does nothing.
    world.owned[1001] = nil
    M.check(not addon.Journal:RecordRemoved(1001, false), "pre-install removal does not touch the journal")
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_REMOVED", 1001)
    M.equal(addon.Journal:GetPreInstall().appearances, 2, "pre-install bucket keeps its frozen count")
    M.equal(addon.Stats:GetTotals().total, 1, "live total follows native state")
    -- Duplicate ADDED is ignored.
    Collect(world, 3001, install + 9000)
    Collect(world, 3001, install + 9001)
    M.equal(addon.Journal:GetCount(), 1, "duplicate ADDED ignored")
end

-- 4. Periods, previous-period deltas, streak, series and heatmap delta.
do
    -- Install on Monday 2026-11-02; today = Thursday 2026-12-10 15:00.
    local install = M.At(2026, 11, 2, 10)
    local addon, world = Install(install)
    local plan = {
        { 3001, M.At(2026, 11, 3, 12) },   -- previous month (before install day? no: Nov 3 > Nov 2)
        { 3002, M.At(2026, 11, 9, 12) },   -- previous month
        { 3003, M.At(2026, 12, 1, 9) },    -- this month; last week (Tue, inside the same-span cut)
        { 3004, M.At(2026, 12, 2, 9) },    -- last week (Wed, inside the cut)
        { 3005, M.At(2026, 12, 4, 9) },    -- last week (Fri, after the Thu 15:00 cut)
        { 3006, M.At(2026, 12, 7, 9) },    -- this week (Mon)
        { 3007, M.At(2026, 12, 8, 9) },    -- Tue
        { 3008, M.At(2026, 12, 9, 9) },    -- yesterday 09:00 (inside the 15:00 cut)
        { 3009, M.At(2026, 12, 9, 20) },   -- yesterday 20:00 (after the cut)
        { 3010, M.At(2026, 12, 10, 8) },   -- today
        { 3011, M.At(2026, 12, 10, 9) },   -- today
        { 4001, M.At(2026, 12, 10, 10) },  -- today, back (span row)
        { 5001, M.At(2026, 12, 10, 11) },  -- today, weapon
    }
    for _, step in ipairs(plan) do Collect(world, step[1], step[2]) end
    local now = M.At(2026, 12, 10, 15)
    local p = addon.Stats:GetPeriods(now)
    M.equal(p.today, M.At(2026, 12, 10, 0), "today starts at local midnight")
    M.equal(p.week, M.At(2026, 12, 7, 0), "week starts Monday")
    M.equal(p.month, M.At(2026, 12, 1, 0), "month starts on the 1st")
    M.equal(p.lastWeek, M.At(2026, 11, 30, 0), "last week starts the previous Monday")
    M.equal(p.lastMonth, M.At(2026, 11, 1, 0), "last month starts on the previous 1st")
    local g = addon.Stats:GetGrowth(now)
    M.equal(g.today, 4, "today")
    M.equal(g.week, 8, "this week (Mon–Thu)")
    M.equal(g.month, 11, "this month")
    M.equal(g.todaySources, 4, "today sources")
    M.equal(g.previous.today, 1, "yesterday up to 15:00 only")
    M.equal(g.delta.today, 3, "today delta")
    M.equal(g.previous.week, 2, "last week Mon–Thu 15:00 (Tue, Wed)")
    M.equal(g.delta.week, 6, "week delta")
    -- Previous month (Nov 1 …) started before the Nov 2 install: incomplete,
    -- so no comparison is offered rather than an understated one.
    M.check(g.previous.month == nil and g.delta.month == nil, "previous month before install → no delta")
    -- Streak: Dec 7, 8, 9, 10 consecutive; Dec 6 empty.
    local streak = addon.Stats:GetStreak(now)
    M.equal(streak.days, 4, "streak of four days")
    M.check(streak.includesToday, "streak includes today")
    local tomorrowMorning = M.At(2026, 12, 11, 7)
    local s2 = addon.Stats:GetStreak(tomorrowMorning)
    M.check(s2.days == 4 and not s2.includesToday, "streak survives until the day ends without a new item")
    M.equal(addon.Stats:GetStreak(M.At(2026, 12, 12, 7)).days, 0, "a missed day breaks the streak")
    -- Series.
    local s7 = addon.Stats:GetSeries("7d", now)
    M.equal(#s7.points, 7, "7-day series has seven points")
    M.equal(s7.points[1].dayStart, M.At(2026, 12, 4, 0), "7-day series starts six days back")
    M.equal(s7.points[7].appearances, 4, "today's bar")
    M.equal(s7.points[6].appearances, 2, "yesterday's bar")
    M.equal(s7.points[7].cumulative, addon.Stats:GetTotals().total, "last cumulative equals the live total")
    M.equal(s7.points[7].cumulative, 15, "2 baseline + 13 collected")
    M.equal(s7.points[6].cumulative, 11, "yesterday's cumulative")
    M.equal(s7.points[2].cumulative, 7, "Dec 5 cumulative (unchanged since Dec 4)")
    M.check(s7.anchored, "series anchored to the index")
    local s30 = addon.Stats:GetSeries("30d", now)
    M.equal(#s30.points, 30, "30-day series has thirty points")
    local sum = 0
    for _, point in ipairs(s30.points) do sum = sum + (point.appearances or 0) end
    M.equal(sum, 11, "30 days (Nov 11 – Dec 10) hold the December items only")
    local all = addon.Stats:GetSeries("all", now)
    M.equal(all.points[1].dayStart, M.At(2026, 11, 2, 0), "'all' starts at install day")
    M.equal(all.points[1].cumulative, 2, "install-day cumulative = baseline")
    M.equal(#all.points, 39, "Nov 2 … Dec 10 inclusive")
    local spark = addon.Stats:GetSparkline(now)
    M.equal(spark.days, 90, "sparkline spans 90 days")
    M.equal(spark.leading, 90 - 39, "days before install are leading gaps, not zeros")
    M.equal(#spark.values, 39, "sparkline values only after install")
    M.equal(spark.first, 2, "sparkline starts at baseline"); M.equal(spark.last, 15, "sparkline ends at total")
    -- Heatmap weekly delta and weapon week.
    local rows = {}
    for _, row in ipairs(addon.Stats:GetHeatmap(now)) do rows[row.id] = row end
    M.equal(rows.head.cells.plate.week, 6, "head × plate this week (3006–3011)")
    M.equal(rows.head.cells.leather.week, 0, "head × leather this week")
    M.equal(rows.back.total.week, 1, "back span row weekly delta")
    M.equal(rows.head.total.count, 12, "head total count")
    local bars = addon.Stats:GetWeaponBars(now)
    for _, bar in ipairs(bars) do
        if bar.categoryID == 13 then M.check(bar.count == 1 and bar.week == 1, "weapon bar week") end
    end
    -- Overview carries everything the page needs and is a copy.
    M.now = now
    local overview = addon.Stats:GetOverview()
    for _, key in ipairs({ "totals", "growth", "streak", "series", "sparkline", "sources", "armor", "heatmap",
        "weapons", "weaponGroups", "baseline" }) do
        M.check(overview[key] ~= nil, "overview." .. key)
    end
    M.check(overview.series["7d"] and overview.series["30d"] and overview.series.all, "overview series ranges")
    -- 0.1.4: the cached overview is shared read-only (no per-call deep copy).
    M.check(addon.Stats:GetOverview() == overview, "overview reuses the cached snapshot")
    M.equal(overview.totals.total, 15, "overview totals")
    -- Memo invalidates on journal change.
    Collect(world, 3012, now + 60)
    M.equal(addon.Stats:GetOverview().growth.today, 5, "overview memo refreshed after a new entry")
end

-- 5. Store: schema validation and wrong-target guard.
do
    -- Unknown (newer) schema: stop, keep data untouched, nothing registered.
    local newer = { schema = 7, keep = "me" }
    local addon, core = M.Boot(World(), nil, { db = newer })
    M.check(not addon:Initialize(), "newer schema refused")
    M.check(_G.YiboTransmogForeverDB == newer and newer.schema == 7 and newer.keep == "me" and newer.journal == nil,
        "newer schema left untouched")
    M.check(core.registered.YiboTransmog == nil and next(core.owners) == nil, "no registration after store refusal")
    M.check(addon.Index:GetStatus().state == "idle", "no index build after store refusal")
    M.check(M.printed[1] and M.printed[1]:find("newer", 1, true), "diagnostic names the reason")
    -- Older schema without a migration step: stop, untouched.
    local older = { schema = 0 }
    addon = M.Boot(World(), nil, { db = older })
    M.check(not addon:Initialize() and older.schema == 0, "schema 0 refused and untouched")
    -- Non-table save.
    _G.YiboTransmogForeverDB = nil
    addon = M.Boot(World(), nil, { db = "corrupt" })
    M.check(not addon:Initialize() and _G.YiboTransmogForeverDB == "corrupt", "non-table save untouched")
    -- Schema-current but corrupted parts.
    local base = M.Boot(World()); base:Initialize()
    local good = M.DeepCopy(_G.YiboTransmogForeverDB)
    local cases = {
        { "journal entry", function(db) db.journal.entries[1] = { id = 1, sourceID = "x", at = 1 } end },
        { "journal nextID", function(db) db.journal.nextID = 0 end },
        { "journal sparse", function(db) db.journal.entries[3] = { id = 1, sourceID = 1, at = 1 } end },
        { "baseline", function(db) db.journal.baseline = { at = -1, appearances = 1 } end },
        { "usage key", function(db) db.usage[5] = good.usage["Player-1-0001"] end },
        { "usage row", function(db) db.usage["Player-1-0001"].usable = -1 end },
        { "indexMeta", function(db) db.indexMeta.signature = { a = 1 } end },
        { "scope target", function(db) db.clientScope.target = "Mists" end },
        { "scope project", function(db) db.clientScope.projectID = 2 end },
        { "settings", function(db) db.settings = 1 end },
    }
    for _, case in ipairs(cases) do
        local db = M.DeepCopy(good)
        case[2](db)
        local snapshot = M.DeepCopy(db)
        local a = M.Boot(World(), nil, { db = db })
        M.check(not a:Initialize(), "corrupt " .. case[1] .. " refused")
        M.check(_G.YiboTransmogForeverDB == db and a.Store.db == nil, "corrupt " .. case[1] .. " not adopted")
        local same = true
        for key in pairs(snapshot) do if type(snapshot[key]) ~= type(db[key]) then same = false end end
        M.check(same and db.schema == snapshot.schema, "corrupt " .. case[1] .. " not rewritten")
    end
    -- Migration runs on a copy: a failing step leaves the save untouched.
    local addonM = M.Boot(World(), nil, { db = { schema = 1 } })
    addonM.Store.SCHEMA = 2
    addonM.Store.MIGRATIONS[1] = function(db) db.partial = true; return false end
    local legacy = { schema = 1, clientScope = { target = "Forever", projectID = 18 } }
    _G.YiboTransmogForeverDB = legacy
    M.check(not addonM.Store:Initialize(), "failing migration refused")
    M.check(legacy.partial == nil and legacy.schema == 1, "failed migration wrote nothing to the save")
    -- Successful migration replaces the save only after validation.
    addonM.Store.MIGRATIONS[1] = function(db)
        db.settings, db.journal, db.usage, db.indexMeta = {}, { entries = {}, nextID = 1 }, {}, {}
        return true
    end
    _G.YiboTransmogForeverDB = legacy
    addonM.Store.SCHEMA = 2
    addonM.Store.Validate = function(_, db) return db.schema == 2 end
    M.check(addonM.Store:Initialize(), "successful migration adopted")
    M.check(_G.YiboTransmogForeverDB ~= legacy and _G.YiboTransmogForeverDB.schema == 2 and legacy.schema == 1,
        "migrated copy published, original untouched")
end

-- 6. Wrong target: nothing written, no events, no slash side effects.
do
    local world = World()
    local addon, core = M.Boot(world, nil, { projectID = 2 })
    M.FireEvent("ADDON_LOADED", "YiboTransmog")
    core:Fire("CORE_READY")
    M.FireEvent("PLAYER_LOGIN")
    M.check(not addon.initialized, "wrong target never initializes")
    M.check(_G.YiboTransmogForeverDB == nil, "wrong target never creates the save")
    M.equal(core.registered.YiboTransmog, nil, "wrong target never registers with Core")
    M.check(addon.Index:GetStatus().state == "idle" and world.calls.has == 0, "wrong target never scans")
    local frame = M.frames[1]
    M.check(not frame.events.TRANSMOG_COLLECTION_SOURCE_ADDED, "wrong target registers no collection events")
    M.equal(#M.printed, 1, "one wrong-client diagnostic")
    M.printed = {}
    _G.SlashCmdList.YIBOTRANSMOG("rebuild")
    M.check(#M.printed == 1 and M.printed[1]:find("无限服", 1, true), "slash on wrong target only explains")
    M.check(addon.Index:GetStatus().state == "idle", "slash on wrong target does not build")
    -- Existing save on the wrong target is not touched either.
    local saved = { schema = 1, clientScope = { target = "Forever", projectID = 18 }, settings = {},
        journal = { entries = {}, nextID = 1 }, usage = {}, indexMeta = {} }
    local addon2 = M.Boot(World(), nil, { projectID = 2, db = saved })
    addon2:Initialize()
    M.check(addon2.Store.db == nil and saved.journal.baseline == nil, "existing save untouched on wrong target")
end

-- 7. Core never ready: one upgrade hint at PLAYER_LOGIN, no writes.
do
    local addon, core = M.Boot(World(), { initialized = false })
    M.FireEvent("ADDON_LOADED", "YiboTransmog")
    M.equal(#M.printed, 0, "silent while Core may still initialize")
    M.FireEvent("PLAYER_LOGIN")
    M.equal(#M.printed, 1, "one hint at login when Core never became ready")
    M.check(_G.YiboTransmogForeverDB == nil, "no save without Core")
    M.FireEvent("PLAYER_LOGIN")
    M.equal(#M.printed, 1, "hint not repeated")
    core.IsInitialized = function() return true end
    core:Fire("CORE_READY")
    M.check(addon.initialized, "late CORE_READY still initializes")
end

M.finish("JournalStatsSpec")
