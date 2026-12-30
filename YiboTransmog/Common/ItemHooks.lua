local _, Addon = ...

-- Frame hooks that feed Common/Hints.lua. This is adapter code shared by
-- every target (like NativeCollection.lua): which mechanism runs is declared
-- by the target in Target.itemHooks =
--   { dataProcessor = bool, scriptHooks = bool }
-- dataProcessor: TooltipDataProcessor.AddTooltipPostCall(Item) covers every
--   tooltip frame that renders item data (bags, bank, merchant, loot, AH,
--   quest, mail, trade, chat links, journals, paper doll, comparison and
--   most bag addons, which call the same SetBagItem / SetHyperlink).
-- scriptHooks: the old architecture's OnTooltipSetItem on the named
--   tooltip frames below.
-- Both may run on one client; Hints marks each tooltip render so every line
-- is added once. Every global is checked before use and each install step
-- runs once (Install can be called again to pick up late frames).
local Hooks = { installed = {}, watched = setmetatable({}, { __mode = "k" }) }
Addon.ItemHooks = Hooks

Hooks.SCRIPT_TOOLTIPS = {
    "GameTooltip", "ItemRefTooltip",
    "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3",
    "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "ItemRefShoppingTooltip3",
    "WorldMapTooltip", "WorldMapCompareTooltip1", "WorldMapCompareTooltip2", "WorldMapCompareTooltip3",
}
Hooks.BADGE_ICON = "common-icon-redx"

local function Secret(value) return type(issecretvalue) == "function" and issecretvalue(value) == true end

local function Usable(tooltip)
    if type(tooltip) ~= "table" or type(tooltip.AddLine) ~= "function" then return false end
    if type(tooltip.IsForbidden) == "function" then
        local ok, forbidden = pcall(tooltip.IsForbidden, tooltip)
        if not ok or forbidden then return false end
    end
    return true
end

local function HookScript(frame, script, handler)
    if type(frame) ~= "table" or type(frame.HookScript) ~= "function" then return false end
    if type(frame.HasScript) == "function" then
        local ok, has = pcall(frame.HasScript, frame, script)
        if not ok or not has then return false end
    end
    return (pcall(frame.HookScript, frame, script, handler))
end

-- Render marks reset when the tooltip clears or hides.
function Hooks:Watch(tooltip)
    if self.watched[tooltip] then return end
    self.watched[tooltip] = true
    local function Clear(owner) Addon.Hints:ClearMark(owner) end
    HookScript(tooltip, "OnTooltipCleared", Clear)
    HookScript(tooltip, "OnHide", Clear)
end

-- Adds the hint lines for whatever item the tooltip shows.
function Hooks:Apply(tooltip, data, context)
    if not Usable(tooltip) then return 0 end
    self:Watch(tooltip)
    local item = Addon.Collection:ReadTooltipItem(tooltip, data)
    if not item then return 0 end
    if tooltip == _G.GameTooltip and type(tooltip.GetOwner) == "function" then
        local ok, owner = pcall(tooltip.GetOwner, tooltip)
        if ok and owner and not Secret(owner) then self:MarkHovered(owner, item) end
    end
    local ok, added = pcall(Addon.Hints.ApplyTooltip, Addon.Hints, tooltip, item, context)
    return ok and added or 0
end

-- After a Set* call has returned the tooltip is already laid out: resize.
local function Relayout(tooltip, added)
    if added > 0 and type(tooltip.Show) == "function" and type(tooltip.IsShown) == "function" and tooltip:IsShown() then
        tooltip:Show()
    end
end

function Hooks:InstallDataProcessor()
    if self.installed.dataProcessor then return true end
    local types = type(Enum) == "table" and Enum.TooltipDataType or nil
    local processor = type(TooltipDataProcessor) == "table" and TooltipDataProcessor or nil
    if type(types) ~= "table" or types.Item == nil or not processor or type(processor.AddTooltipPostCall) ~= "function" then
        return false
    end
    local ok = pcall(processor.AddTooltipPostCall, types.Item, function(tooltip, data) Hooks:Apply(tooltip, data) end)
    self.installed.dataProcessor = ok or nil
    return ok
end

function Hooks:InstallScriptHooks()
    local count = 0
    self.installed.scripts = self.installed.scripts or {}
    for _, name in ipairs(self.SCRIPT_TOOLTIPS) do
        local tooltip = _G[name]
        if self.installed.scripts[name] then
            count = count + 1
        elseif type(tooltip) == "table" and HookScript(tooltip, "OnTooltipSetItem", function(owner) Hooks:Apply(owner) end) then
            self.installed.scripts[name] = true
            self:Watch(tooltip)
            count = count + 1
        end
    end
    return count
end

-- Carried bag slots get the sell line: the slot is known only from the
-- SetBagItem call (default bags and bag addons both use it).
function Hooks:InstallBagHook()
    if self.installed.bag or type(hooksecurefunc) ~= "function" then return self.installed.bag == true end
    local tooltip = _G.GameTooltip
    if type(tooltip) ~= "table" or type(tooltip.SetBagItem) ~= "function" then return false end
    hooksecurefunc(tooltip, "SetBagItem", function(owner, bagID)
        if Secret(bagID) then return end
        Relayout(owner, Hooks:Apply(owner, nil, { bag = bagID }))
    end)
    self.installed.bag = true
    return true
end

-- Merchant badges -------------------------------------------------------------

Hooks.cornerByButton = setmetatable({}, { __mode = "k" })
Hooks.badges = setmetatable({}, { __mode = "k" })

local external = setmetatable({}, { __mode = "k" })
Hooks.OWNED_ICON = "common-icon-checkmark"
Hooks.OTHER_SOURCE_ICON = "|cffffd34e○|r"
Hooks.PARTIAL_OWNED_ICON = "|cff20e070●|r"
Hooks.RESTRICTED_ICON = "|cffffd34e!|r"

-- Item corners and independent crafting rows share the same visual contract.
function Hooks.CreateMark(host)
    local mark = CreateFrame("Frame", nil, host)
    mark.yiboTransmogMark = true
    mark:EnableMouse(false)
    mark.icon = mark:CreateTexture(nil, "OVERLAY", nil, 7)
    mark.icon:SetAllPoints(mark)
    mark.text = mark:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mark.fontFace = mark.text:GetFont()
    mark.text:SetPoint("CENTER")
    return mark
end

