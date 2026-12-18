-- Interests (redo plan §3, §4.1, §5.3). The catalog comes from each
-- `action.opportunities` provider's GetInterestTypes (cached by
-- Opportunities per registration). Only the player's overrides persist:
--   db.interests[interestID] = { enabled?, params?, notify? }
-- Defaults come from the provider: defaultEnabled, params[].default.
-- notify is hub | chat | both; chat is on by default only for interest
-- types whose priority is 1 (redo plan §5.1, decision 9).
local Addon = _G.YiboTaskHub
local Interests = { listeners = {} }
Addon.Interests = Interests

local NOTIFY = { hub = true, chat = true, both = true }
Interests.NOTIFY_MODES = { "hub", "chat", "both" }

local function Core() return Addon.Core end
local function Copy(value) return Core().Defaults:Copy(value) end
local function Settings() return Addon.db.interests end

-- Validates one provider-declared interest type; returns a clean copy or nil.
function Interests:CleanType(providerID, raw)
    if type(raw) ~= "table" or type(raw.id) ~= "string" or raw.id == "" then return nil end
    local clean = { id = raw.id, providerID = providerID,
        title = type(raw.title) == "string" and raw.title or raw.id,
        description = type(raw.description) == "string" and raw.description or nil,
        defaultEnabled = raw.defaultEnabled == true,
        priority = (raw.priority == 1 or raw.priority == 2 or raw.priority == 3) and raw.priority or 2,
        params = {} }
    for _, param in ipairs(type(raw.params) == "table" and raw.params or {}) do
        if type(param) == "table" and type(param.id) == "string" and param.id ~= "" then
            clean.params[#clean.params + 1] = Copy(param)
        end
    end
    return clean
end

local function Catalog()
    return Addon.Opportunities and Addon.Opportunities:GetInterestCatalog() or {}
end

-- All known interest types with their effective settings, sorted by provider then id.
function Interests:List()
    local result = {}
    for interestID, interestType in pairs(Catalog()) do
        local row = Copy(interestType)
        row.enabled = self:IsEnabled(interestID)
        row.notify = self:GetNotify(interestID)
        row.values = self:GetParams(interestID)
        result[#result + 1] = row
    end
    table.sort(result, function(a, b)
        if a.providerID ~= b.providerID then return a.providerID < b.providerID end
        return a.id < b.id
    end)
    return result
end
function Interests:Get(interestID)
    local interestType = Catalog()[interestID]
    if not interestType then return nil end
    local row = Copy(interestType)
    row.enabled, row.notify, row.values = self:IsEnabled(interestID), self:GetNotify(interestID), self:GetParams(interestID)
    return row
end

function Interests:IsEnabled(interestID)
    local saved = Settings()[interestID]
    if saved and type(saved.enabled) == "boolean" then return saved.enabled end
    local interestType = Catalog()[interestID]
    return interestType ~= nil and interestType.defaultEnabled == true
end
function Interests:GetNotify(interestID)
    local saved = Settings()[interestID]
    if saved and NOTIFY[saved.notify] then return saved.notify end
    local interestType = Catalog()[interestID]
    return interestType and interestType.priority == 1 and "both" or "hub"
end
-- Effective params: declared defaults overlaid with saved values.
function Interests:GetParams(interestID)
    local values = {}
    local interestType = Catalog()[interestID]
    for _, param in ipairs(interestType and interestType.params or {}) do
        if param.default ~= nil then values[param.id] = Copy(param.default) end
    end
    local saved = Settings()[interestID]
    for key, value in pairs(saved and saved.params or {}) do values[key] = Copy(value) end
    return values
end

local function Entry(interestID)
    local settings = Settings()
    settings[interestID] = settings[interestID] or {}
    return settings[interestID]
end
local function Changed(interestID, reason)
    local interestType = Catalog()[interestID]
    for _, callback in pairs(Interests.listeners) do pcall(callback, interestID, reason) end
    -- Notify mode only changes presentation; it never recomputes a source.
    if reason ~= "notify" and Addon.Opportunities and Addon.Opportunities.InterestChanged then
        Addon.Opportunities:InterestChanged(interestID, interestType and interestType.providerID)
    end
end

function Interests:SetEnabled(interestID, enabled)
    if type(interestID) ~= "string" or type(enabled) ~= "boolean" then return nil, "invalid-interest" end
    Entry(interestID).enabled = enabled
    Changed(interestID, "enabled")
    return true
end
function Interests:SetNotify(interestID, mode)
    if type(interestID) ~= "string" or not NOTIFY[mode] then return nil, "invalid-notify" end
    Entry(interestID).notify = mode
    Changed(interestID, "notify")
    return true
end
function Interests:SetParam(interestID, paramID, value)
    if type(interestID) ~= "string" or type(paramID) ~= "string" then return nil, "invalid-param" end
    local ok = pcall(Copy, value)
    if not ok then return nil, "invalid-param" end
    local entry = Entry(interestID)
    entry.params = entry.params or {}
    entry.params[paramID] = Copy(value)
    Changed(interestID, "params")
    return true
end
-- Drops the player's overrides for one interest (provider defaults apply again).
function Interests:Reset(interestID)
    Settings()[interestID] = nil
    Changed(interestID, "reset")
    return true
end
-- Interests the player switched off; used by the ignore/restore list.
function Interests:ListDisabled()
    local result = {}
    for interestID, saved in pairs(Settings()) do
        if saved.enabled == false then
            local interestType = Catalog()[interestID]
            result[#result + 1] = { interestID = interestID, title = interestType and interestType.title or interestID,
                providerID = interestType and interestType.providerID or nil }
        end
    end
    table.sort(result, function(a, b) return a.interestID < b.interestID end)
    return result
end

-- Enabled interests of one provider, as passed to Evaluate.
function Interests:ForProvider(providerID, only)
    local result = {}
    for interestID, interestType in pairs(Catalog()) do
        if interestType.providerID == providerID and self:IsEnabled(interestID) and (not only or only[interestID]) then
            result[#result + 1] = { id = interestID, params = self:GetParams(interestID) }
        end
    end
    table.sort(result, function(a, b) return a.id < b.id end)
    return result
end

function Interests:Subscribe(callback)
    if type(callback) ~= "function" then return nil end
    self.seq = (self.seq or 0) + 1
    local token = "interests:" .. self.seq
    self.listeners[token] = callback
    return token
end
function Interests:Unsubscribe(token) self.listeners[token] = nil end
