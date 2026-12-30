local _, ns = ...
if not ns.notes or ns.started then return end
ns.started = true

local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
if not loaded or not metadata then return end

-- Never replace a package's own notes or publish stale workspace data.
local function Publish(name)
    local data = ns.notes[name]
    if not data or not loaded(name) or metadata(name, "Version") ~= data.current then return end
    if metadata(name, "X-Yibo-Target") == "Hint" then return end
    YiboReleaseNotes = YiboReleaseNotes or {}
    YiboReleaseNotes[name] = YiboReleaseNotes[name] or data
    ns.notes[name] = nil
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, name)
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        for addon in pairs(ns.notes) do Publish(addon) end
    else
        Publish(name)
    end
    if not next(ns.notes) then self:UnregisterAllEvents() end
end)
