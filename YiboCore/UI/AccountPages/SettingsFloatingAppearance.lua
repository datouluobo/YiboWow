-- Core settings page 悬浮框 · 外观 (design §5, §6.7, §7; 2026-12-18).
-- Pick 全局默认 or one frame (item frames, then feed frames such as 行动中心),
-- then every appearance and display-condition control is shown directly:
-- 文字与背景, 布局, 收缩与图标, 显示条件.  Nothing hides behind a checkbox.
--
-- Inheritance: a frame's field without its own value follows the global
-- default; its row is drawn greyed with the inherited value and stays
-- editable.  Changing it saves the frame's own value (row at full strength
-- plus a 重置 button that removes it again).  On 全局默认 the same 重置
-- returns a field to the built-in default.
--
-- Single source of truth: frame appearance goes through
-- Core.FloatingFrames:SetAppearance; global defaults and conditions are
-- written into settings.floatingDisplay and re-rendered through
-- FloatingFrames:InvalidateLayout, so the frame in the world previews every
-- change (the size slider previews while dragging).
--
-- The editor is also public: Core.FloatingSettings:BuildAppearanceEditor
-- (parent, frameID, options) renders the same controls for one frame into a
-- business settings panel (TaskHub 中枢外观), and OpenAppearance(frameID)
-- deep-links here (content page, collapsed widget menu, TaskHub).
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Kit = AccountView._settingsKit
local Page = Kit.floating
local DEFAULTS_ID = Page.DEFAULTS_ID
local INHERITED_ALPHA = 0.6
local PREVIEW_MAX = 64

local function Frames() return Core.FloatingFrames end
local function Display()
    local readings = Core.FloatingReadings
    return readings and readings:Sanitize()
end
local function Refresh() AccountView:RefreshPage() end

---------------------------------------------------------------------------
-- Row kinds: the Kit rows plus a per-field 重置 button
---------------------------------------------------------------------------
local function WithReset(base)
    return function(content)
        local row = Kit.factories[base](content)
        row.reset = Theme:CreateButton(row, 48, "", "secondary")
        row.reset:SetHeight(Kit.ROW)
        row.reset:Hide()
        return row
    end
end
Kit:RegisterKind("fa-check", WithReset("check"))
Kit:RegisterKind("fa-dropdown", WithReset("dropdown"))
Kit:RegisterKind("fa-slider", WithReset("slider"))

-- Collapsed icon preview: label, the icon at the chosen size, its state.
Kit:RegisterKind("fa-icon", function(content)
    local row = CreateFrame("Frame", nil, content)
    row.label = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    row.label:SetWordWrap(false)
    row.frame = CreateFrame("Frame", nil, row, "BackdropTemplate")
    Theme:ApplyPixelBackdrop(row.frame)
    row.frame:SetBackdropColor(unpack(COLORS.bg))
    row.frame:SetBackdropBorderColor(unpack(COLORS.lineSoft))
    row.preview = row.frame:CreateTexture(nil, "ARTWORK")
    row.preview:SetPoint("CENTER", row.frame, "CENTER", 0, 0)
    row.state = Theme:CreateText(row, Theme.Font.assist, COLORS.text, "LEFT")
    row.state:SetWordWrap(true)
    return row
end)

