-- Yibo style tokens (Docs/03-风格规范.md). Adapters read only this table and
-- never hard-code colours, media names or sizes of their own.
local Addon = _G.YiboUI

local function Hex(hex, alpha)
    local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
    return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, alpha or 1 }
end

Addon.Style = {
    colors = {
        accent = Hex("#3DD6A3"),
        panel = { 12 / 255, 14 / 255, 16 / 255, 0.78 }, -- set from the panel preset below
        track = { 1, 1, 1, 0.06 },
        text = Hex("#ECEFF1"),
        textDim = Hex("#A7B0B6"),
        textMute = Hex("#6C767C"),
        danger = Hex("#E5484D"),
        good = Hex("#4FBF73"),
    },
    bars = {
        health = Hex("#4FBF73"),
        mana = Hex("#3B82E0"),
        energy = Hex("#F2C94C"),
        experience = { Hex("#7B5CF0"), Hex("#A78BFA") },
        segmentOff = { 1, 1, 1, 0.08 },
        -- Statistic bars (Details): class colour at 80% alpha, rows 26px with a 4px gap
        -- at the 2560-wide reference; scaled down for a 1080p UI.
        statsAlpha = 0.8,
        statsRowHeight = 20,
        statsRowGap = 2,
    },
    -- LibSharedMedia names registered by Common/Media.lua.
    media = {
        statusbar = "Yibo 光面",
        statusbarFlat = "Yibo 纯色",
        statusbarGradient = "Yibo 渐变",  -- gloss + same-hue left->right gradient (v2 mock bars)
        border = "Yibo 细边",
        numberFont = "Yibo 数字",
    },
    fontSize = { title = 12, body = 11, small = 10 },
    -- Deep skins (overlay adapters). Docs/03 sizes are at the 2560-wide
    -- reference and scaled to UI units like statsRowHeight above.
    deep = {
        dotSize = 8,            -- accent dot texture incl. its soft glow (core ~ 6px @2560)
        zoneAlpha = 0.8,        -- zone headers: Questie's grey C0C0C0 dimmed towards textDim
        progressHeight = 2,     -- objective progress bar (3px @2560)
        barRadius = 2,          -- rounded bar corners (3px @2560)
        iconRadius = 3,         -- rounded icon corners (4px @2560)
        -- Statistic bars: class colour alpha 80% -> 53%, baked into
        -- Media/YiboMaskGradient.tga (GenerateMedia.py STATS_GRADIENT).
    },
    -- EllesmereUI corner radii (EUI rounded styles allow 1-16). The Docs/03
    -- values (2/3) were invisible at 1080p in-game (2026-12-26), so EUI uses
    -- larger ones; Details/Questie overlays keep style.deep.
    ellesmere = {
        barRadius = 6, iconRadius = 7,
        -- Ink jade surfaces are independent of the tracker/chat backdrop preset.
        windowRadius = 8, floatingRadius = 6,
    },
    jadeLevels = { "light", "standard", "rich" },
    jadeLevel = "rich",
    jade = {
        light = { surface = Hex("#111416", .88), edge = Hex("#77958F", .74), strip = Hex("#879493") },
        standard = { surface = Hex("#0D1919", .92), edge = Hex("#56AC95", .82), strip = Hex("#719E94") },
        rich = { surface = Hex("#091615", .95), edge = Hex("#3DD6A3", .90), strip = Hex("#3DD6A3") },
    },
    -- Panel background presets (Docs/03 "待调", in-game comparison 2026-12-25).
    -- alpha = content background, header = title bar alpha, backdrop = whether
    -- a background is drawn at all (Questie tracker).
    panelPresets = {
        { id = "solid", alpha = 0.78, header = 0.95, backdrop = true },
        { id = "light", alpha = 0.40, header = 0.70, backdrop = true },
        { id = "clear", alpha = 0, header = 0.85, backdrop = false },
    },
    panelPreset = "clear",  -- default "无底" (user 2026-12-27); a saved choice still wins
    -- Statistic bar colour (user 2026-12-26): class colours, or one fixed theme
    -- colour (the accent). Details only for now (Docs/07 "后续" 3).
    barColorModes = { "class", "accent" },
    barColorMode = "class",
}

local Style = Addon.Style

function Style:GetPanelPreset(id)
    for _, preset in ipairs(self.panelPresets) do
        if preset.id == (id or self.panelPreset) then return preset end
    end
    return self.panelPresets[1]
end

function Style:SetJadeLevel(level)
    self.jadeLevel = self.jade[level] and level or "rich"
    return self.jadeLevel
end

function Style:SetBarColorMode(mode)
    for _, known in ipairs(self.barColorModes) do
        if known == mode then self.barColorMode = mode; return mode end
    end
    self.barColorMode = self.barColorModes[1]
    return self.barColorMode
end

-- Selects a preset and updates colors.panel in place.
function Style:SetPanelPreset(id)
    local preset = self:GetPanelPreset(id)
    self.panelPreset = preset.id
    self.colors.panel[4] = preset.alpha
    return preset
end
