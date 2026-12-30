-- Rested XP snapshots, login calibration, offline estimates and archive display.
-- Real Core manifests in the synthetic client.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/RestedXPSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local GUID = "Player-6957-0RESTED1"
local TENT_ICON = 1001982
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
        if state.tentAPI then
            env.GetTime = function() return (env.TENT_NOW or env.NOW) - BASE + 1200 end
            env.C_UnitAuras = {
                GetUnitAuraBySpellID = function(unit, spellID)
                    if unit == "player" and spellID == 1229451 and state.tent then
                        return { icon = TENT_ICON, expirationTime = 3000 }
                    end
                end,
            }
        end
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

for _, target in ipairs({ "Forever", "Mists", "Retail" }) do
    local native = { now = BASE, level = 9, xp = 80, xpMax = 100, rested = 50 }
    local e, c, dispatch = Login(target, nil, native)
    dispatch("PLAYER_LEVEL_UP", 10)
    Check(c.Characters:GetCurrent().level == 10, target .. " records the event level while UnitLevel still returns 9")
    Check(Snapshot(c).level == 9 and c.Rested:Describe(c.Characters:GetCurrent()).state == "none",
        target .. " skips the old XP bar instead of showing it for level 10")
    native.level, native.xp, native.xpMax, native.rested = 10, 15, 200, 25
    e.NOW = BASE + 1
    dispatch("PLAYER_XP_UPDATE", "player")
    Check(Snapshot(c).level == 10 and c.Rested:Describe(c.Characters:GetCurrent()).percent == 13,
        target .. " uses the new XP bar when the native facts catch up")
    local record = c.Database:GetDB().characters.byID[GUID]
    record.level, record.lastSeenAt = 9, BASE
    Check(c.Characters:Get(GUID).level == 10 and c.Characters:Get(GUID, { identityOnly = true }).level == 10
        and record.level == 9, target .. " resolves the newer XP level in old directory reads without rewriting the save")
end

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
local restField = core.Fields._definitions["character.resting"]
Check(field and field.defaultVisible == true and field.defaultPreviewVisible == false, "main table on, hover off")
local db = core.Database:GetDB()
local function Add(id, level, data)
    db.characters.byID[id] = { id = id, name = id, realm = "", class = "MAGE", level = level, seenOrder = #core.Characters:GetAll() + 1,
        domains = data and { rested = { schemaVersion = 1, state = "known", updatedAt = BASE, revision = 1, data = data } } or nil }
    db.characters.seenOrder[id] = db.characters.byID[id].seenOrder
end
Add("offline", 30, { restedXP = 7392, xpMax = 17600, xp = 0, level = 30, isResting = true, maxLevel = 70, snapshotAt = BASE, logoutAt = BASE,
    tentDebuffIcon = TENT_ICON })
Add("tentOnly", 30, { restedXP = 500, xpMax = 10000, xp = 0, level = 30, isResting = false, maxLevel = 70, snapshotAt = BASE, logoutAt = BASE,
    tentDebuffIcon = TENT_ICON })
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
local displayNow = env.NOW
env.NOW = BASE
-- 9100 / 9000: rested may exceed one level bar; percent is not clamped.
local function Icon(id) return restField.GetTrailingIcons(core.Fields:GetValue(byID[id], restField)) end
Check(Text(GUID) == "101.1%", "current character: live percent, got " .. tostring(Text(GUID)))
Check(Icon(GUID) == core.Rested.REST_ICON, "current character resting now (live IsResting): rest icon")
Check(Text("offline") == "42.0%", "offline: plain last percent, no 上次 prefix, got " .. tostring(Text("offline")))
Check(Icon("offline") == core.Rested.REST_ICON, "offline, below max level, last snapshot resting: rest icon")
local first, second = Icon("tentOnly")
Check(first == nil and second == TENT_ICON, "tent mark keeps the second slot without a rest mark")
Check(Text("crashed") == "10.0%" and Icon("crashed") == nil, "offline not resting: percent, no icon")
Check(Text("never") == "", "never captured: blank, not 0.0%")
Check(Text("zero") == "0.0%" and Icon("zero") == nil, "captured with zero rested: 0.0% (not blank), not resting")
Check(Text("capped") == "" and Text("cappedNever") == "", "max level: blank")
Check(Text("disabled") == "", "xp disabled: blank")
Check(Icon("capped") == nil and Icon("cappedNever") == nil, "max level (even resting in the snapshot): no icon")
Check(Icon("disabled") == nil and Icon("never") == nil, "xp disabled / never captured: no icon")
env.NOW = displayNow
-- Live state wins for the current character: leaving the inn drops the icon
-- even before the next snapshot is written.
state.resting = false
Check(Icon(GUID) == nil, "current character no longer resting (live): no icon")
state.resting = true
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
local offline = byID["offline"]
local tentLines = restField.GetTooltip(core.Fields:GetValue(offline, restField), offline)
Check(tentLines[1] == "记录时有帐篷减益" and tentLines[3]:find("未知", 1, true), "icon tooltip labels a recorded aura without an expiration")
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
env.NOW = BASE
core.AccountView:ShowPage("characters"); flush()
Check(not core.AccountView._pages.characters.lastError, "archive renders: " .. tostring(core.AccountView._pages.characters.lastError))
local instance = core.AccountView.frame.instances.characters
local header, xpIndex, restIndex = instance.listHeader.dynamicCells
for index, cell in ipairs(header) do
    if cell.shown and cell:GetText() == "双倍经验" then xpIndex = index end
    if cell.shown and cell:GetText() == "状态" then restIndex = index end
