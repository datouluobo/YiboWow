local _, Addon = ...
-- Small page-local building blocks composed only from Core Theme controls
-- and tokens: panels, chips, state glyphs, auto-sized buttons and frame
-- pools. No colours, fonts or sizes are invented here; all come from Theme.
local Widgets = {}
Addon.Widgets = Widgets

local function Theme() return Addon.core.UITheme end
local function Color(c) return c[1], c[2], c[3], c[4] or 1 end
Widgets.Color = Color

-- Fixed geometry of this page (Theme.Space / Theme.Size based).
Widgets.ROW_H = 32
Widgets.PANE_HEAD_H = 36
Widgets.TABLE_HEAD_H = 30
Widgets.CHIP_H = 28
Widgets.LEGEND_H = 34
Widgets.SLOT = 16

-- Amber "原 xx" badge, red must-change and accent: Theme semantic colours.
function Widgets.Colors()
    local C = Theme().Colors
    return { text = C.text, muted = C.muted, accent = C.accent, amber = C.goalAdded, red = C.limitReached,
        ok = C.success, line = C.line, soft = C.lineSoft, panel = C.panel, row = C.row, alt = C.alternate,
        selected = C.selected, bg = C.bg, toolbar = C.toolbar, chrome = C.chrome, danger = C.danger,
        dangerSurface = C.dangerSurface }
end

function Widgets.Panel(parent, fill, border)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Theme():ApplyPixelBackdrop(frame)
    local C = Widgets.Colors()
    frame:SetBackdropColor(Color(fill or C.panel))
    frame:SetBackdropBorderColor(Color(border or C.soft))
    return frame
end

function Widgets.Text(parent, size, color, justify)
    local theme = Theme()
    return theme:CreateText(parent, size or theme.Font.body, color or theme.Colors.text, justify)
end

function Widgets.Measure(size, text)
    return Theme():MeasureText(size, text)
end

-- Button sized to its label (Theme button label uses the body font).
function Widgets.Button(parent, label, kind)
    local theme = Theme()
    local button = theme:CreateButton(parent, 60, label, kind or "secondary")
    Widgets.FitButton(button, label)
    return button
end

function Widgets.FitButton(button, label)
    local theme = Theme()
    button:SetText(label)
    button:SetWidth(math.max(48, theme:MeasureText(theme.Font.body, label) + theme.Space.md * 2))
    return button:GetWidth()
end

function Widgets.SetEnabled(button, enabled)
    button:SetEnabled(enabled)
    button:SetState(enabled and "default" or "disabled")
end

-- Frame pool keyed by owner; Begin hides everything, Take reuses in order.
function Widgets.Pool(parent, factory)
    local pool = { parent = parent, factory = factory, items = {}, used = 0 }
    function pool:Begin()
        for _, item in ipairs(self.items) do item:Hide() end
        self.used = 0
    end
    function pool:Take()
        self.used = self.used + 1
        local item = self.items[self.used]
        if not item then
            item = self.factory(self.parent)
            self.items[self.used] = item
        end
        item:Show()
        return item
    end
    return pool
end

-------------------------------------------------------------------------------
-- State glyph: lock / must / fixed / free, drawn with plain textures so no
-- font glyph is needed. Every use also carries a text label (legend,
-- tooltip, editor title), so colour never stands alone.
-------------------------------------------------------------------------------

function Widgets.StateGlyph(parent)
    local glyph = CreateFrame("Frame", nil, parent)
    glyph:SetSize(Widgets.SLOT, Widgets.SLOT)
    local function Tex() return glyph:CreateTexture(nil, "OVERLAY") end
    glyph.body, glyph.shackleL, glyph.shackleR, glyph.shackleT = Tex(), Tex(), Tex(), Tex()
    glyph.body:SetSize(11, 7); glyph.body:SetPoint("BOTTOM", glyph, "BOTTOM", 0, 2)
    glyph.shackleL:SetSize(2, 5); glyph.shackleL:SetPoint("BOTTOMLEFT", glyph.body, "TOPLEFT", 2, 0)
    glyph.shackleR:SetSize(2, 5); glyph.shackleR:SetPoint("BOTTOMRIGHT", glyph.body, "TOPRIGHT", -2, 0)
    glyph.shackleT:SetSize(7, 2); glyph.shackleT:SetPoint("BOTTOM", glyph.body, "TOP", 0, 4)
    glyph.box = CreateFrame("Frame", nil, glyph, "BackdropTemplate")
    glyph.box:SetSize(14, 14); glyph.box:SetPoint("CENTER")
    Theme():ApplyPixelBackdrop(glyph.box)
    glyph.cross = Widgets.Text(glyph.box, Theme().Font.meta, nil, "CENTER")
    glyph.cross:SetAllPoints(); glyph.cross:SetText("x")
    function glyph:SetGlyph(state)
        local C = Widgets.Colors()
        local lock = state == "lock" or state == "fixed"
        for _, part in ipairs({ self.body, self.shackleL, self.shackleR, self.shackleT }) do
            part:SetShown(lock)
            if lock then
                local color = state == "fixed" and C.muted or C.accent
                part:SetColorTexture(color[1], color[2], color[3], state == "fixed" and 0.7 or 1)
            end
        end
        self.box:SetShown(state == "must" or state == "free")
        if state == "must" then
            self.box:SetBackdropColor(0, 0, 0, 0)
            self.box:SetBackdropBorderColor(Color(C.red))
            self.cross:SetTextColor(Color(C.red)); self.cross:Show()
        elseif state == "free" then
            self.box:SetBackdropColor(0, 0, 0, 0)
            self.box:SetBackdropBorderColor(Color(C.soft))
            self.cross:Hide()
        end
    end
    glyph:SetGlyph(nil)
    return glyph
