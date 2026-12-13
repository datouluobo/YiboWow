local _, NS = ...

-- Forever aura reader. Prefers C_UnitAuras (aura data tables), falls back to
-- UnitBuff tuples when present. Secret values are skipped, and no call here
-- may raise a Lua error: aura shape on Forever is unverified.
NS.AuraTooltip = {}

local function IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

local function PlainNumber(value)
    if IsSecret(value) or type(value) ~= "number" then return nil end
    return value
end

local function FromAuraData(data)
    if data == nil then return nil, false end
    if IsSecret(data) or type(data) ~= "table" then return nil, true end
    local ok, spellID = pcall(function() return data.spellId end)
    return ok and PlainNumber(spellID) or nil, true
end

local function FromUnitBuff(unit, index, filter)
    if type(UnitBuff) ~= "function" then return nil, false end
    local values = { pcall(UnitBuff, unit, index, filter) }
    if not values[1] then return nil, false end
    -- values[2] is the first tuple field (name).
    if values[2] == nil then return nil, false end
    -- Modern tuples carry spellId in field 10; older rank-bearing ones in 11.
    return PlainNumber(values[11]) or PlainNumber(values[12]), true
end

local function HelpfulFilter(filter)
    if filter == nil then return "HELPFUL" end
    if IsSecret(filter) or type(filter) ~= "string" then return nil end
    if filter:upper():find("HARMFUL", 1, true) then return nil end
    return filter
end

-- Returns spellID (or nil when unreadable) and whether an aura exists there.
function NS.AuraTooltip:ReadBuff(unit, index, filter)
    if type(unit) ~= "string" or IsSecret(unit) then return nil, false end
    filter = HelpfulFilter(filter)
    if not filter then return nil, false end
    local auras = C_UnitAuras
    if type(auras) == "table" and type(auras.GetAuraDataByIndex) == "function" then
        local ok, data = pcall(auras.GetAuraDataByIndex, unit, index, filter)
        if not ok then return nil, false end
        return FromAuraData(data)
    end
    return FromUnitBuff(unit, index, filter)
end

local function ReadByInstance(unit, auraInstanceID)
    local auras = C_UnitAuras
    if type(auras) ~= "table" or type(auras.GetAuraDataByAuraInstanceID) ~= "function" then return nil end
    if IsSecret(unit) or IsSecret(auraInstanceID) then return nil end
    local ok, data = pcall(auras.GetAuraDataByAuraInstanceID, unit, auraInstanceID)
    if not ok or data == nil or IsSecret(data) or type(data) ~= "table" then return nil end
    local okHelpful, helpful = pcall(function() return data.isHelpful end)
    -- Only an explicit helpful aura qualifies; unknown or harmful is skipped.
    if not okHelpful or IsSecret(helpful) or helpful ~= true then return nil end
    return (FromAuraData(data))
end

function NS.AuraTooltip:Initialize(tooltip, apply)
    if type(hooksecurefunc) ~= "function" then return end
    local function Hook(method, read)
        if type(tooltip[method]) ~= "function" then return end
        hooksecurefunc(tooltip, method, function(owner, unit, ...)
            local spellID = read(unit, ...)
            -- An unresolved aura must not reuse a spell from a previous tip.
            if spellID then apply(owner, unit, spellID, method) end
        end)
    end
    Hook("SetUnitAura", function(unit, index, filter)
        return (NS.AuraTooltip:ReadBuff(unit, index, filter))
    end)
    Hook("SetUnitBuff", function(unit, index, filter)
        return (NS.AuraTooltip:ReadBuff(unit, index, filter))
    end)
    Hook("SetUnitBuffByAuraInstanceID", ReadByInstance)
    Hook("SetUnitAuraByAuraInstanceID", ReadByInstance)
end
