local Display = _G.YiboCrafting.MerchantRecipeDisplay

local function AuctionItem(kind, index)
    local link = GetAuctionItemLink(kind, index)
    if link or not GetAuctionItemInfo then return link end
    -- Item ID is field 17 after the pcall status.
    return select(18, pcall(GetAuctionItemInfo, kind, index))
end

local function HookList(update, prefix, scroll, count, kind)
    if type(_G[update]) ~= "function" or not scroll or type(count) ~= "number" then return end
    local function Refresh()
        local offset = FauxScrollFrame_GetOffset(scroll)
        if kind == "owner" and C_WowTokenPublic and C_WowTokenPublic.GetNumListedAuctionableTokens then
            offset = offset - (C_WowTokenPublic.GetNumListedAuctionableTokens() or 0)
        end
        for slot = 1, count do
            local row = _G[prefix .. slot]
            local button = _G[prefix .. slot .. "Item"]
            local index = offset + slot
            local link = row and row:IsShown() and index > 0 and AuctionItem(kind, index)
            Display:Bind(button, link)
        end
    end
    hooksecurefunc(update, Refresh)
    Refresh()
end

function Display:InstallLegacyAuction()
    local cell = _G.AuctionatorItemKeyCellTemplateMixin
    if cell and type(cell.Populate) == "function" and not self.auctionatorInstalled then
        self.auctionatorInstalled = pcall(hooksecurefunc, cell, "Populate", function(owner, data)
            local key = data and data.itemKey
            local item = data and (data.itemLink or data.itemID or (type(key) == "table" and key.itemID))
            self:Bind(owner, item, true)
        end)
    end
    if self.legacyAuctionInstalled or not (AuctionFrame and GetAuctionItemLink and FauxScrollFrame_GetOffset) then return end
    self.legacyAuctionInstalled = true
    HookList("AuctionFrameBrowse_Update", "BrowseButton", BrowseScrollFrame, NUM_BROWSE_TO_DISPLAY, "list")
    HookList("AuctionFrameBid_Update", "BidButton", BidScrollFrame, NUM_BIDS_TO_DISPLAY, "bidder")
    HookList("AuctionFrameAuctions_Update", "AuctionsButton", AuctionsScrollFrame, NUM_AUCTIONS_TO_DISPLAY, "owner")
    if type(AuctionSellItemButton_OnEvent) == "function" and type(GetAuctionSellItemInfo) == "function" then
        local function RefreshSellItem()
            self:Bind(AuctionsItemButton, select(10, GetAuctionSellItemInfo()))
        end
        hooksecurefunc("AuctionSellItemButton_OnEvent", RefreshSellItem)
        RefreshSellItem()
    end
    if GameTooltip.SetAuctionItem then
        hooksecurefunc(GameTooltip, "SetAuctionItem", function(tip, kind, index)
            if self:AddTooltip(tip, AuctionItem(kind, index)) then tip:Show() end
        end)
    end
end
