local Core = _G.YiboCore
local names = { GUID = "UnitGUID", Name = "UnitName", Realm = "GetRealmName", Class = "UnitClass",
    Level = "UnitLevel", Race = "UnitRace", Faction = "UnitFactionGroup", Sex = "UnitSex",
    Guild = "GetGuildInfo", InGuild = "IsInGuild", Zone = "GetZoneText", SubZone = "GetSubZoneText", IsSecret = "issecretvalue",
    XP = "UnitXP", XPMax = "UnitXPMax", XPExhaustion = "GetXPExhaustion", IsResting = "IsResting",
    XPDisabled = "IsXPUserDisabled" }
local maxLevel = Core._private.CreateMaxLevelReader({ "GetMaxLevelForPlayerExpansion", "GetMaxPlayerLevel", "MAX_PLAYER_LEVEL" })

-- Legacy adventure-tree node of 「精神抖擞」 (YiboLegacy client evidence,
-- build 71139: node 110301, spell 1225478). Nil whenever the native tree is
-- unavailable or has staged changes.
local RESTED_TRAIT_NODE = 110301
local function ReadRestedTrait()
    local legacy = Constants and Constants.LegacyConsts
    local treeID = legacy and legacy.LEGACY_TREE_ADVENTURE_ID
    if not (treeID and C_Traits and C_Traits.GetConfigIDByTreeID and C_Traits.GetNodeInfo) then return nil end
    local config = C_Traits.GetConfigIDByTreeID(treeID)
    if not config then return nil end
    if C_Traits.ConfigHasStagedChanges and C_Traits.ConfigHasStagedChanges(config) ~= false then return nil end
    local node = C_Traits.GetNodeInfo(config, RESTED_TRAIT_NODE)
    if type(node) ~= "table" or type(node.ranksPurchased) ~= "number" then return nil end
    return node.ranksPurchased, node.maxRanks
end

local TENT_DEBUFF_SPELL = 1229451
local function ReadRestedTent(now)
    if not (C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID) then return nil end
    local aura = C_UnitAuras.GetUnitAuraBySpellID("player", TENT_DEBUFF_SPELL)
    if not aura then return false end
    local expiration = aura.expirationTime
    local remaining = expiration and expiration > 0 and expiration - GetTime() or nil
    return aura.icon, now and remaining and now + math.ceil(remaining) or nil, remaining
end

Core.Client:Configure("Forever", Core._private.CreateClientReader(function(key)
    if key == "Name" then return NameUtil and NameUtil.FormatUnitNameForDisplay end
    if key == "Map" then return C_Map and C_Map.GetBestMapForUnit end
    if key == "MapPosition" then return C_Map and C_Map.GetPlayerMapPosition end
    if key == "Time" then return GetServerTime or time end
    if key == "MaxLevel" then return maxLevel end
    if key == "RestedTrait" then return ReadRestedTrait end
    if key == "RestedTent" then return ReadRestedTent end
    return names[key] and _G[names[key]]
end, { realmOptional = true }))

Core.Events:Register("UNIT_AURA", Core.Client, function()
    if Core._private.currentEvent[1] == "player" then Core.Rested:RefreshTent() end
end)
