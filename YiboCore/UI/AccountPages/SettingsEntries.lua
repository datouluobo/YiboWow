-- Core settings page 页面与入口 (settings-workbench:2): one switch table,
--   页面 | 显示 | 小地图 | Broker | 内置条
-- for Core and every business page.  Fields and hover live on 字段与悬停;
-- the bar's appearance and order live on 信息条.  Column widths are measured
-- from the header and title text, never a percentage of the pane.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local Settings = Helpers.Settings
local PageEnabled = Helpers.PageEnabled
local Kit = AccountView._settingsKit

local BOX = 16            -- checkbox square
local CELL_PAD = 12       -- breathing room around a centred checkbox
local TITLE_MIN = 72      -- below this the title column truncates (tooltip keeps the full name)
local BLOCK_MIN_ROWS = 4  -- a side-by-side block holds at least this many rows
local CHANNELS = { "minimap", "broker", "builtinBar" }
local HEADER_KEYS = { "ENTRY.HEADER_PAGE", "ENTRY.HEADER_SHOW", "ENTRY.CHANNEL_MINIMAP", "ENTRY.HEADER_BROKER", "ENTRY.HEADER_BAR" }

Kit:RegisterKind("entry-row", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.title = Theme:CreateText(row, Theme.Font.body, COLORS.text, "LEFT")
    row.title:SetWordWrap(false)
    row.show = Theme:CreateCheckbox(row, "")
    row.show.label:Hide()
    row.channels = {}
    for index = 1, #CHANNELS do
        local box = Theme:CreateCheckbox(row, "")
        box.label:Hide()
        row.channels[index] = box
    end
    row.dash = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    row.note = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    row.note:SetWordWrap(false)
    row:EnableMouse(true)
    return row
end)

-- Core's own channels when nothing is saved (Core.EntryConfig:Normalize).
local CORE_DEFAULT_CHANNELS = { minimap = true, broker = true, builtinBar = false }

