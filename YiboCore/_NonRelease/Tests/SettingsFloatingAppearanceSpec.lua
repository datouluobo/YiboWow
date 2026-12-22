-- Core settings page 悬浮框 · 外观 (UI/AccountPages/SettingsFloatingAppearance.lua,
-- design §5, §6.7, §7; 2026-12-18).  Real target manifests, synthetic client.
-- Covers: the page is its own navigation entry after 悬浮框 · 内容; target
-- choice (全局默认, item frames, feed frames); every §7.1/§7.2 control is
-- visible without toggling anything; per-field inherited (greyed, inherited
-- value, no 重置) vs override (full strength, 重置) and section/frame
-- resets; global defaults reach inheriting frames; the icon picker sets
-- collapseIcon and the collapsed widget texture follows, 改回自动, typed
-- file IDs; the size slider previews live on the widget and the preview;
-- feed frames: maxRows, click-through, Describe icon as the automatic icon;
-- the public editor Core.FloatingSettings:BuildAppearanceEditor; narrow and
-- English widths fit.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/SettingsFloatingAppearanceSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; if not value then error(label, 2) end end

local function Start(target, locale, screen)
    local env, core, event, flush = Boot(target, nil, nil, function(env)
        env.GetLocale = function() return locale or "zhCN" end
        env.UIParent:SetSize(screen and screen[1] or 1280, screen and screen[2] or 720)
        getmetatable(env.UIParent).__index.GetRegions = function() end
        env.StaticPopup_Show = function() return {} end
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
local function Show(core, flush, frameID)
    core.FloatingSettings:OpenAppearance(frameID); flush()
    local err = core.AccountView._pages.settings.lastError
    Check(not err, "appearance page renders: " .. tostring(err))
end
local function Refresh(core, flush)
    core.AccountView:RefreshPage(); flush()
    Check(not core.AccountView._pages.settings.lastError, "re-render: " .. tostring(core.AccountView._pages.settings.lastError))
end
local function Display(core) return core.Database:GetDB().settings.floatingDisplay end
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

local function FeedProvider(core, owner, providerID, icon)
    core:RegisterAddon(owner, { requiredAPI = 16 })
    local methods = {
        Describe = function() return { title = "Hub", icon = icon } end,
        GetRows = function() return { rows = { { id = "a", text = "Row A", attention = true } }, total = 1, attentionCount = 1 } end,
    }
    local ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.feeds", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
    return function() return core.Contracts:Unregister(owner, ref) end
end

local APPEARANCE = { "background", "border", "shadow", "classColor", "backgroundColor", "backgroundAlpha", "outline", "fontScale",
    "alpha", "spacing", "characterName", "countMode", "progressMode", "align", "collapseStyle", "badge", "collapseSize",
    "collapseIcon", "collapseIconInput", "collapseIconPreview", "collapsedMouse", "badgeFlash" }
local CONDITIONS = { "combat", "instance", "restOnly", "mouseoverFade" }

---------------------------------------------------------------------------
-- 1. Navigation, target choice, every control visible
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do
        local _, core, _, flush = Start(target, locale)
        local view, R = core.AccountView, core.FloatingReadings
        local unregister = FeedProvider(core, "YiboFixtureFeed", "YiboFixtureFeed:hub")
        local frameID = R:CreateFrame("Plan")
        view:Toggle("overview"); flush()
        Show(core, flush)
        local order = {}
        for _, button in ipairs(view.frame.navButtons) do
            if button:IsShown() and button.settingsTargetID then order[#order + 1] = button.settingsTargetID end
        end
        Check(order[9] == "floating" and order[10] == "floatingAppearance", target .. "/" .. locale .. ": two navigation pages")
        Check(Instance(core).heading:GetText() == core:Text("SETTINGS.NAV_FLOATING_APPEARANCE"), "localized heading")
        local choice = Row(core, "floating.appearanceTarget")
        local feedID = core.FloatingFeeds:FindFrame("YiboFixtureFeed:hub")
        local values = {}
        for index, option in ipairs(choice.choice.options) do values[index] = option.value end
        Check(values[1] == "__defaults" and values[2] == frameID and values[3] == feedID and #values == 3,
            target .. ": target choice = 全局默认, item frames, feed frames")
        Check(choice.choice:GetValue() == frameID, "first frame selected by default")
        Check(not Row(core, "floating.useDefaults"), "no inherit checkbox any more")
        for _, key in ipairs(APPEARANCE) do Check(Row(core, "floating.appearance." .. key), target .. ": shown without toggling: " .. key) end
        for _, key in ipairs(CONDITIONS) do Check(Row(core, "floating.conditions." .. key), target .. ": condition shown: " .. key) end
        Check((Row(core, "floating.conditions.petBattle") ~= nil) == core.FloatingFrames:SupportsPetBattles(), target .. ": pet battle per target")
        Check(Row(core, "floating.appearance.showNotApplicable") and not Row(core, "floating.appearance.maxRows"), "item frame fields")
        for _, id in ipairs({ "text", "layout", "collapse", "conditions" }) do Check(Row(core, "floating.section:" .. id), "section " .. id) end
        Fits(core, target .. "/" .. locale .. "/frame")
        -- Feed frame: maxRows + click-through, no show-N/A.
        choice.choice.onValueChanged(feedID); flush()
        Check(Row(core, "floating.appearance.maxRows") and Row(core, "floating.appearance.clickThrough")
            and not Row(core, "floating.appearance.showNotApplicable"), target .. ": feed frame fields")
        Fits(core, target .. "/" .. locale .. "/feed")
        Row(core, "floating.appearanceTarget").choice.onValueChanged("__defaults"); flush()
        Check(Row(core, "floating.appearance.background") and not Row(core, "floating.appearance.collapseToggle"), "defaults: all fields, no in-game toggle")
        Fits(core, target .. "/" .. locale .. "/defaults")
        unregister()
    end
end
print("PASS navigation, target choice, every control visible without toggling, fits")

---------------------------------------------------------------------------
-- 2. Inherited vs override, resets, global defaults
---------------------------------------------------------------------------
do
    local _, core, _, flush = Start("Mists")
    local view, R, FF = core.AccountView, core.FloatingReadings, core.FloatingFrames
    local frameID = R:CreateFrame("A")
    view:Toggle("overview"); flush()
    Show(core, flush, frameID)
    local bg = Row(core, "floating.appearance.background")
    Check(bg.inherited and not bg.overridden and bg.displayAlpha < 1 and not bg.reset:IsShown(), "inherited: greyed, no 重置")
    Check(bg:GetChecked() and bg.inheritedText == core:Text("SETTINGS.FLOATING_ON"), "inherited value shown")
    Check(bg:IsEnabled(), "inherited field still editable")
    bg:Fire("OnClick"); flush()
    bg = Row(core, "floating.appearance.background")
    Check(Display(core).frames[frameID].appearance.background == false and FF:GetAppearance(frameID).background == false, "change saves an override")
    Check(bg.overridden and not bg.inherited and bg.displayAlpha == 1 and bg.reset:IsShown(), "override: full strength + 重置")
    Check(bg.reset.tooltipLines and bg.reset.tooltipLines[1] == core:Text("SETTINGS.FLOATING_INHERITED_VALUE", core:Text("SETTINGS.FLOATING_ON")),
        "重置 tooltip names the inherited value")
    local alphaRow = Row(core, "floating.appearance.backgroundAlpha")
    Check(alphaRow.inherited and alphaRow.dropdown.value == 0.55, "inherited dropdown shows the default value")
    alphaRow.dropdown.onValueChanged(0.7, {}); flush()
    Check(FF:GetAppearance(frameID).backgroundAlpha == 0.7 and Row(core, "floating.appearance.backgroundAlpha").overridden, "dropdown override")
    -- Global default changes reach inheriting fields only.
    Row(core, "floating.appearanceTarget").choice.onValueChanged("__defaults"); flush()
    local border = Row(core, "floating.appearance.border")
    Check(not border.inherited and not border.reset:IsShown(), "defaults: built-in values are not 'inherited'")
    border:Fire("OnClick"); flush()
    Check(Display(core).defaults.appearance.border == true and FF:GetAppearance(frameID).border == true, "global default reaches the frame")
    Check(Row(core, "floating.appearance.border").reset:IsShown(), "defaults: changed field offers 重置 (built-in)")
    Row(core, "floating.appearance.background"):Fire("OnClick"); flush()
    Check(FF:GetAppearance(frameID).background == false, "frame override wins over the global default")
    Row(core, "floating.appearanceTarget").choice.onValueChanged(frameID); flush()
    border = Row(core, "floating.appearance.border")
    Check(border.inherited and border:GetChecked(), "frame shows the inherited global value")
    -- Field reset, section reset, frame reset.
    Row(core, "floating.appearance.background").reset:Fire("OnClick"); flush()
    Check(Display(core).frames[frameID].appearance.background == nil and Row(core, "floating.appearance.background").inherited, "重置 removes the override")
    Row(core, "floating.conditions.combat").dropdown.onValueChanged("collapse", {}); flush()
    Check(FF:GetConditions(frameID).combat == "collapse" and Row(core, "floating.conditions.combat").overridden, "condition override")
    Row(core, "floating.conditions.restOnly"):Fire("OnClick"); flush()
    Row(core, "floating.sectionReset:conditions"):Fire("OnClick"); flush()
    Check(Display(core).frames[frameID].conditions == nil and Row(core, "floating.conditions.combat").inherited, "section reset")
    Check(Display(core).frames[frameID].appearance.backgroundAlpha == 0.7, "section reset leaves other sections")
    Row(core, "floating.appearance.reset"):Fire("OnClick"); flush()
    Check(Display(core).frames[frameID].appearance == nil, "frame reset to global defaults")
    Row(core, "floating.appearanceTarget").choice.onValueChanged("__defaults"); flush()
    Row(core, "floating.appearance.reset"):Fire("OnClick"); flush()
    Check(Display(core).defaults.appearance == nil and Display(core).defaults.conditions == nil, "global defaults restored")
end
print("PASS inherited vs override display, field/section/frame resets, global defaults")

---------------------------------------------------------------------------
-- 3. Icon picker, typed ID, size slider live preview; hub default icon
---------------------------------------------------------------------------
do
    local _, core, _, flush = Start("Mists")
    local view, FF = core.AccountView, core.FloatingFrames
    local hubIcon = "Interface\\AddOns\\YiboFixtureFeed\\Media\\Icon"
    local unregister = FeedProvider(core, "YiboFixtureFeed", "YiboFixtureFeed:hub", hubIcon)
    flush()
    local feedID = core.FloatingFeeds:FindFrame("YiboFixtureFeed:hub")
    FF:Collapse(feedID); flush()
    local widget = FF:GetCollapsedWidget(feedID)
    Check(widget:IsShown() and widget.icon.texture == hubIcon and widget.iconCropped == false, "feed default icon is its Describe icon, uncropped")
    view:Toggle("overview"); flush()
    Show(core, flush, feedID)
    local preview = Row(core, "floating.appearance.collapseIconPreview")
    Check(preview.icon == hubIcon and preview.iconSource == "describe" and preview.preview.texture == hubIcon, "preview shows the automatic icon")
    Check(preview.state:GetText() == core:Text("SETTINGS.FLOATING_ICON_AUTO_DESCRIBE"), "state names the automatic source")
    -- IconPicker: 自动 previews the hub icon; confirming sets collapseIcon.
    local picked
    local original = core.ShowIconPicker
    core.ShowIconPicker = function(_, config) picked = config end
    Row(core, "floating.appearance.collapseIcon"):Fire("OnClick")
    Check(picked and picked.autoTexture == hubIcon and picked.icon == nil and picked.autoHint, "picker opened with the automatic icon")
    picked.onConfirm(134400); flush()
    Check(FF:GetAppearance(feedID, "collapseIcon") == 134400 and widget.icon.texture == 134400 and widget.iconCropped, "picked icon on the widget")
    preview = Row(core, "floating.appearance.collapseIconPreview")
    Check(preview.preview.texture == 134400 and preview.state:GetText() == core:Text("SETTINGS.FLOATING_ICON_CUSTOM_VALUE", "134400"),
        "preview follows the picked icon")
    Check(Row(core, "floating.appearance.collapseIconInput").input:GetText() == "134400", "ID field shows the icon")
    Row(core, "floating.appearance.collapseIconAuto"):Fire("OnClick"); flush()
    Check(FF:GetAppearance(feedID, "collapseIcon") == nil and widget.icon.texture == hubIcon, "改回自动")
    core.ShowIconPicker = original
    -- Typed ID / path; invalid text stays and reports.
    local input = Row(core, "floating.appearance.collapseIconInput")
    input.input:SetText("236000"); input.input:Fire("OnEnterPressed"); flush()
    Check(FF:GetAppearance(feedID, "collapseIcon") == 236000 and widget.icon.texture == 236000, "typed file ID applied")
    input = Row(core, "floating.appearance.collapseIconInput")
    input.input:SetText("bad|path"); input.input:Fire("OnEnterPressed"); flush()
    Check(FF:GetAppearance(feedID, "collapseIcon") == 236000 and input.error:GetText() == core:Text("SETTINGS.FLOATING_ICON_INVALID"), "invalid text refused")
    input.input:SetText(""); input.input:Fire("OnEnterPressed"); flush()
    Check(FF:GetAppearance(feedID, "collapseIcon") == nil, "empty = automatic")
    -- Size slider: live on the widget and the preview, no page rebuild.
    local sizeRow = Row(core, "floating.appearance.collapseSize")
    Check(sizeRow.slider.min == 16 and sizeRow.slider.max == 64 and sizeRow.slider:GetValue() == 24 and sizeRow.inherited, "slider 16-64, inherited 24")
    local rebuilds = 0
    local refreshPage = view.RefreshPage
    view.RefreshPage = function(...) rebuilds = rebuilds + 1; return refreshPage(...) end
    sizeRow.slider.bar:SetValue(48.4); flush()
    view.RefreshPage = refreshPage
    preview = Row(core, "floating.appearance.collapseIconPreview")
    Check(FF:GetAppearance(feedID, "collapseSize") == 48 and widget:GetWidth() == 48 and preview.previewSize == 48 and rebuilds == 0,
        "dragging previews live on the widget and the preview")
    sizeRow.slider.bar:Fire("OnMouseUp"); flush()
    sizeRow = Row(core, "floating.appearance.collapseSize")
    Check(sizeRow.overridden and sizeRow.reset:IsShown() and Display(core).frames[feedID].appearance.collapseSize == 48, "release saves the override")
    sizeRow.reset:Fire("OnClick"); flush()
    Check(FF:GetAppearance(feedID, "collapseSize") == 24 and widget:GetWidth() == 24, "重置 returns to the default size")
    -- In-game collapse toggle.
    Row(core, "floating.appearance.collapseToggle"):Fire("OnClick"); flush()
    Check(not FF:IsCollapsed(feedID), "toggle expands the frame in game")
    Row(core, "floating.appearance.collapseToggle"):Fire("OnClick"); flush()
    Check(FF:IsCollapsed(feedID), "toggle collapses it again")
    -- Feed-only fields.
    Row(core, "floating.appearance.maxRows").dropdown.onValueChanged(5, {}); flush()
    Check(core.FloatingFeeds:GetRowLimit(feedID) == 5, "maxRows reaches the feed runtime")
    Row(core, "floating.appearance.clickThrough"):Fire("OnClick"); flush()
    Check(FF:GetAppearance(feedID).clickThrough == true, "click-through saved")
    -- A global default icon is inherited; 自动 on the frame overrides it.
    Display(core).defaults = Display(core).defaults or {}
    Display(core).defaults.appearance = { collapseIcon = 237000 }
    FF:InvalidateLayout(feedID); Refresh(core, flush)
    Check(widget.icon.texture == 237000 and Row(core, "floating.appearance.collapseIconPreview").inherited, "global icon inherited, greyed")
    Row(core, "floating.appearance.collapseIconAuto"):Fire("OnClick"); flush()
    Check(Display(core).frames[feedID].appearance.collapseIcon == false and widget.icon.texture == hubIcon, "自动 overrides an inherited icon")
    Row(core, "floating.appearance.collapseIcon.reset"):Fire("OnClick"); flush()
    Check(widget.icon.texture == 237000, "重置 inherits the global icon again")
    Display(core).defaults.appearance = nil
    unregister()
end
print("PASS icon picker/ID set collapseIcon on the widget, size slider live preview, feed Describe icon default")

---------------------------------------------------------------------------
-- 4. Public editor (TaskHub 中枢外观) and narrow widths
---------------------------------------------------------------------------
do
    local env, core, _, flush = Start("Forever")
    local FF = core.FloatingFrames
    local unregister = FeedProvider(core, "YiboFixtureFeed", "YiboFixtureFeed:hub")
    flush()
    local feedID = core.FloatingFeeds:FindFrame("YiboFixtureFeed:hub")
    Check(core.Capabilities:Has("floating-settings", 1) ~= false, "capability registered")
    local host = env.CreateFrame("Frame", nil, env.UIParent)
    host:SetWidth(420)
    local after = 0
    local editor, height = core.FloatingSettings:BuildAppearanceEditor(host, feedID,
        { sections = { "collapse" }, noHeadings = true, afterChange = function() after = after + 1 end })
    Check(editor and height > 0, "editor renders into a host frame")
    local Get = function(key) return core.FloatingSettings:GetEditorRow(editor, key) end
    Check(Get("floating.appearance.collapseSize") and Get("floating.appearance.collapseIcon") and Get("floating.appearance.badge")
        and not Get("floating.appearance.background") and not Get("floating.conditions.combat"), "only the requested section")
    Get("floating.appearance.collapseSize").slider.bar:SetValue(40)
    Check(FF:GetAppearance(feedID, "collapseSize") == 40 and after == 1, "editor writes Core's appearance")
    Check(core.FloatingSettings:BuildAppearanceEditor(host, "nope") == nil, "unknown frame rejected")
    editor = core.FloatingSettings:BuildAppearanceEditor(host, feedID, { sections = { "collapse" } })
    Check(core.FloatingSettings:GetEditorRow(editor, "floating.appearance.collapseSize").slider:GetValue() == 40, "editor reads the same value")
    unregister()
end
for _, locale in ipairs({ "zhCN", "enUS" }) do
    local _, core, _, flush = Start("Mists", locale, { 640, 480 })
    local view, R = core.AccountView, core.FloatingReadings
    local frameID = R:CreateFrame("Alpha")
    core.FloatingFrames:SetAppearance(frameID, "border", true)
    view:Toggle("overview"); flush()
    Show(core, flush, frameID)
    local width = Instance(core).content:GetWidth()
    Check(width < 560, "narrow pane: " .. width)
    for _, key in ipairs(APPEARANCE) do Check(Row(core, "floating.appearance." .. key), "narrow: " .. key) end
    Fits(core, "narrow/" .. locale)
    Show(core, flush, "__defaults")
    Fits(core, "narrow defaults/" .. locale)
end
print("PASS public editor for one frame; narrow widths fit in zh/en")

print("PASS settings floating appearance: " .. checks .. " checks")
