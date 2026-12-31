local Core = _G.YiboCore

-- Shared visual system for every page hosted by YiboCore.  Business addons may
-- choose layout and data, but must consume these tokens and controls.
local Theme = {}
Core.UITheme = Theme

local forever = Core.Target and Core.Target.GetID and Core.Target:GetID() == "Forever"
Theme.Colors = {
    bg = { 0.067, 0.076, 0.088, 0.98 },
    chrome = { 0.135, 0.151, 0.169, 1 },
    nav = { 0.092, 0.104, 0.119, 1 },
    panel = { 0.112, 0.126, 0.144, 1 },
    toolbar = { 0.176, 0.196, 0.216, 1 },
    -- Account tables must retain a visible row rhythm over the game's varied
    -- world backgrounds. These are intentionally opaque enough to remain
    -- legible through per-addon controls and preview shells.
    row = { 0.086, 0.098, 0.112, 0.98 },
    alternate = { 0.119, 0.133, 0.149, 0.98 },
    selected = { 0.145, 0.245, 0.251, 1 },
    line = { 0.36, 0.40, 0.43, 0.85 },
    lineSoft = { 0.31, 0.35, 0.38, 0.54 },
    -- Dense data grids use a single low-contrast neutral rule.  It remains
    -- visible on dark surfaces without reading as a white spreadsheet grid.
    matrixLine = { 0.27, 0.31, 0.34, forever and 0.34 or 0.58 },
    text = { 0.90, 0.96, 0.97 },
    muted = { 0.67, 0.72, 0.76 },
    accent = { 0.43, 0.85, 0.74 },
    -- Saved goal membership must stand apart from the current-character green.
    goalAdded = { 1.00, 0.78, 0.25 },
    -- Near-limit values use amber: visible in a dense dark matrix without
    -- competing with the red reserved for destructive or blocked states.
    warning = { 0.96, 0.70, 0.25 },
    -- A currency at its cap cannot receive more of that currency.  Keep this
    -- brighter than the destructive-action red so 16px matrix text remains
    -- readable against the account view's dark alternating rows.
    limitReached = { 1.00, 0.42, 0.36 },
    current = { 0.055, 0.23, 0.23, 0.92 },
    success = { 0.16, 0.68, 0.24, 0.98 },
    -- Completion is an informational state in dense matrices.  Keep its
    -- semantic green border/text without turning the whole cell into a bright
    -- action button.
    successSurface = { 0.035, 0.15, 0.075, 0.96 },
    timer = { 0.12, 0.28, 0.48, 0.96 },
    danger = { 0.70, 0.20, 0.20, 0.96 },
    dangerSurface = { 0.17, 0.075, 0.09, 0.98 },
    blocked = { 0.17, 0.075, 0.09, 0.98 },
}

-- Chart tokens (`charts:1`, UI guideline 16).  Categorical slots c1..c8 are
-- assigned per category key through Theme:RegisterChartCategory, never by
-- rank.  The ramp is the accent hue at five opacities; up/down reuse the
-- accent and warning hues so red stays reserved for danger.
do
    local accent, warning = Theme.Colors.accent, Theme.Colors.warning
    local function RGB(r, g, b) return { r / 255, g / 255, b / 255, 1 } end
    local function Ramp(alpha) return { accent[1], accent[2], accent[3], alpha } end
    Theme.Colors.chart = {
        c1 = RGB(94, 200, 176), c2 = RGB(232, 170, 70), c3 = RGB(92, 150, 220), c4 = RGB(170, 130, 220),
        c5 = RGB(226, 118, 100), c6 = RGB(170, 200, 90), c7 = RGB(214, 120, 170), c8 = RGB(190, 170, 130),
        other = RGB(120, 130, 138), unknown = RGB(82, 90, 98),
        ramp1 = Ramp(0.20), ramp2 = Ramp(0.35), ramp3 = Ramp(0.50), ramp4 = Ramp(0.68), ramp5 = Ramp(0.85),
        up = { accent[1], accent[2], accent[3], 1 },
        down = { warning[1], warning[2], warning[3], 1 },
    }
end

Theme.StatusText = Core.Locale:Bind(function() return {
    empty = "—",
    unknown = Core:Text("CORE.UNKNOWN"),
    unsynced = Core:Text("CORE.NOT_SYNCED"),
    ["not-yet-scanned"] = Core:Text("CORE.NOT_SYNCED"),
    unavailable = Core:Text("CORE.UNAVAILABLE"),
    stale = Core:Text("CORE.EXPIRED"),
    error = Core:Text("CORE.ERROR"),
} end)

Theme.Space = { xxs = 4, xs = 8, sm = 12, md = 16, lg = 20, xl = 24 }
-- WoW's UI scale makes the former 11–12px data text too small on modern
-- displays. Keep the compact hierarchy, but make every shared surface legible.
Theme.Size = { compact = 26, standard = 30, action = 34, double = 46, title = 48 }
-- Account data is deliberately denser than settings controls.  Every hosted
-- page uses these semantic roles instead of inheriting a client template's
-- implicit GameFont size.
Theme.Font = { title = 18, section = 16, body = 16, assist = 14, meta = 12 }
-- Matrices are the account view's primary surface.  Keep their geometry
-- compact and shared so business pages do not trade comparable rows for
-- local title chrome or arbitrary whitespace.
Theme.Table = {
    headerHeight = 26,
    characterHeaderHeight = 34,
    rowHeight = 26,
    previewRowHeight = 26,
    iconRowHeight = 32,
    groupHeight = 28,
    cellInset = 3,
    cellPadding = 6,
    iconTextGap = 3,
    iconTextTrailing = 2,
    matrixTargetLabelCharacters = 4,
    -- The CJK font rasterizer can paint several pixels wider than a hidden
    -- FontString reports through GetStringWidth. Keep that tolerance shared
    -- in Core so business pages never compensate with local width hacks.
    iconTextRasterTolerance = 4,
    -- Class icon drawn inside a character header (`character-header-icon:1`).
    headerIconSize = 14,
    -- Physical screen pixels, not UI units (API 14). Convert with
    -- Theme:GetPixelSize; never use this number as an anchor offset directly.
    lineWidth = 1,
}

-- Geometry is deliberately kept beside the visual tokens: it is the one
-- source of truth for every shared surface.  Business pages report content
-- only and must never guess the width of the account shell.
Theme.Geometry = {
    -- Matrix insets are directional on purpose.  Their current values happen
    -- to match, but pages must consume this table instead of assuming that a
    -- single arbitrary offset is valid on all four edges.
    matrixInsets = {
        main = { top = 6, right = 6, bottom = 6, left = 6 },
        preview = { top = 6, right = 6, bottom = 6, left = 6 },
    },
    mainInset = 6,
    characterRosterMinWidth = 930,
    previewInset = 6,
    titleBar = 38,
    navigation = 140,
    accountNavigationMax = 224,
    shellBorder = 1,
    scopeBar = 30,
    -- Scrollbars live in this existing outer inset, never on top of matrix
    -- data and never as permanently reserved empty table width.
    scrollbarGutter = 16,
    compactAccountWidth = 800,
    compactAccountHeight = 544,
    accountMinimumWidth = 736,
    accountMinimumHeight = 544,
    accountResizeGrip = 20,
    compactNavigationGap = 2,
    compactColumnInset = 4,
    compactColumnTolerance = 2,
    mainSafety = { left = 0, right = 0, top = 0, bottom = 0 },
    mainDefaultLeft = 16,
    mainDefaultTop = 80,
    previewSafety = { left = 16, right = 16, top = 16, bottom = 16, anchorGap = 8 },
}

function Theme:GetMatrixInsets(preview)
    return self.Geometry.matrixInsets[preview and "preview" or "main"]
end

local function ShowCharacterRealm(context)
    return context and context.scope == "all" and not (Core._private and Core._private.target and Core._private.target.displayRealm == false)
end

function Theme:GetCharacterHeaderHeight(context)
    return ShowCharacterRealm(context) and self.Table.characterHeaderHeight or self.Table.headerHeight
end

function Theme:GetCharacterMatrixColumnWidth(context, characters, options)
    -- Measure the same name (including the configured short name) as the header.
    local minimum = self:MeasureText(self.Font.assist, "字字字字")
    local maximum = self:MeasureText(self.Font.assist, "字字字字字字")
    local identity = options and options.compact and 0 or minimum
    for _, character in ipairs(characters or (context and context.characters) or {}) do
        local original = context and context.page and context.page.header and context.page.header.characterNameMode == "full"
        local name = Core.Characters:DisplayName(character, { nameMode = original and "original" or "short" })
        identity = math.max(identity, self:MeasureText(self.Font.assist, name))
        -- In the cross-realm projection the realm is rendered on the second
        -- line. Reserve enough of the same 4–6 glyph budget for that smaller
        -- label, so it cannot paint into the adjacent character column.
        if ShowCharacterRealm(context) then
            local realm = character.realm
            if not realm or not realm:find("%S") then realm = Core:Text("CORE.UNKNOWN_REALM") end
            identity = math.max(identity, math.min(maximum, self:MeasureText(self.Font.meta, realm)))
        end
    end
    if identity == 0 then identity = minimum end
    -- `character-header-icon:1`: a header drawn with { classIcon = true }
    -- reserves the icon and its gap in the same measured width.
    if options and options.classIcon then identity = identity + self.Table.headerIconSize + self.Table.iconTextGap end
    return math.ceil(identity + self.Table.cellInset * 2 + self.Table.iconTextRasterTolerance)
end

-- A row-oriented identity column has one semantic measure across every page.
-- Plugins may request the icon intent, but never add their own icon/padding
-- compensation around this value.
function Theme:GetCharacterRowHeaderWidth(withProfessionIcon, context, characters)
    local minimum = self:MeasureText(self.Font.body, "字字字字")
    local identity = minimum
    for _, character in ipairs(characters or (context and context.characters) or {}) do
        -- Row identities are drawn with the short name by some pages and the
        -- original name by others; reserve the wider of the two.
        local realmMode = ShowCharacterRealm(context) and "full" or "omit"
        for _, nameMode in ipairs({ "short", "original" }) do
            local name = Core.Characters:DisplayName(character, { nameMode = nameMode, realmMode = realmMode })
            identity = math.max(identity, self:MeasureText(self.Font.body, name))
        end
    end
    local width = identity + self.Table.cellPadding * 2
    if withProfessionIcon then width = width + 16 + self.Table.iconTextGap end
    return math.ceil(width)
end

function Theme:GetDataRowColor(index)
    return tonumber(index) and index % 2 == 0 and self.Colors.alternate or self.Colors.row
end

-- Column striping is a quiet overlay, not a replacement for row or semantic
-- state colors. Every account matrix uses this helper for comparable columns.
function Theme:ApplyDataColumnTints(row, columns, height, startX, gap)
    if not row then return end
    row.columnTints = row.columnTints or {}
    local x, spacing = tonumber(startX) or 0, tonumber(gap) or 0
    for index, column in ipairs(columns or {}) do
        local width = type(column) == "table" and (tonumber(column.width) or tonumber(column.previewMinWidth) or tonumber(column[2])) or tonumber(column)
        if width and width > 0 then
            local tint = row.columnTints[index]
            if not tint then
                tint = row:CreateTexture(nil, "ARTWORK", nil, -2)
                row.columnTints[index] = tint
            end
            tint:ClearAllPoints(); tint:SetPoint("TOPLEFT", row, "TOPLEFT", x, 0)
            tint:SetSize(width, height or row:GetHeight() or 1)
            if index % 2 == 0 then
                -- An alternate-on-alternate overlay disappears on even rows.
                local shade = forever and self.Colors.toolbar or self.Colors.alternate
                tint:SetColorTexture(shade[1], shade[2], shade[3], forever and 0.15 or 0.36)
                tint:Show()
            else tint:Hide() end
            local columnGap = type(gap) == "function" and (tonumber(gap(index)) or 0) or spacing
            x = x + width + columnGap
        end
    end
    for index = #(columns or {}) + 1, #row.columnTints do row.columnTints[index]:Hide() end
end

local function Color(color)
    return color[1], color[2], color[3], color[4] or 1
end

function Theme:GetCharacterNameColor(class)
    local color = class and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class])
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
    if color then return color.r, color.g, color.b end
    return Color(self.Colors.text)
end

