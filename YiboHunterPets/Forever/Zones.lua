local _, Addon = ...
local T = Addon.Text

-- "By zone" view of the main window (DEV-018). For the selected hunter it lists
-- the wild ranks the hunter has not learned, grouped by the zone of each
-- teaching beast, so one trip can cover several ranks.
--   * Only wild ranks with at least one teaching beast; trainer ranks never appear.
--   * Hunter state follows Addon.HunterState: "known" ranks are left out,
--     "unlearned" ranks count as "to learn", "unknown" ranks (no complete
--     Beast Training read) are listed as "pending" and counted separately.
--   * A rank taught in several zones appears in every one of them. Each zone
--     counts it once (deduplicated by rank inside the zone); the summary counts
--     each rank once across all zones.
--   * Applicable filters: search (per rank/beast/zone pair) and "tracked only".
--     Source is fixed to wild; the hunter and pet filters do not apply.
-- Everything is derived from Forever/Data.lua and the hunter record; nothing is stored
-- except the account settings `view` and `pinCurrentZone` (see Tracking.lua).

Addon.PAGE_VIEWS = { "skills", "zones" }
Addon.expandedZones = Addon.expandedZones or {}

function Addon.PageView()
    local settings = Addon.db.settings
    if settings.view ~= "zones" then settings.view = "skills" end
    return settings.view
end

function Addon.SetPageView(view)
    if view ~= "skills" and view ~= "zones" then return false end
    Addon.db.settings.view = view
    return true
end

function Addon.PinCurrentZone() return Addon.db.settings.pinCurrentZone ~= false end

function Addon.SetPinCurrentZone(value) Addon.db.settings.pinCurrentZone = value == true end

-- Filters that act on this view.
function Addon.ZoneFiltersActive()
    local filters = Addon.Filters()
    return filters.search ~= "" or filters.tracked
end

-- Clears only the filters of this view; hidden table filters keep their values.
function Addon.ClearZoneFilters()
    local filters = Addon.Filters()
    filters.search, filters.tracked = Addon.FILTER_DEFAULTS.search, Addon.FILTER_DEFAULTS.tracked
end

local rankOrder
local function RankOrder(id)
    if not rankOrder then
        rankOrder = {}
        for index, rankID in Addon.EachRank() do rankOrder[rankID] = index end
    end
    return rankOrder[id] or math.huge
end

-- "unlearned" | "pending" | nil (learned: not listed)
function Addon.ZoneRankState(record, id)
    local hunter = Addon.HunterState(record, id)
    if hunter == "known" then return nil end
    return hunter == "unlearned" and "unlearned" or "pending"
end

local function Lower(text) return type(text) == "string" and text:lower() or "" end

local function RankText(rank, id)
    return table.concat({ Lower(Addon.AbilityName(rank.ability)), Lower(Addon.RankLabel(id)), Lower(rank.ability) }, "\n")
end

