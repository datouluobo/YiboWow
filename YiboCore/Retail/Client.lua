local Core = _G.YiboCore
local names = { GUID = "UnitGUID", Name = "UnitName", Realm = "GetRealmName", Class = "UnitClass",
    Level = "UnitLevel", Race = "UnitRace", Sex = "UnitSex", IsSecret = "issecretvalue", Zone = "GetZoneText",
    XP = "UnitXP", XPMax = "UnitXPMax", XPExhaustion = "GetXPExhaustion", IsResting = "IsResting",
    XPDisabled = "IsXPUserDisabled" }
local maxLevel = Core._private.CreateMaxLevelReader({ "GetMaxLevelForPlayerExpansion", "GetMaxPlayerLevel", "MAX_PLAYER_LEVEL" })
Core.Client:Configure("Retail", Core._private.CreateClientReader(function(key)
    if key == "Time" then return GetServerTime or time end
    if key == "MaxLevel" then return maxLevel end
    return names[key] and _G[names[key]]
end, { directoryOnly = true }))
