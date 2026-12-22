-- npc-locations:1 / service npc.locations v1 (Core 1.27.0 / 0.17.0 / 0.14.0, API16,
-- schema 13). Boots the real target manifests and covers: every interaction
-- event records; non-creature GUIDs ignored; near point replaces, far point
-- appends, cap 5; next-frame coalesced write with one notification;
-- Get / FindOnMap (kinds) / GetRevision directly and through the service;
-- static groups (lazy, self-collected first); Clear; migration 13 and
-- load-time normalization on fresh and existing stores.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/NPCLocationsSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end
local function Count(list) local n = 0; for _ in pairs(list or {}) do n = n + 1 end; return n end

local PROJECTS = { Retail = 1, Mists = 19, Forever = 18 }
local function GUID(npcID, kind) return (kind or "Creature") .. "-0-4170-0-12-" .. npcID .. "-0000ABCDEF" end

local function Configure(env)
    env.TEST_NPC = { guid = GUID(3312), name = "Olvia", map = 85, x = 0.51234, y = 0.70006 }
    env.UnitGUID = function(unit) if unit == "npc" then return env.TEST_NPC.guid end return env.TEST_GUID end
    local playerName = env.UnitName
    env.UnitName = function(unit) if unit == "npc" then return env.TEST_NPC.name end return playerName(unit) end
    env.C_Map = {
        GetBestMapForUnit = function(unit) if unit == "player" then return env.TEST_NPC.map end end,
        GetPlayerMapPosition = function(_, unit)
            if unit ~= "player" or env.TEST_NPC.x == nil then return nil end
            local vector = { x = env.TEST_NPC.x, y = env.TEST_NPC.y }
            function vector:GetXY() return self.x, self.y end
            return vector
        end,
    }
end

