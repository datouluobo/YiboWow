local YQB = _G.YNI
if not (_G.YiboCore and _G.YiboCore.UITheme) then return end
local Core = _G.YiboCore
local Theme = Core.UITheme

-- Settings workbench layout (2026-12-02, user feedback): compact sections,
-- each checkbox carries its detail in a hover tooltip and each section has at
-- most one short muted note.  Order:
--   任务屏蔽 → NPC 自动化 → 附着面板 → 适配状态 (MoP) → 数据与缓存.
-- There is no 运行 section: the title-bar pause button (main window and
-- hover) is the only pause control; the `paused` runtime setting is kept.
local SECTION_INSET, SECTION_TOP = 14, 42

YQB.BlockingOptions = {
    { key = "autoReject", label = "SETTINGS.AUTO_REJECT", tooltip = "SETTINGS.AUTO_REJECT_TOOLTIP" },
    { key = "autoAbandon", label = "SETTINGS.AUTO_ABANDON", tooltip = "SETTINGS.AUTO_ABANDON_TOOLTIP" },
    { key = "reportChat", label = "SETTINGS.REPORT_CHAT", tooltip = "SETTINGS.REPORT_CHAT_TOOLTIP", filter = true },
}

-- Account-wide automation switches. Service shortcuts and single dialogue
-- are on by default; quest automation is off.
YQB.AutomationOptions = {
    { key = "autoAccept", label = "SETTINGS.AUTO_ACCEPT", tooltip = "SETTINGS.AUTOMATION_HELP" },
    { key = "autoTurnIn", label = "SETTINGS.AUTO_TURN_IN", tooltip = "SETTINGS.AUTOMATION_HELP" },
    { key = "serviceShortcut", label = "SETTINGS.SERVICE_SHORTCUT", tooltip = "SETTINGS.SERVICE_SHORTCUT_HELP" },
    { key = "autoSingleDialogue", label = "SETTINGS.AUTO_SINGLE_DIALOGUE", tooltip = "SETTINGS.AUTO_SINGLE_DIALOGUE_HELP" },
    { key = "reportAutomation", label = "SETTINGS.REPORT_AUTOMATION", tooltip = "SETTINGS.REPORT_AUTOMATION_TOOLTIP" },
    { key = "highestValue", label = "SETTINGS.PRICE", tooltip = "SETTINGS.PRICE_HELP" },
    { key = "externalQuests", label = "SETTINGS.EXTERNAL", tooltip = "SETTINGS.EXTERNAL_HELP" },
}

YQB.PanelDefaultOptions = {
    { value = "open", label = "SETTINGS.PANEL_OPEN" },
    { value = "closed", label = "SETTINGS.PANEL_CLOSED" },
    { value = "last", label = "SETTINGS.PANEL_LAST" },
}

local function OptionChecked(option)
    if option.filter then return YQB.IsChatReportingEnabled() end
    return YQB.GetRuntimeSettings()[option.key] == true
end

local function SetOption(option, enabled)
    if option.filter then
        YQB.GetDatabase().filters.reportChat = enabled == true
        YQB.PersistDB()
        return
    end
    YQB.SetProcessingOption(option.key, enabled)
end

local function TooltipFor(option)
    local key = option.tooltip
    if option.key == "autoAbandon" and YQB.Target and YQB.Target.id == "Forever" then
        key = "SETTINGS.FOREVER_AUTO_ABANDON_TOOLTIP"
    end
    return YQB.T(key)
end

local function HideTooltip()
    if not GameTooltip then return end
    GameTooltip:Hide()
    if GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
end

local function PlaceSection(section, panel, width, y)
    section:SetWidth(width)
    section:ClearAllPoints(); section:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -y); section:Show()
end

local function Section(panel, context, field, titleKey, width, y)
    local section = panel[field] or context.createSection(panel, YQB.T(titleKey), width, 80)
    panel[field] = section
    if section.title then section.title:SetText(YQB.T(titleKey)) end
    PlaceSection(section, panel, width, y)
    return section
