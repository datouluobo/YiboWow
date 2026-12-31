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

local KINDS = { "role", "solo", "soloFor", "profession", "feed", "includeClass", "race", "excludeClass", "excludeRace", "buildFor" }
local MATCH_KINDS = { role = "role", solo = "solo", includeClass = "class", race = "race", profession = "profession" }
local MATCH_ORDER = { "role", "solo", "includeClass", "race", "profession" }
local POLICY_FIELDS = { "build", "profession", "branch" }
local COUNTING = { role = true, solo = true, profession = true, includeClass = true, race = true }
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
        -- A profession with branches is one entry "工程（任一分支）" that
        -- counts once whichever branch is learned, followed by its branches
        -- (B-002); it is never a third peer of its own branches.
        for _, id in ipairs(index.nodeOrder) do
            local node = index.nodes[id]
            local label = (node.parent and node.leaf) and T("optionBranch", Addon.Format.Node(id)) or Addon.Format.NodeChoice(id)
            list[#list + 1] = { value = id, label = label }
        end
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
    elseif kind == "excludeRace" or kind == "race" then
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
    if MATCH_KINDS[kind] then
        if draft.scope == "character" and not draft.char then return nil end
        if draft.filterKind and not draft.filterValue then return nil end
        return { kind = "count", match = { kind = MATCH_KINDS[kind], value = a },
            filter = draft.filterKind and { kind = MATCH_KINDS[draft.filterKind], value = draft.filterValue },
            op = draft.op or "atLeast", amount = min or 1, scope = draft.scope, char = draft.char }
    end
    if kind == "excludeClass" then return { kind = kind, class = a } end
    if kind == "excludeRace" then return { kind = kind, race = a } end
    if kind == "feed" then return { kind = kind, from = a } end
    if kind == "soloFor" then return b and { kind = kind, char = a, tier = b } or nil end
    if kind == "buildFor" then return b and { kind = kind, char = a, build = b } or nil end
end

local function EditCount(rule, soft)
    local c = Model.AsCount(rule)
    local function Kind(match)
        for name, value in pairs(MATCH_KINDS) do if match.kind == value then return name end end
    end
    Editor.draft = {
        kind = Kind(c.match), first = c.match.value, min = c.amount, op = c.op, soft = soft, disabled = rule.disabled,
        scope = c.scope, char = not c.targetRemoved and c.char or nil,
        filterKind = c.filter and Kind(c.filter), filterValue = c.filter and c.filter.value,
        source = { rule = rule, soft = soft },
    }
    Addon.Notify()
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

local PRESETS = { "professions", "feeds", "armor" }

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
    frame.factionChoice = theme:CreateAdaptiveChoice(content, { toggle = true, height = theme.Size.compact, onSelect = function(value)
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
        row.edit = W.Button(row, T("conditionEdit")); row.edit:SetHeight(theme.Size.compact)
        row.toggle = W.Button(row, T("conditionPause")); row.toggle:SetHeight(theme.Size.compact)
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
    for _, name in ipairs({ "mode", "operator", "scope", "character", "filterKind", "filterValue",
        "emptyMode", "exceptionCharacter" }) do
        frame[name] = theme:CreateDropdown(content, 180, {})
    end
    frame.policy = W.Pool(content, function(owner) return theme:CreateCheckbox(owner, "") end)
    frame.budgets = { Stepper(content), Stepper(content) }
    frame.newRule = W.Button(content, T("conditionNew"))
    frame.presets = {}
    for _, key in ipairs(PRESETS) do
        local button = W.Button(content, T("preset_" .. key))
        button:SetScript("OnClick", function() Addon.Session.ApplyPreset(key) end)
        frame.presets[key] = button
    end
    frame.undoPreset = W.Button(content, T("presetUndo", 0))
    frame.undoPreset:SetScript("OnClick", Addon.Session.UndoPreset)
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
    frame.labels:Begin(); frame.checks:Begin(); frame.rows:Begin(); frame.policy:Begin()
    local function Choice(control, options, value, onSelect)
        control:Show(); control:SetOptions(options); control:SetValue(value); control:SetOnValueChanged(onSelect)
    end
    local function Options(prefix, values)
        local list = {}
        for _, value in ipairs(values) do list[#list + 1] = { value = value, label = T(prefix .. value) } end
        return list
    end
    local cy = 4
    local function Label(text, lx, ly, w)
        local label = frame.labels:Take()
        label:SetText(text)
        label:SetTextColor(W.Color(C.muted))
        label:ClearAllPoints(); label:SetPoint("TOPLEFT", content, "TOPLEFT", lx, -ly)
        label:SetSize(w or W.Measure(theme.Font.assist, text), theme.Size.compact)
        return label
    end
    local function ResultNote(text, y, color)
        local lines = math.ceil(W.Measure(theme.Font.assist, text) / inner)
        local label = Label(text, 0, y, inner)
        label:SetHeight(math.max(1, lines) * theme.Size.compact)
        if color then label:SetTextColor(W.Color(color)) end
        return y + label:GetHeight()
    end
    cy = ResultNote(T("presetHint"), cy)
    local px = 0
    local function PlacePreset(button, text, enabled)
        local w = W.FitButton(button, text)
        if px > 0 and px + w > inner then px, cy = 0, cy + theme.Size.standard + 4 end
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", content, "TOPLEFT", px, -cy)
        W.SetEnabled(button, enabled and not busy)
        px = px + w + 6
    end
    for _, key in ipairs(PRESETS) do
        local changes, reason = S.PresetChanges(key)
        local name = T("preset_" .. key)
        local caption = reason and T("presetFull") or (#changes == 0 and T("presetDone", name)
            or T("presetCount", name, #changes))
        PlacePreset(frame.presets[key], caption, #changes > 0)
    end
    local undo = S.state.presetUndo
    frame.undoPreset:SetShown(undo ~= nil)
    if undo then PlacePreset(frame.undoPreset, T("presetUndo", undo.count), true) end
    cy = cy + theme.Size.standard + 12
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
        local label = Addon.core.Characters:DisplayName(info.character, { nameMode = "short" })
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

    local policy = plan.options.protection or {}
    Label(T("policyTitle"), 0, cy, inner)
    cy = cy + theme.Size.standard
    local function PolicyCheck(key, text, checked, char)
        local check = frame.policy:Take()
        check:ClearAllPoints(); check:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
        check:SetWidth(inner); check.label:SetText(text); check:SetChecked(checked == true); check:SetEnabled(not busy)
        check:SetScript("OnClick", function(control) S.SetProtection(key, not control:GetChecked() or nil, char) end)
        cy = cy + theme.Size.standard
    end
    for _, field in ipairs(POLICY_FIELDS) do PolicyCheck(field, T("policy_" .. field), policy[field]) end
    Choice(frame.emptyMode, Options("empty_", { "fill", "allow", "preserve" }), policy.empty or "fill",
        function(value) S.SetProtection("empty", value ~= "fill" and value or nil) end)
    frame.emptyMode:ClearAllPoints(); frame.emptyMode:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
    frame.emptyMode:SetSize(math.min(inner, 250), theme.Size.standard)
    Label(T("policy_empty"), math.min(inner, 250) + 8, cy, math.max(0, inner - 258))
    cy = cy + theme.Size.standard + 4
    for i, field in ipairs({ "maxCharacters", "maxProfessions" }) do
        local value = policy[field] or -1
        local stepper = frame.budgets[i]
        stepper:ClearAllPoints(); stepper:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
        stepper:Set(value < 0 and T("policyUnlimited") or tostring(value), value, -1,
            math.max(S.MAX_MIN, #plan.characters * (i == 2 and Addon.professionSlots or 1)),
            function(n) S.SetProtection(field, n >= 0 and n or nil) end)
        Label(T("policy_" .. field), 128, cy, inner - 128)
        cy = cy + theme.Size.standard
    end
    local existing = {}
    for _, option in ipairs(CharacterOptions(plan)) do
        if Model.GetCharacter(plan, option.value).existing then existing[#existing + 1] = option end
    end
    frame.exceptionCharacter:SetShown(#existing > 0 and (policy.build or policy.profession or policy.branch) == true)
    if frame.exceptionCharacter:IsShown() then
        if not HasValue(existing, Editor.exceptionCharacter) then Editor.exceptionCharacter = existing[1].value end
        Label(T("policyExceptionPick"), 0, cy, math.max(0, inner - 210))
        Choice(frame.exceptionCharacter, existing, Editor.exceptionCharacter, function(value)
            Editor.exceptionCharacter = value; Addon.Notify()
        end)
        frame.exceptionCharacter:ClearAllPoints(); frame.exceptionCharacter:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -cy)
        frame.exceptionCharacter:SetSize(200, theme.Size.standard)
        cy = cy + theme.Size.standard
        local exceptions = (policy.exceptions or {})[Editor.exceptionCharacter] or {}
        for _, field in ipairs(POLICY_FIELDS) do
            if policy[field] then
                PolicyCheck(field, T("policyException", Addon.Format.CharacterPlain(plan, Editor.exceptionCharacter),
                    T("policy_" .. field)), exceptions[field], Editor.exceptionCharacter)
                if field ~= "build" and not exceptions[field] then
                    local char = Model.GetCharacter(plan, Editor.exceptionCharacter)
                    for _, slot in ipairs(Model.ProfFields(Addon.professionSlots)) do
                        local node = char.current[slot]
                        if node and (field == "profession" or Model.GetRoot(Index(), node) ~= node) then
                            local key = field .. ":" .. slot
                            local caption = T("countMode", T("policy_" .. field), Addon.Format.FieldLabel(slot))
                            PolicyCheck(key, T("policyException", Addon.Format.Node(node), caption), exceptions[key], char.key)
                        end
                    end
                end
            end
        end
    end
    for _, option in ipairs(existing) do
        local exceptions = (policy.exceptions or {})[option.value] or {}
        if option.value ~= Editor.exceptionCharacter then
            for _, field in ipairs(POLICY_FIELDS) do
                if policy[field] then
                    if exceptions[field] then
                        cy = ResultNote(T("policyException", option.label, T("policy_" .. field)), cy)
                    elseif field ~= "build" then
                        for _, slot in ipairs(Model.ProfFields(Addon.professionSlots)) do
                            if exceptions[field .. ":" .. slot] then
                                local caption = T("countMode", T("policy_" .. field), Addon.Format.FieldLabel(slot))
                                cy = ResultNote(T("policyException", option.label, caption), cy)
                            end
                        end
                    end
                end
            end
        end
    end
    cy = cy + 12

    -- Required conditions ----------------------------------------------------
    frame.sections[2]:SetText(T("sectionMust"))
    frame.sections[2]:ClearAllPoints(); frame.sections[2]:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -cy)
    frame.sections[2]:SetWidth(inner)
    cy = cy + 26
    local conflicts = Addon.Engine.CountConflicts(plan)
    if not S.state.stale and S.state.result and S.state.result.status == "infeasible" then
        for _, ref in ipairs(S.state.result.conflicts or {}) do
            if ref.kind == "countCandidates" then conflicts[#conflicts + 1] = ref end
        end
    end
    local result = not S.state.stale and S.GetView()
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
        row.toggle:SetShown(c.kind == "count")
        if c.kind == "count" then
            local tw = W.FitButton(row.toggle, T(c.disabled and "conditionEnable" or "conditionPause"))
            row.toggle:ClearAllPoints(); row.toggle:SetPoint("RIGHT", row, "RIGHT", -(inner - right), 0)
            W.SetEnabled(row.toggle, not busy)
            row.toggle:SetScript("OnClick", function() S.SetConstraintEnabled(i, c.disabled == true) end)
            right = right - tw - 8
        end
        row.edit:SetShown(Model.AsCount(c) ~= nil)
        if row.edit:IsShown() then
            local ew = W.FitButton(row.edit, T("conditionEdit"))
            row.edit:ClearAllPoints(); row.edit:SetPoint("RIGHT", row, "RIGHT", -(inner - right), 0)
            W.SetEnabled(row.edit, not busy)
            row.edit:SetScript("OnClick", function() EditCount(c, false) end)
            right = right - ew - 8
        end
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
        local record = result and result.countResults and result.countResults[i]
        if record then
            cy = ResultNote(Addon.Format.CountResult(plan, record), cy)
        end
        for _, ref in ipairs(conflicts) do
            if ref.index == i or ref.other == i then
                cy = ResultNote(Addon.Format.Ref(plan, ref), cy, C.red)
            end
        end
    end
    if #plan.constraints == 0 then
        Label(T("noConditions"), 0, cy, inner)
        cy = cy + theme.Size.compact + 4
    end
    -- Add row: kind, first, second, count, add.
    local draft = Editor.draft
    if draft.source then
        local active = false
        for _, rule in ipairs(draft.source.soft and plan.preferences or plan.constraints) do
            if rule == draft.source.rule then active = true; break end
        end
        if not active then
            draft = { kind = "role", min = 1 }
            Editor.draft = draft
        end
    end
    local kinds = {}
    for _, kind in ipairs(KINDS) do kinds[#kinds + 1] = { value = kind, label = Addon.Format.ConstraintKind(kind) } end
    frame.kind:SetOptions(kinds); frame.kind:SetValue(draft.kind)
    frame.kind:SetOnValueChanged(function(value)
        draft.kind, draft.first, draft.second = value, nil, nil
        if not MATCH_KINDS[value] then draft.soft = false end
        Addon.Notify()
    end)
    local firstOptions = FirstOptions(draft.kind, plan)
    if not HasValue(firstOptions, draft.first) then
        draft.first = not MATCH_KINDS[draft.kind] and firstOptions[1] and firstOptions[1].value or nil
    end
    frame.first:SetOptions(firstOptions); frame.first:SetValue(draft.first)
    if not draft.first then frame.first:SetText(T("pickCountValue")) end
    frame.first:SetOnValueChanged(function(value) draft.first, draft.second = value, nil; Addon.Notify() end)
    local secondOptions = SecondOptions(draft.kind, plan, draft.first)
    if #secondOptions > 0 and not HasValue(secondOptions, draft.second) then draft.second = secondOptions[1].value end
    frame.second:SetOptions(secondOptions); frame.second:SetValue(draft.second)
    frame.second:SetOnValueChanged(function(value) draft.second = value; Addon.Notify() end)
    frame.second:SetShown(#secondOptions > 0)
    local countMode = MATCH_KINDS[draft.kind] ~= nil
    local op = draft.op or "atLeast"
    frame.minStepper:SetShown(countMode and op ~= "more")
    frame.minStepper:Set(tostring(draft.min or 1), draft.min or 1, op == "atLeast" and 1 or 0,
        math.max(S.MAX_MIN, #plan.characters), function(value) draft.min = value; Addon.Notify() end)
    local characters, filterOptions = CharacterOptions(plan), Options("kind_", MATCH_ORDER)
    table.insert(filterOptions, 1, { value = false, label = T("noCountFilter") })
    for _, control in ipairs({ frame.mode, frame.operator, frame.scope, frame.character, frame.filterKind, frame.filterValue }) do
        control:Hide()
    end
    if countMode then
        Choice(frame.mode, { { value = "hard", label = T("mustTag") }, { value = "soft", label = T("softTag") } },
            draft.soft and "soft" or "hard", function(value)
                draft.soft = value == "soft"
                if not draft.soft and draft.op == "more" then
                    draft.op, draft.min = "atLeast", math.max(1, draft.min or 1)
                end
                Addon.Notify()
            end)
        local operators = { "atLeast", "atMost", "exactly" }
        if draft.soft then operators[#operators + 1] = "more" end
        Choice(frame.operator, Options("op_", operators), op, function(value)
            draft.op = value
            if value == "atLeast" and draft.min == 0 then draft.min = 1 end
            Addon.Notify()
        end)
        Choice(frame.scope, Options("scope_", { "all", "existing", "new", "character" }), draft.scope or "all",
            function(value) draft.scope, draft.char = value, nil; Addon.Notify() end)
        if draft.scope == "character" then
            if not HasValue(characters, draft.char) then draft.char = nil end
            Choice(frame.character, characters, draft.char, function(value) draft.char = value; Addon.Notify() end)
            if not draft.char then frame.character:SetText(T("pickCountValue")) end
        end
        Choice(frame.filterKind, filterOptions, draft.filterKind or false,
            function(value) draft.filterKind, draft.filterValue = value or nil, nil; Addon.Notify() end)
        if draft.filterKind then
            local values = FirstOptions(draft.filterKind, plan)
            if not HasValue(values, draft.filterValue) then draft.filterValue = nil end
            Choice(frame.filterValue, values, draft.filterValue, function(value) draft.filterValue = value; Addon.Notify() end)
            if not draft.filterValue then frame.filterValue:SetText(T("pickCountValue")) end
        end
    end
    local controls = { frame.kind, frame.first }
    if #secondOptions > 0 then controls[#controls + 1] = frame.second end
    if countMode then
        for _, control in ipairs({ frame.mode, frame.operator, frame.minStepper, frame.scope, frame.character,
            frame.filterKind, frame.filterValue }) do
            if control:IsShown() then controls[#controls + 1] = control end
        end
    end
    controls[#controls + 1] = frame.add
    frame.newRule:SetShown(draft.source ~= nil)
    if draft.source then controls[#controls + 1] = frame.newRule end
    frame.newRule:SetScript("OnClick", function() Editor.draft = { kind = "role", min = 1 }; Addon.Notify() end)
    local widths = { [frame.kind] = 180, [frame.first] = 200, [frame.second] = 180, [frame.minStepper] = 120,
        [frame.add] = W.FitButton(frame.add, T(draft.source and "conditionUpdate" or "addConstraint")),
        [frame.newRule] = W.FitButton(frame.newRule, T("conditionNew")) }
    local ax = 0
    for _, control in ipairs(controls) do
        local w = math.min(inner, widths[control] or 180)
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
    local prefFull = draft.soft and #plan.preferences >= Model.MAX_PREFERENCES and not (draft.source and draft.source.soft)
    W.SetEnabled(frame.add, candidate ~= nil and not busy and not prefFull)
    frame.add:SetScript("OnClick", function()
        local c = BuildConstraint(draft)
        if c then
            if draft.source then Editor.draft = { kind = "role", min = 1 } end
            if c.kind == "count" or draft.source then
                c.disabled = not draft.soft and draft.disabled or nil
                if c.scope == "character" then c.targetName = Addon.Format.CharacterPlain(plan, c.char) end
                S.SetCountRule(c, draft.soft == true, draft.source)
            else
                S.AddConstraint(c)
            end
        end
    end)
    cy = cy + theme.Size.standard + 8
    -- One-line hints for the two rules players most often misread (B-003
    -- review): a profession with branches counts once whichever branch is
    -- learned, and "尽量" only ranks plans while "必须" removes them.
    local hint
    if draft.kind == "profession" then
        local node = draft.first and Index().nodes[draft.first]
        hint = node and #node.children > 0 and T("hintAnyBranch", Addon.Format.Node(draft.first)) or T("hintProfession")
    elseif countMode then
        hint = draft.soft and T("hintSoft") or T("hintHard")
    end
    if hint then cy = ResultNote(hint, cy) + 4 end
    if prefFull then
        Label(T("prefCapacity"), 0, cy, inner)
        cy = cy + theme.Size.standard
    end
    cy = cy + 10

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
        row.edit:SetShown(type(name) == "table")
        row.toggle:Hide()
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
        if type(name) == "table" then
            local ew = W.FitButton(row.edit, T("conditionEdit"))
            row.edit:ClearAllPoints(); row.edit:SetPoint("RIGHT", row, "RIGHT", -(inner - right), 0)
            W.SetEnabled(row.edit, not busy)
            row.edit:SetScript("OnClick", function() EditCount(name, true) end)
            right = right - ew - 6
        end
        row.label:SetWidth(math.max(40, right - 24))
        cy = cy + theme.Size.compact + 4
        local record = result and result.goalResults and result.goalResults[i]
        local missing = type(name) == "table" and name.scope == "character"
            and (name.targetRemoved or not Model.GetCharacter(plan, name.char) or Model.GetCharacter(plan, name.char).missing)
        if record or missing then
            local text = missing and T("countMissing", Addon.Format.Preference(name)) or Addon.Format.CountResult(plan, record)
            cy = ResultNote(text, cy)
        end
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
    if result and result.preferenceScores then
        local runs = S.state.result.plans
        for _, pair in ipairs({ { "primary", "segPrimary" }, { "altA", "segAltA" }, { "altB", "segAltB" } }) do
            local other = runs[pair[1]]
            if other and other ~= result and other.preferenceScores then
                for i, score in ipairs(result.preferenceScores) do
                    if score ~= other.preferenceScores[i] then
                        cy = ResultNote(T("prefDecides", T(pair[2]), Addon.Format.Preference(prefs[i])), cy)
                        break
                    end
                end
            end
        end
    end
    content:SetHeight(cy + 8)
    frame.scroll:SetContentHeight(cy + 8)
end
