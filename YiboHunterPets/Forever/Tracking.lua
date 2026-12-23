local _, Addon = ...

Addon.pageID = "hunter-pets"
Addon.DB_VERSION = 1

-- Account SavedVariables (YiboHunterPetsForeverDB):
--   version = 1
--   characters[coreCharacterID] = {                 -- hunters only
--     name, class, seenAt,
--     known   = { at, complete, ranks = { [petSpellID] = true } }
--               complete: the last full Beast Training read (all filters on) produced this set;
--               later learn messages and hunter spell checks only add positive entries.
--     trainer = { [petSpellID] = { level, points } }   read in game; overrides the catalog
--     tracked = { [petSpellID] = { petNumber = n | nil } }  nil petNumber = "hunter learns"
--     pets    = { active = pet, activeAt, stable = { [slotID] = pet }, stableAt }
--               pet = { petNumber, slotID, name, family, familyName, level, icon, creatureID,
--                       displayID, spells = { [spellID] = true }, spellsComplete, spellsFrom,
--                       trainingPoints, at }
--   }
--   settings = { tooltip = { unlearned, learned, unconfirmed, tracking, attack }, filters = { ... },
--                maps = { tomtom, waypointui, handynotes },   map providers used by the Mark button
--                view = "skills" | "zones",   main window view (skill table or by-zone list), default "skills"
--                pinCurrentZone = boolean }   by-zone view: the player's zone first, default true
--   (Map placements of this session are kept in memory only, see Maps.lua.)
--   liveNames[clientLocale][npcID] = name   unit names read in game that differ from the catalog
-- A failed or partial read never clears a stored value.

local TOOLTIP_KEYS = { "unlearned", "learned", "unconfirmed", "tracking", "attack" }
Addon.TOOLTIP_KEYS = TOOLTIP_KEYS
local MAP_PROVIDERS = { "tomtom", "waypointui", "handynotes" }
Addon.MAP_PROVIDERS = MAP_PROVIDERS

local function Table(parent, key)
    if type(parent[key]) ~= "table" then parent[key] = {} end
    return parent[key]
end

function Addon.NormalizeDB(db)
    if type(db) ~= "table" then db = {} end
    db.version = Addon.DB_VERSION
    Table(db, "characters")
    local settings = Table(db, "settings")
    local tooltip = Table(settings, "tooltip")
    for _, key in ipairs(TOOLTIP_KEYS) do
        if type(tooltip[key]) ~= "boolean" then tooltip[key] = true end
    end
    Table(settings, "filters")
    if settings.view ~= "zones" then settings.view = "skills" end
    if type(settings.pinCurrentZone) ~= "boolean" then settings.pinCurrentZone = true end
    local maps = Table(settings, "maps")
    for _, key in ipairs(MAP_PROVIDERS) do
        if type(maps[key]) ~= "boolean" then maps[key] = true end
    end
    return db
end

local function NormalizeRecord(record)
    Table(record, "known")
    Table(record.known, "ranks")
    Table(record, "trainer")
    Table(record, "tracked")
    local pets = Table(record, "pets")
    Table(pets, "stable")
    Table(pets, "seen")
    return record
end

function Addon.Record(characterID)
    local record = characterID and Addon.db.characters[characterID]
    if type(record) == "table" then return NormalizeRecord(record) end
end

function Addon.CurrentID()
    return Addon.core.Characters:GetCurrentID()
end

-- Creates the current character's record; hunters only.
function Addon.CurrentRecord(create)
    if not Addon.IsHunter() then return nil end
    local id = Addon.CurrentID()
    if type(id) ~= "string" or id == "" then return nil end
    local record = Addon.Record(id)
    if not record and create then
        record = NormalizeRecord({})
        Addon.db.characters[id] = record
    end
    if record and create then
        local character = Addon.core.Characters:GetCurrent({ identityOnly = true })
        record.name = character and character.name or record.name
        record.class = "HUNTER"
        record.seenAt = time()
    end
    return record, id
end

local function Live(characterID)
    if characterID and characterID == Addon.CurrentID() then return Addon.snapshot end
end

function Addon.Requirement(record, id)
    local rank = Addon.Rank(id)
    if not rank then return end
    local read = record and record.trainer[id]
    return (read and read[1]) or rank.petLevel, (read and read[2]) or rank.trainingPoints
end

function Addon.HunterState(record, id)
    if not record then return "unknown" end
    if record.known.ranks[id] then return "known" end
    if record.known.complete then return "unlearned" end
    return "unknown"
end

