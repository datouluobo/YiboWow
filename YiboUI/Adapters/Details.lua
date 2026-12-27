-- Details! adapter (method: skin). Verified against #Details.20261015.15339.172
-- (Details_Camelot.toc, Interface 16001) installed on Forever.
--
-- Evidence (Details/...):
--   functions/skins.lua:8      Details:InstallSkin(name, table): official skin registration; a table
--                              without no_cache is cached in Details' own global store
--                              (installed_skins_cache, functions/skins.lua:23-31) once Details.IsLoaded().
--   frames/window_main.lua:6597 Details:WaitForSkin(): at login a window whose skin is not installed yet
--                              re-installs it from that cache, so a Yibo window keeps its look even though
--                              YiboUI loads after Details.
--   frames/window_main.lua:6617 instance:ChangeSkin(name): resets every appearance key to instance_defaults
--                              (classes/include_instance.lua:68, ResetInstanceConfigKeepingValues) and then
--                              applies the skin's instance_cprops (two levels deep).
--   classes/class_instance.lua:2518 instance:ExportSkin() / :2581 instance:ApplySavedSkin(style): Details' own
--                              "saved style" pair; used to back up and restore the window's full look.
--   classes/class_instance.lua:1288 Details:ListInstances(), :1443 instance:IsEnabled().
--   functions/rowtexts.lua:124,539 row_info.texts[i].font.face: per-text font file, falls back to
--                              row_info.font_face_file. Text 1 is the name, 2-4 are the numbers.
--   frames/window_options2.lua:29 Details.preset_version (ApplySavedSkin refuses older styles).
local Addon = _G.YiboUI
local Registry = Addon.Registry

local SKIN = "Yibo"
local Adapter = {
    id = "details", addon = "Details", nameKey = "ADAPTER.DETAILS", method = "skin",
    verified = "#Details.20261015.15339.172",
}

local function D() return _G.Details end

function Adapter:Detect()
    if not Addon.IsAddOnLoaded("Details") then return "absent" end
    local details = D()
    if type(details) ~= "table" then return "outdated" end
    for _, name in ipairs({ "InstallSkin", "ListInstances", "GetInstance", "ChangeSkin", "ExportSkin", "ApplySavedSkin" }) do
        if type(details[name]) ~= "function" then return "outdated" end
    end
    if type(details.skins) ~= "table" or type(details.IsLoaded) ~= "function" or type(details.preset_version) ~= "number" then
        return "outdated"
    end
    return "ok"
end

function Adapter:Touches()
    return { "TOUCH.DETAILS_SKIN", "TOUCH.DETAILS_WINDOW", "TOUCH.DETAILS_BARS", "TOUCH.DETAILS_FONTS" }
end

local function TextEntry(face, size, color)
    return { font = { face = face, size = size, outline = "" }, shadow = { color = { 0, 0, 0, 1 }, offset = { 1, -1 } },
        color = { byClass = false, fixed = color } }
end

-- The skin table, built from Style. Plain data only: Details stores it in its
-- skin cache, which cannot hold functions.
function Adapter:BuildSkin(style)
    local LSM = Addon.Media.LSM
    local c, bars, media = style.colors, style.bars, style.media
    local textFont = Addon.Media:TextFontName()
    local textFile = LSM and LSM:Fetch("font", textFont) or STANDARD_TEXT_FONT
    local numberFile = Addon.Media:Fetch("numberFont")
    -- Barlow has Latin glyphs only. With the East Asian numeral system
    -- (functions/util.lua:1403, numbers end in 万/亿) the numbers keep the text font.
    local system = type(D().GetNumericalSystem) == "function" and D():GetNumericalSystem() or 1
    if system ~= 1 then numberFile = textFile end
    local text = { c.text[1], c.text[2], c.text[3] }
    local size = style.fontSize.body
    return {
        file = [[Interface\AddOns\Details\images\skins\classic_skin_v1]],
        author = "YiboSoft", version = Addon.VERSION, site = "", desc = "Yibo UI",
        micro_frames = { color = { 1, 1, 1, 1 }, font = textFont, size = style.fontSize.small, textymod = 1 },
        can_change_alpha_head = true,
        icon_anchor_main = { -1, -5 }, icon_anchor_plugins = { -7, -13 }, icon_plugins_size = { 19, 18 },
        icon_point_anchor = { -37, 0 }, left_corner_anchor = { -107, 0 }, right_corner_anchor = { 96, 0 },
        icon_point_anchor_bottom = { -37, 12 }, left_corner_anchor_bottom = { -107, 0 }, right_corner_anchor_bottom = { 96, 0 },
        icon_on_top = true, icon_ignore_alpha = true, icon_titletext_position = { 3, 3 },
        instance_cprops = {
            menu_icons_alpha = 0.92, menu_icons_size = 0.82,
            color = { c.panel[1], c.panel[2], c.panel[3], style:GetPanelPreset().header },
            menu_anchor = { 20, 0, side = 2 }, menu_anchor_down = { 16, -3 },
            bg_r = c.panel[1], bg_g = c.panel[2], bg_b = c.panel[3], bg_alpha = c.panel[4],
            backdrop_texture = "Details Ground",
            color_buttons = { 1, 1, 1, 1 },
            toolbar_icon_file = [[Interface\AddOns\Details\images\toolbar_icons_2_shadow]],
            attribute_text = { enabled = true, shadow = false, side = 1, text_size = style.fontSize.title,
                custom_text = "{name}", text_face = textFont, anchor = { 1.4, 2 },
                text_color = { c.text[1], c.text[2], c.text[3], 1 }, enable_custom_text = false, show_timer_always = true },
            show_statusbar = false, show_sidebars = false,
            statusbar_info = { alpha = 0.3, overlay = { 0.33, 0.33, 0.33 } },
            row_info = {
                texture = media.statusbar, texture_file = Addon.Media:Fetch("statusbar"),
                texture_background = media.statusbarFlat, texture_background_file = Addon.Media:Fetch("statusbarFlat"),
                texture_background_class_color = false,
                fixed_texture_background_color = { c.track[1], c.track[2], c.track[3], c.track[4] },
                texture_class_colors = style.barColorMode ~= "accent",
                fixed_texture_color = { c.accent[1], c.accent[2], c.accent[3] },
                alpha = bars.statsAlpha,
                height = bars.statsRowHeight, space = { left = 0, right = 0, between = bars.statsRowGap },
                font_face = textFont, font_face_file = textFile, font_size = size,
                fixed_text_color = text,
                -- Spec icons stay off: on Forever the spec icon id can be a secret value and
                -- DF:GetSpecInfoFromSpecIcon (Libs/DF/fw.lua:6016, called from
                -- class_damage.lua:4155) errors when indexing with it (in-game 2026-12-26).
                use_spec_icons = false, start_after_icon = true,
                texts = {
                    [1] = TextEntry(nil, nil, nil),
                    [2] = TextEntry(numberFile, size, nil),
                    [3] = TextEntry(numberFile, size, nil),
                    [4] = TextEntry(numberFile, size, nil),
                },
            },
        },
    }
