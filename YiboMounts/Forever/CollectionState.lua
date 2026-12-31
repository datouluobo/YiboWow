local _, NS = ...
-- Forever collection adapter (C_MountJournal). NS.CLIENT_SUPPORTED comes from
-- Forever/Target.lua, which the target manifest loads first.
--
-- Evidence (build 70450): GetMountIDs/GetMountInfoByID work; info field 11 was
-- true for exactly the two mounts the native journal listed (candidate
-- collected field). Anything that is not a plain boolean -- including secret
-- values -- is unknown (nil), and unknown is never shown as uncollected.
local State = {}
NS.CollectionState = State

local function IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

local function Plain(value)
    if IsSecret(value) then return nil end
    return value
end

local function CurrentFaction()
    if type(UnitFactionGroup) ~= "function" then return nil end
    local ok, faction = pcall(UnitFactionGroup, "player")
    faction = ok and Plain(faction) or nil
    return type(faction) == "string" and faction:lower() or nil
end

local function Journal()
    local journal = C_MountJournal
    if type(journal) ~= "table" or type(journal.GetMountInfoByID) ~= "function" then return nil end
    return journal
end

local function scopeReason(side, player)
    if (side == "horde" or side == "alliance") and (player == "horde" or player == "alliance") then
        return "OPPOSITE"
    end
    return "SCOPE_UNKNOWN"
end

-- Returns collected (true/false/nil), the entry's plain spell ID, and whether
-- the spell ID was secret. Result four is a fixed reason, never a raw API value.
local function ReadMountState(journal, mountJournalID, expectedSpellID, strictScope)
    if type(mountJournalID) ~= "number" or IsSecret(mountJournalID) then return nil, nil, nil, "INVALID_ID" end
    local ok, _, spellID, _, _, _, _, _, isFactionSpecific, faction, _, isCollected =
        pcall(journal.GetMountInfoByID, mountJournalID)
    if not ok then return nil, nil, nil, "API_ERROR" end
    local secretSpell = IsSecret(spellID)
    local restricted = strictScope and (IsSecret(isFactionSpecific) or IsSecret(faction))
    spellID, isFactionSpecific, faction = Plain(spellID), Plain(isFactionSpecific), Plain(faction)
    local secretCollected = IsSecret(isCollected)
    local collected
    if not secretCollected then collected = isCollected end
    if type(spellID) ~= "number" then return nil, nil, secretSpell, secretSpell and "SPELL_SECRET" or "SPELL_MISSING" end
    if type(expectedSpellID) == "number" and spellID ~= expectedSpellID then return nil, spellID end
    if collected == true then return true, spellID end
    if restricted then return nil, spellID, nil, "SCOPE_SECRET" end
    if strictScope and isFactionSpecific == true then
        local side = faction == 0 and "horde" or faction == 1 and "alliance" or type(faction) == "string" and faction:lower()
        local player = side and CurrentFaction()
        if not side or side ~= player then return nil, spellID, nil, scopeReason(side, player) end
    end
    -- Only a confirmed opposite-faction restriction makes a negative result
    -- unsafe to label as uncollected (same rule as Mists).
    if isFactionSpecific == true and type(faction) == "string" then
        local playerFaction = CurrentFaction()
        if playerFaction and faction:lower() ~= playerFaction then
            return nil, spellID, nil, scopeReason(faction:lower(), playerFaction)
        end
    elseif isFactionSpecific == true and type(faction) == "number" then
        local playerFaction = CurrentFaction()
        local mountFaction = faction == 0 and "horde" or (faction == 1 and "alliance" or nil)
        if playerFaction and mountFaction and mountFaction ~= playerFaction then
            return nil, spellID, nil, scopeReason(mountFaction, playerFaction)
        end
    end
    if collected == false then return false, spellID end
    return nil, spellID, nil, secretCollected and "FLAG_SECRET" or "FLAG_INVALID"
end

local function StatusAvailable()
    return NS.CLIENT_SUPPORTED and NS.CoreIntegration and NS.CoreIntegration:IsCollectionStatusAvailable()
end

-- The guide has a journal identity. Do not borrow another entry's state by spell.
function State:ReadGuideEntry(id, spells)
    local journal = Journal()
    if not journal then return nil, nil, "API_MISSING" end
    if not StatusAvailable() then return nil, nil, "UNAVAILABLE" end
    local state, spell, _, reason = ReadMountState(journal, id, nil, true)
    if not spell then return nil, nil, reason end
    for _, expected in ipairs(spells) do
        if spell == expected then return state, spell, reason end
    end
    return nil, nil, "SPELL_MISMATCH"
end

function State:GuideArt(id, expected)
    local journal = Journal()
    if not journal or not expected then return end
    local ok, _, spell, icon = pcall(journal.GetMountInfoByID, id)
    if not ok or Plain(spell) ~= expected then return end
    icon = Plain(icon)
    if type(icon) == "number" then
        if icon <= 0 or icon % 1 ~= 0 then icon = nil end
    elseif type(icon) ~= "string" or not icon:find("%S") or icon:find("[|:%c]") then
        icon = nil
    end
    local loaded, display = pcall(journal.GetMountInfoExtraByID, id)
    if loaded and type(Plain(display)) == "number" and display > 0 and display % 1 == 0 then return icon, display end
    return icon
end

function State:Invalidate()
    self.index = nil
    if NS.Guide then NS.Guide:Invalidate() end
end

