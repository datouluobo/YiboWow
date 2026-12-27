-- EllesmereUI adapter (method: config). Verified against EllesmereUI 10.2.3
-- (Interface list includes 16001). Research, key tables and skips: Docs/08.
--
-- EllesmereUI/SKINNING_API.md (EllesmereUI.RegisterSkin) skins a *third-party* addon's own frames in
-- EUI's theme; it cannot restyle EUI itself. EUI's own Appearance looks (EllesmereUIOptions/
-- EUI_Appearance_Looks.lua, EllesmereUI._Looks) and pick functions exist only while the LoadOnDemand
-- options addon is loaded, so this adapter writes the same single keys those look controls write,
-- with the same gates, and calls the refresh functions the resident modules publish.
--
-- Evidence (AddOns/...):
--   EllesmereUI/EllesmereUI_Profiles.lua:683-694  EllesmereUIDB.profiles[name] = { addons = { [folder] = profile } }.
--   EllesmereUI/EllesmereUI_Lite.lua:344-367  module db.profile IS EllesmereUIDB.profiles[active].addons[folder].
--   EllesmereUI/EllesmereUI_UICore.lua:726-751,797  per-profile accent `euiAccent`; RefreshAccent().
--   EllesmereUI/EllesmereUI.lua:3267-3290  "sm:<LSM name>" textures resolve through LSM.
--   EllesmereUI/EllesmereUI_RoundedCorners.lua:148,181  RoundedStyleOK: solid / glow / shadow round.
--   EllesmereUIOptions/EUI_Appearance_Looks.lua:28-30,262-312  Spec / Conditional Override capture
--                                        (a held key is skipped, as the look controls skip it).
--   EllesmereUIOptions/EUI_Appearance_Adapters_Frames.lua:147-196,292-595  unit frames: cornerRadius,
--                                        castbarCornerRadius, healthBarTexture; :597-617 auraBorderCornerRadius.
--   EllesmereUIOptions/EUI_Appearance_Adapters_Frames.lua:876-900,961-1129  raid & party: party_<key> only
--                                        while its section is Custom and a party value is stored.
--   EllesmereUIRaidFrames/EUI_RaidFrames_Party.lua:62-162,204-209  _PARTY_KEY_SECTION, partySyncSections.
--   EllesmereUIOptions/EUI_Appearance_Adapters_ActionCDM.lua:136-182,193-283  action buttons borderCornerRadius;
--                                        :343-438 data bars barTexture; :487-592 cooldown manager bars.
--   EllesmereUIActionBars/EUI_ActionBars_Apply.lua:38  EAB:ApplyBordersForBar; EUI_ActionBars_DataBars.lua:379.
--   EllesmereUICooldownManager/EUI_CDM_Icons.lua:1402  RefreshCDMIconAppearance; EUI_CDM_ForeverSwingSweep.lua:171.
--   EllesmereUIOptions/EUI_Appearance_Adapters_Plates.lua:84-91,119-125,127-333  nameplate radius / textures.
--   EllesmereUINameplates/EUI_Nameplates_PlatePool.lua:692,742,980  RefreshBorder, RefreshCastBorder, RefreshAllSettings.
--   EllesmereUIChat/EllesmereUIChat.lua:69-73,517-523  chat.bgR/bgG/bgB/bgAlpha; ECHAT.ApplyBackground.
--   UnitFrames refresh _G._EUF_ReloadFrames (EUI_UnitFrames_OptionsSetup.lua:152-158); ResourceBars _G._ERB_Apply
--   (EUI_ResourceBars_Events.lua:664-672); RaidFrames ns.ReloadFrames (EUI_RaidFrames_Reload.lua:261).
-- Not changed: fonts, sizes, positions, layout, border styles / sizes (EUI's default already is a black 1px
-- solid edge), icon shapes. Fonts: EllesmereUIDB.fonts.global is account-wide and Barlow has no CJK glyphs.
local Addon = _G.YiboUI
local Registry = Addon.Registry

-- revision: bump when the written key set changes; an applied older revision
-- is re-applied once at login (Registry:UpgradeApplied). 2 = raid/party
-- frames, 3 = corner radius, nameplates, action bars, cooldown manager, chat,
-- 4 = larger radii, 5 = gradient bar texture, power bar seam, chat tab underline,
-- 6 = radii +1 (bars 6, icons 7).
local Adapter = { id = "ellesmere", addon = "EllesmereUI", nameKey = "ADAPTER.ELLESMERE", method = "config", verified = "10.2.3", revision = 6 }

local UF, RB, RF = "EllesmereUIUnitFrames", "EllesmereUIResourceBars", "EllesmereUIRaidFrames"
local AB, CDM, NP, CHAT = "EllesmereUIActionBars", "EllesmereUICooldownManager", "EllesmereUINameplates", "EllesmereUIChat"
local UF_MAIN = { "player", "target", "focus" }
local UF_OWN = { "boss", "targettarget", "focustarget", "pet" }
local UF_FRAMES = { "player", "target", "focus", "boss" }
local UF_CASTS = { "player", "target", "focus", "boss", "pet" }
local FS, PS = "\31", "\30" -- override key separators (EllesmereUI_SpecOverrides.lua)

local function EUI() return _G.EllesmereUI end
local function IsFn(t, name) return type(t) == "table" and type(t[name]) == "function" end

local function ProfileData(name)
    local db = _G.EllesmereUIDB
    if type(db) ~= "table" or type(db.profiles) ~= "table" then return nil end
    return db.profiles[name or db.activeProfile or "Default"]
end

local function ModuleProfile(data, folder)
    return Addon.IsAddOnLoaded(folder) and type(data.addons) == "table" and type(data.addons[folder]) == "table"
        and data.addons[folder] or nil
end

local function NS(folder)
    local modules = EUI()._ModuleNS
    return type(modules) == "table" and modules[folder] or nil
end

local function Rounds(style) return EUI().RoundedStyleOK(style or "solid") == true end
local function CustomShape(shape) return shape ~= nil and shape ~= "none" and shape ~= "cropped" end

