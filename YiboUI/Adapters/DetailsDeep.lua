-- Details! deep skin (method: overlay). Verified against #Details.20261015.15339.172
-- (Details_Camelot.toc, Interface 16001). Styles only windows whose skin is
-- "Yibo" (the skin adapter "details"); every other window is left alone.
--
-- Evidence (Details/...):
--   boot.lua:868, classes/class_instance.lua:51,2060  windows are tables with Details as metatable
--                            (__index = Details), so a post-hook on a Details method covers every window.
--   frames/window_main.lua:4181  Details:InstanceRefreshRows(): re-applies texture, colour and alpha to every
--                            row (barras); runs from ChangeSkin (:6863), CreateNewLine (:3419) and the bar
--                            option setters. Post-hooked: restyle the window.
--   frames/window_main.lua:6617  Details:ChangeSkin(name): post-hooked so a window switched away from "Yibo"
--                            loses the overlay and one switched to it gains it; :6951 ends with ChangeIcon.
--   classes/class_instance.lua:3540,3616  Details:ChangeIcon(): anchors the attribute icon right before the
--                            title text in group/all modes. Post-hooked. The dot takes the icon's place: the icon
--                            is hidden with vertex alpha 0, which Details never writes (it only sets texture,
--                            coords, size, desaturation and frame alpha of atributo_icon), so it stays hidden
--                            across refreshes and is restored on revert. With no icon in front, the dot goes
--                            right before the title text.
--   frames/window_main.lua:7709,7779-7804  Details:AttributeMenu(): creates the title fontstring
--                            (menu_attribute_string, parent baseframe) and shows/hides it. Post-hooked.
--   frames/window_main.lua:3256-3260  row.textura = the statusbar fill texture (sized to the filled part).
--                            Details owns its colour: SetBarColors (classes/class_damage.lua:4014-4034) and
--                            InstanceRefreshRows (window_main.lua:4345-4350, reads the colour back) write it
--                            on every refresh. The deep skin never writes that colour: the Docs/03 gradient
--                            (alpha 80% -> 53%) is an alpha mask over the fill, so the class colour stays
--                            exactly what Details sets.
--   frames/window_main.lua:3300-3302  row.background = the row track texture (all points of the row).
--   Mask textures with CLAMPTOWHITE work on this client (EllesmereUI/EllesmereUI_RoundedCorners.lua:310,480).
--   window_main.lua:4181 is also called as Details:InstanceRefreshRows(instance) (self = Details), so the
--   hook takes the window from the second argument in that case.
--   window_main.lua:3413-3421 rows are created later (CreateNewLine ends with InstanceRefreshRows), so
--   new rows get the masks in the same hook.
-- Skipped (Docs/05): the dot does not follow Details' auto-hide fade of the title text
-- (window_main.lua:4987-4992 animates the fontstring only).
local Addon = _G.YiboUI
local Registry = Addon.Registry

local SKIN = "Yibo"
local Adapter = {
    id = "details-deep", addon = "Details", nameKey = "ADAPTER.DETAILS_DEEP", method = "overlay",
    verified = "#Details.20261015.15339.172", windows = {}, rows = {},
}

local function D() return _G.Details end

function Adapter:Detect()
    if not Addon.IsAddOnLoaded("Details") then return "absent" end
    local details = D()
    if type(details) ~= "table" or type(details.skins) ~= "table" then return "outdated" end
    for _, name in ipairs({ "InstanceRefreshRows", "ChangeSkin", "ChangeIcon", "AttributeMenu", "GetTitleBarFontString", "ListInstances" }) do
        if type(details[name]) ~= "function" then return "outdated" end
    end
    if type(hooksecurefunc) ~= "function" then return "outdated" end
    return "ok"
end

function Adapter:Touches()
    return { "TOUCH.DETAILS_DEEP_ONLY", "TOUCH.DETAILS_DEEP_TITLE", "TOUCH.DETAILS_DEEP_BARS", "TOUCH.OVERLAY_RUNTIME" }
end

---------------------------------------------------------------------------
-- Rows: masks only (rounded corners on fill and track, alpha gradient on the
-- fill). Masks multiply alpha; nothing Details writes is overridden.
---------------------------------------------------------------------------
-- One 9-slice rounded mask per region (a texture takes at most 3 masks on
-- this client; 4 corner masks + gradient overflowed it - in-game 2026-12-26).
-- Same technique as EllesmereUI/EllesmereUI_RoundedCorners.lua:303-312.
local function Rounded(owner, region, radius)
    local mask = owner:CreateMaskTexture()
    mask:SetTexture(Addon.Media.TEXTURES.rounded, "CLAMPTOWHITE", "CLAMPTOWHITE")
    if mask.SetTextureSliceMargins then
        mask:SetTextureSliceMargins(radius, radius, radius, radius)
        if mask.SetTextureSliceMode then mask:SetTextureSliceMode(Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0) end
    end
    mask:SetAllPoints(region)
    return mask