local function BeastText(npcID, beast, zone)
    local parts = { Lower(Addon.BeastName(npcID)), Lower(zone) }
    for _, value in pairs(beast and beast.names or {}) do parts[#parts + 1] = Lower(value) end
    return table.concat(parts, "\n")
end

-- Tracked first, then "to learn" before "pending", then catalog order.
local function RankBefore(a, b)
    if a.tracked ~= b.tracked then return a.tracked end
    if a.state ~= b.state then return a.state == "unlearned" end
    return RankOrder(a.id) < RankOrder(b.id)
end

local function CountState(list, state)
    local count = 0
    for _, item in ipairs(list) do if item.state == state then count = count + 1 end end
    return count
end

-- Returns groups, emptyReason, summary.
--   group   = { key, mapID, zone, here, ranks = { item }, beasts = { beast },
--               unlearned, pending, tracked }      counts are distinct ranks in the zone
--   item    = { id, rank, state = "unlearned" | "pending", tracked, beasts = n in this zone }
--   beast   = { id, beast, name, zone, here, ranks = { item }, tracked }  (Maps.Mark entry shape)
--   summary = { unlearned, pending, tracked, zones }  distinct ranks across every zone
function Addon.ZoneGroups(record, ignoreFilters)
    if not record then return {}, "noHunters", nil end
    local filters = Addon.Filters()
    local query = (ignoreFilters and "" or filters.search):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local candidates = {}
    for _, id in Addon.EachRank() do
        local rank = Addon.Rank(id)
        local state = rank.source == "wild" and #rank.teachers > 0 and Addon.ZoneRankState(record, id)
        if state then
            candidates[#candidates + 1] = { id = id, rank = rank, state = state, tracked = record.tracked[id] ~= nil }
        end
    end
    if #candidates == 0 then return {}, "zonesAllLearned", nil end
    if filters.tracked and not ignoreFilters then
        local kept = {}
        for _, item in ipairs(candidates) do if item.tracked then kept[#kept + 1] = item end end
        if #kept == 0 then return {}, next(record.tracked) and "zonesTrackedNone" or "emptyTracked", nil end
        candidates = kept
    end

    local here = Addon.CurrentMapID()
    local groups, byKey = {}, {}
    for _, candidate in ipairs(candidates) do
        local rankHit = query == "" or RankText(candidate.rank, candidate.id):find(query, 1, true) ~= nil
        for _, npcID in ipairs(candidate.rank.teachers) do
            local beast = Addon.Beast(npcID)
            local mapID = beast and beast.mapID
            local zone = Addon.MapName(mapID)
            if rankHit or BeastText(npcID, beast, zone):find(query, 1, true) then
                local key = mapID or "unknown"
                local group = byKey[key]
                if not group then
                    group = { key = key, mapID = mapID, here = here ~= nil and mapID == here,
                        zone = zone or (mapID and T("zoneUnnamed", mapID)) or T("beastUnknownZone"),
                        ranks = {}, rankByID = {}, beasts = {}, beastByID = {} }
                    byKey[key] = group
                    groups[#groups + 1] = group
                end
                local item = group.rankByID[candidate.id]
                if not item then
                    item = { id = candidate.id, rank = candidate.rank, state = candidate.state, tracked = candidate.tracked, beasts = 0 }
                    group.rankByID[candidate.id] = item
                    group.ranks[#group.ranks + 1] = item
                end
                item.beasts = item.beasts + 1
                local entry = group.beastByID[npcID]
                if not entry then
                    entry = { id = npcID, beast = beast or { id = npcID, names = {}, coords = {} },
                        name = Addon.BeastName(npcID), zone = zone, here = group.here, ranks = {}, tracked = false }
                    group.beastByID[npcID] = entry
                    group.beasts[#group.beasts + 1] = entry
                end
                entry.ranks[#entry.ranks + 1] = item
                entry.tracked = entry.tracked or item.tracked
            end
        end
    end
    if #groups == 0 then return {}, "emptySearch", nil end

    local distinct, summary = {}, { unlearned = 0, pending = 0, tracked = 0, zones = #groups }
    for _, group in ipairs(groups) do
        table.sort(group.ranks, RankBefore)
        group.unlearned, group.pending = CountState(group.ranks, "unlearned"), CountState(group.ranks, "pending")
        group.tracked = 0
        for _, item in ipairs(group.ranks) do
            if item.tracked then group.tracked = group.tracked + 1 end
            if not distinct[item.id] then
                distinct[item.id] = true
                summary[item.state] = summary[item.state] + 1
                if item.tracked then summary.tracked = summary.tracked + 1 end
            end
        end
        for _, entry in ipairs(group.beasts) do table.sort(entry.ranks, RankBefore) end
        table.sort(group.beasts, function(a, b)
            if a.tracked ~= b.tracked then return a.tracked end
            local left, right = CountState(a.ranks, "unlearned"), CountState(b.ranks, "unlearned")
            if left ~= right then return left > right end
            local la, lb = a.beast.minLevel or math.huge, b.beast.minLevel or math.huge
            if la ~= lb then return la < lb end
            return a.id < b.id
        end)
    end
    -- Optional pin of the player's zone, then zones with tracked ranks, then by
    -- the number of ranks to learn; beasts without a known zone come last.
    local pin = Addon.PinCurrentZone()
    table.sort(groups, function(a, b)
        if pin and a.here ~= b.here then return a.here end
        if (a.tracked > 0) ~= (b.tracked > 0) then return a.tracked > 0 end
        if (a.key == "unknown") ~= (b.key == "unknown") then return b.key == "unknown" end
        if a.unlearned ~= b.unlearned then return a.unlearned > b.unlearned end
        if a.pending ~= b.pending then return a.pending > b.pending end
        if #a.beasts ~= #b.beasts then return #a.beasts > #b.beasts end
        if a.zone ~= b.zone then return a.zone < b.zone end
        return tostring(a.key) < tostring(b.key)
    end)
    return groups, nil, summary
end
