-- Loads the Core settings workbench files in TOC order (settings-workbench:2)
-- for fixtures that assemble Core by hand instead of booting a target TOC.
-- Keep this list in the same order as YiboCore_<Target>.toc.
local files = {
    "YiboCore/Locales/SettingsLocale.lua",
    "YiboCore/UI/AccountPages/SettingsKit.lua",
    "YiboCore/UI/AccountPages/SettingsGeneral.lua",
    "YiboCore/UI/AccountPages/SettingsRoster.lua",
    "YiboCore/UI/AccountPages/SettingsOrdering.lua",
    "YiboCore/UI/AccountPages/SettingsEntries.lua",
    "YiboCore/UI/AccountPages/SettingsFields.lua",
    "YiboCore/UI/AccountPages/SettingsFloating.lua",
    "YiboCore/UI/AccountPages/SettingsFloatingAppearance.lua",
    "YiboCore/UI/AccountPages/SettingsWorkbench.lua",
}
-- Runtime/Addons.lua (addon-availability:1) is loaded earlier by every TOC;
-- hand-built fixtures may not have it yet.
if not (YiboCore.Addons and YiboCore.Addons.IsFeatureAvailable) then dofile("YiboCore/Runtime/Addons.lua") end
for _, path in ipairs(files) do dofile(path) end
return files