function Hooks.ShowMark(mark, symbol)
    local partial = symbol == Hooks.OTHER_SOURCE_ICON or symbol == Hooks.PARTIAL_OWNED_ICON
        or symbol == Hooks.RESTRICTED_ICON
    if partial then
        mark.text:SetFont(mark.fontFace, math.floor(mark:GetHeight() * 22 / 17 + 0.5), "THICKOUTLINE")
        mark.text:SetText(symbol)
    else
        mark.icon:SetAtlas(symbol)
    end
    mark.text:SetShown(partial)
    mark.icon:SetShown(not partial)
    mark:Show()
end
local function StatusIcon(item, account, reward)
    if not item then return end
    local ok, description = pcall(Addon.Hints.Describe, Addon.Hints, item)
    if not ok or not description then return end
    local state, partial = Addon.Hints:BadgeState(description, account)
    local S = Addon.Model.STATE
    local symbol
    if state == S.UNCOLLECTED then symbol = Hooks.BADGE_ICON
    elseif state == S.SAME_APPEARANCE then symbol = Hooks.OTHER_SOURCE_ICON
    elseif state == S.SOURCE_OWNED then
        if (reward or not account) and description.restricted then symbol = Hooks.RESTRICTED_ICON
        elseif partial then symbol = Hooks.PARTIAL_OWNED_ICON
        else symbol = Hooks.OWNED_ICON end
    end
    if reward then return symbol, state .. (description.restricted and "!" or "") end
    return symbol
end

local function BadgeIcon(item, account, reward)
    if item and Addon.Hints:IsActive("merchantBadge") then return StatusIcon(item, account, reward) end
end
Hooks.BadgeIcon = BadgeIcon

-- A teaching item and its output have independent lifetimes. Generic quality,
-- hover and Vault handlers must never overwrite this second mark.
local products, productMarks, productTips = {}, {}, setmetatable({}, { __mode = "k" })
local opposite = { TOPLEFT = "BOTTOMRIGHT", TOPRIGHT = "BOTTOMLEFT",
    BOTTOMLEFT = "TOPRIGHT", BOTTOMRIGHT = "TOPLEFT" }
local function PaintProduct(button, binding)
    local mark = productMarks[button]
    local symbol = binding and BadgeIcon(binding.id, true)
    if not symbol then
        if mark then mark:Hide() end
        return
    end
    local host = binding.host or button
    if not mark or mark.host ~= host then
        if mark then mark:Hide() end
        mark = Hooks.CreateMark(host)
        mark.host = host
        productMarks[button] = mark
    end
    mark:SetFrameLevel(host:GetFrameLevel() + 5)
    mark:ClearAllPoints()
    local point = Addon.Settings:BadgeCorner()
    if binding.corner == "RIGHT" then
        mark:SetPoint("RIGHT", host, "LEFT", -18, 0)
    else
        -- Mail puts quantity at bottom right unless learning already occupies it.
        local count = binding.mail and (binding.corner == "BOTTOMRIGHT" and "BOTTOMLEFT" or "BOTTOMRIGHT")
        if point == binding.corner then point = opposite[point] end
        if point == count then point = binding.corner == "TOPLEFT" and "TOPRIGHT" or "TOPLEFT" end
        mark:SetPoint(point, host, point, 0, 0)
    end
    local width = host.GetWidth and host:GetWidth()
    local size = not Secret(width) and type(width) == "number" and width > 0 and math.min(16, math.floor(width * 0.45)) or 16
    mark:SetSize(size, size)
    Hooks.ShowMark(mark, symbol)
end

local function BindProduct(_, button, id, corner, host, mail)
    if type(button) ~= "table" or Secret(button) then return end
    local binding = type(id) == "number" and id > 0 and { id = id, corner = corner, host = host, mail = mail } or nil
    products[button] = binding
    if binding and button.IsForbidden and button:IsForbidden() then products[button] = nil; return end
    PaintProduct(button, binding)
end

local function ProductLine(tip, binding)
    if binding.added or not Addon.Hints:IsActive("tooltip") then return end
    local symbol = StatusIcon(binding.id, true)
    local key = symbol == Hooks.BADGE_ICON and "HINT.NEW"
        or symbol == Hooks.OTHER_SOURCE_ICON and "HINT.SAME_APPEARANCE"
        or (symbol == Hooks.OWNED_ICON or symbol == Hooks.PARTIAL_OWNED_ICON) and "HINT.OWNED"
    if not key then return end
    local icon = symbol == Hooks.BADGE_ICON or symbol == Hooks.OWNED_ICON
    local prefix = icon and ("|A:" .. symbol .. ":14:14|a") or symbol
    binding.added = true
    tip:AddLine(prefix .. " " .. Addon:T("HINT.PRODUCT", Addon:T(key)), 1, 1, 1)
    if tip.IsShown and tip:IsShown() then tip:Show() end
end

local function BindProductTip(_, tip, id)
    if not Usable(tip) or type(id) ~= "number" or id <= 0 then return end
    if not productTips[tip] then
        local function Clear(owner) productTips[owner] = nil end
        if not Hooks.productWatched[tip] then
            Hooks.productWatched[tip] = HookScript(tip, "OnTooltipCleared", Clear)
            HookScript(tip, "OnHide", Clear)
        end
        productTips[tip] = { id = id }
    end
    ProductLine(tip, productTips[tip])
end
Hooks.productWatched = setmetatable({}, { __mode = "k" })
local crafting = setmetatable({}, { __mode = "k" })
Hooks.crafting = crafting

local vault = setmetatable({}, { __mode = "k" })
local rewards = setmetatable({}, { __mode = "k" })
local function Badge(button, shown)
    local badge = Hooks.badges[button]
    if not shown then
        if badge then badge:Hide() end
        return
    end
    if rewards[button] or crafting[button] == "output" or not badge or Hooks.cornerByButton[button] ~= Addon.Settings:BadgeCorner() then
        local host = external[button] or button
        badge = badge or Hooks.CreateMark(host)
        local icon = external[button] or button.Icon or button.icon or button.IconTexture or button.iconTexture
        if type(icon) ~= "table" or not icon.GetPoint then icon = button end
        local size = 16
        if icon ~= button and icon.GetWidth then
            local ok, width = pcall(icon.GetWidth, icon)
            if ok and not Secret(width) and type(width) == "number" and width > 0 and width < 30 then
                size = math.max(9, math.floor(width * 0.55))
            end
        end
        if crafting[button] == "output" then
            icon = button.Icon or (button.GetNormalTexture and button:GetNormalTexture()) or button
            local w, h = icon:GetWidth(), icon:GetHeight()
            if not Secret(w) and not Secret(h) and w and h and math.min(w, h) > 0 then
                size = math.floor(math.min(w, h) * 0.55 + 0.5)
            end
        end
        if rewards[button] then badge:SetFrameLevel(button:GetFrameLevel() + 5) end
        badge:SetSize(size, size)
        local point = Addon.Settings:BadgeCorner()
        badge:ClearAllPoints()
        -- Vault reserves the bottom-right line for item level (outside V1 count placement).
        local inset = vault[button] and point == "BOTTOMRIGHT" and 16 or 0
        -- DialogueUI pins a 15px coin at Icon's top left on choices.
        local dx = rewards[button] == "choice" and point == "TOPLEFT" and 13 or 0
        badge:SetPoint(point, icon, point, dx, inset)
        Hooks.cornerByButton[button] = point
        Hooks.badges[button] = badge
    end
    Hooks.ShowMark(badge, shown)
