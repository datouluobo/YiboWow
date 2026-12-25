local _, ns = ...
if not ns.YBP_TARGET_OK then return end

local function call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

-- Same unlock test as the native Stable UI. Occupied locked slots still belong to the hunter.
local callPet = { 883, 83242, 83243, 83244, 83245 }
local function locked(slot)
    local bank = _G.Enum and Enum.SpellBookSpellBank
    if not bank or not callPet[slot] then return end
    local ok, known = call(_G.C_SpellBook and C_SpellBook.IsSpellInSpellBook, callPet[slot], bank.Player, false)
    if ok and known == false then return true end
end

local function lockedSlots()
    local slots = {}
    for i = 1, #callPet do
        if locked(i) then slots[#slots + 1] = i end
    end
    return slots
end

local function normalize(list, extraIndex)
    if type(list) ~= "table" then return nil end
    local rows, seen, repeats = {}, {}, {}
    for _, pet in pairs(list) do
        if type(pet) ~= "table" or type(pet.slotID) ~= "number" or pet.slotID < 1
            or pet.slotID % 1 ~= 0 or type(pet.name) ~= "string"
            or (type(pet.icon) ~= "number" and type(pet.icon) ~= "string")
            or type(pet.level) ~= "number" or type(pet.familyName) ~= "string" then return nil end
        local previous = seen[pet.slotID]
        if previous then
            -- The stable list can repeat its extra-slot entry while the count counts it once.
            if pet.slotID ~= extraIndex or type(pet.petNumber) ~= "number" or pet.petNumber <= 0
                or pet.petNumber ~= previous.petNumber or pet.name ~= previous.name or pet.icon ~= previous.icon
                or pet.level ~= previous.level or pet.familyName ~= previous.familyName
                or pet.displayID ~= previous.displayID or pet.creatureID ~= previous.creatureID then return nil end
            repeats[pet.slotID] = (repeats[pet.slotID] or 0) + 1
        else
            seen[pet.slotID] = pet
        end
    end
    for _, pet in pairs(seen) do
        local displayID = pet.displayID
        if type(displayID) ~= "number" or displayID <= 0 or displayID >= math.huge
            or displayID % 1 ~= 0 then displayID = nil end
        local creatureID = pet.creatureID
        if type(creatureID) ~= "number" or creatureID <= 0 or creatureID >= math.huge
            or creatureID % 1 ~= 0 then creatureID = nil end
        rows[#rows + 1] = { slotID = pet.slotID, name = pet.name, icon = pet.icon,
            locked = locked(pet.slotID), nativeRepeats = repeats[pet.slotID], petNumber = type(pet.petNumber) == "number" and pet.petNumber or nil,
            level = pet.level, family = pet.familyName, displayID = displayID, creatureID = creatureID }
    end
    table.sort(rows, function(a, b) return a.slotID < b.slotID end)
    return rows
end

-- Outside a stable session only the carried roster can be refreshed.
function ns.ReadActivePets()
    if not ns.IsExpectedClient() then return nil end
    local api = _G.C_StableInfo or {}
    local ok, count = call(api.GetNumActivePets)
    if not ok or type(count) ~= "number" or count < 1 then return nil end
    local listed, list = call(api.GetActivePetList)
    local active = listed and normalize(list)
    local checked, after = call(api.GetNumActivePets)
    if not active or not checked or #active ~= count or after ~= count then return nil end
    local version, build = GetBuildInfo()
    return { lockedSlots = lockedSlots(), active = active, stable = {}, completeness = "unverified",
        coverage = "retail-active", sourceBuild = tostring(version) .. "/" .. tostring(build) }
end

-- Candidate reads cannot prove completeness; retain only scalar business fields.
ns.ReadOfflinePets = function()
    if not ns.IsExpectedClient() then
        return nil, "wrong-target"
    end
    local api = _G.C_StableInfo or {}
    local okAt, atStable = call(api.IsAtStableMaster)
    local okBeforeA, beforeActive = call(api.GetNumActivePets)
    local okBeforeS, beforeStable = call(api.GetNumStablePets)
    local okA, rawActive = call(api.GetActivePetList)
    local okS, rawStable = call(api.GetStabledPetList)
    local okAC, activeCount = call(api.GetNumActivePets)
    local okSC, stableCount = call(api.GetNumStablePets)
    local okAfter, stillAtStable = call(api.IsAtStableMaster)
    if not (okAt and atStable == true and okBeforeA and okBeforeS and okA and okS and okAC and okSC
        and okAfter and stillAtStable == true)
        or type(activeCount) ~= "number" or type(stableCount) ~= "number"
        or beforeActive ~= activeCount or beforeStable ~= stableCount then return nil, "unavailable" end
    local constants = _G.Constants and (Constants.PetConsts or Constants.PetConsts_PostCata) or {}
    local extraIndex = type(constants.EXTRA_PET_STABLE_SLOT) == "number"
        and constants.EXTRA_PET_STABLE_SLOT + 1 or nil
    local active, stable = normalize(rawActive), normalize(rawStable, extraIndex)
    if not active or not stable or #active ~= activeCount or #stable ~= stableCount then
        return nil, "unavailable"
    end
    local occupied = {}
    for _, pet in ipairs(active) do occupied[pet.slotID] = true end
    for _, pet in ipairs(stable) do
        if occupied[pet.slotID] then return nil, "unavailable" end
    end
    local bonusOK, bonus = call(api.IsBonusPetSlotAvailable)
    local version, build = GetBuildInfo()
    local evidence = { activeCount = activeCount, stableCount = stableCount, extraIndex = extraIndex }
    if bonusOK and type(bonus) == "boolean" then evidence.bonusAvailable = bonus end
    return { lockedSlots = lockedSlots(), active = active, stable = stable, completeness = "unverified",
        sourceBuild = tostring(version) .. "/" .. tostring(build),
        coverage = "retail-list-candidate", evidence = evidence }, "unverified"
end
