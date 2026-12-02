-- Offline contract for `account-title-control:1` (2026-12-02): a business page
-- may place one compact control in the title bar of the main account window
-- through the same `context:SetTitleBarControl` used by hover previews.
-- Run from the repository root:
--   lua YiboCore/_NonRelease/Tests/TitleBarControlSpec.lua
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
    local view, Theme = Core.AccountView, Core.UITheme
    local label = client .. ": "
    Check(Core:HasCapability("account-title-control", 1), label .. "capability account-title-control:1 registered")

    local state = { width = 28, place = true }
    local control
    local function Refresh(instance, context)
        control = control or Theme:CreateButton(instance, 28, "", "secondary")
        control:SetWidth(state.width)
        if state.place then context:SetTitleBarControl(control, state.width) else context:ClearTitleBarControl() end
    end
    Check(Core:RegisterAddon("TitleSpecAddon", { version = "1.0", requiredAPI = 15 }), label .. "test addon registers")
    Check(view:RegisterPage("TitleSpecAddon", {
        id = "title-spec", title = "Title spec", previewEnabled = true, defaultEnabled = true,
        Create = function() end, Refresh = Refresh,
    }), label .. "test page registers")
    Check(view:RegisterPage("TitleSpecAddon", {
        id = "title-spec-other", title = "Other page", defaultEnabled = true,
        Create = function() end, Refresh = function() end,
    }), label .. "second page registers")

    view:Toggle("title-spec")
    result.Flush()
    local frame = view.frame
    Check(frame:IsShown() and not frame.preview, label .. "main window opens")
    Check(frame.pageTitleControl == control and control:IsShown() and control:GetParent() == frame.titleBar,
        label .. "main window hosts the page control in the title bar")
    local point, relative, relativePoint, x = control:GetPoint(1)
    Check(control:GetNumPoints() == 1 and point == "RIGHT" and relative == frame.controls and relativePoint == "LEFT"
        and x == -Theme.Space.sm, label .. "main control sits left of the window's own controls")
    Check(frame.controls:IsShown() and frame.settingsButton:IsShown() and frame.close:IsShown(),
        label .. "window controls stay visible beside the page control")
    local fullTitle = frame.title:GetText()
    Check(type(fullTitle) == "string" and fullTitle:find("Title spec", 1, true) ~= nil, label .. "compact control keeps the page title")

    -- Title identity accounts for the control width (UI guideline 6.3 levels).
    state.width = math.max(1, (frame:GetWidth() or 0) - (frame.controls:GetWidth() or 0) - 80)
    view:RefreshPage()
    Check(frame.title:GetText() ~= fullTitle and not tostring(frame.title:GetText()):find("v1.0", 1, true),
        label .. "a wide control lowers the identity level instead of overlapping")
    state.width = 28
    view:RefreshPage()
    Check(frame.title:GetText() == fullTitle, label .. "identity returns to its full level when the control shrinks")

    state.place = false
    view:RefreshPage()
    Check(not control:IsShown() and frame.pageTitleControl == nil, label .. "ClearTitleBarControl hides the main control")
    state.place = true
    view:RefreshPage()
    view:ShowPage("title-spec-other")
    result.Flush()
    Check(not control:IsShown() and frame.pageTitleControl == nil, label .. "page switch clears the previous page control")

    -- Hover previews keep their existing placement at the title-bar edge.
    frame:Hide()
    Check(view:ShowPreview("title-spec"), label .. "preview opens")
    point, relative, relativePoint, x = control:GetPoint(1)
    Check(frame.pageTitleControl == control and control:IsShown() and point == "RIGHT" and relative == frame.titleBar
        and relativePoint == "RIGHT" and x == -Theme.Space.sm, label .. "preview control keeps its title-bar edge anchor")
    view:HidePreview()
    Check(#env.TEST_ERRORS == 0, label .. "no Lua errors")
end

for _, failure in ipairs(failures) do print("  FAIL " .. failure) end
print(string.format("TitleBarControlSpec: %d checks, %d failed", checks, #failures))
os.exit(#failures == 0 and 0 or 1)
