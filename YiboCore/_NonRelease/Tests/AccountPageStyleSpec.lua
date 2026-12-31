-- Run from the repository root with Lua 5.1. Record paint calls omitted by FrameFixture.
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local function Color(actual, expected)
    assert(actual and actual[1] == expected[1] and actual[2] == expected[2] and actual[3] == expected[3],
        "unexpected paint: " .. table.concat(actual or {}, ",") .. " expected " .. table.concat(expected, ","))
end

local function Replay(target, locale)
    local env, core, event, flush = Boot(target, nil, nil, function(client)
        client.GetLocale = function() return locale end
        local methods = getmetatable(client.UIParent).__index
        function methods:SetBackdropBorderColor(...) self.edge = { ... } end
        function methods:SetBackdropColor(...) self.fill = { ... } end
        function methods:SetAlpha(alpha) self.alpha = alpha end
    end)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    local view, colors = core.AccountView, core.UITheme.Colors
    local modern = target == "Forever"
    local heading = modern and colors.text or colors.accent
    view:Toggle("overview"); flush()
    local function Page(id)
        view:ShowPage(id); flush()
        assert(not view._pages[id].lastError, view._pages[id].lastError)
        return assert(view.frame.instances[id])
    end
    local function Settings(id)
        view:ShowSettings(id); flush()
        assert(not view._pages.settings.lastError, view._pages.settings.lastError)
        return view.frame.instances.settings.rows
    end
    local function Find(rows, key)
        for _, row in ipairs(rows) do if row:IsShown() and row.settingKey == key then return row end end
        error(key)
    end
    Page("characters")
    for _, id in ipairs({ "general", "roster", "ordering", "entries", "fields", "floating", "floatingAppearance" }) do
        Settings(id)
    end
    local input = Find(Settings("window"), "window.width").input
    input:SetFocus(); Color(input.edge, colors.accent)
    input:ClearFocus(); Color(input.edge, modern and colors.controlEdge or colors.accent)
    local rows = Settings("bar")
    local check = Find(rows, "bar.locked")
    assert(not check:IsEnabled())
    local edge = check.box.edge
    check:Fire("OnEnter"); Color(check.box.edge, modern and edge or colors.accent)
    check:Fire("OnLeave"); Color(check.box.edge, edge)
    Color(check.label.textColor, modern and colors.muted or colors.text)
    Find(rows, "bar.enabled"):Fire("OnClick"); flush()
    check = Find(Settings("bar"), "bar.locked")
    assert(check:IsEnabled()); Color(check.label.textColor, colors.text)
    check:Fire("OnEnter"); Color(check.box.edge, colors.accent)
    local kit = view._settingsKit
    for _, kind in ipairs({ "list-row", "floating-frame-row" }) do
        local row = kit.factories[kind](env.UIParent)
        kit:SetListSelection(row, true)
        assert(row.marker:IsShown() and (row.listHover.alpha or 1) == (modern and 0 or 1))
        Color(row.fill, colors.selected)
        kit:SetListSelection(row, false)
        assert(not row.marker:IsShown() and (row.listHover.alpha or 1) == 1 and row.fill[4] == 0)
    end
    Color(Page("help").notesHeading.textColor, heading)
    local about = Page("about")
    Color(about.childHeading.textColor, heading)
    local link = about.hero.linkBox
    link:SetFocus(); Color(link.edge, colors.accent)
    link:ClearFocus(); Color(link.edge, modern and colors.controlEdge or colors.accent)
    Page("release-notes")
    local content = env.CreateFrame("Frame", nil, env.UIParent)
    local item = { zh = "测试", en = "Test" }
    local groups = { { name = "Core", releases = { { version = "1.0", notice = item, added = { item } } } } }
    core._private.ReleaseNotesRenderer:Render(content, groups, 360)
    local pool = content.releaseNotePool
    Color(pool.addon[1].textColor, heading)
    Color(pool.section[1].textColor, modern and colors.muted or colors.accent)
    Color(pool.item[1].textColor, colors.text); Color(pool.notice[1].textColor, colors.warning)
    Page("overview")
    print("PASS account pages", target, locale)
end
for _, target in ipairs({ "Forever", "Mists", "Retail" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do Replay(target, locale) end
end
