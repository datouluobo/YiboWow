local Core = _G.YiboCore

local CharacterCleanup = {}
Core.CharacterCleanup = CharacterCleanup
CharacterCleanup._owners = CharacterCleanup._owners or {}
CharacterCleanup.MAX_HISTORY = 100
CharacterCleanup.EXPECTED_OWNERS = Core.Locale:Bind(function()
    local target, owners = Core._private and Core._private.target, {}
    for name, policy in pairs(target and target.addons or {}) do
        if policy.cleanupKey then owners[name] = Core:Text(policy.cleanupKey) end
    end
    return owners
end)

local function Copy(value)
    return Core.Defaults:Copy(value)
end

local function Timestamp()
    return (GetServerTime and GetServerTime()) or time()
end

local function History()
    local db = Core.Database:GetDB()
    db.characterDeletionHistory = type(db.characterDeletionHistory) == "table" and db.characterDeletionHistory or {}
    return db.characterDeletionHistory
end

local function KnownOwners()
    local db = Core.Database:GetDB()
    db.characterDataOwners = type(db.characterDataOwners) == "table" and db.characterDataOwners or {}
    local result = {}
    local function Add(name)
        if type(name) == "string" and name ~= "" then result[name] = true end
    end
    for name, enabled in pairs(db.characterDataOwners) do if enabled == true then Add(name) end end
    for name in pairs(CharacterCleanup.EXPECTED_OWNERS) do result[name] = true end
    for name in pairs(CharacterCleanup._owners) do Add(name) end
    -- Older tombstones lack requiredOwners. Acknowledgements and failures are
    -- still evidence of an owner, even if its current target policy changed.
    for _, record in pairs(db.characterDeletionHistory or {}) do
        if type(record) == "table" then
            for _, field in ipairs({ "requiredOwners", "acknowledgedOwners", "failures" }) do
                if type(record[field]) == "table" then for name in pairs(record[field]) do Add(name) end end
            end
        end
    end
    return result
end

local function CompactCharacter(character)
    return {
        id = character.id,
        name = character.name,
        realm = character.realm,
        class = character.class,
        level = character.level,
        lastSeenAt = character.lastSeenAt,
    }
end

