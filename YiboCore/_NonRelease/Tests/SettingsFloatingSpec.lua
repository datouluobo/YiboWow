-- Core settings page 悬浮框 · 内容 (UI/AccountPages/SettingsFloating.lua, design §5).
-- Appearance and display conditions moved to 悬浮框 · 外观 on 2026-12-18 and
-- are covered by SettingsFloatingAppearanceSpec.lua; this spec checks that the
-- content page no longer shows them and links there instead.
-- Real target manifests, synthetic client, fake display.readings / display.feeds
-- providers through the real Core.Contracts.  Covers: navigation right after
-- 信息条; master switch; 编辑摆放 (present / absent / combat); create, rename,
-- copy, delete (non-empty confirmation lists the item count), frame order,
-- right-click menu; eye toggle; items (value, scope switch, reorder, remove,
-- empty hint, scope labels 指定 / 跟随当前 / 账号); add items with one tab
-- per data source (provider title), items grouped by `group`, merged across
-- scopes with a scope chooser, search and character filter within the tab,
-- add keeps frame/tab/filters, 展开更多, limit message inline, normal and
-- narrow widths; 外观设置… / 全局默认外观… deep links (no appearance or
-- condition controls on this page); feed frame view; narrow layout; NPC
-- clear confirmation; character delete
-- confirmation lists floating items.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/SettingsFloatingSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; if not value then error(label, 2) end end

