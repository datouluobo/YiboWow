-- settings-entry:5: a settings-only entry (RegisterSettingsEntry) may declare
-- `supportsMinimap = true`. Covers: capability version, the 小地图 checkbox in
-- 页面与入口, default off, toggling creates/shows/hides the Core-owned
-- minimap button, hover tooltip anchored to the button, left/right click,
-- frame-name claim, and a v4-style entry (no supportsMinimap) that still has
-- no minimap box and refuses the channel.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/SettingsEntryMinimapSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local NEW, OLD = "YiboAutoOpen", "YiboMounts"

local function Configure(env)
    env.TEST_GUID = "Player-Entry-5"
end

local function Row(core, id)
    for _, row in ipairs(core.AccountView.frame.instances.settings.rows) do
        if row.shown ~= false and row.entryID == id then return row end
    end
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local env, core, event, flush = Boot(target, nil, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    local entry = core.Entry
    Check(core:HasCapability("settings-entry", 5) and core:HasCapability("settings-entry", 4), target .. ": settings-entry:5")

    local activated = 0
    local function Register(name, extra)
        assert(core:RegisterAddon(name, {}))
        assert(core:RegisterSettingsPanel(name, { id = name, title = name .. " Title",
            icon = "Interface\\AddOns\\" .. name .. "\\Media\\" .. name .. "Icon",
            CreateSettingsPanel = function() end }))
        local definition = { id = name, settingsPanelID = name, defaultBuiltinBar = false,
            OnActivate = function() activated = activated + 1 end,
            GetTooltip = function() return { name .. " status" } end }
        for key, value in pairs(extra or {}) do definition[key] = value end
        return entry:RegisterSettingsEntry(name, definition)
    end

    Check(not entry:RegisterSettingsEntry(NEW, { id = NEW, settingsPanelID = NEW, defaultBuiltinBar = false,
        OnActivate = function() end, GetTooltip = function() return {} end, supportsMinimap = "yes" }),
        target .. ": non-boolean supportsMinimap rejected")
    local new = assert(Register(NEW, { supportsBroker = true, supportsMinimap = true }), target .. ": v5 entry registers")
    local old = assert(Register(OLD, { supportsBroker = true }), target .. ": v4 entry registers")
    Check(new.supportsMinimap and new.frameName == "YiboCoreMinimapEntry_" .. NEW, target .. ": frame name stored")
    Check(core.Registry:GetResource("minimap-frame", new.frameName).owner == NEW, target .. ": frame name claimed")
    Check(not core.Registry:GetResource("minimap-frame", "YiboCoreMinimapEntry_" .. OLD), target .. ": v4 entry claims no frame")
    Check(assert(Register(NEW, { supportsBroker = true, supportsMinimap = true })) == new, target .. ": repeat registration reuses the entry")

    local channels = entry:GetEntryChannels(NEW)
    Check(not channels.minimap and not channels.broker and not channels.builtinBar, target .. ": defaults stay off")
    Check(not new.button, target .. ": no button before opt-in")

    core.AccountView:ShowSettings("entries"); flush()
    local newRow, oldRow = Row(core, NEW), Row(core, OLD)
    Check(newRow and newRow.channels[1]:IsShown() and newRow.channels[2]:IsShown() and newRow.channels[3]:IsShown(),
        target .. ": v5 row shows 小地图, Broker and 内置条")
    Check(oldRow and not oldRow.channels[1]:IsShown() and oldRow.channels[2]:IsShown(), target .. ": v4 row has no 小地图 box")

    -- Toggle through the settings checkbox.
    Check(newRow.channels[1]:IsEnabled() and not newRow.channels[1]:GetChecked(), target .. ": minimap box enabled, unchecked")
    newRow.channels[1]:Fire("OnClick")
    Check(entry:GetEntryChannels(NEW).minimap, target .. ": checkbox enables minimap channel")
    local button = new.button
    Check(button and button:IsShown() and button.name == new.frameName, target .. ": minimap button created and shown")
    Check(button.icon:GetTexture() == "Interface\\AddOns\\" .. NEW .. "\\Media\\" .. NEW .. "Icon", target .. ": button uses panel icon")

    -- Hover: themed tooltip anchored to the button.
    button:Fire("OnEnter")
    Check(env.GameTooltip:IsOwned(button) and env.GameTooltip:IsShown(), target .. ": hover tooltip anchored to the button")
    Check(entry.previewOwner and entry.previewOwner.source == "minimap", target .. ": preview owner is the minimap")
    button:Fire("OnLeave")
    Check(not env.GameTooltip:IsShown(), target .. ": leave hides tooltip")

    -- Clicks reuse the settings-entry click handler.
    button:Fire("OnClick", "LeftButton")
    Check(activated == 1, target .. ": left click runs OnActivate")
    button:Fire("OnClick", "RightButton")
    Check(core.AccountView.settingsTargetPageID == "addon-settings:" .. NEW, target .. ": right click opens the addon settings")

    -- Toggling off hides; on again reuses the same button.
    Check(entry:SetEntryChannel(NEW, "minimap", false) and not button:IsShown(), target .. ": disabling hides the button")
    Check(entry:SetEntryChannel(NEW, "minimap", true) and new.button == button and button:IsShown(), target .. ": re-enabling reuses it")
    Check(entry:GetEntryAvailability(NEW), target .. ": entry available")

    -- v4-style entry still refuses minimap.
    Check(not entry:SetEntryChannel(OLD, "minimap", true), target .. ": v4 entry refuses minimap")
    core.AccountView:GetSettings().entry.businessChannels[OLD].minimap = true
    Check(not entry:GetEntryChannels(OLD).minimap, target .. ": v4 entry reads minimap as off")
    entry:Refresh()
    Check(not old.button, target .. ": v4 entry never gets a minimap button")
    Check(not entry:ShowEntryPreview(OLD, button, "minimap"), target .. ": v4 entry refuses minimap preview")

    -- Panel removal hides the button.
    core:UnregisterSettingsPanel(NEW, NEW)
    entry:Refresh()
    Check(not entry:GetEntryAvailability(NEW) and not button:IsShown(), target .. ": panel removal hides the button")
end
print("PASS settings entry minimap: " .. checks .. " checks")
