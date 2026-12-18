-- Core.FloatingFormat (UI/FloatingFormat.lua, floating display slice 2a).
-- Part 1 loads the formatter alone, without frames or the UI theme. Part 2
-- boots the real target manifests and checks tone keys against Theme.Colors.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/FloatingFormatSpec.lua
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end
local function Equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": expected [" .. tostring(expected) .. "], got [" .. tostring(actual) .. "]")
end

GetLocale = function() return "zhCN" end
for _, path in ipairs({ "Bootstrap.lua", "Util/Defaults.lua", "Runtime/Capabilities.lua", "Runtime/Locale.lua",
    "Locales/zhCN.lua", "Locales/enUS.lua" }) do dofile("YiboCore/" .. path) end
local Core = YiboCore
Check(CreateFrame == nil, "no frame API in part 1")
dofile("YiboCore/UI/FloatingFormat.lua")
local F = Core.FloatingFormat
Check(F and F.format == F.Format, "module and lower-case alias")
local function Lang(language) Core.Locale.previewLanguage = language end

-- Display width and truncation
Equal(F.DisplayWidth("abc"), 3, "latin width")
Equal(F.DisplayWidth("雄鹰"), 4, "CJK width")
Equal(F.DisplayWidth("a—b"), 3, "em dash is narrow")
Equal(F.Truncate("1234567890123456"), "1234567890123456", "16 fits")
local cut, truncated = F.Truncate("12345678901234567")
Check(truncated and F.DisplayWidth(cut) <= 16 and cut:sub(-3) == F.ELLIPSIS, "17 truncated with ellipsis")
cut = F.Truncate("一二三四五六七八九")
Check(F.DisplayWidth(cut) <= 16 and cut == "一二三四五六七" .. F.ELLIPSIS, "CJK truncation on character boundary")
Equal(F.Truncate("|cffff0000Red|r |Tx:0|tText"), "Red Text", "escapes stripped")
Equal(F.Clean("a\nb"), "a b", "control characters replaced")

-- Count, zhCN
Lang("zh")
Equal(F.Count(0), "0", "zero")
Equal(F.Count(12345), "12,345", "thousands zh")
Equal(F.Count(99999), "99,999", "below threshold zh")
Equal(F.Count(100000), "10万", "threshold zh")
Equal(F.Count(123456), "12.3万", "12.3万")
Equal(F.Count(123999), "12.3万", "truncates, never rounds up")
Equal(F.Count(-123456), "-12.3万", "negative abbreviated")
Equal(F.Count(250000000), "2.5亿", "亿")
Equal(F.Count(1234567, "full"), "1,234,567", "full mode")
Equal(F.Count(12345, "short"), "1.2万", "short mode")
Equal(F.Count(999, "short"), "999", "short mode below the first unit")
Equal(F.Count(1234.5), "1,234.5", "fraction kept")
Equal(F.Count(0 / 0), F.EMPTY, "NaN")
Equal(F.Count(nil), F.EMPTY, "nil")
Equal(F.Count(math.huge), F.EMPTY, "inf")
-- Count, enUS
Lang("en")
Equal(F.Count(12345), "12,345", "thousands en")
Equal(F.Count(123456), "123.4K", "123.4K")
Equal(F.Count(2500000), "2.5M", "M")
Equal(F.Count(12345, "short"), "12.3K", "short en")

-- Progress
Lang("zh")
local progress = { status = "ok", kind = "progress", value = 3200, max = 12000 }
Equal(F.Format(progress), "3,200 / 12,000", "fraction default")
Equal(F.Format(progress, { progressMode = "percent" }), "26%", "percent floors")
Equal(F.Format(progress, { progressMode = "current" }), "3,200", "current only")
Equal(F.Format({ kind = "progress", value = 150, max = 100 }, { progressMode = "percent" }), "100%", "percent clamps")
Equal(F.Format({ kind = "progress", value = 3 }), F.EMPTY, "progress without max")
Equal(F.Format({ kind = "progress", value = 150000, max = 200000 }), "15万 / 20万", "progress abbreviates")

-- State
local words = { ready = "就绪", waiting = "等待", active = "进行中", done = "已完成", locked = "未解锁", none = "无" }
for key, word in pairs(words) do Equal(F.Format({ kind = "state", stateKey = key }), word, "zh state " .. key) end
Lang("en")
local english = { ready = "Ready", waiting = "Waiting", active = "Active", done = "Done", locked = "Locked", none = "None" }
for key, word in pairs(english) do Equal(F.Format({ kind = "state", stateKey = key }), word, "en state " .. key) end
Equal(F.Format({ kind = "state", stateKey = "bogus" }), F.EMPTY, "unknown state")
Equal(F.Format({ kind = "state", stateKey = "done", text = "Turned in" }), "Turned in", "provider text overrides state")