end
Check(xpIndex and restIndex == xpIndex + 1, "archive shows separate, adjacent experience and rest columns")
local xpHeader, restHeader = header[xpIndex], header[restIndex]
Check(restHeader.points[1][2] - xpHeader.points[1][2] - xpHeader:GetWidth() == core.UITheme.Space.xxs * 2,
    "adjacent columns have breathing room between their content")
Check(header[1]:GetJustifyH() == "LEFT" and xpHeader:GetJustifyH() == "CENTER" and restHeader:GetJustifyH() == "CENTER",
    "names stay left aligned and the short status headers are centered")
local cellTexts, restCells = {}, {}
for _, row in ipairs(instance.rows) do
    if row.shown then
        local xpCell = row.dynamicCells[xpIndex]
        cellTexts[xpCell:GetText()] = xpCell
        restCells[xpCell:GetText()] = row.dynamicCells[restIndex]
    end
end
Check(cellTexts["42.0%"] and cellTexts["101.1%"] and cellTexts["10.0%"] and cellTexts["0.0%"], "archive cells show plain percentages")
local both = restCells["42.0%"]
Check(both:GetText() == "" and not cellTexts["42.0%"].trailingIcons, "percent cell has no icons and rest cell has no text")
Check(cellTexts["42.0%"]:GetJustifyH() == "CENTER", "rested percentage is centered under its heading")
local restMark, tentMark = unpack(both.trailingIcons)
local tentOnly = restCells["5.0%"].trailingIcons
Check(restMark.shown and tentMark.shown and tentOnly[2].shown and not tentOnly[1], "only active icons are visible in each row")
local restPoint, tentPoint, tentOnlyPoint = restMark.points[1], tentMark.points[1], tentOnly[2].points[1]
Check(restPoint[2] == both and restPoint[4] + restMark:GetWidth() < tentPoint[4], "rest icon precedes the tent in the rest column")
Check(restPoint[5] == 0 and tentPoint[5] == 0 and tentOnlyPoint[5] == 0
    and restMark:GetHeight() == tentMark:GetHeight() and tentPoint[4] == tentOnlyPoint[4], "the tent column aligns across rows with or without a rest icon")
Check(restCells["101.1%"].trailingIcons[1].points[1][4] == restPoint[4], "rest marks align across rows with different percentage widths")
Check(tentPoint[4] + tentMark:GetWidth() <= both:GetWidth(), "both marks fit in the measured column")
Check(restPoint[4] == both:GetWidth() - tentPoint[4] - tentMark:GetWidth(), "rest icons are centered as a group")
for text in pairs(cellTexts) do Check(not text:find("上次", 1, true) and not text:find("~", 1, true), "no 上次 / ~ in any cell: " .. text) end
Check(core:Text("CORE.RESTED_XP") == "双倍经验", "zh resource")
core.Locale.language = "en"
Check(core:Text("CORE.RESTED_PERCENT", 42) == "42.0%" and core:Text("CORE.RESTED_XP") == "Rested XP", "en resources")
core.Locale.language = "zh"
env.NOW = displayNow

-- 13. Mists: max level falls back to MAX_PLAYER_LEVEL; Retail captures too.
local mists = { now = BASE, level = 10, xp = 0, xpMax = 1000, rested = 250, resting = false, zone = "Zone",
    maxConstant = 90 }
local _, mistsCore = Login("Mists", nil, mists)
local mistsSnap = mistsCore.Rested:GetSnapshot(GUID)
Check(mistsSnap and mistsSnap.maxLevel == 90 and mistsSnap.maxLevelSource == "MAX_PLAYER_LEVEL", "Mists: MAX_PLAYER_LEVEL fallback")
Check(mistsSnap.traitRank == nil, "no trait annotation outside Forever")
Check(mistsCore.Fields._definitions["character.rested-xp"], "Mists registers the field")
Check(mistsCore:GetCapabilityVersion("rested-xp") == 1, "Mists exposes recorded values only")
local retail = { now = BASE, level = 10, xp = 0, xpMax = 1000, rested = 600, resting = true, zone = "Zone",
    maxLevelAPI = function() return 80 end }
