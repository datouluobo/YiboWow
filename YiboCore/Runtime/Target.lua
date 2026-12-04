local Core = _G.YiboCore

-- `target-features:1`: read-only view of the game features the running client
-- target declares in <Target>/Target.lua. A feature is either present (true),
-- absent (false) or not yet verified ("unverified"). Only true counts as
-- available, so unverified features stay hidden until confirmed. The single
-- source of truth for the values is YiboCore/Docs/各客户端版本功能清单.md.
local Target = Core.Target or {}
Core.Target = Target

local STATES = { [true] = "present", [false] = "absent", unverified = "unverified" }

local function Definition()
    return Core._private and Core._private.target or nil
end

function Target:GetID()
    local target = Definition()
    return target and target.id or nil
end

-- "present", "absent", "unverified" or "unknown" (feature not declared).
function Target:GetFeatureState(feature)
    local target = Definition()
    local features = target and target.features
    if type(feature) ~= "string" or type(features) ~= "table" then return "unknown" end
    return STATES[features[feature]] or "unknown"
end

function Target:Has(feature)
    return self:GetFeatureState(feature) == "present"
end

-- Every listed feature must be present. Accepts a string or a list.
function Target:HasAll(features)
    if features == nil then return true end
    if type(features) == "string" then return self:Has(features) end
    if type(features) ~= "table" then return false end
    for _, feature in ipairs(features) do
        if not self:Has(feature) then return false end
    end
    return true
end

-- Copy of the whole declaration: { [feature] = true | false | "unverified" }.
function Target:GetFeatures()
    local target = Definition()
    local result = {}
    for key, value in pairs(target and target.features or {}) do result[key] = value end
    return result
end

-- Native profession slot counts ({ primary, secondary }) or nil when unknown.
function Target:GetProfessionSlots()
    local target = Definition()
    local slots = target and target.professionSlots
    if type(slots) ~= "table" then return nil end
    return { primary = slots.primary, secondary = slots.secondary }
end

Core.Capabilities:Register("target-features", 1)
