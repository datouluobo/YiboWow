local Display = _G.YiboCrafting.MerchantRecipeDisplay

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
            local link = row and row:IsShown() and index > 0 and GetAuctionItemLink(kind, index)
            Display:Bind(button, link)
        end
    end
    hooksecurefunc(update, Refresh)
    Refresh()
end

function Display:InstallLegacyAuction()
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
            if self:AddTooltip(tip, GetAuctionItemLink(kind, index)) then tip:Show() end
        end)
    end
end
