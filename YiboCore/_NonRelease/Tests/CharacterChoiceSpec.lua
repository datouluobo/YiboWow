-- `adaptive-choice:2` character kind (2026-12-03): the Core control behind the
-- Builds / Vault / Mail narrow-window character switch. The page draws its own
-- roster rows (list mode); Core owns value, callback, dropdown and the
-- list ↔ dropdown decision. v1 (segmented) behaviour is unchanged.
-- Run from the repository root:
--   lua YiboCore/_NonRelease/Tests/CharacterChoiceSpec.lua
local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local failures, checks = {}, 0
local function Check(value, label)
    checks = checks + 1
    if not value then failures[#failures + 1] = label end
    return value
end

for _, client in ipairs({ "Mists", "Forever", "Retail" }) do
    local manifest = ({ Mists = "YiboCore_Mists.toc", Forever = "YiboCore_Forever.toc", Retail = "YiboCore_Mainline.toc" })[client]
    local result = Harness.Boot({ client = client, coreRoot = "YiboCore", coreManifest = manifest })
    local env, Core = result.env, result.Core
    local Theme = Core.UITheme
    local label = client .. ": "
    Check(Core:HasCapability("adaptive-choice", 2) and Core:HasCapability("adaptive-choice", 1), label .. "adaptive-choice:2 keeps v1")

    local parent = env.CreateFrame("Frame", nil, env.UIParent)
    local picked = {}
    local choice = Theme:CreateAdaptiveChoice(parent, { kind = "character", dropdownWidth = 240, menuPageSize = 8,
        onSelect = function(value, option) picked[#picked + 1] = { value = value, option = option } end })
    local options = {}
    for index = 1, 10 do options[index] = { value = "char-" .. index, label = "角色" .. index, class = "DRUID" } end
    choice:SetOptions(options)
    choice:SetValue("char-2")
    Check(choice.choiceKind == "character" and choice.dropdown.menuPageSize == 8, label .. "character dropdown with paged menu")
    Check(not choice.tabs:IsShown(), label .. "no segmented row for the character kind")

    -- Wide (default threshold = Geometry.characterRosterMinWidth): list mode,
    -- the page roster is shown and the dropdown is hidden.
    local mode, used, height = choice:Layout(Theme.Geometry.characterRosterMinWidth)
    Check(mode == "list" and choice:IsList() and not choice.dropdown:IsShown() and used == 0 and height == 0,
        label .. "wide surface keeps the roster (list mode)")
    -- Narrow: Core character dropdown with the same value.
    mode, used, height = choice:Layout(Theme.Geometry.characterRosterMinWidth - 1)
    Check(mode == "dropdown" and choice.dropdown:IsShown() and used == 240 and height == Theme.Size.standard,
        label .. "narrow surface shows the character dropdown")
    Check(choice.dropdown.value == "char-2" and choice.dropdown.characterClass == "DRUID", label .. "dropdown shows the selected character")
    -- Page decides explicitly (content-driven), width capped by the surface.
    mode, used = choice:Layout(120, { compact = true })
    Check(mode == "dropdown" and used == 120, label .. "explicit compact clamps to the width")
    mode = choice:Layout(120, { compact = false })
    Check(mode == "list", label .. "explicit wide stays a list")
    -- Re-layout without a width keeps the last width (options updated later).
    choice:Layout(200, { compact = true })
    mode, used = choice:Layout(nil, { compact = true })
    Check(mode == "dropdown" and used == 200, label .. "re-layout reuses the last width")

    -- One callback for both presentations.
    choice.dropdown.onValueChanged("char-9", options[9])
    Check(choice:GetValue() == "char-9" and picked[1].value == "char-9" and picked[1].option == options[9],
        label .. "dropdown selection reports value and option")
    choice:Layout(1200)
    choice:Select("char-3", options[3])
    Check(choice:GetValue() == "char-3" and picked[2].value == "char-3" and choice.dropdown.value == "char-3",
        label .. "roster row selection uses the same callback and syncs the dropdown")
    Check(not choice.dropdown:IsShown(), label .. "list mode keeps the dropdown hidden")

    -- No characters: nothing shown in either mode.
    choice:SetOptions({})
    mode, used, height = choice:Layout(100, { compact = true })
    Check(mode == "dropdown" and not choice.dropdown:IsShown() and height == 0, label .. "empty roster shows no dropdown")

    -- v1 segmented control is unchanged.
    local plain = Theme:CreateAdaptiveChoice(parent, { options = { { value = "a", label = "A" }, { value = "b", label = "B" } } })
    Check(plain.choiceKind == nil, label .. "v1 control has no character kind")
    Check(plain:Layout(1000) == "tabs", label .. "v1 segmented layout")
    Check(plain.tabs:IsShown() and not plain.dropdown:IsShown(), label .. "v1 shows its tab row")
    Check(#env.TEST_ERRORS == 0, label .. "no Lua errors")
end

for _, failure in ipairs(failures) do print("  FAIL " .. failure) end
print(string.format("CharacterChoiceSpec: %d checks, %d failed", checks, #failures))
os.exit(#failures == 0 and 0 or 1)
