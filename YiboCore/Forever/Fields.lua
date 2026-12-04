local Core = _G.YiboCore
-- Secondary profession columns known on this target (Forever has no
-- archaeology). The native page has five secondary slots; professions beyond
-- this list are discovered from captured skill-line IDs at runtime.
Core._private.secondaryProfessions = {
    { field = "character.fishing", skillLine = 356, feature = "profession.fishing", titleKey = "CORE.FISHING", order = 80 },
    { field = "character.cooking", skillLine = 185, feature = "profession.cooking", titleKey = "CORE.COOKING", order = 90 },
    { field = "character.first-aid", skillLine = 129, feature = "profession.first-aid", titleKey = "CORE.FIRST_AID", order = 100 },
}
-- This target's professions use authoritative skillLineID, not historical slot meanings.
Core._private.professionSlotIDs = {}
