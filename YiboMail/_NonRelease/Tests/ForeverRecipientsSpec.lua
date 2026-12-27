-- Run from the repository root with Lua 5.1.
function CreateFrame() return {} end
function GetServerTime() return 1000 end
WOW_PROJECT_ID, WOW_PROJECT_CAMELOT = 18, 18
Enum = { BattleNetFriendLevel = { BattleTag = 1, RealID = 2, Title = 3 }, GameRule = { HardcoreRuleset = 1, RPRuleset = 2, PvPRuleset = 3 } }
local rules = {}
C_GameRules = { IsGameRuleActive = function(rule) return rules[rule] == true end }
dofile("YiboMail/Namespace.lua")
dofile("YiboMail/Forever/Target.lua")
dofile("YiboMail/Recipients.lua")
dofile("YiboMail/Common/RecipientRuntime.lua")
dofile("YiboMail/Forever/RecipientRuntime.lua")

local Addon = YiboMail
local current = { id = "current", name = "My Name", realm = "", faction = "Alliance" }
local characters = { current }
Addon.Core = {
    Characters = { GetCurrent = function() return current end, GetAllCached = function() return characters end },
    Events = { Register = function() end },
}
Addon.Core.Capabilities = { Register = function() end }
Addon.Core._private = {}
function Addon.Core:Text(key) return key end
YiboCore = Addon.Core
dofile("YiboCore/Forever/FriendRelationships.lua")
dofile("YiboCore/Runtime/FriendPresence.lua")
Addon.db = {
    contacts = { { address = "Saved Friend-Old Realm" } },
    sendRules = { r1 = { recipient = "Saved Friend-Old Realm" } },
    recipientFactions = { ["savedfriend-oldrealm"] = { faction = "Horde", source = "confirmed" } },
    sendRecipientDisabled = { ["savedfriend-oldrealm"] = true },
}
local recipients = Addon.Recipients
recipients:Initialize()
assert(#recipients.sources == 5 and recipients.sources[4].id == "friends" and recipients.sources[5].id == "guild")
assert(recipients:Label(Addon.db.contacts[1]) == "Saved Friend")
assert(recipients:Label({ address = "Saved Friend-Old Realm" }) == "Saved Friend")
assert(recipients:Label({ address = "Saved Friend", label = "Alias" }) == "Alias")
assert(recipients:FindContact("Saved Friend") and recipients:GetFaction("Saved Friend") == "Horde")
assert(Addon.db.sendRecipientDisabled["saved friend"] and Addon.db.quickRecipients[1].address == "Saved Friend")
assert(recipients:Key("Ab C") ~= recipients:Key("A Bc"), "the space between names is significant")

local app = { clientProgram = "App", isOnline = true }
local title = { gameAccountID = 100, characterName = "Title Friend", clientProgram = "WoW", wowProjectID = 18, isOnline = true, factionName = "Alliance" }
local function BattleCharacter(name, faction, ruleset, sameRegion)
    return { characterName = name, clientProgram = "WoW", wowProjectID = 18, isOnline = true, factionName = faction,
        richPresence = "Forever - " .. ruleset .. " - Stormwind", isInCurrentRegion = sameRegion }
end
local bnet = BattleCharacter("Battle Friend", "Alliance", "Normal", true)
local bnetAlt = BattleCharacter("Battle Other", "Alliance", "Normal", true)
local crossRuleset = BattleCharacter("PvP Friend", "Alliance", "PvP", true)
local crossFaction = BattleCharacter("Horde Friend", "Horde", "Normal", true)
local foreign = BattleCharacter("Foreign Friend", "Alliance", "Normal", false)
local unknown = BattleCharacter("Unknown Friend", "Alliance", "Normal", nil)
local otherClient = { characterName = "Other Client", clientProgram = "WoW", wowProjectID = 1, isOnline = true }
local roster = {
    { bnetAccountID = 25, isFriend = true, friendLevel = 3, gameAccountInfo = title, games = { title, app } },
    { bnetAccountID = 31, isFriend = true, friendLevel = 1, battleTag = "Buddy#1234", gameAccountInfo = app,
        games = { app, otherClient, bnet, bnetAlt, crossRuleset, crossFaction, foreign, unknown } },
    { bnetAccountID = 47, isFriend = true, friendLevel = 3, accountName = "Custom Alias", gameAccountInfo = app, games = {} },
}
local declaredCount, connected
function BNGetNumFriends() return declaredCount or #roster end
function BNConnected() return connected ~= false end
C_FriendList = { ShowFriends = function() error("Legacy request should not run when Title friends are enabled") end }
C_BattleNet = {
    AreTitleFriendsEnabled = function() return true end,
    GetFriendAccountInfo = function(index) return roster[index] end,
    GetFriendNumGameAccounts = function(index) return #roster[index].games end,
    GetFriendGameAccountInfo = function(index, slot) return roster[index].games[slot] end,
    GetDefaultTitleWhisperTarget = function(id) return ({ [25] = "Title Friend", [47] = "Offline Direct" })[id] end,
    IsGameAccountOnSameRealm = function() error("sameRealm must not be used for ruleset admission") end,
}
recipients:CommitFriends(current, { "PvP Friend" }, true)
recipients:CommitFriends({ id = "other", realm = "Other" }, { "Old Snapshot" }, true)
assert(#recipients:Candidates("friends") == 0 and #recipients:Candidates("accountFriends") == 0)
recipients:CommitFriends(current, { "PvP Friend" }, true, { ["PvP Friend"] = "bnet" })
assert(#recipients:Candidates("friends") == 0)
recipients:RequestFriends(true)
recipients:OnEvent("BN_FRIEND_LIST_SIZE_CHANGED")
local function Candidate(name)
    local key = recipients:Key(name)
    for _, entry in ipairs(recipients:Candidates("friends")) do if entry.key == key then return entry end end
end
assert(#recipients:Candidates("friends") == 4)
assert(Candidate("Title Friend").friendSource == "title" and Candidate("Offline Direct").friendSource == "title")
assert(Candidate("Battle Friend").friendSource == "bnet" and Candidate("Battle Other").friendSource == "bnet")
assert(not Candidate("Custom Alias") and not Candidate("PvP Friend") and not Candidate("Horde Friend")
    and not Candidate("Foreign Friend") and not Candidate("Unknown Friend") and not Candidate("Other Client"))
assert(#recipients:Query("friends", "Title Friend", "Old Realm") == 1, "Forever ignores stale realm filters")
assert(recipients:CanRuleSend("Title Friend") and select(2, recipients:GetFaction("Title Friend")) == "friend")
assert(recipients:GetFaction("TitleFriend") == nil and recipients:GetFaction("Title Friend-Old Realm") == "Alliance")
assert(recipients:CanRuleSend("PvP Friend") == nil and recipients:CanRuleSend("Battle Friend"))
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
assert(Addon.Compose:NativeRecipient(Candidate("Title Friend").address) == "Title Friend")

local titleAccount = roster[1]
local alt = { characterName = "Another Toon", clientProgram = "WoW", wowProjectID = 18, isOnline = false, factionName = "Alliance" }
titleAccount.gameAccountInfo, titleAccount.games = app, { app, alt }
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(not Candidate("Another Toon") and Candidate("Title Friend"))
alt.isOnline = true
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(Candidate("Another Toon") and Candidate("Title Friend"))
assert(recipients:SetShortcut(2, "Another Toon") and recipients:SaveContact("Another Toon"))
recipients:OnEvent("BN_DISCONNECTED")
assert(#recipients:Candidates("friends") == 0 and recipients:GetFaction("Another Toon") == nil)
assert(Addon.db.quickRecipients[2].address == "Another Toon" and #recipients:Query("contacts", "Another Toon") == 1)

titleAccount.gameAccountInfo, titleAccount.games = app, { app }
local battleAccount = roster[2]
battleAccount.gameAccountInfo, battleAccount.games, battleAccount.bnetAccountID = app, { app }, 101
roster[1], roster[2] = battleAccount, titleAccount
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(Candidate("Title Friend") and not Candidate("Another Toon"))
assert(Candidate("Battle Friend") and Candidate("Battle Other"), "saved characters survive lobby, reordering, and changed session IDs")
assert(recipients:CanRuleSend("Title Friend") == nil)

rules[Enum.GameRule.PvPRuleset] = true
recipients:OnEvent("PLAYER_ENTERING_WORLD")
assert(not Candidate("Battle Friend") and Candidate("PvP Friend"))
rules[Enum.GameRule.PvPRuleset] = nil
current.faction = "Horde"
recipients:OnEvent("PLAYER_ENTERING_WORLD")
assert(not Candidate("Battle Friend") and Candidate("Horde Friend"))
current.faction = "Alliance"

local prior = Addon.db.friendsByCharacter.current
titleAccount.gameAccountInfo, titleAccount.games = title, { title }
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(Candidate("Title Friend") and Candidate("Battle Friend"))
declaredCount = 4
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(Addon.db.friendsByCharacter.current == prior and #recipients:Candidates("friends") == 0)
assert(Addon.db.foreverBattleNetCharacters["buddy#1234"], "partial reads cannot erase saved evidence")
declaredCount = nil
connected = false
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(not Candidate("Battle Friend") and Addon.db.foreverBattleNetCharacters["buddy#1234"])
connected = true
table.remove(roster, 1)
recipients:OnEvent("BN_FRIEND_INFO_CHANGED")
assert(not Candidate("Battle Friend") and not Addon.db.foreverBattleNetCharacters["buddy#1234"])
table.remove(roster, 2)
table.remove(roster, 1)
recipients:OnEvent("BN_FRIEND_LIST_SIZE_CHANGED")
assert(#recipients:Candidates("friends") == 0)
assert(not Addon.db.friendsByCharacter.current.bnetAccountID)
C_BattleNet.AreTitleFriendsEnabled = function() return false end
recipients:RequestFriends(true)
assert(#recipients:Candidates("friends") == 0, "unavailable Title lists must not restore a historical roster")
print("PASS: Forever direct offline friends, online-only Title alts, cached compatible Battle.net characters, partial reads and saved addresses")