end

-- Measured two-column grid: two columns only when every label fits in half
-- the section width (Core measuring), otherwise one full-width column.
local function CheckboxColumns(options, width)
    local innerWidth = width - SECTION_INSET * 2
    local columnWidth = math.floor((innerWidth - Theme.Space.sm) / 2)
    for _, option in ipairs(options) do
        if Theme:MeasureText(Theme.Font.body, YQB.T(option.label)) + 26 > columnWidth then return 1, innerWidth, innerWidth end
    end
    return 2, columnWidth, innerWidth
end
YQB.SettingsCheckboxColumns = CheckboxColumns

-- One Core checkbox bound to a runtime / filter option; the detail is the
-- hover tooltip.
local function CreateToggle(section, panel, option)
    local control = Theme:CreateCheckbox(section, YQB.T(option.label))
    control:SetScript("OnClick", function(self)
        local enabled = not self:GetChecked()
        self:SetChecked(enabled)
        SetOption(option, enabled)
        if panel.refreshProcessing then panel.refreshProcessing() end
    end)
    -- Theme's own OnEnter/OnLeave keep the hover accent; the detail that
    -- used to be a paragraph is the tooltip.
    control:HookScript("OnEnter", function(self)
        Theme:ShowTooltip(self, YQB.T(option.label), { TooltipFor(option) })
    end)
    control:HookScript("OnLeave", HideTooltip)
    control.optionKey = option.key
    return control
end

local function LayoutChecks(section, panel, options, width, top)
    section.checks = section.checks or {}
    local columns, columnWidth = CheckboxColumns(options, width)
    local rowHeight = Theme.Size.standard + Theme.Space.xxs
    local lineHeight = Theme.Font.body + Theme.Space.xxs
    local y = top
    for index, option in ipairs(options) do
        local control = section.checks[index]
        if not control then
            control = CreateToggle(section, panel, option)
            section.checks[index] = control
        end
        local text = YQB.T(option.label)
        control.label:SetText(text)
        -- A label wider than its (single) column at narrow workbench widths
        -- wraps to a second line instead of clipping; the row grows with it.
        local labelWidth = columnWidth - 24
        local lines = math.min(2, math.max(1, math.ceil(Theme:MeasureText(Theme.Font.body, text) / math.max(1, labelWidth))))
        control.label:SetWordWrap(lines > 1)
        control:SetHeight(Theme.Size.standard + (lines - 1) * lineHeight)
        control:SetChecked(OptionChecked(option))
        local column = (index - 1) % columns
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET + column * (columnWidth + Theme.Space.sm), -y)
        control:SetWidth(columnWidth)
        control:Show()
        if column == columns - 1 or index == #options then y = y + rowHeight + (lines - 1) * lineHeight end
    end
    return y
end

local function LayoutNote(section, context, field, text, color, top)
    local note = section[field] or context.createText(section, Theme.Font.assist, color or Theme.Colors.muted, "LEFT")
    section[field] = note
    note:ClearAllPoints()
    if not text or text == "" then
        note:SetText(""); note:Hide()
        return top
    end
    note:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -top); note:SetPoint("TOPRIGHT", section, "TOPRIGHT", -SECTION_INSET, -top)
    note:SetWordWrap(true)
    note:SetText(text)
    note:Show()
    return top + math.ceil(note:GetStringHeight() or Theme.Font.assist) + Theme.Space.xxs
end

local function FinishSection(section, top)
    local height = top + Theme.Space.sm
    section:SetHeight(height)
    return height + Theme.Space.xs
end

function YQB.LayoutBlockingSection(panel, context, width, y)
    local section = Section(panel, context, "blockingSection", "SETTINGS.BLOCKING", width, y)
    local top = LayoutChecks(section, panel, YQB.BlockingOptions, width, SECTION_TOP)
    top = LayoutNote(section, context, "note", YQB.T("SETTINGS.BLOCKING_NOTE"), nil, top + Theme.Space.xxs)
    return FinishSection(section, top)
