local Core = _G.YiboCore

function Core._private.ArchiveRaceAtlas(race, sex)
    if race == "scourge" then race = "undead" end
    return "raceicon-" .. race .. "-" .. sex
end

-- Secondary profession columns of this target. Each column is gated by a
-- target feature (Mists/Target.lua) and identified by its skill-line ID.
Core._private.secondaryProfessions = {
    { field = "character.archaeology", skillLine = 794, feature = "profession.archaeology", titleKey = "CORE.ARCHAEOLOGY", order = 70, defaultVisible = false },
    { field = "character.fishing", skillLine = 356, feature = "profession.fishing", titleKey = "CORE.FISHING", order = 80 },
    { field = "character.cooking", skillLine = 185, feature = "profession.cooking", titleKey = "CORE.COOKING", order = 90 },
    { field = "character.first-aid", skillLine = 129, feature = "profession.first-aid", titleKey = "CORE.FIRST_AID", order = 100 },
}
-- Legacy MoP profiles (no skillLineIDsAuthoritative) only know slot positions.
Core._private.professionSlotIDs = { [3] = 794, [4] = 356, [5] = 185, [6] = 129 }
