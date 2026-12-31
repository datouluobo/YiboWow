local _, NS = ...

-- Required Core integration. Business initialization follows capability checks.
local Core = _G.YiboCore
local Integration = {}
NS.CoreIntegration = Integration

local SETTINGS_ID = "mounts"

local function WarnUnavailable()
    if Integration.warned then return end
    Integration.warned = true
    -- A target without standalone source tooltips names its own notice key.
    local message = NS:L(NS.Target.coreRequiredKey or "CORE_REQUIRED")
    if Core and type(Core.Print) == "function" then
        Core:Print(message)
    else
        NS.Target:Output("|cff20e070[Yibo]|r YiboMounts: " .. message)
    end
end

function Integration:IsCollectionStatusAvailable()
    return self.initialized == true
end

function Integration:CreateSettingsPanel(parent, context)
    local settings = NS:GetSettings().collectionStatus
    local height = NS.Guide and 235 or 205
    local panel = parent.yiboMountsSettings
    if not panel then
        local section = context.createSection(parent, NS:L("SETTINGS_COLLECTION_STATUS"), parent:GetWidth(), height)
        section:ClearAllPoints()
        section:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        local keys = { "showName", "showSource", "showCost", "showCollected", "showUncollected" }
        local labels = { "SETTINGS_SHOW_NAME", "SETTINGS_SHOW_SOURCE", "SETTINGS_SHOW_COST", "SETTINGS_COLLECTION_STATUS_COLLECTED", "SETTINGS_COLLECTION_STATUS_UNCOLLECTED" }
        if NS.Guide then keys[6], labels[6] = "showModels", "GUIDE_MODELS" end
        panel = { section = section, controls = {} }
        for i, key in ipairs(keys) do
            local control = context.createCheckbox(section, NS:L(labels[i]))
            control:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 30)
            control.label:SetFontObject("GameFontNormalSmall")
            panel.controls[key] = control
        end
        parent.yiboMountsSettings = panel
    end
    panel.section:SetWidth(parent:GetWidth())
    panel.section:Show()
    for key, control in pairs(panel.controls) do
        local settingKey = key
        control:SetChecked(settings[key])
        control:SetScript("OnClick", function(box)
            settings[settingKey] = box:GetCheckState() ~= "checked"
            box:SetChecked(settings[settingKey])
            if settingKey == "showModels" then NS.Guide:Release(); NS.Guide:Draw() end
        end)
    end

    return height
end

function Integration:Initialize()
    if self.initialized then return true end
    if not Core then
        WarnUnavailable()
        return nil, "core-unavailable"
    end
    if not (Core.CheckAPIVersion and Core:CheckAPIVersion(15)
        and Core.HasCapability and Core:HasCapability("localization", 1)
        and Core:HasCapability("settings-entry", 4) and Core:HasCapability("builtin-entry-bar", 1)
        and Core:HasCapability("addon-availability", 1) and Core.Addons and Core.Addons.IsSupported
        and Core:HasCapability("item-resolver", 1) and Core.ItemResolver and Core.ItemResolver.GetInfo
        and Core.Entry and Core.Entry.RegisterSettingsEntry
        and Core.AccountView and Core.AccountView.ShowSettings
        and Core.IsInitialized and Core:IsInitialized()
        and Core.RegisterAddon and Core.RegisterSettingsPanel and Core.UITheme
        and Core.Locale and Core.Locale.Register and Core.Locale.Get and (not NS.Guide or NS.Guide:Supported())) then
        WarnUnavailable()
        return nil, "core-api-incompatible"
    end
    if not Core.Addons:IsSupported(NS.NAME) then
        if not self.warned then
            self.warned = true
            NS.Target:Output("|cff20e070[Yibo]|r YiboMounts: " .. NS:L("CORE_TARGET_REQUIRED"))
        end
        return nil, "core-target-metadata-outdated"
    end

    Core.Locale:Register(NS.NAME, "zh", NS.Locale.zhCN)
    Core.Locale:Register(NS.NAME, "en", NS.Locale.enUS)
    self.localeAvailable = true

    local addon, addonError = Core:RegisterAddon(NS.NAME, { version = NS.VERSION, requiredAPI = 15 })
    if not addon then
        self.localeAvailable = false
        if type(Core.Print) == "function" then Core:Print(addonError) end
        return nil, addonError
    end
    local settings = {
        id = SETTINGS_ID,
        title = NS:L("SETTINGS_TITLE"),
        icon = "Interface\\AddOns\\YiboMounts\\Media\\YiboMountsIcon",
        CreateSettingsPanel = function(parent, context) return self:CreateSettingsPanel(parent, context) end,
    }
    if NS.Guide then
        local entry, err = NS.Guide:Register(settings)
        if not entry then Core:Print(err); return nil, err end
        self.initialized = true
        return true
    end
    local panel, panelError = Core:RegisterSettingsPanel(NS.NAME, settings)
    if not panel then
        self.localeAvailable = false
        if type(Core.Print) == "function" then Core:Print(panelError) end
        return nil, panelError
    end
    local entry, entryError = Core.Entry:RegisterSettingsEntry(NS.NAME, {
        id = NS.NAME, settingsPanelID = SETTINGS_ID, defaultBuiltinBar = false,
        -- Broker needs settings-entry:3 (always met: :4 is required above);
        -- the minimap channel needs settings-entry:5. Both stay off by default.
        supportsBroker = true,
        supportsMinimap = Core:HasCapability("settings-entry", 5) or nil,
        OnActivate = function() Core.AccountView:ShowSettings("addon-settings:" .. SETTINGS_ID) end,
        GetTooltip = function() return { NS:L("SETTINGS_TITLE") } end,
    })
    if not entry then
        if type(Core.Print) == "function" then Core:Print(entryError) end
        return nil, entryError
    end
    self.initialized = true
    return true
end