end

-- Unified automation priority (2026-12-05): one ordered list of 交付任务,
-- 接取任务 and the six services, 1 = highest.  Each row is a rank dropdown
-- followed by the item label; rows are shown in rank order, unranked
-- services (默认) after them.  An item whose switch is off stays in place,
-- greyed with an 已关闭 suffix, and can still be reordered.  Rows flow
-- column-major into two columns when a full row fits half the width.
local ORDER_LABEL_KEYS = { turnIn = "SETTINGS.ORDER_TURN_IN", accept = "SETTINGS.ORDER_ACCEPT" }
local ORDER_TOOLTIP_KEYS = { turnIn = "SETTINGS.ORDER_TURN_IN_HELP", accept = "SETTINGS.ORDER_ACCEPT_HELP" }

local function OrderLabel(item)
    return YQB.T(ORDER_LABEL_KEYS[item] or YQB.NPCChoices.TYPE_LABEL_KEYS[item])
end

-- Items in display order: ranked ones by rank, then unranked services in
-- their fixed catalogue order.
local function OrderedItems()
    local items, listed = {}, {}
    for _, item in ipairs(YQB.GetAutomationOrder()) do items[#items + 1], listed[item] = item, true end
    for _, item in ipairs(YQB.GetAutomationItems()) do
        if not listed[item] then items[#items + 1] = item end
    end
    return items
end

-- The switch owning each list item sits beside it (2026-12-05): the quest
-- rows carry the 自动交付任务 / 自动接取任务 checkbox themselves; 服务直达 is
-- the one switch of all six services and sits on the list heading line.
local ROW_TOGGLES = { turnIn = "autoTurnIn", accept = "autoAccept" }

-- The addon handling an item instead of YNI (2026-12-20 UX), or nil: the
-- quest yield for the two quest items, the dialogue yield for services.
local function ItemYield(item)
    local Auto = YQB.AutoQuest
    if not Auto then return nil end
    if YQB.IsAutomationQuestItem(item) then return Auto.GetYield() end
    return Auto.GetDialogueYield()
end
local CHECK_INSET = 24 -- Core checkbox: 16 px box + 8 px gap before its label.

local function OptionFor(key)
    for _, option in ipairs(YQB.AutomationOptions) do
        if option.key == key then return option end
    end
end

-- Keep the Core checkboxes in the order of YQB.AutomationOptions.
local function AutomationToggles(section, panel)
    section.checks = section.checks or {}
    for index, option in ipairs(YQB.AutomationOptions) do
        if not section.checks[index] then section.checks[index] = CreateToggle(section, panel, option) end
    end
    local byKey = {}
    for index, option in ipairs(YQB.AutomationOptions) do byKey[option.key] = section.checks[index] end
    return byKey
end

local function LayoutAutomationOrder(section, panel, context, width, top)
    local order = YQB.GetAutomationOrder()
    local default = YQB.T("SETTINGS.ORDER_DEFAULT")
    local items = OrderedItems()
    local toggles = AutomationToggles(section, panel)
    local labelWidth, dropdownWidth = 0, math.max(56, math.ceil(Theme:MeasureText(Theme.Font.body, default)) + 40)
    for _, item in ipairs(items) do
        local yielded = ItemYield(item)
        local longest = YQB.T("SETTINGS.ORDER_ITEM_OFF", OrderLabel(item))
        if yielded then
            local yieldText = YQB.T("SETTINGS.ORDER_ITEM_YIELDED", OrderLabel(item), yielded)
            if Theme:MeasureText(Theme.Font.body, yieldText) > Theme:MeasureText(Theme.Font.body, longest) then longest = yieldText end
        end
        local need = math.ceil(Theme:MeasureText(Theme.Font.body, longest))
        if ROW_TOGGLES[item] then need = need + CHECK_INSET end
        labelWidth = math.max(labelWidth, need)
    end
    local innerWidth = width - 2 * SECTION_INSET
    local columnWidth = math.floor((innerWidth - Theme.Space.sm) / 2)
    local groupWidth = dropdownWidth + Theme.Space.sm + labelWidth
    local columns = groupWidth <= columnWidth and 2 or 1
    local slotWidth = columns == 2 and columnWidth or innerWidth
    local rowHeight = Theme.Size.standard + Theme.Space.xxs

    for _, key in ipairs({ "highestValue", "externalQuests" }) do
        local toggle = toggles[key]
        toggle.label:SetText(YQB.T(OptionFor(key).label))
        toggle:SetChecked(OptionChecked(OptionFor(key)))
        toggle:ClearAllPoints()
        toggle:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -top)
        toggle:SetWidth(innerWidth)
        toggle:Show()
        top = top + rowHeight
    end

    local function UpdateConnection()
        local key, library = YQB.NPCInteraction.ExternalStatus()
        if library then return YQB.T(key, library.contractVersion) end
        return YQB.T(key)
    end
    top = LayoutNote(section, context, "connection", UpdateConnection(), nil, top)
    local external = toggles.externalQuests
    if not external.connectionWatch then
        external.connectionWatch = true
        local elapsed = 0
        external:HookScript("OnUpdate", function(_, delta)
            elapsed = elapsed + delta
            if elapsed < 2 then return end
            elapsed = 0
            local text = UpdateConnection()
            if text ~= section.connection:GetText() then
                section.connection:SetText(text)
                if panel.refreshProcessing then panel.refreshProcessing() end
                YQB.NPCPanel.Refresh()
            end
        end)
    end

    local dialogue = toggles.autoSingleDialogue
    dialogue.label:SetText(YQB.T(OptionFor("autoSingleDialogue").label))
    dialogue:SetChecked(OptionChecked(OptionFor("autoSingleDialogue")))
    dialogue:ClearAllPoints()
    dialogue:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -top)
    dialogue:SetWidth(innerWidth)
    dialogue:Show()
    top = top + rowHeight

    -- 在聊天栏说明自动操作 (2026-12-20 UX): directly under the single-dialogue switch.
    local report = toggles.reportAutomation
    report.label:SetText(YQB.T(OptionFor("reportAutomation").label))
    report:SetChecked(OptionChecked(OptionFor("reportAutomation")))
    report:ClearAllPoints()
    report:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -top)
    report:SetWidth(innerWidth)
    report:Show()
    top = top + rowHeight + Theme.Space.xs

    -- Heading line: 自动化优先级（1 最高） on the left, the 服务直达 switch on
    -- the right; the switch drops below the heading when both do not fit.
    local heading = section.orderHeading or context.createText(section, Theme.Font.body, Theme.Colors.text, "LEFT")
    section.orderHeading = heading
    local headingText = YQB.T("SETTINGS.ORDER_TITLE")
    local headingWidth = math.ceil(Theme:MeasureText(Theme.Font.body, headingText))
    local service = toggles.serviceShortcut
    local serviceText = YQB.T(OptionFor("serviceShortcut").label)
    local serviceWidth = math.min(innerWidth, math.ceil(Theme:MeasureText(Theme.Font.body, serviceText)) + CHECK_INSET + 2)
    service.label:SetText(serviceText)
    service.label:SetWordWrap(false)
    service:SetHeight(Theme.Size.standard)
    service:SetWidth(serviceWidth)
    service:SetChecked(OptionChecked(OptionFor("serviceShortcut")))
    heading:ClearAllPoints()
    heading:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -top - math.floor((Theme.Size.standard - Theme.Font.body) / 2))
    heading:SetText(headingText)
    service:ClearAllPoints()
    if headingWidth + Theme.Space.lg + serviceWidth <= innerWidth then
        heading:SetWidth(innerWidth - serviceWidth - Theme.Space.sm)
        service:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET + innerWidth - serviceWidth, -top)
        top = top + rowHeight
    else
        heading:SetWidth(innerWidth)
        service:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -top - rowHeight)
        top = top + rowHeight * 2
    end
    heading:Show(); service:Show()
    top = LayoutNote(section, context, "orderNote", YQB.T("SETTINGS.ORDER_NOTE"), nil, top)

    section.orderRows = section.orderRows or {}
    section.orderList = {}
    local perColumn = math.ceil(#items / columns)
    for index, item in ipairs(items) do
        local row = section.orderRows[item]
        if not row then
            local toggle = ROW_TOGGLES[item] and toggles[ROW_TOGGLES[item]] or nil
            row = {
                item = item,
                dropdown = Theme:CreateDropdown(section, dropdownWidth, {}),
                toggle = toggle,
                label = toggle and toggle.label or context.createText(section, Theme.Font.body, Theme.Colors.text, "LEFT"),
            }
            row.dropdown.onValueChanged = function(value)
                YQB.SetAutomationRank(item, value)
                if panel.refreshProcessing then panel.refreshProcessing() end
            end
            row.dropdown:HookScript("OnEnter", function(self)
                local lines = { YQB.T(ORDER_TOOLTIP_KEYS[item] or "SETTINGS.ORDER_SERVICE_HELP") }
                if not YQB.IsAutomationItemEnabled(item) then
                    lines[#lines + 1] = YQB.T("SETTINGS.ORDER_OFF_HELP")
                else
                    local yielded = ItemYield(item)
                    if yielded then lines[#lines + 1] = YQB.T("SETTINGS.ORDER_YIELDED_HELP", yielded) end
                end
                Theme:ShowTooltip(self, OrderLabel(item), lines)
            end)
            row.dropdown:HookScript("OnLeave", HideTooltip)
            section.orderRows[item] = row
        end
        section.orderList[index] = row
        local rank = YQB.GetAutomationRank(item)
        local quest = YQB.IsAutomationQuestItem(item)
        local options = {}
        if not quest then options[1] = { value = 0, label = default } end
        for value = 1, rank and #order or #order + 1 do options[#options + 1] = { value = value, label = tostring(value) } end
        row.dropdown:SetWidth(dropdownWidth)
        row.dropdown:SetOptions(options)
        row.dropdown:SetValue(rank or 0)
        local enabled = YQB.IsAutomationItemEnabled(item)
        local yielded = enabled and ItemYield(item) or nil
        row.enabled, row.rank, row.yielded = enabled, rank, yielded
        local text = OrderLabel(item)
        if not enabled then
            text = YQB.T("SETTINGS.ORDER_ITEM_OFF", text)
        elseif yielded then
            text = YQB.T("SETTINGS.ORDER_ITEM_YIELDED", text, yielded)
        end
        row.label:SetText(text)
        local color = (enabled and not yielded) and (rank and Theme.Colors.text or Theme.Colors.muted) or Theme.Colors.muted
        row.label:SetTextColor(color[1], color[2], color[3], color[4] or 1)
        local column = math.floor((index - 1) / perColumn)
        local x = SECTION_INSET + column * (columnWidth + Theme.Space.sm)
        local y = top + ((index - 1) % perColumn) * rowHeight
        row.dropdown:ClearAllPoints()
        row.dropdown:SetPoint("TOPLEFT", section, "TOPLEFT", x, -y)
        local restWidth = math.max(1, slotWidth - dropdownWidth - Theme.Space.sm)
        if row.toggle then
            -- The quest switch is the row's own checkbox; its label greys
            -- with the switch like the service labels.
            row.toggle:SetChecked(enabled)
            row.toggle.label:SetWordWrap(false)
            row.toggle:SetHeight(Theme.Size.standard)
            row.toggle:ClearAllPoints()
            row.toggle:SetPoint("TOPLEFT", section, "TOPLEFT", x + dropdownWidth + Theme.Space.sm, -y)
            row.toggle:SetWidth(restWidth)
            row.toggle:Show()
        else
            row.label:ClearAllPoints()
            row.label:SetPoint("TOPLEFT", section, "TOPLEFT", x + dropdownWidth + Theme.Space.sm,
                -y - math.floor((Theme.Size.standard - Theme.Font.body) / 2))
            row.label:SetWidth(restWidth)
        end
        row.dropdown:Show(); row.label:Show()
    end
    section.orderColumns = columns
    return top + perColumn * rowHeight
end

function YQB.LayoutAutomationSection(panel, context, width, y)
    local section = Section(panel, context, "automationSection", "SETTINGS.AUTOMATION", width, y)
    local top = LayoutAutomationOrder(section, panel, context, width, SECTION_TOP)
    -- Third-party yield lines appear only when a known addon is active.
    local yield = YQB.AutoQuest and YQB.AutoQuest.GetYield() or nil
    local dialogueYield = YQB.AutoQuest and YQB.AutoQuest.GetDialogueYield() or nil
    local yieldLines = {}
    if yield then yieldLines[#yieldLines + 1] = YQB.T("SETTINGS.AUTOMATION_YIELD", yield) end
    if dialogueYield then yieldLines[#yieldLines + 1] = YQB.T("SETTINGS.DIALOGUE_YIELD", dialogueYield) end
    top = LayoutNote(section, context, "yieldText", table.concat(yieldLines, "\n"), Theme.Colors.warning, top)
    top = LayoutNote(section, context, "note", YQB.T("SETTINGS.AUTOMATION_NOTE"), nil, top)
    return FinishSection(section, top)
end

function YQB.LayoutPanelSection(panel, context, width, y)
    local section = Section(panel, context, "panelSection", "SETTINGS.PANEL", width, y)
    local label = section.label or context.createText(section, Theme.Font.body, Theme.Colors.text, "LEFT")
    section.label = label
    label:SetText(YQB.T("SETTINGS.PANEL_DEFAULT"))
    local labelWidth = math.ceil(Theme:MeasureText(Theme.Font.body, YQB.T("SETTINGS.PANEL_DEFAULT")))
    local options = {}
    local dropdownWidth = 160
    for index, option in ipairs(YQB.PanelDefaultOptions) do
        options[index] = { value = option.value, label = YQB.T(option.label) }
        dropdownWidth = math.max(dropdownWidth, math.ceil(Theme:MeasureText(Theme.Font.body, options[index].label)) + 40)
    end
    local dropdown = section.dropdown
    if not dropdown then
        dropdown = Theme:CreateDropdown(section, dropdownWidth, options)
        dropdown.onValueChanged = function(value)
            YQB.SetPanelDefaultState(value)
        end
        section.dropdown = dropdown
    else
        dropdown:SetWidth(dropdownWidth)
        dropdown:SetOptions(options)
    end
    dropdown:SetValue(YQB.GetPanelSettings().defaultState)
    local innerWidth = width - SECTION_INSET * 2
    local stacked = labelWidth + Theme.Space.sm + dropdownWidth > innerWidth
    label:ClearAllPoints(); dropdown:ClearAllPoints()
    local top
    if stacked then
        label:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -SECTION_TOP)
        label:SetWidth(innerWidth)
        dropdown:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -SECTION_TOP - Theme.Size.standard - Theme.Space.xxs)
        top = SECTION_TOP + Theme.Size.standard * 2 + Theme.Space.xxs
    else
        label:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -SECTION_TOP - math.floor((Theme.Size.standard - Theme.Font.body) / 2))
        label:SetWidth(labelWidth)
        dropdown:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET + labelWidth + Theme.Space.sm, -SECTION_TOP)
        top = SECTION_TOP + Theme.Size.standard
    end
    label:Show(); dropdown:Show()

    local filter = section.hideCompleted or YQB.NPCPanel.CreateCompletedFilter(section)
    section.hideCompleted = filter
    filter.label:SetText(YQB.T("NPC.HIDE_COMPLETED"))
    filter:SetChecked(YQB.GetPanelSettings().hideCompleted)
    top = top + Theme.Space.xs
    filter:ClearAllPoints()
    filter:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -top)
    filter:SetWidth(innerWidth)
    filter:Show()
    return FinishSection(section, top + filter:GetHeight())
