local name = ...
local metadata = C_AddOns.GetAddOnMetadata
local target = metadata(name, "X-Yibo-Transition-Target")
local project = ({ Mists = WOW_PROJECT_MISTS_CLASSIC, Forever = WOW_PROJECT_CAMELOT })[target]
if not project or WOW_PROJECT_ID ~= project then return end

local destination = metadata(name, "X-Yibo-Transition-For")
local store = target == "Mists" and "YiboQuestBlockerDB" or "YiboQuestBlockerForeverDB"
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, _, loadedName)
    if loadedName ~= name then return end
    self:UnregisterEvent("ADDON_LOADED")
    YiboQuestBlockerTransitionBridge = {
        target = target,
        destination = destination,
        snapshot = _G[store],
    }
end)
