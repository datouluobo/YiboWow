-- Regression for the Forever roster after build 71139 (GetRealmName() == "").
-- Synthetic roster shaped like a real account: three characters saved before
-- the client change (realm present) and newer ones saved with realm "".
-- Covers: the logged-in character is registered and current; every record has
-- a name in the archive, settings rows, headers and delete confirmation; the
-- 角色与排序 settings section renders without a page error; deleting a cache
-- from that section works, survives a restart, and is not resurrected.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/ForeverRosterSettingsSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local ROSTER = {
    { "Player-6957-002ABEA0", "天堂暴风 乘风归", "CN1 Realm 8 PvE", "DRUID", 12 },
    { "Player-6957-000C9315", "天堂 猎风", "CN1 Realm 8 PvE", "HUNTER", 1 },
    { "Player-6957-1C918CFC", "天堂闪光 拾流萤", "CN1 Realm 8 PvE", "PALADIN", 6 },
    { "Player-6957-28F0AA06", "天堂猎影 踏苔痕", "", "HUNTER", 1 },
    { "Player-6957-28F0B1D8", "天堂图腾 溯前尘", "", "SHAMAN", 1 },
    { "Player-6957-28F0AD90", "天堂阴影 入深林", "", "ROGUE", 1 },
}
local CURRENT = "Player-6957-28F0AD43"
local VICTIM = "Player-6957-28F0B1D8"

local function SavedRoster()
    local byID, seenOrder, order = {}, {}, {}
    for index, row in ipairs(ROSTER) do
        byID[row[1]] = { id = row[1], name = row[2], realm = row[3], class = row[4], level = row[5],
            lastSeenAt = 1796310000 + index, seenOrder = index }
        seenOrder[row[1]] = index
        order[index] = row[1]
    end
    return { schemaVersion = 11, characters = { byID = byID, seenOrder = seenOrder, aliases = {} },
        settings = { accountView = { customCharacterOrder = order, hiddenCharacters = {} } } }
end

local popups = {}
local function Configure(env)
    env.TEST_GUID = CURRENT
    env.UnitName = function() return "天堂暴雨", "枕雨声" end
    env.GetRealmName = function() return "" end
    env.UnitClass = function() return "法师", "MAGE", 8 end
    env.UnitLevel = function() return 1 end
    env.StaticPopup_Show = function(which, text, _, data)
        popups[#popups + 1] = { which = which, text = text, data = data }
        return {}
    end
end

local env, core, event, flush = Boot("Forever", SavedRoster(), nil, Configure)
event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
Check(core:IsInitialized(), "Core ready")

-- (1) The logged-in realmless character is registered and is current.
Check(core.Characters:GetCurrentID() == CURRENT, "current character resolved by GUID")
local current = core.Characters:GetCurrent()
Check(current and current.name == "天堂暴雨 枕雨声" and current.realm == "", "current character registered without a realm")
Check(#core.Characters:GetAll() == #ROSTER + 1, "roster grows by the current character")

-- (2) Every record has a visible name, with or without a saved realm.
local field = core.Fields._definitions["character.identity"]
for _, character in ipairs(core.Characters:GetAll({ identityOnly = true })) do
    local label = field.Format(character)
    Check(label == character.name or label == character.name .. "-" .. character.realm, "archive name for " .. character.id)
    Check(core.Characters:DisplayName(character, { realmMode = "full" }):find(character.name, 1, true) == 1, "display name for " .. character.id)
end
core.AccountView:ShowPage("characters"); flush()
Check(not core.AccountView._pages.characters.lastError, "archive renders the mixed roster")

-- (3) 角色与排序 settings section renders and labels every row.
core.AccountView:ShowSettings("sorting"); flush()
local settingsPage = core.AccountView._pages.settings
local instance = core.AccountView.frame.instances.settings
Check(not settingsPage.lastError, "sorting settings render: " .. tostring(settingsPage.lastError))
-- settings-workbench:2: 角色 is one roster list plus a detail pane.
core.AccountView:ShowSettings("roster"); flush()
instance.scroll.allPoints = nil; instance.scroll:SetHeight(4000)
core.AccountView:RefreshPage(); flush()
Check(not settingsPage.lastError, "roster renders: " .. tostring(settingsPage.lastError))
local listRows, victimRow = 0, nil
for _, row in ipairs(instance.rows) do
    if row.shown ~= false and row.controlType == "list-row" then
        listRows = listRows + 1
        local text = row.name:GetText() or ""
        Check(text:find("天堂", 1, true), "roster row has a name: " .. text)
        Check(not text:find("CORE.", 1, true) and not text:find("SETTINGS.", 1, true), "roster row has no unresolved key")
        if row.characterID == VICTIM then victimRow = row end
    end
end
Check(listRows == #ROSTER + 1, "every character has one roster row (" .. listRows .. ")")
Check(victimRow, "victim row present")
victimRow.scripts.OnClick(victimRow); flush()
local deleteButton
for _, row in ipairs(instance.rows) do
    if row.shown ~= false and row.controlType == "button" and row.settingKey == "roster.delete" then deleteButton = row end
end

-- (4) Delete from the settings section: confirmation, then a persisted delete.
Check(deleteButton and deleteButton.scripts and deleteButton.scripts.OnClick, "delete button wired")
deleteButton.scripts.OnClick(deleteButton)
local popup = popups[#popups]
Check(popup and popup.which == "YIBOCORE_DELETE_CHARACTER_CACHE" and popup.data == VICTIM, "settings delete opens the shared confirmation")
Check(popup.text:find("天堂图腾 溯前尘", 1, true), "confirmation names the realmless character")
env.StaticPopupDialogs[popup.which].OnAccept(nil, popup.data)
flush()
Check(core.Characters:Get(VICTIM) == nil, "deleted from the directory")
Check(not settingsPage.lastError, "settings re-render after delete")
local order = core.AccountView:GetCustomCharacterOrder()
for _, id in ipairs(order) do Check(id ~= VICTIM, "deleted id gone from custom order") end
local history = core.Database:GetDB().characterDeletionHistory
local tombstone
for _, record in pairs(history) do if record.characterID == VICTIM then tombstone = record end end
Check(tombstone and tombstone.character.name == "天堂图腾 溯前尘", "tombstone recorded with name")

-- The logged-in character cannot be deleted from that section.
Check(not core.Characters:CanDelete(CURRENT), "current character protected")

-- Restart from the saved variables: the delete persists.
local saved = core.Defaults:Copy(core.Database:GetDB())
local _, restored, restoredEvent, restoredFlush = Boot("Forever", saved, nil, Configure)
restoredEvent("ADDON_LOADED"); restoredEvent("PLAYER_LOGIN"); restoredEvent("PLAYER_ENTERING_WORLD"); restoredFlush()
Check(restored.Characters:Get(VICTIM) == nil, "delete survives restart")
Check(#restored.Characters:GetAll() == #ROSTER, "restored roster size")
Check(restored.Characters:GetCurrentID() == CURRENT, "current character still registered after restart")
local blocked = restored.CharacterCleanup:IsLegacyImportBlocked("Fixture", nil, VICTIM, { name = "天堂图腾 溯前尘", realm = "" })
Check(blocked, "deleted cache is not resurrected by an import")

print("PASS Forever roster/settings/delete: " .. checks .. " checks")
