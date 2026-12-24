-- YiboTransmog data-layer spec: account index build, incremental add/remove,
-- hide-visual exclusion, account vs current character (T6-like data),
-- temporary ownership, unknown vs uncollected, lazy item names and the
-- Common/adapter boundary.
-- Run from the repository root: lua YiboTransmog/_NonRelease/Tests/DataLayerSpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

-- T6-like account: a druid (level 27) logged in. Account owns cloth, leather
-- and plate heads, a leather chest the druid cannot use yet (level), a
-- polearm (weapon type) and a hidden helm. One appearance has two sources.
local function T6World()
    local w = M.NewWorld()
    M.AddAppearance(w, 1, 101, { { id = 1011, itemID = 5011, subclassID = 1, owned = true, sourceType = 2 } }, { usable = true })
    M.AddAppearance(w, 1, 102, { { id = 1021, itemID = 5021, subclassID = 2, owned = true, sourceType = 4 },
        { id = 1022, itemID = 5022, subclassID = 2, owned = true, sourceType = 3 } }, { usable = true })
    M.AddAppearance(w, 1, 103, { { id = 1031, itemID = 5031, subclassID = 4, owned = true, sourceType = 1 } })
    M.AddAppearance(w, 1, 104, { { id = 1041, itemID = 5041, subclassID = 3 } })                     -- not owned
    M.AddAppearance(w, 1, 109, { { id = 1091, itemID = 5091, owned = true } }, { hide = true, usable = true })
    M.AddAppearance(w, 4, 401, { { id = 4011, itemID = 5401, subclassID = 2, owned = true, equipLoc = "INVTYPE_CHEST" } })
    M.AddAppearance(w, 3, 301, { { id = 3011, itemID = 5301, subclassID = 1, owned = true, equipLoc = "INVTYPE_CLOAK" } }, { usable = true })
    M.AddAppearance(w, 24, 2401, { { id = 24011, itemID = 6241, classID = 2, subclassID = 6, owned = true,
        equipLoc = "INVTYPE_2HWEAPON" } })
    M.AddAppearance(w, 15, 1501, { { id = 15011, itemID = 6151, classID = 2, subclassID = 4,
        equipLoc = "INVTYPE_WEAPON" } }, { usable = true })                                           -- not owned
    return w
end

local function Ready(world, coreOptions, wowOptions)
    local addon, core = M.Boot(world, coreOptions, wowOptions)
    M.check(addon:Initialize(), "initialize")
    M.RunTimers()
    return addon, core
end

