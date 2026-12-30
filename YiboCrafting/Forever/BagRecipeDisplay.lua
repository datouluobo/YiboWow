local Display = _G.YiboCrafting.MerchantRecipeDisplay
local overlays, roots, pending = {}, {}, false
Display.overlaySlots = setmetatable({}, { __mode = "k" })

local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
end

local function Plain(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end

local function Slot(bag, slot)
    if not Plain(bag) or not Plain(slot) or type(bag) ~= "number" or type(slot) ~= "number" or slot < 1 then return end
    local api = C_Container or _G
    local id = Read(api.GetContainerItemID, bag, slot)
    if id then return id end
    local info = Read(api.GetContainerItemInfo, bag, slot)
    if type(info) == "table" and Plain(info.itemID) then return info.itemID end
    return Read(api.GetContainerItemLink, bag, slot), info ~= nil
end

function Display:BagItemID(button)
    local bag = Read(button.GetBagID, button)
    local slot = Read(button.GetSlotID, button) or Read(button.GetID, button)
    local item, occupied = Slot(bag, slot)
    if not item and occupied then self.waitingForBagData = true end
    return item
end

-- The extension reuses data, including for empty placeholders. Keep only
-- the current coordinates until a missing item ID becomes available.
local function Overlay(button, data)
    if not button or Read(button.IsForbidden, button) then return end
    Display.overlaySlots[button] = true
    local info = data and Plain(data.info)
    local item = info and Plain(info.itemID) or data and Plain(data.itemLink) or info and Plain(info.hyperlink)
    if not item and data then item = Slot(data.bag, data.slot) end
    overlays[button] = not item and info and { data.bag, data.slot } or nil
    Display:Bind(button, item, false, button._textOverlay)
end

local function Visit(frame)
    if Read(frame.IsForbidden, frame) or not Read(frame.IsVisible, frame) then return end
    if not roots[frame] and frame.GetBagID and (frame.GetSlotID or frame.GetID) then
        Display:Bind(frame, Display:BagItemID(frame))
    elseif frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do Visit(child) end
    end
end

local function Refresh()
    pending, Display.waitingForBagData = false, false
    for root in pairs(roots) do Visit(root) end
    for button, location in pairs(overlays) do
        local item = Slot(location[1], location[2])
        if item then
            overlays[button] = nil
            Display:Bind(button, item, false, button._textOverlay)
        end
    end
end

local function Schedule()
    if pending then return end
    pending = true
    C_Timer.After(0, Refresh)
end

local function Discover(_, event)
    if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        if next(overlays) or Display.waitingForBagData then Schedule() end
        return
    end
    for i = 0, 13 do
        local root = _G[i == 0 and "ContainerFrameCombinedBags" or "ContainerFrame" .. i]
        if root and not roots[root] then
            roots[root] = true
            root:HookScript("OnShow", Schedule)
        end
        if root and root:IsVisible() then Schedule() end
    end
    if next(overlays) then Schedule() end
end

function Display:InstallBags()
    local bags = _G.EUI_Bags or _G.EUI_MainBagFrame
    if bags and bags.RegisterItemOverlayIcon and self.overlayProvider ~= bags then
        if pcall(bags.RegisterItemOverlayIcon, "YiboCrafting", Overlay) then self.overlayProvider = bags end
    end
    if not (C_Timer and C_Timer.After and C_Container) then return end
    if not self.bagEvents then
        local frame = CreateFrame("Frame")
        for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
            pcall(frame.RegisterEvent, frame, event)
        end
        frame:SetScript("OnEvent", Discover)
        self.bagEvents = frame
        if type(ContainerFrame_Update) == "function" then hooksecurefunc("ContainerFrame_Update", Schedule) end
    end
    Discover()
end
