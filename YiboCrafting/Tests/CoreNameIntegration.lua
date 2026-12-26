-- Run from the repository root with Lua 5.1.
WOW_PROJECT_MISTS_CLASSIC = 19
WOW_PROJECT_ID = WOW_PROJECT_MISTS_CLASSIC

local function Frame()
    return setmetatable({}, { __index = function(_, key)
        if key == "GetHeight" then return function() return 300 end end
        if key == "GetVerticalScroll" then return function() return 0 end end
        if key == "SetText" then return function(self, value) self.text = value end end
        if key == "Hide" then return function(self) self.hidden = true end end
        if key:match("^[A-Z]") then return function() end end
    end })
end

local login, printed, writes, registrations, requestedAPI
local api, capability = 15, true
local formatted = {}
local function FormatName(_, identity, options)
    formatted[#formatted + 1] = { identity = identity, options = options }
    return identity.name
end
local headerCalls = {}
function CreateFrame()
    local frame = Frame()
    frame.SetScript = function(_, event, callback) if event == "OnEvent" then login = callback end end
    return frame
end
GameTooltip = Frame()
local theme = {
    Colors = { text = {1,1,1}, muted = {1,1,1}, warning = {1,1,1}, panel = {0,0,0,1}, row = {0,0,0,1}, alternate = {0,0,0,1} },
    Space = { xs = 4, sm = 8, md = 16 },
    GetCharacterNameColor = function() return 1, 1, 1 end,
    GetMatrixInsets = function() return { top = 8, bottom = 8, left = 8, right = 8 } end,
    Font = { body = 16, assist = 14 }, Table = { rowHeight = 28, cellInset = 4, iconTextRasterTolerance = 1 },
    GetIconTextColumnWidth = function() return 225 end,
    GetCharacterMatrixColumnWidth = function() return 80 end,
    MeasureText = function() return 60 end,
    CreateText = function() return Frame() end,
    CreateBusinessTabs = function() return Frame() end,
    CreateMatrixHeader = function() return Frame() end,
    ApplyPixelBackdrop = function(_, frame) return frame end,
    ApplyPixelRule = function(_, texture) return texture end,
    GetPixelSize = function(_, _, pixels) return pixels or 1 end,
    SetPixelAnchor = function(_, _, anchor) if anchor then anchor() end end,
    SetCharacterHeader = function(_, header, character, context, options)
        headerCalls[#headerCalls + 1] = { header = header, character = character, context = context, options = options }
    end,
}
YiboCore = {
    UITheme = theme,
    CheckAPIVersion = function(_, required) requestedAPI = required; return api >= required end,
    HasCapability = function(_, name) return name ~= "character-name-format" or capability end,
    Characters = { FormatName = FormatName, DisplayName = FormatName, GetDisplayColor = function() return 1, 1, 1 end, Get = function() end,
        GetCurrentID = function() return "current" end, GetAllCached = function() return {} end },
    Client = { IsInCombat = function() return false end },
    DataDomains = { Get = function() return { state = "known", data = { professions = { { id = 202 } } } } end },
    ItemResolver = { GetInfo = function() return {} end, Parse = function() end, Request = function() end },
    RegisterAddon = function(_, _, info) registrations = registrations + 1; assert(info.requiredAPI == 15); return true end,
    Print = function(_, message) printed = message end,
    AccountView = {
        ShowPage = function() end,
        GetSettings = function() return { pages = {} } end,
        GetScrollSurfaceWidth = function(_, context, parent) return context.surfaceAvailableWidth or 600 end,
        GetColumnPageByWidth = function(_, _, _, characters) return characters, {} end,
        UpdateColumnPager = function() end,
    },
}
dofile("YiboCrafting/Namespace.lua")
dofile("YiboCrafting/Tests/LoadLocale.lua")
local readyCallbacks = {}
YiboCore.Contracts.Resolve = function() end
YiboCore.Contracts.Call = function() end
YiboCore.Contracts.Register = function() return {} end
YiboCore.Contracts.NotifyChanged = function() end
YiboCore.Events.Unregister = function() end
YiboCore.Events.Register = function(_, event, owner, callback) readyCallbacks[event] = function() return callback(owner) end end
YiboCrafting.Store = { Initialize = function() writes = writes + 1; return {} end,
    GetRecipeState = function() return "unknown" end }
YiboCrafting.AccountPage = { Register = function() return true end }
YiboCrafting.Collector = { Scan = function() end }
YiboCrafting.RecipeCatalog = { professions = {} }
dofile("YiboCrafting/Common/RecipeService.lua")
dofile("YiboCrafting/Common/MerchantRecipes.lua")
dofile("YiboCrafting/Common/MerchantRecipeDisplay.lua")
dofile("YiboCrafting/Mists/TeachingItems.lua")
dofile("YiboCrafting/Bootstrap.lua")
local function Reject()
    writes, registrations, printed = 0, 0, nil
    YiboCrafting.initialized = nil
    login(nil, "PLAYER_LOGIN")
    assert(not YiboCrafting.initialized and writes == 0 and registrations == 0)
    assert(printed and printed:find("API15", 1, true))
    assert(requestedAPI == 15)
end
api = 12; Reject()
-- pixel-line migration: an API13 Core is refused.
api = 13; Reject()
api = 14; Reject()
api = 15; capability = false; Reject()
capability = true; YiboCore.Characters.FormatName = nil; Reject()
YiboCore.Characters.FormatName = FormatName; theme.SetCharacterHeader = nil; Reject()
local createHeader = theme.CreateMatrixHeader
theme.CreateMatrixHeader = nil; Reject(); theme.CreateMatrixHeader = createHeader
local parse = YiboCore.ItemResolver.Parse
YiboCore.ItemResolver.Parse = nil; Reject(); YiboCore.ItemResolver.Parse = parse
theme.SetCharacterHeader = function(_, header, character, context, options)
    headerCalls[#headerCalls + 1] = { header = header, character = character, context = context, options = options }
end
writes, registrations = 0, 0
local wasReady = YiboCore.IsInitialized
YiboCore.IsInitialized = function() return false end
assert(YiboCrafting:Initialize() == nil and writes == 0, "Core readiness must precede business writes")
YiboCore.IsInitialized = wasReady
local hasCapability = YiboCore.HasCapability
for _, missing in ipairs({"localization","basic-input","item-resolver","character-display-name","character-identity","account-view","settings-workbench","characters","data-domains","events","fields",
    "account-entry","account-surface-budget","character-cleanup","business-services","business-providers","business-item-actions","pixel-line"}) do
    YiboCore.HasCapability = function(_, name) return name ~= missing end
    assert(YiboCrafting:Initialize() == nil and writes == 0, "missing capability must stop initialization: " .. missing)
end
YiboCore.HasCapability = hasCapability
readyCallbacks.CORE_READY()
assert(YiboCrafting.initialized and writes == 1 and registrations == 1, "late Core readiness initializes once")
assert(YiboCrafting:Initialize() and writes == 1 and registrations == 1)
assert(YiboCrafting:Initialize() and writes == 1 and registrations == 1)

dofile("YiboCrafting/Common/RecipeProduct.lua")
dofile("YiboCrafting/Common/RecipeMatrix.lua")
dofile("YiboCrafting/Mists/AccountPage.lua")
local page = YiboCrafting.AccountPage
local row = Frame()
row.icon, row.name, row.meta, row.cells = Frame(), Frame(), Frame(), {}
local panel = Frame()
panel.header = Frame(); panel.header.title = Frame(); panel.header.cells = {}
panel.scroll, panel.body, panel.rows, panel.empty = Frame(), Frame(), {row, row}, Frame()
local parent = { crafting = { matrix = panel, matrixWidth = 600, state = {}, footer = Frame() } }
local character = { id = "Player-1", name = "原名", realm = "服务器", class = "MAGE" }
local context = { scope = "all", characters = { character } }
local entries = { { key = "202:1", id = 1, professionID = 202, name = "配方" } }
page:RenderMatrix(parent, context, entries, {})
assert(#headerCalls == 1 and headerCalls[1].character == character and headerCalls[1].context == context)
assert(headerCalls[1].options.nameMode == "short")
local header = headerCalls[1].header
page:RenderMatrix(parent, { scope = "realm:服务器", characters = { character } }, entries, {})
assert(#headerCalls == 2 and headerCalls[2].header == header)
page:RenderMatrix(parent, { characters = {} }, entries, {})
assert(header.hidden)
local detail = Frame()
for _, key in ipairs({"title", "open", "icon", "iconHit", "name", "meta", "note", "characters", "body", "empty"}) do
    detail[key] = Frame()
end
detail.scroll, detail.rows = detail.characters, {row}
parent.crafting.detail, parent.crafting.detailWidth = detail, 360
page:RenderDetail(parent, context, entries[1], {})
assert(formatted[#formatted].identity.id == character.id)
assert(formatted[#formatted].options.nameMode == "short" and formatted[#formatted].options.realmMode == "omit")
page:RenderDetail(parent, { scope = "realm:服务器", characters = { character } }, entries[1], {})
assert(formatted[#formatted].options.realmMode == "omit")
print("CoreNameIntegration OK: API/capability/method rejection and visible upgrade hint, initialization idempotence, shared header reuse and filtering")
