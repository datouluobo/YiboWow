local _, Addon = ...

local Target = {
    id = "Mists",
    wrongClientText = "BOOT.WRONG_CLIENT_MISTS",
    -- Manifest Interface (must equal `## Interface` of YiboTransmog_Mists.toc).
    -- Per Docs/多版本目标与发行标识规范.md §2.1 the Interface number is a
    -- compatibility declaration, not the runtime identity; the runtime gate is
    -- WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC (see Target:IsClient).
    interface = 50504,
    savedVariable = "YiboTransmogMistsDB",
    -- Old tooltip architecture (no structured tooltip API found by the
    -- probe): OnTooltipSetItem on the named tooltips. The data processor is
    -- installed only if a later client exposes it.
    itemHooks = { dataProcessor = true, scriptHooks = true,
        iconEvents = { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
            "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED", "ITEM_KEY_ITEM_INFO_RECEIVED",
            "OWNED_AUCTIONS_UPDATED", "BIDS_UPDATED", "AUCTION_ITEM_LIST_UPDATE", "AUCTION_BIDDER_LIST_UPDATE", "AUCTION_OWNED_LIST_UPDATE",
            "AUCTION_HOUSE_SHOW", "GUILDBANKFRAME_OPENED", "GUILDBANK_UPDATE_TABS", "EJ_LOOT_DATA_RECIEVED" },
        bagRoots = { "NDui_BackpackBag", "NDui_BackpackEquipment", "NDui_BackpackBankEquipment",
            "NDui_BackpackBagBOE", "NDui_BackpackBankBOE", "NDui_BackpackEquipSet", "NDui_BackpackBankEquipSet" },
        updates = { "AuctionFrameBid_Update", "AuctionFrameAuctions_Update", "BankFrameItemButton_Update", "GuildBankFrame_UpdateTab" },
        iconRoots = { "AuctionHouseFrame", "AuctionFrame", "TradeSkillFrame",
            "CollectionatorReplicateTabFrame", "CollectionatorSummaryTabFrame" } },
    explicitSourceState = true,
    characterUsableFlag = true,
    capabilities = {
        totals = false,                 -- native counts use the current class
        uncollectedList = true,
        sets = true,
        setVariants = true,
        illusions = "unverified",
        achievements = false,
        sourceDrops = "unverified",
        unlockOnLoot = false,
        conditionalCollect = true,
        ownArmorOnly = true,
        questChoicesAllUnlock = false,
        anyArmorCollectable = false,
    },
}
Addon.Target = Target

function Target:IsClient()
    return type(WOW_PROJECT_MISTS_CLASSIC) == "number" and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC
end

-- Runtime product ID recorded in the save scope (nil when unreadable).
function Target:GetProjectID()
    return type(WOW_PROJECT_ID) == "number" and WOW_PROJECT_ID or nil
end

