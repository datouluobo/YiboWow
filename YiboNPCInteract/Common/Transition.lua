local ADDON_NAME = ...
local YQB = _G.YNI
local Core = _G.YiboCore
local OLD_NAME = "YiboQuestBlocker"
local NOTICE_DIALOG = "YIBO_NPC_INTERACT_RENAMED"

-- Rename transition (YiboQuestBlocker -> YiboNPCInteract). The old folder may
-- only contain the load-on-demand bridge of this target; it hands over the old
-- SavedVariables once and is never written. Removal is planned with the end of
-- the transition period (see Docs/YiboNPCInteract-产品规划.md, C9).
local Transition = {}
YQB.Transition = Transition

local addons = C_AddOns
local target = YQB.Target
local state, importedThisSession

local function ReadOldAddon()
    if not (addons and addons.GetAddOnInfo) then return false end
    -- Same installed test as Core.Client:ReadAddon: a missing folder has no title.
    local ok, name, title, _, _, reason = pcall(addons.GetAddOnInfo, OLD_NAME)
    return ok and name ~= nil and title ~= nil and reason ~= "MISSING"
end

local function IsBridge()
    local metadata = addons and addons.GetAddOnMetadata
    return metadata ~= nil and metadata(OLD_NAME, "X-Yibo-Transition-Target") == target.id
        and metadata(OLD_NAME, "X-Yibo-Transition-For") == ADDON_NAME
end

local hasOld = false
if target.supported then
    hasOld = ReadOldAddon()
    -- An old business TOC selected by the client would run the old addon
    -- itself; stop before any business initialization or store write.
    Transition.blocked = hasOld and not IsBridge() or nil
end

local function Report(key, ...)
    if Core and Core.Print and Core.Locale and Core.Locale.Get then
        Core:Print(YQB.T(key, ...))
    end
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for field, item in pairs(value) do result[field] = Copy(item) end
    return result
end

function Transition.ReportBlocked()
    Report("TRANSITION.LEGACY_ENTRY")
end

-- Ready when the new store exists or no old folder is installed. Otherwise load
-- the old bridge on the next frame, wait one frame for its ADDON_LOADED, copy
-- the snapshot into the new store and run Initialize again.
function Transition.EnsureStore()
    local key = target.savedVariable
    if state == "ready" or _G[key] ~= nil or not hasOld then return true end
    if state then return false, state end
    state = "pending"
    C_Timer.After(0, function()
        local _, reason = addons.LoadAddOn(OLD_NAME)
        C_Timer.After(0, function()
            local bridge = _G.YiboQuestBlockerTransitionBridge
            if type(bridge) ~= "table" or bridge.target ~= target.id or bridge.destination ~= ADDON_NAME
                or (bridge.snapshot ~= nil and type(bridge.snapshot) ~= "table") then
                state = "failed"
                Report("TRANSITION.LEGACY_LOAD", tostring(reason or "bridge"))
            else
                if _G[key] == nil and bridge.snapshot ~= nil then
                    _G[key] = Copy(bridge.snapshot)
                    importedThisSession = true
                end
                state = "ready"
            end
            if state == "ready" then
                YQB.Initialize()
            else
                Core.Events:Unregister("CORE_READY", YQB)
                Core.Events:Unregister("CHARACTER_UPDATED", YQB)
            end
        end)
    end)
    return false, state
end

-- Called right after the store is initialized. Only a session that actually
-- imported old data records the one-time rename notice.
function Transition.RecordImport()
    if not importedThisSession then return end
    importedThisSession = nil
    local db = YQB.GetDatabase()
    db.transition = { from = OLD_NAME, importedAt = time and time() or 0, noticePending = true }
    YQB.PersistDB()
end

local function ClearNotice()
    local db = YQB.GetDatabase()
    local record = db and db.transition
    if type(record) == "table" and record.noticePending then
        record.noticePending = false
        YQB.PersistDB()
    end
end

function Transition.ShowRenameNotice()
    local db = YQB.GetDatabase()
    local record = db and db.transition
    if type(record) ~= "table" or not record.noticePending then return false end
    local text = YQB.T("TRANSITION.RENAMED")
    local shown
    if type(StaticPopupDialogs) == "table" and Core.Client and Core.Client.ShowPopup then
        StaticPopupDialogs[NOTICE_DIALOG] = StaticPopupDialogs[NOTICE_DIALOG] or {
            text = "%s", button1 = OKAY, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
            OnAccept = ClearNotice,
            OnHide = ClearNotice,
        }
        shown = Core.Client:ShowPopup(NOTICE_DIALOG, text)
    end
    if not shown then
        Core:Print(text)
        ClearNotice()
    end
    return true
end
