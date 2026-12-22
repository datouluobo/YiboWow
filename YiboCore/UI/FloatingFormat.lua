local Core = _G.YiboCore
if Core.FloatingFormat then return end

-- Reading formatter for floating display (design §3.4).  Pure string logic:
-- no frames, no fonts.  Every floating row is formatted here so all frames
-- share one number, state, countdown and colour vocabulary.  Callers may
-- inject `now` (server time) for countdowns; nothing here reads the clock
-- unless `now` is omitted.
local Format = {}
Core.FloatingFormat = Format

local floor = math.floor

Format.TEXT_WIDTH = 16          -- display width for provider text
Format.SHORT_TITLE_WIDTH = 12   -- 6 CJK characters or 12 Latin characters
Format.AUTO_ABBREVIATE_AT = 100000
Format.EMPTY = "\226\128\148"   -- U+2014, same placeholder as Theme.StatusText.empty
Format.ELLIPSIS = "\226\128\166" -- U+2026
Format.STATES = { "ready", "waiting", "active", "done", "locked", "none" }
Format.COUNT_MODES = { auto = true, full = true, short = true }
Format.PROGRESS_MODES = { fraction = true, percent = true, current = true }
-- Reading tones are semantic; they resolve to Theme.Colors keys, never RGB.
-- `bad` uses the readable text red (limitReached), not the destructive
-- button fill (danger), which is too dark for 16px text.
Format.TONE_KEYS = { good = "success", warn = "warning", bad = "limitReached", muted = "muted" }
Format.DEFAULT_TONE_KEY = "text"

local STATE_KEYS = {
    ready = "FLOATING.STATE_READY", waiting = "FLOATING.STATE_WAITING", active = "FLOATING.STATE_ACTIVE",
    done = "FLOATING.STATE_DONE", locked = "FLOATING.STATE_LOCKED", none = "FLOATING.STATE_NONE",
}

---------------------------------------------------------------------------
-- Display width (CJK and other wide scripts count 2, everything else 1)
---------------------------------------------------------------------------
local function CharWidth(char)
    local lead = char:byte(1)
    if lead < 0xE0 then return 1 end
    -- U+2000..U+207F (general punctuation: dashes, ellipsis) render narrow.
    if lead == 0xE2 then
        local second = char:byte(2) or 0
        if second == 0x80 or second == 0x81 then return 1 end
    end
    return 2
end

local function Chars(text)
    return text:gmatch("[%z\1-\127\194-\244][\128-\191]*")
end

