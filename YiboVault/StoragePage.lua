local Addon = _G.YiboVault
local Core = _G.YiboCore
local Theme = Core.UITheme
local Layout = Addon.StorageLayout
local Browse = Addon.StorageBrowse
local Colors = Theme.Colors
local StoragePage = {}
Addon.StoragePage = StoragePage
local CELL_SIZE, CELL_GAP, CELL_MIN_COLUMN_GAP = 42, 5, 3
local ITEM_ROW_HEIGHT = CELL_SIZE + CELL_GAP
local gridGeometry = { size = CELL_SIZE, gap = CELL_MIN_COLUMN_GAP, inset = 2, rowHeight = ITEM_ROW_HEIGHT }
local OWNER_HEIGHT = 42
local OWNER_WIDTH, CONTENT_LEFT = 190, 217

local CHARACTER_AREAS = {
    { id = "bags", label = Addon:T("TEXT.BAGS_FF3D08") }, { id = "mail", label = Addon:T("TEXT.MAIL_1C8E46") },
    { id = "bank", label = Addon:T("TEXT.PERSONAL_BANK_225443") }, { id = "auction", label = Addon:T("TEXT.AUCTIONS_89A4A2") },
    { id = "equipment", label = Addon:T("TEXT.EQUIPMENT_1FAF33") },
}
local GUILD_TAB_COUNT = 8
local itemNameCache = {}
local EQUIPMENT_SLOTS = {
    INVTYPE_HEAD = true, INVTYPE_NECK = true, INVTYPE_SHOULDER = true,
    INVTYPE_CHEST = true, INVTYPE_ROBE = true, INVTYPE_WAIST = true,
    INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true,
    INVTYPE_HAND = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true,
    INVTYPE_CLOAK = true, INVTYPE_WEAPON = true, INVTYPE_SHIELD = true,
    INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true, INVTYPE_HOLDABLE = true,
    INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_RELIC = true,
}

local function GuildTabKey(tabID) return "tab:" .. tostring(tabID) end

local function Text(parent, size, color, justify)
    return Theme:CreateText(parent, size, color, justify)
end

local function ScopedCharacters(context)
    local realm = context and context.scope and context.scope:match("^realm:(.+)$")
    local characters = {}
    for _, character in ipairs(context and context.characters or {}) do
        if not realm or character.realm == realm then characters[#characters + 1] = character end
    end
    return characters
end

local function Scope(characters)
    local ids = {}
    for _, character in ipairs(characters) do ids[#ids + 1] = character.id end
    return { mode = "characters", characterIDs = ids }
end

local function CapacityText(area)
    if not area or not area.totalSlots then return "" end
    local prefix = area.completeCapacity and "" or Addon:T("TEXT.KNOWN_A96951")
    if area.freeSlots ~= nil then
        return string.format(Addon:T("CAPACITY.TOTAL_FREE"), prefix, area.freeSlots, area.totalSlots)
    end
    return string.format(Addon:T("TEXT.S_TOTAL_SLOTS_D_E4410B"), prefix, area.totalSlots)
end

local function CompositionText(area)
    local parts = {}
    for _, location in ipairs(area and area.locations or {}) do
        local capacity = location.capacity
        if capacity and capacity.totalSlots and capacity.totalSlots > 0 then
            local name = capacity.bagName or (tonumber(location.locationKey) == 0 and Addon:T("TEXT.BAGS_FF3D08")
                or (Addon:T("TEXT.CONTAINER_FDA18C") .. tostring(location.locationKey)))
            parts[#parts + 1] = name .. "(" .. capacity.totalSlots .. ")"
        end
    end
    return table.concat(parts, " + ")
end

local function ItemIcon(itemID)
    if type(GetItemIcon) == "function" then return GetItemIcon(itemID) end
    if type(GetItemInfo) == "function" then return select(10, GetItemInfo(itemID)) end
end

local function ItemBorder(record)
    if record then
        local name, quality
        if type(GetItemInfo) == "function" then
            name, _, quality = GetItemInfo(record.itemLink or record.itemID)
        end
        local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        if color then return { color.r, color.g, color.b, 1 }, not name end
        if type(record.itemLink) == "string" then
            local red, green, blue = record.itemLink:match("^|c[fF][fF](%x%x)(%x%x)(%x%x)|H")
            if red then
                return { tonumber(red, 16) / 255, tonumber(green, 16) / 255,
                    tonumber(blue, 16) / 255, 1 }, not name
            end
        end
        -- An uncached item still needs a visible outline until item data arrives.
        return { Colors.muted[1], Colors.muted[2], Colors.muted[3], 1 }, not name
    end
    return Colors.lineSoft
end

function StoragePage:GetItemLevel(record)
    if not record or not record.itemID or type(GetItemInfo) ~= "function" then return nil, false end
    local item = record.itemLink or record.itemID
    local _, _, _, baseLevel, _, _, _, _, equipLoc = GetItemInfo(item)
    if not EQUIPMENT_SLOTS[equipLoc] then return nil, false end
    local detailed = C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
    local level
    if type(detailed) == "function" then
        local ok, value = pcall(detailed, item)
        if ok then level = tonumber(value) end
    else
        level = tonumber(baseLevel)
    end
    return level and level > 0 and math.floor(level) or nil, true
end

local function CreateOwnerRow(page, index)
    local row = Theme:CreateButton(page.ownersContent, 1, "", "character")
    row:SetHeight(OWNER_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -((index - 1) * (OWNER_HEIGHT + Theme.Space.xxs)))
    row:SetPoint("TOPRIGHT", 0, -((index - 1) * (OWNER_HEIGHT + Theme.Space.xxs)))
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(26, 26); row.icon:SetPoint("LEFT", 6, 0)
    row.name = row.label
    Theme:ApplyTextStyle(row.name, Theme.Font.assist)
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 38, -3)
    row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -4); row.name:SetHeight(17)
    row.currentMarker = row:CreateTexture(nil, "OVERLAY")
    row.currentMarker:SetTexture("Interface\\Buttons\\WHITE8x8")
    row.currentMarker:SetVertexColor(unpack(Colors.accent))
    row.currentMarker:SetSize(7, 7)
    row.currentMarker:SetPoint("RIGHT", row, "RIGHT", -9, 0)
    row.currentMarker:Hide()
    row.meta = Text(row, Theme.Font.meta, Colors.muted)
    row.meta:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 38, 3)
    row.meta:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 3)
    row.meta:SetHeight(15)
    row:SetScript("OnClick", function(control)
        page.browse:SelectOwner(control.ownerKey, true)
        if page.explicitGuildKey ~= control.ownerKey then page.explicitGuildKey = nil end
        page.grid:SetVerticalScroll(0)
        StoragePage:Refresh(page, page.context)
    end)
    page.ownerRows[index] = row
    return row
