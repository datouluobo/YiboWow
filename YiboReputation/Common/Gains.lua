local Addon = _G.YiboReputation
local Gains = {}
Addon.Gains = Gains

local function Number(value)
    return (not issecretvalue or not issecretvalue(value)) and type(value) == "number"
        and math.abs(value) < 9007199254740991 and value % 1 == 0
end

local function Read(query)
    if type(query) ~= "function" then return end
    local ok, value = pcall(query)
    if ok and Number(value) and value > 0 then return value end
end

local function Clock()
    local now = Read(GetServerTime)
    if not now then return end
    local api = C_DateAndTime or {}
    local daily = Read(api.GetSecondsUntilDailyReset) or Read(GetQuestResetTime)
    local weekly = Read(api.GetSecondsUntilWeeklyReset)
    return now, daily and daily <= 90000 and now + daily or nil,
        weekly and weekly <= 608400 and now + weekly or nil
end

-- Reset countdown and server time are sampled separately; allow one tick of skew.
local function Same(now, reset, previous)
    return now and reset and Number(previous) and previous > now and math.abs(reset - previous) <= 1
end

local function Period(now, reset, saved, last, delta)
    if type(saved) ~= "table" or not Number(saved.net) then saved = nil end
    if not reset then return saved end
    if not saved or not Same(now, reset, saved.reset) then return { reset = reset, net = 0 } end
    if Same(now, reset, last) then saved.net = saved.net + delta end
    return saved
end

-- Only totals survive reload. A delta needs consecutive comparable live samples;
-- never subtract an offline snapshot, imported row or a different guild/scope.
function Gains:Observe(id, record, rows, reading)
    local now, day, week = Clock()
    local previous = self.id == id and self.live or {}
    local live = {}
    -- Keep confirmed session gains across a gap, but do not count through it.
    local sessions = self.id == id and self.sessions or {}
    local totals = type(record.gains) == "table" and record.gains or {}
    for key, row in pairs(rows) do
        local value, scope = reading(row)
        if Number(value) and scope then
            local last = previous[key]
            if last and last.scope ~= scope then last = nil end
            local delta = last and value - last.value or 0
            local saved = totals[key]
            if type(saved) ~= "table" or saved.scope ~= scope then saved = { scope = scope } end
            saved.day = Period(now, day, saved.day, last and last.day, delta)
            saved.week = Period(now, week, saved.week, last and last.week, delta)
            totals[key] = saved
            local session = sessions[key]
            local net = (session and session.scope == scope and session.net or 0) + delta
            live[key] = { value = value, scope = scope, net = net, day = day, week = week }
            sessions[key] = live[key]
        end
    end
    record.gains = totals
    self.id, self.live, self.sessions = id, live, sessions
end

function Gains:Interrupt(id)
    if id == self.id then self.live = {} end
end

function Gains:Forget(id)
    if id == self.id then self.id, self.live, self.sessions = nil, nil, nil end
end

function Gains:Session(id, key)
    local sample = self.id == id and self.live[key]
    if sample then return sample.net end
end

function Gains:Periods(id, key)
    local record = Addon.Store.db.characters[id]
    local saved = record and type(record.gains) == "table" and record.gains[key]
    if type(saved) ~= "table" then return end
    local now, day, week = Clock()
    local function Net(period, reset)
        if type(period) == "table" and Number(period.net) and Same(now, reset, period.reset) then return period.net end
    end
    return Net(saved.day, day), Net(saved.week, week)
end

local function Signed(value)
    return value and string.format(value == 0 and "%d" or "%+d", value) or "—"
end

function Gains:Detail(id, key)
    local day, week = self:Periods(id, key)
    return Addon:T("MATRIX.PERIOD_DETAIL", Signed(day), Signed(week))
end
