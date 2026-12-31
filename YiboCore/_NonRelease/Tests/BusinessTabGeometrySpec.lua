-- Run from the repository root with Lua 5.1.
local harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local run = harness.Boot({ client = "Forever", coreRoot = "YiboCore", coreManifest = "YiboCore_Forever.toc", addons = {
    { root = "YiboAltoBoss", name = "YiboAltoBoss", manifest = "YiboAltoBoss_Forever.toc" },
    { root = "YiboMail", name = "YiboMail", manifest = "YiboMail_Forever.toc" },
} })
local env, theme = run.env, run.Core.UITheme
local function surface()
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    frame:SetSize(920, 600)
    return frame
end
local context = { characters = {}, surfaceAvailableWidth = 920, surfaceAvailableHeight = 600 }
function context:GetFieldVisible() return true end
local boss, mail = surface(), surface()
local page = run.Core.AccountView._pages["alto-custom"]
page.Create(boss)
page.Refresh(boss, context)
env.YiboMail.CacheUI:Create(mail)
env.YiboMail.CacheUI:Refresh(mail, context)
local function check(tabs, ids)
    local left = 0
    for _, id in ipairs(ids) do
        local b = tabs.buttons[id]
        local _, x, y = b:GetPoint(1)
        print(b.label:GetText(), b:GetWidth(), b:GetHeight(), x, y)
        assert(b:GetWidth() == 112 and b:GetHeight() == 34)
        assert(x == left and y == 0 and b.label.justifyH == "CENTER")
        left = left + b:GetWidth()
    end
    assert(tabs.activeGap:IsShown() and tabs.activeGap.__yiboPixelRule.pixels == 2)
end
check(boss.businessTabs, { "custom", "lockouts" })
check(mail.mailWorkspace.tabs, { "inbox", "overview", "history" })
local title = "Long business tab title"
local width = theme:MeasureText(theme.Font.body, title) + 32
local tabs = theme:CreateBusinessTabs(surface(), { { id = 1, title = title, width = 72 }, { id = 2, title = "A" } })
assert(width > 112 and theme:GetBusinessTabWidth(title) == width and tabs.buttons[1]:GetWidth() == width)
assert(math.abs(tabs:FitBusinessTabs(240) - 240) < 0.001)
assert(select(2, tabs.buttons[2]:GetPoint(1)) == tabs.buttons[1]:GetWidth())
assert(tabs:FitBusinessTabs(920) == width + 112 and tabs.buttons[1]:GetWidth() == width)
assert(#env.TEST_ERRORS == 0, tostring(env.TEST_ERRORS[1]))