-- Structure checks per loaded module; any miss makes the adapter outdated.
local CHECKS = {
    [UF] = function(p) return type(p.player) == "table" end,
    [RB] = function(p) return type(p.general) == "table" end,
    [RF] = function(p)
        local ns = NS(RF)
        return (p.healthBarTexture == nil or type(p.healthBarTexture) == "string")
            and type(ns) == "table" and type(ns._PARTY_KEY_SECTION) == "table"
    end,
    [AB] = function(p)
        local ns = NS(AB)
        return type(p.bars) == "table" and type(ns) == "table" and IsFn(ns.EAB, "ApplyBordersForBar")
            and IsFn(ns, "ResolveBorderThickness") and IsFn(ns, "ApplyDataBarLayout")
            and type(ns.BAR_DROPDOWN_ORDER) == "table" and type(ns.VISIBILITY_ONLY) == "table"
    end,
    [CDM] = function(p)
        return type(p.cdmBars) == "table" and type(p.cdmBars.bars) == "table" and IsFn(NS(CDM), "RefreshCDMIconAppearance")
    end,
    [NP] = function()
        local ns = NS(NP)
        return IsFn(ns, "RefreshBorder") and IsFn(ns, "RefreshCastBorder") and IsFn(ns, "RefreshAllSettings")
            and type(ns.defaults) == "table"
    end,
    [CHAT] = function(p)
        local ns = NS(CHAT)
        return type(p.chat) == "table" and type(ns) == "table" and IsFn(ns.ECHAT, "ApplyBackground")
    end,
}
local CHECK_ORDER = { UF, RB, RF, AB, CDM, NP, CHAT }

function Adapter:Detect()
    if not Addon.IsAddOnLoaded("EllesmereUI") then return "absent" end
    local eui = EUI()
    if type(eui) ~= "table" or _G.EUI_CLIENT_BLOCKED then return "outdated" end
    for _, name in ipairs({ "GetActiveProfileData", "RefreshAccent", "ResolveTexturePath", "RoundedStyleOK" }) do
        if type(eui[name]) ~= "function" then return "outdated" end
    end
    local data = ProfileData()
    if type(data) ~= "table" or type(data.addons) ~= "table" then return "outdated" end
    if data.euiAccent ~= nil and type(data.euiAccent) ~= "table" then return "outdated" end
    for _, folder in ipairs(CHECK_ORDER) do
        local profile = ModuleProfile(data, folder)
        if profile and not CHECKS[folder](profile) then return "outdated" end
    end
    return "ok"
end

function Adapter:Touches()
    return { "TOUCH.ELLESMERE_ACCENT", "TOUCH.ELLESMERE_UNITFRAMES", "TOUCH.ELLESMERE_RESOURCEBARS",
        "TOUCH.ELLESMERE_RAIDFRAMES", "TOUCH.ELLESMERE_CORNERS", "TOUCH.ELLESMERE_ICONS",
        "TOUCH.ELLESMERE_NAMEPLATES", "TOUCH.ELLESMERE_HIGHLIGHT", "TOUCH.ELLESMERE_CHAT" }
end

