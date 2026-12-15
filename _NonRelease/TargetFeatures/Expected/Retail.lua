-- Expected Core baseline for the Retail target (real YiboCore_Mainline.toc).
-- Update together with YiboCore/Docs/各客户端版本功能清单.md and Retail/Target.lua.
return {
    archiveFields = { "character.identity", "character.appearance", "character.item-level", "character.level",
        "character.rested-xp", "character.resting", "character.zone", "character.specialization", "character.pvp-rating", "character.mythic-plus",
        "character.profession-primary", "character.profession-secondary", "character.archaeology", "character.fishing", "character.cooking" },
    domains = { "equipment", "identity", "location", "mythic-plus", "professions", "pvp-rating", "rested", "specialization" },
    professionSlots = { primary = 2, secondary = 3 },
    absentFields = { "character.first-aid" },
    dynamicSecondaryProfessions = false,
}
