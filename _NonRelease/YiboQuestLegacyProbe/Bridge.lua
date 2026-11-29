local name = ...
local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local target = metadata(name, "X-Yibo-Probe-Target")
local project = ({ Mists = WOW_PROJECT_MISTS_CLASSIC, Forever = WOW_PROJECT_CAMELOT })[target]
if not project or WOW_PROJECT_ID ~= project then return end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, _, loadedName)
    if loadedName ~= name then return end
    self:UnregisterEvent("ADDON_LOADED")
    YiboQuestMigrationProbeBridge = {
        target = target,
        snapshot = _G[name .. target .. "DB"],
    }
end)
