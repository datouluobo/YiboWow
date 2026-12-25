-- YiboTransmog account page spec: registration shape (page + entry, whole
-- account), four tabs drawn through the Core theme and
-- the real Core chart widgets (YiboCore/UI/Charts.lua), refresh on
-- DATA_CHANGED, the overview's fixed content (4 KPI, 7d/30d/all trend, source
-- + armor composition, heatmap with span rows and weekly delta, weapon bars;
-- no filters, recent list, milestone or share button) and unknown text — never
-- 0 — while the index is unavailable or not built.
-- Run from the repository root: lua YiboTransmog/_NonRelease/Tests/PagesSpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local PALADIN = { id = "Player-1-0002", name = "Paly", class = "PALADIN", level = 60, realm = "R" }
local NEVER = { id = "Player-1-0003", name = "Fresh", class = "MAGE", level = 10, realm = "R" }

local function SampleWorld()
    local w = M.NewWorld()
    M.AddAppearance(w, 1, 101, { { id = 1011, itemID = 5011, subclassID = 1, owned = true, sourceType = 2 } }, { usable = true })
    M.AddAppearance(w, 1, 102, { { id = 1021, itemID = 5021, subclassID = 2, owned = true, sourceType = 4 },
        { id = 1022, itemID = 5022, subclassID = 2, owned = true, sourceType = 3 } }, { usable = true })
    M.AddAppearance(w, 1, 103, { { id = 1031, itemID = 5031, subclassID = 4, owned = true, sourceType = 1 } })
    M.AddAppearance(w, 1, 104, { { id = 1041, itemID = 5041, subclassID = 3 } })
    M.AddAppearance(w, 1, 109, { { id = 1091, itemID = 5091, owned = true } }, { hide = true, usable = true })
    M.AddAppearance(w, 3, 301, { { id = 3011, itemID = 5301, subclassID = 1, owned = true, equipLoc = "INVTYPE_CLOAK" } }, { usable = true })
    M.AddAppearance(w, 24, 2401, { { id = 24011, itemID = 6241, classID = 2, subclassID = 6, owned = true,
        equipLoc = "INVTYPE_2HWEAPON" } })
    M.AddAppearance(w, 13, 1301, { { id = 13011, itemID = 6131, classID = 2, subclassID = 0, equipLoc = "INVTYPE_WEAPON" } })
    return w
end

local function Boot(coreOptions, wowOptions)
    coreOptions = coreOptions or {}
    coreOptions.characters = coreOptions.characters or { PALADIN, NEVER }
    local world = SampleWorld()
    local addon, core = M.Boot(world, coreOptions, wowOptions)
    M.check(addon:Initialize(), "initialize")
    M.RunTimers()
    return addon, core, world
end

local function Contains(list, needle)
    for _, text in ipairs(list) do if text:find(needle, 1, true) then return true end end
    return false
end

local function SelectTab(page, id)
    page.instance.tabBar.buttons[id]:Click()
    M.RunTimers()
end

-- 1. Registration shapes match Core (AccountView.RegisterPage / Entry.RegisterBusinessEntry).
local addon, core, world = Boot()
do
    local page = core.AccountView._pages.transmog
    M.check(page ~= nil and page.addonName == "YiboTransmog", "page registered for the addon")
    M.check(page.scope == nil, "page has no realm scope")
    M.check(page.previewEnabled == false and page.defaultEnabled == true, "no hover preview; enabled by default")
    local entry = core.Entry.businessEntries.ytm
    M.check(entry and entry.pageID == "transmog" and entry.brokerName == "YiboTransmog", "business entry bound to the page")
    M.check(entry.defaultChannels.minimap == false and entry.defaultChannels.builtinBar == false, "entry channels default off")
    M.check(page.admitted == nil, "nothing admitted before the page opens")
    local ICON = "Interface\\AddOns\\YiboTransmog\\Media\\YiboTransmogIcon"
    M.check(page.icon == ICON and entry.icon == ICON, "page and entry use the addon's own icon")
    local tga = io.open("YiboTransmog/Media/YiboTransmogIcon.tga", "rb")
    M.check(tga ~= nil, "default icon TGA exists")
    if tga then tga:close() end
end

