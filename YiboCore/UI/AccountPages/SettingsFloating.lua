-- Core settings page 悬浮显示 (design §5, §7; settings-workbench:2).
-- Master switch, placement entry, frame list (item frames, then feed frames),
-- the selected frame's items, search-and-add, appearance and display
-- conditions, the global defaults, and the account-level 数据 section.
-- Data operations go through Core.FloatingReadings / Core.FloatingFeeds;
-- appearance and conditions are normalized by Core.FloatingFrames.  Lists
-- reorder with explicit up/down buttons (SettingsKit has no list drag).
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Kit = AccountView._settingsKit

local LIST_MIN, LIST_MAX, DETAIL_MIN = 180, 260, 340
local PANE_GAP = Theme.Space.lg
local DEFAULTS_ID = "__defaults"   -- the global defaults (悬浮框 · 外观)
local SMALL = 26              -- square icon-like buttons in item rows
local BOX = 16

local function Readings() return Core.FloatingReadings end
local function Feeds() return Core.FloatingFeeds end
local function Frames() return Core.FloatingFrames end

---------------------------------------------------------------------------
-- Row kinds
---------------------------------------------------------------------------
Kit:RegisterKind("floating-frame-row", function(content)
    local row = CreateFrame("Button", nil, content, "BackdropTemplate")
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    row:SetHeight(Kit.LIST_ROW)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.marker = Theme:CreatePixelRule(row, "vertical", { color = COLORS.accent, pixels = 2 })
    row.marker:SetPoint("TOPLEFT", 0, -3)
    row.marker:SetPoint("BOTTOMLEFT", 0, 3)
    row.eye = Theme:CreateCheckbox(row, "")
    row.eye.label:Hide()
    row.name = Theme:CreateText(row, Theme.Font.body, COLORS.text, "LEFT")
    row.name:SetWordWrap(false)
    row.meta = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "RIGHT")
    row.meta:SetWordWrap(false)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.055)
    row:SetHighlightTexture(hover)
    return row
end)

-- One pinned item: "character · item   value" over "status   [scope][^][v][x]".
Kit:RegisterKind("floating-item", function(content)
    local row = CreateFrame("Frame", nil, content, "BackdropTemplate")
    Theme:ApplyPixelBackdrop(row)
    row:SetBackdropColor(unpack(COLORS.row))
    row:SetBackdropBorderColor(unpack(COLORS.lineSoft))
    row.who = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT"); row.who:SetWordWrap(false)
    row.label = Theme:CreateText(row, Theme.Font.body, COLORS.text, "LEFT"); row.label:SetWordWrap(false)
    row.value = Theme:CreateText(row, Theme.Font.body, COLORS.text, "RIGHT"); row.value:SetWordWrap(false)
    row.status = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT"); row.status:SetWordWrap(false)
    row.scope = Theme:CreateButton(row, 80, "", "secondary")
    row.up = Theme:CreateButton(row, SMALL, "^", "secondary")
    row.down = Theme:CreateButton(row, SMALL, "v", "secondary")
    row.remove = Theme:CreateButton(row, SMALL, "x", "secondary")
    for _, button in ipairs({ row.scope, row.up, row.down, row.remove }) do button:SetHeight(SMALL) end
    row:EnableMouse(true)
    return row
end)

-- One source item: "item  [scope v]  value  [添加到…]".
Kit:RegisterKind("floating-result", function(content)
    local row = CreateFrame("Frame", nil, content, "BackdropTemplate")
    Theme:ApplyPixelBackdrop(row)
    row:SetBackdropColor(unpack(COLORS.row))
    row:SetBackdropBorderColor(unpack(COLORS.lineSoft))
    row.who = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT"); row.who:SetWordWrap(false)
    row.label = Theme:CreateText(row, Theme.Font.body, COLORS.text, "LEFT"); row.label:SetWordWrap(false)
    row.value = Theme:CreateText(row, Theme.Font.body, COLORS.text, "RIGHT"); row.value:SetWordWrap(false)
    row.scope = Theme:CreateDropdown(row, 120, {})
    row.scope:SetHeight(SMALL)
    row.add = Theme:CreateButton(row, 120, "", "secondary")
    row.add:SetHeight(SMALL)
    row:EnableMouse(true)
    return row
end)

-- Data source tabs (one per display.readings provider); a dropdown when
-- the tabs do not fit (adaptive-choice).
Kit:RegisterKind("floating-tabs", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.choice = Theme:CreateAdaptiveChoice(row, { dropdownMinWidth = 160, dropdownMaxWidth = 280 })
    return row
end)

Kit:RegisterKind("floating-search", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.input = Theme:CreateInput(row, { width = 200, maxLetters = 64, placeholder = "", clearable = true,
        OnChanged = function(text, userInput, control)
            if userInput and type(control.onSearch) == "function" then control.onSearch(text) end
        end })
    row.input:SetHeight(Theme.Size.standard)
    if row.input.clearButton then
        row.input.clearButton:HookScript("OnClick", function()
            local input = row.input
            if type(input.onSearch) == "function" then input.onSearch("") end
        end)
    end
    return row
end)

Kit:RegisterKind("floating-choice", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = Theme:CreateText(row, Theme.Font.section, COLORS.text, "LEFT")
    row.label:SetWordWrap(false)
    row.choice = Theme:CreateAdaptiveChoice(row, { dropdownMinWidth = 140, dropdownMaxWidth = 280 })
    return row
end)

---------------------------------------------------------------------------
-- State and helpers
---------------------------------------------------------------------------
local Page = { DEFAULTS_ID = DEFAULTS_ID }
Kit.floating = Page
-- Public entry (Core.FloatingSettings): deep links to the two pages and the
-- reusable appearance editor (SettingsFloatingAppearance.lua).
Core.FloatingSettings = Core.FloatingSettings or {}

local function State(parent)
    parent.floatingState = parent.floatingState or { query = "", character = "all", tab = nil, scopeChoice = {}, generation = 0 }
    return parent.floatingState
end
Page.State = State

local function Display()
    local readings = Readings()
    return readings and readings:Sanitize()
end

local function IsFeed(frame) return type(frame) == "table" and frame.kind == "feed" end

local function Refresh() AccountView:RefreshPage() end

local function SetMessage(state, scope, text, tone)
    state.message = text and { scope = scope, text = text, tone = tone or COLORS.danger } or nil
end

local function ShowMessage(form, state, scope)
    local message = state.message
    if message and message.scope == scope then
        local note = form:Note(message.text, message.tone)
        note.settingKey = "floating.message:" .. scope
    end
end