---------------------------------------------------------------------------
-- Field catalogue
---------------------------------------------------------------------------
local function Options(pairsList)
    local options = {}
    for _, item in ipairs(pairsList) do options[#options + 1] = { value = item[1], label = Core:Text(item[2]) } end
    return options
end

-- Numeric choices; a saved value between steps is kept as its own option.
local function NumberOptions(values, current, format)
    local options, seen = {}, false
    for _, value in ipairs(values) do
        if math.abs(value - (current or -1)) < 0.0001 then seen = true; value = current end
        options[#options + 1] = { value = value, label = format(value) }
    end
    if type(current) == "number" and not seen then
        options[#options + 1] = { value = current, label = format(current) }
        table.sort(options, function(left, right) return left.value < right.value end)
    end
    return options
end
local function Percent(value) return tostring(math.floor(value * 100 + 0.5)) .. "%" end
local function Plain(value) return tostring(value) end

local DROPDOWNS = {
    backgroundColor = { "SETTINGS.FLOATING_A_BACKGROUND_COLOR", function() return Options({ { "theme", "ENTRY.COLOR_THEME" },
        { "black", "ENTRY.COLOR_BLACK" }, { "charcoal", "ENTRY.COLOR_CHARCOAL" }, { "navy", "ENTRY.COLOR_NAVY" },
        { "forest", "ENTRY.COLOR_FOREST" } }) end },
    backgroundAlpha = { "SETTINGS.FLOATING_A_BACKGROUND_ALPHA", function(v) return NumberOptions({ 0, 0.25, 0.4, 0.55, 0.7, 0.85, 1 }, v, Percent) end },
    outline = { "SETTINGS.FLOATING_A_OUTLINE", function() return Options({ { "none", "SETTINGS.FLOATING_O_NONE" },
        { "thin", "SETTINGS.FLOATING_O_THIN" }, { "thick", "SETTINGS.FLOATING_O_THICK" } }) end },
    fontScale = { "SETTINGS.FLOATING_A_FONT_SCALE", function(v) return NumberOptions({ 0.8, 0.9, 1, 1.1, 1.2, 1.3, 1.4, 1.5 }, v, Percent) end },
    alpha = { "SETTINGS.FLOATING_A_ALPHA", function(v) return NumberOptions({ 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1 }, v, Percent) end },
    spacing = { "SETTINGS.FLOATING_A_SPACING", function() return Options({ { "standard", "SETTINGS.FLOATING_O_STANDARD" },
        { "compact", "SETTINGS.FLOATING_O_COMPACT" } }) end },
    characterName = { "SETTINGS.FLOATING_A_CHARACTER_NAME", function() return Options({ { "auto", "SETTINGS.FLOATING_O_AUTO" },
        { "always", "SETTINGS.FLOATING_O_ALWAYS" }, { "never", "SETTINGS.FLOATING_O_NEVER" } }) end },
    countMode = { "SETTINGS.FLOATING_A_COUNT_MODE", function() return Options({ { "auto", "SETTINGS.FLOATING_O_AUTO" },
        { "full", "SETTINGS.FLOATING_O_FULL" }, { "short", "SETTINGS.FLOATING_O_SHORT" } }) end },
    progressMode = { "SETTINGS.FLOATING_A_PROGRESS_MODE", function() return Options({ { "fraction", "SETTINGS.FLOATING_O_FRACTION" },
        { "percent", "SETTINGS.FLOATING_O_PERCENT" }, { "current", "SETTINGS.FLOATING_O_CURRENT" } }) end },
    align = { "SETTINGS.FLOATING_A_ALIGN", function() return Options({ { "split", "SETTINGS.FLOATING_O_SPLIT" },
        { "compact", "SETTINGS.FLOATING_O_INLINE" } }) end },
    maxRows = { "SETTINGS.FLOATING_A_MAX_ROWS", function(v) return NumberOptions({ 3, 5, 8, 10, 12, 15, 20, 25, 30 }, v, Plain) end },
    collapseStyle = { "SETTINGS.FLOATING_A_COLLAPSE_STYLE", function() return Options({ { "icon", "SETTINGS.FLOATING_O_ICON" },
        { "dot", "SETTINGS.FLOATING_O_DOT" }, { "bar", "SETTINGS.FLOATING_O_BAR" } }) end },
    badge = { "SETTINGS.FLOATING_A_BADGE", function() return Options({ { "attention", "SETTINGS.FLOATING_O_ATTENTION" },
        { "firstValue", "SETTINGS.FLOATING_O_FIRST_VALUE" }, { "none", "SETTINGS.FLOATING_O_NO_BADGE" } }) end },
    -- Display conditions
    combat = { "SETTINGS.FLOATING_C_COMBAT", function() return Options({ { "show", "SETTINGS.FLOATING_O_SHOW" },
        { "fade", "SETTINGS.FLOATING_O_FADE" }, { "collapse", "SETTINGS.FLOATING_O_COLLAPSE" }, { "hide", "SETTINGS.FLOATING_O_HIDE" } }) end },
    instance = { "SETTINGS.FLOATING_C_INSTANCE", function() return Options({ { "show", "SETTINGS.FLOATING_O_SHOW" },
        { "hide", "SETTINGS.FLOATING_O_HIDE" } }) end },
    petBattle = { "SETTINGS.FLOATING_C_PET_BATTLE", function() return Options({ { "show", "SETTINGS.FLOATING_O_SHOW" },
        { "hide", "SETTINGS.FLOATING_O_HIDE" } }) end },
}
local CHECKS = {
    background = "SETTINGS.FLOATING_A_BACKGROUND", border = "SETTINGS.FLOATING_A_BORDER", shadow = "SETTINGS.FLOATING_A_SHADOW",
    classColor = "SETTINGS.FLOATING_A_CLASS_COLOR", showNotApplicable = "SETTINGS.FLOATING_A_SHOW_NA",
    clickThrough = "SETTINGS.FLOATING_A_CLICK_THROUGH", collapsedMouse = "SETTINGS.FLOATING_A_COLLAPSED_MOUSE",
    badgeFlash = "SETTINGS.FLOATING_A_BADGE_FLASH", restOnly = "SETTINGS.FLOATING_C_REST_ONLY",
    mouseoverFade = "SETTINGS.FLOATING_C_MOUSEOVER_FADE",
}

-- Sections in display order.  `feed` / `item` limit a field to feed frames
-- or to item frames and the global defaults.
local SECTIONS = {
    { id = "text", titleKey = "SETTINGS.FLOATING_SECTION_TEXT", store = "appearance",
        fields = { "background", "border", "shadow", "classColor", "backgroundColor", "backgroundAlpha", "outline", "fontScale", "alpha" } },
    { id = "layout", titleKey = "SETTINGS.FLOATING_SECTION_LAYOUT", store = "appearance",
        fields = { "spacing", "characterName", "countMode", "progressMode", "align", "maxRows", "showNotApplicable", "clickThrough" },
        feed = { maxRows = true, clickThrough = true }, item = { showNotApplicable = true } },
    { id = "collapse", titleKey = "SETTINGS.FLOATING_SECTION_COLLAPSE", store = "appearance",
        fields = { "collapseStyle", "badge", "collapsedMouse", "badgeFlash" } },
    { id = "conditions", titleKey = "SETTINGS.FLOATING_CONDITIONS", store = "conditions",
        fields = { "combat", "instance", "petBattle", "restOnly", "mouseoverFade" } },
}
-- Keys of each store this page manages (collapseSize / collapseIcon have
-- their own controls in 收缩与图标).
local SECTION_KEYS = { collapse = { collapseSize = true, collapseIcon = true } }
for _, section in ipairs(SECTIONS) do
    SECTION_KEYS[section.id] = SECTION_KEYS[section.id] or {}
    for _, key in ipairs(section.fields) do SECTION_KEYS[section.id][key] = true end
end

---------------------------------------------------------------------------
-- Targets, values, inheritance and writes
---------------------------------------------------------------------------
-- Target(display, id) -> { id, defaults = true } | { id, frameID, frame, feed }
local function Target(display, id)
    if id == DEFAULTS_ID then return { id = id, defaults = true } end
    local frame = display and type(id) == "string" and display.frames[id]
    if type(frame) ~= "table" then return nil end
    return { id = id, frameID = id, frame = frame, feed = Page.IsFeed(frame) }
end

local function DefaultsTable(display, store)
    local defaults = type(display.defaults) == "table" and display.defaults or nil
    return defaults and type(defaults[store]) == "table" and defaults[store] or nil
end

local function OwnTable(target, display, store)
    if target.defaults then return DefaultsTable(display, store) end
    return type(target.frame[store]) == "table" and target.frame[store] or nil
end

-- Context: effective values, inherited values and ownership for one target.
local function Context(target, display)
    local FF = Frames()
    local ctx = { target = target, display = display }
    local globalAppearance = FF.NormalizeAppearance(DefaultsTable(display, "appearance"), FF.APPEARANCE_DEFAULTS)
    local globalConditions = FF.NormalizeConditions(DefaultsTable(display, "conditions"), FF.CONDITION_DEFAULTS)
    if target.defaults then
        ctx.values = { appearance = globalAppearance, conditions = globalConditions }
        ctx.base = { appearance = FF.NormalizeAppearance(nil, FF.APPEARANCE_DEFAULTS),
            conditions = FF.NormalizeConditions(nil, FF.CONDITION_DEFAULTS) }
    else
        ctx.values = { appearance = FF:GetAppearance(target.frameID), conditions = FF:GetConditions(target.frameID) }
        if target.frame.templateProvider then
            globalAppearance = FF.NormalizeAppearance(DefaultsTable(display, "appearance"), FF._templateAppearance)
            globalConditions = FF.NormalizeConditions(DefaultsTable(display, "conditions"), FF._templateConditions)
        end
        ctx.base = { appearance = globalAppearance, conditions = globalConditions }
    end
    function ctx.Own(store, key)
        local own = OwnTable(target, display, store)
        return own ~= nil and own[key] ~= nil
    end
    function ctx.Inherited(store, key) return not target.defaults and not ctx.Own(store, key) end
    return ctx
end
Page.AppearanceContext = Context

local function Invalidate(target)
    local FF = Frames()
    if FF then FF:InvalidateLayout(target.frameID) end
end

-- Write(target, display, store, key, value): value nil removes the own value.
local function Write(target, display, store, key, value)
    if store == "appearance" and not target.defaults then
        return Frames():SetAppearance(target.frameID, key, value)
    end
    local owner
    if target.defaults then
        if type(display.defaults) ~= "table" then display.defaults = {} end
        owner = display.defaults
    else
        owner = target.frame
    end
    local own = type(owner[store]) == "table" and owner[store] or {}
    own[key] = value
    owner[store] = next(own) ~= nil and own or nil
    Invalidate(target)
    return value
end
Page.WriteAppearanceField = Write

-- Removes every own value of one section (or of the whole store).
local function ResetKeys(target, display, store, keys)
    local own = OwnTable(target, display, store)
    if not own then return end
    for key in pairs(keys or own) do
        if keys == nil or keys[key] then own[key] = nil end
    end
    local owner = target.defaults and display.defaults or target.frame
    if next(own) == nil then owner[store] = nil end
    Invalidate(target)
end

local function AnyOwn(target, display, store, keys)
    local own = OwnTable(target, display, store)
    if not own then return false end
    for key in pairs(own) do if keys == nil or keys[key] then return true end end
    return false
end

---------------------------------------------------------------------------
-- Field rendering
---------------------------------------------------------------------------
local function ResetWidth()
    return Kit:Measure(Core:Text("SETTINGS.FLOATING_RESET_FIELD")) + 20
end

local function OptionLabel(options, value)
    for _, option in ipairs(options) do if option.value == value then return option.label end end
    return tostring(value)
end

local function OnOff(value) return Core:Text(value and "SETTINGS.FLOATING_ON" or "SETTINGS.FLOATING_OFF") end

-- Inherited fields are greyed (still editable); own values get 重置.
local function Decorate(form, row, anchor, ctx, store, key, baseText)
    local own = ctx.Own(store, key)
    local inherited = ctx.Inherited(store, key)
    local reset = row.reset
    reset:ClearAllPoints()
    reset:SetPoint("LEFT", anchor, "RIGHT", Kit.GAP, 0)
    reset:SetSize(ctx.resetWidth, Kit.ROW)
    reset:SetText(Core:Text("SETTINGS.FLOATING_RESET_FIELD"))
    reset:SetShown(own)
    reset.settingKey = row.settingKey and (row.settingKey .. ".reset") or nil
    Theme:BindTooltip(reset, Core:Text(ctx.target.defaults and "SETTINGS.FLOATING_RESET_BUILTIN_HINT" or "SETTINGS.FLOATING_RESET_FIELD_HINT"),
        { Core:Text("SETTINGS.FLOATING_INHERITED_VALUE", baseText) })
    reset:SetScript("OnClick", function()
        Write(ctx.target, ctx.display, store, key, nil)
        if ctx.afterChange then ctx.afterChange() end
        Refresh()
    end)
    row.inherited, row.overridden = inherited, own
    row.inheritedText = baseText
    row.displayAlpha = inherited and INHERITED_ALPHA or 1
    row:SetAlpha(row.displayAlpha)
end

local function DropdownField(form, ctx, store, key)
    local spec = DROPDOWNS[key]
    local value = ctx.values[store][key]
    local options = spec[2](value)
    local sub = form:Sub(0, math.max(1, form.width - ctx.resetWidth - Kit.GAP))
    sub.labelWidth = form.labelWidth
    local row = sub:Dropdown(Core:Text(spec[1]), value, options, function(nextValue)
        Write(ctx.target, ctx.display, store, key, nextValue)
        if ctx.afterChange then ctx.afterChange() end
    end, { key = ctx.prefix[store] .. key, maxWidth = 200, kind = "fa-dropdown" })
    row:SetWidth(form.width)
    form.y = sub.y
    local baseValue = ctx.base[store][key]
    Decorate(form, row, row.dropdown, ctx, store, key, OptionLabel(spec[2](baseValue), baseValue))
    return row
end

local function CheckField(form, ctx, store, key)
    local label = Core:Text(CHECKS[key])
    local labelWidth = math.min(Kit:Measure(label) + 6, math.max(40, form.width - 24 - ctx.resetWidth - Kit.GAP))
    local row = form:Check(label, ctx.values[store][key], function(value)
        Write(ctx.target, ctx.display, store, key, value)
        if ctx.afterChange then ctx.afterChange() end
    end, { key = ctx.prefix[store] .. key, kind = "fa-check" })
    row.label:SetWordWrap(false)
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", row.box, "RIGHT", 8, 0)
    row.label:SetWidth(labelWidth)
    Decorate(form, row, row.label, ctx, store, key, OnOff(ctx.base[store][key]))
    return row
end

local function FieldApplies(section, target, key)
    if section.feed and section.feed[key] and not target.feed then return false end
    if section.item and section.item[key] and target.feed then return false end
    if key == "petBattle" and not Frames():SupportsPetBattles() then return false end
    return true
end

-- Two columns while every column keeps label + control + 重置; one
-- otherwise (UI guide §12).
local function Columns(form, ctx, fields, render)
    local labels = {}
    for index, field in ipairs(fields) do
        labels[index] = Core:Text(DROPDOWNS[field.key] and DROPDOWNS[field.key][1] or CHECKS[field.key])
    end
    local gap = Theme.Space.md
    local half = math.floor((form.width - gap) / 2)
    local minimum = 140 + ctx.resetWidth + Kit.GAP
    local left, right = form:Sub(0, half), form:Sub(half + gap, half)
    local leftLabels, rightLabels = {}, {}
    for index, label in ipairs(labels) do
        if index % 2 == 1 then leftLabels[#leftLabels + 1] = label else rightLabels[#rightLabels + 1] = label end
    end
    if #fields > 1 and left:LabelWidth(leftLabels, minimum) and right:LabelWidth(rightLabels, minimum) then
        for index, field in ipairs(fields) do render(index % 2 == 1 and left or right, field) end
        form:Join(left, right)
        ctx.columns = 2
    else
        form:LabelWidth(labels, minimum)
        for _, field in ipairs(fields) do render(form, field) end
        form.labelWidth = nil
        ctx.columns = 1
    end
end

local function RenderFields(form, ctx, section)
    local dropdowns, checks = {}, {}
    for _, key in ipairs(section.fields) do
        if FieldApplies(section, ctx.target, key) then
            if DROPDOWNS[key] then dropdowns[#dropdowns + 1] = { key = key } else checks[#checks + 1] = { key = key } end
        end
    end
    local store = section.store
    if #dropdowns > 0 then Columns(form, ctx, dropdowns, function(column, field) DropdownField(column, ctx, store, field.key) end) end
    if #checks > 0 then Columns(form, ctx, checks, function(column, field) CheckField(column, ctx, store, field.key) end) end
end

local function SectionHeading(form, ctx, section, keys)
    form:Rule()
    form:Heading(Core:Text(section.titleKey), "section:" .. section.id).settingKey = "floating.section:" .. section.id
    if AnyOwn(ctx.target, ctx.display, section.store, keys) then
        form:Buttons({ { label = Core:Text(ctx.target.defaults and "SETTINGS.FLOATING_RESET_SECTION_BUILTIN" or "SETTINGS.FLOATING_RESET_SECTION"),
            key = "floating.sectionReset:" .. section.id,
            onClick = function()
                ResetKeys(ctx.target, ctx.display, section.store, keys)
                if ctx.afterChange then ctx.afterChange() end
                Refresh()
            end } })
    end
end

---------------------------------------------------------------------------
-- 收缩与图标: style, badge, icon picker (自动 / list / file ID), size
---------------------------------------------------------------------------
local function AutoIcon(ctx)
    local FF = Frames()
    if ctx.target.defaults then return FF.CORE_ICON, "defaults", false end
    return FF:ResolveCollapsedIcon(ctx.target.frameID, true)
end

local function IconText(icon) return type(icon) == "number" and tostring(icon) or tostring(icon or "") end

-- 自动 icon source -> state text.
local AUTO_TEXT = {
    describe = "SETTINGS.FLOATING_ICON_AUTO_DESCRIBE", item = "SETTINGS.FLOATING_ICON_AUTO_ITEM",
    owner = "SETTINGS.FLOATING_ICON_AUTO_OWNER", core = "SETTINGS.FLOATING_ICON_AUTO_CORE",
    defaults = "SETTINGS.FLOATING_ICON_AUTO_DEFAULTS",
}

local function SetPreview(row, icon, cropped, size)
    local shown = math.min(PREVIEW_MAX, size)
    row.preview:SetTexture(icon)
    if cropped then row.preview:SetTexCoord(0.08, 0.92, 0.08, 0.92) else row.preview:SetTexCoord(0, 1, 0, 1) end
    row.preview:SetSize(shown, shown)
    row.previewSize, row.previewIcon = shown, icon
end

local function IconSection(form, ctx)
    local FF = Frames()
    local a = ctx.values.appearance
    local prefix = ctx.prefix.appearance
    local custom = a.collapseIcon
    local autoIcon, autoSource, autoCropped = AutoIcon(ctx)
    local icon = custom or autoIcon
    local cropped = custom and FF.IsGameIcon(custom) or (not custom and autoCropped)
    local stateText
    if custom then stateText = Core:Text("SETTINGS.FLOATING_ICON_CUSTOM_VALUE", IconText(custom))
    else stateText = Core:Text(AUTO_TEXT[autoSource] or "SETTINGS.FLOATING_ICON_AUTO_CORE") end
    -- Preview row: label | icon at the chosen size | state.
    local row = form:Take("fa-icon")
    local label = Core:Text("SETTINGS.FLOATING_ICON")
    local labelWidth = math.min(math.floor(form.width * 0.35), Kit:Measure(label, Theme.Font.assist) + Kit.LABEL_GAP)
    local box = PREVIEW_MAX + 8
    row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 0, 0)
    row.label:SetSize(math.max(1, labelWidth - Kit.LABEL_GAP), Kit.ROW); row.label:SetText(label)
    row.frame:ClearAllPoints(); row.frame:SetPoint("TOPLEFT", labelWidth, 0); row.frame:SetSize(box, box)
    SetPreview(row, icon, cropped, a.collapseSize)
    row.state:ClearAllPoints(); row.state:SetPoint("TOPLEFT", labelWidth + box + Kit.GAP, -2)
    row.state:SetWidth(math.max(1, form.width - labelWidth - box - Kit.GAP)); row.state:SetText(stateText)
    row.settingKey = prefix .. "collapseIconPreview"
    row.inherited = ctx.Inherited("appearance", "collapseIcon")
    row.state:SetTextColor(unpack(row.inherited and COLORS.muted or COLORS.text))
    row.icon, row.iconSource = icon, custom and "appearance" or autoSource
    form:At(row, 0, form.y, form.width, box)
    form:Advance(box)
    ctx.iconRow = row
    -- Choose from the icon list, back to 自动, reset to the inherited value.
    local function Pick(value)
        -- 自动 on a frame whose inherited icon is not automatic needs an
        -- explicit `false` (FloatingFrames:SetAppearance).
        if value == nil and not ctx.target.defaults and ctx.base.appearance.collapseIcon ~= nil then value = false end
        Write(ctx.target, ctx.display, "appearance", "collapseIcon", value)
        if ctx.afterChange then ctx.afterChange() end
        Refresh()
    end
    form:Buttons({
        { label = Core:Text("SETTINGS.FLOATING_ICON_CHOOSE"), key = prefix .. "collapseIcon",
            disabled = type(Core.ShowIconPicker) ~= "function",
            onClick = function()
                Core:ShowIconPicker({ icon = custom, autoTexture = autoIcon,
                    autoCoords = autoCropped and { 0.08, 0.92, 0.08, 0.92 } or { 0, 1, 0, 1 },
                    autoHint = Core:Text("SETTINGS.FLOATING_ICON_PICKER_AUTO"),
                    onConfirm = function(picked) Pick(picked) end })
            end },
        custom and { label = Core:Text("SETTINGS.FLOATING_ICON_RESET"), key = prefix .. "collapseIconAuto",
            onClick = function() Pick(nil) end } or false,
        ctx.Own("appearance", "collapseIcon") and { label = Core:Text("SETTINGS.FLOATING_RESET_FIELD"), key = prefix .. "collapseIcon.reset",
            hint = Core:Text("SETTINGS.FLOATING_INHERITED_VALUE", ctx.base.appearance.collapseIcon and IconText(ctx.base.appearance.collapseIcon)
                or Core:Text("SETTINGS.FLOATING_O_AUTO")),
            onClick = function()
                Write(ctx.target, ctx.display, "appearance", "collapseIcon", nil)
                if ctx.afterChange then ctx.afterChange() end
                Refresh()
            end } or false,
    })
    -- Icon file ID or texture path typed directly.
    local input = form:Input(Core:Text("SETTINGS.FLOATING_ICON_INPUT"), custom and IconText(custom) or "", function(text)
        text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if text == "" then Pick(nil); return true, "" end
        local value = tonumber(text) or text
        local probe = FF.NormalizeAppearance({ collapseIcon = value }, {})
        if probe.collapseIcon == nil then return false, Core:Text("SETTINGS.FLOATING_ICON_INVALID") end
        Write(ctx.target, ctx.display, "appearance", "collapseIcon", probe.collapseIcon)
        if ctx.afterChange then ctx.afterChange() end
        return true, IconText(probe.collapseIcon)
    end, { key = prefix .. "collapseIconInput", width = math.min(form.width, 220), placeholder = Core:Text("SETTINGS.FLOATING_ICON_INPUT_HINT") })
    input.settingKey = prefix .. "collapseIconInput"
    -- Size slider: the frame in the world and the preview above follow
    -- while dragging; release re-renders the page.
    local range = FF.COLLAPSE_SIZE_RANGE
    local sub = form:Sub(0, math.max(1, form.width - ctx.resetWidth - Kit.GAP))
    local function Preview(value)
        Write(ctx.target, ctx.display, "appearance", "collapseSize", value)
        if ctx.iconRow then SetPreview(ctx.iconRow, ctx.iconRow.previewIcon, cropped, value) end
        if ctx.afterChange then ctx.afterChange() end
    end
    local slider = sub:Slider(Core:Text("SETTINGS.FLOATING_A_COLLAPSE_SIZE"), a.collapseSize, Preview, {
        key = prefix .. "collapseSize", min = range[1], max = range[2], step = 1, maxWidth = 260, kind = "fa-slider",
        format = function(value) return Core:Text("SETTINGS.FLOATING_PIXELS", value) end, onPreview = Preview })
    slider:SetWidth(form.width)
    form.y = sub.y
    Decorate(form, slider, slider.slider, ctx, "appearance", "collapseSize",
        Core:Text("SETTINGS.FLOATING_PIXELS", ctx.base.appearance.collapseSize))
    -- Preview the collapsed form in the world (frames only).
    if not ctx.target.defaults then
        local collapsed = FF:IsCollapsed(ctx.target.frameID)
        form:Buttons({ { label = Core:Text(collapsed and "SETTINGS.FLOATING_PREVIEW_EXPAND" or "SETTINGS.FLOATING_PREVIEW_COLLAPSE"),
            key = prefix .. "collapseToggle", hint = Core:Text("SETTINGS.FLOATING_PREVIEW_NOTE"),
            onClick = function() FF:ToggleCollapsed(ctx.target.frameID); Refresh() end } })
    end
end

---------------------------------------------------------------------------
-- The editor (page body and public component)
---------------------------------------------------------------------------
local ALL_SECTIONS = { text = true, layout = true, collapse = true, conditions = true }

-- RenderEditor(form, target, display, options): options.sections limits the
-- sections ({ collapse = true }), options.afterChange runs after a write.
local function RenderEditor(form, target, display, options)
    options = options or {}
    local ctx = Context(target, display)
    ctx.prefix = { appearance = "floating.appearance.", conditions = "floating.conditions." }
    ctx.resetWidth = ResetWidth()
    ctx.afterChange = options.afterChange
    local wanted = options.sections or ALL_SECTIONS
    for _, section in ipairs(SECTIONS) do
        if wanted[section.id] then
            if not options.noHeadings then SectionHeading(form, ctx, section, SECTION_KEYS[section.id])
            elseif section.id ~= SECTIONS[1].id then form:Space(Theme.Space.xs) end
            if section.id == "collapse" then
                RenderFields(form, ctx, { fields = { "collapseStyle", "badge" }, store = "appearance" })
                IconSection(form, ctx)
                RenderFields(form, ctx, { fields = { "collapsedMouse", "badgeFlash" }, store = "appearance" })
            else
                RenderFields(form, ctx, section)
            end
            if section.id == "layout" and target.feed then form:Note(Core:Text("SETTINGS.FLOATING_A_CLICK_THROUGH_NOTE")) end
            if section.id == "conditions" and ctx.values.conditions.mouseoverFade then
                form:Note(Core:Text("SETTINGS.FLOATING_C_MOUSEOVER_NOTE"))
            end
        end
    end
    return ctx
end

local function TargetChoice(form, display, selected)
    local row = form:Take("floating-choice")
    local options = { { value = DEFAULTS_ID, label = Core:Text("SETTINGS.FLOATING_GLOBAL_DEFAULTS") } }
    for _, frameID in ipairs(Page.OrderedFrames(display)) do
        local frame = display.frames[frameID]
        options[#options + 1] = { value = frameID, label = Page.FrameTitle(frame, frameID) }
    end
    local label = Core:Text("SETTINGS.FLOATING_EDIT_TARGET")
    local labelWidth = math.min(math.floor(form.width * 0.4), Kit:Measure(label, Theme.Font.section) + Kit.LABEL_GAP)
    row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 0, 0)
    row.label:SetWidth(math.max(1, labelWidth - Kit.LABEL_GAP)); row.label:SetHeight(Kit.ROW); row.label:SetText(label)
    row.choice:SetOptions(options); row.choice:SetValue(selected)
    row.choice:SetOnValueChanged(function(value) Page.appearanceSelected = value; Refresh() end)
    row.choice:ClearAllPoints(); row.choice:SetPoint("TOPLEFT", labelWidth, 0)
    local mode, _, height = row.choice:Layout(math.max(1, form.width - labelWidth))
    row.mode = mode
    row.settingKey = "floating.appearanceTarget"
    row:Show(); row.choice:Show()
    form:At(row, 0, form.y, form.width, height)
    form:Advance(height)
    return row
end

local function RenderPage(form)
    local display = Display()
    if not (display and Frames()) then
        form:Note(Core:Text("SETTINGS.FLOATING_UNAVAILABLE"), COLORS.warning)
        return
    end
    local order = Page.OrderedFrames(display)
    local selected = Page.appearanceSelected
    if not Target(display, selected) then selected = order[1] or DEFAULTS_ID end
    Page.appearanceSelected = selected
    local target = Target(display, selected)
    TargetChoice(form, display, selected)
    if target.defaults then
        form:Note(Core:Text("SETTINGS.FLOATING_DEFAULTS_NOTE")).settingKey = "floating.appearanceLegend"
        if AnyOwn(target, display, "appearance") or AnyOwn(target, display, "conditions") then
            form:Buttons({ { label = Core:Text("SETTINGS.RESTORE_DEFAULTS"), key = "floating.appearance.reset",
                onClick = function()
                    display.defaults.appearance, display.defaults.conditions = nil, nil
                    Invalidate(target); Refresh()
                end } })
        end
    else
        local title = Page.FrameTitle(target.frame, selected)
        form:Note(Core:Text("SETTINGS.FLOATING_INHERIT_LEGEND", title)).settingKey = "floating.appearanceLegend"
        local anyOwn = AnyOwn(target, display, "appearance") or AnyOwn(target, display, "conditions")
        form:Buttons({
            anyOwn and { label = Core:Text("SETTINGS.FLOATING_RESET_FRAME"), key = "floating.appearance.reset",
                onClick = function()
                    target.frame.appearance, target.frame.conditions = nil, nil
                    Invalidate(target); Refresh()
                end } or false,
            { label = Core:Text("SETTINGS.FLOATING_CONTENT_LINK"), key = "floating.contentLink",
                onClick = function() Page:OpenContent(selected) end },
        })
    end
    RenderEditor(form, target, display)
end

Kit.pages.floatingAppearance = {
    titleKey = "SETTINGS.NAV_FLOATING_APPEARANCE",
    Render = function(form) RenderPage(form) end,
}

---------------------------------------------------------------------------
-- Public entry: Core.FloatingSettings
---------------------------------------------------------------------------
local Public = Core.FloatingSettings
Public.DEFAULTS_ID = DEFAULTS_ID

-- OpenAppearance(frameID?) / OpenContent(frameID?) -> true or false.
function Public:OpenAppearance(frameID) return Page:OpenAppearance(frameID) end
function Public:OpenContent(frameID) return Page:OpenContent(frameID) end

-- BuildAppearanceEditor(parent, frameID, options?) -> editor, height.
-- Renders the 悬浮框 · 外观 controls for one frame (or DEFAULTS_ID) into a
-- business settings panel, using the same pooled Kit rows, writes and
-- inheritance display as the page.  options: width, sections (set of
-- "text" / "layout" / "collapse" / "conditions"), noHeadings, afterChange.
-- Returns nil, code ("unavailable", "unknown-frame").  Every change also
-- repaints the open workbench (AccountView:RefreshPage), which rebuilds the
-- hosting panel.
function Public:BuildAppearanceEditor(parent, frameID, options)
    options = options or {}
    local display = Display()
    if not (display and Frames() and parent) then return nil, "unavailable" end
    local target = Target(display, frameID)
    if not target then return nil, "unknown-frame" end
    local editor = parent.yiboAppearanceEditor
    if not editor then
        editor = CreateFrame("Frame", nil, parent)
        editor.content, editor.rows, editor.rowPools = editor, {}, {}
        parent.yiboAppearanceEditor = editor
    end
    local width = math.max(1, tonumber(options.width) or (parent.GetWidth and parent:GetWidth()) or 420)
    if width < 2 then width = 420 end
    editor:SetWidth(width)
    local root = { parent = editor, index = 0, anchors = {}, targetID = Kit:CurrentTarget() }
    local form = setmetatable({ root = root, x0 = 0, width = width, y = 0 }, Kit.Form)
    local sections = options.sections
    if type(sections) == "table" and sections[1] then
        local set = {}
        for _, id in ipairs(sections) do set[id] = true end
        sections = set
    end
    editor.context = RenderEditor(form, target, display, { sections = sections, noHeadings = options.noHeadings,
        afterChange = options.afterChange })
    for stale = root.index + 1, #editor.rows do
        local row = editor.rows[stale]
        if row.dropdown and row.dropdown.menu then row.dropdown.menu:Hide() end
        row:Hide()
    end
    local height = math.max(1, form.y)
    editor:SetHeight(height)
    editor.frameID = frameID
    editor:Show()
    return editor, height
end

-- The settings rows an editor shows, for specs and hosts (settingKey -> row).
function Public:GetEditorRow(editor, key)
    for _, row in ipairs(editor and editor.rows or {}) do
        if row:IsShown() and row.settingKey == key then return row end
    end
end

Core.Capabilities:Register("floating-settings", 1)
