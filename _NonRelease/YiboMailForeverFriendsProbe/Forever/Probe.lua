if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return end
if SlashCmdList.YIBOMAILFOREVERFRIENDSPROBE then return end

local trackedID
local accountFields = { "isFriend", "isBattleTagFriend", "friendLevel", "lastOnlineTime", "appearOffline" }
local gameFields = { "isOnline", "isAppearOffline", "characterName", "clientProgram", "wowProjectID", "isInCurrentRegion", "realmName", "realmDisplayName", "realmID",
    "hasRealmInfo", "factionName", "areaName", "richPresence" }

local function Read(fn, ...)
    if not fn then return nil, "unavailable" end
    local ok, value, second = pcall(fn, ...)
    if not ok then return nil, "error" end
    return value, nil, second
end

local function Describe(label, info, fields, status)
    if not info then return label .. " = " .. (status or "nil") end
    local values = {}
    for _, field in ipairs(fields) do
        local value = info[field]
        values[#values + 1] = field .. "=" .. (type(value) == "string" and string.format("%q", value) or tostring(value))
    end
    return label .. " " .. table.concat(values, " ")
end

local function DescribeGame(label, game, status, checkSameRealm)
    local line = Describe(label, game, gameFields, status)
    if not game then return line end
    if game.clientProgram ~= "WoW" then return line .. " sameRealm=n/a" end
    if not game.gameAccountID or game.gameAccountID == 0 then return line .. " sameRealm=missingID" end
    local same, reason = Read(checkSameRealm, game.gameAccountID)
    return line .. " sameRealm=" .. (reason or tostring(same))
end

local function NameKey(name)
    return name and name:gsub("%s+", ""):lower()
end

local function DirectName(api, account)
    if not (Enum and Enum.BattleNetFriendLevel and account.friendLevel == Enum.BattleNetFriendLevel.Title) then return end
    local name, status = Read(api.GetDefaultTitleWhisperTarget, account.bnetAccountID)
    if issecretvalue and issecretvalue(name) then return nil, "secret" end
    if type(name) == "string" and name ~= "" and not name:find("#", 1, true) then return name end
    return nil, status
end

local function Sample(phase, name)
    local api = C_BattleNet or {}
    local legacy = C_FriendList or {}
    local version, build, _, interface = GetBuildInfo()
    local total, countStatus, onlineCount = Read(BNGetNumFriends)
    local titleEnabled, titleStatus = Read(api.AreTitleFriendsEnabled)
    local legacyEnabled, legacyStatus = Read(legacy.IsLegacyFriendSystemEnabled)
    local legacyCount, legacyCountStatus = Read(legacy.GetNumFriends)
    local lines = {
        string.format("%s %s  client=%s build=%s interface=%s project=%s", phase, date("%Y-%m-%d %H:%M:%S"), version, build, interface, WOW_PROJECT_ID),
        string.format("titleEnabled=%s legacyEnabled=%s legacyCount=%s bnTotal=%s bnOnline=%s", titleStatus or tostring(titleEnabled),
            legacyStatus or tostring(legacyEnabled), legacyCountStatus or tostring(legacyCount), countStatus or tostring(total), tostring(onlineCount)),
    }
    local rules, gameRules = Enum and Enum.GameRule or {}, C_GameRules or {}
    for _, field in ipairs({ "HardcoreRuleset", "RPRuleset", "PvPRuleset" }) do
        local active, status
        if rules[field] then active, status = Read(gameRules.IsGameRuleActive, rules[field]) end
        lines[#lines + 1] = field .. "=" .. (status or (issecretvalue and issecretvalue(active) and "secret") or tostring(active))
    end
    local wanted = NameKey(name)
    local matchCharacter = phase == "online"
    local matchBattleTag = phase == "offline" and wanted ~= nil
    local shortTag = matchBattleTag and not wanted:find("#", 1, true)
    local match
    local missingRows = 0
    for index = 1, total or 0 do
        local account = Read(api.GetFriendAccountInfo, index)
        if account then
            local direct, directStatus = DirectName(api, account)
            local selected = not wanted and account.bnetAccountID == trackedID
            if matchBattleTag then
                local tag = account.battleTag
                if shortTag and tag then tag = tag:match("^[^#]+") end
                selected = NameKey(tag) == wanted or NameKey(direct) == wanted
            end
            if matchCharacter or selected then
                local count, status = Read(api.GetFriendNumGameAccounts, index)
                local games, gameStatuses = {}, {}
                local found = selected or (account.gameAccountInfo and NameKey(account.gameAccountInfo.characterName) == wanted)
                for slot = 1, count or 0 do
                    local game, gameStatus = Read(api.GetFriendGameAccountInfo, index, slot)
                    games[slot], gameStatuses[slot] = game, gameStatus
                    if matchCharacter and game and NameKey(game.characterName) == wanted then found = true end
                end
                if found then
                    if match and account.bnetAccountID ~= match.account.bnetAccountID then
                        lines[#lines + 1] = matchBattleTag and "Multiple BattleTags match; enter the full BattleTag with #number."
                            or "Multiple friend accounts match; no account selected."
                        return lines
                    end
                    match = { account = account, count = count, status = status, games = games, gameStatuses = gameStatuses,
                        direct = direct, directStatus = directStatus }
                end
            end
        else
            missingRows = missingRows + 1
        end
    end
    if not match then
        lines[#lines + 1] = "Friend row not found; unreadable account rows=" .. missingRows
        if not wanted then
            local account, status = Read(api.GetAccountInfoByID, trackedID)
            lines[#lines + 1] = Describe("by ID", account, accountFields, status)
            lines[#lines + 1] = DescribeGame("by ID game", account and account.gameAccountInfo, status, api.IsGameAccountOnSameRealm)
        end
        return lines
    end
    if matchBattleTag then lines[#lines + 1] = NameKey(match.direct) == wanted and "matchedBy=DirectTitle" or "matchedBy=BattleTag" end
    lines[#lines + 1] = Describe("friend", match.account, accountFields)
    lines[#lines + 1] = "directTitle=" .. (match.direct and string.format("%q", match.direct) or match.directStatus or "nil")
    lines[#lines + 1] = DescribeGame("primary game", match.account.gameAccountInfo, nil, api.IsGameAccountOnSameRealm)
    lines[#lines + 1] = "gameCount=" .. (match.status or tostring(match.count))
    for slot = 1, match.count or 0 do
        lines[#lines + 1] = DescribeGame("game[" .. slot .. "]", match.games[slot], match.gameStatuses[slot], api.IsGameAccountOnSameRealm)
    end
    return lines, match.account.bnetAccountID
end

local function Print(lines)
    for _, line in ipairs(lines) do print("[YFF] " .. line:gsub("|", "||")) end
end

SLASH_YIBOMAILFOREVERFRIENDSPROBE1 = "/yff"
SlashCmdList.YIBOMAILFOREVERFRIENDSPROBE = function(input)
    local command, name = input:match("^%s*(%S+)%s*(.-)%s*$")
    local db = YiboMailForeverFriendsProbeDB or {}
    if command == "online" and name ~= "" then
        local lines, id = Sample(command, name)
        trackedID = id
        Print(lines)
        if id then
            db.online, db.offline = lines, nil
            YiboMailForeverFriendsProbeDB = db
        end
    elseif command == "offline" then
        if name == "" and not trackedID then
            print("[YFF] No friend tracked in this session. Use /yff offline <BattleTag>.")
            return
        end
        local lines, id = Sample(command, name ~= "" and name or nil)
        if id or name == "" then
            trackedID = id or trackedID
            db.offline = lines
            YiboMailForeverFriendsProbeDB = db
        end
        Print(lines)
    elseif command == "report" and (db.online or db.offline) then
        if db.online then Print(db.online) end
        if db.offline then Print(db.offline) end
    else
        print("[YFF] /yff online <full character name>  |  /yff offline [BattleTag or direct Title name]  |  /yff report")
    end
end