local LIMIT_TEXT = {
    ["frame-limit"] = { "ITEM_ACTIONS.PIN_FRAME_LIMIT", "frames" },
    ["item-limit"] = { "ITEM_ACTIONS.PIN_ITEM_LIMIT", "itemsPerFrame" },
    ["total-limit"] = { "ITEM_ACTIONS.PIN_TOTAL_LIMIT", "items" },
}
-- Error text for a FloatingReadings/Feeds code; limits name their number.
local function ErrorText(code)
    local limit = LIMIT_TEXT[code]
    if limit then return Core:Text(limit[1], Readings().LIMITS[limit[2]]) end
    if code == "duplicate" then return Core:Text("SETTINGS.FLOATING_DUPLICATE") end
    if code == "provider-registered" then return Core:Text("SETTINGS.FLOATING_FEED_DELETE_BLOCKED") end
    return Core:Text("ITEM_ACTIONS.PIN_FAILED", tostring(code or "?"))
end
Page.ErrorText = ErrorText

local function ProviderTitle(providerID)
    local feeds = Feeds()
    local info = feeds and feeds._info and feeds._info[providerID]
    return info and info.title
end

local function FrameTitle(frame, frameID)
    if IsFeed(frame) then
        return (frame.label and frame.label.title) or ProviderTitle(frame.providerID) or frame.name or frameID
    end
    return frame.name or frameID
end

