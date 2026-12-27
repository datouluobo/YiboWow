local Core = _G.YiboCore
if Core.FloatingFrames then return end

-- Floating display frames (design §6.4-6.6, §7.1, §3.8).  One WoW frame per
-- settings.floatingDisplay frame: item frames render Core.FloatingReadings
-- display models, feed frames render Core.FloatingFeeds rows.  This file owns
-- placement (9-grid anchor + offset relative to UIParent, clamped to the
-- screen), stable width, appearance, Alt detail tooltips, feed clicks and
-- the runtime show/hide switch.  Data, reads and throttling stay in the
-- runtimes; they are told which frames are actually shown through
-- SetFrameVisible.  Collapse/badge (§6.7) and display conditions (§7.2) live
-- here too: a collapsed frame renders a small icon/dot/bar at its anchor
-- corner and keeps its reads (the badge needs data); a frame hidden by a
-- condition stops its reads.  Placement mode (§6.1-6.4) lives in
-- UI/FloatingLayout.lua; this file only honours SetEditMode and offers the
-- quick entries (hover / Alt 编辑摆放 and 收缩 buttons, collapsed widget
-- right-click menu) and
-- forwards Alt presses for Alt move (FloatingLayout:AltMouseDown).
-- An enabled feed frame is always drawn, with a title + muted placeholder
-- line when it has no rows (§3.8); only empty item frames stay hidden.
--
-- mouseoverFade limitation: item frames are click-through, so hover can only
-- be detected while Alt is held (the frame then takes the mouse).  Without
-- Alt a click-through frame never fades on hover.
local FF = { _widgets = {}, _active = {}, _dirty = {}, _widthCache = {}, _allShown = true,
    _collapsedWidgets = {}, _attention = {}, _combatExpanded = {}, _env = {} }
Core.FloatingFrames = FF

-- Body text size of every floating frame: Theme's standard body size (16),
-- the same as account-window data text (12 until 2026-12-18; at most UI
-- scales 12 UI units rendered as 9-11 physical pixels of CJK text).
FF.BASE_FONT = Core.UITheme and Core.UITheme.Font and Core.UITheme.Font.body or 16
FF.PADDING = 6
FF.GAP = 10
FF.MARKER = 4
FF.SCREEN_MARGIN = 4
FF.FEED_MIN_WIDTH = 120
FF.FEED_MAX_WIDTH = 30 * FF.BASE_FONT
-- Collapsed tooltip (§6.7): at most this many rows, then 还有 N 项.
FF.TOOLTIP_ROWS = 8
FF.DEFAULT_LAYOUT = { anchor = "TOPRIGHT", x = -24, y = -180 }
-- Feed frames placed by a provider's defaultAnchor on a side edge (LEFT /
-- RIGHT, vertically centred) start clear of the vertical side action bars
-- (two Blizzard or Bartender bars are ~80 units wide); at -24 a collapsed
-- 24 px icon sat under them (2026-12-18 MoP report).
FF.SIDE_EDGE_INSET = 120
-- Floating widgets draw above other MEDIUM-strata frames created earlier.
FF.FRAME_LEVEL = 20
FF.ANCHORS = {
    TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 },
    LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
    BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}
-- Same enum and values as the entry bar background.
FF.BACKGROUNDS = {
    theme = "panel", black = { 0, 0, 0 }, charcoal = { 0.08, 0.08, 0.08 },
    navy = { 0.025, 0.06, 0.14 }, forest = { 0.025, 0.10, 0.065 },
}
FF.OUTLINE_FLAGS = { none = "", thin = "OUTLINE", thick = "THICKOUTLINE" }
FF.ROW_SPACING = { standard = 6, compact = 2 }

-- Appearance defaults (design §7.1): the single source.  Saved frames keep
-- only the keys the player changed; settings.floatingDisplay.defaults.
-- appearance may override these globally.  FloatingReadings falls back to
-- this table for countMode / progressMode / showNotApplicable.
FF.APPEARANCE_DEFAULTS = {
    background = true, backgroundColor = "theme", backgroundAlpha = 0.55, border = false,
    outline = "none", shadow = true, fontScale = 1.0, alpha = 1.0, spacing = "standard",
    characterName = "auto", classColor = true, align = "split",
    countMode = "auto", progressMode = "fraction", showNotApplicable = false,
    collapseStyle = "icon", collapseIcon = nil, collapseSize = 24, badge = "attention", collapsedMouse = true,
    badgeFlash = true, maxRows = 12, clickThrough = false,
}

-- Display condition defaults (design §7.2), same layering as appearance:
-- frame.conditions over settings.floatingDisplay.defaults.conditions over
-- this table.
FF.CONDITION_DEFAULTS = {
    combat = "fade", instance = "show", petBattle = "hide", restOnly = false, mouseoverFade = false,
}
FF.COMBAT_FADE = 0.3
FF.EDIT_HIDDEN_ALPHA = 0.5
FF.HOVER_ALPHA = 0.2
FF.DOT_SIZE = 10
FF.BADGE_CHARS = 4
FF.BADGE_FONT = 10
FF.BAR_NAME_WIDTH = 8
-- Quick buttons beside an expanded frame (编辑摆放 / 收缩): box size, icon
-- size, gap, and the grace before they hide after the cursor leaves.
FF.HOVER_BUTTON = 20
FF.HOVER_ICON = 14
FF.HOVER_GAP = 2
FF.HOVER_GRACE = 0.3
FF.FLASH_DURATION = 0.6
FF.CORE_ICON = "Interface\\AddOns\\YiboCore\\Media\\YiboCoreIcon"
FF.COLLAPSE_TEXTURE = "Interface\\Buttons\\UI-MinusButton-Up"
-- Quick edit button (lock icon): native texture, no glyph.
FF.EDIT_TEXTURE = "Interface\\Buttons\\LockButton-Unlocked-Up"
FF.MENU_WIDTH = 120
FF.DOT_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
-- Instance types counted as 副本或团队中.
FF.INSTANCE_TYPES = { party = true, raid = true, scenario = true }

local ENUMS = {
    backgroundColor = { theme = true, black = true, charcoal = true, navy = true, forest = true },
    outline = { none = true, thin = true, thick = true },
    spacing = { standard = true, compact = true },
    characterName = { auto = true, always = true, never = true },
    align = { split = true, compact = true },
    countMode = { auto = true, full = true, short = true },
    progressMode = { fraction = true, percent = true, current = true },
    collapseStyle = { icon = true, dot = true, bar = true },
    badge = { attention = true, firstValue = true, first = true, none = true },
}
local BOOLEANS = { "background", "border", "shadow", "classColor", "showNotApplicable", "collapsedMouse", "badgeFlash", "clickThrough" }
local CONDITION_ENUMS = {
    combat = { show = true, fade = true, collapse = true, hide = true },
    instance = { show = true, hide = true },
    petBattle = { show = true, hide = true },
}
local CONDITION_BOOLEANS = { "restOnly", "mouseoverFade" }
local RANGES = {
    backgroundAlpha = { 0, 1 }, fontScale = { 0.8, 1.5 }, alpha = { 0.3, 1 }, collapseSize = { 16, 64 }, maxRows = { 1, 30 },
}
-- Collapsed icon size range (px, design §6.7; 20-32 until 2026-12-18).
FF.COLLAPSE_SIZE_RANGE = RANGES.collapseSize

local function Finite(value) return type(value) == "number" and value == value and value > -math.huge and value < math.huge end
local function Clamp(value, low, high) return math.max(low, math.min(high, value)) end
local function Theme() return Core.UITheme end
local function Readings() return Core.FloatingReadings end
local function Feeds() return Core.FloatingFeeds end

---------------------------------------------------------------------------
-- Timer (injectable for specs)
---------------------------------------------------------------------------
local function DefaultTimer(delay, callback)
    if C_Timer and C_Timer.After then C_Timer.After(delay, callback) else callback() end
end
FF._timer = DefaultTimer
function FF:SetTimer(timer) self._timer = type(timer) == "function" and timer or DefaultTimer end

---------------------------------------------------------------------------
-- Appearance
---------------------------------------------------------------------------
-- NormalizeAppearance(appearance, base?) -> complete appearance.  Keys
-- missing or invalid in `appearance` come from `base` (then the defaults);
-- numbers are clamped.  A frame without a background always gets at least
-- a thin outline so text stays readable.
function FF.NormalizeAppearance(appearance, base)
    appearance = type(appearance) == "table" and appearance or {}
    base = type(base) == "table" and base or FF.APPEARANCE_DEFAULTS
    local result = {}
    local function Pick(key, valid)
        if valid(appearance[key]) then return appearance[key] end
        if valid(base[key]) then return base[key] end
        return FF.APPEARANCE_DEFAULTS[key]
    end
    for key, values in pairs(ENUMS) do result[key] = Pick(key, function(v) return values[v] == true end) end
    for _, key in ipairs(BOOLEANS) do result[key] = Pick(key, function(v) return type(v) == "boolean" end) end
    for key, range in pairs(RANGES) do
        local value = Pick(key, Finite)
        result[key] = Clamp(value, range[1], range[2])
    end
    result.maxRows = math.floor(result.maxRows)
    result.collapseSize = math.floor(result.collapseSize + 0.5)
    if result.badge == "first" then result.badge = "firstValue" end
    local icon = appearance.collapseIcon
    if icon == nil then icon = base.collapseIcon end
    if (type(icon) == "number" and icon > 0 and icon % 1 == 0) or (type(icon) == "string" and icon ~= "" and not icon:find("[|%c]")) then
        result.collapseIcon = icon
    end
    if not result.background and result.outline == "none" then result.outline = "thin" end
    return result
end

local function Store()
    local db = Core.Database and Core.Database:GetDB()
    local display = type(db) == "table" and type(db.settings) == "table" and db.settings.floatingDisplay
    if type(display) ~= "table" or type(display.frames) ~= "table" or type(display.frameOrder) ~= "table" then
        display = db and Core.Migrations.NormalizeFloatingDisplay(db.settings)
    end
    return display
end

local function SavedFrame(frameID)
    local display = Store()
    local frame = display and type(frameID) == "string" and display.frames[frameID]
    return type(frame) == "table" and frame or nil, display
end

-- Internal defaults shared with the settings reset preview. Global and per-frame
-- overrides still win; no writes or migrations for existing presets.
FF._templateAppearance = { spacing = "compact" }
FF._templateConditions = { combat = "show" }

-- GetAppearance(frameID, key?): the frame's appearance over the global
-- defaults over APPEARANCE_DEFAULTS; with `key`, that one normalized value.
function FF:GetAppearance(frameID, key)
    local frame, display = SavedFrame(frameID)
    local defaults = display and type(display.defaults) == "table" and display.defaults.appearance
    local base = FF.NormalizeAppearance(defaults, frame and frame.templateProvider and FF._templateAppearance)
    local appearance = FF.NormalizeAppearance(frame and frame.appearance, base)
    if key ~= nil then return appearance[key] end
    return appearance
end

local APPEARANCE_KEYS = { collapseIcon = true }
for key in pairs(FF.APPEARANCE_DEFAULTS) do APPEARANCE_KEYS[key] = true end

-- SetAppearance(frameID, key, value) -> normalized value, or nil, code
-- ("unknown-frame", "unknown-key", "invalid-value").  Public setter for one
-- appearance key of one frame (API16, 2026-12-18; TaskHub's hub icon size
-- uses it).  Numbers are clamped to their range (collapseSize 16-64, whole
-- pixels); enums and booleans must be valid; nil removes the frame's own
-- value so the global default applies again.  Writes frame.appearance (an
-- override table, keys it lacks still inherit) and re-renders the frame.
function FF:SetAppearance(frameID, key, value)
    local frame = SavedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    if type(key) ~= "string" or not APPEARANCE_KEYS[key] then return nil, "unknown-key" end
    if value ~= nil then
        local probe = FF.NormalizeAppearance({ [key] = value }, {})
        local valid
        if RANGES[key] then valid = Finite(value)
        elseif ENUMS[key] then valid = ENUMS[key][value] == true or (key == "badge" and value == "first")
        elseif key == "collapseIcon" then valid = value == false or probe.collapseIcon ~= nil
        else valid = type(value) == "boolean" end
        if not valid then return nil, "invalid-value" end
        -- collapseIcon = false: explicitly automatic even when the global
        -- defaults name an icon (GetAppearance then reports nil).
        if not (key == "collapseIcon" and value == false) then value = probe[key] end
    end
    if type(frame.appearance) ~= "table" then
        if value == nil then return self:GetAppearance(frameID, key) end
        frame.appearance = {}
    end
    frame.appearance[key] = value
    -- An emptied override table means "inherit everything" again.
    if next(frame.appearance) == nil then frame.appearance = nil end
    self:InvalidateLayout(frameID)
    return self:GetAppearance(frameID, key)
