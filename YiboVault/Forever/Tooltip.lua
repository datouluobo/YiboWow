local Addon, Core = _G.YiboVault, _G.YiboCore

local active, watching

local function Paint(hover)
    local tip, cell = GameTooltip, hover.cell
    local record = cell.record
    if not record or record.itemID ~= hover.itemID or not tip:IsOwned(cell) then return end
    local index = hover.locationLine
    local name = tip.GetName and tip:GetName()
    local line = index and name and _G[name .. "TextLeft" .. index]
    if not index or tip:NumLines() < index or (line and line:GetText() ~= cell.locationText) then
        tip:AddLine(cell.locationText)
        hover.locationLine = tip:NumLines()
        if record.mailStatus == "in-transit" then
            tip:AddLine(Addon:T("MAIL.IN_TRANSIT_FROM", record.senderName or ""))
        end
        if Addon.GoalTargets.ref then
            tip:AddLine(Core.BusinessItemActions:GestureLabel() .. Addon:T("TEXT.ADD_TO_ACTION_HUB_OPEN_THE_ADD_MENU_1EB204"))
        end
        tip:Show()
    end
    tip._yiboVaultGuildKey = record.guildKey
    Addon.Tooltip:Append(tip, record.itemID)
end

-- SetHyperlink and RefreshData may replace all lines while the frame remains
-- visible, without a second OnShow or a usable GetItem during population.
local function AfterRedraw()
    local hover = active
    if not hover or hover.pending or not C_Timer or not C_Timer.After then return end
    hover.pending = true
    C_Timer.After(0, function()
        hover.pending = nil
        if active == hover and GameTooltip:IsShown() then Paint(hover) end
    end)
end

function Addon:ShowStorageTooltip(cell)
    local record = cell.record
    if not record then return end
    local tip = GameTooltip
    if not watching then
        watching = true
        tip:HookScript("OnHide", function() active = nil end)
        pcall(tip.HookScript, tip, "OnTooltipCleared", function()
            if active then active.locationLine = nil; AfterRedraw() end
        end)
        if tip.RefreshData and hooksecurefunc then hooksecurefunc(tip, "RefreshData", AfterRedraw) end
    end
    tip:SetOwner(cell, "ANCHOR_RIGHT")
    local link = record.itemLink
    if not link or not (link:match("^item:") or link:find("|Hitem:", 1, true)) then link = "item:" .. record.itemID end
    tip._yiboVaultGuildKey = record.guildKey
    tip:SetHyperlink(link)
    active = { cell = cell, itemID = record.itemID }
    Paint(active)
    AfterRedraw()
end

function Addon:TooltipSourceSnapshotAvailable(source, locations, available)
    if source == "bags" or source == "bank" then
        if not next(locations) then return false end
        for _, state in pairs(locations) do
            if not available(state, source) then return false end
        end
        return true
    end
    local key = source == "equipment" and "equipment" or source == "auction" and "auction" or "inbox"
    return available(locations[key], source)
end
