-- Settings width usage (Core 1.23.0 / 0.13.0 / 0.12.0):
--  1. 字段与悬停 checklist flows "field | 主表 | 悬停" cells into measured
--     columns: more columns on a wider window, one column on a narrow one,
--     zh and en; no cell past the pane; every column holds its widest name.
--  2. Group headings in the "all groups" view, hover disabled while main is
--     off, hover-only rows, 全选 / 全不选 / 恢复默认 write the right keys.
--  3. 页面与入口 rows flow into side-by-side blocks with their own header
--     when the pane is wide; never past the pane.
--  4. 常规 / 窗口 sections sit side by side on a wide pane, stacked on a
--     narrow one, never past the pane.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/SettingsLayoutSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; if not value then error(label, 2) end end

local function Configure(locale, screen)
    return function(env)
        env.GetLocale = function() return locale end
        env.UIParent:SetSize(screen[1], screen[2])
        getmetatable(env.UIParent).__index.GetRegions = function() end
        env.GetRealmName = function() return env.WOW_PROJECT_ID == 18 and "" or "Realm" end
        env.TEST_GUID = "Player-SL-Current"
    end
end

local function Start(target, locale, screen)
    local env, core, event, flush = Boot(target, nil, nil, Configure(locale, screen))
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    assert(core:IsInitialized(), target .. " Core initialized")
    return env, core, event, flush
end

-- 24 grouped fields (like 角色构筑: 装备部位 + 18 slots) plus a hover-only one.
-- Titles shaped like 角色构筑's real fields (short slot names, one longer).
local TITLES = {
    zhCN = { "装备部位", "物品", "装等", "附魔", "头部", "肩部", "胸部", "手腕", "手部", "腰部", "腿部", "脚部",
        "颈部", "背部", "戒指 1", "戒指 2", "饰品 1", "饰品 2", "主手", "副手", "远程", "衬衣", "战袍", "宝石插槽说明" },
    enUS = { "Slot", "Item", "iLvl", "Enchant", "Head", "Shoulder", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet",
        "Neck", "Back", "Ring 1", "Ring 2", "Trinket 1", "Trinket 2", "Main hand", "Off hand", "Ranged", "Shirt", "Tabard", "Gem sockets" },
}
local EXTRA = { zhCN = "仅悬停", enUS = "Hover" }
local function RegisterWide(core, name, pageID, locale)
    assert(core:RegisterAddon(name, { requiredAPI = 13 }))
    local preview, fields = {}, {}
    local titles = TITLES[locale or "zhCN"]
    for index = 1, 24 do
        local group = index <= 4 and "Summary" or "Slots"
        fields[index] = { id = "f" .. index, title = titles[index], group = group,
            defaultVisible = index <= 2, defaultPreviewVisible = index <= 2 }
        preview[fields[index].id] = index <= 2
    end
    preview.extra = false
    local page = assert(core.AccountView:RegisterPage(name, {
        id = pageID, title = pageID, previewEnabled = true,
        GetFieldDefinitions = function() return fields end,
        GetPreviewFields = function() return core.Defaults:Copy(preview) end,
        SetPreviewFieldVisible = function(id, visible) preview[id] = visible == true end,
        GetPreviewFieldDefinitions = function() return { { id = "extra", title = EXTRA[locale or "zhCN"], group = "Slots", defaultPreviewVisible = false } } end,
        Create = function() end, Refresh = function() end,
    }))
    for index = 1, 6 do
        local extraName = name .. index
        assert(core:RegisterAddon(extraName, { requiredAPI = 13 }))
        assert(core.AccountView:RegisterPage(extraName, { id = pageID .. index, title = "Page " .. index,
            Create = function() end, Refresh = function() end }))
    end
    return page, preview
end