end

local function PlaceCount(cell, corner)
    local point = corner == "TOPLEFT" and "TOPRIGHT" or "TOPLEFT"
    if cell.countPoint == point then return end
    cell.countPoint = point
    cell.count:ClearAllPoints()
    cell.count:SetPoint(point, point == "TOPLEFT" and 3 or -3, -2)
end

-- V1: live button, item ID (nil releases it), optional corner callback.
-- Keep frame references on the synchronous bus, never pass inventory records.
local function PublishCell(cell, item)
    if not StoragePage.cellEvents then return end
    local id = item and item.itemID or nil
    if cell.publishedItemID == id then return end
    cell.publishedItemID = id
    StoragePage.cellEvents:Fire("VAULT_ITEM_CELL_CHANGED_V1", cell, id, PlaceCount)
end

local function ReplayCells(page)
    for _, cell in ipairs(page.itemCells) do
        if cell.publishedItemID then
            StoragePage.cellEvents:Fire("VAULT_ITEM_CELL_CHANGED_V1", cell, cell.publishedItemID, PlaceCount)
        end
    end
end

local function CreateItemCell(content)
    local cell = CreateFrame("Button", nil, content, "BackdropTemplate")
    cell:SetSize(CELL_SIZE, CELL_SIZE)
    -- Grid tiles keep a CELL_GAP between them; each owns its one-pixel frame.
    Theme:ApplyPixelBackdrop(cell)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    -- The icon sits just inside the tile's one-pixel border; Core re-applies
    -- the inset whenever the pixel size changes.
    Theme:SetPixelAnchor(cell.icon, function()
        local px = Theme:GetPixelSize(cell, 1)
        cell.icon:ClearAllPoints(); cell.icon:SetPoint("TOPLEFT", px, -px); cell.icon:SetPoint("BOTTOMRIGHT", -px, px)
    end)
    cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cell.count = Text(cell, Theme.Font.assist, Colors.text, "LEFT")
    PlaceCount(cell)
    cell.itemLevel = Text(cell, Theme.Font.section, { 0.78, 0.62, 1 }, "RIGHT")
    cell.itemLevel:SetPoint("BOTTOMRIGHT", -3, 2)
    cell.itemLevel:SetWidth(CELL_SIZE - 6)
    cell.itemLevel:SetHeight(18)
    cell.itemLevel:SetFont(STANDARD_TEXT_FONT, Theme.Font.section, "OUTLINE")
    cell.emptyLabel = Text(cell, Theme.Font.meta, Colors.muted, "CENTER")
    cell.emptyLabel:SetPoint("TOPLEFT", 2, -3)
    cell.emptyLabel:SetPoint("TOPRIGHT", -2, -3)
    cell.emptyLabel:SetHeight(15)
    cell.emptyLabel:SetText(Addon:T("TEXT.EMPTY_A3EEF8"))
    cell.emptyCount = Text(cell, Theme.Font.assist, Colors.text, "CENTER")
    cell.emptyCount:SetPoint("BOTTOMLEFT", 2, 2)
    cell.emptyCount:SetPoint("BOTTOMRIGHT", -2, 2)
    cell.emptyCount:SetHeight(17)
    cell:SetScript("OnEnter", function(control)
        if not control.item or not GameTooltip then return end
        control:SetBackdropBorderColor(unpack(Colors.accent))
        GameTooltip:SetOwner(control, "ANCHOR_RIGHT")
        GameTooltip._yiboVaultGuildKey = control.hiddenGuildKey
        if control.item.itemLink then GameTooltip:SetHyperlink(control.item.itemLink)
        elseif GameTooltip.SetItemByID then GameTooltip:SetItemByID(control.item.itemID) end
        GameTooltip:Show()
        if Addon.Tooltip then Addon.Tooltip:Append(GameTooltip, control.item.itemID) end
        if control.item.mailStatus == "in-transit" then
            GameTooltip:AddLine(Addon:T("MAIL.IN_TRANSIT_FROM", control.item.senderName or ""), 0.53, 0.70, 0.73)
            GameTooltip:Show()
        end
        if Addon.GoalTargets and Addon.GoalTargets.ref then GameTooltip:AddLine(Addon.Core.BusinessItemActions:GestureLabel() .. Addon:T("TEXT.ADD_TO_ACTION_HUB_OPEN_THE_ADD_MENU_1EB204")); GameTooltip:Show() end
    end)
    cell:SetScript("OnLeave", function(control)
        control:SetBackdropBorderColor(unpack(control.borderColor or Colors.lineSoft))
        if GameTooltip then GameTooltip._yiboVaultGuildKey = nil; GameTooltip:Hide() end
    end)
    cell:SetScript("OnShow", function(control) PublishCell(control, control.item) end)
    cell:SetScript("OnHide", function(control)
        PublishCell(control, nil)
        Layout:HideCellTooltip(control)
    end)
    return cell
end

