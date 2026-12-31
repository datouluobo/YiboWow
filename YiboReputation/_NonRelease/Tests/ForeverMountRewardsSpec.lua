-- Run from the repository root. Real Core theme, Forever matrix and mount service.
local env, core, ns, event, flush = dofile("YiboMounts/_NonRelease/Tests/Forever/GuideSpec.lua")
for line in io.lines("YiboReputation/YiboReputation_Forever.toc") do
    local path = line:match("^([^#]+%.lua)")
    if path then setfenv(assert(loadfile("YiboReputation/" .. path)), env)("YiboReputation", {}) end
end
env.date = os.date
env.IsLoggedIn = function() return true end
event("ADDON_LOADED", "YiboReputation")
event("PLAYER_LOGIN")
event("PLAYER_ENTERING_WORLD")
for i = 1, 5 do flush() end
local rep, tip = env.YiboReputation, env.GameTooltip
local width = rep.MatrixColumnLayout.minimumNameWidth
local parent = { matrixBody = env.CreateFrame("Frame"), matrixRows = {}, matrixScroll = env.CreateFrame("ScrollFrame") }
local node = { kind = "faction", factionID = 72, title = "暴风城", children = {} }
local view = { rows = { { node = node, depth = 0 } }, context = {}, characters = {},
    columns = { { width = width } }, rowHeight = rep:GetMatrixRowHeight(), tableWidth = width }
parent.matrixView = view
local function paint(preview)
    view.context.preview = preview
    view.starWidth = preview and 0 or rep.MatrixColumnLayout.starWidth
    rep:PaintMatrixRows(parent)
    return parent.matrixRows[1]
end
local row = paint(false)
local button, name = assert(row.reward), row.cells[1]
assert(button.icon:GetTexture():find("YiboMountsIcon", 1, true) and button.icon:GetWidth() == 16)
local _, _, _, x = name:GetPoint(1)
local _, _, _, right = button:GetPoint(1)
assert(row.star:IsShown() and row.star:GetWidth() < x and x + name:GetWidth() < right)
assert(button:GetWidth() == 20 and right + button:GetWidth() < width)
-- The fixture measures CJK at 0.75 em; also require three full ems plus raster slack.
assert(name:GetText() == "暴风城" and name:GetWidth() == 68 and name:GetWidth() >= 3 * name.fontSize + 2)
button:Fire("OnEnter")
assert(tip:IsOwned(button) and tip:GetText():find("#6") and tip:NumLines() >= 2)
button:Fire("OnLeave")
assert(not tip:IsShown())
node.title = string.rep("暴风城", 5)
paint(false)
env.GetCursorPosition = function() return row:GetLeft() + x + 1, 0 end
row:Fire("OnEnter")
assert(tip:IsOwned(row) and tip:IsShown() and tip.lines[1].text == node.title)
row:Fire("OnLeave")
button:Fire("OnEnter")
node.factionID = 47
assert(paint(false) == row and not tip:IsShown() and not button:IsShown())
assert(not button:GetScript("OnClick") and name:GetWidth() == 92)
node.factionID = 72
local contracts = rep.MountRewards.contracts
rep.MountRewards.contracts = {
    Resolve = function() return {} end,
    Call = function(_, _, _, method) assert(method == "Lookup"); return nil end,
}
paint(false)
assert(not button:IsShown() and name:GetWidth() == 92)
rep.MountRewards.contracts = contracts
paint(true)
assert(not button:IsShown() and not row.star:IsShown() and name:GetWidth() == 112)
paint(false)
assert(row.reward == button and button:IsShown() and name:GetWidth() == 68)
button:Fire("OnClick")
for i = 1, 5 do flush() end
assert(ns.Guide.focus == 6 and ns.Guide.mode == "book")
assert(core.Contracts:Unregister(ns.NAME, ns.Guide.ref))
paint(false)
assert(not button:IsShown() and name:GetWidth() == 92)
print("ForeverMountRewards: Stormwind, tooltip, reuse, preview, guide jump and unregister passed")