-- 1. Index build: account algorithm and hide-visual exclusion.
do
    local world = T6World()
    local addon = Ready(world)
    local Index, Stats = addon.Index, addon.Stats
    M.check(Index:IsReady(), "index ready after login")
    local totals = Stats:GetTotals()
    M.equal(totals.total, 6, "account total counts every owned non-hidden appearance")
    M.equal(totals.armor, 5, "armor total")
    M.equal(totals.weapon, 1, "weapon total")
    M.equal(totals.sources, 7, "owned sources behind counted appearances (two for 102)")
    M.equal(totals.unknown, 0, "nothing unknown")
    local head = Index:GetCategoryCounts(1)
    M.equal(head.owned, 3, "head owned excludes the hidden helm")
    M.equal(head.hidden, 1, "hidden helm counted separately")
    M.equal(head.listed, 4, "listed excludes hidden")
    M.equal(Index:GetVisualState(104), "none", "unowned appearance is none")
    M.equal(Index:GetVisual(103).armorColumn, "plate", "plate head classified by item subclass")
    M.equal(Index:GetVisualIDForSource(1022), 102, "source → visual reverse index")
    local owned = Index:ListOwned({ categoryID = 1 })
    M.equal(#owned, 3, "ListOwned excludes hidden")
    for _, row in ipairs(owned) do M.check(row.visualID ~= 109, "hidden helm never listed") end
    local armor = Stats:GetArmorComposition()
    M.equal(armor.cloth, 1, "armor composition cloth"); M.equal(armor.leather, 2, "armor composition leather")
    M.equal(armor.plate, 1, "armor composition plate"); M.equal(armor.common, 1, "armor composition common (back)")
    local heat = Stats:GetHeatmap()
    local byID = {}
    for _, row in ipairs(heat) do byID[row.id] = row end
    M.equal(byID.head.cells.leather.count, 1, "heatmap head × leather")
    M.equal(byID.head.total.count, 3, "heatmap head total excludes hidden")
    M.check(byID.back.span and byID.back.cells == nil and byID.back.total.count == 1, "back is a span row")
    M.check(byID.shirt.span and byID.tabard.span, "shirt and tabard are span rows")
    local sources = Stats:GetSourceComposition()
    local sum = 0
    for _, entry in ipairs(sources) do sum = sum + entry.count end
    M.equal(sum, 6, "source composition sums to the total")
    local bars, groups = Stats:GetWeaponBars()
    local polearm, mace
    for _, bar in ipairs(bars) do
        if bar.categoryID == 24 then polearm = bar elseif bar.categoryID == 15 then mace = bar end
    end
    M.equal(polearm.count, 1, "weapon bar polearm"); M.equal(mace.count, 0, "weapon bar 1H mace (listed, none owned)")
    local twoHand
    for _, group in ipairs(groups) do if group.id == "twoHand" then twoHand = group end end
    M.equal(twoHand.count, 1, "weapon group twoHand")
end

-- 2. Account vs current character (T6): native isCollected is per character.
do
    local world = T6World()
    local addon, core = Ready(world)
    local druid = addon.CharacterUsage:Get(core.characterID)
    M.equal(druid.owned, 6, "druid row: account-owned count")
    M.equal(druid.usable, 3, "druid row: usable = cloth head, leather head, back")
    M.equal(druid.freshness, "current", "druid row is current")
    M.equal(druid.categories[1].unusable.armor, 1, "plate head unusable by armor")
    M.equal(druid.categories[4].unusable.level, 1, "leather chest unusable by level (subclass allowed)")
    M.equal(druid.categories[24].unusable.weapon, 1, "polearm unusable by weapon type")
    M.equal(addon.Index:GetCategoryCounts(1).currentUsable, 2, "category currentUsable is the second layer")
    M.equal(addon.Stats:GetTotals().total, 6, "account total does not depend on the character")
    -- Log in a level 8 paladin on the same account: plate becomes usable, cloth head not.
    local saved = _G.YiboTransmogForeverDB
    world.usable = { [101] = false, [103] = true, [2401] = true, [301] = true }
    local paladin = "Player-1-0009"
    local addon2, core2 = Ready(world, { characterID = paladin, class = "PALADIN", level = 8 }, { db = saved })
    M.equal(addon2.Stats:GetTotals().total, 6, "paladin sees the same account total")
    local row = addon2.CharacterUsage:Get(paladin)
    M.equal(row.usable, 3, "paladin usable = plate head, polearm, back")
    local old = addon2.CharacterUsage:Get(core.characterID)
    M.check(old and old.freshness == "stale" and old.usable == 3, "druid row kept as stale snapshot")
    M.equal(#addon2.CharacterUsage:GetAll(), 2, "rows keyed by Core character ID")
    M.check(addon2.CharacterUsage:Get("Player-1-7777") == nil, "never-scanned character is unknown, not zero")
    local _, why = addon2.CharacterUsage:Get("Player-1-7777")
    M.equal(why, "unknown", "never-scanned reason")
    M.check(core2.characterID == paladin, "paladin core")
end

-- 3. Incremental add / remove without a full rebuild.
do
    local world = T6World()
    local addon = Ready(world)
    local log = M.Listen(addon)
    local Index = addon.Index
    local built = Index:GetStatus().builtAt
    local calls = world.calls.has
    world.owned[1041] = true
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 1041)
    M.check(world.calls.has - calls <= 3, "add re-evaluates only one appearance")
    M.equal(Index:GetCategoryCounts(1).owned, 4, "head owned +1")
    M.equal(addon.Stats:GetTotals().total, 7, "total +1")
    M.equal(Index:GetStatus().builtAt, built, "no rebuild on add")
    local entry = addon.Journal:List()[1]
    M.check(entry and entry.sourceID == 1041 and entry.newAppearance == true, "journal: new appearance")
    M.equal(entry.armorSubclass, 3, "journal keeps armor subclass")
    -- Second source of an owned appearance is not a new appearance.
    M.AddAppearance(world, 99, 9999, { { id = 99991 } }) -- noise category, not in index
    world.owned[1022] = true
    world.sources[1023] = { visualID = 102, itemID = 5023, categoryID = 1, sourceType = 3, quality = 2 }
    table.insert(world.categories[1][2].sources, 1023)
    world.owned[1023] = true
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 1023)
    M.equal(addon.Journal:List()[1].newAppearance, false, "extra source of owned appearance is not new")
    M.equal(addon.Stats:GetTotals().total, 7, "extra source keeps total")
    M.equal(addon.Stats:GetTotals().sources, 9, "extra source raises source count")
    -- Remove (refund): back to the previous state, entry revoked.
    world.owned[1041] = nil
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_REMOVED", 1041)
    M.equal(Index:GetCategoryCounts(1).owned, 3, "head owned −1 after removal")
    M.equal(addon.Journal:GetCount(), 1, "removed entry revoked")
    -- Appearance missing from the built index (added to the native list later).
    M.AddAppearance(world, 4, 402, { { id = 4021, itemID = 5402, subclassID = 1, owned = true, equipLoc = "INVTYPE_CHEST" } })
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 4021)
    M.equal(Index:GetCategoryCounts(4).owned, 2, "unlisted appearance inserted by category hint")
    M.RunTimers()
    M.check(#log.COLLECTION_CHANGED >= 3, "COLLECTION_CHANGED per native change")
    M.check(#log.DATA_CHANGED >= 1, "DATA_CHANGED delivered")
    M.check(#log.DATA_CHANGED < #log.COLLECTION_CHANGED, "DATA_CHANGED coalesced per frame")
    M.check(#log.USAGE_UPDATED >= 1, "usage row refreshed after changes")
    -- Hidden visual added: never a new appearance, never counted.
    world.owned[1091] = nil
    addon.Index:Build("manual")
    M.RunTimers()
    world.owned[1091] = true
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 1091)
    M.equal(addon.Journal:List()[1].newAppearance, false, "hidden visual is never a new appearance")
    M.equal(addon.Index:GetCategoryCounts(1).hidden, 1, "hidden stays outside counts")
end

-- 4. Temporary (conditional) ownership is not counted.
do
    local world = T6World()
    world.owned[1041] = "conditional"
    M.AddAppearance(world, 7, 701, { { id = 7011, itemID = 5701, subclassID = 2, owned = "conditional" },
        { id = 7012, itemID = 5702, subclassID = 2, owned = true } })
    local addon = Ready(world)
    local totals = addon.Stats:GetTotals()
    M.equal(addon.Index:GetVisualState(104), "temporary", "only-conditional appearance is temporary")
    M.equal(addon.Index:GetVisualState(701), "owned", "permanent source wins over a conditional one")
    M.equal(totals.total, 7, "temporary excluded from total")
    M.equal(totals.temporary, 1, "temporary reported separately")
    M.equal(addon.Journal:GetBaseline().appearances, 7, "baseline excludes temporary")
    local state = addon.Index:ResolveItem(5041)
    M.equal(state, addon.Model.STATE.TEMPORARY, "item state temporary")
    M.check(not addon.Rules:IsSafeToSell(state), "temporary is not safe to sell")
    -- New conditional source: journaled as temporary, not in growth.
    M.AddAppearance(world, 8, 801, { { id = 8011, itemID = 5801, subclassID = 2 } })
    addon.Index:Build("manual"); M.RunTimers()
    world.owned[8011] = "conditional"
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 8011)
    local entry = addon.Journal:List({ includeTemporary = true })[1]
    M.check(entry.temporary == true and entry.newAppearance == true, "conditional add journaled as temporary")
    M.equal(#addon.Journal:List(), 0, "temporary hidden from default list")
    M.equal(addon.Stats:GetGrowth().today, 0, "temporary not in today's growth")
    M.equal(addon.Stats:GetTotals().temporary, 2, "two temporary appearances")
    -- Trade window ends: becomes permanent silently; UPDATED reconciles.
    world.owned[8011] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    M.RunTimers()
    M.equal(addon.Index:GetVisualState(801), "owned", "reconciled to owned")
    M.equal(addon.Stats:GetTotals().total, 8, "now counted")
    M.equal(addon.Stats:GetGrowth().today, 1, "now in growth")
    M.check(addon.Journal:List()[1].temporary == nil, "journal entry made permanent")
    -- Refund of the other one: REMOVED revokes; nothing negative.
    world.owned[1041] = nil
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_REMOVED", 1041)
    M.equal(addon.Stats:GetTotals().temporary, 0, "refunded temporary gone")
    M.equal(addon.Stats:GetGrowth().today, 1, "refund does not create negative growth")
end

-- 5. Unknown is distinct from uncollected.
do
    local world = T6World()
    world.failingSources[1041] = true
    world.secretSources[15011] = true
    world.failCategory = 22
    M.AddAppearance(world, 22, 2201, { { id = 22011, itemID = 6221, classID = 2, owned = true } })
    M.AddAppearance(world, 10, 1001, { { id = 10011, itemID = 5101, subclassID = 2, cached = false } })
    local addon = Ready(world)
    local Index, Model = addon.Index, addon.Model
    M.equal(Index:GetVisualState(104), "unknown", "erroring source → unknown")
    M.equal(Index:GetVisualState(1501), "unknown", "secret value → unknown")
    M.equal(Index:GetVisualState(424242), "unknown", "unindexed visual → unknown, not none")
    M.equal(addon.Stats:GetTotals().unknown, 2, "unknown counted separately")
    local counts, why = Index:GetCategoryCounts(22)
    M.check(counts == nil and why == "unavailable", "failed category is unavailable, not zero")
    local bars = addon.Stats:GetWeaponBars()
    for _, bar in ipairs(bars) do
        if bar.categoryID == 22 then M.check(bar.unavailable and bar.count == nil, "unavailable weapon bar has no count") end
    end
    M.equal(addon.Stats:GetTotals().unavailableCategories, 1, "totals report the unavailable category")
    M.equal(Model:Resolve({ hasAppearance = true, source = nil }), Model.STATE.UNKNOWN, "unreadable source → unknown")
    M.equal(Model:Resolve({ hasAppearance = true, source = "none", visual = "none" }), Model.STATE.UNCOLLECTED, "readable none → uncollected")
    M.equal(Model:Resolve({ hasAppearance = true, source = "none", visual = "unknown" }), Model.STATE.UNKNOWN, "unknown visual stays unknown")
    M.equal(Model:Resolve({ hasAppearance = true, source = "none", visual = "owned" }), Model.STATE.SAME_APPEARANCE, "same appearance owned")
    M.equal(Index:ResolveItem(5041), Model.STATE.UNKNOWN, "item with erroring source is unknown")
    M.equal(Index:ResolveItem(5011), Model.STATE.SOURCE_OWNED, "owned source")
    M.equal(Index:ResolveItem(5022), Model.STATE.SOURCE_OWNED, "second owned source")
    world.items[7777] = { classID = 15, subclassID = 0, equipLoc = "INVTYPE_NON_EQUIP" }
    M.equal(Index:ResolveItem(7777), Model.STATE.NO_APPEARANCE, "non-equipment has no appearance")
    -- Before the index exists everything is unknown, not zero.
    local early = M.Boot(T6World(), nil, { loggedIn = false })
    early:Initialize()
    M.check(early.Stats:GetTotals().ready == false and early.Stats:GetTotals().total == nil, "totals not ready → no zero")
    M.equal(early.Index:GetVisualState(101), "unknown", "pre-build visual state unknown")
    M.check(early.CharacterUsage:Get("Player-1-0001") == nil, "no usage row before the first build")
end

-- 6. Lazy item names.
do
    local world = T6World()
    world.items[5021].cached = false
    local addon = Ready(world)
    local log = M.Listen(addon)
    local list = addon.Index:ListOwned({ categoryID = 1 })
    M.check(list[1].name == nil and list[1].itemID ~= nil, "index rows carry item IDs, never names")
    M.check(world.requested == nil or not world.requested[5021], "listing does not request item data")
    local display = addon.Collection:GetItemDisplay(5021)
    M.check(display.loaded == false and display.name == nil, "uncached item: loaded = false")
    M.check(world.requested and world.requested[5021], "uncached item requested on demand")
    M.equal(addon.Collection:CountPendingItems(), 1, "one pending item")
    addon.Collection:GetItemDisplay(5021)
    M.equal(addon.Collection:CountPendingItems(), 1, "repeat request deduplicated")
    world.items[5021].cached = true
    M.FireEvent("GET_ITEM_INFO_RECEIVED", 5021, true)
    M.FireEvent("GET_ITEM_INFO_RECEIVED", 9999, true)
    M.RunTimers()
    M.equal(#log.ITEM_DATA_LOADED, 1, "one ITEM_DATA_LOADED per frame")
    M.check(log.ITEM_DATA_LOADED[1].itemIDs[5021] and not log.ITEM_DATA_LOADED[1].itemIDs[9999], "only requested items reported")
    M.equal(addon.Collection:GetItemDisplay(5021).name, "Item 5021", "name available after load")
    -- Failed load: reported once, then shown as failed instead of loading forever.
    world.items[5031].cached = false
    addon.Collection:GetItemDisplay(5031)
    M.FireEvent("ITEM_DATA_LOAD_RESULT", 5031, false)
    M.RunTimers()
    M.equal(#log.ITEM_DATA_LOADED, 2, "failed load still notifies")
    local failed = addon.Collection:GetItemDisplay(5031)
    M.check(failed.loaded == false and failed.failed == true, "failed item marked failed")
end

-- 7. Common never calls C_* or WoW globals directly (one check per file).
do
    local forbidden = { "%f[%w_]C_%u", "GetServerTime", "WOW_PROJECT_", "issecretvalue", "CreateFrame", "DEFAULT_CHAT_FRAME",
        "GetBuildInfo", "debugprofilestop", "GetItemInfo", "%f[%w_]Unit%u%a*%(", "GetLocale", "_G%.date", "_G%.time",
        "%f[%w_]os%.%a+", "%f[%w_]date%(", "%f[%w_]time%(" }
    local files = { "Namespace", "Model", "Store", "Index", "Journal", "Stats", "CharacterUsage", "Settings", "Hints" }
    for _, name in ipairs(files) do
        local handle = assert(io.open("YiboTransmog/Common/" .. name .. ".lua", "r"))
        local lineNumber, violations = 0, {}
        for line in handle:lines() do
            lineNumber = lineNumber + 1
            local code = line:gsub("%-%-.*$", ""):gsub('"[^"]*"', '""')
            for _, pattern in ipairs(forbidden) do
                if code:find(pattern) then violations[#violations + 1] = lineNumber .. ":" .. pattern end
            end
        end
        handle:close()
        M.check(#violations == 0, "Common/" .. name .. ".lua calls WoW API directly: " .. table.concat(violations, ", "))
    end
end

M.finish("DataLayerSpec")
