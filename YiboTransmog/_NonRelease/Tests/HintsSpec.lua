-- Item hints on all three targets: tooltip appearance line (states, Mists
-- class armor rule, Retail bind note), per-render dedupe across the data
-- processor and OnTooltipSetItem paths, comparison / chat-link tooltips,
-- carried-bag sell line, merchant badges (sale and buyback, page change),
-- quest reward summary per target rule, settings switches, Core gating and
-- the B-005 short-name call. Run from the repository root:
--   lua YiboTransmog/_NonRelease/Tests/HintsSpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local TARGETS = {
    Forever = { toc = "YiboTransmog_Forever.toc", project = 18, modern = true, old = true },
    Mists = { toc = "YiboTransmog_Mists.toc", project = 19, modern = false, old = true },
    Retail = { toc = "YiboTransmog_Mainline.toc", project = 1, modern = true, old = false },
}

local function World()
    local world = M.NewWorld()
    local function Add(visualID, sources, subclass)
        M.AddAppearance(world, 1, visualID, sources, { usable = true })
        for _, source in ipairs(sources) do world.items[source.itemID].subclassID = subclass or 2 end
    end
    Add(100, { { id = 1001, itemID = 501, owned = true } })                 -- source owned
    Add(200, { { id = 2001, itemID = 502, owned = true }, { id = 2002, itemID = 503 } }) -- 503: same appearance
    Add(300, { { id = 3001, itemID = 504 } })                                -- uncollected leather, BoE
    Add(400, { { id = 4001, itemID = 505 } }, 4)                             -- uncollected plate
    Add(500, { { id = 5001, itemID = 506, quality = 0 } })                   -- grey, not yet read as owned
    Add(600, { { id = 6001, itemID = 508, owned = "conditional" } })         -- temporary
    Add(700, { { id = 7001, itemID = 509 } })                                -- uncollected leather
    Add(800, { { id = 8001, itemID = 510 } })                                -- uncollected leather
    world.items[507] = { classID = 4, subclassID = 0, equipLoc = "INVTYPE_FINGER", name = "Ring", cached = true }
    world.items[506].quality = 0
    world.items[504].bindType = 2
    world.items[501].sellPrice = 100
    return world
end

local function ItemIDOf(ref)
    if type(ref) == "string" then return tonumber(ref:match("item:(%d+)")) end
    return ref
end

