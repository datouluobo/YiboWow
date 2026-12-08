-- Expected Core baseline for the Retail target (real YiboCore_Mainline.toc).
-- Update together with YiboCore/Docs/各客户端版本功能清单.md and Retail/Target.lua.
-- Retail loads no professions/equipment/location domain yet, so only the
-- identity, level and rested columns exist.
return {
    archiveFields = { "character.identity", "character.appearance", "character.level", "character.rested-xp", "character.resting" },
    domains = { "identity", "rested" },
    professionSlots = { primary = 2, secondary = 3 },
    absentFields = { "character.archaeology", "character.first-aid" },
    dynamicSecondaryProfessions = false,
}