end

-- Guarded like EllesmereUI: a full texture stays square instead of erroring,
-- and removing a mask the texture no longer carries is harmless.
local function SetMasks(region, masks, on)
    for _, mask in ipairs(masks) do
        if on then pcall(region.AddMaskTexture, region, mask) else pcall(region.RemoveMaskTexture, region, mask) end
    end
end

local function AttachRow(row, style)
    local state = Adapter.rows[row]
    if not state then
        local radius = style.deep.barRadius
        state = { fillMasks = { Rounded(row.statusbar, row.textura, radius) }, trackMasks = { Rounded(row, row.background, radius) } }
        local gradient = row.statusbar:CreateMaskTexture()
        gradient:SetTexture(Addon.Media.TEXTURES.gradient, "CLAMPTOWHITE", "CLAMPTOWHITE")
        gradient:SetAllPoints(row.textura)
        state.fillMasks[#state.fillMasks + 1] = gradient
        Adapter.rows[row] = state
    end
    if not state.on then
        SetMasks(row.textura, state.fillMasks, true)
        SetMasks(row.background, state.trackMasks, true)
        state.on = true
    end
end

local function DetachRow(row)
    local state = Adapter.rows[row]
    if not (state and state.on) then return end
    state.on = false
    SetMasks(row.textura, state.fillMasks, false)
    SetMasks(row.background, state.trackMasks, false)
end

---------------------------------------------------------------------------
-- Title: accent dot in front of the title text. When Details shows the
-- attribute icon right before the title, the dot takes the icon's place.
---------------------------------------------------------------------------
local function RestoreIcon(window)
    if window.icon and window.iconColor then
        local c = window.iconColor
        window.icon:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    end
    window.icon, window.iconColor = nil, nil
end

local function StyleTitle(instance, window, style)
    local title = instance:GetTitleBarFontString()
    local text = title and (title.widget or title)
    -- No visible title text: no dot, and Details' icon stays as Details draws it.
    if not (text and text.IsShown and text:IsShown()) then
        RestoreIcon(window)
        if window.dot then window.dot:Hide() end
        return
    end
    window.dot = window.dot or instance.baseframe:CreateTexture(nil, "OVERLAY")
    local dot, size, accent = window.dot, style.deep.dotSize, style.colors.accent
    dot:SetTexture(Addon.Media.TEXTURES.dot)
    dot:SetSize(size, size)
    dot:SetVertexColor(accent[1], accent[2], accent[3], 1)
    dot:ClearAllPoints()
    local icon = instance.baseframe.cabecalho and instance.baseframe.cabecalho.atributo_icon
    local relative
    if icon then relative = select(2, icon:GetPoint(1)) end
    if icon and not instance.hide_icon and relative == text then
        if window.icon ~= icon then
            RestoreIcon(window)
            window.icon, window.iconColor = icon, { icon:GetVertexColor() }
        end
        local c = window.iconColor
        icon:SetVertexColor(c[1], c[2], c[3], 0)
        dot:SetPoint("CENTER", icon, "CENTER", 0, 0)
    else
        RestoreIcon(window)
        dot:SetPoint("RIGHT", text, "LEFT", -4, 0)
    end
    dot:Show()
end

---------------------------------------------------------------------------
-- Windows
---------------------------------------------------------------------------
function Adapter:StyleWindow(instance)
    if type(instance) ~= "table" or not instance.baseframe then return end
    local window = self.windows[instance]
    if self.active and instance.skin == SKIN then
        window = window or {}
        self.windows[instance] = window
        for _, row in ipairs(instance.barras or {}) do
            if row.textura and row.background and row.statusbar then AttachRow(row, self.style) end
        end
        StyleTitle(instance, window, self.style)
    elseif window then
        for _, row in ipairs(instance.barras or {}) do DetachRow(row) end
        RestoreIcon(window)
        if window.dot then window.dot:Hide() end
    end
end

function Adapter:StyleAll()
    for _, instance in D():ListInstances() do self:StyleWindow(instance) end
end

function Adapter:Apply(style)
    if not self.hooked then
        local restyle = Registry:Guard(self, function(first, second)
            Adapter:StyleWindow(first == D() and second or first)
        end)
        for _, name in ipairs({ "InstanceRefreshRows", "ChangeSkin", "ChangeIcon", "AttributeMenu" }) do
            hooksecurefunc(D(), name, restyle)
        end
        self.hooked = true
    end
    self.style, self.active, self.paused = style, true, nil
    self:StyleAll()
    return "done"
end

function Adapter:Revert()
    self.active = false
    for instance in pairs(self.windows) do self:StyleWindow(instance) end
    return "done"
end

Registry:Register(Adapter)