end

-- Recycled item controls must lose the previous mark even for empty slots.
local merchant = setmetatable({}, { __mode = "k" })
local temporary = setmetatable({}, { __mode = "k" })
local tracked = setmetatable({}, { __mode = "k" })
local watched = setmetatable({}, { __mode = "k" })
local function Item(value)
    if Secret(value) then return end
    if type(value) == "string" and value:find("item:%d+") then return value end
    if type(value) == "number" and value > 0 then return value end
end

local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and not Secret(value) then return value end
end

-- Vault owns the slot mapping, including hidden/recycled cells. A displayed
-- character need not be able to wear the item; use the account output icon.
local function PaintVault(button, binding)
    local symbol = Addon.Crafting:Icon(binding.item)
    Badge(button, symbol)
    local corner = symbol and Hooks.cornerByButton[button]
    if binding.onCorner and (corner or binding.corner) then
        binding.onCorner(button, corner)
    end
    binding.corner = corner
end

local function BindVault(_, button, itemID, onCorner)
    if type(button) ~= "table" or Secret(button) or not button.CreateTexture or Read(button.IsForbidden, button) then return end
    local binding = vault[button] or {}
    tracked[button], temporary[button] = nil, nil
    local item = Item(itemID)
    if not item then
        vault[button] = nil
        Badge(button, nil)
        if binding.corner and binding.onCorner then binding.onCorner(button, nil) end
        return
    end
    -- A new item may already have a recipe marker. Never release its corner.
    if binding.item ~= item and binding.corner then
        local info = Addon.Collection:GetItemClass(item)
        if not info or info.classID == 9 then binding.corner = nil end -- recipe or unresolved
    end
    binding.item, binding.onCorner = item, type(onCorner) == "function" and onCorner or nil
    vault[button] = binding
    PaintVault(button, binding)
    -- A recipe listener may release its previous corner later in this dispatch.
    if binding.corner == "TOPLEFT" and binding.onCorner then
        Addon.Collection:After(0, function()
            if vault[button] == binding and binding.corner == "TOPLEFT" and binding.onCorner then
                binding.onCorner(button, binding.corner)
            end
        end)
    end
end

-- Every quest appearance unlocks together on Forever. Generic quality and
-- tooltip hooks must not add back a per-reward choice indicator.
local function SkipReward(button)
    return Addon.Target.id == "Forever" and (button.type == "choice" or button.type == "reward")
        and Addon.Rules:QuestChoicesAllUnlock()
end

local function Paint(button, item, fromHover)
    if vault[button] or rewards[button] then return end
    if type(button) ~= "table" or Secret(button) or not button.CreateTexture or Read(button.IsForbidden, button) then return end
    if crafting[button] == "row" then return end
    item = not SkipReward(button) and Item(item) or nil
    temporary[button] = fromHover and item or nil
    tracked[button] = item
    if crafting[button] == "output" then
        Badge(button, Addon.Crafting:Icon(item))
    else
        Badge(button, BadgeIcon(item))
    end
end

Hooks.PaintOutput = Paint
local config = Addon.Target.itemHooks or {}
local function BagLink(button)
    if config.bagLink then
        local known, link = config.bagLink(button, Read)
        if known then return link end
    end
    local parent = Read(button.GetParent, button)
    local bag = Read(button.GetBagID, button) or (parent and Read(parent.GetID, parent))
    local slot = Read(button.GetSlotID, button) or Read(button.GetID, button)
    if type(bag) ~= "number" or type(slot) ~= "number" or slot < 1 then return end
    local get = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
    return Read(get, bag, slot)
end

local function QuestItem(button)
    local id = Read(button.GetID, button)
    local get = QuestInfoFrame and QuestInfoFrame.questLog and GetQuestLogItemLink or GetQuestItemLink
    return Read(get, button.type, id)
end

local function ButtonItem(button)
    if config.rowItem then
        local item = Item(config.rowItem(button))
        if item then return item end
    end
    if button.objectType == "item" and button.type then return QuestItem(button) end
    if button.itemLocation and C_Item then
        local link = Read(C_Item.GetItemLink, button.itemLocation)
        if link then return link end
    end
    local data = Read(button.GetElementData, button) or button.itemData
    if type(data) ~= "table" or Secret(data) then data = {} end
    local key = data.itemKey or button.itemKey
    local auctionID = type(key) == "table" and not Secret(key) and Item(key.itemID)
    return Item(button.itemLink) or Item(button.link) or Item(button.hyperlink)
        or Item(data.itemLink) or Item(data.link) or Item(Read(button.GetItemLink, button))
        or Item(button.itemID) or Item(data.itemID) or Item(Read(button.GetItemID, button)) or auctionID
end

local function IsItemButton(button)
    return button.itemID or button.itemLink or button.link or Read(button.IsObjectType, button, "ItemButton") or button.GetItemID
        or button.SetItemButtonTexture or button.Icon or button.icon or button.IconTexture
end

-- Page rows are pooled and already refreshed by Pages on data changes.
-- Resolve once per row binding, outside the bag/event scan.
local pageRows = setmetatable({}, { __mode = "k" })
function Hooks:BindPageRow(row, item)
    pageRows[row] = true
    Badge(row, BadgeIcon(item))
end

Hooks.hoverOwners = setmetatable({}, { __mode = "k" })
function Hooks:MarkHovered(button, item)
    if type(button) ~= "table" or Read(button.IsForbidden, button) or not IsItemButton(button) or not button.CreateTexture then return end
    if SkipReward(button) then return end
    -- Tooltip ownership does not imply slot ownership. Only fill gaps.
    if crafting[button] or pageRows[button] or merchant[button] or external[button] or (tracked[button] and not temporary[button]) then return end
    Paint(button, item, true)
    if not self.hoverOwners[button] then
        self.hoverOwners[button] = HookScript(button, "OnLeave", function(owner)
            if temporary[owner] then Paint(owner, ButtonItem(owner)) end
        end)
    end
