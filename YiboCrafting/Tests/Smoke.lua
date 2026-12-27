local eventHandler, cleanupOwner, coreListener
WOW_PROJECT_MISTS_CLASSIC = 19
WOW_PROJECT_ID = WOW_PROJECT_MISTS_CLASSIC
local now, uptime = 1790500000, 0
local linked, shown = false, true
local rows = {
    { "材料", "header" },
    { "配方甲", "optimal", "|Hspell:1001|h[配方甲]|h" },
    { "配方乙", "trivial", "|Henchant:1002|h[配方乙]|h" },
}

function GetServerTime() return now end
function GetTime() return uptime end
function CreateFrame()
    return {
        RegisterEvent = function() end,
        SetScript = function(_, _, callback) eventHandler = callback end,
    }
end
TradeSkillFrame = { IsShown = function() return shown end }
function IsTradeSkillLinked() return linked end
function IsTradeSkillGuild() return false end
function GetTradeSkillLine() return "裁缝", 75, 75 end
function GetNumTradeSkills() return #rows end
function GetTradeSkillInfo(index) return rows[index][1], rows[index][2] end
function GetTradeSkillRecipeLink(index) return rows[index][3] end
function GetTradeSkillItemLink(index)
    if index == 2 then return "|Hitem:2001|h[成品甲]|h" end
    if index == 3 then return "|Hitem:2002|h[成品乙]|h" end
end
function GetItemInfo(itemID)
    if itemID == 2001 then return "成品甲" end
    if itemID == 2002 then return "成品乙" end
end
C_Item = { IsItemDataCachedByID = function(id) return id == 2001 or id == 2002 end }
C_Timer = { After = function(delay, callback)
    uptime = uptime + delay
    callback()
end }

local domain = { state = "known", data = { professions = { { id = 197, name = "裁缝" } } } }
YiboCore = {
    CheckAPIVersion = function() return true end,
    HasCapability = function() return true end,
    ItemResolver = { GetInfo = function(_, id) return {name=GetItemInfo(id)} end,
        Parse = function() end, Request = function() end },
    Client = { IsInCombat = function() return false end },
    Contracts = {
        Resolve = function() end, Call = function() end,
        Register = function() return {} end, NotifyChanged = function() end,
    },
    RegisterAddon = function() return true end,
    Characters = {
        DisplayName = function(_, character) return character.name end,
        GetDisplayColor = function() return 1, 1, 1 end,
        GetCurrentID = function() return "Player-test" end,
        GetAllCached = function() return {} end,
        Get = function() end,
        FormatName = function(_, identity) return identity.name end,
    },
    DataDomains = { Get = function() return domain end },
    CharacterCleanup = { RegisterOwner = function(_, _, owner) cleanupOwner = owner; return true end },
    Events = { Register = function(_, event, _, callback) if event == "CHARACTER_ID_CHANGED" then coreListener = callback end end,
        Unregister = function() end },
    UITheme = {
        Colors = { text = {}, muted = {}, warning = {} },
        Table = { rowHeight = 28 },
        GetCharacterMatrixColumnWidth = function() return 80 end,
        GetCharacterNameColor = function() return 1, 1, 1 end,
        CreateBusinessTabs = function() end,
        CreateMatrixHeader = function() end,
        SetCharacterHeader = function() end,
    },
    AccountView = {
        GetColumnPageByWidth = function() end,
        ShowPage = function() end,
        GetSettings = function() return { pages = {} } end,
        GetScrollSurfaceWidth = function(_, context, parent) return context.surfaceAvailableWidth or parent:GetWidth() end,
        RegisterPage = function(_, owner, definition)
            assert(owner == "YiboCrafting" and definition.id == "crafting")
            return definition
        end,
        NotifyPageChanged = function() end,
    },
    Entry = { RegisterBusinessEntry = function() return true end },
}

