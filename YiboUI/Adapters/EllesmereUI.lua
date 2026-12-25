-- EllesmereUI adapter (method: config). Verified against EllesmereUI 10.2.3
-- (Interface list includes 16001) with its UnitFrames and ResourceBars modules.
--
-- EllesmereUI/SKINNING_API.md (EllesmereUI.RegisterSkin) skins a *third-party* addon's own frames in
-- EUI's theme; it cannot restyle EUI itself, so this adapter uses EUI's documented saved settings.
--
-- Evidence (AddOns/...):
--   EllesmereUI/EllesmereUI_Profiles.lua:683-694  EllesmereUIDB.profiles[name] = { addons = { [folder] = profile }, ... },
--                                        EllesmereUIDB.activeProfile.
--   EllesmereUI/EllesmereUI_Lite.lua:344-367  module db.profile IS EllesmereUIDB.profiles[active].addons[folder].
--   EllesmereUI/EllesmereUI_UICore.lua:726-751  per-profile accent `euiAccent = { custom = {r,g,b}, useClass }`
--                                        (SetActiveProfileAccent); the global EllesmereUIDB.accentColor is only the
--                                        options-theme colour (EllesmereUI.lua:256, :3205), not the UI accent.
--   EllesmereUI/EllesmereUI_UICore.lua:733,797  GetActiveProfileData(), RefreshAccent() (live re-apply).
--   EllesmereUI/EllesmereUI.lua:3267-3290  ResolveTexturePath: keys "sm:<LSM name>" resolve via LSM:Fetch("statusbar").
--   EllesmereUIUnitFrames/EllesmereUIUnitFrames.lua:249,1689-1696,1736-1743  profile.healthBarTexture (global) and
--                                        profile[unit].healthBarTexture (own key wins; "inherit" follows the donor).
--   EllesmereUIOptions/EUI_Appearance_Adapters_Frames.lua:138-140,551-581  EUI's own appearance page writes exactly
--                                        player/target/focus.healthBarTexture and a boss/mini frame's own key.
--   EllesmereUIUnitFrames/EUI_UnitFrames_OptionsSetup.lua:152-158  _G._EUF_ReloadFrames (frame refresh hook).
--   EllesmereUIResourceBars/EUI_ResourceBars_Defaults.lua:566-571  profile.general.barTexture.
--   EllesmereUIResourceBars/EUI_ResourceBars_Build.lua:466,672  health/primary use their own barTexture only
--                                        while profile.splitTex == true.
--   EllesmereUIResourceBars/EUI_ResourceBars_Events.lua:664-672  _G._ERB_Apply (resource bar refresh hook).
--   EllesmereUIRaidFrames/EllesmereUIRaidFrames.lua:449,1173-1176  profile.healthBarTexture (raid & party cells);
--                                        a party with its own Health Bar section stores party_healthBarTexture
--                                        (EUI_RaidFrames_Party.lua:82; written only when already stored, as
--                                        EUI_Appearance_Adapters_Frames.lua:881-901,1066-1074 does).
--   EllesmereUIRaidFrames/EUI_RaidFrames_Reload.lua:261  ns.ReloadFrames (EllesmereUI._ModuleNS[folder]).
-- Not changed: fonts. EllesmereUIDB.fonts.global is account-wide text font; Barlow has no CJK glyphs and
-- EllesmereUI_Fonts.lua:268-310 lets an LSM font override the CJK fallback, so Chinese text would break.
local Addon = _G.YiboUI
local Registry = Addon.Registry

-- revision: bump when the written key set changes; an applied older revision
-- is re-applied once at login (Registry:UpgradeApplied). 2 = raid/party frames.
local Adapter = { id = "ellesmere", addon = "EllesmereUI", nameKey = "ADAPTER.ELLESMERE", method = "config", verified = "10.2.3", revision = 2 }

local UF, RB, RF = "EllesmereUIUnitFrames", "EllesmereUIResourceBars", "EllesmereUIRaidFrames"
local UF_MAIN = { "player", "target", "focus" }
local UF_OWN = { "boss", "targettarget", "focustarget", "pet" }

local function EUI() return _G.EllesmereUI end