local function ApplyTrainer(trainer, record)
    if not trainer then return end
    if trainer.kind == "beast-training" then
        if trainer.complete then
            local ranks = {}
            for id in pairs(trainer.rows) do ranks[id] = true end
            record.known = { at = time(), complete = true, ranks = ranks }
        else
            for id in pairs(trainer.rows) do record.known.ranks[id] = true end
        end
        for id, row in pairs(trainer.rows) do
            if type(row.requiredLevel) == "number" and type(row.cost) == "number" and row.requiredLevel > 0 then
                record.trainer[id] = { row.requiredLevel, row.cost }
            end
        end
    elseif trainer.kind == "npc" then
        for id, row in pairs(trainer.rows) do
            if row.status == "used" then record.known.ranks[id] = true end
        end
    end
end

local function CopyPet(pet, at, from)
    local copy = {}
    for key, value in pairs(pet) do
        if type(value) == "table" then
            local inner = {}
            for k, v in pairs(value) do inner[k] = v end
            copy[key] = inner
        else
            copy[key] = value
        end
    end
    copy.at, copy.spellsFrom = at, copy.spells and from or nil
    return copy
end

-- Live active pet: list entry plus spellbook, level and training points.
local function ApplyActive(snapshot, pets)
    local pet = snapshot.activePet
    if not pet then return end
    local stored = pets.active
    local record = CopyPet(pet, time(), "stable")
    if snapshot.petOut and snapshot.petSpells then
        record.spells, record.spellsComplete, record.spellsFrom = {}, snapshot.petBookComplete == true, "book"
        for id in pairs(snapshot.petSpells) do record.spells[id] = true end
        record.level = snapshot.petLevel or record.level
        record.trainingPoints = snapshot.trainingPoints
    elseif stored and stored.petNumber == pet.petNumber then
        -- Pet dismissed: keep what the spellbook last showed for this pet.
        if not record.spells then record.spells, record.spellsComplete, record.spellsFrom = stored.spells, stored.spellsComplete, stored.spellsFrom end
        record.trainingPoints = stored.trainingPoints
    end
    pets.active, pets.activeAt = record, record.at
    pets.seen[record.petNumber] = record
end

function Addon.Observe()
    local snapshot = Addon.ReadForeverPetSkills()
    if not snapshot then Addon.snapshot = nil; return end
    local record = Addon.CurrentRecord(true)
    if not record then return end
    ApplyTrainer(snapshot.trainer, record)
    for id in pairs(snapshot.hunterSpells) do record.known.ranks[id] = true end
    ApplyActive(snapshot, record.pets)
    Addon.snapshot = snapshot
end

-- Called only while the stable is confirmed open. A nil read keeps the previous record.
function Addon.ObserveStable()
    local record = Addon.CurrentRecord(true)
    if not record then return false end
    local read = Addon.ReadStable()
    if not read then return false end
    local now = time()
    local pets = record.pets
    local active = read.active[1]
    if active and active.slotID == 1 then
        local previous = pets.active
        local copy = CopyPet(active, now, "stable")
        if previous and previous.petNumber == copy.petNumber then
            copy.trainingPoints = previous.trainingPoints
            if not copy.spells then copy.spells, copy.spellsComplete, copy.spellsFrom = previous.spells, previous.spellsComplete, previous.spellsFrom end
        end
        pets.active, pets.activeAt = copy, now
    elseif #read.active == 0 then
        pets.active, pets.activeAt = nil, now
    end
    local stable = {}
    for _, pet in ipairs(read.stable) do stable[pet.slotID] = CopyPet(pet, now, "stable") end
    pets.stable, pets.stableAt = stable, now
    -- A confirmed stable read lists every pet the hunter owns.
    local seen = {}
    if pets.active then seen[pets.active.petNumber] = pets.active end
    for _, pet in pairs(stable) do seen[pet.petNumber] = pet end
    pets.seen = seen
    return true
end

