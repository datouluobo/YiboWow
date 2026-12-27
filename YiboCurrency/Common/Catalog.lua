local Addon, Core = _G.YiboCurrency, _G.YiboCore

function Addon:MergeCatalog(builtins, customItems)
    local result, known = {}, {}
    for _, entry in ipairs(builtins or {}) do
        result[#result + 1] = entry
        known[entry.id] = true
    end
    for _, entry in ipairs(customItems or {}) do
        local copy = {}
        for key, value in pairs(entry) do copy[key] = value end
        copy.id = "item:" .. tostring(copy.itemID)
        copy.source = "item"
        copy.sourceType = self:T("CURRENCY.ITEM_TOKEN_1605F4")
        copy.shortTitle = copy.shortTitle or copy.title
        copy.expansion = copy.expansion or self:T("CURRENCY.CUSTOM_CURRENCY_72DBEB")
        copy.status = self:T("CURRENCY.OBTAINABLE_2BF203")
        copy.totalAllowed = true
        copy.isCustom = true
        if not known[copy.id] then
            result[#result + 1] = copy
            known[copy.id] = true
        end
    end
    return result
end

-- Compose target-owned native discoveries with money and item entries.  The
-- target supplies its own directory and item catalog; no cross-target state
-- or display preferences are changed by rebuilding this view.
function Addon:BuildDiscoveredCatalog(builtins, directory, customItems, nativeCatalog)
    local entries, nativeIDs, known = {}, {}, {}
    for _, entry in ipairs(builtins or {}) do
        if entry.source ~= "currency" then
            local copy = {}
            for key, value in pairs(entry) do copy[key] = value end
            copy.title = copy.title or self:T(copy.titleKey)
            entries[#entries + 1] = copy
        end
    end
    for id, row in pairs(directory or {}) do
        if type(id) == "number" and id > 0 and id % 1 == 0 and type(row) == "table"
            and row.id == id and type(row.name) == "string" and row.name ~= "" then
            nativeIDs[#nativeIDs + 1] = id
            known[id] = row
        end
    end
    nativeCatalog = nativeCatalog or {}
    for id in pairs(nativeCatalog) do
        if not known[id] then nativeIDs[#nativeIDs + 1] = id end
    end
    table.sort(nativeIDs)
    for _, id in ipairs(nativeIDs) do
        local row, builtin = known[id], nativeCatalog[id]
        local title = row and row.name or self:T(builtin.titleKey)
        local icon = row and row.icon
        if not icon or icon == 0 then icon = builtin and builtin.icon end
        entries[#entries + 1] = { id = "currency:" .. id, currencyID = id,
            title = title, shortTitle = title, icon = icon,
            source = "currency", sourceType = self:T("CURRENCY.STANDARD_CURRENCY_F0C941"),
            totalAllowed = false, verified = row and "client" or "catalog" }
    end
    return self:MergeCatalog(entries, customItems)
end

function Addon:GetCatalogEntry(reference)
    local id = type(reference) == "table" and reference.id or reference
    for _, entry in ipairs(self:GetCatalog()) do if entry.id == id then return entry end end
end

function Addon:GetDisplayCatalog(preview, context)
    local result, first = {}, nil
    local isShown = preview and self.IsMonitored or self.IsVisible
    for _, entry in ipairs(self:GetCatalog()) do
        if not preview and entry.id == self.mainFirstID then
            first = entry
        elseif isShown(self, entry) then
            result[#result + 1] = entry
        end
    end
    if context and context.OrderFields then result = context:OrderFields(result) end
    if first then table.insert(result, 1, first) end
    return result
end

function Addon:GetCatalogOrderFields()
    local fields = {}
    for _, entry in ipairs(self:GetCatalog()) do
        fields[#fields + 1] = { id = entry.id, title = entry.title, group = entry.expansion }
    end
    return fields
end

function Addon:IsVisible(entry)
    if entry.id == self.mainFirstID then return true end
    local value = self:GetSettings().visible[entry.id]
    if value == nil then return entry.defaultVisible ~= false end
    return value == true
end

function Addon:MigrateCatalogVisibility()
    local settings = self:GetSettings()
    if settings.catalogVisibilityMigrated then return end
    settings.visible = settings.visible or {}
    -- Explicit overrides in Core were applied after the addon defaults.
    local overrides = Core.AccountView:GetSettings().fields.currency
    for id, enabled in pairs(overrides or {}) do
        settings.visible[id] = enabled
    end
    settings.catalogVisibilityMigrated = true
end

function Addon:SetCurrencyDisplay(reference, surface, visible)
    local entry = self:GetCatalogEntry(reference)
    if not entry then return false end
    if surface == "main" then
        if entry.id == self.mainFirstID then return visible == true end
        self:GetSettings().visible[entry.id] = visible == true
    elseif surface == "hover" then
        self:GetSettings().previewColumns[entry.id] = visible == true
    else return false end
    self:NotifyChanged()
    return true
end

function Addon:GetMonitoredCount() return #self:GetDisplayCatalog(true) end

function Addon:GetCurrencyViewModes()
    return {
        { id = "currency-rows", title = self:T("UI.HOVER_CURRENCY_ROWS") },
        { id = "character-rows", title = self:T("UI.HOVER_CHARACTER_ROWS") },
    }
end

function Addon:MigrateHoverLayout()
    local settings = self:GetSettings()
    if settings.hoverTranspose == true and Core.AccountView:SetPageViewMode("currency", "character-rows") then
        settings.hoverTranspose = nil
    end
end
