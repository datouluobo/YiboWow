-- Ignore and snooze layers (redo plan §5.2, §8.3). Account level: one
-- SavedVariables table per target, not per character.
--   ignore        key "kind:baseKey" (opportunity.baseKey, else its id), so
--                 the same object reappearing at another rank or quantity
--                 stays hidden.
--   snooze        session (memory) | 1h | tomorrow (next daily reset).
--   zone skip     current session only (memory), hides the "here" group.
--   zone block    permanent list of uiMapIDs, hides the "here" group.
--   interest off  Interests:SetEnabled(id, false).
-- Everything is listed and restorable. Ignored keys not seen for 7 days and
-- expired snoozes are cleaned up.
local Addon = _G.YiboTaskHub
local Snooze = { session = {}, zoneSkips = {}, listeners = {} }
Addon.Snooze = Snooze

Snooze.CLEANUP_AGE = 7 * 86400
Snooze.SEEN_WRITE_INTERVAL = 3600
local DURATIONS = { ["1h"] = 3600 }

local function Root() return Addon.db.snooze end

function Snooze:Key(opportunity)
    if type(opportunity) ~= "table" then return nil end
    local base = type(opportunity.baseKey) == "string" and opportunity.baseKey ~= "" and opportunity.baseKey or opportunity.id
    if type(base) ~= "string" or base == "" then return nil end
    return tostring(opportunity.kind or "info") .. ":" .. base
end

local function Changed(reason)
    for _, callback in pairs(Snooze.listeners) do pcall(callback, reason) end
    if Addon.Opportunities and Addon.Opportunities.FiltersChanged then Addon.Opportunities:FiltersChanged() end
end
function Snooze:Subscribe(callback)
    if type(callback) ~= "function" then return nil end
    self.seq = (self.seq or 0) + 1
    local token = "snooze:" .. self.seq
    self.listeners[token] = callback
    return token
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
function Snooze:Ignore(opportunity)
    local key = self:Key(opportunity)
    if not key then return nil, "invalid-opportunity" end
    local now = Addon:Now()
    Root().ignored[key] = { at = now, seenAt = now, title = type(opportunity.title) == "string" and opportunity.title or nil,
        interestID = opportunity.interestID, providerID = opportunity.providerID }
    Changed("ignore")
    return key
end

-- duration: "session" | "1h" | "tomorrow"
function Snooze:Snooze(opportunity, duration)
    local key = self:Key(opportunity)
    if not key then return nil, "invalid-opportunity" end
    local title = type(opportunity.title) == "string" and opportunity.title or nil
    if duration == "session" then
        self.session[key] = { title = title, at = Addon:Now() }
    elseif duration == "1h" or duration == "tomorrow" then
        local untilAt = duration == "tomorrow" and (Addon.Context and Addon.Context:NextDailyReset())
            or Addon:Now() + DURATIONS[duration]
        Root().snoozed[key] = { untilAt = untilAt, at = Addon:Now(), title = title }
    else
        return nil, "invalid-duration"
    end
    Changed("snooze")
    return key
end

function Snooze:SkipZone(uiMapID)
    if type(uiMapID) ~= "number" then return nil, "invalid-zone" end
    self.zoneSkips[uiMapID] = true
    Changed("zone-skip")
    return true
end
function Snooze:BlockZone(uiMapID, label)
    if type(uiMapID) ~= "number" then return nil, "invalid-zone" end
    Root().zonesBlocked[uiMapID] = { at = Addon:Now(), label = type(label) == "string" and label or nil }
    Changed("zone-block")
    return true
end
function Snooze:DisableInterest(interestID)
    return Addon.Interests:SetEnabled(interestID, false)
end

---------------------------------------------------------------------------
-- Queries
---------------------------------------------------------------------------
function Snooze:IsZoneHidden(uiMapID)
    if type(uiMapID) ~= "number" then return false end
    return self.zoneSkips[uiMapID] == true or Root().zonesBlocked[uiMapID] ~= nil
end

