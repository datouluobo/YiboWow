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
mistsCore._private.friendPresenceUI:SetEnabled(false)
assert(button.name.text == "Friend (Double Name)")
print("PASS: Core Forever and Mists panels, exact labels, one hook, unavailable game and display-only switch")

local BootMail = dofile("_NonRelease/MailForever/Harness.lua")
local _, _, mail = BootMail(nil, function(_, currentCore) currentCore.Capabilities._items["friend-presence"] = nil end)
assert(not mail.initialized and not mail.db)
print("PASS: Forever Mail rejects a missing presence capability before database initialization")
