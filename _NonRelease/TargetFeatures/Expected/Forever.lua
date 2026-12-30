-- Expected Core baseline for the Forever target (real YiboCore_Forever.toc).
-- Update together with YiboCore/Docs/各客户端版本功能清单.md and Forever/Target.lua.
return {
    archiveFields = {
        "character.identity", "character.appearance", "character.level", "character.riding", "character.item-level", "character.pvp-rank",
        "character.zone", "character.rested-xp", "character.resting", "character.time-played",
        "character.profession-primary", "character.profession-secondary",
        "character.fishing", "character.cooking", "character.first-aid",
    },
    domains = { "archive-buffs", "equipment", "identity", "location", "professions", "pvp-rank", "rested", "riding", "time-played" },
    professionSlots = { primary = 2, secondary = 5 },
    absentFields = { "character.archaeology" },
    -- Secondary profession columns from captured data (extra native slots).
    dynamicSecondaryProfessions = true,
}
