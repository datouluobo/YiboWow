local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")

local function SameColor(actual, expected)
    for i, channel in ipairs(expected) do assert(actual[i] == channel, "color channel " .. i) end
end

for _, target in ipairs({ "Forever", "Mists", "Retail" }) do
    for _, language in ipairs({ "zhCN", "enUS" }) do
        local _, core, event, flush = Boot(target, nil, nil, function(env)
            env.GetLocale = function() return language end
            env.UIParent:SetSize(1280, 720)
            local methods = getmetatable(env.UIParent).__index
            function methods:SetBackdropColor(...) self.fill = { ... } end
            function methods:SetColorTexture(...) self.tint = { ... } end
            function methods:SetHighlightTexture(texture) self.highlight = texture end
        end)
        event("ADDON_LOADED"); event("PLAYER_LOGIN"); flush()
        local view, colors = core.AccountView, core.UITheme.Colors
        local forever = target == "Forever"
        view:Toggle("overview"); flush()
        local frame = view.frame
        local function Button(id, selected)
            for _, button in ipairs(frame.navButtons) do
                if button:IsShown() and button.pageID == id then
                    assert(button.marker:IsShown() == selected)
                    SameColor(button.fill, selected and colors.selected or { 0, 0, 0, 0 })
                    SameColor(button.label.textColor, selected and colors.accent or forever and colors.muted or colors.text)
                    assert(button.highlight.tint[4] == (forever and selected and 0 or 0.055))
                    return button
                end
            end
            error(target .. ": missing " .. id)
        end
        local title = frame.title:GetText()
        local page = view._pages.overview.title
        if forever then
            assert(title:sub(1, #page) == page and title:sub(#page + 1):match("^|cff%x%x%x%x%x%x · YiboCore v.+|r$"), title)
        else
            assert(title:sub(-#page) == page and not title:find("|c", 1, true))
        end
        local theme, sort = core.UITheme, frame.sortButton
        local caption, sortWidth, rightWidth = sort.label:GetText(), sort:GetWidth(), frame.controls:GetWidth()
        local navWidth, windowWidth, windowHeight = frame.nav:GetWidth(), frame:GetWidth(), frame:GetHeight()
        local function StableControls()
            assert(frame:GetWidth() == windowWidth and frame:GetHeight() == windowHeight)
            if forever then
                assert(sort.label:GetText() == caption and sort:GetWidth() == sortWidth)
                assert(frame.controls:GetWidth() == rightWidth)
            end
        end
        local groups, rows = #frame.navHeadings, #frame.navButtons
        assert(groups > 1)
        local font = forever and theme.Font.meta or theme.Font.assist
        local fixed = 2 * theme.Geometry.mainInset + groups * (font + 4) + rows * theme.Size.compact
        local chrome = theme.Geometry.titleBar + frame.navToggleHeight + 2
        for _, gap in ipairs({ 12, 8, 4, 12 }) do
            local viewport = fixed + (groups - 1) * gap
            frame.windowDrag = { width = gap == 12 and windowWidth or 600, height = viewport + chrome }
            view:RefreshWindowLayout()
            assert(frame.nav:GetWidth() == navWidth and frame:GetWidth() == frame.windowDrag.width)
            assert(frame.navContent:GetHeight() == fixed + (groups - 1) * (forever and gap or 12))
            local visible = 0
            for _, button in ipairs(frame.navButtons) do
                assert(button.icon:IsShown() and button.icon:GetTexture() and button.icon:GetWidth() == 22)
                if button.navigationY + button:GetHeight() <= viewport then visible = visible + 1 end
            end
            if forever or gap == 12 then assert(visible == rows and frame.navContent:GetWidth() == navWidth) end
        end
        frame.windowDrag = nil
        view:RefreshWindowLayout()
        StableControls()
        local firstY = Button("characters", false).navigationY
        view:ShowPage("characters"); flush()
        assert(Button("characters", true).navigationY == firstY and frame.nav:GetWidth() == navWidth)
        StableControls()
        view:ShowPage("overview"); flush()
        assert(frame.title:GetText() == title)
        SameColor(frame.title.textColor, colors.text)
        Button("overview", true)
        local icon = Button("characters", false).icon:GetTexture()
        frame.navToggle:Fire("OnClick")
        local compact = Button("characters", false)
        assert(icon and compact.icon:GetTexture() == icon and compact.tooltipTitle and not compact.label:IsShown())
        local compactWidth, compactY = frame.nav:GetWidth(), compact.navigationY
        compact:Fire("OnClick")
        assert(Button("characters", true).navigationY == compactY)
        Button("overview", false)
        frame.settingsButton:Fire("OnClick")
        assert(frame.navMode == "settings" and Button("settings-general", true).label:IsShown())
        local window = Button("settings-window", false)
        local settingsY = window.navigationY
        window:Fire("OnClick")
        assert(Button("settings-window", true).navigationY == settingsY and frame.nav:GetWidth() == navWidth)
        frame.settingsButton:Fire("OnClick")
        assert(frame.navMode == "icons" and frame.nav:GetWidth() == compactWidth)
        assert(Button("characters", true).navigationY == compactY)
        frame.navToggle:Fire("OnClick")
        Button("overview", false):Fire("OnClick")
        assert(frame.title:GetText() == title and Button("overview", true).label:IsShown())
        StableControls()
        local name = language == "zhCN" and "标题测试页面" or "Long page title"
        local owner = "HeaderSpec"
        assert(core:RegisterAddon(owner, { version = "1.0", requiredAPI = 15 }))
        assert(view:RegisterPage(owner, {
            id = "header-spec", title = name, icon = icon, previewEnabled = true, defaultEnabled = true,
            Create = function() end, Refresh = function() end,
        }))
        view:ShowPage("header-spec"); flush()
        StableControls()
        if forever then
            sort:Fire("OnEnter"); StableControls(); sort:Fire("OnLeave")
            for _, index in ipairs({ 2, 2, 1 }) do
                local option = sort.options[index]
                sort:SetValue(option.value); sort.onValueChanged(option.value, option); flush()
                StableControls()
            end
        end
        local function Identity(technical)
            return forever and (name .. " · " .. technical) or (technical .. " · " .. name)
        end
        local function Level(text, withIcon)
            local inset = withIcon and 44 or 16
            frame.windowDrag = { width = frame.controls:GetWidth() + inset + 14 + theme.Space.sm
                + theme:MeasureText(theme.Font.title, text), height = windowHeight }
            view:RefreshWindowLayout()
            local actual = frame.title:GetText():gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "")
            assert(actual == text and frame.pageIcon:IsShown() == withIcon, target .. ": " .. actual .. " vs " .. text)
            assert(frame.title:IsShown() == (text ~= ""))
        end
        Level(Identity(owner .. " v1.0"), true)
        Level(Identity(owner), true)
        Level(name, true)
        Level(name, false)
        Level("", false)
        frame.windowDrag = nil
        view:RefreshWindowLayout()
        StableControls()
        frame:Hide()
        assert(view:ShowPreview("header-spec"))
        local preview = frame.title:GetText():gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "")
        assert(preview == owner .. " v1.0 · " .. name, preview)
        view:HidePreview()
    end
end
print("PASS navigation styles and transitions: 3 targets x 2 languages")
