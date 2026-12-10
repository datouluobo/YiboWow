local _, Addon = ...
-- Condition editor: scope (faction, included existing characters, number of
-- new characters, keep existing characters), required conditions of every
-- kind the engine supports (add with dropdowns and counters, adjust the
-- count, remove) and up to five ordered preferences. Structured controls
-- only; there is no free-text input anywhere.
local Model, W = Addon.Model, Addon.Widgets
local Editor = {}
Addon.ConditionEditor = Editor

local function T(key, ...) return Addon:T(key, ...) end
local function Theme() return Addon.core.UITheme end
local function Catalog() return Addon.Catalogs.Forever end
local function Index() return Model.IndexCatalog(Catalog()) end

local KINDS = { "role", "solo", "soloFor", "profession", "feed", "includeClass", "excludeClass", "excludeRace", "buildFor" }
local COUNTING = { role = true, solo = true, profession = true, includeClass = true }
local MAX_WIDTH = 760

Editor.draft = { kind = "role", min = 1 }

function Editor.IsOpen() return Editor.open == true end
function Editor.Open()
    Editor.open = true
    if Addon.CellEditor then Addon.CellEditor.Close() end
    Addon.Notify()
end
function Editor.Close()
    Editor.open = false
    if Editor.frame then Editor.frame:Hide() end
    Addon.Notify()
end

-------------------------------------------------------------------------------
-- Option lists
-------------------------------------------------------------------------------