local popups
local function Start(target, locale, screen)
    popups = {}
    local env, core, event, flush = Boot(target, nil, nil, function(env)
        env.GetLocale = function() return locale or "zhCN" end
        env.UIParent:SetSize(screen and screen[1] or 1280, screen and screen[2] or 720)
        getmetatable(env.UIParent).__index.GetRegions = function() end
        env.StaticPopup_Show = function(which, text, _, data)
            popups[#popups + 1] = { which = which, text = text, data = data }
            return {}
        end
        env.StaticPopup_Hide = function() end
    end)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    return env, core, event, flush
end

local function Instance(core) return core.AccountView.frame.instances.settings end
local function Row(core, key)
    for _, row in ipairs(Instance(core).rows) do
        if row:IsShown() and row.settingKey == key then return row end
    end
end
local function Rows(core, prefix)
    local found = {}
    for _, row in ipairs(Instance(core).rows) do
        if row:IsShown() and type(row.settingKey) == "string" and row.settingKey:sub(1, #prefix) == prefix then found[#found + 1] = row end
    end
    return found
end
local function Show(core, flush)
    core.AccountView:ShowSettings("floating"); flush()
    local err = core.AccountView._pages.settings.lastError
    Check(not err, "floating renders: " .. tostring(err))
end
local function Refresh(core, flush)
    core.AccountView:RefreshPage(); flush()
    Check(not core.AccountView._pages.settings.lastError, "re-render: " .. tostring(core.AccountView._pages.settings.lastError))
end
local function State(core) return Instance(core).floatingState end
local function Display(core) return core.Database:GetDB().settings.floatingDisplay end
local function Accept(env)
    local popup = popups[#popups]
    env.StaticPopupDialogs[popup.which].OnAccept(nil, popup.data)
end
local function X(control)
    local point = control.points and control.points[1]
    if not point then return 0 end
    return type(point[2]) == "number" and point[2] or (type(point[4]) == "number" and point[4] or 0)
end
local function Fits(core, label)
    local instance = Instance(core)
    local width = instance.content:GetWidth()
    for _, row in ipairs(instance.rows) do
        if row:IsShown() then Check(X(row) + row:GetWidth() <= width + 1, label .. ": row inside pane " .. tostring(row.settingKey)) end
    end
end

-- Fake readings provider: 15 items.  Like the real providers, Search returns
-- one row per scope (current then account; one character when filtered),
-- paged 10 rows at a time, with a group (A for 1-3, B after) and a title.
local function ReadingsProvider(core, owner, providerID, otherID)
    local fake = { searches = {}, title = "Fixture" }
    local methods = {
        Search = function(request)
            fake.searches[#fake.searches + 1] = request
            local all = {}
            for index = 1, 15 do
                local group = index <= 3 and "Group A" or "Group B"
                local scopes = { { kind = "current" }, { kind = "account", key = "account" } }
                if request.characterIDs and request.characterIDs[1] then scopes = { { kind = "character", characterID = request.characterIDs[1] } } end
                if not request.query or ("Thing " .. index):find(request.query, 1, true) then
                    for _, scope in ipairs(scopes) do
                        all[#all + 1] = { ref = { providerID = providerID, itemType = "thing", objectID = index, scope = scope },
                            title = "Thing " .. index, shortTitle = "T" .. index, group = group, providerTitle = fake.title }
                    end
                end
            end
            local start = request.cursor == "page2" and 11 or 1
            local rows = {}
            for index = start, math.min(start + 9, #all) do rows[#rows + 1] = all[index] end
            return { rows = rows, nextCursor = (start == 1 and #all > 10) and "page2" or nil }
        end,
        Describe = function(request)
            local items = {}
            for index, ref in ipairs(request.refs) do items[index] = { title = "Thing " .. tostring(ref.objectID), providerTitle = "Fixture" } end
            return { items = items }
        end,
        Read = function(request)
            local readings = {}
            for index, ref in ipairs(request.refs) do
                readings[index] = { status = "ok", kind = "progress", value = 3200 + ref.objectID, max = 12000, observedAt = 1792339000 }
            end
            return { readings = readings }
        end,
    }
    core:RegisterAddon(owner, { requiredAPI = 16 })
    fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.readings", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
    return fake
end

local function FeedProvider(core, owner, providerID)
    core:RegisterAddon(owner, { requiredAPI = 16 })
    local methods = {
        Describe = function() return { title = "Hub" } end,
        GetRows = function() return { rows = { { id = "a", text = "Row A" } }, total = 1, attentionCount = 0 } end,
    }
    local ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.feeds", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
    return function() return core.Contracts:Unregister(owner, ref) end
end

local function SeedOther(core)
    local db = core.Database:GetDB()
    db.characters.byID["Player-SF-2"] = { id = "Player-SF-2", name = "Other", realm = "Realm", class = "MAGE", level = 10, seenOrder = 2 }
    db.characters.seenOrder["Player-SF-2"] = 2
    core.Characters:InvalidateAllCache()
    return "Player-SF-2"
end

---------------------------------------------------------------------------
-- 1. Navigation and the page matrix
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do
        local _, core, _, flush = Start(target, locale)
        local view = core.AccountView
        local pages = view.CORE_SETTINGS_PAGES
        Check(pages[#pages - 2].id == "bar" and pages[#pages - 1].id == "floating" and pages[#pages].id == "floatingAppearance",
            target .. ": 悬浮框 · 内容 and 悬浮框 · 外观 follow 信息条")
        Check(view:IsCoreSettingsTarget("floating") and view:IsCoreSettingsTarget("floatingAppearance"), "both pages are core targets")
        view:Toggle("overview"); flush()
        Show(core, flush)
        local order = {}
        for _, button in ipairs(view.frame.navButtons) do
            if button:IsShown() and button.settingsTargetID then order[#order + 1] = button.settingsTargetID end
        end
        Check(order[8] == "bar" and order[9] == "floating" and order[10] == "floatingAppearance",
            target .. "/" .. locale .. ": nav order bar -> content -> appearance")
        local heading = Instance(core).heading:GetText()
        Check(heading == core:Text("SETTINGS.NAV_FLOATING_CONTENT") and not heading:find("SETTINGS.", 1, true), "localized heading")
        Check(Row(core, "floating.enabled") and Row(core, "floating.new") and Row(core, "floating.npcClear"), "top, list and data render")
        Fits(core, target .. "/" .. locale .. "/empty")
        -- Pet battle option only where the target declares pet battles.
        core.FloatingReadings:CreateFrame("Probe")
        Refresh(core, flush)
        Check(not Row(core, "floating.conditions.combat") and not Row(core, "floating.appearance.background")
            and not Row(core, "floating.useDefaults") and Row(core, "floating.appearanceLink"),
            target .. ": content page has no appearance controls, only the link")
        Fits(core, target .. "/" .. locale .. "/frame")
    end
end
print("PASS two pages after 信息条, localized, fits; content page links to appearance")

---------------------------------------------------------------------------
-- 2. Frames: create, rename, copy, delete, order, context menu, eye
---------------------------------------------------------------------------
do
    local env, core, _, flush = Start("Mists")
    local view, R = core.AccountView, core.FloatingReadings
    ReadingsProvider(core, "YiboFixtureR", "YiboFixtureR:readings")
    view:Toggle("overview"); flush()
    Show(core, flush)
    Check(Row(core, "floating.npcClear").state == "disabled", "NPC clear disabled without data")
    -- Create: selected and the name field focused.
    Row(core, "floating.new"):Fire("OnClick"); flush()
    local state = State(core)
    local first = state.selected
    Check(first and Display(core).frames[first], "new frame created and selected")
    Check(Row(core, "floating.empty"), "empty frame hint shown")
    Check(Row(core, "floating.frame:" .. first), "frame listed")
    -- Rename.
    local rename = Row(core, "floating.rename")
    rename.input:SetText("日常读数"); rename.input:Fire("OnEnterPressed"); flush()
    Check(Display(core).frames[first].name == "日常读数", "rename saved")
    Check(Row(core, "floating.frame:" .. first).name:GetText() == "日常读数", "list shows new name")
    rename = Row(core, "floating.rename")
    rename.input:SetText("   "); rename.input:Fire("OnEnterPressed"); flush()
    Check(Display(core).frames[first].name == "日常读数", "blank name rejected")
    -- Add two items, then copy.
    R:AddItem(first, { providerID = "YiboFixtureR:readings", itemType = "thing", objectID = 1, scope = { kind = "current" } })
    R:AddItem(first, { providerID = "YiboFixtureR:readings", itemType = "thing", objectID = 2, scope = { kind = "current" } })
    Refresh(core, flush)
    Row(core, "floating.copy"):Fire("OnClick"); flush()
    local copy = State(core).selected
    Check(copy ~= first and #Display(core).frames[copy].items == 2, "copy carries items")
    Check(Display(core).frameOrder[2] == copy, "copy inserted after the source")
    -- Order: copy moves up above the source.
    Row(core, "floating.frameUp"):Fire("OnClick"); flush()
    Check(Display(core).frameOrder[1] == copy, "move up reorders frames")
    -- Eye toggle (list row checkbox) persists frame.visible.
    local listRow = Row(core, "floating.frame:" .. first)
    listRow.eye:Fire("OnClick"); flush()
    Check(Display(core).frames[first].visible == false, "eye hides the frame")
    Row(core, "floating.frame:" .. first).eye:Fire("OnClick"); flush()
    Check(Display(core).frames[first].visible == true, "eye shows the frame again")
    -- Right-click menu: rename / copy / delete.
    Row(core, "floating.frame:" .. first):Fire("OnClick", "RightButton"); flush()
    local menu = Instance(core).floatingMenu
    Check(menu and menu:IsShown() and menu.frameID == first, "right click opens the frame menu")
    Check(menu.buttons[1].label:GetText() == core:Text("SETTINGS.FLOATING_RENAME") and menu.buttons[3].label:GetText() == core:Text("SETTINGS.FLOATING_DELETE"),
        "menu lists rename, copy, delete")
    menu.buttons[1]:Fire("OnClick"); flush()
    Check(State(core).selected == first and not menu:IsShown(), "menu rename selects the frame")
    -- Delete non-empty: confirmation names the item count; cancel keeps it.
    Row(core, "floating.delete"):Fire("OnClick"); flush()
    local popup = popups[#popups]
    Check(popup and popup.which == "YIBO_CORE_ITEM_CONFIRM" and popup.text == core:Text("SETTINGS.FLOATING_DELETE_CONFIRM", "日常读数", 2),
        "delete confirmation lists the item count")
    Check(Display(core).frames[first], "not deleted before confirming")
    Accept(env); flush()
    Check(not Display(core).frames[first], "confirmed delete removes the frame")
    Check(State(core).selected ~= first and not view._pages.settings.lastError, "selection moves on after delete")
    -- Delete empty: immediate.
    local empty = R:CreateFrame("Empty")
    State(core).selected = empty; Refresh(core, flush)
    local before = #popups
    Row(core, "floating.delete"):Fire("OnClick"); flush()
    Check(#popups == before and not Display(core).frames[empty], "empty frame deletes without confirmation")
    -- Frame limit message inline.
    for _ = 1, 20 do if not R:CreateFrame() then break end end
    Refresh(core, flush)
    Row(core, "floating.new"):Fire("OnClick"); flush()
    local message = Row(core, "floating.message:frames")
    Check(message and message:GetText() == core:Text("ITEM_ACTIONS.PIN_FRAME_LIMIT", R.LIMITS.frames), "frame limit shown inline")
end
print("PASS create/rename/copy/order/eye/menu/delete with confirmation; frame limit inline")

---------------------------------------------------------------------------
-- 3. Items and add-items: one tab per data source
---------------------------------------------------------------------------
do
    local _, core, _, flush = Start("Forever")
    local view, R = core.AccountView, core.FloatingReadings
    local otherID = SeedOther(core)
    local fake = ReadingsProvider(core, "YiboFixtureR", "YiboFixtureR:readings")
    local second = ReadingsProvider(core, "YiboFixtureS", "YiboFixtureS:readings")
    second.title = "Second Source"
    view:Toggle("overview"); flush()
    local frameID = R:CreateFrame("日常读数")
    Show(core, flush)
    local state = State(core)
    state.selected = frameID; Refresh(core, flush)
    -- Tabs: one per provider, labelled with the provider title.
    local tabs = Row(core, "floating.sourceTabs")
    Check(tabs and #tabs.choice.options == 2, "one tab per display.readings provider")
    local labels = {}
    for index, option in ipairs(tabs.choice.options) do labels[index] = option.label end
    Check(table.concat(labels, ",") == "Fixture,Second Source", "tab labels are provider titles: " .. table.concat(labels, ","))
    Check(state.tab == "YiboFixtureR:readings" and tabs.choice:GetValue() == state.tab, "first tab active")
    Check(tabs.mode == "tabs", "tabs fit at normal width")
    Check(not Row(core, "floating.filterSource"), "no source filter any more (tabs replace it)")
    Check(fake.searches[#fake.searches].query == nil and #second.searches == 1 and second.searches[1].limit == 1,
        "active tab searched with an empty query; the other only probed once for its title")
    -- Items grouped by the provider's group, merged across scopes, paged.
    local results = Rows(core, "floating.result:YiboFixtureR:readings:")
    Check(#results == 5, "10 provider rows (current + account) merge into 5 items: " .. #results)
    Check(Row(core, "floating.group:YiboFixtureR:readings:Group A") and Row(core, "floating.group:YiboFixtureR:readings:Group B"),
        "items grouped under the provider's group")
    Check(results[1].label:GetText() == "Thing 1", "item title")
    Check(results[1].add.label:GetText() == core:Text("SETTINGS.FLOATING_ADD_TO", "日常读数"), "button names the target frame")
    Check(results[1].value:GetText() == "3,201 / 12,000", "current value shown: " .. tostring(results[1].value:GetText()))
    -- Scope chooser: 跟随当前 / 指定 <current> / 账号.
    local scopeOptions = results[1].scope.options
    local scopeLabels = {}
    for index, option in ipairs(scopeOptions) do scopeLabels[index] = option.label end
    Check(#scopeOptions == 3 and scopeLabels[1] == core:Text("ITEM_ACTIONS.PIN_FOLLOW_CURRENT")
        and scopeLabels[2] == core:Text("ITEM_ACTIONS.PIN_SPECIFIED", "ProbeCharacter")
        and scopeLabels[3] == core:Text("SETTINGS.FLOATING_SCOPE_ACCOUNT"),
        "scope chooser 跟随当前 / 指定 <char> / 账号: " .. table.concat(scopeLabels, "|"))
    Check(results[1].scope.value == "current", "follow current by default")
    Row(core, "floating.more:YiboFixtureR:readings"):Fire("OnClick"); flush()
    Check(#Rows(core, "floating.result:YiboFixtureR:readings:") == 10, "展开更多 loads the next page into the tab")
    Check(fake.searches[#fake.searches].cursor == "page2" and fake.searches[#fake.searches].providerID == nil,
        "cursor forwarded")
    -- Switch tab: the other provider's items, search state per tab key.
    tabs.choice.onValueChanged("YiboFixtureS:readings"); flush()
    Check(state.tab == "YiboFixtureS:readings" and #second.searches == 2, "second tab searches its provider")
    Check(#Rows(core, "floating.result:YiboFixtureS:readings:") == 5 and #Rows(core, "floating.result:YiboFixtureR:readings:") == 0,
        "tab lists only its provider's items")
    Row(core, "floating.sourceTabs").choice.onValueChanged("YiboFixtureR:readings"); flush()
    -- Search within the tab + character filter.
    local search = Row(core, "floating.search")
    Check(search.input.placeholder:GetText() == core:Text("SETTINGS.FLOATING_SEARCH_TAB"), "search placeholder names the tab")
    search.input:SetFocus(); search.input:InputText("Thing"); flush()
    Check(state.query == "Thing" and fake.searches[#fake.searches].query == "Thing", "query typed reaches the active provider")
    Check(#second.searches == 2, "other tab not searched")
    local character = Row(core, "floating.filterCharacter")
    character.dropdown.onValueChanged(otherID, {}); flush()
    Check(state.character == otherID, "character filter saved")
    local request = fake.searches[#fake.searches]
    Check(request.characterIDs and request.characterIDs[1] == otherID, "character filter reaches the provider")
    local first = Rows(core, "floating.result:YiboFixtureR:readings:")[1]
    local firstLabels = {}
    for index, option in ipairs(first.scope.options) do firstLabels[index] = option.label end
    Check(#first.scope.options == 1 and firstLabels[1] == core:Text("ITEM_ACTIONS.PIN_SPECIFIED", "Other")
        and first.scope.state == "disabled", "filtered: only 指定 <char>")
    -- Add: item lands in the frame; frame, tab and filters kept.
    first.add:Fire("OnClick"); flush()
    local frame = Display(core).frames[frameID]
    Check(#frame.items == 1 and frame.items[1].ref.scope.characterID == otherID, "result added with its scope")
    Check(state.selected == frameID and state.query == "Thing" and state.character == otherID and state.tab == "YiboFixtureR:readings",
        "frame, tab and filters kept after adding")
    Check(Row(core, "floating.search").input:GetText() == "Thing", "search text kept")
    Check(Rows(core, "floating.result:YiboFixtureR:readings:")[1].add.state == "disabled", "added row marked as in frame")
    Check(Row(core, "floating.message:search"):GetText() == core:Text("SETTINGS.FLOATING_ADDED", "Thing 1", "日常读数"), "added feedback inline")
    -- Choose 账号 for another item, then add it.
    Row(core, "floating.filterCharacter").dropdown.onValueChanged("all", {}); flush()
    local row2 = Rows(core, "floating.result:YiboFixtureR:readings:")[2]
    row2.scope.onValueChanged(row2.scope.options[3].value); flush()
    row2 = Rows(core, "floating.result:YiboFixtureR:readings:")[2]
    Check(row2.scope.value == row2.scope.options[3].value, "scope choice kept across repaint")
    row2.add:Fire("OnClick"); flush()
    Check(frame.items[2].ref.scope.kind == "account", "account scope added")
    -- Current item.
    Rows(core, "floating.result:YiboFixtureR:readings:")[3].add:Fire("OnClick"); flush()
    flush(); Refresh(core, flush)
    local items = Rows(core, "floating.item:")
    Check(#items == 3, "three item rows")
    -- Item list: 指定 <name> / 账号 / 跟随当前 · <name>.
    Check(items[1].who:GetText():find(core:Text("SETTINGS.FLOATING_SCOPE_SPECIFIC_TAG"), 1, true)
        and items[1].who:GetText():find("Other", 1, true), "specific character row tagged 指定 + name")
    Check(items[2].who:GetText() == core:Text("SETTINGS.FLOATING_SCOPE_ACCOUNT"), "account row labelled 账号")
    Check(items[3].who:GetText() == core:Text("SETTINGS.FLOATING_SCOPE_CURRENT_NAMED", "ProbeCharacter"),
        "current row labelled 跟随当前 · name: " .. tostring(items[3].who:GetText()))
    Check(items[1].label:GetText() == "Thing 1", "item title")
    Check(items[3].scope:IsShown() and not items[1].scope:IsShown(), "scope switch only for current-character items")
    items[3].scope:Fire("OnClick"); flush()
    Check(frame.items[3].ref.scope.kind == "character" and frame.items[3].ref.scope.characterID == core.Characters:GetCurrentID(),
        "current -> 指定")
    local switched = Rows(core, "floating.item:")[3]
    Check(switched.who:GetText():find(core:Text("SETTINGS.FLOATING_SCOPE_SPECIFIC_TAG"), 1, true), "指定 current character tagged 指定")
    switched.scope:Fire("OnClick"); flush()
    Check(frame.items[3].ref.scope.kind == "current", "指定 -> 跟随当前角色")
    -- Reorder and remove.
    Rows(core, "floating.item:")[2].up:Fire("OnClick"); flush()
    Check(frame.items[1].ref.objectID == 2, "item moved up")
    Check(Rows(core, "floating.item:")[1].up.state == "disabled", "first item cannot move up")
    Rows(core, "floating.item:")[1].remove:Fire("OnClick"); flush()
    Check(#frame.items == 2 and frame.items[1].ref.objectID == 1, "item removed")
    -- Item limit message inline on add.
    for objectID = 100, 110 do
        R:AddItem(frameID, { providerID = "YiboFixtureR:readings", itemType = "thing", objectID = objectID, scope = { kind = "current" } })
    end
    Check(#frame.items == R.LIMITS.itemsPerFrame, "frame filled")
    Refresh(core, flush)
    Rows(core, "floating.result:YiboFixtureR:readings:")[4].add:Fire("OnClick"); flush()
    local message = Row(core, "floating.message:search")
    Check(message and message:GetText() == core:Text("ITEM_ACTIONS.PIN_ITEM_LIMIT", R.LIMITS.itemsPerFrame), "item limit inline")
    Check(#frame.items == R.LIMITS.itemsPerFrame, "nothing added past the limit")
    Fits(core, "normal add-items")
    -- A provider leaves: its tab goes; saved items stay.
    core.Contracts:Unregister("YiboFixtureS", second.ref); flush(); Refresh(core, flush)
    Check(#Row(core, "floating.sourceTabs").choice.options == 1, "tab removed with its provider")
    core.Contracts:Unregister("YiboFixtureR", fake.ref); flush(); Refresh(core, flush)
    Check(#Rows(core, "floating.result:") == 0 and Row(core, "floating.noResults") and not Row(core, "floating.sourceTabs"),
        "no providers: hint instead of tabs")
    Check(#frame.items == R.LIMITS.itemsPerFrame, "items kept when the provider leaves")
end
print("PASS add-items tabs per source, groups, scope chooser, search/character filter, add keeps tab + filters, items scope/order/remove, limit inline")

---------------------------------------------------------------------------
-- 4. Deep links to 悬浮框 · 外观
---------------------------------------------------------------------------
do
    local _, core, _, flush = Start("Retail")
    local view, R = core.AccountView, core.FloatingReadings
    view:Toggle("overview"); flush()
    local frameID = R:CreateFrame("A")
    Show(core, flush)
    State(core).selected = frameID; Refresh(core, flush)
    Row(core, "floating.appearanceLink"):Fire("OnClick"); flush()
    Check(view.settingsTargetPageID == "floatingAppearance" and view._settingsKit.floating.appearanceSelected == frameID,
        "外观设置… opens the appearance page with this frame selected")
    Check(Row(core, "floating.appearanceTarget").choice:GetValue() == frameID, "appearance page shows the frame")
    Row(core, "floating.contentLink"):Fire("OnClick"); flush()
    Check(view.settingsTargetPageID == "floating" and State(core).selected == frameID, "内容与项目… returns with the frame selected")
    Row(core, "floating.defaults"):Fire("OnClick"); flush()
    Check(view.settingsTargetPageID == "floatingAppearance" and view._settingsKit.floating.appearanceSelected == "__defaults",
        "全局默认外观… opens the appearance page on the global defaults")
end
print("PASS content <-> appearance deep links")

---------------------------------------------------------------------------
-- 5. Feed frame, master switch, 编辑摆放
---------------------------------------------------------------------------
do
    local env, core, _, flush = Start("Mists")
    local view, R = core.AccountView, core.FloatingReadings
    local unregister = FeedProvider(core, "YiboFixtureFeed", "YiboFixtureFeed:hub")
    local itemFrame = R:CreateFrame("Items")
    view:Toggle("overview"); flush()
    Show(core, flush)
    local feedID = core.FloatingFeeds:FindFrame("YiboFixtureFeed:hub")
    Check(feedID, "feed frame exists")
    local order = Rows(core, "floating.frame:")
    Check(#order == 2 and order[1].frameID == itemFrame and order[2].frameID == feedID, "item frames first, then feed frames")
    Check(order[2].name:GetText() == "Hub", "feed frame labelled with the provider title")
    State(core).selected = feedID; Refresh(core, flush)
    Check(not Row(core, "floating.search") and not Row(core, "floating.empty") and not Row(core, "floating.rename"),
        "feed frame: no items, search or rename")
    Check(Row(core, "floating.visible") and Row(core, "floating.appearanceLink") and not Row(core, "floating.conditions.combat"),
        "feed frame: visibility and the appearance link")
    Check(Row(core, "floating.delete").state == "disabled", "feed frame cannot be deleted while registered")
    unregister(); flush(); Refresh(core, flush)
    Check(Row(core, "floating.delete").state ~= "disabled", "feed frame deletable once its provider is gone")
    Row(core, "floating.delete"):Fire("OnClick"); flush()
    Check(not Display(core).frames[feedID], "orphan feed frame deleted")
    -- Master switch.
    Row(core, "floating.enabled"):Fire("OnClick"); flush()
    Check(Display(core).enabled == false, "master switch off")
    Check(Row(core, "floating.layout").state == "disabled", "arrange disabled while off")
    Row(core, "floating.enabled"):Fire("OnClick"); flush()
    Check(Display(core).enabled == true, "master switch on")
    -- 编辑摆放: calls Core.FloatingLayout:Enter when present.
    local layout = core.FloatingLayout
    local entered = 0
    core.FloatingLayout = { Enter = function() entered = entered + 1; return true end }
    Refresh(core, flush)
    Row(core, "floating.layout"):Fire("OnClick")
    Check(entered == 1, "arrange calls FloatingLayout:Enter")
    core.FloatingLayout = { Enter = function() return false, "no-frames" end }
    Row(core, "floating.layout"):Fire("OnClick"); flush()
    Check(Row(core, "floating.message:top"):GetText() == core:Text("SETTINGS.FLOATING_LAYOUT_EMPTY"), "refusal reason shown")
    -- Absent: disabled with 即将提供.
    core.FloatingLayout = nil
    Refresh(core, flush)
    local button = Row(core, "floating.layout")
    Check(button.state == "disabled" and button.tooltipLines and button.tooltipLines[1] == core:Text("SETTINGS.FLOATING_COMING_SOON"),
        "no layout module: disabled, 即将提供")
    -- Combat: disabled with the reason.  The workbench defers RefreshPage in
    -- combat, so render the settings host directly (an open page repainted
    -- by a provider change during combat takes this path).
    core.FloatingLayout = layout
    env.InCombatLockdown = function() return true end
    core.AccountView._pages.settings.Refresh(Instance(core)); flush()
    button = Row(core, "floating.layout")
    Check(button.state == "disabled", "combat: arrange disabled")
    Check(Row(core, "floating.combat"), "combat: reason shown")
    env.InCombatLockdown = function() return false end
    Refresh(core, flush)
    Check(Row(core, "floating.layout").state ~= "disabled", "after combat: arrange enabled")
end
print("PASS feed frame view, master switch, 编辑摆放 present/absent/combat")

---------------------------------------------------------------------------
-- 6. Narrow layout
---------------------------------------------------------------------------
for _, locale in ipairs({ "zhCN", "enUS" }) do
    local _, core, _, flush = Start("Mists", locale, { 640, 480 })
    local view, R = core.AccountView, core.FloatingReadings
    local a, b = R:CreateFrame("Alpha"), R:CreateFrame("Beta")
    view:Toggle("overview"); flush()
    Show(core, flush)
    Check(State(core).narrow == true, "narrow pane detected")
    Check(#Rows(core, "floating.frame:") == 0, "no frame list when narrow")
    local choice = Row(core, "floating.frameChoice")
    Check(choice and choice.label:GetText() == "Alpha", "frame dropdown beside the current frame title")
    Check(#choice.choice.options == 2, "dropdown lists the frames (defaults live on the appearance page)")
    choice.choice.onValueChanged(b, {}); flush()
    Check(State(core).selected == b and Row(core, "floating.frameChoice").label:GetText() == "Beta", "dropdown switches frames")
    Fits(core, "narrow/" .. locale)
    -- Add items in a narrow pane: rows stack (scope + button under the title),
    -- tabs turn into a dropdown when they do not fit, everything inside.
    local fake = ReadingsProvider(core, "YiboFixtureR", "YiboFixtureR:readings")
    local second = ReadingsProvider(core, "YiboFixtureS", "YiboFixtureS:readings")
    second.title = locale == "zhCN" and "第二个很长的数据来源名称用于测试" or "A second, very long data source title"
    fake.title = locale == "zhCN" and "第一个很长的数据来源名称用于测试" or "A first, very long data source title"
    local third = ReadingsProvider(core, "YiboFixtureT", "YiboFixtureT:readings")
    third.title = locale == "zhCN" and "第三个很长的数据来源名称用于测试" or "A third, very long data source title"
    R:AddItem(a, { providerID = "YiboFixtureR:readings", itemType = "thing", objectID = 1, scope = { kind = "current" } })
    State(core).selected = a; Refresh(core, flush)
    local width = Instance(core).content:GetWidth()
    Check(Row(core, "floating.sourceTabs").choice:GetTabsWidth() > width, "fixture: three long tabs exceed the narrow pane")
    local stacked = Rows(core, "floating.result:YiboFixtureR:readings:")[1]
    Check(stacked and stacked.add.points[1][1] == "BOTTOMRIGHT" and stacked.scope.points[1][1] == "BOTTOMLEFT",
        "narrow: scope chooser + add button drop below the title")
    Check(Row(core, "floating.sourceTabs").mode == "dropdown", "narrow: source tabs fall back to a dropdown")
    Fits(core, "narrow add-items/" .. locale)
    State(core).selected = a
    view.frame:SetSize(800, 544); Refresh(core, flush)
end
print("PASS narrow layout: frame list becomes a dropdown beside the title")

---------------------------------------------------------------------------
-- 7. NPC clear and character delete confirmation
---------------------------------------------------------------------------
do
    local env, core, _, flush = Start("Retail")
    local view, R = core.AccountView, core.FloatingReadings
    local db = core.Database:GetDB()
    db.npcLocations.byNPC[1234] = { name = "Vendor", kind = "vendor", points = { { uiMapID = 85, x = 0.5, y = 0.5, observedAt = 1 } } }
    view:Toggle("overview"); flush()
    Show(core, flush)
    local clear = Row(core, "floating.npcClear")
    Check(clear.state ~= "disabled", "NPC clear enabled with data")
    clear:Fire("OnClick"); flush()
    local popup = popups[#popups]
    Check(popup.text == core:Text("SETTINGS.FLOATING_NPC_CLEAR_CONFIRM", 1), "NPC clear asks first")
    Check(core.NPCLocations:CountSelfCollected() == 1, "nothing cleared before confirming")
    Accept(env); flush()
    Check(core.NPCLocations:CountSelfCollected() == 0, "confirmed: self-collected NPC locations cleared")
    Check(Row(core, "floating.npcClear").state == "disabled", "button disabled once empty")
    -- Character delete confirmation lists floating items for that character.
    local otherID = SeedOther(core)
    local frameID = R:CreateFrame("Plan")
    for objectID = 1, 3 do
        R:AddItem(frameID, { providerID = "YiboFixtureR:readings", itemType = "thing", objectID = objectID,
            scope = { kind = "character", characterID = otherID } })
    end
    R:AddItem(frameID, { providerID = "YiboFixtureR:readings", itemType = "thing", objectID = 9, scope = { kind = "current" } })
    view:ShowSettings("roster"); flush()
    Instance(core).roster.selected = otherID; Refresh(core, flush)
    Row(core, "roster.delete"):Fire("OnClick")
    popup = popups[#popups]
    Check(popup.which == "YIBOCORE_DELETE_CHARACTER_CACHE" and popup.text:find(core:Text("CORE.FLOATING_ITEMS_REMOVED", 3), 1, true),
        "character delete confirmation: 将从悬浮框移除 3 项")
    env.StaticPopupDialogs[popup.which].OnAccept(nil, popup.data); flush()
    Check(#Display(core).frames[frameID].items == 1, "only the current-scope item remains")
    -- No floating items: no line.
    local thirdID = "Player-SF-3"
    db.characters.byID[thirdID] = { id = thirdID, name = "Third", realm = "Realm", class = "MAGE", level = 10, seenOrder = 3 }
    db.characters.seenOrder[thirdID] = 3
    core.Characters:InvalidateAllCache()
    Instance(core).roster.selected = thirdID; Refresh(core, flush)
    Row(core, "roster.delete"):Fire("OnClick")
    Check(not popups[#popups].text:find(core:Text("CORE.FLOATING_ITEMS_REMOVED", 0), 1, true), "no floating line when nothing is pinned")
end
print("PASS NPC clear confirmation; character delete lists floating items")

print("PASS settings floating: " .. checks .. " checks")
