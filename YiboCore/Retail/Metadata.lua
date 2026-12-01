local Core = _G.YiboCore
local target = Core._private.target
assert(target and target.id == "Retail", "addon-metadata-target-mismatch")
if target.addons then return end
-- Map routes and optional offline stable UI. No cleanup owner is declared here.
target.addons = {
    YiboBeastPaths = {
        descriptionKey = "CORE.BEAST_PATHS_ROUTES",
        operation = { "CORE.YIBOBEASTPATHS_BEAST_PATHS", "CORE.CLICK_THE_ADDON_BUTTON_ON_THE_WORLD" },
        note = { "CORE.YIBOBEASTPATHS_BEAST_PATHS", "CORE.HELP_BEAST_PATHS_STABLE" },
    },
}