local function Start(target, saved)
    if saved and not saved.clientScope then saved.clientScope = { target = target, projectID = PROJECTS[target] } end
    local env, core, event, flush = Boot(target, saved, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    return env, core, event, flush
end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event, flush = Start(target)
    local N = core.NPCLocations
    local db = core.Database:GetDB()
    Check(core.API_VERSION == 16 and core:CheckAPIVersion(16), target .. ": API16")
    Check(core:HasCapability("npc-locations", 1) and not core:HasCapability("npc-locations", 2), target .. ": npc-locations:1")
    Check(db.schemaVersion == 13, target .. ": fresh store at schema 13")
    local display = db.settings.floatingDisplay
    Check(display.version == 1 and display.enabled == true and #display.frameOrder == 0
        and Count(display.frames) == 0 and Count(display.defaults) == 0, target .. ": floatingDisplay created")
    Check(db.npcLocations.version == 1 and Count(db.npcLocations.byNPC) == 0, target .. ": npcLocations created")

    -- Service registered by Core after CORE_READY, resolvable by consumers.
    local descriptor = core.Contracts:Resolve("npc.locations", { major = 1 })
    Check(descriptor and descriptor.owner == "YiboCore" and descriptor.providerID == "YiboCore:npc-locations"
        and descriptor.kind == "service" and descriptor.version.minor == 0, target .. ": service resolvable")
    Check(core.Contracts:Resolve("npc.locations", { major = 1, minMinor = 1 }) == nil, target .. ": minor 1 not offered")
    Check(core.Contracts:Resolve("npc.locations", { major = 2 }) == nil, target .. ": major 2 not offered")
    Check(N:RegisterService() == descriptor.registrationRef, target .. ": re-registration idempotent")
    core:RegisterAddon("NPCConsumer", { requiredAPI = 16 })
    local changes = {}
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", changes, function(owner, changed, change)
        if changed.name == "npc.locations" then owner[#owner + 1] = change end
    end)
    local function Call(method, request) return core.Contracts:Call("NPCConsumer", descriptor, method, request) end
    Check(Call("GetRevision", {}).revision == 0, target .. ": revision starts at 0")

    -- Every interaction event records, with its kind; one coalesced commit.
    local kinds = { MERCHANT_SHOW = "vendor", TRAINER_SHOW = "trainer", BANKFRAME_OPENED = "banker",
        TAXIMAP_OPENED = "taxi", GOSSIP_SHOW = "gossip" }
    local npcID = 1000
    for _, name in ipairs({ "MERCHANT_SHOW", "TRAINER_SHOW", "BANKFRAME_OPENED", "TAXIMAP_OPENED", "GOSSIP_SHOW" }) do
        npcID = npcID + 1
        env.TEST_NPC.guid, env.TEST_NPC.name = GUID(npcID), "NPC" .. npcID
        env.TEST_NPC.x, env.TEST_NPC.y = 0.1 + (npcID - 1000) / 20, 0.2
        event(name)
    end
    Check(Count(db.npcLocations.byNPC) == 0 and #env.TEST_TIMERS == 1, target .. ": writes wait for the next frame, one timer")
    Check(N:GetRevision() == 0, target .. ": revision unchanged before commit")
    flush()
    Check(Count(db.npcLocations.byNPC) == 5 and N:GetRevision() == 1, target .. ": one commit for five events")
    Check(#changes == 1 and #changes[1].npcIDs == 5 and changes[1].uiMapIDs[1] == 85 and #changes[1].uiMapIDs == 1,
        target .. ": one change notification with npcIDs and uiMapIDs")
    npcID = 1000
    for _, name in ipairs({ "MERCHANT_SHOW", "TRAINER_SHOW", "BANKFRAME_OPENED", "TAXIMAP_OPENED", "GOSSIP_SHOW" }) do
        npcID = npcID + 1
        local entry = db.npcLocations.byNPC[npcID]
        Check(entry and entry.kind == kinds[name] and entry.name == "NPC" .. npcID and #entry.points == 1
            and entry.points[1].uiMapID == 85 and entry.points[1].observedAt == 1792339474, target .. ": " .. name .. " recorded")
    end

    -- Rounding to 4 decimals; position from GetXY.
    env.TEST_NPC.guid, env.TEST_NPC.name, env.TEST_NPC.x, env.TEST_NPC.y = GUID(3312), "Olvia", 0.51234, 0.70006
    event("MERCHANT_SHOW"); flush()
    local olvia = db.npcLocations.byNPC[3312]
    Check(olvia.points[1].x == 0.5123 and olvia.points[1].y == 0.7001, target .. ": coordinates rounded to 4 decimals")

    -- Non-creature GUIDs and unreadable positions are ignored.
    local before, revision = Count(db.npcLocations.byNPC), N:GetRevision()
    for _, kind in ipairs({ "Player", "Pet", "Vehicle", "GameObject" }) do
        env.TEST_NPC.guid = GUID(4000, kind)
        event("GOSSIP_SHOW")
    end
    env.TEST_NPC.guid = nil; event("MERCHANT_SHOW")
    env.TEST_NPC.guid = "garbage"; event("MERCHANT_SHOW")
    env.TEST_NPC.guid, env.TEST_NPC.x = GUID(4001), nil; event("MERCHANT_SHOW")
    env.TEST_NPC.x, env.TEST_NPC.map = 0.3, nil; event("MERCHANT_SHOW")
    env.TEST_NPC.map = 85
    Check(#env.TEST_TIMERS == 0, target .. ": ignored interactions schedule nothing")
    flush()
    Check(Count(db.npcLocations.byNPC) == before and N:GetRevision() == revision, target .. ": non-creature / no position ignored")
    Check(N.ParseNPCID(GUID(3312)) == 3312 and N.ParseNPCID(GUID(3312, "Player")) == nil
        and N.ParseNPCID("Creature-0-1-2-3") == nil, target .. ": GUID parsing")
    -- Forever 1.60.1 in-game sample (2026-12-17): merchant Jessara Cordell, Goldshire.
    Check(N.ParseNPCID("Creature-0-16071-0-14109375-1318-D0AE7ABD26") == 1318, target .. ": Forever sample GUID")

    -- Near point (<= 0.02 on the same map) replaces; far or other map appends; cap 5.
    local clock = 1792339474
    env.GetServerTime = function() return clock end
    local function Visit(x, y, map, eventName)
        clock = clock + 10
        env.TEST_NPC.guid, env.TEST_NPC.x, env.TEST_NPC.y, env.TEST_NPC.map = GUID(3312), x, y, map or 85
        event(eventName or "MERCHANT_SHOW"); flush()
    end
    Visit(0.52, 0.71)
    Check(#olvia.points == 1 and olvia.points[1].x == 0.52 and olvia.points[1].observedAt == clock, target .. ": near point replaced")
    Visit(0.80, 0.71)
    Check(#olvia.points == 2 and olvia.points[1].x == 0.8, target .. ": far point appended, newest first")
    Visit(0.52, 0.71, 86)
    Check(#olvia.points == 3 and olvia.points[1].uiMapID == 86, target .. ": same position on another map appended")
    Visit(0.10, 0.10); Visit(0.30, 0.30); Visit(0.90, 0.90)
    Check(#olvia.points == 5, target .. ": capped at 5 points")
    local oldestKept = false
    for _, point in ipairs(olvia.points) do if point.x == 0.52 and point.uiMapID == 85 then oldestKept = true end end
    Check(not oldestKept and olvia.points[5].x == 0.8, target .. ": oldest point dropped")
    Visit(0.905, 0.905, 85, "GOSSIP_SHOW")
    Check(#olvia.points == 5 and olvia.kind == "vendor" and olvia.points[1].kind == "vendor",
        target .. ": gossip does not downgrade a specific kind")

    -- Two events in one frame (gossip then merchant) commit once.
    revision = N:GetRevision()
    env.TEST_NPC.guid, env.TEST_NPC.x, env.TEST_NPC.y = GUID(5555), 0.4, 0.4
    event("GOSSIP_SHOW"); event("TRAINER_SHOW")
    Check(#env.TEST_TIMERS == 1, target .. ": same-frame events share one timer")
    flush()
    Check(N:GetRevision() == revision + 1 and #db.npcLocations.byNPC[5555].points == 1
        and db.npcLocations.byNPC[5555].kind == "trainer", target .. ": same-frame events merged")

    -- Get / FindOnMap / GetRevision (direct and through the service).
    local got = N:Get({ npcIDs = { 1001, 9999, "x", 1001 } })
    Check(got[1001] and got[1001].points[1].source == "self" and got[1001].kind == "vendor" and got[9999] == nil
        and Count(got) == 1, target .. ": Get returns known NPCs only")
    got[1001].points[1].x = 99
    Check(db.npcLocations.byNPC[1001].points[1].x ~= 99, target .. ": Get returns copies")
    local serviceGet = Call("Get", { npcIDs = { 1002 } })
    Check(serviceGet[1002] and serviceGet[1002].kind == "trainer" and serviceGet[1002].name == "NPC1002", target .. ": service Get")
    local onMap = N:FindOnMap({ uiMapID = 85 })
    Check(#onMap == 7, target .. ": FindOnMap lists every NPC on the map")
    for index = 2, #onMap do Check(onMap[index - 1].npcID < onMap[index].npcID, target .. ": FindOnMap sorted") end
    local vendors = N:FindOnMap({ uiMapID = 85, kinds = { "vendor" } })
    Check(#vendors == 2 and vendors[1].npcID == 1001 and vendors[2].npcID == 3312, target .. ": kinds filter")
    local subset = Call("FindOnMap", { uiMapID = 85, npcIDs = { 1003, 3312 }, kinds = { "banker", "taxi" } })
    Check(#subset == 1 and subset[1].npcID == 1003 and subset[1].kind == "banker", target .. ": service FindOnMap with npcIDs and kinds")
    local other = N:FindOnMap({ uiMapID = 86 })
    Check(#other == 1 and other[1].npcID == 3312 and #other[1].points == 1, target .. ": only points on the requested map")
    Check(select(2, N:FindOnMap({})) == "invalid-map", target .. ": FindOnMap requires uiMapID")
    Check(Call("GetRevision", {}).revision == N:GetRevision(), target .. ": service GetRevision")

    -- Static groups: lazy per map, self-collected first, conflicts rejected.
    local loads = 0
    Check(N:RegisterStaticGroup(85, function()
        loads = loads + 1
        return { [3312] = { kind = "vendor", points = { { 0.9051, 0.9049 }, { x = 0.2, y = 0.6 } } },
            [7777] = { kind = "trainer", points = { { x = 0.33, y = 0.44 } } }, bad = { points = {} } }
    end), target .. ": static group registered")
    Check(select(2, N:RegisterStaticGroup(85, function() end)) == "static-group-conflict", target .. ": static conflict")
    Check(loads == 0, target .. ": static group not loaded at registration")
    local static = N:FindOnMap({ uiMapID = 85, npcIDs = { 3312, 7777 } })
    Check(loads == 1 and #static == 2, target .. ": static group loaded on first map query")
    Check(static[1].points[1].source == "self", target .. ": self-collected points first")
    local staticOnly, duplicate = 0, false
    for _, point in ipairs(static[1].points) do
        if point.source == "static" then staticOnly = staticOnly + 1; if point.x == 0.9051 then duplicate = true end end
    end
    Check(staticOnly == 1 and not duplicate, target .. ": static point near a self-collected point dropped")
    Check(static[2].npcID == 7777 and static[2].points[1].source == "static" and static[2].name == nil, target .. ": static-only NPC")
    N:FindOnMap({ uiMapID = 85 })
    Check(loads == 1, target .. ": static group loaded once")
    Check(N:Get({ npcIDs = { 7777 } })[7777].points[1].x == 0.33, target .. ": Get includes loaded static groups")
    Check(db.npcLocations.byNPC[7777] == nil, target .. ": static data never saved")

    -- Clear.
    revision = #changes
    Check(N:Clear() and Count(db.npcLocations.byNPC) == 0, target .. ": Clear empties self-collected data")
    Check(#changes == revision + 1 and #changes[#changes].npcIDs >= 7, target .. ": Clear notifies")
    local afterClear = N:FindOnMap({ uiMapID = 85 })
    Check(#N:FindOnMap({ uiMapID = 86 }) == 0 and #afterClear == 2 and afterClear[1].points[1].source == "static"
        and #afterClear[1].points == 2, target .. ": static data survives Clear")
    revision = N:GetRevision()
    N:Clear()
    Check(N:GetRevision() == revision, target .. ": clearing an empty store does not bump revision")
    env.TEST_NPC.guid = GUID(3312); event("MERCHANT_SHOW"); N:Clear(); flush()
    Check(Count(db.npcLocations.byNPC) == 0, target .. ": Clear drops pending writes")

    ---------------------------------------------------------------------------
    -- Migration 13 on an existing schema 12 store: existing tables kept,
    -- malformed entries dropped, valid ones kept.
    ---------------------------------------------------------------------------
    local saved = { schemaVersion = 12, characters = { byID = {}, aliases = {}, seenOrder = {} },
        settings = { accountView = {}, floatingDisplay = { version = 1, enabled = false, frameOrder = { "f1", "ghost", "f1", 3 },
            frames = { f1 = { name = "Daily" }, bad = "x" }, defaults = { appearance = { scale = 1 } } } },
        npcLocations = { version = 1, byNPC = {
            [42] = { name = "Kept", kind = "vendor", points = { { uiMapID = 85, x = 0.5, y = 0.5, observedAt = 5 },
                { uiMapID = 0, x = 0.5, y = 0.5 }, { uiMapID = 85, x = 2, y = 0.5 }, "junk" } },
            [43] = { points = { { uiMapID = 85, x = -1, y = 0.5 } } },
            [44] = "junk", ["name"] = { points = { { uiMapID = 85, x = 0.1, y = 0.1 } } },
        } } }
    local _, migrated = Start(target, saved)
    local mdb = migrated.Database:GetDB()
    Check(mdb.schemaVersion == 13, target .. ": schema 12 -> 13")
    local kept = mdb.settings.floatingDisplay
    Check(kept.enabled == false and kept.frames.f1.name == "Daily" and kept.frames.bad == nil
        and #kept.frameOrder == 1 and kept.frameOrder[1] == "f1" and kept.defaults.appearance.scale == 1,
        target .. ": existing floatingDisplay kept, malformed entries dropped")
    local locations = mdb.npcLocations.byNPC
    Check(Count(locations) == 1 and locations[42].name == "Kept" and #locations[42].points == 1,
        target .. ": existing npcLocations kept, malformed entries dropped")
    Check(migrated.NPCLocations:FindOnMap({ uiMapID = 85 })[1].npcID == 42, target .. ": migrated data queryable")

    -- Wrong-typed schema 13 tables are replaced at load, not rejected.
    local _, repaired = Start(target, { schemaVersion = 13, characters = { byID = {}, aliases = {}, seenOrder = {} },
        settings = { accountView = {}, floatingDisplay = "broken" }, npcLocations = { byNPC = 7 } })
    local rdb = repaired.Database:GetDB()
    Check(type(rdb.settings.floatingDisplay) == "table" and rdb.settings.floatingDisplay.enabled == true
        and type(rdb.npcLocations.byNPC) == "table" and rdb.npcLocations.version == 1, target .. ": malformed tables normalized")

    -- The step itself is idempotent on fresh and existing tables.
    local step = repaired.Migrations._steps[13]
    local fresh = {}
    step(fresh); step(fresh)
    Check(fresh.settings.floatingDisplay.enabled == true and fresh.npcLocations.version == 1, target .. ": step on empty db")
    local same = { settings = { floatingDisplay = kept }, npcLocations = mdb.npcLocations }
    step(same); step(same)
    Check(same.settings.floatingDisplay == kept and kept.enabled == false and same.npcLocations.byNPC[42].name == "Kept"
        and #kept.frameOrder == 1, target .. ": step never overwrites existing tables")
end

-- Clients without GetPlayerMapPosition: no record, no error.
local env, core, event, flush = Start("Mists")
env.C_Map.GetPlayerMapPosition = nil
event("MERCHANT_SHOW"); flush()
Check(next(core.Database:GetDB().npcLocations.byNPC) == nil, "missing map position API records nothing")
env.C_Map = nil
event("MERCHANT_SHOW"); flush()
Check(next(core.Database:GetDB().npcLocations.byNPC) == nil, "missing C_Map records nothing")

print("PASS npc locations: " .. checks .. " checks")