end

-------------------------------------------------------------------------------
-- Chips: condition summary tokens. opts: tag (left label), tagColor,
-- border, muted, dashed (add chip), highlight.
-------------------------------------------------------------------------------

function Widgets.Chip(parent)
    local chip = CreateFrame("Button", nil, parent, "BackdropTemplate")
    Theme():ApplyPixelBackdrop(chip)
    chip:SetHeight(Widgets.CHIP_H)
    chip.tag = Widgets.Text(chip, Theme().Font.meta)
    chip.label = Widgets.Text(chip, Theme().Font.assist)
    function chip:Set(text, opts)
        opts = opts or {}
        local theme, C = Theme(), Widgets.Colors()
        local pad, gap = 10, 6
        local tagWidth = 0
        self.tag:ClearAllPoints(); self.label:ClearAllPoints()
        if opts.tag then
            self.tag:SetText(opts.tag); self.tag:SetTextColor(Color(opts.tagColor or C.red))
            tagWidth = Widgets.Measure(theme.Font.meta, opts.tag)
            self.tag:SetPoint("LEFT", pad, 0); self.tag:SetWidth(tagWidth); self.tag:Show()
            self.label:SetPoint("LEFT", self.tag, "RIGHT", gap, 0)
        else
            self.tag:Hide()
            self.label:SetPoint("LEFT", pad, 0)
        end
        self.label:SetText(text)
        self.label:SetTextColor(Color(opts.muted and C.muted or (opts.dashed and C.accent or C.text)))
        local textWidth = Widgets.Measure(theme.Font.assist, text)
        local width = pad * 2 + textWidth + (opts.tag and (tagWidth + gap) or 0)
        if opts.maxWidth and width > opts.maxWidth then
            textWidth = math.max(20, textWidth - (width - opts.maxWidth))
            width = opts.maxWidth
        end
        self.label:SetWidth(textWidth)
        self:SetWidth(width)
        local border = opts.highlight and C.accent or opts.border or (opts.onClick and theme.Colors.controlEdge) or C.soft
        self:SetBackdropColor(Color(opts.dashed and C.bg or C.row))
        self:SetBackdropBorderColor(Color(border))
        self:EnableMouse(opts.onClick ~= nil or opts.tooltip ~= nil)
        self:SetScript("OnClick", opts.onClick)
        if opts.tooltip then theme:BindTooltip(self, opts.tooltip, opts.tooltipLines)
        else theme:ClearTooltip(self) end
        return width
    end
    return chip
end

-- Lays chips left to right and wraps. items: { { text, opts }, ... }.
-- Returns used height.
function Widgets.FlowChips(pool, anchor, x, y, width, items)
    local gap = 6
    local cx, cy = 0, 0
    for _, item in ipairs(items) do
        local chip = pool:Take()
        local opts = item[2] or {}
        opts.maxWidth = width
        local w = chip:Set(item[1], opts)
        if cx > 0 and cx + w > width then cx, cy = 0, cy + Widgets.CHIP_H + gap end
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", anchor, "TOPLEFT", x + cx, -(y + cy))
        cx = cx + w + gap
    end
    return #items > 0 and (cy + Widgets.CHIP_H) or Widgets.CHIP_H
end

-- Width Chip:Set gives an item (same formula), capped at maxWidth.
function Widgets.ChipWidth(item, maxWidth)
    local theme, opts = Theme(), item[2] or {}
    local w = 20 + Widgets.Measure(theme.Font.assist, item[1])
    if opts.tag then w = w + Widgets.Measure(theme.Font.meta, opts.tag) + 6 end
    if maxWidth and w > maxWidth then w = maxWidth end
    return w
end

-- Height FlowChips would use for items, without creating frames (layout budget).
function Widgets.FlowHeight(items, width)
    local gap, cx, cy = 6, 0, 0
    for _, item in ipairs(items) do
        local w = Widgets.ChipWidth(item, width)
        if cx > 0 and cx + w > width then cx, cy = 0, cy + Widgets.CHIP_H + gap end
        cx = cx + w + gap
    end
    return #items > 0 and (cy + Widgets.CHIP_H) or Widgets.CHIP_H