local function Rows()
    local rows = { { id = "YiboCore", title = "Core", entryID = "YiboCore", core = true } }
    local settingsOnly, included = {}, {}
    for _, page in ipairs(AccountView._pageOrder) do
        if not page.internal then
            included[page.addonName or page.id] = true
            local entry = Core.Entry:GetBusinessEntryByPageID(page.id)
            rows[#rows + 1] = { id = page.id, title = page.title, page = page, addonName = page.addonName, entryID = entry and entry.id }
        end
    end
    local panelEntries = {}
    for _, entry in ipairs(Core.Entry:GetRegisteredBusinessEntries()) do
        if entry.settingsPanelID then panelEntries[entry.settingsPanelID] = entry end
    end
    for _, panel in ipairs(Core:GetRegisteredSettingsPanels()) do
        local entry = panelEntries[panel.id]
        if entry then
            rows[#rows + 1] = { id = "addon-settings:" .. panel.id, title = panel.title,
                addonName = panel.addonName, entryID = entry.id, supportsBroker = entry.supportsBroker,
                supportsMinimap = entry.supportsMinimap }
        elseif not included[panel.addonName] then
            included[panel.addonName] = true
            settingsOnly[#settingsOnly + 1] = panel
        end
    end
    table.sort(rows, function(left, right)
        local leftName, rightName = left.addonName or "", right.addonName or ""
        if leftName ~= rightName then return leftName < rightName end
        return left.id < right.id
    end)
    table.sort(settingsOnly, function(left, right) return tostring(left.addonName) < tostring(right.addonName) end)
    return rows, settingsOnly
end

local function Columns(form, rows)
    local columns, x = {}, 0
    local cellWidths = {}
    for index = 2, #HEADER_KEYS do
        cellWidths[index] = math.max(BOX, Kit:Measure(Core:Text(HEADER_KEYS[index]), Theme.Font.assist)) + CELL_PAD
    end
    local cells = 0
    for index = 2, #HEADER_KEYS do cells = cells + cellWidths[index] end
    local widest = Kit:Measure(Core:Text(HEADER_KEYS[1]), Theme.Font.assist)
    for _, item in ipairs(rows) do widest = math.max(widest, Kit:Measure(item.title)) end
    local titleWidth = math.max(TITLE_MIN, math.min(widest + Kit.LABEL_GAP, form.width - cells))
    -- Narrower than one title plus the four switches: cells keep their
    -- measured width and the title column gives way (truncated, tooltip).
    if titleWidth + cells > form.width then titleWidth = math.max(1, form.width - cells) end
    columns[1] = { x = 0, width = titleWidth }
    x = titleWidth
    for index = 2, #HEADER_KEYS do
        columns[index] = { x = x, width = cellWidths[index] }
        x = x + cellWidths[index]
    end
    columns.total = x
    return columns
end

local function Header(form, columns)
    local row = form:Take("table-header")
    for index, key in ipairs(HEADER_KEYS) do
        local label = row.labels[index] or Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
        row.labels[index] = label
        local column = columns[index]
        label:ClearAllPoints(); label:SetPoint("LEFT", column.x, 0); label:SetWidth(column.width)
        label:SetJustifyH(index == 1 and "LEFT" or "CENTER")
        label:SetWordWrap(false)
        label:SetText(Core:Text(key)); label:Show()
    end
    for index = #HEADER_KEYS + 1, #row.labels do row.labels[index]:Hide() end
    row.settingKey = "entries.header"
    form:At(row, 0, form.y, columns.total, Theme.Size.compact)
    form:Advance(Theme.Size.compact, Theme.Space.xxs)
end

local function PlaceBox(box, column)
    box:ClearAllPoints()
    box:SetPoint("LEFT", column.x + math.floor((column.width - BOX) / 2), 0)
    box:SetSize(BOX, Theme.Size.standard)
end

local function SetBox(box, checked, enabled, onClick)
    box:SetChecked(checked == true)
    box:SetEnabled(enabled)
    box:SetAlpha(enabled and 1 or 0.45)
    box:SetScript("OnClick", function(control)
        if not control:IsEnabled() then return end
        onClick(not control:GetChecked())
        AccountView:RefreshPage()
    end)
    box:Show()
end

local function TableRow(form, item, columns, barEnabled)
    local row = form:Take("entry-row")
    row.pageID, row.entryID = item.id, item.entryID
    row.settingKey = "entries:" .. item.id
    row.title:ClearAllPoints(); row.title:SetPoint("LEFT", columns[1].x, 0)
    row.title:SetWidth(math.max(1, columns[1].width - Kit.GAP)); row.title:SetText(item.title)
    Theme:BindTooltip(row, item.title, nil)
    local shown = not item.page or PageEnabled(item.page)
    -- 显示: Core is always available; business pages toggle navigation + entries.
    row.dash:Hide()
    if not item.page then
        row.show:Hide()
        row.dash:ClearAllPoints(); row.dash:SetPoint("LEFT", columns[2].x, 0); row.dash:SetWidth(columns[2].width)
        row.dash:SetJustifyH("CENTER"); row.dash:SetText("—"); row.dash:Show()
    else
        PlaceBox(row.show, columns[2])
        local page = item.page
        SetBox(row.show, shown, true, function(value)
            Settings().pages[page.id] = value
            Core.Entry:Refresh()
        end)
    end
    -- Channels: a page without a separate entry gets one muted note instead
    -- of three switches that would do nothing.
    if item.entryID then
        row.note:Hide()
        local saved = Core.Entry:GetEntryChannels(item.entryID)
        for index, key in ipairs(CHANNELS) do
            local box = row.channels[index]
            if item.core or item.page or key == "builtinBar" or (key == "broker" and item.supportsBroker)
                or (key == "minimap" and item.supportsMinimap) then
                PlaceBox(box, columns[index + 2])
                local enabled = shown and (key ~= "builtinBar" or barEnabled)
                local entryID = item.entryID
                SetBox(box, saved[key], enabled, function(value) Core.Entry:SetEntryChannel(entryID, key, value) end)
                box.channel = key
            else
                box:Hide()
            end
        end
    else
        for _, box in ipairs(row.channels) do box:Hide() end
        row.note:ClearAllPoints(); row.note:SetPoint("LEFT", columns[3].x + Kit.GAP, 0)
        row.note:SetWidth(math.max(1, columns.total - columns[3].x - Kit.GAP))
        row.note:SetText(Core:Text("ENTRY.NO_SEPARATE_ENTRY")); row.note:Show()
    end
    form:At(row, 0, form.y, columns.total, Kit.ROW)
    form:Advance(Kit.ROW, Theme.Space.xxs)
    return row
end

-- 恢复默认: every business page shown again and every entry back to the
-- channels its addon registered (Entry keeps them as entry.defaultChannels).
-- The bar's own switch, appearance and order are not touched.
local function RestoreDefaults()
    local settings = Settings()
    for _, page in ipairs(AccountView._pageOrder) do
        if not page.internal then settings.pages[page.id] = nil end
    end
    local entrySettings = settings.entry
    entrySettings.coreChannels = Core.Defaults:Copy(CORE_DEFAULT_CHANNELS)
    for _, entry in ipairs(Core.Entry:GetRegisteredBusinessEntries()) do
        local defaults = entry.defaultChannels or Core.EntryConfig:FromMode("none")
        entrySettings.businessChannels[entry.id] = { minimap = defaults.minimap == true, broker = defaults.broker == true,
            builtinBar = defaults.builtinBar == true }
    end
    Core.Entry:Refresh()
end
Kit.RestoreEntryDefaults = RestoreDefaults
Kit.CORE_DEFAULT_CHANNELS = CORE_DEFAULT_CHANNELS

Kit.pages.entries = {
    titleKey = "SETTINGS.NAV_ENTRIES",
    Render = function(form)
        local barEnabled = Core.Entry:GetBuiltinBarSettings().enabled
        form:Note(Core:Text("SETTINGS.ENTRIES_NOTE"))
        if not barEnabled then
            form:Note(Core:Text("SETTINGS.ENTRIES_BAR_OFF"), COLORS.warning)
            form:Buttons({ { label = Core:Text("SETTINGS.ENTRIES_OPEN_BAR"), key = "entries.openBar",
                onClick = function() AccountView:SelectSettingsTarget("bar") end } })
        end
        local rows, settingsOnly = Rows()
        local columns = Columns(form, rows)
        -- The table is only as wide as its measured columns.  When the pane
        -- holds two or more copies side by side, the rows flow into blocks
        -- (reading down, then across), each with its own header, instead of
        -- one long table beside an empty right half.  A row (page + its four
        -- switches + note) never splits.
        local gap = Theme.Space.xl
        local blocks = math.max(1, math.floor((form.width + gap) / (columns.total + gap)))
        blocks = math.min(blocks, math.max(1, math.floor(#rows / BLOCK_MIN_ROWS)))
        if blocks <= 1 then
            Header(form, columns)
            for _, item in ipairs(rows) do TableRow(form, item, columns, barEnabled) end
        else
            local perBlock = math.ceil(#rows / blocks)
            local blockWidth = math.floor((form.width - gap * (blocks - 1)) / blocks)
            local top, subs = form.y, {}
            for block = 1, blocks do
                local sub = form:Sub((block - 1) * (blockWidth + gap), blockWidth)
                sub.y = top
                local blockColumns = Columns(sub, rows)
                Header(sub, blockColumns)
                for index = (block - 1) * perBlock + 1, math.min(#rows, block * perBlock) do
                    TableRow(sub, rows[index], blockColumns, barEnabled)
                end
                subs[#subs + 1] = sub
            end
            form:Join(unpack(subs))
        end
        if #rows == 1 then form:Note(Core:Text("CORE.NO_BUSINESS_ADDONS_REGISTERED")) end
        if #settingsOnly > 0 then
            local names = {}
            for _, panel in ipairs(settingsOnly) do names[#names + 1] = panel.title end
            local note = form:Note(Core:Text("SETTINGS.ENTRIES_SETTINGS_ONLY", table.concat(names, Core:Text("SETTINGS.LIST_SEPARATOR"))))
            note.settingKey = "entries.settingsOnly"
        end
        form:Space(Theme.Space.sm)
        form:Buttons({ { label = Core:Text("SETTINGS.RESTORE_DEFAULTS"), key = "entries.reset",
            onClick = function() RestoreDefaults(); AccountView:RefreshPage() end } })
        form:Note(Core:Text("SETTINGS.ENTRIES_RESET_NOTE"))
    end,
}
