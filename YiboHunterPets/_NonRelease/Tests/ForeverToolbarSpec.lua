-- Real Core manifests, with the page's local factories exposed only in this test.
local boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
for _, target in ipairs({ "Mists", "Retail", "Forever" }) do
    local env, core = boot(target)
    local theme = core.UITheme
    local page = env.CreateFrame("Frame", nil, env.UIParent)
    local ordinary = theme:CreateDropdown(page, 120, {})
    assert(not ordinary.inlineDropdown)
    if target ~= "Forever" then
        assert(not theme:CreateDropdown(page, 120, {}, "inline").inlineDropdown)
    else
        local source = assert(io.open("YiboHunterPets/Forever/Page.lua", "r"))
        local chunk = assert(loadstring(source:read("*a") .. "\nreturn CreateToolbar, FlowToolbar, NewRow"))
        source:close()
        local addon = { core = core, PAGE_VIEWS = { "skills", "zones" } }
        setfenv(assert(loadfile("YiboHunterPets/Forever/Locales/Resources.lua")), env)("YiboHunterPets", addon)
        addon.RegisterLocale(core)
        local create, flow, row = setfenv(chunk, env)("YiboHunterPets", addon)
        local shared = theme.GetBusinessTabWidth
        local function CheckLayout(width, zones)
            for _, dropdown in pairs(page.filterMenus) do dropdown.notInView = zones end
            page.zoneSelect.notInView = not zones
            page.pinZone.notInView = not zones
            page.summary:SetText(zones and addon.Text("knownMissing") or "")
            local height = flow(page, width)
            local a, b = page.viewButtons.skills, page.viewButtons.zones
            local inset = theme.Geometry.mainInset
            assert(a.points[1][4] == inset and a.points[1][5] == -inset)
            local p = b.points[1]
            assert(p[1] == "LEFT" and p[2] == a and p[3] == "RIGHT" and p[4] == 0 and p[5] == 0)
            local right, bottom = a:GetWidth() + b:GetWidth(), 34
            assert(right <= width)
            local first = page.characterSelect.points[1]
            if width == 320 then assert(first[4] == inset and first[5] == -inset - 34 - theme.Space.xs)
            else assert(first[4] == inset + right + theme.Space.sm) end
            for _, control in ipairs(page.tools) do
                if not control.notInView then
                    local point = control.points[1]
                    local x, y = point[4] - inset, -point[5] - inset
                    assert(x >= right or y >= bottom + theme.Space.xs)
                    right, bottom = x + control:GetWidth(), math.max(bottom, y + control:GetHeight())
                    assert(right <= width and bottom <= height)
                end
            end
            if zones then
                local top = -page.summary.points[1][5] - inset
                assert(top >= bottom + theme.Space.xs and top + page.summary:GetHeight() == height)
            end
        end
        for _, language in ipairs({ "zh", "en" }) do
            core.Locale.previewLanguage = language
            for _, legacy in ipairs({ false, true }) do
                theme.GetBusinessTabWidth = nil
                if not legacy then theme.GetBusinessTabWidth = shared or function() return 132 end end
                page = env.CreateFrame("Frame", nil, env.UIParent)
                create(page)
                for _, tab in pairs(page.viewButtons) do
                    local label = tab.label:GetText()
                    local expected = legacy and math.max(112, theme:MeasureText(theme.Font.body, label) + 32)
                        or theme:GetBusinessTabWidth(label)
                    assert(tab:GetWidth() == expected and tab:GetHeight() == 34 and tab.label:GetJustifyH() == "CENTER")
                end
                for _, zones in ipairs({ false, true }) do
                    CheckLayout(1800, zones)
                    CheckLayout(320, zones)
                end
            end
        end
        theme.GetBusinessTabWidth = shared
        page.content = page
        local rank = row(page, "rank")
        local track, where = rank.track, rank.where
        function where:SetBackdropBorderColor(_, _, _, alpha) self.edge = alpha or 1 end
        function where:SetBackdropColor(_, _, _, alpha) self.fill = alpha or 1 end
        where:SetState("default")
        assert(where:GetHeight() == 22 and where.edge == 0 and where.fill == 0)
        where:Fire("OnEnter")
        assert(where.edge > 0 and rank.hover:IsShown())
        where:Fire("OnLeave")
        assert(where.edge == 0 and where.fill == 0)
        where:SetState("selected"); where:Fire("OnLeave")
        assert(where.edge > 0 and where.fill > 0)
        where:SetEnabled(false); where:Fire("OnDisable"); where:Fire("OnEnter")
        assert(where.state == "disabled")
        where:SetEnabled(true); where:Fire("OnEnable")
        assert(where.state == "selected")
        assert(track.inlineDropdown and not page.filterMenus.source.inlineDropdown)
        function track:SetBackdropBorderColor(_, _, _, alpha) self.edge = alpha end
        function track.arrow:SetAlpha(alpha) self.opacity = alpha end
        track:SetState("default")
        assert(track.edge == 0 and track.arrow:GetText() == "v")
        track:Fire("OnEnter")
        assert(track.edge == 1)
        track:Fire("OnClick")
        track:Fire("OnLeave")
        assert(track.menu:IsShown() and track.edge == 1 and track.arrow:GetText() == "^")
        track.menu:Hide()
        assert(track.edge == 0 and track.arrow:GetText() == "v")
        track:SetEnabled(false); track:Fire("OnDisable")
        assert(track.arrow.opacity == 0.5 and track.arrow:GetText() == "v")
        track:SetEnabled(true); track:Fire("OnEnable")
        assert(track.arrow.opacity == 1)
    end
end
print("Forever hunter toolbar and inline dropdown: three targets passed")