-- Text passthrough
local text, tone, info = F.Format({ kind = "text", text = "A very long provider label" })
Check(F.DisplayWidth(text) <= 16 and info.truncated, "text truncated to 16")
Equal(F.Format({ kind = "text", text = "Short" }), "Short", "text passthrough")
Equal(F.Format({ kind = "text" }), F.EMPTY, "text missing")
Equal(F.Format({ kind = "count", value = 5, text = "   " }), "5", "blank text ignored")
Equal(F.Format(nil), F.EMPTY, "nil reading")
Equal(F.Format({ kind = "weird" }), F.EMPTY, "unknown kind")

-- Countdown with injected clock
local now = 1000000
Lang("zh")
local countdown = { kind = "state", stateKey = "waiting", readyAt = now + 2 * 3600 + 15 * 60 + 30 }
text, tone, info = F.Format(countdown, { now = now })
Equal(text, "2时15分", "zh countdown hours")
Check(info.countdown and not info.ready, "countdown flagged")
Equal(F.Countdown(now + 3 * 86400 + 4 * 3600, now), "3天4时", "zh countdown days")
Equal(F.Countdown(now + 5 * 60 + 10, now), "5分", "zh countdown minutes")
Equal(F.Countdown(now + 42, now), "42秒", "zh countdown seconds")
text, tone, info = F.Format(countdown, { now = countdown.readyAt })
Check(text == "就绪" and info.ready and not info.countdown, "zh past countdown is ready")
Lang("en")
Equal(F.Format(countdown, { now = now }), "2h 15m", "en countdown")
Equal(F.Format(countdown, { now = now + 999999 }), "Ready", "en past countdown")
Equal(F.Format({ kind = "text", text = "Override", readyAt = now + 60 }, { now = now }), "Override", "text overrides countdown")
GetServerTime = function() return now end
Equal(F.Countdown(now + 61), "1m", "default clock is GetServerTime")
GetServerTime = nil

-- Tone keys
Equal(select(2, F.Format({ kind = "count", value = 1, tone = "good" })), "success", "good")
Equal(select(2, F.Format({ kind = "count", value = 1, tone = "warn" })), "warning", "warn")
Equal(select(2, F.Format({ kind = "count", value = 1, tone = "bad" })), "limitReached", "bad")
Equal(select(2, F.Format({ kind = "count", value = 1, tone = "muted" })), "muted", "muted")
Equal(select(2, F.Format({ kind = "count", value = 1 })), "text", "no tone")
Equal(select(2, F.Format({ kind = "count", value = 1, tone = { 1, 0, 0 } })), "text", "RGB rejected")
Check(F.ToneColor("good") == nil, "no theme loaded: no colour, no error")

-- Width reservation
Lang("zh")
local function Wider(template, sample) return F.DisplayWidth(template) >= F.DisplayWidth(sample) end
Equal(F.WidestTemplate(progress), "88,888 / 88,888", "fraction template from max")
Equal(F.WidestTemplate(progress, { progressMode = "percent" }), "100%", "percent template")
Equal(F.WidestTemplate(progress, { progressMode = "current" }), "88,888", "current template")
for _, value in ipairs({ 0, 1, 12, 999, 12345, 99999 }) do
    Check(Wider(F.WidestTemplate({ kind = "count", value = 5 }), F.Count(value)), "count template covers " .. value)
end
Check(Wider(F.WidestTemplate({ kind = "count", value = 123456 }), F.Count(888888)), "abbreviated template")
local stateTemplate = F.WidestTemplate({ kind = "state", stateKey = "none" })
for _, word in pairs(words) do Check(Wider(stateTemplate, word), "state template covers " .. word) end
local cdTemplate = F.WidestTemplate(countdown)
for _, seconds in ipairs({ 0, 5, 125, 7300, 200000 }) do
    Check(Wider(cdTemplate, F.Countdown(now + seconds, now)), "countdown template covers " .. seconds)
end
Equal(F.WidestTemplate({ kind = "text", text = "Hello" }), "Hello", "text template is the text")
Lang("en")
for _, seconds in ipairs({ 0, 5, 125, 7300, 200000 }) do
    Check(Wider(F.WidestTemplate(countdown), F.Countdown(now + seconds, now)), "en countdown template " .. seconds)
end
Lang(nil)

-- Part 2: real target manifests; tone keys exist in the theme.  The harness
-- environment falls back to _G, so drop the part-1 Core first.
YiboCore = nil
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local _, core = Boot(target, nil)
    local Fmt = core.FloatingFormat
    Check(Fmt and Fmt ~= F, target .. ": loaded from the manifest")
    for tone, key in pairs(Fmt.TONE_KEYS) do
        Check(type(core.UITheme.Colors[key]) == "table", target .. ": theme has " .. key .. " for " .. tone)
        Check(Fmt.ToneColor(tone) == core.UITheme.Colors[key], target .. ": ToneColor " .. tone)
    end
    Check(type(core.UITheme.Colors[Fmt.DEFAULT_TONE_KEY]) == "table", target .. ": default tone key")
end

print("FloatingFormatSpec: " .. checks .. " checks passed")
