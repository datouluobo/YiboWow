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
-- A spell lookup can miss harmful auras. Only an exhaustive, readable
-- scan (or a successful direct lookup on older clients) establishes absence.
local function FindAura(id, filter)
    local api = C_UnitAuras
    if not api or not id then return nil end
    local direct = api.GetUnitAuraBySpellID
    if direct then
        local ok, aura = pcall(direct, "player", id)
        if ok and aura then return aura end
        if ok and (not api.GetAuraDataByIndex or filter == "HELPFUL") then return false end
    end
    if not api.GetAuraDataByIndex then return nil end
    for index = 1, 255 do
        local aura = api.GetAuraDataByIndex("player", index, filter)
        if not aura then return false end
        if not aura.spellId then return nil end
        if aura.spellId == id then return aura end
    end
end

local function ReadBuff(id, now)
    local aura = FindAura(id, "HELPFUL")
    if not aura then return aura end
    if type(aura.icon) ~= "number" or aura.icon <= 0 then return nil end
    local expiry = aura.expirationTime
    local remaining = expiry and expiry > 0 and expiry - GetTime() or nil
    if remaining and remaining <= 0 then return false end
    local count = aura.applications
    return { icon = aura.icon, spellID = id, stacks = count and count > 0 and count or nil,
        expiresAt = remaining and now + math.ceil(remaining) or nil }
end

local function SafeBuff(id, now)
    local ok, value = pcall(ReadBuff, id, now)
    if ok then return value end
end

function Core._private.ReadArchiveBuffs(now)
    local ok, faction = pcall(UnitFactionGroup, "player")
    local id = ok and (faction == "Alliance" and 460939 or faction == "Horde" and 16609) or nil
    return { dragon = SafeBuff(22888, now), faction = SafeBuff(id, now), bag = SafeBuff(429959, now) }
end

local function ReadRestedTent(now)
    local aura = FindAura(TENT_DEBUFF_SPELL, "HARMFUL")
    if not aura then return aura end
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
