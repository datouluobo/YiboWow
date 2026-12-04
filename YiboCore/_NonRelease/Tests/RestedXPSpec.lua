-- Rested XP stage 1: snapshot on events, periodic save, logout vs estimated
-- logout, calibration samples and bound, archive display states, column
-- hiding, and server-time usage. Real Core manifests in the synthetic client.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/RestedXPSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local GUID = "Player-6957-0RESTED1"
local BASE = os.time({ year = 2026, month = 12, day = 3, hour = 17, min = 40, sec = 0 })

local function Configure(state)
    return function(env)
        env.TEST_GUID = GUID
        env.NOW = state.now
        -- Server time is the only clock: local time() is deliberately wrong.
        env.GetServerTime = function() return env.NOW end
        env.time = function() return 1 end
        env.UnitLevel = function() return state.level end
        env.UnitXP = function() return state.xp end
        env.UnitXPMax = function() return state.xpMax end
        env.GetXPExhaustion = function() return state.rested end
        env.IsResting = function() return state.resting end
        env.IsXPUserDisabled = function() return state.disabled end
        env.GetZoneText = function() return state.zone end
        env.GetMaxLevelForPlayerExpansion = state.maxLevelAPI
        env.MAX_PLAYER_LEVEL = state.maxConstant
        if state.trait then
            env.Constants.LegacyConsts = { LEGACY_TREE_ADVENTURE_ID = 1043 }
            env.C_Traits = {
                GetConfigIDByTreeID = function(tree) return tree == 1043 and 77 or nil end,
                ConfigHasStagedChanges = function() return false end,
                GetNodeInfo = function(config, node)
                    if config == 77 and node == 110301 then return { ranksPurchased = state.trait, maxRanks = 5 } end
                end,
            }
        end
    end
end

local function Login(target, saved, state, initial, reload)
    local env, core, event, flush = Boot(target, saved, nil, Configure(state))
    event("ADDON_LOADED"); event("PLAYER_LOGIN")
    event("PLAYER_ENTERING_WORLD", initial ~= false, reload == true)
    return env, core, event, flush
end

local function Snapshot(core) return core.Rested:GetSnapshot(GUID) end
local function Saved(core) return core.Defaults:Copy(core.Database:GetDB()) end
local function Periodic(env)
    local found, count = nil, 0
    for _, timer in ipairs(env.TEST_TIMERS) do
        if timer[1] == 300 then found = timer; count = count + 1 end
    end
    return found, count
end

local state = { now = BASE, level = 20, xp = 1000, xpMax = 8800, rested = nil, resting = false,
    disabled = false, zone = "艾尔文森林", maxLevelAPI = function() return 70 end, trait = 1 }