-- Physical-pixel lines (API 14 / pixel-line:1).  Layout keeps UI units; only
-- line thickness and line insets are converted, so a rule is exactly N screen
-- pixels at every resolution and UI scale.  When the client cannot report its
-- physical size, a pixel falls back to the former 1 UI unit.
local PIXEL_BASE_HEIGHT = 768
local WHITE = "Interface\\Buttons\\WHITE8x8"
local pixelItems = setmetatable({}, { __mode = "k" })
local physicalHeight, pixelRefreshPending

local function PhysicalHeight()
    -- Only a valid reading is cached; an early or failed read is retried.
    if not physicalHeight then
        local _, height = Core.Client:ReadPhysicalScreenSize()
        if type(height) == "number" and height > 0 then physicalHeight = height end
    end
    return physicalHeight
end

local function PixelCount(pixels)
    return math.max(1, math.floor((tonumber(pixels) or 1) + 0.5))
end

local function PixelsPerUnit(region)
    local height = PhysicalHeight()
    local scale = region and region.GetEffectiveScale and region:GetEffectiveScale()
    if not height or type(scale) ~= "number" or scale <= 0 then return nil end
    return height / PIXEL_BASE_HEIGHT * scale
end

function Theme:GetPixelMetricsState()
    return PhysicalHeight() and "known" or "unknown"
end

function Theme:GetPixelSize(region, pixels)
    local count, ratio = PixelCount(pixels), PixelsPerUnit(region)
    return ratio and count / ratio or count
end

function Theme:SnapToPixel(region, value)
    value = tonumber(value) or 0
    local ratio = PixelsPerUnit(region)
    if not ratio then return value end
    return math.floor(value * ratio + 0.5) / ratio
end

local function Track(object, refresh)
    pixelItems[object] = refresh
    refresh(object)
    return object
end

function Theme:RefreshPixelLines()
    physicalHeight = nil
    pixelRefreshPending = nil
    for object, refresh in pairs(pixelItems) do refresh(object) end
end

local function SchedulePixelRefresh()
    physicalHeight = nil
    if pixelRefreshPending then return end
    pixelRefreshPending = true
    if C_Timer and C_Timer.After then C_Timer.After(0, function() Theme:RefreshPixelLines() end)
    else Theme:RefreshPixelLines() end
end
Core.Events:Register("UI_SCALE_CHANGED", Theme, SchedulePixelRefresh)
Core.Events:Register("DISPLAY_SIZE_CHANGED", Theme, SchedulePixelRefresh)
-- Addons such as NDui call UIParent:SetScale directly; no UI_SCALE_CHANGED
-- fires then (observed on Forever 1.60.1), but UIParent's UI size changes.
-- OnSizeChanged did not fire either in the Forever 1.60.1 retest, so the
-- SetScale call itself is hooked (post-hook, no taint of the call).
if type(UIParent) == "table" then
    if type(UIParent.HookScript) == "function" then pcall(UIParent.HookScript, UIParent, "OnSizeChanged", SchedulePixelRefresh) end
    if type(hooksecurefunc) == "function" and type(UIParent.SetScale) == "function" then
        pcall(hooksecurefunc, UIParent, "SetScale", SchedulePixelRefresh)
    end
end

-- Re-run a region's line-dependent anchors whenever the pixel size changes.
local function SetPixelAnchor(region, anchor)
    region.__yiboPixelAnchor = anchor
    if anchor then anchor() end
end

local function RunPixelAnchor(region)
    if region.__yiboPixelAnchor then region.__yiboPixelAnchor() end
end

-- Public (pixel-line:1): run `anchor` now and again after every pixel-size
-- change (UI scale, display size, UIParent:SetScale).  Use it for anchors or
-- sizes derived from GetPixelSize, e.g. an icon inset inside a 1 px border.
-- One anchor per region; calling again replaces it, nil removes it.  Regions
-- that already carry a Core pixel rule/backdrop keep their own refresh.
function Theme:SetPixelAnchor(region, anchor)
    if type(region) ~= "table" then return end
    region.__yiboPixelAnchor = anchor
    if anchor then
        if not pixelItems[region] then pixelItems[region] = RunPixelAnchor end
        anchor()
    elseif pixelItems[region] == RunPixelAnchor then
        pixelItems[region] = nil
    end
end

-- Only soften decorative rules. Backdrops also use lineSoft for control edges.
local function RuleColor(color)
    if forever and color == Theme.Colors.lineSoft then
        return color[1], color[2], color[3], 0.36
    end
    return Color(color)
end

local function RefreshPixelRule(texture)
    local state = texture.__yiboPixelRule
    local size = Theme:GetPixelSize(texture, state.pixels)
    if state.orientation == "vertical" then texture:SetWidth(size) else texture:SetHeight(size) end
    if texture.__yiboPixelAnchor then texture.__yiboPixelAnchor() end
end

-- Turns an existing texture into an N-pixel rule.  Callers own its anchors
-- along the rule; Core owns only the thickness.
function Theme:ApplyPixelRule(texture, orientation, options)
    options = options or {}
    texture.__yiboPixelRule = { orientation = orientation == "vertical" and "vertical" or "horizontal", pixels = PixelCount(options.pixels or self.Table.lineWidth) }
    if options.color then texture:SetColorTexture(RuleColor(options.color)) end
    return Track(texture, RefreshPixelRule)
end

function Theme:CreatePixelRule(parent, orientation, options)
    options = options or {}
    local texture = parent:CreateTexture(nil, options.layer or "ARTWORK", nil, options.sublevel or 7)
    return self:ApplyPixelRule(texture, orientation, options)
end

local function RefreshPixelBackdrop(frame)
    local state = frame.__yiboPixelBackdrop
    local size = Theme:GetPixelSize(frame, state.pixels)
    if state.size ~= size then
        local fill, border
        if state.size then
            if state.background and frame.GetBackdropColor then fill = { frame:GetBackdropColor() } end
            if frame.GetBackdropBorderColor then border = { frame:GetBackdropBorderColor() } end
        end
        frame:SetBackdrop({ bgFile = state.background and WHITE or nil, edgeFile = WHITE, edgeSize = size })
        if fill and fill[1] then frame:SetBackdropColor(unpack(fill)) end
        if border and border[1] then frame:SetBackdropBorderColor(unpack(border)) end
        state.size = size
    end
    if frame.__yiboPixelAnchor then frame.__yiboPixelAnchor() end
end

-- Replacement for SetBackdrop({ bgFile, edgeFile, edgeSize = 1 }).  Existing
-- SetBackdropColor / SetBackdropBorderColor calls keep working unchanged.
function Theme:ApplyPixelBackdrop(frame, options)
    options = options or {}
    local state = frame.__yiboPixelBackdrop or {}
    frame.__yiboPixelBackdrop = state
    state.background = options.background ~= false
    state.pixels = PixelCount(options.pixels or self.Table.lineWidth)
    state.size = nil
    return Track(frame, RefreshPixelBackdrop)
end

-- Side-selectable border.  Only the requested edges exist, so adjacent
-- rows/cells can share one boundary instead of painting it twice.  Vertical
-- edges stop short of drawn horizontal edges so no corner pixel overlaps.
local PixelBorder = {}
PixelBorder.__index = PixelBorder
local SIDES = { "top", "right", "bottom", "left" }

