-- YiboTransmog long-term memory spec: journal rollup (detailed entries capped
-- at Store.MAX_JOURNAL, older days rolled into journal.daily, days past
-- Store.MAX_DAILY_DAYS folded into journal.older), Stats parity with an
-- unbounded journal, old-save loading, owned-visual save without churn,
-- bounded session caches and steady-state memory growth.
-- Run from the repository root: lua YiboTransmog/_NonRelease/Tests/MemorySpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local BATCH, SPAN_DAYS = 5000, 600

local function World()
    local w = M.NewWorld()
    M.AddAppearance(w, 1, 100, { { id = 1001, itemID = 501, subclassID = 2, owned = true } }, { usable = true })
    M.AddAppearance(w, 4, 200, { { id = 2001, itemID = 502, subclassID = 2, owned = true, equipLoc = "INVTYPE_CHEST" } })
    M.AddAppearance(w, 1, 300, { { id = 3001, itemID = 601, subclassID = 4 } })
    return w
end

local INSTALL = M.At(2025, 1, 6, 10)

local function Install(maxJournal)
    local addon = M.Boot(World(), nil, { now = INSTALL })
    M.check(addon:Initialize(), "initialize")
    M.RunTimers()
    if maxJournal then addon.Store.MAX_JOURNAL = maxJournal end
    return addon
end

-- Day of the collection with ordinal i (1-based) within its batch; every
-- 45th day stays empty so streaks end inside the covered window.
local function DayOf(i)
    local day = math.floor((i - 1) * SPAN_DAYS / BATCH)
    if day % 45 == 44 then day = day + 1 end
    return day
end

local function StampOf(batch, i)
    local day = (batch - 1) * SPAN_DAYS + DayOf(i)
    local t = os.date("*t", INSTALL)
    return os.time({ year = t.year, month = t.month, day = t.day + 1 + day, hour = 8 + (i % 13), min = i % 60, sec = 0 })
end

-- Deterministic mix: two of three sources are new appearances, every 17th is
-- temporary (refund window, never counted), every 50th is refunded at once.
local function RunBatch(addon, batch)
    local base = (batch - 1) * BATCH
    for i = 1, BATCH do
        local n = base + i
        M.now = StampOf(batch, i)
        local visualID = (n % 3 == 0) and (100000 + n - 1) or (100000 + n)
        local change = { sourceID = 200000 + n, visualID = visualID, categoryID = 1, itemID = 300000 + n,
            conditional = (n % 17 == 0) or nil, via = "event" }
        addon.Journal:RecordAdded(change, n % 3 ~= 0)
        if n % 50 == 0 then addon.Journal:RecordRemoved(200000 + n, false) end
    end
end

local function DailyDays(addon)
    local days = 0
    for _ in pairs(addon.Store:GetJournal().daily or {}) do days = days + 1 end
    return days
end

-- Stats snapshot at `now` for both cumulative modes.
local function Snapshot(addon, now, anchoredTotal)
    local stats = addon.Stats
    local realTotals = stats.GetTotals
    if anchoredTotal then
        stats.GetTotals = function() return { ready = true, total = anchoredTotal } end
    else
        stats.GetTotals = function() return { ready = false } end
    end
    local result = { growth = stats:GetGrowth(now), streak = stats:GetStreak(now),
        s7 = stats:GetSeries("7d", now), s30 = stats:GetSeries("30d", now), all = stats:GetSeries("all", now) }
    stats.GetTotals = realTotals
    return result
end

local GROWTH_KEYS = { "today", "week", "month", "todaySources", "weekSources", "monthSources" }

-- allowPartial: a previous period whose "to date" cut falls inside a
-- rolled-up day is not covered at clock resolution; the bounded run must
-- then report it incomplete (nil), never a different number.
local function CompareGrowth(label, bounded, full, allowPartial)
    for _, key in ipairs(GROWTH_KEYS) do
        M.equal(bounded.growth[key], full.growth[key], label .. " growth." .. key)
    end
    for _, key in ipairs({ "today", "week", "month" }) do
        local b = bounded.growth.previous[key]
        if allowPartial and b == nil and full.growth.previous[key] ~= nil then
            M.check(bounded.growth.delta[key] == nil, label .. " partial previous." .. key .. " reported incomplete")
        else
            M.equal(b, full.growth.previous[key], label .. " growth.previous." .. key)
            M.equal(bounded.growth.delta[key], full.growth.delta[key], label .. " growth.delta." .. key)
        end
    end
    M.equal(bounded.streak.days, full.streak.days, label .. " streak.days")
    M.equal(bounded.streak.lastDay, full.streak.lastDay, label .. " streak.lastDay")
    M.equal(bounded.streak.includesToday, full.streak.includesToday, label .. " streak.includesToday")