dofile("YiboCrafting/Namespace.lua")
dofile("YiboCrafting/Tests/LoadLocale.lua")
dofile("YiboCrafting/Store.lua")
dofile("YiboCrafting/Common/LegacyTradeSkill.lua")
dofile("YiboCrafting/Collector.lua")
dofile("YiboCrafting/Common/RecipeProduct.lua")
dofile("YiboCrafting/Common/RecipeMatrix.lua")
dofile("YiboCrafting/Common/RecipeService.lua")
dofile("YiboCrafting/Common/MerchantRecipes.lua")
dofile("YiboCrafting/Common/MerchantRecipeDisplay.lua")
dofile("YiboCrafting/Mists/TeachingItems.lua")
YiboCrafting.RecipeCatalog = { professions = {} }
dofile("YiboCrafting/Mists/AccountPage.lua")
dofile("YiboCrafting/Bootstrap.lua")
eventHandler(nil, "PLAYER_LOGIN")
assert(YiboCrafting.initialized and YiboCraftingDB.schemaVersion == 2)
eventHandler(nil, "TRADE_SKILL_SHOW")
local store = YiboCrafting.Store
assert(store:GetRecipeState("Player-test", 197, 1001) == "learned")
assert(store:GetRecipeState("Player-test", 197, 1002) == "learned")
assert(store:GetRecipeState("Player-test", 197, 1003) == "unknown")
assert(store:GetProfession("Player-test", 197).lastAttempt.state == "partial")

rows = { rows[1], rows[2] }
eventHandler(nil, "TRADE_SKILL_UPDATE")
assert(#store:GetKnownRecipeIDs("Player-test", 197) == 2)
assert(store:GetRecipeState("Player-test", 197, 1002) == "learned")
assert(store:GetProfession("Player-test", 197).lastAttempt.visibleRecipeCount == 1)

linked = true
eventHandler(nil, "TRADE_SKILL_UPDATE")
assert(#store:GetKnownRecipeIDs("Player-test", 197) == 2)
linked = false
shown = false
eventHandler(nil, "TRADE_SKILL_UPDATE")
assert(#store:GetKnownRecipeIDs("Player-test", 197) == 2)
shown = true

GetNumTradeSkills = function() error("client failure") end
eventHandler(nil, "TRADE_SKILL_UPDATE")
assert(store:GetProfession("Player-test", 197).lastAttempt.state == "error")
assert(#store:GetKnownRecipeIDs("Player-test", 197) == 2)

coreListener(nil, "Player-test", "Player-new")
assert(store:GetProfession("Player-test", 197) == nil)
assert(store:GetRecipeState("Player-new", 197, 1002) == "learned")
local snapshotContext = { characters = { { id = "Player-new", name = "测试角色" } } }
local entries, professionList = YiboCrafting.AccountPage:Snapshot(snapshotContext)
assert(#entries == 2 and #professionList == 1 and professionList[1].id == 197)
local visibleProfessions = YiboCrafting.AccountPage:ProfessionsForCharacter({ { id = 164 }, { id = 197 } }, "Player-new")
assert(#visibleProfessions == 1 and visibleProfessions[1].id == 197)
assert(#YiboCrafting.AccountPage:Filtered(entries, snapshotContext.characters, { character = "Player-new" }) == 2)
assert(#YiboCrafting.AccountPage:Filtered(entries, snapshotContext.characters, { search = "1002" }) == 1)
assert(#YiboCrafting.AccountPage:Filtered(entries, snapshotContext.characters, { search = "成品乙" }) == 1)
assert(#YiboCrafting.AccountPage:Filtered(entries, snapshotContext.characters, { status = "unknown" }) == 0)
local accountCatalog = YiboCrafting.AccountPage:Snapshot({ characters = {} })
assert(#accountCatalog == 2)
local _, changed = store:ApplyObservation('Player-new', 197, { 1001, 1002 }, 'test', 'partial')
assert(changed, 'error recovery changes the business state')
_, changed = store:ApplyObservation('Player-new', 197, { 1001, 1002 }, 'test', 'partial')
assert(not changed, 'identical scan is not a business change')
_, changed = store:ApplyObservation('Player-new', 197, { 1001, 1002 }, 'test', 'partial', { [1002] = 2003 })
assert(changed, 'changed output must refresh even with zero added recipes')
_, changed = store:ApplyObservation('Player-new', 197, { 1001, 1002 }, 'test', 'partial', nil, { [1002] = '新分类' })
assert(changed, 'changed category must refresh even with zero added recipes')
assert(cleanupOwner.Inspect({ id = "Player-new" }).hasData)
assert(cleanupOwner.Delete({ id = "Player-new" }))
assert(store:GetProfession("Player-new", 197) == nil)
print("YiboCrafting positive-cache smoke OK")
