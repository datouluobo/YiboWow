local Core = _G.YiboCore

-- `addon-availability:1`: one rule for every Core UI element that exists only
-- for a particular business addon (settings rows, item buttons, help cards,
-- cleanup labels, nav entries, tooltips). Core never branches on an addon's
-- technical name to *enable* behaviour; it asks:
--
--   Core.Addons:IsSupported(name)          the addon is part of this target's
--                                         catalog (<Target>/Metadata.lua).
--   Core.Addons:IsAvailable(name)          supported AND connected (registered
--                                         with Core in this session).
--   Core.Addons:IsFeatureAvailable(id)     the business contract that provides
--                                         a Core-hosted feature is resolvable
--                                         at a compatible version.
--
-- Feature gates are contract based: an installed-but-disabled, outdated or
-- not-yet-loaded provider counts as unavailable. Late registration and
-- unregistration fire ADDON_AVAILABILITY_CHANGED so the UI can react.
local Addons = Core.Addons or {}
Core.Addons = Addons
Addons._features = Addons._features or {}
Addons._listening = Addons._listening or false

local function Supported(name)
    local target = Core._private and Core._private.target
    local policies = target and target.addons
    return type(name) == "string" and type(policies) == "table" and policies[name] ~= nil
end

function Addons:IsSupported(name)
    return Supported(name)
end

function Addons:IsConnected(name)
    return type(name) == "string" and Core.Registry ~= nil and Core.Registry:Get(name) ~= nil
end

function Addons:IsAvailable(name)
    return Supported(name) and self:IsConnected(name)
end

-- Installed on disk (enabled or not), per the native addon list.
function Addons:IsInstalled(name)
    if type(name) ~= "string" or not Core.AddonStatus then return false end
    local ok, status = pcall(Core.AddonStatus.Get, Core.AddonStatus, name)
    return ok and type(status) == "table" and status.installed == true or false
end

-- Could have saved character data: registered as a data owner before, is
-- connected now, or is installed. Used to avoid naming never-installed
-- addons in cleanup text while still listing a disabled one with data.
function Addons:MayHoldData(name)
    if self:IsConnected(name) then return true end
    local db = Core.Database and Core.Database:GetDB()
    local owners = db and db.characterDataOwners
    if type(owners) == "table" and owners[name] == true then return true end
    return self:IsInstalled(name)
end

-- Core-hosted features that a business contract provides. Declared here so
-- the gate is data, not a per-addon branch. `contract` is the contract name;
-- `version` the minimum compatible version accepted by Contracts:Resolve.
function Addons:DeclareFeature(id, definition)
    if type(id) ~= "string" or id == "" or type(definition) ~= "table" or type(definition.contract) ~= "string" then
        return nil, "invalid-feature"
    end
    self._features[id] = { contract = definition.contract, version = definition.version or { major = 1 } }
    return true
end

function Addons:GetFeature(id)
    local feature = self._features[id]
    if not feature then return nil end
    return { contract = feature.contract, version = { major = feature.version.major, minMinor = feature.version.minMinor } }
end

function Addons:ResolveFeature(id)
    local feature = self._features[id]
    if not feature or not Core.Contracts then return nil, "unavailable" end
    return Core.Contracts:Resolve(feature.contract, feature.version)
end

function Addons:IsFeatureAvailable(id)
    return self:ResolveFeature(id) ~= nil
end

local function Notify(descriptor)
    for id, feature in pairs(Addons._features) do
        if descriptor and descriptor.name == feature.contract then
            Core.Events:FireIsolated("ADDON_AVAILABILITY_CHANGED", { feature = id, available = Addons:IsFeatureAvailable(id) })
        end
    end
end

if not Addons._listening and Core.Events then
    Addons._listening = true
    for _, event in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED" }) do
        Core.Events:Register(event, Addons, function(_, descriptor) Notify(descriptor) end)
    end
end

-- "Add to Action Center" (item `+` button, gesture, settings block) is hosted
-- by Core but only meaningful while an `action.demands` v1 service exists.
Addons:DeclareFeature("action-center", { contract = "action.demands", version = { major = 1 } })

Core.Capabilities:Register("addon-availability", 1)
