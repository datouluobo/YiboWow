local _, NS = ...

-- Input is the full Forever catalog, not the source-only tooltip index.
-- Build once per snapshot; filtering never queries the journal again.
local Stats = {}
NS.CatalogStats = Stats

Stats.states = { "collected", "uncollected", "unknown" }
Stats.conditions = { "reputation", "questID", "costs", "faction", "lvl", "requireSkill", "classes", "races", "pvp", "unknown" }

function Stats:Records()
    if not NS.JournalGaps or not NS.Data or not next(NS.Data.mounts or {}) then return {} end
    local records, spells = {}, {}
    for spell, key in pairs(NS.Data.mountKeyBySpellID) do
        spells[key] = spells[key] or {}
        table.insert(spells[key], spell)
    end
    for key, record in NS.Catalog:IterateMounts() do
        local ids = record.ids
        records[#records + 1] = { ids = { mountJournalID = ids.mountJournalID, spellIDs = spells[key], itemIDs = ids.itemIDs },
            status = record.status, identity = record.identity, sources = record.sources, primarySourceID = record.primarySourceID }
    end
    for _, record in ipairs(NS.JournalGaps) do records[#records + 1] = record end
    table.sort(records, function(a, b) return a.ids.mountJournalID < b.ids.mountJournalID end)
    return records
end

local function addRoute(row, record, source)
    if record.status == "rejected" or source.type == "research" or not source.type or not source.sourceID
        or not source.evidence or row.seen[source.sourceID] then return end
    row.seen[source.sourceID] = true
    row.paths[#row.paths + 1] = source
    row.sources[source.type] = true
    local req, limits = source.requirements or {}, source.restrictions or {}
    for _, key in ipairs(Stats.conditions) do
        if req[key] or limits[key] then row.conditions[key] = true end
    end
    if source.faction == "alliance" or source.faction == "horde" then row.conditions.faction = true end
    if source.markers and source.markers.pvp or source.type == "pvp_vendor" then row.conditions.pvp = true end
end

function Stats:Build(records, nativeOnly)
    local rows, byID = {}, {}
    for _, record in ipairs(records) do
        local id = record.ids.mountJournalID
        assert(type(id) == "number" and id > 0 and id % 1 == 0, "Invalid mountJournalID")
        local row = byID[id]
        local value, spell, reason = NS.CollectionState:ReadNative(id, record.ids.spellIDs or {})
        local state = value == true and "collected" or value == false and "uncollected" or "unknown"
        if not row then
            row = { id = id, state = state, spell = spell, record = record, sources = {}, conditions = {}, paths = {}, seen = {} }
            row.unknownReason = reason
            byID[id] = row
            rows[#rows + 1] = row
        elseif row.spell ~= spell or row.state ~= state or row.unknownReason ~= reason then
            row.state, row.unknownReason = "unknown", "CONFLICT"
        end
        if not nativeOnly then
            for _, source in ipairs(NS.Catalog:GetTooltipSources(record)) do
                addRoute(row, record, source)
            end
        end
    end
    if nativeOnly then return { rows = rows, byID = byID } end

    local totals = { total = #rows, collected = 0, uncollected = 0, unknown = 0, bySource = {} }
    local expires
    for _, row in ipairs(rows) do
        row.nativeState, row.nativeReason = row.state, row.unknownReason
        local native
        if row.state ~= "unknown" then native = row.state == "collected" end
        local value, _, reason, side, at, deadline = NS.CollectionState:Resolve(row.id,
            row.record.ids.spellIDs or {}, native, row.spell, row.nativeReason)
        row.state = value == true and "collected" or value == false and "uncollected" or "unknown"
        row.unknownReason, row.savedSide, row.observedAt = reason, side, at
        if deadline and (not expires or deadline < expires) then expires = deadline end
        if not next(row.conditions) then row.conditions.unknown = true end
        totals[row.state] = totals[row.state] + 1
        if not next(row.sources) then row.sources.unknown = true end
        for kind in pairs(row.sources) do
            totals.bySource[kind] = (totals.bySource[kind] or 0) + 1
        end
    end
    return { rows = rows, totals = totals, byID = byID, expires = expires }
end

local function matches(values, selected)
    if not selected or not next(selected) then return true end
    for key in pairs(selected) do if values[key] then return true end end
    return false
end

function Stats:Filter(snapshot, filter)
    local result, query = {}, (filter.query or ""):lower()
    for _, row in ipairs(snapshot.rows) do
        if (not filter.states or not next(filter.states) or filter.states[row.state])
            and matches(row.sources, filter.sources) and matches(row.conditions, filter.conditions)
            and (query == "" or row.search:find(query, 1, true)) then
            result[#result + 1] = row
        end
    end
    return result
end

function Stats:SelectIDs(snapshot, state, source)
    local ids = {}
    local filter = { states = state and { [state] = true }, sources = source and { [source] = true } }
    for _, row in ipairs(self:Filter(snapshot, filter)) do ids[#ids + 1] = row.id end
    return ids
end
