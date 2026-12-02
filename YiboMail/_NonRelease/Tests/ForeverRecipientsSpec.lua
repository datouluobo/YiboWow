-- Run from the repository root with Lua 5.1.
function CreateFrame() return {} end
function GetServerTime() return 1000 end
WOW_PROJECT_ID, WOW_PROJECT_CAMELOT = 18, 18
Enum = { BattleNetFriendLevel = { BattleTag = 1, Title = 3 } }
dofile("YiboMail/Namespace.lua")
dofile("YiboMail/Forever/Target.lua")
dofile("YiboMail/Recipients.lua")
dofile("YiboMail/Common/RecipientRuntime.lua")
dofile("YiboMail/Forever/RecipientRuntime.lua")

local Addon = YiboMail
local current = { id = "current", name = "My Name", realm = "Home", faction = "Alliance" }
local characters = { current }
Addon.Core = {
    Characters = { GetCurrent = function() return current end, GetAllCached = function() return characters end },
    Events = { Register = function() end },
}
Addon.Core.Capabilities = { Register = function() end }
function Addon.Core:Text(key) return key end
YiboCore = Addon.Core
dofile("YiboCore/Runtime/FriendPresence.lua")
Addon.db = {}
local recipients = Addon.Recipients
recipients:Initialize()
assert(#recipients.sources == 5 and recipients.sources[4].id == "friends" and recipients.sources[5].id == "guild")

local app = { clientProgram = "App", isOnline = true }
local title = { gameAccountID = 100, characterName = "Title Friend", clientProgram = "WoW", wowProjectID = 18, isOnline = true, factionName = "Alliance" }
local bnet = { gameAccountID = 101, characterName = "Battle Friend", clientProgram = "WoW", wowProjectID = 18, isOnline = true, factionName = "Alliance" }
local crossRealm = { gameAccountID = 102, characterName = "PvP Friend", clientProgram = "WoW", wowProjectID = 18, isOnline = true, realmName = "PvP", factionName = "Alliance" }
local otherClient = { characterName = "Other Client", clientProgram = "WoW", wowProjectID = 1, isOnline = true }
local roster = {
    { bnetAccountID = 25, isFriend = true, friendLevel = 3, gameAccountInfo = title, games = { title, app } },
    { bnetAccountID = 31, isFriend = true, friendLevel = 1, gameAccountInfo = app, games = { app, otherClient, bnet } },
    { bnetAccountID = 47, isFriend = true, friendLevel = 1, gameAccountInfo = crossRealm, games = { crossRealm } },
}
local declaredCount
function BNGetNumFriends() return declaredCount or #roster end
C_FriendList = { ShowFriends = function() error("Legacy request should not run when Title friends are enabled") end }
C_BattleNet = {
    AreTitleFriendsEnabled = function() return true end,
    GetFriendAccountInfo = function(index) return roster[index] end,
    GetFriendNumGameAccounts = function(index) return #roster[index].games end,
    GetFriendGameAccountInfo = function(index, slot) return roster[index].games[slot] end,
    IsGameAccountOnSameRealm = function() error("sameRealm must not be used for ruleset admission") end,
}
recipients:CommitFriends(current, { "PvP Friend" }, true)
recipients:CommitFriends({ id = "other", realm = "Other" }, { "Old Snapshot" }, true)
assert(#recipients:Candidates("friends") == 0 and #recipients:Candidates("accountFriends") == 0)
recipients:CommitFriends(current, { "PvP Friend" }, true, { ["PvP Friend"] = "bnet" })
assert(#recipients:Candidates("friends") == 0)
Addon.RecipientRuntime:RequestFriends()
recipients:OnEvent("BN_FRIEND_LIST_SIZE_CHANGED")
local candidates = recipients:Candidates("friends")
assert(#candidates == 1 and candidates[1].address == "Title Friend-Home" and candidates[1].friendSource == "title")
assert(#recipients:Query("friends", "PvP Friend") == 0 and #recipients:Query("friends", "Battle Friend") == 0)
assert(recipients:CanRuleSend("Title Friend") and select(2, recipients:GetFaction("Title Friend")) == "friend")
assert(recipients:GetFaction("TitleFriend") == nil and recipients:GetFaction("Title Friend-PvP") == nil)
assert(recipients:CanRuleSend("PvP Friend") == nil and recipients:CanRuleSend("Battle Friend") == nil)
bnet.realmName = "Home"
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(recipients:CanRuleSend("Battle Friend") and #recipients:Candidates("friends") == 1)
assert(recipients:SetFaction("Battle Friend", "Horde"))
assert(recipients:CanRuleSend("Battle Friend") == false)

local conflict = { characterName = "Title Friend", clientProgram = "WoW", wowProjectID = 18, isOnline = true, factionName = "Horde" }
table.insert(roster[1].games, conflict)
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(recipients:CanRuleSend("Title Friend") == nil)
table.remove(roster[1].games)
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(recipients:CanRuleSend("Title Friend") == true)
dofile("YiboMail/Compose.lua")
dofile("YiboMail/Forever/Compose.lua")
assert(Addon.Compose:NativeRecipient(candidates[1].address) == "Title Friend")

local titleAccount = roster[1]
titleAccount.gameAccountInfo, titleAccount.games = app, { app }
roster[1], roster[2] = roster[2], roster[1]
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(#recipients:Candidates("friends") == 1 and recipients:Candidates("friends")[1].address == candidates[1].address)
assert(#recipients:Query("friends", "Title Friend") == 1)
assert(recipients:CanRuleSend("Title Friend") == nil)

local prior = Addon.db.friendsByCharacter.current
declaredCount = 4
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(Addon.db.friendsByCharacter.current == prior)
declaredCount = nil
titleAccount.friendLevel = Enum.BattleNetFriendLevel.BattleTag
titleAccount.gameAccountInfo, titleAccount.games = crossRealm, { crossRealm }
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(#recipients:Candidates("friends") == 0 and #recipients:Query("friends", "Title Friend") == 0)
table.remove(roster, 2)
table.remove(roster, 1)
recipients:OnEvent("BN_FRIEND_LIST_SIZE_CHANGED")
assert(#recipients:Candidates("friends") == 0)
assert(not Addon.db.friendsByCharacter.current.bnetAccountID)
print("PASS: Forever Title friends, skipped BattleTag and old snapshots, double names, logout and incomplete reads")
