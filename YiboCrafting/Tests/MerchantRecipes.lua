local target = arg[1] or "Mists"
local function Noop() end
local function Region()
    return {
        SetSize = Noop, SetPoint = function(self, ...) self.point = { ... } end,
        ClearAllPoints = function(self) self.point = nil end,
        SetFrameLevel = function(self, level) self.level = level end,
        GetFrameLevel = function(self) return self.level or 1 end,
        GetFont = function() return "test-font" end,
        SetFont = function(self, _, size, flags) self.fontSize, self.fontFlags = size, flags end,
        SetAtlas = function(self, atlas) self.atlas = atlas end,
        SetText = function(self, text) self.value = text end,
        SetVertexColor = Noop, EnableMouse = Noop,
        IsForbidden = function() return false end,
        SetShown = function(self, shown) self.shown = shown end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        IsShown = function(self) return self.shown end,
        IsVisible = function(self) return self.shown end,
        RegisterEvent = Noop,
        SetScript = function(self, script, fn) self[script] = fn end,
        CreateTexture = function(self, _, layer)
            assert(layer == "OVERLAY", "recipe marker must have no background texture")
            return Region()
        end,
        CreateFontString = Region,
        HookScript = function(self, script, fn) self[script] = fn end,
    }
end
function CreateFrame(_, _, parent)
    local frame = Region()
    if parent then parent.badge = frame end
    return frame
end
function hooksecurefunc(object, method, callback)
    if type(object) == "string" then object, method, callback = _G, object, method end
    local original = object[method]
    object[method] = function(...) original(...); callback(...) end
end

local current, alt, third, unrelated = { id = "current" }, { id = "alt" }, { id = "third" }, { id = "unrelated" }
local unscanned = { id = "unscanned" }
current.realm, alt.realm = "Home", "Other"
local roster = { alt, third, unrelated, unscanned, current }
local currentID = current.id
local currentHasProfession = true
local professionID = target == "Mists" and 164 or 129
local itemID = target == "Mists" and 66117 or 16112
local recipeID = target == "Mists" and 1224188 or 7929
local productID = target == "Mists" and 75124 or 6451
YiboCore = {
    Locale = { Get = function(_, _, key, value) return key .. (value and " " .. value or "") end },
    ItemResolver = { Parse = function(_, link)
        local id = tonumber(link:match("item:(%d+)"))
        return id and { { itemID = id } }
    end },
    Characters = { GetCurrentID = function() return currentID end, GetAllCached = function() return roster end,
        Get = function() return current end,
        DisplayName = function(_, role, options)
            assert(options.nameMode == "short")
            assert(options.referenceRealm == "Home" and options.realmMode == "sameRealm")
            return role.realm and role.realm ~= options.referenceRealm and (role.id .. "-" .. role.realm) or role.id
        end,
        GetDisplayColor = function(_, role) return role == alt and 0.5 or 1, 0.6, 0.7 end },
    DataDomains = { Get = function(_, id)
        if id == unscanned.id then return nil end
        local eligible = id ~= unrelated.id and (id ~= current.id or currentHasProfession)
        local ranks = { current = { 20, 75 }, alt = { 600, 600 }, third = {} }
        local rank = ranks[id] or {}
        return { state = "known", data = { skillLineIDsAuthoritative = true,
            professions = eligible and { { id = professionID, name = "Profession",
                skillLevel = rank[1], maxSkillLevel = rank[2] } } or {} } }
    end },
}
YiboCrafting = {}
dofile("YiboCrafting/" .. target .. "/RecipeCatalog.lua")
if target == "Mists" then dofile("YiboCrafting/Mists/TeachingItems.lua") end
dofile("YiboCrafting/Common/MerchantRecipes.lua")
dofile("YiboCrafting/Common/MerchantRecipeDisplay.lua")
dofile("YiboCrafting/Common/AuctionRecipeDisplay.lua")
if target == "Mists" then
    dofile("YiboCrafting/Mists/AuctionRecipeDisplay.lua")
    dofile("YiboCrafting/Mists/LootRecipeDisplay.lua")
    dofile("YiboCrafting/Mists/BagRecipeDisplay.lua")
else
    dofile("YiboCrafting/Forever/BagRecipeDisplay.lua")
