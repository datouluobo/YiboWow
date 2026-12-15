local Core = _G.YiboCore
local FEATURE = "pvp.season-rank"
local DOMAIN = "pvp-rank"
local RANK_FACTION_ID = 2800

if not Core._private.target.supported or not Core.Target:Has(FEATURE)
    or Core.DataDomains._definitions[DOMAIN] then return end

local function ReadSeason()
    local season = GetCurrentArenaSeason and GetCurrentArenaSeason()
    if type(season) == "number" and season > 0 then return season end
end

Core.DataDomains:Register(Core.NAME, {
    id = DOMAIN, version = 1,
    events = {
        PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true,
        UPDATE_FACTION = true, MAJOR_FACTION_RENOWN_LEVEL_CHANGED = true,
    },
    Collect = function()
        local readProgression = C_MajorFactions and C_MajorFactions.GetMajorFactionProgressionInfo
        if not readProgression then return nil, "unavailable" end
        local progression = readProgression(RANK_FACTION_ID)
        local rank = progression and progression.renownLevel
        if type(rank) ~= "number" or rank < 0 or rank % 1 ~= 0 then
            return nil, "not-yet-scanned"
        end
        return {
            rank = rank, season = ReadSeason(),
            faction = UnitFactionGroup and UnitFactionGroup("player"),
            sex = UnitSex and UnitSex("player"),
            points = progression.renownReputationEarned,
            threshold = progression.renownLevelThreshold,
        }, "known"
    end,
})

local titleKey = "ARCHIVE.PVP_RANK"
local field = assert(Core.Fields:Register(Core.NAME, {
    id = "character.pvp-rank", consumer = "character-archive", domain = DOMAIN, requires = FEATURE,
    title = Core:Text(titleKey), order = 49,
    defaultVisible = true, defaultPreviewVisible = false,
    Read = function(_, data)
        if not data or type(data.rank) ~= "number" then return end
        local season = data.season and ReadSeason()
        if season and season ~= data.season then return end
        return data
    end,
    Format = function(data)
        if not data then return "—" end
        if data.rank == 0 then return Core:Text("ARCHIVE.PVP_UNRANKED") end
        local rankOne = Enum and Enum.PvPRanks and Enum.PvPRanks.Rank_1
        if GetText and rankOne and (data.faction == "Alliance" or data.faction == "Horde") then
            local key = string.format("PVP_RANK_%d_%d", rankOne + data.rank - 1, data.faction == "Alliance" and 1 or 0)
            local name = GetText(key, data.sex or 2)
            if name and name ~= "" and name ~= key then
                return Core:Text("ARCHIVE.PVP_RANK_WITH_NAME", data.rank, name)
            end
        end
        return Core:Text("ARCHIVE.PVP_RANK_NUMBER", data.rank)
    end,
    GetTooltip = function(data)
        if type(data.points) == "number" and data.points >= 0
            and type(data.threshold) == "number" and data.threshold > 0 then
            return { Core:Text("ARCHIVE.PVP_NEXT_RANK", data.points, data.threshold) }
        end
    end,
}))
Core.Locale:BindText(field, "title", titleKey)