-- Strip WoW escape sequences (colours, textures, links) and control
-- characters: tone owns colour, and width must match what is drawn.
function Format.Clean(text)
    if type(text) == "number" then text = tostring(text) end
    if type(text) ~= "string" then return "" end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub("|n", " "):gsub("||", "|"):gsub("|", "")
    text = text:gsub("[%z\1-\31\127]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return text
end

function Format.DisplayWidth(text)
    if type(text) ~= "string" then return 0 end
    local width = 0
    for char in Chars(text) do width = width + CharWidth(char) end
    return width
end

function Format.Truncate(text, maxWidth)
    text = Format.Clean(text)
    maxWidth = tonumber(maxWidth) or Format.TEXT_WIDTH
    if Format.DisplayWidth(text) <= maxWidth then return text, false end
    local parts, width = {}, 0
    for char in Chars(text) do
        local charWidth = CharWidth(char)
        if width + charWidth > maxWidth - 1 then break end
        parts[#parts + 1], width = char, width + charWidth
    end
    return table.concat(parts):gsub("%s+$", "") .. Format.ELLIPSIS, true
end

---------------------------------------------------------------------------
-- Numbers
---------------------------------------------------------------------------
local function Language()
    return Core.Locale and Core.Locale.GetLanguage and Core.Locale:GetLanguage() or "zh"
end

-- "10000:万;100000000:亿" -> { {10000,"万"}, {1e8,"亿"} } ascending.
local unitCache = {}
local function Units()
    local spec = Core:Text("FLOATING.COUNT_UNITS")
    local cached = unitCache[spec]
    if cached then return cached end
    cached = {}
    for base, suffix in spec:gmatch("(%d+):([^;]+)") do cached[#cached + 1] = { tonumber(base), suffix } end
    table.sort(cached, function(left, right) return left[1] < right[1] end)
    unitCache[spec] = cached
    return cached
end

local function Group(digits)
    local result = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (result:gsub("^,", ""))
end

local function Valid(value) return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge end

function Format.Thousands(value)
    if not Valid(value) then return Format.EMPTY end
    local negative = value < 0
    if negative then value = -value end
    local whole = floor(value)
    local fraction = value - whole
    local text = Group(string.format("%d", whole))
    if fraction >= 0.05 then text = text .. string.format("%.1f", fraction):sub(2) end
    return (negative and "-" or "") .. text
end

-- One decimal, truncated (never overstate a count), trailing ".0" dropped.
local function Abbreviate(value, unit)
    local scaled = floor(value / unit[1] * 10) / 10
    local text = string.format("%.1f", scaled):gsub("%.0$", "")
    return text .. unit[2]
end

function Format.Count(value, mode)
    if not Valid(value) then return Format.EMPTY end
    mode = Format.COUNT_MODES[mode] and mode or "auto"
    local magnitude = value < 0 and -value or value
    local threshold = mode == "short" and 0 or mode == "auto" and Format.AUTO_ABBREVIATE_AT or math.huge
    if magnitude >= threshold then
        local chosen
        for _, unit in ipairs(Units()) do if magnitude >= unit[1] then chosen = unit end end
        if chosen then return (value < 0 and "-" or "") .. Abbreviate(magnitude, chosen) end
    end
    return Format.Thousands(value)
end

---------------------------------------------------------------------------
-- Countdown (readyAt, server time)
---------------------------------------------------------------------------
local function Now(now)
    if type(now) == "number" then return now end
    return (GetServerTime and GetServerTime()) or time()
end

function Format.Countdown(readyAt, now)
    local remaining = floor((tonumber(readyAt) or 0) - Now(now))
    if remaining <= 0 then return Core:Text("FLOATING.STATE_READY"), true end
    local days, hours = floor(remaining / 86400), floor(remaining % 86400 / 3600)
    local minutes, seconds = floor(remaining % 3600 / 60), remaining % 60
    if days > 0 then return Core:Text("FLOATING.COUNTDOWN_DAYS", days, hours), false end
    if hours > 0 then return Core:Text("FLOATING.COUNTDOWN_HOURS", hours, minutes), false end
    if minutes > 0 then return Core:Text("FLOATING.COUNTDOWN_MINUTES", minutes), false end
    return Core:Text("FLOATING.COUNTDOWN_SECONDS", seconds), false
end

---------------------------------------------------------------------------
-- Words, tones
---------------------------------------------------------------------------
function Format.StateText(stateKey)
    local key = STATE_KEYS[stateKey]
    return key and Core:Text(key) or nil
end

function Format.ToneKey(tone)
    return Format.TONE_KEYS[tone] or Format.DEFAULT_TONE_KEY
end

-- RGB(A) table from the shared theme, when the UI theme is loaded.
function Format.ToneColor(tone)
    local theme = Core.UITheme
    return theme and theme.Colors and theme.Colors[Format.ToneKey(tone)] or nil
end

---------------------------------------------------------------------------
-- format(reading, options)
-- options: countMode = auto|full|short; progressMode = fraction|percent|current;
--          now = server timestamp for countdowns.
-- Returns text, toneKey, info = { countdown = bool, ready = bool, truncated = bool }.
---------------------------------------------------------------------------
local function Percent(value, max)
    if not Valid(value) or not Valid(max) or max <= 0 then return Format.EMPTY end
    local percent = floor(value / max * 100)
    if percent < 0 then percent = 0 elseif percent > 100 then percent = 100 end
    return Core:Text("FLOATING.PERCENT", percent)
end

local function Body(reading, options)
    local kind = reading.kind
    if kind == "count" then return Format.Count(reading.value, options.countMode) end
    if kind == "progress" then
        local mode = Format.PROGRESS_MODES[options.progressMode] and options.progressMode or "fraction"
        if mode == "percent" then return Percent(reading.value, reading.max) end
        if mode == "current" then return Format.Count(reading.value, options.countMode) end
        if not Valid(reading.value) or not Valid(reading.max) then return Format.EMPTY end
        return Core:Text("FLOATING.PROGRESS_FRACTION", Format.Count(reading.value, options.countMode),
            Format.Count(reading.max, options.countMode))
    end
    if kind == "state" then return Format.StateText(reading.stateKey) or Format.EMPTY end
    return Format.EMPTY
end

function Format.Format(reading, options)
    options = type(options) == "table" and options or {}
    local info = {}
    if type(reading) ~= "table" then return Format.EMPTY, Format.ToneKey("muted"), info end
    local text
    if reading.text ~= nil and Format.Clean(reading.text) ~= "" then
        text, info.truncated = Format.Truncate(reading.text, Format.TEXT_WIDTH)
    elseif reading.readyAt ~= nil and tonumber(reading.readyAt) then
        text, info.ready = Format.Countdown(reading.readyAt, options.now)
        info.countdown = not info.ready
    else
        text = Body(reading, options)
    end
    return text, Format.ToneKey(reading.tone), info
end
Format.format = Format.Format

---------------------------------------------------------------------------
-- WidestTemplate(reading, options): text whose rendered width the frame
-- reserves, so a row does not resize as its value changes.  Digits become
-- "8" (widest figure in game fonts); countdowns and states reserve their
-- widest localized form.
---------------------------------------------------------------------------
local function Widest(list)
    local best, bestWidth = "", -1
    for _, text in ipairs(list) do
        local width = Format.DisplayWidth(text)
        if width > bestWidth then best, bestWidth = text, width end
    end
    return best
end

local function Eights(text) return (text:gsub("%d", "8")) end

function Format.WidestTemplate(reading, options)
    options = type(options) == "table" and options or {}
    if type(reading) ~= "table" then return Format.EMPTY end
    if reading.text ~= nil and Format.Clean(reading.text) ~= "" then return (Format.Truncate(reading.text, Format.TEXT_WIDTH)) end
    if reading.readyAt ~= nil and tonumber(reading.readyAt) then
        return Widest({ Core:Text("FLOATING.STATE_READY"), Core:Text("FLOATING.COUNTDOWN_DAYS", 88, 88),
            Core:Text("FLOATING.COUNTDOWN_HOURS", 88, 88), Core:Text("FLOATING.COUNTDOWN_MINUTES", 88),
            Core:Text("FLOATING.COUNTDOWN_SECONDS", 88) })
    end
    local kind = reading.kind
    if kind == "state" then
        local words = {}
        for _, key in ipairs(Format.STATES) do words[#words + 1] = Format.StateText(key) end
        return Widest(words)
    end
    if kind == "progress" then
        local mode = Format.PROGRESS_MODES[options.progressMode] and options.progressMode or "fraction"
        if mode == "percent" then return Core:Text("FLOATING.PERCENT", 100) end
        -- A progress value is bounded by max: reserve max on both sides.
        local max = Valid(reading.max) and reading.max or reading.value
        if mode == "current" then return Eights(Format.Count(max, options.countMode)) end
        return Eights(Core:Text("FLOATING.PROGRESS_FRACTION", Format.Count(max, options.countMode),
            Format.Count(max, options.countMode)))
    end
    if kind == "count" then
        local current = Eights(Format.Count(reading.value, options.countMode))
        -- Reserve at least the widest unabbreviated auto value (888,888 is
        -- abbreviated, so 88,888 is the widest full form below the threshold).
        local floorTemplate = (options.countMode == "full") and current or Eights(Format.Thousands(Format.AUTO_ABBREVIATE_AT - 1))
        return Widest({ current, floorTemplate })
    end
    return Format.EMPTY
end

return Format
