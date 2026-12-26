local Addon = _G.YiboAutoOpen
local Integration = {}; Addon.CoreIntegration = Integration

function Integration:ToggleEnabled()
    Addon:ToggleEnabled()
    if self.entry then Addon.Core.Entry:RefreshSettingsEntryIcon(Addon.NAME) end
    local panel = Addon.Settings.panel
    if panel then
        local refresh = panel.host.refreshPanel or panel.host.refreshPage
        refresh()
    end
end

-- Sets the enabled state and keeps the entry icon and settings page in sync.
-- Returns false when the state was already the requested one.
function Integration:SetEnabled(enabled)
    if (Addon.db.enabled == true) == (enabled == true) then return false end
    self:ToggleEnabled()
    return true
end

function Integration:RegisterEntry()
    if self.entry or not Addon.runtime.initialized then return end
    local Core = Addon.Core
    if not (Core:CheckAPIVersion(15) and Core:HasCapability("settings-entry", 4)
        and Core:HasCapability("builtin-entry-bar", 1) and Core.Entry and Core.Entry.RegisterSettingsEntry
        and Core.Entry.RefreshSettingsEntryIcon) then
        Addon:NotifyIssue("core-entry-upgrade", Addon:T("CORE.ENTRY_UPGRADE_REQUIRED"))
        return
    end
    local entry, err = Core.Entry:RegisterSettingsEntry(Addon.NAME, {
        id = Addon.NAME,
        settingsPanelID = Addon.NAME,
        defaultBuiltinBar = false,
        supportsBroker = true,
        -- settings-entry:5 lets the player also put the entry on the minimap.
        supportsMinimap = Core:HasCapability("settings-entry", 5) or nil,
        pausedBrokerIcon = "Interface\\AddOns\\YiboAutoOpen\\Media\\YiboAutoOpenBrokerPaused",
        OnActivate = function() self:ToggleEnabled() end,
        IsPaused = function() return not Addon.db.enabled end,
        GetTooltip = function()
            local summary = Addon.Settings:GetStatusSummary()
            return {
                summary,
                Addon:T("ENTRY.LEFT_CLICK", Addon:T(Addon.db.enabled and "ACTION.PAUSE" or "ACTION.RESUME")),
                Addon:T("ENTRY.RIGHT_CLICK"),
            }
        end,
    })
    if not entry then Addon:NotifyIssue("core-entry-register", Addon:T("CORE.ENTRY_FAILED", tostring(err))) end
    self.entry = entry
end

function Integration:Initialize()
    if self.initialized then self:RegisterEntry(); return true end
    if Addon.Target and not Addon.Target.supported then return false end
    if Addon.Target and Addon.Target.requireCore and not Addon.runtime.initialized then return false end
    local Core = _G.YiboCore
    if not Core then
        Addon:NotifyIssue("core-missing", Addon:T("CORE.MISSING"))
        return true
    end
    local compatible = Core.CheckAPIVersion and Core:CheckAPIVersion(13)
    local localized = Core.HasCapability and Core:HasCapability("localization", 1)
    local localeAPI = Core.Locale and type(Core.Locale.Get) == "function" and type(Core.Locale.Register) == "function"
    if not (compatible and localized and localeAPI and Core.RegisterAddon and Core.RegisterSettingsPanel and Core.UITheme and Core.UITheme.CreateInput and Core.IsInitialized and Core:IsInitialized()
        and Core:HasCapability("basic-input", 1) and Core:HasCapability("item-resolver", 1) and Core.ItemResolver) then
        Addon:NotifyIssue("core-incompatible", Addon:T("CORE.UPGRADE_REQUIRED"))
        return true
    end
    Addon.Core = Core
    local registered, errorMessage = Core:RegisterAddon(Addon.NAME, { version = Addon.VERSION, requiredAPI = 13 })
    if not registered then Addon:NotifyIssue("core-register", Addon:T("CORE.REGISTER_FAILED", tostring(errorMessage))); return true end
    local panel, panelError = Core:RegisterSettingsPanel(Addon.NAME, {
        id = Addon.NAME, title = Addon:T("SETTINGS.TITLE"),
        icon = "Interface\\AddOns\\YiboAutoOpen\\Media\\YiboAutoOpenIcon",
        CreateSettingsPanel = function(parent, host) return Addon.Settings:CreatePanel(parent, host) end,
    })
    if not panel then Addon:NotifyIssue("core-panel", Addon:T("CORE.PANEL_FAILED", tostring(panelError))) end
    self.initialized = panel ~= nil
    if panel then self:RegisterEntry() end
    if panel and Core.AccountView and Core.AccountView.activePageID == "settings" then
        Core.AccountView:RefreshNavigation()
        Core.AccountView:RefreshPage()
    end
    return true
end

-- This file is loaded after the settings implementation.  Register now so
-- the Core navigation is ready before the player opens the settings window;
-- PLAYER_LOGIN repeats this safely when the runtime starts.
Integration:Initialize()

local core = _G.YiboCore
if core and core.Events then
    core.Events:Register("CORE_READY", Addon, function()
        if Addon:Initialize() then Integration:Initialize() end
    end)
end
