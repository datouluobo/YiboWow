local addonName, ns = ...
if not ns.YBP_TARGET_OK then return end
ns.VERSION = "2.1.1"

local oldName = "YiboBeastPaths"
local addons = C_AddOns
if addons and addons.GetAddOnInfo then
    local name, title, _, _, reason = addons.GetAddOnInfo(oldName)
    if name and title and reason ~= "MISSING"
        and (addons.GetAddOnMetadata(oldName, "X-Yibo-Transition-For") ~= addonName
            or addons.GetAddOnMetadata(oldName, "X-Yibo-Transition-Target") ~= ns.YBP_TARGET) then
        ns.YBP_TARGET_OK = false
        print(ns.Text("TRANSITION_LEGACY_ENTRY"))
        return
    end
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end

local attempted
function ns.ImportLegacyStores()
    if attempted then return end
    attempted = true
    if _G.YiboBeastPathsTransitionTarget ~= ns.YBP_TARGET then return end

    local imported
    if _G.YiboHunterPetsDB == nil and type(_G.YiboBeastPathsDB) == "table" then
        _G.YiboHunterPetsDB = Copy(_G.YiboBeastPathsDB)
        imported = true
    end
    if _G.YiboHunterPetsDebugDB == nil and type(_G.YiboBeastPathsDebugDB) == "table" then
        _G.YiboHunterPetsDebugDB = Copy(_G.YiboBeastPathsDebugDB)
        imported = true
    end
    if imported then
        if type(_G.YiboHunterPetsDB) ~= "table" then _G.YiboHunterPetsDB = {} end
        _G.YiboHunterPetsDB.renameNoticePending = true
    end
end

local dialog = "YIBO_HUNTER_PETS_RENAMED"
local function AcknowledgeRename()
    _G.YiboHunterPetsDB.renameNoticePending = nil
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    local db = _G.YiboHunterPetsDB
    if not db or not db.renameNoticePending then return end

    local message = ns.Text("TRANSITION_RENAMED")
    local core = _G.YiboCore
    if ns.RegisterLocale(core) and core.Client and core.Client.ShowPopup and StaticPopupDialogs then
        StaticPopupDialogs[dialog] = {
            text = "%s", button1 = OKAY, timeout = 0, whileDead = true,
            OnAccept = AcknowledgeRename,
        }
        if core.Client:ShowPopup(dialog, message) then return end
    end
    print(message)
    AcknowledgeRename()
end)
