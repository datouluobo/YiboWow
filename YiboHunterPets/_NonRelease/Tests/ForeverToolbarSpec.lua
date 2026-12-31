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
        local create, flow, row = setfenv(chunk, env)("YiboHunterPets", {
            core = core, Text = function(key) return key end, PAGE_VIEWS = { "skills", "zones" },
        })
        create(page)
        page.zoneSelect.notInView = true
        page.pinZone.notInView = true
        flow(page, 1800)
        local tabs = page.viewButtons.skills:GetWidth() + page.viewButtons.zones:GetWidth()
        assert(page.characterSelect.points[1][4] == 6 + tabs + 12)
        flow(page, 320)
        assert(page.characterSelect.points[1][4] == 6 and page.characterSelect.points[1][5] == -44)
        page.content = page
        local track = row(page, "rank").track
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
