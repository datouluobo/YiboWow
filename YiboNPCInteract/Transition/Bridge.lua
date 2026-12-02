-- Load-on-demand rename bridge. Shipped as the only Lua file of the old
-- YiboQuestBlocker folder during the YiboNPCInteract transition. It exposes a
-- read-only reference to the old store of this target and never writes it.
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