end

-- One line of chips that never wraps. When the items do not fit, the tail is
-- replaced by one overflow chip built by more(n, hiddenItems); items with
-- opts.extra (the "+ condition" chip) are dropped then and not counted.
-- Returns the number of hidden counted items.
function Widgets.LineChips(pool, anchor, x, y, width, items, more)
    local gap = 6
    local total = 0
    for i, item in ipairs(items) do total = total + Widgets.ChipWidth(item, width) + (i > 1 and gap or 0) end
    local shown, hidden = items, {}
    local counted = {}
    for _, item in ipairs(items) do
        if not (item[2] and item[2].extra) then counted[#counted + 1] = item end
    end
    -- A single chip (e.g. merged preferences) is truncated instead.
    if total > width and #counted <= 1 then shown = counted end
    if total > width and #counted > 1 then
        local k, used = 0, 0
        for i = 1, #counted do
            local w = Widgets.ChipWidth(counted[i], width)
            local rest = #counted - i
            local overflow = rest > 0 and (gap + Widgets.ChipWidth(more(rest, {}), width)) or 0
            if used + (i > 1 and gap or 0) + w + overflow > width then break end
            used, k = used + (i > 1 and gap or 0) + w, i
        end
        shown = {}
        for i = 1, k do shown[i] = counted[i] end
        for i = k + 1, #counted do hidden[#hidden + 1] = counted[i] end
        if #hidden > 0 then shown[#shown + 1] = more(#hidden, hidden) end
    end
    local cx = 0
    for _, item in ipairs(shown) do
        local chip = pool:Take()
        local opts = item[2] or {}
        opts.maxWidth = math.max(20, width - cx)
        local w = chip:Set(item[1], opts)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", anchor, "TOPLEFT", x + cx, -y)
        cx = cx + w + gap
    end
    return #hidden
end

-- Natural single-line width of chips (for wrap decisions).
function Widgets.ChipsWidth(items)
    local theme, total = Theme(), 0
    for i, item in ipairs(items) do
        local opts = item[2] or {}
        local w = 20 + Widgets.Measure(theme.Font.assist, item[1])
        if opts.tag then w = w + Widgets.Measure(theme.Font.meta, opts.tag) + 6 end
        total = total + w + (i > 1 and 6 or 0)
    end
    return total
end

-------------------------------------------------------------------------------
-- Small badge (new / was / excluded / not scanned).
-------------------------------------------------------------------------------

function Widgets.Badge(parent)
    local badge = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Theme():ApplyPixelBackdrop(badge)
    badge:SetHeight(18)
    badge.label = Widgets.Text(badge, Theme().Font.meta, nil, "CENTER")
    badge.label:SetAllPoints()
    -- style: "was" amber outline, "new" accent fill, "red" text only, "muted"
    function badge:Set(text, style)
        local C = Widgets.Colors()
        self.label:SetText(text)
        local width = Widgets.Measure(Theme().Font.meta, text) + 8
        self:SetWidth(width)
        if style == "new" then
            self:SetBackdropColor(Color(C.accent)); self:SetBackdropBorderColor(Color(C.accent))
            self.label:SetTextColor(Color(C.bg))
        elseif style == "was" then
            self:SetBackdropColor(0, 0, 0, 0); self:SetBackdropBorderColor(Color(C.amber))
            self.label:SetTextColor(Color(C.amber))
        elseif style == "red" then
            self:SetBackdropColor(0, 0, 0, 0); self:SetBackdropBorderColor(0, 0, 0, 0)
            self.label:SetTextColor(Color(C.red))
        else
            self:SetBackdropColor(0, 0, 0, 0); self:SetBackdropBorderColor(Color(C.soft))
            self.label:SetTextColor(Color(C.muted))
        end
        return width
    end
    return badge
end

-------------------------------------------------------------------------------
-- Overlay panel inside the page (condition and cell editors). Core's
-- attached-panel:1 attaches to Blizzard host frames, not to account pages,
-- so the editors are page-owned overlays that never leave the Core window.
-------------------------------------------------------------------------------

function Widgets.Overlay(parent)
    local C = Widgets.Colors()
    local overlay = Widgets.Panel(parent, C.panel, C.line)
    overlay:SetFrameLevel((parent:GetFrameLevel() or 1) + 40)
    overlay:EnableMouse(true)
    overlay:Hide()
    return overlay
end

-- Confirmation dialog through the native popup (Builds pattern).
function Widgets.Confirm(id, text, onAccept)
    if not (StaticPopupDialogs and StaticPopup_Show) then return false end
    StaticPopupDialogs[id] = StaticPopupDialogs[id] or {
        button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    }
    StaticPopupDialogs[id].text = "%s"
    StaticPopupDialogs[id].OnAccept = onAccept
    StaticPopup_Show(id, text)
    return true
end