end

-- Compatibility status: MoP only (the target that knows third-party
-- automation adapters).  Content unchanged.
function YQB.LayoutAdapterSection(panel, context, width, y)
    local section = Section(panel, context, "adapterSection", "SETTINGS.ADAPTER_STATUS", width, y)
    local lines = {}
    for _, adapter in ipairs(YQB.GetAutomationAdapters()) do
        if adapter.loaded then
            local status
            if adapter.continuationStatus == "incompatible" then
                status = YQB.T("SETTINGS.ADAPTER_INCOMPATIBLE")
            elseif adapter.continuationVerified then
                status = YQB.T("SETTINGS.ADAPTER_SUPPORTED")
            else
                status = YQB.T("SETTINGS.ADAPTER_UNVERIFIED")
            end
            lines[#lines + 1] = YQB.T("SETTINGS.ADAPTER_LINE", adapter.label, adapter.version and (" " .. adapter.version) or "", status)
        end
    end
    local top = LayoutNote(section, context, "text", #lines > 0 and table.concat(lines, "\n") or YQB.T("SETTINGS.NO_ADAPTERS"),
        nil, SECTION_TOP)
    return FinishSection(section, top)
end

-- Data & cache (AGENTS: destructive actions at the end of 数据与缓存, with a
-- confirmation): clears the NPC quest catalog and every character's
-- completion records (plan §3.2).  Block rules are kept.
local CLEAR_POPUP = "YIBO_NPC_INTERACT_CLEAR_CATALOG"

local function ClearCatalogConfirmed()
    YQB.NPCCatalog.Clear()
    Core:Print(YQB.T("SETTINGS.CLEAR_CATALOG_DONE"))
end

function YQB.ConfirmClearCatalog()
    if type(StaticPopupDialogs) == "table" and Core.Client and Core.Client.ShowPopup then
        StaticPopupDialogs[CLEAR_POPUP] = StaticPopupDialogs[CLEAR_POPUP] or Core.Locale:Bind(function() return {
            text = "%s", button1 = YQB.T("SETTINGS.CLEAR_CATALOG_ACCEPT"), button2 = YQB.T("SETTINGS.CANCEL"),
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3, showAlert = true,
            OnAccept = ClearCatalogConfirmed,
        } end)
        Core.Client:ShowPopup(CLEAR_POPUP, YQB.T("SETTINGS.CLEAR_CATALOG_CONFIRM"))
        return true
    end
    -- No confirmation dialog available: do nothing rather than clear unasked.
    return false
end

-- Separate danger action (plan §3.4): clears every NPC's saved automatic
-- choice; the quest records and block rules are kept.
local CLEAR_CHOICES_POPUP = "YIBO_NPC_INTERACT_CLEAR_CHOICES"

local function ClearChoicesConfirmed()
    YQB.NPCChoices.ClearAll()
    Core:Print(YQB.T("SETTINGS.CLEAR_CHOICES_DONE"))
end

function YQB.ConfirmClearChoices()
    if type(StaticPopupDialogs) == "table" and Core.Client and Core.Client.ShowPopup then
        StaticPopupDialogs[CLEAR_CHOICES_POPUP] = StaticPopupDialogs[CLEAR_CHOICES_POPUP] or Core.Locale:Bind(function() return {
            text = "%s", button1 = YQB.T("SETTINGS.CLEAR_CATALOG_ACCEPT"), button2 = YQB.T("SETTINGS.CANCEL"),
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3, showAlert = true,
            OnAccept = ClearChoicesConfirmed,
        } end)
        Core.Client:ShowPopup(CLEAR_CHOICES_POPUP, YQB.T("SETTINGS.CLEAR_CHOICES_CONFIRM"))
        return true
    end
    return false
end

local function PlaceDangerButton(section, context, width, top, field, labelKey, tooltipKey, onClick)
    local label = YQB.T(labelKey)
    local buttonWidth = math.min(width - SECTION_INSET * 2, math.max(160, math.ceil(Theme:MeasureText(Theme.Font.body, label)) + Theme.Space.xl))
    local button = section[field]
    if not button then
        button = context.createButton(section, buttonWidth, label, "danger")
        button:SetScript("OnClick", onClick)
        button:HookScript("OnEnter", function(self) Theme:ShowTooltip(self, YQB.T(labelKey), { YQB.T(tooltipKey) }) end)
        button:HookScript("OnLeave", HideTooltip)
        section[field] = button
    end
    button:SetWidth(buttonWidth)
    if button.label then button.label:SetText(label) end
    button:ClearAllPoints(); button:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET, -top)
    button:Show()
    return buttonWidth
