local Core = _G.YiboCore
if Core._private.lifecycleFrame then return end

local frame = CreateFrame("Frame")
Core._private.lifecycleFrame = frame
Core._private.eventRegistration = {}
local function Register(event)
    if Core._private.eventRegistration[event] ~= nil then return end
    local ok, err = pcall(frame.RegisterEvent, frame, event)
    Core._private.eventRegistration[event] = (ok and err ~= false) and true or tostring(err)
end
Register("ADDON_LOADED")
local target = Core._private.target
if target and target.supported then
    for _, event in ipairs(target.events) do Register(event) end
    Core._private.RegisterDomainEvents = function(events)
        for event, enabled in pairs(events or {}) do if enabled then Register(event) end end
    end
    for _, definition in ipairs(Core.DataDomains:GetDefinitions()) do
        Core._private.RegisterDomainEvents(definition.events)
    end
    for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }) do
        if Core._private.eventRegistration[event] ~= true then
            Core._private.lifecycleError = event .. ": " .. tostring(Core._private.eventRegistration[event])
            break
        end
    end
end

-- Collectors that need native payloads (PLAYER_ENTERING_WORLD login vs reload)
-- read them here; the values describe the event currently being dispatched.
local currentEvent = {}
Core._private.currentEvent = currentEvent
frame:SetScript("OnEvent", function(_, event, arg1, arg2)
    currentEvent.event, currentEvent[1], currentEvent[2] = event, arg1, arg2
    if event == "ADDON_LOADED" then
        if arg1 == Core:GetAddonName() and not Core:IsInitialized() then Core:Initialize() end
        local friends = Core._private.friendPresenceUI
        if Core:IsInitialized() and (arg1 == "Blizzard_SocialUI" or arg1 == "Blizzard_FriendsFrame" or arg1 == "Blizzard_UIPanels_Game"
            or (friends.customList and arg1 == friends.customList.addonName)) then
            friends:Install()
        end
        return
    end
    if not Core:IsInitialized() then return end
    local pending = Core._private.characterPending
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEVEL_UP" or pending
        or (target and target.characterEvents and target.characterEvents[event]) then
        Core.Characters:RefreshCurrent(event == "PLAYER_LEVEL_UP" and arg1 or nil)
    end
    if pending and not Core._private.characterPending and Core._private.RefreshCharacterDomains then
        Core._private.RefreshCharacterDomains(event)
    end
    if Core.Profile then Core.Profile:RefreshCurrent(event) end
    Core.Events:Fire(event)
end)
