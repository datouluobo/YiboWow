local Display = _G.YiboCrafting.MerchantRecipeDisplay
local installed = {}

local function Plain(value)
    return type(issecretvalue) ~= "function" or not issecretvalue(value)
end

local function UpdateRow(row)
    local data = row:GetRowData()
    local item
    if Plain(data) and data then
        local key = data.itemKey
        item = Plain(key) and key and key.itemID or nil
        if Plain(item) and not item then item = data.itemLink end
    end
    Display:Bind(row, item, true)
end

local function HookBuilder(list)
    local builder = list.tableBuilder
    if not builder or installed[builder] then return end
    installed[builder] = true
    hooksecurefunc(builder, "AddRow", function(_, row) UpdateRow(row) end)
    hooksecurefunc(builder, "RemoveRow", function(_, row) Display:Bind(row) end)
    list.ScrollBox:ForEachFrame(UpdateRow)
end

function Display:InstallAuction()
    if not AuctionHouseFrame then return end
    for _, frame in ipairs({ "BrowseResultsFrame", "ItemBuyFrame", "AuctionsFrame" }) do
        local panel = AuctionHouseFrame[frame]
        local list = panel and panel.ItemList
        if list and not installed[list] and list.Init then
            installed[list] = true
            hooksecurefunc(list, "Init", HookBuilder)
            HookBuilder(list)
        end
    end
    local panel = AuctionHouseFrame.ItemSellFrame
    if panel and not installed[panel] and panel.SetItem and panel.GetItem and C_Item and C_Item.GetItemID then
        installed[panel] = true
        local function RefreshSellItem(frame)
            local location = frame:GetItem()
            local id = Plain(location) and location and location:IsValid() and C_Item.GetItemID(location)
            self:Bind(frame.ItemDisplay.ItemButton, id)
        end
        hooksecurefunc(panel, "SetItem", RefreshSellItem)
        RefreshSellItem(panel)
    end
end