end

local QueueIcons
local function WatchItem(button, bags)
    if watched[button] or external[button] then return end
    watched[button] = true
    HookScript(button, "OnHide", function(owner)
        if not external[owner] and not merchant[owner] then Paint(owner, nil) end
    end)
    HookScript(button, "OnShow", QueueIcons)
    if type(hooksecurefunc) ~= "function" then return end
    if config.rowItem and button.Icon and type(button.Populate) == "function" then
        pcall(hooksecurefunc, button, "Populate", function(owner)
            Paint(owner, config.rowItem(owner))
        end)
    end
    if config.rowItem and button.Icon and button.TryUpdateDisplay and type(button.UpdateDisplay) == "function" then
        pcall(hooksecurefunc, button, "UpdateDisplay", function(owner) Paint(owner, config.rowItem(owner)) end)
    end
    if type(button.SetItemButtonQuality) == "function" then
        hooksecurefunc(button, "SetItemButtonQuality", function(owner, _, item)
            if external[owner] or merchant[owner] then return end
            if bags and not Secret(item) and item then item = BagLink(owner) or item end
            Paint(owner, item)
        end)
    end
    if type(button.SetItemButtonTexture) == "function" then
        hooksecurefunc(button, "SetItemButtonTexture", function(owner, texture)
            if external[owner] or merchant[owner] then return end
            if Secret(texture) or not texture then Paint(owner, nil) else QueueIcons() end
        end)
    end
end

local dynamicControls = setmetatable({}, { __mode = "k" })
local function Visit(frame, bags, dynamic)
    if Secret(frame) or not frame or Read(frame.IsForbidden, frame) or not Read(frame.IsVisible, frame) then return end
    -- The NPC reward list owns its bindings even during close/quest switches.
    if Addon.Target.id ~= "Retail" and frame == QuestInfoRewardsFrame and not (QuestInfoFrame and QuestInfoFrame.questLog) then return end
    if rewards[frame] or crafting[frame] or external[frame] or frame.yiboTransmogMark then return end
    if dynamic and not dynamicControls[frame] then
        dynamicControls[frame] = true
        local refresh = QueueIcons
        if Read(frame.IsObjectType, frame, "Button") then HookScript(frame, "OnClick", refresh) end
        HookScript(frame, "OnShow", refresh)
        if type(frame.icon) == "table" and type(frame.icon.SetTexture) == "function" and hooksecurefunc then
            pcall(hooksecurefunc, frame.icon, "SetTexture", refresh)
        end
    end
    if IsItemButton(frame) then
        WatchItem(frame, bags)
        local item
        if bags and (config.bagLink or frame.GetBagID or frame.SetItemButtonTexture or Read(frame.IsObjectType, frame, "ItemButton")) then
            item = BagLink(frame)
            if not item and config.bagLink and not frame.bagId and not frame.GetBagID then item = ButtonItem(frame) end
        else
            item = ButtonItem(frame)
        end
        if item or bags or (dynamic and tracked[frame]) or (config.rowItem and frame.rowData) or frame.GetElementData or frame.GetItemID or frame.objectType == "item" then
            Paint(frame, item)
        end
    end
    if not watched[frame] and (frame.GetVerticalScroll or frame.GetScrollPercentage) then
        watched[frame] = true
        HookScript(frame, "OnVerticalScroll", QueueIcons)
        HookScript(frame, "OnMouseWheel", QueueIcons)
        local scrollEvents = _G.ScrollBoxListMixin and ScrollBoxListMixin.Event
        if scrollEvents and scrollEvents.OnViewFramesChanged and type(frame.RegisterCallback) == "function" then
            pcall(frame.RegisterCallback, frame, scrollEvents.OnViewFramesChanged, QueueIcons, Hooks)
        end
    end
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do Visit(child, bags, dynamic) end
    end
end

-- A pooled loot row can change without a size, show or texture event.
-- Check bindings only while the book is visible. Retry unresolved rows
-- at a lower rate while item data loads.
local bindings = setmetatable({}, { __mode = "k" })
local function UpdateRow(row, id, retry)
    if not id then
        if bindings[row] or tracked[row] then Paint(row, nil); bindings[row] = nil end
    elseif bindings[row] ~= id or not tracked[row] or (retry and not (Hooks.badges[row] and Hooks.badges[row]:IsShown())) then
        bindings[row] = id
        Paint(row, config.rowItem(row))
    end
end

local function WatchBook(root)
    local elapsed, pass = 0, 0
    return HookScript(root, "OnUpdate", function(frame, dt)
        elapsed = elapsed + dt
        if elapsed < 0.25 then return end
        elapsed = 0
        if not Addon.initialized or not Addon.Hints:IsActive("merchantBadge") then return end
        pass = (pass + 1) % 4
        Hooks.bookPasses = (Hooks.bookPasses or 0) + 1
        config.visitRows(frame, UpdateRow, pass == 0)
    end)
end

local bagRoots = { "ContainerFrameCombinedBags", "BankFrame", "ReagentBankFrame",
    "EUI_MainBagFrame", "EUI_BankFrame", "NDui_Backpack", "NDui_BackpackBank",
    "Baganator_CategoryViewBackpackViewFrame", "Baganator_SingleViewBackpackViewFrame" }
