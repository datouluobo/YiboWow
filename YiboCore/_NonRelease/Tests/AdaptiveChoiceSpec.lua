-- Offline contract for `adaptive-choice:1` (2026-12-03): one single-choice
-- control that shows segmented view buttons while every label fits and a Core
-- dropdown when it does not, keeping one value and one callback.
-- Run from the repository root:
--   lua YiboCore/_NonRelease/Tests/AdaptiveChoiceSpec.lua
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
    Check(Core:CheckAPIVersion(15), label .. "API15")
    Check(Core:HasCapability("adaptive-choice", 1), label .. "capability adaptive-choice:1 registered")
    Check(type(Theme.CreateAdaptiveChoice) == "function", label .. "Theme:CreateAdaptiveChoice exists")

    local parent = env.CreateFrame("Frame", nil, env.UIParent)
    local selected = {}
    local options = {
        { value = "all", label = "全部 1/65" }, { value = "class", label = "职业 1/27" },
        { value = "profession", label = "专业 0/18" }, { value = "pvp", label = "PvP 0/12" },
    }
    local choice = Theme:CreateAdaptiveChoice(parent, { options = options, dropdownMaxWidth = 240,
        onSelect = function(value, option) selected[#selected + 1] = { value = value, option = option } end })
    choice:SetValue("all")
    local need = choice:GetTabsWidth()
    Check(need > 0, label .. "tabs width is measured from labels")

    -- Wide: tabs, each button sized to its label, selection mirrored.
    local mode, used, height = choice:Layout(need + 40)
    Check(mode == "tabs" and choice:GetMode() == "tabs", label .. "wide layout uses tabs")
    Check(choice.tabs:IsShown() and not choice.dropdown:IsShown(), label .. "only the tab row is shown when wide")
    Check(used == need and height == Theme.Size.standard, label .. "tab mode reports its own width and height")
    Check(choice.buttons[1].state == "selected" and choice.buttons[2].state == "default", label .. "active value is the selected tab")
    local left = 0
    for index, button in ipairs(choice.buttons) do
        local _, _, _, x = button:GetPoint(1)
        Check(x == left, label .. "tab " .. index .. " follows the previous tab")
        left = left + button:GetWidth()
    end
    choice.buttons[3]:Fire("OnClick")
    Check(choice:GetValue() == "profession" and selected[1].value == "profession" and selected[1].option == options[3],
        label .. "tab click selects and reports the option")
    Check(choice.buttons[3].state == "selected" and choice.dropdown.value == "profession", label .. "tab and dropdown share one value")

    -- Exactly fitting width still uses tabs; one unit less switches.
    Check(choice:Layout(need) == "tabs", label .. "exact fit keeps tabs")
    mode, used = choice:Layout(need - 1)
    Check(mode == "dropdown" and choice.dropdown:IsShown() and not choice.tabs:IsShown(), label .. "narrow layout uses the dropdown")
    Check(used <= need - 1 and used <= 240, label .. "dropdown stays within the width and its maximum")
    Check(choice.dropdown.label:GetText() == "专业 0/18", label .. "dropdown shows the current value")
    choice.dropdown.onValueChanged("pvp", options[4])
    Check(choice:GetValue() == "pvp" and selected[2].value == "pvp" and choice.buttons[4].state == "selected",
        label .. "dropdown selection updates value, callback and tabs")

    -- Width far below the dropdown preference clamps instead of overflowing.
    mode, used = choice:Layout(90)
    Check(mode == "dropdown" and used == 90, label .. "very narrow dropdown takes the available width")

    -- Options can change (counts update); stale buttons hide.
    choice:SetOptions({ options[1], options[2] })
    Check(not choice.buttons[3].shown and not choice.buttons[4].shown, label .. "removed options hide their tabs")
    Check(choice:Layout(1000) == "tabs" and choice:GetTabsWidth() < need, label .. "fewer options need less width")
    choice:SetOptions({})
    Check(choice:Layout(1000) == "dropdown", label .. "no options never shows an empty tab row")
    Check(#env.TEST_ERRORS == 0, label .. "no Lua errors")
end

for _, failure in ipairs(failures) do print("  FAIL " .. failure) end
print(string.format("AdaptiveChoiceSpec: %d checks, %d failed", checks, #failures))
os.exit(#failures == 0 and 0 or 1)