end

-- Runtime registration, every login (Docs/04 "时机"). Never switches windows.
-- Before Details.IsLoaded() a skin must carry no_cache (functions/skins.lua:23-31);
-- it is then registered for this session only and cached on the next call.
function Adapter:OnLogin(style)
    if self:Detect() ~= "ok" then return false, "outdated" end
    local skin = self:BuildSkin(style)
    if not D().IsLoaded() then skin.no_cache = true end
    local ok, result = pcall(D().InstallSkin, D(), SKIN, skin)
    if not ok then return false, tostring(result) end
    return result and true or false, result and nil or "InstallSkin returned false"
end

local function OpenInstances()
    local list = {}
    for _, instance in D():ListInstances() do
        if instance.IsEnabled and instance:IsEnabled() and instance.baseframe then list[#list + 1] = instance end
    end
    return list
end

-- Details' setter refreshes the rows itself (window_main.lua:3896-3982).
local function PaintBars(instance, style)
    if type(instance.SetBarSettings) ~= "function" then return false end
    local accent = style.colors.accent
    instance:SetBarSettings(nil, nil, style.barColorMode ~= "accent", { accent[1], accent[2], accent[3] })
    return true
end

-- Update the skin for future windows without changing any current skin,
-- restoring a snapshot, or reapplying unrelated appearance settings.
function Adapter:RefreshBarColor(style)
    if not Addon.db.applied[self.id] or self:Detect() ~= "ok" then return 0 end
    local ok, reason = self:OnLogin(style)
    if not ok then error(reason) end
    local count = 0
    for _, instance in ipairs(OpenInstances()) do
        if instance.skin == SKIN and PaintBars(instance, style) then count = count + 1 end
    end
    return count
end

-- Background alpha of the panel preset on every window that shows the Yibo
-- skin. ChangeSkin on a window already on "Yibo" only refreshes and does not
-- re-read instance_cprops (window_main.lua:6629), so the preset is pushed
-- through Details' own setters (class_instance.lua:2661,2677).
function Adapter:ApplyPanel(style)
    local c, preset = style.colors, style:GetPanelPreset()
    for _, instance in ipairs(OpenInstances()) do
        if instance.skin == SKIN then
            if instance.SetBackgroundColor then instance:SetBackgroundColor(c.panel[1], c.panel[2], c.panel[3]) end
            if instance.SetBackgroundAlpha then instance:SetBackgroundAlpha(preset.alpha) end
            if instance.InstanceColor then instance:InstanceColor(c.panel[1], c.panel[2], c.panel[3], preset.header) end
            PaintBars(instance, style)
        end
    end
end

function Adapter:Apply(style, backup)
    local _, reason = self:OnLogin(style)
    if not D().skins[SKIN] then
        error(("skin not registered (%s, Details loaded: %s)"):format(tostring(reason), tostring(D().IsLoaded())))
    end
    backup.instances = {}
    for _, instance in ipairs(OpenInstances()) do
        if instance.skin ~= SKIN then
            backup.instances[instance:GetId()] = { skin = instance.skin, style = Registry.Copy(instance:ExportSkin()) }
            instance:ChangeSkin(SKIN)
        end
    end
    self:ApplyPanel(style)
    return "done"
end

-- A window the player has moved off the Yibo skin since then keeps the
-- player's choice. The window's current position is kept as well.
function Adapter:Revert(backup)
    local kept = 0
    for id, saved in pairs(backup.instances or {}) do
        local instance = D():GetInstance(id)
        if instance and instance.skin == SKIN and instance.baseframe then
            local style = Registry.Copy(saved.style)
            style.posicao = Registry.Copy(instance.posicao)
            if style.version and style.version >= D().preset_version then
                instance:ApplySavedSkin(style)
            else
                instance:ChangeSkin(saved.skin)
            end
        else
            kept = kept + 1
        end
    end
    return "done", kept
end

Registry:Register(Adapter)
