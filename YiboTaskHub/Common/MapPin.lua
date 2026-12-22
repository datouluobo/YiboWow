-- Map pin (redo plan §5.2, §7.4): left click on an opportunity with a
-- location places a waypoint.
--   * Native user waypoint (C_Map.SetUserWaypoint + UiMapPoint +
--     C_SuperTrack) when the running client has all three and the map
--     accepts user waypoints (C_Map.CanSetUserWaypointOnMap), checked per
--     call, not per target name: a target only gets it if the client API is
--     there.
--   * Otherwise (no API, no coordinates, map refused) the location is
--     printed as text.
-- An npcID without coordinates is resolved through Core.NPCLocations
-- (npc-locations:1) when that service is loaded.
-- Clearing the pin on arrival is not done.
local Addon = _G.YiboTaskHub
local MapPin = {}
Addon.MapPin = MapPin

local function Number(value) return type(value) == "number" and value == value and value or nil end

function MapPin:SupportsNative(uiMapID)
    if not (C_Map and type(C_Map.SetUserWaypoint) == "function") then return false end
    if not (UiMapPoint and type(UiMapPoint.CreateFromCoordinates) == "function") then return false end
    if not (C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function") then return false end
    if uiMapID and type(C_Map.CanSetUserWaypointOnMap) == "function" then
        local ok, allowed = pcall(C_Map.CanSetUserWaypointOnMap, uiMapID)
        if not ok or not allowed then return false end
    end
    return true
end

-- Fills x/y from Core.NPCLocations when only uiMapID + npcID are known.
function MapPin:Resolve(where)
    local point = { uiMapID = Number(where.uiMapID), x = Number(where.x), y = Number(where.y), npcID = Number(where.npcID), label = where.label }
    if point.x and point.y and point.uiMapID then return point end
    local service = Addon.Core and Addon.Core.NPCLocations
    if point.npcID and service and type(service.Get) == "function" then
        local ok, result = pcall(service.Get, service, { npcIDs = { point.npcID }, uiMapIDs = point.uiMapID and { point.uiMapID } or nil })
        local entry = ok and type(result) == "table" and result[point.npcID]
        for _, candidate in ipairs(entry and entry.points or {}) do
            if not point.uiMapID or candidate.uiMapID == point.uiMapID then
                point.uiMapID, point.x, point.y = candidate.uiMapID, candidate.x, candidate.y
                point.label = point.label or entry.name
                break
            end
        end
    end
    return point
end

local function MapName(uiMapID)
    if not (uiMapID and C_Map and type(C_Map.GetMapInfo) == "function") then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, uiMapID)
    return ok and type(info) == "table" and type(info.name) == "string" and info.name or nil
end

function MapPin:Text(point, title)
    local parts = {}
    if point.label then parts[#parts + 1] = point.label end
    local zone = MapName(point.uiMapID)
    if zone then parts[#parts + 1] = zone end
    if point.x and point.y then parts[#parts + 1] = string.format("%.1f, %.1f", point.x * 100, point.y * 100) end
    if #parts == 0 then return nil end
    return Addon:T("PIN.TEXT", title or "", table.concat(parts, " · "))
end

-- Place(where, title) -> "native" | "text" | nil
function MapPin:Place(where, title)
    if type(where) ~= "table" then return nil end
    local point = self:Resolve(where)
    if point.uiMapID and point.x and point.y and self:SupportsNative(point.uiMapID) then
        local ok = pcall(function()
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(point.uiMapID, point.x, point.y))
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end)
        if ok then
            Addon:Print(Addon:T("PIN.PLACED", title or point.label or ""))
            self.last = { mode = "native", point = point }
            return "native"
        end
    end
    local text = self:Text(point, title)
    if not text then return nil end
    Addon:Print(text)
    self.last = { mode = "text", point = point }
    return "text"
end