-- 2. Overview: content and absences.
local page
do
    page = M.OpenPage(core, "transmog")
    M.check(page.instance and page.instance.tabBar, "page created with tabs")
    local ids = {}
    for id in pairs(page.instance.tabBar.buttons) do ids[#ids + 1] = id end
    M.equal(#ids, 4, "four tabs")
    M.equal(page.instance.tabBar.activeID, "overview", "overview tab active by default")
    M.check(page.scopeBarShown == false, "scope bar hidden on overview (fixed whole-account)")
    local view = page.instance.views.overview
    local kpi = view.kpiData
    M.equal(kpi.total.value, 5, "total KPI = account total")
    M.check(kpi.today.value ~= nil and kpi.week.value ~= nil and kpi.month.value ~= nil, "three growth KPIs")
    M.check(not view.total:IsEmpty() and not view.today:IsEmpty(), "KPI charts drew")
    -- Trend ranges.
    M.equal(#view.rangeButtons, 3, "trend has 7d / 30d / all")
    M.equal(view.range, "30d", "trend defaults to 30d")
    view.rangeButtons[1]:Click(); M.RunTimers()
    M.equal(view.range, "7d", "7d range selectable")
    M.equal(view.rangeButtons[1].state, "selected", "7d button selected")
    view.rangeButtons[3]:Click(); M.RunTimers()
    M.equal(view.range, "all", "all range selectable")
    -- Composition.
    local sum = 0
    for _, segment in ipairs(view.sourcesData.segments) do sum = sum + segment.value end
    M.equal(sum, 5, "source composition sums to the total")
    M.equal(view.sourcesData.domain, "transmog-source", "source composition uses the Core domain")
    M.check(#view.armorData.segments > 0 and view.armorData.domain == "YiboTransmog.armor", "armor composition drawn")
    M.check(not view.sources:IsEmpty() and not view.armor:IsEmpty(), "composition charts drew")
    -- Heatmap: span rows and weekly delta slots.
    local spans, cells = 0, 0
    for _, row in ipairs(view.heatData.rows) do
        if row.span then spans = spans + 1; M.check(type(row.spanNote) == "string" and row.spanNote ~= "", "span note text")
        else cells = cells + 1; M.check(#row.deltas == #view.heatData.columns, "heat row carries weekly deltas") end
    end
    M.check(spans == 3 and cells > 0, "heatmap has back / shirt / tabard span rows and armor rows")
    M.check(view.heatData.totals == true and not view.heatmap:IsEmpty(), "heatmap drawn with totals")
    -- Weapons.
    M.check(#view.weaponData.left.rows > 0 and #view.weaponData.right.rows > 0, "weapon bars on both sides")
    M.check(not view.weaponLeft:IsEmpty(), "weapon bar chart drew")
    -- Absences: no filter controls, no recent list, no milestone, no share button.
    M.check(view.search == nil and view.source == nil and view.usable == nil and view.armorFilter == nil, "overview has no filters")
    M.check(view.recent == nil and view.recentPool == nil, "overview has no recent list")
    M.check(view.milestone == nil and view.share == nil, "overview has no milestone and no share button")
    local texts = M.VisibleTexts(page.instance)
    for _, word in ipairs({ "里程碑", "分享", "最近入藏", "可用于" }) do
        M.check(not Contains(texts, word), "overview shows no '" .. word .. "'")
    end
    local blocks = {}
    for _, id in ipairs({ "kpi", "trend", "sources", "armor", "heatmap", "weapons" }) do blocks[id] = true end
    for id in pairs(view.blocks) do M.check(blocks[id], "overview block " .. id .. " is in the design") end
    M.check(not Contains(texts, "[YiboTransmog:"), "overview uses no missing locale keys")
    M.check(next(core.missingKeys) == nil, "no missing locale keys after the overview")
end

-- 3. Refresh on DATA_CHANGED (a new source arrives).
do
    local before = page.refreshes
    world.owned[1041] = true
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 1041)
    M.RunTimers()
    M.check(page.refreshes > before, "DATA_CHANGED refreshes the visible page")
    local view = page.instance.views.overview
    M.equal(view.kpiData.total.value, 6, "total KPI follows the new appearance")
    M.equal(view.kpiData.today.value, 1, "today KPI counts it")
    M.check(addon.Pages.lastRefresh.revision == addon:GetRevision(), "page drew the latest revision")
end

-- 4. Collection tab: tree, rows, filters, search, item names.
do
    SelectTab(page, "collection")
    M.equal(page.instance.tabBar.activeID, "collection", "collection tab active")
    M.check(page.scopeBarShown == false, "scope bar hidden on collection")
    local view = page.instance.views.collection
    M.check(view.frame:IsShown() and not page.instance.views.overview.frame:IsShown(), "only the active view is shown")
    M.equal(view.treeModel[1].count, 6, "tree 'all' count = total")
    M.equal(view.result.count, 6, "all owned appearances listed")
    M.equal(#view.visibleRows, 6, "six rows drawn")
    for _, row in ipairs(view.visibleRows) do M.check(row.visualID ~= 109, "hidden helm never listed") end
    -- Category head via the tree.
    for _, button in ipairs(view.treePool.items) do
        if button.item and button.item.categoryID == 1 then button:Click() end
    end
    M.RunTimers()
    M.equal(view.state.categoryID, 1, "tree selects head")
    M.equal(view.result.count, 4, "head lists four owned appearances")
    M.check(view.armor:IsShown(), "armor filter shown for armor-typed slot")
    view.armor:Choose("plate"); M.RunTimers()
    M.equal(view.result.count, 1, "plate filter")
    view.armor:Choose("all"); M.RunTimers()
    view.source:Choose(4); M.RunTimers()
    M.equal(view.result.count, 2, "source-type filter (vendor: 102 and 104)")
    view.source:Choose("all"); M.RunTimers()
    view.usable:Choose("current"); M.RunTimers()
    M.equal(view.result.count, 2, "usable-by-current-character filter")
    view.usable:Choose("all"); M.RunTimers()
    view.search:Type("Item 5031"); M.RunTimers()
    M.equal(view.result.count, 1, "name search")
    view.search:Type(""); M.RunTimers()
    -- First acquisition column: the journal entry for 1041, pre-install otherwise.
    local first, pre = false, false
    for _, row in ipairs(view.visibleRows) do
        if row.visualID == 104 then first = row.cells[4] ~= "安装前已收集" end
        if row.visualID == 101 then pre = row.cells[4] == "安装前已收集" end
    end
    M.check(first and pre, "first-acquisition column: dated after install, bucket before")
    -- Uncached item name shows loading, then the name after ITEM_DATA_LOADED.
    world.items[5021].cached = false
    addon:NotifyChanged("spec"); M.RunTimers()
    local loading
    for _, row in ipairs(view.visibleRows) do if row.visualID == 102 then loading = row.nameState end end
    M.equal(loading, "loading", "uncached name shows loading")
    world.items[5021].cached = true
    M.FireEvent("GET_ITEM_INFO_RECEIVED", 5021, true)
    M.RunTimers()
    local loaded
    for _, row in ipairs(view.visibleRows) do if row.visualID == 102 then loaded = row.nameState end end
    M.equal(loaded, "loaded", "ITEM_DATA_LOADED refreshes the name")
    -- Hover shows the native item tooltip.
    view.rowPool.items[1].scripts.OnEnter(view.rowPool.items[1])
    M.check(M.tooltip.shown, "row hover shows the item tooltip")
    view.rowPool.items[1].scripts.OnLeave(view.rowPool.items[1])
    M.check(not M.tooltip.shown, "row leave hides the tooltip")
end

-- 5. Classes tab: one sample per class, including samples outside the directory.
do
    local usage = addon.Store:GetUsage()
    local druid = addon.Store:Copy(usage[core.characterID])
    druid.usable, druid.level, druid.observedAt = 0, druid.level - 1, druid.observedAt + 1
    usage["Player-2-0004"] = druid
    usage[PALADIN.id] = { class = "PALADIN", level = 60, observedAt = druid.observedAt - 1,
        usable = 1, owned = 5, categories = {} }
    usage["Player-2-0005"] = { class = "PALADIN", level = 60, observedAt = druid.observedAt,
        usable = 2, owned = 5, categories = {} }
    SelectTab(page, "characters")
    M.check(page.scopeBarShown == false, "classes cover the whole account")
    local view = page.instance.views.characters
    M.equal(#view.rendered, 9, "one row for each Forever class")
    local byClass = {}
    for _, row in ipairs(view.rendered) do
        M.check(not byClass[row.class], "class appears only once")
        byClass[row.class] = row
    end
    local current = byClass.DRUID
    M.check(current.scanned and current.cells[4] == "3 / 6", "highest-level scan keeps its own counts")
    M.equal(current.cells[5], "本次采集", "current-session sample marked")
    M.equal(byClass.PALADIN.cells[4], "2 / 5", "newest equal-level scan keeps its historical account total")
    local never = byClass.MAGE
    M.check(not never.scanned and never.cells[4] == "未采集", "never-scanned class shows 未采集")
    for _, frame in ipairs(view.rowPool.items) do
        if frame.class == "DRUID" then frame:Click() end
    end
    M.RunTimers()
    M.check(view.expanded.DRUID and view.detailPool.used > 0, "class expands per-slot detail")
    local texts = M.VisibleTexts(view.frame)
    M.check(Contains(texts, "护甲类型 2"), "detail names the armor reason")
end

-- 6. Journal tab: day groups, pre-install bucket, filters.
do
    SelectTab(page, "journal")
    M.check(page.scopeBarShown == false, "scope bar hidden on journal")
    local view = page.instance.views.journal
    M.equal(#view.model.days, 1, "one day group")
    M.equal(view.model.days[1].newCount, 1, "day header counts the new appearance")
    M.equal(view.renderedDays[1].count, "1 条 · 新外观 1 · 新来源 0", "day breakdown")
    local mark = addon.ItemHooks.badges[view.rowPool.items[1]]
    M.check(mark and mark.shown, "journal badge before hover")
    M.equal(#view.renderedRows, 1, "one journal line")
    local cells = view.renderedRows[1].cells
    M.equal(cells[3], "头部", "journal slot column")
    M.equal(cells[4], "世界掉落", "source has its own column")
    M.equal(cells[5], "新外观", "entry kind has its own column")
    M.equal(cells[6], "Tester", "journal character column uses Core display name")
    M.check(view.model.preInstall == nil, "no install bucket on the 30-day view")
    local list = addon.Journal.List
    addon.Journal.List = function()
        local rows = {}
        for i = 1, 5 do rows[i] = { at = view.model.days[1].dayStart + 100, itemID = 1041, newAppearance = i ~= 1 } end
        return rows
    end
    view.range:Choose("7d"); M.RunTimers()
    M.equal(view.renderedDays[1].count, "5 条 · 新外观 4 · 新来源 1", "five entries across two kinds")
    addon.Journal.List = list
    view.range:Choose("all"); M.RunTimers()
    M.check(view.model.preInstall and view.model.preInstall.appearances == 5, "install bucket on 'all' with count only")
    view.source:Choose(2); M.RunTimers()
    M.equal(view.model.total, 0, "source filter excludes the vendor-less entry")
    M.check(view.model.preInstall == nil, "install bucket hidden under a filter")
    view.source:Choose("all"); M.RunTimers()
    view.character:Choose(core.characterID); M.RunTimers()
    M.equal(view.model.total, 1, "character filter")
    M.check(next(core.missingKeys) == nil, "no missing locale keys on any tab")
end

-- 7. /ytm opens the page through Core; tab selection survives reopen.
do
    -- Core Toggle(pageID) always shows that page (YiboRoster uses the same call).
    core.AccountView.activePageID = nil
    _G.SlashCmdList.YIBOTRANSMOG("")
    M.equal(core.AccountView.activePageID, "transmog", "/ytm opens the page")
    M.equal(core.AccountView.toggled[#core.AccountView.toggled], "transmog", "/ytm passes the page ID to Core Toggle")
    M.equal(page.instance.tabBar.activeID, "journal", "last tab kept")
end

-- 8. Index unavailable: unknown text everywhere, never 0.
do
    local _, core2 = Boot(nil, { missingApi = "GetAllAppearanceSources" })
    local page2 = M.OpenPage(core2, "transmog")
    local view = page2.instance.views.overview
    M.equal(view.kpiData.total.value, "未知", "total KPI unknown when the index is unavailable")
    M.equal(view.kpiData.total.lines[1], "收藏接口不可用，无法统计", "total KPI names the reason")
    M.check(view.sources:IsEmpty() and view.heatmap:IsEmpty() and view.weaponLeft:IsEmpty(), "charts show their empty text")
    M.equal(view.heatmap.emptyText:GetText(), "正在统计", "chart empty text is not a number")
    SelectTab(page2, "collection")
    local collection = page2.instance.views.collection
    M.equal(collection.treeModel[1].count, nil, "tree count unknown")
    M.check(collection.result.ready == false, "collection reports not ready")
    local texts = M.VisibleTexts(collection.frame)
    M.check(Contains(texts, "全部") and Contains(texts, "未知"), "tree shows 未知 instead of 0")
    M.check(Contains(texts, "收藏接口不可用，无法统计"), "collection names the reason")
    SelectTab(page2, "characters")
    local characters = page2.instance.views.characters
    M.check(Contains(M.VisibleTexts(characters.frame), "账号总数尚未统计"), "characters summary unknown")
    for _, row in ipairs(characters.rendered) do
        M.check(not row.scanned and row.cells[4] == "未采集", "no class drawn as 0 without a scan")
    end
end

-- 9. Index not built yet (not logged in): counting state, unknown KPI.
do
    local _, core3 = Boot(nil, { loggedIn = false })
    local page3 = M.OpenPage(core3, "transmog")
    local view = page3.instance.views.overview
    M.equal(view.kpiData.total.value, "未知", "total KPI unknown before the first build")
    M.equal(view.kpiData.today.value, "未知", "growth KPI unknown before the first build")
    M.equal(view.kpiData.total.lines[1], "尚未统计，进入世界后开始", "not-counted state line")
end

-- 10. English catalog covers every page string.
do
    local addon4, core4 = Boot({ language = "en" })
    local page4 = M.OpenPage(core4, "transmog")
    for _, id in ipairs(addon4.Pages.TAB_ORDER) do SelectTab(page4, id) end
    M.check(next(core4.missingKeys) == nil, "English: no missing locale keys")
    M.equal(page4.instance.tabBar.buttons.journal:GetText(), "Log", "English tab title")
end

-- 11. A refused entry is retried without registering the page twice.
do
    local addon5, core5 = M.Boot(SampleWorld(), { failEntryOnce = true })
    M.check(not addon5:Initialize(), "entry refusal stops initialization")
    M.check(core5.AccountView._pages.transmog ~= nil and core5.Entry.businessEntries.ytm == nil, "page kept, entry missing")
    M.check(addon5:Initialize(), "retry initializes")
    M.check(core5.Entry.businessEntries.ytm ~= nil, "entry registered on retry")
end

-- 12. Forever mislabels recipe products as CantCollect, including 0.1.2 records.
do
    local crafted = M.NewWorld()
    M.AddAppearance(crafted, 7, 401, { { id = 4011, itemID = 2853, owned = true, sourceType = 6 } })
    M.AddAppearance(crafted, 4, 402, { { id = 4021, itemID = 10421, owned = true, sourceType = 6 } })
    M.AddAppearance(crafted, 4, 403, { { id = 4031, itemID = 999999, owned = true, sourceType = 6 } })
    M.AddAppearance(crafted, 4, 404, { { id = 4041, itemID = 10421, owned = true, sourceType = 3 } })
    local addon6 = M.Boot(crafted)
    M.check(addon6:Initialize(), "initialize with crafted appearances")
    M.RunTimers()
    local stored = addon6.Journal:RecordAdded({
        sourceID = 4011, visualID = 401, categoryID = 7, itemID = 2853, sourceType = 6,
    }, true)
    M.equal(stored.sourceType, 8, "new record saves the corrected source")
    local db = _G.YiboTransmogForeverDB
    db.journal.entries[1].sourceType = 6
    local upgraded, upgradedCore = M.Boot(crafted, nil, { db = db })
    M.check(upgraded:Initialize(), "initialize from a 0.1.2 record")
    M.RunTimers()
    local page6 = M.OpenPage(upgradedCore, "transmog")
    SelectTab(page6, "journal")
    local journal = page6.instance.views.journal
    journal.source:Choose(8); M.RunTimers()
    M.equal(journal.model.total, 1, "profession filter includes the existing record")
    M.equal(journal.renderedRows[1].cells[4], "专业制造", "old record shows the corrected source")
    M.equal(_G.YiboTransmogForeverDB.journal.entries[1].sourceType, 6, "reading the legacy record leaves saved data intact")
    upgraded.Pages.tabs.journal.Refresh(journal, nil, 500)
    local row = journal.rowPool.items[1]
    for index, cell in ipairs(journal.header.cells) do
        M.equal(cell.points[1][4], row.cells[index].points[1][4], "narrow header and row align")
    end
    local lastCell = row.cells[6]
    M.check(lastCell.points[1][4] + lastCell:GetWidth() <= 500.001, "narrow journal fits the viewport")
    SelectTab(page6, "collection")
    local collection = page6.instance.views.collection
    collection.source:Choose(8); M.RunTimers()
    M.equal(#collection.visibleRows, 2, "profession filter matches both known recipe products")
    M.equal(upgraded.Index:GetVisual(403).sourceType, 6, "unmatched CantCollect source stays unchanged")
    M.equal(upgraded.Index:GetVisual(404).sourceType, 3, "native vendor source takes precedence")
    for _, row in ipairs(collection.visibleRows) do
        M.equal(row.cells[3], "专业制造", "collection row shows profession")
        if row.visualID == 401 then
            M.check(row.cells[4]:find("专业制造", 1, true) ~= nil, "first acquisition also uses the corrected source")
        end
    end
end

M.finish("PagesSpec")
