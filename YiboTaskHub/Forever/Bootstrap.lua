-- Forever entry. The client identity is checked before any saved data is
-- opened; the store is YiboTaskHubForeverDB (redo plan §9).
local Addon = _G.YiboTaskHub
Addon.VERSION = "1.1.3"
Addon.REQUIRED_CORE_API = 16
local TARGET = { id = "Forever", savedVariable = "YiboTaskHubForeverDB", modules = {} }

local function MatchesClient()
    return type(WOW_PROJECT_CAMELOT) == "number" and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
end

local function Start()
    if Addon.initialized then return true end
    if not MatchesClient() then
        if not Addon.startupBlocked then Addon.startupBlocked = "WRONG_CLIENT"; Addon:PrintStartupMessage("WRONG_CLIENT") end
        return false
    end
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
