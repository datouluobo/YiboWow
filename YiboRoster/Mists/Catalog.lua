local _, Addon = ...

-- Static catalog for the Mists (MoP) target. Stable ASCII IDs only; display
-- text goes through nameKey. Filled from known Mists of Pandaria 5.4 facts;
-- entries not yet checked in the target client carry verified = false, and
-- the engine never cites unverified entries in reasons.
--
-- Not yet verified against the Mists Classic client as a whole:
--   * race/class combinations (5.4 table, Pandaren selectable by either
--     faction after the starting zone): verified = false on PANDAREN only.
--   * spec solo tiers: author judgment, overridable in business settings.
--   * profession branches: Cataclysm removed the leatherworking and
--     blacksmithing specializations, so Mists models them without branches.
--     Engineering keeps gnomish / goblin. branchStructureVerified = false
--     until checked in the target client.

Addon.Catalogs = Addon.Catalogs or {}

local ALLIANCE, HORDE = "Alliance", "Horde"

Addon.Catalogs.Mists = {
    target = "Mists",
    buildLabelKey = "buildSpec",
    rules = { raceChangeForExisting = "paid" },
    factions = { ALLIANCE, HORDE },
    armorGroups = { "cloth", "leather", "mail", "plate" },
    branchStructureVerified = false,

    classes = {
        { id = "DEATHKNIGHT", nameKey = "classDeathKnight", armor = "plate" },
        { id = "DRUID", nameKey = "classDruid", armor = "leather" },
        { id = "HUNTER", nameKey = "classHunter", armor = "mail" },
        { id = "MAGE", nameKey = "classMage", armor = "cloth" },
        { id = "MONK", nameKey = "classMonk", armor = "leather" },
        { id = "PALADIN", nameKey = "classPaladin", armor = "plate" },
        { id = "PRIEST", nameKey = "classPriest", armor = "cloth" },
        { id = "ROGUE", nameKey = "classRogue", armor = "leather" },
        { id = "SHAMAN", nameKey = "classShaman", armor = "mail" },
        { id = "WARLOCK", nameKey = "classWarlock", armor = "cloth" },
        { id = "WARRIOR", nameKey = "classWarrior", armor = "plate" },
    },

    races = {
        { id = "HUMAN", nameKey = "raceHuman", factions = { ALLIANCE },
            classes = { "DEATHKNIGHT", "HUNTER", "MAGE", "MONK", "PALADIN", "PRIEST", "ROGUE", "WARLOCK", "WARRIOR" } },
        { id = "DWARF", nameKey = "raceDwarf", factions = { ALLIANCE },
            classes = { "DEATHKNIGHT", "HUNTER", "MAGE", "MONK", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" } },
        { id = "NIGHTELF", nameKey = "raceNightElf", factions = { ALLIANCE },
            classes = { "DEATHKNIGHT", "DRUID", "HUNTER", "MAGE", "MONK", "PRIEST", "ROGUE", "WARRIOR" } },
        { id = "GNOME", nameKey = "raceGnome", factions = { ALLIANCE },
            classes = { "DEATHKNIGHT", "MAGE", "MONK", "PRIEST", "ROGUE", "WARLOCK", "WARRIOR" } },
        { id = "DRAENEI", nameKey = "raceDraenei", factions = { ALLIANCE },
            classes = { "DEATHKNIGHT", "HUNTER", "MAGE", "MONK", "PALADIN", "PRIEST", "SHAMAN", "WARRIOR" } },
        { id = "WORGEN", nameKey = "raceWorgen", factions = { ALLIANCE },
            classes = { "DEATHKNIGHT", "DRUID", "HUNTER", "MAGE", "PRIEST", "ROGUE", "WARLOCK", "WARRIOR" } },
        { id = "PANDAREN", nameKey = "racePandaren", factions = { ALLIANCE, HORDE }, verified = false,
            classes = { "HUNTER", "MAGE", "MONK", "PRIEST", "ROGUE", "SHAMAN", "WARRIOR" } },
        { id = "ORC", nameKey = "raceOrc", factions = { HORDE },
            classes = { "DEATHKNIGHT", "HUNTER", "MAGE", "MONK", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" } },
        { id = "SCOURGE", nameKey = "raceUndead", factions = { HORDE },
            classes = { "DEATHKNIGHT", "HUNTER", "MAGE", "MONK", "PRIEST", "ROGUE", "WARLOCK", "WARRIOR" } },
        { id = "TAUREN", nameKey = "raceTauren", factions = { HORDE },
            classes = { "DEATHKNIGHT", "DRUID", "HUNTER", "MONK", "PALADIN", "PRIEST", "SHAMAN", "WARRIOR" } },
        { id = "TROLL", nameKey = "raceTroll", factions = { HORDE },
            classes = { "DEATHKNIGHT", "DRUID", "HUNTER", "MAGE", "MONK", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" } },
        { id = "BLOODELF", nameKey = "raceBloodElf", factions = { HORDE },
            classes = { "DEATHKNIGHT", "HUNTER", "MAGE", "MONK", "PALADIN", "PRIEST", "ROGUE", "WARLOCK", "WARRIOR" } },
        { id = "GOBLIN", nameKey = "raceGoblin", factions = { HORDE },
            classes = { "DEATHKNIGHT", "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" } },
    },

    -- Native specializations. solo tiers are author judgment (0 none, 1 dailies,
    -- 2 elites and old-dungeon bosses), overridable in business settings.
    builds = {
        { id = "DEATHKNIGHT.blood", class = "DEATHKNIGHT", nameKey = "buildDeathKnightBlood", role = "tank", solo = 2, armor = "plate" },
        { id = "DEATHKNIGHT.frost", class = "DEATHKNIGHT", nameKey = "buildDeathKnightFrost", role = "dps", solo = 1, armor = "plate" },
        { id = "DEATHKNIGHT.unholy", class = "DEATHKNIGHT", nameKey = "buildDeathKnightUnholy", role = "dps", solo = 2, armor = "plate" },

        { id = "DRUID.balance", class = "DRUID", nameKey = "buildDruidBalance", role = "dps", solo = 1, armor = "leather" },
        { id = "DRUID.feral", class = "DRUID", nameKey = "buildDruidFeral", role = "dps", solo = 1, armor = "leather" },
        { id = "DRUID.guardian", class = "DRUID", nameKey = "buildDruidGuardian", role = "tank", solo = 2, armor = "leather" },
        { id = "DRUID.restoration", class = "DRUID", nameKey = "buildDruidRestoration", role = "healer", solo = 0, armor = "leather" },

        { id = "HUNTER.beastMastery", class = "HUNTER", nameKey = "buildHunterBeastMastery", role = "dps", solo = 2, armor = "mail" },
        { id = "HUNTER.marksmanship", class = "HUNTER", nameKey = "buildHunterMarksmanship", role = "dps", solo = 1, armor = "mail" },
        { id = "HUNTER.survival", class = "HUNTER", nameKey = "buildHunterSurvival", role = "dps", solo = 1, armor = "mail" },

        { id = "MAGE.arcane", class = "MAGE", nameKey = "buildMageArcane", role = "dps", solo = 1, armor = "cloth" },
        { id = "MAGE.fire", class = "MAGE", nameKey = "buildMageFire", role = "dps", solo = 1, armor = "cloth" },
        { id = "MAGE.frost", class = "MAGE", nameKey = "buildMageFrost", role = "dps", solo = 2, armor = "cloth" },

        { id = "MONK.brewmaster", class = "MONK", nameKey = "buildMonkBrewmaster", role = "tank", solo = 2, armor = "leather" },
        { id = "MONK.mistweaver", class = "MONK", nameKey = "buildMonkMistweaver", role = "healer", solo = 0, armor = "leather" },
        { id = "MONK.windwalker", class = "MONK", nameKey = "buildMonkWindwalker", role = "dps", solo = 1, armor = "leather" },

        { id = "PALADIN.holy", class = "PALADIN", nameKey = "buildPaladinHoly", role = "healer", solo = 0, armor = "plate" },
        { id = "PALADIN.protection", class = "PALADIN", nameKey = "buildPaladinProtection", role = "tank", solo = 2, armor = "plate" },
        { id = "PALADIN.retribution", class = "PALADIN", nameKey = "buildPaladinRetribution", role = "dps", solo = 1, armor = "plate" },

        { id = "PRIEST.discipline", class = "PRIEST", nameKey = "buildPriestDiscipline", role = "healer", solo = 0, armor = "cloth" },
        { id = "PRIEST.holy", class = "PRIEST", nameKey = "buildPriestHoly", role = "healer", solo = 0, armor = "cloth" },
        { id = "PRIEST.shadow", class = "PRIEST", nameKey = "buildPriestShadow", role = "dps", solo = 1, armor = "cloth" },

        { id = "ROGUE.assassination", class = "ROGUE", nameKey = "buildRogueAssassination", role = "dps", solo = 1, armor = "leather" },
        { id = "ROGUE.combat", class = "ROGUE", nameKey = "buildRogueCombat", role = "dps", solo = 1, armor = "leather" },
        { id = "ROGUE.subtlety", class = "ROGUE", nameKey = "buildRogueSubtlety", role = "dps", solo = 1, armor = "leather" },

        { id = "SHAMAN.elemental", class = "SHAMAN", nameKey = "buildShamanElemental", role = "dps", solo = 1, armor = "mail" },
        { id = "SHAMAN.enhancement", class = "SHAMAN", nameKey = "buildShamanEnhancement", role = "dps", solo = 1, armor = "mail" },
        { id = "SHAMAN.restoration", class = "SHAMAN", nameKey = "buildShamanRestoration", role = "healer", solo = 0, armor = "mail" },

        { id = "WARLOCK.affliction", class = "WARLOCK", nameKey = "buildWarlockAffliction", role = "dps", solo = 2, armor = "cloth" },
        { id = "WARLOCK.demonology", class = "WARLOCK", nameKey = "buildWarlockDemonology", role = "dps", solo = 2, armor = "cloth" },
        { id = "WARLOCK.destruction", class = "WARLOCK", nameKey = "buildWarlockDestruction", role = "dps", solo = 1, armor = "cloth" },

        { id = "WARRIOR.arms", class = "WARRIOR", nameKey = "buildWarriorArms", role = "dps", solo = 1, armor = "plate" },
        { id = "WARRIOR.fury", class = "WARRIOR", nameKey = "buildWarriorFury", role = "dps", solo = 1, armor = "plate" },
        { id = "WARRIOR.protection", class = "WARRIOR", nameKey = "buildWarriorProtection", role = "tank", solo = 2, armor = "plate" },
    },

    professions = {
        { id = "alchemy", nameKey = "profAlchemy" },
        { id = "blacksmithing", nameKey = "profBlacksmithing" },
        { id = "enchanting", nameKey = "profEnchanting" },
        { id = "engineering", nameKey = "profEngineering", children = {
            { id = "engineering.gnomish", nameKey = "profEngineeringGnomish", verified = false },
            { id = "engineering.goblin", nameKey = "profEngineeringGoblin", verified = false },
        } },
        { id = "inscription", nameKey = "profInscription" },
        { id = "jewelcrafting", nameKey = "profJewelcrafting" },
        { id = "leatherworking", nameKey = "profLeatherworking" },
        { id = "tailoring", nameKey = "profTailoring" },
        { id = "herbalism", nameKey = "profHerbalism", gathering = true },
        { id = "mining", nameKey = "profMining", gathering = true },
        { id = "skinning", nameKey = "profSkinning", gathering = true },
    },

    feeds = {
        { from = "mining", to = "engineering" },
        { from = "mining", to = "blacksmithing" },
        { from = "mining", to = "jewelcrafting" },
        { from = "skinning", to = "leatherworking" },
        { from = "herbalism", to = "alchemy" },
        { from = "herbalism", to = "inscription" },
    },

    -- No key items recorded for Mists yet; reason templates that need item
    -- facts stay silent until entries are verified in the target client.
    items = {},
}
