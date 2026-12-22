local Core = _G.YiboCore
local names = { GUID = "UnitGUID", Name = "UnitName", Realm = "GetRealmName", Class = "UnitClass",
    Level = "UnitLevel", Race = "UnitRace", Faction = "UnitFactionGroup", Sex = "UnitSex",
    Guild = "GetGuildInfo", InGuild = "IsInGuild", Zone = "GetZoneText", SubZone = "GetSubZoneText", IsSecret = "issecretvalue",
    XP = "UnitXP", XPMax = "UnitXPMax", XPExhaustion = "GetXPExhaustion", IsResting = "IsResting",
    XPDisabled = "IsXPUserDisabled" }
local maxLevel = Core._private.CreateMaxLevelReader({ "GetMaxLevelForPlayerExpansion", "GetMaxPlayerLevel", "MAX_PLAYER_LEVEL" })
Core.Client:Configure("Mists", Core._private.CreateClientReader(function(key)
    if key == "Map" then return C_Map and C_Map.GetBestMapForUnit end
    if key == "MapPosition" then return C_Map and C_Map.GetPlayerMapPosition end
    if key == "Time" then return GetServerTime or time end
    if key == "MaxLevel" then return maxLevel end
    return names[key] and _G[names[key]]
end))