-- Tooltip mock: scripts (OnTooltipSetItem only on the old architecture),
-- Set* calls render through the data processor and / or OnTooltipSetItem.
local postCalls
local function NewTooltip(name, config)
    local tooltip = { name = name, lines = {}, handlers = {}, shown = false, shows = 0 }
    function tooltip:HasScript(script)
        if script == "OnTooltipSetItem" then return config.old end
        return script == "OnTooltipCleared" or script == "OnHide"
    end
    function tooltip:HookScript(script, handler)
        self.handlers[script] = self.handlers[script] or {}
        table.insert(self.handlers[script], handler)
    end
    function tooltip:Fire(script, ...)
        for _, handler in ipairs(self.handlers[script] or {}) do handler(self, ...) end
    end
    function tooltip:IsForbidden() return false end
    function tooltip:AddLine(text, r, g, b, wrap)
        assert(type(text) == "string" and type(r) == "number", "AddLine needs text and color")
        self.lines[#self.lines + 1] = { text = text, r = r, g = g, b = b, wrap = wrap }
    end
    function tooltip:AddDoubleLine(text, right, r, g, b)
        self:AddLine(text, r, g, b)
        self.lines[#self.lines].right = right
    end
    function tooltip:GetItem() return self.link and "name" or nil, self.link end
    function tooltip:Show() self.shown = true; self.shows = self.shows + 1 end
    function tooltip:IsShown() return self.shown end
    function tooltip:Hide() self.shown = false; self:Fire("OnHide") end
    function tooltip:ClearLines() self.lines = {}; self:Fire("OnTooltipCleared") end
    function tooltip:Render(link)
        self:ClearLines()
        self.link = link
        self.lines[1] = { text = "item" }
        if config.modern then
            for _, callback in ipairs(postCalls) do callback(self, { id = ItemIDOf(link), hyperlink = link }) end
        end
        if config.old then self:Fire("OnTooltipSetItem") end
        self:Show()
    end
    function tooltip:SetHyperlink(link) self:Render(link) end
    function tooltip:SetBagItem(bag, slot) self:Render(_G.BAG_ITEMS[bag] and _G.BAG_ITEMS[bag][slot]) end
    return tooltip
end

local function Texts(tooltip)
    local list = {}
    for index = 2, #tooltip.lines do list[#list + 1] = tooltip.lines[index].text end
    return table.concat(list, " | ")
end

local function Count(tooltip, needle)
    local count = 0
    for _, line in ipairs(tooltip.lines) do
        if line.text:find(needle, 1, true) or (line.right and line.right:find(needle, 1, true)) then count = count + 1 end
    end
    return count
end

local function Boot(targetName, coreOptions)
    local config = TARGETS[targetName]
    local world = World()
    M.InstallWoW(world, { projectID = config.project })
    _G.WOW_PROJECT_MISTS_CLASSIC, _G.WOW_PROJECT_MAINLINE = 19, 1
    _G.YiboTransmogMistsDB, _G.YiboTransmogRetailDB = nil, nil
    if targetName == "Retail" then
        _G.GetBuildInfo = function() return "12.1.7", "71423", "", 120107 end
        _G.UnitClass = function() return "Druid", "DRUID", 11 end
        _G.C_SpecializationInfo = { GetAllClassIDs = function() return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13 } end }
        local shown = 11
        _G.C_TransmogCollection.GetClassFilter = function() return shown end
        _G.C_TransmogCollection.SetClassFilter = function(id) shown = id end
        _G.C_TransmogCollection.PlayerCanCollectSource = function(sourceID) return true, sourceID ~= 4001 end
    elseif targetName == "Mists" then
        _G.GetBuildInfo = function() return "5.5.4", "71317", "", 50504 end
    end
    _G.C_Item.GetItemInfoInstant = function(ref)
        local itemID = ItemIDOf(ref)
        local item = world.items[itemID]
        if not item then return nil end
        return itemID, "type", "sub", item.equipLoc, 0, item.classID, item.subclassID
    end
    _G.C_Item.GetItemInfo = function(ref)
        local item = world.items[ItemIDOf(ref)]
        if not item or not item.cached then return nil end
        return item.name, "link", item.quality or 2, 10, 1, "t", "s", 1, item.equipLoc, 12345,
            item.sellPrice == nil and 25 or item.sellPrice, item.classID, item.subclassID, item.bindType or 1
    end
    postCalls = {}
    _G.Enum.TooltipDataType = { Item = 0 }
    _G.TooltipDataProcessor = config.modern and {
        AddTooltipPostCall = function(dataType, callback)
            assert(dataType == 0, "Item post-call")
            postCalls[#postCalls + 1] = callback
        end,
    } or nil
    _G.hooksecurefunc = function(object, method, hook)
        if type(object) == "string" then object, method, hook = _G, object, method end
        local original = object[method]
        object[method] = function(...)
            local results = { original(...) }
            hook(...)
            return unpack(results)
        end
    end
    _G.BAG_ITEMS = { [0] = {}, [5] = {} }
    _G.NUM_BAG_SLOTS = 4
    for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2",
        "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
        _G[name] = NewTooltip(name, config)
    end
    -- Merchant frame with two buttons; MerchantFrame_Update* are Blizzard globals.
    _G.MERCHANT_ITEMS_PER_PAGE, _G.BUYBACK_ITEMS_PER_PAGE = 2, 2
    _G.MerchantFrame = M.NewRegion("Frame")
    _G.MerchantFrame.selectedTab = 1
    _G.MerchantFrame:Hide()
    _G.MERCHANT = { page = 1, items = { M.ItemLink(504), M.ItemLink(501), M.ItemLink(509), M.ItemLink(503) },
        buyback = { M.ItemLink(510), M.ItemLink(502) } }
    for slot = 1, 2 do
        local button = M.NewRegion("Button")
        button.GetID = function() return (_G.MERCHANT.page - 1) * 2 + slot end
        _G["MerchantItem" .. slot .. "ItemButton"] = button
    end
    _G.GetMerchantItemLink = function(index) return _G.MERCHANT.items[index] end
    _G.GetBuybackItemLink = function(index) return _G.MERCHANT.buyback[index] end
    _G.MerchantFrame_UpdateMerchantInfo = function() end
    _G.MerchantFrame_UpdateBuybackInfo = function() end
    -- Quest frame with one fixed reward and four choices.
    _G.QuestFrame = M.NewRegion("Frame")
    _G.QuestFrame:Hide()
    _G.QUEST = { reward = { M.ItemLink(504) }, choice = { M.ItemLink(505), M.ItemLink(509), M.ItemLink(510), M.ItemLink(501) } }
    _G.GetNumQuestRewards = function() return #_G.QUEST.reward end
    _G.GetNumQuestChoices = function() return #_G.QUEST.choice end
    _G.GetQuestItemLink = function(kind, index) return _G.QUEST[kind][index] end

    local core = M.InstallCore(coreOptions)
    local addon = M.LoadAddon("YiboTransmog", config.toc)
    M.FireEvent("ADDON_LOADED", "YiboTransmog")
    M.RunTimers()
    return addon, core, world
end

local function Hover(tooltip, itemID) tooltip:SetHyperlink(M.ItemLink(itemID)); return Texts(tooltip) end

local check = "|A:common-icon-checkmark:14:14|a"
local cross = "|A:common-icon-redx:14:14|a"
local other = "幻化：同外观已收集    来源 1/2 | 物品 #503（当前） | 物品 #502"

-- Native account source fixtures, independent of the visible wardrobe list.
do
    local addon, _, world = Boot("Forever")
    local tip = GameTooltip
    M.AddAppearance(world, 1, 48890, { { id = 123750, itemID = 10501 }, { id = 272272, itemID = 87213, owned = true } })
    M.AddAppearance(world, 1, 52976, { { id = 138783, itemID = 28437, owned = true }, { id = 276718, itemID = 94581 } })
    M.equal(Hover(tip, 10501), "幻化：同外观已收集    来源 1/2 | 物品 #10501（当前） | 物品 #87213", "48890 exact ownership")
    M.equal(Hover(tip, 28437), "幻化：已收集    来源 1/2 | 物品 #28437（当前） | 物品 #94581", "52976 exact ownership")
    local nativeItem = C_TransmogCollection.GetItemInfo
    C_TransmogCollection.GetItemInfo = function() return 48890, nil end
    M.equal(Hover(tip, 87213), "幻化：未知", "partial appearance not treated as no appearance")
    C_TransmogCollection.GetItemInfo = nativeItem
    Hover(tip, 87213)
    M.equal(Count(tip, "1/2"), 1, "partial item mapping retries")
    local calls = world.calls.has
    Hover(tip, 28437)
    M.equal(world.calls.has, calls, "cached tooltip skips ownership scan")
    world.secretSources[276718] = true
    addon:NotifyChanged("test")
    Hover(tip, 28437)
    M.equal(Count(tip, "1/2（1 个未知）"), 1, "unknown disclosed")
    M.equal(Count(tip, cross), 0, "unknown is not missing")
    world.secretSources[276718] = nil
    Hover(tip, 28437)
    M.equal(Count(tip, cross), 1, "unknown not cached")

    local sources = { { id = 9090, itemID = 900 }, { id = 9090, itemID = 900 } }
    for i = 1, 9 do sources[#sources + 1] = { id = 9090 + i, itemID = 900, owned = i == 9 } end
    M.AddAppearance(world, 1, 900, sources)
    local lines = addon.Hints:TooltipLines({ state = "uncollected", details = { visualID = 900, sourceID = 9098 } })
    M.equal(lines[1].text, "幻化：同外观已收集    来源 1/10（另2条）", "distinct source IDs, count hidden ownership")
    M.equal(lines[2].text, "物品 #900 · #9098（当前）", "current variant promoted")
    M.equal(#lines, 9, "bounded list")

    local result = { state = "uncollected", details = { visualID = 900, sourceID = 9098 } }
    local settings = addon.Store.db.settings
    for _, limit in ipairs({ 20, 1, 0, 4 }) do
        settings.sourceLimit = limit
        local rows = addon.Hints:TooltipLines(result)
        local extra = limit > 0 and limit < 10 and ("（另" .. (10 - limit) .. "条）") or ""
        M.equal(rows[1].text, "幻化：同外观已收集    来源 1/10" .. extra, "hidden source decides headline")
        M.equal(rows[1].text:match("来源 %d+/%d+"), "来源 1/10", "full progress at limit " .. limit)
        M.equal(#rows, 1 + math.min(10, limit), "visible count " .. limit)
        if limit == 20 then M.equal(rows[11].text, "物品 #900 · #9099", "last variant visible") end
    end
    world.failingSources[9099] = true
    M.now = M.now + 1
    lines = addon.Hints:TooltipLines(result)
    M.equal(lines[1].text, "幻化：未知    来源 0/10（1 个未知）（另6条）", "unreadable hidden source prevents negative")
    M.equal(lines[1].text:match("来源 .-未知）"), "来源 0/10（1 个未知）", "unknown outside cap disclosed")
    world.failingSources[9099] = nil
    M.equal(addon.Hints:TooltipLines(result)[1].text, "幻化：同外观已收集    来源 1/10（另6条）", "unknown recovers without event")
    settings.sourceLimit = nil

    local nativeList = C_TransmogCollection.GetAllAppearanceSources
    for _, list in ipairs({ {}, { 9098, 9090, [7] = 9099 }, { 9098, 0 }, { 9098, 1.5 }, { 9090, 9099 } }) do
        C_TransmogCollection.GetAllAppearanceSources = function() return list end
        lines = addon.Hints:TooltipLines(result)
        M.equal(#lines, 1, "no misleading progress for partial data")
        M.equal(lines[1].text, "幻化：未知", "no false negative for partial list")
    end
    C_TransmogCollection.GetAllAppearanceSources = nil
    M.equal(addon.Hints:TooltipLines(result)[1].text, "幻化：未知", "native list missing")
    C_TransmogCollection.GetAllAppearanceSources = nativeList
    M.equal(addon.Hints:TooltipLines(result)[1].text, "幻化：同外观已收集    来源 1/10（另2条）", "list recovers immediately")
    C_TransmogCollection.GetAllAppearanceSources = function() return { 9098, 9090, { __secret = true } } end
    local partial = addon.Hints:TooltipLines({ state = "sourceOwned", details = { visualID = 900, sourceID = 9098 } })
    M.equal(#partial, 1, "unreadable source ID suppresses incomplete denominator")
    C_TransmogCollection.GetAllAppearanceSources = nativeList

    function tip:GetName() return "GameTooltip" end
    function tip:NumLines() return #self.lines end
    world.items[87213].name, world.items[87213].cached = nil, false
    addon:NotifyChanged("test")
    Hover(tip, 10501)
    M.check(world.requested[87213] and Count(tip, "物品 #87213") == 1, "pending name requested and identified")
    local region = M.NewRegion("FontString")
    _G.GameTooltipTextLeft4 = region
    region:SetText(tip.lines[4].text)
    world.items[87213].name, world.items[87213].cached = "Art Template Plate Belt - Plate_RaidDeathKnight_M_01 - Red", true
    addon.Collection:OnItemData(87213, true)
    addon.Messages:Fire(addon.MESSAGE.ITEM_DATA_LOADED, { itemIDs = { [87213] = true } })
    M.equal(region:GetText(), "美术模板 · 腰带", "open tooltip patched in place")
    M.equal(#tip.lines, 4, "async update does not append")
    _G.GameTooltipTextLeft4 = nil

    local chest = "Art Template Plate Chest - Plate_RaidWarrior_L_01 - Black"
    local samples = {}
    for i, name in ipairs({ "碎信胸甲", chest, "回响之环护胸", "回响之环战铠", "Hidden", "Hidden" }) do
        samples[i] = { id = 8000 + i, itemID = 7000 + i, name = name, owned = i == 1, quality = 4 }
    end
    M.AddAppearance(world, 1, 8000, samples)
    settings.sourceLimit = 4
    M.equal(Hover(tip, 7001), "幻化：已收集    来源 1/6（另2条） | 碎信胸甲（当前） | 美术模板 · 胸甲 | 回响之环护胸 | 回响之环战铠", "chest snapshot")
    M.equal(#tip.lines - 1, 5, "one header and four details")
    M.equal(tip.lines[3].right, check, "current right check")
    M.equal(tip.lines[4].right, cross, "template right cross")
    M.equal(tip.lines[3].r, ITEM_QUALITY_COLORS[4].r, "source quality")
    world.items[7002].name = "碎信胸甲"
    local getSource = C_TransmogCollection.GetSourceInfo
    C_TransmogCollection.GetSourceInfo = function(id)
        local info = getSource(id)
        if id == 8002 then info.name = chest end
        return info
    end
    addon:NotifyChanged("test")
    Hover(ShoppingTooltip1, 7001)
    M.equal(ShoppingTooltip1.lines[4].text, "碎信胸甲 · #8002", "localized item beats internal source on comparison")
    M.equal(ShoppingTooltip1.lines[3].text, "碎信胸甲 · #8001（当前）", "same name distinct source")
    settings.sourceLimit = 0
    M.equal(Hover(tip, 7001), "幻化：已收集    来源 1/6", "zero no overflow")
    M.equal(#tip.lines - 1, 1, "one rendered summary")

    settings.sourceLimit = 4
    local belts = {}
    for i, name in ipairs({ "沃拉的染血腰带", "装甲断牙护腰", world.items[87213].name,
        "强化灵猴束腰", "Hidden", "Hidden", "Hidden" }) do
        belts[i] = { id = 8200 + i, itemID = 7200 + i, name = name, owned = i == 1 }
    end
    M.AddAppearance(world, 1, 8200, belts)
    M.equal(Hover(tip, 7201), "幻化：已收集    来源 1/7（另3条） | 沃拉的染血腰带（当前） | 装甲断牙护腰 | 美术模板 · 腰带 | 强化灵猴束腰", "belt snapshot")
    M.equal(#tip.lines - 1, 5, "belt four details")
    M.equal(Count(tip, "Plate_"), 0, "no internal asset code")
end

do
    local addon, _, world = Boot("Mists")
    local tip = GameTooltip
    for _, q in ipairs({ 0, 1 }) do
        world.items[506].quality = q
        addon.Hints:Invalidate()
        BAG_ITEMS[0][3] = M.ItemLink(506)
        tip:SetBagItem(0, 3)
        M.equal(Count(tip, "幻化"), 0, "no bag claim for excluded quality")
        M.equal(addon.ItemHooks.BadgeIcon(506), nil, "excluded bag badge")
        M.equal(addon.Crafting:Missing(506), false, "excluded from account filter")
    end
    world.items[509].cached = false
    M.equal(addon.ItemHooks.BadgeIcon(509), nil, "quality pending")
    world.items[509].cached = true
    M.equal(addon.ItemHooks.BadgeIcon(509), addon.ItemHooks.BADGE_ICON, "quality retry")
end

-- 1. Tooltip states on every target ------------------------------------------------
for _, targetName in ipairs({ "Forever", "Mists", "Retail" }) do
    local addon, core, world = Boot(targetName)
    local label = targetName .. ": "
    M.check(addon.initialized and addon.Index:IsReady(), label .. "boots with index ready")
    local status = addon.ItemHooks:GetStatus()
    M.equal(status.dataProcessor, TARGETS[targetName].modern, label .. "data processor installed where present")
    M.check((status.scripts > 0) == TARGETS[targetName].old, label .. "OnTooltipSetItem hooks on the old architecture")
    M.check(status.bag and status.merchant, label .. "bag and merchant hooks installed")
    local tip = _G.GameTooltip
    M.equal(Hover(tip, 501), "幻化：已收集", label .. "source owned")
    M.equal(Hover(tip, 503), other, label .. "same appearance, other source")
    M.equal(Hover(tip, 508), "幻化：临时入藏 | 交易或退货后失去", label .. "temporary with note")
    M.equal(Hover(tip, 507), "", label .. "ring: no appearance, no line")
    local leather = Hover(tip, 504)
    if targetName == "Forever" then
        M.equal(leather, "幻化：未收集", label .. "uncollected, no bind note on Forever")
        M.equal(Hover(tip, 505), "幻化：未收集", label .. "plate collectable by any class")
    elseif targetName == "Mists" then
        M.equal(leather, "幻化：未收集 | 绑定后学会", label .. "BoE note")
        M.equal(Hover(tip, 505), "幻化：未收集（当前角色护甲不符）", label .. "Mists class armor rule (druid, plate)")
    else
        M.equal(leather, "幻化：未收集 | 绑定后学会", label .. "Retail BoE learned once bound")
        M.equal(Hover(tip, 505), "幻化：未收集", label .. "Retail account BoP")
    end
    world.items[505].bindType = 2
    addon.Hints:OnSettingsChanged()
    M.equal(addon.Hints:Describe(505).state, addon.Model.STATE.UNCOLLECTED, label .. "account BoE")
    world.items[505].bindType = 1
    addon.Hints:OnSettingsChanged()
    -- Uncollected state colored with the Core accent token, settled with muted.
    tip:SetHyperlink(M.ItemLink(504))
    M.equal(tip.lines[2].r, core.UITheme.Colors.accent[1], label .. "uncollected uses theme accent")
    tip:SetHyperlink(M.ItemLink(501))
    M.equal(tip.lines[2].r, core.UITheme.Colors.muted[1], label .. "source owned uses theme muted")

    -- Dedupe: one line per render even when every hook path fires twice.
    tip:SetHyperlink(M.ItemLink(504))
    tip:Fire("OnTooltipSetItem")
    for _, callback in ipairs(postCalls) do callback(tip, { id = 504 }) end
    M.equal(Count(tip, "幻化："), 1, label .. "line added once per render")
    tip:Hide()
    tip:SetHyperlink(M.ItemLink(504))
    M.equal(Count(tip, "幻化："), 1, label .. "next render shows the line again")

    -- Chat links and comparison tooltips.
    _G.ItemRefTooltip:SetHyperlink(M.ItemLink(503))
    M.equal(Count(_G.ItemRefTooltip, "幻化："), 1, label .. "ItemRefTooltip (chat link)")
    for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1" }) do
        _G[name]:SetHyperlink(M.ItemLink(501))
        M.equal(Count(_G[name], "幻化："), 1, label .. name .. " (comparison)")
    end

    -- Cheap: a second render of the same item reads the cache.
    local resolves = 0
    local original = addon.Index.ResolveItem
    addon.Index.ResolveItem = function(...) resolves = resolves + 1; return original(...) end
    Hover(tip, 501); Hover(tip, 501); Hover(tip, 501)
    M.equal(resolves, 0, label .. "repeated renders hit the cache")
    addon:NotifyChanged("test")
    Hover(tip, 501)
    M.equal(resolves, 1, label .. "data revision invalidates the cache")
    addon.Index.ResolveItem = original

    -- 2. Carried bag: sell line; bank bag: none.
    _G.BAG_ITEMS[0][1] = M.ItemLink(501)
    _G.BAG_ITEMS[0][2] = M.ItemLink(504)
    _G.BAG_ITEMS[0][3] = M.ItemLink(506)
    _G.BAG_ITEMS[5][1] = M.ItemLink(503)
    tip:SetBagItem(0, 1)
    M.equal(Texts(tip), "幻化：已收集 | 可出售", label .. "bag: collected item safe to sell")
    M.equal(Count(tip, "可出售"), 1, label .. "sell line once")
    tip:SetBagItem(0, 2)
    M.equal(Count(tip, "可出售"), 0, label .. "uncollected bag item not marked")
    tip:SetBagItem(5, 1)
    M.equal(Texts(tip), other, label .. "bank bag: no sell line")
    tip:SetBagItem(0, 3)
    M.equal(Count(tip, "可出售"), targetName == "Forever" and 1 or 0, label .. "grey unlocked on loot only on Forever")
    M.check(tip.shows >= 2, label .. "tooltip relaid out after the bag line")

    -- Visible bag slots and journal rows are reused without a tooltip.
    local function Visible() return true end
    local bag, row = M.NewRegion("Button"), M.NewRegion("Button")
    bag.IsVisible, row.IsVisible = Visible, Visible
    bag.GetBagID = function() return 0 end
    bag.GetID = function() return 2 end
    bag.SetItemButtonTexture = function() end
    row.Icon, row.link = {}, M.ItemLink(504)
    _G.EUI_MainBagFrame = { IsVisible = Visible, GetChildren = function() return bag end }
    _G.EncounterJournal = { IsVisible = Visible, GetChildren = function() return row end }
    _G.C_Container = { GetContainerItemLink = function(id, slot) return BAG_ITEMS[id][slot] end }
    local marks = addon.ItemHooks.badges
    addon.ItemHooks:RefreshIcons()
    M.check(marks[bag] and marks[bag].shown and marks[row] and marks[row].shown, label .. "bag and journal")
    M.equal(marks[row].points[1][1], "BOTTOMRIGHT", label .. "consistent corner")
    local function Symbol(mark)
        M.check(mark.icon.shown ~= mark.text.shown, label .. "exactly one symbol")
        return mark.icon.shown and mark.icon.atlas or mark.text:GetText()
    end
    row.link, _G.BAG_ITEMS[0][2] = M.ItemLink(501), nil
    addon.ItemHooks:RefreshIcons()
    M.check(not marks[bag].shown and marks[row].shown, label .. "empty and recycled slots")
    M.equal(Symbol(marks[row]), addon.ItemHooks.OWNED_ICON, label .. "recycled row switches to check")
    if targetName == "Mists" then
        local current = core.Characters.GetCurrent
        core.Characters.GetCurrent = function() return { class = "HUNTER", level = 90 } end
        world.items[501].subclassID = 4
        addon.Hints:OnSettingsChanged()
        addon.ItemHooks:RefreshIcons()
        M.equal(Symbol(marks[row]), addon.ItemHooks.RESTRICTED_ICON, "hunter viewing owned plate gets restriction")
        M.equal(Hover(tip, 501), "幻化：已收集", "account still owns source")
        world.items[501].subclassID = 2
        core.Characters.GetCurrent = current
        addon.Hints:OnSettingsChanged()
    end
    local function NewItem()
        local button = M.NewRegion("Button")
        button.IsVisible, button.Icon = Visible, {}
        return button
    end
    local overlay
    _G.EUI_MainBagFrame.RegisterItemOverlayIcon = function(_, fn) overlay = fn end
    addon.ItemHooks:InstallIcons()
    bag._textOverlay = NewItem()
    overlay(bag, { info = { hyperlink = M.ItemLink(504) } })
    addon.ItemHooks:RefreshIcons()
    M.check(marks[bag].shown, label .. "overlay survives unavailable bag coordinates")
    local function HoverAndLeave(owner, id, during)
        tip.GetOwner = function() return owner end
        tip:SetHyperlink(M.ItemLink(id))
        if during then during() end
        if owner.scripts.OnLeave then owner.scripts.OnLeave(owner) end
        tip.GetOwner = nil
    end
    local custom = NewItem()
    overlay(custom, { itemLink = M.ItemLink(501) })
    HoverAndLeave(custom, 501)
    M.check(marks[custom].shown, label .. "custom bag survives leave without item fields")
    HoverAndLeave(row, 504)
    M.equal(Symbol(marks[row]), addon.ItemHooks.OWNED_ICON, label .. "tooltip cannot overwrite journal source")
    local fallback = NewItem()
    HoverAndLeave(fallback, 504)
    M.check(marks[fallback] and not marks[fallback].shown, label .. "transient mark removed")
    HoverAndLeave(fallback, 504, function() overlay(fallback, { itemLink = M.ItemLink(501) }) end)
    M.check(marks[fallback].shown, label .. "overlay acquired during hover survives leave")
    overlay(bag, {})
    M.check(not marks[bag].shown, label .. "overlay clears recycled slot")
    local quest, auction, mail, trade, loot, guild = NewItem(), NewItem(), NewItem(), NewItem(), NewItem(), NewItem()
    local function Link() return M.ItemLink(504) end
    quest.objectType, quest.type, quest.GetID = "item", "choice", function() return 1 end
    local action = NewItem()
    action.action = 1
    _G.ActionButton1, _G.GetActionInfo = action, function() return "item", 504 end
    local previousQuest = _G.GetQuestItemLink
    _G.GetQuestItemLink = Link
    auction.GetElementData = function() return { itemKey = { itemID = 504 } } end
    _G.EncounterJournal.GetChildren = function() return quest, auction end
    _G.OpenMailAttachmentButton1, _G.GetInboxItemLink = mail, Link
    _G.TradePlayerItem1ItemButton, _G.GetTradePlayerItemLink = trade, Link
    _G.LootButton1, _G.GetLootSlotLink = loot, Link
    _G.GuildBankFrame, _G.GuildBankColumn1Button1 = { IsVisible = Visible }, guild
    _G.GetCurrentGuildBankTab, _G.GetGuildBankItemLink = function() return 1 end, Link
    HoverAndLeave(guild, 503, function()
        M.equal(Texts(tip), other, label .. "guild bank uses shared progress without sell hint")
    end)
    if targetName == "Forever" then
        local drop, attachment = NewItem(), NewItem()
        drop.icon, drop.__it = M.NewRegion("Texture"), { 504 }
        attachment.itemLink = Link()
        local book, scroll, child = M.NewRegion("Frame"), M.NewRegion("ScrollFrame"), M.NewRegion("Frame")
        book.IsVisible, scroll.IsVisible, child.IsVisible = Visible, Visible, Visible
        book.GetChildren = function() return scroll end
        scroll.GetScrollChild = function() return child end
        scroll.GetChildren = function() end
        drop.GetObjectType = function() return "Button" end
        _G.DungeonsForever_MainFrame = book
        addon.ItemHooks:InstallIcons()
        M.RunTimers()
        child.GetChildren = function() return drop end
        local tick = book:GetScript("OnUpdate")
        tick(book, 0.3)
        M.RunTimers()
        M.check(marks[drop] and marks[drop].shown, "late loot before mouseover")
        marks[drop]:Hide()
        for i = 1, 4 do tick(book, 0.3) end
        M.check(marks[drop].shown, "hidden mark recovers without hover")
        drop.__it = nil
        tick(book, 0.3)
        M.RunTimers()
        M.check(not marks[drop].shown, "empty page clears old loot")
        drop.__it = { "504" }
        tick(book, 0.3)
        M.RunTimers()
        M.check(marks[drop].shown, "numeric string item on reopen")
        _G.MailFrame = { IsVisible = Visible, GetChildren = function() return attachment end }
        addon.ItemHooks:RefreshIcons()
        M.check(marks[drop].shown and marks[attachment].shown, "Forever loot and inbox before hover")
        drop.__it, attachment.itemLink = nil, nil
        addon.ItemHooks:RefreshIcons()
        M.check(not marks[drop].shown and not marks[attachment].shown, "empty recycled buttons")
        _G.DungeonsForever_MainFrame, _G.MailFrame = nil, nil
    end
    if targetName == "Mists" then
        local bank, column, browse, cell, nd, native = NewItem(), NewItem(), NewItem(), NewItem(), NewItem(), NewItem()
        _G.BankFrameItem1 = bank
        _G.GuildBankFrame.Columns = { [2] = { Buttons = { [1] = column } } }
        _G.GetGuildBankItemLink = function(tab, slot) if slot == 1 or slot == 15 then return Link() end end
        _G.BrowseButton1Item, _G.BrowseScrollFrame = browse, {}
        _G.FauxScrollFrame_GetOffset = function() return 10 end
        _G.GetAuctionItemLink = function(kind, i) if kind == "list" and i == 11 then return Link() end end
        cell.rowData = { itemLink = Link() }
        _G.AuctionFrame = { IsVisible = Visible, GetChildren = function() return cell end }
        local modern, plugin = NewItem(), NewItem()
        modern.Icon = M.NewRegion("Texture")
        modern.Icon.GetPoint = function() end
        modern.Icon:SetSize(20, 20)
        modern.rowData = { itemKey = { itemID = 504 } }
        plugin.rowData = { itemKey = { itemID = 501 } }
        plugin.Populate = function(self, data) self.rowData = data end
        _G.AuctionHouseFrame = { IsVisible = Visible, GetChildren = function() return modern, plugin end }
        addon.ItemHooks:InstallIcons()
        M.FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        M.RunTimers()
        M.check(marks[modern] and marks[modern].shown and marks[modern]:GetWidth() == 11, "modern small icon before hover")
        M.check(marks[plugin] and marks[plugin].shown, "auctionator item key")
        plugin:Populate({})
        M.check(not marks[plugin].shown, "filter clears row")
        plugin:Populate({ itemLink = Link() })
        M.check(marks[plugin].shown, "scroll restores item")
        modern.rowData = { itemKey = { itemID = 501, battlePetSpeciesID = 2 } }
        M.FireEvent("ITEM_KEY_ITEM_INFO_RECEIVED")
        M.RunTimers()
        M.check(not marks[modern].shown, "reused pet key clears badge")
        local box = { SetDataProvider = function() end }
        local result = NewItem()
        result.rowData = { itemLink = Link() }
        _G.CollectionatorSummaryTabFrame = { IsVisible = Visible, GetChildren = function() return result end,
            TMogView = { ResultsListing = { ScrollArea = { ScrollBox = box } } } }
        addon.ItemHooks:RefreshIcons()
        M.check(marks[result] and marks[result].shown, "Collectionator before hover")
        result.rowData = {}
        box:SetDataProvider({})
        M.RunTimers()
        M.check(not marks[result].shown, "Collectionator provider changed")
        _G.CollectionatorSummaryTabFrame = nil
        _G.AuctionHouseFrame = nil
        nd.bagId, nd.slotId = 5, 1
        _G.NDui_BackpackSlot1 = nd
        _G.ContainerFrame1 = { IsVisible = Visible, GetChildren = function() return native end, GetID = function() return 0 end }
        native.GetName = function() return "ContainerFrame1Item9" end
        native.GetParent = function() return _G.ContainerFrame1 end
        native.GetID = function() return 1 end
        BAG_ITEMS[-1] = { Link() }
        M.FireEvent("AUCTION_ITEM_LIST_UPDATE")
        M.RunTimers()
        for name, button in pairs({ bank = bank, guildColumn = column, browse = browse, auctionator = cell, nd = nd, native = native }) do
            M.check(marks[button] and marks[button].shown, label .. name .. " before hover")
        end
        cell.rowData, BAG_ITEMS[-1], _G.GetAuctionItemLink = {}, {}, nil
        addon.ItemHooks:RefreshIcons()
        M.check(not marks[bank].shown and not marks[browse].shown and not marks[cell].shown, "clears reused MoP slots")
        _G.BankFrameItem1, _G.BrowseButton1Item, _G.BrowseScrollFrame, _G.FauxScrollFrame_GetOffset = nil, nil, nil, nil
        _G.AuctionFrame, _G.NDui_BackpackSlot1, _G.ContainerFrame1 = nil, nil, nil
    end
    addon.ItemHooks:RefreshIcons()
    for name, button in pairs({ action = action, quest = quest, auction = auction, mail = mail, trade = trade, loot = loot, guild = guild }) do
        M.equal(not not (marks[button] and marks[button].shown), name ~= "quest" or targetName ~= "Forever", label .. name .. " badge")
    end
    addon.Settings:Set("merchantBadge", false)
    addon.ItemHooks:RefreshIcons()
    M.check(not (marks[quest] and marks[quest].shown) and not marks[auction].shown, label .. "switch clears visible badges")
    addon.Settings:Set("merchantBadge", true)
    _G.GetActionInfo = function() return "spell", 504 end
    addon.ItemHooks:RefreshIcons()
    M.check(not marks[action].shown, label .. "action changed to spell")
    _G.ActionButton1, _G.GetActionInfo = nil, nil
    _G.GetQuestItemLink = previousQuest
    _G.GuildBankFrame, _G.GuildBankColumn1Button1, _G.GetCurrentGuildBankTab, _G.GetGuildBankItemLink = nil, nil, nil, nil
    _G.OpenMailAttachmentButton1, _G.GetInboxItemLink, _G.TradePlayerItem1ItemButton, _G.GetTradePlayerItemLink = nil, nil, nil, nil
    _G.LootButton1, _G.GetLootSlotLink = nil, nil
    _G.EUI_MainBagFrame, _G.EncounterJournal, _G.C_Container = nil, nil, nil

    -- 3. Merchant badges.
    local badges = addon.ItemHooks.badges
    local button1, button2 = _G.MerchantItem1ItemButton, _G.MerchantItem2ItemButton
    _G.MerchantFrame:Show()
    M.FireEvent("MERCHANT_SHOW")
    M.check(badges[button1] and badges[button1].shown, label .. "merchant: new appearance badged")
    M.check(badges[button2] and badges[button2].shown, label .. "merchant: collected item checked")
    button1.Icon, button2.Icon = {}, {}
    HoverAndLeave(button1, 504)
    M.check(badges[button1].shown, label .. "merchant survives mouse leave")
    M.equal(Symbol(badges[button1]), "common-icon-redx", label .. "new appearance")
    M.equal(Symbol(badges[button2]), "common-icon-checkmark", label .. "owned source")
    _G.MERCHANT.page = 2
    _G.MerchantFrame_UpdateMerchantInfo()
    M.check(badges[button1].shown, label .. "page 2: item 509 badged")
    M.equal(Symbol(badges[button2]), "|cffffd34e○|r", label .. "other source ring")
    HoverAndLeave(button2, 503)
    M.check(badges[button2].shown and Symbol(badges[button2]) == addon.ItemHooks.OTHER_SOURCE_ICON, label .. "ring survives leave")
    _G.MerchantFrame.selectedTab = 2
    _G.MerchantFrame_UpdateBuybackInfo()
    M.check(badges[button1].shown and badges[button2].shown, label .. "buyback tab badges")
    M.equal(Symbol(badges[button2]), addon.ItemHooks.PARTIAL_OWNED_ICON, label .. "buyback shows owned but incomplete")
    addon.Settings:Set("merchantBadge", false)
    M.FireEvent("MERCHANT_UPDATE")
    M.check(not badges[button1].shown, label .. "badge switch off hides badges")
    addon.Settings:Set("merchantBadge", true)
    _G.MerchantFrame:Hide()
    _G.MerchantFrame.scripts.OnHide()
    M.check(not badges[button1].shown, label .. "merchant close clears badges")
    _G.MerchantFrame.selectedTab = 1

    if targetName ~= "Retail" then
        local function Reward(kind, index)
            local b = M.NewRegion("Button")
            b.Icon = M.NewRegion("Texture")
            b.Icon.GetPoint = function() end
            b.type, b.objectType, b.index = kind, "item", index
            b.GetID = function() return 0 end
            return b
        end
        local fixed, choice, plate = Reward("reward", 1), Reward("choice", 4), Reward("choice", 1)
        local native = M.NewRegion("Frame", QuestFrame)
        native.RewardButtons = { choice, plate, fixed }
        _G.GetQuestID = function() return 77 end
        _G.QuestInfoRewardsFrame = native
        _G.QuestInfoFrame = { rewardsFrame = native, itemChoice = 4 }
        _G.QuestInfo_Display = function()
            for _, b in ipairs(native.RewardButtons) do b.GetID = function(self) return self.index end end
        end
        M.FireEvent("ADDON_LOADED", "Blizzard_UIPanels_Game")
        QuestFrame:Show()
        M.FireEvent("QUEST_COMPLETE")
        QuestInfo_Display()
        M.RunTimers()
        if targetName == "Forever" then
            local function Blank(slot) M.check(not badges[slot] or not badges[slot].shown, label .. "no quest equipment badge") end
            Blank(fixed); Blank(choice); Blank(plate)
            HoverAndLeave(fixed, 504, function() Blank(fixed) end)
            Blank(fixed)
            local dui = M.NewRegion("Frame")
            _G.DUIQuestFrame = dui
            local a, b = Reward("choice", 4), Reward("reward", 1)
            dui.itemButtonPool = { ProcessActiveObjects = function(_, visit) visit(a); visit(b) end }
            dui.FormatRewards = function() end
            M.FireEvent("ADDON_LOADED", "DialogueUI")
            dui:FormatRewards()
            M.FireEvent("QUEST_ITEM_UPDATE")
            M.RunTimers()
            HoverAndLeave(a, 501, function() Blank(a) end)
            Blank(a); Blank(b)
            M.check(not addon.ItemHooks:RewardStatus(), label .. "no redundant diagnostic")
        else
            M.check(badges[fixed] and badges[fixed].shown and badges[choice] and badges[choice].shown, label .. "native fixed and choice without hover")
            M.equal(Symbol(badges[choice]), addon.ItemHooks.OWNED_ICON, label .. "uses final ID")
            M.equal(badges[fixed].points[1][2], fixed.Icon, label .. "anchor on native icon")
            M.check(badges[plate] and badges[plate].shown and Symbol(badges[plate]) == addon.ItemHooks.BADGE_ICON, label .. "account missing even for restricted plate")
            M.equal(addon.ItemHooks.BadgeIcon(505) == nil, targetName == "Mists", label .. "ordinary armor eligibility unchanged")
            local previous = QUEST.choice
            QUEST.choice = { M.ItemLink(505), M.ItemLink(509), M.ItemLink(510) }
            local second, third = Reward("choice", 2), Reward("choice", 3)
            second.GetID, third.GetID = plate.GetID, plate.GetID
            native.RewardButtons = { plate, second, third }
            local current = core.Characters.GetCurrent
            core.Characters.GetCurrent = function() return { class = "PRIEST", level = 90 } end
            addon.Hints:Invalidate()
            QuestInfo_Display()
            M.RunTimers()
            for _, slot in ipairs(native.RewardButtons) do
                M.check(badges[slot] and badges[slot].shown and Symbol(badges[slot]) == addon.ItemHooks.BADGE_ICON, label .. "three restricted choices, no hover")
            end
            QUEST.choice[1] = M.ItemLink(501)
            local sources = C_TransmogCollection.GetAllAppearanceSources
            C_TransmogCollection.GetAllAppearanceSources = function(visual)
                if visual ~= 700 then return sources(visual) end
            end
            addon.Hints:Invalidate()
            QuestInfo_Display()
            M.RunTimers()
            M.equal(Symbol(badges[plate]), targetName == "Mists" and addon.ItemHooks.RESTRICTED_ICON or addon.ItemHooks.OWNED_ICON, label .. "owned restriction retained")
            M.check(not badges[second].shown, label .. "unknown source list is not a negative")
            C_TransmogCollection.GetAllAppearanceSources = sources
            core.Characters.GetCurrent = current
            addon.Hints:Invalidate()
            QUEST.choice = previous
            native.RewardButtons = { choice, plate, fixed }
            M.equal(QuestInfoFrame.itemChoice, 4, label .. "manual selection untouched")
            native:Hide()
            local dui = M.NewRegion("Frame")
            _G.DUIQuestFrame = dui
            dui.questID, dui.rewardChoiceID = 77, 4
            local a, b = Reward("choice", 4), Reward("reward", 1)
            a.itemID, b.itemID = 501, 504
            dui.itemButtonPool = { ProcessActiveObjects = function(_, visit) visit(a); visit(b) end }
            dui.FormatRewards = function() end
            M.FireEvent("ADDON_LOADED", "DialogueUI")
            dui:FormatRewards()
            M.RunTimers()
            M.check(not badges[fixed].shown and badges[a].shown and badges[b].shown, label .. "DUI active pool replaces native")
            local saved = addon.Store.db.settings.badgeCorner
            addon.Store.db.settings.badgeCorner = "TOPLEFT"
            addon.Settings:Set("merchantBadge", false)
            M.RunTimers()
            M.check(not badges[a].shown and not badges[b].shown, label .. "disable quest badges")
            addon.Settings:Set("merchantBadge", true)
            M.RunTimers()
            M.equal(badges[a].points[1][4], 13, label .. "reserve DUI coin")
            addon.Store.db.settings.badgeCorner = saved
            a.objectType, QUEST.reward[1] = "currency", nil
            dui:FormatRewards()
            M.RunTimers()
            M.check(not badges[a].shown and not badges[b].shown, label .. "recycle and missing link")
            local output, messages = addon.Target.Output, {}
            addon.Target.Output = function(_, text) messages[#messages + 1] = text end
            SlashCmdList.YIBOTRANSMOG("status")
            addon.Target.Output = output
            M.check(messages[#messages]:find("D1/reward/item=?:pending/0", 1, true), label .. "status reports pending without repaint")
            _G.GetQuestItemInfo = function() return "Armor", 1, 1, 2, false, 504 end
            M.FireEvent("QUEST_ITEM_UPDATE")
            M.RunTimers()
            M.check(badges[b].shown and addon.ItemHooks:RewardStatus():find("504:uncollected/1", 1, true), label .. "DUI slot ID before link")
            _G.GetQuestItemInfo = nil
            b.itemID, QUEST.reward[1] = 505, M.ItemLink(505)
            dui:FormatRewards()
            M.RunTimers()
            M.check(badges[b].shown and Symbol(badges[b]) == addon.ItemHooks.BADGE_ICON, label .. "DUI cross armor missing")
            b.itemID, QUEST.reward[1] = 507, M.ItemLink(507)
            dui:FormatRewards()
            M.RunTimers()
            M.check(not badges[b].shown, label .. "no appearance stays blank")
            b.itemID = 504
            QUEST.reward[1] = M.ItemLink(504)
            M.FireEvent("QUEST_ITEM_UPDATE")
            M.RunTimers()
            M.check(badges[b].shown, label .. "late reward link")
            if targetName == "Mists" then
                QUEST.reward[1], b.itemID = M.ItemLink(506), 506
                dui:FormatRewards()
                M.RunTimers()
                M.check(not badges[b].shown, label .. "excluded quality")
                QUEST.reward[1], b.itemID = M.ItemLink(504), 504
            end
            dui.questID = 78
            M.FireEvent("QUEST_DETAIL")
            M.RunTimers()
            M.check(not badges[b].shown, label .. "previous quest rejected")
            dui.questID = 77
            dui:FormatRewards()
            M.FireEvent("QUEST_FINISHED")
            M.RunTimers()
            M.check(not badges[b].shown and dui.rewardChoiceID == 4, label .. "closed before callback")
            M.FireEvent("QUEST_COMPLETE")
            M.RunTimers()
            M.check(badges[b].shown, label .. "reopen")
            b.scripts.OnHide(b)
            M.check(not badges[b].shown, label .. "pool release")
        end
        _G.GetQuestID, _G.QuestInfoRewardsFrame, _G.QuestInfoFrame, _G.QuestInfo_Display, _G.DUIQuestFrame = nil, nil, nil, nil, nil
    end

    -- 4. Quest reward summary.
    _G.QuestFrame:Show()
    M.FireEvent("QUEST_DETAIL")
    M.RunTimers()
    local summary = addon.Hints:SummarizeQuest(addon.Collection:GetQuestRewardSlots())
    local expected = ({ Forever = 4, Mists = 2, Retail = 4 })[targetName]
    M.equal(summary.count, expected, label .. "quest summary counts per target rule")
    local panel = addon.ItemHooks.questPanel
    M.check(panel and panel.shown, label .. "quest panel shown")
    M.equal(addon.ItemHooks.questLines[1].text, "完成此任务可新增 " .. expected .. " 个外观", label .. "quest title")
    local hasNote = false
    for _, line in ipairs(addon.ItemHooks.questLines) do
        if line.text == "可选奖励只解锁你选择的那件" then hasNote = true end
    end
    M.equal(hasNote, targetName == "Mists", label .. "chosen-only note on Mists")
    M.FireEvent("QUEST_FINISHED")
    M.check(not panel.shown, label .. "quest panel hides with the quest frame")
    _G.QUEST.reward, _G.QUEST.choice = { M.ItemLink(501) }, {}
    M.FireEvent("QUEST_COMPLETE")
    M.RunTimers()
    M.check(not panel.shown, label .. "nothing new: no panel")

    -- 5. Settings.
    addon.Settings:Set("tooltip", false)
    M.equal(Hover(tip, 504), "", label .. "tooltip switch off")
    tip:SetBagItem(0, 1)
    M.equal(Texts(tip), "可出售", label .. "sell line stays with its own switch")
    addon.Settings:Set("sellHint", false)
    tip:SetBagItem(0, 1)
    M.equal(Texts(tip), "", label .. "both switches off")
    addon.Settings:Set("tooltip", true); addon.Settings:Set("sellHint", true)
    M.equal(Hover(tip, 501), "幻化：已收集", label .. "switch back on")
    local saved = addon.Store.db.settings
    M.check(saved.tooltip == true and saved.merchantBadge == true, label .. "switches saved in the target db")

    -- Settings panel in the Core workbench.
    local page = core.AccountView._pages.transmog
    M.check(page.settings and type(page.settings.CreateSettingsPanel) == "function", label .. "settings panel registered")
    local parent = M.NewRegion("Frame", UIParent)
    parent:SetWidth(600)
    local context = {
        createSection = function(owner) return M.NewRegion("Frame", owner) end,
        createText = function(owner) return core.UITheme:CreateText(owner, 14) end,
        createButton = function(owner) return M.NewRegion("Button", owner) end,
        createCheckbox = function(owner, text)
            local check = M.NewRegion("Button", owner)
            check.label = text
            check.SetChecked = function(control, value) control.checked = value end
            check.GetChecked = function(control) return control.checked end
            return check
        end,
    }
    local height = page.settings.CreateSettingsPanel(parent, context)
    M.check(type(height) == "number" and height > 0, label .. "panel returns its height")
    local limit = parent.yiboTransmogSettings.limit
    M.equal(addon.Settings:SourceLimit(), 8, label .. "default detail limit")
    saved.sourceLimit = -1
    M.equal(addon.Settings:SourceLimit(), 8, label .. "invalid limit fallback")
    for _, expected in ipairs({ 10, 12, 16, 20, 0 }) do
        limit:Click()
        M.equal(saved.sourceLimit, expected, label .. "cycle saved limit")
    end
    M.equal(Hover(tip, 503), "幻化：同外观已收集    来源 1/2", label .. "zero: progress only")
    M.equal(Hover(tip, 501), "幻化：已收集", label .. "single remains compact")
    addon.Store.db = nil
    M.check(addon.Store:Initialize(), label .. "reopen saved variables")
    page.settings.CreateSettingsPanel(parent, context)
    M.equal(limit:GetText(), "来源明细：0 条（仅进度）", label .. "zero survives reload")
    limit:Click()
    Hover(tip, 503)
    M.equal(Count(tip, "物品 #503"), 1, label .. "one: current visible immediately")
    M.equal(Count(tip, "物品 #502"), 0, label .. "one: other hidden")
    saved.sourceLimit = 8
    M.equal(Hover(tip, 503), other, label .. "restore full details")
    world.owned[2002] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    Hover(tip, 503)
    M.equal(Count(tip, "2/2"), 1, label .. "refresh before delayed index sweep")
    world.owned[2002] = nil
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    M.equal(Hover(tip, 503), other, label .. "refresh removal")
    local checks = parent.yiboTransmogSettings.checks
    parent.yiboTransmogSettings.corner:Click()
    M.equal(addon.Settings:BadgeCorner(), "TOPRIGHT", label .. "move badge")
    addon.ItemHooks:RefreshIcons()
    M.equal(marks[row].points[1][1], "TOPRIGHT", label .. "existing badge reanchored")
    for _, corner in ipairs({ "TOPLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOPRIGHT" }) do
        parent.yiboTransmogSettings.corner:Click()
        M.equal(saved.badgeCorner, corner, label .. "stored corner")
        page.settings.CreateSettingsPanel(parent, context)
        M.equal(addon.Settings:BadgeCorner(), corner, label .. "reopening preserves corner")
    end
    M.equal(checks.tooltip.label, "物品悬停显示外观状态", label .. "localized switch label")
    M.check(checks.tooltip.checked == true, label .. "default on")
    checks.questSummary:Click()
    M.check(checks.questSummary.checked == false and not addon.Settings:IsEnabled("questSummary"), label .. "click toggles")
    page.settings.CreateSettingsPanel(parent, context)
    M.check(parent.yiboTransmogSettings.checks == checks, label .. "panel reused on refresh")

    -- English resources.
    core.language = "en"
    page.settings.CreateSettingsPanel(parent, context)
    M.equal(limit:GetText(), "Source details: up to 8", label .. "localized detail control")
    saved.sourceLimit = 0
    page.settings.CreateSettingsPanel(parent, context)
    M.equal(limit:GetText(), "Source details: 0 (progress only)", label .. "localized progress control")
    saved.sourceLimit = 8
    M.equal(Hover(tip, 503), "Transmog: Other source collected    Sources 1/2 | Item 503 (current) | Item 502", label .. "enUS line")
    core.language = "zh"
    M.check(next(core.missingKeys) == nil, label .. "no missing locale keys")

    -- B-005: page labels pass nameMode = "short" explicitly.
    local seen
    local display = core.Characters.DisplayName
    core.Characters.DisplayName = function(self, identity, options) seen = options; return display(self, identity, options) end
    addon.Pages:CharacterLabel(core.characterID)
    M.check(seen and seen.nameMode == "short", label .. "CharacterLabel passes nameMode short")
    core.Characters.DisplayName = display
end

-- 6. Gating: hooks never install before Core / on the wrong client.
do
    local addon = Boot("Forever", { api = 14 })
    M.check(not addon.initialized, "old Core stops")
    M.equal(#postCalls, 0, "no tooltip post-call without Core")
    _G.GameTooltip:SetHyperlink(M.ItemLink(504))
    M.equal(Texts(_G.GameTooltip), "", "no line without Core")
    addon = Boot("Forever", { missingCapability = "settings-workbench" })
    M.check(not addon.initialized, "missing settings-workbench:2 stops")
end
do
    local addon, core = Boot("Mists", { initialized = false })
    M.check(not addon.initialized and addon.ItemHooks:GetStatus().scripts == 0, "waits for Core before hooking")
    core.IsInitialized = function() return true end
    core:Fire("CORE_READY")
    M.RunTimers()
    M.check(addon.initialized and addon.ItemHooks:GetStatus().scripts > 0, "hooks after Core ready")
    core:Fire("CORE_READY")
    M.FireEvent("ADDON_LOADED", "Blizzard_AuctionHouseUI")
    _G.GameTooltip:SetHyperlink(M.ItemLink(501))
    M.equal(Count(_G.GameTooltip, "幻化："), 1, "repeat init and ADDON_LOADED install hooks once")
    M.equal(#_G.GameTooltip.handlers.OnTooltipSetItem, 1, "one OnTooltipSetItem hook per tooltip")
end

dofile("YiboTransmog/_NonRelease/Tests/VaultCases.lua")(M, Boot)
dofile("YiboTransmog/_NonRelease/Tests/CraftingCases.lua")(M, Boot, Count)
dofile("YiboTransmog/_NonRelease/Tests/RecipeProductCases.lua")(M, Boot, Count)
M.finish("HintsSpec")
