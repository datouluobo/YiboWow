local Addon, Core = _G.YiboVault, _G.YiboCore
local Page, PAGE_ID = { pendingItems = {} }, "vault-items"
Addon.AccountPage = Page
Page.ID = PAGE_ID
local Theme = Core.UITheme
local Layout = Addon.StorageLayout
local Browse = Addon.StorageBrowse
local sources = {"bags", "equipment", "bank", "mail", "auction", "guild-bank"}
local cachedSources = {"bags", "equipment", "bank", "mail", "auction"}
local sourceTabs = {}
for index, source in ipairs(sources) do
    sourceTabs[index] = { id = source, enabled = true }
end
local sidebarWidth = 168
local slotSize, slotStep = 37, 43
local gridGeometry = { size = slotSize, gap = slotStep - slotSize, inset = 2, rowHeight = slotStep }
local rosterMinimumGridColumns = 8
function Page:SourceLabel(source)
    if source == "guild-bank" then return Addon:T("FOREVER.guild_bank") end
    if source == "bank" then return Addon:T("FOREVER.bank") end
    if source == "mail" then return Addon:T("FOREVER.mail") end
    if source == "auction" then return Addon:T("FOREVER.auction") end
    return source == "equipment" and Addon:T("FOREVER.equipment") or Addon:T("FOREVER.bags")
end
function Page:PendingStatus(source)
    if source == "bank" and Addon._bankWaiting then return "bank_waiting" end
    if source == "auction" then return "auction_pending" end
    return source == "mail" and "mail_pending" or (source == "bank" and "bank_pending" or "pending")
end
function Page:CanRefresh(source)
    return (source ~= "guild-bank" or Addon:IsGuildBankReadable()) and (source ~= "bank" or Addon._bankOpen) and (source ~= "mail" or Addon:IsMailboxReadable()) and (source ~= "auction" or Addon:IsAuctionReadable())
end
function Page:StatusLabel(status)
    local labels = { guild_none = Addon:T("FOREVER.STATUS_guild_none"), guild_identity = Addon:T("FOREVER.STATUS_guild_identity"), guild_no_view = Addon:T("FOREVER.STATUS_guild_no_view"), guild_pending = Addon:T("FOREVER.STATUS_guild_pending"), guild_waiting = Addon:T("FOREVER.STATUS_guild_waiting"), guild_partial = Addon:T("FOREVER.STATUS_guild_partial"), pending = Addon:T("FOREVER.STATUS_pending"), known = Addon:T("FOREVER.STATUS_known"),
        stale = Addon:T("FOREVER.STATUS_stale"), error = Addon:T("FOREVER.STATUS_error"), empty = Addon:T("FOREVER.STATUS_empty"), bank_pending = Addon:T("FOREVER.STATUS_bank_pending"), mail_pending = Addon:T("FOREVER.STATUS_mail_pending"), mail_incomplete = Addon:T("FOREVER.STATUS_mail_incomplete"), auction_pending = Addon:T("FOREVER.STATUS_auction_pending"), auction_incomplete = Addon:T("FOREVER.STATUS_auction_incomplete") }
    if status == "bank_waiting" then return Addon:T("FOREVER.STATUS_bank_waiting") end
    return labels[status] or labels.pending
end
function Page:Status(source, characterID)
    if source == "guild-bank" then return Addon:GuildBankViewStatus() end
    if source == "auction" and Addon._auctionOpen and Addon._auctionPendingReason then return "auction_incomplete" end
    if source == "mail" and Addon._mailOpen and Addon._mailPendingReason then return "mail_incomplete" end
    local states = characterID and Addon:GetCharacterCoverage(characterID, source) or {}
    if not next(states) then return self:PendingStatus(source) end
    local stale, empty, pending = false, true, false
    for _, state in pairs(states) do
        if state.status == "error" then return "error" end
        if state.status == "stale" then stale = true end
        if (state.recordCount or 0) > 0 then empty = false end
        if not state.completedScan then pending = true end
    end
    if pending or (source == "bank" and Addon._bankWaiting) then return self:PendingStatus(source) end
    return stale and "stale" or (empty and "empty" or "known")
end
local function ItemInfo(record)
    local info = Core.ItemResolver:GetInfo(record.itemID)
    if info and (info.state == "unloaded" or info.state == "loading") and not Page.pendingItems[record.itemID] then
        Page.pendingItems[record.itemID] = true
        Core.ItemResolver:Request(record.itemID, function(result)
            Page.pendingItems[record.itemID] = nil
            if result and result.state == "ready" then
                local host = Page.host
                if host then
                    local visible = Layout:ItemReady(host.grid, record.itemID)
                    if visible or host.searching then Core.AccountView:NotifyPageChanged(PAGE_ID) end
                end
            end
        end)
    end
    return info or {}
