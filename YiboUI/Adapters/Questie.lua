-- Questie tracker adapter (method: config). Verified against Questie 12.22.0
-- (Questie_Forever.toc, Interface 16001).
--
-- Evidence (Questie/...):
--   Questie.lua:35                       Questie.db = AceDB("QuestieConfig"); keys live in Questie.db.profile.
--   Modules/Options/QuestieOptionsDefaults.lua:116-147  defaults of every key written here.
--   Modules/Options/NativeOptions/NativeOptionsTracker.lua:906-985  Questie's own setters write the same keys
--                                        and also mirror trackerBackdropEnabled / trackerBorderEnabled into
--                                        currentBackdropEnabled / currentBorderEnabled; the sizer restores the
--                                        tracker* keys from current* (:807, Modules/Tracker/TrackerBaseFrame.lua:509),
--                                        so both pairs are written.
--   NativeOptionsTracker.lua:1016-1122   font setters call QuestieTracker:Update().
--   Modules/Tracker/QuestieTracker.lua:875  QuestieTracker:Update() (skips in combat / before start);
--                                        :976-979 refreshes header, base frame backdrop and resets line fonts
--                                        (TrackerLinePool.ResetLinesForChange -> TrackerLine.lua:217-226 SetFont).
--   Modules/Libs/QuestieLoader.lua:1-3,171  QuestieLoader is Questie's public module loader (ImportModule).
-- Never touched: position, size, sort, content and keybinding keys (TrackerLocation, trackerHeightRatio,
-- trackerZoneSort, trackerbind*, ...), the fader and trackerFontOutline.
local Addon = _G.YiboUI
local Registry = Addon.Registry

local Adapter = { id = "questie", addon = "Questie", nameKey = "ADAPTER.QUESTIE", method = "config", verified = "12.22.0" }

local KEYS = {
    "trackerBackdropEnabled", "currentBackdropEnabled", "trackerBackdropColor",
    "trackerBorderEnabled", "currentBorderEnabled",
    "trackerFontHeader", "trackerFontZone", "trackerFontQuest", "trackerFontObjective",
    "trackerFontSizeHeader", "trackerFontSizeZone", "trackerFontSizeQuest", "trackerFontSizeObjective",
}
local TYPES = { trackerBackdropColor = "table" }

local function Profile()
    local questie = _G.Questie
    return type(questie) == "table" and type(questie.db) == "table" and questie.db.profile or nil
end

local function Tracker()
    local loader = _G.QuestieLoader
    return type(loader) == "table" and type(loader.ImportModule) == "function" and loader:ImportModule("QuestieTracker") or nil
end

function Adapter:Detect()
    if not Addon.IsAddOnLoaded("Questie") then return "absent" end
    local profile, tracker = Profile(), Tracker()
    if type(profile) ~= "table" or type(tracker) ~= "table" or type(tracker.Update) ~= "function" then return "outdated" end
    for _, key in ipairs(KEYS) do
        local expected = TYPES[key] or (key:find("Size") and "number") or (key:find("Font") and "string") or "boolean"
        if type(profile[key]) ~= expected then return "outdated" end
    end
    return "ok"
end

function Adapter:Touches()
    return { "TOUCH.QUESTIE_BACKDROP", "TOUCH.QUESTIE_BORDER", "TOUCH.QUESTIE_FONTS", "TOUCH.QUESTIE_SIZES" }
end

function Adapter:Targets(style)
    -- No Yibo CJK font yet: quest text keeps the client's default font, so
    -- Chinese names stay readable (Docs/05).
    local font = Addon.Media:TextFontName()
    local panel, size = style.colors.panel, style.fontSize
    local values = {
        trackerBackdropEnabled = true, currentBackdropEnabled = true,
        trackerBackdropColor = { r = panel[1], g = panel[2], b = panel[3], a = panel[4] },
        trackerBorderEnabled = false, currentBorderEnabled = false,
        trackerFontHeader = font, trackerFontZone = font, trackerFontQuest = font, trackerFontObjective = font,
        trackerFontSizeHeader = size.title, trackerFontSizeZone = size.title,
        trackerFontSizeQuest = size.body, trackerFontSizeObjective = size.small,
    }
    local targets = {}
    for _, key in ipairs(KEYS) do targets[#targets + 1] = { path = { key }, value = values[key] } end
    return targets
end

local function Refresh()
    local tracker = Tracker()
    if tracker and tracker.started then tracker:Update() end
end

function Adapter:Apply(style, backup, written)
    backup.keys, written.keys = {}, {}
    Registry.ApplyTargets(Profile(), self:Targets(style), backup.keys, written.keys)
    Refresh()
    return "done"
end

function Adapter:Revert(backup, written)
    local kept = Registry.RevertTargets(Profile(), backup.keys or {}, written.keys or {})
    Refresh()
    return "done", kept
end

Registry:Register(Adapter)
