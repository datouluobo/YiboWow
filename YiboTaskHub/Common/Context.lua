-- Context collection (redo plan §4.2, §8.1). TaskHub alone listens to the
-- shared context events; sources only receive `context` through Evaluate.
--
-- Triggers: login, zone, merchant, trainer, mailbox, bank, tradeSkill,
-- levelUp, bags, reset, refresh (internal: provider registered/changed or
-- settings changed).
-- Each trigger coalesces on its own delay; a zone recompute for the same
-- uiMapID waits until 1s after the previous one; in combat nothing is
-- computed, triggers only stay dirty and flush together on regen.
-- Clock and timer come from Addon:GetTime / Addon:After (injectable).
local Addon = _G.YiboTaskHub
local Context = { pending = {}, subscribers = {}, inCombat = false, state = {}, scheduled = {} }
Addon.Context = Context

Context.DELAYS = { bags = 0.6, zone = 0.3, levelUp = 0.3, login = 0.4, merchant = 0.2, trainer = 0.2,
    mailbox = 0.2, bank = 0.2, tradeSkill = 0.2, reset = 0.2, refresh = 0.2 }
Context.SAME_ZONE_INTERVAL = 1
Context.TRIGGERS = { "login", "zone", "merchant", "trainer", "mailbox", "bank", "tradeSkill", "levelUp", "bags", "reset" }

-- event -> { trigger, field?, open? }
local EVENTS = {
    PLAYER_ENTERING_WORLD = { trigger = "zone" },
    ZONE_CHANGED_NEW_AREA = { trigger = "zone" },
    MERCHANT_SHOW = { trigger = "merchant", window = "merchant", open = true },
    MERCHANT_CLOSED = { trigger = "merchant", window = "merchant", open = false },
    TRAINER_SHOW = { trigger = "trainer", window = "trainer", open = true },
    TRAINER_CLOSED = { trigger = "trainer", window = "trainer", open = false },
    MAIL_SHOW = { trigger = "mailbox", window = "mailbox", open = true },
    MAIL_CLOSED = { trigger = "mailbox", window = "mailbox", open = false },
    BANKFRAME_OPENED = { trigger = "bank", window = "bank", open = true },
    BANKFRAME_CLOSED = { trigger = "bank", window = "bank", open = false },
    TRADE_SKILL_SHOW = { trigger = "tradeSkill", window = "tradeSkill", open = true },
    TRADE_SKILL_CLOSE = { trigger = "tradeSkill", window = "tradeSkill", open = false },
    PLAYER_LEVEL_UP = { trigger = "levelUp" },
    BAG_UPDATE_DELAYED = { trigger = "bags" },
    PLAYER_REGEN_DISABLED = { combat = true },
    PLAYER_REGEN_ENABLED = { combat = false },
}
Context.EVENTS = EVENTS

