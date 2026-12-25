local _, ns = ...
if not ns.YBP_TARGET_OK then return end

SLASH_YIBOHUNTERPETS1 = "/ypt"
SLASH_YIBOHUNTERPETS2 = "/ybp"
SlashCmdList.YIBOHUNTERPETS = function(message)
    local command = strtrim(message or "")
    if command == "stable" then
        ns.OpenOfflinePets()
    elseif ns.HandleRouteCommand then
        ns.HandleRouteCommand(command)
    end
end