end

-- Points of `bounded` must equal the points of `full` with the same day.
local function ComparePoints(label, bounded, full)
    local byDay = {}
    for _, point in ipairs(full.points) do byDay[point.dayStart] = point end
    local mismatches, compared = 0, 0
    for _, point in ipairs(bounded.points) do
        local other = byDay[point.dayStart]
        compared = compared + 1
        if not other or point.appearances ~= other.appearances or point.sources ~= other.sources
            or point.cumulative ~= other.cumulative or point.cumulative == nil then
            mismatches = mismatches + 1
        end
    end
    M.check(compared > 0, label .. " has points")
    M.equal(mismatches, 0, label .. " points equal the unbounded run (" .. compared .. " days)")
end

local function CompareAll(label, bounded, full, allowPartial)
    CompareGrowth(label, bounded, full, allowPartial)
    ComparePoints(label .. " 7d", bounded.s7, full.s7)
    ComparePoints(label .. " 30d", bounded.s30, full.s30)
    ComparePoints(label .. " all", bounded.all, full.all)
    M.equal(#bounded.s7.points, 7, label .. " 7d length"); M.equal(#bounded.s30.points, 30, label .. " 30d length")
end

local function NowAfter(batch) return StampOf(batch, BATCH) + 3600 end

-- 1. Parallel runs: bounded (Store caps) and unbounded (MAX_JOURNAL huge).
local full = Install(1e9)
RunBatch(full, 1)
local fullSnaps = { Snapshot(full, NowAfter(1), 50000), Snapshot(full, NowAfter(1)),
    Snapshot(full, NowAfter(1) + 2 * 86400, 50000) }
local fullDays = #fullSnaps[1].all.points

local addon = Install()
RunBatch(addon, 1)
local journal = addon.Store:GetJournal()
M.equal(addon.Store.MAX_JOURNAL, 2000, "detailed journal cap")
M.check(#journal.entries <= 2000, "detailed entries <= 2000 (" .. #journal.entries .. ")")
M.check(#journal.entries >= 1900, "trimming keeps most of the cap (" .. #journal.entries .. ")")
M.check(DailyDays(addon) > 0 and DailyDays(addon) <= 400, "daily rollup <= 400 days (" .. DailyDays(addon) .. ")")
M.check(journal.trimmed == nil, "legacy trimmed counter not written")
M.check(addon.Store:Validate(addon.Store.db), "bounded save validates")
CompareAll("batch1 anchored", Snapshot(addon, NowAfter(1), 50000), fullSnaps[1])
CompareAll("batch1 unanchored", Snapshot(addon, NowAfter(1)), fullSnaps[2])
CompareAll("batch1 +2 days", Snapshot(addon, NowAfter(1) + 2 * 86400, 50000), fullSnaps[3])
M.equal(#Snapshot(addon, NowAfter(1)).all.points, fullDays, "'all' still starts at install before any fold")
M.check(Snapshot(addon, NowAfter(1)).streak.days > 1, "streak spans several days")

-- 2. Memory: a second batch of 5000 after a forced collect.
collectgarbage("collect"); collectgarbage("collect")
local before = collectgarbage("count")
RunBatch(addon, 2)
collectgarbage("collect"); collectgarbage("collect")
local after = collectgarbage("count")
local growthKB = after - before
print(string.format("MemorySpec memory: before %.1f KB, after %.1f KB, growth %.1f KB", before, after, growthKB))
M.check(growthKB < 1500, string.format("second batch grows memory < 1500 KB (%.1f KB)", growthKB))
M.check(#journal.entries <= 2000, "detailed entries still <= 2000 after 10000")
M.check(DailyDays(addon) <= 400, "daily still <= 400 days (" .. DailyDays(addon) .. ")")
M.check(journal.older and journal.older.n > 0 and journal.older.s >= journal.older.n, "days past 400 folded into older")
M.check(addon.Store:Validate(addon.Store.db), "folded save validates")
print(string.format("MemorySpec journal: %d entries, %d daily days, older n=%d s=%d",
    #journal.entries, DailyDays(addon), journal.older.n, journal.older.s))

-- 3. Parity after folding: "all" starts at the oldest kept day, cumulative
-- still anchored to the live total.
RunBatch(full, 2)
for _, case in ipairs({ { "batch2 anchored", 50000 }, { "batch2 unanchored" } }) do
    local bounded, reference = Snapshot(addon, NowAfter(2), case[2]), Snapshot(full, NowAfter(2), case[2])
    CompareAll(case[1], bounded, reference)
    M.check(#bounded.all.points < #reference.all.points, case[1] .. " 'all' starts after install once folded")
    M.equal(bounded.all.points[1].dayStart, addon.Journal:GetOldestDay(), case[1] .. " 'all' starts at the oldest kept day")
    M.equal(bounded.all.points[#bounded.all.points].cumulative, reference.all.points[#reference.all.points].cumulative,
        case[1] .. " cumulative ends at the same total")
end
full = nil

-- 4. Old save without daily / older (and with the legacy counter) loads; an
-- oversized one is compacted on load; malformed rollups are refused.
do
    local base = M.Boot(World(), nil, { now = INSTALL }); base:Initialize()
    local good = M.DeepCopy(_G.YiboTransmogForeverDB)
    local old = M.DeepCopy(good)
    old.journal.trimmed, old.journal.daily, old.journal.older = 12, nil, nil
    for i = 1, 2300 do
        old.journal.entries[i] = { id = i, sourceID = 500000 + i, visualID = 600000 + i, at = INSTALL + i * 3600,
            newAppearance = true }
    end
    old.journal.nextID = 2301
    local a = M.Boot(World(), nil, { db = old, now = INSTALL + 2400 * 3600 })
    M.check(a:Initialize(), "old save without daily loads")
    local j = a.Store:GetJournal()
    M.check(j.trimmed == nil, "legacy trimmed counter dropped")
    M.check(#j.entries <= 2000, "oversized old journal compacted on load (" .. #j.entries .. ")")
    local rolled = 0
    for _, bucket in pairs(j.daily or {}) do rolled = rolled + bucket.s end
    M.equal(rolled + #j.entries, 2300, "compaction rolls every trimmed entry into daily")
    local plain = M.DeepCopy(good); plain.journal.daily, plain.journal.older, plain.ownedVisuals = nil, nil, nil
    M.check(M.Boot(World(), nil, { db = plain }):Initialize(), "save without daily/older/ownedVisuals loads")
    local cases = {
        { "daily bucket n > s", function(db) db.journal.daily = { [INSTALL] = { n = 2, s = 1 } } end },
        { "daily key", function(db) db.journal.daily = { x = { n = 0, s = 0 } } end },
        { "daily extra field", function(db) db.journal.daily = { [INSTALL] = { n = 0, s = 0, z = 1 } } end },
        { "older", function(db) db.journal.older = { n = -1, s = 0 } end },
        { "daily too long", function(db)
            db.journal.daily = {}
            for d = 1, 401 do db.journal.daily[d * 86400] = { n = 0, s = 1 } end
        end },
        { "ownedVisuals too long", function(db)
            db.ownedVisuals = {}
            for id = 1, 100001 do db.ownedVisuals[id] = id end
        end },
    }
    for _, case in ipairs(cases) do
        local db = M.DeepCopy(good)
        case[2](db)
        local b = M.Boot(World(), nil, { db = db })
        M.check(not b:Initialize() and b.Store.db == nil, "malformed " .. case[1] .. " refused")
    end
    local ok = M.DeepCopy(good)
    ok.journal.daily, ok.journal.older = { [INSTALL] = { n = 1, s = 2 } }, { n = 3, s = 3 }
    M.check(M.Boot(World(), nil, { db = ok }):Initialize(), "valid daily/older accepted")
end

-- 5. ownedVisuals: sorted, unique, capped; not rewritten when unchanged.
do
    local world = World()
    local a = M.Boot(world, nil, { now = INSTALL })
    M.check(a:Initialize(), "initialize"); M.RunTimers()
    local saved, revision = a.Store:GetOwnedVisuals(), a.Store.ownedVisualsRevision
    M.check(saved and #saved == 2, "owned set saved")
    M.check(not a:SaveOwnedSnapshot(), "unchanged set is not rewritten")
    a.Index:Build("manual"); M.RunTimers()
    M.check(a.Store:GetOwnedVisuals() == saved and a.Store.ownedVisualsRevision == revision,
        "unchanged rebuild keeps the saved table")
    world.owned[3001] = true
    a.Index:Build("manual"); M.RunTimers()
    M.check(a.Store:GetOwnedVisuals() ~= saved and #a.Store:GetOwnedVisuals() == 3, "changed set rewritten")
    a.Store:SetOwnedVisuals({ 5, 3, 5, 1, 3 })
    local list = a.Store:GetOwnedVisuals()
    M.check(#list == 3 and list[1] == 1 and list[2] == 3 and list[3] == 5, "sorted and deduplicated")
    local many = {}
    for id = 100005, 1, -1 do many[#many + 1] = id end
    a.Store:SetOwnedVisuals(many)
    M.equal(#a.Store:GetOwnedVisuals(), 100000, "owned list capped at 100000")
    M.check(a.Store:ValidOwnedVisuals(a.Store:GetOwnedVisuals()), "capped list validates")
end

-- 6b. Dense history: week / month windows served by rolled-up days (cap 40
-- entries, 12 collections a day for 45 days) still match the full journal.
do
    local function Dense(cap)
        local a = Install(cap)
        local n = 0
        for day = 1, 45 do
            for k = 1, 12 do
                n = n + 1
                M.now = M.At(2025, 2, day, 0) + k * 3600
                a.Journal:RecordAdded({ sourceID = 700000 + n, visualID = 800000 + (n % 4 == 0 and n - 1 or n),
                    categoryID = 1, conditional = (n % 9 == 0) or nil, via = "event" }, n % 4 ~= 0)
            end
        end
        return a
    end
    local bounded, reference = Dense(40), Dense(1e9)
    M.check(DailyDays(bounded) >= 40, "dense: most days rolled up (" .. DailyDays(bounded) .. ")")
    local now = M.At(2025, 3, 17, 23, 30)
    CompareAll("dense", Snapshot(bounded, now, 9000), Snapshot(reference, now, 9000), true)
    CompareAll("dense unanchored", Snapshot(bounded, now), Snapshot(reference, now), true)
    local g = Snapshot(bounded, now, 9000).growth
    M.check(g.previous.week == nil and g.previous.month == nil, "dense: cut inside a rolled-up day → incomplete")
    -- At the end of a day the cut is the day boundary: rolled-up days cover
    -- the previous periods exactly again.
    local midnight = M.At(2025, 3, 17, 0, 0)
    local gb, gf = Snapshot(bounded, midnight, 9000).growth, Snapshot(reference, midnight, 9000).growth
    M.check(gb.previous.week ~= nil and gb.previous.week == gf.previous.week, "dense: week cut on a day boundary exact")
    M.check(gb.previous.month ~= nil and gb.previous.month == gf.previous.month, "dense: month cut on a day boundary exact")
end

-- 6. Session caches stay bounded after 10000 item requests.
do
    local C = addon.Collection
    for itemID = 1, 10000 do C:RequestItem(itemID) end
    M.check(C:CountPendingItems() <= 256, "pendingItems <= 256 (" .. C:CountPendingItems() .. ")")
    M.check(#C.pendingOrder <= 512, "pending order queue bounded (" .. #C.pendingOrder .. ")")
    M.check(C.pendingItems[10000] == true, "newest request kept")
    for itemID = 1, 10000 do C:OnItemData(itemID, false) end
    for itemID = 10001, 20000 do C:RequestItem(itemID); C:OnItemData(itemID, false) end
    M.check(C:CountFailedItems() <= 256, "failedItems <= 256 (" .. C:CountFailedItems() .. ")")
    M.check(#C.failedOrder <= 512, "failed order queue bounded (" .. #C.failedOrder .. ")")
    M.check(C.failedItems[20000] == true and C.failedItems[1] == nil, "oldest failures dropped first")
    M.equal(C:CountPendingItems(), 0, "answered requests leave pending")
    for visualID = 1, 10000 do addon:MarkRecorded(visualID, true) end
    local session, late = 0, 0
    for _ in pairs(addon.sessionVisuals) do session = session + 1 end
    for _ in pairs(addon.lateVisuals) do late = late + 1 end
    M.check(session <= 4096 and late <= 4096, "session visual maps <= 4096 (" .. session .. ", " .. late .. ")")
    M.check(addon.sessionVisuals[10000] and addon.lateVisuals[10000], "newest mark kept")
    print(string.format("MemorySpec caches: pending %d, failed %d, sessionVisuals %d, lateVisuals %d",
        C:CountPendingItems(), C:CountFailedItems(), session, late))
end

-- 7. Lean index: 4000 appearances, 350 owned (all three sources owned), three
-- sources each. Retained index size, reverse-map bound and journal / diff /
-- count behaviour on the lean records.
do
    local VISUALS, OWNED, CATS = 4000, 350, 8
    local world = M.NewWorld()
    for i = 1, VISUALS do
        local visualID, sources = 50000 + i, {}
        for s = 1, 3 do
            sources[s] = { id = 500000 + i * 4 + s, itemID = 900000 + i * 4 + s, subclassID = 1 + (i % 4),
                owned = i <= OWNED or nil }
        end
        M.AddAppearance(world, 1 + (i % CATS), visualID, sources, { usable = i % 3 == 0, hide = i == VISUALS })
    end
    local a = M.Boot(world, nil, { now = INSTALL })
    M.check(a:Initialize(), "lean: initialize"); M.RunTimers()
    local Index = a.Index
    M.check(Index:IsReady(), "lean: index ready")

    local FIELDS = { "visuals", "sourceToVisual", "categories", "packed", "sourceCache" }
    -- Retained size: memory with the index tables dropped vs. after a full
    -- rebuild (the old tables are unreferenced during the baseline read).
    local function RetainedKB()
        for _, key in ipairs(FIELDS) do Index[key] = nil end
        Index.state = "idle"
        collectgarbage("collect"); collectgarbage("collect")
        local without = collectgarbage("count")
        Index:Build("manual"); M.RunTimers()
        collectgarbage("collect"); collectgarbage("collect")
        return collectgarbage("count") - without
    end
    local function Size(map)
        local n = 0
        for _ in pairs(map or {}) do n = n + 1 end
        return n
    end
    -- Category totals recomputed from the world (hidden: never listed).
    local function Expected()
        local totals = {}
        for i = 1, VISUALS do
            local c = 1 + (i % CATS)
            local t = totals[c] or { listed = 0, owned = 0, hidden = 0, sources = 0, currentUsable = 0 }
            totals[c] = t
            local visualID, ownedSources = 50000 + i, 0
            for s = 1, 3 do if world.owned[500000 + i * 4 + s] then ownedSources = ownedSources + 1 end end
            if i == VISUALS then t.hidden = t.hidden + 1
            else
                t.listed = t.listed + 1
                if ownedSources > 0 then
                    t.owned, t.sources = t.owned + 1, t.sources + ownedSources
                    if world.usable[visualID] then t.currentUsable = t.currentUsable + 1 end
                end
            end
        end
        return totals
    end
    local function CountsMatch(label)
        local bad = 0
        for c, t in pairs(Expected()) do
            local counts = Index:GetCategoryCounts(c)
            for key, value in pairs(t) do if not counts or counts[key] ~= value then bad = bad + 1 end end
            if not counts or counts.temporary ~= 0 or counts.unknown ~= 0 then bad = bad + 1 end
        end
        M.equal(bad, 0, label .. ": category counts match the world")
    end

    local retained = RetainedKB()
    local ownedSources = OWNED * 3
    local reverse = Size(Index.sourceToVisual)
    print(string.format("MemorySpec lean index: retained %.1f KB, sourceToVisual %d entries", retained, reverse))
    -- Bound: 350 full records (~0.4 KB each), a reverse map of 1050 owned
    -- sources and 3650 packed numbers (one array slot each) stay well under
    -- 400 KB; the previous layout (4000 records + 12000 reverse entries)
    -- retained about 1.3 MB.
    M.check(retained < 400, string.format("lean: retained index < 400 KB (%.1f KB)", retained))
    M.check(reverse <= ownedSources, "lean: reverse map holds only owned sources (" .. reverse .. ")")
    CountsMatch("lean build")
    M.equal(Index:GetVisualState(50001), "owned", "lean: owned state")
    M.equal(Index:GetVisualState(50000 + OWNED + 1), "none", "lean: unowned state")
    local none = Index:GetVisual(50000 + OWNED + 1)
    M.check(none and none.state == "none" and none.categoryID == 1 + ((OWNED + 1) % CATS) and none.hidden == false
        and none.currentUsable == true and none.currentCollected == false and none.sourceCount == nil,
        "lean: unowned visual expands (minimal record, no source count)")
    local hidden = Index:GetVisual(50000 + VISUALS)
    M.check(hidden and hidden.hidden == true and hidden.state == "none", "lean: hidden unowned visual")
    local seen, noneSeen = 0, 0
    Index:ForEachVisual(function(_, visual)
        seen = seen + 1
        if visual.s == "none" then noneSeen = noneSeen + 1 end
    end)
    M.equal(seen, VISUALS, "lean: ForEachVisual visits every appearance")
    M.equal(noneSeen, VISUALS - OWNED, "lean: ForEachVisual visits unowned appearances")
    -- Lazy reverse lookup: unowned sources resolve, cache stays bounded.
    M.equal(Index:GetVisualIDForSource(500000 + 1 * 4 + 2), 50001, "lean: owned source mapped")
    M.equal(Index:GetVisualIDForSource(500000 + 3000 * 4 + 1), 53000, "lean: unowned source resolved lazily")
    for i = OWNED + 1, VISUALS do
        for s = 1, 3 do Index:GetVisualIDForSource(500000 + i * 4 + s) end
    end
    local cached = Size(Index.sourceCache)
    M.check(cached <= 512, "lean: lazy cache <= 512 (" .. cached .. ")")
    M.check(Size(Index.sourceToVisual) + cached <= ownedSources + 512,
        "lean: reverse map + cache <= owned sources + 512")

    -- Journal / diff behaviour: an event gain, a diff-only gain and a removal.
    M.now = INSTALL + 3600
    local gainID, gainVisual = 500000 + 2000 * 4 + 1, 52000
    world.owned[gainID] = true
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", gainID); M.RunTimers()
    M.equal(a.Journal:GetCount(), 1, "lean: event gain recorded once")
    local entry = a.Journal:List()[1]
    M.check(entry and entry.visualID == gainVisual and entry.newAppearance == true, "lean: event entry")
    M.equal(Index:GetVisualState(gainVisual), "owned", "lean: gained visual owned")
    M.equal(Index:GetVisualIDForSource(gainID + 1), gainVisual, "lean: gained visual's sources mapped")
    CountsMatch("lean after event gain")
    local diffVisual = 52500
    M.now = M.now + 3600 -- past the fallback quiet window after the targeted change
    world.owned[500000 + 2500 * 4 + 3] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED"); M.RunTimers()
    M.equal(a.Journal:GetCount(), 2, "lean: diff gain recorded once")
    M.equal(a.Journal:List()[1].visualID, diffVisual, "lean: diff entry visual")
    CountsMatch("lean after diff gain")
    world.owned[gainID] = nil
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_REMOVED", gainID); M.RunTimers()
    M.equal(Index:GetVisualState(gainVisual), "none", "lean: removed visual back to none")
    M.equal(Index.visuals[gainVisual], nil, "lean: removed visual packed again")
    M.check(Size(Index.sourceToVisual) <= (OWNED + 1) * 3, "lean: removed visual's sources unmapped")
    CountsMatch("lean after removal")
    M.equal(RetainedKB() < 400, true, "lean: retained size stable after changes")
end

M.finish("MemorySpec")
