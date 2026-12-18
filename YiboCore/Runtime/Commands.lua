local Core = _G.YiboCore

-- /yco is a player-facing shortcut.  Release builds deliberately do not
-- expose registry, character-cache, or runtime diagnostics through chat.
SLASH_YIBOCORE1 = "/yco"
SlashCmdList.YIBOCORE = function(message)
    if not Core:IsInitialized() then
        Core:Print(Core:Text("CORE.CLIENT_NOT_READY"))
        return
    end
    message = string.lower(strtrim(message or ""))
    if message == "" and Core.AccountView then
        Core.AccountView:Toggle()
    elseif message == "settings" and Core.AccountView then
        Core.AccountView:ShowSettings()
    elseif message == "float edit" and Core.FloatingLayout then
        -- Placement mode quick entry; leaves with Done when already editing.
        Core.FloatingLayout:Toggle()
    elseif message == "float" and Core.FloatingFrames then
        local display = Core.Database and Core.Database:GetDB().settings.floatingDisplay
        if type(display) == "table" and display.enabled == false then
            Core:Print(Core:Text("FLOATING.DISABLED"))
        else
            Core:Print(Core:Text(Core.FloatingFrames:ToggleAll() and "FLOATING.ALL_SHOWN" or "FLOATING.ALL_HIDDEN"))
        end
    else
        Core:Print(Core:Text("CORE.COMMAND_YCO_SETTINGS"))
    end
end
