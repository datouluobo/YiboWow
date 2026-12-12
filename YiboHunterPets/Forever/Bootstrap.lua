local name, Addon = ...
Addon.VERSION = "1.0.1"
Addon.REQUIRED_CORE_API = 15

if type(WOW_PROJECT_CAMELOT) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT or Addon.startup then return end

local capabilities = {
    localization = 1, characters = 1, ["character-name-format"] = 1, ["character-cleanup"] = 2,
    ["account-view"] = 2, ["account-entry"] = 2,
    ["settings-workbench"] = 2, ["basic-input"] = 1, ["pixel-line"] = 1,
}
Addon.CAPABILITIES = capabilities

local events = {
    "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "UNIT_PET",
    "PET_UI_UPDATE", "PET_BAR_UPDATE", "UNIT_PET_TRAINING_POINTS",
    "SPELLS_CHANGED", "CHAT_MSG_SYSTEM", "TRAINER_SHOW", "TRAINER_UPDATE",
    "TRAINER_CLOSED", "TRAINER_SERVICE_INFO_NAME_UPDATE",
    "PET_STABLE_SHOW", "PET_STABLE_UPDATE", "PET_STABLE_CLOSED", "ZONE_CHANGED_NEW_AREA",
}

local function ReportCoreRequired(core)
    if core and core.Text and DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(name .. " · YiboCore · " .. core:Text("CORE.REQUIRES_API") .. Addon.REQUIRED_CORE_API)
    end
end

-- Non-hunters also load the page (to view hunters' records) but never create one.
local function Initialize()
    local core = _G.YiboCore
    if not (core and core.IsInitialized and core:IsInitialized() and core.CheckAPIVersion
        and core:CheckAPIVersion(Addon.REQUIRED_CORE_API) and core.HasCapability) then
        ReportCoreRequired(core)
        return
    end
    for id, version in pairs(capabilities) do
        if not core:HasCapability(id, version) then ReportCoreRequired(core); return end
    end

    Addon.core = core
    Addon.RegisterLocale(core)
    local saved = _G.YiboHunterPetsForeverDB
    Addon.db = Addon.NormalizeDB(type(saved) == "table" and saved or nil)
    local ok, err = core:RegisterAddon(name, { version = Addon.VERSION, requiredAPI = Addon.REQUIRED_CORE_API })
    if ok then ok, err = Addon.RegisterPage() end
    if not ok then
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(Addon.Text("startFailed", tostring(err))) end
        return
    end
    _G.YiboHunterPetsForeverDB = Addon.db
    Addon.Observe()
    SLASH_YIBOHUNTERPETS1 = "/ypt"
    SlashCmdList.YIBOHUNTERPETS = function() core.AccountView:Toggle(Addon.pageID) end
    Addon.RegisterUnitTooltip()
    Addon.Maps.RegisterHandyNotes()
    return true
end

local frame = CreateFrame("Frame")
Addon.startup = frame
local queued, stableOpen, stableGeneration = false, false, 0

local function QueueObserve()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        Addon.Observe()
        Addon.NotifyChanged()
    end)
end

-- The stable list settles shortly after the window opens or a pet moves;
-- read now and again after a short delay, only while the window is open.
local function ReadStable(delay)
    local generation = stableGeneration
    C_Timer.After(delay, function()
        if not stableOpen or generation ~= stableGeneration then return end
        if Addon.ObserveStable() then
            Addon.Observe()
            Addon.NotifyChanged()
        end
    end)
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, ...)
    local arg = ...
    if event == "ADDON_LOADED" then
        if arg == "HandyNotes" and Addon.db then Addon.Maps.RegisterHandyNotes() end
        return
    end
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        if Initialize() then
            for _, eventName in ipairs(events) do self:RegisterEvent(eventName) end
        end
        return
    end
    if event == "PET_STABLE_SHOW" then
        stableGeneration, stableOpen = stableGeneration + 1, true
        ReadStable(0); ReadStable(0.5)
        return
    elseif event == "PET_STABLE_UPDATE" then
        if stableOpen then ReadStable(0.25); ReadStable(0.75) end
        return
    elseif event == "PET_STABLE_CLOSED" or event == "PLAYER_ENTERING_WORLD" then
        stableGeneration, stableOpen = stableGeneration + 1, false
    end
    if event == "UNIT_PET" and arg ~= "player" then return end
    if event == "CHAT_MSG_SYSTEM" and not Addon.ObserveLearning(arg) then return end
    QueueObserve()
end)
