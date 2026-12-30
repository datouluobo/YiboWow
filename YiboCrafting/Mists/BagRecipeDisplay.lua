local Display = _G.YiboCrafting.MerchantRecipeDisplay
local watched = {}
local queued

-- Blizzard container buttons can update quality without passing the item.
function Display:BagItemID(button)
    if not (button.GetBagID and C_Container and C_Container.GetContainerItemID) then return end
    local bag = button:GetBagID()
    local slot = button.GetSlotID and button:GetSlotID() or button:GetID()
    if type(bag) == "number" and type(slot) == "number" and slot > 0 then
        return C_Container.GetContainerItemID(bag, slot)
    end
end

local function Refresh()
    queued = false
    if not _G.NDui_Backpack then return end
    local slot = 1
    local button = _G.NDui_BackpackSlot1
    while button do
        local itemID
        if button:IsVisible() and not button:IsForbidden() then
            local parent = button:GetParent()
            local bagID = button.bagId or (parent and parent:GetID())
            local slotID = button.slotId or button:GetID()
            if type(bagID) == "number" and type(slotID) == "number" and slotID > 0 then
                itemID = C_Container.GetContainerItemID(bagID, slotID)
            end
        end
        Display:Bind(button, itemID)
        slot = slot + 1
        button = _G["NDui_BackpackSlot" .. slot]
    end
end

local function ScheduleRefresh()
    if not queued then
        queued = true
        C_Timer.After(0, Refresh)
    end
end

local function FindBags()
    if not _G.NDui_Backpack then return end
    for _, name in ipairs({ "NDui_Backpack", "NDui_BackpackBag", "NDui_BackpackBank" }) do
        local frame = _G[name]
        if frame and not watched[frame] then
            watched[frame] = true
            frame:HookScript("OnShow", ScheduleRefresh)
        end
    end
    if _G.NDui_Backpack:IsVisible() then ScheduleRefresh() end
end

function Display:InstallBags()
    if not (C_Container and C_Container.GetContainerItemID and C_Timer and C_Timer.After) then return end
    if not self.bagEvents then
        local frame = CreateFrame("Frame")
        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        frame:RegisterEvent("BAG_UPDATE_DELAYED")
        frame:RegisterEvent("BANKFRAME_OPENED")
        frame:RegisterEvent("BANKFRAME_CLOSED")
        frame:SetScript("OnEvent", FindBags)
        self.bagEvents = frame
    end
    FindBags()
end
