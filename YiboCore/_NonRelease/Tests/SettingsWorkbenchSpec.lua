-- settings-workbench:2 acceptance on the real target manifests (synthetic client).
--  1. Every Core settings page on Mists / Forever / Retail × zh / en ×
--     0 / 1 / 25 / 60 characters (Forever characters saved with realm ""),
--     at the default 800×544 shell and at a narrow shell: no page error, no
--     row or control past the content width, measured header labels fit.
--  2. 角色: select, short name, hide, move (up/down/top/bottom), delete on the
--     last list page, current-character protection.
--  3. Legacy settings target IDs and business / addon-settings:* targets.
--  4. 页面与入口 恢复默认 uses the registered default channels.
--  5. 字段与悬停: hover ⊆ main, IsAvailable, groups, layout mode, bulk, 恢复默认.
--  6. A business addon registering / unregistering while 字段与悬停 is open.
--  7. A business settings panel whose CreateSettingsPanel errors.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/SettingsWorkbenchSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; if not value then error(label, 2) end end

local CORE_PAGES = { "general", "window", "roster", "ordering", "entries", "fields", "bar", "floating", "floatingAppearance" }
local CLASSES = { "MAGE", "WARRIOR", "PRIEST", "HUNTER", "ROGUE", "DRUID" }

