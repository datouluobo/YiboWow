local name = ...
local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local target = metadata(name, "X-Yibo-Probe-Target")
local project = ({ Mists = WOW_PROJECT_MISTS_CLASSIC, Forever = WOW_PROJECT_CAMELOT })[target]
if not project or WOW_PROJECT_ID ~= project then return end

YiboQuestMigrationProbeLegacyRuns = (YiboQuestMigrationProbeLegacyRuns or 0) + 1
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, _, loadedName)
    if loadedName ~= name then return end
    self:UnregisterEvent("ADDON_LOADED")
    local key = name .. target .. "DB"
    _G[key] = _G[key] or {
        target = target,
        marker = target .. "-legacy",
        globalBlocked = { [910001] = true },
        characterData = { sample = { blocked = { [910002] = true } } },
        settings = { runtime = { paused = true, autoReject = false, autoAbandon = false } },
    }
    print("[YQB migration probe] Seeded " .. target .. " legacy fixture")
end)
