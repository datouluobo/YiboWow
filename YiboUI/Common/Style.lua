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
        panel = { 12 / 255, 14 / 255, 16 / 255, 0.78 }, -- Docs/03 "待调"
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
        border = "Yibo 细边",
        numberFont = "Yibo 数字",
    },
    fontSize = { title = 12, body = 11, small = 10 },
}