end

function YQB.LayoutDataSection(panel, context, width, y)
    local section = Section(panel, context, "dataSection", "SETTINGS.DATA_AND_CACHE", width, y)
    local top = LayoutNote(section, context, "note", YQB.T("SETTINGS.DATA_NOTE"), nil, SECTION_TOP)
    local first = PlaceDangerButton(section, context, width, top, "clearButton", "SETTINGS.CLEAR_CATALOG",
        "SETTINGS.CLEAR_CATALOG_HELP", function() YQB.ConfirmClearCatalog() end)
    local secondLabel = YQB.T("SETTINGS.CLEAR_CHOICES")
    local secondWidth = math.max(160, math.ceil(Theme:MeasureText(Theme.Font.body, secondLabel)) + Theme.Space.xl)
    -- Side by side when both fit, otherwise stacked.
    local sideBySide = first + Theme.Space.sm + secondWidth <= width - SECTION_INSET * 2
    local secondTop = sideBySide and top or top + Theme.Size.standard + Theme.Space.xs
    PlaceDangerButton(section, context, width, secondTop, "clearChoicesButton", "SETTINGS.CLEAR_CHOICES",
        "SETTINGS.CLEAR_CHOICES_HELP", function() YQB.ConfirmClearChoices() end)
    if sideBySide then
        section.clearChoicesButton:ClearAllPoints()
        section.clearChoicesButton:SetPoint("TOPLEFT", section, "TOPLEFT", SECTION_INSET + first + Theme.Space.sm, -top)
    end
    return FinishSection(section, secondTop + Theme.Size.standard)
