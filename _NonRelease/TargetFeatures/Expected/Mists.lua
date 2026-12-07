-- Expected Core baseline for the Mists target (real YiboCore_Mists.toc).
-- Update together with YiboCore/Docs/各客户端版本功能清单.md and Mists/Target.lua.
return {
    archiveFields = {
        "character.identity", "character.level", "character.item-level", "character.zone", "character.rested-xp", "character.resting",
        "character.profession-primary", "character.profession-secondary",
        "character.archaeology", "character.fishing", "character.cooking", "character.first-aid",
    },
    domains = { "equipment", "identity", "location", "professions", "rested", "specialization" },
    professionSlots = { primary = 2, secondary = 4 },
    absentFields = {},
    dynamicSecondaryProfessions = false,
}
