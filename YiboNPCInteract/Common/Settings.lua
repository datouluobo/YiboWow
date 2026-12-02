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
-- Every option is a `runtime` switch except reportChat (`filters`); setting
-- keys and behaviour are unchanged.
local SECTION_INSET, SECTION_TOP = 14, 42

YQB.BlockingOptions = {
    { key = "autoReject", label = "SETTINGS.AUTO_REJECT", tooltip = "SETTINGS.AUTO_REJECT_TOOLTIP" },
    { key = "autoAbandon", label = "SETTINGS.AUTO_ABANDON", tooltip = "SETTINGS.AUTO_ABANDON_TOOLTIP" },
    { key = "reportChat", label = "SETTINGS.REPORT_CHAT", tooltip = "SETTINGS.REPORT_CHAT_TOOLTIP", filter = true },
}

-- NPC automation (plan §3, C8/C12): three independent account-wide switches;
-- 服务直达 is on by default, the quest switches off.
YQB.AutomationOptions = {
    { key = "autoAccept", label = "SETTINGS.AUTO_ACCEPT", tooltip = "SETTINGS.AUTOMATION_HELP" },
    { key = "autoTurnIn", label = "SETTINGS.AUTO_TURN_IN", tooltip = "SETTINGS.AUTOMATION_HELP" },
    { key = "serviceShortcut", label = "SETTINGS.SERVICE_SHORTCUT", tooltip = "SETTINGS.SERVICE_SHORTCUT_HELP" },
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

local function LayoutChecks(section, panel, options, width, top)
    section.checks = section.checks or {}
    local columns, columnWidth = CheckboxColumns(options, width)
    local rowHeight = Theme.Size.standard + Theme.Space.xxs
    local lineHeight = Theme.Font.body + Theme.Space.xxs
    local y = top
    for index, option in ipairs(options) do
        local control = section.checks[index]
        if not control then
            control = Theme:CreateCheckbox(section, YQB.T(option.label))
            control:SetScript("OnClick", function(self)
                local enabled = not self:GetChecked()
                self:SetChecked(enabled)
                SetOption(option, enabled)
                if panel.refreshProcessing then panel.refreshProcessing() end
            end)
            -- Theme's own OnEnter/OnLeave keep the hover accent; the detail
            -- that used to be a paragraph is the tooltip.
            control:HookScript("OnEnter", function(self)
                Theme:ShowTooltip(self, YQB.T(option.label), { TooltipFor(option) })
            end)
            control:HookScript("OnLeave", HideTooltip)
            control.optionKey = option.key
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

function YQB.LayoutAutomationSection(panel, context, width, y)
    local section = Section(panel, context, "automationSection", "SETTINGS.AUTOMATION", width, y)
    local top = LayoutChecks(section, panel, YQB.AutomationOptions, width, SECTION_TOP) + Theme.Space.xxs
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
    return FinishSection(section, top)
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