end

function YQB.CreateSettingsPanel(parent, context)
    local panel = parent.yqbSettings or CreateFrame("Frame", nil, parent)
    parent.yqbSettings = panel
    local width = parent:GetWidth()
    panel:ClearAllPoints(); panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0); panel:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    panel:SetWidth(width); panel:Show()
    panel.refreshProcessing = context.refreshPage

    local y = 0
    y = y + YQB.LayoutBlockingSection(panel, context, width, y)
    y = y + YQB.LayoutAutomationSection(panel, context, width, y)
    y = y + YQB.LayoutPanelSection(panel, context, width, y)
    local order = { "blockingSection", "automationSection", "panelSection" }
    if YQB.GetAutomationAdapters then
        y = y + YQB.LayoutAdapterSection(panel, context, width, y)
        order[#order + 1] = "adapterSection"
    elseif panel.adapterSection then
        panel.adapterSection:Hide()
    end
    y = y + YQB.LayoutDataSection(panel, context, width, y)
    order[#order + 1] = "dataSection"
    -- Section order, kept for specs and in-game inspection.
    panel.sectionOrder = order
    panel:SetHeight(y)

    -- Diagnostics are retained as bounded support data, but clearing them is
    -- not a player-facing action: it neither fixes quest rules nor improves
    -- normal operation.  Keep this workbench focused on meaningful controls.
    return y
end
