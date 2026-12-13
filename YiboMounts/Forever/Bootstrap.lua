local ADDON_NAME, NS = ...

-- Forever entry. Wrong-client stop happens before EnsureDB, Core integration
-- and every tooltip hook. Core stays optional, as on Mists; because Forever
-- has no verified source catalog, the tooltip hooks are installed only when
-- the Core-backed collection status is actually available.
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
    if event == "ADDON_LOADED" and name == ADDON_NAME then
        if not NS.Data or NS.Data.schemaVersion ~= 1 then return end
        NS:EnsureDB()
    elseif event == "PLAYER_LOGIN" and NS.CoreIntegration then
        if not NS.Data or NS.Data.schemaVersion ~= 1 then return end
        if NS.CoreIntegration:Initialize() then NS.Tooltip:Initialize() end
    end
end)