---------------------------------------------------------------------------
-- Spec / Conditional Override capture: a key an override holds (the key, a
-- table above it or a key below it) is left alone, as EUI's looks do.
---------------------------------------------------------------------------
local function OverrideKeys(data)
    local held = {}
    for _, store in ipairs({ data.specOverrides or {}, data.condOverrides or {} }) do
        for _, entry in ipairs(type(store) == "table" and store or {}) do
            local values = type(entry) == "table" and entry.values
            for _, map in pairs(type(values) == "table" and values or {}) do
                for key in pairs(type(map) == "table" and map or {}) do
                    if type(key) == "string" then held[#held + 1] = key end
                end
            end
        end
    end
    return held
end

local function Held(held, folder, path)
    local parts = {}
    for index = 1, #path do parts[index] = tostring(path[index]) end
    local fkey = folder .. FS .. table.concat(parts, PS)
    for _, key in ipairs(held) do
        if key == fkey or fkey:sub(1, #key + 1) == key .. PS or key:sub(1, #fkey + 1) == fkey .. PS then return true end
    end
    return false
end

-- A party value of its own: its section is Custom and a value is stored
-- (EUI never creates one; the party otherwise reads the raid value).
local function PartyOwn(rf, key)
    local section = NS(RF)._PARTY_KEY_SECTION[key]
    local sync = rf.partySyncSections
    return section ~= nil and type(sync) == "table" and sync[section] == false and rawget(rf, "party_" .. key) ~= nil
end
local function PartyRead(rf, key)
    if PartyOwn(rf, key) then return rf["party_" .. key] end
    return rf[key]
end

---------------------------------------------------------------------------
-- Targets per module. put(folder, value, key path below the module profile).
---------------------------------------------------------------------------
local function UFTargets(uf, put, v)
    local ns = NS(UF)
    local function Live(unit)
        return type(uf[unit]) == "table" and not (IsFn(ns, "GetUnitFrameSource") and ns.GetUnitFrameSource(unit) ~= "eui")
    end
    put(UF, v.texture, "healthBarTexture")
    for _, unit in ipairs(UF_MAIN) do
        if type(uf[unit]) == "table" then put(UF, v.texture, unit, "healthBarTexture") end
    end
    for _, unit in ipairs(UF_OWN) do
        local own = type(uf[unit]) == "table" and uf[unit].healthBarTexture
        if own and own ~= "inherit" then put(UF, v.texture, unit, "healthBarTexture") end
    end
    for _, unit in ipairs(UF_FRAMES) do
        local s = uf[unit]
        if Live(unit) and (unit ~= "boss" or s.borderCustom == true) and Rounds(s.borderTexture) then
            put(UF, v.barRadius, unit, "cornerRadius")
        end
        if Live(unit) and Rounds(s.auraBorderTexture) then put(UF, v.iconRadius, unit, "auraBorderCornerRadius") end
    end
    -- Health and power read as two bars (v2 mock): EUI's "Power Bar Seam"
    -- (EUI_UnitFrames_Power.lua:51-67, attached power bar and a border only).
    for _, unit in ipairs(UF_MAIN) do
        local s = uf[unit]
        if Live(unit) then
            local pos = s.powerPosition or "below"
            if (pos == "below" or pos == "above") and (s.powerHeight or 6) > 0 and (s.borderSize or 1) > 0 then
                put(UF, true, unit, "borderPowerSeam")
            end
        end
    end
    for _, unit in ipairs(UF_CASTS) do
        local s = uf[unit]
        if Live(unit) then
            local off = (unit == "player" and not s.showPlayerCastbar) or (unit == "pet" and s.showCastbar ~= true)
                or (unit ~= "player" and unit ~= "pet" and s.showCastbar == false)
            local castStyle = s.castBorderCustom == true and (s.castBorderStyle or "solid") or "solid"
            if not off and Rounds(castStyle) then put(UF, v.barRadius, unit, "castbarCornerRadius") end
        end
    end
end

local function RBTargets(rb, put, v)
    put(RB, v.texture, "general", "barTexture")
    if rb.splitTex == true then
        for _, bar in ipairs({ "health", "primary" }) do
            if type(rb[bar]) == "table" then put(RB, v.texture, bar, "barTexture") end
        end
    end
end

-- Raid key, then the party's own copy where the Party tab holds one.
-- round: the key is a corner radius (only on a style that rounds).
local function RFTargets(rf, put, v)
    local function Both(key, value, round)
        if not round or Rounds(rf.borderTexture) then put(RF, value, key) end
        if PartyOwn(rf, key) and (not round or Rounds(PartyRead(rf, "borderTexture"))) then
            put(RF, value, "party_" .. key)
        end
    end
    Both("healthBarTexture", v.texture)
    Both("cornerRadius", v.barRadius, true)
    Both("targetBorderColor", v.accentRGB)
    if Rounds(rf.debuffBorderTexture) then put(RF, v.iconRadius, "debuffBorderCornerRadius") end
end

local function ABTargets(ab, put, v)
    local ns = NS(AB)
    for _, key in ipairs(ns.BAR_DROPDOWN_ORDER) do
        local s = ab.bars[key]
        if not ns.VISIBILITY_ONLY[key] and type(s) == "table" and not CustomShape(s.buttonShape)
            and Rounds(s.borderTexture) and (ns.ResolveBorderThickness(s) or 0) > 0 then
            put(AB, v.iconRadius, "bars", key, "borderCornerRadius")
        end
    end
    if ab.useBlizzardDataBars then return end
    local keys = {}
    for key in pairs(type(ns.DATA_BAR) == "table" and ns.DATA_BAR or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        if type(ab.bars[key]) == "table" then put(AB, v.texture, "bars", key, "barTexture") end
    end
end

local function SyncBar(bar) return type(bar) == "table" and not bar.isGhostBar and bar.key ~= "focuskick" end

local function CDMTargets(cdm, put, v)
    for index, bar in ipairs(cdm.cdmBars.bars) do
        if SyncBar(bar) and not CustomShape(bar.iconShape) and Rounds(bar.borderTexture) then
            put(CDM, v.iconRadius, "cdmBars", "bars", index, "borderCornerRadius")
        end
    end
end

local function NPTargets(np, put, v)
    local defaults = NS(NP).defaults
    local function Val(key) if np[key] ~= nil then return np[key] end return defaults[key] end
    if Val("wrapBorderCastbar") ~= true and (not Val("customBorderEnabled") or Rounds(Val("customBorderTexture"))) then
        put(NP, v.barRadius, "cornerRadius")
    end
    put(NP, v.texture, "healthBarTexture")
    put(NP, v.texture, "castBarTexture")
end

-- Chat background follows the panel preset (Style:GetPanelPreset, Docs/03).
local function ChatTargets(_, put, v)
    put(CHAT, v.panel[1], "chat", "bgR")
    put(CHAT, v.panel[2], "chat", "bgG")
    put(CHAT, v.panel[3], "chat", "bgB")
    put(CHAT, v.panel[4], "chat", "bgAlpha")
    -- Active tab underline in the accent (EllesmereUIChat_Tabs.lua:500-511).
    put(CHAT, "accent", "chat", "activeUnderlineColorMode")
end

local MODULES = {
    { UF, UFTargets }, { RB, RBTargets }, { RF, RFTargets }, { AB, ABTargets },
    { CDM, CDMTargets }, { NP, NPTargets }, { CHAT, ChatTargets },
}

-- Paths are relative to EllesmereUIDB.profiles[<active profile>].
function Adapter:Targets(style, data)
    local accent = style.colors.accent
    local values = {
        texture = "sm:" .. style.media.statusbarGradient,
        barRadius = style.ellesmere.barRadius,
        iconRadius = style.ellesmere.iconRadius,
        accentRGB = { r = accent[1], g = accent[2], b = accent[3] },
        panel = style.colors.panel,
    }
    local targets = {
        { path = { "euiAccent" }, value = { useClass = false, custom = { r = accent[1], g = accent[2], b = accent[3] } } },
    }
    local held = OverrideKeys(data)
    local function Put(folder, value, ...)
        local path = { ... }
        if Held(held, folder, path) then return end
        local full = { "addons", folder }
        for _, key in ipairs(path) do full[#full + 1] = key end
        targets[#targets + 1] = { path = full, value = value }
    end
    for _, module in ipairs(MODULES) do
        local profile = ModuleProfile(data, module[1])
        if profile then module[2](profile, Put, values) end
    end
    return targets
end

---------------------------------------------------------------------------
-- Live refresh through the functions EUI's own options call. Returns
-- "reload" when a loaded module has not published its hook or it fails.
---------------------------------------------------------------------------
local function Call(fn, ...)
    return type(fn) == "function" and pcall(fn, ...)
end

local REFRESH = {
    [UF] = function() return Call(_G._EUF_ReloadFrames) end,
    [RB] = function() return Call(_G._ERB_Apply) end,
    -- Same pair EUI's own raid options call (EUI_RaidFrames_Options.lua:668-676):
    -- ReloadFrames repaints the raid cells only; the party frames need their own.
    [RF] = function()
        local ns = NS(RF)
        if not ns then return false end
        local ok = Call(ns.ReloadFrames)
        if type(ns.ReloadPartyFrames) == "function" then ok = Call(ns.ReloadPartyFrames) and ok end
        return ok
    end,
    -- Button bars repaint their borders (the radius row's own apply); data
    -- bars lay out again (their texture row's apply).
    [AB] = function(ab)
        local ns, ok = NS(AB), true
        local data = type(ns.DATA_BAR) == "table" and ns.DATA_BAR or {}
        for _, key in ipairs(ns.BAR_DROPDOWN_ORDER) do
            if type(ab.bars[key]) == "table" then
                if data[key] then ok = Call(ns.ApplyDataBarLayout, key) and ok
                elseif not ns.VISIBILITY_ONLY[key] then ok = Call(ns.EAB.ApplyBordersForBar, ns.EAB, key) and ok end
            end
        end
        return ok
    end,
    [CDM] = function(cdm)
        local ns, ok = NS(CDM), true
        for _, bar in ipairs(cdm.cdmBars.bars) do
            if SyncBar(bar) then ok = Call(ns.RefreshCDMIconAppearance, bar.key) and ok end
        end
        if ns.CDM_SwingSweepSync then ok = Call(ns.CDM_SwingSweepSync) and ok end
        return ok
    end,
    [NP] = function()
        local ns = NS(NP)
        local ok = Call(ns.RefreshBorder)
        ok = Call(ns.RefreshCastBorder) and ok
        ok = Call(ns.RefreshAllSettings) and ok
        for _, plate in pairs(type(ns.friendlyPlates) == "table" and ns.friendlyPlates or {}) do
            if ns.ApplyHealthBarTexture then ok = Call(ns.ApplyHealthBarTexture, plate) and ok end
            if ns.ApplyCastBarTexture then ok = Call(ns.ApplyCastBarTexture, plate) and ok end
        end
        return ok
    end,
    [CHAT] = function()
        local echat = NS(CHAT).ECHAT
        local ok = Call(echat.ApplyBackground)
        if type(echat.ApplyTabAppearance) == "function" then ok = Call(echat.ApplyTabAppearance) and ok end
        return ok
    end,
}

local function Refresh(data)
    local result = Call(EUI().RefreshAccent) and "done" or "reload"
    for _, folder in ipairs(CHECK_ORDER) do
        local profile = ModuleProfile(data, folder)
        if profile and not REFRESH[folder](profile) then result = "reload" end
    end
    return result
end

function Adapter:Apply(style, backup, written)
    local db = _G.EllesmereUIDB
    backup.profile = db.activeProfile or "Default"
    local data = ProfileData(backup.profile)
    backup.keys, written.keys = {}, {}
    Registry.ApplyTargets(data, self:Targets(style, data), backup.keys, written.keys)
    return Refresh(data)
end

-- False when the player switched EUI profile after applying (in-game 2026-12-26:
-- the Yibo look disappears with the switch while the row still said applied).
function Adapter:AppliedHere(backup)
    local db = _G.EllesmereUIDB
    if type(db) ~= "table" or not backup.profile then return true end
    return (db.activeProfile or "Default") == backup.profile
end

-- Writes back into the profile the backup was taken from, even when another
-- profile is active now.
function Adapter:Revert(backup, written)
    local data = ProfileData(backup.profile)
    if type(data) ~= "table" then return "done", #(backup.keys or {}) end
    local kept = Registry.RevertTargets(data, backup.keys or {}, written.keys or {})
    local active = ProfileData()
    return (active == data) and Refresh(data) or "done", kept
end

Registry:Register(Adapter)

-- Independent surfaces (Docs/11). Blizzard Skins+ reads the account root,
-- not its child SV or the active profile. Bags uses the Lite module profile.
local SKIN, BAGS = "EllesmereUIBlizzardSkin", "EllesmereUIBags"
local Surface = { method = "config", verified = "10.2.5", fixedStyle = true, revision = 2 }
Surface.__index = Surface

local function RGB(c, alpha)
    return { r = c[1], g = c[2], b = c[3], a = alpha }
end

local function Border(db, prefix, put, v)
    local thickness = db[prefix .. "BorderThickness"]
    if thickness == "none" or db[prefix .. "BorderOpacity"] == 0 or db[prefix .. "BorderColorMode"] == "quality"
        or (prefix == "tooltip" and not thickness and db.tooltipBorderSize == 0) then return end
    local texture = db[prefix .. "BorderTexture"]
    if texture and texture ~= "default" and not Rounds(texture) then return end
    if prefix == "blizzWin" and (not texture or texture == "default") then
        -- The atlas edge ignores all configured colours. Solid defaults to 1px.
        put("blizzWinBorderTexture", "solid")
    end
    if prefix == "popupMenu" and db.popupMenuBorderGradientEnabled then
        put("popupMenuBorderGradientEnabled", false)
    end
    -- Window shells get their second arc pixel separately. Floating
    -- surfaces have no equivalent shell state; keep their uniform ring.
    local exact = db[prefix .. "BorderThicknessPx"]
    if not (prefix == "blizzWin" and db.blizzWinBorderGradientEnabled)
        and (not texture or texture == "solid" or (prefix == "blizzWin" and texture == "default"))
        and (not thickness or thickness == "thin" or thickness == "normal")
        and not (prefix == "tooltip" and not thickness and (db.tooltipBorderSize or 0) > 2)
        and (not exact or exact == "1|1|solid" or exact == "2|2|solid") then
        put(prefix .. "BorderThickness", prefix == "blizzWin" and "thin" or "normal")
        put(prefix .. "BorderThicknessPx", prefix == "blizzWin" and "1|1|solid" or "2|2|solid")
    end
    put(prefix .. "BorderColorMode", "custom")
    put(prefix .. "BorderColor", RGB(v.edge))
    put(prefix .. "BorderOpacity", v.edge[4])
end

-- EUI_BlizzardSkin_Core.lua: WINDOW_ENABLE_KEYS is private. Ask the live
-- resolver rather than guessing defaults for opt-in or stock-style cards.
local windows = [[charsheet inspect lfg greatvault collections playerspells adventureguide professionsbook guild
    calendar achievements mail catalyst socket itemupgrade loot loottoast bnettoast lootroll loothistory
    groupinvite readycheck micromenu housing professions worldmap dressup transmog merchant auctionhouse macros
    settings gamemenu addonlist craftorders trainer gossip itemtext quest inspectrecipe delves socialui queuestatus
    delvepicker playerchoice trade flagcarrier flightmap bagbar legacysystem stable keyring shardtransfer]]
local function WindowTargets(db, put, v)
    local eui = EUI()
    if eui.BlizzWindowSkinsKilled() then return "disabled" end
    local active, legacyModern = false, false
    for key in windows:gmatch("%S+") do
        if eui.GetBlizzWindowStyle(key) == "eui" then active = true end
        if db.blizzWindowSkinStyles and db.blizzWindowSkinStyles[key] == "modern" then legacyModern = true end
    end
    if not active then return "disabled" end
    -- With no global selector an old mixed account resolves Modern per card.
    -- Never clear the legacy exceptions as the options dropdown does.
    local background = db.blizzWindowModernDefault
    if not background or background.a ~= 0 then
        if db.blizzWindowBackground ~= nil or not legacyModern then put("blizzWindowBackground", "custom") end
        put("blizzWindowModernDefault", RGB(v.surface, v.surface[4]))
    end
    Border(db, "blizzWin", put, v)
    local tex = db.blizzWinBorderTexture
    if not tex or tex == "default" or Rounds(tex) then put("blizzWinCornerRadius", Addon.Style.ellesmere.windowRadius) end
    local bar = db.blizzWinAccentBar
    if not (bar and bar.enabled == false) and not NS(SKIN).WSkin.UsesPixelBorders() then
        local custom = Registry.Copy(bar or {})
        custom.useCustom, custom.color = true, RGB(v.strip)
        put("blizzWinAccentBar", custom)
    end
end

local function PopupTargets(db, put, v)
    if db.reskinPopupsMenus == false then return "disabled" end
    Border(db, "popupMenu", put, v)
    if Rounds(db.popupMenuBorderTexture) then put("popupMenuBorderCornerRadius", Addon.Style.ellesmere.floatingRadius) end
end

local function TooltipTargets(db, put, v)
    if db.customTooltips == false then return "disabled" end
    if db.tooltipBgOpacity ~= 0 then
        put("tooltipBgColor", RGB(v.surface))
        put("tooltipBgOpacity", v.surface[4])
    end
    Border(db, "tooltip", put, v)
    if (db.tooltipBorderTexture or "solid") == "solid" and db.tooltipRoundedCorners ~= false then
        put("tooltipRoundedCorners", Addon.Style.ellesmere.floatingRadius)
    end
end

local function BagConflict(db, owner, profile)
    -- EUI copies the outgoing module into other members on switch/logout.
    local group = db.syncedModules and db.syncedModules[BAGS]
    if group and group[owner] then
        for name, member in pairs(group) do
            if member and name ~= owner then return true end
        end
    end
    local held = OverrideKeys(profile)
    for _, key in ipairs({ "bagBgColor", "bagBgOpacity", "bagBgGradientEnabled" }) do
        if Held(held, BAGS, { key }) then return true end
    end
end

local function BagTargets(db, put, v)
    local profile, ns = ProfileData(), NS(BAGS)
    local p = ModuleProfile(profile, BAGS)
    if not p or EUI()._bagsDB.profile ~= p then return "outdated" end
    if BagConflict(db, db.activeProfile or "Default", profile) then return "shared" end
    if p.enhancedBags == false or ns.PadUIStandDown() or p.bagBgOpacity == 0 then return "disabled" end
    put("bagBgColor", RGB(v.surface, 1)) -- opaque tint over the atlas; opacity applies to both layers
    put("bagBgOpacity", v.surface[4] * 100)
    if p.bagBgGradientEnabled then put("bagBgGradientEnabled", false) end
end

local function RefreshWindows()
    local ws = NS(SKIN).WSkin
    -- Do not call AdoptForeverLootBorder: it permanently migrates a different setting.
    local ok = Call(ws.RefreshStyles)
    ok = Call(ws.RefreshBorders) and ok
    return Call(ws.RefreshLooks) and ok
end

local function RefreshBags()
    local apply, bags, bank = NS(BAGS).ApplyWindowBackground, _G.EUI_Bags, _G.EUI_BankFrame
    local ok = not bags or Call(apply, bags.bg, bags.bgOverlay)
    return (not bank or Call(apply, bank._bg, bank._bgOverlay)) and ok
end

function Surface:Touches() return { self.touch } end

function Surface:Targets()
    local targets = {}
    local function Put(key, value) targets[#targets + 1] = { path = { key }, value = value } end
    local style = Addon.Style
    local status = self.collect(_G.EllesmereUIDB, Put, style.jade[style.jadeLevel])
    return targets, status or (#targets > 0 and "ok" or "disabled")
end

function Surface:Detect()
    if not Addon.IsAddOnLoaded("EllesmereUI") or not Addon.IsAddOnLoaded(self.addon) then
        return Addon.GetAddOnVersion(self.addon) and "unloaded" or "absent"
    end
    if _G.EUI_CLIENT_BLOCKED or type(EUI()) ~= "table" or type(NS(self.addon)) ~= "table"
        or type(ProfileData()) ~= "table" then return "outdated" end
    if self.addon == BAGS then
        local backup = Addon.db and Addon.db.backup[self.id]
        if backup then
            local profile = backup.profile and ProfileData(backup.profile)
            if not profile or not ModuleProfile(profile, BAGS) then return "outdated" end
            if BagConflict(_G.EllesmereUIDB, backup.profile, profile) then return "shared" end
            if not self:AppliedHere(backup) then return "ok" end
        end
    end
    local _, status = self:Targets()
    return status
end

function Surface:AppliedHere(backup)
    return self.addon ~= BAGS or Adapter.AppliedHere(self, backup)
end

local function SurfaceRoot(backup)
    if not backup.profile then return _G.EllesmereUIDB end
    local data = ProfileData(backup.profile)
    return data and ModuleProfile(data, BAGS)
end

function Surface:Apply(_, backup, written)
    local targets, status = self:Targets()
    assert(status == "ok", status)
    if self.addon == BAGS then backup.profile = _G.EllesmereUIDB.activeProfile or "Default" end
    backup.keys, written.keys = {}, {}
    Registry.ApplyTargets(SurfaceRoot(backup), targets, backup.keys, written.keys)
    written.level = Addon.Style.jadeLevel
    return self:RefreshResult()
end

-- Never re-apply a surface to change colour. The first snapshot defines
-- ownership; revision 1 may acquire only the new thin-line width pair.
function Surface:UpdateJade(backup, written, upgrade)
    assert(backup and written and backup.keys and written.keys and self:AppliedHere(backup), "missing surface snapshot")
    local root, owned = SurfaceRoot(backup), {}
    local targets, status = self:Targets()
    assert(root and status == "ok", status)
    for i, entry in ipairs(backup.keys) do
        local key, record = entry.path[1], written.keys[i]
        owned[key] = record and Registry.Same(root[key], record.value) and record or false
    end
    -- A changed step or exact override releases the pair together.
    if self.id == "ellesmere-windows" and not (owned.blizzWinBorderThickness and owned.blizzWinBorderThicknessPx) then
        owned.blizzWinBorderThickness, owned.blizzWinBorderThicknessPx = nil, nil
    end
    local addWidth = {}
    if upgrade and (Addon.db.revision[self.id] or 1) == 1 then
        for _, target in ipairs(targets) do
            local key = target.path[1]
            local prefix = key:match("^(.-)BorderThickness$")
            if prefix and owned[prefix .. "BorderOpacity"] and owned[prefix .. "BorderColor"]
                and root[key] == nil and not root[key .. "Px"] then
                addWidth[key], addWidth[key .. "Px"] = true, true
            end
        end
    end
    for _, target in ipairs(targets) do
        local key, value = target.path[1], target.value
        local record = owned[key]
        if addWidth[key] and record == nil then
            local i = #backup.keys + 1
            backup.keys[i] = { path = target.path, value = root[key] }
            record = {}
            written.keys[i] = record
        end
        if record and not Registry.Same(root[key], value) then
            record.value = Registry.Copy(value)
            root[key] = Registry.Copy(value)
        end
    end
    written.level = Addon.Style.jadeLevel
    return self:RefreshResult()
end

function Surface:RefreshResult()
    if not self.refresh then return "done" end -- popups repaint at next show
    local ok, refreshed = pcall(self.refresh)
    return ok and refreshed and "done" or "reload"
end

function Surface:Revert(backup, written)
    if self.addon == BAGS then assert(backup.profile, "missing bag profile") end
    local root = SurfaceRoot(backup)
    assert(root and backup.keys and written.keys, "missing surface backup or profile")
    local kept = Registry.RevertTargets(root, backup.keys, written.keys)
    return self:AppliedHere(backup) and self:RefreshResult() or "done", kept
end

local function RegisterSurface(id, folder, collect, refresh)
    local suffix = "EUI_" .. id:upper()
    Registry:Register(setmetatable({ id = "ellesmere-" .. id, addon = folder, nameKey = "ADAPTER." .. suffix,
        touch = "TOUCH." .. suffix, collect = collect, refresh = refresh }, Surface))
end
RegisterSurface("windows", SKIN, WindowTargets, RefreshWindows)
local Windows = Registry:Get("ellesmere-windows")
Windows.revision = 3
RegisterSurface("popups", SKIN, PopupTargets)
RegisterSurface("tooltips", SKIN, TooltipTargets, function() return Call(EUI().SyncAuraTooltipSkin) end)
RegisterSurface("bags", BAGS, BagTargets, RefreshBags)

-- WindowEngine.RoundShell exposes the final corner bits in WSkin.FFD.
-- Read only existing entries (GetFFD would allocate). No anchors, hooks,
-- textures or children on Blizzard/EUI objects, even for movable shells.
local shells = { CharacterFrame = "charsheet", FriendsFrame = "socialui",
    SocialUIFrame = "socialui", WorldMapFrame = "worldmap" }
local points = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local layers = {}

-- In physical pixels the existing hole begins one pixel in, with a
-- radius rounded in shell units by RoundedCorners.Fit. Fill only the
-- part of that hole outside the desired inner circle (outer radius - 2).
local function Arc(layer, radius, inner, bits, unit, color, alpha)
    local used = 0
    for y = 1, math.ceil(radius) - 1 do
        for x = 1, math.ceil(radius) - 1 do
            local hits = 0
            for j = 0, 3 do
                for i = 0, 3 do
                    local u, v = x + (i + .5) / 4, y + (j + .5) / 4
                    local dx, dy = math.max(0, inner + 1 - u), math.max(0, inner + 1 - v)
                    if u < radius and v < radius and dx*dx + dy*dy <= inner*inner
                        and (radius-u)^2 + (radius-v)^2 >= (radius-2)^2 then hits = hits + 1 end
                end
            end
            if hits > 0 then
                for k, point in ipairs(points) do
                    if math.floor(bits / 2^(k-1)) % 2 == 1 then
                        used = used + 1
                        local t = layer.cells[used]
                        if not t then
                            t = layer.frame:CreateTexture(nil, "OVERLAY")
                            layer.cells[used] = t
                        end
                        t:ClearAllPoints()
                        t:SetPoint(point, layer.frame, point, (k % 2 == 1 and x or -x)*unit, (k <= 2 and -y or y)*unit)
                        t:SetSize(unit, unit)
                        t:SetColorTexture(color.r, color.g, color.b, alpha * hits / 16)
                        t:Show()
                    end
                end
            end
        end
    end
    for i = used + 1, #layer.cells do layer.cells[i]:Hide() end
end

local function Visible(f)
    return f and not f:IsForbidden() and not f:IsProtected() and f:IsVisible()
end

local function DrawShell(name, key, db, eui, states)
    local f = _G[name]
    if not Visible(f) then return end
    local d = states[f]
    if not d or d.shellKey ~= key or not d.rounded or not d.roundFromWindow then return nil, "ring" end
    if d.roundStyleKey ~= "solid" or d.roundRing ~= d.roundBorder or not Visible(d.roundRing)
        or d.roundKey ~= db.blizzWinCornerRadius or eui.GetBlizzWindowStyle(key) ~= "eui" then return end
    if key == "worldmap" and (not d.roundAvoid or not d.roundCorners or (f.IsMaximized and f:IsMaximized())) then return end
    local bits = d.roundCorners or 15
    local rect, pp = d.shellRect or f, eui.PP
    local c = pp.GetBorders(d.roundRing)
    if bits < 1 or bits > 15 or not Visible(rect) or not Visible(c) or c._borderGradient
        or not c._top:IsShown() or not c._left:IsShown() or not c._right:IsShown() or not c._bottom:IsShown() then return nil, "strips" end
    local scale, pixel = rect:GetEffectiveScale(), pp.perfect
    local unit = pixel / UIParent:GetEffectiveScale()
    local k = scale / pixel
    if k <= 0 or unit <= 0 or math.abs(c._snapEdge * c:GetEffectiveScale() / pixel - 1) > .001 then return nil, "width" end
    local x, y, w, h = rect:GetRect()
    local radius = eui.RoundedRadiusCap(math.min(16, math.floor(d.roundKey)), w, h)
    local r = radius * k
    if r <= 2 or r > 32 or math.min(w, h)*k < 2*r + 4 then return nil, "radius" end
    local inner = math.max(1, math.floor(radius - 1/k + .5)) * k
    local color, alpha = db.blizzWinBorderColor, db.blizzWinBorderOpacity
    local red, green, blue, a = c._top:GetVertexColor()
    if math.abs(red-color.r) + math.abs(green-color.g) + math.abs(blue-color.b) + math.abs(a-alpha) > .02 then
        -- CharacterSheetForever requests an opaque border even at 90% in DB.
        if math.abs(a-alpha) > .02 then return nil, string.format("alpha:%.2f/%.2f", a, alpha) end
        return nil, "tint"
    end
    local layer = layers[name]
    if not layer then
        layer = { frame = CreateFrame("Frame", nil, UIParent), cells = {} }
        layers[name] = layer
        layer.frame:EnableMouse(false)
    end
    local frame = layer.frame
    local strata, level = c:GetFrameStrata(), c:GetFrameLevel()
    if layer.strata ~= strata or layer.level ~= level then
        frame:SetFrameStrata(strata)
        frame:SetFrameLevel(level)
        layer.strata, layer.level = strata, level
    end
    if layer.x ~= x or layer.y ~= y or layer.w ~= w or layer.h ~= h or layer.scale ~= scale or layer.unit ~= unit then
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x*k*unit, y*k*unit)
        frame:SetSize(w*k*unit, h*k*unit)
        layer.x, layer.y, layer.w, layer.h, layer.scale = x, y, w, h, scale
    end
    if layer.r ~= r or layer.inner ~= inner or layer.bits ~= bits or layer.unit ~= unit or layer.alpha ~= alpha then
        Arc(layer, r, inner, bits, unit, color, alpha)
        layer.r, layer.inner, layer.bits, layer.unit, layer.alpha = r, inner, bits, unit, alpha
    end
    frame:SetAlpha(c:GetEffectiveAlpha() / UIParent:GetEffectiveAlpha())
    frame:Show()
    return true
end

local offsets = { "blizzWinBorderOffsetX", "blizzWinBorderOffsetY", "blizzWinBorderShiftX", "blizzWinBorderShiftY" }
local function WindowState()
    local store, id, db = Addon.db, Windows.id, _G.EllesmereUIDB
    if InCombatLockdown() or not store.applied[id] or Registry.reload[id] or Registry.queue[id]
        or store.revision[id] ~= Windows.revision or store.hostVersion[id] ~= Windows.verified
        or not db or db.blizzWinBorderTexture ~= "solid" or db.blizzWinBorderThickness ~= "thin"
        or db.blizzWinBorderThicknessPx ~= "1|1|solid" or db.blizzWinBorderColorMode ~= "custom"
        or db.blizzWinBorderGradientEnabled or db.blizzWinBorderBehind then return nil, "config" end
    for _, key in ipairs(offsets) do if (db[key] or 0) ~= 0 then return nil, "offset" end end
    local owned = 0
    for i, entry in ipairs(store.backup[id].keys) do
        local key = entry.path[1]
        if key:match("^blizzWinBorder") or key == "blizzWinCornerRadius" then
            if not Registry.Same(db[key], store.written[id].keys[i].value) then return nil, "edited:" .. key end
            if key:match("^blizzWinBorderThickness") then owned = owned + 1 end
        end
    end
    local eui = EUI()
    if owned == 2 and not eui.BlizzWindowSkinsKilled() then return db, eui, NS(SKIN).WSkin.FFD end
end

-- Borrow the exact body mask, including its inner inset and nine-slice.
-- Each link is ours only until the host enrolls that texture itself.
local modelClip, sideClip = { status = "idle" }, { status = "idle", right = true }
local arcStatus = "idle"
local function Safe(obj)
    return obj and not (obj.IsForbidden and obj:IsForbidden()) and not (obj.IsProtected and obj:IsProtected())
end

local function Listed(d, t)
    for _, tex in pairs(d.roundTex or {}) do if tex == t then return true end end
    return false
end

local function Attached(t, mask)
    for i = 1, t:GetNumMaskTextures() do if t:GetMaskTexture(i) == mask then return true end end
    return false
end

local function ReleaseClip(link)
    local t, mask, d = link.texture, link.mask, link.state
    if not t then return true end
    if InCombatLockdown() or not Safe(link.shell) or not Safe(link.host) or not Safe(t)
        or not Safe(t:GetParent()) or not Safe(mask) or (link.pane and not Safe(link.pane)) then return false end
    if not (Listed(d, t) and Safe(d.bg) and Attached(d.bg, mask)) and Attached(t, mask) then
        t:RemoveMaskTexture(mask)
        if Attached(t, mask) then return false end
    end
    link.texture, link.mask, link.shell, link.host, link.state, link.pane = nil, nil, nil, nil, nil, nil
    return true
end

local function Sidebar(f)
    local tabs = _G.PaperDollSidebarTabs
    if not Visible(tabs) or not Visible(f.RightPaneHost) then return end
    local point, t, relative, x, y = tabs:GetPoint(1)
    if point == "TOP" and relative == "TOP" and x == 0 and y == 4 then return t end
end

-- Both Forever backdrops fill their dedicated child and meet the shell bottom.
-- File paths are not identities: GetTexture may return a numeric file ID.
local function Fits(t, owner, rect, right)
    if not Visible(rect) or owner:GetEffectiveScale() ~= rect:GetEffectiveScale() then return false end
    local x, y, w, h = t:GetRect()
    local ox, oy, ow, oh = owner:GetRect()
    local rx, ry, rw, rh = rect:GetRect()
    local function near(a, b) return math.abs(a-b) < .01 end
    return x and ox and rx and w > 0 and h > 0 and w <= rw and h <= rh
        and near(x, ox) and near(y, oy) and near(w, ow) and near(h, oh) and near(y, ry)
        and (right and near(x+w, rx+rw) or not right and near(x, rx))
end

local function ClipTarget(link, states, eui)
    local f = _G.CharacterFrame
    if not states or not Visible(f) then return nil, "inactive" end
    local d = states[f]
    if not d or d.shellKey ~= "charsheet" or not d.rounded or d.roundStyleKey ~= "solid"
        or (d.roundCorners or 15) ~= 15 or d.roundKey ~= Addon.Style.ellesmere.windowRadius
        or eui.GetBlizzWindowStyle("charsheet") ~= "eui" then return nil, "shell" end
    local host, bg, overlay = d.atlasBorderFrame, d.bg, d.bgOverlay
    if not Safe(host) or not Safe(bg) or not Safe(overlay) or not Listed(d, bg) or not Listed(d, overlay)
        or bg:GetNumMaskTextures() ~= 1 or overlay:GetNumMaskTextures() ~= 1 then return nil, "body" end
    local mask = bg:GetMaskTexture(1)
    if not Safe(mask) or mask ~= overlay:GetMaskTexture(1) or mask:GetParent() ~= f then return nil, "mask" end
    local t, pane
    if link.right then
        t, pane = Sidebar(f), f.RightPaneHost
    else
        t = states[host] and states[host].windowLeftPaneBg
    end
    if not Safe(t) or Listed(d, t) or not t:IsShown() then return nil, "inactive" end
    if not t:IsObjectType("Texture") or t:GetDrawLayer() ~= "BACKGROUND" then return nil, "type" end
    local owner = t:GetParent()
    if not Visible(owner) or owner:GetParent() ~= (pane or f) then return nil, "page" end
    if not Fits(t, owner, d.shellRect or f, link.right) then return nil, "geometry" end
    local n = t:GetNumMaskTextures()
    if n ~= 0 and not (n == 1 and t == link.texture and t:GetMaskTexture(1) == link.mask) then return nil, "existing" end
    return t, mask, f, host, d, pane
end

local function SyncClip(link, states, eui)
    if InCombatLockdown() then return "combat" end
    local t, mask, f, host, d, pane = ClipTarget(link, states, eui)
    if t and t == link.texture and mask == link.mask and d == link.state and Attached(t, mask) then return "on" end
    if not ReleaseClip(link) then return "deferred" end
    if not t then return mask end
    if t:GetNumMaskTextures() ~= 0 then return "existing" end
    link.texture, link.mask, link.shell, link.host, link.state, link.pane = t, mask, f, host, d, pane
    t:AddMaskTexture(mask)
    return Attached(t, mask) and "on" or "rejected"
end

local function UpdateClip(link, states, eui)
    local ok, status = pcall(SyncClip, link, states, eui)
    link.status = ok and status or "error"
    if not ok then pcall(ReleaseClip, link) end
end

-- Manual /run snapshot only. SetWindowBorderDetails records the paper-doll
-- texture on the atlas host, not in the shell's (sparse) roundTex list.
local function ProbeBottomLeft(name, states, pixel)
    local f = _G[name]
    if not f then return "absent" end
    if f:IsForbidden() or f:IsProtected() then return "restricted" end
    if not f:IsVisible() then return "hidden" end
    local d = states[f]
    if not d then return "no-FFD" end
    local rect = d.shellRect or f
    if not Visible(rect) then return "rect-unavailable" end
    local k = rect:GetEffectiveScale() / pixel
    local x, y = rect:GetLeft()*k, rect:GetBottom()*k
    local rows = { string.format("BL=%.2f,%.2f k=%.3f rUI=%s bits=%d", x, y, k,
        tostring(d.roundKey), d.rounded and (d.roundCorners or 15) or 0) }
    local function Inspect(key, t)
        if not t then return end
        if (t.IsForbidden and t:IsForbidden()) or (t.IsProtected and t:IsProtected()) then return key .. "=restricted" end
        local owner = t:GetParent()
        if not Visible(owner) then return key .. "=unavailable" end
        if not t:IsShown() then return key .. "=hidden" end
        local listed = Listed(d, t)
        local s = owner:GetEffectiveScale() / pixel
        local _, _, u, v = t:GetTexCoord()
        local right = key == "sidebar"
        local dx = right and (t:GetRight()*s-rect:GetRight()*k) or (t:GetLeft()*s-x)
        if key == "model" then
            local function Art(method)
                if not method then return "-" end
                local ok, value = pcall(method, t)
                if not ok or (issecretvalue and issecretvalue(value)) then return "?" end
                return type(value) .. ":" .. tostring(value):match("[^/\\]*$")
            end
            rows[#rows+1] = "texture=" .. Art(t.GetTexture) .. " path=" .. Art(t.GetTextureFilePath)
        end
        return string.format("%s %s=%.2f,%.2f uv=%.3f,%.3f a=%.2f masks=%s list=%d", key,
            right and "dBR" or "dBL", dx, t:GetBottom()*s-y, u, v, owner:GetEffectiveAlpha()*t:GetAlpha(),
            tostring(t.GetNumMaskTextures and t:GetNumMaskTextures() or "?"), listed and 1 or 0)
    end
    local function Record(key, t)
        local ok, line = pcall(Inspect, key, t)
        rows[#rows+1] = ok and (line or key .. "=absent") or key .. "=unreadable"
    end
    local host = d.atlasBorderFrame
    if host and not host:IsForbidden() and not host:IsProtected() then
        local border = states[host]
        Record("model", border and border.windowLeftPaneBg)
    else rows[#rows+1] = "host=unavailable" end
    Record("bg", d.bg)
    if d.bgOverlay then Record("overlay", d.bgOverlay) end
    if d.modernBg then Record("modern", d.modernBg) end
    local layer = layers[name]
    if layer and Visible(layer.frame) then
        local s = layer.frame:GetEffectiveScale() / pixel
        rows[#rows+1] = string.format("arc dBL=%.2f,%.2f R=%.2f bits=%d",
            layer.frame:GetLeft()*s-x, layer.frame:GetBottom()*s-y, layer.r, layer.bits)
    else rows[#rows+1] = "arc=off:" .. (shells[name] and arcStatus or "scope") end
    if name == "CharacterFrame" then
        rows[#rows+1] = "clip=" .. modelClip.status .. " sidebarClip=" .. sideClip.status
        local tabs = _G.PaperDollSidebarTabs
        if Visible(tabs) then
            local anchor, side = tabs:GetPoint(1)
            if anchor == "TOP" and Safe(side) and side:IsObjectType("Texture") then Record("sidebar", side) end
        end
    end
    return rows
end

function Addon:ProbeCorners()
    if not self.initialized then return end
    if InCombatLockdown() then self:Print("BL=combat"); return end
    local eui = EUI()
    local ns = eui and NS(SKIN)
    local states = ns and ns.WSkin and ns.WSkin.FFD
    if not states or not eui.PP or not eui.PP.perfect or Addon.GetAddOnVersion(SKIN) ~= Windows.verified
        or Addon.GetAddOnVersion("EllesmereUI") ~= Windows.verified then self:Print("BL=unsupported"); return end
    for _, name in ipairs({ "CharacterFrame", "ProfessionsBookFrame" }) do
        local ok, result = pcall(ProbeBottomLeft, name, states, eui.PP.perfect)
        if ok and type(result) == "table" then
            for _, line in ipairs(result) do self:Print(name .. " " .. line) end
        else self:Print(name .. " " .. (ok and result or "unreadable")) end
    end
end

local function UpdateArcs()
    local ok, db, eui, states = pcall(WindowState)
    UpdateClip(modelClip, states, eui)
    UpdateClip(sideClip, states, eui)
    if not Addon.db.applied[Windows.id] and not modelClip.texture and not sideClip.texture then Windows.watcher:Hide() end
    for name, key in pairs(shells) do
        local success, shown, reason
        if ok and states then success, shown, reason = pcall(DrawShell, name, key, db, eui, states) end
        if name == "CharacterFrame" then
            arcStatus = not ok and "state-error" or not states and (eui or "ownership")
                or not success and "draw-error" or reason or "shell"
        end
        if not (success and shown) and layers[name] then layers[name].frame:Hide() end
    end
end

function Windows:OnLogin()
    if not Addon.db.applied[self.id] or Addon.GetAddOnVersion(SKIN) ~= self.verified
        or Addon.GetAddOnVersion("EllesmereUI") ~= self.verified then return end
    if self.watcher then self.watcher:Show(); return end
    self.watcher = CreateFrame("Frame")
    local elapsed = 0
    self.watcher:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= .05 then elapsed = 0; UpdateArcs() end
    end)
end

function Windows:Apply(style, backup, written)
    local result = Surface.Apply(self, style, backup, written)
    if result == "done" then self:OnLogin() end
    return result
end

function Windows:Revert(backup, written)
    UpdateClip(modelClip)
    UpdateClip(sideClip)
    if self.watcher and not modelClip.texture and not sideClip.texture then self.watcher:Hide() end
    arcStatus = "off"
    for _, layer in pairs(layers) do layer.frame:Hide() end
    return Surface.Revert(self, backup, written)
end
