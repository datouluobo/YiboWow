local Addon = _G.YiboMail
local Runtime = Addon.RecipientRuntime
local Recipients = Addon.Recipients
local LegacyAddressKey = Recipients.Key
local friendFactions = {}
Runtime.usesLiveFriends = true
Runtime.RequestFriends = nil

local function FullName(value)
    if type(value) ~= "string" or value:find("[|%c]") then return end
    -- Older Forever contacts and rules can carry a former realm suffix.
    local name = value:match("^[^-]+")
    name = name and name:match("^%s*(.-)%s*$")
    if name ~= "" then return name end
end

function Recipients:Normalize(value)
    local name = FullName(value)
    if not name then return nil, Addon:T("RECIPIENT.INVALID_FULL_NAME") end
    return name, nil, name
end

function Recipients:Key(value)
    local name = FullName(value)
    return name and name:gsub(" +", " "):lower() or ""
end

function Runtime:MigrateRecipientKeys(db)
    if db.foreverFullNameKeys then return end
    local keys = {}
    local function Remember(address)
        local key = Recipients:Key(address)
        if key == "" then return end
        local old = LegacyAddressKey(Recipients, address)
        local prior = keys[old]
        if prior == nil or prior == key then keys[old] = key else keys[old] = false end
    end
    -- Old keys discarded name boundaries. Recover them only from saved addresses.
    local rules = type(db.sendRules) == "table" and db.sendRules or {}
    for _, entries in ipairs({ db.contacts, db.recentRecipients, db.quickRecipients, rules }) do
        for _, entry in pairs(entries) do if type(entry) == "table" then Remember(entry.address or entry.recipient) end end
    end
    for old, key in pairs(keys) do
        if key then
            if db.recipientFactions[key] == nil then db.recipientFactions[key] = db.recipientFactions[old] end
            if type(db.sendRecipientDisabled) == "table" and db.sendRecipientDisabled[old] then db.sendRecipientDisabled[key] = true end
        end
    end
    db.foreverFullNameKeys = true
end

local function ReadFriendCandidates(friends, current, localRuleset)
    local entries, factions, sources = {}, {}, {}
    local previous = Addon.db.foreverBattleNetCharacters or {}
    local knownAccounts, allAccountsIdentified = {}, true
    local function Add(address, faction, source)
        local key = Recipients:Key(address)
        if key == "" then return end
        entries[key] = address
        if sources[key] ~= "title" then sources[key] = source end
        if faction then
            local prior = factions[key]
            if prior == nil then factions[key] = faction
            elseif prior ~= faction then factions[key] = false end
        end
    end
    for _, friend in ipairs(friends) do
        if friend.titleFriend then
            local direct = friend.directName and not friend.directName:find("#", 1, true) and FullName(friend.directName)
            if direct then Add(direct, nil, "title") end
            for _, game in ipairs(friend.games) do
                local address = FullName(game.name)
                if address then Add(address, game.faction, "title") end
            end
        elseif friend.battleTag then
            local characters = previous[friend.battleTag] or {}
            knownAccounts[friend.battleTag] = characters
            for _, game in ipairs(friend.games) do
                local address = FullName(game.name)
                if address and game.sameRegion == true and game.ruleset and game.faction then
                    characters[Recipients:Key(address)] = { name = address, ruleset = game.ruleset, faction = game.faction }
                end
            end
            if current and localRuleset then
                for _, character in pairs(characters) do
                    if character.ruleset == localRuleset and character.faction == current.faction then
                        Add(character.name, character.faction, "bnet")
                    end
                end
            end
        elseif friend.battleNetFriend then
            allAccountsIdentified = false
        end
    end
    if allAccountsIdentified then
        Addon.db.foreverBattleNetCharacters = knownAccounts
    else
        for tag, characters in pairs(knownAccounts) do previous[tag] = characters end
        Addon.db.foreverBattleNetCharacters = previous
    end
    return entries, nil, factions, sources
end

function Runtime:GetFriendFaction(address)
    return friendFactions[Recipients:Key(address)] or nil
end

function Runtime:UpdateFriendFactions(factions)
    factions = factions or {}
    local prior = friendFactions
    friendFactions = factions
    for key, value in pairs(prior) do if factions[key] ~= value then return true end end
    for key in pairs(factions) do if prior[key] == nil then return true end end
    return false
end

function Runtime:ReadFriends(readyEvent, disconnected)
    if disconnected then return nil, "UI.TEXT_0215" end
    local presence = Addon.Core.FriendPresence
    local friends, reason = presence:ReadRelationships(readyEvent)
    if not friends then
        local status = reason == "not-ready" and "UI.TEXT_0215" or reason == "unavailable" and "UI.TEXT_0221" or "UI.TEXT_0216"
        return nil, status
    end
    return ReadFriendCandidates(friends, Recipients:Current(), presence:ReadLocalRuleset())
end
