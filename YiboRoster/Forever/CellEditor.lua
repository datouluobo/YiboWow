local _, Addon = ...
-- Cell editor: three-state switch (lock / must change / don't care), the
-- cell's exclusion list with per-item restore and clear, and a dropdown of
-- the values the cell can take (choosing one locks the cell to it). For
-- existing characters it also sets the current talent direction or the
-- current branch, which Core does not provide (v1 manual input, plan §9.1).
-- Page-owned overlay: Core's attached-panel:1 only attaches to Blizzard
-- host frames, so it does not apply to a hosted account page.
local Model, Engine, W = Addon.Model, Addon.Engine, Addon.Widgets
local Editor = {}
Addon.CellEditor = Editor

local WIDTH = 320
local MAX_EXCLUDED = 6

local function T(key, ...) return Addon:T(key, ...) end
local function Theme() return Addon.core.UITheme end
local function Catalog() return Addon.Catalogs.Forever end
local function Index() return Model.IndexCatalog(Catalog()) end
local Color = W.Color

function Editor.IsOpen() return Editor.frame ~= nil and Editor.frame:IsShown() and Editor.key ~= nil end

function Editor.Close()
    Editor.key, Editor.field, Editor.anchor = nil, nil, nil
    if Editor.frame then Editor.frame:Hide() end
end

-- Options of "指定为" (B-002 / B-003), in catalog order:
--   { value, label, disabled?, reason? }
-- The engine's candidates with this cell's own lock lifted are enabled;
-- every other value the cell could show stays listed, disabled, with the
-- engine's reason in words, so nothing disappears without an explanation.
-- A profession with branches appears once, as "工程（任一分支）" (locking it
-- means any branch), followed by its concrete branches; it is never a peer
-- choice. Inner groups (锻造 · 武器) are listed the same way.
function Editor.Choices(key, field)
    local plan = Addon.Session.GetPlan()
    local copy = Model.Copy(plan)
    if copy.state[key] then copy.state[key][field] = nil end
    copy.options.allowChange = copy.options.allowChange or {}
    copy.options.allowChange[key] = true
    local _, values, rejected = Engine.CheckCellCandidates(copy, Catalog(), key, field,
        { professionSlots = Addon.professionSlots, reasons = true })
    local Format = Addon.Format
    local enabled, why = {}, {}
    for _, value in ipairs(values) do enabled[value] = true end
    for _, r in ipairs(rejected or {}) do why[r.value] = r end
    local function Option(value, label)
        if enabled[value] then return { value = value, label = label } end
        local r = why[value] or { reason = "unavailable", value = value }
        return { value = value, label = T("optionUnavailable", label), disabled = true,
            reason = Format.Rejection(copy, field, r) }
    end
    local list = {}
    if not Model.IsProfField(field) then
        for _, value in ipairs(values) do list[#list + 1] = Option(value, Format.Value(field, value)) end
        for _, r in ipairs(rejected or {}) do list[#list + 1] = Option(r.value, Format.Value(field, r.value)) end
        -- Catalog order for both kinds of rows.
        local index, order = Index(), {}
        local source = field == "class" and index.classOrder or field == "race" and index.raceOrder or index.buildOrder
        for i, id in ipairs(source) do order[id] = i end
        table.sort(list, function(a, b) return (order[a.value] or math.huge) < (order[b.value] or math.huge) end)
        return list
    end
    local index = Index()
    local any = {}
    for _, id in ipairs(values) do
        for _, ancestor in ipairs(Model.Ancestors(index, id)) do
            if ancestor ~= id then any[ancestor] = true end
        end
    end
    for _, id in ipairs(index.nodeOrder) do
        local node = index.nodes[id]
        if #node.children > 0 then
            -- Group head: "any branch"; also covers a kept parent value.
            if any[id] then
                list[#list + 1] = { value = id, label = Format.NodeChoice(id) }
            elseif enabled[id] then
                list[#list + 1] = { value = id, label = Format.NodeCurrent(id) }
            else
                -- No branch is open: the first branch's reason explains the group.
                local reasonOf
                for _, other in ipairs(index.nodeOrder) do
                    if not reasonOf and other ~= id and Model.IsUnder(index, other, id) and why[other] then reasonOf = why[other] end
                end
                list[#list + 1] = { value = id, label = T("optionUnavailable", Format.NodeChoice(id)), disabled = true,
                    reason = Format.Rejection(copy, field, reasonOf or { reason = "unavailable" }) }
            end
        elseif enabled[id] or why[id] then
            local label = node.parent and T("optionBranch", Format.Node(id)) or Format.Node(id)
            list[#list + 1] = Option(id, label)
        end
    end
    return list
end

-- Menu rows of a dropdown show option.reason on hover. Hooked once per row
-- button (Core reuses the buttons across options and pages), so the
-- hover highlight of enabled rows stays intact.
local function ShowReason(button)
    local option = button.option
    if not (option and option.disabled and option.reason) then return end
    Theme():ShowTooltip(button, option.label, { option.reason })
    button.reasonShown = true
end
local function HideReason(button)
    if not button.reasonShown then return end
    button.reasonShown = nil
    if GameTooltip then GameTooltip:Hide() end
    if GameTooltip and GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
end
function Editor.BindOptionTooltips(dropdown)
    local function Bind()
        for _, button in ipairs(dropdown.menu.buttons) do
            if not button.reasonHooked then
                button.reasonHooked = true
                button:HookScript("OnEnter", ShowReason)
                button:HookScript("OnLeave", HideReason)
            end
        end
    end
    Bind()
    if not dropdown.reasonHooked then
        dropdown.reasonHooked = true
        dropdown:HookScript("OnClick", Bind)
    end
end

-- Why the three-state row cannot be used right now (B-003), or nil.
function Editor.StateLock(key, field)
    local S = Addon.Session
    local char = Model.GetCharacter(S.GetPlan(), key)
    if not char then return T("stateWhy_unavailable") end
    if char.missing then return T("stateWhy_missing") end
    if S.IsSolving() then return T("stateWhy_solving") end
    if not S.IsChangeable(key, field) then
        return field == "class" and T("fixedClassNote") or field == "race" and T("fixedRaceNote") or T("stateWhy_unavailable")
    end
    return nil
end

local function Create(parent)
    local theme = Theme()
    local frame = W.Overlay(parent)
    frame:SetWidth(WIDTH)
    frame.title = W.Text(frame, theme.Font.body)
    frame.title:SetPoint("TOPLEFT", 12, -10); frame.title:SetPoint("TOPRIGHT", -40, -10)
    frame.close = theme:CreateButton(frame, 26, "x", "secondary")
    frame.close:SetSize(26, 26); frame.close:SetPoint("TOPRIGHT", -8, -6)
    frame.close:SetScript("OnClick", function() Editor.Close(); Addon.Notify() end)
    frame.note = W.Text(frame, theme.Font.assist, theme.Colors.muted)
    frame.note:SetWordWrap(true)
    frame.states = {}
    for _, item in ipairs({ { "lock", "stateLock" }, { "must", "stateMust" }, { "free", "stateFree" } }) do
        local button = theme:CreateButton(frame, 90, T(item[2]), "view", { toggle = true })
        button.glyph = W.StateGlyph(button)
        button.glyph:SetPoint("LEFT", 8, 0)
        button.label:ClearAllPoints(); button.label:SetPoint("LEFT", button.glyph, "RIGHT", 4, 0); button.label:SetPoint("RIGHT", -4, 0)
        button.glyph:SetGlyph(item[1])
        button.cellState = item[1]
        -- Disabled state buttons explain themselves on hover (B-003).
        button:HookScript("OnEnter", ShowReason)
        button:HookScript("OnLeave", HideReason)
        frame.states[#frame.states + 1] = button
    end
    frame.stateReason = W.Text(frame, theme.Font.assist, theme.Colors.muted)
    frame.warning = W.Text(frame, theme.Font.assist, W.Colors().red)
    frame.warning:SetWordWrap(true)
    frame.pickLabel = W.Text(frame, theme.Font.assist, theme.Colors.muted)
    frame.pick = theme:CreateDropdown(frame, WIDTH - 110, {})
    frame.pick:SetMenuPageSize(10)
    frame.pickHint = W.Text(frame, theme.Font.meta or theme.Font.assist, theme.Colors.muted)
    frame.currentLabel = W.Text(frame, theme.Font.assist, theme.Colors.muted)
    frame.current = theme:CreateDropdown(frame, WIDTH - 110, {})
    frame.current:SetMenuPageSize(10)
    frame.excludedTitle = W.Text(frame, theme.Font.assist, theme.Colors.muted)
    frame.clear = W.Button(frame, T("clearExcluded"))
    frame.clear:SetHeight(theme.Size.compact)
    frame.excluded = W.Pool(frame, function(owner)
        local row = CreateFrame("Frame", nil, owner)
        row:SetHeight(theme.Size.compact)
        row.label = W.Text(row, theme.Font.assist, W.Colors().red)
        row.label:SetPoint("LEFT", 0, 0)
        row.button = W.Button(row, T("unexclude"))
        row.button:SetHeight(theme.Size.compact - 2)
        row.button:SetPoint("RIGHT", 0, 0)
        return row
    end)
    return frame
end

function Editor.Open(key, field, anchor)
    if Model.IsProfField(field) or field == "race" or field == "class" or field == "build" then
        Editor.key, Editor.field, Editor.anchor = key, field, anchor
        Addon.Notify()
    end
end

local function Place(frame, page, height)
    local anchor = Editor.anchor
    frame:ClearAllPoints()
    if not anchor then
        frame:SetPoint("CENTER", page, "CENTER")
        return
    end
    local pageBottom = page.GetBottom and page:GetBottom()
    local pageRight = page.GetRight and page:GetRight()
    local anchorBottom = anchor.GetBottom and anchor:GetBottom()
    local anchorLeft = anchor.GetLeft and anchor:GetLeft()
    local below = not (anchorBottom and pageBottom and anchorBottom - height < pageBottom)
    local alignRight = anchorLeft and pageRight and anchorLeft + WIDTH > pageRight
    if below then
        frame:SetPoint(alignRight and "TOPRIGHT" or "TOPLEFT", anchor, alignRight and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, -2)
    else
        frame:SetPoint(alignRight and "BOTTOMRIGHT" or "BOTTOMLEFT", anchor, alignRight and "TOPRIGHT" or "TOPLEFT", 0, 2)
    end
end

-- Re-rendered on every page refresh while open.
function Editor.Render(page)
    if not Editor.key then
        if Editor.frame then Editor.frame:Hide() end
        return
    end
    local S = Addon.Session
    local plan = S.GetPlan()
    local key, field = Editor.key, Editor.field
    local char = plan and Model.GetCharacter(plan, key)
    if not char then Editor.Close(); return end
    local theme, C = Theme(), W.Colors()
    local frame = Editor.frame or Create(page)
    Editor.frame = frame
    local inner = WIDTH - 24
    frame.title:SetText(T("cellTitle", Addon.Format.CharacterPlain(plan, key), Addon.Format.FieldLabel(field)))
    local y = 44
    local state, _, implicit = S.CellState(key, field)
    local lockReason = Editor.StateLock(key, field)
    local changeable = lockReason == nil
    -- Note: why a cell is fixed, implicitly locked or not scanned.
    local note
    if char.missing then note = T("missingCharacter")
    elseif state == "fixed" then note = field == "class" and T("fixedClassNote") or T("fixedRaceNote")
    elseif implicit then note = T("implicitNote")
    elseif char.existing and char.profUnknown and Model.IsProfField(field) then note = T("notScannedNote") end
    frame.note:SetShown(note ~= nil)
    if note then
        frame.note:SetText(note)
        frame.note:ClearAllPoints(); frame.note:SetPoint("TOPLEFT", 12, -y); frame.note:SetWidth(inner)
        local lines = math.max(1, math.ceil(W.Measure(theme.Font.assist, note) / inner))
        frame.note:SetHeight(lines * 18)
        y = y + lines * 18 + 8
    end
    -- Three-state switch; glyph and label carry the state together. When it
    -- cannot be used it stays visible, disabled, with the reason on hover
    -- and below the row (B-003).
    local stateWidth = math.floor(inner / 3)
    for i, button in ipairs(frame.states) do
        button:Show()
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", 12 + (i - 1) * stateWidth, -y)
        button:SetSize(stateWidth, theme.Size.standard)
        local active = (state or "free") == button.cellState
        button:SetEnabled(changeable)
        button.option = not changeable and { disabled = true, label = T("stateDisabledTitle"), reason = lockReason } or nil
        if changeable then
            button:SetState(active and "selected" or "default")
            button:SetScript("OnClick", function()
                S.SetCellState(key, field, button.cellState ~= "free" and button.cellState or nil)
            end)
        else
            button:SetState(active and "selected" or "disabled")
            button:SetScript("OnClick", nil)
        end
    end
    y = y + theme.Size.standard + 6
    -- The fixed / deleted notes above already say why; other reasons
    -- (solving) get one line under the row.
    local showReason = not changeable and note == nil
    frame.stateReason:SetShown(showReason)
    if showReason then
        frame.stateReason:SetText(lockReason)
        frame.stateReason:ClearAllPoints(); frame.stateReason:SetPoint("TOPLEFT", 12, -y); frame.stateReason:SetWidth(inner)
        frame.stateReason:SetHeight(18)
        y = y + 20
    end
    y = y + 4
    -- Must change with nothing left: immediate warning (plan §3.1).
    local count = changeable and state == "must" and S.Candidates(key, field) or nil
    frame.warning:SetShown(count == 0)
    if count == 0 then
        frame.warning:SetText(T("noCandidates"))
        frame.warning:ClearAllPoints(); frame.warning:SetPoint("TOPLEFT", 12, -y); frame.warning:SetWidth(inner)
        frame.warning:SetHeight(36)
        y = y + 40
    end
    -- Pick a value (locks it). Values the cell cannot take stay listed,
    -- greyed, with the reason in the row tooltip (B-003). While the cell
    -- cannot be changed the dropdown shows the value but does not open.
    -- Deleted characters and fixed cells have nothing to pick.
    local pickable = not char.missing and state ~= "fixed"
    frame.pickLabel:SetShown(pickable); frame.pick:SetShown(pickable)
    if pickable then
        local options = changeable and Editor.Choices(key, field) or {}
        local shown = S.DisplayValue(key, field)
        if not changeable then
            options[1] = { value = shown, label = Addon.Format.Value(field, shown) }
        end
        frame.pick:SetOptions(options)
        frame.pick:SetValue(shown)
        Editor.BindOptionTooltips(frame.pick)
        frame.pick:SetOnValueChanged(function(value, option)
            if option and option.disabled then return end
            S.PickValue(key, field, value)
        end)
        W.SetEnabled(frame.pick, changeable)
        frame.pickLabel:SetText(T("pickValue"))
        frame.pickLabel:ClearAllPoints(); frame.pickLabel:SetPoint("TOPLEFT", 12, -(y + 6)); frame.pickLabel:SetWidth(90)
        frame.pick:ClearAllPoints(); frame.pick:SetPoint("TOPLEFT", 108, -y); frame.pick:SetWidth(inner - 96)
        y = y + theme.Size.standard + 4
        if changeable then
            local blocked = 0
            for _, option in ipairs(options) do if option.disabled then blocked = blocked + 1 end end
            frame.pickHint:SetShown(blocked > 0)
            if blocked > 0 then
                frame.pickHint:SetText(T("pickUnavailableHint", blocked))
                frame.pickHint:ClearAllPoints(); frame.pickHint:SetPoint("TOPLEFT", 108, -y); frame.pickHint:SetWidth(inner - 96)
                frame.pickHint:SetHeight(18)
                y = y + 18
            end
        else
            frame.pickHint:Hide()
        end
        y = y + 4
    else
        frame.pickHint:Hide()
    end
    -- Current value of an existing character (manual talent direction or branch).
    local currentOptions
    if char.existing and not char.missing and field == "build" then
        currentOptions = { { value = "", label = T("currentBuildUnknown") } }
        for _, build in ipairs(Index().buildsByClass[char.current and char.current.class or ""] or {}) do
            currentOptions[#currentOptions + 1] = { value = build.id, label = T(build.nameKey) }
        end
        frame.current:SetOnValueChanged(function(value) S.SetCurrentBuild(key, value ~= "" and value or nil) end)
        frame.current:SetOptions(currentOptions)
        frame.current:SetValue(char.current and char.current.build or "")
    elseif char.existing and not char.missing and Model.IsProfField(field) and char.current and char.current[field] then
        local index = Index()
        local node = index.nodes[char.current[field]]
        local root = node and index.nodes[node.root]
        if root and #root.children > 0 then
            currentOptions = {}
            -- What the character has now: "工程（未选分支）" or a branch (an
            -- inner node such as 锻造 · 武器 is a real state too).
            for _, id in ipairs(index.nodeOrder) do
                if Model.IsUnder(index, id, root.id) then
                    local label = index.nodes[id].leaf and T("optionBranch", Addon.Format.Node(id)) or Addon.Format.NodeCurrent(id)
                    currentOptions[#currentOptions + 1] = { value = id, label = label }
                end
            end
            frame.current:SetOnValueChanged(function(value) S.SetCurrentBranch(key, field, value) end)
            frame.current:SetOptions(currentOptions)
            frame.current:SetValue(char.current[field])
        end
    end
    frame.currentLabel:SetShown(currentOptions ~= nil); frame.current:SetShown(currentOptions ~= nil)
    if currentOptions then
        frame.currentLabel:SetText(T("currentBuild"))
        frame.currentLabel:ClearAllPoints(); frame.currentLabel:SetPoint("TOPLEFT", 12, -(y + 6)); frame.currentLabel:SetWidth(90)
        frame.current:ClearAllPoints(); frame.current:SetPoint("TOPLEFT", 108, -y); frame.current:SetWidth(inner - 96)
        y = y + theme.Size.standard + 8
    end
    -- Exclusion list: per-item restore and clear.
    local excluded = Model.GetExcluded(plan, key, field)
    frame.excluded:Begin()
    frame.excludedTitle:SetText(#excluded > 0 and T("excludedTitle", #excluded) or T("excludedNone"))
    frame.excludedTitle:ClearAllPoints(); frame.excludedTitle:SetPoint("TOPLEFT", 12, -(y + 5)); frame.excludedTitle:SetWidth(inner - 80)
    frame.clear:SetShown(#excluded > 0 and not S.IsSolving())
    frame.clear:ClearAllPoints(); frame.clear:SetPoint("TOPRIGHT", -12, -y)
    frame.clear:SetScript("OnClick", function() S.ClearExcluded(key, field) end)
    y = y + theme.Size.compact + 4
    for i, value in ipairs(excluded) do
        if i > MAX_EXCLUDED then break end
        local row = frame.excluded:Take()
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", 12, -y); row:SetWidth(inner)
        row.label:SetText(Addon.Format.Value(field, value)); row.label:SetWidth(inner - 90)
        row.label:SetTextColor(Color(C.red)); row.button:Show()
        W.SetEnabled(row.button, not S.IsSolving())
        row.button:SetScript("OnClick", function() S.Unexclude(key, field, value) end)
        y = y + theme.Size.compact + 2
    end
    if #excluded > MAX_EXCLUDED then
        local row = frame.excluded:Take()
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", 12, -y); row:SetWidth(inner)
        row.label:SetText(T("excludedMore", #excluded - MAX_EXCLUDED)); row.label:SetTextColor(Color(C.muted))
        row.button:Hide()
        y = y + theme.Size.compact + 2
    end
    local height = y + 10
    frame:SetHeight(height)
    Place(frame, page, height)
    frame:Show()
end
