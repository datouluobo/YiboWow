local Core = _G.YiboCore
local target = Core._private.target
assert(target and target.id == "Forever", "addon-metadata-target-mismatch")
if target.addons then return end

-- Display and cleanup policy only; it does not register or initialize business plugins.
target.addons = {
    YiboAltoBoss = {
        titleKey = "CORE.ABOUT_FOREVER_ALTOBOSS",
        descriptionKey = "CORE.HELP_FOREVER_ALTOBOSS",
        operation = { "CORE.YIBOALTOBOSS_BOSSES_LOCKOUTS", "CORE.HELP_FOREVER_ALTOBOSS" },
    },
    YiboAutoOpen = {
        relation = "core-child",
        operation = { "CORE.YIBOAUTOOPEN_AUTO_OPEN", "CORE.IN_SETTINGS_DROP_A_BAG_ITEM_INTO" },
    },
    YiboQuestBlocker = {
        operation = { "CORE.YIBONPCINTERACT_TITLE", "CORE.HELP_NPC_INTERACT" },
        note = { "CORE.YIBONPCINTERACT_TITLE", "CORE.HELP_NPC_INTERACT_SHIFT" },
    },
    YiboBuilds = {
        cleanupKey = "CORE.BUILDS_CHARACTER_SNAPSHOTS",
        descriptionKey = "CORE.BUILDS_CURRENT_EQUIPMENT",
        operation = { "CORE.YIBOBUILDS_EQUIPMENT_APPEARANCE", "CORE.BUILDS_CURRENT_EQUIPMENT" },
    },
    YiboCrafting = {
        cleanupKey = "CORE.CRAFTING_CHARACTER_SNAPSHOTS",
        descriptionKey = "CORE.CRAFTING_CURRENT_OBSERVED",
        operation = { "CORE.YIBOCRAFTING_PROFESSION_RECIPES", "CORE.CRAFTING_CURRENT_OBSERVED" },
    },
    YiboCurrency = {
        cleanupKey = "CORE.CURRENCY_CHARACTER_SNAPSHOTS",
        descriptionKey = "CORE.CURRENCY_CURRENT_MONEY",
        operation = { "CORE.YIBOCURRENCY_CURRENCY_OVERVIEW", "CORE.CURRENCY_CURRENT_MONEY" },
    },
    YiboLegacy = {
        operation = { "CORE.LEGACY_PROGRESS", "CORE.TRACK_LEGACY_PROGRESS" },
    },
    YiboMail = {
        cleanupKey = "CORE.MAIL_SNAPSHOTS_AND_BACKLOG_CACHE",
        descriptionKey = "CORE.MAIL_CURRENT_INBOX",
        operation = { "CORE.YIBOMAIL_MAIL", "CORE.HELP_MAIL_CACHED_INBOX" },
    },
    YiboMounts = {
        operation = { "CORE.YIBOMOUNTS_MOUNT_JOURNAL", "CORE.USE_THE_COLLECTED_AND_NOT_COLLECTED_CHECKBOXES" },
    },
    YiboReputation = {
        cleanupKey = "CORE.REPUTATION_CHARACTER_SNAPSHOTS",
        descriptionKey = "CORE.REPUTATION_CURRENT_OBSERVED",
        operation = { "CORE.YIBOREPUTATION_REPUTATION_OVERVIEW", "CORE.REPUTATION_CURRENT_OBSERVED" },
    },
    YiboTaskHub = {
        operation = { "CORE.YIBOTASKHUB_ACTION_HUB", "CORE.TASK_HUB_SOURCE_TARGETS" },
    },
    YiboTodo = {
        cleanupKey = "CORE.ACCOUNT_TASKS",
        descriptionKey = "CORE.FOREVER_TODO",
        operation = { "CORE.ACCOUNT_TO_DO", "CORE.FOREVER_TODO" },
    },
    YiboUI = {
        operation = { "CORE.YIBOUI_UNIFIED_LOOK", "CORE.YIBOUI_UNIFIED_LOOK_HELP" },
    },
    YiboVault = {
        cleanupKey = "CORE.ACCOUNT_INVENTORY_SNAPSHOTS",
        descriptionKey = "CORE.VAULT_CURRENT_BAGS_EQUIPMENT",
        operation = { "CORE.YIBOVAULT_ACCOUNT_STORAGE", "CORE.SELECT_A_CHARACTER_OR_GUILD_ON_THE" },
    },
}
