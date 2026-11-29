local name = ...
local oldName = "YiboQuestLegacyProbe"
local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local getInfo = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
local loadAddon = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
local target = metadata(name, "X-Yibo-Probe-Target")
local project = ({ Mists = WOW_PROJECT_MISTS_CLASSIC, Forever = WOW_PROJECT_CAMELOT })[target]
if not project or WOW_PROJECT_ID ~= project then
    print("[YQB migration probe] Wrong target, no probe store initialized")
    return
end

local key = name .. target .. "DB"
local status = "waiting"
local starts = 0
local db
local loadDetails = "-"

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for field, item in pairs(value) do result[field] = Copy(item) end
    return result
end

local function Initialize()
    if not getInfo(oldName) then
        if not _G[key] then status = "missing-bridge"; return end
    elseif metadata(oldName, "X-Yibo-Probe-Phase") ~= "bridge"
        or metadata(oldName, "X-Yibo-Probe-Target") ~= target then
        status = "legacy-entry-blocked"
        return
    end
    if _G[key] then
        db = _G[key]
        status = "restored"
    else
        local loaded, reason = loadAddon(oldName)
        C_Timer.After(0, function()
            local bridge = YiboQuestMigrationProbeBridge
            loadDetails = ("%s/%s/%s"):format(tostring(loaded), tostring(reason), bridge and bridge.target or "no-event")
            if not bridge or bridge.target ~= target then
                status = "bridge-failed:" .. tostring(reason)
            elseif not bridge.snapshot then
                status = "no-old-save"
            elseif bridge.snapshot.target ~= target then
                status = "wrong-save-target"
            else
                db = Copy(bridge.snapshot)
                _G[key] = db
                status = "migrated"
                starts = starts + 1
            end
        end)
        return
    end
    starts = starts + 1
end

local function Report()
    local version, build, _, interface = GetBuildInfo()
    local fixture = db and db.globalBlocked[910001] == true
        and db.characterData.sample.blocked[910002] == true
        and db.settings.runtime.paused == true and db.settings.runtime.autoReject == false
        and db.settings.runtime.autoAbandon == false
    print(("[YQB migration probe] target=%s version=%s build=%s interface=%s project=%s state=%s legacy=%d new=%d marker=%s fixture=%s load=%s")
        :format(target, version, build, interface, WOW_PROJECT_ID, status, YiboQuestMigrationProbeLegacyRuns or 0,
            starts, db and db.marker or "-", tostring(not not fixture), loadDetails))
end

SLASH_YIBOQUESTMIGRATIONPROBE1 = "/ygm"
SlashCmdList.YIBOQUESTMIGRATIONPROBE = function(message)
    if message == "mark" and db then db.marker = target .. "-new" end
    Report()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, _, loadedName)
    if loadedName ~= name then return end
    self:UnregisterEvent("ADDON_LOADED")
    C_Timer.After(0, Initialize)
end)
