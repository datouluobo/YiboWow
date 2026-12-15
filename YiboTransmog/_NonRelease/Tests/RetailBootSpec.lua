local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local function Boot(project, shownClass, saved, coreOptions, failClass, patch)
    local world = M.NewWorld()
    M.AddAppearance(world, 1, 101, { { id = 1011, itemID = 501, owned = true, subclassID = 2 } }, { usable = true })
    M.AddAppearance(world, 1, 102, { { id = 1021, itemID = 502, owned = "conditional", subclassID = 2 } }, { usable = true })
    M.AddAppearance(world, 1, 103, { { id = 1031, itemID = 503, owned = true } }, { usable = true, hide = true })
    M.AddAppearance(world, 1, 104, { { id = 1041, itemID = 504, owned = true, subclassID = 4 } }, { usable = true })
    M.AddAppearance(world, 3, 301, { { id = 3011, itemID = 530, owned = true } }, { usable = true })
    local forever, mists = {}, {}
    M.InstallWoW(world, { projectID = project, db = forever })
    _G.WOW_PROJECT_MAINLINE = 1
    _G.GetBuildInfo = patch == 120107 and function() return "12.1.7", "71423", "", 120107 end
        or function() return "12.2.0", "71330", "", 120200 end
    _G.UnitClass = function() return "Druid", "DRUID", 11 end
    _G.C_SpecializationInfo = { GetAllClassIDs = function() return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13 } end }
    _G.C_TransmogCollection.GetClassFilter = function() return shownClass end
    _G.C_TransmogCollection.SetClassFilter = function(id)
        shownClass = id
        if id == failClass then error("class selection failed") end
    end
    local nativeList = _G.C_TransmogCollection.GetCategoryAppearances
    _G.C_TransmogCollection.GetCategoryAppearances = function(categoryID)
        local rows = {}
        for _, entry in ipairs(nativeList(categoryID)) do
            if categoryID ~= 1 or (shownClass == 11 and entry.visualID ~= 104)
                or (shownClass == 1 and entry.visualID == 104) then rows[#rows + 1] = entry end
        end
        return rows
    end
    _G.YiboTransmogMistsDB, _G.YiboTransmogRetailDB = mists, saved
    local core = M.InstallCore(coreOptions)
    local addon = M.LoadAddon("YiboTransmog", "YiboTransmog_Mainline.toc")
    M.FireEvent("ADDON_LOADED", "YiboTransmog")
    M.RunTimers()
    M.equal(_G.YiboTransmogForeverDB, forever, "Forever save never touched")
    M.equal(_G.YiboTransmogMistsDB, mists, "Mists save never touched")
    return addon, core, world
end

local addon = Boot(19, 11)
M.check(not addon.initialized and not _G.YiboTransmogRetailDB, "wrong product stops before writing")
addon = Boot(1, 11, nil, { api = 14 })
M.check(not addon.initialized and not _G.YiboTransmogRetailDB, "old Core stops before writing")
addon = Boot(1, 11, nil, { noTransmog = true })
M.check(not addon.initialized and not _G.YiboTransmogRetailDB, "Core target gate stops before writing")

local core, world
addon, core, world = Boot(1, 8, nil, { initialized = false })
M.check(not addon.initialized and not _G.YiboTransmogRetailDB, "waits for Core")
core.IsInitialized = function() return true end
core:Fire("CORE_READY")
M.RunTimers()
M.check(addon.initialized and addon.Index:IsReady(), "Core ready builds the full account index")
M.equal(_G.C_TransmogCollection.GetClassFilter(), 8, "restores the player's wardrobe filter")
core:Fire("CORE_READY")
M.equal(core.registered.YiboTransmog, 1, "Core retry registers once")
M.equal(_G.YiboTransmogRetailDB.clientScope.target, "Retail", "Retail uses its own save")

local sample = addon.CharacterUsage:GetByClass().DRUID
M.equal(sample and sample.usable, 2, "only current-class native flags contribute to usability")
M.equal(sample and sample.owned, 3, "off-class permanent appearance counted once in the denominator")
M.equal(addon.Stats:GetTotals().total, 3, "account union deduplicates common appearances across classes")
M.equal(addon.Stats:GetTotals().temporary, 1, "only permanent visible appearances enter the account total")
M.equal(addon.Journal:GetBaseline().appearances, 3, "first scan establishes the account baseline")
M.equal(addon.Journal:GetCount(), 0, "baseline does not manufacture acquisition history")

local page = M.OpenPage(core, "transmog")
M.equal(page.instance.tabBar.activeID, "overview", "overview opens by default")
M.equal(page.instance.views.overview.kpiData.total.value, 3, "overview uses the whole-account index")
page.instance.tabBar.buttons.collection:Click()
M.RunTimers()
M.equal(page.instance.views.collection.result.count, 3, "collection lists every owned visual")
local usable = addon.Pages.tabs.collection.Query({ query = "", usable = "current" })
M.equal(#usable, 2, "collection filter uses current-character usability")
page.instance.tabBar.buttons.characters:Click()
M.RunTimers()
local classView = page.instance.views.characters
M.equal(#classView.rendered, 13, "one row for every Retail class")
local displayed = {}
for _, row in ipairs(classView.rendered) do displayed[row.class] = row.cells[4] end
M.equal(displayed.DRUID, "2 / 3", "profession count compares against account ownership")
M.equal(displayed.EVOKER, "未采集", "unscanned evoker remains unknown")
M.equal(displayed.DEMONHUNTER, "未采集", "unscanned demon hunter remains unknown")
for _, frame in ipairs(classView.rowPool.items) do
    if frame.class == "DRUID" then frame:Click() end
end
M.RunTimers()
M.check(classView.expanded.DRUID and classView.detailPool.used == 2, "slot details expand")

M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 1021)
M.RunTimers()
M.equal(addon.Journal:GetCount(), 1, "native source event records the temporary appearance")
M.check(addon.Journal:List({ includeTemporary = true })[1].temporary, "temporary state is kept in history")
world.owned[1021] = true
M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 1021)
M.RunTimers()
M.equal(addon.CharacterUsage:GetByClass().DRUID.usable, 3, "confirmed collection change refreshes the class")
M.equal(addon.Journal:GetCount(), 1, "permanent promotion does not duplicate history")
page.instance.tabBar.buttons.journal:Click()
M.RunTimers()
M.equal(page.instance.views.journal.model.total, 1, "journal renders the confirmed event")

M.now = M.now + 3
M.AddAppearance(world, 3, 302, { { id = 3021, itemID = 531, owned = true } }, { usable = true })
M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
M.RunTimers()
M.equal(addon.Stats:GetTotals().total, 5, "collection fallback discovers an appearance without a source event")
M.equal(addon.Journal:GetCount(), 2, "snapshot records the new appearance once")
M.equal(addon.Journal:List()[1].via, "diff", "journal distinguishes a snapshot discovery")

local saved = _G.YiboTransmogRetailDB
saved.usage["Player-1-0099"] = {
    class = "EVOKER", level = 80, observedAt = M.now, usable = 21, owned = 30, categories = {},
}
addon = Boot(1, 8, saved, nil, 12, 120107)
M.check(not addon.Index:IsReady(), "failed class enumeration does not publish an incomplete account")
M.equal(_G.C_TransmogCollection.GetClassFilter(), 8, "filter still restored after the setter throws")
M.equal(addon.CharacterUsage:GetByClass().DRUID.usable, 4, "failed scan preserves earlier class data")
M.equal(addon.Journal:GetCount(), 2, "failed scan preserves history")
local oldSample = addon.CharacterUsage:GetByClass().EVOKER
local oldCells = addon.Pages.tabs.characters.RowCells({ class = "EVOKER", usage = oldSample })
M.equal(oldCells[4], "21（旧采集）", "legacy class-only sample never supplies an account denominator")

addon = Boot(1, 8, saved, nil, nil, 120107)
M.check(addon.Index:IsReady(), "12.1.7 fixture builds the full account index")
M.equal(addon.Journal:GetCount(), 2, "reload does not duplicate history")

M.finish("RetailBootSpec")