local function RefreshPixelBorder(border)
    local frame, size = border.frame, Theme:GetPixelSize(border.frame, border.pixels)
    local top = border.sides.top and size or 0
    local bottom = border.sides.bottom and size or 0
    for _, side in ipairs(SIDES) do
        local edge = border.edges[side]
        if border.sides[side] then
            if not edge then
                edge = frame:CreateTexture(nil, border.layer, nil, border.sublevel)
                border.edges[side] = edge
            end
            edge:ClearAllPoints()
            if side == "top" then
                edge:SetPoint("TOPLEFT"); edge:SetPoint("TOPRIGHT"); edge:SetHeight(size)
            elseif side == "bottom" then
                edge:SetPoint("BOTTOMLEFT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetHeight(size)
            elseif side == "left" then
                edge:SetPoint("TOPLEFT", 0, -top); edge:SetPoint("BOTTOMLEFT", 0, bottom); edge:SetWidth(size)
            else
                edge:SetPoint("TOPRIGHT", 0, -top); edge:SetPoint("BOTTOMRIGHT", 0, bottom); edge:SetWidth(size)
            end
            edge:SetColorTexture(unpack(border.color))
            edge:SetShown(border.shown)
        elseif edge then
            edge:Hide()
        end
    end
end

function PixelBorder:SetColor(r, g, b, a)
    if type(r) == "table" then r, g, b, a = Color(r) end
    self.color = { r or 1, g or 1, b or 1, a or 1 }
    for side, edge in pairs(self.edges) do
        if self.sides[side] then edge:SetColorTexture(unpack(self.color)) end
    end
end

function PixelBorder:SetSides(sides)
    local chosen = {}
    for _, side in ipairs(SIDES) do chosen[side] = sides == nil or sides[side] == true end
    self.sides = chosen
    RefreshPixelBorder(self)
end

function PixelBorder:SetShown(shown)
    self.shown = shown ~= false
    for side, edge in pairs(self.edges) do edge:SetShown(self.shown and self.sides[side] == true) end
end

-- options: sides = { top, right, bottom, left } (default all four), color,
-- pixels, layer, sublevel.  Repeated calls on one frame update in place.
function Theme:CreatePixelBorder(frame, options)
    options = options or {}
    local border = frame.__yiboPixelBorder
    if not border then
        border = setmetatable({ frame = frame, edges = {}, shown = true, color = { Color(self.Colors.matrixLine) } }, PixelBorder)
        border.layer, border.sublevel = options.layer or "ARTWORK", options.sublevel or 7
        frame.__yiboPixelBorder = border
    end
    border.pixels = PixelCount(options.pixels or border.pixels or self.Table.lineWidth)
    if options.color then border.color = { Color(options.color) } end
    border.sides = {}
    for _, side in ipairs(SIDES) do border.sides[side] = options.sides == nil or options.sides[side] == true end
    return Track(border, RefreshPixelBorder)
end

Core.Capabilities:Register("pixel-line", 1)

function Theme:CreateText(parent, size, color, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetFont(STANDARD_TEXT_FONT, size or self.Font.body)
    text:SetJustifyH(justify or "LEFT")
    text:SetJustifyV("MIDDLE")
    text:SetWordWrap(false)
    if forever and size == self.Font.title and color == self.Colors.text then
        text:SetTextColor(color[1] / color[3], color[2] / color[3], 1)
    elseif color then text:SetTextColor(Color(color)) end
    return text
end

function Theme:ApplyTextStyle(text, size)
    text:SetFont(STANDARD_TEXT_FONT, size or self.Font.body)
    text:SetJustifyH("LEFT")
    text:SetJustifyV("MIDDLE")
    return text
end

function Theme:MeasureText(size, value)
    if not self._measureText then
        self._measureText = UIParent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        self._measureText:Hide()
    end
    self._measureText:SetFont(STANDARD_TEXT_FONT, size or self.Font.body)
    self._measureText:SetText(tostring(value or ""))
    return math.ceil(self._measureText:GetStringWidth() or 0)
end

function Theme:GetNavigationWidth()
    local width = 140
    for _, key in ipairs({ "CORE.CORE_SETTINGS", "CORE.CHARACTERS_SORTING", "CORE.DISPLAY_ENTRIES", "CORE.CHARACTER_ARCHIVE" }) do
        width = math.max(width, self:MeasureText(self.Font.body, Core:Text(key)) + 40)
    end
    self.Geometry.navigation = width
    return width
end

function Theme:GetCompactColumnWidth(header, values, iconWidth, bodyFontSize)
    local bodyWidth, measured = 0, {}
    for _, value in ipairs(values) do
        if not measured[value] then
            measured[value] = true
            bodyWidth = math.max(bodyWidth, self:MeasureText(bodyFontSize or self.Font.body, value))
        end
    end
    if iconWidth and iconWidth > 0 then bodyWidth = bodyWidth + iconWidth + self.Table.iconTextGap end
    return math.max(self:MeasureText(self.Font.assist, header), bodyWidth)
        + self.Geometry.compactColumnInset * 2 + self.Geometry.compactColumnTolerance
end

-- Dense table columns are measured by Core so business pages never invent
-- local gutters around icon-and-label controls.
function Theme:GetIconTextColumnWidth(iconWidth, fontSize, label, minimumCharacters)
    local textWidth = self:MeasureText(fontSize, label)
    local minimum = math.max(0, math.floor(tonumber(minimumCharacters) or 0))
    if minimum > 0 then
        textWidth = math.max(textWidth, self:MeasureText(fontSize, string.rep("字", minimum)))
    end
    return math.ceil(
        self.Table.cellPadding
        + self.Table.cellInset
        + math.max(0, tonumber(iconWidth) or 0)
        + self.Table.iconTextGap
        + textWidth
        + self.Table.iconTextTrailing
        + self.Table.iconTextRasterTolerance
    )
end

function Theme:GetMatrixTargetColumnWidth(iconWidth, fontSize, label)
    return self:GetIconTextColumnWidth(iconWidth, fontSize, label, self.Table.matrixTargetLabelCharacters)
end

-- Matrix paging may consume the raster tolerance before it splits an
-- otherwise complete target grid. It never contracts the icon, its gap, or
-- the configured character slots.
function Theme:GetMatrixTargetColumnWidths(iconWidth, fontSize, label)
    local preferred = self:GetMatrixTargetColumnWidth(iconWidth, fontSize, label)
    return preferred, math.max(1, preferred - self.Table.iconTextRasterTolerance)
end

function Theme:GetTableCellContentWidth(columnWidth)
    return math.max(1, (tonumber(columnWidth) or 1) - self.Table.cellPadding)
end

-- Shared dense-table header.  Each cell owns only its right and bottom rule,
-- so adjacent headers never paint the same 1px boundary twice.
function Theme:CreateMatrixHeader(parent)
    local header = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    header:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    header.label = self:CreateText(header, self.Font.assist, self.Colors.muted, "CENTER")
    header.secondary = self:CreateText(header, self.Font.meta, self.Colors.muted, "CENTER")
    -- Compatibility aliases let existing business pages migrate without
    -- keeping a second header implementation.
    header.title, header.name = header.label, header.label
    header.sub, header.realm = header.secondary, header.secondary
    header.bottomRule = self:ApplyPixelRule(header:CreateTexture(nil, "ARTWORK"), "horizontal")
    header.bottomRule:SetPoint("BOTTOMLEFT"); header.bottomRule:SetPoint("BOTTOMRIGHT")
    header.rightRule = header:CreateTexture(nil, "ARTWORK")
    -- The right rule stops above the bottom rule: the shared corner pixel is
    -- painted once, so translucent rules do not form a darker dot.
    SetPixelAnchor(header.rightRule, function()
        header.rightRule:ClearAllPoints()
        header.rightRule:SetPoint("TOPRIGHT")
        header.rightRule:SetPoint("BOTTOMRIGHT", 0, Theme:GetPixelSize(header, Theme.Table.lineWidth))
    end)
    self:ApplyPixelRule(header.rightRule, "vertical")
    header:EnableMouse(true)
    return header
end

function Theme:SetMatrixHeader(header, title, options)
    options = options or {}
    local height = options.height or self.Table.headerHeight
    local justify = options.justify or "CENTER"
    -- Left/right aligned headers share the body's content edge (cellPadding)
    -- so a column's title and values start at the same x.  Centred headers
    -- keep the narrower cellInset their measured column widths assume.
    local inset = options.inset or (justify == "CENTER" and self.Table.cellInset or self.Table.cellPadding)
    local fill = options.fill or self.Colors.toolbar
    local rule = options.rule or self.Colors.lineSoft
    local titleColor = options.color or self.Colors.muted
    local secondary = options.secondary
    -- Header frames are pooled and reused between character and plain columns.
    -- A plain header never carries a class icon: SetCharacterHeader re-shows
    -- it only for character columns that ask for one.
    if header.classIcon then header.classIcon:Hide() end
    header:SetHeight(height)
    header:SetBackdropColor(Color(fill))
    header.rightRule:SetColorTexture(RuleColor(rule)); header.bottomRule:SetColorTexture(RuleColor(rule))
    header.label:ClearAllPoints(); header.secondary:ClearAllPoints()
    header.label:SetJustifyH(justify); header.secondary:SetJustifyH(justify)
    if forever and titleColor == self.Colors.muted then
        -- Lift neutral headings above secondary labels without tinting names or states.
        local body = self.Colors.text
        header.label:SetTextColor(titleColor[1] * 0.65 + body[1] * 0.35,
            titleColor[2] * 0.65 + body[2] * 0.35, titleColor[3] * 0.65 + body[3] * 0.35)
    else
        header.label:SetTextColor(titleColor.r or titleColor[1], titleColor.g or titleColor[2], titleColor.b or titleColor[3])
    end
    header.secondary:SetTextColor(Color(options.secondaryColor or self.Colors.muted))
    header.label:SetText(title or "")
    if secondary and secondary ~= "" then
        -- A font size is not a safe frame height for CJK glyphs, so each line
        -- gets font size + 2.  Name and realm form one group that is centred
        -- vertically; the former top-1 / bottom-0 anchors left an 8-unit gap
        -- between the lines and pushed the group off centre.
        local labelHeight = (self.Font.assist or 14) + 2
        local secondaryHeight = (self.Font.meta or 12) + 2
        local gap = 1
        local top = self:SnapToPixel(header, math.max(0, (height - labelHeight - gap - secondaryHeight) / 2))
        header.label:SetPoint("TOPLEFT", inset, -top); header.label:SetPoint("TOPRIGHT", -inset, -top); header.label:SetHeight(labelHeight)
        header.secondary:SetPoint("TOPLEFT", header.label, "BOTTOMLEFT", 0, -gap); header.secondary:SetPoint("TOPRIGHT", header.label, "BOTTOMRIGHT", 0, -gap)
        header.secondary:SetHeight(secondaryHeight)
        header.secondary:SetText(secondary); header.secondary:Show()
    else
        header.label:SetPoint("TOPLEFT", inset, 0); header.label:SetPoint("BOTTOMRIGHT", -inset, 0)
        header.secondary:SetText(""); header.secondary:Hide()
    end
    header:Show()
    return header
end

function Theme:SetCharacterHeader(header, character, context, options)
    options = options or {}
    local function Present(value) return type(value) == "string" and value:find("%S") and value or nil end
    local identity = { id = character and character.id, name = character and character.name, realm = options.realm or (character and character.realm) }
    -- Legacy header mode "full" means the original name, without a realm.
    -- Explicit name overrides keep taking precedence for existing consumers.
    local name = options.name or Core.Characters:DisplayName(identity, { nameMode = (options.nameMode == nil or options.nameMode == "short") and "short" or "original" })
    local realm = Present(options.realm) or Present(character and character.realm) or Core:Text("CORE.UNKNOWN_REALM")
    local class = options.class or (character and character.class)
    local color = options.color or { self:GetCharacterNameColor(class) }
    local showRealm = ShowCharacterRealm(context)
    options.height = self:GetCharacterHeaderHeight(context)
    options.color = color
    -- The second line is already visually separated from the character name;
    -- a leading hyphen wastes one glyph of the narrow account-matrix column.
    options.secondary = showRealm and tostring(realm) or nil
    self:SetMatrixHeader(header, tostring(name), options)
    -- `character-header-icon:1`: opt-in class icon left of the name. The
    -- column width already reserves it (GetCharacterMatrixColumnWidth with
    -- { classIcon = true }); without the option the header is unchanged.
    local coords = options.classIcon and class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        header.classIcon = header.classIcon or header:CreateTexture(nil, "OVERLAY")
        local size, gap, inset = self.Table.headerIconSize, self.Table.iconTextGap, self.Table.cellInset
        header.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        header.classIcon:SetTexCoord(unpack(coords))
        header.classIcon:SetSize(size, size)
        -- Icon + name are centred as one group; the name keeps its line
        -- (SetMatrixHeader already placed it) and only moves right.
        local width = header:GetWidth() or 0
        local textWidth = math.min(self:MeasureText(self.Font.assist, tostring(name)), math.max(1, width - size - gap - inset * 2))
        local left = math.max(inset, math.floor((width - size - gap - textWidth) / 2))
        local _, _, _, _, labelTop = header.label:GetPoint(1)
        header.label:ClearAllPoints()
        header.label:SetJustifyH("LEFT")
        if options.secondary then
            header.label:SetPoint("TOPLEFT", header, "TOPLEFT", left + size + gap, labelTop or 0)
            header.label:SetPoint("TOPRIGHT", header, "TOPRIGHT", -inset, labelTop or 0)
        else
            header.label:SetPoint("TOPLEFT", header, "TOPLEFT", left + size + gap, 0)
            header.label:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -inset, 0)
        end
        header.classIcon:ClearAllPoints()
        header.classIcon:SetPoint("RIGHT", header.label, "LEFT", -gap, 0)
        header.classIcon:Show()
    elseif header.classIcon then
        header.classIcon:Hide()
    end
    local originalName = Core.Characters:DisplayName({ name = character and character.name })
    local fullName = Core.Characters:DisplayName({ name = originalName,
        realm = Present(options.realm) or Present(character and character.realm) }, { realmMode = "full" })
    local lines = {}
    if tostring(name) ~= originalName then
        lines[#lines + 1] = { kind = "pair", label = Core:Text("CORE.SHORT_NAME"), value = tostring(name) }
    end
    if tonumber(options.updatedAt) and tonumber(options.updatedAt) > 0 and date then
        lines[#lines + 1] = { kind = "pair", label = Core:Text("CORE.LAST_SYNCED"), value = date("%m-%d %H:%M", options.updatedAt) }
    end
    if options.state and options.state ~= "known" then
        lines[#lines + 1] = { kind = "pair", label = Core:Text("CORE.DATA_STATUS"), value = self.StatusText[options.state] or self.StatusText.unknown }
        lines[#lines + 1] = { text = options.recovery or Core:Text("CORE.LOG_IN_TO_THIS_CHARACTER_TO_SYNC"), color = self.Colors.muted }
    end
    self:BindTooltip(header, fullName, #lines > 0 and lines or nil)
    return header
end

-- Current-character outlines are a shared account-view affordance. Pages report
-- which row/column is current and their layout bounds; Core owns the overlay,
-- styling, insets, anchoring, visibility, and reuse.
local function GetCurrentCharacterOutline(self, owner)
    if not owner then return nil end
    local outline = owner.__yiboCurrentCharacterOutline
    if outline then return outline end
    outline = CreateFrame("Frame", nil, owner, "BackdropTemplate")
    self:ApplyPixelBackdrop(outline, { background = false })
    outline:SetBackdropBorderColor(self.Colors.accent[1], self.Colors.accent[2], self.Colors.accent[3], 0.96)
    outline:SetFrameLevel((owner:GetFrameLevel() or 0) + 10)
    outline:EnableMouse(false)
    outline:Hide()
    owner.__yiboCurrentCharacterOutline = outline
    return outline
end

-- Keep the original outline handles usable while installed business addons
-- transition to the owner-based shared lifecycle.
function Theme:CreateCurrentCharacterOutline(parent)
    local outline = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    SetPixelAnchor(outline, function()
        local inset = Theme:GetPixelSize(outline, Theme.Table.lineWidth)
        outline:ClearAllPoints()
        outline:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
        outline:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
    end)
    self:ApplyPixelBackdrop(outline, { background = false })
    outline:SetBackdropBorderColor(self.Colors.accent[1], self.Colors.accent[2], self.Colors.accent[3], 0.96)
    outline:SetFrameLevel((parent:GetFrameLevel() or 0) + 10)
    outline:EnableMouse(false)
    outline.__yiboLegacyCurrentOutline = true
    outline:Hide()
    return outline
end

function Theme:SetCurrentCharacterOutline(outline, shown)
    if outline then outline:SetShown(shown == true) end
end

-- The outline is drawn ON the grid lines it highlights, never one pixel
-- inside them, so no plain rule runs parallel to the accent.  Core grids give
-- each cell its right/bottom rule (rows: bottom, plus top only on the first
-- row), so the boundary before a cell belongs to its neighbour.
local function RowOutlineTop(row, px)
    local border = row.__yiboPixelBorder
    return (border and not border.sides.top) and px or 0
end

function Theme:UpdateCurrentCharacterRowOutline(row, isCurrent)
    local outline = GetCurrentCharacterOutline(self, row)
    if outline then
        SetPixelAnchor(outline, function()
            local px = Theme:GetPixelSize(outline, Theme.Table.lineWidth)
            outline:ClearAllPoints()
            outline:SetPoint("TOPLEFT", row, "TOPLEFT", 0, RowOutlineTop(row, px))
            outline:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
        end)
        outline:SetShown(isCurrent == true)
    end
end

function Theme:HideCurrentCharacterOutline(owner)
    local outline = owner and owner.__yiboCurrentCharacterOutline
    if outline then outline:Hide(); SetPixelAnchor(outline, nil); outline:ClearAllPoints() end
end

-- Height of the content actually visible in a Core scroll viewport, measured
-- from its top.  nil means the content reaches (or passes) the viewport
-- bottom, or the viewport does not report its content height.
local function VisibleContentHeight(viewport)
    local content = tonumber(viewport.contentHeight)
    local height = viewport.GetHeight and viewport:GetHeight() or 0
    if not content or height <= 1 then return nil end
    local visible = content - ((viewport.GetVerticalScroll and viewport:GetVerticalScroll()) or 0)
    if visible >= height then return nil end
    return math.max(0, visible)
end

local function ReanchorViewportOutline(viewport)
    local outline = viewport and viewport.__yiboCurrentOutline
    if outline and outline:IsShown() and outline.__yiboPixelAnchor then outline.__yiboPixelAnchor() end
end
Theme.ReanchorViewportOutline = ReanchorViewportOutline

-- A column outline follows the viewport's content: it ends at the last data
-- row when the rows are shorter than the window, and re-anchors on scroll,
-- resize and content-height changes.
local function WatchViewport(viewport, outline)
    viewport.__yiboCurrentOutline = outline
    if viewport.__yiboOutlineWatched or not viewport.HookScript then return end
    viewport.__yiboOutlineWatched = true
    -- Pages may pass a plain Frame as the viewport; only ScrollFrames have
    -- OnVerticalScroll, and HookScript raises for an unsupported script.
    for _, script in ipairs({ "OnVerticalScroll", "OnSizeChanged" }) do
        if not viewport.HasScript or viewport:HasScript(script) then
            viewport:HookScript(script, ReanchorViewportOutline)
        end
    end
end

local function AnchorColumnOutline(outline, header, viewport, x, width, bottomX, topY)
    local px = Theme:GetPixelSize(outline, Theme.Table.lineWidth)
    outline:ClearAllPoints()
    -- Left edge covers the previous column's right rule; right edge covers
    -- this column's own right rule.
    outline:SetPoint("TOPLEFT", header, "TOPLEFT", x - px, topY)
    outline:SetPoint("TOPRIGHT", header, "TOPLEFT", x + width, topY)
    local visible = VisibleContentHeight(viewport)
    if visible then
        outline:SetPoint("BOTTOMLEFT", viewport, "TOPLEFT", bottomX - px, -visible)
        outline:SetPoint("BOTTOMRIGHT", viewport, "TOPLEFT", bottomX + width, -visible)
    else
        outline:SetPoint("BOTTOMLEFT", viewport, "BOTTOMLEFT", bottomX - px, 0)
        outline:SetPoint("BOTTOMRIGHT", viewport, "BOTTOMLEFT", bottomX + width, 0)
    end
end

-- Character-column pages report visible column bounds only. Core owns the
-- overlay lifecycle and all anchor arithmetic, including viewport alignment.
-- Contract: the outline starts at `header`'s top edge (`x` is relative to
-- `header`), so pass the frame whose top is the character header's top -
-- usually the current character's header cell with x = 0 - and end at the
-- visible content of `viewport` (`viewportX` relative to `viewport`).
function Theme:UpdateCurrentCharacterColumnOutline(owner, header, viewport, x, width, shown, viewportX)
    local legacy = owner and owner.__yiboLegacyCurrentOutline
    local outline = legacy and owner or GetCurrentCharacterOutline(self, owner)
    if not outline then return end
    if not shown or not header or not viewport or not x or not width then
        outline:Hide()
        return
    end
    local bottomX = viewportX == nil and x or viewportX
    WatchViewport(viewport, outline)
    -- Legacy handles once started at the lower of header/viewport tops, which
    -- silently dropped the header on pages whose viewport sits below it.  Both
    -- handle styles now share one rule: header top to visible content end.
    SetPixelAnchor(outline, function()
        AnchorColumnOutline(outline, header, viewport, x, width, bottomX, 0)
    end)
    outline:Show()
end

-- Keep identifying edges opaque; lineSoft is for separators, not hit targets.
if forever then
    Theme.Colors.controlEdge = { 0.46, 0.51, 0.55, 1 }
end

local function PaintAction(button)
    local colors = Theme.Colors
    local disabled = button.state == "disabled" or button:IsEnabled() == false
    local active = button.state == "selected" or (button.filterMenu and button.filterMenu:IsShown())
    if button.inlineDropdown then
        local highlighted = not disabled and (active or button.actionHovered)
        if highlighted then
            button:SetBackdropColor(Color(active and colors.selected or colors.toolbar))
            button:SetBackdropBorderColor(Color(active and colors.accent or colors.controlEdge))
        else
            button:SetBackdropColor(0, 0, 0, 0)
            button:SetBackdropBorderColor(0, 0, 0, 0)
        end
        button.label:SetTextColor(Color(disabled and colors.muted or colors.text))
        button.arrow:SetTextColor(Color(highlighted and colors.accent or colors.muted))
        button.arrow:SetText(active and not disabled and "^" or "v")
        button.arrow:SetAlpha(disabled and 0.5 or 1)
        return
    end
    local fill = button.filterMenu and colors.nav or (button.kind == "secondary" and colors.panel or colors.chrome)
    local edge = colors.controlEdge
    if disabled then
        fill, edge = colors.bg, colors.lineSoft
    elseif active then
        fill, edge = colors.selected, colors.accent
    elseif button.actionHovered then
        fill, edge = colors.toolbar, colors.accent
    end
    button:SetBackdropColor(Color(fill))
    button:SetBackdropBorderColor(Color(edge))
    if button.filterMenu then
        button.arrow:SetTextColor(Color(disabled and colors.muted or colors.accent))
    end
end

local function LeaveAction(button)
    button.actionHovered = nil
    PaintAction(button)
end

-- Navigation uses the tab palette. A view with toggle=true edits a value instead.
local function PaintTab(button)
    local colors = Theme.Colors
    local disabled = button.state == "disabled" or not button:IsEnabled()
    local selected = not disabled and button.state == "selected"
    local surface = disabled and colors.bg or selected and colors.selected
        or button.tabHovered and colors.toolbar or colors.panel
    button:SetBackdropColor(Color(surface))
    button:SetBackdropBorderColor(0, 0, 0, 0)
    button.viewMarker:SetShown(selected and not button.tabGroup)
    if button.tabGroup and button.active then button.tabGroup.activeGap:SetShown(selected) end
end

local function SetTabState(button, state)
    button.state = state or "default"
    if button.state == "disabled" then button.tabHovered = nil end
    PaintTab(button)
    local selected = button.state == "selected" and button:IsEnabled()
    button.label:SetTextColor(Color(selected and Theme.Colors.accent or Theme.Colors.muted))
end

local function LeaveTab(button)
    button.tabHovered = nil
    PaintTab(button)
end

function Theme:CreateButton(parent, width, label, kind, options)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width or 84, self.Size.standard)
    Theme:ApplyPixelBackdrop(button)
    button.kind = kind or "default"
    if button.kind == "view" then
        local marker = self:CreatePixelRule(button, "horizontal", { color = self.Colors.accent, pixels = 2 })
        marker:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT")
        marker:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT")
        button.viewMarker = marker
    elseif button.kind == "character" then
        local marker = self:CreatePixelRule(button, "vertical", { color = self.Colors.accent, pixels = 2 })
        marker:SetPoint("TOPLEFT", 0, -self.Space.xxs)
        marker:SetPoint("BOTTOMLEFT", 0, self.Space.xxs)
        button.characterMarker = marker
        local highlight = button:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, 0.075)
        button:SetHighlightTexture(highlight)
    end
    button.label = self:CreateText(button, self.Font.body, self.Colors.text, button.characterMarker and "LEFT" or "CENTER")
    if button.characterMarker then
        button.label:SetPoint("LEFT", self.Space.sm, 0)
        button.label:SetPoint("RIGHT", -self.Space.xs, 0)
        button.label:SetWordWrap(false)
    else
        button.label:SetAllPoints()
    end
    button.SetText = function(control, text) control.label:SetText(text or "") end
    if forever and button.viewMarker and not (options and options.toggle) then
        button.SetState = SetTabState
        button:SetText(label)
        button:SetState("default")
        button:SetScript("OnEnter", function(control)
            control.tabHovered = control.state ~= "disabled" and control:IsEnabled()
            PaintTab(control)
        end)
        button:SetScript("OnLeave", LeaveTab)
        button:HookScript("OnHide", LeaveTab)
        button:HookScript("OnDisable", function(control)
            control.tabHovered = nil
            SetTabState(control, control.state)
        end)
        button:HookScript("OnEnable", function(control) SetTabState(control, control.state) end)
        return button
    end
    if self.Colors.controlEdge and (button.kind == "default" or button.kind == "secondary") then
        button.SetState = function(control, state)
            control.state = state or "default"
            if control.state == "disabled" then control.actionHovered = nil end
            PaintAction(control)
            local muted = control.state == "disabled" or (control.kind == "secondary"
                and not control.filterMenu and control.state == "default")
            control.label:SetTextColor(Color(muted and Theme.Colors.muted or Theme.Colors.text))
        end
        button:SetText(label)
        button:SetState("default")
        button:SetScript("OnEnter", function(control)
            control.actionHovered = control.state ~= "disabled" and control:IsEnabled()
            PaintAction(control)
        end)
        button:SetScript("OnLeave", LeaveAction)
        -- Chrome controls such as the borderless close button can take over painting.
        local actionState = button.SetState
        local function ResetAction(control)
            if control.SetState == actionState then LeaveAction(control) end
        end
        button:HookScript("OnHide", ResetAction)
        button:HookScript("OnDisable", ResetAction)
        button:HookScript("OnEnable", ResetAction)
        return button
    end
    button.SetState = function(control, state)
        control.state = state or "default"
        if control.characterMarker then
            local selected = control.state == "selected"
            local disabled = control.state == "disabled"
            control.characterMarker:SetShown(selected)
            local surface = selected and Theme.Colors.selected or (disabled and Theme.Colors.bg or Theme.Colors.nav)
            control:SetBackdropColor(Color(surface))
            control:SetBackdropBorderColor(0, 0, 0, 0)
            if disabled then control.label:SetTextColor(Color(Theme.Colors.muted))
            else control.label:SetTextColor(Theme:GetCharacterNameColor(control.characterClass)) end
            return
        end
        local border, fill = Theme.Colors.line, Theme.Colors.chrome
        if control.kind == "primary" then border, fill = Theme.Colors.accent, Theme.Colors.selected end
        if control.kind == "secondary" then border, fill = Theme.Colors.lineSoft, Theme.Colors.panel end
        if control.kind == "disclosure" then border, fill = Theme.Colors.lineSoft, Theme.Colors.bg end
        if control.kind == "danger" then border, fill = Theme.Colors.danger, Theme.Colors.dangerSurface end
        if control.state == "selected" then border, fill = Theme.Colors.accent, Theme.Colors.selected end
        if control.state == "disabled" then border, fill = Theme.Colors.lineSoft, Theme.Colors.bg end
        if control.viewMarker then
            local selected = control.state == "selected"
            control.viewMarker:SetShown(selected)
            local surface = selected and Theme.Colors.selected
                or (control.state == "disabled" and Theme.Colors.bg or Theme.Colors.panel)
            control:SetBackdropColor(Color(surface))
            control:SetBackdropBorderColor(Color(Theme.Colors.line))
            control.label:SetTextColor(Color(selected and Theme.Colors.text or Theme.Colors.muted))
        else
            control:SetBackdropColor(Color(fill)); control:SetBackdropBorderColor(Color(border))
            control.label:SetTextColor(Color(control.state == "disabled" and Theme.Colors.muted or Theme.Colors.text))
        end
    end
    button:SetText(label)
    button:SetState("default")
    button:SetScript("OnEnter", function(control)
        -- Hover may clarify the hit target, but must not overwrite semantic
        -- text colours (class, success, warning, and per-cell status colours).
        if control.characterMarker then return end
        if control.viewMarker then
            if control.state == "default" then control:SetBackdropColor(Color(Theme.Colors.toolbar)) end
        elseif control.state ~= "disabled" then
            control:SetBackdropBorderColor(Color(control.kind == "primary" and Theme.Colors.text or Theme.Colors.accent))
        end
    end)
    button:SetScript("OnLeave", function(control)
        if control.characterMarker then return end
        if control.viewMarker then
            if control.state == "default" then control:SetBackdropColor(Color(Theme.Colors.panel)) end
            return
        end
        local border = Theme.Colors.line
        if control.kind == "primary" then border = Theme.Colors.accent end
        if control.kind == "secondary" or control.kind == "disclosure" then border = Theme.Colors.lineSoft end
        if control.kind == "danger" then border = Theme.Colors.danger end
        if control.state == "selected" then border = Theme.Colors.accent end
        if control.state == "disabled" then border = Theme.Colors.lineSoft end
        control:SetBackdropBorderColor(Color(border))
    end)
    return button
end

-- Popup context menus (2026-12-19): one panel of flat rows instead of
-- stacked bordered buttons.  Rows are 24 units tall with body (16) text,
-- left-aligned with padding; hover draws a subtle fill and a 2 px accent bar
-- at the left edge; disabled rows are muted and never highlight.
Theme.MenuRow = { height = 24, padding = 12, inset = 4, separator = 9, highlight = { 1, 1, 1, 0.07 } }

function Theme:CreateMenuRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(self.MenuRow.height)
    row.fill = row:CreateTexture(nil, "BACKGROUND")
    row.fill:SetAllPoints(row)
    row.fill:SetColorTexture(Color(self.MenuRow.highlight))
    row.fill:Hide()
    row.bar = self:CreatePixelRule(row, "vertical", { color = self.Colors.accent, pixels = 2 })
    row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.bar:Hide()
    row.label = self:CreateText(row, self.Font.body, self.Colors.text, "LEFT")
    row.label:SetPoint("LEFT", row, "LEFT", self.MenuRow.padding, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", -self.MenuRow.padding, 0)
    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp") end
    row.SetText = function(control, text) control.label:SetText(text or "") end
    row.SetHover = function(control, hovered)
        hovered = hovered == true and control.state ~= "disabled"
        control.fill:SetShown(hovered); control.bar:SetShown(hovered)
    end
    row.SetState = function(control, state)
        control.state = state or "default"
        local disabled = control.state == "disabled"
        control:SetEnabled(not disabled)
        control.label:SetTextColor(Color(disabled and Theme.Colors.muted or Theme.Colors.text))
        control:SetHover(false)
    end
    row:SetScript("OnEnter", function(control) control:SetHover(true) end)
    row:SetScript("OnLeave", function(control) control:SetHover(false) end)
    -- A press that starts on a row is inside its menu, whatever the
    -- client's hit tests say (see BindMenuAutoClose).
    row:SetScript("OnMouseDown", function(control)
        local menu = control:GetParent()
        if menu then menu.yiboPressInside = true end
    end)
    row:SetState("default")
    return row
end

-- IsMouseInside(frame) -> true when the cursor is over a shown frame: the
-- region method Frame:IsMouseOver(), or the mouse focus being the frame or
-- one of its descendants.  Never the legacy global MouseIsOver: on the
-- Forever client it is missing or calls removed internals (2026-12-19).
function Theme:IsMouseInside(frame)
    if not (frame and frame.IsShown and frame:IsShown()) then return false end
    if frame.IsMouseOver then
        local ok, over = pcall(frame.IsMouseOver, frame)
        if ok and over then return true end
    end
    local focus
    if GetMouseFoci then
        local ok, list = pcall(GetMouseFoci)
        if ok and type(list) == "table" then focus = list[1] end
    end
    if not focus and GetMouseFocus then
        local ok, current = pcall(GetMouseFocus)
        if ok then focus = current end
    end
    local depth = 0
    while type(focus) == "table" and depth < 32 do
        if focus == frame then return true end
        focus = focus.GetParent and focus:GetParent() or nil
        depth = depth + 1
    end
    return false
end

-- NoteMenuOpened(menu): call on every open (also re-open while shown) so a
-- close check scheduled by an earlier press cannot hide the new menu.
function Theme:NoteMenuOpened(menu)
    menu.yiboMenuSerial = (menu.yiboMenuSerial or 0) + 1
    menu.yiboPressInside = nil
end

-- BindMenuAutoClose(menu, after?): a mouse press outside `menu` closes it.
-- The check is deferred one frame (after(0, ...), default C_Timer.After) so
-- a press on a row is never closed on mouse DOWN before its OnClick (mouse
-- UP) runs; a row press also flags itself (CreateMenuRow OnMouseDown).
function Theme:BindMenuAutoClose(menu, after)
    after = after or function(delay, callback)
        if C_Timer and C_Timer.After then C_Timer.After(delay, callback) else callback() end
    end
    pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_DOWN")
    menu:SetScript("OnEvent", function(control)
        if not control:IsShown() then return end
        local serial = control.yiboMenuSerial
        if Theme:IsMouseInside(control) then control.yiboPressInside = true end
        after(0, function()
            local inside = control.yiboPressInside == true
            control.yiboPressInside = nil
            if control.yiboMenuSerial ~= serial or not control:IsShown() then return end
            if not inside and not Theme:IsMouseInside(control) then control:Hide() end
        end)
    end)
    return menu
end

-- A 1 px rule between menu groups; callers anchor it.
function Theme:CreateMenuSeparator(parent)
    return self:CreatePixelRule(parent, "horizontal", { color = self.Colors.lineSoft, pixels = 1 })
end

-- Width of a menu panel whose rows show `labels`: widest label + padding on
-- both sides, at least minWidth.
function Theme:MeasureMenuWidth(labels, minWidth)
    local width = minWidth or 0
    for _, label in ipairs(labels or {}) do
        width = math.max(width, self:MeasureText(self.Font.body, label) + self.MenuRow.padding * 2)
    end
    return math.ceil(width)
end

-- Popups live under the shell rather than their controls, so track the
-- logical ancestry explicitly. Keep an open parent's submenu, close peers.
local openDropdowns = setmetatable({}, { __mode = "k" })
local function IsDropdownDescendant(control, menu)
    local parent = control:GetParent()
    while parent do
        if parent == menu then return true end
        parent = parent:GetParent()
    end
    return false
end

local function TrackDropdown(dropdown)
    if Theme.Colors.controlEdge and not dropdown.characterMarker then
        dropdown.filterMenu = dropdown.menu
        dropdown:SetState("default")
        local function Refresh() PaintAction(dropdown) end
        dropdown.menu:HookScript("OnShow", Refresh)
        dropdown.menu:HookScript("OnHide", Refresh)
    end
    dropdown.menu:HookScript("OnShow", function()
        local close = {}
        for other in pairs(openDropdowns) do
            if other ~= dropdown and not IsDropdownDescendant(dropdown, other.menu) then
                close[#close + 1] = other
            end
        end
        for _, other in ipairs(close) do other.menu:Hide() end
        openDropdowns[dropdown] = true
    end)
    dropdown.menu:HookScript("OnHide", function()
        openDropdowns[dropdown] = nil
        local close = {}
        for other in pairs(openDropdowns) do
            if IsDropdownDescendant(other, dropdown.menu) then close[#close + 1] = other end
        end
        for _, other in ipairs(close) do other.menu:Hide() end
    end)
end

function Theme:CreateDropdown(parent, width, options, kind)
    local characterPicker = kind == "character"
    local dropdown = self:CreateButton(parent, width or 220, "", characterPicker and "character" or "secondary")
    dropdown.arrow = self:CreateText(dropdown, self.Font.assist, self.Colors.muted, "RIGHT")
    -- ASCII is guaranteed by every supported WoW font; several CJK client
    -- fonts render the otherwise preferred triangle as an empty square.
    dropdown.arrow:SetPoint("RIGHT", -8, 0); dropdown.arrow:SetText("v")
    dropdown.inlineDropdown = forever and kind == "inline"
    if characterPicker or dropdown.inlineDropdown then dropdown.label:ClearAllPoints() end
    dropdown.label:SetPoint("LEFT", characterPicker and Theme.Space.sm or 10, 0)
    dropdown.label:SetPoint("RIGHT", dropdown.arrow, "LEFT", -6, 0)
    dropdown.options = {}
    dropdown.value = nil
    -- Keep popups inside the owning top-level shell.  A UIParent popup sits
    -- below our DIALOG account window and, for an interactive hover preview,
    -- also lies outside the mouse boundary that keeps that preview alive.
    local popupOwner = parent
    while popupOwner and popupOwner:GetParent() and popupOwner:GetParent() ~= UIParent do
        popupOwner = popupOwner:GetParent()
    end
    popupOwner = popupOwner or UIParent
    dropdown.menu = CreateFrame("Frame", nil, popupOwner, "BackdropTemplate")
    dropdown.menu:SetFrameStrata(popupOwner:GetFrameStrata() or "DIALOG")
    dropdown.menu:SetFrameLevel((popupOwner:GetFrameLevel() or 0) + 30)
    dropdown.menu:SetToplevel(true)
    dropdown.menu:EnableMouse(true)
    Theme:ApplyPixelBackdrop(dropdown.menu)
    dropdown.menu:SetBackdropColor(Color(self.Colors.panel)); dropdown.menu:SetBackdropBorderColor(Color(self.Colors.line))
    dropdown.menu:Hide()
    dropdown.menu.buttons = {}
    TrackDropdown(dropdown)
    function dropdown:SetOptions(nextOptions)
        local inset, rowHeight = Theme.Space.xs, Theme.Size.standard
        self.options = nextOptions or {}
        local pageSize = self.menuPageSize or math.max(1, #self.options)
        local pages = math.max(1, math.ceil(#self.options / pageSize))
        self.menuPage = math.max(1, math.min(self.menuPage or 1, pages))
        local first, used = (self.menuPage - 1) * pageSize + 1, 0
        for _, button in ipairs(self.menu.buttons) do button:Hide() end
        for optionIndex = first, math.min(#self.options, first + pageSize - 1) do
            used = used + 1
            local index, option = used, self.options[optionIndex]
            local button = self.menu.buttons[index]
            if not button then
                button = Theme:CreateButton(self.menu, 1, "", characterPicker and "character" or "secondary")
                self.menu.buttons[index] = button
            end
            button:SetFrameLevel((dropdown.menu:GetFrameLevel() or 0) + 1)
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", inset, -inset - (index - 1) * rowHeight); button:SetPoint("RIGHT", -inset, 0)
            button.characterClass = characterPicker and option.class or nil
            button:SetText(option.label or tostring(option.value or ""))
            button:SetEnabled(not option.disabled)
            button:SetState(option.disabled and "disabled" or (option.value == self.value and "selected" or "default"))
            button.option = option
            button:SetScript("OnClick", function()
                if option.disabled then return end
                self:SetValue(option.value)
                self.menu:Hide()
                if type(self.onValueChanged) == "function" then self.onValueChanged(option.value, option) end
            end)
            button:Show()
        end
        local footerTop = inset + used * rowHeight + Theme.Space.xs
        if pages > 1 and not self.menu.previous then
            self.menu.previous = Theme:CreateButton(self.menu, 50, "<", "secondary")
            self.menu.next = Theme:CreateButton(self.menu, 50, ">", "secondary")
            self.menu.pageText = Theme:CreateText(self.menu, Theme.Font.assist, Theme.Colors.muted, "CENTER")
            self.menu.previous:SetScript("OnClick", function() self.menuPage = self.menuPage - 1; self:SetOptions(self.options) end)
            self.menu.next:SetScript("OnClick", function() self.menuPage = self.menuPage + 1; self:SetOptions(self.options) end)
        end
        if self.menu.previous then
            self.menu.previous:SetFrameLevel(self.menu:GetFrameLevel() + 1); self.menu.next:SetFrameLevel(self.menu:GetFrameLevel() + 1)
            self.menu.previous:ClearAllPoints(); self.menu.previous:SetPoint("TOPLEFT", inset, -footerTop)
            self.menu.next:ClearAllPoints(); self.menu.next:SetPoint("TOPRIGHT", -inset, -footerTop)
            self.menu.pageText:ClearAllPoints(); self.menu.pageText:SetPoint("TOPLEFT", 58, -footerTop); self.menu.pageText:SetPoint("TOPRIGHT", -58, -footerTop); self.menu.pageText:SetHeight(30)
            self.menu.pageText:SetText(self.menuPage .. "/" .. pages)
            self.menu.previous:SetEnabled(self.menuPage > 1); self.menu.next:SetEnabled(self.menuPage < pages)
            self.menu.previous:SetState(self.menuPage > 1 and "default" or "disabled"); self.menu.next:SetState(self.menuPage < pages and "default" or "disabled")
            self.menu.previous:SetShown(pages > 1); self.menu.next:SetShown(pages > 1); self.menu.pageText:SetShown(pages > 1)
        end
        self.menu:SetHeight(inset * 2 + used * rowHeight + (pages > 1 and (Theme.Space.xs + rowHeight) or 0))
    end
    function dropdown:SetMenuPageSize(size)
        self.menuPageSize = size and math.max(1, math.floor(size)) or nil
        self.menuPage = 1; self:SetOptions(self.options)
    end
    function dropdown:SetValue(value)
        self.value = value
        local label, class = "", nil
        for _, option in ipairs(self.options) do
            if option.value == value then
                label, class = option.label or tostring(value), option.class
                break
            end
        end
        self.characterClass = characterPicker and class or nil
        self:SetText(label)
        if characterPicker then self:SetState(label ~= "" and "selected" or "default") end
        for _, button in ipairs(self.menu.buttons) do
            local option = button.option
            if option then button:SetState(option.disabled and "disabled" or (option.value == value and "selected" or "default")) end
        end
    end
    function dropdown:SetOnValueChanged(callback) self.onValueChanged = callback end
    dropdown:SetScript("OnClick", function(self)
        if self.menu:IsShown() then self.menu:Hide(); return end
        if self.menuPageSize then
            for index, option in ipairs(self.options) do if option.value == self.value then self.menuPage = math.floor((index - 1) / self.menuPageSize) + 1; break end end
        end
        local menuWidth = self:GetWidth()
        for _, option in ipairs(self.options) do
            menuWidth = math.max(menuWidth, Theme:MeasureText(Theme.Font.body, option.label or tostring(option.value or "")) + 24)
        end
        self.menu:ClearAllPoints(); self.menu:SetWidth(math.min(menuWidth, math.max(1, UIParent:GetWidth() - 32)))
        self.menu:SetClampedToScreen(true)
        self.menu:SetFrameLevel(math.max((popupOwner:GetFrameLevel() or 0) + 30, (self:GetFrameLevel() or 0) + 10))
        -- Render once with the final page, width and frame level. Positioning
        -- then uses this page's actual height, including a partial final page.
        self:SetOptions(self.options)
        local opensAbove = self.GetBottom and self:GetBottom() and (self:GetBottom() - 2 - self.menu:GetHeight()) < 16
        if opensAbove then self.menu:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 2) else self.menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2) end
        self.menu:Show(); self.menu:Raise()
    end)
    dropdown:HookScript("OnHide", function(control) control.menu:Hide() end)
    dropdown:SetOptions(options)
    return dropdown
end

-- A compact multi-select control used by dense settings rows.  It keeps the
-- summary on the row (for example “主表 2/3”) while the checkbox menu owns the
-- individual choices, so users never have to navigate to a second section.
function Theme:CreateMultiSelectDropdown(parent, width, options)
    local dropdown = self:CreateButton(parent, width or 140, "", "secondary")
    dropdown.arrow = self:CreateText(dropdown, self.Font.assist, self.Colors.muted, "RIGHT")
    dropdown.arrow:SetPoint("RIGHT", -8, 0); dropdown.arrow:SetText("v")
    dropdown.label:SetPoint("LEFT", 10, 0); dropdown.label:SetPoint("RIGHT", dropdown.arrow, "LEFT", -6, 0)
    dropdown.options, dropdown.summaryPrefix = {}, Core:Text("CORE.FIELD")
    local popupOwner = parent
    while popupOwner and popupOwner:GetParent() and popupOwner:GetParent() ~= UIParent do popupOwner = popupOwner:GetParent() end
    popupOwner = popupOwner or UIParent
    dropdown.menu = CreateFrame("Frame", nil, popupOwner, "BackdropTemplate")
    dropdown.menu:SetFrameStrata(popupOwner:GetFrameStrata() or "DIALOG")
    dropdown.menu:SetFrameLevel((popupOwner:GetFrameLevel() or 0) + 30)
    dropdown.menu:SetToplevel(true); dropdown.menu:EnableMouse(true)
    Theme:ApplyPixelBackdrop(dropdown.menu)
    dropdown.menu:SetBackdropColor(Color(self.Colors.panel)); dropdown.menu:SetBackdropBorderColor(Color(self.Colors.line))
    dropdown.menu:Hide(); dropdown.menu.checks = {}
    TrackDropdown(dropdown)
    function dropdown:SetSummary(prefix) self.summaryPrefix = prefix or Core:Text("CORE.FIELD") end
    local function ReadSelection(control)
        local selected, states = 0, {}
        for _, option in ipairs(control.options) do
            local checked = type(option.isSelected) == "function" and option.isSelected()
            states[option] = checked
            if checked then selected = selected + 1 end
        end
        return selected, states
    end
    function dropdown:RefreshSummary()
        local selected, states = ReadSelection(self)
        self:SetText(self.summaryPrefix .. " " .. selected .. "/" .. #self.options)
        for index, check in ipairs(self.menu.checks) do
            local option = (self.displayedOptions or self.options)[index]
            if option then check:SetChecked(states[option]) end
        end
    end
    function dropdown:RenderOptions()
        self.displayedOptions = {}
        for _, option in ipairs(self.options) do
            if #self.groups <= 1 or (option.group or Core:Text("CORE.GENERAL")) == self.activeGroup then self.displayedOptions[#self.displayedOptions + 1] = option end
        end
        local inset, rowHeight = Theme.Space.xs, Theme.Size.standard
        local top = #self.groups > 1 and (inset * 2 + rowHeight) or inset
        local selected, states = ReadSelection(self)
        for _, check in ipairs(self.menu.checks) do check:Hide() end
        for index, option in ipairs(self.displayedOptions) do
            local check = self.menu.checks[index]
            if not check then
                check = Theme:CreateCheckbox(self.menu, "")
                self.menu.checks[index] = check
            end
            check:SetFrameLevel((self.menu:GetFrameLevel() or 0) + 1)
            check:ClearAllPoints(); check:SetPoint("TOPLEFT", 8, -top - (index - 1) * rowHeight); check:SetPoint("RIGHT", -8, 0)
            check.label:SetText(option.title or "")
            check:SetChecked(states[option])
            check:SetScript("OnClick", function(control)
                local nextValue = not control:GetChecked()
                control:SetChecked(nextValue)
                if type(option.setSelected) == "function" then option.setSelected(nextValue) end
                self:RefreshSummary()
                if type(self.onSelectionChanged) == "function" then self.onSelectionChanged(option, nextValue) end
            end)
            check:Show()
        end
        self.menu:SetHeight(math.max(1, #self.displayedOptions) * rowHeight + top + inset)
        self:SetText(self.summaryPrefix .. " " .. selected .. "/" .. #self.options)
    end
    function dropdown:SetOptions(nextOptions)
        self.options, self.groups = nextOptions or {}, {}
        local seen = {}
        for _, option in ipairs(self.options) do
            local group = option.group or Core:Text("CORE.GENERAL")
            if not seen[group] then seen[group] = true; self.groups[#self.groups + 1] = group end
        end
        if not seen[self.activeGroup] then self.activeGroup = self.groups[1] end
        if #self.groups > 1 then
            if not self.groupSelector then
                self.groupSelector = Theme:CreateDropdown(self.menu, 150, {})
                self.groupSelector:SetPoint("TOPLEFT", 8, -5); self.groupSelector:SetPoint("TOPRIGHT", -8, -5)
                self.groupSelector:SetOnValueChanged(function(value) self.activeGroup = value; self:RenderOptions() end)
                self.menu:HookScript("OnHide", function() self.groupSelector.menu:Hide() end)
            end
            local choices = {}
            for _, group in ipairs(self.groups) do choices[#choices + 1] = { value = group, label = group } end
            self.groupSelector:SetOptions(choices); self.groupSelector:SetValue(self.activeGroup); self.groupSelector:Show()
        elseif self.groupSelector then self.groupSelector:Hide(); self.groupSelector.menu:Hide() end
        self:RenderOptions()
    end
    function dropdown:SetOnSelectionChanged(callback) self.onSelectionChanged = callback end
    dropdown:SetScript("OnClick", function(control)
        if control.menu:IsShown() then control.menu:Hide(); return end
        control:RefreshSummary(); control.menu:ClearAllPoints(); control.menu:SetWidth(control:GetWidth())
        local opensAbove = control:GetBottom() and (control:GetBottom() - 2 - control.menu:GetHeight()) < 0
        if opensAbove then control.menu:SetPoint("BOTTOMLEFT", control, "TOPLEFT", 0, 2) else control.menu:SetPoint("TOPLEFT", control, "BOTTOMLEFT", 0, -2) end
        control.menu:SetFrameLevel((popupOwner:GetFrameLevel() or 0) + 30); control.menu:Show(); control.menu:Raise()
    end)
    dropdown:HookScript("OnHide", function(control) control.menu:Hide() end)
    dropdown:SetOptions(options)
    return dropdown
end

if forever then
    function Theme:GetBusinessTabWidth(title)
        return math.max(112, self:MeasureText(self.Font.body, title) + self.Space.md * 2)
    end
end

-- The group owns one movable underline above its buttons.
function Theme:CreateBusinessTabs(parent, definitions, onSelect)
    local tabs = CreateFrame("Frame", nil, parent)
    local height = self.Size.action
    tabs:SetHeight(height)
    local inset = self.Geometry.mainInset
    tabs:SetPoint("TOPLEFT", inset, -inset)
    tabs:SetPoint("TOPRIGHT", -inset, -inset)
    tabs.buttons = {}
    local left = 0
    for _, definition in ipairs(definitions) do
        local id = definition.id
        local width = forever and self:GetBusinessTabWidth(definition.title)
            or math.max(definition.width or 112, self:MeasureText(self.Font.body, definition.title) + self.Space.md * 2)
        local button = self:CreateButton(tabs, width, definition.title, "view")
        if forever then button.tabGroup, button.businessWidth = tabs, width end
        button:SetSize(width, height)
        button:SetPoint("TOPLEFT", left, 0)
        button:SetScript("OnClick", function() if onSelect then onSelect(id) end end)
        tabs.buttons[id] = button
        left = left + width
    end
    if forever then
        -- Only page layouts call this; embedded strips own their button sizes.
        local naturalWidth = left
        function tabs:FitBusinessTabs(available)
            local scale = math.min(1, math.max(1, available) / math.max(1, naturalWidth))
            local x = 0
            for _, definition in ipairs(definitions) do
                local button = self.buttons[definition.id]
                local width = button.businessWidth * scale
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", x, 0)
                button:SetWidth(width)
                x = x + width
            end
            return x
        end
    end
    local overlay = CreateFrame("Frame", nil, tabs)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(tabs:GetFrameLevel() + 5)
    tabs.activeGap = self:CreatePixelRule(overlay, "horizontal", { color = self.Colors.accent, pixels = 2 })
    tabs.activeGap:Hide()

    function tabs:SetActive(id)
        local active = self.buttons[id]
        self.activeID = active and id or nil
        for _, button in pairs(self.buttons) do
            button.active = button == active
            if not forever or button.state ~= "disabled" then
                button:SetState(button.active and "selected" or "default")
            end
            button.viewMarker:Hide()
        end
        self.activeGap:SetShown(active ~= nil and (not forever or (active.state ~= "disabled" and active:IsEnabled())))
        if active then
            self.activeGap:ClearAllPoints()
            self.activeGap:SetPoint("BOTTOMLEFT", active, "BOTTOMLEFT")
            self.activeGap:SetPoint("BOTTOMRIGHT", active, "BOTTOMRIGHT")
        end
    end
    return tabs
end

-- Adaptive single choice (`adaptive-choice:1`, API15).  The same option list is
-- shown as segmented view buttons while every label fits the width the page
-- gives it, and as a Core dropdown once it does not -- the same rule the
-- account matrix applies to character columns.  Labels are never clipped and
-- the page keeps one value and one callback for both presentations.
-- settings: { height, minTabWidth, dropdownMinWidth, dropdownMaxWidth, onSelect }
function Theme:CreateAdaptiveChoice(parent, settings)
    settings = settings or {}
    local theme = self
    local control = CreateFrame("Frame", nil, parent)
    local tabMode = forever and not settings.toggle and settings.kind ~= "character"
    control.choiceHeight = tonumber(settings.height) or self.Size.standard
    control:SetHeight(control.choiceHeight)
    control.options, control.buttons, control.mode = {}, {}, "tabs"
    control.onValueChanged = settings.onSelect
    control.tabs = CreateFrame("Frame", nil, control)
    control.tabs:SetPoint("TOPLEFT")
    control.tabs:SetHeight(control.choiceHeight)
    control.dropdown = self:CreateDropdown(control, tonumber(settings.dropdownMinWidth) or 160, {})
    control.dropdown:SetPoint("TOPLEFT")
    control.dropdown:SetHeight(control.choiceHeight)
    control.dropdown:Hide()

    local function Select(value, option)
        control:SetValue(value)
        if type(control.onValueChanged) == "function" then control.onValueChanged(value, option) end
    end
    control.dropdown:SetOnValueChanged(Select)

    local function TabWidth(option)
        local label = option.label or tostring(option.value or "")
        return math.ceil(math.max(tonumber(settings.minTabWidth) or 0, theme:MeasureText(theme.Font.body, label) + theme.Space.md * 2))
    end

    function control:SetOptions(options)
        self.options = options or {}
        for index, option in ipairs(self.options) do
            local button = self.buttons[index]
            if not button then
                button = theme:CreateButton(self.tabs, 1, "", "view", settings)
                self.buttons[index] = button
            end
            button.option = option
            if tabMode then button:SetEnabled(not option.disabled) end
            button:SetText(option.label or tostring(option.value or ""))
            button:SetScript("OnClick", function(clicked)
                if tabMode and not clicked:IsEnabled() then return end
                Select(clicked.option.value, clicked.option)
            end)
        end
        for index = #self.options + 1, #self.buttons do self.buttons[index]:Hide(); self.buttons[index].option = nil end
        self.dropdown:SetOptions(self.options)
        self:SetValue(self.value)
    end

    function control:SetValue(value)
        self.value = value
        for _, button in ipairs(self.buttons) do
            if button.option then
                local disabled = tabMode and button.option.disabled
                button:SetState(disabled and "disabled" or button.option.value == value and "selected" or "default")
            end
        end
        self.dropdown:SetValue(value)
    end

    function control:GetValue() return self.value end
    function control:GetMode() return self.mode end
    function control:SetOnValueChanged(callback) self.onValueChanged = callback end

    -- Width the complete segmented row needs; the threshold for tab mode.
    function control:GetTabsWidth()
        local total = 0
        for _, option in ipairs(self.options) do total = total + TabWidth(option) end
        return total
    end

    -- Width a dropdown needs to show the longest label without clipping.
    function control:GetDropdownWidth(available)
        local widest = tonumber(settings.dropdownMinWidth) or 160
        for _, option in ipairs(self.options) do
            widest = math.max(widest, theme:MeasureText(theme.Font.body, option.label or tostring(option.value or "")) + 40)
        end
        widest = math.min(widest, tonumber(settings.dropdownMaxWidth) or widest)
        return math.ceil(math.max(1, math.min(widest, tonumber(available) or widest)))
    end

    -- Chooses the presentation for `width` and returns mode, used width, height.
    function control:Layout(width)
        width = math.max(1, tonumber(width) or self:GetWidth() or 1)
        local needed = self:GetTabsWidth()
        local useTabs = #self.options > 0 and needed <= width + 0.0001
        self.mode = useTabs and "tabs" or "dropdown"
        self.tabs:SetShown(useTabs)
        self.dropdown:SetShown(not useTabs)
        local used
        if useTabs then
            local left = 0
            for index, option in ipairs(self.options) do
                local button, buttonWidth = self.buttons[index], TabWidth(option)
                button:ClearAllPoints(); button:SetPoint("TOPLEFT", self.tabs, "TOPLEFT", left, 0)
                button:SetSize(buttonWidth, self.choiceHeight)
                button:Show()
                left = left + buttonWidth
            end
            self.tabs:SetWidth(math.max(1, left))
            used = left
        else
            if self.dropdown.menu then self.dropdown.menu:Hide() end
            used = self:GetDropdownWidth(width)
            self.dropdown:SetSize(used, self.choiceHeight)
        end
        self:SetSize(math.max(1, used), self.choiceHeight)
        return self.mode, used, self.choiceHeight
    end

    control:SetOptions(settings.options)
    if settings.kind == "character" then self:ApplyCharacterChoice(control, settings) end
    return control
end

-- `adaptive-choice:2`: the character kind. The same single choice is shown
-- as the page's own vertical character roster while the surface is wide
-- enough and as a Core character dropdown when it is not. Core owns the
-- value, the callback, the dropdown (character style, paged menu) and the
-- list ↔ dropdown decision; the page draws only its roster rows, because
-- each roster carries page data (level, counts, risk). Rows report clicks
-- through control:Select(value), so both presentations share one callback.
-- settings: { kind = "character", listMinWidth, dropdownWidth, menuPageSize, onSelect }
function Theme:ApplyCharacterChoice(control, settings)
    local theme = self
    control.choiceKind = "character"
    control.tabs:Hide()
    control.dropdown:Hide()
    -- Replace the generic dropdown with the character-styled one.
    local old = control.dropdown
    control.dropdown = self:CreateDropdown(control, tonumber(settings.dropdownWidth) or 240, {}, "character")
    control.dropdown:SetPoint("TOPLEFT")
    control.dropdown:SetHeight(control.choiceHeight)
    control.dropdown:SetMenuPageSize(tonumber(settings.menuPageSize) or 8)
    control.dropdown:SetOnValueChanged(function(value, option) control:Select(value, option) end)
    old:SetOnValueChanged(nil); old:Hide()
    control.mode = "list"

    function control:Select(value, option)
        self:SetValue(value)
        if type(self.onValueChanged) == "function" then self.onValueChanged(value, option) end
    end

    function control:SetOptions(options)
        self.options = options or {}
        self.dropdown:SetOptions(self.options)
        self.dropdown:SetValue(self.value)
    end

    function control:SetValue(value)
        self.value = value
        self.dropdown:SetValue(value)
    end

    -- Wide enough for the roster beside the content → "list"; otherwise
    -- "dropdown". `options.compact` lets a page that measures its own
    -- content (e.g. a grid that must keep N columns) decide explicitly.
    function control:Layout(width, layoutOptions)
        width = math.max(1, tonumber(width) or self.layoutWidth or 1)
        self.layoutWidth = width
        local compact = layoutOptions and layoutOptions.compact
        if compact == nil then
            compact = width < (tonumber(settings.listMinWidth) or theme.Geometry.characterRosterMinWidth)
        end
        self.mode = compact and "dropdown" or "list"
        local showDropdown = compact and #self.options > 0
        self.dropdown:SetShown(showDropdown)
        if not showDropdown and self.dropdown.menu then self.dropdown.menu:Hide() end
        local used = 0
        if showDropdown then
            used = math.max(1, math.min(tonumber(settings.dropdownWidth) or 240, width))
            self.dropdown:SetWidth(used)
        end
        self:SetSize(math.max(1, used), showDropdown and self.choiceHeight or 1)
        self:SetShown(showDropdown)
        return self.mode, used, showDropdown and self.choiceHeight or 0
    end

    function control:IsList() return self.mode == "list" end
    control:SetOptions(settings.options)
    return control
end
Core.Capabilities:Register("adaptive-choice", 2)
Core.Capabilities:Register("character-header-icon", 1)

-- CreateValueSlider(parent, width, settings) -> horizontal pixel slider with
-- a value label on its right (2026-12-18, hub icon size / collapsed size).
-- settings (also accepted by control:Configure for pooled rows): min, max,
-- step (default 1), value, format(value) -> text, onChange(value) while
-- dragging (live preview), onCommit(value) once the mouse is released or a
-- wheel step lands.  Values are snapped to `step` and clamped.
-- control:SetValueQuiet(value) updates without callbacks; control:SetValue
-- (value, commit?) behaves like the player moved it.
function Theme:CreateValueSlider(parent, width, settings)
    local control = CreateFrame("Frame", nil, parent)
    control:SetSize(width or 200, self.Size.standard)
    local bar = CreateFrame("Slider", nil, control, "BackdropTemplate")
    bar:SetOrientation("HORIZONTAL")
    bar:SetHeight(10)
    bar:SetPoint("LEFT", control, "LEFT", 0, 0)
    bar:SetPoint("RIGHT", control, "RIGHT", -44, 0)
    if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
    Theme:ApplyPixelBackdrop(bar)
    bar:SetBackdropColor(Color(self.Colors.bg))
    bar:SetBackdropBorderColor(Color(self.Colors.lineSoft))
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(8, 14)
    thumb:SetColorTexture(Color(self.Colors.accent))
    bar:SetThumbTexture(thumb)
    if bar.EnableMouseWheel then bar:EnableMouseWheel(true) end
    control.bar = bar
    control.valueText = self:CreateText(control, self.Font.assist, self.Colors.text, "RIGHT")
    control.valueText:SetPoint("RIGHT", control, "RIGHT", 0, 0)
    control.valueText:SetWidth(40)
    local quiet = false
    function control:Snap(value)
        local low, high, step = self.min, self.max, self.step
        value = tonumber(value) or low
        value = low + math.floor((value - low) / step + 0.5) * step
        return math.max(low, math.min(high, value))
    end
    function control:GetValue() return self.value end
    function control:SetValueQuiet(value)
        value = self:Snap(value)
        self.value = value
        quiet = true
        bar:SetValue(value)
        quiet = false
        self.valueText:SetText((self.format or tostring)(value))
    end
    function control:SetValue(value, commit)
        value = self:Snap(value)
        local changed = value ~= self.value
        self:SetValueQuiet(value)
        if changed and self.onChange then self.onChange(value) end
        if commit then self:Commit() end
    end
    function control:Commit()
        if self.onCommit and self.value ~= self.committed then
            self.committed = self.value
            self.onCommit(self.value)
        end
    end
    function control:Configure(options)
        options = options or {}
        self.min, self.max = tonumber(options.min) or 0, tonumber(options.max) or 1
        self.step = tonumber(options.step) or 1
        self.format, self.onChange, self.onCommit = options.format, options.onChange, options.onCommit
        bar:SetMinMaxValues(self.min, self.max)
        bar:SetValueStep(self.step)
        local value = options.value
        if value == nil then value = self.value or self.min end
        self:SetValueQuiet(value)
        self.committed = self.value
    end
    bar:SetScript("OnValueChanged", function(_, value)
        if quiet then return end
        value = control:Snap(value)
        if value == control.value then return end
        control:SetValueQuiet(value)
        if control.onChange then control.onChange(value) end
    end)
    bar:SetScript("OnMouseUp", function() control:Commit() end)
    bar:SetScript("OnMouseWheel", function(_, delta)
        control:SetValue((control.value or control.min) + (delta > 0 and control.step or -control.step), true)
    end)
    control:Configure(settings)
    return control
end

function Theme:CreateCheckbox(parent, label)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(190, self.Size.standard)
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    -- The outer button only owns hit-testing and its label.  Rendering this
    -- texture without an explicit alpha defaults to an opaque white strip.
    button:SetBackdropColor(0, 0, 0, 0)
    button.box = CreateFrame("Frame", nil, button, "BackdropTemplate")
    button.box:SetSize(16, 16); button.box:SetPoint("LEFT", 0, 0)
    Theme:ApplyPixelBackdrop(button.box)
    button.mark = button.box:CreateTexture(nil, "OVERLAY")
    button.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    button.mark:SetPoint("CENTER")
    button.mark:SetSize(16, 16)
    button.mark:SetVertexColor(Color(self.Colors.bg))
    button.mixed = button.box:CreateTexture(nil, "OVERLAY")
    button.mixed:SetColorTexture(Color(self.Colors.accent))
    button.mixed:SetSize(8, 2)
    button.mixed:SetPoint("CENTER")
    button.label = self:CreateText(button, self.Font.body, self.Colors.text, "LEFT"); button.label:SetPoint("LEFT", button.box, "RIGHT", 8, 0); button.label:SetPoint("RIGHT", 0, 0); button.label:SetText(label or "")
    button.checked = false
    button.checkState = "unchecked"
    button.RefreshVisual = function(control)
        if type(control.visualizer) == "function" then
            control.visualizer(control)
            return
        end
        local partial = control.checkState == "partial"
        local color = (control.checked or partial) and Theme.Colors.accent or Theme.Colors.line
        control.box:SetBackdropColor(Color(control.checked and Theme.Colors.accent or Theme.Colors.chrome))
        control.box:SetBackdropBorderColor(Color(color))
    end
    button.SetCheckState = function(control, state)
        state = state == "partial" and "partial" or (state == "checked" and "checked" or "unchecked")
        control.checkState = state
        control.checked = state == "checked"
        control.mark:SetShown(state == "checked")
        control.mixed:SetShown(state == "partial")
        control:RefreshVisual()
    end
    button.GetCheckState = function(control) return control.checkState end
    button.SetChecked = function(control, checked) control:SetCheckState(checked and "checked" or "unchecked") end
    button.GetChecked = function(control) return control.checked end
    button:SetChecked(false)
    button:SetScript("OnClick", function(control) control:SetChecked(control:GetCheckState() ~= "checked") end)
    button:SetScript("OnEnter", function(control)
        if not control.disableHoverAccent then control.box:SetBackdropBorderColor(Color(Theme.Colors.accent)) end
    end)
    button:SetScript("OnLeave", function(control) control:SetCheckState(control:GetCheckState()) end)
    return button
end

local function AnchorUsesRight(point)
    return type(point) == "string" and string.find(point, "RIGHT", 1, true) ~= nil
end

local function ApplyGutterAnchors(frame, state)
    if not (frame and state and frame._yiboGutterPoints) then return end
    state.applying = true
    frame._yiboNativeClearAllPoints(frame)
    for _, original in ipairs(frame._yiboGutterPoints) do
        local point = {}
        for index = 1, #original do point[index] = original[index] end
        if state.visible and AnchorUsesRight(point[1]) then
            if type(point[2]) == "number" then
                point[2] = point[2] - state.width
            elseif point[2] ~= nil and type(point[3]) == "string" then
                point[4] = (tonumber(point[4]) or 0) - state.width
                point[5] = tonumber(point[5]) or 0
            elseif point[2] ~= nil then
                point[3], point[4], point[5] = point[1], -state.width, 0
            end
        end
        frame._yiboNativeSetPoint(frame, unpack(point))
    end
    state.applying = nil
end

local function CaptureGutterAnchors(frame, state)
    if not frame or frame._yiboGutterState then return end
    frame._yiboGutterState = state
    frame._yiboGutterPoints = {}
    -- BindScrollbarGutter is commonly called after a table header has already
    -- been anchored. Preserve those points before wrapping SetPoint; otherwise
    -- the first asynchronous gutter refresh clears every anchor and collapses
    -- the header (and its dependent scroll frame) to zero width/height.
    if type(frame.GetNumPoints) == "function" and type(frame.GetPoint) == "function" then
        for index = 1, frame:GetNumPoints() do
            frame._yiboGutterPoints[#frame._yiboGutterPoints + 1] = { frame:GetPoint(index) }
        end
    end
    frame._yiboNativeSetPoint = frame.SetPoint
    frame._yiboNativeClearAllPoints = frame.ClearAllPoints
    frame.SetPoint = function(control, ...)
        if not state.applying then
            local point = { ... }
            control._yiboGutterPoints[#control._yiboGutterPoints + 1] = point
        end
        ApplyGutterAnchors(control, state)
    end
    frame.ClearAllPoints = function(control)
        if not state.applying then control._yiboGutterPoints = {} end
        control._yiboNativeClearAllPoints(control)
    end
end

-- Scroll frames intentionally avoid UIPanelScrollFrameTemplate so every hosted
-- page keeps the same compact teal track and thumb instead of the Blizzard art.
function Theme:CreateScrollFrame(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:SetClipsChildren(true)
    scroll:EnableMouseWheel(true)

    local gutter = { width = self.Geometry.scrollbarGutter, visible = false, frames = {} }
    CaptureGutterAnchors(scroll, gutter)
    gutter.frames[1] = scroll
    function scroll:BindScrollbarGutter(...)
        for index = 1, select("#", ...) do
            local frame = select(index, ...)
            if frame then
                CaptureGutterAnchors(frame, gutter)
                gutter.frames[#gutter.frames + 1] = frame
            end
        end
    end
    local function SetGutterVisible(visible)
        if gutter.visible == visible then return end
        gutter.visible = visible
        for _, frame in ipairs(gutter.frames) do ApplyGutterAnchors(frame, gutter) end
    end

    -- Keep the scrollbar outside the scroll child's data viewport.  It uses
    -- the page's right matrix inset, so a visible thumb cannot cover the
    -- last character column and a hidden thumb leaves no phantom gutter.
    local bar = CreateFrame("Slider", nil, parent, "BackdropTemplate")
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(14)
    -- The track occupies the dynamic 14px gutter.  When no overflow exists
    -- the gutter is released and the hidden track reserves no table width.
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 1, -2)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 1, 2)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
    Theme:ApplyPixelBackdrop(bar)
    bar:SetBackdropColor(Color(self.Colors.bg))
    bar:SetBackdropBorderColor(Color(self.Colors.lineSoft))
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(10, 24)
    thumb:SetColorTexture(Color(self.Colors.muted))
    bar:SetThumbTexture(thumb)
    bar:SetScript("OnEnter", function(control) control:GetThumbTexture():SetColorTexture(Color(Theme.Colors.text)) end)
    bar:SetScript("OnLeave", function(control) control:GetThumbTexture():SetColorTexture(Color(Theme.Colors.muted)) end)

    local syncing = false
    -- WoW frame coordinates may differ by a fractional UI-scale pixel.  Do
    -- not turn that rounding residue into a visible, but effectively useless,
    -- scrollbar on an otherwise fully fitted surface.
    local SCROLL_RANGE_EPSILON = 1
    function scroll:UpdateScrollbar()
        -- The scrollbar is a sibling of the scroll frame, so hiding the
        -- scroll frame alone cannot suppress a delayed refresh callback from
        -- a previous layout. Never let that callback resurrect the track
        -- while this surface is not visible (for example during hover).
        if not self:IsShown() then
            bar:Hide()
            SetGutterVisible(false)
            return 0
        end
        local viewportHeight = self:GetHeight() or 0
        -- Anchored frames can refresh once before WoW has resolved their
        -- final height.  A zero-height viewport must not be interpreted as
        -- a fully overflowing list, or it leaves a phantom scrollbar behind.
        local range = viewportHeight > 1 and (self:GetVerticalScrollRange() or 0) or 0
        if self.contentHeight and viewportHeight > 1 then range = math.max(0, self.contentHeight - viewportHeight) end
        local visibleRange = range > SCROLL_RANGE_EPSILON and range or 0
        self.scrollRange = visibleRange
        bar:SetMinMaxValues(0, visibleRange)
        bar:SetValue(math.min(self:GetVerticalScroll() or 0, visibleRange))
        if visibleRange == 0 then self:SetVerticalScroll(0) end
        bar:SetShown(visibleRange > 0)
        SetGutterVisible(visibleRange > 0)
        return visibleRange
    end
    function scroll:RefreshScrollbar()
        if self.scrollbarRefreshPending then return end
        self.scrollbarRefreshPending = true
        local function Refresh()
            scroll.scrollbarRefreshPending = nil
            scroll:UpdateScrollbar()
        end
        if C_Timer and C_Timer.After then C_Timer.After(0, Refresh) else Refresh() end
    end
    function scroll:SetContentHeight(height)
        self.contentHeight = math.max(0, tonumber(height) or 0)
        self:RefreshScrollbar()
        Theme.ReanchorViewportOutline(self)
    end
    scroll:SetScript("OnVerticalScroll", function(control, offset)
        if not syncing then
            syncing = true; bar:SetValue(offset); syncing = false
        end
    end)
    bar:SetScript("OnValueChanged", function(_, value)
        if not syncing then
            syncing = true; scroll:SetVerticalScroll(value); syncing = false
        end
    end)
    scroll:SetScript("OnMouseWheel", function(control, delta)
        local step = Theme.Size.standard * 2
        local range = control.scrollRange or control:GetVerticalScrollRange()
        control:SetVerticalScroll(math.max(0, math.min(range, control:GetVerticalScroll() - delta * step)))
    end)
    scroll:SetScript("OnSizeChanged", function(control) control:RefreshScrollbar() end)
    -- The track is a sibling, so it must follow the viewport's visibility.
    -- Keep the offset while hidden so tab changes preserve reading position.
    scroll:HookScript("OnHide", function() bar:Hide(); SetGutterVisible(false) end)
    scroll:HookScript("OnShow", function(control) control:RefreshScrollbar() end)
    local nativeSetScrollChild = scroll.SetScrollChild
    scroll.SetScrollChild = function(control, child)
        nativeSetScrollChild(control, child)
        child:HookScript("OnSizeChanged", function() control:RefreshScrollbar() end)
        control:RefreshScrollbar()
    end
    scroll.ScrollBar = bar
    return scroll
end

function Theme:FillTooltip(tooltip, title, lines)
    tooltip:ClearLines()
    local red, green, blue = Color(Theme.Colors.text)
    if title then tooltip:AddLine(title, red, green, blue) end
    for _, line in ipairs(lines or {}) do
        if type(line) ~= "table" then
            tooltip:AddLine(line, red, green, blue, true)
        elseif line.kind == "spacer" then
            tooltip:AddLine(" ")
        elseif line.kind == "pair" then
            local labelColor = line.labelColor or Theme.Colors.muted
            local valueColor = line.valueColor or Theme.Colors.text
            local lr, lg, lb = Color(labelColor)
            local vr, vg, vb = Color(valueColor)
            tooltip:AddDoubleLine(tostring(line.label or ""), tostring(line.value or ""), lr, lg, lb, vr, vg, vb)
        elseif line.kind == "section" then
            local sr, sg, sb = Color(line.color or Theme.Colors.accent)
            tooltip:AddLine(tostring(line.text or ""), sr, sg, sb)
        else
            local tr, tg, tb = Color(line.color or Theme.Colors.text)
            tooltip:AddLine(tostring(line.text or ""), tr, tg, tb, line.wrap ~= false)
        end
    end
end

function Theme:ShowTooltip(owner, title, lines, anchor)
    if not owner or not GameTooltip then return false end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:SetFrameStrata("TOOLTIP")
    GameTooltip:SetFrameLevel((owner:GetFrameLevel() or 0) + 20)
    -- Blizzard's tooltip background is intentionally translucent, but that
    -- makes dense account matrices show through the labels. Add a scoped
    -- near-opaque underlay for Yibo tooltips only; it stays behind the native
    -- border and all tooltip text.
    if not GameTooltip.YiboOpaqueBackground then
        local background = GameTooltip:CreateTexture(nil, "BACKGROUND", nil, -7)
        background:SetPoint("TOPLEFT", GameTooltip, "TOPLEFT", 2, -2)
        background:SetPoint("BOTTOMRIGHT", GameTooltip, "BOTTOMRIGHT", -2, 2)
        GameTooltip.YiboOpaqueBackground = background
    end
    GameTooltip.YiboOpaqueBackground:SetColorTexture(Theme.Colors.bg[1], Theme.Colors.bg[2], Theme.Colors.bg[3], 0.98)
    GameTooltip.YiboOpaqueBackground:Show()
    self:FillTooltip(GameTooltip, title, lines)
    GameTooltip:Show()
    return true
end

function Theme:ShowFirstUseTooltip(key, owner, title, lines)
    if type(key) ~= "string" or key == "" or not Core.Database or not Core.Database:GetDB() then return false end
    local db = Core.Database:GetDB()
    db.settings = db.settings or {}
    db.settings.accountView = db.settings.accountView or {}
    local accountView = db.settings.accountView
    accountView.firstUseHints = type(accountView.firstUseHints) == "table" and accountView.firstUseHints or {}
    if accountView.firstUseHints[key] then return false end
    if not self:ShowTooltip(owner, title, lines, "ANCHOR_BOTTOM") then return false end
    accountView.firstUseHints[key] = true
    local shownOwner = owner
    if C_Timer and C_Timer.After then
        C_Timer.After(6, function()
            if GameTooltip and GameTooltip:GetOwner() == shownOwner then
                GameTooltip:Hide()
                if GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
            end
        end)
    end
    return true
end

function Theme:BindTooltip(control, title, lines)
    control.tooltipTitle, control.tooltipLines = title, lines
    control:SetScript("OnEnter", function(self)
        Theme:ShowTooltip(self, self.tooltipTitle, self.tooltipLines)
    end)
    control:SetScript("OnLeave", function()
        GameTooltip:Hide()
        if GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
    end)
end

function Theme:ClearTooltip(control)
    if not control then return end
    control.tooltipTitle, control.tooltipLines = nil, nil
    control:SetScript("OnEnter", nil)
    control:SetScript("OnLeave", nil)
end