end
function Page:Create(parent)
    parent.browse = Browse:New(Addon.db.settings.foreverSource)
    local function SearchChanged(value)
        local _, searching = parent.browse:SetQuery(value)
        if not searching then
            if parent.search:HasFocus() then parent.search:ClearFocus() end
            if not parent.searching and not parent.browseScroll then return end
            if parent.context then Page:Refresh(parent, parent.context) end
            return
        end
        parent.browseScroll = parent.browseScroll or parent.scroll:GetVerticalScroll() or 0
        parent.scroll:SetVerticalScroll(0)
        -- Refresh reads the current EditBox, never a queued copy of the query.
        Core.AccountView:NotifyPageChanged(PAGE_ID)
    end
    parent.search = Theme:CreateInput(parent, {
        width = 320, height = 28, maxLetters = 100, clearable = true,
        placeholder = Addon:T("FOREVER.SEARCH_ITEMS"),
        OnChanged = SearchChanged,
    })
    parent.search.clearButton:SetScript("OnClick", function()
        parent.search:SetValue("")
        SearchChanged("")
    end)
    parent.search:SetPoint("TOPRIGHT", -Theme.Geometry.mainInset, -Theme.Geometry.mainInset)
    local definitions = {}
    for index, source in ipairs(sources) do
        definitions[index] = { id = source, title = Page:SourceLabel(source) }
    end
    parent.sourceStrip = Theme:CreateBusinessTabs(parent, definitions)
    parent.sourceStrip:ClearAllPoints(); parent.sourceStrip:SetAllPoints(parent)
    parent.tabs = parent.sourceStrip.buttons
    for index, source in ipairs(sources) do
        local button = parent.tabs[source]
        button:ClearAllPoints(); button:SetWidth(110)
        button:SetHeight(28)
        button:SetPoint("TOPLEFT", 12 + (index - 1) * 120, -45)
        button:SetScript("OnClick", function()
            parent.search:SetValue("")
            parent.browse:SetQuery("")
            parent.browse:SelectSource(source, true)
            Addon.db.settings.foreverSource = parent.browse.normal.source
            parent.selectedGuildTab = nil
            parent.container:SetValue("all")
            parent.scroll:SetVerticalScroll(0)
            Core.AccountView:NotifyPageChanged(PAGE_ID)
        end)
    end
    parent.refresh = Theme:CreateButton(parent, 100, Addon:T("FOREVER.REFRESH"), "secondary")
    parent.refresh:SetHeight(28)
    parent.refresh:SetPoint("TOPRIGHT", -12, -45)
    parent.refresh:SetScript("OnClick", function() if parent.refresh.state == "disabled" or not Page:CanRefresh(Addon.db.settings.foreverSource) then return end; Addon:ScanInitial("manual"); Core.AccountView:NotifyPageChanged(PAGE_ID) end)
    parent.status = Theme:CreateText(parent, Theme.Font.assist, Theme.Colors.muted)
    parent.status:SetPoint("TOPLEFT", 12, -82); parent.status:SetPoint("RIGHT", -12, 0); parent.status:SetHeight(26)
    parent.transitMoney = Theme:CreateText(parent, Theme.Font.assist, Theme.Colors.text)
    parent.transitMoney:SetPoint("RIGHT", -12, 0); parent.transitMoney:SetHeight(20)
    parent.transitMoney:Hide()
    parent.capacity = Theme:CreateText(parent, Theme.Font.assist, Theme.Colors.muted)
    parent.capacity:SetHeight(24)
    parent.scroll = Theme:CreateScrollFrame(parent)
    parent.scroll:SetPoint("TOPLEFT", 12, -144); parent.scroll:SetPoint("BOTTOMRIGHT", -12, 10)
    parent.content = CreateFrame("Frame", nil, parent.scroll); parent.scroll:SetScrollChild(parent.content)
    parent.rosterScroll = Theme:CreateScrollFrame(parent)
    parent.rosterScroll:SetPoint("BOTTOMLEFT", Theme.Geometry.mainInset, Theme.Geometry.mainInset)
    parent.rosterScroll:SetWidth(sidebarWidth)
    parent.showHidden = Theme:CreateCheckbox(parent, Addon:T("TEXT.SHOW_HIDDEN_GUILDS_4B158B"))
    parent.showHidden:SetPoint("TOPLEFT", Theme.Geometry.mainInset, -Theme.Geometry.mainInset)
    parent.showHidden:SetWidth(sidebarWidth)
    parent.rosterScroll:SetPoint("TOPLEFT", parent.showHidden, "BOTTOMLEFT", 0, -Theme.Space.xs)
    parent.showHidden:SetScript("OnClick", function(control)
        control:SetChecked(not control:GetChecked())
        if not parent.searching then parent.explicitGuild = nil end
        Core.AccountView:NotifyPageChanged(PAGE_ID)
    end)
    parent.rosterContent = CreateFrame("Frame", nil, parent.rosterScroll)
    parent.rosterContent:SetWidth(sidebarWidth-16)
    parent.rosterScroll:SetScrollChild(parent.rosterContent)
    parent.rosterButtons, parent.grid = {}, {}
    parent.resultHeaders = {}
    Layout:WatchCells(parent.grid)
    parent.guildTabAnchor = CreateFrame("Frame", nil, parent)
    parent.guildTabAnchor:SetSize(1, 1)
    parent.guildTabs = {}
    parent.container = Theme:CreateDropdown(parent, 156)
    parent.container:SetPoint("TOPLEFT", sidebarWidth+24, -117)
    parent.container:SetOnValueChanged(function()
        parent.scroll:SetVerticalScroll(0)
        Core.AccountView:NotifyPageChanged(PAGE_ID)
    end)
    local function paintGrid()
        if parent.gridRecords then Page:PaintGrid(parent) end
    end
    parent.scroll:HookScript("OnSizeChanged", paintGrid)
    parent.scroll:HookScript("OnVerticalScroll", paintGrid)