local function CharacterOptions(plan)
    local list = {}
    for _, char in ipairs(plan.characters) do
        if not char.missing then
            list[#list + 1] = { value = char.key, label = Addon.Format.CharacterPlain(plan, char.key) }
        end
    end
    return list
end

local function FirstOptions(kind, plan)
    local index, list = Index(), {}
    if kind == "role" then
        for _, role in ipairs({ "tank", "healer", "dps" }) do list[#list + 1] = { value = role, label = Addon.Format.Role(role) } end
    elseif kind == "solo" then
        for tier = 1, 2 do list[#list + 1] = { value = tier, label = Addon.Format.Tier(tier) } end
    elseif kind == "soloFor" or kind == "buildFor" then
        list = CharacterOptions(plan)
    elseif kind == "profession" then
        for _, id in ipairs(index.nodeOrder) do list[#list + 1] = { value = id, label = Addon.Format.Node(id) } end
    elseif kind == "feed" then
        local seen = {}
        for _, feed in ipairs(index.feedList) do
            if not seen[feed.from] then
                seen[feed.from] = true
                list[#list + 1] = { value = feed.from, label = Addon.Format.Node(feed.from) }
            end
        end
    elseif kind == "includeClass" or kind == "excludeClass" then
        for _, id in ipairs(index.classOrder) do list[#list + 1] = { value = id, label = Addon.Format.Class(id) } end
    elseif kind == "excludeRace" then
        for _, id in ipairs(index.raceOrder) do
            local race = index.races[id]
            for _, faction in ipairs(race.factions or {}) do
                if faction == plan.faction then list[#list + 1] = { value = id, label = Addon.Format.Race(id) } end
            end
        end
    end
    return list
end

local function SecondOptions(kind, plan, first)
    local index, list = Index(), {}
    if kind == "soloFor" then
        for tier = 1, 2 do list[#list + 1] = { value = tier, label = Addon.Format.Tier(tier) } end
    elseif kind == "buildFor" then
        local char = first and Model.GetCharacter(plan, first)
        local class = char and ((char.existing and char.current and char.current.class) or char.fields.class)
        for _, classId in ipairs(class and { class } or index.classOrder) do
            for _, build in ipairs(index.buildsByClass[classId] or {}) do
                list[#list + 1] = { value = build.id, label = class and Addon.Format.Build(build.id)
                    or (Addon.Format.Class(classId) .. " · " .. Addon.Format.Build(build.id)) }
            end
        end
    end
    return list
end

local function BuildConstraint(draft)
    local kind, a, b = draft.kind, draft.first, draft.second
    if a == nil then return nil end
    local min = COUNTING[kind] and draft.min or nil
    if kind == "role" then return { kind = kind, role = a, min = min } end
    if kind == "solo" then return { kind = kind, tier = a, min = min } end
    if kind == "profession" then return { kind = kind, node = a, min = min } end
    if kind == "includeClass" then return { kind = kind, class = a, min = min } end
    if kind == "excludeClass" then return { kind = kind, class = a } end
    if kind == "excludeRace" then return { kind = kind, race = a } end
    if kind == "feed" then return { kind = kind, from = a } end
    if kind == "soloFor" then return b and { kind = kind, char = a, tier = b } or nil end
    if kind == "buildFor" then return b and { kind = kind, char = a, build = b } or nil end
end

local function HasValue(options, value)
    for _, option in ipairs(options) do if option.value == value then return true end end
    return false
end

-------------------------------------------------------------------------------
-- Frames
-------------------------------------------------------------------------------

local function Stepper(parent)
    local theme = Theme()
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(120, theme.Size.compact)
    s.minus = theme:CreateButton(s, theme.Size.compact, "-", "secondary")
    s.minus:SetSize(theme.Size.compact, theme.Size.compact); s.minus:SetPoint("LEFT", 0, 0)
    s.plus = theme:CreateButton(s, theme.Size.compact, "+", "secondary")
    s.plus:SetSize(theme.Size.compact, theme.Size.compact); s.plus:SetPoint("RIGHT", 0, 0)
    s.label = W.Text(s, theme.Font.assist, nil, "CENTER")
    s.label:SetPoint("LEFT", s.minus, "RIGHT", 2, 0); s.label:SetPoint("RIGHT", s.plus, "LEFT", -2, 0)
    function s:Set(text, value, low, high, onChange)
        self.label:SetText(text)
        W.SetEnabled(self.minus, value > low); W.SetEnabled(self.plus, value < high)
        self.minus:SetScript("OnClick", function() if value > low then onChange(value - 1) end end)
        self.plus:SetScript("OnClick", function() if value < high then onChange(value + 1) end end)
    end
    return s
end

local function Section(parent)
    local theme = Theme()
    local text = W.Text(parent, theme.Font.body, theme.Colors.accent)
    return text
end

local function Create(parent)
    local theme = Theme()
    local frame = W.Overlay(parent)
    frame.title = W.Text(frame, theme.Font.section or theme.Font.body)
    frame.title:SetPoint("TOPLEFT", 12, -10)
    frame.done = W.Button(frame, T("done"), "primary")
    frame.done:SetPoint("TOPRIGHT", -8, -6)
    frame.done:SetScript("OnClick", Editor.Close)
    frame.scroll = theme:CreateScrollFrame(frame)
    frame.scroll:SetPoint("TOPLEFT", 8, -44)
    frame.scroll:SetPoint("BOTTOMRIGHT", -24, 8)
    frame.content = CreateFrame("Frame", nil, frame.scroll)
    frame.scroll:SetScrollChild(frame.content)
    local content = frame.content
    frame.sections = { Section(content), Section(content), Section(content) }
    frame.labels = W.Pool(content, function(owner) return W.Text(owner, theme.Font.assist, theme.Colors.muted) end)
    frame.factionChoice = theme:CreateAdaptiveChoice(content, { height = theme.Size.compact, onSelect = function(value)
        Addon.Session.SetFaction(value)
    end })
    frame.newStepper = Stepper(content)
    frame.keep = theme:CreateCheckbox(content, T("keepExisting"))
    frame.checks = W.Pool(content, function(owner) return theme:CreateCheckbox(owner, "") end)
    -- Constraint rows
    frame.rows = W.Pool(content, function(owner)
        local row = CreateFrame("Frame", nil, owner)
        row:SetHeight(theme.Size.compact)
        row.tag = W.Text(row, theme.Font.meta, W.Colors().red)
        row.tag:SetPoint("LEFT", 0, 0)
        row.label = W.Text(row, theme.Font.assist)
        row.label:SetPoint("LEFT", row.tag, "RIGHT", 6, 0)
        row.stepper = Stepper(row)
        row.remove = W.Button(row, T("remove"))
        row.remove:SetHeight(theme.Size.compact)
        row.up = W.Button(row, T("moveUp")); row.up:SetHeight(theme.Size.compact)
        row.down = W.Button(row, T("moveDown")); row.down:SetHeight(theme.Size.compact)
        return row
    end)
    -- Add-constraint controls
    frame.kind = theme:CreateDropdown(content, 180, {})
    frame.first = theme:CreateDropdown(content, 200, {})
    frame.first:SetMenuPageSize(12)
    frame.second = theme:CreateDropdown(content, 180, {})
    frame.second:SetMenuPageSize(12)
    frame.minStepper = Stepper(content)
    frame.add = W.Button(content, T("addConstraint"), "primary")
    frame.prefAdd = theme:CreateDropdown(content, 220, {})
    return frame
end

-------------------------------------------------------------------------------
-- Render
-------------------------------------------------------------------------------

function Editor.Render(page, x, y, width, height)
    if not Editor.open then
        if Editor.frame then Editor.frame:Hide() end
        return
    end
    local S = Addon.Session
    local plan = S.GetPlan()
    if not plan then return end
    local theme, C = Theme(), W.Colors()
    local frame = Editor.frame or Create(page)
    Editor.frame = frame
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", page, "TOPLEFT", x, -y)
    frame:SetSize(width, height)
    frame:Show()
    frame.title:SetText(T("editConditions"))
    local busy = S.IsSolving()
    W.SetEnabled(frame.done, true)
    local content = frame.content
    local inner = math.min(MAX_WIDTH, width - 44)
    content:SetWidth(inner)
    frame.labels:Begin(); frame.checks:Begin(); frame.rows:Begin()
    local cy = 4
    local function Label(text, lx, ly, w)
        local label = frame.labels:Take()
        label:SetText(text)
        label:ClearAllPoints(); label:SetPoint("TOPLEFT", content, "TOPLEFT", lx, -ly)
        label:SetSize(w or W.Measure(theme.Font.assist, text), theme.Size.compact)
        return label
    end
    local labelWidth = 120

    -- Scope ------------------------------------------------------------------
    frame.sections[1]:SetText(T("sectionScope"))
    frame.sections[1]:ClearAllPoints(); frame.sections[1]:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
    frame.sections[1]:SetWidth(inner)
    cy = cy + 26
    Label(T("faction"), 0, cy, labelWidth)
    local factions = {}
    for _, faction in ipairs(Catalog().factions) do factions[#factions + 1] = { value = faction, label = Addon.Format.Faction(faction) } end
    frame.factionChoice:SetOptions(factions)
    frame.factionChoice:SetValue(plan.faction)
    frame.factionChoice:ClearAllPoints(); frame.factionChoice:SetPoint("TOPLEFT", content, "TOPLEFT", labelWidth, -cy)
    frame.factionChoice:Layout(inner - labelWidth)
    cy = cy + theme.Size.compact + 8
    Label(T("newCount"), 0, cy, labelWidth)
    local newCount = plan.options.newCount or 0
    frame.newStepper:ClearAllPoints(); frame.newStepper:SetPoint("TOPLEFT", content, "TOPLEFT", labelWidth, -cy)
    frame.newStepper:Set(tostring(newCount), newCount, 0, S.MAX_NEW, function(value) S.SetNewCount(value) end)
    cy = cy + theme.Size.compact + 8
    frame.keep:ClearAllPoints(); frame.keep:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
    frame.keep:SetWidth(30 + W.Measure(theme.Font.body, T("keepExisting")))
    frame.keep:SetChecked(plan.options.keepExisting == true)
    frame.keep:SetScript("OnClick", function(control) S.SetKeepExisting(not control:GetChecked()) end)
    cy = cy + theme.Size.standard + 4
    Label(T("includedChars"), 0, cy, inner)
    cy = cy + theme.Size.compact
    local roster = S.state.roster or {}
    local columnsCount = math.max(1, math.floor(inner / 240))
    local colWidth = math.floor(inner / columnsCount)
    local shown = 0
    for _, info in ipairs(roster) do
        local check = frame.checks:Take()
        local label = Addon.core.Characters:DisplayName(info.character)
        local enabled = info.eligible and info.faction == plan.faction
        if not info.eligible then label = T("charNoIdentity", label)
        elseif info.faction ~= plan.faction then label = T("charOtherFaction", label) end
        check.label:SetText(label)
        if enabled then check.label:SetTextColor(Addon.core.Characters:GetDisplayColor(info.character))
        else check.label:SetTextColor(W.Color(C.muted)) end
        check:SetChecked(Model.GetCharacter(plan, info.id) ~= nil)
        check:SetEnabled(enabled and not busy)
        check:SetScript("OnClick", function(control) S.SetIncluded(info.id, not control:GetChecked()) end)
        local col = shown % columnsCount
        local line = math.floor(shown / columnsCount)
        check:ClearAllPoints(); check:SetPoint("TOPLEFT", content, "TOPLEFT", col * colWidth, -(cy + line * theme.Size.standard))
        check:SetWidth(colWidth - 8)
        shown = shown + 1
    end
    if shown == 0 then
        Label(T("noExistingCharacters"), 0, cy, inner)
        cy = cy + theme.Size.standard
    else
        cy = cy + math.ceil(shown / columnsCount) * theme.Size.standard
    end
    cy = cy + 14

    -- Required conditions ----------------------------------------------------
    frame.sections[2]:SetText(T("sectionMust"))
    frame.sections[2]:ClearAllPoints(); frame.sections[2]:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
    frame.sections[2]:SetWidth(inner)
    cy = cy + 26
    for i, c in ipairs(plan.constraints) do
        local row = frame.rows:Take()
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy); row:SetWidth(inner)
        row.tag:SetText(T("mustTag")); row.tag:SetWidth(W.Measure(theme.Font.meta, T("mustTag")))
        local text = Addon.Format.Constraint(plan, c)
        if c.disabled then text = text .. " · " .. T("chipRemoved") end
        row.label:SetText(text)
        row.label:SetTextColor(W.Color(c.disabled and C.muted or C.text))
        row.up:Hide(); row.down:Hide()
        local right = inner
        local removeWidth = W.FitButton(row.remove, T("remove"))
        row.remove:ClearAllPoints(); row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0); row.remove:Show()
        W.SetEnabled(row.remove, not busy)
        row.remove:SetScript("OnClick", function() S.RemoveConstraint(i) end)
        right = right - removeWidth - 8
        row.stepper:SetShown(COUNTING[c.kind] == true)
        if COUNTING[c.kind] then
            local min = c.min or 1
            row.stepper:ClearAllPoints(); row.stepper:SetPoint("RIGHT", row, "RIGHT", -(inner - right), 0)
            row.stepper:SetWidth(120)
            row.stepper:Set(T("minLabel", min), min, 1, S.MAX_MIN, function(value) S.SetConstraintMin(i, value) end)
            right = right - 128
        end
        row.label:SetWidth(math.max(40, right - row.tag:GetWidth() - 6))
        cy = cy + theme.Size.compact + 4
    end
    if #plan.constraints == 0 then
        Label(T("noConditions"), 0, cy, inner)
        cy = cy + theme.Size.compact + 4
    end
    -- Add row: kind, first, second, count, add.
    local draft = Editor.draft
    local kinds = {}
    for _, kind in ipairs(KINDS) do kinds[#kinds + 1] = { value = kind, label = Addon.Format.ConstraintKind(kind) } end
    frame.kind:SetOptions(kinds); frame.kind:SetValue(draft.kind)
    frame.kind:SetOnValueChanged(function(value)
        draft.kind, draft.first, draft.second, draft.min = value, nil, nil, 1
        Addon.Notify()
    end)
    local firstOptions = FirstOptions(draft.kind, plan)
    if not HasValue(firstOptions, draft.first) then draft.first = firstOptions[1] and firstOptions[1].value end
    frame.first:SetOptions(firstOptions); frame.first:SetValue(draft.first)
    frame.first:SetOnValueChanged(function(value) draft.first, draft.second = value, nil; Addon.Notify() end)
    local secondOptions = SecondOptions(draft.kind, plan, draft.first)
    if #secondOptions > 0 and not HasValue(secondOptions, draft.second) then draft.second = secondOptions[1].value end
    frame.second:SetOptions(secondOptions); frame.second:SetValue(draft.second)
    frame.second:SetOnValueChanged(function(value) draft.second = value; Addon.Notify() end)
    frame.second:SetShown(#secondOptions > 0)
    frame.minStepper:SetShown(COUNTING[draft.kind] == true)
    frame.minStepper:Set(T("minLabel", draft.min or 1), draft.min or 1, 1, S.MAX_MIN, function(value) draft.min = value; Addon.Notify() end)
    local controls = { frame.kind, frame.first }
    if #secondOptions > 0 then controls[#controls + 1] = frame.second end
    if COUNTING[draft.kind] then controls[#controls + 1] = frame.minStepper end
    controls[#controls + 1] = frame.add
    local widths = { [frame.kind] = 180, [frame.first] = 200, [frame.second] = 180, [frame.minStepper] = 120,
        [frame.add] = W.FitButton(frame.add, T("addConstraint")) }
    local ax = 0
    for _, control in ipairs(controls) do
        local w = widths[control]
        if ax > 0 and ax + w > inner then ax, cy = 0, cy + theme.Size.standard + 6 end
        local stepper = control == frame.minStepper
        -- The compact stepper sits centred in the standard-height row.
        local offset = stepper and (theme.Size.standard - theme.Size.compact) / 2 or 0
        control:ClearAllPoints(); control:SetPoint("TOPLEFT", content, "TOPLEFT", ax, -(cy + offset))
        control:SetWidth(w)
        if not stepper then control:SetHeight(theme.Size.standard) end
        ax = ax + w + 8
    end
    local candidate = BuildConstraint(draft)
    W.SetEnabled(frame.add, candidate ~= nil and not busy)
    frame.add:SetScript("OnClick", function()
        local c = BuildConstraint(draft)
        if c then S.AddConstraint(c) end
    end)
    cy = cy + theme.Size.standard + 18

    -- Preferences ------------------------------------------------------------
    frame.sections[3]:SetText(T("sectionPrefer", Model.MAX_PREFERENCES))
    frame.sections[3]:ClearAllPoints(); frame.sections[3]:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
    frame.sections[3]:SetWidth(inner)
    cy = cy + 26
    local prefs = plan.preferences
    for i, name in ipairs(prefs) do
        local row = frame.rows:Take()
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy); row:SetWidth(inner)
        row.tag:SetText(tostring(i)); row.tag:SetTextColor(W.Color(C.accent)); row.tag:SetWidth(16)
        row.label:SetText(Addon.Format.Preference(name)); row.label:SetTextColor(W.Color(C.text))
        row.stepper:Hide()
        local right = inner
        local rw = W.FitButton(row.remove, T("remove"))
        row.remove:ClearAllPoints(); row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.remove:SetScript("OnClick", function() S.RemovePreference(i) end)
        right = right - rw - 6
        local dw = W.FitButton(row.down, T("moveDown"))
        row.down:ClearAllPoints(); row.down:SetPoint("RIGHT", row, "RIGHT", -(inner - right), 0); row.down:Show()
        W.SetEnabled(row.down, i < #prefs)
        row.down:SetScript("OnClick", function() S.MovePreference(i, 1) end)
        right = right - dw - 6
        local uw = W.FitButton(row.up, T("moveUp"))
        row.up:ClearAllPoints(); row.up:SetPoint("RIGHT", row, "RIGHT", -(inner - right), 0); row.up:Show()
        W.SetEnabled(row.up, i > 1)
        row.up:SetScript("OnClick", function() S.MovePreference(i, -1) end)
        right = right - uw - 6
        row.label:SetWidth(math.max(40, right - 24))
        cy = cy + theme.Size.compact + 4
    end
    if #prefs == 0 then
        Label(T("noPreferences"), 0, cy, inner)
        cy = cy + theme.Size.compact + 4
    end
    local available = S.AvailablePreferences()
    local canAdd = #prefs < Model.MAX_PREFERENCES and #available > 0
    frame.prefAdd:SetShown(canAdd)
    if canAdd then
        local options = {}
        for _, name in ipairs(available) do options[#options + 1] = { value = name, label = Addon.Format.Preference(name) } end
        frame.prefAdd:SetOptions(options)
        frame.prefAdd.value = nil
        frame.prefAdd:SetText(T("addPreference"))
        frame.prefAdd:SetOnValueChanged(function(value) S.AddPreference(value) end)
        frame.prefAdd:ClearAllPoints(); frame.prefAdd:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
        frame.prefAdd:SetSize(math.min(inner, 260), theme.Size.standard)
        cy = cy + theme.Size.standard + 8
    end
    content:SetHeight(cy + 8)
    frame.scroll:SetContentHeight(cy + 8)
end
