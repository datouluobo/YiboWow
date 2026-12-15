-- Run from the workspace root against the real target manifests.
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local FIELD = "character.pvp-rating"
local DOMAIN = "pvp-rating"

local function Start(target, locale, state, saved, project)
    local env, core, fire, flush, load = Boot(target, saved, project, function(e)
        e.GetLocale = function() return locale end
        e.GetCurrentArenaSeason = function() return state.season end
        e.RequestRatedInfo = function() state.requests = state.requests + 1 end
        e.GetPersonalRatedInfo = function(bracket)
            state.reads[#state.reads + 1] = bracket
            return state.ratings[bracket], 2900 -- season best differs from the current rating
        end
    end)
    fire("ADDON_LOADED")
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD", true, false)
    flush()
    return env, core, fire, load
end

local function Display(core, character)
    return core.Fields:FormatValue(character or core.Characters:GetCurrent(), assert(core.Fields._definitions[FIELD]))
end

local function State()
    return { season = 13, requests = 0, reads = {}, ratings = {
        [1] = 0, [2] = 1780, [3] = 1500, [4] = 1670, [7] = 1830, [9] = 1910,
    } }
end

for _, target in ipairs({ "Mists", "Retail" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do
        local state = State()
        local _, core, fire, load = Start(target, locale, state)
        local field = assert(core.Fields._definitions[FIELD])
        assert(field.defaultVisible and not field.defaultPreviewVisible)
        assert(state.requests == 1 and #state.reads == 0 and Display(core) == "—")

        fire("PVP_RATED_STATS_UPDATE")
        local expected = target == "Mists" and "1,2,3,4" or "1,2,4,7,9"
        assert(table.concat(state.reads, ",") == expected)
        local text, ratings = Display(core)
        assert(text == "3v3 1780")
        assert(not text:find("2900", 1, true))
        local tips = field.GetTooltip(ratings)
        assert(tips[1] == "2v2 0")
        local rbg = (locale == "zhCN" and "评级战场" or "RBG") .. " 1670"
        if target == "Mists" then
            assert(#tips == 4 and tips[3] == "5v5 1500" and tips[4] == rbg)
        else
            assert(#tips == 5 and tips[3] == rbg)
            assert(tips[4] == (locale == "zhCN" and "单排轮斗 1830" or "Solo Shuffle 1830"))
            assert(tips[5] == (locale == "zhCN" and "战场闪电战 1910" or "Blitz 1910"))
        end

        local offline = core.Characters:GetCurrent()
        state.ratings[2] = 1520
        state.ratings[4] = nil
        fire("PVP_RATED_STATS_UPDATE")
        assert(Display(core):find("3v3 1520", 1, true))
        core._private.ArchiveRatingModes.Set("rbg")
        assert(Display(core) == (locale == "zhCN" and "评级战场" or "RBG") .. " —")
        core._private.ArchiveRatingModes.Set("3v3")
        assert(Display(core, offline) == text)
        state.ratings = {}
        fire("PVP_RATED_STATS_UPDATE")
        assert(Display(core):find("3v3 1520", 1, true), "an empty response preserves the last snapshot")

        local saved = core.Defaults:Copy(core.Database:GetDB())
        local _, reloaded = Start(target, locale, state, saved)
        assert(Display(reloaded) == Display(core))
        local requests = state.requests
        load("YiboCore/" .. target .. "/PVPRating.lua")
        fire("PLAYER_SPECIALIZATION_CHANGED")
        assert(state.requests == requests + (target == "Retail" and 1 or 0))

        state.season = 0
        fire("ARENA_SEASON_WORLD_STATE")
        assert(Display(core) == "—" and Display(core, offline) == "—")
        state.season = 14
        fire("ARENA_SEASON_WORLD_STATE")
        assert(Display(core) == "—" and Display(reloaded) == "—")
        state.ratings[2] = 935
        fire("PVP_RATED_STATS_UPDATE")
        assert(Display(core):find("3v3 935", 1, true))
        assert(core.DataDomains:Get(core.Characters:GetCurrentID(), DOMAIN).data.season == 14)
    end

    local state = State()
    local _, wrong, fire = Start(target, "enUS", state, nil, 18)
    fire("PVP_RATED_STATS_UPDATE")
    assert(not wrong:IsInitialized() and not wrong.Fields._definitions[FIELD])
    assert(state.requests == 0 and #state.reads == 0)
end

local state = State()
local _, forever, fire = Start("Forever", "zhCN", state)
fire("PVP_RATED_STATS_UPDATE")
assert(forever.Fields._definitions["character.pvp-rank"] and not forever.Fields._definitions[FIELD])
assert(state.requests == 0 and #state.reads == 0)
print("PASS PvP rating archive: Mists and Retail, both languages, offline snapshots and season rollover")
