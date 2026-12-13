local _, NS = ...

-- MoP Classic can report the modern journal spell ID for Celestial Steed
-- while its supported tooltip record is keyed by the original spell ID.
-- Keep this client alias in runtime lookup without admitting the excluded
-- journal record into the player-facing catalogue. Read by Common/Catalog.lua.
NS.Target.spellIDAliases = {
    [1239372] = 75614,
}
