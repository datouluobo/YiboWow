-- Forever build 71139 returns "" from GetRealmName. Core must still register
-- a newly created character (GUID identity), keep realm metadata already saved
-- for older characters, collapse the realm scope to the account, and keep the
-- cache deletion path. Mists/Retail keep requiring a realm.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/ForeverRealmlessRosterSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local function Realmless(env)
    env.UnitName = function() return "天堂雷霆", "春山醒" end
    env.GetRealmName = function() return "" end
    env.UnitClass = function() return "战士", "WARRIOR", 1 end
end

-- 1. A saved roster from before the client change (realm present), then a
--    brand-new character logs in while GetRealmName returns "".
local saved
do
    local env, core, event, flush = Boot("Forever", nil, nil, function(env)
        env.TEST_GUID = "Player-6957-002ABEA0"
        env.UnitName = function() return "天堂暴风", "乘风归" end
        env.GetRealmName = function() return "CN1 Realm 8 PvE" end
    end)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); flush()
    env.TEST_GUID = "Player-6957-000C9315"
    env.UnitName = function() return "天堂", "猎风" end
    env.UnitClass = function() return "猎人", "HUNTER", 3 end
    core.Characters:RefreshCurrent()
    Check(#core.Characters:GetAll() == 2, "baseline roster with realms")
    saved = core.Defaults:Copy(core.Database:GetDB())
end

local env, core, event, flush = Boot("Forever", saved, nil, function(env)
    env.TEST_GUID = "Player-6957-28F0B35C"
    Realmless(env)
end)
event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
Check(core:IsInitialized(), "Core ready with a realmless client")
Check(not core._private.characterPending, "identity no longer pending on an empty realm")
local current = core.Characters:GetCurrent()
Check(current and current.id == "Player-6957-28F0B35C", "new character registered by GUID")
Check(current.name == "天堂雷霆 春山醒" and current.class == "WARRIOR" and current.level == 5, "new character identity")
Check(current.realm == "", "new character has no fabricated realm")
Check(type(current.lastSeenAt) == "number", "new character seen time recorded")
Check(#core.Characters:GetAll() == 3, "roster grows by the new character")
local old = core.Characters:Get("Player-6957-002ABEA0")
Check(old.realm == "CN1 Realm 8 PvE", "older realm metadata is kept")

-- Identity domain collects instead of staying not-yet-scanned.
local identity = core.DataDomains:Get("Player-6957-28F0B35C", "identity")
Check(identity and identity.state == "known", "identity domain known for the new character")

-- An existing character logging in again keeps its saved realm.
env.TEST_GUID = "Player-6957-002ABEA0"
env.UnitName = function() return "天堂暴风", "乘风归" end
env.UnitClass = function() return "德鲁伊", "DRUID", 11 end
env.UnitLevel = function() return 25 end
core.Characters:RefreshCurrent()
local refreshed = core.Characters:Get("Player-6957-002ABEA0")
Check(refreshed.level == 25 and refreshed.realm == "CN1 Realm 8 PvE", "returning character refreshes level, keeps realm")
env.UnitLevel = function() return 5 end

-- Business page with a realm scope: every character is in one account roster.
core:RegisterAddon("Fixture", { requiredAPI = 15 })
local seen
local page = assert(core.AccountView:RegisterPage("Fixture", {
    id = "fixture-realms", title = "Fixture", scope = { mode = "realms" },
    HasCharacterSnapshot = function() return true end,
    Create = function() end, Refresh = function(_, context) seen = context end,
}))
local context = core.AccountView:BuildContext(page, {})
Check(context.scope == "all", "realmless scope defaults to the account")
Check(#context.scopeDefinition.values == 1, "no per-realm buttons on a realmless client")
Check(#context.characters == 3, "old and new characters share the roster")
local ids = {}
for _, character in ipairs(context.characters) do ids[character.id] = true end
Check(ids["Player-6957-28F0B35C"], "current new character admitted to business pages")

-- Header display does not add an empty realm line.
Check(core.UITheme:GetCharacterHeaderHeight(context) == core.UITheme.Table.headerHeight, "single-line header")

-- `character-header-icon:1`: opt-in class icon, reserved in the column width,
-- left of the name without overlap; plain headers are unchanged.
local Theme = core.UITheme
Check(core:HasCapability("character-header-icon", 1), "header icon capability")
env.CLASS_ICON_TCOORDS = { WARRIOR = { 0, 0.25, 0, 0.25 } }
local header = Theme:CreateMatrixHeader(env.UIParent)
header:SetWidth(Theme:GetCharacterMatrixColumnWidth(context, { current }, { classIcon = true }))
Check(header:GetWidth() == Theme:GetCharacterMatrixColumnWidth(context, { current }) + Theme.Table.headerIconSize + Theme.Table.iconTextGap,
    "icon width reserved once")
Theme:SetCharacterHeader(header, current, context, { nameMode = "short", classIcon = true })
local _, _, _, labelX = header.label:GetPoint(1)
local iconPoint, iconRelative, iconRelativePoint, iconX = header.classIcon:GetPoint(1)
Check(header.classIcon.shown and iconPoint == "RIGHT" and iconRelative == header.label and iconRelativePoint == "LEFT"
    and iconX == -Theme.Table.iconTextGap, "icon sits left of the name")
Check(labelX >= Theme.Table.cellInset + Theme.Table.headerIconSize + Theme.Table.iconTextGap, "name starts after the icon")
Check(labelX + Theme:MeasureText(Theme.Font.assist, current.name) <= header:GetWidth(), "name fits beside the icon")
Theme:SetCharacterHeader(header, current, context, { nameMode = "short" })
Check(not header.classIcon.shown, "plain header has no icon")
local plainPoint = header.label:GetPoint(1)
Check(plainPoint == "TOPLEFT", "plain header keeps Core layout")
-- Pages pool header frames: a frame that carried a class icon and is reused
-- for a plain column (label / fixed column) must not keep the stale icon.
Theme:SetCharacterHeader(header, current, context, { nameMode = "short", classIcon = true })
Check(header.classIcon.shown, "icon shown before reuse")
Theme:SetMatrixHeader(header, "Plain column", {})
Check(not header.classIcon.shown, "pooled plain header hides the previous class icon")
-- A realmless record still gets its icon and its name.
local realmless = { id = "Player-6957-28F0AD43", name = "天堂暴雨 枕雨声", realm = "", class = "WARRIOR" }
Theme:SetCharacterHeader(header, realmless, context, { nameMode = "short", classIcon = true })
Check(header.classIcon.shown and header.label:GetText() == realmless.name, "realmless header shows icon and name")

-- Cache deletion removes a character from every Core roster read.
Check(core.CharacterCleanup:Delete("Player-6957-000C9315"), "delete cached character")
Check(core.Characters:Get("Player-6957-000C9315") == nil, "deleted character gone from directory")
context = core.AccountView:BuildContext(page, {})
Check(#context.characters == 2, "deleted character gone from page roster")
for _, character in ipairs(context.characters) do Check(character.id ~= "Player-6957-000C9315", "no deleted id") end
Check(not core.Characters:CanDelete("Player-6957-002ABEA0"), "logged-in character is protected from deletion")
Check(core.Characters:CanDelete("Player-6957-28F0B35C"), "realmless offline character is deletable")

-- 2. Mists and Retail still wait for a realm: an empty realm is not an identity.
for _, target in ipairs({ "Mists", "Retail" }) do
    local _, other, otherEvent = Boot(target, nil, nil, function(e) e.GetRealmName = function() return "" end end)
    otherEvent("ADDON_LOADED")
    Check(other._private.characterPending == true, target .. " keeps waiting for a realm")
    Check(#other.Characters:GetAll() == 0, target .. " does not create a realmless record")
end

print("PASS Forever realmless roster: " .. checks .. " checks")
