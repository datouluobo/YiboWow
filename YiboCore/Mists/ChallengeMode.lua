local Core = _G.YiboCore
local DOMAIN = "challenge-mode"
if not Core._private.target.supported or not Core.Target:Has("dungeon.challenge-mode")
    or Core.DataDomains._definitions[DOMAIN] then return end

local domain = Core.DataDomains:Register(Core.NAME, {
    id = DOMAIN, version = 1,
    events = { CHALLENGE_MODE_MAPS_UPDATE = true },
    Collect = function(context)
        if context.reason ~= "CHALLENGE_MODE_MAPS_UPDATE" then return nil, "not-yet-scanned" end
        if not (C_ChallengeMode and C_ChallengeMode.GetMapTable and C_MythicPlus
            and C_MythicPlus.GetSeasonTimesForMap) then return nil, "unavailable" end
        local maps = C_ChallengeMode.GetMapTable()
        if not maps or #maps == 0 then return nil, "not-yet-scanned" end
        local completed = 0
        for _, mapID in ipairs(maps) do
            local best = C_MythicPlus.GetSeasonTimesForMap(mapID)
            if best and type(best.bestTime) == "number" and best.bestTime > 0 then completed = completed + 1 end
        end
        return { completed = completed, total = #maps }, "known"
    end,
})

local function Request()
    if C_MythicPlus and C_MythicPlus.RequestMapInfo then C_MythicPlus.RequestMapInfo() end
end
Core.Events:Register("PLAYER_ENTERING_WORLD", domain, Request)
Core.Events:Register("CHALLENGE_MODE_COMPLETED", domain, Request)
