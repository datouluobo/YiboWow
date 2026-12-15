local Core = _G.YiboCore
if not Core._private.target.supported or not Core.Target:Has("dungeon.mythic-plus")
    or Core.DataDomains._definitions["mythic-plus"] then return end

local function ReadSeason()
    local season = C_MythicPlus and C_MythicPlus.GetCurrentSeason and C_MythicPlus.GetCurrentSeason()
    if type(season) == "number" and season > 0 then return season end
end

Core.DataDomains:Register(Core.NAME, {
    id = "mythic-plus", version = 1,
    events = { PLAYER_ENTERING_WORLD = true, CHALLENGE_MODE_MAPS_UPDATE = true,
        CHALLENGE_MODE_COMPLETED_REWARDS = true, MYTHIC_PLUS_CURRENT_AFFIX_UPDATE = true },
    Collect = function()
        local season = ReadSeason()
        local score = C_ChallengeMode and C_ChallengeMode.GetOverallDungeonScore
            and C_ChallengeMode.GetOverallDungeonScore()
        if not season or type(score) ~= "number" or score < 0 or score >= math.huge or score ~= score then
            return nil, "not-yet-scanned"
        end
        return { season = season, score = score }, "known"
    end,
})

function Core._private.ReadArchiveMythicPlus(_, data)
    if data and data.season and data.season == ReadSeason() then return data.score end
end
