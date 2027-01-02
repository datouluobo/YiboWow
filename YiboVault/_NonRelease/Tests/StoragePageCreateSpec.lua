local function Widget(frameType)
    local widget = { frameType = frameType }
    setmetatable(widget, { __index = function(_, key)
        if key:match("^[a-z]") then return nil end
        if key == "CreateTexture" or key == "CreateFontString" then return function() return Widget() end end
        if key == "SetFont" and frameType == "EditBox" then
            return function(_, _, _, flags)
                assert(type(flags) == "string", "EditBox:SetFont requires a flags argument")
            end
        end
        if key == "SetFont" then
            return function(self, _, size, flags) self.fontSize, self.fontFlags = size, flags end
        end
        if key == "SetPoint" then
            return function(self, ...)
                self.points = self.points or {}
                self.points[#self.points + 1] = { ... }
            end
        end
        if key == "SetWidth" then return function(self, value) self.width = value end end
        if key == "SetHeight" then return function(self, value) self.height = value end end
        if key == "SetSize" then return function(self, width, height) self.width, self.height = width, height end end
        if key == "ClearAllPoints" then return function(self) self.points = {} end end
        if key == "SetTexCoord" then return function(self, ...) self.texCoord = { ... } end end
        if key == "SetBackdropBorderColor" then
            return function(self, ...) self.borderColor = { ... } end
        end
        if key == "SetTextColor" then return function(self, ...) self.textColor = { ... } end end
        if key == "SetScript" then
            return function(self, event, callback)
                self.scripts = self.scripts or {}
                self.scripts[event] = callback
            end
        end
        if key == "HookScript" then
            return function(self, event, hook)
                local previous = self.scripts and self.scripts[event]
                self:SetScript(event, function(...)
                    if previous then previous(...) end
                    hook(...)
                end)
            end
        end
        if key == "SetText" then return function(self, value)
            self.text = value
            if frameType == "EditBox" then self.scripts.OnTextChanged(self, false) end
        end end
        if key == "SetShown" then return function(self, shown) self.shown = shown end end
        if key == "Show" or key == "Hide" then return function(self) self.shown = key == "Show" end end
        if key == "SetVerticalScroll" then return function(self, value) self.offset = value end end
        if key == "GetVerticalScroll" then return function(self) return self.offset or 0 end end
        if key == "SetEnabled" then return function(self, enabled) self.enabled = enabled end end
        if key == "SetScrollChild" then return function(self, child) self.scrollChild = child end end
        if key == "SetContentHeight" then return function(self, height) self.contentHeight = height end end
        if key == "GetWidth" then return function(self) return self.width or 1000 end end
        if key == "GetHeight" then return function() return 600 end end
        if key == "GetText" then return function(self) return self.text or "" end end
        return function() end
    end })
    return widget
end
_G.CreateFrame = function(frameType) return Widget(frameType) end
_G.STANDARD_TEXT_FONT = "Fonts/FRIZQT__.TTF"
local colors = setmetatable({}, { __index = function() return { 0.2, 0.3, 0.4, 1 } end })
local theme = { Colors = colors, Font = { assist = 14, meta = 12, section = 16, body = 14 }, Geometry = { scrollbarGutter = 16, compactNavigationGap = 4, mainInset = 6, characterRosterMinWidth = 930 }, Size = { standard = 30 }, Space = { xxs = 4, xs = 8, sm = 12 } }
function theme:MeasureText(_, text) return #text * 4 end
function theme:CreateText(_, _, color)
    local widget = Widget()
    widget.initialColor = color
    return widget
end
function theme:CreateButton(_, _, _, kind)
    local button = Widget()
    button.kind = kind
    self:ApplyPixelBackdrop(button)
    button.label = Widget()
    button.SetState = function(self, state) self.state = state end
    return button
end
function theme:CreateCheckbox()
    local checkbox = Widget()
    checkbox.SetChecked = function(self, value) self.checked = value end
    checkbox.GetChecked = function(self) return self.checked end
    return checkbox
end
function theme:CreateDropdown()
    local dropdown = Widget()
    dropdown.label = Widget()
    function dropdown:SetOptions(options) self.options = options end
    function dropdown:SetValue(value) self.value = value end
    function dropdown:SetOnValueChanged(callback) self.onValueChanged = callback end
    function dropdown:SetShown(value) self.shown = value end
    function dropdown:Show() self.shown = true end
    function dropdown:Hide() self.shown = false end
    return dropdown
end
function theme:CreateScrollFrame() return Widget() end
-- adaptive-choice:2 (character kind) with the stub dropdown: the same
-- list ↔ dropdown contract as Core (value, callback, compact decision).
function theme:CreateAdaptiveChoice(_, settings)
    local control = Widget()
    control.dropdown = theme:CreateDropdown()
    control.options, control.mode = {}, "list"
    function control:SetOptions(options) self.options = options or {}; self.dropdown:SetOptions(self.options) end
    function control:SetValue(value) self.value = value; self.dropdown:SetValue(value) end
    function control:Select(value, option)
        self:SetValue(value)
        if settings.onSelect then settings.onSelect(value, option) end
    end
    control.dropdown:SetOnValueChanged(function(value, option) control:Select(value, option) end)
    function control:Layout(width, layoutOptions)
        local compact = layoutOptions and layoutOptions.compact
        self.mode = compact and "dropdown" or "list"
        local show = compact and #self.options > 0
        self.shown = show == true; self.dropdown.shown = self.shown
        return self.mode, show and width or 0, show and 30 or 0
    end
    function control:SetShown(value) self.shown = value end
    function control:Show() self.shown = true end
    function control:Hide() self.shown = false end
    return control
end
function theme:GetCharacterNameColor(class)
    local color = class and RAID_CLASS_COLORS[class]
    if color then return color.r, color.g, color.b end
    return unpack(self.Colors.text)
end
function theme:GetDataRowColor() return { 0.2, 0.3, 0.4, 1 } end
function theme:ApplyTextStyle() end
function theme:ApplyPixelBackdrop(frame) frame.pixelBackdrop = true; return frame end
function theme:GetPixelSize(_, pixels) return pixels or 1 end
function theme:SetPixelAnchor(_, fn) if fn then fn() end end
_G.YiboCore = { UITheme = theme, Characters = { GetCurrent = function() return nil end },
    Capabilities = { Register = function() end } }
dofile("_NonRelease/CoreIdentityDomainsR1/LoadClient.lua")
dofile('YiboCore/Runtime/ItemResolver.lua')
local dataRevision = 1
_G.YiboVault = { Items = {
    GetMailTransitMoney = function() return {} end,
    GetRevision = function() return dataRevision end,
    GetStorageSummary = function() return { characters = {}, guilds = {} } end,
    Query = function() return { records = {} } end,
    GetSourceState = function() return {} end,
}, IsGuildHidden = function() return false end }
YiboVault.Core = YiboCore
dofile("YiboVault/_NonRelease/Tests/Fixture.lua").Install()
dofile("YiboCore/Runtime/Events.lua")
function YiboCore:HasCapability(name, version) return name == "events" and version == 1 end
dofile("YiboCore/UI/AccountView.lua")
dofile("YiboCore/UI/Input.lua")
dofile("YiboVault/Common/BagCapacity.lua")
dofile("YiboVault/Mists/BagCapacity.lua")
dofile("YiboVault/Common/StorageLayout.lua")
dofile("YiboVault/Common/StorageBrowse.lua")
dofile("YiboVault/StoragePage.lua")
local host = Widget()
YiboVault.StoragePage:Create(host)
assert(host.yiboVaultStoragePage and host.yiboVaultStoragePage.ready
    and host.yiboVaultStoragePage.search and host.yiboVaultStoragePage.searchClear,
    "the account host must receive a complete warehouse page with search controls")
local page = host.yiboVaultStoragePage
page.tabs = {
    { id = "bags", label = "背包", enabled = true },
    { id = "mail", label = "邮件", enabled = false },
    { id = "bank", label = "个人银行", enabled = false },
    { id = "auction", label = "拍卖", enabled = false },
    { id = "equipment", label = "装备", enabled = false },
}
YiboVault.StoragePage:LayoutChrome(page)
local fullWidth = page.areaButtons[1].width
assert(fullWidth * 5 < page.header:GetWidth() and page.areaButtons[2].points[1][4] == fullWidth,
    "five character sources touch inside a short strip")
for index = 1, 5 do
    assert(math.abs(page.areaButtons[index].width - fullWidth) < 0.01,
        "all visible source buttons must have equal width")
end
assert(page.areaButtons[2].state == "disabled" and page.areaButtons[2].enabled == false
    and not page.areaButtons[2].tabEnabled and page.areaButtons[1].enabled,
    "unscanned source must be visibly disabled")
page:SetWidth(980)
page.tabs = {}
for index = 1, 8 do page.tabs[index] = { id = "tab:" .. index, label = "页签 " .. index, enabled = index == 2 } end
YiboVault.StoragePage:LayoutChrome(page)
assert(page.areaButtons[1].width * 8 < page.header:GetWidth()
    and page.areaButtons[8].points[1][4] == 7 * page.areaButtons[1].width,
    "eight guild tabs form a continuous strip at their measured width")
local priorArea = page.area
page.areaButtons[1].scripts.OnClick()
assert(page.area == priorArea, "disabled guild tab must not be clickable")
assert(page.grid.scrollChild == page.itemsContent and page.pager == nil,
    "the item grid must use a vertical scroll child without a page footer")
local searchPoint, ownersPoint = page.searchBox.points[1], page.owners.points[1]
assert(searchPoint[1] == "TOPLEFT" and searchPoint[2] == page and searchPoint[4] == page.owners:GetWidth() + theme.Geometry.mainInset + theme.Space.sm + theme.Geometry.scrollbarGutter
    and searchPoint[5] == -theme.Geometry.mainInset,
    "the search field must start in the right content column")
assert(ownersPoint[1] == "TOPLEFT" and ownersPoint[2] == page.showHidden and ownersPoint[3] == "BOTTOMLEFT"
    and ownersPoint[4] == 0 and ownersPoint[5] == -theme.Space.xs,
    "the owner list must start at the top of the left column")
assert(page.owners.width == 190 and page.ownersContent.width == 190,
    "the character list and its scroll child must use the compact width")
YiboVault.StoragePage:Refresh(host, { characters = {}, surfaceAvailableWidth = 500 })
assert(page.owners:GetWidth() < 190 and page.search:GetWidth() == page.header:GetWidth(),
    "short owner labels leave more of the viewport to the detail and search")
page.tabs = {}
for index = 1, 8 do page.tabs[index] = { id = "tab:" .. index, label = "Guild tab " .. index, enabled = true } end
YiboVault.StoragePage:LayoutChrome(page)
assert(page.areaButtons[8].points[1][5] < page.areaButtons[1].points[1][5]
    and page.grid.points[1][5] < page.areaButtons[8].points[1][5] - 28,
    "narrow guild tabs wrap above the grid")
page.slots = { { emptySlots = 4 } }
YiboVault.StoragePage:LayoutCells(page)
assert(page.itemCells[1].emptyLabel.shown and page.itemCells[1].emptyCount.text == "4",
    "one empty cell must show the known free-slot count at its bottom")
assert(page.grid.contentHeight == 51, "one grid row must set the scrollable content height")
assert(page.itemsContent:GetWidth() == page.search:GetWidth(), "a short grid uses all the detail width without a gutter")

_G.GetItemInfo = function()
    return "Sword", nil, 4, 400, nil, nil, nil, nil, "INVTYPE_WEAPON"
end
_G.ITEM_QUALITY_COLORS = { [4] = { r = 0.7, g = 0.2, b = 0.9 } }
_G.C_Item = { GetDetailedItemLevelInfo = function() return 450 end }
page.slots = { { itemID = 100, itemLink = "item:100", quantity = 2 } }
YiboVault.StoragePage:LayoutCells(page)
assert(page.itemCells[1].itemLevel.text == "450" and page.itemCells[1].count.text == "",
    "equipment must show item level without a competing stack count")
assert(page.itemCells[1].itemLevel.points[1][1] == "BOTTOMRIGHT"
    and page.itemCells[1].count.points[1][1] == "TOPLEFT",
    "item level and quantity must use distinct corners")
assert(page.itemCells[1].borderColor[1] == 0.7
    and page.itemCells[1].borderColor[2] == 0.2
    and page.itemCells[1].borderColor[3] == 0.9,
    "an item cell must retain its custom quality border")
assert(page.itemCells[1].icon.texCoord[1] == 0.08
    and page.itemCells[1].icon.texCoord[2] == 0.92,
    "the item texture must crop the built-in icon edge")
assert(page.itemCells[1].itemLevel.initialColor[1] ~= page.itemCells[1].count.initialColor[1],
    "item level and quantity must use distinct text colors")
_G.GetItemInfo = function()
    return "Ore", nil, 1, 1, nil, nil, nil, nil, ""
end
page.slots = { { itemID = 200, itemLink = "item:200", quantity = 20 } }
YiboVault.StoragePage:LayoutCells(page)
assert(page.itemCells[1].itemLevel.text == "" and page.itemCells[1].count.text == "20"
    and page.itemCells[1].count.fontSize == theme.Font.section,
    "non-equipment must show its quantity at the larger size")
page.slots = { { itemID = 200, itemLink = "item:200", quantity = 1234 } }
YiboVault.StoragePage:LayoutCells(page)
assert(page.itemCells[1].count.text == "1234" and page.itemCells[1].count.fontSize == theme.Font.assist,
    "four-digit quantities must use the smaller readable size")
page.slots = { { itemID = 200, itemLink = "item:200", quantity = 1 } }
YiboVault.StoragePage:LayoutCells(page)
assert(page.itemCells[1].count.text == "1", "a single non-equipment item must show quantity one")
local appendedItemID
YiboVault.Tooltip = { Append = function(_, _, itemID) appendedItemID = itemID end }
_G.GameTooltip = Widget()
page.itemCells[1].scripts.OnEnter(page.itemCells[1])
assert(appendedItemID == 200, "hovering a Vault item must append the Vault tooltip section")
page.slots = { { emptySlots = 4 } }
YiboVault.StoragePage:LayoutCells(page)
assert(page.itemCells[1].borderColor[1] == colors.lineSoft[1],
    "a reused empty cell must recover its visible outline")
assert(page.itemCells[1].count.text == "" and page.itemCells[1].itemLevel.text == "",
    "a reused empty cell must clear both numeric overlays")

local requested = {}
_G.GetItemInfo = function() return nil end
_G.C_Item.RequestLoadItemDataByID = function(itemID) requested[itemID] = (requested[itemID] or 0) + 1 end
page.slots = { { itemID = 300, itemLink = "item:300", quantity = 2 } }
YiboVault.StoragePage:LayoutCells(page)
assert(page.itemCells[1].borderColor[4] == 1
    and page.itemCells[1].borderColor[1] == colors.muted[1],
    "an uncached item must keep a fully visible neutral border")
YiboVault.StoragePage:LayoutCells(page)
assert(requested[300] == 1, "repeated layouts must not request the same item twice")
_G.GetItemInfo = function() return "Loaded", nil, 4, 400, nil, nil, nil, nil, "INVTYPE_WEAPON" end
page.scripts.OnEvent(page, "GET_ITEM_INFO_RECEIVED", 300, true)
assert(page.itemCells[1].borderColor[1] == 0.7 and page.itemCells[1].itemLevel.text == "450",
    "item-data arrival must update the visible cell without switching pages")
_G.GetItemInfo = function() return nil end
page.slots = { { itemID = 400, itemLink = "|cffa335ee|Hitem:400|h[Cached Link]|h|r", quantity = 1 } }
YiboVault.StoragePage:LayoutCells(page)
assert(math.abs(page.itemCells[1].borderColor[1] - (0xa3 / 255)) < 0.001,
    "a saved colored item link must supply its quality border before item info loads")

YiboCore.Characters.GetCurrent = function() return { id = "one", name = "One", realm = "Realm" } end
_G.RAID_CLASS_COLORS = { MAGE = { r = 0.3, g = 0.8, b = 1 } }
YiboVault.Items.GetStorageSummary = function()
    return { characters = {
        { characterID = "one", bags = { locations = {} } },
        { characterID = "two", bags = { locations = {} }, bank = { locations = {} } },
    }, guilds = { { guildKey = "guild-1", guildName = "Guild", realm = "Realm",
        tabs = { locations = { { location = { tabID = 2, tabName = "Materials" }, status = "stale" } } } } } }
end
page.browse:SelectOwner("two")
YiboVault.StoragePage:Refresh(host, { characters = {
    { id = "one", name = "One", realm = "Realm", class = "MAGE" },
    { id = "two", name = "Two", realm = "Realm" },
} })
assert(page.ownerRows[1].name.text == "Guild · Realm" and page.ownerRows[2].currentMarker.shown
    and not page.ownerRows[3].currentMarker.shown,
    "current character must retain its visual marker when another character is selected")
assert(page.ownerRows[1].characterClass == nil and page.ownerRows[2].characterClass == "MAGE",
    "guild names stay neutral and role rows supply their class to the Core style")
assert(page.selectedOwner == "two", "current-character marker must not change selection")
assert(page.heading == nil and not page.storageStatus.shown and page.ownerRows[3].state == "selected",
    "the selected character is named only in the owner roster")
assert(page.ownerRows[2].kind == "character" and page.areaButtons[1].kind == "view",
    "owner selectors and warehouse tabs use distinct styles")
assert(page.ownerRows[2].pixelBackdrop and page.itemCells[1].pixelBackdrop,
    "owner rows and grid tiles must use Core's pixel backdrop")
assert(#page.ownerRows == 3 and page.ownerRows[1].name.text == "Guild · Realm",
    "guild bank must occupy one owner row without per-tab duplicates")
assert(#page.tabs == 5 and page.areaButtons[1].label.text == "背包"
    and page.areaButtons[2].label.text == "邮件"
    and page.areaButtons[3].label.text == "个人银行"
    and page.areaButtons[4].label.text == "拍卖"
    and page.areaButtons[5].label.text == "装备",
    "character owners always display five source tabs in the requested order")
page.browse:SelectOwner("guild-1")
YiboVault.Items.Query = function()
    return { records = { { source = "guild-bank", guildKey = "guild-1",
        location = { tabID = 2 }, sourceID = "guild-1:2:1", itemID = 200, quantity = 5 } } }
end
dataRevision = dataRevision + 1
YiboVault.StoragePage:Refresh(host)
assert(#page.tabs == 8 and page.area == "tab:2" and page.areaButtons[2].label.text == "Materials",
    "guild owner displays eight tabs and selects the scanned tab")
assert(page.areaButtons[1].state == "disabled" and page.areaButtons[2].state == "selected",
    "unscanned guild pages stay disabled while scanned pages remain selectable")
assert(page.slots[1] and page.slots[1].itemID == 200 and page.slots[1].quantity == 5,
    "guild records must appear beneath their guild tab after owner grouping")
local wideContext = page.context
local narrowContext = setmetatable({ surfaceAvailableWidth = 540 }, { __index = wideContext })
YiboVault.StoragePage:Refresh(host, narrowContext)
assert(page.ownerPicker.shown and not page.owners.shown and page.ownerPicker.value == "guild-1",
    "compact warehouse retains the selected owner in its dropdown")
assert(page.ownerPicker.mode == "dropdown", "compact warehouse uses the Core character choice in dropdown mode")
assert(page.storageStatus.shown and page.storageStatus.text == YiboVault:T("TEXT.LAST_CACHED_E8E0E4"),
    "the storage header identifies the cached state independently of the owner name")
local guildMenu = page.guildTabDropdown
assert(guildMenu.shown and guildMenu.value == "tab:2" and guildMenu.options[1].disabled and not guildMenu.options[2].disabled,
    "narrow guild view shows one selector with the selected and unscanned tabs")
assert(guildMenu.text == YiboVault:T("GUILD.TAB_SELECTION", guildMenu.options[2].label)
    and guildMenu.label.textColor[1] == theme.Colors.muted[1], "the cached selected tab uses its plain title and muted text")
guildMenu.onValueChanged(guildMenu.options[1].value, guildMenu.options[1])
assert(page.area == "tab:2" and guildMenu.value == "tab:2", "unscanned tabs cannot replace the selected source")
YiboVault.StoragePage:Refresh(host, wideContext)
assert(not guildMenu.shown and page.areaButtons[2].state == "selected", "widening restores the selected tab")
assert(not page.ownerPicker.shown and page.owners.shown and page.selectedOwner == "guild-1",
    "widening restores the selected owner in its roster")
assert(page.ownerPicker.mode == "list", "wide warehouse is in list mode")
page.ownerRows[3].scripts.OnClick(page.ownerRows[3])
page.areaButtons[3].scripts.OnClick()
assert(page.selectedOwner == "two" and page.area == "bank", "bank is selected before searching")
local delayedRefresh
_G.C_Timer = { After = function(_, callback) delayedRefresh = callback end }
_G.GetItemInfo = function(id)
    if tonumber(id) == 200 then return "Guild Materials" end
end
local function typeText(text)
    delayedRefresh = nil
    page.search.text = text
    page.search.scripts.OnTextChanged(page.search, true)
end
local function search(text)
    typeText(text)
    if text:find("%S") then delayedRefresh() else assert(not delayedRefresh) end
end
local focus
function page.search:HasFocus() return focus == self end
function page.search:SetFocus() focus = self end
function page.search:ClearFocus() assert(focus == self); focus = nil end
local readyInfo = GetItemInfo
GetItemInfo = function() end
search("  GUILD MATERIALS  ")
assert(#page.slots == 0)
GetItemInfo = readyInfo
delayedRefresh = nil
page.scripts.OnEvent(page, "GET_ITEM_INFO_RECEIVED", 200, true)
if delayedRefresh then delayedRefresh() end
assert(#page.slots == 1, "a cold name match must appear without typing a second query")
page.search:SetFocus()
assert(#page.slots == 1 and page.slots[1].itemID == 200 and page.resultHeaders[1].text == "Guild · Realm"
    and page.itemCells[1].itemLabel.text == "Guild Materials" and page.searchClear.shown
    and page.itemCells[1].sourceLabel.text == "公会银行 · Materials" and not page.owners.shown
    and not page.header.shown and not page.areaButtons[3].shown, "guild and tab are visible directly in search")
typeText("Guild")
local pending = assert(delayedRefresh)
page.searchClear.scripts.OnClick(page.searchClear)
assert(not focus, "clear click releases the EditBox even with a pending search")
assert(not page.searchResults and not page.searchClear.shown and not page.resultHeaders[1].shown
    and page.header.shown and page.owners.shown and page.selectedOwner == "two" and page.area == "bank"
    and page.owners.contentHeight == page.ownerRows[1].height * 3 + theme.Space.xxs * 2,
    "Core clear click immediately restores the original MoP owner and source")
local restored = page.slots
pending()
assert(page.slots == restored, "a stale timer must not refresh after clearing")
search("200")
local otherInput = Widget("EditBox")
focus = otherInput
page.search.IsInIMECompositionMode = function() return true end
page.searchClear.scripts.OnClick(page.searchClear)
assert(page.search.imePending and page.header.shown and not page.searchResults,
    "Core OnClear exits even when IME delays OnChanged")
page.search.IsInIMECompositionMode = nil
restored = page.slots
page.search.scripts.OnUpdate(page.search)
assert(not page.search.imePending and page.slots == restored, "composition flush cannot refresh twice")
assert(focus == otherInput, "clear and deferred IME notification leave other inputs alone")
page.search:SetFocus()
search("200")
assert(page.searchResults and page.resultHeaders[1].shown and page.search:HasFocus())
typeText("")
assert(not focus, "deleting the last character releases keyboard focus")
assert(not delayedRefresh and not page.searchResults and page.header.shown and page.owners.shown
    and page.area == "bank" and not page.searchClear.shown, "keyboard deletion exits search synchronously")
page.areaButtons[1].scripts.OnClick()
assert(page.area == "bags" and #page.slots == 0)
local bank = { itemID = 901, characterID = "two", source = "bank", quantity = 3 }
local hits = { records = { bank } }
YiboVault.Items.Query = function(_, options)
    assert(not options.guildKey, "a browse deep link cannot restrict search to one guild")
    return hits
end
GetItemInfo = function(id) if tonumber(id) == 901 then return "闪光雕文" end end
dataRevision = dataRevision + 1
search("雕文")
local first = page.itemCells[1]
assert(#page.slots == 1 and first.item == bank and first.count.text == "3" and page.empty.text == ""
    and page.resultHeaders[1].text == "Two" and first.itemLabel.text == "闪光雕文" and first.sourceLabel.text == "个人银行", "empty bags cannot mask bank hits")
first.scripts.OnEnter(first)
assert(appendedItemID == 901)
page.explicitGuildKey = "guild-1"
hits.records[2] = { itemID = 901, guildKey = "guild-1", source = "guild-bank", location = { tabID = 2 }, quantity = 1 }
hits.records[3] = { itemID = 901, characterID = "outside", source = "bags", quantity = 1 }
for _, source in ipairs({ "bags", "equipment", "auction" }) do
    table.insert(hits.records, { itemID = 901, characterID = "one", source = source, quantity = 1 })
end
hits.transitRecords = { { itemID = 901, characterID = "one", source = "mail", mailStatus = "in-transit", quantity = 2 } }
dataRevision = dataRevision + 1
YiboCore.Database.GetDB = function() return { characterDisplay = { one = { shortName = "Mage" } } } end
search("901")
local headers, cells = page.resultHeaders, page.itemCells
assert(#page.slots == 6 and page.slots[6] == bank and #headers == 3 and headers[3].text == "Two")
assert(headers[1].text == "Guild · Realm" and headers[1].textColor[1] == colors.text[1]
    and headers[2].text == "Mage" and headers[2].textColor[1] == RAID_CLASS_COLORS.MAGE.r)
for index, range in ipairs({ {1, 1}, {2, 5}, {6, 6} }) do
    local start = cells[range[1]].points[1]
    assert(start[4] == cells[1].points[1][4] and start[5] <= headers[index].points[1][5] - headers[index].height)
    if index > 1 then
        assert(headers[index].points[1][5] <= cells[range[1] - 1].points[1][5] - 42, "groups never share rows")
    end
end
YiboCore.Database.GetDB = function() return {} end
for index, label in ipairs({ "公会银行 · Materials", "背包", "邮件", "拍卖", "装备", "个人银行" }) do
    assert(page.itemCells[index].sourceLabel.text == label)
end
assert(page.itemCells[3].item == hits.transitRecords[1] and page.itemCells[3].itemLabel.text == "闪光雕文")
local widePitch = cells[3].points[1][4] - cells[2].points[1][4]
local function ore(tab, slot, quantity, suffix)
    local payload = "item:23427:" .. suffix
    return { itemID = 23427, source = "guild-bank", guildKey = "guild-1", location = { tabID = tab, slot = slot },
        sourceID = tostring(slot), itemLink = "|H" .. payload .. "|h[恒金矿石]|h", variantKey = "link:" .. payload, quantity = quantity }
end
local small, full = ore(2, 1, 3, 0), ore(2, 3, 20, 0)
for _, record in ipairs({ small, ore(2, 2, 1, 9), full, ore(4, 1, 7, 0),
    { itemID = 901, characterID = "one", source = "mail", quantity = 4 },
    { itemID = 901, characterID = "one", source = "bank", quantity = 5 } }) do
    table.insert(hits.records, record)
end
dataRevision = dataRevision + 1
search("23427")
assert(#page.slots == 3 and cells[1].item == small and cells[1].count.text == "23"
    and cells[2].count.text == "1" and cells[3].count.text == "7", "sum only identical stacks on one guild tab")
cells[1].scripts.OnEnter(cells[1])
assert(appendedItemID == 23427)
search("23427")
assert(cells[1].count.text == "23" and small.quantity == 3 and full.quantity == 20, "snapshot stays intact")
search("恒金")
assert(#page.slots == 0)
local oldInfo = GetItemInfo
GetItemInfo = function(id) if id == 23427 then return "恒金矿石" end return oldInfo(id) end
delayedRefresh = nil
page.scripts.OnEvent(page, "GET_ITEM_INFO_RECEIVED", 23427, true)
local lateName = assert(delayedRefresh)
page.explicitGuildKey = nil
search("")
restored = page.slots
lateName()
assert(page.slots == restored and not page.searchResults, "late name callback cannot reopen or refresh browsing")
page.ownerRows[1].scripts.OnClick(page.ownerRows[1])
assert(page.slots[1] == small and cells[1].count.text == "3" and page.slots[3] == full
    and cells[3].count.text == "20", "ordinary guild browsing keeps physical stacks")
page.ownerRows[3].scripts.OnClick(page.ownerRows[3])
page.areaButtons[1].scripts.OnClick()
search("901")
assert(#page.slots == 8 and page.slots[8] == bank, "separate inbox, transit and character banks")
for i = 1, 100 do
    table.insert(hits.records, { itemID = 901, characterID = "one", source = "bags", sourceID = tostring(i),
        variantKey = "link:item:901:" .. i, quantity = 1 })
end
dataRevision = dataRevision + 1
YiboVault.StoragePage:Refresh(host, narrowContext)
assert(not page.ownerPicker.shown and not guildMenu.shown and page.grid.contentHeight > page.grid:GetHeight()
    and #page.itemCells < #page.slots and widePitch >= page.resultGeometry.size)
page.grid:SetVerticalScroll(page.grid.contentHeight - page.grid:GetHeight())
YiboVault.StoragePage:LayoutCells(page)
local last
for _, cell in ipairs(page.itemCells) do if cell.slotIndex then last = cell end end
assert(last.item == bank and last.itemLabel.text == "闪光雕文" and last.sourceLabel.text == "个人银行")
search("nothing matches")
assert(#page.slots == 0 and page.empty.text ~= "" and not first.shown and not headers[3].shown)
page.explicitGuildKey = nil
search("   ")
assert(page.ownerPicker.shown and page.header.shown and page.areaButtons[1].shown
    and page.selectedOwner == "two" and page.area == "bags" and #page.slots == 0)
page.areaButtons[3].scripts.OnClick()
assert(first.item == bank and not first.itemLabel.shown and not first.sourceLabel.shown)
page.ownerPicker:Select("one")
local smallContext = setmetatable({ surfaceAvailableWidth = 320 }, { __index = wideContext })
YiboVault.StoragePage:Refresh(host, smallContext)
assert(page.area == "bags" and page.grid.contentHeight > page.grid:GetHeight() + 47)
page.grid:SetVerticalScroll(47)
search("901")
assert(page.grid:GetVerticalScroll() == 0 and page.search:GetWidth() == page.detailWidth)
search("")
assert(page.grid:GetVerticalScroll() == 47 and page.area == "bags" and page.selectedOwner == "one")
YiboVault.Items.GetStorageSummary = function(_, scope)
    assert(#scope.characterIDs == 1 and scope.characterIDs[1] == "one",
        "the warehouse summary must receive only the selected realm's character IDs")
    return { characters = { { characterID = "one", bags = { locations = {} } } }, guilds = {} }
end
YiboVault.Items.Query = function(_, options)
    assert(#options.scope.characterIDs == 1 and options.scope.characterIDs[1] == "one",
        "item query must use the same selected realm as the owner list")
    return { records = {} }
end
dataRevision = dataRevision + 1
page.browse:SelectOwner("guild-1")
YiboVault.StoragePage:Refresh(host, { scope = "realm:Realm", characters = {
    { id = "one", name = "One", realm = "Realm", class = "MAGE" },
    { id = "two", name = "Two", realm = "Other" },
} })
assert(page.selectedOwner == "one" and page.ownerRows[1].name.text == "One"
    and page.owners.contentHeight == page.ownerRows[1].height,
    "changing realm drops out-of-scope guilds and characters from the owner list")
-- Late Crafting install against the actual pooled Mists button, not a call to Bind.
page.areaButtons[1].scripts.OnClick()
assert(page.area == "bags")
local function render(record)
    page.slots = { record }
    YiboVault.StoragePage:LayoutCells(page)
    return page.itemCells[1]
end
GetItemInfo = function() return "Plan", nil, 4 end
local plan = { itemID = 5488, characterID = "two", source = "bags", quantity = 1 }
local cell = render(plan)
assert(not cell.badge and cell.count.text == "1")
YiboCrafting = { Store = { db = { settings = {} } } }
dofile("YiboCrafting/Common/MerchantRecipes.lua")
dofile("YiboCrafting/Common/MerchantRecipeDisplay.lua")
local state = "learned"
YiboCrafting.MerchantRecipes:Configure({ [185] = { [6418] = {} } },
    function() return { 5488 } end, function() return state end)
YiboCore.Characters.GetCurrentID = function() return "one" end
YiboCore.Characters.GetAllCached = function() return { { id = "one" } } end
YiboCore.DataDomains = { Get = function() return { state = "known", data = { professions = { { id = 185 } } } } end }
YiboCore.Locale.Get = function(_, _, key) return key end
hooksecurefunc = function() end
function cell:GetFrameLevel() return 2 end
function cell:IsShown() return true end
function cell:Hide() self.scripts.OnHide(self) end
function cell:Show() self.scripts.OnShow(self) end
function CreateFrame(_, _, parent)
    local mark = Widget()
    function mark:Show() self.shown = true end
    function mark:Hide() self.shown = false end
    function mark:CreateTexture()
        local icon = Widget()
        function icon:SetAtlas(atlas) self.atlas = atlas end
        return icon
    end
    if parent then parent.badge = mark end -- The recipe event frame has no parent.
    return mark
end
local display = YiboCrafting.MerchantRecipeDisplay
assert(display:Install() and display:Install())
local badge = assert(cell.badge)
assert(badge.shown and badge.icon.atlas == "common-icon-checkmark")
YiboVault.Items.Query = function()
    return { records = { { itemID = 5488, characterID = "one", source = "bank", quantity = 1 }, plan } }
end
dataRevision = dataRevision + 1
search("5488")
assert(#page.slots == 1 and cell.item.characterID == "one" and cell.sourceLabel.shown
    and cell.badge == badge and badge.shown, "realm-scoped bank search uses the same decorated item button")
search("")
assert(not badge.shown and render(plan).badge == badge and badge.shown)
local panel = {}
display.CreateSettingsPanel(panel, { createButton = function() return Widget() end, bindTooltip = function() end })
for _, point in ipairs({ "TOPLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "TOPRIGHT" }) do
    panel.craftingCorner.scripts.OnClick(panel.craftingCorner)
    assert(badge.points[1][1] == point and badge.points[1][2] == cell and #badge.points == 1)
    assert(cell.count.points[1][1] == (point == "TOPLEFT" and "TOPRIGHT" or "TOPLEFT"))
end
panel.craftingCorner.scripts.OnClick(panel.craftingCorner)
state = "unlearned"
display:Refresh()
assert(badge.icon.atlas == "common-icon-redx")
for _, other in ipairs({ { itemID = 200 }, { emptySlots = 2 }, false }) do
    assert(render(other) == cell and not badge.shown and cell.count.points[1][1] == "TOPLEFT")
    display:Refresh()
    assert(not badge.shown and render(plan).badge == badge and badge.shown)
end
render(nil)
assert(not cell.slotIndex and not badge.shown)
page.pendingItemInfo[plan.itemID] = true
page.scripts.OnEvent(page, "GET_ITEM_INFO_RECEIVED", plan.itemID, true)
assert(not badge.shown, "late item data cannot revive a released cell")
assert(render(plan) == cell and badge.shown)
cell:Hide()
assert(not badge.shown)
cell:Show()
assert(badge.shown)
print("YiboVault storage page create spec passed")
