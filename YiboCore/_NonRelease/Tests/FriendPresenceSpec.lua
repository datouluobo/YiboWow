local Boot = dofile("_NonRelease/CoreForever/Harness.lua")
local game = { clientProgram = "WoW", wowProjectID = 18, isOnline = true, characterName = "Double Name",
    factionName = "Horde", richPresence = "无限 - 普通 - 暴风城" }
local function Width(value)
    return { width = value, GetWidth = function(self) return self.width end, SetWidth = function(self, width) self.width = width end,
        SetPoint = function(self, ...) self.point = { ... } end }
end
local env, core, fire = Boot(true)
env.TEST_GUID = "Player-Test"
fire("ADDON_LOADED"); fire("PLAYER_LOGIN")
core.Locale.language = "zh"
local data = { accountInfo = { gameAccountInfo = game } }
local card = { elementData = data, TextHolder = env.CreateFrame("Frame"), FriendName = Width(240), StateDisplay = Width(16),
    Name = Width(215), Level = Width(25), Class = Width(28), secondaryTextIndent = 1, interStringTextSpacing = 6 }
function card:IsWowAccountFriend() return self.title end
function card:ShouldUseExpandedLayout() return self.expanded end
function card:LayoutScaledContent()
    self.FriendName:SetWidth(240); self.Name:SetWidth(215)
    self.Class:SetPoint("RIGHT", self.TextHolder, "RIGHT", 0, 0)
end
function card:BuildTooltip() end
function card.Class:GetUnboundedStringWidth() return 28 end
function card.StateDisplay:GetPoint() return "LEFT", card.FriendName, "RIGHT", 4, 0 end
card.TextHolder:SetWidth(270)
local originalText = core.UITheme.CreateText
core.UITheme.CreateText = function(self, parent, ...)
    local label = originalText(self, parent, ...)
    function label:GetUnboundedStringWidth() return #self:GetText() * 5 end
    return label
end
local scrollBox = { ForEachFrame = function(_, visit) visit(card) end }
env.SocialUIFrame = { FriendsList = { ScrollBox = scrollBox } }
local callbacks = 0
env.ScrollUtil = { AddInitializedFrameCallback = function(box) assert(box == scrollBox); callbacks = callbacks + 1 end }
env.hooksecurefunc = function(frame, key, callback)
    local original = frame[key]
    frame[key] = function(...) original(...); callback(...) end
end
fire("ADDON_LOADED", "Blizzard_SocialUI"); fire("ADDON_LOADED", "Blizzard_SocialUI")
local label = assert(card.yiboCoreFriendDetails)
assert(callbacks == 1 and label:GetText() == "无限 - PVE - 部落" and card.Class.point[4] < 0)
card.title = true; card:LayoutScaledContent(); assert(card.FriendName.width < 240 and card.Class.point[4] == 0)
core._private.friendPresenceUI:SetEnabled(false)
assert(not label:IsShown() and card.FriendName.width == 240 and core.db.settings.showFriendPresence == false)
assert(core.FriendPresence:DescribeGame(game).ruleset == "PVE")
core._private.friendPresenceUI:SetEnabled(true)
assert(label:IsShown())
-- 2026-12-05 report: the switch is on, the user's own realm is "" on Forever
-- (GetRealmName() == "" since 11-21), and nothing Yibo shows is visible.
-- The presence path never reads the player's own realm; the label is built
-- and laid out on the Blizzard card regardless.
env.GetRealmName = function() return "" end
card.title = nil; card:LayoutScaledContent()
assert(label:IsShown() and label:GetText() == "无限 - PVE - 部落", "empty own realm does not affect the friend label")
assert(core._private.friendPresenceUI:GetDisplayStatus() == "shown", "a visible Social UI list reports shown")
-- An unsupported replacement can leave the native label on an invisible card.
local alpha = 1
function scrollBox:GetAlpha() return alpha end
function scrollBox:SetAlpha(value) alpha = value end
scrollBox:SetAlpha(0)
card:LayoutScaledContent()
assert(label:IsShown() and core._private.friendPresenceUI:GetDisplayStatus() == "covered", "covered list is detected")
assert(core.db.settings.showFriendPresence ~= false, "detection never changes the saved switch")
-- 设置 › 常规 explains the covered list under the (still checked) switch.
local Kit = core.AccountView._settingsKit
local function GeneralKeys()
    local rows, keys = {}, {}
    local host = { rows = rows, rowPools = {}, content = env.CreateFrame("Frame") }
    host.content:SetWidth(600)
    local form = Kit:Begin(host, "general")
    Kit.pages.general.Render(form, host)
    for index = 1, form.root.index do local row = rows[index]; if row and row.settingKey then keys[row.settingKey] = row end end
    return keys
end
local keys = GeneralKeys()
assert(keys.showFriendPresence and keys.showFriendPresence:GetChecked(), "switch stays checked")
assert(keys["showFriendPresence.covered"] and keys["showFriendPresence.covered"]:GetText() == core:Text("FRIENDS.PRESENCE_COVERED"), "covered note shown")
scrollBox:SetAlpha(1)
assert(GeneralKeys()["showFriendPresence.covered"] == nil, "no note while the list is visible")

