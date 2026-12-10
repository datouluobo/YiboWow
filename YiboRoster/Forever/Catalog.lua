local _, Addon = ...

-- Static catalog for the Forever (无限服) target. Stable ASCII IDs only; all
-- display text is referenced through nameKey (locale resources come later).
--
-- verified = false marks entries that are not confirmed by the client or a
-- reliable source. The engine never cites unverified entries in reasons.
--
-- Sources:
--   race/class combinations: https://wow.blizzard.cn/news/24304075/index.html
--   professions:             https://wow.blizzard.cn/news/24315280/index.html
--   leatherworking branches: https://www.warcrafttavern.com/forever/guides/leatherworking-specializations/
--   items: see each item entry.

Addon.Catalogs = Addon.Catalogs or {}

local ALLIANCE, HORDE = "Alliance", "Horde"

Addon.Catalogs.Forever = {
    target = "Forever",
    buildLabelKey = "buildTalent",
    rules = { raceChangeForExisting = false },
    factions = { ALLIANCE, HORDE },
    armorGroups = { "cloth", "leather", "mail", "plate" },

    classes = {
        { id = "DRUID", nameKey = "classDruid", armor = "leather" },
        { id = "HUNTER", nameKey = "classHunter", armor = "mail" },
        { id = "MAGE", nameKey = "classMage", armor = "cloth" },
        { id = "PALADIN", nameKey = "classPaladin", armor = "plate" },
        { id = "PRIEST", nameKey = "classPriest", armor = "cloth" },
        { id = "ROGUE", nameKey = "classRogue", armor = "leather" },
        { id = "SHAMAN", nameKey = "classShaman", armor = "mail" },
        { id = "WARLOCK", nameKey = "classWarlock", armor = "cloth" },
        { id = "WARRIOR", nameKey = "classWarrior", armor = "plate" },
    },

    -- Combinations follow the official Forever race/class tables. The two
    -- 天裔 sub-races are separate IDs: HIGHBORNE (高阶会天裔, Alliance) and
    -- WINDSHAPER (塑风者天裔, Horde). Their client raceFile tokens are not yet
    -- observed in game, so clientRaceFileVerified = false; the combinations
    -- themselves are from the official table.
    races = {
        { id = "HUMAN", nameKey = "raceHuman", factions = { ALLIANCE },
            classes = { "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "WARLOCK", "WARRIOR" } },
        { id = "DWARF", nameKey = "raceDwarf", factions = { ALLIANCE },
            classes = { "HUNTER", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARRIOR" } },
        { id = "NIGHTELF", nameKey = "raceNightElf", factions = { ALLIANCE },
            classes = { "DRUID", "HUNTER", "PRIEST", "ROGUE", "WARRIOR" } },
        { id = "GNOME", nameKey = "raceGnome", factions = { ALLIANCE },
            classes = { "MAGE", "PRIEST", "ROGUE", "WARLOCK", "WARRIOR" } },
        { id = "HIGHBORNE", nameKey = "raceHighborne", factions = { ALLIANCE }, clientRaceFileVerified = false,
            classes = { "DRUID", "HUNTER", "MAGE", "ROGUE", "WARRIOR" } },
        { id = "ORC", nameKey = "raceOrc", factions = { HORDE },
            classes = { "HUNTER", "MAGE", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" } },
        { id = "TAUREN", nameKey = "raceTauren", factions = { HORDE },
            classes = { "DRUID", "HUNTER", "SHAMAN", "WARRIOR" } },
        { id = "TROLL", nameKey = "raceTroll", factions = { HORDE },
            classes = { "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" } },
        { id = "SCOURGE", nameKey = "raceUndead", factions = { HORDE },
            classes = { "MAGE", "PALADIN", "PRIEST", "ROGUE", "WARLOCK", "WARRIOR" } },
        { id = "WINDSHAPER", nameKey = "raceWindshaper", factions = { HORDE }, clientRaceFileVerified = false,
            classes = { "DRUID", "HUNTER", "ROGUE", "SHAMAN", "WARRIOR" } },
    },

    -- Talent directions follow the three talent trees of each class. Each
    -- build has one main role in v1 (feral combat counts as tank).
    -- solo: 0 = no requirement, 1 = can solo dailies, 2 = can solo elites and
    -- old-dungeon bosses. Values marked "user doc" come from the user's roster
    -- plan; all others are author judgment and can be overridden in the
    -- business settings. The tree split itself awaits Builds Forever talent
    -- evidence (product doc §11), hence treeVerified = false at catalog level.
    treeVerified = false,
    builds = {
        { id = "DRUID.balance", class = "DRUID", nameKey = "buildDruidBalance", role = "dps", solo = 1, armor = "leather" },
        { id = "DRUID.feral", class = "DRUID", nameKey = "buildDruidFeral", role = "tank", solo = 2, armor = "leather" }, -- user doc
        { id = "DRUID.restoration", class = "DRUID", nameKey = "buildDruidRestoration", role = "healer", solo = 0, armor = "leather" },

        { id = "HUNTER.beastMastery", class = "HUNTER", nameKey = "buildHunterBeastMastery", role = "dps", solo = 2, armor = "mail" }, -- user doc
        { id = "HUNTER.marksmanship", class = "HUNTER", nameKey = "buildHunterMarksmanship", role = "dps", solo = 1, armor = "mail" },
        { id = "HUNTER.survival", class = "HUNTER", nameKey = "buildHunterSurvival", role = "dps", solo = 1, armor = "mail" },

        { id = "MAGE.arcane", class = "MAGE", nameKey = "buildMageArcane", role = "dps", solo = 1, armor = "cloth" },
        { id = "MAGE.fire", class = "MAGE", nameKey = "buildMageFire", role = "dps", solo = 1, armor = "cloth" },
        { id = "MAGE.frost", class = "MAGE", nameKey = "buildMageFrost", role = "dps", solo = 2, armor = "cloth" }, -- user doc

        { id = "PALADIN.holy", class = "PALADIN", nameKey = "buildPaladinHoly", role = "healer", solo = 0, armor = "plate" },
        { id = "PALADIN.protection", class = "PALADIN", nameKey = "buildPaladinProtection", role = "tank", solo = 2, armor = "plate" }, -- user doc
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

        { id = "WARLOCK.affliction", class = "WARLOCK", nameKey = "buildWarlockAffliction", role = "dps", solo = 2, armor = "cloth" }, -- user doc
        { id = "WARLOCK.demonology", class = "WARLOCK", nameKey = "buildWarlockDemonology", role = "dps", solo = 1, armor = "cloth" },
        { id = "WARLOCK.destruction", class = "WARLOCK", nameKey = "buildWarlockDestruction", role = "dps", solo = 1, armor = "cloth" },

        { id = "WARRIOR.arms", class = "WARRIOR", nameKey = "buildWarriorArms", role = "dps", solo = 1, armor = "plate" },
        { id = "WARRIOR.fury", class = "WARRIOR", nameKey = "buildWarriorFury", role = "dps", solo = 1, armor = "plate" },
        { id = "WARRIOR.protection", class = "WARRIOR", nameKey = "buildWarriorProtection", role = "tank", solo = 1, armor = "plate" },
    },

    -- Primary profession tree. Node IDs are path-like and stable.
    professions = {
        { id = "alchemy", nameKey = "profAlchemy" },
        { id = "blacksmithing", nameKey = "profBlacksmithing", children = {
            { id = "blacksmithing.armor", nameKey = "profBlacksmithingArmor" },
            { id = "blacksmithing.weapon", nameKey = "profBlacksmithingWeapon", children = {
                { id = "blacksmithing.weapon.axe", nameKey = "profBlacksmithingAxe" },
                { id = "blacksmithing.weapon.hammer", nameKey = "profBlacksmithingHammer" },
                { id = "blacksmithing.weapon.sword", nameKey = "profBlacksmithingSword" },
            } },
        } },
        { id = "enchanting", nameKey = "profEnchanting" },
        { id = "engineering", nameKey = "profEngineering", children = {
            { id = "engineering.gnomish", nameKey = "profEngineeringGnomish" },
            { id = "engineering.goblin", nameKey = "profEngineeringGoblin" },
        } },
        { id = "leatherworking", nameKey = "profLeatherworking", children = {
            { id = "leatherworking.dragonscale", nameKey = "profLeatherworkingDragonscale" },
            { id = "leatherworking.elemental", nameKey = "profLeatherworkingElemental" },
            { id = "leatherworking.tribal", nameKey = "profLeatherworkingTribal" },
        } },
        { id = "tailoring", nameKey = "profTailoring" },
        { id = "herbalism", nameKey = "profHerbalism", gathering = true },
        { id = "mining", nameKey = "profMining", gathering = true },
        { id = "skinning", nameKey = "profSkinning", gathering = true },
    },

    -- Material supply between account characters (root profession IDs).
    feeds = {
        { from = "mining", to = "engineering" },
        { from = "mining", to = "blacksmithing" },
        { from = "skinning", to = "leatherworking" },
        { from = "herbalism", to = "alchemy" },
    },

    -- Key items used by reason templates.
    -- craft: profession node required to make the item.
    -- use:   requirement to use it (prof root + skill), when known.
    -- bop:   binds on pickup, so the user must craft it personally.
    items = {
        -- https://raiddex.com/en/wow-forever/items/goblin-sapper-charge
        { id = "goblinSapperCharge", nameKey = "itemGoblinSapperCharge", craft = "engineering.goblin",
            use = { prof = "engineering", skill = 205 }, bop = false, verified = true },
        -- https://metaforge.app/wow-forever/database/armor/gnomish-battle-chicken
        { id = "gnomishBattleChicken", nameKey = "itemGnomishBattleChicken", craft = "engineering.gnomish",
            bop = true, verified = true },
        -- https://metaforge.app/wow-forever/database/armor/gnomish-death-ray
        { id = "gnomishDeathRay", nameKey = "itemGnomishDeathRay", craft = "engineering.gnomish",
            bop = true, verified = true },
        -- https://wowforever.ninja/professions/engineering/1266925-loot-a-rang/
        -- Needs engineering skill only (either branch); the exact skill level
        -- is not recorded yet, so it does not produce a skill-only reason.
        { id = "lootARang", nameKey = "itemLootARang", craft = "engineering",
            use = { prof = "engineering" }, bop = false, verified = true },
    },
}
