local Addon, Core = _G.YiboCurrency, _G.YiboCore
local Theme = Core.UITheme
local CATALOG_PAGE_SIZE = 24
local pickerOptions = Addon.CatalogPickerOptions or { dropMode = "add" }

local function FindCatalogItem(itemID)
    for _, entry in ipairs(Addon:GetCatalog()) do
        if tonumber(entry.itemID) == itemID then return entry end
    end
end

local RemoveOperation = {
    label = Addon:T("UI.CATALOG_REMOVE"),
    Validate = function(info)
        if Addon:GetCustomItem(info.itemID) then return true end
        return false, FindCatalogItem(info.itemID) and Addon:T("CURRENCY.BUILT_IN_CATALOG_ENTRIES_CANNOT_BE_REMOVED_9762CB") or Addon:T("CURRENCY.THIS_ITEM_IS_NOT_IN_THE_CUSTOM_CATALOG_DA96D2")
    end,
    Confirm = function(info)
        local entry = Addon:GetCustomItem(info.itemID)
        return Addon:T("CURRENCY.REMOVE_S_ITEMID_S_FROM_THE_CUSTOM_CURRENCY_CATALOG_ITS__CCE950", entry.title, tostring(info.itemID))
    end,
    Execute = function(info)
        local entry, err = Addon:RemoveCustomItem(info.itemID)
        if not entry then return false, err end
        Addon:NotifyChanged()
        return true, Addon:T("UI.CUSTOM_REMOVED", entry.title)
    end,
}

function Addon:ConfirmRemoveCustomItem(itemID, refreshPage, owner)
    if not (self.initialized or (self.CoreIntegration and self.CoreIntegration.initialized)) then
        self:Print(self.UpgradeMessage and self:UpgradeMessage() or self:T("FOREVER.CORE_REQUIRED")); return
    end
    local info = { itemID = tonumber(itemID) }
    local ok, message = RemoveOperation.Validate(info)
    if not ok then self:Print(message); return end
    local request
    request = Core.ItemConfirmation:Show({ text = RemoveOperation.Confirm(info),
        IsCurrent = function() return (not owner or owner:IsVisible()) and Addon:GetCustomItem(info.itemID) ~= nil end,
        OnAccept = function()
            local valid, reason = RemoveOperation.Validate(info)
            if not valid then Addon:Print(reason); return end
            local saved, result = RemoveOperation.Execute(info)
            Addon:Print(result)
            if saved and refreshPage then refreshPage() end
        end })
    if owner then
        if owner.currencyItemConfirmation then owner.currencyItemConfirmation:Cancel() end
        owner.currencyItemConfirmation = request
        if not owner.currencyItemConfirmationHooked then
            owner.currencyItemConfirmationHooked = true
            owner:HookScript("OnHide", function(control)
                if control.currencyItemConfirmation then control.currencyItemConfirmation:Cancel(); control.currencyItemConfirmation = nil end
            end)
        end
    end
    return request
end
local function Label(parent, key, text, y, color)
    parent.ycuLabels = parent.ycuLabels or {}
    local control = parent.ycuLabels[key] or Theme:CreateText(parent, Theme.Font.body, color or Theme.Colors.accent, "LEFT")
    parent.ycuLabels[key] = control; control:ClearAllPoints(); control:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y); control:SetText(text); control:Show()
    return control
end
local function RefreshSettings(context)
    local refresh = context.refreshPanel or context.refreshPage
    if refresh then refresh() end
end

local function ItemPicker(panel, context)
    local picker = panel.itemPicker
    if not picker then
        picker = Core:CreateItemPicker(panel, {
            placeholder = pickerOptions.placeholderKey and Addon:T(pickerOptions.placeholderKey),
            candidateDropdown = pickerOptions.candidateDropdown,
            resolve = pickerOptions.resolve or { allowID = true, allowLink = true, allowName = true, match = "exact", includeBags = true,
                candidates = function() return Addon:GetCatalog() end },
            enterAction = "add", dropMode = pickerOptions.dropMode,
            Exists = function(info) return FindCatalogItem(info.itemID) ~= nil end,
            add = {
                label = Addon:T("UI.CATALOG_ADD"),
                Validate = function(info)
                    if FindCatalogItem(info.itemID) then return false, Addon:T("CURRENCY.THIS_ITEM_IS_ALREADY_IN_THE_CURRENCY_CATALOG_52D88F") end
                    return true
                end,
                Confirm = function(info) return Addon:T("CURRENCY.ADD_S_ITEMID_S_TO_THE_CUSTOM_CURRENCY_CATALOG_A3D0C3", info.name, info.itemID) end,
                Execute = function(info)
                    local entry, err = Addon:AddCatalogItem(info)
                    if not entry then return false, err end
                    panel.pendingCatalogID = entry.id
                    Addon:NotifyChanged()
                    return true, Addon:T("UI.CUSTOM_ADDED", entry.title)
                end,
            },
            remove = RemoveOperation,
        })
        panel.itemPicker = picker
    end
    picker.config.OnSuccess = function()
        context.notifyPageChanged(); RefreshSettings(context)
        -- Success feedback can change the page capacity before this final layout.
        panel.pendingCatalogID = nil
    end
    picker.config.OnLayoutChanged = function() RefreshSettings(context) end
    return picker
