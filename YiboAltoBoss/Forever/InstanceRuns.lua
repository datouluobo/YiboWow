if not _G.YAB.CoreReady then return end
local YAB, Core = _G.YAB, _G.YiboCore
local Store = YAB.Store
local Catalog = YAB.ForeverDungeonCatalog
local normalDifficulty, stockadeID = 1, 34
local stockadeSample = { 2756, 2757, 2758, 2759, 2760 }
local verifiedEncounters = {}
for _, encounterID in ipairs(stockadeSample) do verifiedEncounters[encounterID] = true end
-- Dungeons whose complete boss list is verified on this client (build 71139
-- probe). Only these can be Action Center goals (Forever/GoalTargets.lua);
-- other dungeons keep "pending verification" progress.
YAB.ForeverVerifiedDungeons = { [stockadeID] = stockadeSample }
YAB.ForeverNormalDifficulty = normalDifficulty

local function GetNormalDungeon()
    local name, instanceType, difficulty, _, _, _, _, instanceID = GetInstanceInfo()
    if instanceType == "party" and difficulty == normalDifficulty and type(instanceID) == "number" and instanceID > 0 then
        return instanceID .. ":" .. normalDifficulty, instanceID, name
    end
end

local function EnterWorld(id, instanceKey, instanceID, name)
    local db = Store.db
    local snapshot = db.instanceSnapshots[id]
    if not snapshot and not instanceKey then return end
    snapshot = snapshot or { coverage = "partial", lockouts = {} }
    snapshot.runs = snapshot.runs or {}
    local now = GetServerTime()
    local changed
    for key, run in pairs(snapshot.runs) do
        if key ~= instanceKey and not run.leftAt then
            run.leftAt, run.observedAt = now, now
            changed = true
        end
    end
    local run = snapshot.runs[instanceKey]
    -- A reload inside the same dungeon preserves the open visit.
    if instanceKey and (not run or run.leftAt) then
        snapshot.runs[instanceKey] = {
            source = "live", enteredAt = now, observedAt = now, bosses = {},
            bossCount = instanceID == stockadeID and #stockadeSample or nil,
        }
        if not name or name == "" then
            name = Catalog[instanceID] and YAB.Text("FOREVER.DUNGEON_" .. instanceID)
                or YAB.Text("FOREVER.DUNGEON_ID", instanceID)
        end
        db.instances[instanceKey] = { key = instanceKey, name = name }
        changed = true
    end
    if not changed then return end
    snapshot.observedAt = now
    db.instanceSnapshots[id] = snapshot
    return true
end

local function RecordKill(id, encounterID, name, difficulty, _, success)
    if success ~= 1 or difficulty ~= normalDifficulty or type(encounterID) ~= "number" or encounterID <= 0 then return end
    local instanceKey, instanceID = GetNormalDungeon()
    if not instanceKey then return end
    if instanceID == stockadeID and not verifiedEncounters[encounterID] then return end
    local snapshot = Store.db.instanceSnapshots[id]
    local run = snapshot and snapshot.runs and snapshot.runs[instanceKey]
    if not run or run.leftAt then return end
    for _, boss in ipairs(run.bosses) do
        if boss.encounterID == encounterID then
            if boss.killed then return end
            boss.killed, boss.name = true, name
            run.observedAt = GetServerTime()
            snapshot.observedAt = run.observedAt
            return true
        end
    end
    run.bosses[#run.bosses + 1] = { encounterID = encounterID, name = name, killed = true }
    run.observedAt = GetServerTime()
    snapshot.observedAt = run.observedAt
    return true
end

function YAB.RegisterForeverInstanceEvents()
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("ENCOUNTER_END")
    frame:SetScript("OnEvent", function(_, event, ...)
        local id = Core.Characters:GetCurrentID()
        if not id then return end
        local changed
        if event == "PLAYER_ENTERING_WORLD" then
            changed = EnterWorld(id, GetNormalDungeon())
        else
            changed = RecordKill(id, ...)
        end
        if changed then
            Core.AccountView:NotifyPageChanged("alto-lockouts")
            if YAB.GoalTargets then YAB.GoalTargets:NotifyChanged(id) end
        end
    end)
end
