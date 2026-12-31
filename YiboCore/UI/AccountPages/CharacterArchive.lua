-- Internal account pages are loaded after AccountView.lua.  They own page-specific
-- presentation while AccountView remains the shared shell and public API.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local AddText = Helpers.AddText
local CreateChromeButton = Helpers.CreateChromeButton
local Settings = Helpers.Settings
local ARCHIVE_CELL_INSET = Theme.Space.xxs
local ITEM_LEVEL_FIELD = "character.item-level"
local LEVEL_FIELD = "character.level"
local FLIGHT_PERMITS_FIELD = "character.flight-permits"
local RESTED_XP_FIELD = "character.rested-xp"
local LOCATION_FIELD = "character.zone"
local ARCHIVE_SECTIONS = {
    ["character.identity"] = 1, ["character.appearance"] = 1, [ITEM_LEVEL_FIELD] = 1, [LEVEL_FIELD] = 1,
    [RESTED_XP_FIELD] = 2, ["character.resting"] = 2,
    [LOCATION_FIELD] = 3, ["character.money"] = 3,
}
local ITEM_LEVEL_ICON = "|TInterface\\Icons\\INV_Chest_Chain_05:14:14|t"
local SUBZONE_COLOR = string.format("|cff%02x%02x%02x",
    math.floor(COLORS.muted[1] * 255), math.floor(COLORS.muted[2] * 255), math.floor(COLORS.muted[3] * 255))
local RESTED_XP_COLOR = { 0.49, 0.72, 0.91 }
local DIFFICULTY_COLORS = {
    { key = "trivial", tier = "Trivial", r = 0.50, g = 0.50, b = 0.50 },
    { key = "standard", tier = "Easy", r = 0.25, g = 0.75, b = 0.25 },
    { key = "difficult", tier = "Fair", r = 1.00, g = 1.00, b = 0.00 },
    { key = "verydifficult", tier = "Difficult", r = 1.00, g = 0.50, b = 0.25 },
    { key = "impossible", tier = "Impossible", r = 1.00, g = 0.10, b = 0.10 },
}

local ITEM_LEVEL_HEADER_TOOLTIP = {
    GetTooltip = function(mean)
        return {
            Core:Text("ARCHIVE.EQUIPPED_ITEM_LEVEL"),
            Core:Text("ARCHIVE.ITEM_LEVEL_AVERAGE", mean),
            Core:Text("ARCHIVE.ITEM_LEVEL_DIFFICULTY"),
        }
    end,
}

local function ItemLevelColor(value, mean)
    if not (value and value > 0 and mean) then return nil end
    local ratio = value / mean
    local band = 3
    if math.abs(value - mean) >= 2 then
        if ratio < 0.70 then
            band = 1
        elseif ratio < 0.90 then
            band = 2
        elseif ratio >= 1.30 then
            band = 5
        elseif ratio >= 1.10 then
            band = 4
        end
    end
    local difficulty = DIFFICULTY_COLORS[band]
    local color = QuestDifficultyColors and QuestDifficultyColors[difficulty.key]
    local tiers = Enum and Enum.RelativeContentDifficulty
    if not color and tiers and tiers[difficulty.tier] and GetDifficultyColor then
        color = GetDifficultyColor(tiers[difficulty.tier])
    end
    color = color or difficulty
    return { color.r, color.g, color.b }
end

local function ArchiveHeaderText(field)
    if field.id == "character.appearance" then return Core:Text("ARCHIVE.APPEARANCE_SHORT") end
    return field.id == ITEM_LEVEL_FIELD and (ITEM_LEVEL_ICON .. " " .. field.title) or field.title
end

local function ArchiveBodyFont(field)
    return Theme.Font.body + (field.id == LEVEL_FIELD and 1 or 0)
end

local function ArchiveSectionGap(field, nextField)
    if nextField and ARCHIVE_SECTIONS[field.id] ~= ARCHIVE_SECTIONS[nextField.id] then return Theme.Space.xxs end
    return 0
end

local function HasCharacterProfile(character, fields)
    for _, field in ipairs(fields) do
        if Core.Fields:GetValue(character, field) ~= nil then return true end
    end
    return false
end

local function ArchiveSettings()
    local settings = Settings()
    settings.characterArchive = type(settings.characterArchive) == "table" and settings.characterArchive or {}
    local stored = settings.characterArchive
    stored.fields = type(stored.fields) == "table" and stored.fields or {}
    stored.previewFields = type(stored.previewFields) == "table" and stored.previewFields or {}
    stored.filters = type(stored.filters) == "table" and stored.filters or {}
    local archive = { fields = stored.fields, previewFields = stored.previewFields,
        filters = AccountView._sessionArchiveFilters, preferences = stored }
    local legacyIDs = { identity = "character.identity", level = "character.level", itemLevel = "character.item-level", zone = "character.zone", primary = "character.profession-primary", secondary = "character.profession-secondary", archaeology = "character.archaeology", fishing = "character.fishing", cooking = "character.cooking", firstAid = "character.first-aid" }
    for oldID, newID in pairs(legacyIDs) do
        if archive.fields[newID] == nil and archive.fields[oldID] ~= nil then archive.fields[newID] = archive.fields[oldID] end
        if archive.previewFields[newID] == nil and archive.previewFields[oldID] ~= nil then archive.previewFields[newID] = archive.previewFields[oldID] end
    end
    for _, mode in ipairs({ "page", "preview" }) do
        archive.filters[mode] = type(archive.filters[mode]) == "table" and archive.filters[mode] or {}
        local filter = archive.filters[mode]
        if filter.profile ~= "profiled" and filter.profile ~= "missing" then filter.profile = "all" end
        if filter.includeHidden == nil then filter.includeHidden = mode == "page" end
        stored.filters[mode] = type(stored.filters[mode]) == "table" and stored.filters[mode] or {}
        -- Level expressions are account preferences. Navigation snapshots and
        -- closing the window may reset session filters, but not these values.
        local valid, normalized = Core.LevelFilter:Validate(stored.filters[mode].levelExpr or "")
        filter.levelExpr = valid and normalized or ""
    end
    return archive