local function Instance(core) return core.AccountView.frame.instances.settings end
local function Rows(core, kind)
    local found = {}
    for _, row in ipairs(Instance(core).rows) do
        if row:IsShown() and (not kind or row.controlType == kind) then found[#found + 1] = row end
    end
    return found
end
local function Row(core, key)
    for _, row in ipairs(Instance(core).rows) do if row:IsShown() and row.settingKey == key then return row end end
end
local function Point(control)
    local point = control.points and control.points[1]
    if not point then return 0, 0 end
    local x = type(point[2]) == "number" and point[2] or (type(point[4]) == "number" and point[4] or 0)
    local y = type(point[3]) == "number" and point[3] or (type(point[5]) == "number" and point[5] or 0)
    return x, y
end
local function Show(core, flush, target)
    core.AccountView:ShowSettings(target); flush()
    Check(not core.AccountView._pages.settings.lastError, target .. " renders: " .. tostring(core.AccountView._pages.settings.lastError))
end
local function Fits(core, label)
    local width = Instance(core).content:GetWidth()
    for _, row in ipairs(Rows(core)) do
        local x = Point(row)
        Check(x + row:GetWidth() <= width + 1, label .. ": " .. tostring(row.controlType) .. " " .. tostring(row.settingKey) .. " inside pane")
        for _, key in ipairs({ "title", "main", "hover" }) do
            local control = row[key]
            if type(control) == "table" and control.IsShown and control:IsShown() and control.points and control.points[1] and control:GetParent() == row then
                Check(Point(control) + control:GetWidth() <= row:GetWidth() + 1, label .. ": " .. key .. " inside its cell")
            end
        end
    end
end
-- Flow columns used by the checklist: distinct x of field rows.
local function FlowColumns(core)
    local xs, count = {}, 0
    for _, row in ipairs(Rows(core, "field-row")) do
        local x = math.floor(Point(row) + 0.5)
        if not xs[x] then xs[x] = true; count = count + 1 end
    end
    return count
end

---------------------------------------------------------------------------
-- 1. Checklist columns follow the measured width (zh / en, 3 targets)
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do
        local counts = {}
        for _, screen in ipairs({ { 1920, 1080, "wide" }, { 1280, 720, "default" }, { 640, 480, "narrow" } }) do
            local _, core, _, flush = Start(target, locale, screen)
            RegisterWide(core, "YiboLayoutA", "layout.a", locale)
            local view = core.AccountView
            view:Toggle("overview"); flush()
            if screen[3] == "wide" then
                Check(view:SetWindowDimension("width", view:GetWindowSizeSettings().maxWidth), "widen the window"); flush()
            end
            Show(core, flush, "fields")
            local pick = Row(core, "fields.page:layout.a")
            if pick then pick:Fire("OnClick") else Row(core, "fields.pageChoice").choice.onValueChanged("layout.a", {}) end
            flush()
            local label = table.concat({ target, locale, screen[3] }, "/")
            Fits(core, label)
            local columns = FlowColumns(core)
            counts[screen[3]] = columns
            local header = Row(core, "fields.header")
            Check(header and header.flowColumns == columns, label .. ": header repeats over every flow column")
            local selectAll, selectNone, reset = Row(core, "fields.all"), Row(core, "fields.none"), Row(core, "fields.reset")
            local xAll, toolbarY = Point(selectAll)
            local xNone, noneY = Point(selectNone)
            local xReset, resetY = Point(reset)
            Check(toolbarY == noneY and toolbarY == resetY and toolbarY > select(2, Point(header)),
                label .. ": all three actions share a row above the checklist")
            Check(xAll + selectAll:GetWidth() <= xNone and xNone + selectNone:GetWidth() <= xReset
                and math.abs(xReset + reset:GetWidth() - (Instance(core).content:GetWidth() - 2)) < 1,
                label .. ": toolbar is right-aligned without overlap")
            for _, button in ipairs({ selectAll, selectNone, reset }) do
                Check(core.AccountView._settingsKit:Measure(button.label:GetText()) <= button:GetWidth() + 0.5,
                    label .. ": toolbar label fits without wrapping")
            end
            -- Column count is exactly what the measured detail width holds:
            -- cell = widest name (capped 200) + measured 主表 + 悬停 headers.
            local kit, theme = view._settingsKit, core.UITheme
            local available = Instance(core).content:GetWidth() - 2 - Point(header)
            local titleW = kit:Measure(core:Text("SETTINGS.FIELDS_COL_FIELD"), theme.Font.assist)
            for index = 1, 24 do titleW = math.max(titleW, kit:Measure(TITLES[locale][index])) end
            local gripWidth = Rows(core, "field-row")[1].grip:GetWidth()
            titleW = math.min(200, math.max(titleW, kit:Measure(EXTRA[locale])) + kit.GAP) + gripWidth
            local mainW = math.max(16, kit:Measure(core:Text("CORE.TABLE"), theme.Font.assist)) + 10
            local hoverW = math.max(16, kit:Measure(core:Text("CORE.HOVER"), theme.Font.assist)) + 10
            local expected = view._internal.FieldsFlowLayout(available, 21, titleW, mainW, hoverW)
            expected = math.ceil(21 / math.ceil(21 / expected))   -- balanced to the columns the 21 Slots items fill
            if os.getenv("YIBO_LAYOUT_DEBUG") then print(label, "available", available, "cell", titleW, mainW, hoverW, "columns", columns) end
            Check(columns == expected, label .. ": columns from measured width " .. available .. " = " .. expected .. ", got " .. columns)
            Check(columns == 1 or columns * (titleW + mainW + hoverW) + (columns - 1) * theme.Space.lg <= available, label .. ": every column holds a full cell")
            local headerDividers, bodyDividers = 0, 0
            local headerX = Point(header)
            local stride = (header:GetWidth() + theme.Space.lg) / columns
            for _, divider in ipairs(Rows(core, "fields-divider")) do
                if divider.settingKey == "fields.headerDivider" or divider.settingKey == "fields.columnDivider" then
                    local x = Point(divider) - headerX + theme.Space.lg / 2
                    Check(math.abs(x / stride - math.floor(x / stride + 0.5)) < 0.01,
                        label .. ": divider stays in the gutter between complete checkbox groups")
                    if divider.settingKey == "fields.headerDivider" then
                        headerDividers = headerDividers + 1
                    else
                        bodyDividers = bodyDividers + 1
                    end
                end
            end
            Check(headerDividers == columns - 1 and bodyDividers >= columns - 1, label .. ": all occupied columns are visually separated")
            Check((Row(core, "fields.paneDivider") ~= nil) == (pick ~= nil), label .. ": page-list divider only appears side by side")
            -- Each column's title part holds the widest visible name.
            local theme = core.UITheme
            for _, row in ipairs(Rows(core, "field-row")) do
                Check(row.title:GetWidth() >= 40, label .. ": title part keeps a readable width")
            end
            for _, text in ipairs(header.labels) do
                if text:IsShown() and (text:GetText() or "") ~= "" then
                    Check(theme:MeasureText(theme.Font.assist, text:GetText()) <= text:GetWidth() + 0.5, label .. ": header label fits")
                end
            end
            -- Group headings in the all-groups view, items stay in groups.
            Check(Row(core, "fields.groupHeading:Summary") and Row(core, "fields.groupHeading:Slots"), label .. ": group headings")
            local summaryY = select(2, Point(Row(core, "fields.groupHeading:Summary")))
            local slotsY = select(2, Point(Row(core, "fields.groupHeading:Slots")))
            for _, row in ipairs(Rows(core, "field-row")) do
                local index = tonumber(row.fieldID:match("^f(%d+)$"))
                local _, y = Point(row)
                if index and index <= 4 then Check(y < summaryY and y > slotsY, label .. ": Summary item under its heading")
                elseif index then Check(y < slotsY, label .. ": Slots item under its heading") end
            end
        end
        -- The synthetic font measures Latin at about twice the real width, so
        -- English gets one column fewer here than in the game.
        local name = target .. "/" .. locale
        local seen = string.format("narrow %d, default %d, wide %d", counts.narrow, counts.default, counts.wide)
        -- (The narrow window stacks the page list into a choice row, so its
        -- detail pane can be wider than the default window's.)
        Check(counts.default < counts.wide, name .. ": a wider window adds columns (" .. seen .. ")")
        if target == "Forever" then print(name .. " columns: " .. seen) end
    end
end
print("PASS checklist columns: 3 targets x zh/en x wide/default/narrow, measured, no overflow")

-- Pure column formula: the cell is title + 主表 + 悬停; columns = how many
-- cells and gaps fit; never more columns than items; one column when a
-- single cell does not fit (the title part shrinks, tooltip keeps the name).
do
    local _, core = Start("Mists", "zhCN", { 1280, 720 })
    local Flow = core.AccountView._internal.FieldsFlowLayout
    local count, width, columns = Flow(600, 30, 100, 40, 40)
    Check(count == 3 and width == 186 and columns.title == 106 and columns.hover.x == 146, "600 px, 180 px cells, 20 px gaps -> 3 columns")
    count = Flow(1000, 30, 100, 40, 40); Check(count == 5, "1000 px -> 5 columns")
    count = Flow(1000, 3, 100, 40, 40); Check(count == 3, "never more columns than items")
    count, width, columns = Flow(150, 30, 100, 40, 40)
    Check(count == 1 and width == 150 and columns.title == 70, "too narrow for one cell: one column, title gives way")
    count = Flow(700, 30, 100, 40, 0); Check(count == 4 and Flow(700, 30, 100, 40, 40) == 3, "pages without hover pack more columns")
end

---------------------------------------------------------------------------
-- 2. Behaviour inside the flowed checklist
---------------------------------------------------------------------------
do
    local _, core, _, flush = Start("Forever", "zhCN", { 1280, 720 })
    local page, preview = RegisterWide(core, "YiboLayoutA", "layout.a")
    local view = core.AccountView
    view:Toggle("overview"); flush()
    Check(view:SetWindowDimension("width", view:GetWindowSizeSettings().maxWidth), "widen for multiple field columns"); flush()
    Show(core, flush, "fields")
    Row(core, "fields.page:layout.a"):Fire("OnClick"); flush()
    Check(FlowColumns(core) >= 2, "flowed")
    -- Main off disables hover; the stored choice is kept.
    local f1 = Row(core, "fields:layout.a:f1")
    Check(f1.main:GetChecked() and f1.hover:IsEnabled() and f1.hover:GetChecked(), "f1 on in both")
    f1.main:Fire("OnClick"); flush()
    f1 = Row(core, "fields:layout.a:f1")
    Check(not f1.hover:IsEnabled() and f1.hover:GetChecked() and preview.f1 == true, "hover disabled while main off, choice kept")
    Check(view:GetSettings().fields["layout.a"].f1 == false, "main writes settings.fields[page][field]")
    -- A field in another flow column writes its own key.
    local f20 = Row(core, "fields:layout.a:f20")
    Check(f20.flowColumn and f20.flowColumn > 1, "f20 lives in a later column")
    f20.main:Fire("OnClick"); flush()
    Check(view:GetSettings().fields["layout.a"].f20 == true, "f20 main writes its key")
    Row(core, "fields:layout.a:f20").hover:Fire("OnClick"); flush()
    Check(preview.f20 == true, "f20 hover writes through SetPreviewFieldVisible")
    -- Hover-only row: no main switch, hover active.
    local extra = Row(core, "fields:layout.a:extra")
    Check(extra and not extra.main:IsShown() and extra.mainDash:IsShown() and extra.hover:IsEnabled(), "hover-only row: dash + active hover")
    extra.hover:Fire("OnClick"); flush()
    Check(preview.extra == true, "hover-only writes its preview key")
    -- Bulk and restore.
    Row(core, "fields.none"):Fire("OnClick"); flush()
    for index = 1, 24 do Check(not view:GetFieldVisible("layout.a", "f" .. index), "select none clears f" .. index) end
    Check(preview.extra == false, "select none clears hover-only")
    Row(core, "fields.all"):Fire("OnClick"); flush()
    for index = 1, 24 do Check(view:GetFieldVisible("layout.a", "f" .. index) and preview["f" .. index], "select all sets f" .. index) end
    Row(core, "fields.reset"):Fire("OnClick"); flush()
    Check(view:GetSettings().fields["layout.a"] == nil, "restore clears saved main choices")
    Check(preview.f1 and preview.f2 and not preview.f3 and not preview.extra, "restore applies declared hover defaults")
    -- Group filter: a single group shows no headings.
    Row(core, "fields.group").choice.onValueChanged("Summary", { value = "Summary" }); flush()
    Check(Row(core, "fields.groupHeading:Summary") == nil and Row(core, "fields:layout.a:f5") == nil and Row(core, "fields:layout.a:f1"), "filtered group: no heading, only its items")
    Fits(core, "filtered")
end
print("PASS flowed checklist behaviour: hover subset, hover-only, keys, bulk, restore, group filter")

---------------------------------------------------------------------------
-- 3. 页面与入口 blocks, 4. 常规 / 窗口 sections
---------------------------------------------------------------------------
for _, locale in ipairs({ "zhCN", "enUS" }) do
    for _, screen in ipairs({ { 1920, 1080, "wide" }, { 640, 480, "narrow" } }) do
        local _, core, _, flush = Start("Forever", locale, screen)
        RegisterWide(core, "YiboLayoutA", "layout.a")
        local view = core.AccountView
        view:Toggle("overview"); flush()
        if screen[3] == "wide" then view:SetWindowDimension("width", view:GetWindowSizeSettings().maxWidth); flush() end
        local label = locale .. "/" .. screen[3]
        Show(core, flush, "entries")
        Fits(core, label .. "/entries")
        local headers = #Rows(core, "table-header")
        local entryRows = Rows(core, "entry-row")
        Check(#entryRows == 8, label .. ": every page has one row")
        if screen[3] == "narrow" then
            Check(headers == 1, label .. ": narrow entries table is one block")
        else
            Check(headers >= 2, label .. ": wide entries table flows into blocks, got " .. headers)
            local seen = {}
            for _, row in ipairs(entryRows) do Check(not seen[row.pageID], "row listed once"); seen[row.pageID] = true end
        end
        Show(core, flush, "general")
        Fits(core, label .. "/general")
        local languageX = Point(Row(core, "language"))
        local hoverRow = Row(core, "entry.previewPageID")
        local hoverX = Point(hoverRow)
        if screen[3] == "narrow" then
            Check(languageX == hoverX, label .. ": narrow 常规 stacks its sections")
        else
            Check(hoverX > languageX, label .. ": wide 常规 places hover beside language")
        end
        Show(core, flush, "window")
        Fits(core, label .. "/window")
        local sizeX, resetX = Point(Row(core, "window.width")), Point(Row(core, "window.resetSize"))
        if screen[3] == "narrow" then Check(sizeX == resetX, label .. ": narrow 窗口 stacks")
        else Check(resetX > sizeX, label .. ": wide 窗口 puts reset beside size") end
        for _, page in ipairs({ "roster", "ordering", "bar", "floating", "floatingAppearance" }) do Show(core, flush, page); Fits(core, label .. "/" .. page) end
    end
end
print("PASS entries blocks and general/window sections adapt; no page overflows")

print("PASS settings layout: " .. checks .. " checks")
