local YQB = _G.YNI
local Core = _G.YiboCore
local ADDON_NAME = ...
local REQUIRED_CORE_API = 15
YQB.REQUIRED_CORE_API = REQUIRED_CORE_API

local capabilities = {
    ["localization"] = 1, ["character-identity"] = 1, ["character-name-format"] = 1,
    ["basic-input"] = 1, ["pixel-line"] = 1, ["account-view"] = 2,
    ["account-entry"] = 3, ["account-surface-budget"] = 2, ["level-filter"] = 1,
    ["attached-panel"] = 1, ["account-title-control"] = 1,
}

local function ReportRequirements()
    local message = Core and Core.Locale and Core.Locale.Get
        and Core.Locale:Get("YiboNPCInteract", "CORE.STARTUP_REQUIREMENTS")
    if Core and Core.Print and message then Core:Print(message)
    elseif DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("YiboNPCInteract requires the matching client and YiboCore API 15.")
    end
end

if Core and Core.Locale and Core.Locale.Register and Core.Locale.Get then
    YQB.RegisterLocales()
end

function YQB.HandleSlash(message)
    local command = type(message) == "string" and message:lower():match("^%s*(%S*)") or ""
    if command == "pause" or command == "resume" then
        YQB.SetProcessingOption("paused", command == "pause")
        return Core:Print(YQB.AutoQuest.GetStateText())
    elseif command == "status" then
        return Core:Print(YQB.AutoQuest.GetStateText())
    elseif command == "step" or command == "save" or command == "cancel" then
        local index = tonumber(message:match("^%s*%S+%s+(%d+)%s*$"))
        return Core:Print(YQB.T(YQB.AutoQuest.RecordStep(command, index)))
    elseif command == "debug" then
        local on = YQB.AutoQuest.SetTrace(not YQB.AutoQuest.IsTracing())
        Core:Print(YQB.T(on and "DEBUG.ON" or "DEBUG.OFF"))
        return
    end
    if command ~= "" then
        Core:Print(YQB.T("CMD.HELP"))
        Core:Print(YQB.T("CMD.PATH"))
        return Core:Print(YQB.T("CMD.EXAMPLE"))
    end
    YQB.OpenAccountPage()
end

function YQB.Initialize()
    if YQB.initialized then return true end
    if not (YQB.Target.supported and Core and Core.CheckAPIVersion and Core:CheckAPIVersion(REQUIRED_CORE_API)
        and Core.IsInitialized and Core.HasCapability) then
        ReportRequirements()
        return false
    end
    if not Core:IsInitialized() then return false, "pending" end
    for capability, minimum in pairs(capabilities) do
        if not Core:HasCapability(capability, minimum) then
            ReportRequirements()
            return false
        end
    end
    if not (Core.Events and Core.Characters and Core.Characters.FormatName and Core.RegisterAddon
        and Core.Locale and Core.Locale.Register and Core.Locale.Get
        and Core.AccountView and Core.AccountView.RegisterPage and Core.AccountView.GetScrollSurfaceWidth
        and Core.AccountView.GetColumnPageByWidth
        and Core.Entry and Core.Entry.RegisterBusinessEntry and Core.Entry.RefreshBusinessEntryIcon and YQB.AccountPage
        and Core.UITheme and Core.UITheme.CreateInput
        and Core.UITheme.GetCharacterMatrixColumnWidth
        and Core.UITheme.ApplyPixelBackdrop and Core.UITheme.CreatePixelBorder
        and Core.LevelFilter and Core.LevelFilter.Validate
        and type(Core.AttachedPanel) == "table" and type(Core.AttachedPanel.Register) == "function"
        and YQB.NPCPanel and YQB.NPCInteraction and YQB.AutoQuest) then
        ReportRequirements()
        return false
    end
    if YQB.CanReadQuestLog and not YQB.CanReadQuestLog() then
        Core:Print(YQB.T("FOREVER.QUEST_API_UNAVAILABLE"))
        return false
    end
    if not Core.Characters:GetCurrentID() then return false, "pending" end
    if not YQB.CoreCompatible then
        local ready, state = YQB.Transition.EnsureStore()
        if not ready then return false, state end
        YQB.InitializeStore()
        YQB.Transition.RecordImport()
        YQB.CoreCompatible = true
    end
    local connected, errorMessage = YQB.CoreIntegration:Initialize()
    if not connected then
        Core:Print(YQB.T("CORE.INTEGRATION_FAILED", tostring(errorMessage)))
        return false
    end
    YQB.NPCInteraction.Start()
    YQB.AutoQuest.Start()
    YQB.NPCPanel.Initialize()
    YQB.StartQuestRuntime()
    -- /yqb is a user-approved rename alias; remove it when the transition ends.
    SLASH_YNI1, SLASH_YNI2 = "/yni", "/yqb"
    SlashCmdList["YNI"] = YQB.HandleSlash
    YQB.initialized = true
    YQB.NPCPanel.SetEnabled(true)
    Core.Events:Unregister("CORE_READY", YQB)
    Core.Events:Unregister("CHARACTER_UPDATED", YQB)
    YQB.Transition.ShowRenameNotice()
    return true
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, addonName)
    if addonName ~= ADDON_NAME then return end
    self:UnregisterEvent("ADDON_LOADED")
    if YQB.Transition.blocked then
        YQB.Transition.ReportBlocked()
        return
    end
    local _, state = YQB.Initialize()
    if state == "pending" then
        Core.Events:Register("CORE_READY", YQB, YQB.Initialize)
        Core.Events:Register("CHARACTER_UPDATED", YQB, YQB.Initialize)
    end
end)
