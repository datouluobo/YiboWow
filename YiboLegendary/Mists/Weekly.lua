local Addon = _G.YiboLegendary
local Weekly = { cache = {} }
Addon.Weekly = Weekly
local SERVICE = "boss.raid-evidence"
local function T(key, ...) return Addon:T("WEEK." .. key, ...) end

-- Direct drops have one verified difficulty. Other raids expose lockout facts
-- per difficulty, not a sum of independent loot opportunities.
local routes = {
    THUNDERFURY = { map = 409, modes = {9}, drops = { "raid:409:garrclassic", "raid:409:geddon" } },
    SULFURAS = { map = 409, modes = {9}, drops = { "raid:409:ragnarosclassic" } },
    WARGLAIVES = { map = 564, modes = {176}, drops = { "raid:564:illidan" } },
    SORIDAL = { map = 580, modes = {176}, drops = { "raid:580:kil" } },
    VALANYR = { map = 603, modes = {4}, count = 14 },
    SHADOWMOURNE = { map = 631, modes = {4, 6}, count = 12 },
    DRAGONWRATH = { map = 720, modes = {3, 4, 5, 6}, count = 7 },
    FANGS = { map = 967, modes = {3, 4, 5, 6}, count = 8 },
}

local function Selection(id, state, store)
    local route, target = routes[id], Addon.Catalog:GetTarget(id)
    if not route or not state or state.acquired or state.status == "ineligible" then return end
    local seen = store.observedItems or {}
    if id == "THUNDERFURY" and state.evidence and state.evidence.source == "projection" then
        local node = state.currentNodeIds and state.currentNodeIds[1]
        if node ~= "BINDING_LEFT" and node ~= "BINDING_RIGHT" then return end
        seen = { [18563] = node == "BINDING_RIGHT", [18564] = node == "BINDING_LEFT" }
    end
    local result = { route = route, rows = {}, names = {} }
    if not route.drops then
        result.zone = target.nodes[1].sourceZone
        local evidence = state.evidence or {}
        if id == "VALANYR" and (seen[45896] or (evidence.count or 0) >= 30)
            or id == "SHADOWMOURNE" and evidence.itemId == 50274 and (evidence.count or 0) >= 50 then
            result.stop = "NEXT"
        elseif id == "SHADOWMOURNE" and not seen[50274] then
            result.stop = "PREREQ"
        end
        return result
    end
    result.ids = {}
    for i, encounter in ipairs(route.drops) do
        local node = target.nodes[i]
        if id == "WARGLAIVES" or id == "SORIDAL" or not seen[node.itemId] then
            result.ids[#result.ids + 1] = encounter
            result.names[encounter] = node.boss
        end
    end
    if #result.ids == 0 then
        if id == "SULFURAS" then result.stop = seen[17193] and "COMBINE" or "CRAFT"
        else return end
    end
    return result
end

local reasons = { CHARACTER = true, STALE = true, SCAN = true, MODE = true }
local function Summarize(selection, now, expiry, failure)
    local route = selection.route
    if selection.stop then return selection.stop, T(selection.stop .. "_ACTION") end
    local details, opened, killed, unknown = {}, 0, 0, 0
    for index, mode in ipairs(route.modes) do
        local row = selection.rows[index]
        local bosses = row and row.covered and row.mapID == route.map and row.difficultyID == mode and row.bosses or {}
        local remaining, missing, seen = {}, {}, {}
        local incomplete = false
        local expected = selection.ids and #selection.ids or route.count
        for i = 1, expected do
            local boss = type(bosses[i]) == "table" and bosses[i]
            local id = selection.ids and selection.ids[i]
            local name = selection.names[id] or (boss and type(boss.name) == "string" and boss.name)
            local valid = #bosses == expected and boss and boss.id and not seen[boss.id] and (not id or boss.id == id)
                and expiry and expiry > now and type(boss.validUntil) == "number" and boss.validUntil > now
                and type(boss.observedAt) == "number" and boss.observedAt > 0 and boss.observedAt <= now
            if valid then seen[boss.id] = true end
            if valid and boss.state == "killed" then killed = killed + 1
            elseif valid and boss.state == "open" and (boss.source == "lockout" or boss.source == "scan") and name then
                remaining[#remaining + 1], opened = name, opened + 1
            else
                unknown = unknown + 1
                failure = failure or (not boss and "CATALOG") or (reasons[boss.reason] and boss.reason) or "BOSS"
                if name then missing[#missing + 1] = name else incomplete = true end
            end
        end
        local prefix = route.drops and "" or (selection.zone .. " · " .. T("MODE" .. mode) .. " · ")
        local function List(key, names)
            for i = 1, #names, 3 do
                details[#details + 1] = prefix .. T(key, table.concat(names, ", ", i, math.min(i + 2, #names)))
            end
        end
        List("LEFT", remaining)
        List("CHECK", missing)
        if incomplete then details[#details + 1] = prefix .. T("UNKNOWN")
        elseif #remaining == 0 and #missing == 0 then details[#details + 1] = prefix .. T("USED") end
    end
    local status = unknown > 0 and "UNKNOWN" or opened == 0 and "USED" or killed > 0 and "PARTIAL" or "OPEN"
    if not route.drops and route.map ~= 603 then
        status = "UNKNOWN"
        table.insert(details, 1, T("LOOT"))
    end
    if failure then
        local reason = T("WHY_" .. failure)
        if route.drops and details[1] then details[1] = details[1] .. " · " .. reason
        else table.insert(details, 1, reason) end
    end
    return status, table.concat(details, "\n")
end

-- Build outside rendering. Store only derived labels, never a second lockout DB.
local function Build(character, service)
    local id = character.id
    local store = Addon.db.byCharacter[id]
    local snapshot = store and store.snapshot
    if not snapshot or not snapshot.targets then return end
    local requests, selections, indices = {}, {}, {}
    for targetID in pairs(routes) do
        local selection = Selection(targetID, snapshot.targets[targetID], store)
        if selection then
            selections[targetID] = selection
            if not selection.stop then
                for i, mode in ipairs(selection.route.modes) do
                    requests[#requests + 1] = { mapID = selection.route.map, difficultyID = mode, encounterIDs = selection.ids }
                    indices[#requests] = { selection = selection, index = i }
                end
            end
        end
    end
    local now, expiry, result = Addon:GetTimestamp(), nil, {}
    local failure = "SERVICE"
    if service and #requests > 0 then
        local data = Addon.Core.Contracts:Call(Addon.NAME, service, "Query", { characterID = id, raids = requests })
        failure = "QUERY"
        if type(data) == "table" and data.characterID == id and not data.cycleKey then
            failure = "RESET"
        elseif type(data) == "table" and data.characterID == id and data.cycleKey and type(data.raids) == "table"
            and type(data.validUntil) == "number" and data.validUntil > now then
            failure, expiry = nil, data.validUntil
            for i, ref in ipairs(indices) do
                local row = data.raids[i]
                if type(row) == "table" and type(row.bosses) == "table" then
                    ref.selection.rows[ref.index] = row
                    for _, boss in ipairs(row.bosses) do
                        if type(boss) == "table" and type(boss.validUntil) == "number" and boss.validUntil > now then
                            expiry = math.min(expiry, boss.validUntil)
                        end
                    end
                end
            end
        end
    end
    for targetID, selection in pairs(selections) do
        local code, detail = Summarize(selection, now, expiry, failure)
        result[targetID] = { code = code, detail = detail, validUntil = not selection.stop and expiry or nil }
    end
    return result
end

function Weekly:Refresh(onlyID)
    local core, now = Addon.Core, Addon:GetTimestamp()
    local service = core.Contracts:Resolve(SERVICE, { major = 1 })
    local cache, deadline = {}, nil
    for _, character in ipairs(core.AccountView:GetVisibleCharacters({ identityOnly = true })) do
        local id = character.id
        if (character.level or 0) >= 90 then
            if onlyID and onlyID ~= id then cache[id] = self.cache[id]
            else cache[id] = Build(character, service) end
            for _, entry in pairs(cache[id] or {}) do
                if entry.validUntil then deadline = math.min(deadline or entry.validUntil, entry.validUntil) end
            end
        end
    end
    self.cache = cache
    if self.deadline ~= deadline then
        self.deadline = deadline
        if self.timer then self.timer:Cancel(); self.timer = nil end
        if deadline and C_Timer and C_Timer.NewTimer then
            self.timer = C_Timer.NewTimer(math.max(1, deadline - now), function()
                Weekly.deadline, Weekly.timer = nil, nil
                Weekly:Invalidate()
            end)
        end
    end
end

function Weekly:Invalidate(id)
    if id then self.cache[id] = nil else self.cache = {} end
    if self.queued then
        if self.pending ~= id then self.pending = nil end
        return
    end
    self.queued, self.pending = true, id
    local function Flush()
        local changed = Weekly.pending
        Weekly.queued, Weekly.pending = nil, nil
        Weekly:Refresh(changed)
        Addon.UI:Refresh("weekly")
        if Addon.GoalTargets.ref then
            Addon.db.goalRevision = (Addon.db.goalRevision or 0) + 1
            Addon.Core.Contracts:NotifyChanged(Addon.NAME, Addon.GoalTargets.ref, { reason = "weekly", characterID = changed })
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Flush) else Flush() end
end

function Weekly:Initialize()
    local core = Addon.Core
    if self.ready then return end
    if not (core:HasCapability("business-services", 1) and core.Contracts and core.Contracts.Resolve and core.Contracts.Call
        and core.Events and core.AccountView.GetVisibleCharacters) then Addon:Print(T("CORE")); return end
    self.ready = true
    for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
        core.Events:Register(event, self, function(_, descriptor, change)
            if descriptor.name == SERVICE then Weekly:Invalidate(type(change) == "table" and change.characterID or nil) end
        end)
    end
    for _, event in ipairs({ "ACCOUNT_VIEW_CHARACTERS_CHANGED", "CHARACTER_ID_CHANGED", "CHARACTER_CACHE_DELETED" }) do
        core.Events:Register(event, self, function() Weekly:Invalidate() end)
    end
    self:Refresh()
end

function Weekly:State(snapshot, id)
    local state = snapshot and snapshot.targets and snapshot.targets[id]
    if not routes[id] or not state or state.acquired or state.status == "ineligible" then return state end
    local characterID = snapshot.characterID
    local store = Addon.db.byCharacter[characterID] or {}
    local selection = Selection(id, state, store)
    if not selection then return state end
    local weekly = self.cache[characterID] and self.cache[characterID][id]
    if not weekly or (weekly.validUntil and weekly.validUntil <= Addon:GetTimestamp()) or (state.evidence and state.evidence.source == "projection") then
        local code, detail = Summarize(selection, Addon:GetTimestamp(), nil, "PENDING")
        weekly = { code = code, detail = detail }
    end
    local view = {}
    for key, value in pairs(state) do view[key] = value end
    local code = weekly.code
    view.weekly, view.weekLabel = code, T(code)
    view.weekSource = not selection.stop and T("SOURCE", view.weekLabel) or nil
    view.weekValidUntil = weekly.validUntil
    view.status = code == "UNKNOWN" and "unknown" or code == "OPEN" and "obtainable" or "in_progress"
    view.nextAction = weekly.detail
    view.blocked = code == "USED" or code == "PREREQ"
    if id == "THUNDERFURY" then view.progressText = T("BINDINGS", 2 - #selection.ids) end
    if id == "WARGLAIVES" then
        local seen = store.observedItems or {}
        view.progressText = T(seen[32837] and "OFF" or seen[32838] and "MAIN" or "BOTH")
    end
    return view
end
