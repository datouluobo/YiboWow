local Addon, Core = _G.YiboCurrency, _G.YiboCore or {}
local Page, Theme = {}, Core.UITheme; Addon.AccountPage = Page
function Addon:GetCatalog()
    local ids, items, custom = {}, self.Store:Items(), {}
    for id in pairs(items) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local info = Core.ItemResolver:GetInfo(id)
        custom[#custom + 1] = { itemID = id, title = info.name or items[id], icon = info.icon }
    end
    return self:BuildDiscoveredCatalog(self.Catalog, self.Store:GetNativeDirectory(), custom, self.NativeCatalog)
end

function Page:Fields()
    local catalog, visible = Addon:GetCatalog(), {}
    for _, entry in ipairs(catalog) do
        if entry.source == "currency" then visible[entry.id] = false end
    end
    return Addon:BuildDisplayFields(catalog, visible)
end

function Addon:IsMonitored(entry)
    local saved = self:GetSettings().previewColumns[entry.id]
    if saved == nil then return entry.id == "money" end
    return saved == true
end

function Addon:GetIcon(entry)
    return entry.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function Addon:GetProjectionSnapshots(character)
    return { money = self:ReadArchiveMoney(character.id) }
end

function Addon:GetProjectionCharacterMeta(character, projection)
    local money = projection.snapshots[character.id].money
    return money.observedAt or 0, money.state
end

function Addon:GetValue(character, entry, projection)
    local id = character.id
    local quantity, state
    if entry.source == "item" then
        local fresh
        quantity, fresh = self.Store:GetCachedItemCount(id, entry.itemID)
        state = fresh and "known" or "stale"
    elseif entry.source == "currency" then
        quantity, state = self.Store:GetNativeCurrency(id, entry.currencyID)
        if id == Core.Characters:GetCurrentID() and self.Scanner.inWorld then
            if state ~= "known" then return nil, "unknown" end
        elseif state == "known" then
            state = "stale"
        end
    else
        local money = projection and projection.snapshots[id].money or self:ReadArchiveMoney(id)
        quantity, state = money.value, money.state
    end
    if quantity ~= nil then return { quantity = quantity }, state end
    return nil, "unknown"
end

function Addon:ValueState(value, state)
    if not value then return "unknown" end
    return state == "known" and "known" or "bank"
end

local function StatusText(state)
    local keys = { known = "FOREVER.KNOWN", stale = "FOREVER.STALE", error = "FOREVER.ERROR", unknown = "FOREVER.UNKNOWN" }
    return Addon:T(keys[state] or "FOREVER.UNKNOWN")
end
function Page:Status()
    local _, state = Addon.Store:Get(Core.Characters:GetCurrentID())
    return StatusText(state)
end
function Page:Format(copper)
    return Addon:T("FOREVER.AMOUNT", string.format("%.0f", math.floor(copper / 10000)),
        string.format("%.0f", math.floor(copper / 100) % 100), string.format("%.0f", copper % 100))
end
local function FormatCoinIcons(copper)
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    return string.format("%.0f |TInterface\\MoneyFrame\\UI-GoldIcon:14:14|t    %02d |TInterface\\MoneyFrame\\UI-SilverIcon:14:14|t    %02d |TInterface\\MoneyFrame\\UI-CopperIcon:14:14|t",
        gold, silver, copper % 100)
end
local function ItemCountText(count, fresh)
    if count==nil then return Addon:T("FOREVER.CUSTOM_UNKNOWN") end
    local value=string.format("%.0f",count)
    return fresh and value or Addon:T("FOREVER.CUSTOM_STALE",value)
end

local function ShowItemDetail(row, characterID, itemID, title, count)
    GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(title)
    GameTooltip:AddDoubleLine(Addon:T("FOREVER.CUSTOM_CARRIED"),count)
    local labels={equipment="FOREVER.CUSTOM_VAULT_EQUIPPED",bank="FOREVER.CUSTOM_VAULT_BANK"}
    for _, detail in ipairs(Addon.CustomItems:GetVaultDetails(characterID, itemID) or {}) do
        GameTooltip:AddDoubleLine(Addon:T(labels[detail.source]),ItemCountText(detail.count,detail.fresh))
    end
    if characterID == Core.Characters:GetCurrentID() then
        local _, _, change = Addon.Store:GetItemCount(characterID, itemID)
        local label = change and string.format(change > 0 and "%+.0f" or "%.0f", change) or Addon:T("FOREVER.CUSTOM_NO_SESSION")
        GameTooltip:AddDoubleLine(Addon:T("FOREVER.CUSTOM_SESSION"), label)
    end
    GameTooltip:Show()
end

function Addon:ShowCurrencyDetail(row, character, entry)
    if not character or not entry.itemID then return end
    local value, state = self:ProjectionValue(row.projection, character, entry)
    ShowItemDetail(row, character.id, entry.itemID, self:T("FOREVER.CUSTOM_ITEM_LABEL", entry.title, tostring(entry.itemID)),
        ItemCountText(value and value.quantity, state == "known"))
    return true
end

function Addon:FormatCompact(value, entry)
    if not value then return self:T("FOREVER.CUSTOM_UNKNOWN") end
    if entry and entry.source == "money" then return Page:Format(value.quantity) end
    return string.format("%.0f", value.quantity)
end

function Addon:FormatCell(value, state, entry)
    local text = self:FormatCompact(value, entry)
    if value and state ~= "known" then return self:T("FOREVER.CUSTOM_STALE", text), "bank" end
    return text, self:ValueState(value, state)
end

Addon.FormatExact = Addon.FormatCompact

function Addon:FormatLimitCell(value, state, entry, formatter)
    return formatter(self, value, state, entry)
end

function Addon:FormatProjectionTotal(total, entry)
    if entry.totalAllowed == false then return "—" end
    local value = total.confirmed > 0 and { quantity = total.quantity } or nil
    local text = self:FormatCell(value, total.complete and "known" or "stale", entry)
    return text
end

function Addon:AddCurrencyDetailLines(character, entry)
    local id = character.id
    if entry.source ~= "money" or id ~= Core.Characters:GetCurrentID() then return end
    local snapshot, state = self.Store:Get(id)
    local change = self.Store:GetSessionChange(id, snapshot, state)
    local value
    if change == nil then
        value = self:T("FOREVER.SESSION_UNAVAILABLE")
    elseif change == 0 then
        value = self:T("FOREVER.SESSION_UNCHANGED")
    else
        local key = change > 0 and "FOREVER.SESSION_GAIN" or "FOREVER.SESSION_LOSS"
        value = self:T(key, FormatCoinIcons(math.abs(change)))
    end
    GameTooltip:AddDoubleLine(self:T("FOREVER.SESSION_TITLE"), value)
end

local function HasCharacterSnapshot(character)
    local db, id = Addon.Store.db, character.id
    local nativeChars = db.nativeDiscovery and db.nativeDiscovery.characters
    return db.characters[id] ~= nil
        or (db.itemSnapshots or {})[id] ~= nil
        or (nativeChars and nativeChars[id] ~= nil and next(nativeChars[id]) ~= nil)
end

function Page:Register()
    local ok, err = Core.AccountView:RegisterPage(Addon.NAME, { id = Addon.PAGE_ID, columnPager = true,
        title = Addon:T("FOREVER.TITLE"), fields = self:Fields(), defaultEnabled = true, previewEnabled = true,
        GetFieldDefinitions = function() return Page:Fields() end,
        settings = { title = Addon:T("FOREVER.TITLE"), description = Addon:T("FOREVER.CUSTOM_HELP"),
            CreateSettingsPanel = function(parent, context) return Addon:CreateSettingsPanel(parent, context) end },
        scope = { mode = "realms", allTitle = Addon:T("CURRENCY.ALL_REALMS_A166AB") },
        GetPreviewFieldDefinitions = function()
            local fields = Page:Fields()
            for _, field in ipairs(fields) do field.defaultVisible = field.id == "money" end
            return fields
        end,
        GetPreviewFields = function()
            local result = {}
            for _, entry in ipairs(Addon:GetCatalog()) do result[entry.id] = Addon:IsMonitored(entry) end
            return result
        end,
        SetPreviewFieldVisible = function(id, visible)
            return Addon:SetCurrencyDisplay(id, "hover", visible)
        end,
        HasCharacterSnapshot = HasCharacterSnapshot,
        GetEligibleCharacters = function(characters)
            local result = {}
            for _, character in ipairs(characters) do
                if HasCharacterSnapshot(character) then result[#result + 1] = character end
            end
            return result
        end,
        GetSurfaceMetrics = function(context) return Addon:GetCurrencySurfaceMetrics(context) end,
        Create = function(parent)
            Addon:CreateCurrencyPage(parent)
            local toolbar = parent.currencyToolbar
            toolbar.refresh = Theme:CreateButton(toolbar, 100, Addon:T("FOREVER.REFRESH"), "secondary")
            toolbar.refresh:SetHeight(Theme.Size.compact)
            toolbar.refresh:SetPoint("RIGHT")
            toolbar.refresh:SetScript("OnClick", function() Addon.Scanner:Scan(true) end)
        end,
        Refresh = function(parent, context)
            Addon:RefreshCurrencyPage(parent, context)
            if not context.preview then
                local toolbar = parent.currencyToolbar
                toolbar.refresh:SetState(Addon.Scanner.inWorld and Core.Characters:GetCurrentID() and "default" or "disabled")
                if toolbar.label then
                    toolbar.label:SetPoint("RIGHT", toolbar.refresh, "LEFT", -Theme.Space.sm, 0)
                    toolbar.label:SetWordWrap(false)
                end
            end
        end })
    if not ok then return nil, err end
    return Core.Entry:RegisterBusinessEntry(Addon.NAME, { id = "ycu", brokerName = "YiboCurrency", pageID = Addon.PAGE_ID,
        text = Addon:T("FOREVER.TITLE"), icon = "Interface\\AddOns\\YiboCurrency\\Media\\YiboCurrencyIcon",
        defaultChannels = { minimap = false, broker = false, builtinBar = false } })
end