end
local function SearchItemName(record)
    return ItemInfo(record).name
end
local function LocationLabel(record)
    local source, location = record.source, record.location
    if source == "bags" then return Addon:T("FOREVER.BAG_SLOT", location.container, location.slot) end
    if source == "bank" then return Addon:T("FOREVER.BANK_SLOT", location.container, location.slot) end
    if source == "mail" then return Addon:T("FOREVER.MAIL_SLOT", location.slot, location.attachmentIndex) end
    if source == "auction" then return Addon:T("FOREVER.AUCTION_SLOT", record.auctionID) end
    if source == "guild-bank" then return Addon:T("FOREVER.GUILD_SLOT", location.tabID, location.slot) end
    return Addon:T("FOREVER.EQUIPMENT_SLOT", location.slot)
end
local function HasCompletedSource(characterID, source)
    for _, state in pairs(Addon:GetCachedCharacterCoverage(characterID, source)) do
        if state.completedScan then return true end
    end
    return false
end

local function SelectOwner(parent, id)
    parent.browse:SelectOwner(id)
    if not parent.searching then
        parent.explicitGuild = nil
        parent.selectedGuildTab = nil
        parent.container:SetValue("all")
    end
    parent.scroll:SetVerticalScroll(0)
    Core.AccountView:NotifyPageChanged(PAGE_ID)
end

local function CharacterLabel(character)
    return Core.Characters:FormatName(character, { nameMode = "short", realmMode = "full" })
end

