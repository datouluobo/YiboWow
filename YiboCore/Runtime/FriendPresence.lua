local Core = _G.YiboCore
local Presence = {}
Core.FriendPresence = Presence

local function Ruleset(token)
    if not token then return end
    if token == Core:Text("FRIENDS.PRESENCE_NORMAL_ZHCN") then return "PVE" end
    token = token:upper()
    if token == "NORMAL" or token == "PVE" then return "PVE" end
    if token == "PVP" then return "PVP" end
end

function Presence:DescribeGame(game)
    -- Battle.net reports the remote Forever project as 18 even on clients without WOW_PROJECT_CAMELOT.
    if not (game and game.isOnline and game.clientProgram == "WoW" and game.wowProjectID == 18) then return end
    local realm = game.realmName ~= "" and game.realmName or nil
    local displayRealm = game.realmDisplayName
    local mode = game.richPresence and game.richPresence:match("^.-%s+%-%s+(.-)%s+%-%s+%S")
    local faction = game.factionName
    return { target = "Forever", name = game.characterName ~= "" and game.characterName or nil, realm = realm,
        faction = (faction == "Alliance" or faction == "Horde") and faction or nil,
        ruleset = Ruleset(mode) or Ruleset(displayRealm and displayRealm:match("(%S+)%s*$"))
            or Ruleset(realm and realm:match("(%S+)%s*$")) }
end

function Presence:UsesTitleFriends()
    return not not (C_BattleNet and C_BattleNet.AreTitleFriendsEnabled and C_BattleNet.AreTitleFriendsEnabled())
end

local function ReadFriends(allowEmpty)
    local count = BNGetNumFriends()
    if type(count) ~= "number" or (count == 0 and not allowEmpty) then return nil, "not-ready" end
    local rows = {}
    for index = 1, count do
        local friend = C_BattleNet.GetFriendAccountInfo(index)
        if not friend then return nil, "incomplete" end
        if friend.isFriend then
            local games = {}
            local primary = Presence:DescribeGame(friend.gameAccountInfo)
            if primary then games[#games + 1] = primary end
            for slot = 1, C_BattleNet.GetFriendNumGameAccounts(index) do
                local game = Presence:DescribeGame(C_BattleNet.GetFriendGameAccountInfo(index, slot))
                if game then games[#games + 1] = game end
            end
            rows[#rows + 1] = { sessionID = friend.bnetAccountID, titleFriend = friend.friendLevel == Enum.BattleNetFriendLevel.Title, games = games }
        end
    end
    if BNGetNumFriends() ~= count then return nil, "incomplete" end
    return rows
end

function Presence:ReadFriends(allowEmpty)
    if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo and C_BattleNet.GetFriendNumGameAccounts
        and C_BattleNet.GetFriendGameAccountInfo and Enum and Enum.BattleNetFriendLevel) then return nil, "unavailable" end
    local ok, rows, reason = pcall(ReadFriends, allowEmpty)
    if not ok then return nil, "incomplete" end
    return rows, reason
end

local function ReadPrimary(index)
    local api = C_BattleNet
    if api and api.GetFriendAccountInfo then
        local friend = api.GetFriendAccountInfo(index)
        if friend and friend.gameAccountInfo then return friend.gameAccountInfo end
    end
    if api and api.GetGameAccountInfoByID and BNGetFriendInfo then
        local _, _, _, _, _, gameAccountID = BNGetFriendInfo(index)
        if gameAccountID and gameAccountID ~= 0 then return api.GetGameAccountInfoByID(gameAccountID) end
    end
end

function Presence:ReadPrimary(index)
    local ok, game = pcall(ReadPrimary, index)
    if ok then return self:DescribeGame(game) end
end

Core.Capabilities:Register("friend-presence", 1)