-- IsHidden(opportunity, context) -> reason | nil, untilAt?
-- reason: "ignored" | "snoozed" | "zone"; untilAt for timed snoozes.
function Snooze:IsHidden(opportunity, context)
    local key = self:Key(opportunity)
    if not key then return nil end
    local root, now = Root(), Addon:Now()
    local ignored = root.ignored[key]
    if ignored then
        if not ignored.seenAt or now - ignored.seenAt >= self.SEEN_WRITE_INTERVAL then ignored.seenAt = now end
        return "ignored"
    end
    if self.session[key] then return "snoozed" end
    local snoozed = root.snoozed[key]
    if snoozed then
        if type(snoozed.untilAt) == "number" and now < snoozed.untilAt then return "snoozed", snoozed.untilAt end
        root.snoozed[key] = nil
    end
    if opportunity.scope == "here" and context and self:IsZoneHidden(context.uiMapID) then return "zone" end
    return nil
end

-- Everything hidden by the player, for the restore list.
function Snooze:List()
    local root, now = Root(), Addon:Now()
    local result = { ignored = {}, snoozed = {}, zones = {}, interests = Addon.Interests and Addon.Interests:ListDisabled() or {} }
    for key, entry in pairs(root.ignored) do result.ignored[#result.ignored + 1] = { key = key, title = entry.title, at = entry.at } end
    for key, entry in pairs(self.session) do result.snoozed[#result.snoozed + 1] = { key = key, title = entry.title, duration = "session" } end
    for key, entry in pairs(root.snoozed) do
        if type(entry.untilAt) == "number" and entry.untilAt > now then
            result.snoozed[#result.snoozed + 1] = { key = key, title = entry.title, untilAt = entry.untilAt }
        end
    end
    for uiMapID, entry in pairs(root.zonesBlocked) do result.zones[#result.zones + 1] = { uiMapID = uiMapID, label = entry.label, permanent = true } end
    for uiMapID in pairs(self.zoneSkips) do
        if not root.zonesBlocked[uiMapID] then result.zones[#result.zones + 1] = { uiMapID = uiMapID, permanent = false } end
    end
    local function ByKey(a, b) return a.key < b.key end
    table.sort(result.ignored, ByKey); table.sort(result.snoozed, ByKey)
    table.sort(result.zones, function(a, b) return a.uiMapID < b.uiMapID end)
    return result
end

-- Restore(kind, key): kind "ignored" | "snoozed" | "zone" | "interest".
function Snooze:Restore(kind, key)
    local root = Root()
    if kind == "ignored" then
        if not root.ignored[key] then return nil, "not-found" end
        root.ignored[key] = nil
    elseif kind == "snoozed" then
        if not (self.session[key] or root.snoozed[key]) then return nil, "not-found" end
        self.session[key], root.snoozed[key] = nil, nil
    elseif kind == "zone" then
        if not (self.zoneSkips[key] or root.zonesBlocked[key]) then return nil, "not-found" end
        self.zoneSkips[key], root.zonesBlocked[key] = nil, nil
    elseif kind == "interest" then
        return Addon.Interests:SetEnabled(key, true)
    else
        return nil, "invalid-kind"
    end
    Changed("restore")
    return true
end

-- Removes expired snoozes and ignore entries not seen for 7 days.
function Snooze:Cleanup(now)
    now = now or Addon:Now()
    local root, removed = Root(), 0
    for key, entry in pairs(root.snoozed) do
        if type(entry.untilAt) ~= "number" or entry.untilAt <= now then root.snoozed[key] = nil; removed = removed + 1 end
    end
    for key, entry in pairs(root.ignored) do
        local seen = tonumber(entry.seenAt) or tonumber(entry.at) or 0
        if now - seen >= self.CLEANUP_AGE then root.ignored[key] = nil; removed = removed + 1 end
    end
    return removed
end

-- Session state is memory only; a new login starts clean.
function Snooze:ResetSession()
    self.session, self.zoneSkips = {}, {}
end