end
local recipes, display = YiboCrafting.MerchantRecipes, YiboCrafting.MerchantRecipeDisplay
local states = { current = "unlearned", alt = "learned", unrelated = "learned", unscanned = "learned" }
local catalog = YiboCrafting.RecipeCatalog.professions or YiboCrafting.RecipeCatalog
local function TeachingItems(entry, spell)
    local items = YiboCrafting.MistsTeachingItems and YiboCrafting.MistsTeachingItems[spell]
    if not entry.teachingItemID then return entry.teachingItems or items end
    local merged = { entry.teachingItemID }
    for _, item in ipairs(items or {}) do merged[#merged + 1] = item end
    return merged
end
local function ReadState(id) return states[id] or "unknown" end
recipes:Configure(catalog, TeachingItems, ReadState)

local recipe = assert(recipes:Find("item:" .. itemID))
assert(recipe.professionID == professionID and recipe.recipeID == recipeID)
assert(not recipes:Find("item:" .. productID))
assert(recipes:Find("enchant:" .. recipeID) == recipe)
if target == "Mists" then assert(recipes:Find("item:5488").recipeID == 6418) end
local badge, rows = recipes:Summarize(recipe, current.id, roster)
assert(badge == "mixed" and #rows == 3 and rows[1].character == current)
assert(rows[2].state == "learned" and rows[3].state == "unknown")
for _, viewer in ipairs(roster) do
    assert(recipes:Summarize(recipe, viewer.id, roster) == "mixed")
end
assert(recipes:Summarize(recipe, unrelated.id, { unrelated, alt }) == "learned")
assert(recipes:Summarize(recipe, alt.id, { unrelated, alt }) == "learned")
states.current = "unknown"
assert(recipes:Summarize(recipe, alt.id, roster) == "unknown", "one learned plus missing evidence is unknown")
states.current = "unlearned"
states.alt = "unlearned"
assert(recipes:Summarize(recipe, current.id, roster) == "unknown")
states.third = "unlearned"
assert(recipes:Summarize(recipe, current.id, roster) == "unlearned")
states.current = "learned"
assert(recipes:Summarize(recipe, current.id, roster) == "mixed")
currentHasProfession = false
badge, rows = recipes:Summarize(recipe, current.id, roster)
assert(badge == "unlearned" and #rows == 2 and rows[1].character == alt)
currentHasProfession = true
states.alt, states.third = "learned", "learned"
assert(recipes:Summarize(recipe, unrelated.id, roster) == "learned")
assert(recipes:Summarize(recipe, unrelated.id, { unrelated, unscanned }) == "unknown")

MerchantFrame = Region()
MerchantFrame.selectedTab = 1
MerchantFrame:Show()
MERCHANT_ITEMS_PER_PAGE = 1
MerchantItem1ItemButton = Region()
MerchantItem1ItemButton:Show()
MerchantItem1ItemButton.hasItem = true
local slot = 11
function MerchantItem1ItemButton:GetID() return slot end
function GetMerchantItemLink(index) return "item:" .. (index == 11 and itemID or productID) end
MerchantFrame_UpdateMerchantInfo = Noop
MerchantFrame_UpdateBuybackInfo = Noop
MerchantFrame_UpdateItemQualityBorders = Noop
local widths = { current = 39.5, ["alt-Other"] = 64, third = 26, ["|cffb1b6bd?|r"] = 6 }
UIParent = Region()
function UIParent:CreateFontString(_, _, font)
    assert(font == "GameTooltipText")
    local label = Region()
    function label:GetStringWidth() return assert(widths[self.value], self.value) end
    return label
end
GameTooltip = Region()
ItemRefTooltip = Region()
for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
    tip.lines = {}
    tip.SetMerchantItem, tip.SetHyperlink = Noop, Noop
    function tip:NumLines() return 1 + #self.lines end
    function tip:AddLine(line) self.lines[#self.lines + 1] = line end
    tip.colors = {}
    function tip:AddDoubleLine(name, state, ...)
        self:AddLine(name .. " | " .. state)
        self.colors[#self.lines] = { ... }
    end
end
local lines = GameTooltip.lines
SetItemButtonQuality = Noop
local tooltipCallbacks = {}
Enum = { TooltipDataType = { Item = 1, Spell = 2 } }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) tooltipCallbacks[kind] = fn end }

assert(display:Install() and display:Install())
local mark = assert(MerchantItem1ItemButton.badge)
assert(mark.point[1] == "TOPRIGHT")
dofile(target == "Mists" and "YiboCrafting/Store.lua" or "YiboCrafting/Forever/Store.lua")
local store = YiboCrafting.Store
assert(store:Initialize())
store.db.settings.badgeCorner = "invalid"
local panel, context = {}, { createButton = Region, bindTooltip = Noop }
display.CreateSettingsPanel(panel, context)
local control = panel.craftingCorner
assert(control.value == "UI.CORNER_TOPRIGHT")
local row = Region()
row:Show()
display:Bind(row, itemID, true)
local fixed = row.badge.point
assert(fixed[1] == "RIGHT" and fixed[3] == "LEFT")
for _, point in ipairs({ "TOPLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOPRIGHT" }) do
    control:OnClick()
    assert(mark.point[1] == point and mark.point[3] == point)
    assert(mark.point[4] == (point:find("LEFT") and 1 or -1))
    assert(mark.point[5] == (point:find("TOP") and -1 or 1))
    store.db = nil
    assert(store:Initialize() and store.db.settings.badgeCorner == point)
    display.CreateSettingsPanel(panel, context)
    assert(panel.craftingCorner == control and control.value == "UI.CORNER_" .. point)
    display:Refresh()
    assert(row.badge.point == fixed)
end
display:Bind(row)
do
    local timers, link = {}, "item:" .. itemID
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local function flush()
        while #timers > 0 do table.remove(timers, 1)() end
    end
    GetQuestID = function() return 77 end
    GetQuestItemLink = function(kind, index)
        if kind == "choice" and index == 2 or kind == "reward" and index == 1 then return link end
    end
    local function reward(kind, index)
        local b = Region()
        b:Show()
        b.type, b.index, b.objectType, b.Icon = kind, index, "item", Region()
        b.GetID = function(self) return self.id or 0 end
        return b
    end
    local a, b = reward("reward", 1), reward("choice", 2)
    QuestInfoRewardsFrame = Region()
    QuestInfoRewardsFrame:Show()
    QuestInfoRewardsFrame.RewardButtons = { b, a }
    QuestInfo_Display = function()
        SetItemButtonQuality(b, 2, nil)
        a.id, b.id = 1, 2
    end
    display:Install()
    display.rewardEvents:OnEvent("QUEST_DETAIL")
    QuestInfo_Display()
    flush()
    assert(a.badge:IsShown() and b.badge:IsShown() and a.badge.point[2] == a.Icon)
    QuestInfoRewardsFrame:Hide()
    DUIQuestFrame = Region()
    DUIQuestFrame:Show()
    local x, y = reward("choice", 2), reward("reward", 1)
    DUIQuestFrame.questID, DUIQuestFrame.rewardChoiceID = 77, 2
    DUIQuestFrame.itemButtonPool = { ProcessActiveObjects = function(_, visit) visit(x); visit(y) end }
    DUIQuestFrame.FormatRewards = Noop
    display:Install()
    display.rewardEvents:OnEvent("QUEST_COMPLETE")
    DUIQuestFrame:FormatRewards()
    flush()
    assert(not a.badge:IsShown() and x.badge:IsShown() and y.badge:IsShown())
    assert(x.badge.icon.atlas == mark.icon.atlas and x.badge.point[2] == x.Icon)
    for _, point in ipairs({ "TOPLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOPRIGHT" }) do
        control:OnClick()
        assert(x.badge.point[1] == point and y.badge.point[1] == point)
        if point == "TOPLEFT" then assert(x.badge.point[4] == 13 and y.badge.point[4] == 1) end
    end
    x.objectType, link = "currency", nil
    DUIQuestFrame:FormatRewards()
    flush()
    assert(not x.badge:IsShown() and not y.badge:IsShown())
    GetQuestItemInfo = function() return "Recipe", 1, 1, 2, false, itemID end
    display.rewardEvents:OnEvent("QUEST_ITEM_UPDATE")
    flush()
    assert(y.badge:IsShown() and not x.badge:IsShown(), "current reward ID before link, currency excluded")
    GetQuestItemInfo = nil
    link = "item:" .. itemID
    display.rewardEvents:OnEvent("QUEST_ITEM_UPDATE")
    flush()
    assert(y.badge:IsShown())
    y:OnHide()
    assert(not y.badge:IsShown())
    link = "item:" .. productID
    DUIQuestFrame:FormatRewards()
    flush()
    assert(not y.badge:IsShown())
    link = "item:" .. itemID
    DUIQuestFrame:FormatRewards()
    display.rewardEvents:OnEvent("QUEST_FINISHED")
    flush()
    assert(not y.badge:IsShown() and DUIQuestFrame.rewardChoiceID == 2)
    display.rewardEvents:OnEvent("QUEST_COMPLETE")
    flush()
    assert(y.badge:IsShown())
    display.rewardEvents:OnEvent("QUEST_FINISHED")
    QuestInfoRewardsFrame, QuestInfo_Display, DUIQuestFrame, GetQuestItemLink, GetQuestID, C_Timer = nil, nil, nil, nil, nil, nil
end
local check, cross, circle, question = "|A:common-icon-checkmark:14:14|a", "|A:common-icon-redx:14:14|a",
    "|cffffd34e○|r", "|cffb1b6bd?|r"
-- Offline only: compare the actual recipe render to the other addon's resolver.
local transmog = { Target = {}, Collection = { EVENTS = {} }, Model = { STATE = { SAME_APPEARANCE = "same", SOURCE_OWNED = "owned", UNCOLLECTED = "new" } },
    Hints = { IsActive = function() return true end, Describe = function(_, item) return item end,
        BadgeState = function(_, item) return item.state, item.partial end } }
assert(loadfile("YiboTransmog/Common/ItemHooks.lua"))("YiboTransmog", transmog)
local resolve = transmog.ItemHooks.BadgeIcon
for _, state in ipairs({ "unknown", "temporary", "not_collectable", "no_appearance" }) do
    assert(not resolve({ state = state }))
end
assert(mark:IsShown() and mark.icon:IsShown() and mark.icon.atlas == "common-icon-checkmark")
assert(mark.icon.atlas == resolve({ state = "owned" }))
assert(not mark.text:IsShown() and mark:GetFrameLevel() > MerchantItem1ItemButton:GetFrameLevel())
states.current, states.alt, states.third = "unlearned", "unlearned", "unlearned"
display:Refresh()
assert(mark.icon:IsShown() and mark.icon.atlas == "common-icon-redx" and not mark.text:IsShown())
assert(mark.icon.atlas == resolve({ state = "new" }))
states.third = "unknown"
display:Refresh()
assert(mark.text:IsShown() and mark.text.value == question and not mark.icon:IsShown())
states.current, states.alt = "unlearned", "learned"
display:Refresh()
assert(mark.text:IsShown() and mark.text.value == circle and not mark.icon:IsShown())
assert(mark.text.fontSize == 22 and mark.text.fontFlags == "THICKOUTLINE")
assert(mark.text.value == resolve({ state = "same" }))
assert(resolve({ state = "owned", restricted = true }) == "|cffffd34e!|r")
assert(resolve({ state = "owned", partial = true }) == "|cff20e070●|r")
for _, viewer in ipairs(roster) do
    currentID = viewer.id
    display:Refresh()
    assert(mark.text:IsShown() and mark.text.value == circle and not mark.icon:IsShown())
end
currentID = current.id
GameTooltip:SetMerchantItem(11)
GameTooltip:SetMerchantItem(11)
assert(#lines == 5 and lines[2]:sub(1, #circle) == mark.text.value)
local function AssertCharacterRows(tip)
    local center = math.max(widths.current, widths["alt-Other"], widths.third) + 4 + 7
    local function CheckLine(index, name, icon, progress)
        local left, gap, rest = tip.lines[index]:match("^(.-)|T.-:1:(%d+):0:0:128:128:2:4:2:4|t(.*)$")
        assert(left == name and rest == icon .. " | " .. progress)
        local x = widths[left] + tonumber(gap) + (widths[icon] or 14) / 2
        assert(math.abs(x - center) <= 0.5, "marker center: " .. x .. " expected " .. center)
    end
    CheckLine(3, "current", cross, "20/75")
    CheckLine(4, "alt-Other", check, "600/600")
    CheckLine(5, "third", question, "—")
    for i = 3, 5 do
        local r, g, b, rr, rg, rb = unpack(tip.colors[i])
        assert(r == (i == 4 and 0.5 or 1) and g == 0.6 and b == 0.7)
        assert(rr == 1 and rg == 1 and rb == 1)
    end
end
AssertCharacterRows(GameTooltip)
GameTooltip:OnTooltipCleared()
lines = {}
GameTooltip.lines = lines
slot = 1
MerchantFrame_UpdateMerchantInfo()
assert(not mark:IsShown())
GameTooltip:SetMerchantItem(slot)
assert(#lines == 0)
slot = 11
MerchantFrame_UpdateItemQualityBorders()
SetItemButtonQuality(MerchantItem1ItemButton, 2)
assert(mark:IsShown(), "a generic quality update must not erase the merchant link binding")
MerchantFrame.selectedTab = 2
MerchantFrame_UpdateBuybackInfo()
assert(not mark:IsShown())
GameTooltip:SetMerchantItem(slot)
assert(#lines == 0)

local bagButton = Region()
bagButton:Show()
SetItemButtonQuality(bagButton, 2, itemID)
assert(bagButton.badge:IsShown())
SetItemButtonQuality(bagButton, 2, productID)
assert(not bagButton.badge:IsShown())
SetItemButtonQuality(bagButton, 2, itemID)
SetItemButtonQuality(bagButton)
assert(not bagButton.badge:IsShown())

tooltipCallbacks[Enum.TooltipDataType.Item](GameTooltip, { id = itemID })
assert(#lines == 5)
AssertCharacterRows(GameTooltip)
GameTooltip:SetHyperlink("item:" .. itemID)
assert(#lines == 5, "tooltip is appended only once across callbacks")
ItemRefTooltip:SetHyperlink("enchant:" .. recipeID)
assert(#ItemRefTooltip.lines == 5)
ItemRefTooltip:OnTooltipCleared()
ItemRefTooltip.lines = {}
tooltipCallbacks[Enum.TooltipDataType.Spell](ItemRefTooltip, { id = recipeID })
assert(#ItemRefTooltip.lines == 5)
ItemRefTooltip:OnTooltipCleared()
ItemRefTooltip.lines = {}
-- Repaint with a proportional font where the fewest characters occupy the most space.
widths["alt-Other"], widths.third = 41, 48
tooltipCallbacks[Enum.TooltipDataType.Item](ItemRefTooltip, { id = target == "Mists" and 23632 or itemID })
AssertCharacterRows(ItemRefTooltip)
ItemRefTooltip:OnTooltipCleared()
ItemRefTooltip.lines = {}
widths["alt-Other"], widths.third = 64, 26
-- O-009: use the cooking profession for Recipe: Cooked Crab Claw.
local savedProfession = professionID
professionID = 185
tooltipCallbacks[Enum.TooltipDataType.Item](ItemRefTooltip, { id = 2698 })
AssertCharacterRows(ItemRefTooltip)
professionID = savedProfession
ItemRefTooltip:OnTooltipCleared()
ItemRefTooltip.lines = {}
local savedRoster = roster
roster = { unrelated, unscanned }
tooltipCallbacks[Enum.TooltipDataType.Item](ItemRefTooltip, { id = itemID })
assert(#ItemRefTooltip.lines == 2 and ItemRefTooltip.lines[2]:sub(1, #question) == question,
    "no confirmed profession means an unknown header and no character rows")
roster = savedRoster

if target == "Mists" then
    local pending, bagContents = {}, { [4] = itemID }
    C_Timer = { After = function(_, fn) pending[#pending + 1] = fn end }
    C_Container = { GetContainerItemID = function(bag, index)
        assert(bag == 2)
        return bagContents[index]
    end }
    function bagButton:GetBagID() return 2 end
    function bagButton:GetSlotID() return 4 end
    SetItemButtonQuality(bagButton, 2)
    assert(bagButton.badge:IsShown(), "native quality update without a link resolves the bag slot")
    bagContents[4] = nil
    SetItemButtonQuality(bagButton)
    assert(not bagButton.badge:IsShown(), "empty native slot releases the recipe")
    bagContents[4] = itemID
    NDui_Backpack, NDui_BackpackBag = Region(), Region()
    display:Install()
    assert(#pending == 0)
    NDui_Backpack:Show()
    NDui_Backpack:OnShow()
    NDui_BackpackBag:OnShow()
    assert(#pending == 1, "opening the root and main bag coalesces")
    local container = { GetID = function() return 2 end }
    local bagSlot = 4
    NDui_BackpackSlot1 = Region()
    NDui_BackpackSlot1:Show()
    function NDui_BackpackSlot1:GetID() return bagSlot end
    function NDui_BackpackSlot1:GetParent() return container end
    table.remove(pending, 1)()
    assert(NDui_BackpackSlot1.badge:IsShown(), "custom slot is marked without an item quality hook")

    bagSlot, bagContents[5] = 5, productID
    display.bagEvents:OnEvent("BAG_UPDATE_DELAYED")
    table.remove(pending, 1)()
    assert(not NDui_BackpackSlot1.badge:IsShown(), "reused slot clears the previous recipe marker")
    NDui_BackpackSlot1.bagId, NDui_BackpackSlot1.slotId = 2, 4
    display.bagEvents:OnEvent("BAG_UPDATE_DELAYED")
    table.remove(pending, 1)()
    assert(NDui_BackpackSlot1.badge:IsShown(), "reparented category reads the real NDui slot")
end

if target == "Forever" then
    local pending, reads, contents = {}, 0, { 2408, 263513 }
    C_Timer = { After = function(_, fn) pending[#pending + 1] = fn end }
    C_Container = { GetContainerItemID = function(bag, slot)
        assert(bag == 0); reads = reads + 1; return contents[slot]
    end, GetContainerItemInfo = function(_, slot) if slot == 1 then return {} end end }
    local a, b = Region(), Region()
    ContainerFrameCombinedBags = Region()
    function ContainerFrameCombinedBags:GetChildren() return a, b end
    for i, button in ipairs({ a, b }) do
        button:Show()
        button.GetBagID = function() return 0 end
        button.GetSlotID = function() return i end
    end
    display:Install()
    for i = 1, 50 do display.bagEvents:OnEvent("BAG_UPDATE_DELAYED") end
    assert(#pending == 0 and reads == 0, "closed bags do no slot work")
    ContainerFrameCombinedBags:Show()
    ContainerFrameCombinedBags:OnShow()
    for i = 1, 50 do display.bagEvents:OnEvent("BAG_UPDATE_DELAYED") end
    assert(#pending == 1)
    table.remove(pending, 1)()
    assert(reads == 2 and a.badge:IsShown() and b.badge:IsShown(), "both recipes visible before hover")
    for i = 1, 50 do display.bagEvents:OnEvent("ITEM_DATA_LOAD_RESULT") end
    assert(#pending == 0 and reads == 2, "unrelated item events cost no scans")
    contents[1], contents[2] = nil, 2312
    display.bagEvents:OnEvent("BAG_UPDATE_DELAYED")
    table.remove(pending, 1)()
    assert(not a.badge:IsShown() and not b.badge:IsShown())
    contents[1] = 263513
    display.bagEvents:OnEvent("ITEM_DATA_LOAD_RESULT")
    table.remove(pending, 1)()
    assert(a.badge:IsShown() and not b.badge:IsShown(), "current slot only after data arrival")
    SetItemButtonQuality(a, 1, nil)
    assert(a.badge:IsShown(), "missing quality link resolves by slot")
end

-- The auction UI loads after login and recycles its visible frames.
local modern = Region()
modern.GetRowData = function(self) return self.data end
local builder = {
    AddRow = function(_, row, data) row.data = data end,
    RemoveRow = function(_, row) row.data = nil end,
}
local list = { Init = function(self) self.tableBuilder = builder end,
    ScrollBox = { ForEachFrame = Noop } }
AuctionHouseFrame = { BrowseResultsFrame = { ItemList = list } }
if target == "Mists" then
    AuctionFrame = Region()
    BrowseScrollFrame = { offset = 3 }
    FauxScrollFrame_GetOffset = function(scroll) return scroll.offset end
    GetAuctionItemLink = function(_, index) return "item:" .. (index == 4 and itemID or productID) end
    AuctionFrameBrowse_Update = Noop
    NUM_BROWSE_TO_DISPLAY = 1
    BrowseButton1, BrowseButton1Item = Region(), Region()
    BrowseButton1:Show()
end
assert(display:Install() and display:Install())
list:Init()
builder:AddRow(modern, { itemKey = { itemID = itemID } })
assert(modern.badge:IsShown())
builder:AddRow(modern, { itemKey = { itemID = productID } })
assert(not modern.badge:IsShown())
builder:AddRow(modern, { itemKey = { itemID = itemID } })
builder:RemoveRow(modern)
assert(not modern.badge:IsShown())
if target == "Mists" then
    assert(BrowseButton1Item.badge:IsShown())
    BrowseScrollFrame.offset = 4
    AuctionFrameBrowse_Update()
    assert(not BrowseButton1Item.badge:IsShown())
end

recipes:Configure({ [professionID] = { [1] = { teachingItems = { itemID } },
    [2] = { teachingItems = { itemID } } } }, TeachingItems, ReadState)
assert(not recipes:Find("item:" .. itemID))
local unique, ambiguous = 0, 0
recipes:Configure(catalog, TeachingItems, ReadState)
for _, match in pairs(recipes.byItem) do
    if match then unique = unique + 1 else ambiguous = ambiguous + 1 end
end
print(target .. " merchant recipes OK: " .. unique .. " unique items, " .. ambiguous .. " ambiguous items")
