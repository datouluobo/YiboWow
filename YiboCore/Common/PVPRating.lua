local Core = _G.YiboCore
local FEATURE = "pvp.season-rating"
local DOMAIN = "pvp-rating"
local TITLE = "ARCHIVE.PVP_RATING"

local function IsRating(value)
    return (not issecretvalue or not issecretvalue(value))
        and type(value) == "number" and value >= 0 and value % 1 == 0
end

function Core._private.RegisterPVPRating(modes, readSeason, readRating, requestRatedInfo, refreshOnSpecChange)
    if not Core._private.target.supported or not Core.Target:Has(FEATURE)
        or Core.DataDomains._definitions[DOMAIN] then return end

    local function CurrentSeason()
        local season = readSeason and readSeason()
        if IsRating(season) and season > 0 then return season end
    end

    local domain = assert(Core.DataDomains:Register(Core.NAME, {
        id = DOMAIN, version = 1,
        events = { PVP_RATED_STATS_UPDATE = true },
        Collect = function(context)
            if context.reason ~= "PVP_RATED_STATS_UPDATE" then return nil, "not-yet-scanned" end
            if not readRating then return nil, "unavailable" end
            local season = CurrentSeason()
            if not season then return nil, "not-yet-scanned" end
            local ratings = {}
            for _, mode in ipairs(modes) do
                local rating = readRating(mode.bracket)
                if IsRating(rating) then ratings[mode.id] = rating end
            end
            if not next(ratings) then return nil, "not-yet-scanned" end
            return { season = season, ratings = ratings }, "known"
        end,
    }))

    local function RatingLine(data, mode)
        local rating = data.ratings[mode.id]
        return Core:Text("ARCHIVE.PVP_RATING_SCORE", Core:Text(mode.label), IsRating(rating) and tostring(rating) or "—")
    end

    local function RatingLines(data)
        local lines = {}
        for index, mode in ipairs(modes) do lines[index] = RatingLine(data, mode) end
        return lines
    end

    local function RatingSettings()
        return Core.AccountView._internal.ArchiveSettings()
    end
    local function SelectedMode()
        local settings = Core.AccountView._internal.Settings().characterArchive
        local selected = type(settings) == "table" and settings.pvpMode or "3v3"
        local default
        for _, mode in ipairs(modes) do
            if mode.id == selected then return mode end
            if mode.id == "3v3" then default = mode end
        end
        return default or modes[1]
    end
    Core._private.ArchiveRatingModes = {
        options = modes,
        Get = function() return SelectedMode().id end,
        Set = function(value) RatingSettings().preferences.pvpMode = value end,
    }

    local field = assert(Core.Fields:Register(Core.NAME, {
        id = "character.pvp-rating", consumer = "character-archive", domain = DOMAIN, requires = FEATURE,
        title = Core:Text(TITLE), order = 49, defaultVisible = true, defaultPreviewVisible = false,
        Read = function(_, data)
            if data and type(data.ratings) == "table" and data.season and data.season == CurrentSeason() then
                return data
            end
        end,
        Format = function(data)
            return data and RatingLine(data, SelectedMode()) or "—"
        end,
        GetTooltip = RatingLines,
    }))
    Core.Locale:BindText(field, "title", TITLE)

    local function Request()
        if requestRatedInfo then requestRatedInfo() end
    end
    Core.Events:Register("PLAYER_ENTERING_WORLD", domain, Request)
    Core.Events:Register("ARENA_SEASON_WORLD_STATE", domain, function()
        Request()
        Core.AccountView:NotifyPageChanged("characters")
    end)
    if refreshOnSpecChange then Core.Events:Register("PLAYER_SPECIALIZATION_CHANGED", domain, Request) end
end