local function FrameMeta(frame)
    if IsFeed(frame) then return Core:Text("SETTINGS.FLOATING_FEED_TAG") end
    return Core:Text("SETTINGS.FLOATING_ITEM_COUNT", #(frame.items or {}))
end

Page.IsFeed, Page.FrameTitle, Page.FrameMeta = IsFeed, FrameTitle, FrameMeta

-- Item frames first, then feed frames; each group in saved order.
local function OrderedFrames(display)
    local items, feeds = {}, {}
    for _, id in ipairs(display and display.frameOrder or {}) do
        local frame = display.frames[id]
        if IsFeed(frame) then feeds[#feeds + 1] = id else items[#items + 1] = id end
    end
    local list = {}
    for _, id in ipairs(items) do list[#list + 1] = id end
    for _, id in ipairs(feeds) do list[#list + 1] = id end
    return list, #items
end
Page.OrderedFrames = OrderedFrames

local function CharacterLabel(scope)
    if not scope or scope.kind == "current" then
        local currentID = Readings() and Readings():GetCurrentCharacterID()
        local current = currentID and Core.Characters:Get(currentID)
        local name = current and Core.Characters:DisplayName(current, { nameMode = "short" })
        if name then return Core:Text("SETTINGS.FLOATING_SCOPE_CURRENT_NAMED", name), nil end
        return Core:Text("SETTINGS.FLOATING_SCOPE_CURRENT"), nil
    end
    if scope.kind == "account" then return Core:Text("SETTINGS.FLOATING_SCOPE_ACCOUNT"), nil end
    local character = Core.Characters:Get(scope.characterID)
    if not character then return Core:Text("CORE.UNKNOWN_CHARACTER"), nil end
    return Core.Characters:DisplayName(character, { nameMode = "short" }), character.class
end

-- Item list "who" column: 指定 <name> in class colour, 跟随当前 · <name> /
-- 账号 muted, so a specific character and the current one never look alike.
local function ColoredCharacter(scope)
    local text, class = CharacterLabel(scope)
    if class then
        return Core:Text("SETTINGS.FLOATING_SCOPE_SPECIFIC_TAG") .. " "
            .. Kit:Colorize(text, { Theme:GetCharacterNameColor(class) })
    end
    return text
end

local function FormatObserved(timestamp)
    return date and date("%m-%d %H:%M", timestamp) or tostring(timestamp)
end

local function InCombat()
    return Core.Client and Core.Client.IsInCombat and Core.Client:IsInCombat() == true
end

---------------------------------------------------------------------------
-- Frame operations (shared by buttons, the context menu and specs)
---------------------------------------------------------------------------
-- OpenAppearance(frameID | DEFAULTS_ID | nil): 悬浮框 · 外观 with that
-- target selected (nil keeps the current choice).  Combat refuses like
-- every settings entry (AccountView:ShowSettings).
function Page:OpenAppearance(frameID)
    if frameID ~= nil then Page.appearanceSelected = frameID end
    local view = AccountView
    if view.activePageID == "settings" and view.frame and view.frame:IsShown() then
        return view:SelectSettingsTarget("floatingAppearance")
    end
    return view:ShowSettings("floatingAppearance")
end

function Page:OpenContent(frameID)
    local view = AccountView
    local instance = view.frame and view.frame.instances and view.frame.instances.settings
    if frameID and instance then State(instance).selected = frameID end
    Page.contentSelected = frameID
    if view.activePageID == "settings" and view.frame and view.frame:IsShown() then
        return view:SelectSettingsTarget("floating")
    end
    return view:ShowSettings("floating")
end

function Page:CreateFrame(state)
    local id, code = Readings():CreateFrame()
    if not id then SetMessage(state, "frames", ErrorText(code)); return nil, code end
    SetMessage(state, nil)
    state.selected, state.focusRename = id, true
    return id
end

function Page:CopyFrame(state, frameID)
    local frame = Display().frames[frameID]
    local id, code = Readings():CopyFrame(frameID, frame and Core:Text("SETTINGS.FLOATING_COPY_NAME", frame.name or ""))
    if not id then SetMessage(state, "frames", ErrorText(code)); return nil, code end
    SetMessage(state, nil)
    state.selected = id
    return id
end

local function AfterDelete(state, frameID)
    if state.selected == frameID then state.selected = nil end
    SetMessage(state, nil)
    if Frames() then Frames():Sync() end
    Refresh()
end

-- Empty frames go at once; frames with items ask first and name the count.
function Page:DeleteFrame(state, frameID)
    local display = Display()
    local frame = display and display.frames[frameID]
    if not frame then return nil, "unknown-frame" end
    if IsFeed(frame) then
        local ok, code = Feeds():DeleteFrame(frameID)
        if not ok then SetMessage(state, "frames", ErrorText(code)); Refresh(); return nil, code end
        AfterDelete(state, frameID)
        return true
    end
    local count = #(frame.items or {})
    local function Delete()
        local ok, code = Readings():DeleteFrame(frameID)
        if not ok then SetMessage(state, "frames", ErrorText(code)); Refresh(); return end
        AfterDelete(state, frameID)
    end
    if count == 0 then Delete(); return true end
    Core.ItemConfirmation:Show({ text = Core:Text("SETTINGS.FLOATING_DELETE_CONFIRM", frame.name or frameID, count),
        OnAccept = Delete })
    return "confirm"
end

function Page:SetFrameShown(frameID, shown)
    if Frames() then return Frames():SetFrameShown(frameID, shown) end
    local frame = Display().frames[frameID]
    if frame then frame.visible = shown ~= false end
    return frame and frame.visible
end

function Page:EnterLayout(state)
    local layout = Core.FloatingLayout
    if not (layout and layout.Enter) then return nil, "unavailable" end
    local ok, reason = layout:Enter()
    if not ok then
        local key = reason == "combat" and "SETTINGS.FLOATING_LAYOUT_COMBAT" or reason == "no-frames" and "SETTINGS.FLOATING_LAYOUT_EMPTY"
        local text = key and Core:Text(key) or ErrorText(reason)
        SetMessage(state, "top", text, COLORS.warning)
        -- The workbench defers repaints during combat; say it now as well.
        if reason == "combat" then Core:Print(text) end
        Refresh()
    end
    return ok, reason
end

function Page:ClearNPCLocations()
    local npc = Core.NPCLocations
    if not npc then return nil end
    Core.ItemConfirmation:Show({ text = Core:Text("SETTINGS.FLOATING_NPC_CLEAR_CONFIRM", npc:CountSelfCollected()),
        OnAccept = function() npc:Clear(); Refresh() end })
    return "confirm"
end

-- Small context menu for a frame row (right click): rename, copy, delete.
local function ContextMenu(parent)
    local menu = parent.floatingMenu
    if menu then return menu end
    menu = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Theme:ApplyPixelBackdrop(menu)
    menu:SetBackdropColor(unpack(COLORS.panel)); menu:SetBackdropBorderColor(unpack(COLORS.line))
    menu:SetFrameStrata("DIALOG")
    menu:SetFrameLevel((parent:GetFrameLevel() or 0) + 40)
    menu:EnableMouse(true)
    menu:SetToplevel(true)
    menu.buttons = {}
    for index = 1, 3 do
        local button = Theme:CreateButton(menu, 120, "", "secondary")
        button:SetPoint("TOPLEFT", Theme.Space.xxs, -Theme.Space.xxs - (index - 1) * Theme.Size.standard)
        button:SetPoint("RIGHT", -Theme.Space.xxs, 0)
        menu.buttons[index] = button
    end
    menu:Hide()
    parent.floatingMenu = menu
    return menu
end

function Page:OpenContextMenu(parent, state, frameID, anchor)
    local display = Display()
    local frame = display and display.frames[frameID]
    if not frame then return nil end
    local menu = ContextMenu(parent)
    local feed = IsFeed(frame)
    local feedLocked = feed and Feeds() and Feeds():GetProvider(frame.providerID) ~= nil
    local items = {
        { label = Core:Text("SETTINGS.FLOATING_RENAME"), disabled = feed,
            run = function() state.selected, state.focusRename = frameID, true; Refresh() end },
        { label = Core:Text("SETTINGS.FLOATING_COPY"), disabled = feed,
            run = function() Page:CopyFrame(state, frameID); Refresh() end },
        { label = Core:Text("SETTINGS.FLOATING_DELETE"), disabled = feedLocked, kind = "danger",
            run = function() Page:DeleteFrame(state, frameID); Refresh() end },
    }
    local width = 120
    for _, item in ipairs(items) do width = math.max(width, Kit:Measure(item.label) + 28) end
    for index, item in ipairs(items) do
        local button = menu.buttons[index]
        button.kind = item.kind or "secondary"
        button:SetText(item.label)
        button:SetEnabled(not item.disabled)
        button:SetState(item.disabled and "disabled" or "default")
        button:SetScript("OnClick", function(control)
            if control.state == "disabled" then return end
            menu:Hide()
            item.run()
        end)
    end
    menu:SetSize(width + Theme.Space.xxs * 2, #items * Theme.Size.standard + Theme.Space.xxs * 2)
    menu:ClearAllPoints()
    if anchor then menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", Theme.Space.md, 0)
    else menu:SetPoint("CENTER", parent, "CENTER", 0, 0) end
    menu.frameID = frameID
    menu:Show()
    if menu.Raise then menu:Raise() end
    return menu
end

---------------------------------------------------------------------------
-- Add items: one tab per data source (2026-12-18)
---------------------------------------------------------------------------
-- Each display.readings provider gets a tab (label = its title).  The tab
-- lists that provider's items (Search with the tab's query, paged through
-- nextCursor), grouped by the rows' `group`.  A provider returns one row per
-- scope (current / account / a character); rows of the same object are
-- merged into one item whose scope chooser offers exactly those scopes.
local function ObjectKey(ref)
    return table.concat({ ref.providerID, ref.itemType, tostring(ref.objectID), ref.variant or "" }, "\031")
end

local function ScopeKey(scope)
    if scope.kind == "character" then return "c:" .. tostring(scope.characterID) end
    if scope.kind == "account" then return "a:" .. tostring(scope.key) end
    return "current"
end
Page.ScopeKey = ScopeKey

-- Tab label: the provider's own providerTitle once seen in a search, else
-- the catalog title of the owning addon, else the owner's technical name.
local function CatalogTitle(owner)
    for _, addon in ipairs(Core.AddonCatalog or {}) do
        if addon.name == owner and type(addon.title) == "string" and addon.title ~= "" then return addon.title end
    end
end

-- Tabs: one per registered provider, sorted by title.  A provider not yet
-- searched is asked once for one row (limit 1) to learn its providerTitle;
-- the cache is dropped when providers change.
function Page:Tabs()
    local tabs = {}
    local cache = self._titles or {}
    self._titles = cache
    for providerID, descriptor in pairs(Readings()._providers or {}) do
        if cache[providerID] == nil then
            local probe = Readings():Search("", { providerID = providerID, limit = 1 })
            local group = probe.groups[1]
            cache[providerID] = group and not group.error and group.providerTitle ~= descriptor.owner and group.providerTitle or false
        end
        tabs[#tabs + 1] = { value = providerID,
            label = cache[providerID] or CatalogTitle(descriptor.owner) or descriptor.owner or providerID }
    end
    table.sort(tabs, function(left, right)
        if left.label ~= right.label then return left.label < right.label end
        return left.value < right.value
    end)
    return tabs
end

local function SearchKey(state)
    return table.concat({ state.tab or "", state.query or "", state.character or "all", state.profileKey or "", state.generation or 0 }, "\031")
end

local function PreviewRows(providerID, rows)
    local refs = {}
    for index, row in ipairs(rows) do refs[index] = row.ref end
    local previews = Readings():Preview(providerID, refs)
    for index, row in ipairs(rows) do row.preview = previews[index] end
end

-- Merge provider rows into items: { key, title, group, scopes = { { scope,
-- ref, preview, label } } } in first-seen order.
local function MergeRows(tab, rows)
    for _, row in ipairs(rows) do
        local key = ObjectKey(row.ref)
        local item = tab.byKey[key]
        if not item then
            item = { key = key, title = row.title or row.shortTitle or "", shortTitle = row.shortTitle,
                group = row.group, scopes = {}, byScope = {} }
            tab.byKey[key] = item
            tab.items[#tab.items + 1] = item
        end
        local scopeKey = ScopeKey(row.ref.scope)
        if not item.byScope[scopeKey] then
            item.byScope[scopeKey] = true
            item.scopes[#item.scopes + 1] = { key = scopeKey, ref = row.ref, preview = row.preview, title = row.title,
                shortTitle = row.shortTitle }
            -- A character-scoped row gives its title to the item when that is all we have.
            if row.ref.scope.kind ~= "account" and row.title then item.title = row.title end
        end
    end
end

local function Fetch(state, tab, cursor)
    local options = { providerID = state.tab, limit = Readings().SEARCH_GROUP_LIMIT, profileKey = state.profileKey }
    if cursor ~= nil then options.cursor = cursor end
    if state.character ~= "all" then options.characterIDs = { state.character } end
    local result = Readings():Search(state.query or "", options)
    local group = result.groups[1]
    tab.nextCursor = nil
    if not group then return end
    if group.error then tab.error = group.error; return end
    if group.providerTitle then
        tab.providerTitle = group.providerTitle
        Page._titles = Page._titles or {}
        Page._titles[state.tab] = group.providerTitle
    end
    PreviewRows(state.tab, group.rows)
    MergeRows(tab, group.rows)
    tab.nextCursor = group.nextCursor
end

-- RunSearch(state) -> the active tab's list (cached per tab/query/filter).
function Page:RunSearch(state)
    local key = SearchKey(state)
    if state.searchKey == key and state.search then return state.search end
    local tab = { providerID = state.tab, items = {}, byKey = {} }
    state.search, state.searchKey = tab, key
    if not state.tab or not Readings():GetProvider(state.tab) then return tab end
    Fetch(state, tab, nil)
    return tab
end

-- 展开更多: the next provider page, merged into the tab.
function Page:LoadMore(state)
    local tab = state.search
    if not tab or tab.nextCursor == nil then return end
    Fetch(state, tab, tab.nextCursor)
    return tab
end

-- The scope row an item currently adds: the player's choice, else the
-- first scope the provider offered.
function Page:ChosenScope(state, item)
    state.scopeChoice = state.scopeChoice or {}
    local wanted = state.scopeChoice[item.key]
    for _, scope in ipairs(item.scopes) do if scope.key == wanted then return scope end end
    return item.scopes[1]
end

function Page:AddResult(state, frameID, providerTitle, row)
    local index, code = Readings():AddItem(frameID, row.ref, { title = row.title, shortTitle = row.shortTitle,
        providerTitle = providerTitle })
    if not index then SetMessage(state, "search", ErrorText(code)); return nil, code end
    local frame = Display().frames[frameID]
    SetMessage(state, "search", Core:Text("SETTINGS.FLOATING_ADDED", row.title or row.shortTitle or "", frame and frame.name or ""),
        COLORS.accent)
    if Frames() then Frames():MarkDirty({ frameID }) end
    return index
end

---------------------------------------------------------------------------
-- Rendering: top bar
---------------------------------------------------------------------------
local function Top(form, state, display)
    local enabled = display.enabled ~= false
    form:Check(Core:Text("SETTINGS.FLOATING_ENABLED"), enabled, function(value)
        if Frames() then Frames():SetEnabled(value) else display.enabled = value end
    end, { key = "floating.enabled" })
    local layout = Core.FloatingLayout
    local available = layout and type(layout.Enter) == "function"
    local combat = InCombat()
    local hint
    if not available then hint = Core:Text("SETTINGS.FLOATING_COMING_SOON")
    elseif combat then hint = Core:Text("SETTINGS.FLOATING_LAYOUT_COMBAT") end
    local actions = {
        { label = Core:Text("SETTINGS.FLOATING_EDIT_LAYOUT"), kind = "primary", key = "floating.layout",
            disabled = not available or combat or not enabled, hint = hint,
            onClick = function() Page:EnterLayout(state) end },
        { label = Core:Text("SETTINGS.FLOATING_DEFAULTS_LINK"), key = "floating.defaults",
            onClick = function() Page:OpenAppearance(Page.DEFAULTS_ID) end },
    }
    for _, template in ipairs(Readings():FrameTemplates()) do
        local descriptor = template.descriptor
        actions[#actions + 1] = {
            label = Core:Text("SETTINGS.FLOATING_TEMPLATE", template.name),
            key = "floating.template:" .. descriptor.providerID,
            onClick = function()
                local id, code = Readings():ApplyFrameTemplate(descriptor)
                if id then
                    SetMessage(state, nil)
                    state.selected, state.focusRename = id, nil
                    if display.enabled == false then Frames():SetEnabled(true) end
                    if not display.frames[id].visible then Frames():SetFrameShown(id, true) end
                else
                    SetMessage(state, "top", code == "unavailable" and Core:Text("SETTINGS.FLOATING_UNAVAILABLE") or ErrorText(code))
                end
                Refresh()
            end,
        }
    end
    form:Buttons(actions)
    if available and combat then form:Note(Core:Text("SETTINGS.FLOATING_LAYOUT_COMBAT"), COLORS.warning).settingKey = "floating.combat" end
    if not enabled then form:Note(Core:Text("SETTINGS.FLOATING_DISABLED_NOTE"), COLORS.warning) end
    ShowMessage(form, state, "top")
end

---------------------------------------------------------------------------
-- Frame list
---------------------------------------------------------------------------
local function ListRow(form, parent, state, display, frameID, width)
    local frame = display.frames[frameID]
    local row = form:Take("floating-frame-row")
    local selected = state.selected == frameID
    local meta = FrameMeta(frame)
    local metaWidth = math.min(math.floor(width * 0.45), Kit:Measure(meta, Theme.Font.assist) + 4)
    row.eye:ClearAllPoints(); row.eye:SetPoint("LEFT", 8, 0); row.eye:SetSize(BOX, Kit.LIST_ROW)
    row.eye:SetChecked(frame.visible ~= false)
    row.eye:SetScript("OnClick", function(control)
        Page:SetFrameShown(frameID, not control:GetChecked())
        Refresh()
    end)
    Theme:BindTooltip(row.eye, Core:Text("SETTINGS.FLOATING_EYE"), { Core:Text("SETTINGS.FLOATING_EYE_NOTE") })
    row.meta:ClearAllPoints(); row.meta:SetPoint("RIGHT", -6, 0); row.meta:SetWidth(metaWidth); row.meta:SetText(meta)
    row.name:ClearAllPoints(); row.name:SetPoint("LEFT", 8 + BOX + Kit.GAP, 0); row.name:SetPoint("RIGHT", row.meta, "LEFT", -Kit.GAP, 0)
    row.name:SetText(FrameTitle(frame, frameID))
    row.name:SetTextColor(unpack(selected and COLORS.accent or (frame.visible == false and COLORS.muted or COLORS.text)))
    row.marker:SetShown(selected)
    row:SetBackdropColor(unpack(selected and COLORS.selected or { 0, 0, 0, 0 }))
    row.frameID = frameID
    row.settingKey = "floating.frame:" .. frameID
    Theme:BindTooltip(row, FrameTitle(frame, frameID), { meta, Core:Text("SETTINGS.FLOATING_LIST_HINT") })
    row:SetScript("OnClick", function(control, button)
        if button == "RightButton" then Page:OpenContextMenu(parent, state, control.frameID, control); return end
        state.selected = control.frameID
        Refresh()
    end)
    form:At(row, 0, form.y, width, Kit.LIST_ROW)
    form:Advance(Kit.LIST_ROW, 2)
    return row
end

local function FrameList(form, parent, state, display, order, width)
    local heading = form:Heading(Core:Text("SETTINGS.FLOATING_FRAMES"))
    heading.settingKey = "floating.framesHeading"
    form:Buttons({ { label = Core:Text("SETTINGS.FLOATING_NEW_FRAME"), key = "floating.new", minWidth = width,
        onClick = function() Page:CreateFrame(state); Refresh() end } })
    ShowMessage(form, state, "frames")
    for _, frameID in ipairs(order) do ListRow(form, parent, state, display, frameID, width) end
    if #order == 0 then form:Note(Core:Text("SETTINGS.FLOATING_NO_FRAMES")) end
end

local function ChoiceRow(form, state, display, order, frameTitle)
    local row = form:Take("floating-choice")
    local options = {}
    for _, frameID in ipairs(order) do
        local frame = display.frames[frameID]
        options[#options + 1] = { value = frameID, label = FrameTitle(frame, frameID) .. " · " .. FrameMeta(frame) }
    end
    local labelWidth = math.min(math.floor(form.width * 0.5), Kit:Measure(frameTitle, Theme.Font.section) + Kit.LABEL_GAP)
    row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", 0, 0)
    row.label:SetWidth(math.max(1, labelWidth - Kit.LABEL_GAP)); row.label:SetHeight(Kit.ROW); row.label:SetText(frameTitle)
    row.choice:SetOptions(options); row.choice:SetValue(state.selected)
    row.choice:SetOnValueChanged(function(value) state.selected = value; Refresh() end)
    row.choice:ClearAllPoints(); row.choice:SetPoint("TOPLEFT", labelWidth, 0)
    local _, _, height = row.choice:Layout(math.max(1, form.width - labelWidth))
    row.settingKey = "floating.frameChoice"
    row:Show(); row.choice:Show()
    form:At(row, 0, form.y, form.width, height)
    form:Advance(height)
    return row
end

---------------------------------------------------------------------------
-- Current frame: items
---------------------------------------------------------------------------
local function PlaceButton(button, label, x, width, enabled, hint, onClick)
    button:ClearAllPoints()
    button:SetPoint("BOTTOMLEFT", x, 2)
    button:SetSize(width, SMALL)
    button:SetText(label)
    button:SetEnabled(enabled)
    button:SetState(enabled and "default" or "disabled")
    if hint then Theme:BindTooltip(button, hint, nil) else Theme:ClearTooltip(button) end
    button:SetScript("OnClick", function(control) if control.state ~= "disabled" then onClick() end end)
    button:Show()
end

local function ItemStatus(model)
    if model.settingsText then return model.settingsText end
    if model.state == "pending" then return Core:Text("SETTINGS.FLOATING_PENDING") end
    if model.observedAt then return Core:Text("FLOATING.TOOLTIP_OBSERVED", FormatObserved(model.observedAt)) end
    return ""
end

local function ItemRow(form, state, frameID, model, count)
    local row = form:Take("floating-item")
    local width, pad = form.width, Theme.Space.xs
    local top, lineHeight = 24, SMALL + 4
    local height = top + lineHeight + 4
    -- Line 1: who · item ........ value
    local valueText = model.text or ""
    local valueWidth = math.min(math.floor(width * 0.4), Kit:Measure(valueText) + 4)
    row.value:ClearAllPoints(); row.value:SetPoint("TOPRIGHT", -pad, -4); row.value:SetWidth(valueWidth); row.value:SetHeight(20)
    row.value:SetText(valueText)
    row.value:SetTextColor(unpack(model.muted and COLORS.muted or COLORS.text))
    local whoText = ColoredCharacter(model.ref.scope)
    local whoWidth = math.min(math.floor(width * 0.3), Kit:Measure(whoText, Theme.Font.assist) + 4)
    row.who:ClearAllPoints(); row.who:SetPoint("TOPLEFT", pad, -6); row.who:SetWidth(whoWidth); row.who:SetHeight(18)
    row.who:SetText(whoText)
    local title = (model.label and model.label.title) or model.title
    row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", pad + whoWidth + Kit.GAP, -4)
    row.label:SetWidth(math.max(1, width - pad * 2 - whoWidth - valueWidth - Kit.GAP * 2)); row.label:SetHeight(20)
    row.label:SetText(title)
    -- Line 2: status ........ [scope] [^] [v] [x]
    local index = model.index
    local scope = model.ref.scope
    local currentID = Readings():GetCurrentCharacterID()
    local scopeLabel, nextScope
    if scope.kind == "current" and currentID then
        local current = Core.Characters:Get(currentID)
        scopeLabel = Core:Text("ITEM_ACTIONS.PIN_SPECIFIED", current and Core.Characters:DisplayName(current, { nameMode = "short" }) or "")
        nextScope = { kind = "character", characterID = currentID }
    elseif scope.kind == "character" and scope.characterID == currentID then
        scopeLabel, nextScope = Core:Text("ITEM_ACTIONS.PIN_FOLLOW_CURRENT"), { kind = "current" }
    end
    local x = width - pad
    local buttons = {
        { button = row.remove, label = "x", hint = Core:Text("SETTINGS.FLOATING_REMOVE"), enabled = true,
            run = function() Readings():RemoveItem(frameID, index); SetMessage(state, nil) end },
        { button = row.down, label = "v", hint = Core:Text("SETTINGS.FLOATING_MOVE_DOWN"), enabled = index < count,
            run = function() Readings():MoveItem(frameID, index, index + 1) end },
        { button = row.up, label = "^", hint = Core:Text("SETTINGS.FLOATING_MOVE_UP"), enabled = index > 1,
            run = function() Readings():MoveItem(frameID, index, index - 1) end },
    }
    for _, item in ipairs(buttons) do
        x = x - SMALL
        PlaceButton(item.button, item.label, x, SMALL, item.enabled, item.hint, function()
            item.run()
            if Frames() then Frames():MarkDirty({ frameID }) end
            Refresh()
        end)
        x = x - 2
    end
    if scopeLabel then
        local scopeWidth = math.min(Kit:Measure(scopeLabel, Theme.Font.body) + 20, math.max(40, x - pad - 40))
        x = x - Kit.GAP - scopeWidth
        PlaceButton(row.scope, scopeLabel, x, scopeWidth, true, Core:Text("SETTINGS.FLOATING_SCOPE_HINT"), function()
            local ok, code = Readings():SetItemScope(frameID, index, nextScope)
            if not ok then SetMessage(state, "items", ErrorText(code)) else SetMessage(state, nil) end
            Refresh()
        end)
    else
        row.scope:Hide()
    end
    row.status:ClearAllPoints(); row.status:SetPoint("BOTTOMLEFT", pad, 2 + (SMALL - 18) / 2)
    row.status:SetWidth(math.max(1, x - pad - Kit.GAP)); row.status:SetHeight(18)
    row.status:SetText(ItemStatus(model))
    row.status:SetShown(x - pad - Kit.GAP >= 24)
    local tooltip = { title }
    for _, line in ipairs({ model.text, ItemStatus(model), model.providerTitle and Core:Text("FLOATING.TOOLTIP_SOURCE", model.providerTitle) }) do
        if line and line ~= "" then tooltip[#tooltip + 1] = line end
    end
    Theme:BindTooltip(row, CharacterLabel(scope), tooltip)
    row.itemIndex, row.frameID = index, frameID
    row.settingKey = "floating.item:" .. index
    form:At(row, 0, form.y, width, height)
    form:Advance(height, Theme.Space.xxs)
    return row
end

local function Items(form, state, frameID, frame)
    form:Heading(Core:Text("SETTINGS.FLOATING_ITEMS"), "items")
    local profile = Readings():TemplateProfile(frame)
    if profile then
        form:Note(Core:Text("SETTINGS.FLOATING_PROFILE", profile))
        local key = frame.templateKey
        form:Buttons({ { label = Core:Text("SETTINGS.FLOATING_PROFILE_RESET"), key = "floating.profileReset",
            onClick = function()
                local ok, code = Readings():ResetTemplate(frameID, key)
                SetMessage(state, "items", not ok and ErrorText(code) or nil)
                Refresh()
            end } })
    end
    ShowMessage(form, state, "items")
    local model = Readings():GetDisplay(frameID)
    local items = model and model.items or {}
    if #items == 0 then
        form:Note(Core:Text("SETTINGS.FLOATING_EMPTY_FRAME")).settingKey = "floating.empty"
        return
    end
    for _, item in ipairs(items) do ItemRow(form, state, frameID, item, #items) end
    form:Note(Core:Text("SETTINGS.FLOATING_ITEMS_LIMIT", #frame.items, Readings().LIMITS.itemsPerFrame))
end

---------------------------------------------------------------------------
-- Current frame: add items (one tab per data source)
---------------------------------------------------------------------------
local function CharacterOptions()
    local options = { { value = "all", label = Core:Text("SETTINGS.FLOATING_ALL_CHARACTERS") } }
    for _, character in ipairs(Core.Characters:GetAll() or {}) do
        options[#options + 1] = { value = character.id, label = Core.Characters:DisplayName(character, { nameMode = "short" }) }
    end
    return options
end

-- Scope chooser label: 指定 <char> / 跟随当前角色 / 账号.
local function ScopeOptionLabel(scope)
    if scope.kind == "current" then return Core:Text("ITEM_ACTIONS.PIN_FOLLOW_CURRENT") end
    if scope.kind == "account" then return Core:Text("SETTINGS.FLOATING_SCOPE_ACCOUNT") end
    local character = Core.Characters:Get(scope.characterID)
    local name = character and Core.Characters:DisplayName(character, { nameMode = "short" }) or Core:Text("CORE.UNKNOWN_CHARACTER")
    return Core:Text("ITEM_ACTIONS.PIN_SPECIFIED", name)
end
Page.ScopeOptionLabel = ScopeOptionLabel

-- Scopes an item can be added with.  A provider offering "current" also
-- serves the current character by ID, so 指定 <current> is offered too.
local function ScopeChoices(item)
    local choices, seen = {}, {}
    for _, scope in ipairs(item.scopes) do
        choices[#choices + 1] = scope
        seen[scope.key] = true
    end
    local currentID = Readings():GetCurrentCharacterID()
    if currentID and seen.current and not seen["c:" .. currentID] then
        for index, scope in ipairs(choices) do
            if scope.key == "current" then
                local ref = Core.Defaults:Copy(scope.ref)
                ref.scope = { kind = "character", characterID = currentID }
                table.insert(choices, index + 1, { key = "c:" .. currentID, ref = ref, preview = scope.preview,
                    title = scope.title, shortTitle = scope.shortTitle })
                break
            end
        end
    end
    return choices
end
Page.ScopeChoices = ScopeChoices

local function ChosenChoice(state, item, choices)
    state.scopeChoice = state.scopeChoice or {}
    local wanted = state.scopeChoice[item.key]
    for _, choice in ipairs(choices) do if choice.key == wanted then return choice end end
    return choices[1]
end

local function ResultRow(form, state, frameID, frame, tab, item, index)
    local row = form:Take("floating-result")
    local width, pad = form.width, Theme.Space.xs
    local choices = ScopeChoices(item)
    local choice = ChosenChoice(state, item, choices)
    local pinned = false
    for _, id in ipairs(Readings():FindRef(choice.ref)) do if id == frameID then pinned = true end end
    local label = pinned and Core:Text("SETTINGS.FLOATING_ALREADY_ADDED") or Core:Text("SETTINGS.FLOATING_ADD_TO", frame.name or frameID)
    local buttonWidth = math.min(math.floor(width * 0.45), Kit:Measure(label) + 20)
    local value = choice.preview and choice.preview.text or ""
    local valueWidth = math.min(math.floor(width * 0.25), Kit:Measure(value) + 4)
    local options, scopeWidth = {}, 0
    for _, option in ipairs(choices) do
        local text = ScopeOptionLabel(option.ref.scope)
        options[#options + 1] = { value = option.key, label = text }
        scopeWidth = math.max(scopeWidth, Kit:Measure(text) + 36)
    end
    scopeWidth = math.min(scopeWidth, 180)
    local titleWidth = width - pad * 2 - scopeWidth - valueWidth - buttonWidth - Kit.GAP * 3
    -- One line while the title stays readable; else title + value over
    -- scope + button.
    local stacked = titleWidth < 96
    local height = stacked and (24 + SMALL + 8) or (SMALL + 8)
    row.who:Hide()
    row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT", pad, -6); row.label:SetHeight(20)
    row.label:SetText(item.title)
    row.value:ClearAllPoints(); row.value:SetHeight(20); row.value:SetWidth(valueWidth); row.value:SetText(value)
    row.value:SetTextColor(unpack(choice.preview and choice.preview.toneKey == "muted" and COLORS.muted or COLORS.text))
    local scope, button = row.scope, row.add
    scope:ClearAllPoints(); button:ClearAllPoints()
    if stacked then
        row.label:SetWidth(math.max(1, width - pad * 2 - valueWidth - Kit.GAP))
        row.value:SetPoint("TOPRIGHT", -pad, -6)
        scope:SetPoint("BOTTOMLEFT", pad, 4)
        button:SetPoint("BOTTOMRIGHT", -pad, 4)
        scopeWidth = math.min(scopeWidth, math.max(60, width - pad * 2 - buttonWidth - Kit.GAP))
    else
        row.label:SetWidth(math.max(1, titleWidth))
        button:SetPoint("TOPRIGHT", -pad, -4)
        row.value:SetPoint("TOPRIGHT", -pad - buttonWidth - Kit.GAP, -6)
        scope:SetPoint("TOPLEFT", pad + titleWidth + Kit.GAP, -4)
    end
    scope:SetSize(scopeWidth, SMALL)
    scope:SetOptions(options)
    scope:SetValue(choice.key)
    local single = #options <= 1
    scope:SetEnabled(not single)
    scope:SetState(single and "disabled" or "default")
    scope:SetOnValueChanged(function(nextValue)
        state.scopeChoice = state.scopeChoice or {}
        state.scopeChoice[item.key] = nextValue
        Refresh()
    end)
    scope:Show()
    button:SetSize(buttonWidth, SMALL)
    button:SetText(label)
    button:SetEnabled(not pinned)
    button:SetState(pinned and "disabled" or "default")
    button:SetScript("OnClick", function(control)
        if control.state == "disabled" then return end
        Page:AddResult(state, frameID, tab.providerTitle, choice)
        Refresh()
    end)
    Theme:BindTooltip(row, item.title, { ScopeOptionLabel(choice.ref.scope), tab.providerTitle })
    row.result, row.item, row.choice = choice, item, choice
    row.settingKey = "floating.result:" .. tab.providerID .. ":" .. index
    form:At(row, 0, form.y, width, height)
    form:Advance(height, Theme.Space.xxs)
    return row
end

local function TabBar(form, state, tabs)
    local row = form:Take("floating-tabs")
    row.choice:SetOptions(tabs)
    row.choice:SetValue(state.tab)
    row.choice:SetOnValueChanged(function(value)
        state.tab = value
        SetMessage(state, nil)
        Refresh()
    end)
    row.choice:ClearAllPoints(); row.choice:SetPoint("TOPLEFT", 0, 0)
    local mode, _, height = row.choice:Layout(form.width)
    row.mode = mode
    row.settingKey = "floating.sourceTabs"
    row:Show(); row.choice:Show()
    form:At(row, 0, form.y, form.width, height)
    form:Advance(height)
    return row
end

local function AddItems(form, state, frameID, frame)
    form:Heading(Core:Text("SETTINGS.FLOATING_ADD"), "add")
    local tabs = Page:Tabs()
    if #tabs == 0 then
        form:Note(Core:Text("SETTINGS.FLOATING_NO_PROVIDERS")).settingKey = "floating.noResults"
        return
    end
    local valid = false
    for _, tab in ipairs(tabs) do if tab.value == state.tab then valid = true end end
    if not valid then state.tab = tabs[1].value end
    state.profileKey = state.tab == frame.templateProvider and frame.templateKey or nil
    -- Run the active tab first: it learns the provider title for the label.
    local tab = Page:RunSearch(state)
    tabs = Page:Tabs()
    TabBar(form, state, tabs)
    -- Search within the tab, then the character filter.
    local search = form:Take("floating-search")
    local inputWidth = math.min(form.width, 320)
    search.input:ClearAllPoints(); search.input:SetPoint("LEFT", 0, 0); search.input:SetWidth(inputWidth)
    search.input.placeholder:SetText(Core:Text("SETTINGS.FLOATING_SEARCH_TAB"))
    if not search.input:HasFocus() and search.input:GetText() ~= (state.query or "") then search.input:SetValue(state.query or "") end
    search.input.placeholder:SetShown((search.input:GetText() or "") == "")
    search.input.onSearch = function(text) state.query = text or ""; Refresh() end
    search.settingKey = "floating.search"
    form:At(search, 0, form.y, inputWidth, Kit.ROW)
    form:Advance(Kit.ROW)
    local characterLabel = Core:Text("SETTINGS.FLOATING_FILTER_CHARACTER")
    local characters = CharacterOptions()
    local known = {}
    for _, option in ipairs(characters) do known[option.value] = true end
    if not known[state.character] then state.character = "all" end
    form:LabelWidth({ characterLabel }, 140)
    form:Dropdown(characterLabel, state.character, characters, function(value) state.character = value end,
        { key = "floating.filterCharacter", maxWidth = 220 })
    form.labelWidth = nil
    ShowMessage(form, state, "search")
    if tab.error then
        form:Note(Core:Text("SETTINGS.FLOATING_SEARCH_FAILED", tab.error), COLORS.danger).settingKey = "floating.searchFailed"
        return
    end
    if #tab.items == 0 then
        form:Note(Core:Text("SETTINGS.FLOATING_NO_RESULTS")).settingKey = "floating.noResults"
        return
    end
    -- Grouped by the provider's `group`, groups in first-seen order.
    local groups, byGroup = {}, {}
    for index, item in ipairs(tab.items) do
        local name = item.group or ""
        if not byGroup[name] then byGroup[name] = {}; groups[#groups + 1] = name end
        table.insert(byGroup[name], { item = item, index = index })
    end
    for _, name in ipairs(groups) do
        if name ~= "" then
            form:Note(name, COLORS.accent).settingKey = "floating.group:" .. tab.providerID .. ":" .. name
        end
        for _, entry in ipairs(byGroup[name]) do ResultRow(form, state, frameID, frame, tab, entry.item, entry.index) end
    end
    if tab.nextCursor ~= nil then
        form:Buttons({ { label = Core:Text("SETTINGS.FLOATING_MORE"), key = "floating.more:" .. tab.providerID,
            onClick = function() Page:LoadMore(state); Refresh() end } })
    end
end

---------------------------------------------------------------------------
-- Detail pane
---------------------------------------------------------------------------
local function FrameHeader(form, state, frameID, frame, feed, display, order)
    if not feed then
        local row = form:Input(Core:Text("SETTINGS.FLOATING_NAME"), frame.name, function(text)
            local ok, code = Readings():RenameFrame(frameID, text)
            if not ok then return false, ErrorText(code) end
            if Frames() then Frames():MarkDirty({ frameID }) end
            return true, frame.name
        end, { key = "floating.rename", width = math.min(form.width, 220) })
        if state.focusRename then
            state.focusRename = nil
            row.input:SetFocus()
        end
    else
        local registered = Feeds() and Feeds():GetProvider(frame.providerID) ~= nil
        form:Note(Core:Text("SETTINGS.FLOATING_FEED_NOTE", FrameTitle(frame, frameID)))
        if not registered then form:Note(Core:Text("SETTINGS.FLOATING_FEED_MISSING"), COLORS.warning) end
    end
    form:Check(Core:Text("SETTINGS.FLOATING_SHOW_FRAME"), frame.visible ~= false,
        function(value) Page:SetFrameShown(frameID, value) end, { key = "floating.visible" })
    -- Order within its group (item frames stay above feed frames).
    local group, position = {}, nil
    for _, id in ipairs(order) do
        if IsFeed(display.frames[id]) == feed then
            group[#group + 1] = id
            if id == frameID then position = #group end
        end
    end
    local function Move(delta)
        local targetID = group[position + delta]
        local toIndex
        for index, id in ipairs(display.frameOrder) do if id == targetID then toIndex = index end end
        if toIndex then Readings():MoveFrame(frameID, toIndex) end
        Refresh()
    end
    local feedLocked = feed and Feeds() and Feeds():GetProvider(frame.providerID) ~= nil
    form:Buttons({
        { label = Core:Text("SETTINGS.FLOATING_MOVE_UP"), key = "floating.frameUp", disabled = not position or position <= 1,
            onClick = function() Move(-1) end },
        { label = Core:Text("SETTINGS.FLOATING_MOVE_DOWN"), key = "floating.frameDown", disabled = not position or position >= #group,
            onClick = function() Move(1) end },
        not feed and { label = Core:Text("SETTINGS.FLOATING_COPY"), key = "floating.copy",
            onClick = function() Page:CopyFrame(state, frameID); Refresh() end } or false,
        { label = Core:Text("SETTINGS.FLOATING_DELETE"), kind = "danger", key = "floating.delete", disabled = feedLocked,
            hint = feedLocked and Core:Text("SETTINGS.FLOATING_FEED_DELETE_BLOCKED") or nil,
            onClick = function() Page:DeleteFrame(state, frameID); Refresh() end },
    })
end

-- Appearance and display conditions live on 悬浮框 · 外观 (2026-12-18);
-- this page links there with the frame selected.
local function AppearanceLink(form, frameID)
    form:Rule()
    form:Buttons({ { label = Core:Text("SETTINGS.FLOATING_APPEARANCE_LINK"), key = "floating.appearanceLink",
        onClick = function() Page:OpenAppearance(frameID) end } })
    form:Note(Core:Text("SETTINGS.FLOATING_APPEARANCE_LINK_NOTE")).settingKey = "floating.appearanceLinkNote"
end

local function Detail(form, state, display, order, narrow)
    local selected = state.selected
    local frame = selected and display.frames[selected]
    if not frame then
        if narrow and #order > 0 then ChoiceRow(form, state, display, order, Core:Text("SETTINGS.FLOATING_FRAMES")) end
        form:Note(Core:Text("SETTINGS.FLOATING_SELECT_HINT"))
        return
    end
    local feed = IsFeed(frame)
    local title = FrameTitle(frame, selected)
    if narrow then ChoiceRow(form, state, display, order, title)
    else form:Heading(title, "frame", COLORS.text).settingKey = "floating.title" end
    FrameHeader(form, state, selected, frame, feed, display, order)
    AppearanceLink(form, selected)
    if not feed then
        form:Rule()
        local code = Readings():TemplateError(frame)
        if code then
            form:Note(ErrorText(code), COLORS.danger)
            return
        end
        Items(form, state, selected, frame)
        form:Rule()
        AddItems(form, state, selected, frame)
    end
end

local function DataSection(form)
    local npc = Core.NPCLocations
    if not npc then return end
    form:Rule()
    form:Heading(Core:Text("SETTINGS.FLOATING_DATA"), "data")
    local count = npc:CountSelfCollected()
    form:Buttons({ { label = Core:Text("SETTINGS.FLOATING_NPC_CLEAR"), kind = "danger", key = "floating.npcClear",
        disabled = count == 0, onClick = function() Page:ClearNPCLocations() end } })
    form:Note(Core:Text("SETTINGS.FLOATING_NPC_NOTE", count)).settingKey = "floating.npcNote"
end

local function ListWidth(display, order)
    local widest = Kit:Measure(Core:Text("SETTINGS.FLOATING_NEW_FRAME")) + 28
    for _, frameID in ipairs(order) do
        local frame = display.frames[frameID]
        widest = math.max(widest, Kit:Measure(FrameTitle(frame, frameID)) + Kit:Measure(FrameMeta(frame), Theme.Font.assist)
            + BOX + Kit.GAP * 3 + 20)
    end
    return math.max(LIST_MIN, math.min(LIST_MAX, widest))
end
Page.LIST_MIN, Page.DETAIL_MIN, Page.PANE_GAP = LIST_MIN, DETAIL_MIN, PANE_GAP

Kit.pages.floating = {
    titleKey = "SETTINGS.NAV_FLOATING_CONTENT",
    Render = function(form, parent)
        local state = State(parent)
        if parent.floatingMenu then parent.floatingMenu:Hide() end
        local display = Display()
        if not (display and Frames()) then
            form:Note(Core:Text("SETTINGS.FLOATING_UNAVAILABLE"), COLORS.warning)
            return
        end
        if Page.contentSelected then state.selected, Page.contentSelected = Page.contentSelected, nil end
        Top(form, state, display)
        local order = OrderedFrames(display)
        if not (state.selected and display.frames[state.selected]) then
            state.selected = order[1]
        end
        local listWidth = ListWidth(display, order)
        local narrow = form.width < listWidth + DETAIL_MIN + PANE_GAP
        state.narrow = narrow
        form:Space(Theme.Space.xs)
        if narrow then
            -- Narrow pane: the frame list becomes a choice beside the title.
            form:Buttons({ { label = Core:Text("SETTINGS.FLOATING_NEW_FRAME"), key = "floating.new",
                onClick = function() Page:CreateFrame(state); Refresh() end } })
            ShowMessage(form, state, "frames")
            if #order == 0 then form:Note(Core:Text("SETTINGS.FLOATING_NO_FRAMES")) end
            Detail(form, state, display, order, true)
        else
            local top = form.y
            local list = form:Sub(0, listWidth)
            FrameList(list, parent, state, display, order, listWidth)
            local detail = form:Sub(listWidth + PANE_GAP, form.width - listWidth - PANE_GAP)
            detail.y = top
            Detail(detail, state, display, order, false)
            local divider = form:Take("fields-divider")
            divider.settingKey = "floating.paneDivider"
            form:At(divider, listWidth + PANE_GAP / 2, top, 1, math.max(list.y, detail.y) - top)
            form:Join(list, detail)
        end
        DataSection(form)
    end,
}

---------------------------------------------------------------------------
-- Live updates: readings, feed frames and providers repaint the open page.
---------------------------------------------------------------------------
local function Repaint(searchChanged)
    if searchChanged then Page._titles = nil end
    local frame = AccountView.frame
    if not (frame and frame.instances and frame.instances.settings) then return end
    if searchChanged then
        local state = frame.instances.settings.floatingState
        if state then state.generation = (state.generation or 0) + 1 end
    end
    if AccountView.activePageID == "settings" and Kit:CurrentTarget() == "floating" then
        AccountView:NotifyPageChanged("settings")
    end
end

local function Subscribe()
    if Page._subscribed then return end
    local readings, feeds = Readings(), Feeds()
    if not readings then return end
    Page._subscribed = true
    readings:Subscribe(function() Repaint(false) end)
    if feeds then feeds:Subscribe(function() Repaint(false) end) end
end
Subscribe()
Core.Events:Register("CORE_READY", Page, function() Subscribe() end)
for _, eventName in ipairs({ "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED", "BUSINESS_CONTRACT_CHANGED" }) do
    Core.Events:Register(eventName, Page, function(_, descriptor)
        if type(descriptor) == "table" and (descriptor.name == "display.readings" or descriptor.name == "display.feeds") then
            Repaint(true)
        end
    end)
end
