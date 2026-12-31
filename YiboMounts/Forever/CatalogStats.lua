local _, NS = ...

-- Input is the full Forever catalog, not the source-only tooltip index.
-- Build once per snapshot; filtering never queries the journal again.
local Stats = {}
NS.CatalogStats = Stats

local function collection(record)
    local result
    for _, spellID in ipairs(record.ids.spellIDs or {}) do
        local value = NS.CollectionState:Get(record, spellID)
        if type(value) == "boolean" then
            if result ~= nil and result ~= value then return "unknown" end
            result = value
        end
    end
    if result == true then return "collected" end
    if result == false then return "uncollected" end
    return "unknown"
end

function Stats:Build(records)
    local rows, byID = {}, {}
    for _, record in ipairs(records) do
        local id = record.ids.mountJournalID
        assert(type(id) == "number" and id > 0 and id % 1 == 0, "Invalid mountJournalID")
        local row = byID[id]
        local state = collection(record)
        if not row then
            row = { id = id, state = state, sources = {} }
            byID[id] = row
            rows[#rows + 1] = row
        elseif row.state ~= state then
            row.state = "unknown"
        end
        for _, source in ipairs(NS.Catalog:GetTooltipSources(record)) do
            if source.type then row.sources[source.type] = true end
        end
    end

    local totals = { total = #rows, collected = 0, uncollected = 0, unknown = 0, bySource = {} }
    for _, row in ipairs(rows) do
        totals[row.state] = totals[row.state] + 1
        if not next(row.sources) then row.sources.unknown = true end
        for kind in pairs(row.sources) do
            totals.bySource[kind] = (totals.bySource[kind] or 0) + 1
        end
    end
    return { rows = rows, totals = totals }
end

function Stats:SelectIDs(snapshot, state, source)
    local ids = {}
    for _, row in ipairs(snapshot.rows) do
        if (not state or row.state == state) and (not source or row.sources[source]) then
            ids[#ids + 1] = row.id
        end
    end
    return ids
end