for index = 1, 13 do bagRoots[#bagRoots + 1] = "ContainerFrame" .. index end
local itemRoots = { "EncounterJournal", "QuestFrame", "QuestMapFrame", "WorldMapFrame",
    "OpenMailFrame", "SendMailFrame", "QuestLogFrame",
    "LootFrame", "MailFrame", "TradeFrame", "GroupLootContainer", "LootHistoryFrame",
    "GuildBankFrame", "CharacterFrame", "InspectFrame", "EquipmentFlyoutFrame", "PVEFrame",
    "CollectionsJournal", "WardrobeFrame", "BlackMarketFrame", "DressUpFrame", "ItemSocketingFrame" }
for _, name in ipairs(config.bagRoots or {}) do bagRoots[#bagRoots + 1] = name end
for _, name in ipairs(config.iconRoots or {}) do itemRoots[#itemRoots + 1] = name end

local function Slot(name, fn, ...)
    local button = _G[name]
    if button and Read(button.IsVisible, button) then Paint(button, Read(fn, ...)) end
end

local function RefreshActions()
    if not GetActionInfo then return end
    for _, bar in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
        "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }) do
        for slot = 1, 12 do
            local button = _G[bar .. slot]
            if button and Read(button.IsVisible, button) and not Secret(button.action) and button.action then
                local ok, kind, id = pcall(GetActionInfo, button.action)
                if ok and not Secret(kind) and kind == "item" then
                    Paint(button, id)
                elseif tracked[button] then
                    Paint(button, nil)
                end
            end
        end
    end
end

local function RefreshSlots()
    for i = 1, 12 do
        Slot("OpenMailAttachmentButton" .. i, GetInboxItemLink, _G.InboxFrame and InboxFrame.openMailID, i)
        Slot("SendMailAttachment" .. i, GetSendMailItemLink, i)
        if i <= 7 then
            Slot("TradePlayerItem" .. i .. "ItemButton", GetTradePlayerItemLink, i)
            Slot("TradeRecipientItem" .. i .. "ItemButton", GetTradeTargetItemLink, i)
        end
        local loot = _G["LootButton" .. i]
        if loot then Slot("LootButton" .. i, GetLootSlotLink, loot.slot or i) end
        local roll = _G["GroupLootFrame" .. i]
        if roll and roll.IconFrame and Read(roll.IsVisible, roll) then
            Paint(roll.IconFrame, Read(GetLootRollItemLink, roll.rollID))
        end
    end
    for _, prefix in ipairs({ "Character", "Inspect" }) do
        for _, key in ipairs({ "Head", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist",
            "Hands", "Waist", "Legs", "Feet", "MainHand", "SecondaryHand", "Ranged" }) do
            local name = prefix .. key .. "Slot"
            local button = _G[name]
            local unit = prefix == "Character" and "player" or (_G.InspectFrame and InspectFrame.unit)
            if button and unit then Slot(name, GetInventoryItemLink, unit, Read(button.GetID, button)) end
        end
    end
    if config.refreshSlots then
        config.refreshSlots(Paint, Read, WatchItem, QueueIcons)
    else
        local offset = _G.BrowseScrollFrame and Read(FauxScrollFrame_GetOffset, BrowseScrollFrame) or 0
        for i = 1, 8 do
            Slot("BrowseButton" .. i .. "Item", GetAuctionItemLink, "list", i + offset)
        end
    end
    if GuildBankFrame and Addon.Core.Target:Has("guild-bank") and Read(GuildBankFrame.IsVisible, GuildBankFrame) then
        local tab = Read(GetCurrentGuildBankTab)
        if not tab then return end
        for slot = 1, 98 do
            local column = math.floor((slot - 1) / 14) + 1
            local row = (slot - 1) % 14 + 1
            local col = GuildBankFrame.Columns and GuildBankFrame.Columns[column]
            local button = col and col.Buttons and col.Buttons[row] or _G["GuildBankColumn" .. column .. "Button" .. row]
            if button and Read(button.IsVisible, button) then
                Paint(button, Read(GetGuildBankItemLink, tab, slot))
            end
        end
    end
end

-- QuestInfo sets the ID after quality; DialogueUI uses a separate pool and
-- index. Read only completed bindings, never a captured item from a timer.
local rewardHooks = setmetatable({}, { __mode = "k" })
local rewardPending, rewardClosed, nativeHook
local function NativeReward(button)
    if Addon.Target.id == "Retail" then return false end
    local native = QuestInfoRewardsFrame
    if not native or not native.RewardButtons or (QuestInfoFrame and QuestInfoFrame.questLog) then return false end
    for _, slot in ipairs(native.RewardButtons) do
        if slot == button then return true end
    end
    return false
end

local rewardStates = setmetatable({}, { __mode = "k" })
local function ClearReward(button)
    rewardStates[button] = nil
    Badge(button, nil)
    rewards[button] = nil
end

local function ClearRewards()
    for button in pairs(rewards) do ClearReward(button) end
end

local function RefreshRewards()
    ClearRewards()
    if rewardClosed or not (GetQuestItemLink or GetQuestItemInfo) or not Addon.Hints:IsActive("merchantBadge") then return end
    local native, frame = QuestInfoRewardsFrame, DUIQuestFrame
    local showNative = native and native.RewardButtons and native:IsVisible() and not (QuestInfoFrame and QuestInfoFrame.questLog)
    local pool = frame and frame.itemButtonPool
    local showDialogue = pool and pool.ProcessActiveObjects and frame.IsVisible and frame:IsVisible()
    if not showNative and not showDialogue then return end
    local id = GetQuestID and GetQuestID()
    local function Bind(button, dialogue)
        if not button or not button.IsVisible or not button:IsVisible() or (button.IsForbidden and button:IsForbidden()) then return end
        local kind = button.type
        if kind ~= "reward" and kind ~= "choice" then return end
        if button.objectType and button.objectType ~= "item" then return end
        if not dialogue and button.questID and id and button.questID ~= id then return end
        local index = button.index
        if not dialogue then index = button:GetID() end
        if type(index) ~= "number" or index < 1 then return end
        if not button.objectType and (dialogue or kind ~= "choice" or not GetQuestItemInfoLootType
            or GetQuestItemInfoLootType(kind, index) ~= 0) then return end
        if not rewardHooks[button] and button.HookScript then
            button:HookScript("OnHide", ClearReward)
            rewardHooks[button] = true
        end
        rewards[button] = dialogue and kind or "native"
        tracked[button], temporary[button] = nil, nil
        -- Keep the exact variant; only use the current slot's numeric ID
        -- when the client has not supplied a link yet. Pool IDs can be stale.
        local ok, item = pcall(GetQuestItemLink, kind, index)
        if not ok or Secret(item) or type(item) ~= "string" or not item:find("item:%d+") then
            local loaded, _, _, _, _, _, slotID = pcall(GetQuestItemInfo, kind, index)
            item = loaded and not Secret(slotID) and type(slotID) == "number" and slotID > 0 and slotID or nil
        end
        local itemID = type(item) == "string" and tonumber(item:match("item:(%d+)")) or item
        if dialogue and button.itemID and button.itemID ~= itemID then item = nil end
        local symbol, state = BadgeIcon(item, true, true)
        rewardStates[button] = tostring(itemID or "?") .. ":" .. (state or (item and "error" or "pending"))
        Badge(button, symbol)
    end
    if showNative then
        for _, button in ipairs(native.RewardButtons) do Bind(button, false) end
    end
    if showDialogue and (not id or not frame.questID or frame.questID == id) then
        pcall(pool.ProcessActiveObjects, pool, function(button) Bind(button, true) end)
    end
end

-- /ytm status inspects the last render without retrying or changing it.
function Hooks:RewardStatus()
    if Addon.Target.id ~= "Mists" then return end
    local native, frame = QuestInfoRewardsFrame, DUIQuestFrame
    local list = {}
    local function Inspect(button, host)
        if not Read(button.IsVisible, button) then return end
        local mark = Hooks.badges[button]
        local index = host == "D" and button.index or Read(button.GetID, button)
        list[#list + 1] = host .. tostring(index or "?") .. "/" .. tostring(button.type or "-") .. "/"
            .. tostring(button.objectType or "-") .. "=" .. (rewardStates[button] or "-") .. "/"
            .. (mark and Read(mark.IsVisible, mark) and "1" or "0")
    end
    if native and Read(native.IsVisible, native) then
        for _, button in ipairs(native.RewardButtons or {}) do Inspect(button, "N") end
    end
    if frame and Read(frame.IsVisible, frame) and frame.itemButtonPool then
        local pool = frame.itemButtonPool
        pcall(pool.ProcessActiveObjects, pool, function(button) Inspect(button, "D") end)
    end
    local id = Read(GetQuestID)
    if #list == 0 and not (id and id > 0) then return end
    return Addon:T("STATUS.REWARDS", id or 0, Addon.Hints:IsActive("merchantBadge") and 1 or 0,
        rewardClosed and 1 or 0, #list > 0 and table.concat(list, " ") or "-")
end

local function QueueRewards()
    if rewardPending or rewardClosed or not C_Timer or not C_Timer.After then return end
    rewardPending = true
    C_Timer.After(0, function()
        rewardPending = nil
        RefreshRewards()
    end)
end

local function InstallRewards()
    if not hooksecurefunc then return end
    if not nativeHook and type(QuestInfo_Display) == "function" then
        nativeHook = pcall(hooksecurefunc, "QuestInfo_Display", QueueRewards)
        if QuestInfoRewardsFrame and QuestInfoRewardsFrame:IsVisible() then QueueRewards() end
    end
    local frame = DUIQuestFrame
    if frame and not rewardHooks[frame] and type(frame.FormatRewards) == "function" then
        rewardHooks[frame] = pcall(hooksecurefunc, frame, "FormatRewards", QueueRewards)
        if rewardHooks[frame] and frame.HookScript then frame:HookScript("OnShow", QueueRewards) end
        if frame.IsVisible and frame:IsVisible() then QueueRewards() end
    end
end

local function RewardEvent(event)
    if event == "QUEST_FINISHED" or event == "QUEST_PROGRESS" then
        rewardClosed = true
        ClearRewards()
    elseif event == "QUEST_DETAIL" or event == "QUEST_COMPLETE" then
        rewardClosed = false
        ClearRewards()
        InstallRewards()
        QueueRewards()
    elseif event == "QUEST_ITEM_UPDATE" or next(rewards) then
        QueueRewards()
    end
end

function Hooks:RefreshIcons()
    for button, binding in pairs(products) do PaintProduct(button, binding) end
    for tip, binding in pairs(productTips) do
        if Usable(tip) and tip:IsShown() then ProductLine(tip, binding) end
    end
    if Addon.Target.id == "Mists" then RefreshRewards() end
    for button, binding in pairs(vault) do PaintVault(button, binding) end
    for button, item in pairs(tracked) do
        if Read(button.IsVisible, button) == false then
            Paint(button, nil)
        else
            Paint(button, item, temporary[button])
        end
    end
    if not Addon.Hints:IsActive("merchantBadge") then return end
    for _, name in ipairs(bagRoots) do
        if _G[name] then Visit(_G[name], true) end
    end
    for _, name in ipairs(itemRoots) do
        if name == config.dynamicRoot and _G[name] then
            config.visitRows(_G[name], UpdateRow, true)
        elseif _G[name] then Visit(_G[name], false, name == "MailFrame") end
    end
    RefreshSlots()
    RefreshActions()
end

QueueIcons = function()
    if Hooks.iconPending or not Addon.initialized then return end
    Hooks.iconPending = true
    Addon.Collection:After(0.05, function()
        Hooks.iconPending = nil
        Hooks:RefreshIcons()
    end)
end

local roots = setmetatable({}, { __mode = "k" })
-- EllesmereUI owns the slot mapping and reuses its data table. Keep only the item reference.
local function Overlay(button, data)
    if not button or not button.CreateTexture then return end
    local host = button._textOverlay or button
    if external[button] ~= host then
        local old = Hooks.badges[button]
        if old then old:Hide(); Hooks.badges[button] = nil end
        external[button] = host
    end
    local info = data and data.info
    Paint(button, data and Item(data.itemLink) or (info and (Item(info.hyperlink) or Item(info.itemID))))
end

function Hooks:InstallIcons()
    if Addon.Target.id == "Mists" then InstallRewards() end
    local bags = _G.EUI_Bags or _G.EUI_MainBagFrame
    if bags and bags.RegisterItemOverlayIcon and self.installed.overlay ~= bags then
        if pcall(bags.RegisterItemOverlayIcon, "YiboTransmog", Overlay) then self.installed.overlay = bags end
    end
    for _, list in ipairs({ bagRoots, itemRoots }) do
        for _, name in ipairs(list) do
            local root = _G[name]
            if root and not roots[root] and name == config.dynamicRoot then
                roots[root] = WatchBook(root)
            elseif root and not roots[root] then
                local refresh = QueueIcons
                roots[root] = HookScript(root, "OnShow", refresh)
                if Read(root.IsVisible, root) then refresh() end
                HookScript(root, "OnMouseWheel", refresh)
            end
        end
    end
    if type(hooksecurefunc) ~= "function" then return end
    if config.installRows then config.installRows(self.installed, Paint) end
    for _, name in ipairs(config.updates or {}) do
        if not self.installed[name] and type(_G[name]) == "function" then
            self.installed[name] = pcall(hooksecurefunc, name, QueueIcons)
        end
    end
    local journal = _G.EncounterJournalItemMixin
    if journal and journal.Init and not self.installed.journal then
        self.installed.journal = pcall(hooksecurefunc, journal, "Init", function(row)
            Paint(row, Item(row.link) or Item(row.itemID))
        end)
    end
    if not self.installed.texture and type(SetItemButtonTexture) == "function" then
        hooksecurefunc("SetItemButtonTexture", function(button, texture)
            if not button or external[button] or not tracked[button] then return end
            if Secret(texture) or not texture then Paint(button, nil) end
        end)
        self.installed.texture = true
    end
    if not self.installed.quality and type(SetItemButtonQuality) == "function" then
        hooksecurefunc("SetItemButtonQuality", function(button, _, item)
            if not button or crafting[button] or external[button] or merchant[button] then return end
            if NativeReward(button) then
                tracked[button], temporary[button] = nil, nil
                ClearReward(button)
                if Addon.Target.id == "Mists" then QueueRewards() end
                return
            end
            if Secret(item) then Paint(button, nil); return end
            if button.objectType == "item" and button.type then
                item = QuestItem(button) or (type(item) == "string" and item)
            elseif item and button.GetBagID then
                item = BagLink(button) or item
            end
            Paint(button, item)
        end)
        self.installed.quality = true
    end
    for _, name in ipairs({ "ContainerFrame_Update", "EncounterJournal_LootUpdate", "QuestInfo_Display",
        "GuildBankFrame_Update", "PaperDollItemSlotButton_Update", "AuctionFrameBrowse_Update" }) do
        if not self.installed[name] and type(_G[name]) == "function" then
            hooksecurefunc(name, QueueIcons)
            self.installed[name] = true
        end
    end
end

function Hooks:IsMerchantShown()
    local frame = _G.MerchantFrame
    return type(frame) == "table" and type(frame.IsShown) == "function" and frame:IsShown() == true
end

-- Re-reads every visible merchant button (sale tab and buyback tab).
function Hooks:RefreshMerchant()
    if not self:IsMerchantShown() then return 0 end
    local enabled = Addon.Hints:IsActive("merchantBadge")
    local frame = _G.MerchantFrame
    local buyback = frame.selectedTab == 2
    local perPage = tonumber(MERCHANT_ITEMS_PER_PAGE) or 10
    local slots = math.max(perPage, tonumber(BUYBACK_ITEMS_PER_PAGE) or 12)
    local shown = 0
    for slot = 1, slots do
        local button = _G["MerchantItem" .. slot .. "ItemButton"]
        if type(button) == "table" then
            local link
            if enabled and type(button.IsShown) == "function" and button:IsShown() then
                if buyback then link = Addon.Collection:GetMerchantLink(slot, true)
                elseif slot <= perPage then
                    local index = type(button.GetID) == "function" and button:GetID() or nil
                    link = index and index > 0 and Addon.Collection:GetMerchantLink(index, false) or nil
                end
            end
            local mark = BadgeIcon(link)
            merchant[button], tracked[button], temporary[button] = true, nil, nil
            Badge(button, mark)
            if mark then shown = shown + 1 end
        end
    end
    self.lastBadges = shown
    return shown
end

function Hooks:ClearMerchant()
    for slot = 1, math.max(tonumber(MERCHANT_ITEMS_PER_PAGE) or 10, tonumber(BUYBACK_ITEMS_PER_PAGE) or 12) do
        local button = _G["MerchantItem" .. slot .. "ItemButton"]
        if button then
            merchant[button], tracked[button], temporary[button] = nil, nil, nil
            Badge(button, false)
        end
    end
end

function Hooks:InstallMerchant()
    if self.installed.merchant or type(hooksecurefunc) ~= "function" then return self.installed.merchant == true end
    local hooked = false
    for _, name in ipairs({ "MerchantFrame_UpdateMerchantInfo", "MerchantFrame_UpdateBuybackInfo" }) do
        if type(_G[name]) == "function" then
            hooksecurefunc(name, function() Hooks:RefreshMerchant() end)
            hooked = true
        end
    end
    if not hooked then return false end
    HookScript(_G.MerchantFrame, "OnHide", function() Hooks:ClearMerchant() end)
    self.installed.merchant = true
    return true
end

-- Quest reward summary ---------------------------------------------------------

Hooks.QUEST_WIDTH = 240

function Hooks:CreateQuestPanel(parent)
    local theme = Addon.Core.UITheme
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    theme:ApplyPixelBackdrop(panel)
    panel:SetBackdropColor(theme.Colors.panel[1], theme.Colors.panel[2], theme.Colors.panel[3], 0.95)
    panel:SetBackdropBorderColor(theme.Colors.lineSoft[1], theme.Colors.lineSoft[2], theme.Colors.lineSoft[3], 1)
    panel:SetPoint("TOPLEFT", parent, "TOPRIGHT", 4, -24)
    panel:SetWidth(self.QUEST_WIDTH)
    panel.lines = {}
    panel:Hide()
    return panel
end

-- Draws the summary for the open quest frame; hides when nothing to say.
function Hooks:RefreshQuest()
    local parent = _G.QuestFrame
    if type(parent) ~= "table" or not Addon.Hints:IsActive("questSummary")
        or not (type(parent.IsShown) == "function" and parent:IsShown()) then
        if self.questPanel then self.questPanel:Hide() end
        return nil
    end
    local summary = Addon.Hints:SummarizeQuest(Addon.Collection:GetQuestRewardSlots())
    local lines = Addon.Hints:QuestLines(summary)
    if #lines == 0 then
        if self.questPanel then self.questPanel:Hide() end
        return summary
    end
    local theme = Addon.Core.UITheme
    self.questPanel = self.questPanel or self:CreateQuestPanel(parent)
    local panel, top = self.questPanel, 10
    for index, line in ipairs(lines) do
        local text = panel.lines[index]
        if not text then
            text = theme:CreateText(panel, theme.Font.assist, theme.Colors.text, "LEFT")
            text:SetWordWrap(true)
            panel.lines[index] = text
        end
        local size = line.kind == "title" and theme.Font.body or theme.Font.assist
        local color = line.kind == "title" and theme.Colors.accent or line.kind == "item" and theme.Colors.text or theme.Colors.muted
        text:SetFont(STANDARD_TEXT_FONT, size)
        text:SetTextColor(color[1], color[2], color[3], 1)
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -top)
        text:SetWidth(self.QUEST_WIDTH - 20)
        text:SetText(line.text)
        text:Show()
        local height = math.max(size + 4, (text.GetStringHeight and text:GetStringHeight()) or 0)
        top = top + height + 4
    end
    for index = #lines + 1, #panel.lines do panel.lines[index]:Hide() end
    panel:SetHeight(top + 6)
    panel:Show()
    self.questLines = lines
    return summary
end

-- Events ------------------------------------------------------------------------

Hooks.EVENTS = { "MERCHANT_SHOW", "MERCHANT_UPDATE", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "QUEST_FINISHED", "ADDON_LOADED", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED" }

-- Invalidate even when reconciliation finds no change in appearance totals.
local collectionEvents = {}
for _, event in ipairs(Addon.Collection.EVENTS or {}) do
    if event:match("^TRANSMOG_.*COLLECTION_") then
        collectionEvents[event] = true
        Hooks.EVENTS[#Hooks.EVENTS + 1] = event
    end
end

if Addon.Target.id == "Mists" then
    for _, event in ipairs({ "QUEST_ITEM_UPDATE", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
        Hooks.EVENTS[#Hooks.EVENTS + 1] = event
    end
end
local iconEvents = { "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "PLAYERBANKSLOTS_CHANGED",
    "GUILDBANKBAGSLOTS_CHANGED", "MAIL_INBOX_UPDATE", "MAIL_SHOW", "MAIL_SEND_INFO_UPDATE",
    "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED", "LOOT_OPENED", "LOOT_SLOT_CLEARED",
    "START_LOOT_ROLL", "PLAYER_EQUIPMENT_CHANGED", "INSPECT_READY", "QUEST_LOG_UPDATE" }
for _, event in ipairs(config.iconEvents or {}) do iconEvents[#iconEvents + 1] = event end
local iconEvent = {}
for _, event in ipairs(iconEvents) do
    iconEvent[event] = true
    Hooks.EVENTS[#Hooks.EVENTS + 1] = event
end

function Hooks:OnEvent(event)
    if Addon.Target.id == "Mists" then
        if event == "QUEST_ITEM_UPDATE" or event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
            RewardEvent(event)
            return
        end
        if event:match("^QUEST_") then RewardEvent(event) end
    end
    if collectionEvents[event] then
        Addon.Hints:Invalidate()
        if Addon.Crafting then Addon.Crafting:Queue(true) end
        QueueIcons()
        return
    end
    if event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED" then
        if not self.actionPending then
            self.actionPending = true
            Addon.Collection:After(0, function()
                self.actionPending = nil
                RefreshActions()
            end)
        end
        return
    end
    if iconEvent[event] then
        if event == "QUEST_LOG_UPDATE" and not (Read(QuestFrame and QuestFrame.IsVisible, QuestFrame)
            or Read(WorldMapFrame and WorldMapFrame.IsVisible, WorldMapFrame)
            or Read(QuestLogFrame and QuestLogFrame.IsVisible, QuestLogFrame)) then return end
        QueueIcons()
        return
    end
    if event ~= "ADDON_LOADED" then QueueIcons() end
    if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
        self:InstallMerchant()
        self:RefreshMerchant()
    elseif event == "QUEST_FINISHED" then
        if self.questPanel then self.questPanel:Hide() end
    elseif event == "ADDON_LOADED" then
        self:Install()
    else
        -- QuestFrame shows itself from the same event; draw on the next frame.
        if not Addon.Collection:After(0, function() Hooks:RefreshQuest() end) then self:RefreshQuest() end
    end
end

-- Update only our own unchanged placeholders. Rebuilding the native tooltip
-- would lose guild-bank context, comparison lines and other addons' text.
local function RefreshNames(tooltip, mark, items)
    if not Usable(tooltip) or not tooltip:IsShown() then return end
    local rows = Addon.Hints:RefreshSourceLines(mark, items)
    if not rows then return end
    local changed = 0
    for key, line in pairs(mark.labels) do
        local label = _G[key]
        local text = label and label:GetText()
        if not Secret(text) and text == line.text then
            local fresh = rows[line.sourceIndex + 1]
            if not mark.double then fresh.text = fresh.text .. "  " .. fresh.right end
            label:SetText(fresh.text)
            if label.SetTextColor then label:SetTextColor(fresh.r, fresh.g, fresh.b) end
            mark.labels[key] = fresh
            changed = changed + 1
        end
    end
    Relayout(tooltip, changed)
end

-- Data changed (new appearance, item data loaded): redraw open hint UI.
function Hooks:RefreshOpen()
    if Addon.Crafting then Addon.Crafting:Queue(true) end
    QueueIcons()
    if self:IsMerchantShown() then self:RefreshMerchant() end
    if self.questPanel and self.questPanel:IsShown() then self:RefreshQuest() end
end

-- Idempotent; returns a summary of what is installed (for /ytm status and specs).
function Hooks:Install()
    if Addon.Crafting then Addon.Crafting:Install() end
    if config.dataProcessor then self:InstallDataProcessor() end
    if config.scriptHooks then self:InstallScriptHooks() end
    local events = Addon.Core and Addon.Core.Events
    if not self.installed.vault and events and type(events.Fire) == "function" then
        self.installed.vault = true
        if Addon.Target.id == "Mists" or Addon.Target.id == "Forever" then
            events:Register("RECIPE_PRODUCT_CELL_CHANGED_V1", self, BindProduct)
            events:Register("RECIPE_PRODUCT_TOOLTIP_V1", self, BindProductTip)
            events:Fire("RECIPE_PRODUCT_LISTENER_READY_V1")
        end
        events:Register("VAULT_ITEM_CELL_CHANGED_V1", self, BindVault)
        events:Fire("ITEM_CELL_LISTENER_READY_V1")
    end
    self:InstallIcons()
    self:InstallBagHook()
    self:InstallMerchant()
    if not self.frame and type(CreateFrame) == "function" then
        self.frame = CreateFrame("Frame")
        QueueIcons()
        for _, event in ipairs(self.EVENTS) do pcall(self.frame.RegisterEvent, self.frame, event) end
        self.frame:SetScript("OnEvent", function(_, event) Hooks:OnEvent(event) end)
        Addon.Messages:Register(Addon.MESSAGE.DATA_CHANGED, Hooks, function() Hooks:RefreshOpen() end)
        Addon.Messages:Register(Addon.MESSAGE.ITEM_DATA_LOADED, Hooks, function(_, payload)
            Hooks:RefreshOpen()
            for tooltip, mark in pairs(Addon.Hints.marks) do
                if mark.labels and payload and payload.itemIDs then
                    pcall(RefreshNames, tooltip, mark, payload.itemIDs)
                end
            end
        end)
    end
    return self:GetStatus()
end

function Hooks:GetStatus()
    local scripts = 0
    for _ in pairs(self.installed.scripts or {}) do scripts = scripts + 1 end
    return { dataProcessor = self.installed.dataProcessor == true, scripts = scripts,
        bag = self.installed.bag == true, merchant = self.installed.merchant == true }
end
