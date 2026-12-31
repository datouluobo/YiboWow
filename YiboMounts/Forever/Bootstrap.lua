local ADDON_NAME, NS = ...
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, name)
    if not NS.CLIENT_SUPPORTED then
        if event == "ADDON_LOADED" and name == ADDON_NAME then
            NS.Target:Output(NS:L("CLIENT_REQUIRED_FOREVER"))
        end
        return
    end
    if event == "PLAYER_LOGIN" and NS.CoreIntegration then
        if not NS.Data or NS.Data.schemaVersion ~= 1 then return end
        if NS.CoreIntegration:Initialize() then
            NS:EnsureDB()
            NS:RegisterCommands()
            NS.Tooltip:Initialize()
            NS.Guide:InitializeLinks()
        end
    end
end)
