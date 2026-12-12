local _, Addon = ...
local T = Addon.Text

-- Optional map add-ons, detected at run time. No OptionalDeps and no access to
-- their saved variables; every call into them is protected.
--
-- One "Mark" action sends a beast to every provider that is installed and
-- enabled in the settings (settings.maps). Everything placed here is remembered
-- for this session only, so "Clear navigation" removes exactly what this add-on
-- placed and never a waypoint made by the player or another add-on:
--   placed.tomtom      uids returned by TomTom:AddWaypoint (also the Waypoint
--                      Tracker stand-in, which returns its own waypoint tables)
--   placed.waypointui  the navigation returned by WaypointUIAPI.Navigation.NewUserNavigation;
--                      cleared only while it is still the current navigation
--   shownRank          the rank whose beasts the HandyNotes layer shows
local Maps = {}
Addon.Maps = Maps

local PLUGIN = "YiboHunterPets"
local ICON = "Interface\\Icons\\Ability_Hunter_BeastTaming"

local placed = { tomtom = {}, waypointui = nil }
Maps.placed = placed
Maps.shownRank = nil

local function FirstPoint(entry)
    local beast = entry and entry.beast
    local coords = beast and beast.coords
    if beast and beast.mapID and coords and type(coords[1]) == "number" and type(coords[2]) == "number" then
        return beast.mapID, coords[1], coords[2]
    end
end

local function Call(target, method, ...)
    local fn = type(target) == "table" and target[method]
    if type(fn) ~= "function" then return false end
    return pcall(fn, target, ...)
end

local function Navigation()
    local api = _G.WaypointUIAPI
    return type(api) == "table" and type(api.Navigation) == "table" and api.Navigation or nil
end

-- Providers ----------------------------------------------------------------

function Maps.HasTomTom()
    local tomtom = _G.TomTom
    return type(tomtom) == "table" and type(tomtom.AddWaypoint) == "function"
end

function Maps.HasWaypointUI()
    local nav = Navigation()
    return nav ~= nil and type(nav.NewUserNavigation) == "function"
end

function Maps.HasHandyNotes()
    return Maps.handyNotesRegistered == true
end

local AVAILABLE = { tomtom = Maps.HasTomTom, waypointui = Maps.HasWaypointUI, handynotes = Maps.HasHandyNotes }

function Maps.IsAvailable(key)
    return AVAILABLE[key] ~= nil and AVAILABLE[key]() == true
end

local function Settings()
    local settings = Addon.db and Addon.db.settings
    return settings and settings.maps or {}
end

-- Installed and switched on in the settings.
function Maps.IsEnabled(key)
    return Maps.IsAvailable(key) and Settings()[key] ~= false
end

