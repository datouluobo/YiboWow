-- Expected Core baseline for the Mists target (real YiboCore_Mists.toc).
-- Update together with YiboCore/Docs/各客户端版本功能清单.md and Mists/Target.lua.
return {
    archiveFields = {
        "character.identity", "character.appearance", "character.level", "character.riding", "character.flight-permits", "character.item-level", "character.zone", "character.rested-xp", "character.resting",
        "character.pvp-rating", "character.specialization", "character.challenge-mode", "character.profession-primary", "character.profession-secondary",
        "character.archaeology", "character.fishing", "character.cooking", "character.first-aid",
    },
    domains = { "challenge-mode", "equipment", "identity", "location", "professions", "pvp-rating", "rested", "riding", "specialization" },
    professionSlots = { primary = 2, secondary = 4 },
    absentFields = {},
    dynamicSecondaryProfessions = false,
}
