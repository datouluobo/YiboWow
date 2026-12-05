local Core = _G.YiboCore
local Relationships = {}
Core._private.friendRelationships = Relationships

local function ReadableString(value)
    return type(value) == "string" and not (issecretvalue and issecretvalue(value)) and value ~= ""
end

function Relationships:Describe(account, row)
    if row.titleFriend then
        local api = C_BattleNet.GetDefaultTitleWhisperTarget
        if api then
            local ok, name = pcall(api, account.bnetAccountID)
            if ok and ReadableString(name) then row.directName = name end
        end
    else
        local level = Enum.BattleNetFriendLevel
        local friendLevel = account.friendLevel
        row.battleNetFriend = account.isBattleTagFriend == true
            or (friendLevel ~= nil and (friendLevel == level.BattleTag or friendLevel == level.RealID))
        if not row.battleNetFriend then return end
        local tag = account.battleTag
        if ReadableString(tag) and tag:match("^.+#%d+$") then row.battleTag = tag:lower() end
    end
end

function Relationships:ReadLocalRuleset()
    local api = C_GameRules and C_GameRules.IsGameRuleActive
    local rules = Enum and Enum.GameRule
    if not (api and rules and rules.HardcoreRuleset and rules.RPRuleset and rules.PvPRuleset) then return end
    local function Read(rule)
        local ok, value = pcall(api, rule)
        if ok and not (issecretvalue and issecretvalue(value)) and type(value) == "boolean" then return value end
    end
    local hardcore, rp, pvp = Read(rules.HardcoreRuleset), Read(rules.RPRuleset), Read(rules.PvPRuleset)
    if hardcore == nil or rp == nil or pvp == nil then return end
    if hardcore then return "HARDCORE" end
    if rp then return pvp and "RP-PVP" or "RP" end
    return pvp and "PVP" or "PVE"
end