function StoragePage:Create(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints(parent)
    parent.yiboVaultStoragePage = page
    self.page = page
    page.browse = Browse:New("bags")
    page.ownerRows, page.itemCells, page.areaButtons = {}, {}, {}
    page.resultHeaders = {}
    if Core.Events and Core.Events.Fire and Core.HasCapability and Core:HasCapability("events", 1) then
        self.cellEvents = Core.Events
        self.cellEvents:Register("ITEM_CELL_LISTENER_READY_V1", page, ReplayCells)
    end
    page.pendingItemInfo = {}
    page:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    page:SetScript("OnEvent", function(_, event, itemID, succeeded)
        if event ~= "GET_ITEM_INFO_RECEIVED" or not itemID then return end
        -- A cold name miss has no visible cell. Batch arrivals for this query only.
        local missing = page.missingSearchNames
        if missing and missing[itemID] and succeeded ~= false then
            missing[itemID] = nil
            local name = Core.ItemResolver:GetInfo(itemID).name
            if name and name:lower():find(missing.needle, 1, true) and not missing.queued then
                missing.queued = true
                C_Timer.After(0.15, function()
                    if page.ready and page.missingSearchNames == missing then
                        StoragePage:Refresh(page, page.context)
                    end
                end)
            end
        end
        if not page.pendingItemInfo[itemID] then return end
        page.pendingItemInfo[itemID] = nil
        if succeeded == false then return end
        for index = 1, #page.itemCells do
            local cell = page.itemCells[index]
            if cell and cell.slotIndex and cell.item and cell.item.itemID == itemID then
                StoragePage:UpdateItemCell(page, cell, cell.item, cell.slotIndex or index)
            end
        end
    end)

    local function ExitSearch()
        if page.search:HasFocus() then page.search:ClearFocus() end
        if not page.searchResults and not page.browseScroll then return end
        page.missingSearchNames = nil
        page.searchRefreshSerial = (page.searchRefreshSerial or 0) + 1
        if page.ready then StoragePage:Refresh(page, page.context) end
    end
    page.search = Theme:CreateInput(page, {
        width = 340, height = 30, placeholder = Addon:T("TEXT.SEARCH_ACCOUNT_ITEMS_BY_NAME_OR_ID_CD46C9"), clearable = true,
        OnChanged = function(value)
            page.missingSearchNames = nil
            local _, searching = page.browse:SetQuery(value)
            if not searching then return ExitSearch() end
            if page.grid then
                page.browseScroll = page.browseScroll or page.grid:GetVerticalScroll() or 0
                page.grid:SetVerticalScroll(0)
            end
            page.searchRefreshSerial = (page.searchRefreshSerial or 0) + 1
            local serial = page.searchRefreshSerial
            C_Timer.After(0.15, function()
                if page.ready and page.searchRefreshSerial == serial then
                    StoragePage:Refresh(page, page.context)
                end
            end)
        end,
    })
    page.search:SetPoint("TOPLEFT", page, "TOPLEFT", CONTENT_LEFT, -10)
    page.searchBox, page.searchHint, page.searchClear = page.search, page.search.placeholder, page.search.clearButton
    -- Core's default click refocuses the input, even if another edit box owns focus.
    page.searchClear:SetScript("OnClick", function()
        page.search:SetValue("", true)
        ExitSearch() -- IME can defer OnChanged.
    end)
    page.showHidden = Theme:CreateCheckbox(page, Addon:T("TEXT.SHOW_HIDDEN_GUILDS_4B158B"))
    page.showHidden:SetPoint("TOPLEFT", page, "TOPLEFT", Theme.Geometry.mainInset, -Theme.Geometry.mainInset)
    page.showHidden:SetWidth(OWNER_WIDTH)
    page.showHidden:SetScript("OnClick", function(control)
        page.showHiddenGuilds = not control:GetChecked()
        control:SetChecked(page.showHiddenGuilds)
        if not page.showHiddenGuilds then page.explicitGuildKey = nil end
        StoragePage:Refresh(page, page.context)
    end)
    page.owners = Theme:CreateScrollFrame(page)
    page.owners:SetPoint("TOPLEFT", page.showHidden, "BOTTOMLEFT", 0, -Theme.Space.xs)
    page.owners:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", Theme.Geometry.mainInset, Theme.Geometry.mainInset)
    page.owners:SetWidth(OWNER_WIDTH)
    page.ownersContent = CreateFrame("Frame", nil, page.owners)
    page.ownersContent:SetWidth(OWNER_WIDTH)
    page.owners:SetScrollChild(page.ownersContent)

    page.header = CreateFrame("Frame", nil, page)
    page.header:SetPoint("TOPLEFT", page, "TOPLEFT", CONTENT_LEFT, -46)
    page.header:SetPoint("TOPRIGHT", page, "TOPRIGHT", -12, -46)
    page.header:SetHeight(78)
    page.identityIcon = page.header:CreateTexture(nil, "ARTWORK")
    page.identityIcon:SetSize(46, 46); page.identityIcon:SetPoint("TOPLEFT", 2, -2)
    page.storageStatus = Text(page.header, Theme.Font.section, Colors.accent)
    page.storageStatus:SetPoint("TOPLEFT", page.identityIcon, "TOPRIGHT", 9, -2)
    page.storageStatus:SetPoint("RIGHT", page.header, "CENTER", 0, 0)
    page.storageStatus:SetHeight(22)
    page.identityMeta = Text(page.header, Theme.Font.assist, Colors.muted)
    page.identityMeta:SetPoint("RIGHT", page.header, "CENTER", 0, 0)
    page.identityMeta:SetHeight(20)
    page.bagCapacity = Text(page.header, Theme.Font.assist, Colors.text)
    page.bagCapacity:SetPoint("TOPLEFT", page.header, "TOP", 0, -2)
    page.bagCapacity:SetPoint("TOPRIGHT", page.header, "TOPRIGHT", 0, -2)
    page.bagCapacity:SetHeight(21)
    page.bankCapacity = Text(page.header, Theme.Font.assist, Colors.text)
    page.bankCapacity:SetPoint("TOPLEFT", page.bagCapacity, "BOTTOMLEFT", 0, -1)
    page.bankCapacity:SetPoint("TOPRIGHT", page.bagCapacity, "BOTTOMRIGHT", 0, -1)
    page.bankCapacity:SetHeight(21)
    page.composition = Text(page.header, Theme.Font.meta, Colors.muted)
    page.composition:SetPoint("BOTTOMLEFT", page.header, "BOTTOMLEFT", 0, 0)
    page.composition:SetPoint("BOTTOMRIGHT", page.header, "BOTTOMRIGHT", 0, 0)
    page.composition:SetHeight(20)

    for index = 1, GUILD_TAB_COUNT do
        local button = Theme:CreateButton(page, 105, "", "view")
        button:SetPoint("TOPLEFT", page.header, "BOTTOMLEFT", (index - 1) * 111, -4)
        button:SetScript("OnClick", function()
            if page.browse:SelectSource(button.tabKey, button.tabEnabled) then
                page.grid:SetVerticalScroll(0)
                self:Refresh(page, page.context)
            end
        end)
        page.areaButtons[index] = button
    end

    page.transitMoney = Text(page, Theme.Font.assist, Colors.text)
    page.transitMoney:SetPoint("TOPLEFT", page.header, "BOTTOMLEFT", 8, -40)
    page.transitMoney:SetPoint("RIGHT", page.header, "RIGHT", -8, 0)
    page.transitMoney:SetHeight(20)
    page.transitMoney:Hide()
    page.grid = Theme:CreateScrollFrame(page)
    page.grid:SetPoint("TOPLEFT", page.header, "BOTTOMLEFT", 0, page.transitMoney:IsShown() and -62 or -42)
    page.grid:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -12, 12)
    page.itemsContent = CreateFrame("Frame", nil, page.grid)
    page.itemsContent:SetSize(1, 1)
    page.grid:SetScrollChild(page.itemsContent)
    page.grid:HookScript("OnSizeChanged", function() StoragePage:LayoutCells(page) end)
    page.grid:HookScript("OnVerticalScroll", function() StoragePage:LayoutCells(page) end)
    page.empty = Text(page.grid, Theme.Font.assist, Colors.muted)
    page.empty:SetPoint("TOPLEFT", 8, -8)
    page.empty:SetPoint("RIGHT", -8, 0)
    page.empty:SetHeight(26)
    page:HookScript("OnSizeChanged", function() StoragePage:LayoutChrome(page) end)
    self:LayoutChrome(page)
    page.ready = true