end

-- NormalizeConditions(conditions, base?) -> complete conditions; same rules
-- as NormalizeAppearance (invalid -> base -> CONDITION_DEFAULTS).
function FF.NormalizeConditions(conditions, base)
    conditions = type(conditions) == "table" and conditions or {}
    base = type(base) == "table" and base or FF.CONDITION_DEFAULTS
    local result = {}
    local function Pick(key, valid)
        if valid(conditions[key]) then return conditions[key] end
        if valid(base[key]) then return base[key] end
        return FF.CONDITION_DEFAULTS[key]
    end
    for key, values in pairs(CONDITION_ENUMS) do result[key] = Pick(key, function(v) return values[v] == true end) end
    for _, key in ipairs(CONDITION_BOOLEANS) do result[key] = Pick(key, function(v) return type(v) == "boolean" end) end
    return result
end

function FF:GetConditions(frameID)
    local frame, display = SavedFrame(frameID)
    local defaults = display and type(display.defaults) == "table" and display.defaults.conditions
    local base = FF.NormalizeConditions(defaults, frame and frame.templateProvider and FF._templateConditions)
    return FF.NormalizeConditions(frame and frame.conditions, base)
end

---------------------------------------------------------------------------
-- Layout: 9-grid anchor relative to the same UIParent point
---------------------------------------------------------------------------
local function ValidLayout(layout)
    return type(layout) == "table" and FF.ANCHORS[layout.anchor] and Finite(layout.x) and Finite(layout.y)
end

local function SideOffset(fraction, edge) if fraction == 0 then return edge elseif fraction == 1 then return -edge end return 0 end

