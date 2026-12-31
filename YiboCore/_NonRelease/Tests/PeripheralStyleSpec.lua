local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")

local function SameColor(actual, expected, alpha)
    for i = 1, 3 do assert(actual[i] == expected[i], "channel " .. i) end
    assert(actual[4] == (alpha or expected[4]))
end

for _, target in ipairs({ "Forever", "Mists", "Retail" }) do
    for _, locale in ipairs({ "zhCN", "enUS" }) do
        local env, core, event, flush = Boot(target, nil, nil, function(client)
            client.GetLocale = function() return locale end
            local methods = getmetatable(client.UIParent).__index
            function methods:SetColorTexture(...) self.tint = { ... } end
            function methods:SetBackdropBorderColor(...) self.edge = { ... } end
        end)
        event("ADDON_LOADED"); event("PLAYER_LOGIN"); flush()
        local colors, forever = core.UITheme.Colors, target == "Forever"
        local view = core.AccountView
        for _, id in ipairs({ "overview", "characters" }) do
            assert(view:ShowPreview(id, env.UIParent))
            local title = view.frame.title:GetText()
            local page = view._pages[id].title
            assert(title:sub(-#page) == page and title:find(" · ", 1, true))
            assert((title:match("^|cff%x%x%x%x%x%x.+ · |r") ~= nil) == forever)
            view:HidePreview()
            assert(not view.frame:IsShown())
        end

        local menu = core.ItemActionsMenu
        menu:EnsureFrames()
        for level, panel in ipairs({ menu.frame, menu.sub }) do
            panel:Show()
            menu:Render(panel, { { kind = "title", text = "Item", disabled = true },
                { kind = "separator" }, { kind = "action", text = "Select" } }, level)
            SameColor(panel.edge, colors.line)
            local separator = panel.rows[2]
            assert(separator.rule:IsShown() and not separator.highlight:IsShown())
            SameColor(separator.rule.tint, forever and colors.lineSoft or colors.line)
            assert(separator:GetHeight() == menu.SEPARATOR_HEIGHT and panel.rows[3].highlight:IsShown())
        end

        local readings, floating = core.FloatingReadings, core.FloatingFrames
        local id = assert(readings:CreateFrame("Daily"))
        assert(readings:AddItem(id, { providerID = "Absent:readings", itemType = "thing",
            objectID = 1, scope = { kind = "current" } }))
        floating:InvalidateLayout(id); flush()
        floating:SetAltDown(true)
        local widget = floating:GetWidget(id)
        assert(widget.closeButton:IsShown() and widget.collapseButton:IsShown())
        for _, button in ipairs({ widget.closeButton, widget.collapseButton }) do
            local fill = button.children[1]
            local idle = forever and colors.panel or { 0.06, 0.08, 0.10 }
            local hover = button == widget.closeButton and { 0.68, 0.14, 0.16 } or { 0.08, 0.42, 0.39 }
            SameColor(fill.tint, idle, 0.96)
            button:Fire("OnEnter")
            SameColor(fill.tint, forever and colors.toolbar or hover, 1)
            button:Fire("OnLeave")
            SameColor(fill.tint, idle, 0.96)
        end
        floating:SetAltDown(false)
        assert(not floating:AreQuickButtonsShown(id))
        print(target, locale, "peripheral styles OK")
    end
end
