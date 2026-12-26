local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local function Boot(project, coreOptions)
    local world = M.NewWorld()
    M.AddAppearance(world, 1, 100, { { id = 1001, itemID = 501, owned = true } }, { usable = true })
    M.AddAppearance(world, 2, 200, { { id = 2001, itemID = 502 } }, { usable = true })
    world.categories[3] = { world.categories[1][1] }
    local forever = {}
    M.InstallWoW(world, { projectID = project, db = forever })
    _G.WOW_PROJECT_MISTS_CLASSIC = 19
    _G.GetBuildInfo = function() return "5.5.4", "71317", "", 50504 end
    _G.YiboTransmogMistsDB = nil
    local core = M.InstallCore(coreOptions)
    local addon = M.LoadAddon("YiboTransmog", "YiboTransmog_Mists.toc")
    M.FireEvent("ADDON_LOADED", "YiboTransmog")
    M.equal(_G.YiboTransmogForeverDB, forever, "Forever save never touched")
    return addon, world, core
end

do
    local addon = Boot(18)
    M.check(not addon.initialized and _G.YiboTransmogMistsDB == nil, "wrong client stops before writing")
    addon = Boot(19, { api = 14 })
    M.check(not addon.initialized and _G.YiboTransmogMistsDB == nil, "old Core stops before writing")
end

local addon, world, core = Boot(19, { initialized = false })
M.check(not addon.initialized and _G.YiboTransmogMistsDB == nil, "waits for Core")
core.IsInitialized = function() return true end
core:Fire("CORE_READY")
M.RunTimers()
M.check(addon.initialized and addon.Index:IsReady(), "MoP starts after Core ready")
M.equal(_G.YiboTransmogMistsDB.clientScope.target, "Mists", "MoP uses isolated save")
local toc = assert(io.open("YiboTransmog/YiboTransmog_Mists.toc", "r"))
local version = assert(toc:read("*a"):match("## Version: ([^%s]+)"))
toc:close()
M.equal(addon.VERSION, version, "MoP version matches its TOC")
core:Fire("CORE_READY")
M.equal(core.registered.YiboTransmog, 1, "repeat Core notification registers once")
M.equal(addon.Stats:GetTotals().total, 1, "visual listed twice counts once")

local page = M.OpenPage(core, "transmog")
page.instance.tabBar.buttons.characters:Click()
M.RunTimers()
local classes = page.instance.views.characters.rendered
M.equal(#classes, 11, "MoP lists its 11 classes")
for _, row in ipairs(classes) do
    if row.class == "MONK" then M.equal(row.cells[4], "未采集", "unscanned monk remains unknown") end
end

world.owned[2001] = "conditional"
M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 2001)
M.RunTimers()
M.equal(addon.Journal:GetCount(), 1, "native signal records one entry")
M.equal(addon.Index:GetVisualState(200), "temporary", "owned source can remain conditional")
M.equal(addon.Stats:GetTotals().total, 1, "temporary state is excluded from permanent totals")

world.owned[2001] = nil
M.FireEvent("MERCHANT_CLOSED")
M.RunTimers()
M.equal(addon.Journal:GetCount(), 1, "an ownership read during merchant close does not revoke the entry")

world.owned[2001] = true
M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 2001)
M.FireEvent("PLAYER_EQUIPMENT_CHANGED", 3)
M.RunTimers()
M.equal(addon.Journal:GetCount(), 1, "permanent confirmation promotes the original entry")
M.equal(addon.Index:GetVisualState(200), "owned", "promotion refreshes the index")
M.equal(addon.Stats:GetGrowth().today, 1, "permanent confirmation contributes to growth")

world.owned[2001] = nil
M.FireEvent("TRANSMOG_COLLECTION_SOURCE_REMOVED", 2001)
M.RunTimers()
M.equal(addon.Journal:GetCount(), 0, "removal signal and confirmed absence revoke the entry")
M.equal(addon.Stats:GetGrowth().today, 0, "removal undoes original growth")

M.finish("MistsBootSpec")