local function Roster(target, count)
    local byID, seenOrder, order = {}, {}, {}
    local realm = target == "Forever" and "" or "Realm"
    for index = 1, count do
        local id = string.format("Player-SW-%03d", index)
        byID[id] = { id = id, name = (index % 3 == 0 and "天堂 " or "Char") .. index, realm = realm,
            class = CLASSES[(index - 1) % #CLASSES + 1], level = (index * 7) % 90 + 1,
            lastSeenAt = 1796310000 + index, seenOrder = index }
        seenOrder[id] = index
        order[index] = id
    end
    return { schemaVersion = 12, characters = { byID = byID, seenOrder = seenOrder, aliases = {} },
        settings = { accountView = { customCharacterOrder = order, hiddenCharacters = {} } } }
end

local popups
local function Configure(locale, screen, count)
    return function(env)
        env.GetLocale = function() return locale end
        env.UIParent:SetSize(screen[1], screen[2])
        getmetatable(env.UIParent).__index.GetRegions = function() end
        env.GetRealmName = function() return env.WOW_PROJECT_ID == 18 and "" or "Realm" end
        env.StaticPopup_Show = function(which, text, _, data)
            popups[#popups + 1] = { which = which, text = text, data = data }
            return {}
        end
        env.TEST_GUID = "Player-SW-Current"
    end
end

local function Start(target, locale, count, screen)
    popups = {}
    -- Boot clean (a hand-made save lacks the client identity stamp that Core
    -- correctly refuses), then seed the roster into the live database.
    local env, core, event, flush = Boot(target, nil, nil, Configure(locale, screen or { 1280, 720 }, count))
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    assert(core:IsInitialized(), target .. " Core initialized")
    local db = core.Database:GetDB()
    local seeded = Roster(target, count)
    if count == 0 then
        db.characters.byID, db.characters.seenOrder = {}, {}
    elseif count == 1 then
        -- The logged-in character is the only one.
        local currentID = core.Characters:GetCurrentID()
        for id in pairs(db.characters.byID) do if id ~= currentID then db.characters.byID[id] = nil end end
        seeded.settings.accountView.customCharacterOrder = { currentID }
    else
        local currentID = core.Characters:GetCurrentID()
        for id, record in pairs(seeded.characters.byID) do db.characters.byID[id] = record end
        for id, value in pairs(seeded.characters.seenOrder) do db.characters.seenOrder[id] = value end
        table.insert(seeded.settings.accountView.customCharacterOrder, 1, currentID)
    end
    db.settings.accountView.customCharacterOrder = count == 0 and {} or seeded.settings.accountView.customCharacterOrder
    db.settings.accountView.hiddenCharacters = {}
    core.Characters:InvalidateAllCache()
    return env, core, event, flush
end

-- Business fixture: a page with grouped fields, hover, view modes and an entry.
local function RegisterFixture(core, name, pageID, options)
    options = options or {}
    assert(core:RegisterAddon(name, { requiredAPI = 13 }))
    local preview = { alpha = true, beta = false, gamma = true }
    local fields = {
        { id = "alpha", title = "Alpha column", group = "Group A", defaultVisible = true, defaultPreviewVisible = true },
        { id = "beta", title = "Beta column", group = "Group A", defaultVisible = false, defaultPreviewVisible = false },
        { id = "gamma", title = "Gamma column", group = "Group B", defaultVisible = true, defaultPreviewVisible = true },
        { id = "hidden", title = "Never available", group = "Group B", IsAvailable = function() return false end },
    }
    local page = assert(core.AccountView:RegisterPage(name, {
        id = pageID, title = options.title or pageID, previewEnabled = true,
        fieldOrder = 1,
        GetFieldDefinitions = function() return fields end,
        GetPreviewFields = function() return core.Defaults:Copy(preview) end,
        SetPreviewFieldVisible = function(id, visible) preview[id] = visible == true end,
        viewModes = { { id = "rows", title = "Rows" }, { id = "columns", title = "Columns" } },
        settings = options.settings,
        Create = function() end, Refresh = function() end,
    }))
    local entry = assert(core.Entry:RegisterBusinessEntry(name, { id = name, pageID = pageID, text = pageID,
        defaultChannels = { minimap = false, broker = true, builtinBar = false } }))
    return page, entry, preview
end

local function Instance(core) return core.AccountView.frame.instances.settings end
local function Rows(core, predicate)
    local found = {}
    for _, row in ipairs(Instance(core).rows) do
        if row:IsShown() and (not predicate or predicate(row)) then found[#found + 1] = row end
    end
    return found
end
local function Row(core, key)
    for _, row in ipairs(Instance(core).rows) do
        if row:IsShown() and row.settingKey == key then return row end
    end
end
local function X(control)
    local point = control.points and control.points[1]
    if not point then return 0 end
    return type(point[2]) == "number" and point[2] or (type(point[4]) == "number" and point[4] or 0)
end
local function Show(core, flush, target)
    core.AccountView:ShowSettings(target); flush()
    local err = core.AccountView._pages.settings.lastError
    Check(not err, target .. " renders: " .. tostring(err))
end

-- No horizontal overflow: every row stays inside the content pane, the
-- content inside the scroll viewport, and each row's own sub-controls inside
-- the row.  Header labels are measured and must fit their columns.
local function CheckFits(core, label)
    local instance = Instance(core)
    local theme = core.UITheme
    local width = instance.content:GetWidth()
    Check(width <= instance.scroll:GetWidth() + 1, label .. ": content fits the viewport")
    for _, row in ipairs(Rows(core)) do
        Check(X(row) + row:GetWidth() <= width + 1, label .. ": row inside pane (" .. tostring(row.controlType) .. ")")
        for _, key in ipairs({ "title", "show", "main", "hover", "dropdown", "input", "clear", "choice" }) do
            local control = row[key]
            if type(control) == "table" and control.IsShown and control:IsShown() and control.points and control.points[1]
                and control:GetParent() == row then
                Check(X(control) + control:GetWidth() <= row:GetWidth() + 1, label .. ": " .. key .. " inside " .. tostring(row.controlType))
            end
        end
        for _, box in ipairs(row.channels or {}) do
            if box:IsShown() then Check(X(box) + box:GetWidth() <= row:GetWidth() + 1, label .. ": channel inside row") end
        end
        if row.controlType == "table-header" then
            for _, text in ipairs(row.labels) do
                if text:IsShown() and (text:GetText() or "") ~= "" then
                    Check(theme:MeasureText(theme.Font.assist, text:GetText()) <= text:GetWidth() + 0.5,
                        label .. ": header label measured to fit: " .. text:GetText())
                end
            end
        end
    end
    Check(instance.settingsContentHeight > 0, label .. ": content measured")
end

---------------------------------------------------------------------------
-- 1. Page matrix
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do
        for _, count in ipairs({ 0, 1, 25, 60 }) do
            for _, screen in ipairs({ { 1280, 720, "800x544" }, { 640, 480, "narrow" } }) do
                local _, core, _, flush = Start(target, locale, count, screen)
                RegisterFixture(core, "YiboFixtureA", "fixture.a")
                core.AccountView:Toggle("overview"); flush()
                local frame = core.AccountView.frame
                if screen[3] == "800x544" then
                    Check(frame:GetWidth() == 800 and frame:GetHeight() == 544, "default shell is 800x544")
                else
                    Check(frame:GetWidth() < 800, "narrow shell is narrower than the default")
                end
                local cached = #core.Characters:GetAllCached({ identityOnly = true })
                Check(count == 0 and cached == 0 or count == 1 and cached == 1 or cached == count + 1, "roster seeded: " .. cached)
                for _, page in ipairs(CORE_PAGES) do
                    local label = table.concat({ target, locale, count, screen[3], page }, "/")
                    Show(core, flush, page)
                    CheckFits(core, label)
                    local heading = Instance(core).heading:GetText() or ""
                    Check(heading ~= "" and not heading:find("SETTINGS.", 1, true), label .. ": localized heading")
                    for _, row in ipairs(Rows(core)) do
                        local text = row.GetText and row:GetText() or (row.label and row.label.GetText and row.label:GetText()) or ""
                        Check(not tostring(text):find("^SETTINGS%.") and not tostring(text):find("^CORE%."), label .. ": no raw key")
                    end
                end
                if count == 0 then
                    Show(core, flush, "roster")
                    local note = Rows(core, function(row) return row.controlType == "heading" end)[1]
                    Check(note and note:GetText() == core:Text("SETTINGS.ROSTER_EMPTY"), "empty roster message")
                end
            end
        end
    end
end
print("PASS page matrix: 3 targets x 2 languages x 4 rosters x 2 widths x 9 pages")

---------------------------------------------------------------------------
-- 2. 角色
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, _, flush = Start(target, "zhCN", 60)
    local view = core.AccountView
    view:Toggle("overview"); flush()
    Show(core, flush, "roster")
    local state = Instance(core).roster
    local function ListRows() return Rows(core, function(row) return row.controlType == "list-row" and row.characterID end) end
    -- Select.
    local rows = ListRows()
    Check(#rows > 0 and #rows < 60, "roster is paged")
    rows[2]:Fire("OnClick"); flush()
    local selectedID = rows[2].characterID
    Check(state.selected == selectedID, "click selects a character")
    -- Short name.
    local short = Rows(core, function(row) return row.controlType == "short-name" end)[1]
    Check(short and short.characterID == selectedID, "detail edits the selected character")
    short.input:SetFocus(); short.input:InputText("Nick"); short.input:Fire("OnEnterPressed"); flush()
    local character = core.Characters:Get(selectedID)
    Check(core.Characters:DisplayName(character, { nameMode = "short" }) == "Nick", "short name saved")
    short = Rows(core, function(row) return row.controlType == "short-name" end)[1]
    short.clear:Fire("OnClick"); flush()
    Check(core.Characters:DisplayName(core.Characters:Get(selectedID), { nameMode = "short" }) ~= "Nick", "short name cleared")
    -- Hide.
    Row(core, "roster.hidden"):Fire("OnClick"); flush()
    Check(view:GetSettings().hiddenCharacters[selectedID] == true, "hide saved")
    Row(core, "roster.hidden"):Fire("OnClick"); flush()
    Check(not view:GetSettings().hiddenCharacters[selectedID], "show again")
    -- Move.
    local function Position(id)
        for index, value in ipairs(view:GetCustomCharacterOrder()) do if value == id then return index end end
    end
    local before = Position(selectedID)
    Row(core, "roster.down"):Fire("OnClick"); flush()
    Check(Position(selectedID) == before + 1, "move down")
    Row(core, "roster.up"):Fire("OnClick"); flush()
    Check(Position(selectedID) == before, "move up")
    Row(core, "roster.top"):Fire("OnClick"); flush()
    Check(Position(selectedID) == 1 and Row(core, "roster.up").state == "disabled", "move to top; up disabled at the top")
    Row(core, "roster.bottom"):Fire("OnClick"); flush()
    local total = #view:GetCustomCharacterOrder()
    Check(Position(selectedID) == total and Row(core, "roster.down").state == "disabled", "move to bottom; down disabled at the bottom")
    Check(state.selected == selectedID, "selection follows the moved character across pages")
    -- Delete on the last page: the selected (last) character goes, the new
    -- last character becomes selected and the list stays on its last page.
    local next = Row(core, "page-next")
    Check(next == nil or next.state == "disabled", "bottom character is on the last page")
    local deleteButton = Row(core, "roster.delete")
    Check(deleteButton.state ~= "disabled", "non-current character can be deleted")
    deleteButton:Fire("OnClick")
    local popup = popups[#popups]
    Check(popup and popup.which == "YIBOCORE_DELETE_CHARACTER_CACHE" and popup.data == selectedID, "delete asks first")
    env.StaticPopupDialogs[popup.which].OnAccept(nil, popup.data); flush()
    Check(core.Characters:Get(selectedID) == nil, "deleted")
    Check(not view._pages.settings.lastError, "roster re-renders after delete")
    local order = view:GetCustomCharacterOrder()
    Check(state.selected == order[#order], "the new last character is selected")
    local visible = ListRows()
    Check(#visible > 0 and visible[#visible].characterID == order[#order], "list still shows the last page")
    -- Current character protection.
    local currentID = core.Characters:GetCurrentID()
    state.selected = currentID; view:RefreshPage(); flush()
    Check(Row(core, "roster.delete").state == "disabled", "current character cannot be deleted")
    Check(not core.Characters:CanDelete(currentID), "CanDelete refuses the current character")
end
print("PASS roster select/short/hide/move/delete/current protection on 3 targets")

---------------------------------------------------------------------------
-- 3. Legacy target IDs
---------------------------------------------------------------------------
do
    local _, core, _, flush = Start("Mists", "zhCN", 3)
    local view = core.AccountView
    RegisterFixture(core, "YiboFixtureA", "fixture.a", { settings = { CreateSettingsPanel = function() return 40 end } })
    assert(core:RegisterSettingsPanel("YiboFixtureA", { id = "fixture.only", title = "Only", CreateSettingsPanel = function() return 30 end }))
    view:Toggle("overview"); flush()
    local mapping = {
        { "general", "general" }, { "core", "general" }, { "sorting", "ordering" }, { "filters", "ordering" },
        { "display", "entries" }, { "bar", "bar" }, { "window", "window" }, { "roster", "roster" },
        { "ordering", "ordering" }, { "entries", "entries" }, { "fields", "fields" },
        { "fixture.a", "fixture.a" }, { "addon-settings:fixture.only", "addon-settings:fixture.only" },
    }
    for _, item in ipairs(mapping) do
        Check(view:ShowSettings(item[1]), "accepted: " .. item[1]); flush()
        Check(view.activePageID == "settings" and view.settingsTargetPageID == item[2], item[1] .. " -> " .. item[2])
        Check(not view._pages.settings.lastError, item[1] .. " renders")
        Check(view:SelectSettingsTarget(item[1]) and view.settingsTargetPageID == item[2], "SelectSettingsTarget " .. item[1])
    end
    -- Legacy "core" deep links (TaskHub) open 常规 at the item-action section.
    view:SelectSettingsTarget("general")
    view:ShowSettings("core")
    Check(view.settingsTargetPageID == "general", "core opens general")
    Check(Instance(core).heading:GetText() == core:Text("SETTINGS.NAV_GENERAL"), "general heading")
    -- Business heading keeps "<title>业务设置".
    view:ShowSettings("fixture.a"); flush()
    Check(Instance(core).heading:GetText() == "fixture.a" .. core:Text("CORE.SETTINGS_389"), "business heading")
    -- Unknown / unregistered targets fall back instead of a blank pane.
    Check(view:SelectSettingsTarget("addon-settings:missing") == false, "unregistered addon-settings rejected")
    Check(view:SelectSettingsTarget("not-a-page") == false, "unknown target rejected")
    view:ShowSettings("addon-settings:fixture.only"); flush()
    assert(core:UnregisterSettingsPanel("fixture.only", "YiboFixtureA"))
    view:RefreshPage(); flush()
    Check(view.settingsTargetPageID == "general" and not view._pages.settings.lastError, "removed panel falls back to general")
    -- Navigation: heading then the nine pages (悬浮框 · 内容 / 外观 after 信息条), business addons after.
    local order = {}
    for _, button in ipairs(view.frame.navButtons) do
        if button:IsShown() and button.settingsTargetID then order[#order + 1] = button.settingsTargetID end
    end
    Check(order[1] == "general" and order[2] == "general" and order[8] == "bar" and order[9] == "floating" and order[10] == "floatingAppearance" and order[11] == "fixture.a", "settings navigation order")
end
print("PASS legacy target mapping")

---------------------------------------------------------------------------
-- 4. 页面与入口 恢复默认
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local _, core, _, flush = Start(target, "enUS", 3)
    local view = core.AccountView
    local _, entry = RegisterFixture(core, "YiboFixtureA", "fixture.a")
    view:Toggle("overview"); flush()
    core.Entry:SetBuiltinBarEnabled(true)
    core.Entry:SetBuiltinBarOption("iconSize", 32)
    Show(core, flush, "entries")
    local row = Row(core, "entries:fixture.a")
    Check(row and row.entryID == entry.id, "fixture row present")
    row.channels[1]:Fire("OnClick"); flush()                      -- minimap on
    row = Row(core, "entries:fixture.a"); row.channels[2]:Fire("OnClick"); flush()  -- broker off
    row = Row(core, "entries:fixture.a"); row.channels[3]:Fire("OnClick"); flush()  -- bar on
    local changed = core.Entry:GetEntryChannels(entry.id)
    Check(changed.minimap and not changed.broker and changed.builtinBar, "channel switches save")
    local coreRow = Row(core, "entries:YiboCore")
    coreRow.channels[1]:Fire("OnClick"); flush()
    Check(not core.Entry:GetEntryChannels("YiboCore").minimap, "Core minimap switch saves")
    Row(core, "entries:fixture.a").show:Fire("OnClick"); flush()
    Check(view:GetSettings().pages["fixture.a"] == false, "page hidden")
    row = Row(core, "entries:fixture.a")
    Check(not row.channels[1]:IsEnabled(), "a hidden page's entries are disabled, choices kept")
    Row(core, "entries.reset"):Fire("OnClick"); flush()
    local restored = core.Entry:GetEntryChannels(entry.id)
    Check(not restored.minimap and restored.broker and not restored.builtinBar, "entry restored to its registered defaults")
    local coreChannels = core.Entry:GetEntryChannels("YiboCore")
    Check(coreChannels.minimap and coreChannels.broker and not coreChannels.builtinBar, "Core entry restored")
    Check(view:GetSettings().pages["fixture.a"] == nil, "page shown again")
    local bar = core.Entry:GetBuiltinBarSettings()
    Check(bar.enabled and bar.iconSize == 32, "bar switch and appearance untouched")
    -- Bar off: pointer to 信息条, bar column disabled.
    core.Entry:SetBuiltinBarEnabled(false); view:RefreshPage(); flush()
    local pointer = Row(core, "entries.openBar")
    Check(pointer and not Row(core, "entries:fixture.a").channels[3]:IsEnabled(), "bar-off pointer and disabled column")
    pointer:Fire("OnClick"); flush()
    Check(view.settingsTargetPageID == "bar", "pointer opens 信息条")
end
print("PASS entries restore defaults")

---------------------------------------------------------------------------
-- 5. 字段与悬停
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, _, flush = Start(target, "zhCN", 3)
    local view = core.AccountView
    local page, _, preview = RegisterFixture(core, "YiboFixtureA", "fixture.a")
    view:Toggle("overview"); flush()
    Show(core, flush, "fields")
    local list = Row(core, "fields.page:characters")
    Check(list and list.meta:GetText():find("/", 1, true), "archive listed first with counts")
    Row(core, "fields.page:fixture.a"):Fire("OnClick"); flush()
    local listRow = Row(core, "fields.page:fixture.a")
    Check(listRow.meta:GetText() == core:Text("SETTINGS.FIELDS_META", 2, 3, 2), "主表 2/3 · 悬停 2")
    Check(Row(core, "fields:fixture.a:hidden") == nil, "IsAvailable=false field absent")
    -- Layout controls for multiple pages share one entry.
    RegisterFixture(core, "YiboFixtureB", "fixture.b")
    Row(core, "fields.page:core:fields-layouts"):Fire("OnClick"); flush()
    local layout = Row(core, "fields.layout:fixture.a")
    Check(layout and Row(core, "fields.layout:fixture.b") and not Row(core, "fields.header"),
        "all registered layouts share one detail pane")
    layout.choice.onValueChanged("columns", { value = "columns" }); flush()
    Check(view:GetPageViewMode("fixture.a", page.viewModes) == "columns", "layout saved")
    Check(view:GetPageViewMode("fixture.b", page.viewModes) == "rows", "changing one layout leaves other pages alone")
    Row(core, "fields.page:fixture.a"):Fire("OnClick"); flush()
    Check(not Row(core, "fields.layout:fixture.a"), "field checklist does not repeat its layout control")
    -- hover ⊆ main.
    local alpha = Row(core, "fields:fixture.a:alpha")
    Check(alpha.main:GetChecked() and alpha.hover:GetChecked() and alpha.hover:IsEnabled(), "alpha on in both")
    alpha.main:Fire("OnClick"); flush()
    alpha = Row(core, "fields:fixture.a:alpha")
    Check(not alpha.main:GetChecked(), "main off")
    Check(not alpha.hover:IsEnabled() and alpha.hover:GetChecked(), "hover disabled while main off; stored choice kept")
    Check(view:GetEffectivePreviewFields(page).alpha == false and preview.alpha == true, "effective hover follows main; storage kept")
    alpha.hover:Fire("OnClick"); flush()
    Check(preview.alpha == true, "disabled hover switch ignores clicks")
    Row(core, "fields:fixture.a:alpha").main:Fire("OnClick"); flush()
    Check(view:GetEffectivePreviewFields(page).alpha == true, "hover returns with main")
    -- Archive hover ⊆ main.
    Row(core, "fields.page:characters"):Fire("OnClick"); flush()
    local level = Row(core, "fields:characters:character.level")
    Check(level, "archive field row")
    local levelField = core.Fields._definitions["character.level"]
    if not level.hover:GetChecked() then level.hover:Fire("OnClick"); flush() end
    Row(core, "fields:characters:character.level").main:Fire("OnClick"); flush()
    local function InHover()
        for _, field in ipairs(view._internal.GetArchiveFields(true)) do if field.id == "character.level" then return true end end
    end
    Check(not InHover() and view._internal.ArchiveFieldVisible(levelField, true), "archive hover follows main; stored choice kept")
    Row(core, "fields:characters:character.level").main:Fire("OnClick"); flush()
    Check(InHover(), "archive hover returns with main")
    -- Groups and bulk.
    Row(core, "fields.page:fixture.a"):Fire("OnClick"); flush()
    local group = Row(core, "fields.group")
    Check(group, "group filter for pages with two or more groups")
    group.choice.onValueChanged("Group B", { value = "Group B" }); flush()
    Check(Row(core, "fields:fixture.a:alpha") == nil and Row(core, "fields:fixture.a:gamma"), "group filter limits the list")
    Row(core, "fields.none"):Fire("OnClick"); flush()
    Check(not view:GetFieldVisible("fixture.a", "gamma") and view:GetFieldVisible("fixture.a", "alpha"), "select none only affects the group")
    group = Row(core, "fields.group"); group.choice.onValueChanged("all", { value = "all" }); flush()
    Row(core, "fields.all"):Fire("OnClick"); flush()
    Check(view:GetFieldVisible("fixture.a", "beta") and preview.beta == true, "select all turns on main and hover")
    local function Drag(source, destination, below, action)
        local scroll = Instance(core).scroll
        scroll.GetLeft, scroll.GetRight = function() return 0 end, function() return 1000 end
        scroll.GetTop, scroll.GetBottom = function() return 1000 end, function() return 0 end
        for _, row in ipairs(Rows(core, function(item) return item.controlType == "field-row" end)) do
            row.IsVisible = row.IsShown
        end
        local from, to = Row(core, "fields:fixture.a:" .. source), Row(core, "fields:fixture.a:" .. destination)
        local scale = scroll:GetEffectiveScale()
        local offset = below and (to:GetHeight() - 2) or 2
        local y = scroll:GetTop() + scroll:GetVerticalScroll() - to.fieldY - offset
        env.GetCursorPosition = function() return (to.fieldX + 10) * scale, y * scale end
        Check(from.grip:IsShown(), "field exposes a drag handle")
        from.grip:Fire("OnDragStart")
        Check(to.insertion:IsShown(), "drag shows insertion line on the target")
        local scrollY, range = scroll:GetVerticalScroll(), scroll.scrollRange
        if action == "cancel" then
            env.GetCursorPosition = function() return -20 * scale, y * scale end
        elseif action == "scroll" then
            scroll.GetBottom = function() return y - 6 end
            scroll.scrollRange = scrollY + 50
            from.grip:Fire("OnUpdate", 0.05)
            Check(scroll:GetVerticalScroll() > scrollY, "drag at the lower viewport edge scrolls the field list")
            y = y + scroll:GetVerticalScroll() - scrollY
        end
        from.grip:Fire("OnDragStop")
        scroll.scrollRange = range
        scroll:SetVerticalScroll(scrollY)
        Check(not to.insertion:IsShown(), "drop clears the insertion line")
        flush()
    end
    local function IDs(fields)
        local ids = {}
        for index, field in ipairs(fields) do ids[index] = field.id end
        return table.concat(ids, ",")
    end
    Drag("gamma", "alpha", false, "cancel")
    Check(view:GetSettings().fieldOrders["fixture.a"] == nil, "drop outside the checklist leaves saved order alone")
    Drag("gamma", "alpha", false, "scroll")
    Check(IDs(view:BuildContext(page).fields) == "gamma,alpha,beta", "cross-group drag reorders the main projection")
    Check(IDs(view:BuildContext(page, { preview = true, fieldOverrides = view:GetEffectivePreviewFields(page) }).fields)
        == "gamma,alpha,beta", "hover projection takes the same order")
    Drag("beta", "gamma", true)
    local savedOrder = view:GetSettings().fieldOrders["fixture.a"]
    Check(table.concat(savedOrder, ",") == "gamma,beta,alpha", "drop after a field writes the saved order")
    Drag("gamma", "beta", true)
    Row(core, "fields.group").choice.onValueChanged("Group A", { value = "Group A" }); flush()
    Drag("beta", "alpha", true)
    Check(table.concat(view:GetSettings().fieldOrders["fixture.a"], ",") == "alpha,gamma,beta",
        "filtered drag changes only slots belonging to the selected group")
    local saved = core.Defaults:Copy(core.Database:GetDB())
    local _, restarted, event, finish = Boot(target, saved, nil, Configure("zhCN", { 1280, 720 }, 3))
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); finish()
    local oldPage = RegisterFixture(restarted, "YiboFixtureA", "fixture.a")
    local definitions = oldPage.GetFieldDefinitions()
    definitions[1].IsAvailable = function() return false end
    definitions[5] = { id = "new", title = "New field" }
    Check(IDs(restarted.AccountView:GetVisibleFields("fixture.a")) == "gamma,beta,new",
        "reload keeps order, an unavailable field is omitted and the new field appends")
    definitions[1].IsAvailable = nil
    Check(IDs(restarted.AccountView:GetVisibleFields("fixture.a")) == "alpha,gamma,beta,new",
        "a returning field keeps its previous slot")
    -- Restore defaults.
    Row(core, "fields.reset"):Fire("OnClick"); flush()
    Check(view:GetFieldVisible("fixture.a", "alpha") and not view:GetFieldVisible("fixture.a", "beta")
        and view:GetFieldVisible("fixture.a", "gamma"), "main restored to defaultVisible")
    Check(preview.alpha == true and preview.beta == false and preview.gamma == true, "hover restored to defaultPreviewVisible")
    Check(view:GetSettings().fieldOrders["fixture.a"] == nil
        and IDs(view:GetVisibleFields("fixture.a")) == "alpha,gamma", "reset restores the registered field order")
    Check(view:GetPageViewMode("fixture.a", page.viewModes) == "columns", "field reset keeps the separate layout preference")
    Row(core, "fields.page:characters"):Fire("OnClick"); flush()
    Row(core, "fields:characters:character.level").main:Fire("OnClick"); flush()
    Row(core, "fields.reset"):Fire("OnClick"); flush()
    Check(view._internal.ArchiveFieldVisible(levelField, false) == (levelField.defaultVisible == true), "archive restore defaults")
end
print("PASS fields hover subset, IsAvailable, groups, layout, bulk, restore")

---------------------------------------------------------------------------
-- 6. Late register / unregister while 字段与悬停 is open
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local _, core, _, flush = Start(target, "enUS", 3)
    local view = core.AccountView
    view:Toggle("overview"); flush()
    Show(core, flush, "fields")
    Check(Row(core, "fields.page:fixture.late") == nil, "not listed before registration")
    RegisterFixture(core, "YiboFixtureLate", "fixture.late")
    flush()
    Check(view.activePageID == "settings" and view.settingsTargetPageID == "fields", "still on 字段与悬停 after registration")
    local listed = Row(core, "fields.page:fixture.late") or Row(core, "fields.pageChoice")
    if listed and listed.settingKey == "fields.pageChoice" then
        local found = false
        for _, option in ipairs(listed.choice.options) do if option.value == "fixture.late" then found = true end end
        listed = found
    end
    Check(listed, "late registration appears without reopening (" .. target .. ")")
    local listRow = Row(core, "fields.page:fixture.late")
    if listRow then listRow:Fire("OnClick") else Row(core, "fields.pageChoice").choice.onValueChanged("fixture.late", {}) end
    flush()
    Check(Row(core, "fields:fixture.late:alpha"), "late page fields listed")
    Check(view:UnregisterPage("fixture.late"), "unregister"); flush()
    Check(not view._pages.settings.lastError, "unregister while selected does not error")
    Check(Row(core, "fields.page:fixture.late") == nil and Row(core, "fields:fixture.late:alpha") == nil, "unregistered page removed")
    Check(Instance(core).fieldsState.selected == "characters", "selection falls back to the first page")
    Show(core, flush, "entries")
    Check(Row(core, "entries:fixture.late") == nil, "entries table drops the unregistered page")
end
print("PASS late register/unregister on fields page")

---------------------------------------------------------------------------
-- 7. Panel-create error placeholder
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local _, core, _, flush = Start(target, "zhCN", 3)
    local view = core.AccountView
    assert(core:RegisterAddon("YiboBroken", { requiredAPI = 13 }))
    assert(core:RegisterSettingsPanel("YiboBroken", { id = "broken", title = "Broken",
        CreateSettingsPanel = function() error("panel exploded") end }))
    view:Toggle("overview"); flush()
    local printed = {}
    local print0 = core.Print
    core.Print = function(_, message) printed[#printed + 1] = tostring(message) end
    Show(core, flush, "addon-settings:broken")
    core.Print = print0
    local host = Rows(core, function(row) return row.controlType == "addon-panel" end)[1]
    Check(host and host.errorLabel and host.errorLabel:IsShown(), "error placeholder shown")
    Check(host.errorLabel:GetText():find("panel exploded", 1, true), "placeholder carries the error")
    Check(#printed == 1 and printed[1]:find("panel exploded", 1, true), "error reported once in chat")
    Show(core, flush, "general")
    Check(not host:IsShown() or host.yiboHostedOwner ~= "general", "other pages still work")
    Show(core, flush, "addon-settings:broken")
    Check(host.errorLabel:IsShown(), "placeholder again on return")
end
print("PASS panel-create error placeholder")

-- Exercise Currency's actual target registration and the hosted controls together.
for _, target in ipairs({ "Mists", "Forever" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do
        local env, core, event, flush = Start(target, locale, 1)
        local folder = "YiboCurrency/"
        for path in io.lines(folder .. "YiboCurrency_" .. target .. ".toc") do
            path = path:gsub("\r$", "")
            if path:match("%.lua$") then
                local chunk = assert(loadfile(folder .. path:gsub("\\", "/")))
                setfenv(chunk, env)
                chunk("YiboCurrency", {})
            end
        end
        if target == "Forever" then
            assert(env.YiboCurrency.Store:Initialize())
            env.YiboCurrencyForeverDB.settings.hoverTranspose = true
        else
            env.YiboCurrencyDB = { version = 4, settings = { hoverTranspose = true, previewColumns = { money = true } } }
        end
        core.AccountView:SetFieldVisible("currency", "money", false)
        event("ADDON_LOADED", "YiboCurrency")
        if target == "Mists" then event("PLAYER_LOGIN") end
        flush()

        local addon, view = env.YiboCurrency, core.AccountView
        local page = assert(view._pages.currency, table.concat(env.TEST_MESSAGES, "\n"))
        Check(view:GetPageViewMode(page.id, page.viewModes) == "character-rows" and addon:GetSettings().hoverTranspose == nil,
            "legacy orientation migrates on target initialization")
        view:Toggle("overview"); flush()
        Show(core, flush, "fields")
        local layouts = Row(core, "fields.page:core:fields-layouts")
        if layouts then
            layouts:Fire("OnClick")
        else
            Row(core, "fields.pageChoice").choice.onValueChanged("core:fields-layouts")
        end
        flush()
        Check(#view:GetFieldDefinitions(page.id) == 0
            and not Row(core, "fields.header") and not Row(core, "fields.reset"),
            "Currency layout stays on the shared layout page")
        Row(core, "fields.layout:currency").choice.onValueChanged("currency-rows"); flush()
        Check(view:GetPageViewMode(page.id, page.viewModes) == "currency-rows", "Core can change Currency's migrated layout")
        local currency = Row(core, "fields.page:currency")
        if currency then currency:Fire("OnClick") else Row(core, "fields.pageChoice").choice.onValueChanged("currency") end
        flush()
        local gold = Row(core, "fields:currency:money")
        Check(gold and gold.grip:IsShown() and not gold.main:IsShown() and not gold.hover:IsShown(),
            "Currency exposes order in Core and retains independent visibility in the hosted catalog")
        Check(Row(core, "fields.reset") and not Row(core, "fields.all"), "order-only field list offers only order reset")
        CheckFits(core, target .. "/" .. locale .. " currency fields")

        Show(core, flush, "currency")
        local host = Rows(core, function(row) return row.controlType == "addon-panel" end)[1]
        local panel = host and host.ycuSettings
        Check(panel and panel.itemPicker:IsShown() and not panel.catalogTabs and not panel.transpose,
            target .. "/" .. locale .. " currency business settings: " .. tostring(host and host.hostError))
        local money = panel.rows[1]
        Check(money.entry.id == "money" and not money.main:GetChecked() and money.hover:GetChecked() and money.hover:IsEnabled(),
            "old Core main override and addon hover choice open as independent toggles")
        money.main:Fire("OnClick"); flush()
        Check(money.main:GetChecked() and money.hover:GetChecked(), "main toggle leaves hover on")
        money.hover:Fire("OnClick"); flush()
        Check(money.main:GetChecked() and not money.hover:GetChecked(), "hover toggle leaves main on")
        addon:MigrateCatalogVisibility()
        Check(addon:GetSettings().visible.money == true and addon:GetSettings().previewColumns.money == false,
            "re-running migration preserves the new business settings")

    end
end
print("PASS currency settings on Mists and Forever in Chinese and English")

print("PASS settings workbench v2: " .. checks .. " checks")