function Addon.ObserveLearning(message)
    if type(message) ~= "string" or (issecretvalue and issecretvalue(message)) then return end
    local prefix, suffix = (ERR_LEARN_SPELL_S or ""):match("^(.-)%%s(.*)$")
    if not prefix or message:sub(1, #prefix) ~= prefix
        or (#suffix > 0 and message:sub(-#suffix) ~= suffix) then return end
    local id = Addon.RankForHunterSpell(tonumber(message:match("|Hspell:(%d+)")))
    local record = id and Addon.CurrentRecord(true)
    if record then
        record.known.ranks[id] = true
        return true
    end
end

-- Pet slots: "active", "stable1", "stable2". Stable pets are ordered by slotID.
Addon.PET_SLOTS = { "active", "stable1", "stable2" }

function Addon.PetInSlot(record, slot)
    if not record then return nil end
    local pets = record.pets
    if slot == "active" then return pets.active, pets.activeAt ~= nil end
    local ids = {}
    for slotID in pairs(pets.stable) do ids[#ids + 1] = slotID end
    table.sort(ids)
    local index = slot == "stable1" and 1 or 2
    return ids[index] and pets.stable[ids[index]] or nil, pets.stableAt ~= nil
end

function Addon.PetByNumber(record, petNumber)
    if not (record and petNumber) then return nil end
    local pets = record.pets
    if pets.active and pets.active.petNumber == petNumber then return pets.active end
    for _, pet in pairs(pets.stable) do
        if pet.petNumber == petNumber then return pet end
    end
    -- Last record of a pet moved out of the active slot since the last stable read.
    return pets.seen[petNumber]
end

function Addon.OwnPets(record)
    local list = {}
    for _, slot in ipairs(Addon.PET_SLOTS) do
        local pet = Addon.PetInSlot(record, slot)
        if pet then list[#list + 1] = { slot = slot, pet = pet } end
    end
    return list
end

-- Per-pet status for one rank. Returns state, detail.
--   empty | unread | unknown | family | known | level(N) | points(N) | blocked | needHunter | hunterUnknown | trainable
function Addon.PetStatus(record, pet, id, characterID, read)
    if not pet then return read and "empty" or "unread" end
    if not pet.family then return "unknown" end
    if not Addon.FamilyCanLearn(pet.family, id) then return "family" end
    local live = Live(characterID)
    local isOut = live and live.petOut and live.activePet and live.activePet.petNumber == pet.petNumber
    local spells, complete = pet.spells, pet.spellsComplete
    if isOut and live.petSpells then spells, complete = live.petSpells, live.petBookComplete end
    if spells and spells[id] then return "known" end
    if not spells or not complete then return "unknown" end
    local level, points = Addon.Requirement(record, id)
    local petLevel = isOut and live.petLevel or pet.level
    if type(level) == "number" and type(petLevel) == "number" and petLevel < level then return "level", level end
    local tp = isOut and live.trainingPoints or nil
    if type(points) == "number" and type(tp) == "number" and tp < points then return "points", points end
    if isOut then
        local trainer = live.trainer
        local row = trainer and trainer.kind == "beast-training" and trainer.rows[id]
        if row and row.status == "unavailable" then return "blocked" end
    end
    local hunter = Addon.HunterState(record, id)
    if hunter == "unlearned" then return "needHunter" end
    if hunter == "unknown" then return "hunterUnknown" end
    return "trainable"
end

-- Tracking ----------------------------------------------------------------

function Addon.SetTracked(characterID, id, goal)
    local record = Addon.Record(characterID)
    if not record or not Addon.Rank(id) then return false end
    if goal == nil then
        record.tracked[id] = nil
    elseif goal == "hunter" then
        record.tracked[id] = {}
    elseif type(goal) == "number" then
        local pet = Addon.PetByNumber(record, goal)
        if not pet or not Addon.FamilyCanLearn(pet.family, id) then return false end
        record.tracked[id] = { petNumber = goal }
    else
        return false
    end
    Addon.NotifyChanged()
    return true
end

-- Next step for one tracked item. Returns step, detail, done.
--   hunter goal: hunterLearn | done
--   pet goal: hunterLearn | summon | level(N) | points(N) | teach | blocked | unknown | done | petMissing
function Addon.TrackStep(record, id, characterID)
    local goal = record and record.tracked[id]
    if not goal then return nil end
    local hunter = Addon.HunterState(record, id)
    if not goal.petNumber then
        if hunter == "known" then return "done", nil, true end
        return "hunterLearn"
    end
    local pet = Addon.PetByNumber(record, goal.petNumber)
    if not pet then return "petMissing" end
    local state, detail = Addon.PetStatus(record, pet, id, characterID, true)
    if state == "known" then return "done", nil, true end
    if hunter ~= "known" then return "hunterLearn" end
    local live = Live(characterID)
    local isOut = live and live.petOut and live.activePet and live.activePet.petNumber == goal.petNumber
    if not isOut then return "summon" end
    if state == "level" or state == "points" then return state, detail end
    if state == "blocked" or state == "family" then return "blocked" end
    if state == "trainable" then return "teach" end
    return "unknown"
end

function Addon.NotifyChanged()
    if Addon.core and Addon.core.AccountView then Addon.core.AccountView:NotifyPageChanged(Addon.pageID) end
end