function State:Initialize()
    if self.frame or type(CreateFrame) ~= "function" then return end
    self.frame = CreateFrame("Frame")
    -- Event existence on Forever is unverified; registration failures are
    -- tolerated. These events invalidate only an ephemeral ID index.
    for _, event in ipairs({ "NEW_MOUNT_ADDED", "PLAYER_ENTERING_WORLD" }) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
    self.frame:SetScript("OnEvent", function() self:Invalidate() end)
end

-- spellID -> { mountID, ... } from the current journal. A partially
-- populated journal is not cached, so the next tooltip retries.
local function Index(self, journal)
    if self.journal ~= journal or self.infoAPI ~= journal.GetMountInfoByID or self.idsAPI ~= journal.GetMountIDs then
        self.index = nil
        self.journal, self.infoAPI, self.idsAPI = journal, journal.GetMountInfoByID, journal.GetMountIDs
    end
    if self.index then return self.index end
    local index, complete = {}, true
    if type(journal.GetMountIDs) ~= "function" then return index end
    local ok, ids = pcall(journal.GetMountIDs)
    if not ok or type(ids) ~= "table" or IsSecret(ids) then return index end
    for _, candidateID in ipairs(ids) do
        local _, candidateSpell, secretSpell = ReadMountState(journal, Plain(candidateID))
        if type(candidateSpell) == "number" then
            local entries = index[candidateSpell] or {}
            index[candidateSpell] = entries
            entries[#entries + 1] = candidateID
        elseif not secretSpell then
            -- Not yet loaded: retry on the next tooltip. A secret spell ID is
            -- permanently unreadable and does not block caching.
            complete = false
        end
    end
    if complete and next(index) then self.index = index end
    return index
end

-- Whether the current journal knows this spell. Lets Common/Tooltip.lua pick
-- mount auras without a catalog record (NS.Target.statusWithoutCatalog).
function State:IsJournalSpell(spellID)
    if type(spellID) ~= "number" or IsSecret(spellID) or not StatusAvailable() then return false end
    local journal = Journal()
    if not journal then return false end
    self:Initialize()
    return Index(self, journal)[spellID] ~= nil
end

-- Resolves a mount hyperlink's journal ID to its spell ID for Common/Tooltip.
function State:GetJournalSpellID(mountJournalID)
    if type(mountJournalID) ~= "number" or IsSecret(mountJournalID) then return nil end
    local journal = Journal()
    if not journal then return nil end
    local ok, _, journalSpellID = pcall(journal.GetMountInfoByID, mountJournalID)
    journalSpellID = ok and Plain(journalSpellID) or nil
    if type(journalSpellID) == "number" then return journalSpellID end
    return nil
end

-- Journal mount IDs whose entry currently carries this plain spell ID.
local function JournalIDs(self, spellID)
    if type(spellID) ~= "number" or IsSecret(spellID) or not StatusAvailable() then return nil end
    local journal = Journal()
    if not journal then return nil end
    self:Initialize()
    return Index(self, journal)[spellID], journal
end

local function PlainText(value)
    if IsSecret(value) or type(value) ~= "string" then return nil end
    return value
end

-- Dynamic WoW mount name (GetMountInfoByID field 1) for the hovered-unit name
-- line (NS.Target.mountNameOnUnitHover). Kept verbatim; nil when unreadable.
function State:GetJournalMountName(spellID)
    local ids, journal = JournalIDs(self, spellID)
    for _, mountID in ipairs(ids or {}) do
        local ok, name, entrySpellID = pcall(journal.GetMountInfoByID, mountID)
        if ok and Plain(entrySpellID) == spellID then
            name = PlainText(name)
            if name and name:find("%S") then return name end
        end
    end
    return nil
end

-- Native source text (GetMountInfoExtraByID field 3: creatureDisplayInfoID,
-- description, source, ...) for NS.Target.nativeSourceLines. Only a plain,
-- non-secret string with visible content is returned; empty text (observed
-- for both owned sample mounts on build 70450) yields nil, never a guess.
-- "alliance" / "horde" / nil. Read by Common/Tooltip.lua when the target sets
-- NS.Target.compactSources, to hide opposite-faction vendors.
function State:GetPlayerFaction()
    return CurrentFaction()
end

function State:GetNativeSource(spellID)
    local ids, journal = JournalIDs(self, spellID)
    if not ids or type(journal.GetMountInfoExtraByID) ~= "function" then return nil end
    for _, mountID in ipairs(ids) do
        local ok, _, _, source = pcall(journal.GetMountInfoExtraByID, mountID)
        source = ok and PlainText(source) or nil
        if source and source:find("%S") then return source end
    end
    return nil
end

-- record is optional: Forever records are rare (empty catalog), so spellID is
-- the primary key and is always re-resolved against the current journal.
function State:Get(record, spellID)
    if not StatusAvailable() then return nil end
    if type(spellID) ~= "number" or IsSecret(spellID) then return nil end
    local journal = Journal()
    if not journal then return nil end
    self:Initialize()

    local foundUncollected = false
    local catalogJournalID = type(record) == "table" and type(record.ids) == "table" and record.ids.mountJournalID or nil
    if catalogJournalID then
        local state = ReadMountState(journal, catalogJournalID, spellID)
        if state == true then return true end
        foundUncollected = state == false
    end
    for _, candidateID in ipairs(Index(self, journal)[spellID] or {}) do
        local state = ReadMountState(journal, candidateID, spellID)
        if state == true then return true end
        if state == false then foundUncollected = true end
    end
    if foundUncollected then return false end
    return nil
end