-- EllesmereUI 10.0.7 paints the information line before calling the tile kit's Faction method.
local customText = env.CreateFrame("Frame"):CreateFontString()
local customTile = { info = customText }
local customRow = { d = customTile, rec = { info = data.accountInfo } }
local original = "暴风城 - 普通  |cff888888|  好友|r"
local kit = { _tile = { Faction = function() end } }
local function PaintCustom(row, account)
    customText:SetText(original)
    kit._tile.Faction(row, customTile, account)
end
local refreshes = 0
env.EllesmereUI = { FriendsKit = kit, FriendsList = { Refresh = function()
    refreshes = refreshes + 1
    PaintCustom(customRow, customRow.rec.info)
end } }
kit._listShown = true
scrollBox:SetAlpha(0)
fire("ADDON_LOADED", "EllesmereUI"); fire("ADDON_LOADED", "EllesmereUI")
local friends = core._private.friendPresenceUI
assert(refreshes == 1 and customText:GetText() == "无限 - PVE - 部落  ·  " .. original)
assert(friends:GetDisplayStatus() == "shown" and GeneralKeys()["showFriendPresence.covered"] == nil)
friends:SetEnabled(false)
assert(refreshes == 2 and customText:GetText() == original)
friends:SetEnabled(true)
assert(refreshes == 3 and customText:GetText() == "无限 - PVE - 部落  ·  " .. original)
PaintCustom({ d = customTile }, data.accountInfo)
assert(customText:GetText() == original, "other tile consumers keep their original text")
customRow.rec = { info = { gameAccountInfo = { isOnline = true, clientProgram = "App" } } }
PaintCustom(customRow, customRow.rec.info)
assert(customText:GetText() == original, "reused row clears the previous friend's label")
customRow.rec = { info = { gameAccountInfo = { clientProgram = "WoW", wowProjectID = 18,
    isOnline = true, characterName = "Friend", factionName = "Alliance", richPresence = "Forever - PvP - Stormwind" } } }
core.Locale.language = "en"
PaintCustom(customRow, customRow.rec.info)
assert(customText:GetText() == "Forever - PVP - Alliance  ·  " .. original)
core.Locale.language = "zh"
kit._listShown = false
scrollBox:SetAlpha(1)
assert(friends:GetDisplayStatus() == "shown" and label:IsShown(), "the native list takes over when custom tiles stand down")
data.accountInfo.gameAccountInfo = { isOnline = true, clientProgram = "App" }
card:LayoutScaledContent(); assert(not label:IsShown())

local mistsEnv, mistsCore, mistsFire = Boot(false)
mistsEnv.TEST_GUID = "Player-Mists"
mistsFire("ADDON_LOADED"); mistsFire("PLAYER_LOGIN")
mistsCore.Locale.language = "zh"
local button = { id = 1, buttonType = 2, name = { GetText = function(self) return self.text end,
    SetText = function(self, value) self.text = value end } }
mistsEnv.FRIENDS_BUTTON_TYPE_BNET = 2
mistsEnv.FriendsFrameFriendsScrollFrame = {}
mistsEnv.FriendsFrame = { IsShown = function() return true end }
mistsEnv.FriendsFrame_UpdateFriendButton = function(row) row.name:SetText("Friend (Double Name)") end
mistsEnv.FriendsFrame_UpdateFriends = function() mistsEnv.FriendsFrame_UpdateFriendButton(button) end
mistsEnv.BNGetFriendInfo = function() return 1, "Friend", nil, nil, "Double Name", 45 end
mistsEnv.C_BattleNet = { GetGameAccountInfoByID = function(id) assert(id == 45); return game end }
mistsEnv.hooksecurefunc = function(key, callback)
    local original = mistsEnv[key]
    mistsEnv[key] = function(...) original(...); callback(...) end
end
mistsFire("ADDON_LOADED", "Blizzard_UIPanels_Game")
assert(button.name.text == "Friend (Double Name)  无限 - PVE - 部落")
assert(mistsCore._private.friendPresenceUI:GetDisplayStatus() == "shown", "Mists legacy list reports shown")
mistsCore._private.friendPresenceUI:SetEnabled(false)
assert(button.name.text == "Friend (Double Name)")
print("PASS: Forever native and EllesmereUI lists, Mists legacy list, recycled rows and display switch")

local wrongEnv, wrongCore, wrongFire = Boot(true, nil, 1, function(e)
    e.EllesmereUI = env.EllesmereUI
    e.hooksecurefunc = function() error("wrong target installed a friends hook") end
end)
wrongFire("ADDON_LOADED"); wrongFire("ADDON_LOADED", "EllesmereUI")
assert(not wrongCore:IsInitialized() and not wrongEnv.YiboCoreForeverDB)
print("PASS: wrong target neither writes Forever storage nor hooks EllesmereUI")

local BootMail = dofile("_NonRelease/MailForever/Harness.lua")
local _, _, mail = BootMail(nil, function(_, currentCore) currentCore.Capabilities._items["friend-presence"] = 1 end)
assert(not mail.initialized and not mail.db)
print("PASS: Forever Mail rejects presence capability v1 before database initialization")