end

function StoragePage:LayoutChrome(page)
    local width = page.context and page.context.surfaceAvailableWidth or page:GetWidth()
    local inset, rowGap = Theme.Geometry.mainInset, Theme.Space.xs
    page.header:SetShown(not page.searchResults)
    if page.searchResults then
        page.owners:Hide()
        page.ownerPicker:Layout(1, { compact = false })
        Layout:HideTabs(page.areaButtons)
        if page.guildTabDropdown then page.guildTabDropdown:Hide() end
        Layout:PlaceOccupancy(page, {}, inset, inset, width)
        page.transitMoney:Hide()
        page.detailWidth = math.max(1, width - 2 * inset)
        local stacked = page.detailWidth < page.showHidden:GetWidth() + Theme.Space.sm + 220
        page.showHidden:ClearAllPoints()
        page.showHidden:SetPoint("TOPLEFT", inset, -inset)
        local left = stacked and 0 or page.showHidden:GetWidth() + Theme.Space.sm
        local top = stacked and Theme.Size.standard + rowGap or 0
        page.search:ClearAllPoints()
        page.search:SetPoint("TOPLEFT", page, "TOPLEFT", inset + left, -inset - top)
        page.search:SetWidth(page.detailWidth - left)
        page.grid:ClearAllPoints()
        page.grid:SetPoint("TOPLEFT", page, "TOPLEFT", inset, -inset - top - page.search:GetHeight() - rowGap)
        page.grid:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -inset, inset)
        return
    end
    local compact = width < Theme.Geometry.characterRosterMinWidth
    local left = compact and inset or (page.ownerWidth or OWNER_WIDTH) + inset + Theme.Space.sm + Theme.Geometry.scrollbarGutter
    local searchTop = compact and (inset + Theme.Size.standard + rowGap) or inset
    page.owners:SetShown(not compact)
    -- Owner list ↔ owner dropdown is the Core character choice
    -- (adaptive-choice:2); this page draws only its own roster rows.
    local picker = page.ownerPicker
    if not picker then
        picker = Theme:CreateAdaptiveChoice(page, { kind = "character", dropdownWidth = 240, menuPageSize = 8,
            onSelect = function(value)
                page.browse:SelectOwner(value, true)
                if page.explicitGuildKey ~= value then page.explicitGuildKey = nil end
                page.grid:SetVerticalScroll(0)
                self:Refresh(page, page.context)
            end })
        page.ownerPicker = picker
    end
    picker:SetOptions(page.ownerOptions or {}); picker:SetValue(page.selectedOwner)
    picker:ClearAllPoints(); picker:SetPoint("TOPLEFT", inset, -inset)
    local pickerWidth = math.min(240, math.max(1, width - inset * 2 - page.showHidden:GetWidth() - Theme.Space.sm))
    picker:Layout(pickerWidth, { compact = compact and page.ownerOptions ~= nil })
    if compact and page.ownerOptions then
        page.showHidden:ClearAllPoints(); page.showHidden:SetPoint("LEFT", picker, "RIGHT", Theme.Space.sm, 0)
    else
        page.showHidden:ClearAllPoints(); page.showHidden:SetPoint("TOPLEFT", inset, -inset)
    end
    local detailWidth = math.max(1, width - left - inset)
    page.detailWidth = detailWidth
    page.search:ClearAllPoints(); page.search:SetPoint("TOPLEFT", page, "TOPLEFT", left, -searchTop); page.search:SetWidth(detailWidth)
    page.header:ClearAllPoints(); page.header:SetPoint("TOPLEFT", page.search, "BOTTOMLEFT", 0, -rowGap)
    page.header:SetWidth(detailWidth)
    local composition = page.composition:GetText()
    page.header:SetHeight(composition and composition ~= "" and 70 or 54)
    local tabs = page.tabs or CHARACTER_AREAS
    local gap, height = Theme.Space.xxs, 28
    local columns, buttonWidth = Layout:TabColumns(tabs, detailWidth)
    local rows = math.ceil(#tabs / columns)
    if page.guildSelection and rows > 1 then
        local dropdown = page.guildTabDropdown
        if not dropdown then
            dropdown = Theme:CreateDropdown(page, 160)
            page.guildTabDropdown = dropdown
            dropdown:SetHeight(height)
            dropdown:SetPoint("TOPLEFT", page.header, "BOTTOMLEFT", 0, -rowGap)
            dropdown:SetOnValueChanged(function(value, option)
                if page.browse:SelectSource(value, not option.disabled) then
                    page.grid:SetVerticalScroll(0)
                    self:Refresh(page, page.context)
                else
                    Layout:ShowGuildTabDropdown(dropdown, page.tabs, page.area, page.detailWidth)
                end
            end)
        end
        Layout:HideTabs(page.areaButtons)
        Layout:ShowGuildTabDropdown(dropdown, tabs, page.area, detailWidth)
        rows = 1
    else
        if page.guildTabDropdown then page.guildTabDropdown:Hide() end
        Layout:PlaceTabs(page.areaButtons, tabs, page.area, page.header, buttonWidth, columns, gap, height, rowGap)
    end
    local top = rowGap + rows * height + math.max(0, rows - 1) * gap + rowGap
    local occupancyHeight = Layout:PlaceOccupancy(page, page.occupancyLabels or {}, left,
        searchTop + page.search:GetHeight() + rowGap + page.header:GetHeight() + top, detailWidth)
    if occupancyHeight > 0 then top = top + occupancyHeight + rowGap end
    page.transitMoney:ClearAllPoints()
    page.transitMoney:SetPoint("TOPLEFT", page.header, "BOTTOMLEFT", 8, -top)
    page.transitMoney:SetPoint("RIGHT", page.header, "RIGHT", -8, 0)
    if page.transitMoney:IsShown() then top = top + 24 end
    page.grid:ClearAllPoints()
    page.grid:SetPoint("TOPLEFT", page.header, "BOTTOMLEFT", 0, -top)
    page.grid:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -inset, inset)