local function ProfileData(name)
    local db = _G.EllesmereUIDB
    if type(db) ~= "table" or type(db.profiles) ~= "table" then return nil end
    return db.profiles[name or db.activeProfile or "Default"]
end

local function ModuleProfile(data, folder)
    return Addon.IsAddOnLoaded(folder) and type(data.addons) == "table" and type(data.addons[folder]) == "table"
        and data.addons[folder] or nil
end

function Adapter:Detect()
    if not Addon.IsAddOnLoaded("EllesmereUI") then return "absent" end
    local eui = EUI()
    if type(eui) ~= "table" or _G.EUI_CLIENT_BLOCKED then return "outdated" end
    for _, name in ipairs({ "GetActiveProfileData", "RefreshAccent", "ResolveTexturePath" }) do
        if type(eui[name]) ~= "function" then return "outdated" end
    end
    local data = ProfileData()
    if type(data) ~= "table" or type(data.addons) ~= "table" then return "outdated" end
    if data.euiAccent ~= nil and type(data.euiAccent) ~= "table" then return "outdated" end
    local uf = ModuleProfile(data, UF)
    if uf and type(uf.player) ~= "table" then return "outdated" end
    local rb = ModuleProfile(data, RB)
    if rb and type(rb.general) ~= "table" then return "outdated" end
    local rf = ModuleProfile(data, RF)
    if rf and rf.healthBarTexture ~= nil and type(rf.healthBarTexture) ~= "string" then return "outdated" end
    return "ok"
end

function Adapter:Touches()
    return { "TOUCH.ELLESMERE_ACCENT", "TOUCH.ELLESMERE_UNITFRAMES", "TOUCH.ELLESMERE_RESOURCEBARS", "TOUCH.ELLESMERE_RAIDFRAMES" }
end

-- Paths are relative to EllesmereUIDB.profiles[<active profile>].
function Adapter:Targets(style, data)
    local accent, texture = style.colors.accent, "sm:" .. style.media.statusbar
    local targets = {
        { path = { "euiAccent" }, value = { useClass = false, custom = { r = accent[1], g = accent[2], b = accent[3] } } },
    }
    local function Add(...) targets[#targets + 1] = { path = { ... }, value = texture } end
    local uf = ModuleProfile(data, UF)
    if uf then
        Add("addons", UF, "healthBarTexture")
        for _, unit in ipairs(UF_MAIN) do
            if type(uf[unit]) == "table" then Add("addons", UF, unit, "healthBarTexture") end
        end
        for _, unit in ipairs(UF_OWN) do
            local own = type(uf[unit]) == "table" and uf[unit].healthBarTexture
            if own and own ~= "inherit" then Add("addons", UF, unit, "healthBarTexture") end
        end
    end
    local rb = ModuleProfile(data, RB)
    if rb then
        Add("addons", RB, "general", "barTexture")
        if rb.splitTex == true then
            for _, bar in ipairs({ "health", "primary" }) do
                if type(rb[bar]) == "table" then Add("addons", RB, bar, "barTexture") end
            end
        end
    end
    local rf = ModuleProfile(data, RF)
    if rf then
        Add("addons", RF, "healthBarTexture")
        if rawget(rf, "party_healthBarTexture") ~= nil then Add("addons", RF, "party_healthBarTexture") end
    end
    return targets
end

local function RaidNS()
    local modules = EUI()._ModuleNS
    return type(modules) == "table" and modules[RF] or nil
end

-- Live refresh through the hooks EllesmereUI's own options use. Returns
-- "reload" when a loaded module has not published its hook.
local function Refresh(data)
    EUI().RefreshAccent()
    local result = "done"
    if ModuleProfile(data, UF) then
        if type(_G._EUF_ReloadFrames) == "function" then _G._EUF_ReloadFrames() else result = "reload" end
    end
    if ModuleProfile(data, RB) then
        if type(_G._ERB_Apply) == "function" then _G._ERB_Apply() else result = "reload" end
    end
    if ModuleProfile(data, RF) then
        local ns = RaidNS()
        if ns and type(ns.ReloadFrames) == "function" then ns.ReloadFrames() else result = "reload" end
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
