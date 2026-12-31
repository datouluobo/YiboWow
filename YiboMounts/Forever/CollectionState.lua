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
    faction = type(faction) == "string" and faction:lower() or nil
    if faction == "alliance" or faction == "horde" then return faction end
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
local function ReadMountState(journal, mountJournalID)
    if type(mountJournalID) ~= "number" or IsSecret(mountJournalID) then return nil, nil, nil, "INVALID_ID" end
    local ok, _, spellID, _, _, _, _, _, isFactionSpecific, faction, _, isCollected =
        pcall(journal.GetMountInfoByID, mountJournalID)
    if not ok then return nil, nil, nil, "API_ERROR" end
    local secretSpell = IsSecret(spellID)
    local restricted = IsSecret(isFactionSpecific) or IsSecret(faction)
    spellID, isFactionSpecific, faction = Plain(spellID), Plain(isFactionSpecific), Plain(faction)
    local secretCollected = IsSecret(isCollected)
    local collected
    if not secretCollected then collected = isCollected end
    if type(spellID) ~= "number" then return nil, nil, secretSpell, secretSpell and "SPELL_SECRET" or "SPELL_MISSING" end
    if collected == true then return true, spellID end
    if restricted then return nil, spellID, nil, "SCOPE_SECRET" end
    if secretCollected then return nil, spellID, nil, "FLAG_SECRET" end
    if collected ~= false then return nil, spellID, nil, "FLAG_INVALID" end
    if isFactionSpecific == true then
        local side = faction == 0 and "horde" or faction == 1 and "alliance" or type(faction) == "string" and faction:lower()
        local player = side and CurrentFaction()
        if not player or side ~= player then return nil, spellID, nil, scopeReason(side, player) end
    elseif isFactionSpecific ~= false then
        return nil, spellID, nil, "SCOPE_UNKNOWN"
    end
    return false, spellID
end

local function StatusAvailable()
    return NS.CLIENT_SUPPORTED and NS.CoreIntegration and NS.CoreIntegration:IsCollectionStatusAvailable()
end

-- The guide has a journal identity. Do not borrow another entry's state by spell.
function State:ReadNative(id, spells)
    local journal = Journal()
    if not journal then return nil, nil, "API_MISSING" end
    if not StatusAvailable() then return nil, nil, "UNAVAILABLE" end
    local state, spell, _, reason = ReadMountState(journal, id)
    if not spell then return nil, nil, reason end
    for _, expected in ipairs(spells) do
        if spell == expected then return state, spell, reason end
    end
    return nil, nil, "SPELL_MISMATCH"
end

-- Each faction owns only its observations, never another faction's projection.
local sides = { "alliance", "horde" }
local function now()
    return type(time) == "function" and time() or nil
end

local function store(create)
    if not StatusAvailable() or not NS.Target then return end
    local db = _G[NS.Target.savedVariable]
    if type(db) ~= "table" then return end
    local data = db.collection
    if create and data == nil then
        data = { version = 1, target = NS.Target.id, alliance = {}, horde = {} }
        db.collection = data
    end
    if type(data) == "table" and data.version == 1 and data.target == NS.Target.id
        and type(data.alliance) == "table" and type(data.horde) == "table" then return data end
end

local function valid(entry, spell, clock)
    return type(entry) == "table" and entry.spell == spell and type(entry.owned) == "boolean"
        and type(entry.at) == "number" and entry.at > 0 and entry.at <= clock
end

function State:Resolve(id, spells, value, spell, reason)
    local clock, data = now(), store(false)
    if value == true or not data or not clock or reason == "SPELL_MISMATCH" or reason == "CONFLICT" then
        return value, spell, reason
    end
    -- Never infer a negative from an unavailable or restricted journal.
    local identity = spell or (#spells == 1 and spells[1])
    if not identity then return value, spell, reason end
    local player = CurrentFaction()
    local negative, source
    for _, side in ipairs(sides) do
        local entry = data[side][id]
        if valid(entry, identity, clock) then
            if entry.owned then return true, spell, nil, side, entry.at end
            if reason == "OPPOSITE" and player and player ~= side then negative, source = entry, side end
        end
    end
    if negative then return false, spell, nil, source, negative.at end
    return value, spell, reason
end

function State:ReadGuideEntry(id, spells)
    return self:Resolve(id, spells, self:ReadNative(id, spells))
end

function State:Coverage(snapshot, side)
    local data, clock = store(false), now()
    local count, latest = 0, nil
    if data and clock then
        for _, row in ipairs(snapshot.rows) do
            local spells = row.record.ids.spellIDs
            local spell = row.spell or (#spells == 1 and spells[1])
            if spell and row.nativeReason ~= "SPELL_MISMATCH" and row.nativeReason ~= "CONFLICT"
                and valid(data[side][row.id], spell, clock) then
                count = count + 1
                latest = math.max(latest or 0, data[side][row.id].at)
            end
        end
    end
    return count, latest
end

function State:Capture()
    local side, clock = CurrentFaction(), now()
    local journal = Journal()
    if not side or not clock or not NS.CatalogStats or not journal or not StatusAvailable() then return false end
    if type(journal.GetMountIDs) == "function" then
        local ok, ids = pcall(journal.GetMountIDs)
        if not ok or IsSecret(ids) or type(ids) ~= "table" or not next(ids) then return false end
    end
    local raw = NS.CatalogStats:Build(NS.CatalogStats:Records(), true)
    local complete, seen = true, false
    for _, row in ipairs(raw.rows) do
        if row.state ~= "unknown" then
            local data = store(true)
            if not data then return true end -- incompatible schema: retrying cannot help
            local entries, owned = data[side], row.state == "collected"
            local old = entries[row.id]
            if owned or not valid(old, row.spell, clock) or not old.owned then
                entries[row.id] = { spell = row.spell, owned = owned, at = clock }
            end
            seen = true
        elseif row.unknownReason ~= "OPPOSITE" then
            complete = false
        end
    end
    return seen and complete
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
    for _, event in ipairs({ "NEW_MOUNT_ADDED", "PLAYER_ENTERING_WORLD", "MOUNT_JOURNAL_SEARCH_UPDATED",
        "MOUNT_JOURNAL_USABILITY_CHANGED", "COMPANION_UPDATE" }) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
    local delays = { 0.4, 1, 3, 8 }
    local function scan(attempt)
        local ready = self:Capture()
        self:Invalidate()
        if not ready and delays[attempt + 1] and C_Timer and C_Timer.After then
            C_Timer.After(delays[attempt + 1], function() scan(attempt + 1) end)
        else
            self.pending = nil
        end
    end
    self.frame:SetScript("OnEvent", function(_, event, kind)
        if event == "COMPANION_UPDATE" and kind and kind ~= "MOUNT" then return end
        self.index = nil
        if self.pending then return end
        self.pending = true
        if C_Timer and C_Timer.After then C_Timer.After(delays[1], function() scan(1) end)
        else scan(1) end
    end)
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
-- NS.Target.compactSources, to order faction vendors.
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

-- Catalog identities are authoritative; never borrow a different ID by spell.
function State:Get(record, spellID)
    if not StatusAvailable() or type(spellID) ~= "number" or IsSecret(spellID) then return nil end
    local id = record and record.ids and record.ids.mountJournalID
    if id then return self:ReadGuideEntry(id, { spellID }) end
    local ids = JournalIDs(self, spellID)
    if ids and #ids == 1 then return self:ReadGuideEntry(ids[1], { spellID }) end
end