-- GetLayout(frameID) -> { anchor, x, y }: saved layout, else the default
-- (a feed provider's defaultAnchor picks the corner).  Never persisted here.
function FF:GetLayout(frameID)
    local frame = SavedFrame(frameID)
    if frame and ValidLayout(frame.layout) then return { anchor = frame.layout.anchor, x = frame.layout.x, y = frame.layout.y } end
    local default = FF.DEFAULT_LAYOUT
    if frame and frame.kind == "feed" and Feeds() then
        local info = Feeds()._info and Feeds()._info[frame.providerID]
        local anchor = info and FF.ANCHORS[info.defaultAnchor] and info.defaultAnchor
        if anchor and anchor ~= default.anchor then
            local fraction = FF.ANCHORS[anchor]
            local inset = fraction[2] == 0.5 and FF.SIDE_EDGE_INSET or -default.x
            return { anchor = anchor, x = SideOffset(fraction[1], inset), y = SideOffset(fraction[2], 180) }
        end
    end
    return { anchor = default.anchor, x = default.x, y = default.y }
end

-- Persist only on creation. Frames without layout retain GetLayout's legacy fallback.
function FF:TemplateLayout()
    return { anchor = "CENTER", x = 0, y = 0 }
end

-- ClampOffset(anchor, x, y, width, height, screenWidth, screenHeight) -> x, y
-- keeping the whole frame inside the screen with SCREEN_MARGIN.  Because the
-- frame is anchored at `anchor`, growth follows it: right-anchored frames
-- grow left, bottom-anchored grow up, centred grow both ways.
function FF.ClampOffset(anchor, x, y, width, height, screenWidth, screenHeight)
    local fraction = FF.ANCHORS[anchor] or FF.ANCHORS.TOPRIGHT
    local margin = FF.SCREEN_MARGIN
    local function Axis(offset, size, screen, f)
        local low = screen * f + offset - size * f
        local high = math.max(margin, screen - size - margin)
        low = Clamp(low, math.min(margin, high), high)
        return low + size * f - screen * f
    end
    return Axis(x, width, screenWidth, fraction[1]), Axis(y, height, screenHeight, fraction[2])
end

local function Place(widget, layout)
    local width, height = widget:GetWidth() or 0, widget:GetHeight() or 0
    local screenWidth, screenHeight = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    local x, y = FF.ClampOffset(layout.anchor, layout.x, layout.y, width, height, screenWidth, screenHeight)
    -- Saved offsets come from cursor positions (fractional UI units); snap
    -- the frame's bottom-left corner to a whole physical pixel so its text
    -- is not resampled (blurry) on screen.  Not persisted.
    local fraction = FF.ANCHORS[layout.anchor] or FF.ANCHORS.TOPRIGHT
    local left = screenWidth * fraction[1] + x - width * fraction[1]
    local bottom = screenHeight * fraction[2] + y - height * fraction[2]
    x = FF.Snap(widget, left) + width * fraction[1] - screenWidth * fraction[1]
    y = FF.Snap(widget, bottom) + height * fraction[2] - screenHeight * fraction[2]
    widget:ClearAllPoints()
    widget:SetPoint(layout.anchor, UIParent, layout.anchor, x, y)
    widget.layoutAnchor = layout.anchor
end

---------------------------------------------------------------------------
-- Display conditions (§7.2)
---------------------------------------------------------------------------
-- Pet battles only exist where the target declares them (target-features:
-- "pet-battles"); elsewhere the option is neither honoured nor listened to.
function FF:SupportsPetBattles()
    return Core.Target ~= nil and Core.Target:Has("pet-battles") == true
end

-- Re-read the environment from client APIs.  Called on the listened events
-- only; returns true when anything changed.
function FF:ReadEnvironment()
    local env = self._env
    local before = string.format("%s%s%s%s", tostring(env.combat), tostring(env.instance), tostring(env.petBattle), tostring(env.resting))
    env.combat = self._inCombat == true
    local inInstance, instanceType
    if IsInInstance then inInstance, instanceType = IsInInstance() end
    env.instance = inInstance and true or false
    if env.instance and type(instanceType) == "string" and instanceType ~= "none" then
        env.instance = FF.INSTANCE_TYPES[instanceType] == true
    end
    env.resting = IsResting and IsResting() and true or false
    -- C_PetBattles when present; otherwise the state tracked from the
    -- PET_BATTLE_OPENING_START / PET_BATTLE_CLOSE events is kept.
    local battle = false
    if self:SupportsPetBattles() then
        if C_PetBattles and C_PetBattles.IsInBattle then battle = C_PetBattles.IsInBattle() and true or false
        else battle = env.petBattle == true end
    end
    env.petBattle = battle
    local after = string.format("%s%s%s%s", tostring(env.combat), tostring(env.instance), tostring(env.petBattle), tostring(env.resting))
    return before ~= after
end

function FF:GetEnvironment()
    local env = self._env
    return { combat = env.combat == true, instance = env.instance == true, petBattle = env.petBattle == true, resting = env.resting == true }
end

-- ShouldShow(frameID): false when a condition hides the frame (combat
-- "hide", instance "hide", pet battle "hide", restOnly outside a rest area).
-- Hidden frames stop their reads; fade and collapse keep them.
function FF:ShouldShow(frameID)
    local c, env = self:GetConditions(frameID), self._env
    if env.combat and c.combat == "hide" then return false end
    if env.instance and c.instance == "hide" then return false end
    if env.petBattle and c.petBattle == "hide" and self:SupportsPetBattles() then return false end
    if c.restOnly and not env.resting then return false end
    return true
end

-- Combat "collapse": collapsed for this fight only, never persisted.
function FF:IsCombatCollapsed(frameID)
    return self._env.combat == true and self._combatExpanded[frameID] ~= true and self:GetConditions(frameID).combat == "collapse"
end

---------------------------------------------------------------------------
-- Collapse state (§6.7)
---------------------------------------------------------------------------
function FF:IsCollapsed(frameID)
    local frame = SavedFrame(frameID)
    if not frame then return false end
    -- Placement mode shows every frame expanded; frame.collapsed is untouched.
    if self._editMode then return false end
    if frame.collapsed == true then return true end
    return self:IsCombatCollapsed(frameID)
end

local function Apply(self, frameID)
    self._dirty[frameID] = true
    if self._started then self:Flush() end
end

-- Collapse(frameID): persisted (frame.collapsed = true).
function FF:Collapse(frameID)
    local frame = SavedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    frame.collapsed = true
    self._combatExpanded[frameID] = nil
    Apply(self, frameID)
    return true
end

-- Expand(frameID): clears the persisted flag and, during a combat collapse,
-- keeps the frame expanded until the fight ends.
function FF:Expand(frameID)
    local frame = SavedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    frame.collapsed = nil
    if self._env.combat then self._combatExpanded[frameID] = true end
    Apply(self, frameID)
    return true
end

function FF:ToggleCollapsed(frameID)
    local frame = SavedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    local ok, code
    if self:IsCollapsed(frameID) then ok, code = self:Expand(frameID) else ok, code = self:Collapse(frameID) end
    if not ok then return nil, code end
    return self:IsCollapsed(frameID)
end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------
local function Color(key)
    local theme = Theme()
    local color = theme and theme.Colors and theme.Colors[key] or (theme and theme.Colors and theme.Colors.text)
    if not color then return 1, 1, 1 end
    return color[1], color[2], color[3]
end

local function HexColor(r, g, b)
    return string.format("|cff%02x%02x%02x", Clamp(math.floor(r * 255 + 0.5), 0, 255),
        Clamp(math.floor(g * 255 + 0.5), 0, 255), Clamp(math.floor(b * 255 + 0.5), 0, 255))
end

-- FontSize(appearance, role?) -> whole-number font size.  role "section" is
-- the smaller muted header size (13 at the default 16).
FF.SECTION_RATIO = 0.8
function FF.FontSize(appearance, role)
    local scale = type(appearance) == "table" and Finite(appearance.fontScale) and appearance.fontScale or 1
    local ratio = role == "section" and FF.SECTION_RATIO or 1
    return math.max(8, math.floor(FF.BASE_FONT * scale * ratio + 0.5))
end

-- Snap(region, value): `value` (UI units) rounded to whole physical pixels
-- of `region` (Theme:SnapToPixel).  Text drawn at a fractional pixel
-- position is resampled by the client and looks blurry (2026-12-18 MoP
-- report), so every offset and size that positions text goes through it.
local function Snap(region, value)
    local theme = Theme()
    if theme and theme.SnapToPixel and theme.GetPixelMetricsState and theme:GetPixelMetricsState() == "known" then
        return theme:SnapToPixel(region, value)
    end
    return math.floor(value + 0.5)
end
FF.Snap = Snap

local function ApplyFont(text, size, appearance)
    local flags = FF.OUTLINE_FLAGS[appearance.outline] or ""
    size = math.max(1, math.floor(size + 0.5))
    text:SetFont(STANDARD_TEXT_FONT, size, flags)
    text.yiboFont = { size = size, flags = flags }
    if text.SetShadowOffset then
        if appearance.shadow then text:SetShadowOffset(1, -1) else text:SetShadowOffset(0, 0) end
    end
    if text.SetShadowColor then text:SetShadowColor(0, 0, 0, appearance.shadow and 1 or 0) end
end

local function Measure(size, value)
    local theme = Theme()
    if theme and theme.MeasureText then return theme:MeasureText(size, value) + 2 end
    return #tostring(value or "") * size * 0.6
end

local function NewText(parent, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetJustifyH(justify or "LEFT")
    if text.SetJustifyV then text:SetJustifyV("MIDDLE") end
    if text.SetWordWrap then text:SetWordWrap(false) end
    return text
end

-- Only ever hides a tooltip one of our rows owns.
local function HideTooltip(owner)
    owner = owner or FF._tooltipOwner
    if not owner or not GameTooltip then return end
    if FF._tooltipOwner == owner then FF._tooltipOwner = nil end
    if not GameTooltip.IsOwned or GameTooltip:IsOwned(owner) then
        GameTooltip:Hide()
        if FF.RestoreTooltipFonts then FF.RestoreTooltipFonts() end
    end
end

-- Alt move (2026-12-18): presses with Alt held go to Core.FloatingLayout,
-- which turns them into a whole-frame drag once the cursor moves; a press
-- without movement stays a click.
local function Layout() return Core.FloatingLayout end

local function AltMouseDown(control, frameID, button)
    if button and button ~= "LeftButton" then return end
    -- A drag released off its control leaves no click to swallow.
    control.yiboSuppressClick = nil
    local layout = Layout()
    if layout and layout.AltMouseDown and frameID then layout:AltMouseDown(frameID, control) end
end

local function AltMouseUp(control, button)
    if button and button ~= "LeftButton" then return end
    local layout = Layout()
    if layout and layout.AltMouseUp then layout:AltMouseUp() end
end

-- True when this click ended an Alt drag (and must not also activate).
local function SwallowClick(control)
    local layout = Layout()
    if not layout then return false end
    if layout.ConsumeClick and layout.ConsumeClick(control) then return true end
    if layout.IsAltDragging and layout:IsAltDragging() then
        layout:AltMouseUp()
        if layout.ConsumeClick then layout.ConsumeClick(control) end
        return true
    end
    if layout.AltMouseUp then layout:AltMouseUp() end
    return false
end
FF.SwallowClick = SwallowClick

local function SetMouse(control, enabled)
    enabled = enabled == true
    control.yiboMouse = enabled
    control:EnableMouse(enabled)
    if not enabled then HideTooltip(control) end
end

local function NewRow(widget)
    local row = CreateFrame("Button", nil, widget)
    row.widget = widget
    row.name = NewText(row, "LEFT")
    row.value = NewText(row, "RIGHT")
    row.marker = row:CreateTexture(nil, "ARTWORK")
    row.strike = row:CreateTexture(nil, "OVERLAY")
    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    row:SetScript("OnEnter", function(control)
        FF:SetHover(control.widget, true); FF:NoteQuickHover(control.widget, true); FF:ShowTooltip(control)
    end)
    row:SetScript("OnLeave", function(control)
        HideTooltip(control); FF:CheckHover(control.widget); FF:NoteQuickHover(control.widget, false)
    end)
    row:SetScript("OnClick", function(control, button)
        if SwallowClick(control) then return end
        FF:OnRowClick(control, button)
    end)
    row:SetScript("OnMouseDown", function(control, button) AltMouseDown(control, control.widget and control.widget.frameID, button) end)
    row:SetScript("OnMouseUp", function(control, button) AltMouseUp(control, button) end)
    SetMouse(row, false)
    return row
end

local function EnsureWidget(frameID)
    local widget = FF._widgets[frameID]
    if widget then return widget end
    widget = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    widget.frameID, widget.rows = frameID, {}
    widget:SetFrameStrata("MEDIUM")
    if widget.SetFrameLevel then widget:SetFrameLevel(FF.FRAME_LEVEL) end
    widget:SetClampedToScreen(true)
    widget:EnableMouse(false)
    widget:SetScript("OnEnter", function(control) FF:SetHover(control, true); FF:NoteQuickHover(control, true) end)
    widget:SetScript("OnLeave", function(control) FF:CheckHover(control); FF:NoteQuickHover(control, false) end)
    widget:SetScript("OnMouseDown", function(control, button) AltMouseDown(control, control.frameID, button) end)
    widget:SetScript("OnMouseUp", function(control, button) AltMouseUp(control, button) end)
    local theme = Theme()
    if theme and theme.ApplyPixelBackdrop and widget.SetBackdrop then theme:ApplyPixelBackdrop(widget) end
    widget:Hide()
    FF._widgets[frameID] = widget
    return widget
end

local function ApplyChrome(widget, appearance)
    local theme = Theme()
    local background = FF.BACKGROUNDS[appearance.backgroundColor]
    local r, g, b
    if type(background) == "table" then r, g, b = background[1], background[2], background[3] else r, g, b = Color(background) end
    widget:SetBackdropColor(r, g, b, appearance.background and appearance.backgroundAlpha or 0)
    local lr, lg, lb = Color("lineSoft")
    widget:SetBackdropBorderColor(lr, lg, lb, appearance.border and 1 or 0)
    widget.appearance = appearance
    return theme
end

---------------------------------------------------------------------------
-- Item frames
---------------------------------------------------------------------------
local function CharacterLabel(characterID, appearance)
    local Characters = Core.Characters
    local ok, character = pcall(Characters.Get, Characters, characterID)
    character = ok and type(character) == "table" and character or nil
    local name = character and Characters:DisplayName(character, { nameMode = "short", realmMode = "omit" })
    if type(name) ~= "string" or name == "" then name = characterID end
    if appearance.classColor and character then
        return HexColor(Characters:GetDisplayColor(character)) .. name .. "|r"
    end
    return name
end
FF.CharacterLabel = CharacterLabel

-- Small native colour square (WHITE8x8 tinted through the |T markup), so the
-- marker renders with every font, Chinese ones included.
local function Swatch(colorKey, size)
    local r, g, b = Color(colorKey)
    size = size or 6
    return string.format("|TInterface\\Buttons\\WHITE8x8:%d:%d:0:0:8:8:0:8:0:8:%d:%d:%d|t", size, size,
        Clamp(math.floor(r * 255 + 0.5), 0, 255), Clamp(math.floor(g * 255 + 0.5), 0, 255), Clamp(math.floor(b * 255 + 0.5), 0, 255))
end
FF.Swatch = Swatch

local function Muted(text)
    local r, g, b = Color("muted")
    return HexColor(r, g, b) .. text .. "|r"
end

-- Scope prefix of an item row (design §7.1 角色名, 2026-12-18): the scope is
-- always visible so 指定角色 and 跟随当前角色 never look alike.
--   character: the character's short name (every characterName mode but never)
--   current:   a muted 当前 tag (always mode adds the current name)
--   account:   a muted 账号 tag
-- characterName = never keeps a tiny marker: an accent square for current, a
-- muted square for a specific character, nothing for account.
function FF.ScopePrefix(scope, appearance, currentID)
    scope = type(scope) == "table" and scope or {}
    if appearance.characterName == "never" then
        if scope.kind == "current" then return Swatch("accent") end
        if scope.kind == "character" then return Swatch("muted") end
        return nil
    end
    if scope.kind == "character" and scope.characterID then return CharacterLabel(scope.characterID, appearance) end
    if scope.kind == "account" then return Muted(Core:Text("FLOATING.SCOPE_TAG_ACCOUNT")) end
    if scope.kind == "current" then
        local tag = Muted(Core:Text("FLOATING.SCOPE_TAG_CURRENT"))
        if appearance.characterName == "always" and currentID then tag = tag .. " " .. CharacterLabel(currentID, appearance) end
        return tag
    end
    return nil
end

-- Tooltip line naming the scope: 跟随当前角色：X / 指定：X / 账号合计.
function FF.ScopeTooltip(scope, currentID)
    scope = type(scope) == "table" and scope or {}
    local plain = { classColor = false }
    if scope.kind == "character" and scope.characterID then
        return Core:Text("FLOATING.SCOPE_TOOLTIP_CHARACTER", CharacterLabel(scope.characterID, plain))
    elseif scope.kind == "account" then
        return Core:Text("FLOATING.SCOPE_TOOLTIP_ACCOUNT")
    elseif scope.kind == "current" then
        return Core:Text("FLOATING.SCOPE_TOOLTIP_CURRENT", currentID and CharacterLabel(currentID, plain) or "?")
    end
    return nil
end

-- Width inputs that are allowed to change the width: item keys, whether a
-- value template is known yet (pending -> first reading), row labels (scope
-- prefix + title), appearance, locale.  Value changes are not part of it
-- (design §6.5).
local function LayoutSignature(display, models, labels, appearance)
    local parts = { Core.Locale and Core.Locale.GetLanguage and tostring(Core.Locale:GetLanguage()) or "" }
    for _, key in ipairs({ "fontScale", "outline", "align", "spacing", "characterName", "countMode", "progressMode", "showNotApplicable" }) do
        parts[#parts + 1] = tostring(appearance[key])
    end
    for index, model in ipairs(models) do
        parts[#parts + 1] = table.concat({ tostring(model.key), model.template and "t" or "-",
            model.hidden and "h" or "-", tostring(labels[index]) }, "\31")
    end
    return table.concat(parts, "\30")
end

local function ItemWidth(models, labels, size, appearance)
    local Format = Core.FloatingFormat
    local maxName, maxValue, maxPair = 0, 0, 0
    for index, model in ipairs(models) do
        if not model.hidden then
            local name = Measure(size, labels[index])
            local value = Measure(size, model.template or (model.text ~= "" and model.text) or (Format and Format.EMPTY) or "-")
            maxName, maxValue = math.max(maxName, name), math.max(maxValue, value)
            maxPair = math.max(maxPair, name + FF.GAP + value)
        end
    end
    local content = appearance.align == "compact" and maxPair or (maxName + FF.GAP + maxValue)
    return math.ceil(content + FF.PADDING * 2), maxValue
end

-- Places a row's two texts at a pixel-snapped top offset inside the row.
local function PlaceRowText(row, height, size, left, valueWidth, nameWidth)
    local top = -Snap(row, math.max(0, (height - size) / 2))
    row.name:ClearAllPoints(); row.value:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", left, top)
    row.name:SetWidth(Snap(row, math.max(1, nameWidth)))
    row.value:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, top)
    row.value:SetWidth(Snap(row, math.max(1, valueWidth)))
end

function FF:LayoutItems(frameID, widget, appearance)
    local R = Readings()
    local model = R and R:GetDisplay(frameID)
    if not model then return false end
    local Format = Core.FloatingFormat
    local size = FF.FontSize(appearance)
    local rowHeight = Snap(widget, size + FF.ROW_SPACING[appearance.spacing])
    local padding = Snap(widget, FF.PADDING)
    local currentID = R:GetCurrentCharacterID()
    local frame = SavedFrame(frameID)
    local currentOnly = frame.templateProvider and appearance.characterName == "auto"
    if currentOnly then
        for _, item in ipairs(model.items) do
            if item.ref.scope.kind ~= "current" then currentOnly = false; break end
        end
    end
    local labels = {}
    for index, item in ipairs(model.items) do
        local prefix = not currentOnly and FF.ScopePrefix(item.ref.scope, appearance, currentID)
        labels[index] = prefix and (prefix .. " " .. item.title) or item.title
    end
    local signature = LayoutSignature(Store(), model.items, labels, appearance)
    if frame.templateProvider then
        -- A text reading can grow from a placeholder to a full percentage.
        local widths = {}
        for i, item in ipairs(model.items) do widths[i] = #(item.template or item.text) end
        signature = signature .. "\31" .. table.concat(widths, ",")
    end
    local cache = self._widthCache[frameID]
    if not cache or cache.signature ~= signature then
        local width, valueWidth = ItemWidth(model.items, labels, size, appearance)
        cache = { signature = signature, width = Snap(widget, width), valueWidth = Snap(widget, valueWidth) }
        self._widthCache[frameID] = cache
        self._widthComputations = (self._widthComputations or 0) + 1
    end
    local contentWidth = cache.width - padding * 2
    local shown = 0
    for index, item in ipairs(model.items) do
        if not item.hidden then
            shown = shown + 1
            local row = widget.rows[shown] or NewRow(widget)
            widget.rows[shown] = row
            row.kind, row.model, row.rowID = "item", item, nil
            ApplyFont(row.name, size, appearance); ApplyFont(row.value, size, appearance)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", widget, "TOPLEFT", padding, -(padding + (shown - 1) * rowHeight))
            row:SetSize(contentWidth, rowHeight)
            row.offsetY, row.rowHeight = padding + (shown - 1) * rowHeight, rowHeight
            local valueText = item.text ~= "" and item.text or (Format and Format.EMPTY) or "-"
            row.name:SetText(labels[index]); row.value:SetText(valueText)
            local tone = item.muted and "muted" or item.toneKey or "text"
            row.name:SetTextColor(Color(item.muted and "muted" or "text"))
            row.value:SetTextColor(Color(tone))
            if appearance.align == "compact" then
                row.value:SetJustifyH("LEFT")
                local nameWidth = Snap(row, math.min(Measure(size, labels[index]), contentWidth))
                local top = -Snap(row, math.max(0, (rowHeight - size) / 2))
                row.name:ClearAllPoints(); row.value:ClearAllPoints()
                row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 0, top); row.name:SetWidth(nameWidth)
                row.value:SetPoint("TOPLEFT", row, "TOPLEFT", nameWidth + Snap(row, FF.GAP), top)
                row.value:SetWidth(Snap(row, math.max(1, contentWidth - nameWidth - FF.GAP)))
            else
                row.value:SetJustifyH("RIGHT")
                PlaceRowText(row, rowHeight, size, 0, cache.valueWidth, contentWidth - cache.valueWidth - FF.GAP)
            end
            row.marker:Hide()
            if item.strike then
                local mr, mg, mb = Color("muted")
                row.strike:SetColorTexture(mr, mg, mb, 0.9)
                row.strike:ClearAllPoints()
                row.strike:SetPoint("LEFT", row.value, "LEFT", 0, 0); row.strike:SetPoint("RIGHT", row.value, "RIGHT", 0, 0)
                row.strike:SetHeight(Theme() and Theme().GetPixelSize and Theme():GetPixelSize(row, 1) or 1)
                row.strike:Show()
            else
                row.strike:Hide()
            end
            row:Show()
        end
    end
    for index = shown + 1, #widget.rows do widget.rows[index]:Hide(); widget.rows[index].model = nil end
    widget:SetSize(cache.width, shown * rowHeight + padding * 2)
    return shown > 0
