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
        assert(title:sub(-#page) == page)
        if forever then
            assert(title:match("^|cff%x%x%x%x%x%x.+ · |r") and title:find("|r" .. page, 1, true))
        else
            assert(not title:find("|c", 1, true))
        end
        SameColor(frame.title.textColor, colors.text)
        Button("overview", true)
        local icon = Button("characters", false).icon:GetTexture()
        frame.navToggle:Fire("OnClick")
        local compact = Button("characters", false)
        assert(icon and compact.icon:GetTexture() == icon and compact.tooltipTitle and not compact.label:IsShown())
        compact:Fire("OnClick")
        Button("characters", true)
        Button("overview", false)
        frame.settingsButton:Fire("OnClick")
        assert(frame.navMode == "settings" and Button("settings-general", true).label:IsShown())
        Button("settings-window", false):Fire("OnClick")
        Button("settings-window", true)
        frame.settingsButton:Fire("OnClick")
        assert(frame.navMode == "icons")
        frame.navToggle:Fire("OnClick")
        Button("overview", false):Fire("OnClick")
        assert(frame.title:GetText() == title and Button("overview", true).label:IsShown())
    end
end
print("PASS navigation styles and transitions: 3 targets x 2 languages")
