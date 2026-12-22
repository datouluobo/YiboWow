-- Mists entry. The client identity is checked before any saved data is
-- opened; the store is YiboTaskHubMistsDB (redo plan §9).
local Addon = _G.YiboTaskHub
local TARGET = { id = "Mists", savedVariable = "YiboTaskHubMistsDB" }

local function MatchesClient()
    return type(WOW_PROJECT_MISTS_CLASSIC) == "number" and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC
end

local function Start()
    if Addon.initialized then return true end
    if not MatchesClient() then
        if not Addon.startupBlocked then Addon.startupBlocked = "WRONG_CLIENT"; Addon:PrintStartupMessage("WRONG_CLIENT") end
        return false
    end
    TARGET.modules = { Addon.BossTargets }
    return Addon.Lifecycle:Initialize(TARGET)
end
Addon.Start = Start

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == Addon.NAME then Start() end
end)

SLASH_YIBOTASKHUB1 = "/yth"
SlashCmdList.YIBOTASKHUB = function(message) Addon.Lifecycle:Command(message) end
