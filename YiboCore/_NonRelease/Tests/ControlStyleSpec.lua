-- Run from repository root with Lua 5.1. Optional baseline loader supplies
-- the two pre-change UI sources via BASELINE[path] for exact trace comparison.
local harness = dofile("_NonRelease/BusinessReleaseHarness-20261122/Harness.lua")
local original = loadfile
local function replay(client, suffix, before)
    local modern = client == "Forever" and not before
    loadfile = function(path)
        if before and BASELINE[path] then return loadstring(BASELINE[path], "@" .. path) end
        return original(path)
    end
    local run = harness.Boot({ client = client, coreRoot = "YiboCore", coreManifest = "YiboCore_" .. suffix .. ".toc" })
    loadfile = original
    local env, theme = run.env, run.Core.UITheme
    local c, methods = theme.Colors, getmetatable(env.UIParent).__index
    function methods:SetBackdropColor(...) self.fill = { ... } end
    function methods:SetBackdropBorderColor(...) self.edge = { ... } end
    -- FrameFixture stores the flag but does not dispatch native Button events.
    function methods:SetEnabled(value)
        if self.enabled == value then return end
        self.enabled = value
        self:Fire(value and "OnEnable" or "OnDisable")
    end
    local parent = env.CreateFrame("Frame", nil, env.UIParent)
    local trace = {}
    local function color(v) return table.concat({ v[1], v[2], v[3], v[4] or 1 }, ",") end
    local function luminance(rgb)
        local function linear(x) return x <= 0.04045 and x / 12.92 or ((x + 0.055) / 1.055) ^ 2.4 end
        return 0.2126 * linear(rgb[1]) + 0.7152 * linear(rgb[2]) + 0.0722 * linear(rgb[3])
    end
    local function over(fg, bg)
        local rgb, alpha = {}, fg[4] or 1
        for i = 1, 3 do rgb[i] = fg[i] * alpha + bg[i] * (1 - alpha) end
        return rgb
    end
    local minEdge, minText = math.huge, math.huge
    local function contrast(fg, bg)
        return (luminance(over(fg, bg)) + 0.05) / (luminance(bg) + 0.05)
    end
    local function sample(b, protected)
        if modern and not protected and b:IsEnabled() and b.state ~= "disabled" and b ~= (b.parent or {}).clearButton then
            for _, surface in ipairs({ c.panel, c.chrome, c.toolbar, over(c.bg, { 1, 1, 1 }) }) do
                local fill = over(b.fill, surface)
                minEdge = math.min(minEdge, contrast(b.edge, surface), contrast(b.edge, fill))
                minText = math.min(minText, contrast((b.label or b).textColor, fill))
                if b.placeholder then minText = math.min(minText, contrast(b.placeholder.textColor, fill)) end
                if b.arrow then minText = math.min(minText, contrast(b.arrow.textColor, fill)) end
            end
        end
        local _, _, _, x, y = unpack(b.points[1] or {})
        table.insert(trace, table.concat({ b:GetWidth(), b:GetHeight(), x or 0, y or 0, b.state or "", b:GetText(),
            b.label and b.label:GetText() or "", b.arrow and b.arrow:GetText() or "" }, ":"))
        if client ~= "Forever" or (protected and not b.viewMarker) then
            table.insert(trace, color(b.fill) .. color(b.edge) .. color((b.label or b).textColor)
                .. (b.arrow and color(b.arrow.textColor) or ""))
        end
    end
    local function cycle(b, protected)
        for _, state in ipairs({ "default", "selected", "disabled", "default" }) do
            b:SetState(state)
            local fill, edge = color(b.fill), color(b.edge)
            sample(b, protected)
            b.label:SetTextColor(unpack(c.warning))
            b:Fire("OnEnter"); sample(b, protected)
            if modern and not protected then
                assert(color(b.edge) == color(state == "disabled" and c.lineSoft or c.accent))
                assert(color(b.fill) == color(state == "disabled" and c.bg or state == "selected" and c.selected or c.toolbar))
            end
            b:Fire("OnLeave"); sample(b, protected)
            assert(color(b.label.textColor) == color(c.warning) and color(b.fill) == fill and color(b.edge) == edge)
        end
        b:Fire("OnEnter"); b:SetEnabled(false); sample(b, protected)
        if modern and not protected then assert(color(b.edge) == color(c.lineSoft)) end
        b:Fire("OnLeave"); b:SetEnabled(true); sample(b, protected)
        if modern and not protected then assert(color(b.edge) == color(c.controlEdge)) end
    end
    for _, kind in ipairs({ "default", "secondary", "primary", "danger", "disclosure", "view", "character" }) do
        cycle(theme:CreateButton(parent, 91, "操作 Action", kind), kind ~= "default" and kind ~= "secondary")
    end
    cycle(theme:CreateBusinessTabs(parent, { { id = "one", title = "一" } }).buttons.one, true)
    local options = { { value = 1, label = "Long label 长名称" } }
    cycle(theme:CreateAdaptiveChoice(parent, { options = options }).buttons[1], true)
    if modern then
        local tabs = theme:CreateBusinessTabs(parent, { { id = "mail", title = "收件箱" } })
        tabs:SetActive("mail")
        local choice = theme:CreateAdaptiveChoice(parent, { options = options })
        choice:SetValue(1)
        local need = choice:GetTabsWidth()
        assert(choice:Layout(need) == "tabs")
        for _, b in ipairs({ tabs.buttons.mail, theme:CreateButton(parent, 68, "全部", "view"), choice.buttons[1] }) do
            local width, height = b:GetWidth(), b:GetHeight()
            local marker = b == tabs.buttons.mail and tabs.activeGap or b.viewMarker
            b:SetState("selected"); b:Fire("OnEnter")
            assert(marker:IsShown() and marker.__yiboPixelRule.pixels == 2)
            assert(color(b.fill) == color(c.selected) and color(b.label.textColor) == color(c.accent) and b.edge[4] == 0)
            b:Fire("OnLeave"); b:SetState("default")
            assert(not marker:IsShown() and color(b.label.textColor) == color(c.muted))
            b:Fire("OnEnter"); assert(color(b.fill) == color(c.toolbar) and b.edge[4] == 0)
            b:Fire("OnLeave"); assert(color(b.fill) == color(c.panel))
            b:Fire("OnEnter"); b:SetEnabled(false); b:Fire("OnLeave")
            assert(color(b.fill) == color(c.bg) and b.edge[4] == 0)
            b:SetEnabled(true); b:SetState("disabled"); b:Fire("OnEnter")
            assert(color(b.fill) == color(c.bg) and not marker:IsShown())
            assert(b:GetWidth() == width and b:GetHeight() == height)
        end
        choice:SetOptions({ { value = 1, label = "全部", disabled = true } })
        assert(not choice.buttons[1]:IsEnabled() and not choice.buttons[1].viewMarker:IsShown())
        choice:SetOptions(options)
        assert(choice.buttons[1]:IsEnabled() and choice.buttons[1].viewMarker:IsShown())
        assert(choice:Layout(need - 1) == "dropdown" and choice.dropdown.edge[4] ~= 0)
        local toggle = theme:CreateButton(parent, 100, "隐藏已达成", "view", { toggle = true })
        toggle:SetState("selected")
        assert(color(toggle.edge) == color(c.line) and color(toggle.label.textColor) == color(c.text))
    end
    cycle(theme:CreateDropdown(parent, 120, options, "character"), true)
    local single = theme:CreateDropdown(parent, 120, options)
    local multi = theme:CreateMultiSelectDropdown(parent, 132, {})
    for _, box in ipairs({ single, multi }) do
        cycle(box)
        box:Fire("OnClick"); sample(box)
        assert(box.menu:IsShown() and box.arrow:GetText() == "v")
        if modern then assert(color(box.fill) == color(c.selected)) end
        box.menu:Hide(); sample(box)
        if modern then assert(color(box.fill) == color(c.nav)) end
    end
    single:Fire("OnClick"); single.menu.buttons[1]:Fire("OnClick")
    assert(single.value == 1 and not single.menu:IsShown())
    local input = theme:CreateInput(parent, { clearable = true, placeholder = "Search", value = "龙" })
    local clear = input.clearButton
    sample(input); sample(clear)
    input:Fire("OnEnter"); sample(input)
    if modern then assert(color(input.edge) == color(c.muted)) end
    input:SetFocus(); input:Fire("OnLeave"); sample(input)
    assert(color(input.edge) == color(c.accent))
    clear:Fire("OnEnter"); input:SetInputEnabled(false); sample(input); sample(clear)
    if modern then assert(not clear:IsEnabled() and color(input.edge) == color(c.lineSoft)) end
    input:SetInputEnabled(true); sample(input); sample(clear)
    if modern then assert(clear:IsEnabled() and color(input.edge) == color(c.controlEdge)) end
    clear:Fire("OnClick"); assert(input:GetText() == "" and input:HasFocus())
    input:Hide(); input:Show(); sample(input)
    if modern then assert(color(input.edge) == color(c.controlEdge)) end
    if client == "Forever" then
        -- Real mount toolbar, empty catalog, no model or scroll rendering.
        local ns = { DefaultSettings = { collectionStatus = {} }, L = function(_, key) return key end }
        for _, file in ipairs({ "GuideData", "Guide" }) do
            setfenv(assert(loadfile("YiboMounts/Forever/" .. file .. ".lua")), env)("YiboMounts", ns)
        end
        local g = ns.Guide
        g.snapshot, g.results, g.inset = { rows = {} }, {}, 6
        g.options = { states = { "unknown" }, sources = { "unknown" }, conditions = {} }
        function g:Draw() self:DrawTools(920, 40) end
        g:Create(parent); g:Draw()
        assert(g.reset.kind == "default" and g.search.clearButton and #g.boxes == 3)
        g.search:SetFocus(); g.search:InputText("龙")
        assert(g.filter.query == "龙")
        local box = g.boxes[1]
        box:Fire("OnClick"); assert(not g.search:HasFocus())
        box.menu.checks[1]:Fire("OnClick"); box.menu:Hide()
        assert(box.state == "selected" and g.filter.states.unknown)
        sample(box); sample(g.search); sample(g.reset); sample(g.chips[1])
        g.reset:Fire("OnClick"); sample(box); sample(g.search)
        assert(box.state == "default" and g.search:GetText() == "")
    end
    if modern then
        print(string.format("Minimum edge %.3f, text %.3f", minEdge, minText))
        assert(minEdge >= 3 and minText >= 4.5)
    end
    assert(#env.TEST_ERRORS == 0, tostring(env.TEST_ERRORS[1]))
    return table.concat(trace, "\n")
end
for client, suffix in pairs({ Forever = "Forever", Mists = "Mists", Retail = "Mainline" }) do
    local result = replay(client, suffix, false)
    if BASELINE then assert(result == replay(client, suffix, true), client .. " baseline mismatch") end
    print(client, "control styles OK", BASELINE and "baseline matched" or "")
end
