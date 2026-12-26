local Harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local check = Harness.Checker("YiboAutoOpen settings entry")
local NAME, SETTINGS_ID = "YiboAutoOpen", "addon-settings:YiboAutoOpen"
local BROKER_ICON = "Interface\\AddOns\\YiboAutoOpen\\Media\\YiboAutoOpenIcon"
local BROKER_PAUSED = "Interface\\AddOns\\YiboAutoOpen\\Media\\YiboAutoOpenBrokerPaused"

local function Boot(target, locale, afterCore, saved)
    return Harness.Boot({
        client = target, locale = locale, afterCore = afterCore, saved = saved,
        configure = function(env)
            local methods = getmetatable(env.UIParent).__index
            methods.SetDesaturation = function(self, amount) self.desaturation = amount end
        end,
        coreRoot = "YiboCore", coreManifest = "YiboCore_" .. target .. ".toc",
        addon = NAME, addonRoot = NAME, addonManifest = NAME .. "_" .. target .. ".toc",
    })
end

for _, target in ipairs({"Mists", "Forever"}) do
    for _, locale in ipairs({"zhCN", "enUS"}) do
        local session = Boot(target, locale)
        local core, env = session.Core, session.env
        local addon, entry, view, tooltip = env.YiboAutoOpen, core.Entry, core.AccountView, env.GameTooltip
        local channels = entry:GetEntryChannels(NAME)
        check.Check(not channels.builtinBar and not channels.broker and not channels.minimap, "defaults to every channel off")
        check.Check(not entry:GetBuiltinBarSettings().enabled, "does not change the global bar switch")
        check.Check(not view._pages[NAME] and not view._pages[SETTINGS_ID], "does not create an account page")
        check.Check(not entry.businessEntries[NAME].button, "no minimap button before opt-in")
        local ldb = env.LibStub:GetLibrary("LibDataBroker-1.1")
        check.Check(not ldb:GetDataObjectByName(NAME), "external Broker is not registered before opt-in")
        entry:SetBuiltinBarEnabled(true)
        local onBar = false
        for _, item in ipairs(entry:GetBuiltinBarEntries()) do if item.id == NAME then onBar = true end end
        check.Check(not onBar, "not on the information bar before opt-in")
        check.Check(entry:SetEntryChannel(NAME, "builtinBar", true), "player opts in to the information bar")
        local button
        for _, control in ipairs(core.EntryBar.buttons) do
            if control.entryID == NAME then button = control; break end
        end
        assert(button and button:IsShown(), "the bar renders an Auto Open icon")
        check.Check(not button.pauseBadge, "enabled uses the original icon without overlay")
        button:Fire("OnEnter")
        check.Check(tooltip:IsOwned(button) and tooltip:IsShown(), "bar opens anchored Core tooltip")
        check.Check(tooltip.lines[2].text == addon.Settings:GetStatusSummary(), "settings and hover share a status summary")
        check.Check(tooltip.lines[3].text == addon:T("ENTRY.LEFT_CLICK", addon:T("ACTION.PAUSE")), "tooltip shows pause action")
        button:Fire("OnClick", "LeftButton")
        check.Check(not addon.db.enabled and not view.frame, "left click pauses without creating a window")
        check.Check(button.pauseBadge:IsShown() and button.icon.desaturation == 0.32, "left click shows the badge and tones down the icon")
        check.Check(tooltip.lines[3].text == addon:T("ENTRY.LEFT_CLICK", addon:T("ACTION.RESUME")), "open tooltip updates after click")
        button:Fire("OnLeave")
        check.Check(not tooltip:IsShown(), "leaving hides the tooltip")

        button:Fire("OnClick", "RightButton")
        local panel = assert(addon.Settings.panel)
        check.Check(not addon.db.enabled and view.settingsTargetPageID == SETTINGS_ID, "right click opens settings without toggling")
        check.Check(panel.pauseButton.state == "selected", "settings shows the paused state")
        button:Fire("OnClick", "LeftButton")
        session.Flush()
        check.Check(addon.db.enabled and panel.pauseButton.state == "default", "bar resumes and updates open settings")
        check.Check(not button.pauseBadge:IsShown() and button.icon.desaturation == 0, "resume restores full saturation")
        addon.runtime.queueState, addon.runtime.pauseReason = "PAUSED", "IN_COMBAT"
        entry:RefreshBuiltinBarIcon(NAME)
        check.Check(not button.pauseBadge:IsShown(), "temporary queue safety pause does not mark the icon")
        panel.pauseButton:Fire("OnClick", "LeftButton")
        check.Check(button.pauseBadge:IsShown() and not addon.db.enabled, "settings button updates the bar immediately")
        for _, size in ipairs({ {16, 7, 7}, {24, 9, 10}, {32, 10, 12} }) do
            entry:SetBuiltinBarOption("iconSize", size[1])
            local badge = button.pauseBadge
            local point, anchor, relativePoint = badge:GetPoint(1)
            check.Check(badge:IsShown() and badge:GetWidth() == size[2] and badge:GetHeight() == size[3]
                and badge.left:GetWidth() == 2 and badge.right:GetWidth() == 2,
                "badge and strokes are sized for " .. size[1] .. "px")
            check.Check(point == "BOTTOMRIGHT" and anchor == button.icon and relativePoint == "BOTTOMRIGHT",
                "badge anchors to the texture instead of the name")
        end
        entry:SetEntryChannel("YiboCore", "builtinBar", true)
        check.Check(button.entryID == "YiboCore" and not button.pauseBadge:IsShown() and button.icon.desaturation == 0,
            "recycled slot clears pause styling on another icon")
        entry:SetEntryChannel("YiboCore", "builtinBar", false)
        check.Check(button.entryID == NAME and button.pauseBadge:IsShown(), "recycled slot restores the YAO pause badge")

        view:ShowSettings("entries")
        local entryRow
        for _, row in ipairs(view.frame.instances.settings.rows) do
            if row:IsShown() and row.entryID == NAME then entryRow = row; break end
        end
        check.Check(entryRow and entryRow.dash:IsShown() and entryRow.channels[3]:GetChecked()
            and entryRow.channels[1]:IsShown() and not entryRow.channels[1]:GetChecked() and entryRow.channels[2]:IsShown()
            and entryRow.channels[2]:IsEnabled() and not entryRow.channels[2]:GetChecked(), "settings shows independent minimap, Broker and bar switches")
        -- settings-entry:5: the minimap button shares the bar's click and hover.
        entryRow.channels[1]:Fire("OnClick")
        local minimapButton = entry.businessEntries[NAME].button
        check.Check(entry:GetEntryChannels(NAME).minimap and minimapButton and minimapButton:IsShown(), "minimap checkbox shows the button")
        minimapButton:Fire("OnEnter")
        check.Check(tooltip:IsOwned(minimapButton) and tooltip.lines[2].text == addon.Settings:GetStatusSummary(),
            "minimap hover shows the shared status summary")
        local wasEnabled = addon.db.enabled
        minimapButton:Fire("OnClick", "LeftButton")
        session.Flush()
        check.Check(addon.db.enabled ~= wasEnabled, "minimap left click toggles pause")
        minimapButton:Fire("OnClick", "LeftButton")
        session.Flush()
        minimapButton:Fire("OnLeave")
        check.Check(entry:SetEntryChannel(NAME, "minimap", false) and not minimapButton:IsShown(), "minimap can be turned off again")
        view:ShowSettings("entries")
        for _, row in ipairs(view.frame.instances.settings.rows) do
            if row:IsShown() and row.entryID == NAME then entryRow = row; break end
        end
        entryRow.channels[2]:Fire("OnClick")
        local broker = assert(ldb:GetDataObjectByName(NAME), "the settings checkbox registers the launcher")
        check.Check(broker.icon == BROKER_PAUSED, "Broker first renders the paused texture")
        local iconChange
        ldb.RegisterCallback({}, "LibDataBroker_AttributeChanged_" .. NAME .. "_icon", function(_, _, _, icon)
            iconChange = icon
        end)
        entry:SetBuiltinBarEnabled(false)
        check.Check(broker.type == "launcher" and entry:GetEntryChannels(NAME).broker
            and entry:GetEntryChannels(NAME).builtinBar, "Broker remains available with the information bar off")
        local brokerAnchor = env.CreateFrame("Button", nil, env.UIParent)
        broker.OnEnter(brokerAnchor)
        check.Check(tooltip:IsOwned(brokerAnchor) and tooltip.lines[2].text == addon.Settings:GetStatusSummary(),
            "Broker OnEnter shows shared status summary")
        broker.OnClick(brokerAnchor, "LeftButton")
        session.Flush()
        check.Check(addon.db.enabled and tooltip.lines[3].text == addon:T("ENTRY.LEFT_CLICK", addon:T("ACTION.PAUSE")),
            "Broker left click resumes and refreshes the summary")
        check.Check(broker.icon == BROKER_ICON and iconChange == BROKER_ICON, "Broker publishes the original icon on resume")
        broker.OnLeave()
        check.Check(not tooltip:IsShown(), "Broker OnLeave hides the themed tooltip")
        local hostTooltip = env.CreateFrame("GameTooltip", nil, env.UIParent)
        hostTooltip:SetOwner(brokerAnchor)
        broker.OnTooltipShow(hostTooltip)
        hostTooltip:Show()
        check.Check(hostTooltip:IsOwned(brokerAnchor) and hostTooltip.lines[2].text == addon.Settings:GetStatusSummary(),
            "Broker can also fill a host-owned tooltip")
        broker.OnClick(brokerAnchor, "RightButton")
        check.Check(view.settingsTargetPageID == SETTINGS_ID and addon.db.enabled and not hostTooltip:IsShown(),
            "Broker right click closes hover and opens settings without toggling")
        panel.pauseButton:Fire("OnClick", "LeftButton")
        check.Check(broker.icon == BROKER_PAUSED and iconChange == BROKER_PAUSED, "settings button publishes the paused Broker texture")
        panel.pauseButton:Fire("OnClick", "LeftButton")
        broker.OnTooltipShow(hostTooltip)
        hostTooltip:Show()
        entry:SetEntryChannel(NAME, "broker", false)
        broker.OnClick(brokerAnchor, "LeftButton")
        check.Check(broker.yiboCoreEntryDisabled and not hostTooltip:IsShown() and addon.db.enabled,
            "disabling Broker closes its tooltip and makes the launcher inert")
        entry:SetBuiltinBarEnabled(true)
        entry:SetEntryChannel(NAME, "builtinBar", false)
        addon.CoreIntegration:Initialize()
        check.Check(not entry:GetEntryChannels(NAME).builtinBar and not button:IsShown(), "repeat initialization preserves saved choice")
        entry:SetEntryChannel(NAME, "builtinBar", true)
        button:Fire("OnEnter")
        entry:SetBuiltinBarEnabled(false)
        check.Check(not tooltip:IsShown() and entry:GetEntryChannels(NAME).builtinBar, "global disable closes hover and preserves the channel")
        entry:SetBuiltinBarEnabled(true)
        button:Fire("OnEnter")
        core:UnregisterSettingsPanel(NAME, NAME)
        check.Check(not entry:GetEntryAvailability(NAME) and not tooltip:IsShown() and not button:IsShown(), "panel removal hides entry and preview")
    end
    local store = target == "Forever" and "YiboAutoOpenForeverDB" or "YiboAutoOpenDB"
    local session = Boot(target, "enUS", function(_, core) core.Capabilities._items["settings-entry"] = 3 end,
        { [store] = { enabled = false } })
    check.Check(session.env.YiboAutoOpen.runtime.initialized and session.env.YiboAutoOpen.CoreIntegration.initialized
        and not session.Core.Entry:GetEntryAvailability(NAME), "older Core keeps settings and opening without the bar entry")
    session.Core.Capabilities:Register("settings-entry", 4)
    session.env.YiboAutoOpen.CoreIntegration:Initialize()
    check.Check(session.Core.Entry:GetEntryAvailability(NAME), "repeated initialization connects a newly available capability")
    check.Check(not session.Core.Entry.businessEntries[NAME].supportsMinimap
        and not session.Core.Entry:SetEntryChannel(NAME, "minimap", true), "settings-entry:4 Core keeps minimap off")
    session.Core.Entry:SetBuiltinBarEnabled(true)
    session.Core.Entry:SetEntryChannel(NAME, "builtinBar", true)
    local button = session.Core.EntryBar.buttons[1]
    check.Check(button.entryID == NAME and button.pauseBadge:IsShown() and button.icon.desaturation == 0.32,
        "saved pause state draws a badge on first render")

    -- Players who already have a saved channel choice keep it: the registered
    -- default only fills a missing businessChannels value in Core's store.
    local function CoreSaved(channels)
        return { marker = "core-keep", schemaVersion = 11, settings = { language = "auto",
            accountView = { entry = { businessChannels = { [NAME] = channels } } } },
            clientScope = { target = target, projectID = target == "Mists" and 19 or 18, rulesetState = "unknown" },
            characters = { byID = {} } }
    end
    local kept = Boot(target, "enUS", nil, nil)
    check.Check(not kept.Core.Entry:GetEntryChannels(NAME).builtinBar, "new install: information bar off")
    for _, saved in ipairs({ { minimap = false, broker = false, builtinBar = true },
        { minimap = false, broker = true, builtinBar = false } }) do
        local restored = Harness.Boot({ client = target, locale = "enUS",
            coreSaved = CoreSaved({ minimap = saved.minimap, broker = saved.broker, builtinBar = saved.builtinBar }),
            configure = function(env)
                local methods = getmetatable(env.UIParent).__index
                methods.SetDesaturation = function(self, amount) self.desaturation = amount end
            end,
            coreRoot = "YiboCore", coreManifest = "YiboCore_" .. target .. ".toc",
            addon = NAME, addonRoot = NAME, addonManifest = NAME .. "_" .. target .. ".toc" })
        local channels = restored.Core.Entry:GetEntryChannels(NAME)
        check.Check(channels.builtinBar == saved.builtinBar and channels.broker == saved.broker,
            "saved choice survives the new default (bar=" .. tostring(saved.builtinBar) .. ")")
    end
end

assert(check.Report())
