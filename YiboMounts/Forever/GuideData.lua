local _, NS = ...
local Stats = NS.CatalogStats
local Guide = { id = "mounts", tab = "book", collapsed = {}, offsets = {}, dimensions = { "states", "sources", "conditions" } }
NS.Guide = Guide
NS.DefaultSettings.collectionStatus.showModels = true

function Guide:Label(group, key)
    if group == "sources" and key ~= "unknown" then return NS:L("SOURCE_" .. key:upper()) end
    return NS:L("GUIDE_" .. key:upper())
end

function Guide:Reset(group, key, state)
    self.filter = { states = {}, sources = {}, conditions = {}, query = "" }
    if group and key then self.filter[group][key] = true end
    if state then self.filter.states[state] = true end
    self.offsets.book, self.focus, self.saved = 0, nil, nil
end
Guide:Reset()

local function valueText(value)
    if type(value) == "table" then return table.concat(value, ", ") end
    return tostring(value)
end

local function describe(row)
    local record, ids = row.record, row.record.ids
    row.name = NS:GetLocalizedText(record.identity.names) or ("#" .. row.id)
    local lines = { row.name .. "  #" .. row.id .. "   " .. Guide:Label("states", row.state),
        NS:L("GUIDE_SPELL") .. ": " .. valueText(ids.spellIDs or {}),
        NS:L("GUIDE_ITEM") .. ": " .. (ids.itemIDs and #ids.itemIDs > 0 and valueText(ids.itemIDs) or NS:L("GUIDE_UNKNOWN")) }
    row.tip = {}
    if #row.paths == 0 then
        lines[#lines + 1] = NS:L("GUIDE_GAP")
        row.tip[1] = NS:L("GUIDE_GAP")
    end
    for index, source in ipairs(row.paths) do
        local path, condition, cost = NS.SourceFormatter:FormatSource(record, source)
        local terms = {}
        if condition then terms[#terms + 1] = condition end
        if cost then terms[#terms + 1] = cost end
        local req, limits = source.requirements or {}, source.restrictions or {}
        if source.faction == "alliance" or source.faction == "horde" then terms[#terms + 1] = NS:L("GUIDE_" .. source.faction:upper()) end
        for _, key in ipairs({ "questID", "lvl", "requireSkill", "classes", "races" }) do
            local value = req[key] or limits[key]
            if value then terms[#terms + 1] = Guide:Label("conditions", key) .. ": " .. valueText(value) end
        end
        if source.markers and source.markers.pvp then terms[#terms + 1] = NS:L("GUIDE_PVP") end
        path = path or Guide:Label("sources", source.type)
        local text = #terms > 0 and table.concat(terms, " · ") or NS:L("GUIDE_NO_TERMS")
        local status = NS:L(record.status == "verified" and "GUIDE_VERIFIED" or "GUIDE_PENDING")
        if index == 1 then row.tip = { path, text, status } end
        lines[#lines + 1] = "\n" .. index .. ". " .. path
        lines[#lines + 1] = text
        lines[#lines + 1] = NS:L("GUIDE_ITEM") .. ": " .. (source.itemID or NS:L("GUIDE_UNKNOWN")) .. "   " .. status .. " · " .. source.evidence .. " / " .. source.sourceID
    end
    row.detail = table.concat(lines, "\n")
    local terms = { row.detail, record.identity.names.enUS or "", record.identity.names.zhCN or "" }
    for _, source in ipairs(row.paths) do
        for _, node in ipairs(source.path or {}) do
            for _, label in pairs(node.labels or {}) do terms[#terms + 1] = label end
        end
    end
    row.search = table.concat(terms, " "):lower()
    local note
    if row.savedSide then
        note = NS:L("GUIDE_SAVED"):format(NS:L("GUIDE_" .. row.savedSide:upper()), date("%Y-%m-%d %H:%M", row.observedAt))
    elseif row.unknownReason == "OPPOSITE" then
        note = NS:L("GUIDE_OPPOSITE_UNKNOWN")
    end
    if note then
        table.insert(row.tip, 1, note)
        table.insert(lines, 2, note)
        row.detail = table.concat(lines, "\n")
    end
end

function Guide:Snapshot()
    if self.snapshot and self.snapshot.expires and time() >= self.snapshot.expires then self.snapshot = nil end
    if not self.snapshot then
        local snapshot = Stats:Build(Stats:Records())
        local sources = {}
        for key in pairs(snapshot.totals.bySource) do if key ~= "unknown" then sources[#sources + 1] = key end end
        table.sort(sources)
        sources[#sources + 1] = "unknown"
        self.options = { states = Stats.states, sources = sources, conditions = Stats.conditions }
        for _, row in ipairs(snapshot.rows) do describe(row) end
        self.snapshot = snapshot
        -- One wake-up for the earliest borrowed negative, even if the page stays open.
        if snapshot.expires and C_Timer and C_Timer.After and self.wakeAt ~= snapshot.expires then
            local deadline = snapshot.expires
            self.wakeAt = deadline
            C_Timer.After(math.max(1, deadline - time()), function()
                if self.wakeAt ~= deadline then return end
                self.wakeAt = nil
                if self.snapshot and self.snapshot.expires == deadline and time() >= deadline then self:Invalidate() end
            end)
        end
    end
    return self.snapshot
end

function Guide:Invalidate()
    self.snapshot = nil
    if self.ref then self.contracts:NotifyChanged(NS.NAME, self.ref, { factionID = 72 }) end
    if self.visible then _G.YiboCore.AccountView:NotifyPageChanged(self.id) end
end

-- Counts and drilldowns share the exact same predicate. Coverage is the union,
-- not the sum, of all known source types.
function Guide:Breakdown()
    local snapshot, result = self:Snapshot(), {}
    local function count(group, key, title)
        local filter = {}
        if key == "covered" then
            filter.sources = {}
            for _, kind in ipairs(self.options.sources) do if kind ~= "unknown" then filter.sources[kind] = true end end
        elseif key then filter[group] = { [key] = true } end
        local rows = Stats:Filter(snapshot, filter)
        local counts = { total = #rows, collected = 0, uncollected = 0, unknown = 0 }
        for _, row in ipairs(rows) do counts[row.state] = counts[row.state] + 1 end
        result[#result + 1] = { group = group, key = key, title = title, counts = counts, filter = filter }
    end
    count(nil, nil, NS:L("GUIDE_TOTAL"))
    count("sources", "covered", NS:L("GUIDE_COVERED"))
    for _, group in ipairs({ "sources", "conditions" }) do
        result[#result + 1] = { group = group, title = NS:L("GUIDE_" .. group:upper()) }
        if not self.collapsed[group] then
            for _, key in ipairs(self.options[group]) do count(group, key, self:Label(group, key)) end
        end
    end
    return result
end