end

local function CatalogList(panel, picker, context, y, reservedHeight)
    local entries = Addon:GetCatalog()
    local size, width = CATALOG_PAGE_SIZE, picker.layoutContentWidth
    local mainLabel, hoverLabel = Addon:T("UI.DISPLAY_MAIN"), Addon:T("UI.DISPLAY_HOVER")
    local mainWidth = math.max(24, Theme:MeasureText(Theme.Font.assist, mainLabel)) + Theme.Space.md
    local hoverWidth = math.max(24, Theme:MeasureText(Theme.Font.assist, hoverLabel)) + Theme.Space.md
    local nameWidth = width - mainWidth - hoverWidth
    panel.catalogHeaders = panel.catalogHeaders or {}
    for index, spec in ipairs({
        { Addon:T("UI.CATALOG_NAME"), 0, nameWidth, "LEFT" },
        { mainLabel, nameWidth, mainWidth, "CENTER" },
        { hoverLabel, nameWidth + mainWidth, hoverWidth, "CENTER" },
    }) do
        local label = panel.catalogHeaders[index] or Theme:CreateText(panel, Theme.Font.assist, Theme.Colors.muted, spec[4])
        panel.catalogHeaders[index] = label
        label:ClearAllPoints(); label:SetPoint("TOPLEFT", panel, "TOPLEFT", spec[2], -y)
        label:SetWidth(spec[3]); label:SetText(spec[1]); label:Show()
    end
    y = y + Theme.Size.compact
    if context.availableHeight then
        local pagerHeight = Theme.Size.standard + Theme.Space.sm * 2 + Theme.Space.md
        local linesAvailable = math.floor((context.availableHeight - y - pagerHeight - reservedHeight) / Theme.Size.standard)
        size = math.min(size, math.max(1, linesAvailable))
    end
    if panel.pendingCatalogID then
        for index, entry in ipairs(entries) do
            if entry.id == panel.pendingCatalogID then panel.catalogPage = math.floor((index - 1) / size) + 1; break end
        end
    end
    panel.catalogPageSize = size
    local pages = math.max(1, math.ceil(#entries / size))
    panel.catalogPage = math.max(1, math.min(panel.catalogPage or 1, pages))
    local first = (panel.catalogPage - 1) * size + 1
    local count = math.min(size, math.max(0, #entries - first + 1))
    panel.rows = panel.rows or {}
    for used = 1, count do
        local entry = entries[first + used - 1]
        local row = panel.rows[used] or CreateFrame("Button", nil, panel, "BackdropTemplate")
        panel.rows[used] = row; row.entry, row.itemID = entry, entry.itemID
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y - (used - 1) * Theme.Size.standard); row:SetSize(width, Theme.Size.standard)
        row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" }); row:SetBackdropColor(unpack(Theme:GetDataRowColor(used)))
        row.label = row.label or Theme:CreateText(row, Theme.Font.body, Theme.Colors.text, "LEFT")
        row.label:ClearAllPoints(); row.label:SetPoint("LEFT", row, "LEFT", Theme.Space.xs, 0); row.label:SetWidth(math.max(1, nameWidth - Theme.Space.sm)); row.label:SetWordWrap(false)
        row.label:SetText("|T" .. tostring(Addon:GetIcon(entry)) .. ":16:16:0:0|t " .. entry.title); row.label:Show()
        for _, surface in ipairs({ "main", "hover" }) do
            local control = row[surface] or Theme:CreateCheckbox(row, "")
            row[surface] = control
            local isMain = surface == "main"
            local isShown = isMain and Addon.IsVisible or Addon.IsMonitored
            local offset = isMain and nameWidth + mainWidth / 2 or nameWidth + mainWidth + hoverWidth / 2
            control:ClearAllPoints(); control:SetPoint("LEFT", row, "LEFT", offset - 8, 0); control:SetWidth(24)
            control:SetEnabled(not (isMain and entry.id == Addon.mainFirstID))
            control:SetChecked(isShown(Addon, entry)); control:Show()
            control:SetScript("OnClick", function(button)
                local enabled = not isShown(Addon, entry)
                if Addon:SetCurrencyDisplay(entry.id, surface, enabled) then button:SetChecked(enabled) end
            end)
            Theme:BindTooltip(control, entry.title, { isMain and mainLabel or hoverLabel })
        end
        row:RegisterForClicks("LeftButtonUp")
        if entry.isCustom then
            row:SetScript("OnClick", function() picker:SetValue(tostring(entry.itemID)) end)
            Theme:BindTooltip(row, entry.title, { Addon:T("UI.CATALOG_SELECT_CUSTOM", tostring(entry.itemID)) })
        else
            row:SetScript("OnClick", nil)
            Theme:BindTooltip(row, entry.title, {})
        end
        row:Show()
    end
    for index = count + 1, #panel.rows do panel.rows[index]:Hide() end
    y = y + count * Theme.Size.standard + Theme.Space.sm
    if not panel.catalogPrevious then
        panel.catalogPrevious = Theme:CreateButton(panel, 40, "<", "secondary")
        panel.catalogNext = Theme:CreateButton(panel, 40, ">", "secondary")
        panel.catalogPageLabel = Theme:CreateText(panel, Theme.Font.assist, Theme.Colors.muted, "CENTER")
    end
    local previous, nextButton, pageLabel = panel.catalogPrevious, panel.catalogNext, panel.catalogPageLabel
    previous:SetShown(pages > 1); nextButton:SetShown(pages > 1); pageLabel:SetShown(pages > 1)
    if pages > 1 then
        previous:ClearAllPoints(); previous:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
        pageLabel:ClearAllPoints(); pageLabel:SetPoint("LEFT", previous, "RIGHT", Theme.Space.sm, 0); pageLabel:SetWidth(100); pageLabel:SetText(Addon:T("UI.PAGE", panel.catalogPage, pages))
        nextButton:ClearAllPoints(); nextButton:SetPoint("LEFT", pageLabel, "RIGHT", Theme.Space.sm, 0)
        previous:SetEnabled(panel.catalogPage > 1); nextButton:SetEnabled(panel.catalogPage < pages)
        previous:SetScript("OnClick", function() panel.catalogPage = panel.catalogPage - 1; RefreshSettings(context) end)
        nextButton:SetScript("OnClick", function() panel.catalogPage = panel.catalogPage + 1; RefreshSettings(context) end)
        y = y + Theme.Size.standard + Theme.Space.sm
    end
    return y + Theme.Space.md
end

function Addon:CreateSettingsPanel(parent, context)
    local panel = parent.ycuSettings or CreateFrame("Frame", nil, parent); parent.ycuSettings = panel
    panel:ClearAllPoints(); panel:SetPoint("TOPLEFT", parent, "TOPLEFT"); panel:SetWidth(parent:GetWidth()); panel:Show()
    local picker = ItemPicker(panel, context)
    local onLayoutChanged = picker.config.OnLayoutChanged
    picker.config.OnLayoutChanged = nil
    local pickerHeight = picker:Layout(panel:GetWidth())
    picker.config.OnLayoutChanged = onLayoutChanged
    local note = Label(panel, "catalogHelp", Addon:T(pickerOptions.helpKey or "UI.CATALOG_MANAGE_HINT"), 0, Theme.Colors.muted)
    note:SetWidth(picker.layoutContentWidth); note:SetWordWrap(true)
    local manageHeight = Theme.Size.standard + note:GetStringHeight() + Theme.Space.sm
    local y = CatalogList(panel, picker, context, 0, manageHeight + pickerHeight)
    Label(panel, "custom", Addon:T("UI.CATALOG_MANAGE"), y)
    y = y + Theme.Size.standard
    note:ClearAllPoints(); note:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y)
    y = y + note:GetStringHeight() + Theme.Space.sm
    picker:ClearAllPoints(); picker:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y); picker:Show()
    y = y + pickerHeight
    panel:SetHeight(y); return y
end