local function PaintRoster(parent, owners, selected)
    if parent.compactRoster then
        local options = {}
        for _, owner in ipairs(owners) do
            options[#options + 1] = { value = owner.id, class = owner.class,
                label = owner.label or CharacterLabel(owner) }
        end
        local picker = parent.ownerPicker
        picker:SetOptions(options); picker:SetValue(selected and selected.id)
        picker:Layout(nil, { compact = true })
        return
    end
    local height = math.max(0, #owners * 36 - Theme.Space.xxs)
    local width = Core.AccountView:GetScrollSurfaceWidth(
        { surfaceAvailableWidth = parent.rosterScroll:GetWidth() }, parent.rosterScroll, height, 0)
    for index, owner in ipairs(owners) do
        local button = parent.rosterButtons[index]
        if not button then
            button = Theme:CreateButton(parent.rosterContent, sidebarWidth-16, "", "character")
            button:SetPoint("TOPLEFT", 0, -(index-1)*36)
            button:SetHeight(32)
            button.label:ClearAllPoints()
            button.label:SetPoint("LEFT", Theme.Space.xs, 0)
            button.label:SetPoint("RIGHT", -Theme.Space.xs, 0)
            button:SetScript("OnClick", function(self)
                SelectOwner(parent, self.ownerID)
            end)
            parent.rosterButtons[index] = button
        end
        button.ownerID = owner.id
        button:SetWidth(width)
        button:SetText(owner.label or CharacterLabel(owner))
        button.characterClass = owner.class
        button:SetState(selected and selected.id == owner.id and "selected" or "default")
        button:Show()
    end
    for index = #owners + 1, #parent.rosterButtons do parent.rosterButtons[index]:Hide() end
    parent.rosterContent:SetSize(width, math.max(1, height))
    parent.rosterScroll:SetContentHeight(height)
end

local function BagLabel(kind, suffix)
    return "|TInterface/Icons/" .. kind.icon .. ":16:16|t " .. Addon:T(kind.key, suffix):gsub("%s+$", "")
end

local function SearchOwners(groups, matches, characters)
    local ordered = {}
    for _, group in ipairs(matches) do
        if group.guildKey then
            local owner = { key = group.id, guildKey = group.guildKey, tabs = {},
                label = group.guildName or Addon:T("TEXT.GUILD_AE2266"), hidden = Addon:IsGuildHidden(group.id) }
            if owner.hidden then owner.label = owner.label .. Addon:T("TEXT.HIDDEN_EXCLUDED_FROM_TOTAL_EA8796") end
            for tab, records in pairs(group.bySource) do
                owner.tabs[#owner.tabs + 1] = { id = tab,
                    label = records[1].location.tabName or Addon:T("FOREVER.TAB_NUMBER", tab) }
            end
            table.sort(owner.tabs, function(a, b) return a.id < b.id end)
            ordered[#ordered + 1] = owner
        end
    end
    for _, character in ipairs(characters) do
        local group = groups[character.id]
        if group then
            local tabs = {}
            for _, source in ipairs(cachedSources) do
                tabs[#tabs + 1] = { id = source, label = Page:SourceLabel(source) }
                if source == "bags" and group.gathering then
                    tabs[#tabs + 1] = { id = "gathering", label = BagLabel(group.gathering, "") }
                end
            end
            ordered[#ordered + 1] = { key = character.id, character = character, tabs = tabs,
                label = Core.Characters:FormatName(character, { nameMode = "short", realmMode = "omit" }) or character.id }
        end
    end
    return ordered
end

local function SelectContainer(parent, records, source, searching, characterID, guildCoverage, width)
    local byContainer = source == "bags" or source == "bank"
    local byTab = source == "guild-bank"
    if parent.guildTabDropdown then parent.guildTabDropdown:Hide() end
    if searching or not (byContainer or byTab) then
        parent.container:Hide()
        Layout:HideTabs(parent.guildTabs)
        return records, "all", 0
    end

    local key = byTab and "tabID" or "container"
    local ids, seen, coverage = {}, {}, {}
    if byContainer and characterID then
        coverage = Addon:GetCachedCharacterCoverage(characterID, source)
        for locationKey, state in pairs(coverage) do
            local id = tonumber(locationKey)
            if id and state.completedScan and state.capacity and (state.capacity.totalSlots or 0) > 0 then
                ids[#ids + 1], seen[id] = id, true
            end
        end
    end
    for tab, state in pairs(guildCoverage or {}) do
        local id = tonumber(tab)
        if state.completedScan then ids[#ids + 1], seen[id] = id, true end
    end
    for _, record in ipairs(records) do
        local id = record.location[key]
        if id ~= nil and not seen[id] then ids[#ids + 1], seen[id] = id, true end
    end
    table.sort(ids)

    local selected, selectorHeight
    if byTab then
        parent.container:Hide()
        local tabs = {}
        if #ids > 0 then tabs[1] = { id = "all", label = Addon:T("FOREVER.ALL_GUILD_TABS"), enabled = true } end
        for _, id in ipairs(ids) do
            local state = guildCoverage and guildCoverage[tostring(id)]
            tabs[#tabs + 1] = { id = id, enabled = true, label = state and state.location and state.location.tabName
                or Addon:T("FOREVER.TAB_NUMBER", id),
                stale = state and state.status ~= "known" and state.status ~= "known-empty" }
        end
        selected = Browse:ResolveSource(parent.selectedGuildTab, tabs) or "all"
        parent.selectedGuildTab = selected
        local gap, height = Theme.Space.xxs, 28
        local columns, buttonWidth = Layout:TabColumns(tabs, width)
        if columns < #tabs then
            local dropdown = parent.guildTabDropdown
            if not dropdown then
                dropdown = Theme:CreateDropdown(parent, 160)
                parent.guildTabDropdown = dropdown
                dropdown:SetHeight(height)
                dropdown:SetPoint("TOPLEFT", parent.guildTabAnchor, "TOPLEFT")
                dropdown:SetOnValueChanged(function(value)
                    parent.selectedGuildTab = value
                    parent.scroll:SetVerticalScroll(0)
                    Core.AccountView:NotifyPageChanged(PAGE_ID)
                end)
            end
            Layout:HideTabs(parent.guildTabs)
            Layout:ShowGuildTabDropdown(dropdown, tabs, selected, width)
            selectorHeight = height
        else
            for index = #parent.guildTabs + 1, #tabs do
                local button = Theme:CreateButton(parent, 105, "", "view")
                button:SetHeight(28)
                button:SetScript("OnClick", function(control)
                    if not control.tabEnabled or control.tabKey == parent.selectedGuildTab then return end
                    parent.selectedGuildTab = control.tabKey
                    parent.scroll:SetVerticalScroll(0)
                    Core.AccountView:NotifyPageChanged(PAGE_ID)
                end)
                parent.guildTabs[index] = button
            end
            Layout:PlaceTabs(parent.guildTabs, tabs, selected, parent.guildTabAnchor, buttonWidth, columns, gap, height, 0)
            selectorHeight = #tabs > 0 and height or 0
        end
    else
        Layout:HideTabs(parent.guildTabs)
        local options = { { value = "all", label = Addon:T("FOREVER.ALL_CONTAINERS") } }
        for _, id in ipairs(ids) do
            local label = Addon:T("FOREVER.CONTAINER_NUMBER", id)
            local kind = source == "bags" and Addon:GatheringType(id, coverage[tostring(id)])
            if kind then label = BagLabel(kind, tostring(id)) end
            options[#options + 1] = { value = id, label = label }
        end
        selected = seen[parent.container.value] and parent.container.value or "all"
        parent.container:SetOptions(options)
        parent.container:SetValue(selected)
        parent.container:SetShown(#ids > 1)
        selectorHeight = #ids > 1 and 34 or 0
    end

    if not seen[selected] then return records, selected, selectorHeight end
    local filtered = {}
    for _, record in ipairs(records) do
        if record.location[key] == selected then filtered[#filtered + 1] = record end
    end
    return filtered, selected, selectorHeight
end

local function CreateGridTile(parent)
    local tile = CreateFrame("Button", nil, parent, "BackdropTemplate")
    tile:SetSize(slotSize, slotSize)
    -- Tiles keep a gap between them; each owns a one-pixel, border-only frame.
    Theme:ApplyPixelBackdrop(tile, { background = false })
    tile.icon = tile:CreateTexture(nil,"ARTWORK")
    Layout:InsetIcon(tile)
    tile.count = Theme:CreateText(tile, Theme.Font.assist, Theme.Colors.text, "RIGHT")
    tile.count:SetFont(STANDARD_TEXT_FONT, Theme.Font.assist, "OUTLINE")
    Layout.PlaceCount(tile)
    tile.emptyLabel = Theme:CreateText(tile, Theme.Font.assist, Theme.Colors.muted, "CENTER")
    tile.emptyLabel:SetAllPoints(tile)
    tile:EnableMouse(true)
    tile:SetScript("OnEnter", function(self) Addon:ShowStorageTooltip(self) end)
    local function hideTooltip(control) Layout:HideCellTooltip(control) end
    tile:SetScript("OnLeave", hideTooltip)
    tile:SetScript("OnShow", function(control) Layout:PublishCell(control, control.record) end)
    tile:SetScript("OnHide", function(control)
        Layout:PublishCell(control, nil)
        hideTooltip(control)
    end)
    return tile
end

local function PaintItemTile(parent, tile, record, result)
    tile.locationText = record.state == "stale" and Addon:T("FOREVER.SEARCH_STALE_LOCATION",LocationLabel(record))
        or LocationLabel(record)
    local owner = parent.searchOwners and parent.searchOwners[record.characterID]
    if owner then tile.locationText = Core.Characters:FormatName(owner, { nameMode = "original", realmMode = "full" }) .. " · " .. tile.locationText end
    if record.guildKey and Addon:IsGuildHidden(record.guildKey) then
        tile.locationText = Addon:T("TEXT.HIDDEN_EXCLUDED_FROM_ACCOUNT_TOTAL_79BC9B") .. " · " .. tile.locationText
    end
    local info = ItemInfo(record)
    tile.itemName = info.name or Addon:T("FOREVER.ITEM_ID",record.itemID)
    tile.icon:SetTexture(info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    local quantity = tostring(result and result.quantity or record.quantity)
    tile.count:SetText(record.mailStatus == "in-transit" and (Addon:T("MAIL.TRANSIT_SHORT") .. quantity) or quantity)
    local quality = info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
    if quality then
        tile:SetBackdropBorderColor(quality.r, quality.g, quality.b)
    else
        tile:SetBackdropBorderColor(unpack(record.state == "stale" and Theme.Colors.muted or Theme.Colors.line))
    end
end

function Page:PaintGrid(parent)
    local records, groups = parent.gridRecords, parent.freeGroups
    local geometry = parent.resultGeometry
    local function Update(tile, slot)
        local record, group = records[slot], groups[slot - #records]
        Layout:ClearReusedCellTooltip(tile, tile.record, record)
        tile.record = record
        Addon.GoalTargets:Bind(tile, record)
        tile.icon:SetShown(record ~= nil)
        tile.count:SetShown(record ~= nil)
        tile.emptyLabel:SetShown(group ~= nil)
        local result = parent.searchResults and parent.searchResults[slot]
        if record then
            PaintItemTile(parent, tile, record, result)
        else
            tile.emptyLabel:SetText(Addon:T(group.emptyLabelKey) .. "\n" .. group.emptySlots)
            tile:SetBackdropBorderColor(0, 0, 0, 0)
        end
        Layout:ResultLabels(tile, result, geometry, slotSize, tile.itemName)
        Layout:PublishCell(tile, record)
    end
    if geometry then
        geometry.size = math.max(slotSize, math.min(geometry.preferredWidth,
            parent.gridWidth - Theme.Geometry.scrollbarGutter - 2 * geometry.inset))
        return Layout:RenderSearch(parent.scroll, parent.content, parent.grid, parent.resultHeaders,
            geometry, parent.gridWidth, CreateGridTile, Update)
    end
    Layout:RenderGrid(parent.scroll, parent.content, parent.grid, #records + #groups, gridGeometry,
        CreateGridTile, Update, parent.gridWidth)
end

function Page:Refresh(parent, context)
    parent.context = context
    local browse = parent.browse
    local query, searching = browse:SetQuery(parent.search:GetText())
    parent.searching = searching
    local characters = context.characters or {}
    local ids, owners = {}, {}
    for _, candidate in ipairs(characters) do
        ids[#ids + 1] = candidate.id
        owners[candidate.id] = candidate
    end
    local current = Core.Characters:GetCurrentID()
    local character = Browse:ResolveOwner(browse.normal, characters, owners, current)
    local id = character and character.id
    local offline = id and id ~= current
    local width = context.surfaceAvailableWidth or parent:GetWidth()
    local rosterWidth = Theme:MeasureText(Theme.Font.body, Addon:T("TEXT.SHOW_HIDDEN_GUILDS_4B158B")) + 26
    for _, candidate in ipairs(characters) do
        local name = CharacterLabel(candidate)
        rosterWidth = math.max(rosterWidth, Theme:MeasureText(Theme.Font.body, name) + 32)
    end
    rosterWidth = math.max(124, math.min(204, math.floor(width * 0.32), math.ceil(rosterWidth)))
    local inset, rowGap = Theme.Geometry.mainInset, Theme.Space.xs
    local rosterDetailLeft = rosterWidth + inset + Theme.Space.sm
    local gridWidthWithRoster = width - rosterDetailLeft - inset - Theme.Geometry.scrollbarGutter
    local compact = Layout:GridColumns(gridWidthWithRoster, slotSize, gridGeometry.gap, gridGeometry.inset) < rosterMinimumGridColumns
        and Core.AccountView:GetWindowSizeSettings().width < Theme.Geometry.accountMinimumWidth
    parent.compactRoster = compact
    local left = (searching or compact) and inset or rosterDetailLeft
    local headerTop = (searching or compact) and (inset + Theme.Size.standard + rowGap) or inset
    parent.rosterScroll:SetWidth(rosterWidth)
    parent.rosterScroll:SetShown(not compact and not searching)
    parent.showHidden:SetWidth(rosterWidth)
    parent.showHidden:ClearAllPoints()
    -- Roster ↔ character dropdown is the Core character choice
    -- (adaptive-choice:2); the page keeps its own roster rows.
    local picker = parent.ownerPicker
    if not picker then
        picker = Theme:CreateAdaptiveChoice(parent, { kind = "character", dropdownWidth = 240, menuPageSize = 8,
            onSelect = function(id) SelectOwner(parent, id) end })
        parent.ownerPicker = picker
    end
    picker:ClearAllPoints(); picker:SetPoint("TOPLEFT", inset, -inset)
    local groupGap = Theme.Space.xs
    picker:Layout(math.min(240, math.max(1, width - inset * 2 - rosterWidth - groupGap)), { compact = compact })
    picker:SetShown(compact and not searching)
    if searching then
        parent.showHidden:SetPoint("TOPLEFT", inset, -inset)
    elseif compact then
        parent.showHidden:SetPoint("LEFT", picker, "RIGHT", groupGap, 0)
    else
        parent.showHidden:SetPoint("TOPLEFT", inset, -inset)
    end
    local usable = math.max(1, width - left - inset)
    parent.search:ClearAllPoints(); parent.search:SetPoint("TOPLEFT", left, -headerTop)
    parent.search:SetWidth(usable)
    browse.normal.source = Addon.db.settings.foreverSource
    if not searching then
        PaintRoster(parent, characters, character)
    end
    local source = Browse:ResolveSource(browse.normal.source, sourceTabs, offline and "guild-bank")
    local gap = Theme.Space.xxs
    local tabPitch = 28 + gap
    local firstTab = headerTop + parent.search:GetHeight() + rowGap
    local visibleTabs = {}
    for _, tab in ipairs(sourceTabs) do
        local allowed = not searching and (not offline or tab.id ~= "guild-bank")
        if allowed then visibleTabs[#visibleTabs + 1] = { id = tab.id, label = self:SourceLabel(tab.id) } end
        parent.tabs[tab.id]:SetShown(allowed)
    end
    local columns, tabWidth = Layout:TabColumns(visibleTabs, usable)
    for index, tab in ipairs(visibleTabs) do
        local button = parent.tabs[tab.id]
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", left + ((index - 1) % columns) * tabWidth, -firstTab - math.floor((index - 1) / columns) * tabPitch)
        button:SetWidth(tabWidth)
    end
    parent.sourceStrip:SetActive(not searching and source or nil)
    local tabRows = math.ceil(#visibleTabs / columns)
    local actionTop = firstTab + (tabRows > 0 and (tabRows * tabPitch - gap + rowGap) or 0)
    parent.status:ClearAllPoints()
    parent.status:SetPoint("TOPLEFT", left, -actionTop)
    local actionReserve = searching and 0 or parent.refresh:GetWidth() + groupGap
    parent.status:SetPoint("TOPRIGHT", -(inset + actionReserve), -actionTop)
    parent.refresh:ClearAllPoints()
    parent.refresh:SetPoint("TOPRIGHT", -inset, -actionTop)
    local options = { sources = not searching and { source } or nil }
    options.scope = { mode = "characters", characterIDs = searching and ids or id and { id } or {} }
    local copper = 0
    if not searching and source == "mail" then
        local transitMoney = Addon.Items:GetMailTransitMoney(options.scope)
        for _, characterID in ipairs(options.scope.characterIDs) do copper = copper + (transitMoney[characterID] or 0) end
    end
    local moneyHeight = copper > 0 and 22 or 0
    parent.transitMoney:SetPoint("TOPLEFT", left, -(actionTop + parent.refresh:GetHeight() + Theme.Space.xxs))
    parent.transitMoney:SetText(copper > 0 and Addon:T("MAIL.TRANSIT_MONEY", copper / 10000) or "")
    parent.transitMoney:SetShown(copper > 0)
    if not searching and source == "guild-bank" and parent.explicitGuild
        and self:CanOpenGuild(parent.explicitGuild) then
        options.guildKey, options.includeHiddenGuilds = parent.explicitGuild, true
    end
    if parent.showHidden:GetChecked() then options.includeHiddenGuilds = true end
    local result = Addon.Items:Query(options)
    local records
    if searching then
        local gathering = {}
        local function SearchArea(record)
            if record.guildKey then return record.location.tabID end
            if record.source == "bags" then
                local bags = result.coverage.bags[record.characterID]
                local container = record.location.container
                local kind = Addon:GatheringType(container, bags and bags.locations[tostring(container)])
                if kind then
                    gathering[record.characterID] = kind
                    return "gathering"
                end
            end
            return record.source
        end
        local groups, matches = Browse:GroupRecords(result.records, result.transitRecords, query, SearchItemName, SearchArea)
        for id, kind in pairs(gathering) do groups[id].gathering = kind end
        records, parent.searchResults, parent.resultGeometry = Browse:SearchResults(
            SearchOwners(groups, matches, characters), groups, slotSize, gridGeometry.inset, slotStep)
    else
        parent.searchResults, parent.resultGeometry = nil, nil
        for _, header in ipairs(parent.resultHeaders) do header:Hide() end
        records = result.records
        for _, record in ipairs(result.transitRecords) do records[#records + 1] = record end
    end
    local status
    if offline then status = HasCompletedSource(id, source) and "stale" or (source == "bank" and "bank_pending" or "pending")
    else status = self:Status(source, id or current) end
    local containerSource = not searching and (source == "bags" or source == "bank")
    local containerArea = containerSource and Addon.Items:GetSourceCapacity(source, id)
    local actionWidth = usable - actionReserve
    local labels, gatheringIndex = Addon.BagCapacity:OccupancyLabels(containerArea, source)
    local occupancyHeight = Layout:PlaceOccupancy(parent, labels, left, actionTop, actionWidth, gatheringIndex)
    parent.status:SetShown(occupancyHeight == 0)
    if searching and #records > 0 then
        parent.status:SetText(Addon:T("FOREVER.SEARCH_COUNT", #records))
    elseif searching then
        parent.status:SetText(Addon:T("TEXT.NO_CACHED_ITEMS_MATCH_89E336"))
    else
        parent.status:SetText(Addon:T("FOREVER.SOURCE_STATUS", self:SourceLabel(source), self:StatusLabel(status)))
    end
    local color = status == "error" and Theme.Colors.danger or ((status == "stale" or status == "bank_waiting" or status == "mail_incomplete" or status == "auction_incomplete" or status == "guild_partial" or status == "guild_waiting") and Theme.Colors.warning or Theme.Colors.text)
    parent.status:SetTextColor(unpack(searching and Theme.Colors.text or color))
    parent.refresh:SetShown(not searching)
    local canRefresh = not offline and self:CanRefresh(source)
    parent.refresh:SetEnabled(canRefresh)
    parent.refresh:SetState(canRefresh and "default" or "disabled")
    self.host = parent
    parent.searchOwners = searching and owners or nil
    local guildCoverage = result.coverage["guild-bank"]
    local guildKey, tabs
    if guildCoverage then guildKey, tabs = next(guildCoverage) end
    local actionHeight = searching and parent.status:GetHeight() or math.max(parent.refresh:GetHeight(), occupancyHeight)
    local selectorTop = actionTop + actionHeight + rowGap + moneyHeight
    parent.guildTabAnchor:ClearAllPoints()
    parent.guildTabAnchor:SetPoint("TOPLEFT", left, -selectorTop)
    local selected, selectorHeight
    parent.gridRecords, selected, selectorHeight = SelectContainer(parent, records, source, searching, id, tabs and tabs.locations, usable)
    parent.container:SetPoint("TOPLEFT", left, -selectorTop)
    local area = containerArea
    if not searching and (not containerSource or selected ~= "all") then
        area = Addon.Items:GetSourceCapacity(source, id, selected, guildKey)
    end
    parent.freeGroups = Addon.BagCapacity:Group(area, source)
    parent.capacity:ClearAllPoints()
    parent.capacity:SetPoint("TOPLEFT", left, -(selectorTop + (selectorHeight > 0 and selectorHeight + rowGap or 0)))
    parent.capacity:SetText(Addon.BagCapacity:Format(area))
    parent.capacity:SetShown(not containerSource and area and area.totalSlots ~= nil or false)
    local gridTop = selectorTop + (selectorHeight > 0 and selectorHeight + rowGap or 0)
    if parent.capacity:IsShown() then gridTop = gridTop + parent.capacity:GetHeight() + Theme.Space.xxs end
    parent.gridWidth = usable
    parent.scroll:ClearAllPoints()
    parent.scroll:SetPoint("TOPLEFT", left, -gridTop)
    parent.scroll:SetPoint("BOTTOMRIGHT", -inset, inset)
    self:PaintGrid(parent)
    if not searching and parent.browseScroll then
        parent.scroll:SetVerticalScroll(parent.browseScroll)
        parent.browseScroll = nil
    end
    parent.renderedRecords,parent.renderedStatus = parent.gridRecords,status
end
function Page:Register()
    local function HasCharacterSnapshot(character)
        local current = Core.Characters:GetCurrentID()
        for _, source in ipairs(character.id == current and sources or cachedSources) do
            local states = character.id == current and Addon:GetCharacterCoverage(current, source)
                or Addon:GetCachedCharacterCoverage(character.id, source)
            for _, state in pairs(states) do
                if state.completedScan then return true end
            end
        end
        if character.id == current then
            local identity = Addon:CurrentGuildBankIdentity()
            for _, state in pairs(identity and Addon:GetGuildCoverage(identity.key) or {}) do
                if state.completedScan then return true end
            end
        end
        return false
    end
    local definition = {
        id = PAGE_ID, title = Addon:T("TEXT.ITEM_OVERVIEW_70B215"), defaultEnabled = true, previewEnabled = false,
        GetSurfaceMetrics = function()
            return { minContentWidth = 440, naturalContentWidth = 960, minContentHeight = 300, naturalContentHeight = 520 }
        end,
        scope = {mode="realms", mainOnly=true, allTitle=Addon:T("TEXT.ALL_REALMS_A166AB")},
        HasCharacterSnapshot = HasCharacterSnapshot,
        GetEligibleCharacters = function(characters)
            local ids = {}
            for index, character in ipairs(characters) do ids[index] = character.id end
            local transitMoney = Addon.Items:GetMailTransitMoney({ mode = "characters", characterIDs = ids })
            local result = {}
            for _, character in ipairs(characters) do
                if transitMoney[character.id] or HasCharacterSnapshot(character) then
                    result[#result+1] = character
                end
            end
            return result
        end,
        settings = {
            title = Addon:T("TEXT.ITEM_OVERVIEW_70B215"),
            CreateSettingsPanel = function(parent, context) return Addon.Settings:CreatePanel(parent, context) end,
        },
        Create = function(parent) Page:Create(parent) end, Refresh = function(parent, context) Page:Refresh(parent, context) end,
    }
    local page, err = Core.AccountView:RegisterPage(Addon.NAME, definition)
    if not page then return nil, err end
    local entry, entryError = Core.Entry:RegisterBusinessEntry(Addon.NAME, {
        id = "yva", brokerName = "YiboVault", pageID = PAGE_ID, text = Addon:T("TEXT.ITEM_OVERVIEW_70B215"),
        icon = "Interface\\AddOns\\YiboVault\\Media\\YiboVaultIcon", defaultChannels = { minimap = false, broker = false, builtinBar = false },
    })
    if not entry then return nil, entryError end
    Addon.Items.Events:Register(Page, function() Core.AccountView:NotifyPageChanged(PAGE_ID) end)
    return true
end
function Page:Open() return Core.AccountView:Toggle(PAGE_ID) end

function Page:CanOpenGuild(key)
    return next(Addon:GetGuildCoverage(key)) ~= nil
end

function Page:OpenGuild(key)
    if not self:CanOpenGuild(key) then return end
    Core.AccountView:ShowPage(PAGE_ID)
    local parent = self.host
    if not parent then return end
    parent.browse.normal.owner = Core.Characters:GetCurrentID()
    parent.explicitGuild = key
    parent.tabs["guild-bank"]:GetScript("OnClick")()
end
