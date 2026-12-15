local Core = _G.YiboCore
Core._private.secondaryProfessions = {
    { field = "character.archaeology", skillLine = 794, feature = "profession.archaeology", titleKey = "CORE.ARCHAEOLOGY", order = 70, defaultVisible = false },
    { field = "character.fishing", skillLine = 356, feature = "profession.fishing", titleKey = "CORE.FISHING", order = 80 },
    { field = "character.cooking", skillLine = 185, feature = "profession.cooking", titleKey = "CORE.COOKING", order = 90 },
}
-- Native slots keep secondary professions identifiable when skill-line IDs belong to an expansion.
Core._private.professionSlotIDs = { [3] = 794, [4] = 356, [5] = 185 }
