local _, NS = ...

local function report(snapshot, key, state, reasonKey)
    local totals = { collected = 0, uncollected = 0, unknown = 0 }
    for _, row in ipairs(snapshot.rows) do totals[row[state]] = totals[row[state]] + 1 end
    NS.Target:Output(string.format(NS:L(key), #snapshot.rows, totals.collected, totals.uncollected, totals.unknown))
    local groups, order = {}, {}
    for _, row in ipairs(snapshot.rows) do
        if row[state] == "unknown" then
            local reason = row[reasonKey]
            local group = groups[reason]
            if not group then
                group = { count = 0, ids = {} }
                groups[reason] = group
                order[#order + 1] = reason
            end
            group.count = group.count + 1
            if #group.ids < 3 then table.insert(group.ids, row.id) end
        end
    end
    for _, reason in ipairs(order) do
        local group = groups[reason]
        NS.Target:Output(string.format(NS:L("GUIDE_DIAG_GROUP"), NS:L("GUIDE_DIAG_" .. reason),
            group.count, table.concat(group.ids, ", ")))
    end
end

local function ReportUnknown()
    local snapshot = NS.Guide:Snapshot()
    if #snapshot.rows == 0 then return NS.Target:Output(NS:L("GUIDE_MISSING")) end
    report(snapshot, "GUIDE_DIAG_NATIVE", "nativeState", "nativeReason")
    report(snapshot, "GUIDE_DIAG_TOTAL", "state", "unknownReason")
    local alliance, allianceAt = NS.CollectionState:Coverage(snapshot, "alliance")
    local horde, hordeAt = NS.CollectionState:Coverage(snapshot, "horde")
    local function stamp(at)
        return at and date("%Y-%m-%d %H:%M", at) or NS:L("GUIDE_NO_RECORD")
    end
    NS.Target:Output(NS:L("GUIDE_DIAG_COVERAGE"):format(alliance, stamp(allianceAt), horde, stamp(hordeAt)))
end

function NS:RegisterCommands()
    if not NS.CLIENT_SUPPORTED or self.commandsRegistered then return end
    self.commandsRegistered = true
    SLASH_YIBOMOUNTS1 = "/ymt"
    SlashCmdList.YIBOMOUNTS = function(message)
        if (message or ""):lower():match("^%s*unknown%s*$") then return ReportUnknown() end
        NS.Target:Output(NS:L("PROBE_MOVED_FOREVER"))
    end
end