-- 1. First login: snapshot from native facts, nil exhaustion is 0, no sample.
local env, core, event, flush = Login("Forever", nil, state)
Check(core:IsInitialized(), "Core ready")
Check(core:HasCapability("rested-xp", 1), "rested-xp:1 capability")
local snap = Snapshot(core)
Check(snap and snap.restedXP == 0, "nil GetXPExhaustion recorded as 0")
Check(snap.xp == 1000 and snap.xpMax == 8800 and snap.level == 20, "xp / xpMax / level")
Check(snap.isResting == false and snap.xpDisabled == false, "resting / xp-disabled flags")
Check(snap.maxLevel == 70 and snap.maxLevelSource == "GetMaxLevelForPlayerExpansion", "max level from the expansion API")
Check(snap.zone == "艾尔文森林", "zone name for display")
Check(snap.snapshotAt == BASE, "snapshot uses server time, not local time()")
Check(snap.source == "PLAYER_ENTERING_WORLD", "source flag")
Check(snap.logoutAt == nil, "no logout while online")
Check(snap.traitRank == 1 and snap.traitMaxRanks == 5, "精神抖擞 rank annotated when the tree is readable")
Check(#core.Rested:GetCalibrationSamples(GUID) == 0, "no calibration sample without a previous snapshot")

-- 2. Each native event refreshes the snapshot.
local function Step(eventName, change, check, label, ...)
    env.NOW = env.NOW + 10; change(); event(eventName, ...)
    local current = Snapshot(core)
    Check(current.source == eventName and current.snapshotAt == env.NOW and check(current), label)
end
Step("PLAYER_XP_UPDATE", function() state.xp = 2500 end, function(s) return s.xp == 2500 end, "PLAYER_XP_UPDATE", "player")
Step("UPDATE_EXHAUSTION", function() state.rested = 4400 end, function(s) return s.restedXP == 4400 end, "UPDATE_EXHAUSTION")
Step("PLAYER_UPDATE_RESTING", function() state.resting = true end, function(s) return s.isResting == true end, "PLAYER_UPDATE_RESTING")
Step("ZONE_CHANGED_NEW_AREA", function() state.zone = "暴风城" end, function(s) return s.zone == "暴风城" end, "ZONE_CHANGED_NEW_AREA")
Step("PLAYER_LEVEL_UP", function() state.level, state.xp, state.xpMax = 21, 0, 9000 end,
    function(s) return s.level == 21 and s.xpMax == 9000 end, "PLAYER_LEVEL_UP", 21)

-- 3. Periodic save: one 300 s timer, re-armed after it runs.
local timer, count = Periodic(env)
Check(timer and count == 1, "one periodic timer armed")
env.NOW = env.NOW + 300; state.rested = 4500
env.TEST_TIMERS = {}; timer[2]()
Check(Snapshot(core).source == "periodic" and Snapshot(core).restedXP == 4500 and Snapshot(core).snapshotAt == env.NOW, "periodic capture")
local _, rearmed = Periodic(env)
Check(rearmed == 1, "periodic timer re-armed once")

-- 4. Clean logout stamps logoutAt (server time) with the final snapshot.
env.NOW = env.NOW + 5
event("PLAYER_LOGOUT")
snap = Snapshot(core)
Check(snap.logoutAt == env.NOW and snap.snapshotAt == env.NOW and snap.source == "PLAYER_LOGOUT", "logout writes logoutAt and final snapshot")
local logoutAt = snap.logoutAt
local saved = Saved(core)

-- 5. Next login 8 h later: calibration sample from the previous snapshot.
state.now = logoutAt + 8 * 3600; state.rested = 9000; state.resting = true; state.trait = 2
env, core, event, flush = Login("Forever", saved, state)
local samples = core.Rested:GetCalibrationSamples(GUID)
Check(#samples == 1, "one calibration sample on a fresh login")
local sample = samples[1]
Check(sample.offlineSeconds == 8 * 3600 and sample.logoutEstimated == false, "offline seconds from the clean logout")
Check(sample.prevRestedXP == 4500 and sample.prevXPMax == 9000 and sample.prevLevel == 21 and sample.prevIsResting == true, "previous facts")
Check(sample.newRestedXP == 9000 and sample.newXPMax == 9000 and sample.newLevel == 21, "observed facts after login")
Check(sample.traitRank == 1 and sample.traitRankAtLogin == 2 and sample.target == "Forever", "trait ranks and client target")
Check(sample.at == state.now, "sample time is server time")
Check(Snapshot(core).logoutAt == nil, "new session snapshot clears logoutAt")

-- 6. /reload and loading screens never add samples.
saved = Saved(core)
state.now = state.now + 30
env, core, event, flush = Login("Forever", saved, state, false, true)
Check(#core.Rested:GetCalibrationSamples(GUID) == 1, "/reload adds no sample")
event("PLAYER_ENTERING_WORLD", false, false)
Check(#core.Rested:GetCalibrationSamples(GUID) == 1, "loading screen adds no sample")

-- 7. No clean logout (crash): offline time from the last snapshot, flagged.
env.NOW = env.NOW + 100; state.rested = 9100; event("PLAYER_XP_UPDATE", "player")
local lastSnapshotAt = Snapshot(core).snapshotAt
saved = Saved(core)
state.now = lastSnapshotAt + 3600
env, core, event, flush = Login("Forever", saved, state)
samples = core.Rested:GetCalibrationSamples(GUID)
Check(#samples == 2 and samples[2].logoutEstimated == true and samples[2].offlineSeconds == 3600, "crash: estimated logout from snapshotAt")

-- 8. Instant relog under the threshold adds no sample.
event("PLAYER_LOGOUT"); saved = Saved(core)
state.now = Snapshot(core).logoutAt + 20
env, core, event, flush = Login("Forever", saved, state)
Check(#core.Rested:GetCalibrationSamples(GUID) == 2, "relog under 60 s adds no sample")

-- 9. Bounded: 25 more logins keep the newest 20.
for _ = 1, 25 do
    event("PLAYER_LOGOUT"); saved = Saved(core)
    state.now = Snapshot(core).logoutAt + 7200
    env, core, event, flush = Login("Forever", saved, state)
end
samples = core.Rested:GetCalibrationSamples(GUID)
Check(#samples == 20, "calibration log bounded to 20")
Check(samples[20].at == state.now and samples[1].at == state.now - 19 * 7200, "oldest samples dropped first")
local raw = core.Database:GetDB().characters.byID[GUID].restedCalibration
Check(raw.version == 1, "calibration log versioned")
samples[1].at = -1
Check(core.Rested:GetCalibrationSamples(GUID)[1].at ~= -1, "public samples are copies")

-- 10. Display states in the character archive.
local field = core.Fields._definitions["character.rested-xp"]
Check(field and field.defaultVisible == true and field.defaultPreviewVisible == false, "main table on, hover off")
local db = core.Database:GetDB()
local function Add(id, level, data)
    db.characters.byID[id] = { id = id, name = id, realm = "", class = "MAGE", level = level, seenOrder = #core.Characters:GetAll() + 1,
        domains = data and { rested = { schemaVersion = 1, state = "known", updatedAt = BASE, revision = 1, data = data } } or nil }
    db.characters.seenOrder[id] = db.characters.byID[id].seenOrder
end
Add("offline", 30, { restedXP = 7392, xpMax = 17600, xp = 0, level = 30, isResting = true, maxLevel = 70, snapshotAt = BASE, logoutAt = BASE })
Add("crashed", 25, { restedXP = 1000, xpMax = 10000, xp = 0, level = 25, isResting = false, maxLevel = 70, snapshotAt = BASE })
Add("never", 12, nil)
Add("zero", 40, { restedXP = 0, xpMax = 20000, xp = 0, level = 40, isResting = false, maxLevel = 70, snapshotAt = BASE, logoutAt = BASE })
Add("capped", 70, { restedXP = 0, xpMax = 0, xp = 0, level = 70, isResting = true, maxLevel = 70, snapshotAt = BASE, logoutAt = BASE })
Add("cappedNever", 70, nil)
Add("disabled", 33, { restedXP = 500, xpMax = 15000, xp = 0, level = 33, isResting = false, xpDisabled = true, maxLevel = 70, snapshotAt = BASE, logoutAt = BASE })
core.Characters:InvalidateAllCache()
local byID = {}
for _, character in ipairs(core.Characters:GetAll()) do byID[character.id] = character end
local function Text(id) return (core.Fields:FormatValue(byID[id], field)) end
local current = byID[GUID]
-- 9100 / 9000: rested may exceed one level bar; percent is not clamped.
Check(Text(GUID) == "101%", "current character: live percent, got " .. tostring(Text(GUID)))
Check(Text("offline") == "上次 42%", "offline: last recorded percent")
Check(Text("never") == "", "never captured: blank, not 0%")
Check(Text("zero") == "上次 0%", "captured with zero rested: 0%")
Check(Text("capped") == "" and Text("cappedNever") == "", "max level: blank")
Check(Text("disabled") == "", "xp disabled: blank")
local loopNow = env.NOW
env.NOW = BASE + 3600
local tip = field.GetTooltip(core.Fields:GetValue(byID["offline"], field), byID["offline"])
local tipText = table.concat(tip, "\n")
Check(tipText:find("记录于 今天 17:40", 1, true), "tooltip: recorded time")
env.NOW = BASE + 86400
Check(table.concat(field.GetTooltip(core.Fields:GetValue(byID["offline"], field), byID["offline"]), "\n"):find("记录于 昨天 17:40", 1, true), "tooltip: yesterday")
env.NOW = BASE + 3 * 86400
Check(table.concat(field.GetTooltip(core.Fields:GetValue(byID["offline"], field), byID["offline"]), "\n"):find("记录于 12-03 17:40", 1, true), "tooltip: older date")
env.NOW = loopNow
Check(tipText:find("记录时在休息", 1, true) and not tipText:find("最后一次快照", 1, true), "tooltip: clean logout has no estimate note")
tipText = table.concat(field.GetTooltip(core.Fields:GetValue(byID["crashed"], field), byID["crashed"]), "\n")
Check(tipText:find("未记录到正常下线", 1, true), "tooltip: estimated logout flagged")
tipText = table.concat(field.GetTooltip(core.Fields:GetValue(current, field), current), "\n")
Check(tipText:find("正在休息", 1, true) and not tipText:find("记录于", 1, true), "tooltip: live character")
Check(field.GetTooltip(nil, byID["never"]) == nil, "no tooltip on blank cells")

-- 11. Column hides only when every character in the view cannot earn XP.
local Helpers = core.AccountView._internal
local function HasRested(list)
    for _, item in ipairs(Helpers.GetArchiveFields(false, list)) do if item.id == "character.rested-xp" then return true end end
    return false
end
Check(HasRested({ byID["capped"], byID["never"] }), "column kept when one row can earn XP")
Check(not HasRested({ byID["capped"], byID["cappedNever"], byID["disabled"] }), "column hidden when all rows are capped / disabled")
local inPreview = false
for _, item in ipairs(Helpers.GetArchiveFields(true, core.Characters:GetAll())) do if item.id == "character.rested-xp" then inPreview = true end end
Check(not inPreview, "hover preview excludes the field by default")

-- 12. Archive renders the column and cells; English strings resolve.
core.AccountView:ShowPage("characters"); flush()
Check(not core.AccountView._pages.characters.lastError, "archive renders: " .. tostring(core.AccountView._pages.characters.lastError))
local instance = core.AccountView.frame.instances.characters
local header, found = instance.listHeader.dynamicCells, false
for _, cell in ipairs(header) do if cell.shown and cell:GetText() == "双倍经验" then found = true end end
Check(found, "archive header shows 双倍经验")
local cellTexts = {}
for _, row in ipairs(instance.rows) do
    if row.shown then for _, cell in ipairs(row.dynamicCells or {}) do if cell.shown then cellTexts[cell:GetText()] = true end end end
end
Check(cellTexts["上次 42%"] and cellTexts["101%"], "archive cells show live and last percent")
Check(core:Text("CORE.RESTED_XP") == "双倍经验", "zh resource")
core.Locale.language = "en"
Check(core:Text("CORE.RESTED_LAST_PERCENT", 42) == "Last 42%" and core:Text("CORE.RESTED_XP") == "Rested XP", "en resources")
core.Locale.language = "zh"

-- 13. Mists: max level falls back to MAX_PLAYER_LEVEL; Retail captures too.
local mists = { now = BASE, level = 10, xp = 0, xpMax = 1000, rested = 250, resting = false, zone = "Zone",
    maxConstant = 90 }
local _, mistsCore = Login("Mists", nil, mists)
local mistsSnap = mistsCore.Rested:GetSnapshot(GUID)
Check(mistsSnap and mistsSnap.maxLevel == 90 and mistsSnap.maxLevelSource == "MAX_PLAYER_LEVEL", "Mists: MAX_PLAYER_LEVEL fallback")
Check(mistsSnap.traitRank == nil, "no trait annotation outside Forever")
Check(mistsCore.Fields._definitions["character.rested-xp"], "Mists registers the field")
local retail = { now = BASE, level = 10, xp = 0, xpMax = 1000, rested = 600, resting = true, zone = "Zone",
    maxLevelAPI = function() return 80 end }
local _, retailCore = Login("Retail", nil, retail)
local retailSnap = retailCore.Rested:GetSnapshot(GUID)
Check(retailSnap and retailSnap.restedXP == 600 and retailSnap.maxLevel == 80 and retailSnap.zone == "Zone", "Retail capture")
Check(retailCore.Fields._definitions["character.rested-xp"], "Retail registers the field")
local noCap = { now = BASE, level = 10, xp = 0, xpMax = 1000, rested = 0, resting = false, zone = "Zone" }
local _, noCapCore = Login("Mists", nil, noCap)
Check(noCapCore.Rested:GetSnapshot(GUID).maxLevel == nil, "unknown cap stays nil (never hard-coded)")

-- 14. A failed read keeps the last good snapshot; logout still stamps it.
env.UnitXPMax = function() error("unavailable") end
local before = Snapshot(core).restedXP
env.NOW = env.NOW + 60; event("PLAYER_XP_UPDATE", "player")
Check(Snapshot(core).restedXP == before and core.DataDomains:GetState(GUID, "rested") == "error", "failed read keeps last values")
event("PLAYER_LOGOUT")
Check(Snapshot(core).logoutAt == env.NOW and Snapshot(core).restedXP == before, "logout stamps the last good snapshot")

-- 15. A6 regression: several characters, then a DIFFERENT current character.
-- Forever 1.60 answered the logout read with an empty XP bar (saved as
-- xp = 0, xpMax = 0, restedXP = 0, isResting = false for characters standing
-- in an inn), so every offline row rendered blank and only the live character
-- showed a value. The teardown read must not replace the last good facts.
do
    local function LoginAs(guid, saved, facts)
        local function Setup(env)
            Configure(facts)(env)
            env.TEST_GUID = guid
            env.UnitName = function() return guid end
        end
        local e, c, ev, fl = Boot("Forever", saved, nil, Setup)
        ev("ADDON_LOADED"); ev("PLAYER_LOGIN"); ev("PLAYER_ENTERING_WORLD", true, false)
        return e, c, ev, fl
    end
    local A, B, C = "Player-6957-RESTEDA", "Player-6957-RESTEDB", "Player-6957-RESTEDC"
    local a = { now = BASE, level = 25, xp = 3000, xpMax = 12000, rested = 6000, resting = true, zone = "湖畔镇旅店",
        maxLevelAPI = function() return 60 end }
    local ea, ca, eva = LoginAs(A, nil, a)
    Check(ca.Rested:GetSnapshot(A).xpMax == 12000, "A: captured while online")
    -- Logging out: the client tears the unit down and reports an empty bar.
    ea.NOW = BASE + 600
    ea.UnitXP = function() return 0 end; ea.UnitXPMax = function() return 0 end
    ea.GetXPExhaustion = function() return nil end; ea.IsResting = function() return false end
    eva("PLAYER_LEAVING_WORLD"); eva("PLAYER_LOGOUT")
    local snapA = ca.Rested:GetSnapshot(A)
    Check(snapA.xpMax == 12000 and snapA.restedXP == 6000 and snapA.isResting == true, "A: teardown read does not overwrite the last good facts")
    Check(snapA.logoutAt == BASE + 600 and snapA.source == "PLAYER_LOGOUT", "A: logout time still recorded")
    local saved = ca.Defaults:Copy(ca.Database:GetDB())

    -- A character saved by the broken build (zeroed logout snapshot).
    saved.characters.byID[C] = { id = C, name = C, realm = "", class = "WARRIOR", level = 6, seenOrder = 50, lastSeenAt = BASE,
        domains = { rested = { schemaVersion = 1, state = "known", updatedAt = BASE, revision = 7, data = {
            xp = 0, xpMax = 0, restedXP = 0, isResting = false, xpDisabled = false, level = 6, maxLevel = 60,
            maxLevelSource = "GetMaxLevelForPlayerExpansion", source = "PLAYER_LOGOUT", snapshotAt = BASE, logoutAt = BASE } } } }
    saved.characters.seenOrder[C] = 50

    -- B logs in: A and C are offline characters.
    local b = { now = BASE + 3600, level = 12, xp = 100, xpMax = 5000, rested = 1000, resting = false, zone = "暴风城",
        maxLevelAPI = function() return 60 end }
    local eb, cb, evb, flb = LoginAs(B, saved, b)
    Check(cb.Characters:GetCurrentID() == B, "B is the current character")
    local field = cb.Fields._definitions["character.rested-xp"]
    local byID = {}
    for _, character in ipairs(cb.Characters:GetAllCached()) do byID[character.id] = character end
    Check(byID[A] and byID[A].domains and byID[A].domains.rested, "offline A record carries its rested domain in GetAllCached")
    Check((cb.Fields:FormatValue(byID[A], field)) == "上次 50%", "offline A shows 上次 50%, got " .. tostring((cb.Fields:FormatValue(byID[A], field))))
    Check((cb.Fields:FormatValue(byID[B], field)) == "20%", "current B shows the live percent")
    Check((cb.Fields:FormatValue(byID[C], field)) == "", "C (zeroed by the old build) stays blank, never a fake 0%")
    Check(cb.Rested:IsApplicable(cb.Rested:Describe(byID[A])), "offline A keeps the column applicable")
    cb.AccountView:ShowPage("characters"); flb()
    local cells = {}
    for _, row in ipairs(cb.AccountView.frame.instances.characters.rows) do
        if row.shown then for _, cell in ipairs(row.dynamicCells or {}) do if cell.shown then cells[cell:GetText()] = true end end end
    end
    Check(cells["上次 50%"] and cells["20%"], "archive renders A as 上次 50% while B is current")
    Check(#cb.Rested:GetCalibrationSamples(C) == 0, "no calibration sample from the zeroed snapshot")

    -- C logs in once with the fixed build: its row is repaired.
    local savedB = cb.Defaults:Copy(cb.Database:GetDB())
    local c = { now = BASE + 7200, level = 6, xp = 50, xpMax = 2000, rested = 1500, resting = true, zone = "狮王之傲旅店",
        maxLevelAPI = function() return 60 end }
    local _, cc = LoginAs(C, savedB, c)
    Check(cc.Rested:GetSnapshot(C).xpMax == 2000, "C repaired on its next login")
    Check(#cc.Rested:GetCalibrationSamples(C) == 0, "zeroed previous snapshot is not a calibration sample")
    Check(cc.Rested:GetSnapshot(A).xpMax == 12000, "A unchanged while C plays")
end

print("PASS Rested XP stage 1: " .. checks .. " checks")
