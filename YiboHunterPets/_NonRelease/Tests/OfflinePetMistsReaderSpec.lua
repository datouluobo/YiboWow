WOW_PROJECT_ID, WOW_PROJECT_MISTS_CLASSIC = 19, 19
NUM_PET_ACTIVE_SLOTS, NUM_PET_STABLE_SLOTS, NUM_PET_STABLE_PAGES = 1, 1, 1
C_StableInfo = { GetNumActivePets = function() return 1 end, GetNumStablePets = function() return 0 end }
GetBuildInfo = function() return "fixture", "fixture" end
local malformed = true
GetStablePetInfo = function(slot)
    if slot == 1 then return 1, "pet", 10, "family" end
    if malformed then return nil, nil, 10, "family" end
    return nil, nil, 0, nil
end
local ns = {}
assert(loadfile("YiboHunterPets/Mists/Target.lua"))("YiboHunterPets", ns)
assert(loadfile("YiboHunterPets/Mists/OfflinePetReader.lua"))("YiboHunterPets", ns)
local sample, status = ns.ReadOfflinePets()
assert(sample == nil and status == "unavailable")
assert(ns.ReadActivePets().active[1].name == "pet")
malformed = false
sample, status = ns.ReadOfflinePets()
assert(sample and status == "unverified" and #sample.active == 1 and #sample.stable == 0)
print("OfflinePetMistsReaderSpec: incomplete slot rejected; empty candidate remains unverified")

UnitGUID = function() return "Creature-0-1-2-3-59139-ABC" end
UnitCreatureFamily = function() return "Goat" end
GetTime = function() return 10 end
C_Map = { GetBestMapForUnit = function() return 376 end }
local function sampleTame()
    return { active = { {slotID = 1, name = "pet", family = "family"}, {slotID = 2, displayID = 45171, family = "Goat"} }, stable = {} }
end
ns.TameEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 1515)
ns.TameEvent("UNIT_SPELLCAST_INTERRUPTED", "player", "cast", 1515)
local cancelled = sampleTame()
ns.AttachPetOrigins(cancelled)
assert(not cancelled.active[2].creatureID)
ns.TameEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "cast", 1515)
local after = sampleTame()
ns.AttachPetOrigins(after)
assert(after.active[2].creatureID == 59139 and after.active[2].tameMapID == 376)
local moved = {active = {}, stable = {{slotID = 7, displayID = 45171, family = "Goat"}}}
ns.AttachPetOrigins(moved, {activeObservation = after})
assert(moved.stable[1].tameMapID == 376)

-- Channel completion may precede a usable active list by several seconds.
local timers, reads = {}, 0
C_Timer = { After = function(delay, callback) timers[delay] = callback end }
UnitGUID = function() return "Creature-0-1-2-3-58910-ABC" end
UnitCreatureFamily = function() return "Bird of Prey" end
local eagle = { name = "Bird of Prey", family = "Bird of Prey", slotID = 2, displayID = 40106 }
assert(ns.PetSourceHint(eagle).npc == 58910)
local function refresh()
    reads = reads + 1
    local value = sampleTame()
    value.active[2] = reads > 1 and eagle or nil
    ns.AttachPetOrigins(value)
end
ns.TameEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "eagle", 1515, refresh)
ns.TameEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "eagle", 1515, refresh)
assert(reads == 1 and not eagle.creatureID)
timers[2.5]()
assert(eagle.creatureID == 58910 and eagle.tameMapID == 376)
timers[6](); timers[12](); timers[22]()
assert(reads == 2)
print("Delayed tame, origin and retry cancellation passed")
