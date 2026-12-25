local _, ns = ...

-- Catalog: Forever/Data.lua (generated). Rank rows are
-- { ability, rank, source, petLevel, trainingPoints, hunterSpellID, teachers, levelFrom, pointsFrom, familySet, familiesFrom }.
-- Beast rows are { family, minLevel, maxLevel, uiMapID, classification, { enUS, zhCN, zhTW }, { x1, y1, ... } }
-- with coordinates on the 0-100 map scale.
local data = ns.Data or { ranks = {} }
local ranks, beasts = data.ranks or {}, data.beasts or {}
local familySets, families = data.familySets or {}, data.families or {}
local classTrainerKind, petTrainerKind = 0, 3
local teachesByBeast, familyByIcon, familyByName, abilityFirstRank

local function Read(api, ...)
    if type(api) ~= "function" then return end
    local ok, first, second, third, fourth = pcall(api, ...)
    if not ok then return end
    if issecretvalue and (issecretvalue(first) or issecretvalue(second)
        or issecretvalue(third) or issecretvalue(fourth)) then
        return
    end
    return first, second, third, fourth
end
ns.SafeRead = Read

local function Number(value)
    if issecretvalue and issecretvalue(value) then return nil end
    if type(value) == "number" and value == value and value > -math.huge and value < math.huge then return value end
end

local function CreatureID(unit)
    local guid = Read(UnitGUID, unit)
    if type(guid) == "string" then
        local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
        if kind == "Creature" or kind == "Vehicle" then return tonumber(id), guid end
    end
end

function ns.Rank(id)
    local row = ranks[id]
    if not row then return end
    return {
        id = id, ability = row[1], rank = row[2], source = row[3], petLevel = row[4],
        trainingPoints = row[5], hunterSpellID = row[6], teachers = row[7] or {},
        families = familySets[row[10]],
    }
end

function ns.Beast(npcID)
    local row = beasts[npcID]
    if not row then return end
    local names = row[6] or {}
    return { id = npcID, family = row[1], minLevel = row[2], maxLevel = row[3], mapID = row[4],
        classification = row[5], names = { enUS = names[1], zhCN = names[2], zhTW = names[3] },
        coords = row[7] or {} }
end

function ns.Family(key)
    local row = families[key]
    if row then return { key = key, id = row[1], icon = row[2], names = { enUS = row[3], zhCN = row[4], zhTW = row[5] } } end
end

