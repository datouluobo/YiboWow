local Addon = _G.YiboReputation

function Addon:GetSettings()
    return self.Store.db.settings
end

function Addon:GetMatrixExpansion()
    self.matrixExpansion = self.matrixExpansion or {}
    return self.matrixExpansion
end

function Addon:HasMatrixSnapshot(character)
    local snapshot = self.Store.db.characters[character.id]
    return snapshot and next(snapshot.factions) ~= nil
end

function Addon:GetSnapshot(id)
    local saved = self.Store.db.characters[id]
    if not saved then return nil end
    local current = self.Core.Characters:GetCurrentID() == id
    local scanState = current and self.Store.error
    local state = (scanState == "error" or scanState == "unavailable") and scanState or "stale"
    if current and not self.Store.error and self.Store.freshID == id and self.Scanner.inWorld then state = "known" end
    return { factions = self.Core.Defaults:Copy(saved.factions), updatedAt = saved.observedAt, state = state }
end

function Addon:GetMatrixNodes(characters, readSnapshot)
    local nodes, seen = {}, {}
    for _, character in ipairs(characters) do
        local snapshot = readSnapshot(character)
        for id, row in pairs(snapshot and snapshot.factions or {}) do
            if not seen[id] then
                seen[id] = true
                nodes[#nodes + 1] = { key = "matrix:faction:" .. id, kind = "faction", factionID = id,
                    title = row.name, children = {} }
            end
        end
    end
    table.sort(nodes, function(a, b)
        if a.title == b.title then return a.factionID < b.factionID end
        return a.title < b.title
    end)
    return nodes
end

function Addon:GetMatrixCell(snapshot, node, character)
    local data = snapshot and snapshot.factions[node.factionID]
    if not data then return { state = "missing" } end
    local state = self.Store:RowState(character.id, node.factionID) == "stale" and (snapshot.state == "known" and "stale" or snapshot.state)
    local scope = data.isAccountWide == nil and "MATRIX.SCOPE_UNKNOWN"
        or (data.isAccountWide and "MATRIX.SCOPE_ACCOUNT_FLAG" or "MATRIX.SCOPE_CHARACTER_FLAG")
    if not self.ReputationDisplay:OrdinaryRank(data) then return { state = state or "unconfirmed", scope = scope } end
    return { state = state, observedAt = data.observedAt, rank = data.reaction, current = data.value - data.minimum,
        maximum = data.maximum - data.minimum, complete = self.ReputationDisplay:IsComplete(data), scope = scope,
        remaining = (not state or state == "stale") and self.ReputationDisplay:GetExaltedRemaining(data) or nil,
        gainID = (not state or state == "stale") and character.id, factionID = node.factionID,
        session = self.Store:GetSessionChange(character.id, node.factionID) }
end

function Addon:GetFactionName(factionID)
    local row = self.Store:GetFactionDirectory()[factionID]
    return row and row.name or self:T("MATRIX.UNKNOWN_REPUTATION", factionID)
end

function Addon:GetMonitoredFactions()
    return self:GetSettings().watchedFactionIDs
end

function Addon:IsMonitored(factionID)
    for _, id in ipairs(self:GetMonitoredFactions()) do if id == factionID then return true end end
    return false
end

function Addon:ToggleMonitored(factionID)
    return self.Store:ToggleWatched(factionID)
end

function Addon:CanToggleMonitored(factionID)
    return self:IsMonitored(factionID) or self.Store:GetFactionDirectory()[factionID] ~= nil
end

function Addon:RefreshCurrentReputation()
    self.Scanner:Scan()
end

Addon.MatrixExtraFields = {
    { id = "session", label = "MATRIX.FIELD_SESSION", defaultVisible = true },
    { id = "scope", label = "MATRIX.FIELD_SCOPE", defaultVisible = true },
}

function Addon:ScanStatus()
    local _, state = self.Store:Get(self.Core.Characters:GetCurrentID())
    local keys = { partial = "FOREVER.PARTIAL", stale = "FOREVER.STALE", error = "FOREVER.ERROR",
        pending = "FOREVER.PENDING", unavailable = "FOREVER.UNAVAILABLE" }
    return self:T(keys[state] or "FOREVER.UNKNOWN")
end

