local Core = _G.YiboCore
-- Retail removed First Aid (8.0); archaeology is not declared until verified.
-- The Retail manifest does not load a professions domain yet, so these
-- columns stay absent until one exists.
Core._private.secondaryProfessions = {
    { field = "character.fishing", skillLine = 356, feature = "profession.fishing", titleKey = "CORE.FISHING", order = 80 },
    { field = "character.cooking", skillLine = 185, feature = "profession.cooking", titleKey = "CORE.COOKING", order = 90 },
}
Core._private.professionSlotIDs = {}
