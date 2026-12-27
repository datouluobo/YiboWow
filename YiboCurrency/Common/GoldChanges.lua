local Addon = _G.YiboCurrency
local Gold = {}
Addon.GoldChanges = Gold

local function Amount(n)
    return not (issecretvalue and issecretvalue(n)) and type(n) == "number"
        and n >= 0 and n <= 9007199254740991 and n % 1 == 0
end

local function Read(fn)
    if type(fn) ~= "function" then return end
    local ok, n = pcall(fn)
    if ok and Amount(n) and n > 0 then return n end
end

local function Clock()
    local now = Read(GetServerTime)
    if not now then return end
    local api = C_DateAndTime or {}
    local day = Read(api.GetSecondsUntilDailyReset) or Read(GetQuestResetTime)
    local week = Read(api.GetSecondsUntilWeeklyReset)
    return now, day and day <= 90000 and now + day or nil,
        week and week <= 608400 and now + week or nil
end

-- Countdown and server time can straddle a tick. Never roll an unobserved
-- interval into the next period, or label an older period as the previous one.
local function Valid(p)
    return type(p) == "table" and Amount(p.reset) and Amount(p.first) and Amount(p.last)
end
local function Current(p, reset, now)
    return reset and Valid(p) and p.reset > now and math.abs(p.reset - reset) <= 1
end
local function Adjacent(p, reset, now, span)
    return reset and Valid(p) and p.reset <= now and math.abs(reset - p.reset - span) <= 1
end
local function Advance(p, reset, now, span, value)
    if not reset then return p end
    if Current(p, reset, now) then
        p.last, p.comparable = value, true
        return p
    end
    local previous
    if Adjacent(p, reset, now, span) and p.comparable == true then previous = p.last - p.first end
    return { reset = reset, first = value, last = value, previous = previous }
end

function Gold:Enter(initial, reload)
    if initial or reload then
        self.live, self.reload = nil, reload == true and not initial
    end
end

function Gold:Observe(id, record, value)
    if not Amount(value) then return end
    local now, day, week = Clock()
    local saved = type(record.goldChanges) == "table" and record.goldChanges or {}
    if saved.id ~= id or (self.live ~= saved and not Amount(saved.at))
        or (now and Amount(saved.at) and saved.at > now) then saved = {} end
    local first
    if (self.live == saved or self.reload) and Amount(saved.session) and Amount(saved.balance) then
        first = saved.session
    end
    saved.id, saved.session, saved.balance = id, first or value, value
    if now then
        saved.at = now
        saved.day = Advance(saved.day, day, now, 86400, value)
        saved.week = Advance(saved.week, week, now, 604800, value)
    end
    record.goldChanges, self.live, self.reload = saved, saved, false
end

local function Changes(p, reset, now, span, value)
    if Current(p, reset, now) then
        local previous = p.previous
        if type(previous) ~= "number" or not Amount(math.abs(previous)) then previous = nil end
        return p.comparable == true and p.last == value and value - p.first or nil, previous
    end
    if Adjacent(p, reset, now, span) and p.comparable == true then return nil, p.last - p.first end
end

function Gold:Values(id, value)
    local live = self.live
    if not live or live.id ~= id or live.balance ~= value then return end
    local now, day, week = Clock()
    local today, yesterday = Changes(live.day, day, now, 86400, value)
    local current, previous = Changes(live.week, week, now, 604800, value)
    return value - live.session, today, yesterday, current, previous
end

local function Format(change)
    if not change then return Addon:T("FOREVER.SESSION_UNAVAILABLE") end
    if change == 0 then return Addon:T("FOREVER.SESSION_UNCHANGED") end
    local copper = math.abs(change)
    local icons = string.format("%.0f |TInterface\\MoneyFrame\\UI-GoldIcon:14:14|t    %02d |TInterface\\MoneyFrame\\UI-SilverIcon:14:14|t    %02d |TInterface\\MoneyFrame\\UI-CopperIcon:14:14|t",
        math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
    return Addon:T(change > 0 and "FOREVER.SESSION_GAIN" or "FOREVER.SESSION_LOSS", icons)
end

local labels = { "FOREVER.SESSION_TITLE", "GOLD.TODAY", "GOLD.YESTERDAY", "GOLD.WEEK", "GOLD.LAST_WEEK" }
function Gold:Tooltip(id, value, state)
    local current = _G.YiboCore.Characters:GetCurrent({ identityOnly = true })
    if not current or current.id ~= id then GameTooltip:AddLine(Addon:T("GOLD.OFFLINE")); return end
    local values = { self:Values(id, state == "known" and value and value.quantity or nil) }
    for i, key in ipairs(labels) do GameTooltip:AddDoubleLine(Addon:T(key), Format(values[i])) end
    GameTooltip:AddLine(Addon:T("GOLD.SCOPE"))
end