end

local function SetArchiveLevelFilter(mode, expression)
    if mode ~= "page" and mode ~= "preview" then return false end
    local valid, normalized = Core.LevelFilter:Validate(expression)
    if not valid then return false end
    ArchiveSettings()
    Settings().characterArchive.filters[mode].levelExpr = normalized
    AccountView._sessionArchiveFilters[mode].levelExpr = normalized
    return true
end

local function ArchiveFieldVisible(field, preview)
    local values = preview and ArchiveSettings().previewFields or ArchiveSettings().fields
    if values[field.id] == nil then
        return preview and field.defaultPreviewVisible == true or (not preview and field.defaultVisible == true)
    end
    return values[field.id] == true
end

-- Hover is a projection of the main table (UI guideline §12): a hover
-- choice only shows while the same field is on in the main table.
local function ArchivePreviewFieldEffective(field)
    return ArchiveFieldVisible(field, true) and ArchiveFieldVisible(field, false)
end

-- A field that declares IsApplicable is dropped from a view in which no listed
-- character can use it (e.g. rested XP when every row is at the level cap).
local function FieldApplies(field, characters)
    if not field.IsApplicable or not characters then return true end
    for _, character in ipairs(characters) do
        if field.IsApplicable(character) then return true end
    end
    return false
end

