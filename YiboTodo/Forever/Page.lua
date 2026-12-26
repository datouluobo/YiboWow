local _, A = ...
local T = A.Text
local function Short(c)
    return A.core.Characters:FormatName(c, { nameMode = "short" }) or c.name
end
local function Copy(t)
    local result = {}
    for k, v in pairs(t) do result[k] = type(v) == "table" and Copy(v) or v end
    return result
end
local function Position(control, x, y, width)
    control:ClearAllPoints()
    control:SetPoint("TOPLEFT", x + 8, -y - 8)
    control:SetSize(width, 26)
    control:Show()
end
local function Tip(control, text)
    if not control.todoTip then
        control:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.todoTip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        control:HookScript("OnLeave", function() GameTooltip:Hide() end)
        control:HookScript("OnHide", function(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
    end
    control.todoTip = text
end
local function Acquire(page, kind)
    local pool = page[kind]
    pool.used = pool.used + 1
    local control = pool[pool.used]
    if not control then
        local theme = A.core.UITheme
        if kind == "buttons" then
            control = theme:CreateButton(page, 90, "")
            control.label:SetWordWrap(false)
        elseif kind == "menus" then
            control = theme:CreateDropdown(page, 180, {})
            control:SetMenuPageSize(6)
        else
            control = theme:CreateText(page, theme.Font.body, theme.Colors.text, "LEFT")
            control:SetWordWrap(false)
        end
        pool[pool.used] = control
    end
    return control
end
local function Label(page, x, y, w, text)
    local label = Acquire(page, "labels")
    Position(label, x, y, w)
    label:SetText(text)
end
local function Button(page, x, y, w, text, click, tip)
    local b = Acquire(page, "buttons")
    Position(b, x, y, w)
    b:SetText(text)
    b:SetState(click and "default" or "disabled")
    b:SetScript("OnClick", click)
    Tip(b, tip or text)
end
local function Redraw(page) A.Refresh(page, page.context) end
local function Composing(box)
    local check = box.IsInIMECompositionMode or box.IsInIMEComposition
    return check and check(box)
end
-- An edit box owns its text until the draft changes. A Core refresh may
-- arrive before the IME commits or before OnChanged has run.
local function Input(page, key, x, y, width)
    Label(page, x, y, width, T(key == "icon" and "iconFile" or key))
    local box = page.inputs[key]
    if not box then
        box = A.core.UITheme:CreateInput(page, { OnChanged = function(text, _, input)
            if input.draft and input.draft == page.draft then input.draft[key] = text end
        end })
        page.inputs[key] = box
    end
    if not box:HasFocus() then Position(box, x, y + 26, width) end
    box.active = true
    if box.draft ~= page.draft then
        box.draft = page.draft
        box:SetValue(page.draft[key])
    end
end
local function ReadInputs(page)
    local pending
    for key, box in pairs(page.inputs) do
        if box.active and box.draft == page.draft then
            if Composing(box) then pending = box else page.draft[key] = box:GetText() end
        end
    end
    return pending
end
local function Menu(page, key, x, y, width, options, value, change)
    Label(page, x, y, width, T(key))
    local menu = Acquire(page, "menus")
    Position(menu, x, y + 26, width)
    menu:SetOptions(options)
    menu:SetValue(value)
    menu:SetOnValueChanged(function(nextValue)
        change(nextValue)
        page.invalid = nil
        Redraw(page)
    end)
end
local function Pager(page, key, x, y, n, per)
    local total = math.max(1, math.ceil(n / per))
    local value = math.min(page[key] or 1, total)
    page[key] = value
    local function Step(delta)
        return function() page[key] = (value - 1 + delta) % total + 1; Redraw(page) end
    end
    Button(page, x, y, 28, "<", Step(-1))
    Label(page, x + 34, y, 64, value .. "/" .. total)
    Button(page, x + 98, y, 28, ">", Step(1))
    return (value - 1) * per
end
local function Editor(page, roster)
    local p = page.draft
    local function Switch(key, left, right, x)
        Button(page, x, 182, 182, T(p[key] and left or right), function()
            if key == "limited" and page.invalid == "badSelection" then page.invalid = nil end
            p[key] = not p[key]; Redraw(page)
        end)
    end
    if page.confirm then
        Label(page, 0, 0, 550, A.Title(A.db.plans[page.index]))
        Label(page, 0, 32, 550, T("confirm"))
        Button(page, 0, 70, 120, T("delete"), function()
            table.remove(A.db.plans, page.index)
            page.confirm, page.draft = nil, nil
            A.Changed(); Redraw(page)
        end)
        Button(page, 128, 70, 120, T("cancel"), function() page.confirm = nil; Redraw(page) end)
        return
    end
    Input(page, "name", 0, 0, 252)
    Input(page, "note", 260, 0, 296)
    local icons, found = {}, false
    for _, preset in ipairs(A.presets) do
        local id = preset[3]
        icons[#icons + 1] = { value = id, label = "|T" .. id .. ":18|t " .. T(preset[1]) }
        if p.icon == id then found = true end
    end
    if not found and not page.customIcon then
        icons[#icons + 1] = { value = p.icon, label = "|T" .. p.icon .. ":18|t " .. T("customIcon") }
    end
    icons[#icons + 1] = { value = "custom", label = T("customIcon") }
    Menu(page, "icon", 0, 58, 200, icons, page.customIcon and "custom" or p.icon, function(value)
        page.customIcon = value == "custom"
        if not page.customIcon then
            if page.inputs.icon then page.inputs.icon.active = false end
            p.icon = value
        end
    end)
    Input(page, "level", 208, 58, 108)
    local skills, seen = { { value = 0, label = T("any") } }, { [0] = true }
    for _, c in ipairs(roster) do
        local profile = A.core.DataDomains:Get(c.id, "professions")
        if profile and profile.state == "known" then
            for _, skill in ipairs(profile.data.professions or {}) do
                if not seen[skill.id] and skill.name and skill.name ~= "" then
                    skills[#skills + 1] = { value = skill.id, label = skill.name }
                    seen[skill.id] = true
                end
            end
        end
    end
    -- A plan can target a profession before its first character is scanned.
    for _, id in ipairs({ 171, 164, 333, 202, 165, 197, 182, 186, 393 }) do
        if not seen[id] then
            skills[#skills + 1] = { value = id, label = T("skill" .. id) }
            seen[id] = true
        end
    end
    if not seen[p.profession] then skills[#skills + 1] = { value = p.profession, label = T("savedSkill") } end
    Menu(page, "profession", 324, 58, 232, skills, p.profession, function(value) p.profession = value end)
    if p.preset and not page.index then
        Button(page, 250, 282, 300, T("preset") .. " · " .. T(p.preset) .. " >", function()
            if ReadInputs(page) then page.invalid = "composing"; Redraw(page); return end
            page.templates[p.preset] = { draft = p, customIcon = page.customIcon }
            for i, preset in ipairs(A.presets) do
                if preset[1] == p.preset then
                    local nextDraft = A.Draft(i % #A.presets + 1)
                    local cached = page.templates[nextDraft.preset]
                    page.draft = cached and cached.draft or nextDraft
                    page.customIcon = cached and cached.customIcon
                    break
                end
            end
            page.invalid = nil
            Redraw(page)
        end)
    end
    local modes = {}
    for _, mode in ipairs(A.modes) do modes[#modes + 1] = { value = mode, label = T(mode) } end
    Menu(page, "cycle", 0, 116, 152, modes, p.mode, function(value) p.mode = value end)
    if p.mode == "fixed" or p.mode == "after" then Input(page, "minutes", 160, 116, 126) end
    if p.mode ~= "once" and p.mode ~= "after" then Input(page, "anchor", 294, 116, 262) end
    Switch("limited", "selected", "all", 0)
    Switch("shared", "shared", "separate", 187)
    Switch("remind", "remind", "silent", 374)
    if p.limited then
        local first = Pager(page, "choice", 430, 216, #roster, 3)
        for i = 1, 3 do
            local c = roster[first + i]
            if c then
                Button(page, (i - 1) * 142, 216, 138, (p.selected[c.id] and "[x] " or "[ ] ") .. Short(c), function()
                    if page.invalid == "badSelection" then page.invalid = nil end
                    p.selected[c.id] = not p.selected[c.id] or nil; Redraw(page)
                end)
            end
        end
    end
    if page.customIcon then Input(page, "icon", 0, 316, 200) end
    Label(page, 0, 248, 556, T(page.invalid or "hint"))
    Button(page, 0, 282, 116, T("save"), function()
        local pending = ReadInputs(page)
        if pending then page.invalid = "composing"; Redraw(page); return end
        local ok, field, message = A.Save(Copy(p), page.index)
        if not ok then
            page.invalid = message
            Redraw(page)
            if page.inputs[field] and page.inputs[field].active then page.inputs[field]:SetFocus() end
            return
        end
        page.savedIndex = page.index or #A.db.plans
        page.draft, page.templates = nil, nil
        Redraw(page)
    end)
    Button(page, 124, 282, 116, T("cancel"), function() page.draft, page.templates = nil, nil; Redraw(page) end)
    if page.index then
        Button(page, 440, 282, 116, T("delete"), function() page.confirm = true; Redraw(page) end)
    end
end
local function Preview(page, roster)
    local now, count = time(), 0
    for _, c in ipairs(roster) do
        local pending, eligible = 0, 0
        for _, p in ipairs(A.db.plans) do
            local done = A.State(p, c, now)
            if done ~= nil then eligible = eligible + 1 end
            if done == false then pending = pending + 1 end
        end
        if eligible > 0 and count < 20 then
            Label(page, 0, count * 26, 340, Short(c) .. "    " .. T("count", pending))
            count = count + 1
        end
    end
    if count == 0 then Label(page, 0, 0, 560, T("empty")) end
end
local function Matrix(page, roster)
    local now = time()
    local cols = math.max(3, math.floor((page:GetWidth() - 228) / 110))
    local lines = math.max(5, math.floor((page:GetHeight() - 122) / 30))
    if A.focus then
        page.samples = false
        for i, p in ipairs(A.db.plans) do if p.id == A.focus.id then page.rows = math.ceil(i / lines) end end
        for i, c in ipairs(roster) do if c.id == A.focus.character then page.cols = math.ceil(i / cols) end end
        A.focus = nil
    end
    if page.savedIndex then
        page.samples, page.rows = false, math.ceil(page.savedIndex / lines)
        for i, c in ipairs(roster) do
            if A.Eligible(A.db.plans[page.savedIndex], c) then page.cols = math.ceil(i / cols); break end
        end
        page.savedIndex = nil
    end
    local function Edit(draft, index)
        if draft.preset then draft.name = A.Title(draft) end
        page.templates, page.customIcon = {}, nil
        page.draft, page.index, page.invalid, page.choice = draft, index, false, 1
        Redraw(page)
        if not index then page.inputs.name:SetFocus() end
    end
    Button(page, 0, 0, 110, T("add"), function() Edit(A.Draft()) end)
    Button(page, 116, 0, 110, T("preset"), function() Edit(A.Draft(1)) end)
    Button(page, 232, 0, 126, T(page.samples and "plans" or "observe"), function()
        page.samples = not page.samples; page.rows = 1; Redraw(page)
    end)
    local rows, titles = A.db.plans, {}
    if page.samples then
        rows = {}
        for _, recipe in ipairs(A.recipes) do
            for _, c in ipairs(roster) do
                local sample = (A.db.samples[c.id] or {})[recipe]
                if sample then
                    if not titles[recipe] then rows[#rows + 1] = recipe end
                    titles[recipe] = T("recipe" .. recipe)
                    if type(sample.name) == "string" and sample.name:find("%S") and not tonumber(sample.name) then
                        titles[recipe] = sample.name
                        break
                    end
                end
            end
        end
        if #rows == 0 then Label(page, 0, 44, 556, T("noSamples")); return end
    end
    local row = Pager(page, "rows", 92, 32, #rows, lines)
    local col = Pager(page, "cols", 430, 32, #roster, cols)
    Label(page, 0, 32, 90, T(page.samples and "observe" or "plans"))
    Label(page, 320, 32, 104, T("chars"))
    Label(page, 0, 64, 570, T(page.samples and "sample" or #rows == 0 and "empty" or "edit"))
    for j = 1, cols do
        local c = roster[col + j]
        if c then Label(page, 214 + (j - 1) * 110, 90, 106, Short(c)) end
    end
    for i = 1, math.min(lines, #rows - row) do
        local index, y = row + i, 116 + (i - 1) * 30
        local p = rows[index]
        if page.samples then
            Button(page, 0, y, 208, titles[p])
        else
            local title = "|T" .. p.icon .. ":18|t " .. A.Title(p)
            local tip = title .. "\n" .. T(p.mode) .. " · " .. T(p.shared and "shared" or "separate") .. "\n" .. p.note
            Button(page, 0, y, 208, title, function() Edit(Copy(p), index) end, tip)
        end
        for j = 1, cols do
            local c, x = roster[col + j], 214 + (j - 1) * 110
            if c and page.samples then
                local s = (A.db.samples[c.id] or {})[p]
                local text = s and s.untilAt and (s.untilAt > now and T("remaining", math.ceil((s.untilAt - now) / 60)) or T("verify")) or (s and T("unknown") or "-")
                Button(page, x, y, 106, text, nil, s and T("observed", date("%Y-%m-%d %H:%M", s.seen)))
            elseif c then
                local done, due = A.State(p, c, now)
                if done == nil then Label(page, x + 44, y, 30, "-") else
                    local full = A.core.Characters:FormatName(c, { nameMode = "original" }) or c.name
                    local tip = full .. " · " .. A.Title(p) .. "\n" .. p.note
                    if due and due > now then tip = tip .. "\n" .. T("nextTime", date("%Y-%m-%d %H:%M", due)) end
                    Button(page, x, y, 106, done and "|cff55dd88[x] " .. T("done") .. "|r" or "[ ] " .. T("due"),
                        function() A.Toggle(p, c); Redraw(page) end, tip)
                end
            end
        end
    end
end
function A.Refresh(page, context)
    page.context = context
    if page.draft then ReadInputs(page) end
    for _, box in pairs(page.inputs) do box.active = false end
    local pools = { page.buttons, page.labels, page.menus }
    for _, pool in ipairs(pools) do pool.used = 0 end
    if context.preview then Preview(page, context.characters)
    elseif page.draft then Editor(page, context.characters)
    else Matrix(page, context.characters) end
    for _, box in pairs(page.inputs) do
        if not box.active then box.draft = nil; box:Hide() end
    end
    for _, pool in ipairs(pools) do for i = pool.used + 1, #pool do pool[i]:Hide() end end
end
function A.Create(page)
    page.buttons, page.labels, page.inputs, page.menus = {}, {}, {}, {}
    -- Only the visible experimental matrix needs a live countdown.
    page:SetScript("OnUpdate", function(self, elapsed)
        if not self.samples or self.draft or not self.context or self.context.preview then return end
        self.tick = (self.tick or 0) + elapsed
        if self.tick >= 15 then self.tick = 0; Redraw(self) end
    end)
end
function A.Metrics(context)
    if context.preview then
        local height = math.max(1, math.min(20, #(context.characters or {}))) * 26 + 16
        return { minContentWidth = 280, naturalContentWidth = #A.db.plans == 0 and 580 or 360,
            minContentHeight = 42, naturalContentHeight = height }
    end
    return { minContentWidth = 582, naturalContentWidth = 820, minContentHeight = 388, naturalContentHeight = 540 }
end
