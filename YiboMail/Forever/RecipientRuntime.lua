local Addon = _G.YiboMail
local Runtime = Addon.RecipientRuntime
local ReadLegacyFriends = Runtime.ReadFriends
local RequestLegacyFriends = Runtime.RequestFriends
local observedByAccount = {}
local friendFactions = {}

function Runtime:UsesTitleFriends()
    return Addon.Core.FriendPresence:UsesTitleFriends()
end

local function AddGame(names, factions, current, game)
    if game.name then
        local realm = game.realm
        if names then names[game.name] = realm and (game.name .. "-" .. realm) or game.name end
        local recipients = Addon.Recipients
        if current and ((realm and recipients:Key(realm) == recipients:Key(current.realm)) or (not realm and names)) then
            local faction = game.faction
            if faction then
                local address = recipients:Normalize(game.name, current.realm)
                if address then
                    local key = address:lower()
                    local previous = factions[key]
                    if previous == nil then factions[key] = faction elseif previous ~= faction then factions[key] = false end
                end
            end
        end
    end
end

local function ReadTitleFriends(friends, current)
    local accounts, entries, sources, factions = {}, {}, {}, {}
    for _, friend in ipairs(friends) do
        local names = friend.titleFriend and {} or nil
        for _, game in ipairs(friend.games) do AddGame(names, factions, current, game) end
        -- The App session replaces the WoW data after logout. Account IDs are used only for this session.
        if names and #friend.games == 0 then names = observedByAccount[friend.sessionID] end
        if names then
            accounts[friend.sessionID] = names
            for _, address in pairs(names) do
                if not sources[address] then entries[#entries + 1] = address end
                sources[address] = "title"
            end
        end
    end
    observedByAccount = accounts
    return entries, nil, sources, factions
end

function Runtime:GetFriendFaction(address)
    return friendFactions[address:lower()] or nil
end

function Runtime:UpdateFriendFactions(factions)
    factions = factions or {}
    local prior = friendFactions
    friendFactions = factions
    for key, value in pairs(prior) do if factions[key] ~= value then return true end end
    for key in pairs(factions) do if prior[key] == nil then return true end end
    return false
end

function Runtime:ReadFriends(readyEvent, current)
    if not self:UsesTitleFriends() then return ReadLegacyFriends(self, readyEvent) end
    local friends, reason = Addon.Core.FriendPresence:ReadFriends(readyEvent)
    if not friends then
        return nil, reason == "not-ready" and "UI.TEXT_0215" or reason == "unavailable" and "UI.TEXT_0221" or "UI.TEXT_0216"
    end
    return ReadTitleFriends(friends, current)
end

function Runtime:RequestFriends()
    if not self:UsesTitleFriends() then RequestLegacyFriends(self) end
end
