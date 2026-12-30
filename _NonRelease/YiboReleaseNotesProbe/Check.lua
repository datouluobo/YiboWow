-- From the repository root, pass the client's Interface/AddOns directory and target.
local addons, target = ...
local probe = "YiboReleaseNotesProbe"
local root = addons .. "/" .. probe .. "/"
local function Read(path)
    local file = io.open(path, "rb")
    if not file then return end
    local text = file:read("*a")
    file:close()
    return text
end
local function Manifest(name)
    local base = addons .. "/" .. name .. "/" .. name
    return Read(base .. "_" .. target .. ".toc") or assert(Read(base .. ".toc"), name)
end
local function Load(ns)
    for path in Manifest(probe):gmatch("[^\r\n]+") do
        if path:match("%.lua$") then assert(loadfile(root .. path))(probe, ns) end
    end
end
WOW_PROJECT_CAMELOT, WOW_PROJECT_MISTS_CLASSIC = 18, 19
WOW_PROJECT_ID = 1
local wrong = {}
Load(wrong)
assert(not wrong.notes and not YiboReleaseNotes)
WOW_PROJECT_ID = target == "Forever" and 18 or 19
local frame = { RegisterEvent = function() end, UnregisterEvent = function() end,
    UnregisterAllEvents = function() end, SetScript = function(self, _, fn) self.fire = fn end }
local frames = 0
function CreateFrame() frames = frames + 1; return frame end
local disabled, stale = "YiboMail", "YiboBuilds"
function IsAddOnLoaded(name) return name ~= disabled end
function GetAddOnMetadata(name, key)
    if name == stale and key == "Version" then return "0.0.0" end
    return Manifest(name):match("## " .. key .. ": ([^\r\n]+)")
end
if target == "Mists" then
    C_AddOns = { IsAddOnLoaded = IsAddOnLoaded, GetAddOnMetadata = GetAddOnMetadata }
    IsAddOnLoaded, GetAddOnMetadata = nil, nil
end
local ns = {}
Load(ns)
assert(ns.started and frames == 1 and not YiboReleaseNotes)
local total = 0
for name, data in pairs(ns.notes) do
    assert(data.target == target and #data.releases <= 5)
    assert(data.current == Manifest(name):match("## Version: ([^\r\n]+)"), name)
    total = total + 1
end
assert(ns.notes.YiboCore and ns.notes[disabled] and ns.notes[stale])
assert((ns.notes.YiboLegendary ~= nil) == (target == "Mists"))
assert((ns.notes.YiboUI ~= nil) == (target == "Forever"))
frame:fire("PLAYER_LOGIN")
assert(not YiboReleaseNotes[disabled] and not YiboReleaseNotes[stale])
YiboCore = { _private = {}, Events = { Register = function() end } }
dofile("YiboCore/Runtime/ReleaseNotes.lua")
local notes = YiboCore._private.ReleaseNotes
local entries = notes.Collect(YiboReleaseNotes, target)
assert(#entries == total - 2)
assert(#notes.Collect(YiboReleaseNotes, target == "Forever" and "Mists" or "Forever") == 0)
local fresh = notes.Decide(entries, {}, true)
assert(#fresh.show == 0 and #notes.Decide(entries, fresh.silent, false).show == 0)
local upgrade = notes.Decide(entries, { YiboCore = "0.0.1" }, false)
assert(#upgrade.show == 1 and upgrade.show[1].name == "YiboCore")
disabled = nil
frame:fire("ADDON_LOADED", "YiboMail")
assert(YiboReleaseNotes.YiboMail)
print(target, total, "client versions verified; Core upgrade", upgrade.show[1].current)