local function Core() return Addon.Core end
local function Safe(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

---------------------------------------------------------------------------
-- Readers (Core.Client where available; replaceable for specs)
---------------------------------------------------------------------------
local function NPCIDFromGUID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if (kind == "Creature" or kind == "Vehicle") and id then return tonumber(id) end
end
Context.NPCIDFromGUID = NPCIDFromGUID

Context.readers = {
    characterID = function() return Safe(Core().Characters.GetCurrentID, Core().Characters) end,
    level = function()
        local rested = Safe(Core().Client.ReadRested, Core().Client)
        if type(rested) == "table" and type(rested.level) == "number" then return rested.level end
        return Safe(UnitLevel, "player")
    end,
    isResting = function()
        local rested = Safe(Core().Client.ReadRested, Core().Client)
        if type(rested) == "table" and rested.isResting ~= nil then return rested.isResting == true end
        return Safe(IsResting) == true
    end,
    uiMapID = function()
        local location = Safe(Core().Client.ReadLocation, Core().Client)
        if type(location) == "table" and type(location.mapID) == "number" then return location.mapID end
        return C_Map and Safe(C_Map.GetBestMapForUnit, "player") or nil
    end,
    inInstance = function()
        if type(IsInInstance) ~= "function" then return false end
        return Safe(IsInInstance) == true
    end,
    interactionNPCID = function()
        local npc = Safe(Core().Client.ReadInteractionNPC, Core().Client)
        if type(npc) == "table" then return NPCIDFromGUID(npc.guid) end
        return NPCIDFromGUID(Safe(UnitGUID, "npc"))
    end,
    bagItems = function()
        local ids = Safe(Core().Client.ReadBagItemIDs, Core().Client)
        return type(ids) == "table" and ids or nil
    end,
    combat = function()
        local value = Safe(Core().Client.IsInCombat, Core().Client)
        if value == nil then value = Safe(InCombatLockdown) end
        return value == true
    end,
    secondsUntilDaily = function() return Safe(GetQuestResetTime) end,
    secondsUntilWeekly = function() return C_DateAndTime and Safe(C_DateAndTime.GetSecondsUntilWeeklyReset) or nil end,
}
function Context:SetReaders(readers)
    for key, fn in pairs(readers or {}) do self.readers[key] = fn end
end
local function Read(key, ...) local fn = Context.readers[key]; if fn then return Safe(fn, ...) end end

---------------------------------------------------------------------------
-- Snapshot
---------------------------------------------------------------------------
-- Returns a fresh context table (never shared with sources).
function Context:Build(trigger, extra)
    local state = self.state
    local context = {
        characterID = Read("characterID"),
        level = state.level or Read("level"),
        uiMapID = Read("uiMapID"),
        isResting = Read("isResting") == true,
        inInstance = Read("inInstance") == true,
        merchantNPCID = state.merchant,
        trainerNPCID = state.trainer,
        mailboxOpen = state.mailbox == true or nil,
        bankOpen = state.bank == true or nil,
        tradeSkillOpen = state.tradeSkill == true or nil,
    }
    if extra then
        if extra.changedItemIDs then context.changedItemIDs = extra.changedItemIDs end
        if extra.resetKind then context.resetKind = extra.resetKind end
    end
    self.last = context
    return context
end
function Context:GetLast()
    if not self.last then return nil end
    return Core().Defaults:Copy(self.last)
end

---------------------------------------------------------------------------
-- Bag diffs: only changed itemIDs reach sources.
---------------------------------------------------------------------------
local function Counts(ids)
    local counts = {}
    for _, id in ipairs(ids or {}) do counts[id] = (counts[id] or 0) + 1 end
    return counts
end
function Context:DiffBags()
    local ids = Read("bagItems")
    if not ids then return nil, false end
    local counts, previous = Counts(ids), self.bagCounts
    self.bagCounts = counts
    if not previous then return nil, true end
    local changed, seen = {}, {}
    for id, count in pairs(counts) do if previous[id] ~= count then changed[#changed + 1], seen[id] = id, true end end
    for id in pairs(previous) do if not counts[id] and not seen[id] then changed[#changed + 1] = id end end
    table.sort(changed)
    return changed, true
end

---------------------------------------------------------------------------
-- Resets: compare saved boundaries with server time on login.
---------------------------------------------------------------------------
function Context:CheckResets()
    local resets = Addon.db and Addon.db.resets
    if not resets then return nil end
    local now, kind = Addon:Now(), nil
    if type(resets.weekly) == "number" and now >= resets.weekly then kind = "weekly"
    elseif type(resets.daily) == "number" and now >= resets.daily then kind = "daily" end
    local daily, weekly = tonumber(Read("secondsUntilDaily")), tonumber(Read("secondsUntilWeekly"))
    if daily and daily > 0 then resets.daily = now + math.floor(daily + 0.5) end
    if weekly and weekly > 0 then resets.weekly = now + math.floor(weekly + 0.5) end
    return kind
end
-- Next daily reset: live client value, else the saved boundary, else the
-- next UTC day as a last resort.
function Context:NextDailyReset()
    local resets = Addon.db and Addon.db.resets
    local now = Addon:Now()
    local seconds = tonumber(Read("secondsUntilDaily"))
    if seconds and seconds > 0 then
        local at = now + math.floor(seconds + 0.5)
        if resets then resets.daily = at end
        return at
    end
    if resets and type(resets.daily) == "number" and resets.daily > now then return resets.daily end
    return now - now % 86400 + 86400
end

---------------------------------------------------------------------------
-- Coalescing and dispatch
---------------------------------------------------------------------------
function Context:Subscribe(callback)
    if type(callback) ~= "function" then return nil end
    self.subscriberSeq = (self.subscriberSeq or 0) + 1
    local token = "context:" .. self.subscriberSeq
    self.subscribers[token] = callback
    return token
end
function Context:Unsubscribe(token) self.subscribers[token] = nil end

-- Queue(trigger, extra): mark a trigger dirty and schedule its flush.
-- extra.providerIDs (refresh) and extra.changedItemIDs accumulate.
function Context:Queue(trigger, extra)
    if not self.started then return end
    local entry = self.pending[trigger]
    if not entry then entry = { at = Addon:GetTime() }; self.pending[trigger] = entry end
    if extra then
        if extra.providerIDs then
            entry.providerIDs = entry.providerIDs or {}
            for _, id in ipairs(extra.providerIDs) do entry.providerIDs[id] = true end
        end
        if extra.all then entry.all = true end
        if extra.resetKind and entry.resetKind ~= "weekly" then entry.resetKind = extra.resetKind end
    end
    if self.inCombat then return end
    self:Schedule(trigger, self.DELAYS[trigger] or 0.3)
end

function Context:Schedule(trigger, delay)
    if self.scheduled[trigger] then return end
    self.generation = self.generation or 0
    local generation = self.generation
    self.scheduled[trigger] = true
    Addon:After(delay, function()
        if generation ~= Context.generation then return end
        Context.scheduled[trigger] = nil
        Context:Flush(trigger)
    end)
end

function Context:Flush(trigger)
    local entry = self.pending[trigger]
    if not entry then return end
    if self.inCombat then return end
    local now = Addon:GetTime()
    local extra = { resetKind = entry.resetKind }
    if trigger == "zone" then
        local uiMapID = Read("uiMapID")
        local last = self.lastZone
        if last and last.uiMapID == uiMapID and now - last.at < self.SAME_ZONE_INTERVAL then
            self:Schedule(trigger, self.SAME_ZONE_INTERVAL - (now - last.at))
            return
        end
        self.lastZone = { uiMapID = uiMapID, at = now }
    elseif trigger == "bags" then
        local changed, readable = self:DiffBags()
        if readable and changed and #changed == 0 then self.pending[trigger] = nil; return end
        extra.changedItemIDs = changed
    end
    self.pending[trigger] = nil
    local context = self:Build(trigger, extra)
    local detail = { providerIDs = entry.providerIDs, all = entry.all }
    self.dispatches = (self.dispatches or 0) + 1
    for _, callback in pairs(self.subscribers) do
        local ok, err = pcall(callback, trigger, Core().Defaults:Copy(context), detail)
        if not ok then self.lastError = tostring(err) end
    end
end

function Context:FlushAll()
    for _, trigger in ipairs(self.TRIGGERS) do if self.pending[trigger] then self:Flush(trigger) end end
    if self.pending.refresh then self:Flush("refresh") end
end

function Context:SetCombat(inCombat)
    self.inCombat = inCombat == true
    if not self.inCombat then
        -- One coalesced pass after combat, through the scheduler so the
        -- regen event itself never computes synchronously.
        local any = false
        for trigger in pairs(self.pending) do any = true; self.scheduled[trigger] = nil end
        if any then
            self.generation = (self.generation or 0) + 1
            local generation = self.generation
            Addon:After(0, function()
                if generation ~= Context.generation then return end
                Context:FlushAll()
            end)
        end
    end
end
function Context:IsInCombat() return self.inCombat end

function Context:OnEvent(event, ...)
    local spec = EVENTS[event]
    if not spec then return end
    if spec.combat ~= nil then self:SetCombat(spec.combat); return end
    if event == "PLAYER_ENTERING_WORLD" then
        local isLogin, isReload = ...
        if not self.loggedIn or isLogin == true or isReload == true then
            self.loggedIn = true
            self.bagCounts = nil
            self:DiffBags() -- baseline; later bag triggers carry only the diff
            local kind = self:CheckResets()
            self:Queue("login")
            if kind then self:Queue("reset", { resetKind = kind }) end
        end
        self:Queue("zone")
        return
    end
    if spec.window then
        local value = spec.open
        if spec.open and (spec.window == "merchant" or spec.window == "trainer") then value = Read("interactionNPCID") or true end
        if not spec.open then value = nil end
        if spec.window == "merchant" or spec.window == "trainer" then
            self.state[spec.window] = type(value) == "number" and value or nil
        else
            self.state[spec.window] = value and true or nil
        end
        self:Queue(spec.trigger)
        return
    end
    if event == "PLAYER_LEVEL_UP" then
        local level = ...
        if type(level) == "number" then self.state.level = level end
    end
    self:Queue(spec.trigger)
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
function Context:Start()
    if self.started then return true end
    self.started = true
    self.inCombat = Read("combat") == true
    if not self.frame then
        self.frame = CreateFrame("Frame")
        self.frame:SetScript("OnEvent", function(_, event, ...) Context:OnEvent(event, ...) end)
    end
    self.unsupported = {}
    for event in pairs(EVENTS) do
        local ok, err = pcall(self.frame.RegisterEvent, self.frame, event)
        if not ok then self.unsupported[event] = tostring(err) end
    end
    return true
end

function Context:Stop()
    self.started = false
    self.generation = (self.generation or 0) + 1
    if self.frame and self.frame.UnregisterAllEvents then self.frame:UnregisterAllEvents() end
    self.pending, self.scheduled, self.state = {}, {}, {}
    self.lastZone, self.bagCounts, self.loggedIn = nil, nil, nil
end
