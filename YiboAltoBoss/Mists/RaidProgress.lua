if _G.YAB and _G.YAB.CoreReady == false then return end
local YAB, Core = _G.YAB, _G.YiboCore
local Evidence = {}
YAB.RaidProgress = Evidence
local function Now() return GetServerTime and GetServerTime() or time() end
local function Text(key, ...) return Core.Locale:Get("YiboAltoBoss", key, ...) end
local function Record(id)
    local key = YAB.PlannedTargets:LegacyKey(id)
    return key and YiboAltoBossDB.characters and YiboAltoBossDB.characters[key]
end
local function Selection(target)
    local definition = YAB.TargetCatalog:Get(target.catalogID)
    if not definition or not definition.isRaid then return end
    local difficultyID = YAB.TargetCatalog:CanonicalDifficulty(target.catalogID, target.difficultyID)
    for _, difficulty in ipairs(definition.difficulties or {}) do if difficulty.id == difficultyID and difficulty.complete then
        local ids, chosen = {}, {}
        for _, id in ipairs(target.encounterIDs or {}) do chosen[id] = true end
        for _, boss in ipairs(difficulty.encounters) do
            if target.scope == "all" or chosen[boss.id] then ids[#ids + 1] = boss.id end
        end
        if #ids > 0 then return definition.mapID, difficultyID, ids end
    end end
end
local function Bucket(record, mapID, difficultyID, create)
    if not record then return end
    if create then record.raidProgress = record.raidProgress or {} end
    local key = tostring(mapID) .. ":" .. tostring(difficultyID)
    local root = record.raidProgress
    if create then root[key] = root[key] or { automatic = {}, manual = {} } end
    return root and root[key]
end
local function Current(entry, cycle)
    return entry and entry.completed == true and entry.cycleKey == cycle
        and type(entry.validUntil) == "number" and entry.validUntil > Now()
end
-- A missing row only proves absence after a complete server enumeration.
-- Another difficulty on this map may share a lockout; never infer across it.
local function ReadBoss(record, raid, boss, cycle, boundary, now)
    local result = { id = boss.canonicalID or boss.id, name = boss.name, state = "unknown" }
    if not record then result.reason = "CHARACTER"; return result end
    if not cycle or boundary <= now then result.reason = "RESET"; return result end
    local bucket = Bucket(record, raid.mapID, raid.difficultyID)
    for _, kind in ipairs({ "automatic", "manual" }) do
        local entry = bucket and bucket[kind] and bucket[kind][boss.id]
        if Current(entry, cycle) and type(entry.observedAt) == "number" and entry.observedAt > 0 and entry.observedAt <= now then
            result.state, result.source = "killed", entry.source
            result.observedAt, result.validUntil = entry.observedAt, math.min(entry.validUntil, boundary)
            return result
        end
    end
    local at = record.instanceLockoutsObservedAt
    if type(at) ~= "number" or at <= 0 or at > now or type(record.instanceLockouts) ~= "table" then
        result.reason = "SCAN"; return result
    end
    if not record.targetLockoutCycles or record.targetLockoutCycles.weekly ~= cycle then
        result.reason = "STALE"; return result
    end
    local lock = record.instanceLockouts[raid.mapID .. ":" .. raid.difficultyID]
    if not lock then
        if record.lockoutsCompleteAt ~= at then result.reason = "SCAN"; return result end
        for _, other in pairs(record.instanceLockouts) do
            if other.instanceID == raid.mapID then result.reason = "MODE"; return result end
        end
        result.state, result.source = "open", "scan"
        result.observedAt, result.validUntil = at, boundary
        return result
    end
    if not lock.locked or lock.instanceID ~= raid.mapID or lock.difficultyID ~= raid.difficultyID
        or type(lock.resetAt) ~= "number" or lock.resetAt <= now then result.reason = "SCAN"; return result end
    result.source, result.observedAt, result.validUntil = "lockout", at, math.min(boundary, lock.resetAt)
    local found
    for _, item in ipairs(lock.bosses or {}) do
        if item.encounterID == boss.id then
            if found or type(item.killed) ~= "boolean" then return result end
            found = item
        end
    end
    if found then result.state = found.killed and "killed" or "open" end
    return result
end

function Evidence:Query(request)
    if type(request) ~= "table" or type(request.characterID) ~= "string" or type(request.raids) ~= "table" then return nil, "invalid-request" end
    local cycle, boundary = YAB.PlannedTargets:Period("weekly")
    local record, now = Record(request.characterID), Now()
    local result = { characterID = request.characterID, cycleKey = cycle, validUntil = boundary, raids = {} }
    for index, raid in ipairs(request.raids) do
        if type(raid) ~= "table" or type(raid.mapID) ~= "number" or type(raid.difficultyID) ~= "number"
            or (raid.encounterIDs ~= nil and type(raid.encounterIDs) ~= "table") then return nil, "invalid-raid" end
        local row = { mapID = raid.mapID, difficultyID = raid.difficultyID, covered = false, bosses = {} }
        result.raids[index] = row
        local definition = YAB.TargetCatalog:FindInstance(raid.mapID)
        if definition and definition.isRaid and definition.mapID == raid.mapID then
            for _, d in ipairs(definition.difficulties) do
                if d.id == raid.difficultyID and d.complete and d.trackable ~= false then
                    local byID, ids, seen = {}, {}, {}
                    row.covered = #d.encounters > 0
                    for _, boss in ipairs(d.encounters) do
                        local id = boss.canonicalID or boss.id
                        if byID[id] or seen[boss.id] then row.covered = false end
                        byID[id], seen[boss.id], ids[#ids + 1] = boss, true, id
                    end
                    if row.covered then
                        for _, id in ipairs(raid.encounterIDs or ids) do
                            local boss = byID[id]
                            row.bosses[#row.bosses + 1] = boss and ReadBoss(record, raid, boss, cycle, boundary, now)
                                or { id = id, state = "unknown" }
                        end
                    end
                    break
                end
            end
        end
    end
    return result
end

function Evidence:Notify(id)
    local plans = YAB.PlannedTargets
    if plans.evidenceRef then Core.Contracts:NotifyChanged(plans.OWNER, plans.evidenceRef, { characterID = id }) end
end
local function Changed(id)
    Evidence:Notify(id)
    if YAB.PersistDB then YAB.PersistDB() end
    YAB.PlannedTargets:ScheduleChange()
end
function Evidence:Observe(id, mapID, difficultyID, encounterID)
    local cycle, boundary = YAB.PlannedTargets:Period("weekly")
    local record = Record(id)
    if not cycle or not record then return end
    local bucket = Bucket(record, mapID, difficultyID, true)
    if Current(bucket.automatic[encounterID], cycle) then return end
    bucket.automatic[encounterID] = { completed = true, cycleKey = cycle, validUntil = boundary,
        observedAt = Now(), source = "encounter" }
    Changed(id); return true
end
function Evidence:Apply(id, target, progress)
    local mapID, difficultyID, ids = Selection(target)
    local cycle, boundary = YAB.PlannedTargets:Period("weekly")
    if not mapID or not cycle then return progress end
    local bucket = Bucket(Record(id), mapID, difficultyID)
    if not bucket then return progress end
    local known, killed, supplied, manual, observed = {}, 0, false, false, progress.observedAt
    for _, boss in ipairs(progress.lockout and progress.lockout.bosses or {}) do
        if type(boss.killed) == "boolean" then known[boss.encounterID or false] = boss.killed end
    end
    for _, encounterID in ipairs(ids) do
        local automatic = bucket.automatic and bucket.automatic[encounterID]
        local confirmation = bucket.manual and bucket.manual[encounterID]
        local entry = Current(automatic, cycle) and automatic or (Current(confirmation, cycle) and confirmation)
        if entry then
            known[encounterID], supplied = true, true
            manual = manual or entry.source == "manual"
            observed = math.max(observed or 0, entry.observedAt or 0)
        end
        if known[encounterID] == true then killed = killed + 1 end
    end
    if not supplied then return progress end
    local complete, verified = killed == #ids, true
    for _, encounterID in ipairs(ids) do
        if known[encounterID] == nil and not (progress.state == "ready" and not progress.lockout) then verified = false end
    end
    progress.killed, progress.total, progress.observedAt = killed, #ids, observed
    progress.cycleKey, progress.validUntil, progress.kind = cycle, boundary, "weekly"
    progress.state = complete and "completed" or (verified and "ready" or "unknown")
    progress.freshness = verified and "known" or "partial"
    if complete then
        progress.evidenceSource = manual and "manual" or "encounter"
        progress.reason = Text(manual and "GOAL.MANUAL_COMPLETE" or "GOAL.ENCOUNTER_COMPLETE")
    elseif verified then progress.reason = string.format(Text("UI.D_D_BOSSES"), killed, #ids) end
    return progress
end
function Evidence:Actions(id, target, intent)
    local mapID, difficultyID, ids = Selection(target)
    local cycle, boundary = YAB.PlannedTargets:Period("weekly")
    local record, meta = Record(id), YiboAltoBossDB.plannedTargetSource
    if not mapID or not cycle or not record or not meta then return end
    local character = Core.Characters:Get(id, { identityOnly = true })
    local name = Core.Characters:FormatName(character, { nameMode = "original", realmMode = "full" })
    local title = YAB.PlannedTargets:Describe(target)
    local bucket, hasManual = Bucket(record, mapID, difficultyID), false
    for _, bossID in ipairs(ids) do if Current(bucket and bucket.manual and bucket.manual[bossID], cycle) then hasManual = true end end
    local function Action(method, label, confirmation)
        return { id = method, method = method, label = Text(label),
            confirmation = Text(confirmation, name, title, date("%m-%d %H:%M", boundary)),
            cycleKey = cycle, sourceEpoch = meta.sourceEpoch, revision = meta.revision,
            request = { intent = Core.Defaults:Copy(intent), cycleKey = cycle, sourceEpoch = meta.sourceEpoch, revision = meta.revision } }
    end
    local actions = { Action("ConfirmCycle", "GOAL.CONFIRM_CYCLE", "GOAL.CONFIRM_CYCLE_TEXT") }
    if hasManual then actions[#actions + 1] = Action("RevokeCycle", "GOAL.REVOKE_CYCLE", "GOAL.REVOKE_CYCLE_TEXT") end
    return actions
end
function Evidence:Confirm(request, revoke)
    local clean, err = YAB.GoalTargets:Normalize({ intent = request.intent })
    if not clean or clean.needsConfiguration then return nil, err or Text("UI.TARGET_PARAMETERS_UNCONFIRMED") end
    local target, id = clean.intent.conditions, clean.intent.scope.characterID
    local mapID, difficultyID, ids = Selection(target)
    local cycle, boundary = YAB.PlannedTargets:Period("weekly")
    local meta = YiboAltoBossDB.plannedTargetSource
    if not mapID or not cycle or cycle ~= request.cycleKey or not meta
        or meta.sourceEpoch ~= request.sourceEpoch or meta.revision ~= request.revision then
        return nil, Text("GOAL.CONFIRM_STALE")
    end
    local record = Record(id)
    if not record then return nil, Text("UI.CHARACTER_NOT_FOUND") end
    local bucket = Bucket(record, mapID, difficultyID, true)
    for _, bossID in ipairs(ids) do
        bucket.manual[bossID] = { completed = not revoke, source = "manual", cycleKey = cycle,
            observedAt = Now(), validUntil = boundary }
    end
    Changed(id)
    return { message = Text(revoke and "GOAL.CONFIRM_REVOKED" or "GOAL.CONFIRM_SAVED") }
end