local function SortedHistory()
    local records = {}
    for _, record in pairs(History()) do
        if type(record) == "table" and type(record.id) == "string" then records[#records + 1] = record end
    end
    table.sort(records, function(left, right)
        if (tonumber(left.deletedAt) or 0) ~= (tonumber(right.deletedAt) or 0) then
            return (tonumber(left.deletedAt) or 0) < (tonumber(right.deletedAt) or 0)
        end
        return tostring(left.id) < tostring(right.id)
    end)
    return records
end

local function PruneHistory()
    local records = SortedHistory()
    local owners = KnownOwners()
    local removeCount = math.max(0, #records - CharacterCleanup.MAX_HISTORY)
    for _, record in ipairs(records) do
        if removeCount <= 0 then break end
        local safe = type(record.acknowledgedOwners) == "table"
        for addonName in pairs(owners) do
            if not safe or record.acknowledgedOwners[addonName] ~= true then safe = false; break end
        end
        if safe and not next(record.failures or {}) then
            History()[record.id] = nil
            removeCount = removeCount - 1
        end
    end
end

local function CallOwner(owner, method, ...)
    local callback = owner and owner[method]
    if type(callback) ~= "function" then return nil, Core:Text("CORE.DATA_OWNER_DOES_NOT_PROVIDE") .. tostring(method) .. Core:Text("FORMAT.PERIOD") end
    local arguments = { ... }
    local unpackArguments = unpack or table.unpack
    local ok, first, second = xpcall(function() return callback(unpackArguments(arguments)) end, function(message) return tostring(message) end)
    if not ok then return nil, first end
    return first, second
end

function CharacterCleanup:GetOwners()
    local owners = {}
    for addonName, owner in pairs(self._owners) do owners[addonName] = owner end
    return owners
end

function CharacterCleanup:ProcessOwnerRecord(addonName, record, replay)
    local owner = self._owners[addonName]
    if not owner or type(record) ~= "table" then return nil, Core:Text("CORE.DATA_OWNER_IS_CURRENTLY_UNAVAILABLE") end
    record.acknowledgedOwners = type(record.acknowledgedOwners) == "table" and record.acknowledgedOwners or {}
    record.failures = type(record.failures) == "table" and record.failures or {}
    if record.acknowledgedOwners[addonName] == true then return true end
    local deleted, errorMessage = CallOwner(owner, "Delete", Copy(record.character), Copy(record.aliases or {}), { deletedAt = record.deletedAt, deletionID = record.id, replay = replay == true })
    if deleted == true then
        record.acknowledgedOwners[addonName] = true
        record.failures[addonName] = nil
        return true
    end
    errorMessage = tostring(errorMessage or Core:Text("CORE.FAILED_TO_DELETE_CHARACTER_CACHE"))
    record.failures[addonName] = errorMessage
    return nil, errorMessage
end

function CharacterCleanup:RegisterOwner(addonName, definition)
    if type(addonName) ~= "string" or addonName == "" or type(definition) ~= "table" then
        return nil, Core:Text("CORE.INVALID_CHARACTER_DATA_OWNER_REGISTRATION")
    end
    if not (Core.Registry and Core.Registry:Get(addonName)) then
        return nil, Core:Text("CORE.CHARACTER_DATA_OWNER_S_ADDON_IS_NOT") .. addonName
    end
    if type(definition.Inspect) ~= "function" or type(definition.Delete) ~= "function" then
        return nil, Core:Text("CORE.CHARACTER_DATA_OWNERS_MUST_PROVIDE_INSPECT_AND")
    end
    if self._owners[addonName] then return nil, Core:Text("CORE.CHARACTER_DATA_OWNER_ALREADY_REGISTERED") .. addonName end
    self._owners[addonName] = { addonName = addonName, Inspect = definition.Inspect, Delete = definition.Delete }
    Core.Database:GetDB().characterDataOwners = type(Core.Database:GetDB().characterDataOwners) == "table" and Core.Database:GetDB().characterDataOwners or {}
    Core.Database:GetDB().characterDataOwners[addonName] = true
    self:RetryPending(addonName)
    return true
end

function CharacterCleanup:RetryPending(onlyAddonName)
    local processed, failed = 0, 0
    for _, record in ipairs(SortedHistory()) do
        for addonName in pairs(self._owners) do
            if not onlyAddonName or onlyAddonName == addonName then
                record.acknowledgedOwners = record.acknowledgedOwners or {}
                if record.acknowledgedOwners[addonName] ~= true then
                    local ok = self:ProcessOwnerRecord(addonName, record, true)
                    if ok then processed = processed + 1 else failed = failed + 1 end
                end
            end
        end
    end
    return processed, failed
end

function CharacterCleanup:GetImpact(characterID)
    local character = Core.Characters:Get(characterID)
    if not character then return nil, Core:Text("CORE.CHARACTER_CACHE_DOES_NOT_EXIST") end
    local aliases = Core.Characters:GetAliases(characterID)
    local impact = { character = character, aliases = aliases, owners = {} }
    -- Core-owned: floating display items pinned to this character (C15).
    local floating = Core.FloatingReadings
    impact.floatingItems = floating and floating:CountCharacterRefs(characterID) or 0
    for addonName, owner in pairs(self._owners) do
        local supplied, errorMessage = CallOwner(owner, "Inspect", Copy(character), Copy(aliases))
        if type(supplied) == "table" then
            impact.owners[addonName] = supplied
        else
            impact.owners[addonName] = { hasData = nil, label = addonName, error = tostring(errorMessage or Core:Text("CORE.CANNOT_READ_CACHE_SUMMARY")) }
        end
    end
    for addonName in pairs(KnownOwners()) do
        -- An owner that is not loaded is listed only when it could hold data:
        -- it registered before (characterDataOwners) or is installed now.
        -- Never-installed target addons are not mentioned (`addon-availability:1`).
        if not impact.owners[addonName] and (not Core.Addons or Core.Addons:MayHoldData(addonName)) then
            impact.owners[addonName] = { hasData = nil, label = self.EXPECTED_OWNERS[addonName] or addonName, detail = Core:Text("CORE.ADDON_NOT_LOADED_CLEAN_UP_WHEN_IT") }
        end
    end
    return impact
end

function CharacterCleanup:CanDelete(characterID)
    return Core.Characters:CanDelete(characterID)
end

function CharacterCleanup:Delete(characterID)
    local canDelete, errorMessage = self:CanDelete(characterID)
    if not canDelete then return nil, errorMessage end
    local impact = self:GetImpact(characterID)
    if not impact then return nil, Core:Text("CORE.CANNOT_READ_CHARACTER_CACHE") end

    local now = Timestamp()
    local deletionID = "delete:" .. tostring(now) .. ":" .. tostring(characterID)
    local suffix = 1
    while History()[deletionID] do
        suffix = suffix + 1
        deletionID = "delete:" .. tostring(now) .. ":" .. tostring(characterID) .. ":" .. suffix
    end
    local record = {
        id = deletionID,
        characterID = characterID,
        character = CompactCharacter(impact.character),
        aliases = Copy(impact.aliases),
        deletedAt = now,
        acknowledgedOwners = {},
        failures = {},
        requiredOwners = KnownOwners(),
    }
    History()[deletionID] = record

    local result = { complete = true, owners = {}, deletionID = deletionID }
    local resultOwners = {}
    for addonName in pairs(KnownOwners()) do resultOwners[addonName] = true end
    for addonName in pairs(self._owners) do resultOwners[addonName] = true end
    for addonName in pairs(resultOwners) do
        if self._owners[addonName] then
            local deleted, ownerError = self:ProcessOwnerRecord(addonName, record)
            result.owners[addonName] = deleted and { status = "deleted" } or { status = "pending", error = ownerError }
            if not deleted then result.complete = false end
        else
            result.owners[addonName] = { status = "pending", error = Core:Text("CORE.ADDON_IS_NOT_LOADED") }
            result.complete = false
        end
    end

    local deletedCore, coreError = Core.Characters:DeleteCached(characterID)
    if not deletedCore then
        History()[deletionID] = nil
        return nil, coreError
    end
    local floating = Core.FloatingReadings
    if floating then
        local ok, removed = pcall(floating.RemoveCharacterRefs, floating, characterID)
        result.floatingItemsRemoved = ok and removed or 0
    end
    PruneHistory()
    Core.Events:Fire("CHARACTER_CACHE_DELETED", characterID, Copy(record.character), Copy(result))
    return result
end

function CharacterCleanup:IsLegacyImportBlocked(sourceAddon, legacyKey, proposedID, data)
    local active = proposedID and Core.Characters:Get(proposedID)
    if active then return false end
    local aliases = {}
    if type(legacyKey) == "string" then aliases[legacyKey] = true end
    if type(data) == "table" and data.name and data.realm then
        for _, alias in ipairs(Core.Characters:BuildLegacyAliases(data.name, data.realm)) do aliases[alias] = true end
    end
    for _, record in ipairs(SortedHistory()) do
        if not Core.Characters:Get(record.characterID) then
            if proposedID and proposedID == record.characterID then return true, record end
            for alias in pairs(aliases) do
                if record.aliases and record.aliases[alias] then return true, record end
            end
        end
    end
    return false
end

Core.Capabilities:Register("character-cleanup", 2)