end

function StoragePage:GetGridColumns(width)
    return Layout:GridColumns(width or 0, CELL_SIZE, CELL_MIN_COLUMN_GAP, 2)
end

function StoragePage:GetGridColumnOffset(width, columns, column)
    return Layout:GridOffset(width or 0, columns, column, CELL_SIZE, CELL_MIN_COLUMN_GAP, 2, true)
end

function StoragePage:GetGridContentHeight(slotCount, columns)
    return Layout:GridHeight(slotCount, columns, ITEM_ROW_HEIGHT, 2)
end

function StoragePage:BuildSlots(records, areaID, freeSlots, freeGroups)
    local slots = {}
    if areaID == "equipment" then
        for slot = 1, 19 do slots[slot] = false end
        for _, record in ipairs(records or {}) do
            local slot = tonumber(record.location and record.location.slot)
            if slot and slot >= 1 and slot <= 19 then slots[slot] = record end
        end
    else
        for _, record in ipairs(records or {}) do slots[#slots + 1] = record end
        if type(freeGroups) == "table" then
            for _, group in ipairs(freeGroups) do
                slots[#slots + 1] = { emptySlots = group.emptySlots, emptyLabelKey = group.emptyLabelKey }
            end
        elseif type(freeSlots) == "number" and freeSlots > 0 then
            slots[#slots + 1] = { emptySlots = math.floor(freeSlots) }
        end
    end
    return slots
end

local function SearchItemName(record)
    local itemID = record.itemID
    local name = itemNameCache[itemID]
    if not name then
        local info = Core.ItemResolver:GetInfo(itemID)
        name = info and info.name
        itemNameCache[itemID] = name
    end
    return name
end

function StoragePage:UpdateItemCell(page, cell, record, index)
    local item = record and record.itemID and record or nil
    local emptySlots = record and record.emptySlots
    Layout:ClearReusedCellTooltip(cell, cell.item, item)
    if Addon.GoalTargets then Addon.GoalTargets:Bind(cell, item) end
    cell.item = item
    PublishCell(cell, item)
    local result = page.searchResults and page.searchResults[index]
    cell.hiddenGuildKey = item and item.source == "guild-bank" and page.selectedHiddenGuildKey or nil
    if result then
        cell.hiddenGuildKey = result.hiddenGuildKey
        if not cell.itemLabel then
            cell.itemLabel = Text(cell, Theme.Font.body, Colors.text, "LEFT")
            cell.itemLabel:SetPoint("TOPLEFT", cell, "TOPRIGHT", Theme.Space.xs, 0)
            cell.sourceLabel = Text(cell, Theme.Font.assist, Colors.muted, "LEFT")
            cell.sourceLabel:SetPoint("BOTTOMLEFT", cell, "BOTTOMRIGHT", Theme.Space.xs, 0)
        end
        local width = page.resultGeometry.size - CELL_SIZE - Theme.Space.xs
        cell.itemLabel:SetSize(width, CELL_SIZE / 2)
        cell.sourceLabel:SetSize(width, CELL_SIZE / 2)
        cell.itemLabel:SetText(SearchItemName(item) or tostring(item.itemID))
        cell.sourceLabel:SetText(result.source)
        cell.itemLabel:Show()
        cell.sourceLabel:Show()
    elseif cell.itemLabel then
        cell.itemLabel:Hide()
        cell.sourceLabel:Hide()
    end
    cell.icon:SetShown(item ~= nil)
    cell.icon:SetTexture(item and ItemIcon(item.itemID) or nil)
    local itemLevel
    if item then itemLevel = self:GetItemLevel(item) end
    cell.itemLevel:SetText(itemLevel and tostring(itemLevel) or "")
    local count = result and result.quantity or item and item.quantity or 1
    local quantity = item and (item.mailStatus == "in-transit"
        and (Addon:T("MAIL.TRANSIT_SHORT") .. tostring(count))
        or (not itemLevel or result and count > 1) and tostring(count)) or ""
    cell.count:SetFont(STANDARD_TEXT_FONT,
        #quantity > 3 and Theme.Font.assist or Theme.Font.section, "OUTLINE")
    cell.count:SetText(quantity)
    cell.emptyLabel:SetShown(emptySlots ~= nil)
    cell.emptyLabel:SetText(Addon:T(record and record.emptyLabelKey or "TEXT.EMPTY_A3EEF8"))
    cell.emptyCount:SetShown(emptySlots ~= nil)
    cell.emptyCount:SetText(emptySlots and tostring(emptySlots) or "")
    cell:SetBackdropColor(unpack(item and Theme:GetDataRowColor(index) or emptySlots and Colors.panel or Colors.bg))
    local borderColor, needsItemInfo = ItemBorder(item)
    cell.borderColor = borderColor
    if cell.IsMouseOver and cell:IsMouseOver() then
        cell:SetBackdropBorderColor(unpack(Colors.accent))
    else
        cell:SetBackdropBorderColor(unpack(borderColor))
    end
    if needsItemInfo and item and not page.pendingItemInfo[item.itemID]
        and Addon.Core.ItemResolver:GetInfo(item.itemID).state ~= "ready" then
        page.pendingItemInfo[item.itemID] = true
        local id = item.itemID
        Addon.Core.ItemResolver:Request(id, function(info)
            local callback = page:GetScript("OnEvent")
            if callback then callback(page, "GET_ITEM_INFO_RECEIVED", id, info and info.state == "ready") end
        end)
    end
end

local function LayoutSearch(page, geometry)
    local grid, content = page.grid, page.itemsContent
    local inset, gap, size = geometry.inset, geometry.gap, geometry.size
    local headerHeight = Theme.Size.standard
    local function Measure(width)
        local columns = Layout:GridColumns(width, size, gap, inset)
        local height = inset
        for _, section in ipairs(geometry.sections) do
            section.top = height
            section.rows = math.ceil(section.count / columns)
            height = height + headerHeight + section.rows * ITEM_ROW_HEIGHT
        end
        return columns, height + inset
    end
    local columns, height = Measure(page.detailWidth)
    local width = Core.AccountView:GetScrollSurfaceWidth(
        { surfaceAvailableWidth = page.detailWidth }, grid, height, 0)
    if width < page.detailWidth then columns, height = Measure(width) end

    -- Keep slot indices dense: headings and incomplete rows never bind item buttons.
    local viewport = grid:GetHeight() or 0
    local top = math.max(0, math.min(grid:GetVerticalScroll() or 0, height - viewport))
    local used = 0
    for index, section in ipairs(geometry.sections) do
        local header = page.resultHeaders[index] or Text(content, Theme.Font.section, Colors.text, "LEFT")
        page.resultHeaders[index] = header
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT", content, "TOPLEFT", inset, -section.top)
        header:SetSize(width - 2 * inset, headerHeight)
        header:SetTextColor(Theme:GetCharacterNameColor(section.class))
        header:SetText(section.label)
        header:Show()
        local start = section.top + headerHeight
        local first = math.max(0, math.floor((top - start) / ITEM_ROW_HEIGHT) - 2)
        local last = math.min(section.rows, math.ceil((top + viewport - start) / ITEM_ROW_HEIGHT) + 2)
        for offset = first * columns, math.min(last * columns, section.count) - 1 do
            local slot = section.first + offset
            used = used + 1
            local cell = page.itemCells[used] or CreateItemCell(content)
            page.itemCells[used], cell.slotIndex = cell, slot
            StoragePage:UpdateItemCell(page, cell, page.slots[slot], slot)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", content, "TOPLEFT",
                Layout:GridOffset(width, columns, offset % columns + 1, size, gap, inset, true),
                -start - math.floor(offset / columns) * ITEM_ROW_HEIGHT)
            cell:Show()
        end
    end
    for index = #geometry.sections + 1, #page.resultHeaders do page.resultHeaders[index]:Hide() end
    Layout:HideGridCells(page.itemCells, used + 1)
    content:SetSize(width, height)
    grid:SetContentHeight(height)
end

function StoragePage:LayoutCells(page)
    if not page.detailWidth then return end
    local slots = page.slots or {}
    local geometry = page.resultGeometry or gridGeometry
    if page.resultGeometry then
        geometry.size = math.max(CELL_SIZE, math.min(geometry.preferredWidth,
            page.detailWidth - Theme.Geometry.scrollbarGutter - 2 * geometry.inset))
        return LayoutSearch(page, geometry)
    end
    Layout:RenderGrid(page.grid, page.itemsContent, page.itemCells, #slots, geometry, CreateItemCell,
        function(cell, slot) self:UpdateItemCell(page, cell, slots[slot], slot) end, page.detailWidth)
end

local function RecordArea(record)
    return record.source == "guild-bank" and GuildTabKey(record.location and record.location.tabID)
        or record.source
end

local function CompareSource(left, right)
    return tostring(left.sourceID) < tostring(right.sourceID)
end

function StoragePage:ShowSearchResults(page, owners, groups)
    local slots, results, sections, labelWidth = {}, {}, {}, 150
    for _, owner in ipairs(owners) do
        local first = #slots + 1
        local group = groups[owner.key]
        -- Tabs supply display order and localized names, never search eligibility.
        for _, tab in ipairs(owner.tabs) do
            local records = group and group.bySource[tab.id]
            if records then
                local source = owner.guildKey and (Addon:T("TEXT.GUILD_BANK_973C01") .. " · " .. tab.label) or tab.label
                labelWidth = math.max(labelWidth, Theme:MeasureText(Theme.Font.assist, source))
                table.sort(records, CompareSource)
                -- Keep the first real record for tooltip/actions; only the label sums stacks.
                local byVariant = {}
                for _, record in ipairs(records) do
                    local link = record.itemLink
                    local payload = link and (link:match("|H([^|]+)|h") or link)
                    local key = table.concat({ record.itemID, record.variantKey or "", payload or "",
                        record.mailStatus or "", record.senderCharacterID or record.senderName or "" }, "\031")
                    local result = byVariant[key]
                    if not result then
                        result = { source = source, quantity = 0,
                            hiddenGuildKey = owner.hidden and owner.guildKey or nil }
                        byVariant[key] = result
                        slots[#slots + 1] = record
                        results[#slots] = result
                    end
                    result.quantity = result.quantity + record.quantity
                end
            end
        end
        if #slots >= first then
            sections[#sections + 1] = { first = first, count = #slots - first + 1, label = owner.label,
                class = owner.character and owner.character.class }
        end
    end
    page.slots, page.searchResults = slots, results
    page.resultGeometry = { sections = sections, preferredWidth = CELL_SIZE + Theme.Space.xs + math.ceil(labelWidth) + 4,
        gap = Theme.Space.sm, inset = gridGeometry.inset, rowHeight = ITEM_ROW_HEIGHT }
    self:LayoutChrome(page)
    page.empty:SetText(#slots == 0 and Addon:T("TEXT.NO_CACHED_ITEMS_MATCH_89E336") or "")
    self:LayoutCells(page)
end

function StoragePage:Refresh(host, context)
    local page = host and (host.yiboVaultStoragePage or host)
    if not page then return end
    if not page.ready then error(page.createError or Addon:T("TEXT.THE_YIBOVAULT_STORAGE_PAGE_COULD_NOT_BE_CR_4D13AE")) end
    if self.pendingGuildKey then
        page.explicitGuildKey = self.pendingGuildKey
        page.showHiddenGuilds = true
        page.browse.normal.owner = self.pendingGuildKey
        page.browse.normal.source = nil
        self.pendingGuildKey = nil
    end
    page.context = context or page.context
    if not page.context then return end

    local characters = ScopedCharacters(page.context)
    local scope = Scope(characters)
    local needle, searching = page.browse:SetQuery(page.search:GetText())
    local guildOptions = { includeHiddenGuilds = page.showHiddenGuilds == true,
        guildKey = not searching and page.explicitGuildKey or nil }
    local revision = Addon.Items:GetRevision()
    local cacheKey = table.concat({ tostring(revision), table.concat(scope.characterIDs, "\030"),
        guildOptions.includeHiddenGuilds and "1" or "0", guildOptions.guildKey or "" }, "\031")
    local snapshot = page.searchSnapshot
    if not snapshot or snapshot.key ~= cacheKey then
        snapshot = {
            key = cacheKey,
            summary = Addon.Items:GetStorageSummary(scope, guildOptions),
            query = Addon.Items:Query({ scope = scope, includeHiddenGuilds = guildOptions.includeHiddenGuilds,
                guildKey = guildOptions.guildKey }),
            auctionStates = Addon.Items:GetSourceState("auction", scope),
        }
        page.searchSnapshot = snapshot
    end
    local summary, query, auctionStates = snapshot.summary, snapshot.query, snapshot.auctionStates
    page.showHidden:SetChecked(page.showHiddenGuilds == true)
    local transitMoney = not searching and Addon.Items:GetMailTransitMoney(scope) or {}
    local summaryByID = {}
    for _, entry in ipairs(summary.characters) do summaryByID[entry.characterID] = entry end
    local owners, ownerByKey = {}, {}

    for _, character in ipairs(characters) do
        local entry = summaryByID[character.id]
        local auction = auctionStates[character.id] and auctionStates[character.id].locations.auction
        local displayName = Addon.Core.Characters:FormatName(character, {
            nameMode = "short", realmMode = searching and "omit" or "sameRealm",
            referenceRealm = (Addon.Core.Characters:GetCurrent() or {}).realm,
        })
        local owner = { key = character.id, label = displayName or character.id,
            realm = character.realm, entry = entry, character = character,
            auction = auction and auction.completedScan and {
                hasStale = auction.status ~= "known" and auction.status ~= "known-empty" } or nil }
        owner.tabs = {}
        for _, area in ipairs(CHARACTER_AREAS) do
            local scanned = entry and entry[area.id] or area.id == "auction" and owner.auction
            owner.tabs[#owner.tabs + 1] = { id = area.id, label = area.label,
                enabled = scanned ~= nil or (area.id == "mail" and transitMoney[character.id] ~= nil) }
        end
        owners[#owners + 1] = owner
        ownerByKey[owner.key] = owner
    end
    local guildOwnerCount = 0
    for _, guild in ipairs(summary.guilds) do
        local guildName = guild.guildName or Addon:T("TEXT.GUILD_AE2266")
        local hidden = Addon:IsGuildHidden(guild.guildKey)
        local owner = { key = guild.guildKey, label = Addon:GuildLabel(guildName, guild.realm, " · "),
            realm = guild.realm, guildKey = guild.guildKey, hidden = hidden, tabAreas = {}, tabs = {} }
        for _, tab in ipairs(guild.tabs.locations or {}) do
            local tabID = tonumber(tab.location and tab.location.tabID)
            if tabID and tabID >= 1 and tabID <= GUILD_TAB_COUNT then
                local area = { totalSlots = tab.capacity and tab.capacity.totalSlots,
                    freeSlots = tab.capacity and tab.capacity.freeSlots,
                    completeCapacity = true,
                    hasStale = tab.status ~= "known" and tab.status ~= "known-empty" }
                owner.tabAreas[GuildTabKey(tabID)] = area
                owner.tabs[tabID] = { id = GuildTabKey(tabID),
                    label = tab.location.tabName or (Addon:T("TEXT.TAB_0C0C77") .. tabID), enabled = true, stale = area.hasStale }
            end
        end
        for tabID = 1, GUILD_TAB_COUNT do
            if not owner.tabs[tabID] then owner.tabs[tabID] = {
                id = GuildTabKey(tabID), label = Addon:T("TEXT.TAB_0C0C77") .. tabID, enabled = false } end
        end
        guildOwnerCount = guildOwnerCount + 1
        table.insert(owners, guildOwnerCount, owner)
        ownerByKey[owner.key] = owner
    end

    local ownerWidth = Theme:MeasureText(Theme.Font.body, Addon:T("TEXT.SHOW_HIDDEN_GUILDS_4B158B")) + 26
    for _, owner in ipairs(owners) do
        ownerWidth = math.max(ownerWidth, Theme:MeasureText(Theme.Font.assist, owner.label) + 61)
    end
    local width = page.context.surfaceAvailableWidth or page:GetWidth()
    page.ownerWidth = math.max(124, math.min(214, math.floor(width * 0.30), math.ceil(ownerWidth)))
    page.showHidden:SetWidth(page.ownerWidth)
    page.owners:SetWidth(page.ownerWidth)
    local missing = searching and { needle = needle } or nil
    page.missingSearchNames = missing
    local function MatchName(record)
        local name = SearchItemName(record)
        if not name then missing[record.itemID] = true end
        return name
    end
    local groups = Browse:GroupRecords(query.records, query.transitRecords, needle, MatchName, RecordArea, ownerByKey)
    if searching then return self:ShowSearchResults(page, owners, groups) end
    page.searchResults, page.resultGeometry = nil, nil
    for _, header in ipairs(page.resultHeaders) do header:Hide() end

    local selection = page.browse:Selection()
    local selected = Browse:ResolveOwner(selection, owners, ownerByKey)
    page.tabs = selected and selected.tabs or {}
    page.guildSelection = selected and selected.guildKey ~= nil
    selection.owner = selected and selected.key
    selection.source = Browse:ResolveSource(selection.source, page.tabs)
    page.selectedOwner, page.area = selection.owner, selection.source
    page.ownerOptions = {}
    for _, owner in ipairs(owners) do
        page.ownerOptions[#page.ownerOptions + 1] = {
            value = owner.key, label = owner.label, class = owner.character and owner.character.class,
        }
    end
    if page.renderedOwner ~= page.selectedOwner or page.renderedArea ~= page.area then
        page.browseScroll = nil
        page.grid:SetVerticalScroll(0)
    end
    page.renderedOwner, page.renderedArea = page.selectedOwner, page.area
    page.selectedHiddenGuildKey = selected and selected.hidden and selected.guildKey or nil
    local copper = page.area == "mail" and selected and transitMoney[selected.key]
    page.transitMoney:SetText(copper and Addon:T("MAIL.TRANSIT_MONEY", copper / 10000) or "")
    page.transitMoney:SetShown(not not copper)
    local current = Core.Characters:GetCurrent()
    for index, owner in ipairs(owners) do
        local row = page.ownerRows[index] or CreateOwnerRow(page, index)
        row.ownerKey = owner.key
        local selectedRow = owner.key == page.selectedOwner
        local currentRow = owner.character and current and owner.key == current.id
        row.characterClass = owner.character and owner.character.class
        row:SetState(selectedRow and "selected" or "default")
        row.currentMarker:SetShown(currentRow and true or false)
        row.name:ClearAllPoints()
        row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 38, -3)
        row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", currentRow and -23 or -6, -4)
        row.name:SetHeight(17)
        row.name:SetText(owner.label)
        row.meta:SetText(owner.hidden and Addon:T("TEXT.HIDDEN_EXCLUDED_FROM_TOTALS_9EDBA9") or tostring(owner.realm or ""))
        local coords = owner.character and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[owner.character.class]
        if coords then
            row.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            row.icon:SetTexCoord(unpack(coords))
        else
            row.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
            row.icon:SetTexCoord(0, 1, 0, 1)
        end
        row:Show()
    end
    for index = #owners + 1, #page.ownerRows do page.ownerRows[index]:Hide() end
    local rosterHeight = #owners * OWNER_HEIGHT + math.max(0, #owners - 1) * Theme.Space.xxs
    local rosterWidth = Core.AccountView:GetScrollSurfaceWidth(
        { surfaceAvailableWidth = page.ownerWidth }, page.owners, rosterHeight, 0)
    page.ownersContent:SetSize(rosterWidth, math.max(1, rosterHeight))
    page.owners:SetContentHeight(rosterHeight)

    local area = selected and ((selected.tabAreas and selected.tabAreas[page.area])
        or (selected.entry and selected.entry[page.area])
        or (page.area == "auction" and selected.auction))
    local showStale = selected and area and area.hasStale
        and (selected.guildKey or current and current.id == selected.key)
    local mailCoverage = selected and page.area == "mail" and selected.character
        and Addon:GetCharacterCoverage(selected.key, "mail").inbox
    local partialMail = mailCoverage and (mailCoverage.unscannedCount or 0) > 0
    local statuses = {}
    if selected and selected.hidden then statuses[#statuses + 1] = Addon:T("TEXT.HIDDEN_EXCLUDED_FROM_TOTALS_9EDBA9") end
    if partialMail then
        statuses[#statuses + 1] = Addon:T(showStale and "TEXT.MAIL_WAS_ONLY_PARTLY_VISIBLE_LAST_SCAN_CE80CD" or "TEXT.MAIL_IS_ONLY_PARTLY_VISIBLE_760FD7")
    elseif showStale then
        statuses[#statuses + 1] = Addon:T("TEXT.LAST_CACHED_E8E0E4")
    end
    local hasStatus = #statuses > 0
    page.storageStatus:SetText(table.concat(statuses, " · "))
    page.storageStatus:SetShown(hasStatus)
    page.identityMeta:SetPoint("TOPLEFT", page.storageStatus, hasStatus and "BOTTOMLEFT" or "TOPLEFT", 0, hasStatus and -2 or 0)
    page.identityMeta:SetText(selected and (selected.character and
        (Addon:T("TEXT.LEVEL_347FBE") .. tostring(selected.character.level or "?") .. " · " .. tostring(selected.realm or "") .. " · " .. tostring(selected.character.class or ""))
        or tostring(selected.realm or "")) or "")
    local classCoords = selected and selected.character and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[selected.character.class]
    if classCoords then
        page.identityIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        page.identityIcon:SetTexCoord(unpack(classCoords))
    else
        page.identityIcon:SetTexture(selected and "Interface\\Icons\\INV_Misc_Bag_10" or nil)
        page.identityIcon:SetTexCoord(0, 1, 0, 1)
    end
    local bagArea = selected and selected.entry and selected.entry.bags
    local bankArea = selected and selected.entry and selected.entry.bank
    local containerSource = page.area == "bags" or page.area == "bank"
    page.occupancyLabels = Addon.BagCapacity:OccupancyLabels(containerSource and area, page.area)
    page.bagCapacity:SetText(not containerSource and bagArea and (Addon:T("TEXT.BAGS_CBB611") .. CapacityText(bagArea)) or "")
    page.bankCapacity:SetText(not containerSource and bankArea and (Addon:T("TEXT.PERSONAL_BANK_32E155") .. CapacityText(bankArea)) or "")
    page.composition:SetText(not containerSource and (bagArea and CompositionText(bagArea) or
        (selected and selected.guildKey and CapacityText(area))) or "")
    self:LayoutChrome(page)

    local group = selected and groups[selected.key]
    local records = group and group.bySource[page.area] or {}
    table.sort(records, CompareSource)
    local freeSlots = area and tonumber(area.freeSlots) or nil
    local freeGroups = Addon.BagCapacity:Group(area, page.area)
    page.slots = selected and self:BuildSlots(records, page.area, freeSlots, freeGroups) or {}
    local emptyMessage = not selected and Addon:T("TEXT.NO_CHARACTERS_OR_SCANNED_GUILD_BANKS_ARE_I_F21456")
        or not page.area and Addon:T("TEXT.NO_VIEWABLE_SOURCE_HAS_BEEN_SCANNED_YET_63655B")
        or Addon:T("TEXT.NO_RECORDED_ITEMS_IN_THIS_STORAGE_AREA_34E6E1")
    page.empty:SetText(#page.slots == 0 and emptyMessage or "")
    self:LayoutCells(page)
    if page.browseScroll then
        page.grid:SetVerticalScroll(page.browseScroll)
        page.browseScroll = nil
    end
end

function StoragePage:OpenGuild(guildKey)
    if not (Addon.db.byGuild and Addon.db.byGuild[guildKey]) then return end
    self.pendingGuildKey = guildKey
    local page = self.page
    if page then
        page.explicitGuildKey = guildKey
        page.showHiddenGuilds = true
        page.search:SetValue("", false)
        page.browse:SetQuery("")
        page.browse:SelectOwner(guildKey, true)
        -- The explicit refresh supersedes any pending non-empty search.
        page.searchRefreshSerial = (page.searchRefreshSerial or 0) + 1
    end
    Core.AccountView:ShowPage(Addon.AccountPage.ID)
    page = self.page
    if page then
        self.pendingGuildKey = nil
        page.explicitGuildKey = guildKey
        page.showHiddenGuilds = true
        page.browse:SelectOwner(guildKey)
        self:Refresh(page, page.context)
    end
end
