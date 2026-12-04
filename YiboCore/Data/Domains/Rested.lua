local Core = _G.YiboCore

-- Rested XP, stage 1 (see Docs/Core-双倍经验-三阶段方案.md):
--   * a per-character snapshot of the native rested facts, refreshed on events,
--     on a periodic timer, and stamped with logoutAt when leaving the world;
--   * a bounded calibration log recorded on each fresh login, so a later stage
--     can derive the offline accumulation rate and cap from real samples.
-- No offline estimation is computed or displayed in this stage.
local Rested = Core.Rested or {}
Core.Rested = Rested
Rested.DOMAIN = "rested"
Rested.CALIBRATION_LIMIT = 20
Rested.PERIODIC_SECONDS = 300
-- Shorter gaps (a /reload on a client without PLAYER_ENTERING_WORLD arguments,
-- an instant relog) carry no accumulation signal.
Rested.MIN_OFFLINE_SECONDS = 60
Rested._sessions = Rested._sessions or {}

local LOGOUT_REASONS = { PLAYER_LOGOUT = true, PLAYER_LEAVING_WORLD = true }

local function Now() return (GetServerTime and GetServerTime()) or time() end
local function Number(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end
local function Copy(value) return Core.Defaults:Copy(value) end

local function GetRecord(characterID)
    local db = Core.Database:GetDB()
    return db and db.characters and db.characters.byID and db.characters.byID[characterID]
end

local function StoredSnapshot(characterID)
    local domain = Core.DomainStore:Get(characterID, Rested.DOMAIN)
    return domain and type(domain.data) == "table" and next(domain.data) ~= nil and domain.data or nil
end

-- The first capture of this Lua session remembers the snapshot written by the
-- previous session before any new capture can overwrite it.
local function Session(characterID)
    local session = Rested._sessions[characterID]
    if not session then
        session = { previous = StoredSnapshot(characterID) }
        Rested._sessions[characterID] = session
    end
    return session
end

-- PLAYER_ENTERING_WORLD(isInitialLogin, isReloadingUi). Loading screens and
-- /reload are not logins. A client that passes no arguments treats the first
-- entering-world of the Lua session as the login (reload gaps are filtered by
-- MIN_OFFLINE_SECONDS).
local function ObserveEnteringWorld(session, reason, args)
    if reason ~= "PLAYER_ENTERING_WORLD" or session.decided then return end
    session.decided = true
    local initial, reloading = args and args[1], args and args[2]
    if initial == true or (initial == nil and reloading ~= true) then session.pendingLogin = true end
end

local function IsCapped(snapshot)
    return snapshot.xpDisabled == true
        or (Number(snapshot.maxLevel) and Number(snapshot.level) and snapshot.level >= snapshot.maxLevel)
end

-- While the world is being torn down (PLAYER_LOGOUT / PLAYER_LEAVING_WORLD)
-- the unit API can answer with an empty XP bar: Forever 1.60 recorded
-- xp = 0, xpMax = 0, restedXP = 0, isResting = false for characters standing
-- in an inn. Such a read is not a fact; an uncapped character always has a
-- positive XP bar.
local function Plausible(row, previous)
    if type(row) ~= "table" then return false end
    if IsCapped(row) then return true end
    if not Number(row.xpMax) or row.xpMax <= 0 then return false end
    if type(previous) == "table" and Number(previous.level) and Number(row.level) and row.level < previous.level then return false end
    return true
end
Rested.IsPlausibleSnapshot = Plausible

local function AddCalibrationSample(characterID, previous, current, now)
    if type(previous) ~= "table" or not Number(previous.snapshotAt) or not Number(previous.restedXP) then return end
    if IsCapped(previous) or not Plausible(previous) then return end
    local offlineFrom = Number(previous.logoutAt) and previous.logoutAt or previous.snapshotAt
    local offline = now - offlineFrom
    if offline < Rested.MIN_OFFLINE_SECONDS then return end
    local record = GetRecord(characterID)
    if not record then return end
    local log = type(record.restedCalibration) == "table" and record.restedCalibration or {}
    log.version = 1
    log.samples = type(log.samples) == "table" and log.samples or {}
    local target = Core._private.target
    log.samples[#log.samples + 1] = {
        at = now, offlineSeconds = offline, logoutEstimated = not Number(previous.logoutAt),
        prevRestedXP = previous.restedXP, prevXPMax = previous.xpMax, prevLevel = previous.level,
        prevIsResting = previous.isResting == true, newRestedXP = current.restedXP, newXPMax = current.xpMax,
        newLevel = current.level,
        traitRank = previous.traitRank, traitRankAtLogin = current.traitRank,
        target = target and target.id,
    }
    while #log.samples > Rested.CALIBRATION_LIMIT do table.remove(log.samples, 1) end
    record.restedCalibration = log
end

local function Capture(context)
    local characterID, reason = context.characterID, context.reason
    local session = Session(characterID)
    local native = Core._private.currentEvent
    ObserveEnteringWorld(session, reason, native and native.event == reason and native or nil)
    local now = Now()
    local row, state = Core.Client:ReadRested()
    local stored = StoredSnapshot(characterID)
    if row and not Plausible(row, stored) then
        -- Keep the last good facts; an implausible read never overwrites them.
        row, state = nil, "not-yet-scanned"
    end
    if not row then
        -- Keep the last good values; still record when the character left.
        local last = LOGOUT_REASONS[reason] and stored
        if last then
            last.logoutAt, last.source = now, reason
            return last, "known"
        end
        return nil, state or "unavailable"
    end
    row.snapshotAt, row.source = now, reason
    if LOGOUT_REASONS[reason] then row.logoutAt = now end
    if session.pendingLogin then
        session.pendingLogin = nil
        AddCalibrationSample(characterID, session.previous, row, now)
    end
    Rested:StartPeriodic()
    return row, "known"
end

Core.DataDomains:Register("YiboCore", {
    id = Rested.DOMAIN, version = 1,
    events = { PLAYER_ENTERING_WORLD = true, PLAYER_XP_UPDATE = true, UPDATE_EXHAUSTION = true,
        PLAYER_UPDATE_RESTING = true, PLAYER_LEVEL_UP = true, ZONE_CHANGED_NEW_AREA = true,
        PLAYER_LOGOUT = true, PLAYER_LEAVING_WORLD = true },
    Collect = Capture,
})

-- Periodic save keeps the in-memory snapshot recent for logout estimation.
-- WoW writes SavedVariables only on logout, /reload or a clean exit; a hard
-- client crash keeps the snapshot from the last write.
function Rested:CaptureNow(reason)
    if not Core:IsInitialized() then return false end
    local characterID = Core.Characters:GetCurrentID()
    if not characterID or not GetRecord(characterID) then return false end
    local data, state = Capture({ characterID = characterID, reason = reason or "periodic" })
    if type(data) ~= "table" or state ~= "known" then return false end
    Core._private.CommitCollectedDomain(characterID, self.DOMAIN, data, "known", { reason = reason or "periodic" })
    return true
end

function Rested:StartPeriodic()
    if self._ticking or not (C_Timer and C_Timer.After) then return end
    self._ticking = true
    local function Tick()
        self:CaptureNow("periodic")
        C_Timer.After(self.PERIODIC_SECONDS, Tick)
    end
    C_Timer.After(self.PERIODIC_SECONDS, Tick)
end

-- Read-only public views (`rested-xp:1`). Returned tables are copies.
function Rested:GetSnapshot(characterID)
    local snapshot = type(characterID) == "string" and StoredSnapshot(characterID) or nil
    return snapshot
end

function Rested:GetCalibrationSamples(characterID)
    local record = type(characterID) == "string" and GetRecord(characterID)
    local log = record and record.restedCalibration
    return type(log) == "table" and type(log.samples) == "table" and Copy(log.samples) or {}
end

-- The client's level cap as last observed for the logged-in character. Read
-- per table cell, so it inspects the stored value without copying it.
function Rested:GetMaxLevelHint()
    local currentID = Core.Characters and Core.Characters:GetCurrentID()
    local record = currentID and GetRecord(currentID)
    local domain = record and record.domains and record.domains[self.DOMAIN]
    local value = domain and type(domain.data) == "table" and domain.data.maxLevel
    return Number(value) and value or nil
end

-- Display descriptor. state:
--   "live"      current character, captured: percent of this level's XP bar
--   "last"      offline character: last recorded percent (no estimation)
--   "none"      never captured (blank, never 0%)
--   "max"       at the level cap (blank)
--   "disabled"  XP gain turned off (blank)
-- `data` may be supplied by a field Read (already a copy); otherwise the stored
-- snapshot is read.
function Rested:Describe(character, data, currentID, maxLevelHint)
    if type(character) ~= "table" then return { state = "none" } end
    if data == nil then
        local domain = character.domains and character.domains[self.DOMAIN]
        data = domain and domain.data
    end
    if type(data) ~= "table" or not Number(data.restedXP) then
        local level, cap = tonumber(character.level), maxLevelHint
        if level and Number(cap) and level >= cap then return { state = "max" } end
        return { state = "none" }
    end
    if data.xpDisabled == true then return { state = "disabled", data = data } end
    local level = math.max(tonumber(character.level) or 0, tonumber(data.level) or 0)
    local cap = Number(data.maxLevel) and data.maxLevel or maxLevelHint
    if Number(cap) and level >= cap then return { state = "max", data = data } end
    if not Number(data.xpMax) or data.xpMax <= 0 then return { state = "none", data = data } end
    local percent = math.floor(data.restedXP * 100 / data.xpMax + 0.5)
    local live = currentID ~= nil and character.id == currentID
    return { state = live and "live" or "last", percent = percent, data = data,
        logoutEstimated = not live and not Number(data.logoutAt) or nil }
end

function Rested:IsApplicable(descriptor)
    local state = descriptor and descriptor.state
    return state == "live" or state == "last" or state == "none"
end

Core.Capabilities:Register("rested-xp", 1)