-- Matrix cells offer 固定到屏幕 and, with the action.targets provider
-- (Common/GoalTargets.lua, Core API16), 加入行动中心.
function Addon:BindMatrixRow(row, node, characters)
    if self.GoalTargets then self.GoalTargets:BindRow(row, node, characters)
    elseif self.DisplayReadings then self.DisplayReadings:BindCells(row, node, characters, nil) end
end

-- action.targets adapters. Forever stores ordinary standings only
-- (reaction 1-8 with the standard thresholds; no friendship data). A faction
-- can be a goal when every saved row for it is a confirmed ordinary rank; a
-- non-standard row (unconfirmed) is never projected onto standing ranks.
function Addon:IsGoalFaction(factionID)
    if not self.Store:GetFactionDirectory()[factionID] then return false end
    local seen = false
    for _, snapshot in pairs(self.Store.db.characters) do
        local row = snapshot.factions[factionID]
        if row then
            if not self.ReputationDisplay:OrdinaryRank(row) then return false end
            seen = true
        end
    end
    return seen
end

-- Saved rows are real observations with their own observedAt (reaching a
-- standing is persistent), so an offline character's row is known evidence;
-- a missing row or a current-character scan error is unknown.
function Addon:GetGoalStanding(characterID, factionID)
    local snapshot = characterID and self.Store.db.characters[characterID]
    local row = snapshot and snapshot.factions[factionID]
    if not row then return nil end
    if not self.ReputationDisplay:OrdinaryRank(row) then return { unconfirmed = true, observedAt = row.observedAt } end
    local current = self.Core.Characters:GetCurrentID() == characterID
    local display = self.ReputationDisplay:Get(row)
    return { rank = row.reaction, maxRank = 8, friendship = false, observedAt = row.observedAt,
        known = not (current and self.Store.error) and true or false,
        text = self:T("GOAL.TITLE", display.rank, display.progress) }
end

-- display.readings adapters (Common/DisplayReadings.lua). Cached snapshots only.
function Addon:GetReadingCatalog()
    local accountWide = {}
    for _, snapshot in pairs(self.Store.db and self.Store.db.characters or {}) do
        for factionID, row in pairs(snapshot.factions or {}) do
            if row.isAccountWide == true then accountWide[factionID] = true end
        end
    end
    local list = {}
    for factionID, entry in pairs(self.Store:GetFactionDirectory()) do
        list[#list + 1] = { id = factionID, name = entry.name, accountWide = accountWide[factionID] }
    end
    return list
end

local function ReadingFact(addon, row, stale, observedAt)
    local fact = { status = "ok", observedAt = row.observedAt or observedAt, stale = stale, accountWide = row.isAccountWide == true }
    if not addon.ReputationDisplay:OrdinaryRank(row) then
        fact.label = addon:T("FOREVER.DISPLAY_UNCONFIRMED")
        return fact
    end
    fact.rank, fact.label = row.reaction, addon.Display:Standing(row.reaction)
    fact.complete = addon.ReputationDisplay:IsComplete(row) and true or false
    fact.value, fact.max = row.value - row.minimum, row.maximum - row.minimum
    return fact
end

function Addon:GetReadingFact(characterID, factionID)
    if not self.Store:GetFactionDirectory()[factionID] then return { status = "notApplicable", code = "faction-unknown" } end
    local snapshot = self.Store.db.characters[characterID]
    local row = snapshot and snapshot.factions[factionID]
    if not row then return { status = "unrecorded" } end
    return ReadingFact(self, row, self.Store:RowState(characterID, factionID) == "stale", snapshot.observedAt)
end

-- Account scope: account-wide factions share one value; use the newest
-- observation across characters.
function Addon:GetAccountReadingFact(factionID)
    if not self.Store:GetFactionDirectory()[factionID] then return { status = "notApplicable", code = "faction-unknown" } end
    local best, bestID, flagged
    for id, snapshot in pairs(self.Store.db.characters) do
        local row = snapshot.factions[factionID]
        if row and row.isAccountWide == false then flagged = flagged or "character" end
        if row and row.isAccountWide == true and (not best or row.observedAt > best.observedAt) then best, bestID = row, id end
    end
    if not best then
        return { status = flagged and "notApplicable" or "unrecorded", code = flagged and "character-reputation" or nil }
    end
    return ReadingFact(self, best, self.Store:RowState(bestID, factionID) == "stale")
end