end

---------------------------------------------------------------------------
-- Feed frames
---------------------------------------------------------------------------
local function FeedRows(result)
    local ordered, bySection = {}, {}
    for _, row in ipairs(result.rows) do
        if row.section then
            bySection[row.section] = bySection[row.section] or {}
            table.insert(bySection[row.section], row)
        else
            ordered[#ordered + 1] = { kind = "row", row = row }
        end
    end
    for _, section in ipairs(result.sections or {}) do
        ordered[#ordered + 1] = { kind = "section", text = section }
        for _, row in ipairs(bySection[section] or {}) do ordered[#ordered + 1] = { kind = "row", row = row } end
    end
    if result.more then ordered[#ordered + 1] = { kind = "more", more = result.more } end
    return ordered
end

-- Character names of a feed row (`who` = Core character IDs, resolved here
-- so providers never bake names into text): short names in class colour,
-- emphasizing whose row it is (2026-12-18).  Falls back to whoNames.
local function ClassNames(ids)
    local parts = {}
    if type(ids) == "table" and Core.Characters then
        for index, id in ipairs(ids) do parts[index] = CharacterLabel(id, { classColor = true }) end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, Core:Text("FLOATING.NAME_SEPARATOR"))
end

local function WhoLabel(row)
    if type(row.who) == "table" and Core.Characters then return ClassNames(row.who) end
    local parts = {}
    for index, name in ipairs(row.whoNames or {}) do parts[index] = name end
    if #parts == 0 then return nil end
    return table.concat(parts, Core:Text("FLOATING.NAME_SEPARATOR"))
end
FF.WhoLabel = WhoLabel

-- The row's emphasis phrase (an NPC or place name the provider marked, plain
-- text already present in `text`) in the accent colour; first occurrence only.
local function Emphasize(text, phrase)
    if type(phrase) ~= "string" or phrase == "" then return text end
    local first, last = text:find(phrase, 1, true)
    if not first then return text end
    local r, g, b = Color("accent")
    return text:sub(1, first - 1) .. HexColor(r, g, b) .. phrase .. "|r" .. text:sub(last + 1)
end
FF.Emphasize = Emphasize

-- Standalone numbers (" 9 ") of a character summary row ("农场操作 等 9 项待办")
-- in the accent colour so the count stands out.
local function HighlightCounts(text)
    local r, g, b = Color("accent")
    local color = HexColor(r, g, b)
    local padded = (" " .. text .. " "):gsub(" (%d+) ", function(digits) return " " .. color .. digits .. "|r " end)
    return padded:sub(2, -2)
end
FF.HighlightCounts = HighlightCounts

local function FeedLabel(row)
    local text = row.text or ""
    local names = WhoLabel(row)
    if names and text ~= "" then text = HighlightCounts(text) end
    text = Emphasize(text, row.emphasis)
    local forNames = ClassNames(row.forWhom)
    if forNames then
        local suffix = Core:Text("FLOATING.FOR_WHOM", forNames)
        text = text ~= "" and (text .. " " .. suffix) or suffix
    end
    if names then text = text ~= "" and (names .. " " .. text) or names end
    return text
end
FF.FeedLabel = FeedLabel

function FF:IsFeedInteractive(frameID, appearance)
    appearance = appearance or self:GetAppearance(frameID)
    if self._inCombat then return false end
    return self._alt == true or not appearance.clickThrough
end

-- Placeholder entries for a feed without rows (design §3.8): the frame stays
-- on screen with its title and one muted line, so an enabled feed frame is
-- never invisible just because the provider has nothing to show yet.
local function EmptyFeedEntries(frameID, result)
    local F = Feeds()
    local feed = F and F:GetFeed(frameID)
    local title = feed and feed.title or ""
    local state = result and result.state
    local key = state == "providerMissing" and "FLOATING.PROVIDER_MISSING"
        or state == "error" and "FLOATING.FEED_ERROR" or "FLOATING.FEED_EMPTY"
    return { { kind = "title", text = title }, { kind = "empty", text = Core:Text(key) } }
end

-- Vertical metrics of one feed entry: section headers and the more footer
-- use the smaller muted size; a section after other rows gets a gap above.
FF.SECTION_GAP = 4
local SMALL_KINDS = { section = true, more = true }

function FF:LayoutFeed(frameID, widget, appearance)
    local F = Feeds()
    local result = F and F:GetRows(frameID)
    local size, small = FF.FontSize(appearance), FF.FontSize(appearance, "section")
    local spacing = FF.ROW_SPACING[appearance.spacing]
    local entries = result and result.state == "ok" and FeedRows(result) or {}
    widget.feedEmpty = #entries == 0
    if widget.feedEmpty then entries = EmptyFeedEntries(frameID, result) end
    local inset = FF.MARKER + 4
    local maxWidth = 0
    for _, entry in ipairs(entries) do
        local label = (entry.kind == "section" or entry.kind == "title" or entry.kind == "empty") and entry.text
            or entry.kind == "more" and entry.more.text or FeedLabel(entry.row)
        entry.label = label
        entry.size = SMALL_KINDS[entry.kind] and small or size
        local value = entry.kind == "row" and entry.row.valueText
        local width = inset + Measure(entry.size, label) + (value and (FF.GAP + Measure(size, value)) or 0)
        maxWidth = math.max(maxWidth, width)
    end
    local width = Snap(widget, Clamp(math.ceil(maxWidth + FF.PADDING * 2), FF.FEED_MIN_WIDTH, FF.FEED_MAX_WIDTH * appearance.fontScale))
    local padding = Snap(widget, FF.PADDING)
    local contentWidth = width - padding * 2
    local interactive = self:IsFeedInteractive(frameID, appearance)
    local y = padding
    for index, entry in ipairs(entries) do
        local row = widget.rows[index] or NewRow(widget)
        widget.rows[index] = row
        row.kind = entry.kind
        row.model = entry.row
        row.rowID = entry.kind == "row" and entry.row.id or entry.kind == "more" and entry.more.id or nil
        ApplyFont(row.name, entry.size, appearance); ApplyFont(row.value, size, appearance)
        if entry.kind == "section" and index > 1 then y = y + Snap(widget, FF.SECTION_GAP) end
        local wrap = row.model and row.model.tooltip ~= nil or false
        if row.name.SetWordWrap then row.name:SetWordWrap(wrap) end
        if row.name.SetNonSpaceWrap then row.name:SetNonSpaceWrap(wrap) end
        row.name:SetText(entry.label)
        local value = entry.kind == "row" and entry.row.valueText
        local valueWidth = value and math.min(Measure(size, value), contentWidth / 2) or 0
        local flush = entry.kind == "section" or entry.kind == "title" or entry.kind == "empty"
        local left = flush and 0 or Snap(row, inset)
        local nameWidth = contentWidth - left - (value and (valueWidth + FF.GAP) or 0)
        local textHeight = entry.size
        if wrap and row.name.GetStringHeight then
            row.name:SetWidth(Snap(row, math.max(1, nameWidth)))
            textHeight = math.max(textHeight, math.ceil(row.name:GetStringHeight() or 0))
        end
        local height = Snap(widget, textHeight + spacing)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", widget, "TOPLEFT", padding, -y)
        row:SetSize(contentWidth, height)
        row.offsetY, row.rowHeight = y, height
        y = y + height
        row.strike:Hide()
        row.value:SetText(value or "")
        row.value:SetJustifyH("RIGHT")
        PlaceRowText(row, height, textHeight, left, valueWidth, nameWidth)
        if flush then
            row.name:SetTextColor(Color(entry.kind == "title" and "text" or "muted"))
        else
            local muted = entry.kind == "more"
            row.name:SetTextColor(Color(muted and "muted" or entry.row.toneKey or "text"))
            if value then row.value:SetTextColor(Color(entry.row.valueMuted and "muted" or entry.row.valueToneKey or "text")) end
        end
        if entry.kind == "row" and entry.row.attention then
            local r, g, b = Color("warning")
            local marker = Snap(row, FF.MARKER)
            row.marker:SetColorTexture(r, g, b, 1)
            row.marker:ClearAllPoints()
            row.marker:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -Snap(row, (height - marker) / 2))
            row.marker:SetSize(marker, marker)
            row.marker:Show()
        else
            row.marker:Hide()
        end
        SetMouse(row, interactive and row.rowID ~= nil)
        row:Show()
    end
    for index = #entries + 1, #widget.rows do widget.rows[index]:Hide(); widget.rows[index].model = nil end
    widget:SetSize(width, y + padding)
    -- A feed frame is always drawn while active, rows or not.
    return true
end

---------------------------------------------------------------------------
-- Collapsed widget (§6.7)
---------------------------------------------------------------------------
local function StripMarkup(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- ShortValue(text, limit?) -> at most `limit` (default 4) UTF-8 characters;
-- longer values keep limit - 1 characters plus an ellipsis.
function FF.ShortValue(text, limit)
    text = StripMarkup(text)
    limit = type(limit) == "number" and limit >= 1 and math.floor(limit) or FF.BADGE_CHARS
    local chars = {}
    for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = char end
    if #chars <= limit then return text end
    local Format = Core.FloatingFormat
    return table.concat(chars, "", 1, limit - 1) .. (Format and Format.ELLIPSIS or "...")
end

-- Icon of the addon owning `providerID` ("Owner:..."): the catalog entry,
-- else a registered business entry of that addon.
function FF:ResolveOwnerIcon(providerID)
    local owner = type(providerID) == "string" and providerID:match("^([^:]+):") or nil
    if not owner then return nil end
    for _, addon in ipairs(Core.AddonCatalog or {}) do
        if addon.name == owner and addon.icon then return addon.icon end
    end
    local entries = Core.Entry and Core.Entry.businessEntries
    local ids = {}
    for id, entry in pairs(entries or {}) do
        if type(entry) == "table" and entry.addonName == owner and entry.icon then ids[#ids + 1] = id end
    end
    table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
    return ids[1] and entries[ids[1]].icon or nil
end

local function ErrorState(state) return state == "error" or state == "providerMissing" end
local function ValidIcon(icon)
    return (type(icon) == "number" and icon == icon and icon > 0 and icon % 1 == 0)
        or (type(icon) == "string" and icon ~= "" and #icon <= 256 and not icon:find("[|%c]"))
end

-- GetCollapsedSummary(frameID, appearance?) -> { attention, firstValue,
-- error, icon, iconSource, name, more, lines = { { name, value, section?,
-- attention?, toneKey?, valueToneKey?, expiresAt?, row? } } } or nil.
function FF:GetCollapsedSummary(frameID, appearance)
    local frame = SavedFrame(frameID)
    if not frame then return nil end
    appearance = appearance or self:GetAppearance(frameID)
    local summary = { attention = 0, error = false, lines = {}, name = frame.name or "" }
    local itemIcon, providerID, describeIcon
    if frame.kind == "feed" then
        providerID = frame.providerID
        local F = Feeds()
        local info = F and F._info and F._info[providerID]
        describeIcon = info and info.icon
        local result = F and F:GetRows(frameID)
        if result then
            summary.error = ErrorState(result.state)
            summary.attention = result.attentionCount or 0
            summary.more = result.more and result.more.count or nil
            for _, row in ipairs(result.rows or {}) do
                summary.lines[#summary.lines + 1] = { name = FeedLabel(row), value = row.valueText, section = row.section,
                    attention = row.attention == true, toneKey = row.toneKey, valueToneKey = row.valueMuted and "muted" or row.valueToneKey,
                    expiresAt = row.expiresAt, row = row }
                if summary.firstValue == nil and row.valueText and row.valueText ~= "" then summary.firstValue = row.valueText end
                if itemIcon == nil and row.icon then itemIcon = row.icon end
            end
        end
    else
        local R = Readings()
        local model = R and R:GetDisplay(frameID)
        local first = true
        for _, item in ipairs(model and model.items or {}) do
            if ErrorState(item.state) then summary.error = true end
            if not item.hidden then
                if item.attention then summary.attention = summary.attention + 1 end
                summary.lines[#summary.lines + 1] = { name = item.title, value = item.text, attention = item.attention == true,
                    toneKey = item.muted and "muted" or nil, valueToneKey = item.muted and "muted" or item.toneKey }
                if first then
                    first = false
                    summary.firstValue = item.text ~= "" and item.text or nil
                    itemIcon, providerID = ValidIcon(item.icon) and item.icon or nil, item.providerID
                end
            end
        end
        if not providerID and frame.items and frame.items[1] and frame.items[1].ref then providerID = frame.items[1].ref.providerID end
    end
    local owner = self:ResolveOwnerIcon(providerID)
    -- A feed frame's own identity (Describe icon, e.g. TaskHub's media icon)
    -- comes before its first row's icon: rows change all the time, the hub
    -- icon must not (2026-12-18).  Item frames keep first item -> owner.
    if appearance.collapseIcon then summary.icon, summary.iconSource = appearance.collapseIcon, "appearance"
    elseif describeIcon then summary.icon, summary.iconSource = describeIcon, "describe"
    elseif itemIcon then summary.icon, summary.iconSource = itemIcon, "item"
    elseif owner then summary.icon, summary.iconSource = owner, "owner"
    else summary.icon, summary.iconSource = FF.CORE_ICON, "core" end
    summary.iconCropped = FF.IsGameIcon(summary.icon)
    return summary
end

-- Game icons (file IDs, Interface\Icons\...) carry a baked border that is
-- cropped; addon media icons (Describe / owner / Core) are drawn whole.
function FF.IsGameIcon(icon)
    if type(icon) == "number" then return true end
    return type(icon) == "string" and icon:lower():find("^interface[\\/]icons[\\/]") ~= nil
end

-- ResolveCollapsedIcon(frameID, automatic?) -> icon, source, cropped.  The
-- icon the collapsed widget draws; with `automatic`, the icon it would draw
-- without a collapseIcon (the 自动 choice shown by settings and pickers).
function FF:ResolveCollapsedIcon(frameID, automatic)
    if not SavedFrame(frameID) then return nil, "unknown-frame" end
    local appearance = self:GetAppearance(frameID)
    if automatic then appearance.collapseIcon = nil end
    local summary = self:GetCollapsedSummary(frameID, appearance)
    return summary.icon, summary.iconSource, summary.iconCropped
end

-- Badge text and colour key for a summary, or nil when no badge is shown.
function FF.BadgeFor(summary, mode)
    if mode == "attention" then
        if summary.attention > 0 then return tostring(summary.attention), "warning" end
    elseif mode == "firstValue" then
        local text = summary.firstValue and FF.ShortValue(summary.firstValue)
        if text and text ~= "" then return text, "text" end
    end
    return nil
end

local function PlayFlash(collapsed)
    FF._flashes = (FF._flashes or 0) + 1
    collapsed.flashCount = (collapsed.flashCount or 0) + 1
    local flash = collapsed.flash
    if not collapsed.flashGroup and flash.CreateAnimationGroup then
        local group = flash:CreateAnimationGroup()
        local alpha = group:CreateAnimation("Alpha")
        alpha:SetFromAlpha(0.8); alpha:SetToAlpha(0)
        alpha:SetDuration(FF.FLASH_DURATION)
        if group.SetLooping then group:SetLooping("NONE") end
        if group.SetToFinalAlpha then group:SetToFinalAlpha(true) end
        collapsed.flashGroup = group
    end
    if collapsed.flashGroup then
        collapsed.flashGroup:Stop()
        collapsed.flashGroup:Play()
    end
end

local function EnsureCollapsed(frameID)
    local collapsed = FF._collapsedWidgets[frameID]
    if collapsed then return collapsed end
    collapsed = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
    collapsed.frameID, collapsed.isCollapsed = frameID, true
    collapsed:SetFrameStrata("MEDIUM")
    if collapsed.SetFrameLevel then collapsed:SetFrameLevel(FF.FRAME_LEVEL) end
    collapsed:SetClampedToScreen(true)
    local theme = Theme()
    if theme and theme.ApplyPixelBackdrop and collapsed.SetBackdrop then theme:ApplyPixelBackdrop(collapsed) end
    collapsed.icon = collapsed:CreateTexture(nil, "ARTWORK")
    collapsed.dot = collapsed:CreateTexture(nil, "ARTWORK")
    if collapsed.dot.SetMask then pcall(collapsed.dot.SetMask, collapsed.dot, FF.DOT_MASK) end
    collapsed.text = NewText(collapsed, "LEFT")
    collapsed.badge = NewText(collapsed, "CENTER")
    collapsed.errorDot = collapsed:CreateTexture(nil, "OVERLAY")
    if collapsed.errorDot.SetMask then pcall(collapsed.errorDot.SetMask, collapsed.errorDot, FF.DOT_MASK) end
    collapsed.flash = collapsed:CreateTexture(nil, "OVERLAY")
    collapsed.flash:SetAllPoints(collapsed)
    collapsed.flash:SetColorTexture(1, 1, 1, 1)
    collapsed.flash:SetAlpha(0)
    if collapsed.RegisterForClicks then collapsed:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    collapsed:SetScript("OnClick", function(control, button)
        if not control.yiboMouse then return end
        if SwallowClick(control) then return end
        if button == "RightButton" then FF:OpenCollapsedMenu(control.frameID, control); return end
        if button == nil or button == "LeftButton" then FF:Expand(control.frameID) end
    end)
    collapsed:SetScript("OnMouseDown", function(control, button)
        if control.yiboMouse then AltMouseDown(control, control.frameID, button) end
    end)
    collapsed:SetScript("OnMouseUp", function(control, button) AltMouseUp(control, button) end)
    collapsed:SetScript("OnEnter", function(control) FF:ShowCollapsedTooltip(control) end)
    collapsed:SetScript("OnLeave", function(control) HideTooltip(control) end)
    collapsed:EnableMouse(false)
    collapsed:Hide()
    FF._collapsedWidgets[frameID] = collapsed
    return collapsed
end

-- CollapsedMetrics(size) -> { size, badgeFont, badgeOffset, errorDot, dot }:
-- everything drawn on a collapsed widget scales with appearance.collapseSize
-- (16-64, design §6.7); 24 px gives the original 10 pt badge, 3 px badge
-- offset, 6 px error dot and 10 px dot.
function FF.CollapsedMetrics(size)
    local range = RANGES.collapseSize
    size = Finite(size) and Clamp(math.floor(size + 0.5), range[1], range[2]) or FF.APPEARANCE_DEFAULTS.collapseSize
    local scale = size / FF.APPEARANCE_DEFAULTS.collapseSize
    local function Round(value) return math.floor(value + 0.5) end
    return { size = size, scale = scale, badgeFont = math.max(8, Round(FF.BADGE_FONT * scale)),
        badgeOffset = Round(3 * scale), errorDot = math.max(4, Round(6 * scale)), dot = math.max(6, Round(FF.DOT_SIZE * scale)) }
end

local function SetDot(texture, size, r, g, b)
    texture:SetColorTexture(r, g, b, 1)
    texture:SetSize(size, size)
    texture:Show()
end

function FF:LayoutCollapsed(frameID, appearance)
    local collapsed = EnsureCollapsed(frameID)
    local summary = self:GetCollapsedSummary(frameID, appearance) or { attention = 0, lines = {}, name = "" }
    collapsed.summary, collapsed.appearance = summary, appearance
    local style = appearance.collapseStyle
    local badgeText, badgeTone = FF.BadgeFor(summary, appearance.badge)
    local fontSize = FF.FontSize(appearance)
    local metrics = FF.CollapsedMetrics(appearance.collapseSize)
    collapsed.style, collapsed.metrics = style, metrics
    collapsed.icon:Hide(); collapsed.dot:Hide(); collapsed.text:Hide(); collapsed.badge:Hide(); collapsed.errorDot:Hide()
    collapsed:SetBackdropColor(0, 0, 0, 0)
    collapsed:SetBackdropBorderColor(0, 0, 0, 0)
    local width, height
    if style == "dot" then
        width, height = metrics.dot, metrics.dot
        local tone = summary.attention > 0 and "warning" or summary.error and "muted" or "accent"
        local r, g, b = Color(tone)
        collapsed.dot:ClearAllPoints(); collapsed.dot:SetPoint("CENTER", collapsed, "CENTER", 0, 0)
        SetDot(collapsed.dot, metrics.dot, r, g, b)
        collapsed.dotTone = tone
        badgeText = nil
    elseif style == "bar" then
        local Format = Core.FloatingFormat
        local name = Format and Format.Truncate(summary.name, FF.BAR_NAME_WIDTH) or summary.name
        local value = summary.firstValue and StripMarkup(summary.firstValue)
        local label = value and value ~= "" and (name .. " " .. value) or name
        ApplyFont(collapsed.text, fontSize, appearance)
        collapsed.text:SetText(label)
        collapsed.text:SetTextColor(Color("text"))
        local textWidth = Measure(fontSize, label)
        local badgeWidth = 0
        if badgeText then
            ApplyFont(collapsed.badge, metrics.badgeFont, appearance)
            badgeWidth = Measure(metrics.badgeFont, badgeText) + 4
        end
        local padding = Snap(collapsed, FF.PADDING)
        width = Snap(collapsed, math.ceil(textWidth + badgeWidth) + padding * 2)
        height = Snap(collapsed, fontSize + padding * 2)
        collapsed.text:ClearAllPoints(); collapsed.text:SetPoint("TOPLEFT", collapsed, "TOPLEFT", padding, -padding)
        collapsed.text:SetWidth(math.max(1, textWidth)); collapsed.text:Show()
        if badgeText then
            collapsed.badge:ClearAllPoints(); collapsed.badge:SetPoint("RIGHT", collapsed, "RIGHT", -FF.PADDING, 0)
        end
        local background = FF.BACKGROUNDS[appearance.backgroundColor]
        local r, g, b
        if type(background) == "table" then r, g, b = background[1], background[2], background[3] else r, g, b = Color(background) end
        collapsed:SetBackdropColor(r, g, b, appearance.background and appearance.backgroundAlpha or 0)
        local lr, lg, lb = Color("lineSoft")
        collapsed:SetBackdropBorderColor(lr, lg, lb, appearance.border and 1 or 0)
    else
        width, height = metrics.size, metrics.size
        collapsed.icon:ClearAllPoints(); collapsed.icon:SetAllPoints(collapsed)
        collapsed.icon:SetTexture(summary.icon)
        collapsed.iconCropped = summary.iconCropped
        if summary.iconCropped then collapsed.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        else collapsed.icon:SetTexCoord(0, 1, 0, 1) end
        collapsed.icon:Show()
        if badgeText then
            collapsed.badge:ClearAllPoints()
            collapsed.badge:SetPoint("TOPRIGHT", collapsed, "TOPRIGHT", metrics.badgeOffset, metrics.badgeOffset)
        end
    end
    collapsed.badgeText, collapsed.badgeTone = badgeText, badgeText and badgeTone or nil
    if badgeText then
        ApplyFont(collapsed.badge, metrics.badgeFont, { outline = "thin", shadow = true })
        collapsed.badge:SetText(badgeText)
        collapsed.badge:SetTextColor(Color(badgeTone))
        collapsed.badge:Show()
    end
    collapsed.hasError = summary.error == true
    if summary.error then
        local r, g, b = Color("muted")
        local size = style == "dot" and math.max(4, math.floor(metrics.dot * 0.4 + 0.5)) or metrics.errorDot
        collapsed.errorDot:ClearAllPoints(); collapsed.errorDot:SetPoint("BOTTOMRIGHT", collapsed, "BOTTOMRIGHT", 1, -1)
        SetDot(collapsed.errorDot, size, r, g, b)
    end
    collapsed:SetSize(width, height)
    -- Flash once when the attention count goes up (never on the first
    -- collapsed render, never repeating, no sound).
    local previous = self._attention[frameID]
    self._attention[frameID] = summary.attention
    if appearance.badgeFlash and previous ~= nil and summary.attention > previous and appearance.badge ~= "none" then
        PlayFlash(collapsed)
    end
    return collapsed
end

-- Collapsed tooltip (design §6.7, 2026-12-18 MoP feedback): no title; rows
-- grouped under small muted section headers; other characters' names in
-- class colour, counts highlighted; attention rows carry the same warn
-- marker as the expanded frame; values / countdowns right-aligned; at most
-- TOOLTIP_ROWS rows, then 还有 N 项; one small muted footer line.
-- Line kinds: section / row / more / empty / footer; font "small" or "body".
local function FooterText(inCombat)
    local parts = { Core:Text("FLOATING.COLLAPSED_FOOTER_CLICK") }
    if not inCombat then parts[#parts + 1] = Core:Text("FLOATING.COLLAPSED_FOOTER_MOVE") end
    return table.concat(parts, Core:Text("FLOATING.FOOTER_SEPARATOR"))
end
FF.FooterText = FooterText

local function TooltipValue(line, now)
    if line.value and line.value ~= "" then return line.value, line.valueToneKey or "text" end
    local Format = Core.FloatingFormat
    if line.expiresAt and Format and Format.Countdown then
        local text = Format.Countdown(line.expiresAt, now)
        return text, "muted"
    end
    return nil
end

function FF:GetCollapsedTooltipLines(frameID)
    local collapsed = self._collapsedWidgets[frameID]
    local summary = collapsed and collapsed.summary or self:GetCollapsedSummary(frameID)
    if not summary then return {} end
    local F = Feeds()
    local now = F and F._serverTime and F._serverTime() or nil
    -- Unsectioned rows first, then each section in first-appearance order.
    local loose, order, bySection = {}, {}, {}
    for _, line in ipairs(summary.lines) do
        if line.section then
            if not bySection[line.section] then bySection[line.section] = {}; order[#order + 1] = line.section end
            table.insert(bySection[line.section], line)
        else
            loose[#loose + 1] = line
        end
    end
    local lines, shown, total = {}, 0, #summary.lines
    local function AddRows(rows)
        for _, line in ipairs(rows) do
            if shown >= FF.TOOLTIP_ROWS then return end
            shown = shown + 1
            local value, valueTone = TooltipValue(line, now)
            local name = line.name or ""
            if line.attention then name = Swatch("warning", FF.MARKER + 2) .. " " .. name end
            lines[#lines + 1] = { kind = "row", name = name, value = value, attention = line.attention == true,
                toneKey = line.toneKey or "text", valueToneKey = valueTone, font = "body" }
        end
    end
    AddRows(loose)
    for _, section in ipairs(order) do
        if shown >= FF.TOOLTIP_ROWS then break end
        lines[#lines + 1] = { kind = "section", name = section, font = "small" }
        AddRows(bySection[section])
    end
    if total == 0 then lines[#lines + 1] = { kind = "empty", name = Core:Text("FLOATING.COLLAPSED_EMPTY"), font = "body" } end
    local hidden = total - shown + (summary.more or 0)
    if hidden > 0 then lines[#lines + 1] = { kind = "more", name = Core:Text("FLOATING.FEED_MORE", hidden), font = "small" } end
    lines[#lines + 1] = { kind = "footer", name = FooterText(self._inCombat == true), font = "small", hint = true }
    return lines
end

-- Tooltip line fonts: GameTooltip's own font objects (they follow the
-- client's tooltip scale and are never rescaled here).  Line 1 normally uses
-- the header font, so every line gets an explicit font and the touched lines
-- are restored when the tooltip is cleared or ours hides.
local TOOLTIP_FONTS = { small = "GameTooltipTextSmall", body = "GameTooltipText" }

local function TooltipFontString(side, index)
    return _G["GameTooltipText" .. side .. index]
end

local function RestoreTooltipFonts()
    local touched = FF._tooltipFonts
    if not touched then return end
    FF._tooltipFonts = nil
    for index in pairs(touched) do
        local font = _G[index == 1 and "GameTooltipHeaderText" or "GameTooltipText"]
        for _, side in ipairs({ "Left", "Right" }) do
            local text = TooltipFontString(side, index)
            if text and text.SetFontObject and font then text:SetFontObject(font) end
        end
    end
end
FF.RestoreTooltipFonts = RestoreTooltipFonts

local function SetTooltipLineFont(index, fontKey)
    local font = _G[TOOLTIP_FONTS[fontKey] or TOOLTIP_FONTS.body]
    FF._tooltipFonts = FF._tooltipFonts or {}
    FF._tooltipFonts[index] = fontKey
    if not font then return end
    for _, side in ipairs({ "Left", "Right" }) do
        local text = TooltipFontString(side, index)
        if text and text.SetFontObject then text:SetFontObject(font) end
    end
end

function FF:ShowCollapsedTooltip(collapsed)
    if not GameTooltip or not collapsed.yiboMouse then return end
    local lines = self:GetCollapsedTooltipLines(collapsed.frameID)
    local fraction = FF.ANCHORS[collapsed.layoutAnchor or "TOPRIGHT"] or FF.ANCHORS.TOPRIGHT
    GameTooltip:SetOwner(collapsed, fraction[1] > 0.5 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    self._tooltipOwner = collapsed
    if not self._tooltipHooked and GameTooltip.HookScript then
        self._tooltipHooked = true
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", RestoreTooltipFonts)
    end
    if GameTooltip.ClearLines then GameTooltip:ClearLines() end
    RestoreTooltipFonts()
    for index, line in ipairs(lines) do
        if line.kind == "row" and line.value and GameTooltip.AddDoubleLine then
            local r, g, b = Color(line.toneKey)
            local vr, vg, vb = Color(line.valueToneKey or "text")
            GameTooltip:AddDoubleLine(line.name, line.value, r, g, b, vr, vg, vb)
        elseif line.kind == "row" or line.kind == "empty" then
            GameTooltip:AddLine(line.name, Color(line.kind == "empty" and "muted" or line.toneKey))
        else
            -- section / more / footer: muted, small.
            GameTooltip:AddLine(line.name, Color("muted"))
        end
        SetTooltipLineFont(index, line.font)
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Quick edit entries and the collapsed widget's menu (2026-12-18)
---------------------------------------------------------------------------
-- EnterEdit(): placement mode through Core.FloatingLayout (combat refused
-- there, with its own message).
function FF:EnterEdit()
    local layout = Core.FloatingLayout
    if not (layout and layout.Enter) then return false, "unavailable" end
    if self.menu then self.menu:Hide() end
    return layout:Enter()
end

-- OpenAppearanceSettings(frameID?) -> true or false: the settings workbench
-- page 悬浮框 · 外观 with this frame selected (nil = the global defaults).
-- Used by the collapsed widget's menu and by business addons (TaskHub's
-- 中枢外观); refused in combat like every settings entry.
function FF:OpenAppearanceSettings(frameID)
    local settings = Core.FloatingSettings
    if not (settings and settings.OpenAppearance) then return false end
    if self.menu then self.menu:Hide() end
    return settings:OpenAppearance(frameID)
end

-- Menu items for a collapsed widget: 展开 / 编辑摆放 / 外观… / 设置.
function FF:GetCollapsedMenuItems(frameID)
    return {
        { id = "expand", label = Core:Text("FLOATING.MENU_EXPAND"), run = function() return FF:Expand(frameID) end },
        { id = "edit", label = Core:Text("FLOATING.EDIT_LAYOUT"), disabled = self._inCombat == true, separatorBefore = true,
            run = function() return FF:EnterEdit() end },
        { id = "appearance", label = Core:Text("FLOATING.MENU_APPEARANCE"), disabled = self._inCombat == true,
            run = function() return FF:OpenAppearanceSettings(frameID) end },
        { id = "settings", label = Core:Text("FLOATING.MENU_SETTINGS"), disabled = self._inCombat == true,
            run = function()
                local view = Core.AccountView
                return view and view.ShowSettings and view:ShowSettings("floating") or false
            end },
    }
end

function FF:RunMenuItem(itemID)
    for _, item in ipairs(self.menuItems or {}) do
        if item.id == itemID then
            if item.disabled then return nil, "disabled" end
            if self.menu then self.menu:Hide() end
            return item.run()
        end
    end
    return nil, "unknown-item"
end

-- The collapsed widget's menu (restyled 2026-12-19): one themed panel of
-- flat rows (Theme:CreateMenuRow), a 1 px separator between 展开 and the
-- settings group.  Outside clicks close it through Theme:BindMenuAutoClose:
-- the old handler called the global MouseIsOver, which the Forever client
-- lacks (or which errors there), so every press - including one on a row -
-- hid the menu on mouse DOWN and the row's OnClick (mouse UP) never ran.
local function EnsureMenu()
    if FF.menu then return FF.menu end
    local theme = Theme()
    local menu = CreateFrame("Frame", "YiboCoreFloatingMenu", UIParent, "BackdropTemplate")
    if theme and theme.ApplyPixelBackdrop and menu.SetBackdrop then theme:ApplyPixelBackdrop(menu) end
    if menu.SetBackdropColor then
        local r, g, b = Color("panel"); menu:SetBackdropColor(r, g, b, 0.96)
        local lr, lg, lb = Color("line"); menu:SetBackdropBorderColor(lr, lg, lb, 1)
    end
    menu:SetFrameStrata("DIALOG")
    if menu.SetToplevel then menu:SetToplevel(true) end
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu.buttons, menu.separators = {}, {}
    menu:Hide()
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "YiboCoreFloatingMenu") end
    if theme and theme.BindMenuAutoClose then
        theme:BindMenuAutoClose(menu, function(delay, callback) FF._timer(delay, callback) end)
    end
    FF.menu = menu
    return menu
end

local function NewMenuRow(menu)
    local theme = Theme()
    if theme and theme.CreateMenuRow then return theme:CreateMenuRow(menu) end
    local row = CreateFrame("Button", nil, menu)
    row.label = NewText(row, "LEFT"); row.label:SetPoint("LEFT", row, "LEFT", 12, 0)
    function row:SetText(text) self.label:SetText(text) end
    function row:SetState(state) self.state = state; self:SetEnabled(state ~= "disabled") end
    return row
end

function FF:OpenCollapsedMenu(frameID, owner)
    local items = self:GetCollapsedMenuItems(frameID)
    self.menuItems, self.menuFrameID = items, frameID
    HideTooltip(owner)
    local theme = Theme()
    local menu = EnsureMenu()
    if theme and theme.NoteMenuOpened then theme:NoteMenuOpened(menu) end
    local metrics = theme and theme.MenuRow or { height = 24, padding = 12, inset = 4, separator = 9 }
    local height, inset = metrics.height, metrics.inset
    local labels = {}
    for index, item in ipairs(items) do labels[index] = item.label end
    local width = theme and theme.MeasureMenuWidth and theme:MeasureMenuWidth(labels, FF.MENU_WIDTH) or FF.MENU_WIDTH
    if not (theme and theme.MeasureMenuWidth) then
        for _, item in ipairs(items) do width = math.max(width, Measure(FF.BASE_FONT, item.label) + metrics.padding * 2) end
    end
    width = Snap(menu, width)
    local y, separators = inset, 0
    for _, separator in ipairs(menu.separators) do separator:Hide() end
    for index, item in ipairs(items) do
        if item.separatorBefore and index > 1 then
            separators = separators + 1
            local separator = menu.separators[separators]
            if not separator then
                separator = theme and theme.CreateMenuSeparator and theme:CreateMenuSeparator(menu) or menu:CreateTexture(nil, "ARTWORK")
                menu.separators[separators] = separator
            end
            local middle = Snap(menu, y + math.floor(metrics.separator / 2))
            separator:ClearAllPoints()
            separator:SetPoint("TOPLEFT", menu, "TOPLEFT", inset + metrics.padding / 2, -middle)
            separator:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -(inset + metrics.padding / 2), -middle)
            separator:Show()
            y = y + metrics.separator
        end
        local button = menu.buttons[index]
        if not button then
            button = NewMenuRow(menu)
            menu.buttons[index] = button
        end
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", menu, "TOPLEFT", inset, -Snap(menu, y))
        button:SetSize(width, height)
        button:SetText(item.label)
        button:SetState(item.disabled and "disabled" or "default")
        button.itemID = item.id
        button:SetScript("OnClick", function(control) FF:RunMenuItem(control.itemID) end)
        button:Show()
        y = y + height
    end
    for index = #items + 1, #menu.buttons do menu.buttons[index]:Hide() end
    menu:SetSize(width + inset * 2, Snap(menu, y + inset))
    menu:ClearAllPoints()
    local fraction = FF.ANCHORS[owner and owner.layoutAnchor or "TOPRIGHT"] or FF.ANCHORS.TOPRIGHT
    if owner then
        if fraction[1] > 0.5 then menu:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2)
        else menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2) end
    else
        menu:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    menu:Show()
    return items
end

---------------------------------------------------------------------------
-- Alpha: appearance, combat fade, Alt hover fade
---------------------------------------------------------------------------
function FF:ComputeAlpha(frameID, appearance, expanded)
    if self._editMode then
        local frame = SavedFrame(frameID)
        return frame and frame.visible == false and FF.EDIT_HIDDEN_ALPHA or 1
    end
    local c = self:GetConditions(frameID)
    local alpha = appearance.alpha
    if self._env.combat and c.combat == "fade" then alpha = alpha * FF.COMBAT_FADE end
    local widget = self._widgets[frameID]
    if expanded and c.mouseoverFade and self._alt and widget and widget.hovered then alpha = FF.HOVER_ALPHA end
    return alpha
end

local function ApplyAlpha(control, alpha)
    control.yiboAlpha = alpha
    control:SetAlpha(alpha)
end

function FF:UpdateAlpha(frameID)
    local widget, collapsed = self._widgets[frameID], self._collapsedWidgets[frameID]
    local appearance = (widget and widget.appearance) or (collapsed and collapsed.appearance)
    if not appearance then return end
    if widget then ApplyAlpha(widget, self:ComputeAlpha(frameID, appearance, true)) end
    if collapsed then ApplyAlpha(collapsed, self:ComputeAlpha(frameID, appearance, false)) end
end

-- Current alpha of whichever widget is shown (spec helper).
function FF:GetFrameAlpha(frameID)
    local collapsed = self._collapsedWidgets[frameID]
    if collapsed and collapsed:IsShown() then return collapsed.yiboAlpha end
    local widget = self._widgets[frameID]
    return widget and widget.yiboAlpha or nil
end

function FF:SetHover(widget, hovered)
    if not widget or widget.isCollapsed then return end
    hovered = hovered == true and self._alt == true
    if widget.hovered == hovered then return end
    widget.hovered = hovered
    self:UpdateAlpha(widget.frameID)
end

function FF:CheckHover(widget)
    if not widget then return end
    self:SetHover(widget, widget.IsMouseOver and widget:IsMouseOver() or false)
end

---------------------------------------------------------------------------
-- Mouse, tooltip, clicks
---------------------------------------------------------------------------
local function ApplyCollapsedMouse(collapsed)
    local appearance = collapsed.appearance or FF.APPEARANCE_DEFAULTS
    local enabled = collapsed:IsShown() == true and (appearance.collapsedMouse or FF._alt == true)
    collapsed.yiboMouse = enabled
    collapsed:EnableMouse(enabled)
    if not enabled then HideTooltip(collapsed) end
end

-- Quick buttons (2026-12-19): 编辑摆放 and 收缩 beside the top corner of an
-- expanded frame, outside it on the side facing the screen centre (a frame
-- on the right half gets them on its left), so they never cover a title or
-- value.  They show while the cursor is over an interactive frame (a feed
-- frame that is not click-through, out of combat) and, for every frame,
-- while Alt is held (click-through frames: the only way to reach them).
-- Leaving the frame and its buttons hides them after HOVER_GRACE seconds,
-- so moving from the frame onto a button keeps them.  Never in placement
-- mode; 编辑摆放 never in combat (placement refuses combat), 收缩 in combat
-- only through Alt.
local function QuickTooltip(control, title, hint)
    if not GameTooltip then return end
    local fraction = FF.ANCHORS[control.widget and control.widget.layoutAnchor or "TOPRIGHT"] or FF.ANCHORS.TOPRIGHT
    GameTooltip:SetOwner(control, fraction[1] > 0.5 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    FF._tooltipOwner = control
    if GameTooltip.ClearLines then GameTooltip:ClearLines() end
    GameTooltip:AddLine(title, Color("text"))
    if hint then GameTooltip:AddLine(hint, Color("muted")) end
    GameTooltip:Show()
end

local function NewQuickButton(widget, texture, onClick, title, hint)
    local button = CreateFrame("Button", nil, widget, "BackdropTemplate")
    button.widget = widget
    button:SetSize(FF.HOVER_BUTTON, FF.HOVER_BUTTON)
    if button.SetFrameLevel and widget.GetFrameLevel then button:SetFrameLevel((widget:GetFrameLevel() or 1) + 5) end
    local theme = Theme()
    if theme and theme.ApplyPixelBackdrop and button.SetBackdrop then
        theme:ApplyPixelBackdrop(button)
        local r, g, b = Color("panel"); button:SetBackdropColor(r, g, b, 0.96)
        local lr, lg, lb = Color("line"); button:SetBackdropBorderColor(lr, lg, lb, 1)
    end
    button.texture = button:CreateTexture(nil, "OVERLAY")
    button.texture:SetSize(FF.HOVER_ICON, FF.HOVER_ICON)
    button.texture:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.texture:SetTexture(texture)
    if button.RegisterForClicks then button:RegisterForClicks("LeftButtonUp") end
    button:SetScript("OnClick", function(control) if control.yiboMouse then onClick(control.widget) end end)
    button:SetScript("OnEnter", function(control)
        FF:SetHover(control.widget, true)
        FF:NoteQuickHover(control.widget, true)
        if control.SetBackdropBorderColor then control:SetBackdropBorderColor(Color("accent")) end
        QuickTooltip(control, Core:Text(title), hint and Core:Text(hint) or nil)
    end)
    button:SetScript("OnLeave", function(control)
        if control.SetBackdropBorderColor then local r, g, b = Color("line"); control:SetBackdropBorderColor(r, g, b, 1) end
        HideTooltip(control); FF:CheckHover(control.widget); FF:NoteQuickHover(control.widget, false)
    end)
    button:Hide()
    return button
end

-- Places the pair outside the top corner facing the screen centre:
-- [编辑][收缩]|frame  or  frame|[收缩][编辑].
local function PlaceQuickButtons(widget)
    local collapse, edit = widget.collapseButton, widget.editButton
    local fraction = FF.ANCHORS[widget.layoutAnchor or "TOPRIGHT"] or FF.ANCHORS.TOPRIGHT
    local gap = FF.HOVER_GAP
    if collapse then
        collapse:ClearAllPoints()
        if fraction[1] > 0.5 then collapse:SetPoint("TOPRIGHT", widget, "TOPLEFT", -gap, 0)
        else collapse:SetPoint("TOPLEFT", widget, "TOPRIGHT", gap, 0) end
    end
    if edit then
        edit:ClearAllPoints()
        local beside = collapse and collapse:IsShown() and collapse or widget
        if fraction[1] > 0.5 then edit:SetPoint("TOPRIGHT", beside, "TOPLEFT", -gap, 0)
        else edit:SetPoint("TOPLEFT", beside, "TOPRIGHT", gap, 0) end
    end
end

local function UpdateQuickButtons(widget)
    local base = widget:IsShown() == true and not FF._editMode
    local alt = base and FF._alt == true
    local hover = base and widget.yiboHoverable == true and widget.yiboHoverShown == true
    local collapseShown = alt or hover
    local editShown = (alt or hover) and not FF._inCombat
    if collapseShown and not widget.collapseButton then
        widget.collapseButton = NewQuickButton(widget, FF.COLLAPSE_TEXTURE,
            function(owner) FF:Collapse(owner.frameID) end, "FLOATING.COLLAPSE", "FLOATING.COLLAPSE_HINT")
    end
    if editShown and not widget.editButton then
        widget.editButton = NewQuickButton(widget, FF.EDIT_TEXTURE,
            function() FF:EnterEdit() end, "FLOATING.EDIT_LAYOUT", "FLOATING.ALT_MOVE_HINT")
    end
    local collapse, edit = widget.collapseButton, widget.editButton
    if collapse then
        if collapseShown then collapse:Show() else collapse:Hide() end
        SetMouse(collapse, collapseShown)
    end
    if edit then
        if editShown then edit:Show() else edit:Hide() end
        SetMouse(edit, editShown)
    end
    if collapseShown or editShown then PlaceQuickButtons(widget) end
end

local function IsOver(region)
    if not (region and region.IsShown and region:IsShown() and region.IsMouseOver) then return false end
    local ok, over = pcall(region.IsMouseOver, region)
    return ok and over == true
end

-- NoteQuickHover(widget, inside): OnEnter / OnLeave of the frame body, its
-- rows and its quick buttons.  Entering shows the buttons of a hoverable
-- frame and cancels a pending hide; leaving re-checks after HOVER_GRACE.
function FF:NoteQuickHover(widget, inside)
    if not widget or widget.isCollapsed then return end
    widget.yiboHoverSerial = (widget.yiboHoverSerial or 0) + 1
    if inside then
        if widget.yiboHoverable and not widget.yiboHoverShown then
            widget.yiboHoverShown = true
            UpdateQuickButtons(widget)
        end
        return
    end
    if not widget.yiboHoverShown then return end
    local serial = widget.yiboHoverSerial
    self._timer(FF.HOVER_GRACE, function()
        if widget.yiboHoverSerial ~= serial or not widget.yiboHoverShown then return end
        if IsOver(widget) or IsOver(widget.collapseButton) or IsOver(widget.editButton) then return end
        widget.yiboHoverShown = nil
        UpdateQuickButtons(widget)
    end)
end

-- Whether the quick buttons of an expanded frame are shown (spec helper).
function FF:AreQuickButtonsShown(frameID)
    local widget = self._widgets[frameID]
    local collapse = widget and widget.collapseButton
    return collapse ~= nil and collapse:IsShown() == true
end

local function ApplyMouse(widget)
    local isFeed = widget.kind == "feed"
    local interactive = isFeed and FF:IsFeedInteractive(widget.frameID, widget.appearance) or (not isFeed and FF._alt == true)
    -- Placement mode owns the mouse through its own handles.
    if FF._editMode then interactive = false end
    widget.yiboMouse = interactive and widget:IsShown() == true
    for _, row in ipairs(widget.rows) do
        SetMouse(row, interactive and row:IsShown() and (not isFeed or row.rowID ~= nil))
    end
    local altShown = FF._alt == true and not FF._editMode and widget:IsShown() == true
    -- Hover quick buttons: frames that take clicks without Alt.
    widget.yiboHoverable = isFeed and interactive and not FF._inCombat and widget:IsShown() == true or nil
    if not widget.yiboHoverable then widget.yiboHoverShown = nil end
    UpdateQuickButtons(widget)
    -- The frame body takes the mouse while Alt is held (Alt move out of
    -- combat, mouseoverFade) and on a hoverable frame (hover detection).
    local conditions = FF:GetConditions(widget.frameID)
    widget.yiboBodyMouse = (altShown and (not FF._inCombat or conditions.mouseoverFade == true)) or widget.yiboHoverable == true
    widget:EnableMouse(widget.yiboBodyMouse)
    if not altShown and widget.hovered then FF:SetHover(widget, false) end
end

function FF:IsFrameMouseEnabled(frameID)
    local collapsed = self._collapsedWidgets[frameID]
    if collapsed and collapsed:IsShown() then return collapsed.yiboMouse == true end
    local widget = self._widgets[frameID]
    if not widget or not widget:IsShown() then return false end
    for _, row in ipairs(widget.rows) do if row.shown ~= false and row.yiboMouse then return true end end
    return false
end

local function FormatTime(timestamp)
    return date and date("%Y-%m-%d %H:%M", timestamp) or tostring(timestamp)
end

-- Tooltip lines for a row (also used by the spec).
function FF:GetTooltipLines(row)
    local lines, model = {}, row and row.model
    if not model then return lines end
    if row.kind == "item" then
        lines[#lines + 1] = model.label and model.label.title or model.title
        local R = Readings()
        local scopeLine = FF.ScopeTooltip(model.ref and model.ref.scope, R and R:GetCurrentCharacterID())
        if scopeLine then lines[#lines + 1] = scopeLine end
        if model.settingsText then lines[#lines + 1] = model.settingsText end
        for _, line in ipairs(model.detail or {}) do lines[#lines + 1] = line end
        if model.observedAt then lines[#lines + 1] = Core:Text("FLOATING.TOOLTIP_OBSERVED", FormatTime(model.observedAt)) end
        lines[#lines + 1] = Core:Text("FLOATING.TOOLTIP_SOURCE", model.providerTitle or model.providerID or "")
    elseif model.tooltip then
        local names = WhoLabel(model)
        if names then lines[#lines + 1] = names end
        for _, line in ipairs(model.tooltip) do
            lines[#lines + 1] = (line.who and "    " or "") .. FeedLabel(line)
        end
    else
        if model.text then lines[#lines + 1] = model.text end
        for _, line in ipairs(model.detail or {}) do lines[#lines + 1] = line end
    end
    return lines
end

function FF:ShowTooltip(row)
    if not GameTooltip or not row.model then return end
    local lines = self:GetTooltipLines(row)
    if #lines == 0 then return end
    local fraction = FF.ANCHORS[row.widget and row.widget.layoutAnchor or "TOPRIGHT"] or FF.ANCHORS.TOPRIGHT
    GameTooltip:SetOwner(row, fraction[1] > 0.5 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    self._tooltipOwner = row
    if GameTooltip.ClearLines then GameTooltip:ClearLines() end
    for index, line in ipairs(lines) do
        local r, g, b = Color(index == 1 and "text" or "muted")
        GameTooltip:AddLine(line, r, g, b, row.model.tooltip ~= nil)
    end
    if self._alt and not self._inCombat and not self._editMode then GameTooltip:AddLine(Core:Text("FLOATING.ALT_MOVE_HINT"), Color("muted")) end
    GameTooltip:Show()
end

function FF:OnRowClick(row, button)
    local widget = row.widget
    if not widget or widget.kind ~= "feed" or not row.rowID or not row.yiboMouse then return end
    local F = Feeds()
    if F then F:Activate(widget.frameID, row.rowID, button) end
end

function FF:SetAltDown(down)
    down = down == true
    if self._alt == down then return end
    self._alt = down
    -- Releasing Alt mid-drag drops the frame where it is.
    if not down and Layout() and Layout().OnAltReleased then Layout():OnAltReleased() end
    for _, widget in pairs(self._widgets) do ApplyMouse(widget) end
    for _, collapsed in pairs(self._collapsedWidgets) do ApplyCollapsedMouse(collapsed) end
    if not down then HideTooltip() end
end

-- Combat changes the feed mouse and the combat condition of every frame
-- (fade / collapse / hide); a combat-only expand ends with the fight.
function FF:SetInCombat(inCombat)
    inCombat = inCombat == true
    if self._inCombat == inCombat and self._env.combat == inCombat then return end
    self._inCombat = inCombat
    self._env.combat = inCombat
    if not inCombat then self._combatExpanded = {} end
    if inCombat and Layout() and Layout().CancelAltDrag then Layout():CancelAltDrag() end
    for _, widget in pairs(self._widgets) do ApplyMouse(widget) end
    self:Sync()
end

-- Environment event (zone, rest, pet battle): re-read and reconcile.
function FF:OnEnvironmentChanged()
    if self:ReadEnvironment() then self:Sync() end
end

---------------------------------------------------------------------------
-- Visibility and refresh
---------------------------------------------------------------------------
-- Whether a frame wants data: master switch, runtime toggle, the frame's
-- eye flag, display conditions; empty item frames never do.
function FF:IsActive(frameID)
    local frame, display = SavedFrame(frameID)
    if not frame or not display then return false end
    if frame.kind ~= "feed" and #(frame.items or {}) == 0 then return false end
    -- Placement mode (Core.FloatingLayout) shows every non-empty frame:
    -- eye-hidden (at EDIT_HIDDEN_ALPHA), condition-hidden and switched off.
    if self._editMode then return true end
    if display.enabled == false or not self._allShown or frame.visible == false then return false end
    return self:ShouldShow(frameID) == true
end

local function SetRuntimeVisible(frameID, frame, active)
    if (FF._active[frameID] == true) == active then return end
    FF._active[frameID] = active or nil
    local runtime = frame.kind == "feed" and Feeds() or Readings()
    if runtime then runtime:SetFrameVisible(frameID, active) end
end

-- One layout pass for a frame.
function FF:RefreshFrame(frameID)
    local frame = SavedFrame(frameID)
    local widget = self._widgets[frameID]
    if not frame then
        if widget then widget:Hide(); for _, row in ipairs(widget.rows) do SetMouse(row, false) end end
        local collapsed = self._collapsedWidgets[frameID]
        if collapsed then collapsed:Hide(); ApplyCollapsedMouse(collapsed) end
        self._widgets[frameID], self._active[frameID], self._widthCache[frameID] = nil, nil, nil
        self._collapsedWidgets[frameID], self._attention[frameID], self._combatExpanded[frameID] = nil, nil, nil
        return
    end
    local active = self:IsActive(frameID)
    SetRuntimeVisible(frameID, frame, active)
    local collapsedWidget = self._collapsedWidgets[frameID]
    if not active then
        if widget then widget:Hide(); ApplyMouse(widget) end
        if collapsedWidget then collapsedWidget:Hide(); ApplyCollapsedMouse(collapsedWidget) end
        self._attention[frameID] = nil
        return
    end
    local appearance = self:GetAppearance(frameID)
    if self:IsCollapsed(frameID) then
        if widget then widget:Hide(); ApplyMouse(widget) end
        collapsedWidget = self:LayoutCollapsed(frameID, appearance)
        self._layouts = (self._layouts or 0) + 1
        Place(collapsedWidget, self:GetLayout(frameID))
        if Layout() and Layout().FollowDrag then Layout():FollowDrag(frameID, collapsedWidget) end
        collapsedWidget:Show()
        ApplyCollapsedMouse(collapsedWidget)
        self:UpdateAlpha(frameID)
        return
    end
    self._attention[frameID] = nil
    if collapsedWidget then collapsedWidget:Hide(); ApplyCollapsedMouse(collapsedWidget) end
    widget = EnsureWidget(frameID)
    widget.kind = frame.kind == "feed" and "feed" or "items"
    ApplyChrome(widget, appearance)
    local hasRows
    if widget.kind == "feed" then hasRows = self:LayoutFeed(frameID, widget, appearance)
    else hasRows = self:LayoutItems(frameID, widget, appearance) end
    self._layouts = (self._layouts or 0) + 1
    if hasRows then
        Place(widget, self:GetLayout(frameID))
        if not self._editMode and Layout() and Layout().FollowDrag then Layout():FollowDrag(frameID, widget) end
        widget:Show()
    else
        widget:Hide()
    end
    ApplyMouse(widget)
    self:UpdateAlpha(frameID)
    if self._editMode and self._editListener then pcall(self._editListener, frameID, widget) end
end

function FF:MarkDirty(frameIDs)
    for _, id in ipairs(frameIDs or {}) do self._dirty[id] = true end
    self:Schedule()
end

function FF:Schedule()
    if self._scheduled or not self._started then return end
    self._scheduled = true
    self._timer(0, function() FF._scheduled = nil; FF:Flush() end)
end

function FF:Flush()
    local ids = {}
    for id in pairs(self._dirty) do ids[#ids + 1] = id end
    self._dirty = {}
    table.sort(ids)
    for _, id in ipairs(ids) do self:RefreshFrame(id) end
end

-- Reconcile every saved frame and drop widgets of deleted ones, now.
function FF:Sync()
    if not self._started then return end
    local display = Store()
    local seen = {}
    for _, id in ipairs(display and display.frameOrder or {}) do seen[id] = true; self._dirty[id] = true end
    for id in pairs(self._widgets) do if not seen[id] then self._dirty[id] = true end end
    for id in pairs(self._active) do if not seen[id] then self._dirty[id] = true end end
    self:Flush()
end

-- Appearance / layout changed (settings page): width is recomputed.
function FF:InvalidateLayout(frameID)
    if frameID then self._widthCache[frameID] = nil else self._widthCache = {} end
    if frameID then self:MarkDirty({ frameID }) else self:Sync() end
end

-- Re-apply anchors after a UI scale or resolution change.
function FF:Reposition()
    for frameID, widget in pairs(self._widgets) do
        if widget:IsShown() then Place(widget, self:GetLayout(frameID)) end
    end
    for frameID, collapsed in pairs(self._collapsedWidgets) do
        if collapsed:IsShown() then Place(collapsed, self:GetLayout(frameID)) end
    end
end

function FF:GetCollapsedWidget(frameID) return self._collapsedWidgets[frameID] end

-- Runtime show/hide of all frames (not persisted).
function FF:SetAllShown(shown)
    self._allShown = shown ~= false
    self:Sync()
    return self._allShown
end

function FF:IsAllShown() return self._allShown end

-- Persistent master switch (settings.floatingDisplay.enabled).
function FF:SetEnabled(enabled)
    local display = Store()
    if not display then return nil, "not-ready" end
    display.enabled = enabled ~= false
    self:Sync()
    return display.enabled
end

-- Persistent per-frame eye flag (frame.visible).
function FF:SetFrameShown(frameID, visible)
    local frame = SavedFrame(frameID)
    if not frame then return nil, "unknown-frame" end
    frame.visible = visible ~= false
    self._dirty[frameID] = true
    if self._started then self:Flush() end
    return frame.visible
end

function FF:ToggleAll() return self:SetAllShown(not self._allShown) end

-- Placement mode switch (owned by Core.FloatingLayout, never persisted).
-- listener(frameID, widget) runs after every expanded layout pass so the
-- edit handles follow rebuilt rows.
function FF:SetEditMode(enabled, listener)
    enabled = enabled == true
    self._editMode = enabled or nil
    self._editListener = enabled and listener or nil
    if enabled then HideTooltip() end
    self._widthCache = {}
    self:Sync()
    return enabled
end

function FF:IsEditMode() return self._editMode == true end

function FF:GetWidget(frameID) return self._widgets[frameID] end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
function FF:Start()
    if self._started then return true end
    if not Core:IsInitialized() or not Readings() then return false end
    self._started = true
    local function OnChanged(frameIDs) FF:MarkDirty(frameIDs) end
    self._readingsToken = Readings():Subscribe(OnChanged)
    if Feeds() then self._feedsToken = Feeds():Subscribe(OnChanged) end
    if CreateFrame and not self._eventFrame then
        local frame = CreateFrame("Frame")
        self._eventFrame = frame
        local events = { "MODIFIER_STATE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_UPDATE_RESTING" }
        if self:SupportsPetBattles() then
            events[#events + 1] = "PET_BATTLE_OPENING_START"
            events[#events + 1] = "PET_BATTLE_CLOSE"
        end
        for _, event in ipairs(events) do
            pcall(frame.RegisterEvent, frame, event)
        end
        frame:SetScript("OnEvent", function(_, event, key, state)
            if event == "MODIFIER_STATE_CHANGED" then
                if type(key) == "string" and not key:find("ALT") then return end
                local down
                if IsAltKeyDown then down = IsAltKeyDown() and true or false else down = state == 1 or state == true end
                FF:SetAltDown(down)
            elseif event == "PLAYER_REGEN_DISABLED" then
                FF:SetInCombat(true)
            elseif event == "PLAYER_REGEN_ENABLED" then
                FF:SetInCombat(false)
            elseif event == "PET_BATTLE_OPENING_START" then
                -- C_PetBattles.IsInBattle may still be false this early.
                FF:ReadEnvironment()
                if not FF._env.petBattle then FF._env.petBattle = true end
                FF:Sync()
            elseif event == "PET_BATTLE_CLOSE" then
                FF:ReadEnvironment()
                FF._env.petBattle = false
                FF:Sync()
            else
                FF:OnEnvironmentChanged()
            end
        end)
    end
    self._inCombat = InCombatLockdown and InCombatLockdown() and true or false
    self:ReadEnvironment()
    self:Sync()
    return true
end

Core.Events:Register("CORE_READY", FF, function(owner) owner:Start() end)
Core.Events:Register("UI_SCALE_CHANGED", FF, function(owner) owner:Reposition() end)
Core.Events:Register("DISPLAY_SIZE_CHANGED", FF, function(owner) owner:Reposition() end)
if Core:IsInitialized() then FF:Start() end

-- 2: FeedRow `forWhom` and `emphasis` (2026-12-19, Core Mists 1.28.0 / Forever 0.18.0 / Retail 0.15.0).
Core.Capabilities:Register("floating-display", 2)