local _, retailCore = Login("Retail", nil, retail)
local retailSnap = retailCore.Rested:GetSnapshot(GUID)
Check(retailSnap and retailSnap.restedXP == 600 and retailSnap.maxLevel == 80 and retailSnap.zone == "Zone", "Retail capture")
Check(retailCore.Fields._definitions["character.rested-xp"], "Retail registers the field")
Check(retailCore:GetCapabilityVersion("rested-xp") == 1, "Retail exposes recorded values only")
local knownOffline = { state = "last", data = { restedXP = 0, xpMax = 400, traitRank = 0, isResting = true, logoutAt = BASE - 28800 } }
Check(not mistsCore.Rested:EstimateOffline(knownOffline) and not retailCore.Rested:EstimateOffline(knownOffline), "no estimate with another target's rules")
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
    local a = { now = BASE, level = 25, xp = 3000, xpMax = 12000, rested = 6000, resting = true, trait = 0, zone = "湖畔镇旅店",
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
    local b = { now = snapA.logoutAt + 8 * 3600, level = 12, xp = 100, xpMax = 5000, rested = 1000, resting = false, zone = "暴风城",
        maxLevelAPI = function() return 60 end }
    local _, cb, _, flb = LoginAs(B, saved, b)
    Check(cb.Characters:GetCurrentID() == B, "B is the current character")
    local field = cb.Fields._definitions["character.rested-xp"]
    local byID = {}
    for _, character in ipairs(cb.Characters:GetAllCached()) do byID[character.id] = character end
    Check(byID[A] and byID[A].domains and byID[A].domains.rested, "offline A record carries its rested domain in GetAllCached")
    Check((cb.Fields:FormatValue(byID[A], field)) == "55.0%", "offline A estimates from the last good snapshot and its logout time")
    local restField = cb.Fields._definitions["character.resting"]
    Check(restField.GetTrailingIcons(cb.Fields:GetValue(byID[A], restField)) == cb.Rested.REST_ICON, "offline A was resting at its last good snapshot: icon")
    Check((cb.Fields:FormatValue(byID[B], field)) == "20.0%", "current B shows the live percent")
    Check((cb.Fields:FormatValue(byID[C], field)) == "", "C (zeroed by the old build) stays blank, never a fake 0.0%")
    Check(cb.Rested:IsApplicable(cb.Rested:Describe(byID[A])), "offline A keeps the column applicable")
    cb.AccountView:ShowPage("characters"); flb()
    local cells = {}
    for _, row in ipairs(cb.AccountView.frame.instances.characters.rows) do
        if row.shown then
            for index, cell in ipairs(row.dynamicCells or {}) do
                if cell.shown and cell:GetText() ~= "" then cells[cell:GetText()] = row.dynamicCells[index + 1] or cell end
            end
        end
    end
    Check(cells["55.0%"].trailingIcons[1].shown and cells["20.0%"], "archive renders A's plain percentage and icon while B is current")
    Check(#cb.Rested:GetCalibrationSamples(C) == 0, "no calibration sample from the zeroed snapshot")

    -- C logs in once with the fixed build: its row is repaired.
    local savedB = cb.Defaults:Copy(cb.Database:GetDB())
    local c = { now = b.now + 3600, level = 6, xp = 50, xpMax = 2000, rested = 1500, resting = true, zone = "狮王之傲旅店",
        maxLevelAPI = function() return 60 end }
    local _, cc = LoginAs(C, savedB, c)
    Check(cc.Rested:GetSnapshot(C).xpMax == 2000, "C repaired on its next login")
    Check(#cc.Rested:GetCalibrationSamples(C) == 0, "zeroed previous snapshot is not a calibration sample")
    Check(cc.Rested:GetSnapshot(A).xpMax == 12000, "A unchanged while C plays")

    -- A logs in after being estimated, spends rested XP and logs out again.
    a.now, a.rested = c.now + 3600, 6300
    local er, cr, evr = LoginAs(A, Saved(cc), a)
    local liveField = cr.Fields._definitions["character.rested-xp"]
    local function LiveValue() return cr.Fields:GetValue(cr.Characters:GetCurrent(), liveField) end
    local atLogin = LiveValue()
    Check(atLogin.state == "live" and not atLogin.estimate and atLogin.percent == 53,
        "relogin uses the actual 6300 XP from the game in place of the estimate")
    Check(cr.Rested:GetSnapshot(A).restedXP == 6300 and cr.Rested:GetSnapshot(A).logoutAt == nil,
        "relogin stores actual XP and clears the previous logout time")
    er.NOW, a.rested = a.now + 60, 3600
    evr("UPDATE_EXHAUSTION")
    Check(LiveValue().percent == 30 and cr.Rested:GetSnapshot(A).restedXP == 3600,
        "rested XP consumption updates the current row and the saved facts")

    er.NOW, a.rested = er.NOW + 60, 2400
    evr("PLAYER_LOGOUT")
    local latest = cr.Rested:GetSnapshot(A)
    Check(latest.restedXP == 2400 and latest.logoutAt == er.NOW, "logout records the latest actual XP and time")
    b.now = er.NOW + 8 * 3600
    local _, nextCore = LoginAs(B, Saved(cr), b)
    local nextField = nextCore.Fields._definitions["character.rested-xp"]
    local nextA = nextCore.Characters:Get(A)
    local nextValue = nextCore.Fields:GetValue(nextA, nextField)
    Check(nextValue.state == "last" and nextValue.percent == 20 and nextValue.estimate.percent == 25
        and (nextCore.Fields:FormatValue(nextA, nextField)) == "25.0%",
        "next offline estimate adds eight hours of rest to the new 20.0% baseline")
end

-- A temporarily unavailable talent tree must not erase this session's rank.
do
    local live = { now = BASE, level = 8, xp = 10, xpMax = 5400, rested = 18, trait = 0, resting = true }
    local e, c, dispatch = Login("Forever", nil, live)
    Check(Snapshot(c).traitRank == 0, "zero rank is captured")
    live.trait = nil
    e.NOW = BASE + 60
    dispatch("UPDATE_EXHAUSTION")
    Check(Snapshot(c).traitRank == 0 and Snapshot(c).traitMaxRanks == 5, "temporary tree failure preserves this session's rank")
    e.NOW = BASE + 120
    dispatch("PLAYER_LOGOUT")
    local saved = Saved(c)
    local d = saved.characters.byID[GUID].domains.rested.data
    Check(d.traitRank == 0 and d.logoutAt == e.NOW, "logout keeps rank when tree is unavailable")
    local other = { now = BASE + 120 + 8 * 3600, level = 8, xp = 10, xpMax = 5400, rested = 0, trait = 1, resting = true }
    local _, nextCore = Login("Forever", saved, other)
    local descriptor = { state = "last", data = d }
    Check(nextCore.Rested:EstimateOffline(descriptor).percent == 5, "saved rank allows offline estimate")
    Check(Snapshot(nextCore).traitRank == 1, "new session uses the newly observed rank")
end

-- 16. A different logged-in character sees the offline projection change with
-- server time. The saved facts and v1 descriptor still report the recorded XP.
do
    local elapsed = 8 * 3600
    local live = { now = BASE + elapsed, level = 6, xp = 200, xpMax = 3600, rested = 0, trait = 3, resting = false }
    local e, c, _, runTimers = Login("Forever", nil, live)
    local db = c.Database:GetDB()
    local field = c.Fields._definitions["character.rested-xp"]
    local function Offline(id, resting, rank, restedXP, logoutAt)
        db.characters.byID[id] = { id = id, name = id, realm = "", level = 6, seenOrder = #c.Characters:GetAll() + 1,
            domains = { rested = { schemaVersion = 1, state = "known", updatedAt = BASE, revision = 1, data = {
                restedXP = restedXP, xpMax = 3600, isResting = resting, traitRank = rank,
                level = 6, snapshotAt = BASE, logoutAt = logoutAt,
            } } } }
        db.characters.seenOrder[id] = db.characters.byID[id].seenOrder
        c.Characters:InvalidateAllCache()
        return db.characters.byID[id]
    end
    local inn = Offline("Inn", true, 0, 0, BASE)
    local outdoors = Offline("Outdoors", false, 0, 0, BASE)
    local trait = Offline("Trait", true, 5, 0, nil)
    local legacy = Offline("Legacy", true, nil, 0, BASE)
    local overCap = Offline("Over cap", true, 0, 5600, BASE)
    local future = Offline("Future", true, 0, 0, BASE + elapsed + 1)
    local function Value(character) return c.Fields:GetValue(character, field) end
    Check(c:GetCapabilityVersion("rested-xp") == 2, "Forever exposes the projection API")
    Check(Value(inn).estimate.amount == 180 and (c.Fields:FormatValue(inn, field)) == "5.0%", "offline at an inn: 0.0% grows to 5.0% in 8 hours")
    Check(Value(outdoors).estimate.amount == 45 and not Value(outdoors).resting, "outdoors accrue at one quarter of the inn rate")
    Check(Value(trait).estimate.amount == 216 and Value(trait).logoutEstimated, "rank 5 applies +20.0% and missing logout uses snapshot time")
    Check(Value(legacy).estimate.rankUnknown and Value(legacy).estimate.amount == 180 and (c.Fields:FormatValue(legacy, field)) == "5.0%", "unknown rank uses the base estimate")
    Check(table.concat(field.GetTooltip(Value(legacy)), "\n"):find("精神抖擞等级未知", 1, true), "unknown rank is explained in Chinese")
    Check(not Value(future).estimate, "no positive elapsed time yet")
    Check(Value(overCap).estimate.amount == 5600, "estimate does not cut a native value above the model cap")
    e.NOW = BASE + 1800
    local fractional = Value(inn)
    Check((c.Fields:FormatValue(inn, field)) == "0.3%"
        and table.concat(field.GetTooltip(fractional), "\n"):find("当前估算：11 经验（0.3%）", 1, true),
        "small offline gains display one decimal consistently in the cell and tooltip")
    e.NOW = BASE + elapsed
    local actual = c.Rested:Describe(inn)
    Check(actual.state == "last" and actual.percent == 0 and c.Rested:GetSnapshot("Inn").restedXP == 0, "v1 descriptor and saved snapshot remain actual")
    Check(not Value(db.characters.byID[GUID]).estimate and (c.Fields:FormatValue(db.characters.byID[GUID], field)) == "0.0%", "current character still shows actual XP")
    local tooltip = table.concat(field.GetTooltip(Value(inn)), "\n")
    Check(tooltip:find("双倍经验 0 / 本级经验 3600（0.0%）", 1, true)
        and tooltip:find("当前估算：180 经验（5.0%）", 1, true), "Chinese tooltip separates recorded and estimated XP")
    c.Locale.language = "en"
    Check(table.concat(field.GetTooltip(Value(inn)), "\n"):find("Estimated now: 180 XP (5.0%)", 1, true), "English tooltip labels the estimate")
    Check(table.concat(field.GetTooltip(Value(legacy)), "\n"):find("talent rank unknown", 1, true), "unknown rank is explained in English")
    c.Locale.language = "zh"

    local function ArchiveShows(expected)
        local instance = c.AccountView.frame.instances.characters
        for _, row in ipairs(instance.rows) do
            if row.shown then
                for index, cell in ipairs(row.dynamicCells or {}) do
                    if cell.shown and cell:GetText() == expected then
                        local rest = row.dynamicCells[index + 1]
                        if rest and rest.trailingIcons and rest.trailingIcons[1].shown then return true end
                    end
                end
            end
        end
        return false
    end
    e.UIParent:Show()
    c.AccountView:Toggle("characters"); runTimers()
    Check(ArchiveShows("5.0%"), "main archive shows a plain percentage with its rest icon")
    e.NOW = BASE + elapsed * 2
    runTimers(); runTimers()
    Check(ArchiveShows("10.0%"), "periodic capture refreshes an archive that stays open")
    e.NOW = BASE + 20 * 86400
    Check(Value(inn).estimate.percent == 150 and Value(trait).estimate.percent == 180, "offline accumulation stops at the rank-adjusted cap")
    Check(c.Rested:GetSnapshot("Inn").restedXP == 0, "time and repeated reads never write estimated XP")
end

-- 18. Forever tent debuff acquisition, removal, logout and re-login.
do
    local live = { now = BASE, level = 12, xp = 40, xpMax = 1000, rested = 300, resting = false, tentAPI = true }
    local e, c, dispatch, runTimers = Login("Forever", nil, live)
    Check(Snapshot(c).tentDebuffIcon == false, "login observes no tent debuff")
    e.UIParent:Show()
    c.AccountView:Toggle("characters"); runTimers()
    local function RestCell()
        local archive = c.AccountView.frame.instances.characters
        local row = archive.rows[1]
        for index, header in ipairs(archive.listHeader.dynamicCells) do
            if header:IsShown() and header:GetText() == "状态" then
                return row.dynamicCells[index], row.tipFrames and row.tipFrames[index]
            end
        end
    end
    local function Revision()
        return c.DomainStore:Get(GUID, "rested").revision
    end
    local revision = Revision()
    live.tent = true
    dispatch("UNIT_AURA", "target")
    Check(Revision() == revision, "aura change on another unit is ignored")
    dispatch("UNIT_AURA", "player"); runTimers()
    Check(Snapshot(c).tentDebuffIcon == TENT_ICON and Snapshot(c).snapshotAt == BASE, "player aura refresh leaves XP sample time intact")
    Check(RestCell().trailingIcons[2].shown, "open archive shows newly acquired tent mark")
    local view = c.AccountView
    view._internal.ArchiveSettings().previewFields["character.resting"] = true
    view.frame:Hide()
    Check(view:ShowPreview("characters", e.Minimap) and RestCell().trailingIcons[2].shown, "enabled hover column reuses the tent mark")
    local _, previewTip = RestCell()
    Check(previewTip and previewTip:IsShown(), "the rest cell has a hover target in the preview while the tent mark is shown")
    previewTip:Fire("OnEnter")
    Check(e.GameTooltip:IsOwned(previewTip) and e.GameTooltip.lines[2].text == "剩余时间 30:00",
        "the preview shows the same tent countdown as the archive window")
    e.NOW = BASE + 1
    previewTip:Fire("OnUpdate", 1)
    Check(e.GameTooltip.lines[2].text == "剩余时间 29:59", "the preview countdown ticks in place")
    live.tent = false
    dispatch("UNIT_AURA", "player"); runTimers()
    Check(previewTip:IsShown() and not previewTip:GetScript("OnUpdate") and e.GameTooltip.lines[1].text == "帐篷减益：无", "preview replaces expired countdown with current status")
    e.NOW, live.tent = BASE, true
    view:HidePreview()
    view:Toggle("characters"); runTimers()
    revision = Revision()
    dispatch("UNIT_AURA", "player")
    Check(Revision() == revision, "unrelated player aura updates do not rewrite the rested snapshot")
    live.tent = false
    dispatch("UNIT_AURA", "player"); runTimers()
    Check(Snapshot(c).tentDebuffIcon == false and not RestCell().trailingIcons[2].shown, "aura removal clears the pooled icon in the open archive")
    live.tent = true
    dispatch("UNIT_AURA", "player")
    runTimers()
    local field = c.Fields._definitions["character.resting"]
    local cell, tip = RestCell()
    local cellInset = c.UITheme.Space.xxs
    Check(tip and tip:IsShown() and tip:GetWidth() == cell:GetWidth() + cellInset * 3 and tip:GetHeight() == tip.parent:GetHeight(),
        "hover target covers the entire rest cell and its row height")
    Check(tip.points[1][4] + cellInset == cell.points[1][2] and tip:GetFrameLevel() > tip.parent:GetFrameLevel(),
        "rest hover target lines up with the cell and sits above the row")
    tip:Fire("OnEnter")
    Check(e.GameTooltip:IsOwned(tip) and e.GameTooltip.lines[2].text == "剩余时间 30:00",
        "hovering the rest cell shows the native countdown")
    e.NOW = BASE + 1
    tip:Fire("OnUpdate", 1)
    Check(e.GameTooltip.lines[2].text == "剩余时间 29:59", "the hovered countdown ticks without re-entering")
    e.NOW = BASE + 1740
    e.TENT_NOW = BASE + 1742.25
    tip:Fire("OnUpdate", 0.1)
    Check(e.GameTooltip.lines[2].text == "剩余时间 0:57",
        "online tooltip floors native aura seconds even when the server-clock projection reads 1:00")
    e.TENT_NOW = BASE + 1743.01
    tip:Fire("OnUpdate", 0.76)
    Check(e.GameTooltip.lines[2].text == "剩余时间 0:56",
        "an open tooltip refreshes at the native second boundary while the server time stays unchanged")
    e.NOW, e.TENT_NOW = BASE + 1, nil
    tip:Fire("OnLeave")
    Check(not e.GameTooltip:IsShown() and not tip:GetScript("OnUpdate"), "leaving the rest cell stops the countdown")
    tip:Fire("OnEnter")
    live.tent = false
    dispatch("UNIT_AURA", "player"); runTimers()
    Check(tip:IsShown() and not tip:GetScript("OnUpdate") and e.GameTooltip.lines[1].text == "帐篷减益：无",
        "losing the aura removes the countdown from the full cell hover target")
    tip:Fire("OnEnter")
    Check(e.GameTooltip.lines[2].text == "屠龙者的咆哮：无", "status tooltip distinguishes observed absence")
    live.tent = true
    dispatch("UNIT_AURA", "player"); runTimers()
    e.NOW = BASE + 65
    c.Locale.language = "en"
    local current = c.Characters:GetCurrent()
    local tooltip = table.concat(field.GetTooltip(c.Fields:GetValue(current, field), current), "\n")
    Check(tooltip:find("Time remaining 28:55", 1, true), "time decreases while online and resolves in English")
    e.C_UnitAuras = nil
    dispatch("PLAYER_LOGOUT")
    Check(Snapshot(c).tentDebuffIcon == TENT_ICON, "logout retains the observed aura if the unit data is gone")
    local saved = Saved(c)
    local offline = saved.characters.byID[GUID]
    e.NOW = BASE + 125
    c.Locale.language = "zh"
    local descriptor = c.Rested:Describe(offline)
    tooltip = table.concat(field.GetTooltip(descriptor, offline), "\n")
    Check(tooltip:find("剩余时间 27:55", 1, true), "offline tooltip counts down from the saved expiration")
    e.NOW = BASE + 1800
    Check(field.GetTooltip(descriptor, offline) == nil, "expired offline aura has no tooltip")
    local _, expiredIcon = field.GetTrailingIcons(descriptor)
    Check(not expiredIcon, "expired offline aura has no icon")
    live.tent = false
    live.now = e.NOW
    local _, relogged = Login("Forever", saved, live)
    Check(Snapshot(relogged).tentDebuffIcon == false, "login replaces the previous aura state")
    for _, target in ipairs({ "Mists", "Retail" }) do
        live.tent = true
        local otherEnv, otherCore = Login(target, nil, live)
        Check(otherCore._private.eventRegistration.UNIT_AURA == nil and Snapshot(otherCore).tentDebuffIcon == nil,
            target .. " neither registers the tent event nor collects the aura")
        Check(otherEnv.C_UnitAuras ~= nil, target .. " gate does not depend on the aura API being unavailable")
    end
    local wrongEnv, wrongCore, wrongDispatch = Boot("Forever", nil, 1, Configure(live))
    wrongDispatch("ADDON_LOADED"); wrongDispatch("PLAYER_ENTERING_WORLD"); wrongDispatch("UNIT_AURA", "player")
    Check(not wrongCore:IsInitialized() and wrongEnv.YiboCoreForeverDB == nil and wrongCore._private.eventRegistration.UNIT_AURA == nil,
        "wrong product stops before aura registration or saved-variable writes")
end

-- Archive numeric hierarchy uses the current view's native difficulty palette.
do
    local live = { now = BASE, level = 25, xp = 40, xpMax = 1000, rested = 300, resting = true,
        maxLevelAPI = function() return 60 end }
    local e, c, _, runTimers = Login("Forever", nil, live)
    e.QuestDifficultyColors = {
        trivial = { r = 0.5, g = 0.5, b = 0.5 }, standard = { r = 0.25, g = 0.75, b = 0.25 },
        difficult = { r = 1, g = 1, b = 0 }, verydifficult = { r = 1, g = 0.5, b = 0.25 },
        impossible = { r = 1, g = 0.1, b = 0.1 },
    }
    local db = c.Database:GetDB()
    local function Equipment(itemLevel) return { data = { itemLevel = itemLevel, equipped = true } } end
    db.characters.byID[GUID].domains.equipment = Equipment(100)
    local examples = {
        { "Low", 50, "trivial" }, { "Below", 80, "standard" }, { "Above", 120, "verydifficult" },
        { "High", 150, "impossible", 60 }, { "Missing", nil },
    }
    for _, example in ipairs(examples) do
        local id, itemLevel = example[1], example[2]
        db.characters.byID[id] = { id = id, name = id, class = "MAGE", level = example[4] or 25,
            domains = { equipment = itemLevel and Equipment(itemLevel) or nil },
            profile = { zone = "Stormwind", subZone = "Trade District" } }
    end
    db.characters.byID.Low.domains.rested = { data = { level = 25, xp = 340, xpMax = 1000 } }
    db.characters.byID.Below.domains.rested = { data = { level = 25, xp = 999, xpMax = 1000 } }
    db.characters.byID.Above.domains.rested = { data = { level = 24, xp = 500, xpMax = 1000 } }
    local itemField = c.Fields._definitions["character.item-level"]
    local itemSample = db.characters.byID.Low
    Check(c.Fields:FormatValue(itemSample, itemField) == "50", "item level 50 stays an integer")
    itemSample.domains.equipment = Equipment(50.14)
    Check(c.Fields:FormatValue(itemSample, itemField) == "50.1", "item level above 50 retains its fractional value")
    itemSample.domains.equipment = Equipment(50)
    c.Characters:InvalidateAllCache()
    local byName = { [c.Characters:DisplayName(c.Characters:GetCurrent(), { realmMode = "full" })] = { "Current", 100, "difficult" } }
    for _, example in ipairs(examples) do byName[example[1]] = example end
    e.UIParent:Show()
    local view = c.AccountView
    view:Toggle("characters"); runTimers()
    local function AssertSurface()
        local archive = view.frame.instances.characters
        local header = archive.listHeader.dynamicCells
        Check(header[3]:GetText():find("INV_Chest_Chain_05", 1, true) and header[4]:GetText() == "等级",
            "armor icon appears in the item-level header")
        local headerTip = archive.listHeader.tipFrames[3]
        headerTip:Fire("OnEnter")
        Check(e.GameTooltip.lines[2].text == "当前视图平均装等 100.0", "header tooltip reports the mean of the displayed set")
        headerTip:Fire("OnLeave")
        for _, row in ipairs(archive.rows) do
            if row:IsShown() then
                local cells = row.dynamicCells
                local example = byName[cells[1]:GetText()]
                local itemLevel, band = example[2], example[3]
                Check(cells[3]:GetText() == (itemLevel and string.format(itemLevel > 50 and "%.1f" or "%.0f", itemLevel) or "—"), "item level above 50 shows one decimal")
                local color = cells[3].textColor
                if band then
                    local expected = e.QuestDifficultyColors[band]
                    Check(color[1] == expected.r and color[2] == expected.g and color[3] == expected.b, "uses native difficulty color " .. band)
                end
                local expectedLevel = ({ Current = "25.0", Low = "25.3", Below = "25.9", Above = "25", High = "60", Missing = "25" })[example[1]]
                Check(cells[4]:GetText() == expectedLevel, "level reflects matching XP progress, or stays integer when unavailable or capped")
                if example[4] then
                    local gold = c.UITheme.Colors.goalAdded
                    Check(cells[4].textColor[2] == gold[2], "confirmed max level uses the gold accent")
                end
            end
        end
    end
    AssertSurface()
    view.frame:Hide()
    Check(view:ShowPreview("characters", e.Minimap), "compact archive preview opens")
    AssertSurface()
    view._internal.SetArchiveLevelFilter("preview", ">=60")
    Check(view:ShowPreview("characters", e.Minimap, true), "compact archive refreshes after the level filter changes")
    local preview = view.frame.instances.characters
    local headerTip = preview.listHeader.tipFrames[3]
    headerTip:Fire("OnEnter")
    Check(e.GameTooltip.lines[2].text == "当前视图平均装等 150.0", "filtered-out characters no longer contribute to the mean")
    headerTip:Fire("OnLeave")
    local itemCell = preview.rows[1].dynamicCells[3]
    Check(itemCell:GetText() == "150.0" and itemCell.textColor[2] == e.QuestDifficultyColors.difficult.g,
        "the sole visible item level is neutral yellow against its own mean")
end

-- DEV-020: exercise the actual Forever manifest, event path and pooled cells.
do
    local facts = { now = BASE, level = 20, xp = 20, xpMax = 1000, resting = true, tentAPI = true }
    local faction, requests = "Alliance", 0
    local active = { [22888] = 11, [460939] = 12, [16609] = 13, [429959] = 14 }
    local function Setup(e)
        Configure(facts)(e)
        e.UnitFactionGroup = function() return faction end
        e.RequestTimePlayed = function() requests = requests + 1 end
        e.C_UnitAuras.GetUnitAuraBySpellID = function(unit, id)
            if unit == "player" and active[id] then
                return { icon = active[id], expirationTime = 8400, applications = id == 429959 and 3 or 0 }
            end
        end
        e.C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
            if filter == "HARMFUL" and unit == "player" and facts.resting then
                if index == 1 then return { spellId = 99, icon = 999 } end
                if index == 2 then return { spellId = 1229451, icon = TENT_ICON, expirationTime = 3000 } end
            end
        end
    end
    local e, c, dispatch, timers = Boot("Forever", nil, nil, Setup)
    dispatch("ADDON_LOADED"); dispatch("PLAYER_LOGIN"); dispatch("PLAYER_ENTERING_WORLD", true, false)
    local status, played = c.Fields._definitions["character.resting"], c.Fields._definitions["character.time-played"]
    local function Value() return c.Fields:GetValue(c.Characters:GetCurrent(), status) end
    Check(c._private.eventRegistration.TIME_PLAYED_MSG == true and played and played.Format(nil) == "—", "passive time listener; no fabricated total")
    dispatch("TIME_PLAYED_MSG", 1047600, 5400)
    local recorded = c.Fields:GetValue(c.Characters:GetCurrent(), played)
    Check(recorded and recorded.at == BASE and played.Format(recorded) == "12天3小时", "total and sample time")
    Check(played.GetTooltip(recorded)[1]:find("1时30分", 1, true), "this level in tooltip")
    dispatch("TIME_PLAYED_MSG", 1047610, 5410)
    Check(requests == 0 and c.Fields:GetValue(c.Characters:GetCurrent(), played).level == 5410, "manual played updates without a request")
    local marks = { status.GetTrailingIcons(Value()) }
    Check(marks[1] == c.Rested.REST_ICON and marks[2] == TENT_ICON and marks[3] == 11 and marks[4] == 12 and marks[5] == 14,
        "rest, harmful-only tent, dragon, Alliance and sleeping bag coexist")
    Check(table.concat(status.GetTooltip(Value()), "\n"):find("3 层", 1, true), "observed stack count")
    e.UIParent:Show(); c.AccountView:Toggle("characters"); timers()
    local archive = c.AccountView.frame.instances.characters
    local cell
    for i, header in ipairs(archive.listHeader.dynamicCells) do
        if header:IsShown() and header:GetText() == "状态" then cell = archive.rows[1].dynamicCells[i] end
    end
    local textures = cell.trailingIcons
    for i = 1, 5 do
        local icon = textures[i]
        Check(icon.shown and icon.points[1][4] >= 0 and icon.points[1][4] + icon:GetWidth() <= cell:GetWidth(), "icon fits: " .. i)
    end
    faction = "Horde"
    dispatch("UNIT_AURA", "target")
    Check(Value().buffs.faction.icon == 12, "target aura ignored")
    dispatch("UNIT_AURA", "player"); timers()
    Check(Value().buffs.faction.icon == 13, "Horde replaces Alliance")
    local capped = c.Characters:GetCurrent()
    capped.domains.rested.data.maxLevel = capped.level
    local cappedIcons = { status.GetTrailingIcons(c.Fields:GetValue(capped, status)) }
    Check(cappedIcons[2] == TENT_ICON and cappedIcons[5] == 14, "XP eligibility does not suppress tent or buffs")
    local previous = active
    active, facts.resting = {}, false
    dispatch("PLAYER_UPDATE_RESTING"); dispatch("UNIT_AURA", "player"); timers()
    for i = 1, 5 do Check(not textures[i].shown, "reused cell cleared: " .. i) end
    Check(cell:GetText() == "—", "all observations negative")
    local api = e.C_UnitAuras
    e.C_UnitAuras = nil
    dispatch("UNIT_AURA", "player"); timers()
    Check(cell:GetText() == "?", "unreadable is distinct from absent")
    e.C_UnitAuras, active = api, previous
    dispatch("UNIT_AURA", "player")
    e.NOW = BASE + 60
    dispatch("PLAYER_LEAVING_WORLD")
    e.NOW = BASE + 65
    active = {}
    dispatch("UNIT_AURA", "player"); dispatch("PLAYER_LOGOUT")
    local db = Saved(c)
    local offline = db.characters.byID[GUID]
    local frozen = offline.domains["archive-buffs"].data
    Check(frozen.dragon.remaining == 7140 and frozen.faction.remaining == 7140 and frozen.bag.remaining == 7140, "freeze once at teardown")
    facts.now = BASE + 86400
    -- Read the saved row in a different character's session.
    local _, bCore, bEvent = Boot("Forever", db, nil, function(env2) Setup(env2); env2.TEST_GUID = "Player-6957-0OTHER" end)
    bEvent("ADDON_LOADED"); bEvent("PLAYER_LOGIN"); bEvent("PLAYER_ENTERING_WORLD", true, false)
    local bField = bCore.Fields._definitions["character.resting"]
    local old = bCore.Characters:Get(GUID)
    local value = bCore.Fields:GetValue(old, bField)
    Check(value.state == "last" and table.concat(bField.GetTooltip(value), "\n"):find("119:00", 1, true), "offline day does not consume a second")
    Check(bCore.Fields:GetValue(old, bCore.Fields._definitions["character.time-played"]).total == 1047610, "offline played retained")
    local _, again = Login("Forever", db, facts)
    Check(again.DomainStore:Get(GUID, "archive-buffs").data.dragon == false, "relogin replaces frozen buffs")
    for _, target in ipairs({ "Mists", "Retail" }) do
        local _, otherCore = Login(target, nil, facts)
        Check(not otherCore._private.eventRegistration.TIME_PLAYED_MSG and not otherCore.Fields._definitions["character.time-played"]
            and otherCore.Fields._definitions["character.resting"].title == "休息", target .. " unchanged")
    end
end

print("PASS Rested XP: " .. checks .. " checks")
