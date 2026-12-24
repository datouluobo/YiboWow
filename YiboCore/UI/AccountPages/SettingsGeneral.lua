-- Core settings pages: 常规, 窗口 and 信息条 (settings-workbench:2).
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local AddText = Helpers.AddText
local Settings = Helpers.Settings
local Kit = AccountView._settingsKit

Kit.pages = Kit.pages or {}

---------------------------------------------------------------------------
-- 常规
---------------------------------------------------------------------------
local function ItemActionsSection(form)
    -- Only meaningful while some item operation exists (Action Center or a
    -- floating-display reading provider; `addon-availability:1`). The page
    -- re-renders when either kind of provider registers.
    local actions = Core.BusinessItemActions
    if not actions:IsAvailable() then return end
    form:Heading(Core:Text("ITEM_ACTIONS.SETTINGS_HEADING"), "itemActions")
    local options = actions:GetOptions()
    local modes = {
        { value = "menu", label = Core:Text("ITEM_ACTIONS.SETTINGS_MODE_MENU") },
        { value = "middle", label = Core:Text("CORE.MIDDLE_CLICK_443") },
        { value = "ctrlLeft", label = Core:Text("CORE.CTRL_CLICK_444") },
    }
    if options.mode == "custom" then
        modes[#modes + 1] = { value = "custom", label = Core:Text("CORE.PREVIOUS_CUSTOM_GESTURE") .. actions:GestureLabel() }
    end
    local function Apply(change)
        local ok, err = actions:SetOptions(change)
        if not ok then Core:Print(err) end
    end
    form:Dropdown(Core:Text("ITEM_ACTIONS.SETTINGS_MODE"), options.mode, modes, function(value) Apply({ mode = value }) end,
        { key = "itemActions.mode" })
    if Core.Addons:IsFeatureAvailable("action-center") then
        form:Dropdown(Core:Text("CORE.ADDED_TARGET_MARK"), options.markerStyle, {
            { value = "corner", label = Core:Text("CORE.GOLD_CORNER_AT_BOTTOM_LEFT") },
            { value = "dot", label = Core:Text("CORE.TEAL_DOT_AT_BOTTOM_LEFT") },
        }, function(value) Apply({ markerStyle = value }) end, { key = "itemActions.marker" })
    end
    form:Note(Core:Text("ITEM_ACTIONS.SETTINGS_NOTE"))
end

local function RestoreGeneralDefaults()
    local settings = Settings()
    Theme:SelectPalette("follow")
    settings.entry.previewPageID = "overview"
    settings.entry.showPreviewWhileMainWindowOpen = false
    local friends = Core._private and Core._private.friendPresenceUI
    if friends then friends:SetEnabled(true) end
    if Core.BusinessItemActions:IsAvailable() then
        local ok, err = Core.BusinessItemActions:SetOptions({ mode = "middle", markerStyle = "corner" })
        if not ok then Core:Print(err) end
    end
end

Kit.pages.general = {
    titleKey = "SETTINGS.NAV_GENERAL",
    Render = function(form)
        local settings = Settings()
        local previewOptions = {}
        for _, page in ipairs(AccountView:GetPreviewPageOptions()) do
            previewOptions[#previewOptions + 1] = { value = page.id, label = page.title }
        end
        local languageLabel, hoverLabel = Core:Text("LANGUAGE.TITLE"), Core:Text("SETTINGS.CORE_HOVER_PAGE")
        local function Language(section)
            section:LabelWidth({ languageLabel }, 140)
            section:Heading(Core:Text("SETTINGS.SECTION_LANGUAGE"), "language")
            section:Dropdown(languageLabel, Core.Locale:GetPreference(), {
                { value = "auto", label = Core:Text("LANGUAGE.AUTO") },
                { value = "zh", label = Core:Text("LANGUAGE.CHINESE") },
                { value = "en", label = Core:Text("LANGUAGE.ENGLISH") },
            }, function(value) Core.Locale:SetPreference(value) end, { key = "language" })
            if Core.Locale:IsReloadPending() then
                section:Note(Core:Text("LANGUAGE.PENDING"), COLORS.warning)
                section:Buttons({ { label = Core:Text("LANGUAGE.RELOAD"), kind = "primary", onClick = function() ReloadUI() end, key = "reload" } })
            elseif Core.Locale:GetPreference() == "auto" then
                section:Note(Core:Text("LANGUAGE.ACTIVE", Core:Text(Core.Locale:GetLanguage() == "zh" and "LANGUAGE.CHINESE" or "LANGUAGE.ENGLISH")))
            end
            section:Note(Core:Text("LANGUAGE.DESCRIPTION"))
            local palettes = Theme:PaletteOptions()
            if palettes then
                section:Heading(Core:Text("THEME.WINDOWS"), "windowTheme")
                section:Dropdown(Core:Text("THEME.PALETTE"), Theme:GetSelection(), palettes,
                    function(id) Theme:SelectPalette(id) end, { key = "windowTheme.choice" })
            end
        end
        local function Hover(section)
            section:LabelWidth({ hoverLabel }, 140)
            section:Heading(Core:Text("SETTINGS.SECTION_HOVER"), "hover")
            section:Check(Core:Text("ENTRY.HOVER_MAIN"), settings.entry.showPreviewWhileMainWindowOpen,
                function(value) settings.entry.showPreviewWhileMainWindowOpen = value end, { key = "entry.showPreviewWhileMainWindowOpen" })
            section:Dropdown(hoverLabel, AccountView:GetPreviewPage().id, previewOptions,
                function(pageID) settings.entry.previewPageID = pageID end, { key = "entry.previewPageID" })
            section:Note(Core:Text("SETTINGS.CORE_HOVER_PAGE_NOTE"))
        end
        -- Friend presence is optional per target/client; omit the switch when absent.
        local friends = Core._private and Core._private.friendPresenceUI
        local function Integrations(section)
            section:Heading(Core:Text("SETTINGS.SECTION_INTEGRATIONS"), "integrations")
            section:Check(Core:Text("FRIENDS.SHOW_PRESENCE"), friends:IsEnabled(), function(value) friends:SetEnabled(value) end,
                { key = "showFriendPresence" })
            -- Another addon may draw its own friends list over Blizzard's
            -- cards; the switch then has nothing visible to label.
            if friends:IsEnabled() and friends.GetDisplayStatus and friends:GetDisplayStatus() == "covered" then
                section:Note(Core:Text("FRIENDS.PRESENCE_COVERED"), COLORS.warning).settingKey = "showFriendPresence.covered"
            end
        end
        local actionCenter = Core.BusinessItemActions:IsAvailable() and ItemActionsSection or nil
        -- Measured column minimum: the widest label, its dropdown and a
        -- readable note width; a narrower pane stacks the sections.
        local labelWidest = math.max(Kit:Measure(languageLabel, Theme.Font.assist), Kit:Measure(hoverLabel, Theme.Font.assist),
            Kit:Measure(Core:Text("ITEM_ACTIONS.SETTINGS_MODE"), Theme.Font.assist), Kit:Measure(Core:Text("CORE.ADDED_TARGET_MARK"), Theme.Font.assist))
        local minWidth = math.max(280, labelWidest + Kit.LABEL_GAP + 180,
            Kit:Measure(Core:Text("ENTRY.HOVER_MAIN")) + 32, Kit:Measure(Core:Text("FRIENDS.SHOW_PRESENCE")) + 32)
        form:Sections(minWidth, { Language, Hover })
        form:Sections(minWidth, { friends and Integrations or false, actionCenter or false })

        form:Space(Theme.Space.sm)
        form:Buttons({ { label = Core:Text("SETTINGS.RESTORE_DEFAULTS"), onClick = function()
            RestoreGeneralDefaults(); AccountView:RefreshPage()
        end, key = "general.reset" } })
        form:Note(Core:Text("SETTINGS.GENERAL_RESET_NOTE"))
    end,
}

---------------------------------------------------------------------------
-- 窗口
---------------------------------------------------------------------------
Kit:RegisterKind("window-dimension", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = AddText(row, "GameFontNormalSmall", nil, COLORS.muted)
    row.input = Theme:CreateInput(row, { width = 80, maxLetters = 5, numeric = true })
    row.input:SetHeight(Theme.Size.standard)
    row.unit = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    return row
end)

Kit.pages.window = {
    titleKey = "SETTINGS.NAV_WINDOW",
    Render = function(form)
        local size = AccountView:GetWindowSizeSettings()
        local combat = Core.Client:IsInCombat()
        local status
        local labels = { Core:Text("CORE.WINDOW_WIDTH"), Core:Text("CORE.WINDOW_HEIGHT") }
        local labelWidth = 0
        for _, label in ipairs(labels) do labelWidth = math.max(labelWidth, Kit:Measure(label, Theme.Font.assist)) end
        labelWidth = labelWidth + Kit.LABEL_GAP
        local outer = form
        local function SizeSection(section)
        form = section
        form:Heading(Core:Text("SETTINGS.SECTION_WINDOW_SIZE"), "size")
        local function Dimension(axis, label)
            local row = form:Take("window-dimension")
            row.label:ClearAllPoints(); row.label:SetPoint("LEFT", 0, 0); row.label:SetWidth(labelWidth - Kit.LABEL_GAP)
            row.label:SetText(label)
            local input = row.input
            input:ClearAllPoints(); input:SetPoint("LEFT", labelWidth, 0)
            input:SetEnabled(not combat); input:SetAlpha(combat and 0.55 or 1)
            if not input:HasFocus() then input:SetValue(size[axis]) end
            row.unit:ClearAllPoints(); row.unit:SetPoint("LEFT", input, "RIGHT", Kit.GAP, 0)
            row.unit:SetText(Core:Text("SETTINGS.PIXELS"))
            row.settingKey = "window." .. axis
            input:SetScript("OnEditFocusLost", function(control) control:SetValue(size[axis]) end)
            input:SetScript("OnEscapePressed", function(control) control:ClearFocus() end)
            input:SetScript("OnEnterPressed", function(control)
                local draft = control:GetText()
                control:ClearFocus()
                local applied, lower, upper = AccountView:SetWindowDimension(axis, draft)
                if not applied and lower and status then
                    status:SetText(Core:Text("CORE.WINDOW_SIZE_RANGE", lower, upper))
                    status:SetTextColor(unpack(COLORS.danger))
                end
            end)
            form:At(row, 0, form.y, form.width, Kit.ROW)
            form:Advance(Kit.ROW)
        end
        Dimension("width", labels[1])
        Dimension("height", labels[2])
        form:Check(Core:Text("CORE.WINDOW_LOCK_ASPECT"), size.ratio ~= nil, function(locked)
            AccountView:SetWindowAspectLocked(locked)
        end, { disabled = combat, key = "window.ratio" })
        status = form:Note(Core:Text("CORE.WINDOW_SIZE_LIMIT", size.maxWidth, size.maxHeight))
        if size.width ~= size.preferredWidth or size.height ~= size.preferredHeight then
            form:Note(Core:Text("CORE.WINDOW_SIZE_PREFERRED", size.preferredWidth, size.preferredHeight))
        end
        end
        local function ResetSection(section)
            section:Heading(Core:Text("SETTINGS.SECTION_WINDOW_RESET"), "reset")
            section:Buttons({
                { label = Core:Text("CORE.WINDOW_RESTORE_SIZE"), disabled = combat, onClick = function() AccountView:ResetWindowSize() end, key = "window.resetSize" },
                { label = Core:Text("CORE.RESET_WINDOW_POSITION"), disabled = combat, onClick = function() AccountView:ResetWindowLayout() end, key = "window.resetPosition" },
            })
            if combat then section:Note(Core:Text("SETTINGS.WINDOW_COMBAT"), COLORS.warning) end
        end
        -- Size inputs are short (label + 80 px input + unit); the reset
        -- buttons sit beside them when both sections keep their measured width.
        local buttonsWidth = Kit:Measure(Core:Text("CORE.WINDOW_RESTORE_SIZE")) + Kit:Measure(Core:Text("CORE.RESET_WINDOW_POSITION")) + 56 + Kit.GAP
        local sizeWidth = math.max(labelWidth + 80 + Kit.GAP + Kit:Measure(Core:Text("SETTINGS.PIXELS"), Theme.Font.assist),
            Kit:Measure(Core:Text("CORE.WINDOW_LOCK_ASPECT")) + 32)
        outer:Sections(math.max(260, sizeWidth, buttonsWidth), { SizeSection, ResetSection })
        form = outer
    end,
}

---------------------------------------------------------------------------
-- 信息条
---------------------------------------------------------------------------
Kit.pages.bar = {
    titleKey = "SETTINGS.NAV_BAR",
    Render = function(form, parent)
        local bar = Core.Entry:GetBuiltinBarSettings()
        local off = not bar.enabled
        form:Check(Core:Text("ENTRY.BAR_ENABLED"), bar.enabled, function(value) Core.Entry:SetBuiltinBarEnabled(value) end,
            { key = "bar.enabled" })
        if off then form:Note(Core:Text("ENTRY.BAR_DISABLED_HINT"), COLORS.warning) end

        form:Heading(Core:Text("ENTRY.BAR_APPEARANCE"), "appearance")
        local function Option(label, key)
            return { label = label, checked = bar[key], disabled = off, key = "bar." .. key,
                onChange = function(value) Core.Entry:SetBuiltinBarOption(key, value) end }
        end
        form:Checks({
            Option(Core:Text("ENTRY.BAR_LOCKED"), "locked"),
            Option(Core:Text("ENTRY.BAR_NAMES"), "showNames"),
            Option(Core:Text("ENTRY.BAR_BORDER"), "showBorder"),
        })
        local sizes, spaces, alphas, backgrounds = {}, {}, {}, {}
        for _, n in ipairs({ 16, 20, 24, 28, 32, 40, 48 }) do sizes[#sizes + 1] = { value = n, label = tostring(n) } end
        for _, n in ipairs({ 0, 2, 4, 6, 8, 12, 16, 20 }) do spaces[#spaces + 1] = { value = n, label = tostring(n) } end
        for _, n in ipairs({ 0, 0.25, 0.5, 0.75, 0.95, 1 }) do alphas[#alphas + 1] = { value = n, label = tostring(math.floor(n * 100 + 0.5)) .. "%" } end
        for _, item in ipairs({ { "theme", "ENTRY.COLOR_THEME" }, { "black", "ENTRY.COLOR_BLACK" }, { "charcoal", "ENTRY.COLOR_CHARCOAL" },
            { "navy", "ENTRY.COLOR_NAVY" }, { "forest", "ENTRY.COLOR_FOREST" } }) do
            backgrounds[#backgrounds + 1] = { value = item[1], label = Core:Text(item[2]) }
        end
        local dropdowns = {
            { Core:Text("ENTRY.BAR_SIZE"), "iconSize", sizes },
            { Core:Text("ENTRY.BAR_SPACING"), "spacing", spaces },
            { Core:Text("ENTRY.BAR_BACKGROUND"), "background", backgrounds },
            { Core:Text("ENTRY.BAR_OPACITY"), "backgroundAlpha", alphas },
        }
        local labels = {}
        for _, item in ipairs(dropdowns) do labels[#labels + 1] = item[1] end
        -- Two label/dropdown columns when both halves keep a usable control.
        local gap = Theme.Space.md
        local half = math.floor((form.width - gap) / 2)
        local columns = { form }
        -- Each column aligns its own labels; values are short (sizes,
        -- percentages, five colours), so 110 px holds the control.
        local left, right = form:Sub(0, half), form:Sub(half + gap, half)
        if left:LabelWidth({ labels[1], labels[3] }, 110) and right:LabelWidth({ labels[2], labels[4] }, 110) then
            columns = { left, right }
        else
            form:LabelWidth(labels, 140)
        end
        for index, item in ipairs(dropdowns) do
            local key = item[2]
            local target = columns[#columns == 2 and ((index - 1) % 2 + 1) or 1]
            target:Dropdown(item[1], bar[key], item[3], function(value) Core.Entry:SetBuiltinBarOption(key, value) end,
                { disabled = off, key = "bar." .. key, maxWidth = 200 })
        end
        if #columns == 2 then form:Join(columns[1], columns[2]) end
        form:Buttons({ { label = Core:Text("ENTRY.BAR_RESET"), disabled = off, onClick = function()
            Core.Entry:SetBuiltinBarPosition("TOP", "TOP", 0, -16); AccountView:RefreshPage()
        end, key = "bar.resetPosition" } })

        form:Heading(Core:Text("ENTRY.BAR_ORDER"), "order")
        local entries = Core.Entry:GetBuiltinBarEntries()
        if #entries == 0 then
            form:Note(Core:Text("ENTRY.BAR_EMPTY"))
            return
        end
        local current
        for index, entry in ipairs(entries) do if entry.id == parent.orderEntryID then current = index end end
        if not current then current = 1; parent.orderEntryID = entries[1].id end
        -- Move/reset buttons sit beside the list when both fit, else below it.
        local buttonWidth = 0
        for _, key in ipairs({ "ENTRY.ORDER_PREVIOUS", "ENTRY.ORDER_NEXT", "ENTRY.ORDER_RESET" }) do
            buttonWidth = math.max(buttonWidth, Kit:Measure(Core:Text(key)) + 28)
        end
        local listWidth = math.min(form.width, 300)
        local beside = listWidth + Theme.Space.md + buttonWidth <= form.width
        if not beside then listWidth = math.min(form.width, 360) end
        local listTop = form.y
        local list = beside and form:Sub(0, listWidth) or form
        local listForm = form
        form = list
        for index, entry in ipairs(entries) do
            local row = form:Take("list-row")
            local selected = index == current
            row.number:ClearAllPoints(); row.number:SetPoint("LEFT", 6, 0); row.number:SetWidth(24); row.number:SetText(index .. ".")
            row.name:ClearAllPoints(); row.name:SetPoint("LEFT", 36, 0); row.name:SetPoint("RIGHT", -8, 0)
            row.name:SetText(entry.text or entry.id)
            row.name:SetTextColor(unpack(selected and COLORS.accent or COLORS.text))
            row.meta:SetText("")
            row.marker:SetShown(selected)
            row:SetBackdropColor(unpack(selected and COLORS.selected or { 0, 0, 0, 0 }))
            row:SetAlpha(off and 0.6 or 1)
            row.entryID = entry.id
            row.settingKey = "bar.order:" .. entry.id
            row:SetScript("OnClick", function(control) parent.orderEntryID = control.entryID; AccountView:RefreshPage() end)
            form:At(row, 0, form.y, listWidth, Kit.LIST_ROW)
            form:Advance(Kit.LIST_ROW, 2)
        end
        form = listForm
        local function Move(direction)
            Core.Entry:MoveBuiltinBarEntry(parent.orderEntryID, direction); AccountView:RefreshPage()
        end
        local buttons = {
            { label = Core:Text("ENTRY.ORDER_PREVIOUS"), disabled = off or current <= 1, onClick = function() Move(-1) end, key = "bar.moveUp" },
            { label = Core:Text("ENTRY.ORDER_NEXT"), disabled = off or current >= #entries, onClick = function() Move(1) end, key = "bar.moveDown" },
            { label = Core:Text("ENTRY.ORDER_RESET"), disabled = off, onClick = function() Core.Entry:ResetBuiltinBarOrder(); AccountView:RefreshPage() end, key = "bar.resetOrder" },
        }
        if beside then
            -- A vertical column of equal-width buttons to the right of the
            -- list; the drag hint stays under the list it describes.
            list:Note(Core:Text("ENTRY.BAR_ORDER_HINT"))
            local column = form:Sub(listWidth + Theme.Space.md, buttonWidth)
            column.y = listTop
            for _, item in ipairs(buttons) do item.minWidth = buttonWidth; column:Buttons({ item }) end
            form:Join(list, column)
        else
            form:Space(Theme.Space.xxs)
            form:Buttons(buttons)
            form:Note(Core:Text("ENTRY.BAR_ORDER_HINT"))
        end
    end,
}
