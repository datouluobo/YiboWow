local _, Addon = ...

-- Per-character usable counts. Native isCollected on the category list counts
-- only appearances the CURRENT character can use (T6), so each character's
-- row can only come from a scan while that character is logged in. Rows are
-- keyed by Core character ID and cached in the store as derived data with
-- observedAt / build; other characters' rows are "stale" snapshots, and a
-- character never scanned has no row ("unknown", not zero).
local CharacterUsage = {}
Addon.CharacterUsage = CharacterUsage

local REASONS = { "armor", "weapon", "level", "other" }
CharacterUsage.REASONS = REASONS

-- Builds the current character's row from the ready index.
function CharacterUsage:Compute(character)
    local Index, Catalog, Rules = Addon.Index, Addon.Catalog, Addon.Rules
    if not Index:IsReady() then return nil, "not-ready" end
    local row = { usable = 0, owned = 0, categories = {} }
    local unknownFlags = 0
    Index:ForEachVisual(function(_, visual)
        if visual.s ~= "owned" or visual.h then return end
        local cell = row.categories[visual.c]
        if not cell then
            cell = { usable = 0, owned = 0, unusable = {} }
            row.categories[visual.c] = cell
        end
        cell.owned, row.owned = cell.owned + 1, row.owned + 1
        local usable = visual.cc
        if Addon.Target.characterUsableFlag then usable = visual.cu end
        if usable == true then
            cell.usable, row.usable = cell.usable + 1, row.usable + 1
        elseif usable == false then
            local reason = Rules:UnusableReason(Catalog:GetKind(visual.c), visual.a, character)
            cell.unusable[reason] = (cell.unusable[reason] or 0) + 1
        else
            unknownFlags = unknownFlags + 1
        end
    end)
    if unknownFlags > 0 then row.partial = true end
    return row
end

-- Scans the logged-in character and saves the row. Returns true or false, reason.
function CharacterUsage:RefreshCurrent()
    local core, usage = Addon.Core, Addon.Store:GetUsage()
    if not core or not usage then return false, "not-ready" end
    local characterID = core.Characters:GetCurrentID()
    if type(characterID) ~= "string" or characterID == "" then return false, "no-character" end
    local character = core.Characters:GetCurrent() or {}
    local row, reason = self:Compute(character)
    if not row then return false, reason end
    local now = Addon:Now()
    if not now then return false, "time" end
    row.observedAt = now
    row.class = type(character.class) == "string" and character.class or nil
    row.level = type(character.level) == "number" and character.level or nil
    row.build = Addon.Index.build
    if Addon.Target.requireAccountUsage then row.accountWide = true end
    if not Addon.Store:ValidUsageRow(row) then return false, "invalid" end
    usage[characterID] = row
    self.freshID = characterID
    Addon.Messages:Fire(Addon.MESSAGE.USAGE_UPDATED, { characterID = characterID })
    return true
end

function CharacterUsage:HasAccountTotal(row)
    return row ~= nil and (not Addon.Target.requireAccountUsage or row.accountWide == true)
end

local function Expand(characterID, row, freshID)
    local copy = Addon.Store:Copy(row)
    copy.characterID = characterID
    copy.freshness = characterID == freshID and "current" or "stale"
    return copy
end

-- Row copy for one character: { characterID, freshness = "current"|"stale",
-- observedAt, class, level, build, usable, owned,
-- categories = { [categoryID] = { usable, owned, unusable = { armor, weapon,
-- level, other } } } } or nil, "unknown" when the character was never scanned.
function CharacterUsage:Get(characterID)
    local usage = Addon.Store:GetUsage()
    local row = usage and usage[characterID]
    if not row then return nil, "unknown" end
    return Expand(characterID, row, self.freshID)
end

-- All rows, sorted by usable count descending then character ID.
function CharacterUsage:GetAll()
    local usage = Addon.Store:GetUsage()
    local list = {}
    for characterID, row in pairs(usage or {}) do list[#list + 1] = Expand(characterID, row, self.freshID) end
    table.sort(list, function(a, b)
        if a.usable ~= b.usable then return a.usable > b.usable end
        return a.characterID < b.characterID
    end)
    return list
end

-- One observed snapshot per class. Level still affects native usability,
-- so use the highest-level sample and prefer more recent scans at that level.
local function PreferSample(row, id, existing, existingID, freshID)
    if not existing then return true end
    local level, existingLevel = row.level or 0, existing.level or 0
    if level ~= existingLevel then return level > existingLevel end
    if row.observedAt ~= existing.observedAt then return row.observedAt > existing.observedAt end
    if id == freshID then return true end
    return existingID ~= freshID and id < existingID
end

function CharacterUsage:GetByClass()
    local best, ids = {}, {}
    for id, row in pairs(Addon.Store:GetUsage() or {}) do
        local class = row.class
        if class and class ~= "" and PreferSample(row, id, best[class], ids[class], self.freshID) then
            best[class], ids[class] = row, id
        end
    end
    for class, row in pairs(best) do best[class] = Expand(ids[class], row, self.freshID) end
    return best
end

function CharacterUsage:Has(characterID)
    local usage = Addon.Store:GetUsage()
    return usage ~= nil and usage[characterID] ~= nil
end

function CharacterUsage:Delete(characterID)
    local usage = Addon.Store:GetUsage()
    if not usage then return false end
    usage[characterID] = nil
    if self.freshID == characterID then self.freshID = nil end
    return true
end

-- Core may promote a fallback ID to the GUID.
function CharacterUsage:Rename(oldID, newID)
    local usage = Addon.Store:GetUsage()
    if not usage or not usage[oldID] or usage[newID] then return false end
    usage[newID], usage[oldID] = usage[oldID], nil
    if self.freshID == oldID then self.freshID = newID end
    return true
end
