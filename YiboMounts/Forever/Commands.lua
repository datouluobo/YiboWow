local _, NS = ...

-- Same /ymt as Mists: the release addon has no sampling command; /ymt points
-- to the separate non-release Forever probe (/ypg mounts). Registered only on
-- the Forever client (wrong-client stop covers slash registration too).
function NS:RegisterCommands()
    if not NS.CLIENT_SUPPORTED or self.commandsRegistered then return end
    self.commandsRegistered = true
    SLASH_YIBOMOUNTS1 = "/ymt"
    SlashCmdList.YIBOMOUNTS = function()
        NS.Target:Output(NS:L("PROBE_MOVED_FOREVER"))
    end
end
