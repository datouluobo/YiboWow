local _, NS = ...

function NS:RegisterCommands()
if not NS.CLIENT_SUPPORTED or self.commandsRegistered then return end
self.commandsRegistered = true
SLASH_YIBOMOUNTS1 = "/ymt"
SlashCmdList.YIBOMOUNTS = function()
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(NS:L("PROBE_MOVED")) end
end
end
