local ADDON_NAME, NS = ...

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, name)
    if not NS.CLIENT_SUPPORTED then
        if event == "ADDON_LOADED" and name == ADDON_NAME and DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage(NS:L("CLIENT_REQUIRED"))
        end
        return
    end
    if event == "PLAYER_LOGIN" and NS.CoreIntegration then
        if not NS.Data or NS.Data.schemaVersion ~= 1 then return end
        if NS.CoreIntegration:Initialize() then
            NS:EnsureDB()
            NS:RegisterCommands()
            NS.Tooltip:Initialize()
        end
    end
end)
