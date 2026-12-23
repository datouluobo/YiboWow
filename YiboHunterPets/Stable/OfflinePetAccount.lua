local _, ns = ...
if not ns.YBP_TARGET_OK then return end

-- Account-wide pet table (DEV-018). Pure projection of the rows produced by
-- OfflinePetPage.Project; never touches SavedVariables and never infers that
-- a pet is missing. Shared by the "all hunters" page view and the Tooltip.
local Account = {}
ns.OfflinePetAccount = Account

local function ValidID(value)
    return type(value) == "number" and value > 0 and value < math.huge and value % 1 == 0
end
Account.ValidID = ValidID

-- One entry per pet. `position` is the 1-based order inside its group sorted
-- by slotID ("Stable 3" = third stabled pet), `slotID` keeps the raw slot.
function Account.Build(rows)
    local entries = {}
    for _, row in ipairs(rows or {}) do
        for _, groupName in ipairs({ "active", "stable" }) do
            local group = row[groupName]
            if type(group) == "table" and type(group.items) == "table" then
                local items = {}
                for _, pet in ipairs(group.items) do
                    if type(pet) == "table" and type(pet.slotID) == "number" then items[#items + 1] = pet end
                end
                table.sort(items, function(a, b) return a.slotID < b.slotID end)
                for index, pet in ipairs(items) do
                    entries[#entries + 1] = {
                        key = tostring(row.id) .. ":" .. groupName .. ":" .. tostring(pet.slotID),
                        characterID = row.id, characterName = row.name, class = row.class,
                        group = groupName, position = index, slotID = pet.slotID, pet = pet,
                        capturedAt = group.capturedAt, complete = group.completeness == "complete",
                    }
                end
            end
        end
    end
    -- Same display ID anywhere in the account; 0 when the ID is unknown.
    local counts = {}
    for _, entry in ipairs(entries) do
        local id = entry.pet.displayID
        if ValidID(id) then counts[id] = (counts[id] or 0) + 1 end
    end
    for _, entry in ipairs(entries) do
        local id = entry.pet.displayID
        entry.sameAppearance = ValidID(id) and counts[id] or 0
    end
    return entries
end

function Account.IsDuplicate(entry)
    return type(entry) == "table" and (entry.sameAppearance or 0) > 1
end

function Account.PetName(pet, text)
    return type(pet.name) == "string" and pet.name ~= "" and pet.name or text("OFFLINE_UNNAMED")
end

function Account.PetFamily(pet, text)
    return type(pet.family) == "string" and pet.family ~= "" and pet.family or text("OFFLINE_PET_FAMILY_UNKNOWN")
end

function Account.Position(entry, text)
    if entry.group == "active" then return text("OFFLINE_POSITION_ACTIVE") end
    return text("OFFLINE_POSITION_STABLE", tostring(entry.position))
end

-- Same rules as the single-hunter view (family exact, case-insensitive plain
-- substring), plus the hunter's display name in the account view.
function Account.Filter(entries, query, family, text)
    local out, needle = {}, string.lower(query or "")
    for _, entry in ipairs(entries or {}) do
        local petFamily = Account.PetFamily(entry.pet, text)
        local haystack = string.lower(Account.PetName(entry.pet, text) .. " " .. petFamily .. " "
            .. tostring(entry.characterName or ""))
        if (family == nil or family == "" or petFamily == family)
            and (needle == "" or string.find(haystack, needle, 1, true)) then
            out[#out + 1] = entry
        end
    end
    return out
end

function Account.Families(entries, text)
    local list, seen = {}, {}
    for _, entry in ipairs(entries or {}) do
        local family = Account.PetFamily(entry.pet, text)
        if not seen[family] then seen[family] = true; list[#list + 1] = family end
    end
    table.sort(list)
    return list, seen
end
