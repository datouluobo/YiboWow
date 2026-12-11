local name, Addon = ...

-- Shared namespace: constants, printing, owner-scoped text and the internal
-- message bus that page modules subscribe to. Loaded right after the target's
-- Target.lua, so Addon.Target is the only target-specific object read here.
Addon.NAME = name or "YiboTransmog"
Addon.VERSION = "0.2.0"
Addon.REQUIRED_CORE_API = 15
Addon.SLASH = "/ytm"

local PREFIX = "|cff20e070[Yibo] YiboTransmog:|r "

-- Common never touches WoW globals: output goes through the target.
function Addon:Print(message)
    self.Target:Output(PREFIX .. tostring(message))
end

-- Text lookup through Core's language service (owner YiboTransmog). Before Core
-- is usable only fixed English diagnostics are printed by Bootstrap.
function Addon:HasText()
    local core = _G.YiboCore
    return type(core) == "table" and type(core.Locale) == "table" and type(core.Locale.Get) == "function"
end

function Addon:T(key, ...)
    if not self:HasText() then return key end
    return _G.YiboCore.Locale:Get(self.NAME, key, ...)
end

-- Unix-like server stamp from the target adapter; nil when unreadable.
function Addon:Now()
    return self.Collection and self.Collection:Now() or nil
end

-- Internal message bus. Messages describe facts (data became ready / changed);
-- listeners must not depend on call order. Registration is idempotent per
-- (message, owner); errors in one listener do not stop the others.
local Messages = { listeners = {} }
Addon.Messages = Messages

Addon.MESSAGE = {
    INDEX_PROGRESS = "INDEX_PROGRESS",       -- { done, total, mode }
    INDEX_READY = "INDEX_READY",             -- { revision, appearances, ms, mode, reason }
    COLLECTION_CHANGED = "COLLECTION_CHANGED", -- { revision, kind, sourceID, visualID, categoryID, newAppearance }
    JOURNAL_CHANGED = "JOURNAL_CHANGED",     -- { count }
    USAGE_UPDATED = "USAGE_UPDATED",         -- { characterID }
    ITEM_DATA_LOADED = "ITEM_DATA_LOADED",   -- { itemIDs = { [itemID] = true } }
    DATA_CHANGED = "DATA_CHANGED",           -- { revision, cause, causes } coalesced once per frame
}

function Messages:Register(message, owner, callback)
    if type(message) ~= "string" or owner == nil or type(callback) ~= "function" then return false end
    self.listeners[message] = self.listeners[message] or {}
    self.listeners[message][owner] = callback
    return true
end

function Messages:Unregister(message, owner)
    if self.listeners[message] then self.listeners[message][owner] = nil end
end

function Messages:UnregisterAll(owner)
    for _, list in pairs(self.listeners) do list[owner] = nil end
end

function Messages:Fire(message, payload)
    local list = self.listeners[message]
    if not list then return end
    local snapshot = {}
    for owner, callback in pairs(list) do snapshot[#snapshot + 1] = { owner, callback } end
    for _, entry in ipairs(snapshot) do
        local ok, err = pcall(entry[2], entry[1], payload)
        if not ok and not self.reported then
            self.reported = true
            Addon:Print(tostring(err))
        end
    end
end

-- Data changed. The revision moves immediately (read caches invalidate at
-- once); the current character's usage row and the DATA_CHANGED message are
-- coalesced to one per frame, with every cause of that frame in `causes`.
Addon.revision = 0
function Addon:NotifyChanged(cause, refreshUsage)
    self.revision = self.revision + 1
    local pending = self.pendingChange
    if not pending then
        pending = { causes = {}, usage = false }
        self.pendingChange = pending
        local scheduled = self.Collection and self.Collection:After(0, function() Addon:FlushChanged() end)
        if not scheduled then pending.sync = true end
    end
    pending.causes[#pending.causes + 1] = cause
    pending.usage = pending.usage or refreshUsage == true
    if pending.sync then self:FlushChanged() end
end

function Addon:FlushChanged()
    local pending = self.pendingChange
    if not pending then return end
    self.pendingChange = nil
    if pending.usage and self.CharacterUsage then self.CharacterUsage:RefreshCurrent() end
    Messages:Fire(self.MESSAGE.DATA_CHANGED, { revision = self.revision, cause = pending.causes[#pending.causes],
        causes = pending.causes })
    local core = self.Core
    if self.PAGE_ID and core and core.AccountView and core.AccountView.NotifyPageChanged then
        core.AccountView:NotifyPageChanged(self.PAGE_ID)
    end
end

function Addon:GetRevision() return self.revision end

-- Session set with a hard size bound: two generations of at most `cap` keys
-- each. When the current generation fills up it becomes the previous one and
-- the old previous generation is dropped, so memory never exceeds 2 × cap
-- keys and the most recently added keys always survive. Used for session-only
-- bookkeeping (pending / failed item loads, visuals journaled this session).
local BoundedSet = {}
BoundedSet.__index = BoundedSet

function Addon:NewBoundedSet(cap)
    return setmetatable({ cap = cap, current = {}, previous = {}, size = 0 }, BoundedSet)
end

function BoundedSet:Get(key)
    local value = self.current[key]
    if value == nil then value = self.previous[key] end
    return value
end

-- value nil removes the key.
function BoundedSet:Set(key, value)
    if key == nil then return end
    if value == nil then
        if self.current[key] ~= nil then self.current[key], self.size = nil, self.size - 1 end
        self.previous[key] = nil
        return
    end
    if self.current[key] == nil then
        self.previous[key] = nil
        if self.size >= self.cap then
            self.previous, self.current, self.size = self.current, {}, 0
        end
        self.size = self.size + 1
    end
    self.current[key] = value
end

-- Calls callback(key, value) for every live key (removal inside is safe).
function BoundedSet:ForEach(callback)
    local keys = {}
    for key in pairs(self.previous) do keys[#keys + 1] = key end
    for key in pairs(self.current) do keys[#keys + 1] = key end
    for _, key in ipairs(keys) do
        local value = self:Get(key)
        if value ~= nil then callback(key, value) end
    end
end

function BoundedSet:Count()
    local count = self.size
    for _ in pairs(self.previous) do count = count + 1 end
    return count
end

function BoundedSet:Clear()
    self.current, self.previous, self.size = {}, {}, 0
end
