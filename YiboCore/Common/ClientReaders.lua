local Core = _G.YiboCore
local function Pack(...) return { n = select("#", ...), ... } end
local function Text(value) return type(value) == "string" and value ~= "" end
local function Number(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end

-- Shared value validation; native functions are supplied by the target binding.
function Core._private.CreateClientReader(resolve, options)
    local function Read(key, ...)
        local callback = resolve(key)
        if type(callback) ~= "function" then return nil, "unavailable" end
        local result = Pack(pcall(callback, ...))
        if not result[1] then return nil, "error" end
        local secret = resolve("IsSecret")
        if type(secret) == "function" then
            for index = 2, result.n do
                local ok, hidden = pcall(secret, result[index])
                if not ok or hidden then return nil, "unavailable" end
            end
        end
        return result
    end
    local reader = {}
    function reader.ReadGUID()
        local result, state = Read("GUID", "player")
        if not result then return nil, state end
        if result[2] == nil or result[2] == "" then return nil, "not-yet-scanned" end
        if not Text(result[2]) then return nil, "error" end
        return result[2], "known"
    end
    function reader.ReadNameRealm()
        local name, state = Read("Name", "player")
        if not name then return nil, state end
        local realm, other = Read("Realm")
        if not realm then return nil, other end
        if not Text(name[2]) then return nil, "not-yet-scanned" end
        -- Forever (build 71139+) returns "" from GetRealmName: characters are
        -- region-unique and keyed by GUID. A realmless target reports the
        -- realm as nil instead of blocking the whole identity; other targets
        -- still wait for a realm.
        if not Text(realm[2]) then
            if not (options and options.realmOptional and realm[2] == "") then return nil, "not-yet-scanned" end
            return { name = name[2] }, "known"
        end
        return { name = name[2], realm = realm[2] }, "known"
    end
    function reader.ReadCharacter(levelAtEvent)
        local guid, guidState = reader.ReadGUID()
        if not guid and guidState ~= "not-yet-scanned" then return nil, guidState end
        local row, state = reader.ReadNameRealm()
        if not row then return nil, state end
        local class, classState = Read("Class", "player")
        local level = levelAtEvent
        if not Number(level) or level < 1 then
            local result, levelState = Read("Level", "player")
            if not result then return nil, levelState end
            level = result[2]
        end
        local now, timeState = Read("Time")
        if not class then return nil, classState end
        if not now then return nil, timeState end
        if not Text(class[3]) or not Number(level) or level < 1 then return nil, "not-yet-scanned" end
        if not Number(now[2]) then return nil, "error" end
        row.guid, row.class, row.level, row.observedAt = guid, class[3], level, now[2]
        return row, "known"
    end
    function reader.ReadIdentity(context)
        if Core._private.characterPending then return nil, "not-yet-scanned" end
        if options and options.directoryOnly then
            local row = context.character or {}
            if not Text(context.characterID) or not Text(row.name) or not Text(row.realm)
                or not Text(row.class) or not Number(row.level) or row.level < 1 then return nil, "not-yet-scanned" end
            local race = Read("Race", "player")
            local sex = Read("Sex", "player")
            local faction = Read("Faction", "player")
            local guild = Read("Guild", "player")
            return { id = context.characterID, name = row.name, realm = row.realm, class = row.class, level = row.level,
                race = race and race[2], raceFile = race and race[3], sex = sex and sex[2],
                faction = faction and faction[2], guild = guild and guild[2] }, "known"
        end
        local race, raceState = Read("Race", "player")
        local faction, factionState = Read("Faction", "player")
        local sex, sexState = Read("Sex", "player")
        if not race then return nil, raceState end
        if not faction then return nil, factionState end
        if not sex then return nil, sexState end
        if not Text(race[2]) or not Text(faction[2]) or not Number(sex[2]) then return nil, "not-yet-scanned" end
        local guild, guildState = Read("Guild", "player")
        local membership, memberState = Read("InGuild")
        if guildState == "error" or memberState == "error" then return nil, "error" end
        if not membership then return nil, memberState end
        if type(membership[2]) ~= "boolean" then return nil, "not-yet-scanned" end
        local guildName = guild and guild[2]
        if guildName ~= nil and not Text(guildName) then return nil, "error" end
        if membership[2] == false then guildName = nil
        elseif not guildName then return nil, guildState or "not-yet-scanned" end
        local row = context.character or {}
        -- Preserve v1 race/faction representation (the native first result).
        -- Class uses the native second result above; no boolean expression truncates returns.
        return { id = context.characterID, name = row.name, realm = row.realm, class = row.class,
            level = row.level, race = race[2], raceFile = race[3], faction = faction[2], sex = sex[2], guild = guildName }, "known"
    end
    -- The NPC the player is interacting with (merchant, trainer, bank, taxi,
    -- gossip) and the player's map position at that moment. Raw facts only:
    -- GUID classification belongs to Core.NPCLocations.
    function reader.ReadInteractionNPC()
        local guid, guidState = Read("GUID", "npc")
        if not guid then return nil, guidState end
        if not Text(guid[2]) then return nil, "not-yet-scanned" end
        local map, mapState = Read("Map", "player")
        if not map then return nil, mapState end
        if not Number(map[2]) or map[2] <= 0 then return nil, "not-yet-scanned" end
        local position, positionState = Read("MapPosition", map[2], "player")
        if not position then return nil, positionState end
        local vector, x, y = position[2], nil, nil
        if type(vector) == "table" then
            if type(vector.GetXY) == "function" then
                local ok, left, top = pcall(vector.GetXY, vector)
                if ok then x, y = left, top end
            else
                x, y = vector.x, vector.y
            end
        end
        if not Number(x) or not Number(y) or x < 0 or x > 1 or y < 0 or y > 1 or (x == 0 and y == 0) then
            return nil, "not-yet-scanned"
        end
        local name, now = Read("Name", "npc"), Read("Time")
        return { guid = guid[2], name = name and Text(name[2]) and name[2] or nil, uiMapID = map[2], x = x, y = y,
            observedAt = now and Number(now[2]) and now[2] or nil }, "known"
    end
    function reader.ReadLocation()
        local zone, zoneState = Read("Zone")
        local subZone, subState = Read("SubZone")
        local map, mapState = Read("Map", "player")
        if not zone then return nil, zoneState end
        if not subZone then return nil, subState end
        if not map then return nil, mapState end
        if not Text(zone[2]) or type(subZone[2]) ~= "string" or not Number(map[2]) or map[2] <= 0 then
            return nil, "not-yet-scanned"
        end
        return { zone = zone[2], subZone = subZone[2], mapID = map[2] }, "known"
    end
    -- Raw rested-XP facts for the current character. Optional facts (XP
    -- disabled, max level, zone, rested trait) are nil when the client lacks
    -- them; required facts fail the read instead of inventing values.
    function reader.ReadRested()
        local level, levelState = Read("Level", "player")
        local xp, xpState = Read("XP", "player")
        local xpMax, maxState = Read("XPMax", "player")
        local exhaustion, exhaustionState = Read("XPExhaustion")
        local resting, restingState = Read("IsResting")
        if not level then return nil, levelState end
        if not xp then return nil, xpState end
        if not xpMax then return nil, maxState end
        if not exhaustion then return nil, exhaustionState end
        if not resting then return nil, restingState end
        if not Number(level[2]) or level[2] < 1 or not Number(xp[2]) or xp[2] < 0
            or not Number(xpMax[2]) or xpMax[2] < 0 then return nil, "not-yet-scanned" end
        -- GetXPExhaustion() returns nil when the character has no rested XP.
        local rested = exhaustion[2]
        if rested == nil then rested = 0 end
        if not Number(rested) or rested < 0 then return nil, "error" end
        local row = { level = level[2], xp = xp[2], xpMax = xpMax[2], restedXP = rested,
            isResting = resting[2] and true or false }
        local disabled = Read("XPDisabled")
        if disabled then row.xpDisabled = disabled[2] and true or false end
        local maxLevel = Read("MaxLevel")
        if maxLevel and Number(maxLevel[2]) and maxLevel[2] >= 1 then
            row.maxLevel = maxLevel[2]
            if Text(maxLevel[3]) then row.maxLevelSource = maxLevel[3] end
        end
        local zone = Read("Zone")
        if zone and Text(zone[2]) then row.zone = zone[2] end
        local trait = Read("RestedTrait")
        if trait and Number(trait[2]) and trait[2] >= 0 then
            row.traitRank = trait[2]
            if Number(trait[3]) then row.traitMaxRanks = trait[3] end
        end
        return row, "known"
    end
    function reader.ReadRestedTent(now)
        local aura = Read("RestedTent", now)
        if not aura then return nil end
        local icon = aura[2]
        if icon == false then return false end
        if Number(icon) and icon > 0 then
            return icon, Number(aura[3]) and aura[3] or nil, Number(aura[4]) and aura[4] or nil
        end
    end
    return reader
end

-- Level cap from the first native source the target lists (function names, or
-- the MAX_PLAYER_LEVEL constant as the last resort). Never a hard-coded level.
-- Returns the cap and the source name, kept for client verification.
function Core._private.CreateMaxLevelReader(order)
    return function()
        for _, name in ipairs(order) do
            local value = _G[name]
            if type(value) == "function" then
                local ok, level = pcall(value)
                if ok and type(level) == "number" and level >= 1 then return level, name end
            elseif type(value) == "number" and value >= 1 then
                return value, name
            end
        end
        return nil
    end
end
