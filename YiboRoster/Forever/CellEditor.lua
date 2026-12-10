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

-- Values the cell may be set to: the engine's candidates with this cell's
-- own lock lifted, plus parent nodes whose subtree holds a candidate (locks
-- work on any tree level).
function Editor.Choices(key, field)
    local plan = Addon.Session.GetPlan()
    local copy = Model.Copy(plan)
    if copy.state[key] then copy.state[key][field] = nil end
    copy.options.allowChange = copy.options.allowChange or {}
    copy.options.allowChange[key] = true
    local _, values = Engine.CheckCellCandidates(copy, Catalog(), key, field, { professionSlots = Addon.professionSlots })
    if not Model.IsProfField(field) then return values end
    local index, seen, list = Index(), {}, {}
    for _, id in ipairs(values) do
        for _, ancestor in ipairs(Model.Ancestors(index, id)) do seen[ancestor] = true end
    end
    for _, id in ipairs(index.nodeOrder) do
        if seen[id] then list[#list + 1] = id end
    end
    return list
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
        local button = theme:CreateButton(frame, 90, T(item[2]), "view")
        button.glyph = W.StateGlyph(button)
        button.glyph:SetPoint("LEFT", 8, 0)
        button.label:ClearAllPoints(); button.label:SetPoint("LEFT", button.glyph, "RIGHT", 4, 0); button.label:SetPoint("RIGHT", -4, 0)
        button.glyph:SetGlyph(item[1])
        button.cellState = item[1]
        frame.states[#frame.states + 1] = button
    end
    frame.warning = W.Text(frame, theme.Font.assist, W.Colors().red)
    frame.warning:SetWordWrap(true)
    frame.pickLabel = W.Text(frame, theme.Font.assist, theme.Colors.muted)
    frame.pick = theme:CreateDropdown(frame, WIDTH - 110, {})
    frame.pick:SetMenuPageSize(10)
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
    local changeable = S.IsChangeable(key, field) and not S.IsSolving()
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
    -- Three-state switch; glyph and label carry the state together.
    local stateWidth = math.floor(inner / 3)
    for i, button in ipairs(frame.states) do
        button:SetShown(changeable)
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", 12 + (i - 1) * stateWidth, -y)
        button:SetSize(stateWidth, theme.Size.standard)
        local active = (state or "free") == button.cellState
        button:SetState(active and "selected" or "default")
        button:SetScript("OnClick", function()
            S.SetCellState(key, field, button.cellState ~= "free" and button.cellState or nil)
        end)
    end
    if changeable then y = y + theme.Size.standard + 10 end
    -- Must change with nothing left: immediate warning (plan §3.1).
    local count = changeable and state == "must" and S.Candidates(key, field) or nil
    frame.warning:SetShown(count == 0)
    if count == 0 then
        frame.warning:SetText(T("noCandidates"))
        frame.warning:ClearAllPoints(); frame.warning:SetPoint("TOPLEFT", 12, -y); frame.warning:SetWidth(inner)
        frame.warning:SetHeight(36)
        y = y + 40
    end
    -- Pick a value (locks it).
    frame.pickLabel:SetShown(changeable); frame.pick:SetShown(changeable)
    if changeable then
        local options = {}
        for _, value in ipairs(Editor.Choices(key, field)) do
            options[#options + 1] = { value = value, label = Addon.Format.Value(field, value) }
        end
        frame.pick:SetOptions(options)
        frame.pick:SetValue(S.DisplayValue(key, field))
        frame.pick:SetOnValueChanged(function(value) S.PickValue(key, field, value) end)
        frame.pickLabel:SetText(T("pickValue"))
        frame.pickLabel:ClearAllPoints(); frame.pickLabel:SetPoint("TOPLEFT", 12, -(y + 6)); frame.pickLabel:SetWidth(90)
        frame.pick:ClearAllPoints(); frame.pick:SetPoint("TOPLEFT", 108, -y); frame.pick:SetWidth(inner - 96)
        y = y + theme.Size.standard + 8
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
            for _, id in ipairs(index.nodeOrder) do
                if Model.IsUnder(index, id, root.id) then
                    currentOptions[#currentOptions + 1] = { value = id, label = Addon.Format.Node(id) }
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
