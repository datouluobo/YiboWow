-- Real Core runtime + Currency modules; frame measurements are simulated.
local checks = 0
local function check(value, message) checks = checks + 1; assert(value, message) end
local nodes, methods = {}, {}
local Node
function methods:SetScript(event, callback) self.scripts[event] = callback end
function methods:GetScript(event) return self.scripts[event] end
function methods:HookScript(event, callback) local previous = self.scripts[event]; self.scripts[event] = function(...) if previous then previous(...) end; callback(...) end end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:SetWidth(w) self.width = w end
function methods:SetHeight(h) self.height = h end
function methods:GetWidth() return self.width or 800 end
function methods:GetHeight() return self.height or 600 end
function methods:SetPoint(...) self.point = { ... } end
function methods:ClearAllPoints() self.point = nil end
-- Core's shell compares the current anchor before re-anchoring the window.
function methods:GetPoint() if self.point then return unpack(self.point) end end
function methods:GetParent() return self.parent end
function methods:SetText(value) self.text = tostring(value or "") end
function methods:GetText() return self.text or "" end
function methods:SetFont(path, size) self.fontSize = size end
function methods:GetFont() return "fixture", self.fontSize or 12, "" end
function methods:GetStringWidth() return #(self.text or "") * (self.fontSize or 12) * 0.5 end
function methods:GetStringHeight() return self.fontSize or 12 end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:SetShown(value) self.shown = value end
function methods:IsShown() return self.shown == true end
function methods:IsVisible() return self.shown == true end
function methods:GetFrameLevel() return 1 end
function methods:GetEffectiveScale() return 1 end
function methods:CreateFontString() return Node(self) end
function methods:CreateTexture() return Node(self) end
Node = function(parent)
    local node = setmetatable({ parent = parent, scripts = {}, shown = true }, { __index = function(_, key)
        if methods[key] then return methods[key] end
        if key:match("^Set") or key:match("^Register") or key:match("^Enable") or key:match("^Bind") or key:match("^Refresh") then return function() end end
    end })
    nodes[#nodes + 1] = node; return node
end
CreateFrame = function(_, _, parent) return Node(parent) end
UIParent = Node(); UIParent:SetSize(1920, 1080)
GetServerTime = function() return 1792022400 end
GetLocale = function() return arg[1] or "zhCN" end
GetRealmName = function() return "Realm" end
UnitGUID = function() return "A-Realm" end
BreakUpLargeNumbers = tostring
STANDARD_TEXT_FONT = "fixture"
RAID_CLASS_COLORS = { MAGE = { r = 0.4, g = 0.8, b = 1 } }
GameTooltip = Node()
function GameTooltip:ClearLines() self.lines = {} end
function GameTooltip:AddLine(text) self.lines[#self.lines + 1] = text end
function GameTooltip:AddDoubleLine(left, right) self.lines[#self.lines + 1] = left .. " " .. right end
dofile("YiboCore/Bootstrap.lua")
dofile("YiboCore/Util/Defaults.lua")
dofile("YiboCore/Runtime/Capabilities.lua")
dofile("YiboCore/Runtime/Locale.lua")
dofile("YiboCore/Locales/zhCN.lua")
dofile("YiboCore/Locales/enUS.lua")
dofile("YiboCore/Runtime/Events.lua")
dofile("YiboCore/Runtime/Registry.lua")
dofile("YiboCore/Runtime/SettingsRegistry.lua")
dofile("YiboCore/Runtime/Contracts.lua")
dofile("YiboCore/Runtime/EntryConfig.lua")
dofile("YiboCore/Util/CharacterSort.lua")
-- Same relative order as the TOCs: AccountView resolves page order through
-- Core.CharacterOrder (character-order:1) and level filters through LevelFilter.
dofile("YiboCore/Util/LevelFilter.lua")
dofile("YiboCore/Util/CharacterOrder.lua")
local Core = YiboCore
local currentCoreAPI = Core.API_VERSION
Core.Print = function() end
Core.Client = {
    ReadGUID = function() return UnitGUID("player"), "known" end,
    ReadNameRealm = function() return { name = "Original", realm = "Realm" } end,
    ReadCharacter = function() return { guid = UnitGUID("player"), name = "Original", realm = "Realm", class = "MAGE" } end,
    ReadPhysicalScreenSize = function() return nil, nil, "unavailable" end,
}
local characters = { { id = "A-Realm", name = "Original", realm = "Realm", class = "MAGE" }, { id = "B-Other", name = "Other", realm = "Other", class = "MAGE" } }
local db = { settings = {}, characters = { byID = {}, aliases = {}, seenOrder = {} }, characterDisplay = { ["A-Realm"] = { shortName = "Short" } } }
for _, character in ipairs(characters) do db.characters.byID[character.id] = character end
Core.Database = { GetDB = function() return db end }
db.settings.language = arg[2] or "auto"
Core.Locale:Initialize()
dofile("YiboCore/Data/Characters.lua")
dofile("YiboCore/Data/CharacterCleanup.lua")
dofile("YiboCore/Runtime/ArchiveFields.lua")
dofile("YiboCore/UI/Theme.lua")
dofile("YiboCore/UI/Input.lua")
Core.UITheme.CreateScrollFrame = function(_, parent) return Node(parent) end
dofile("YiboCore/UI/AccountView.lua")
Core._private.initialized = true
Core.RegisterAddon = function(self, name, metadata) return self.Registry:Register(name, metadata) end
Core.ClaimResource = function(self, kind, id, owner) return self.Registry:ClaimResource(kind, id, owner) end
Core.CreateItemPicker = function() end
Core.ItemResolver = {}
Core.ItemConfirmation = { Show = function() end }
local entryDefinition
Core.Entry = { RegisterBusinessEntry = function(_, _, definition) entryDefinition = definition; return definition end }
local snapshots = {}
for _, character in ipairs(characters) do snapshots[character.id] = { state = "known", updatedAt = 1000,
    data = { money = 10000, currencyState = "known", currencies = { [392] = { quantity = 42 } } } } end
Core.DataDomains = { Get = function(_, id, domain) return domain == "economy" and snapshots[id] or nil end, GetDefinitions = function() return {} end }
for name, version in pairs({ localization = 1, ["account-entry"] = 2, ["account-preview-field-groups"] = 1, ["settings-workbench"] = 2,
    ["data-domains"] = 1, ["basic-input"] = 1, ["item-resolver"] = 1, ["item-picker"] = 1 }) do Core.Capabilities:Register(name, version) end
YiboCurrencyDB = { version = 3, settings = { visible = { ["currency:392"] = false }, monitored = { money = true, ["currency:392"] = false }, customItems = {} } }
WOW_PROJECT_ID, WOW_PROJECT_MISTS_CLASSIC = 19, 19
dofile("YiboCurrency/Mists/Bootstrap.lua")
dofile("YiboCurrency/Locales/zhCN.lua")
dofile("YiboCurrency/Locales/enUS.lua")
dofile("YiboCurrency/Common/Catalog.lua")
dofile("YiboCurrency/Common/GoldChanges.lua")
dofile("YiboCurrency/Mists/Catalog.lua")
dofile("YiboCurrency/Store.lua")
dofile("YiboCurrency/Migration.lua")
dofile("YiboCurrency/Scanner.lua")
dofile("YiboCurrency/ArchiveProvider.lua")
dofile("YiboCurrency/Mists/Data.lua")
dofile("YiboCurrency/VaultIntegration.lua")
dofile("YiboCurrency/Common/Projection.lua")
dofile("YiboCurrency/Common/AccountPage.lua")
dofile("YiboCurrency/Common/GoalTargets.lua")
dofile("YiboCurrency/CoreIntegration.lua")
GetMoney = function() return 10000 end
C_CurrencyInfo = { GetCurrencyInfo = function(id) if id == 392 then return { name = "Honor", quantity = 42 } end end }
local Addon, view = YiboCurrency, Core.AccountView
local settings = Addon:GetSettings()
check(settings.previewColumns.money == true and settings.previewColumns["currency:392"] == false, "legacy monitored selection imports once with explicit false")
settings.previewColumns.money = false; Addon:EnsureDB()
check(not settings.previewColumns.money and settings.monitored.money, "repeated DB setup never reimports stale preferences")
-- Fail before registration, both for old API and missing capability/method.
Core.API_VERSION = 12
check(not Addon.CoreIntegration:Initialize() and not Core.Registry:Get(Addon.NAME), "old Core stops before registration")
Core.API_VERSION = 13
local originalHas = Core.HasCapability
Core.HasCapability = function(self, name, version) if name == "settings-workbench" then return false end; return originalHas(self, name, version) end
check(not Addon.CoreIntegration:Initialize() and not Core.Registry:Get(Addon.NAME), "missing workbench capability stops initialization")
Core.HasCapability = function(self, name, version) if name == "account-surface-budget" then return version <= 1 end; return originalHas(self, name, version) end
check(not Addon.CoreIntegration:Initialize() and not Core.Registry:Get(Addon.NAME), "old scroll budget stops before registration")
Core.HasCapability = originalHas
local originalFormat = Core.Characters.FormatName; Core.Characters.FormatName = nil
check(not Addon.CoreIntegration:Initialize(), "missing actual method stops initialization")
Core.Characters.FormatName = originalFormat
settings.hoverTranspose = true
view:SetFieldVisible("currency", "money", false)
check(Addon.CoreIntegration:Initialize(), "API13 core initializes without Vault or optional goal actions")
check(not Addon.GoalTargets.ref, "missing goal actions disable only the enhancement")
local onScan = Addon.Scanner.frame:GetScript("OnEvent")
onScan(nil, "PLAYER_ENTERING_WORLD", true, false)
GetMoney = function() return 10001 end
onScan(nil, "PLAYER_MONEY")
check(Addon.GoldChanges:Values(characters[1].id, 10001) == 1, "Mists scanner records one copper")
onScan(nil, "PLAYER_ENTERING_WORLD", false, true)
check(Addon.GoldChanges:Values(characters[1].id, 10001) == 1, "Mists reload retains login baseline")
local unstable = 0
GetMoney = function() unstable = unstable + 1; return unstable end
onScan(nil, "PLAYER_MONEY")
check(Addon.Store:Get(characters[1].id, "native").data.moneyState == "error" and Addon.GoldChanges.live.balance == 10001,
    "mismatched Mists reads neither confirm a balance nor replace the last valid sample")
GetMoney = function() return 10000 end
onScan(nil, "PLAYER_MONEY")
check(Core.Registry:Get(Addon.NAME).requiredAPI == 13, "registered version gate is API13")
check(not entryDefinition.defaultChannels.minimap and not entryDefinition.defaultChannels.broker and not entryDefinition.defaultChannels.builtinBar, "all three entry channels default off")
local page = view._pages.currency
check(view:GetPageViewMode(page.id, page.viewModes) == "character-rows" and not settings.hoverTranspose,
    "legacy hover orientation migrates into Core on registration")
check(#view:GetFieldDefinitions("currency") == 0 and #view:GetFieldDefinitions("currency", true) > 0,
    "Currency publishes its catalog order without transferring its visibility settings")
check(settings.visible.money == false and Addon:IsVisible({ id = "money" }) and not Addon:IsVisible({ id = "currency:392" }),
    "pinned gold overrides only the legacy main gold preference")
check(not Addon:SetCurrencyDisplay("money", "main", false) and not settings.previewColumns.money,
    "main gold cannot be hidden and does not enable hover")
check(Addon:SetCurrencyDisplay("money", "main", true) and Addon:SetCurrencyDisplay("currency:392", "main", true), "Currency owns the imported choices")
Addon:MigrateCatalogVisibility()
check(Addon:IsVisible({ id = "money" }), "Repeated migration does not restore stale Core choices")
check(Addon:SetCurrencyDisplay("money", "hover", true) and not Addon:SetCurrencyDisplay("invalid", "hover", true), "preview setter validates stable catalog IDs")
local before = #Addon:GetCatalog()
GetItemInfo = function(id) return "Custom " .. id end
check(Addon:AddCustomItem(123), "custom token can be added")
check(#Addon:GetCatalog() == before + 1, "newly added token becomes available without reload")
Addon:SetCurrencyDisplay("item:123", "hover", true)
Addon:SetCurrencyDisplay("item:123", "main", false)
check(Addon:RemoveCustomItem(123) and settings.previewColumns["item:123"] == nil and settings.visible["item:123"] == nil,
    "removal clears both preferences")
check(#Addon:GetCatalog() == before, "removed token disappears from the catalog")
-- Static consumers retain their existing visibility behavior.
check(view:RegisterPage(Addon.NAME, { id = "static-test", title = "Static", Create = function() end, Refresh = function() end,
    fields = { { id = "one", title = "One" }, { id = "two", title = "Two", defaultVisible = false } } }), "static page registration stays compatible")
check(#view:GetVisibleFields("static-test") == 1, "static field defaults stay compatible")
local bad = { id = "bad-fields", title = "Bad", Create = function() end, Refresh = function() end,
    GetFieldDefinitions = function() return { { id = "same", title = "One" }, { id = "same", title = "Two" } } end }
check(view:RegisterPage(Addon.NAME, bad), "dynamic callback registers without evaluating business state early")
local invalid, code = view:GetFieldDefinitions("bad-fields")
check(#invalid == 0 and code == "invalid-field-definitions", "duplicate dynamic IDs fail safely")
view._pages["bad-fields"].GetFieldDefinitions = function() error("bad provider") end
invalid, code = view:GetFieldDefinitions("bad-fields")
check(#invalid == 0 and code == "field-definitions-error", "callback exceptions do not escape into shared UI")
-- Same matrix renderer, shared values and totals for main and hover.
local parent = Node(UIParent); parent:SetSize(1400, 600); Addon:CreateCurrencyPage(parent)
local context = { characters = characters, scope = "all", preview = false, surfaceAvailableWidth = 1400 }
Addon:RefreshCurrencyPage(parent, context)
check(parent.currencyHeaders[3].label:GetText() == "Short", "shared header honors Core short names")
local mainTotal = parent.currencyRows[1].cells[2]:GetText()
context = { characters = characters, scope = "all", preview = true, surfaceAvailableWidth = 1400 }
Addon:RefreshCurrencyPage(parent, context)
check(parent.currencyHeaders[3].label:GetText() == "Short" and parent.currencyRows[1].cells[2]:GetText() == mainTotal, "hover shares main orientation, names and totals")
check(parent.currencyRows[1].entry.id == "money" and not parent.currencyRows[2]:IsShown(), "hover displays selected currencies only")
local narrow = Addon:GetCurrencySurfaceMetrics({ characters = characters, scope = "all", preview = false })
check(narrow.naturalContentWidth > narrow.minContentWidth, "all characters participate in natural width before paging")
local only = Addon:GetCurrencySurfaceMetrics({ characters = { characters[1] }, scope = "all", preview = false })
check(only.naturalContentWidth < narrow.naturalContentWidth, "natural width scales with the complete eligible roster")
local money = { source = "money" }
local english = Core.Locale:GetLanguage() == "en"
check(Addon:FormatCompact({ quantity = 294000 }) == (english and "294k" or "29.4万"), "compact count uses correct locale units")
check(Addon:FormatCompact({ quantity = 2940000000 }, money) == (english and "294k" or "29.4万"), "gold converts copper before formatting")
check(#Core.Locale:GetMissingEnglish("YiboCurrency") == 0, "all owner resources have English")
local language = Core.Locale:GetLanguage()
Core.Locale:SetPreference(language == "en" and "zh" or "en")
check(Core.Locale:GetLanguage() == language and Core.Locale:IsReloadPending(), "manual language preference takes effect on reload only")
-- Goal provider uses the same native balance when optional capabilities exist.
Core.BusinessItemActions = { Bind = function() end, Handle = function() return false end,
    Unbind = function() end, GestureLabel = function() return "Ctrl+Left" end }
Core.Capabilities:Register("business-item-actions", 1)
check(Addon.GoalTargets:Initialize(), "compatible target actions enable the optional goal provider")
local goal = { id = "goal-1", intent = { objectID = "currency:392", conditions = { quantity = 40, mode = "maintain" }, scope = { characterID = "A-Realm" } } }
local result = Addon.GoalTargets:Evaluate({ goals = { goal } })
check(result.evaluations[goal.id].task.state == "completed", "goal provider consumes the same currency quantity")
Addon.Store.db.characters["A-Realm"].native.state = "stale"
result = Addon.GoalTargets:Evaluate({ goals = { goal } })
check(result.evaluations[goal.id].task.readiness == "unknown", "stale currency snapshot cannot satisfy a goal")
local staleGold = { quantity = 12340000 }
local staleText, staleKind = Addon:FormatCell(staleGold, "historical", money)
check(staleText == Addon:FormatCompact(staleGold, money) and staleKind == "bank",
    "historical gold drops the tilde and keeps its muted state")
local goldTotal = { quantity = staleGold.quantity, bankPending = true, missing = 0, complete = false }
check(Addon:FormatProjectionTotal(goldTotal, money) == staleText, "historical gold total drops the tilde")
goldTotal.missing = 1
check(Addon:FormatProjectionTotal(goldTotal, money) == staleText .. "?", "gold total still indicates a missing character balance")
local currencyText, currencyKind = Addon:FormatCell({ quantity = 42 }, "historical", { source = "currency" })
check(currencyText == "42" and currencyKind == "bank", "historical currencies show a bare muted value")
check(Addon:FormatFullCell({ quantity = 42 }, "bank", { source = "item" }) == "42",
    "incomplete source stays a bare value in the full cell formatter")
Addon.Store.db.characters["A-Realm"].native.state = "known"
-- Idempotent integration must not create duplicate pages or subscriptions.
local count = #view._pageOrder
check(Addon.CoreIntegration:Initialize() and #view._pageOrder == count, "initialization is idempotent")
-- Layout regression: a complete 13-character roster fits before pagination.
check(page.autoFitWidth == true, "main page expands instead of keeping an undersized saved width")
local roster = {}
for i = 1, 13 do roster[i] = { id = "R" .. i, name = "R" .. i, realm = "Realm", class = "MAGE" } end
local pageInfo
local updatePager = view.UpdateColumnPager
view.UpdateColumnPager = function(_, _, _, _, info) pageInfo = info end
Addon:RefreshCurrencyPage(parent, { characters = roster, scope = "all", preview = false, surfaceAvailableWidth = 1100 })
check(pageInfo.pages == 1 and pageInfo.last == 13, "all 13 characters fit the compact main matrix")
local visibleHeaders = 0
for _, header in ipairs(parent.currencyHeaders) do if header:IsShown() then visibleHeaders = visibleHeaders + 1 end end
check(visibleHeaders == 15 and parent.currencyBody:GetWidth() <= 1100, "complete main matrix stays inside available width")
Addon:RefreshCurrencyPage(parent, { characters = roster, scope = "all", preview = false, surfaceAvailableWidth = 360 })
check(pageInfo.pages > 1, "only real screen overflow retains Core safety pagination")
settings.previewColumns["currency:392"] = true
local function HoverContext()
    local context = view:BuildContext(page, { preview = true, fieldOverrides = nil })
    context.characters, context.surfaceAvailableWidth = characters, 1400
    return context
end
local previewContext = HoverContext()
local moneyEntry = Addon:GetDisplayCatalog(true)[1]
local normalTotal = Addon:ProjectionTotal(Addon:GetCurrencyProjection(previewContext, characters, Addon:GetDisplayCatalog(true)), characters, moneyEntry)
Addon:RefreshCurrencyPage(parent, previewContext)
check(parent.currencyRows[1].entry.kind == "total" and parent.currencyRows[2].entry.character.id == characters[1].id, "transposed hover has total then character rows")
check(parent.currencyRows[1].cells[2]:GetText():find(Addon:FormatCompact({ quantity = normalTotal.quantity }, moneyEntry), 1, true), "transposed total uses the same full-roster projection")
local transposedValue, transposedState = Addon:ProjectionValue(parent.currencyRows[2].projection, characters[1], moneyEntry)
check(parent.currencyRows[2].cells[2]:GetText() == Addon:FormatLimitCell(transposedValue, transposedState, moneyEntry, Addon.FormatCell), "transposed value agrees with source snapshot")
local transposedMetrics = Addon:GetCurrencySurfaceMetrics(previewContext)
check(transposedMetrics.naturalContentHeight >= (#characters + 1) * Core.UITheme.Table.rowHeight, "hover sizing measures every transposed row")
local fields = view:GetFieldDefinitions(page.id, true)
check(view:MoveField(page.id, fields, fields, "currency:392", "money", false), "save a new currency order")
local reordered = HoverContext()
Addon:RefreshCurrencyPage(parent, reordered)
local firstCurrency = Addon:GetCatalogEntry("currency:392")
local expectedTotal = Addon:ProjectionTotal(parent.currencyRows[1].projection, characters, firstCurrency)
check(parent.currencyRows[1].cells[2]:GetText():find(Addon:FormatCompact({ quantity = expectedTotal.quantity }, firstCurrency), 1, true),
    "transposed hover reorders currency columns and totals together")
local reorderedMain = view:BuildContext(page)
reorderedMain.characters, reorderedMain.surfaceAvailableWidth = characters, 1400
Addon:RefreshCurrencyPage(parent, reorderedMain)
check(parent.currencyRows[1].entry.id == "money" and parent.currencyRows[2].entry.id == "currency:392",
    "only main pins gold ahead of the saved order")
do
    local visible, custom, preview = settings.visible, settings.customItems, settings.previewColumns
    local orders = view:GetSettings().fieldOrders
    settings.previewColumns = { money = false, ["currency:392"] = true }
    settings.visible = {}
    for _, entry in ipairs(Addon:GetCatalog()) do settings.visible[entry.id] = false end
    settings.visible["currency:392"] = true
    for _, withCustom in ipairs({ false, true }) do
        settings.customItems = withCustom and { { itemID = 123, title = "Custom" } } or {}
        orders.currency = { "item:123", "currency:392", "money", "money" }
        Addon:EnsureDB(); Addon:MigrateCatalogVisibility()
        local main = view:BuildContext(page)
        main.characters, main.surfaceAvailableWidth = characters, 1400
        Addon:RefreshCurrencyPage(parent, main)
        local ids = {}
        for _, row in ipairs(parent.currencyRows) do if row:IsShown() then ids[#ids + 1] = row.entry.id end end
        check(table.concat(ids, ",") == (withCustom and "money,item:123,currency:392" or "money,currency:392"),
            "legacy built-in and custom lists render exactly one gold row and keep remaining order")
        parent.currencyRows[1].goalHits[3].scripts.OnEnter()
        check(GameTooltip.lines[5]:find(Addon:T("FOREVER.SESSION_TITLE"), 1, true), "legacy first cell exposes login change")
        check(#Addon:GetDisplayCatalog(true) == 1 and Addon:GetDisplayCatalog(true)[1].id == "currency:392"
            and settings.visible.money == false and orders.currency[1] == "item:123", "saved choices remain intact")
    end
    settings.visible, settings.customItems, settings.previewColumns = visible, custom, preview
end
view:ResetFieldOrder(page.id)
Addon:RefreshCurrencyPage(parent, { characters = characters, scope = "all", preview = false, surfaceAvailableWidth = 1400 })
check(parent.currencyRows[1].entry.id == "money", "hover transpose never transposes the main window")
check(view:SetPageViewMode(page.id, "currency-rows"), "Core restores normal hover")
Addon:RefreshCurrencyPage(parent, HoverContext())
check(parent.currencyRows[1].entry.id == "money" and parent.currencyHeaders[3]:IsShown(), "switching transpose off restores pooled matrix frames")
-- The compact shell leaves room for the actual scrollbar and pages the remaining columns.
local originalCatalog, originalColumnWidth = Addon.Catalog, Core.UITheme.GetCharacterMatrixColumnWidth
Addon.Catalog = {}
for i = 1, 54 do Addon.Catalog[i] = { id = "test:" .. i, source = "money", title = "Gold " .. i } end
Core.UITheme.GetCharacterMatrixColumnWidth = function() return 52 end
local naturalContext = { characters = roster, scope = "all", preview = false }
local originalCreate = view.CreateFrame
local shell = Node(UIParent); shell:SetSize(760, 640)
shell.GetPoint = function() return "TOPLEFT", UIParent, "TOPLEFT", 16, -80 end
shell.nav = Node(shell)
view.CreateFrame = function() return shell end
view:ApplyPageSize(page, naturalContext)
local completeWidth = naturalContext.surfaceAvailableWidth
view.CreateFrame = originalCreate
Addon:RefreshCurrencyPage(parent, naturalContext)
check(shell:GetWidth() == 800 and shell:GetHeight() == 544 and pageInfo.pages > 1 and pageInfo.total == 13,
    "the complete roster is paged inside the fixed shell")
check(parent.currencyBody:GetWidth() <= completeWidth - Core.UITheme.Geometry.scrollbarGutter, "natural matrix leaves the scrollbar outside data columns")
Addon.Catalog, Core.UITheme.GetCharacterMatrixColumnWidth = originalCatalog, originalColumnWidth
Addon:RefreshCurrencyPage(parent, { characters = characters, scope = "all", preview = false, surfaceAvailableWidth = 1400 })
local tooltipRow = parent.currencyRows[1]
tooltipRow.scripts.OnEnter(tooltipRow)
check(#GameTooltip.lines == 3 and GameTooltip.lines[1] == tooltipRow.entry.title
    and GameTooltip.lines[3] == Addon:T("CURRENCY.MISSING_DATA_DBC7DE"),
    "row tooltip explains incomplete totals without a duplicate roster")
tooltipRow.goalHits[3].scripts.OnEnter()
check(GameTooltip.lines[4]:find("Short", 1, true) and not table.concat(GameTooltip.lines):find("Other", 1, true),
    "cell tooltip adds only the hovered character")
for index, key in ipairs({ "FOREVER.SESSION_TITLE", "GOLD.TODAY", "GOLD.YESTERDAY", "GOLD.WEEK", "GOLD.LAST_WEEK" }) do
    check(GameTooltip.lines[index + 4]:find(Addon:T(key), 1, true), "gold cell shows " .. key)
end
tooltipRow.goalHits[4].scripts.OnEnter()
check(GameTooltip.lines[5] == Addon:T("GOLD.OFFLINE") and not table.concat(GameTooltip.lines):find(Addon:T("FOREVER.SESSION_TITLE"), 1, true),
    "offline character has no active session or current period claims")
-- Exercise both display surfaces with the same built-in/custom row handlers.
local function FindRow(host, id)
    for _, row in ipairs(host.currencyRows) do if row:IsShown() and row.entry.id == id then return row end end
end
local function MainContext() return { characters = characters, scope = "all", preview = false, surfaceAvailableWidth = 1400 } end
local previousPreviewColumns = settings.previewColumns
settings.previewColumns = { money = true }
Addon:RefreshCurrencyPage(parent, HoverContext())
local goldCell = FindRow(parent, "money").cells[1]
check(goldCell:GetWidth() >= Core.UITheme:GetIconTextColumnWidth(16, Core.UITheme.Font.body,
    Addon:GetCatalogEntry("money").title, 4) - Core.UITheme.Table.cellPadding, "short labels keep a four-character column")

settings.previewColumns = { ["currency:738"] = true }
for _, context in ipairs({
    { characters = roster, scope = "all", preview = false, surfaceAvailableWidth = 620 },
    { characters = roster, scope = "all", preview = true, surfaceAvailableWidth = 620 },
}) do
    Addon:RefreshCurrencyPage(parent, context)
    local row = FindRow(parent, "currency:738")
    local cell, title = row.cells[1], row.entry.title
    check(cell:GetText():sub(-#title) == title, "Lesser Charm keeps its full name")
    check(cell:GetWidth() >= Core.UITheme:GetIconTextColumnWidth(16, Core.UITheme.Font.body, title, 4)
        - Core.UITheme.Table.cellPadding, "Lesser Charm keeps space for its full name and icon while characters paginate")
    check(parent.currencyBody:GetWidth() <= 620, "the matrix fits its viewport with full currency names")
end
check(view:SetPageViewMode(page.id, "character-rows"), "Core selects transposed hover")
Addon:RefreshCurrencyPage(parent, HoverContext())
local charmTitle = Addon:GetCatalogEntry("currency:738").title
local charmHeader = parent.currencyHeaders[2]
check(charmHeader.label:GetText():sub(-#charmTitle) == charmTitle
    and charmHeader:GetWidth() >= Core.UITheme:GetIconTextColumnWidth(16, Core.UITheme.Font.body, charmTitle, 4)
        - Core.UITheme.Table.cellPadding, "the transposed currency header also fits Lesser Charm")
check(view:SetPageViewMode(page.id, "currency-rows"), "Core restores normal hover")

settings.previewColumns = { ["currency:3350"] = true, ["currency:3414"] = true, ["currency:3416"] = true }
local stonePreview = HoverContext()
stonePreview.characters, stonePreview.surfaceAvailableWidth = roster, 700
Addon:RefreshCurrencyPage(parent, stonePreview)
for _, id in ipairs({ "currency:3350", "currency:3414", "currency:3416" }) do
    local row = FindRow(parent, id)
    local cell = row.cells[1]
    local shortTitle = row.entry.shortTitle
    check(cell:GetText():sub(-#shortTitle) == shortTitle, id .. " displays its distinct short name")
    check(cell:GetWidth() >= Core.UITheme:GetIconTextColumnWidth(16, Core.UITheme.Font.body, shortTitle) - Core.UITheme.Table.cellPadding,
        id .. " keeps room for its icon and full short name in a crowded hover")
    row.scripts.OnEnter(row)
    check(GameTooltip.lines[1] == row.entry.title, id .. " keeps its full tooltip name")
end
check(view:SetPageViewMode(page.id, "character-rows"), "Core selects transposed hover")
Addon:RefreshCurrencyPage(parent, HoverContext())
for _, index in ipairs({ 2, 3, 4 }) do
    local entry = Addon:GetDisplayCatalog(true)[index - 1]
    local text = parent.currencyHeaders[index].label:GetText()
    check(text:sub(-#entry.shortTitle) == entry.shortTitle, entry.id .. " uses its short name in transposed hover")
end
check(view:SetPageViewMode(page.id, "currency-rows"), "Core restores normal hover")
settings.previewColumns = previousPreviewColumns
check(Addon:AddCustomItem(123), "custom currency registers after frame pool was used by built-in currencies")
check(Addon.Store:Commit(characters[1].id, "carriedTokens", { items = { [123] = { carried = 7 } } }, "known"), "custom balance snapshot is valid")
Addon:RefreshCurrencyPage(parent, MainContext())
local customRow = FindRow(parent, "item:123")
check(customRow and not customRow.hoverToggle, "main window does not repeat the Core hover checkbox")
check(Addon:SetCurrencyDisplay("item:123", "hover", true), "Core can select the custom currency for hover")
Addon:RefreshCurrencyPage(parent, HoverContext())
customRow = FindRow(parent, "item:123")
check(customRow and customRow.cells[3]:GetText():find("7", 1, true), "hover uses the recorded custom balance")

-- Real settings rows and callbacks against real Core field storage.
local originalPicker = Core.CreateItemPicker
Core.CreateItemPicker = function(_, owner, config)
    local picker = Node(owner); picker.config = config; picker.input = Node(picker)
    function picker:Layout(width) self.layoutContentWidth = width - Core.UITheme.Space.md; return Core.UITheme.Size.standard end
    function picker:SetValue(value) self.input:SetText(value) end
    return picker
end
dofile("YiboCurrency/Common/Settings.lua")
local host, settingsContext = Node(UIParent), { notifyPageChanged = function() end }
host:SetWidth(1100)
settingsContext.refreshPanel = function() Addon:CreateSettingsPanel(host, settingsContext) end
settingsContext.refreshPage = settingsContext.refreshPanel
settingsContext.refreshPanel()
local panel = host.ycuSettings
check(panel.itemPicker:IsShown() and panel.rows[1].entry.id == "money", "business settings show the shared currency catalog")
check(panel.rows[1].main and panel.rows[1].hover and not panel.transpose, "catalog has both display controls")
panel.pendingCatalogID = "item:123"
settingsContext.refreshPanel()
panel.pendingCatalogID = nil
local custom
for _, row in ipairs(panel.rows) do if row:IsShown() and row.entry.id == "item:123" then custom = row end end
check(custom, "the same catalog contains custom items")
custom.scripts.OnClick()
check(panel.itemPicker.input:GetText() == "123", "catalog row still selects the item for removal")
for _, entry in ipairs(Addon:GetCatalog()) do
    local originalMain, originalHover = Addon:IsVisible(entry), Addon:IsMonitored(entry)
    for _, mainShown in ipairs({ false, true }) do
        for _, hoverShown in ipairs({ false, true }) do
            Addon:SetCurrencyDisplay(entry.id, "main", mainShown)
            check(Addon:SetCurrencyDisplay(entry.id, "hover", hoverShown), entry.id .. " hover choice can be stored")
            Addon:RefreshCurrencyPage(parent, MainContext())
            check((FindRow(parent, entry.id) ~= nil) == (entry.id == "money" or mainShown), entry.id .. " main rendering respects pinned gold and other choices")
            Addon:RefreshCurrencyPage(parent, HoverContext())
            check((FindRow(parent, entry.id) ~= nil) == hoverShown, entry.id .. " hover follows its own choice")
            check(Addon:IsMonitored(entry) == hoverShown, entry.id .. " stored hover choice survives main visibility")
        end
    end
    Addon:SetCurrencyDisplay(entry.id, "main", originalMain)
    Addon:SetCurrencyDisplay(entry.id, "hover", originalHover)
end
check(not Addon:RemoveCustomItem(43589) and Addon:GetCatalogEntry("item:43589"), "curated built-in item cannot be removed as a custom currency")
check(Addon:RemoveCustomItem(123) and not settings.previewColumns["item:123"], "catalog removal clears custom hover choice")
check(Addon.Store:Get(characters[1].id, "carriedTokens").data.items[123].carried == 7, "catalog removal preserves recorded inventory data")
check(not Addon:SetCurrencyDisplay("item:123", "hover", true) and not Addon:SetCurrencyDisplay("item:123", "main", true), "stale controls cannot recreate removed catalog selections")
Core.CreateItemPicker = originalPicker
view.UpdateColumnPager = updatePager
Core.API_VERSION = currentCoreAPI
print("API13Spec (" .. Core.Locale:GetLanguage() .. "): " .. checks .. " checks passed")
