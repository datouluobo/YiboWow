local Addon, Core = _G.YiboCrafting, _G.YiboCore
local Product = {}
Addon.RecipeProduct = Product

local function HideTooltip(button)
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

local function ShowTooltip(button)
    local itemID = button.itemID
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    local shown = false
    if GameTooltip.SetItemByID then
        shown = pcall(GameTooltip.SetItemByID, GameTooltip, itemID) and GameTooltip:NumLines() > 0
    end
    if not shown then
        shown = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. itemID) and GameTooltip:NumLines() > 0
    end
    if not shown then
        local info = Core.ItemResolver:GetInfo(itemID)
        GameTooltip:SetText(info.name or tostring(itemID))
    end
    GameTooltip:Show()
end

local function OpenLink(button, mouseButton)
    if mouseButton ~= "LeftButton" then return end
    local itemID = button.itemID
    local link = Core.ItemResolver:GetInfo(itemID).link
    if link and HandleModifiedItemClick and HandleModifiedItemClick(link) then return end
    if button.selectRecipe then button.selectRecipe() end
    if link and SetItemRef then
        local itemLink = link:match("|H([^|]+)|h") or ("item:" .. itemID)
        SetItemRef(itemLink, link, mouseButton)
    else
        ShowTooltip(button)
    end
end

function Product:Apply(row, itemID, icon, visible, selectRecipe)
    local texture = visible and (icon or (itemID and Core.ItemResolver:GetInfo(itemID).icon)
        or "Interface\\Icons\\INV_Misc_QuestionMark")
    row.icon:SetTexture(texture or nil)
    row.icon:SetShown(visible)
    local hit = row.iconHit
    if not hit and visible and itemID then
        hit = CreateFrame("Button", nil, row)
        hit:SetAllPoints(row.icon)
        hit:SetScript("OnHide", HideTooltip)
        row.iconHit = hit
    end
    if not hit then return end
    if hit.itemID ~= itemID then HideTooltip(hit) end
    hit.itemID = visible and itemID or nil
    hit.selectRecipe = selectRecipe
    hit:SetShown(hit.itemID ~= nil)
    if hit.itemID then
        -- MoP may wrap these handlers with its goal actions after each repaint.
        hit:SetScript("OnEnter", ShowTooltip)
        hit:SetScript("OnLeave", HideTooltip)
        hit:SetScript("OnClick", OpenLink)
    end
    return hit
end