-- Chat output used by Namespace:Print; also works before Core is ready.
function Target:Output(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(text) end
end

function Target:Has(capability)
    return self.capabilities[capability] == true
end

-- "present" / "absent" / "unverified" / "unknown" (not declared).
function Target:GetCapabilityState(capability)
    local value = self.capabilities[capability]
    if value == true then return "present" elseif value == false then return "absent"
    elseif value == "unverified" then return "unverified" end
    return "unknown"
end

function Target:GetCapabilities()
    local copy = {}
    for key, value in pairs(self.capabilities) do copy[key] = value end
    return copy
end

-- Classic bank buttons do not reliably expose a bag parent. NDui/cargBags
-- reparents its numbered buttons to separate category containers.
local hooks = Target.itemHooks
function hooks.bagLink(button, read)
    local bag, slot = button.bagId, button.slotId
    local name = read(button.GetName, button)
    if not bag and name and name:match("^ContainerFrame%d+Item%d+$") then
        local parent = read(button.GetParent, button)
        bag = read(button.GetBagID, button) or (parent and read(parent.GetID, parent))
        slot = read(button.GetID, button)
    end
    if type(bag) ~= "number" or type(slot) ~= "number" then return false end
    local get = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
    local link = read(get, bag, slot)
    if not link then
        local info = read(C_Container and C_Container.GetContainerItemInfo, bag, slot)
        if info then link = info.hyperlink or info.itemID end
    end
    return true, link
end

local function AuctionRows(prefix, kind, scroll, count, paint, read)
    local offset = scroll and read(FauxScrollFrame_GetOffset, scroll) or 0
    for i = 1, count do
        local button = _G[prefix .. i .. "Item"]
        if button and read(button.IsVisible, button) then
            local index = offset + i
            local link = read(GetAuctionItemLink, kind, index)
            if not link and type(GetAuctionItemInfo) == "function" then
                -- Legacy auction info field 17 follows the pcall status.
                local id = select(18, pcall(GetAuctionItemInfo, kind, index))
                if type(id) == "number" then link = id end
            end
            paint(button, link)
        end
    end
end

-- Collectionator fills its own ScrollBoxes after the auction event.
local tracked = setmetatable({}, { __mode = "k" })
local function watchResults(tab, queue)
    local listing = tab and tab.TMogView and tab.TMogView.ResultsListing
    local box = listing and listing.ScrollArea and listing.ScrollArea.ScrollBox
    if not box or tracked[box] then return end
    tracked[box] = true
    if box.HookScript then box:HookScript("OnShow", queue) end
    if box.SetDataProvider then hooksecurefunc(box, "SetDataProvider", queue) end
    local events = _G.ScrollBoxListMixin and ScrollBoxListMixin.Event
    if events and events.OnDataRangeChanged and box.RegisterCallback then
        box:RegisterCallback(events.OnDataRangeChanged, queue, hooks)
    end
end

function hooks.refreshSlots(paint, read, watch, queue)
    watchResults(_G.CollectionatorReplicateTabFrame, queue)
    watchResults(_G.CollectionatorSummaryTabFrame, queue)
    local get = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
    for i = 1, NUM_BANKGENERIC_SLOTS or 28 do
        local button = _G["BankFrameItem" .. i]
        if button and read(button.IsVisible, button) then
            paint(button, read(get, BANK_CONTAINER or -1, i))
        end
    end
    if _G.NDui_BackpackSlot1 then
        local i = 1
        while _G["NDui_BackpackSlot" .. i] do
            local button = _G["NDui_BackpackSlot" .. i]
            watch(button, true)
            if read(button.IsVisible, button) then
                local known, link = hooks.bagLink(button, read)
                if known then paint(button, link) end
            end
            i = i + 1
        end
    end
    AuctionRows("BrowseButton", "list", BrowseScrollFrame, NUM_BROWSE_TO_DISPLAY or 8, paint, read)
    AuctionRows("BidButton", "bidder", BidScrollFrame, NUM_BIDS_TO_DISPLAY or 8, paint, read)
    AuctionRows("AuctionsButton", "owner", AuctionsScrollFrame, NUM_AUCTIONS_TO_DISPLAY or 8, paint, read)
end

-- The modern browse list often has only an item key; Auctionator also
-- supplies variant-specific links. Only paint the item cell, not other
-- icons in the same row (favorite, socket or own-auction indicators).
local function auctionItem(data)
    if type(data) ~= "table" then return end
    local key = data.itemKey
    if type(key) == "table" and (key.battlePetSpeciesID or 0) > 0 then return end
    if type(data.itemLink) == "string" and data.itemLink:find("item:", 1, true) then return data.itemLink end
    return data.itemID or (type(key) == "table" and key.itemID)
end

function hooks.rowItem(button)
    if not button.Icon then return end
    if button.rowData then return auctionItem(button.rowData) end
    local parent = button.GetParent and button:GetParent()
    if parent and button.Text then return auctionItem(parent.rowData) end
end

function hooks.installRows(installed, paint)
    local native = _G.AuctionHouseTableCellItemDisplayMixin
    if native and native.UpdateDisplay and not installed.itemDisplay then
        installed.itemDisplay = pcall(hooksecurefunc, native, "UpdateDisplay", function(owner, key)
            paint(owner, auctionItem(owner.rowData) or auctionItem({ itemKey = key }))
        end)
    end
    local cell = _G.AuctionatorItemKeyCellTemplateMixin
    if cell and cell.Populate and not installed.auctionator then
        installed.auctionator = pcall(hooksecurefunc, cell, "Populate", function(owner, data)
            paint(owner, auctionItem(data))
        end)
    end
end