function ns.EachFamily()
    local keys = {}
    for key in pairs(families) do keys[#keys + 1] = key end
    table.sort(keys)
    return ipairs(keys)
end

-- Stable and pet APIs report an icon file ID and a localized family name.
function ns.FamilyFromPet(icon, familyName)
    if not familyByIcon then
        familyByIcon, familyByName = {}, {}
        for key, row in pairs(families) do
            familyByIcon[row[2]] = key
            for index = 3, 5 do
                if type(row[index]) == "string" then familyByName[row[index]:lower()] = key end
            end
        end
    end
    local key = Number(icon) and familyByIcon[icon]
    if not key and type(familyName) == "string" and not (issecretvalue and issecretvalue(familyName)) then
        key = familyByName[familyName:lower()]
    end
    return key
end

-- true when every hunter family can learn the rank.
function ns.FamilyCanLearn(familyKey, id)
    local row = ranks[id]
    local set = row and familySets[row[10]]
    if set == true then return familyKey ~= nil end
    if type(set) ~= "table" or not familyKey then return false end
    for _, key in ipairs(set) do if key == familyKey then return true end end
    return false
end

-- Catalog order: ability key, then rank.
function ns.EachRank()
    if not ns.rankOrder then
        local order = {}
        for id in pairs(ranks) do order[#order + 1] = id end
        table.sort(order, function(a, b)
            local left, right = ranks[a], ranks[b]
            if left[1] ~= right[1] then return left[1] < right[1] end
            return left[2] < right[2]
        end)
        ns.rankOrder = order
    end
    return ipairs(ns.rankOrder)
end

function ns.TeachesOf(npcID)
    if not teachesByBeast then
        teachesByBeast = {}
        for id, row in pairs(ranks) do
            for _, npc in ipairs(row[7] or {}) do
                local list = teachesByBeast[npc] or {}
                list[#list + 1] = id
                teachesByBeast[npc] = list
            end
        end
        for _, list in pairs(teachesByBeast) do table.sort(list) end
    end
    return teachesByBeast[npcID]
end

function ns.SpellName(id)
    local name = Read((C_Spell or {}).GetSpellName, id)
    if type(name) ~= "string" then name = Read(GetSpellInfo, id) end
    return type(name) == "string" and name ~= "" and name or nil
end

function ns.AbilityName(key)
    if not abilityFirstRank then
        abilityFirstRank = {}
        for _, id in ns.EachRank() do
            local ability = ranks[id][1]
            abilityFirstRank[ability] = abilityFirstRank[ability] or id
        end
    end
    local spell = abilityFirstRank[key] and ns.SpellName(abilityFirstRank[key])
    return spell and (spell:gsub("%s*%(.-%)$", "")) or key
end

local function ReadPetSpells()
    local book = C_SpellBook or {}
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
    local count = Read(book.HasPetSpells)
    if not bank or type(count) ~= "number" or count <= 0 then return nil end

    local spells = {}
    local complete = true
    for index = 1, count do
        local info = Read(book.GetSpellBookItemInfo, index, bank)
        local id = type(info) == "table" and Number(info.spellID)
        if type(info) ~= "table" or (issecretvalue and issecretvalue(info.spellID)) then
            complete = false
        elseif id then
            spells[id] = true
        end
    end
    return spells, complete
end

local function FiltersComplete()
    for _, filter in ipairs({ "available", "unavailable", "used" }) do
        if Read(GetTrainerServiceTypeFilter, filter) ~= true then return false end
    end
    return true
end

-- "beast-training" is the hunter's own Beast Training window: it lists every
-- pet skill rank the hunter knows when all three filters are on.
local function ReadTrainer()
    if not ClassTrainerFrame or not ClassTrainerFrame:IsShown() then return end
    local kind = Read((C_Trainer or {}).GetTrainerType)
    local npcID = CreatureID("npc")
    if kind == petTrainerKind and not npcID then
        kind = "beast-training"
    elseif kind == classTrainerKind and npcID then
        kind = "npc"
    else
        return
    end
    local count = Read(GetNumTrainerServices)
    if type(count) ~= "number" then return end

    local tooltips = C_TooltipInfo or {}
    local rows, readable = {}, true
    for index = 1, count do
        local tip = Read(tooltips.GetTrainerService, index)
        local id = tip and tip.id
        if not (issecretvalue and issecretvalue(id)) and type(id) == "number" then
            if ranks[id] then
                local _, status, _, requiredLevel = Read(GetTrainerServiceInfo, index)
                rows[id] = { status = status, requiredLevel = requiredLevel, cost = Read(GetTrainerServiceCost, index) }
            end
        else
            readable = false
        end
    end
    -- A full read needs a pet out and a non-empty list; an empty window without
    -- a pet must not be taken as "the hunter knows nothing".
    local complete = readable and count > 0 and Read(UnitExists, "pet") == true and FiltersComplete()
    return kind, npcID, rows, complete
end

function ns.ReadTarget(unit)
    local npcID, guid = CreatureID(unit)
    if not npcID then return end
    local speed = Read(UnitAttackSpeed, unit)
    local name = Read(UnitName, unit)
    return {
        npcID = npcID,
        guid = guid,
        name = type(name) == "string" and name ~= "" and name or nil,
        beast = ns.Beast(npcID),
        isBeast = Read(UnitCreatureFamily, unit) ~= nil,
        teaches = ns.TeachesOf(npcID),
        attackInterval = type(speed) == "number" and speed > 0 and speed or nil,
    }
end

-- One C_StableInfo pet entry. petAbilities is documented as a spell ID list;
-- anything else is ignored and marks the ability list as incomplete.
function ns.NormalizePet(pet)
    if type(pet) ~= "table" then return nil end
    local number, slot = Number(pet.petNumber), Number(pet.slotID)
    if not number or number <= 0 or not slot then return nil end
    local name = pet.name
    if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then name = nil end
    local familyName = pet.familyName
    if type(familyName) ~= "string" or (issecretvalue and issecretvalue(familyName)) then familyName = nil end
    local icon = Number(pet.icon) or (type(pet.icon) == "string" and pet.icon) or nil
    local record = {
        petNumber = number, slotID = slot, name = name, familyName = familyName,
        family = ns.FamilyFromPet(Number(pet.icon), familyName),
        level = Number(pet.level), icon = icon, creatureID = Number(pet.creatureID), displayID = Number(pet.displayID),
    }
    if type(pet.petAbilities) == "table" then
        local spells, complete = {}, true
        for _, entry in pairs(pet.petAbilities) do
            local id = Number(entry) or (type(entry) == "table" and Number(entry.spellID)) or nil
            if id then spells[id] = true else complete = false end
        end
        record.spells, record.spellsComplete = spells, complete
    end
    return record
end

local function ReadList(api)
    local list = Read(api)
    if type(list) ~= "table" then return nil end
    local pets = {}
    for _, entry in pairs(list) do
        local pet = ns.NormalizePet(entry)
        if not pet then return nil end
        pets[#pets + 1] = pet
    end
    table.sort(pets, function(a, b) return a.slotID < b.slotID end)
    return pets
end

-- nil when either list cannot be read; callers keep their previous record.
function ns.ReadStable()
    local api = C_StableInfo or {}
    local active, stable = ReadList(api.GetActivePetList), ReadList(api.GetStabledPetList)
    if not active or not stable then return nil end
    return { active = active, stable = stable }
end

function ns.ReadCurrentPetNumber()
    if not Read(UnitExists, "pet") then return end
    local active = ReadList((C_StableInfo or {}).GetActivePetList)
    for _, pet in ipairs(active or {}) do
        -- The unit GUID can change after relog. Active slot 1 provides the stable pet number.
        if pet.slotID == 1 then return pet.petNumber end
    end
end

function ns.IsForeverClient()
    return type(WOW_PROJECT_CAMELOT) == "number" and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
end

function ns.IsHunter()
    return select(2, UnitClass("player")) == "HUNTER"
end

-- Returns the raw observation. Tracking.lua merges it with the saved
-- per-character record before anything is displayed.
function ns.ReadForeverPetSkills()
    if not ns.IsForeverClient() then return nil, "wrong-target" end
    if not ns.IsHunter() then return nil, "not-hunter" end

    local result = { target = ns.ReadTarget("target") }
    local list = ReadList((C_StableInfo or {}).GetActivePetList)
    for _, pet in ipairs(list or {}) do
        if pet.slotID == 1 then result.activePet = pet end
    end
    result.activeListRead = list ~= nil
    if Read(UnitExists, "pet") then
        result.petOut = true
        result.petLevel = Number(Read(UnitLevel, "pet"))
        local total, spent = Read((C_PetInfo or {}).GetPetTrainingPoints)
        if type(total) == "number" and type(spent) == "number" then
            result.trainingPoints = math.max(0, total - spent)
        end
        result.petSpells, result.petBookComplete = ReadPetSpells()
    end

    local kind, npcID, rows, complete = ReadTrainer()
    result.trainer = kind and { kind = kind, npcID = npcID, rows = rows, complete = complete } or nil

    -- Positive hunter knowledge that does not need a window.
    result.hunterSpells = {}
    for id, row in pairs(ranks) do
        if row[6] and Read(IsPlayerSpell, row[6]) == true then result.hunterSpells[id] = true end
    end
    return result
end

-- Teaching spells (what the system message links when a hunter learns a rank).
function ns.RankForHunterSpell(spellID)
    if not ns.hunterIndex then
        ns.hunterIndex = {}
        for id, row in pairs(ranks) do
            if row[6] then ns.hunterIndex[row[6]] = id end
        end
    end
    return ns.hunterIndex[spellID]
end