local function GetArchiveFields(preview, characters)
    local fields = {}
    for _, field in ipairs(Core.Fields:GetByConsumer("character-archive")) do
        local visible = preview and ArchivePreviewFieldEffective(field) or (not preview and ArchiveFieldVisible(field, false))
        if visible and FieldApplies(field, characters) then fields[#fields + 1] = field end
    end
    if #fields == 0 then fields[1] = Core.Fields:GetByConsumer("character-archive")[1] end
    return AccountView:OrderFields("characters", fields)
end

local function RenderCellTooltip(self)
    local lines, refreshIn = self.GetTooltip(self.value, self.character)
    if type(lines) ~= "table" or #lines == 0 then
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        return
    end
    if GameTooltip:IsOwned(self) and GameTooltip:IsShown() then
        Theme:FillTooltip(GameTooltip, nil, lines)
        GameTooltip:Show()
    else
        Theme:ShowTooltip(self, nil, lines)
    end
    return refreshIn
end

local function RefreshCellTooltip(self, elapsed)
    self.tooltipRefreshIn = self.tooltipRefreshIn - elapsed
    if self.tooltipRefreshIn > 0 then return end
    if GameTooltip:IsOwned(self) and GameTooltip:IsShown() then
        self.tooltipRefreshIn = RenderCellTooltip(self)
        if self.tooltipRefreshIn then return end
    end
    self:SetScript("OnUpdate", nil)
end

local function ShowCellTooltip(self)
    self.tooltipRefreshIn = RenderCellTooltip(self)
    self:SetScript("OnUpdate", self.tooltipRefreshIn and RefreshCellTooltip or nil)
end

local function HideCellTooltip(self)
    self:SetScript("OnUpdate", nil)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function CreateTooltipTarget(parent)
    local tip = CreateFrame("Frame", nil, parent)
    tip:SetFrameLevel(parent:GetFrameLevel() + 1)
    tip:EnableMouse(true)
    tip:SetScript("OnEnter", ShowCellTooltip)
    tip:SetScript("OnLeave", HideCellTooltip)
    tip:SetScript("OnHide", HideCellTooltip)
    return tip
end

local function UpdateCellTooltip(row, fieldIndex, field, character, value, x, width, height)
    row.tipFrames = row.tipFrames or {}
    local tip = row.tipFrames[fieldIndex]
    if not (field.GetTooltip and value ~= nil) then
        if tip then tip:Hide() end
        return
    end
    if not tip then
        tip = CreateTooltipTarget(row)
        row.tipFrames[fieldIndex] = tip
    end
    tip.GetTooltip, tip.character, tip.value = field.GetTooltip, character, value
    tip:ClearAllPoints(); tip:SetPoint("LEFT", row, "LEFT", x, 0); tip:SetSize(width, height)
    tip:Show()
    if GameTooltip:IsOwned(tip) and GameTooltip:IsShown() then ShowCellTooltip(tip) end
end
local PROFILE_VALUES = { "all", "profiled", "missing" }
local PROFILE_KEYS = { all = "CORE.ALL_CHARACTERS", profiled = "CORE.WITH_PROFILES", missing = "CORE.WITHOUT_PROFILES" }

-- Session filters (profile / include hidden) belong to this page's toolbar
-- (settings-workbench:2): they reset when the window closes, so they are not
-- presented as saved settings.  Level filters stay account preferences on
-- 设置 › 排序与过滤.
local function CreateToolbar(parent)
    local toolbar = CreateFrame("Frame", nil, parent)
    toolbar:SetHeight(Theme.Size.standard)
    toolbar.profile = Theme:CreateAdaptiveChoice(toolbar, { dropdownMinWidth = 120, dropdownMaxWidth = 200,
        onSelect = function(value)
            ArchiveSettings().filters.page.profile = value
            parent.resetScroll = true
            AccountView:RefreshPage()
        end })
    toolbar.profile:SetPoint("LEFT", 0, 0)
    toolbar.hidden = Theme:CreateCheckbox(toolbar, "")
    toolbar.hidden:SetScript("OnClick", function(control)
        local filter = ArchiveSettings().filters.page
        filter.includeHidden = not filter.includeHidden
        control:SetChecked(filter.includeHidden)
        parent.resetScroll = true
        AccountView:RefreshPage()
    end)
    toolbar:EnableMouse(false)
    parent.toolbar = toolbar
end

-- Lays the toolbar out in `width`; returns its height (0 in hover previews).
local function LayoutToolbar(parent, preview, inset, width)
    local toolbar = parent.toolbar
    if preview then toolbar:Hide(); return 0 end
    local filter = ArchiveSettings().filters.page
    local options = {}
    for _, value in ipairs(PROFILE_VALUES) do options[#options + 1] = { value = value, label = Core:Text(PROFILE_KEYS[value]) } end
    toolbar.profile:SetOptions(options)
    toolbar.profile:SetValue(filter.profile)
    local hiddenLabel = Core:Text("SETTINGS.ARCHIVE_FILTER_HIDDEN")
    local hiddenWidth = 24 + Theme:MeasureText(Theme.Font.body, hiddenLabel) + 4
    toolbar.hidden.label:SetText(hiddenLabel)
    toolbar.hidden:SetChecked(filter.includeHidden == true)
    toolbar.hidden:SetSize(hiddenWidth, Theme.Size.standard)
    local _, used = toolbar.profile:Layout(math.max(1, width - hiddenWidth - Theme.Space.md))
    toolbar.hidden:ClearAllPoints(); toolbar.hidden:SetPoint("LEFT", toolbar.profile, "RIGHT", Theme.Space.md, 0)
    Theme:BindTooltip(toolbar.hidden, hiddenLabel, { Core:Text("SETTINGS.ARCHIVE_FILTER_SESSION") })
    toolbar:ClearAllPoints(); toolbar:SetPoint("TOPLEFT", parent, "TOPLEFT", inset.left, -inset.top)
    toolbar:SetSize(math.max(1, used + Theme.Space.md + hiddenWidth), Theme.Size.standard)
    toolbar:Show()
    return Theme.Size.standard + Theme.Space.xs
end

local function CreateCharacters(parent)
    parent.emptyMessage = AddText(parent, "GameFontNormalSmall", Theme.Font.body, COLORS.text)
    parent.emptyMessage:SetWordWrap(true)
    parent.emptyMessage:Hide()
    CreateToolbar(parent)
    parent.listHeader = CreateFrame("Frame", nil, parent)
    parent.listHeader:SetPoint("TOPLEFT", 20, -82); parent.listHeader:SetWidth(850); parent.listHeader:SetHeight(Theme.Table.headerHeight)
    parent.listHeader.bg = parent.listHeader:CreateTexture(nil, "BACKGROUND"); parent.listHeader.bg:SetAllPoints()
    parent.listHeader.name = AddText(parent.listHeader, "GameFontNormalSmall", nil, COLORS.muted); parent.listHeader.name:SetPoint("LEFT", 9, 0); parent.listHeader.name:SetWidth(246); parent.listHeader.name:SetText(Core:Text("CORE.CHARACTER"))
    parent.listHeader.level = AddText(parent.listHeader, "GameFontNormalSmall", nil, COLORS.muted); parent.listHeader.level:SetPoint("LEFT", parent.listHeader.name, "RIGHT", 6, 0); parent.listHeader.level:SetWidth(32); parent.listHeader.level:SetText(Core:Text("CORE.LEVEL"))
    parent.listHeader.zone = AddText(parent.listHeader, "GameFontNormalSmall", nil, COLORS.muted); parent.listHeader.zone:SetPoint("LEFT", parent.listHeader.level, "RIGHT", 6, 0); parent.listHeader.zone:SetWidth(78); parent.listHeader.zone:SetText(Core:Text("CORE.LOCATION"))
    parent.listHeader.itemLevel = AddText(parent.listHeader, "GameFontNormalSmall", nil, COLORS.muted); parent.listHeader.itemLevel:SetPoint("LEFT", parent.listHeader.zone, "RIGHT", 6, 0); parent.listHeader.itemLevel:SetWidth(42); parent.listHeader.itemLevel:SetText(Core:Text("CORE.ITEM_LEVEL"))
    parent.listHeader.professions = AddText(parent.listHeader, "GameFontNormalSmall", nil, COLORS.muted); parent.listHeader.professions:SetPoint("LEFT", parent.listHeader.itemLevel, "RIGHT", 6, 0); parent.listHeader.professions:SetText(Core:Text("CORE.PROFESSIONS"))
    parent.pagerAnchor = CreateFrame("Frame", nil, parent)
    parent.pagerAnchor:SetPoint("TOPRIGHT", -Theme.Geometry.mainInset, -Theme.Geometry.mainInset)
    parent.scroll = Theme:CreateScrollFrame(parent)
    parent.scroll:SetPoint("TOPLEFT", 20, -106); parent.scroll:SetPoint("BOTTOMRIGHT", -Theme.Space.xs, 12)
    parent.listContent = CreateFrame("Frame", nil, parent.scroll)
    parent.listContent:SetWidth(850)
    parent.scroll:SetScrollChild(parent.listContent)
    parent.rows = {}
end

local DELETE_POPUP = "YIBOCORE_DELETE_CHARACTER_CACHE"
StaticPopupDialogs[DELETE_POPUP] = Core.Locale:Bind(function() return {
    text = "%s",
    button1 = Core:Text("CORE.DELETE_CACHE"),
    button2 = Core:Text("CORE.CANCEL"),
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnAccept = function(_, data)
        local result, errorMessage = Core.CharacterCleanup:Delete(data)
        if not result then
            Core:Print(Core:Text("CORE.CHARACTER_CACHE_DELETION_FAILED") .. tostring(errorMessage))
            return
        end
        local pending = 0
        for _, ownerResult in pairs(result.owners or {}) do if ownerResult.status ~= "deleted" then pending = pending + 1 end end
        if pending > 0 then
            Core:Print(Core:Text("CORE.CHARACTER_CACHE_REMOVED_FROM_THE_ACCOUNT_VIEW") .. pending .. Core:Text("CORE.ADDON_CACHES_WILL_RETRY_CLEANUP_WHEN_NEXT"))
        else
            Core:Print(Core:Text("CORE.CHARACTER_CACHE_DELETED"))
        end
        AccountView:RefreshPage()
    end,
} end)

local function ShowCharacterDeleteConfirmation(characterID)
    local allowed, errorMessage = Core.CharacterCleanup:CanDelete(characterID)
    if not allowed then Core:Print(errorMessage); return end
    local impact, impactError = Core.CharacterCleanup:GetImpact(characterID)
    if not impact then Core:Print(impactError); return end
    local character = impact.character
    local lines = {
        Core:Text("FORMAT.CACHE_CONFIRM", Core.Characters:DisplayName(character, { realmMode = "full" })),
        "",
        Core:Text("CORE.WILL_DELETE"),
        Core:Text("CORE.CORE_CHARACTER_PROFILE"),
    }
    local ownerOrder = {}
    for addonName in pairs(impact.owners) do ownerOrder[#ownerOrder + 1] = addonName end
    table.sort(ownerOrder)
    for _, addonName in ipairs(ownerOrder) do
        local ownerImpact = impact.owners[addonName]
        lines[#lines + 1] = "• " .. tostring(ownerImpact.label or addonName) .. Core:Text("FORMAT.COLON") .. tostring(ownerImpact.detail or (ownerImpact.hasData and Core:Text("CORE.CACHED") or Core:Text("CORE.NO_CACHE")))
    end
    -- Floating display items pinned to this character go with it.
    if (tonumber(impact.floatingItems) or 0) > 0 then
        lines[#lines + 1] = Core:Text("CORE.FLOATING_ITEMS_REMOVED", impact.floatingItems)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = Core:Text("CORE.ACCOUNT_WIDE_SETTINGS_AND_THE_GAME_CHARACTER")
    lines[#lines + 1] = Core:Text("CORE.DELETION_CANNOT_BE_UNDONE")
    Core.Client:ShowPopup(DELETE_POPUP, table.concat(lines, "\n"), nil, characterID)
end

-- Field icons are a texture path (whole 64x64 file) or { file, coords =
-- { left, right, top, bottom } } in pixels of a 64x64 sheet.
local function IconMarkup(icon)
    if type(icon) == "table" and icon.file then
        local c = icon.coords or { 0, 64, 0, 64 }
        return string.format("|T%s:16:16:0:0:64:64:%d:%d:%d:%d|t", icon.file, c[1], c[2], c[3], c[4])
    end
    return "|T" .. tostring(icon) .. ":16:16:0:0:64:64|t"
end

local function ArchiveFieldText(character, field, snapshot)
    if field.id == LOCATION_FIELD then
        local domain = character.domains and character.domains.location
        local text = Core._private.FormatArchiveLocation(character, domain and domain.data, SUBZONE_COLOR)
        return text or Core:Text("CORE.UNKNOWN_LOCATION"), text
    end
    local text, value = Core.Fields:FormatValue(character, field, snapshot)
    local icon = field.GetIcon and text ~= "—" and field.GetIcon(value, character)
    if icon then text = IconMarkup(icon) .. " " .. text end
    return text, value
end

local STATUS_ICON_SIZE = 16
local STATUS_ICON_STEP = STATUS_ICON_SIZE + Theme.Table.iconTextGap
local FLIGHT_PERMIT_WIDTH = STATUS_ICON_SIZE + STATUS_ICON_STEP * 3

local function UpdateFlightPermits(row, cell, field, permits, x)
    if not permits and not cell.flightPermits then return end
    local targets = cell.flightPermits or {}
    cell.flightPermits = targets
    for index = 1, 4 do
        local permit = permits and permits[index]
        local target = targets[index]
        if permit and permit.status ~= "blocked" then
            if not target then
                target = CreateTooltipTarget(row)
                target:SetSize(STATUS_ICON_SIZE, STATUS_ICON_SIZE)
                target.texture = row:CreateTexture(nil, "ARTWORK")
                target.texture:SetSize(STATUS_ICON_SIZE, STATUS_ICON_SIZE)
                target.unknown = AddText(row, "GameFontNormalSmall", Theme.Font.body, COLORS.muted)
                target.unknown:SetText("?")
                targets[index] = target
            end
            local offset = x + (cell:GetWidth() - FLIGHT_PERMIT_WIDTH) / 2 + (index - 1) * STATUS_ICON_STEP
            target:ClearAllPoints()
            target:SetPoint("LEFT", row, "LEFT", offset, 0)
            target.texture:ClearAllPoints()
            target.texture:SetPoint("LEFT", row, "LEFT", offset, 0)
            target.unknown:ClearAllPoints()
            target.unknown:SetPoint("CENTER", row, "LEFT", offset + STATUS_ICON_SIZE / 2, 0)
            local showIcon = permit.status ~= "unknown" and permit.texture ~= nil
            target.texture:SetTexture(showIcon and permit.texture or nil)
            target.texture:SetDesaturated(permit.status == "available")
            target.texture:SetShown(showIcon)
            target.unknown:SetShown(not showIcon)
            target.GetTooltip, target.value = field.GetTooltip, permit
            target:Show()
            if GameTooltip:IsOwned(target) and GameTooltip:IsShown() then ShowCellTooltip(target) end
        elseif target then
            target.texture:Hide()
            target.unknown:Hide()
            target:Hide()
        end
    end
end

local function ArchiveColumnAlignment(field)
    if field.id == "character.identity" or field.id == LOCATION_FIELD then return "LEFT" end
    return "CENTER"
end

local function ArchiveCellColor(field, value, character, itemLevelMean, maxLevel)
    if field.id == ITEM_LEVEL_FIELD then return ItemLevelColor(value, itemLevelMean) end
    if field.id == LEVEL_FIELD and value then
        return value == maxLevel and COLORS.goalAdded or COLORS.text
    end
    if field.id == RESTED_XP_FIELD and value then
        local percent = value.estimate and value.estimate.percent or value.percent
        return percent > 0 and RESTED_XP_COLOR or COLORS.muted
    end
    if field.id == LOCATION_FIELD and value then return COLORS.text end
    if field.GetColor then return field.GetColor(value, character) end
end

local function UpdateTrailingIcons(row, cell, field, value, layout)
    if not layout and not cell.trailingIcons then return end
    local icons = layout and { field.GetTrailingIcons(value) } or {}
    local textures = cell.trailingIcons or {}
    cell.trailingIcons = textures
    for index = 1, 5 do
        local icon = icons[index]
        local texture = textures[index]
        if icon then
            if not texture then
                texture = row:CreateTexture(nil, "ARTWORK")
                texture:SetSize(STATUS_ICON_SIZE, STATUS_ICON_SIZE)
                textures[index] = texture
            end
            local leading = layout.textWidth + Theme.Table.iconTextGap
            if layout.textWidth == 0 or field.id == "character.resting" then
                leading = (cell:GetWidth() - layout.iconWidth) / 2
            end
            local scale = math.min(1, cell:GetWidth() / layout.iconWidth)
            texture:SetSize(STATUS_ICON_SIZE * scale, STATUS_ICON_SIZE * scale)
            texture:ClearAllPoints()
            texture:SetPoint("LEFT", cell, "LEFT", math.max(0, leading) + (index - 1) * STATUS_ICON_STEP * scale, 0)
            if type(icon) == "table" then
                local coords = icon.coords
                texture:SetTexture(icon.file)
                if coords then
                    texture:SetTexCoord(coords[1] / 64, coords[2] / 64, coords[3] / 64, coords[4] / 64)
                else
                    texture:SetTexCoord(0, 1, 0, 1)
                end
            else
                texture:SetTexture(icon)
                texture:SetTexCoord(0, 1, 0, 1)
            end
            texture:Show()
        elseif texture then
            texture:Hide()
        end
    end
end

local function ArchiveCharacters(context)
    local preview = context and context.preview == true
    local archive = ArchiveSettings()
    local filter = archive.filters[preview and "preview" or "page"]
    local levelFilter = Core.LevelFilter:Compile(filter.levelExpr)
    local characters, hidden = {}, Settings().hiddenCharacters
    -- Provider field discovery can invoke business services. Resolve once for
    -- this pass, and skip profile inspection when the filter admits both states.
    local profileFields = filter.profile ~= "all" and Core.Fields:GetByConsumer("character-archive")
    local roster = (context and context.characters) or Core.Characters:GetAllCached()
    local anyLevelMatches = false
    for _, character in ipairs(roster) do
        if levelFilter:Matches(character.level) then
            anyLevelMatches = true
            if filter.includeHidden or not hidden[character.id] then
                local profiled = profileFields and HasCharacterProfile(character, profileFields)
                local profileMatches = not profileFields or (filter.profile == "profiled" and profiled) or (filter.profile == "missing" and not profiled)
                if profileMatches then characters[#characters + 1] = character end
            end
        end
    end
    if #roster == 0 then return characters, Core:Text("CORE.ARCHIVE_EMPTY_NO_DATA") end
    if not anyLevelMatches and filter.levelExpr ~= "" then
        local label = Core:Text(preview and "CORE.HOVER_LEVEL_FILTER" or "CORE.TABLE_LEVEL_FILTER")
        return characters, Core:Text("CORE.ARCHIVE_EMPTY_LEVEL", label, filter.levelExpr, Core:Text("SETTINGS.NAV_ORDERING"))
    end
    if #characters == 0 then
        -- Profile / hidden filters live on this page's toolbar; hover has no
        -- toolbar, so its message names the hover level filter location.
        if preview then return characters, Core:Text("CORE.ARCHIVE_EMPTY_FILTERED", Core:Text("SETTINGS.NAV_ORDERING")) end
        return characters, Core:Text("CORE.ARCHIVE_EMPTY_TOOLBAR")
    end
    -- context.characters is already in the archive page's resolved order
    -- (Core.CharacterOrder, which for Core pages is the system order). The
    -- filters above keep that order, so the archive never sorts twice.
    if context and context.characters then return characters end
    return (Core.CharacterOrder:Apply(characters, "characters"))
end

local function MeasureMoneyColumn(field, characters, snapshot)
    local archive = Core.ArchiveFields
    local lowest
    for _, character in ipairs(characters) do
        local value = archive:GetCell(character, field, snapshot)
        if value and value > 0 then lowest = math.min(lowest or value, value) end
    end
    local display = {
        goldOnly = lowest and lowest >= 10000,
        zeroSlot = lowest and (lowest < 100 and 3 or lowest < 10000 and 2 or 1) or 1,
    }
    local values = {}
    for index, character in ipairs(characters) do
        values[index] = archive:FormatValue(character, field, snapshot, display)
    end
    return Theme:GetCompactColumnWidth(field.title, values), display
end

local function GetArchiveColumnWidths(fields, characters, snapshot)
    local widths, trailingLayouts, moneyLayouts = {}, {}, {}
    local itemLevelSum, itemLevelCount = 0, 0
    snapshot = snapshot or (Core.ArchiveFields and Core.ArchiveFields:Read(characters, fields))
    for fieldIndex, field in ipairs(fields) do
        if field.formatKind == "money" then
            widths[field], moneyLayouts[field] = MeasureMoneyColumn(field, characters, snapshot)
        elseif field.id == FLIGHT_PERMITS_FIELD then
            local padding = Theme.Geometry.compactColumnInset * 2 + Theme.Geometry.compactColumnTolerance
            widths[field] = math.max(Theme:GetCompactColumnWidth(ArchiveHeaderText(field), {}), FLIGHT_PERMIT_WIDTH + padding)
        else
            local values, iconWidth = {}, 0
            for index, character in ipairs(characters) do
                local text, value = ArchiveFieldText(character, field, snapshot)
                values[index] = text
                if field.id == ITEM_LEVEL_FIELD and value and value > 0 then
                    itemLevelSum, itemLevelCount = itemLevelSum + value, itemLevelCount + 1
                end
                if field.GetTrailingIcons then
                    for index, icon in pairs({ field.GetTrailingIcons(value) }) do
                        if icon then iconWidth = math.max(iconWidth, STATUS_ICON_SIZE + (index - 1) * STATUS_ICON_STEP) end
                    end
                end
            end
            -- Empty-state markers replace icons rather than preceding them.
            if field.id == "character.resting" and iconWidth > 0 then values = {} end
            widths[field] = Theme:GetCompactColumnWidth(ArchiveHeaderText(field), values, iconWidth, ArchiveBodyFont(field))
            if iconWidth > 0 then
                local textWidth = 0
                for _, text in ipairs(values) do
                    textWidth = math.max(textWidth, Theme:MeasureText(Theme.Font.body, text))
                end
                trailingLayouts[field] = { textWidth = textWidth, iconWidth = iconWidth }
            end
        end
        widths[field] = widths[field] + ARCHIVE_CELL_INSET * 2 + ArchiveSectionGap(field, fields[fieldIndex + 1])
    end
    local itemLevelMean = itemLevelCount > 0 and itemLevelSum / itemLevelCount or nil
    return widths, trailingLayouts, moneyLayouts, itemLevelMean
end

local function GetArchiveTableWidth(fields, widths)
    local width = 16
    for _, field in ipairs(fields) do width = width + widths[field] end
    return width
end

local function GetPagedArchiveColumns(parent, context, fields, characters, widths, inset)
    local budget = AccountView:GetScrollSurfaceWidth(context, parent, #characters * Theme.Table.rowHeight,
        inset.top + Theme.Table.headerHeight + inset.bottom + Theme.Size.standard + Theme.Space.xs)
    budget = math.max(1, budget - inset.left - inset.right - 16)
    local identity = fields[1] and fields[1].id == "character.identity" and table.remove(fields, 1)
    local fixed = identity and math.min(widths[identity], math.max(1, math.floor(budget * 0.45))) or 0
    for _, field in ipairs(fields) do
        widths[field] = math.min(widths[field], math.max(1, budget - fixed))
    end
    local shown, info = AccountView:GetColumnPageByWidth("characters", "fields", fields, budget, fixed,
        function(field) return widths[field] end)
    if identity then
        widths[identity] = fixed
        table.insert(shown, 1, identity)
    end
    return shown, info
end

local function RefreshCharacters(parent, context)
    local currentID = Core.Characters:GetCurrentID()
    local preview = context and context.preview == true
    local inset = Theme:GetMatrixInsets(preview)
    local characters, emptyMessage = ArchiveCharacters(context)
    local toolbarWidth = math.max(1, (context and context.surfaceAvailableWidth or parent:GetWidth() or 800) - inset.left - inset.right)
    local toolbarHeight = LayoutToolbar(parent, preview, inset, toolbarWidth)
    -- Offset everything below the toolbar by its height.
    inset = { left = inset.left, right = inset.right, bottom = inset.bottom, top = inset.top + toolbarHeight }
    if emptyMessage then
        parent.emptyMessage:ClearAllPoints()
        parent.emptyMessage:SetPoint("TOPLEFT", parent, "TOPLEFT", inset.left, -inset.top)
        parent.emptyMessage:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset.right, -inset.top)
        parent.emptyMessage:SetText(emptyMessage)
        parent.emptyMessage:Show()
        parent.listHeader:Hide()
        parent.scroll:SetContentHeight(0)
        parent.scroll:SetVerticalScroll(0)
        parent.scroll:Hide()
        for _, row in ipairs(parent.rows) do row:Hide() end
        parent.resetScroll = nil
        return
    end
    parent.emptyMessage:Hide()
    if not preview and Core.Target and Core.Target:GetID() == "Forever" then
        parent.listHeader.bg:SetColorTexture(unpack(COLORS.toolbar))
    else
        parent.listHeader.bg:SetColorTexture(COLORS.chrome[1], COLORS.chrome[2], COLORS.chrome[3], 0.95)
    end
    parent.listHeader:Show()
    parent.scroll:Show()
    parent.listHeader:ClearAllPoints(); parent.listHeader:SetPoint("TOPLEFT", parent, "TOPLEFT", inset.left, -inset.top)
    parent.scroll:ClearAllPoints(); parent.scroll:SetPoint("TOPLEFT", parent.listHeader, "BOTTOMLEFT", 0, 0); parent.scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset.right, inset.bottom)
    local previousScroll = parent.resetScroll and 0 or parent.scroll:GetVerticalScroll()
    local fields = GetArchiveFields(preview, characters)
    local providerSnapshot = Core.ArchiveFields and Core.ArchiveFields:Read(characters, fields)
    local widths, trailingLayouts, moneyLayouts, itemLevelMean = GetArchiveColumnWidths(fields, characters, providerSnapshot)
    local pageInfo
    if not preview then
        fields, pageInfo = GetPagedArchiveColumns(parent, context, fields, characters, widths, inset)
        if pageInfo.pages > 1 and not context.columnPagerInFooter then
            parent.listHeader:ClearAllPoints()
            parent.listHeader:SetPoint("TOPLEFT", parent, "TOPLEFT", inset.left, -inset.top - Theme.Size.standard - Theme.Space.xs)
        end
    end
    AccountView:UpdateColumnPager(parent, "characters", "fields", pageInfo, parent.pagerAnchor, Core:Text("CORE.TABLE"))
    local tableWidth = GetArchiveTableWidth(fields, widths)
    parent.listContent:SetWidth(tableWidth)
    parent.listHeader:SetWidth(tableWidth)
    parent.listHeader.name:Hide(); parent.listHeader.level:Hide(); parent.listHeader.zone:Hide(); parent.listHeader.itemLevel:Hide(); parent.listHeader.professions:Hide()
    parent.listHeader.dynamicCells = parent.listHeader.dynamicCells or {}
    local x, columnWidths, contentWidths = 8, {}, {}
    for fieldIndex, field in ipairs(fields) do
        local cell = parent.listHeader.dynamicCells[fieldIndex]
        if not cell then cell = AddText(parent.listHeader, "GameFontNormalSmall", nil, COLORS.muted); cell:SetWordWrap(false); parent.listHeader.dynamicCells[fieldIndex] = cell end
        local width = widths[field]
        columnWidths[fieldIndex] = width
        local cellWidth = math.max(1, width - ARCHIVE_CELL_INSET * 2 - ArchiveSectionGap(field, fields[fieldIndex + 1]))
        contentWidths[fieldIndex] = cellWidth
        cell:ClearAllPoints(); cell:SetPoint("LEFT", x + ARCHIVE_CELL_INSET, 0)
        cell:SetWidth(cellWidth)
        cell:SetJustifyH(ArchiveColumnAlignment(field))
        cell:SetText(ArchiveHeaderText(field))
        local average = field.id == ITEM_LEVEL_FIELD and itemLevelMean or nil
        UpdateCellTooltip(parent.listHeader, fieldIndex, ITEM_LEVEL_HEADER_TOOLTIP, nil, average, x, width, Theme.Table.headerHeight)
        cell:Show(); x = x + width
    end
    for fieldIndex = #fields + 1, #parent.listHeader.dynamicCells do parent.listHeader.dynamicCells[fieldIndex]:Hide() end
    for fieldIndex, tip in pairs(parent.listHeader.tipFrames or {}) do
        if fieldIndex > #fields then tip:Hide() end
    end
    local maxLevel = Core.Rested:GetMaxLevelHint()
    for index, character in ipairs(characters) do
        local row = parent.rows[index]
        if not row then
            row = CreateFrame("Button", nil, parent.listContent, "BackdropTemplate"); row:SetHeight(Theme.Table.rowHeight); row:SetPoint("TOPLEFT", 0, -((index - 1) * Theme.Table.rowHeight)); row:SetWidth(tableWidth)
            row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" }); row.name = AddText(row, "GameFontNormalSmall", Theme.Font.body, COLORS.text); row.name:SetPoint("LEFT", 9, 0); row.name:SetWidth(246)
            row.level = AddText(row, "GameFontNormalSmall", Theme.Font.body, COLORS.text); row.level:SetPoint("LEFT", row.name, "RIGHT", 6, 0); row.level:SetWidth(32)
            row.zone = AddText(row, "GameFontNormalSmall", nil, COLORS.muted); row.zone:SetPoint("LEFT", row.level, "RIGHT", 6, 0); row.zone:SetWidth(78)
            row.itemLevel = AddText(row, "GameFontNormalSmall", nil, COLORS.muted); row.itemLevel:SetPoint("LEFT", row.zone, "RIGHT", 6, 0); row.itemLevel:SetWidth(42)
            row.professions = AddText(row, "GameFontNormalSmall", nil, COLORS.muted); row.professions:SetPoint("LEFT", row.itemLevel, "RIGHT", 6, 0); row.professions:SetPoint("RIGHT", -86, 0)
            row.name:SetWordWrap(false); row.zone:SetWordWrap(false); row.professions:SetWordWrap(false)
            row.delete = CreateChromeButton(row, 28, 20, Core:Text("CORE.DEL"))
            row.delete:SetPoint("RIGHT", -8, 0)
            row.delete.label:SetTextColor(COLORS.danger[1], COLORS.danger[2], COLORS.danger[3])
            row.delete:SetScript("OnClick", function(self) ShowCharacterDeleteConfirmation(self.characterID) end)
            row.delete:HookScript("OnEnter", function(self)
                if self.state == "disabled" or not self.characterID then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(Core:Text("CORE.DELETE_CHARACTER_CACHE"), COLORS.danger[1], COLORS.danger[2], COLORS.danger[3])
                GameTooltip:AddLine(Core:Text("CORE.DELETE_THIS_CHARACTER_S_CORE_AND_BUSINESS"), COLORS.muted[1], COLORS.muted[2], COLORS.muted[3], true)
                GameTooltip:Show()
            end)
            row.delete:HookScript("OnLeave", function() GameTooltip:Hide() end)
            parent.rows[index] = row
        end
        -- Hover uses the same compact matrix rhythm as every other preview;
        -- no local row-step may create invisible whitespace between records.
        local rowHeight = preview and Theme.Table.previewRowHeight or Theme.Table.rowHeight
        row:SetHeight(rowHeight); row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -((index - 1) * rowHeight)); row:SetWidth(tableWidth)
        row.name:Hide(); row.level:Hide(); row.zone:Hide(); row.itemLevel:Hide(); row.professions:Hide(); row.delete:Hide()
        row.dynamicCells = row.dynamicCells or {}
        x = 8
        for fieldIndex, field in ipairs(fields) do
            local cell = row.dynamicCells[fieldIndex]
            if not cell or cell.icon then
                if cell and cell.icon then cell:Hide() end
                cell = AddText(row, "GameFontNormalSmall", Theme.Font.body, COLORS.muted)
                cell:SetWordWrap(false); row.dynamicCells[fieldIndex] = cell
            end
            local width = columnWidths[fieldIndex]
            cell:ClearAllPoints(); cell:SetPoint("LEFT", x + ARCHIVE_CELL_INSET, 0)
            cell:SetWidth(contentWidths[fieldIndex])
            local fontSize = ArchiveBodyFont(field)
            if cell.archiveFontSize ~= fontSize then
                Theme:ApplyTextStyle(cell, fontSize)
                cell.archiveFontSize = fontSize
            end
            local moneyDisplay = moneyLayouts[field]
            local text, value
            if moneyDisplay then
                text, value = Core.ArchiveFields:FormatValue(character, field, providerSnapshot, moneyDisplay)
            else
                text, value = ArchiveFieldText(character, field, providerSnapshot)
            end
            cell:SetText(text)
            UpdateFlightPermits(row, cell, field, field.id == FLIGHT_PERMITS_FIELD and value or nil, x + ARCHIVE_CELL_INSET)
            UpdateTrailingIcons(row, cell, field, value, trailingLayouts[field])
            cell:SetJustifyH(moneyLayouts[field] and "RIGHT" or ArchiveColumnAlignment(field))
            local color = ArchiveCellColor(field, value, character, itemLevelMean, maxLevel)
            cell:SetTextColor(unpack(color or COLORS.muted))
            local showTooltip = not preview or field.id == "character.riding"
                or (field.id == "character.resting" and value and (value.buffs or value.data.tentDebuffIcon))
                or field.id == "character.time-played"
            UpdateCellTooltip(row, fieldIndex, field, character, showTooltip and field.id ~= FLIGHT_PERMITS_FIELD and value or nil, x, width, rowHeight)
            cell:Show(); x = x + width
        end
        for fieldIndex = #fields + 1, #row.dynamicCells do
            local cell = row.dynamicCells[fieldIndex]
            UpdateFlightPermits(row, cell)
            UpdateTrailingIcons(row, cell)
            cell:Hide()
        end
        for fieldIndex, tip in pairs(row.tipFrames or {}) do
            if fieldIndex > #fields then tip:Hide() end
        end
        local isCurrent = currentID == character.id
        local rowTone = Theme:GetDataRowColor(index)
        row:SetBackdropColor(rowTone[1], rowTone[2], rowTone[3], rowTone[4] or 0.88)
        Theme:ApplyDataColumnTints(row, columnWidths, rowHeight, 8)
        -- Stacked rows share one boundary: each row draws its sides and bottom,
        -- and only the first row draws the table's top edge.
        Theme:CreatePixelBorder(row, { color = COLORS.matrixLine, sides = { top = index == 1, right = true, bottom = true, left = true } })
        Theme:UpdateCurrentCharacterRowOutline(row, isCurrent)
        row:Show()
    end
    for index = #characters + 1, #parent.rows do parent.rows[index]:Hide() end
    local contentHeight = #characters * (preview and Theme.Table.previewRowHeight or Theme.Table.rowHeight)
    local viewportHeight = parent.scroll:GetHeight() or 500
    parent.listContent:SetHeight(math.max(contentHeight, viewportHeight))
    parent.scroll:SetContentHeight(contentHeight)
    parent.scroll:SetVerticalScroll(math.min(previousScroll, math.max(0, contentHeight - viewportHeight)))
    parent.resetScroll = nil
    parent.scroll:RefreshScrollbar()
end

local function GetCharacterSurfaceMetrics(context)
    local characters = ArchiveCharacters(context)
    local count = #characters
    local fields = GetArchiveFields(false, characters)
    local widths = GetArchiveColumnWidths(fields, characters)
    local tableWidth = GetArchiveTableWidth(fields, widths)
    local inset = Theme:GetMatrixInsets(context and context.preview)
    local contentWidth = math.max(582, tableWidth + inset.left + inset.right)
    local toolbar = (context and context.preview) and 0 or (Theme.Size.standard + Theme.Space.xs)
    return { minContentWidth = contentWidth, naturalContentWidth = contentWidth, minContentHeight = 150, naturalContentHeight = toolbar + inset.top + Theme.Table.headerHeight + math.min(count, 20) * Theme.Table.rowHeight + inset.bottom, verticalOverflow = "content" }
end

local function GetCharacterHoverMetrics(context)
    local characters = ArchiveCharacters(context)
    local count = #characters
    local fields = GetArchiveFields(true, characters)
    local widths = GetArchiveColumnWidths(fields, characters)
    local tableWidth = GetArchiveTableWidth(fields, widths)
    local inset = Theme:GetMatrixInsets(true)
    local fixedHeight = inset.top + Theme.Table.headerHeight + inset.bottom
    local rowsHeight = math.max(1, math.min(count, 20)) * Theme.Table.previewRowHeight
    return {
        minWidth = 420,
        preferredWidth = tableWidth + inset.left + inset.right + Theme.Geometry.shellBorder * 2,
        minHeight = 150,
        preferredHeight = Theme.Geometry.titleBar + Theme.Geometry.shellBorder * 2 + fixedHeight + rowsHeight,
        scrollContentHeight = rowsHeight,
        scrollFixedHeight = fixedHeight,
        verticalOverflow = "content",
    }
end

AccountView._pages.characters = Core.Locale:Bind(function() return {
    id = "characters", columnPager = true, title = Core:Text("CORE.CHARACTER_ARCHIVE"), order = -10, internal = true, previewEnabled = true,
    Create = CreateCharacters, Refresh = RefreshCharacters,
    GetSurfaceMetrics = GetCharacterSurfaceMetrics,
    GetHoverMetrics = GetCharacterHoverMetrics,
} end)

-- Refresh an open archive after its live facts change.
Core.Events:Register("DATA_DOMAIN_UPDATED", AccountView._pages, function(_, payload)
    if payload and (payload.domainID == "rested" or payload.domainID == "archive-buffs" or payload.domainID == "time-played"
        or payload.domainID == "location" or payload.domainID == "riding"
        or payload.domainID == "pvp-rank" or payload.domainID == "pvp-rating"
        or payload.domainID == "equipment" or payload.domainID == "specialization" or payload.domainID == "professions"
        or payload.domainID == "identity" or payload.domainID == "mythic-plus" or payload.domainID == "challenge-mode") then
        AccountView:NotifyPageChanged("characters")
    end
end)
Core.Events:Register("PLAYER_LEVEL_UP", AccountView._pages, function()
    AccountView:NotifyPageChanged("characters")
end)
if Core.Target:Has("riding-flight-permits") then
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE" }) do
        Core.Events:Register(event, AccountView._pages, function()
            local field = Core.Fields._definitions[FLIGHT_PERMITS_FIELD]
            if ArchiveFieldVisible(field, false) then AccountView:NotifyPageChanged("characters") end
        end)
    end
end

Helpers.ArchiveSettings = ArchiveSettings
Helpers.SetArchiveLevelFilter = SetArchiveLevelFilter
Helpers.ArchiveFieldVisible = ArchiveFieldVisible
Helpers.GetArchiveFields = GetArchiveFields
-- 角色与排序 (SettingsWorkbench) shares the one confirmed delete flow.
Helpers.ShowCharacterDeleteConfirmation = ShowCharacterDeleteConfirmation