function Maps.EnabledProviders()
    local list = {}
    for _, key in ipairs(Addon.MAP_PROVIDERS) do
        if Maps.IsEnabled(key) then list[#list + 1] = key end
    end
    return list
end

-- The Mark button is shown only for a beast with coordinates and at least one enabled provider.
function Maps.CanMark(entry)
    return FirstPoint(entry) ~= nil and #Maps.EnabledProviders() > 0
end

-- Placement ----------------------------------------------------------------

local function Owns(uid)
    for _, mine in ipairs(placed.tomtom) do
        if mine == uid then return true end
    end
    return false
end

-- TomTom (and the Waypoint Tracker stand-in) take 0-1 coordinates. Both return
-- an existing waypoint for the same spot and title; that one is not ours.
function Maps.AddTomTom(entry)
    local mapID, x, y = FirstPoint(entry)
    if not (mapID and Maps.HasTomTom()) then return false end
    local tomtom = _G.TomTom
    local okExists, exists = Call(tomtom, "WaypointExists", mapID, x / 100, y / 100, entry.name)
    local ok, uid = pcall(tomtom.AddWaypoint, tomtom, mapID, x / 100, y / 100,
        { title = entry.name, persistent = false, from = PLUGIN })
    if not ok or uid == nil then return false end
    if type(uid) == "table" and not (okExists and exists) and not Owns(uid) then
        placed.tomtom[#placed.tomtom + 1] = uid
    end
    return true
end

-- WaypointUI takes 0-100 coordinates and replaces the current navigation.
function Maps.NavigateWaypointUI(entry)
    local mapID, x, y = FirstPoint(entry)
    if not (mapID and Maps.HasWaypointUI()) then return false end
    local ok, navigation = pcall(Navigation().NewUserNavigation, { name = entry.name, mapID = mapID, x = x, y = y })
    if not ok then return false end
    placed.waypointui = { navigation = type(navigation) == "table" and navigation or nil, name = entry.name, mapID = mapID }
    return true
end

function Maps.ShowOnHandyNotes(rankID)
    if not (Maps.HasHandyNotes() and rankID) then return false end
    Maps.shownRank = rankID
    Maps.NotifyHandyNotes()
    return true
end

-- Sends one beast to every enabled provider. Returns the providers that took it.
function Maps.Mark(entry, rankID)
    local done = {}
    if not FirstPoint(entry) then return done end
    if Maps.IsEnabled("tomtom") and Maps.AddTomTom(entry) then done[#done + 1] = "tomtom" end
    if Maps.IsEnabled("waypointui") and Maps.NavigateWaypointUI(entry) then done[#done + 1] = "waypointui" end
    if Maps.IsEnabled("handynotes") and Maps.ShowOnHandyNotes(rankID) then done[#done + 1] = "handynotes" end
    return done
end

-- Our TomTom waypoints that still exist (the player may have removed one or arrived).
local function LiveTomTom()
    local tomtom = _G.TomTom
    if not Maps.HasTomTom() then placed.tomtom = {}; return placed.tomtom end
    local kept = {}
    for _, uid in ipairs(placed.tomtom) do
        local ok, valid = Call(tomtom, "IsValidWaypoint", uid)
        if not ok or valid then kept[#kept + 1] = uid end
    end
    placed.tomtom = kept
    return kept
end

-- True only while the current WaypointUI navigation is the one we set.
local function WaypointUIIsOurs()
    local mine = placed.waypointui
    local nav = Navigation()
    if not (mine and nav and type(nav.GetUserNavigation) == "function") then return false end
    local ok, current = pcall(nav.GetUserNavigation)
    if not ok or type(current) ~= "table" then return false end
    if mine.navigation then return current == mine.navigation end
    return current.name == mine.name and current.mapID == mine.mapID
end

function Maps.PlacedCount()
    local count = #LiveTomTom()
    if WaypointUIIsOurs() then count = count + 1 else placed.waypointui = nil end
    if Maps.shownRank and Maps.HasHandyNotes() then count = count + 1 end
    return count
end

-- Removes only what this add-on placed. Returns the number of removed items.
function Maps.ClearPlaced()
    local removed = 0
    local tomtom = _G.TomTom
    for _, uid in ipairs(LiveTomTom()) do
        if Call(tomtom, "RemoveWaypoint", uid) then removed = removed + 1 end
    end
    placed.tomtom = {}
    if WaypointUIIsOurs() then
        local nav = Navigation()
        if type(nav.ClearUserNavigation) == "function" and pcall(nav.ClearUserNavigation, nil, true) then
            removed = removed + 1
        end
    end
    placed.waypointui = nil
    if Maps.shownRank then
        Maps.shownRank = nil
        if Maps.HasHandyNotes() then removed = removed + 1 end
        Maps.NotifyHandyNotes()
    end
    return removed
end

-- HandyNotes plugin: the beasts of the rank last marked from the main window.
local handler = { lookup = {} }
Maps.handler = handler

local function Coord(x, y)
    return math.floor(x * 10000 + 0.5) * 10000 + math.floor(y * 10000 + 0.5)
end

function handler:GetNodes2(uiMapID)
    local list, lookup = {}, {}
    pcall(function()
        local id = Maps.shownRank
        if not id or not Maps.IsEnabled("handynotes") then return end
        for _, entry in ipairs(Addon.SortedBeasts(id, "level")) do
            local beast = entry.beast
            if beast.mapID == uiMapID then
                local coords = beast.coords or {}
                for index = 1, #coords - 1, 2 do
                    local coord = Coord(coords[index] / 100, coords[index + 1] / 100)
                    list[#list + 1] = coord
                    lookup[coord] = { entry = entry, rank = id }
                end
            end
        end
    end)
    handler.lookup[uiMapID] = lookup
    local index = 0
    return function()
        index = index + 1
        if list[index] then return list[index], nil, ICON, 1.2, 1 end
    end, nil, nil
end

function handler.OnEnter(pin, uiMapID, coord)
    pcall(function()
        local node = handler.lookup[uiMapID] and handler.lookup[uiMapID][coord]
        if not (node and GameTooltip) then return end
        GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
        GameTooltip:AddLine(node.entry.name)
        GameTooltip:AddLine(Addon.RankLabel(node.rank), 1, 1, 1)
        GameTooltip:AddLine(Addon.BeastLine(node.entry), 1, 1, 1, true)
        GameTooltip:Show()
    end)
end

function handler.OnLeave()
    pcall(function() if GameTooltip then GameTooltip:Hide() end end)
end

-- HandyNotes errors on a duplicate plugin name, so register once and late-register
-- when HandyNotes loads after this add-on.
function Maps.RegisterHandyNotes()
    if Maps.handyNotesRegistered then return true end
    local notes = _G.HandyNotes
    if type(notes) ~= "table" or type(notes.RegisterPluginDB) ~= "function" then return false end
    if type(notes.plugins) == "table" and notes.plugins[PLUGIN] ~= nil then
        Maps.handyNotesRegistered = notes.plugins[PLUGIN] == handler
        return Maps.handyNotesRegistered
    end
    local options = { type = "group", name = T("handyNotesTitle"), desc = T("handyNotesDesc"),
        args = { description = { type = "description", name = T("handyNotesDesc"), order = 1 } } }
    Maps.handyNotesRegistered = pcall(notes.RegisterPluginDB, notes, PLUGIN, handler, options) == true
    return Maps.handyNotesRegistered
end

function Maps.NotifyHandyNotes()
    if not Maps.handyNotesRegistered then return end
    local notes = _G.HandyNotes
    if type(notes) == "table" and type(notes.SendMessage) == "function" then
        pcall(notes.SendMessage, notes, "HandyNotes_NotifyUpdate", PLUGIN)
    end
end
