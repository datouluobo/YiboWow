local addonName = ...
local target = C_AddOns.GetAddOnMetadata(addonName, "X-Yibo-Transition-Target")
local project = ({ Mists = WOW_PROJECT_MISTS_CLASSIC, Retail = WOW_PROJECT_MAINLINE })[target]
if not project or WOW_PROJECT_ID ~= project then return end

-- OptionalDeps loads this root before the new addon's ADDON_LOADED, including its old stores.
YiboBeastPathsTransitionTarget = target
