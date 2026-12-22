local name, Addon = ...
-- Core-managed independent entry (minimap / Broker / built-in bar) and its
-- hover. Core creates, anchors and closes every channel; this file only
-- registers the entry and renders the hover inside the roster page when Core
-- builds it with context.preview.
--
-- The hover is a task-type layout (AGENTS.md 悬停规范, planning plugins): the
-- page has no per-character matrix to project, so the hover shows the current
-- (or most recently saved) plan and one row per plan character. Target values
-- are read through Data.TargetValue, the same function the page table uses;
-- the actual professions are read live from Core profession-profile through
-- Data.ReadCharacter, the same reader the page uses to import the roster.
local Model, W = Addon.Model, Addon.Widgets
local Hover = {}
Addon.EntryHover = Hover

Hover.ENTRY_ID = "yrs"
-- Business entries register but keep every channel off by default; players
-- turn them on in 设置 › 页面与入口 (AGENTS.md 统一入口).
Hover.DEFAULT_CHANNELS = { minimap = false, broker = false, builtinBar = false }
-- Hover-only columns; the character column is always shown.
Hover.COLUMNS = { "targets", "pending" }
local COLUMN_KEYS = { targets = "hoverColTargets", pending = "hoverColPending" }

local function T(key, ...) return Addon:T(key, ...) end
local function Theme() return Addon.core.UITheme end
local function Catalog() return Addon.Catalogs.Forever end
local function Index() return Model.IndexCatalog(Catalog()) end

-------------------------------------------------------------------------------
-- Preview columns (settings.previewColumns, Core 字段与悬停)
-------------------------------------------------------------------------------

function Hover.GetPreviewFieldDefinitions()
    local list = {}
    for _, id in ipairs(Hover.COLUMNS) do
        list[#list + 1] = { id = id, title = T(COLUMN_KEYS[id]), defaultPreviewVisible = true }
    end
    return list
end

-- Independent snapshot; a column without a saved choice uses its default (on).
function Hover.GetPreviewFields()
    local saved = Addon.db and Addon.db.settings.previewColumns or {}
    local fields = {}
    for _, id in ipairs(Hover.COLUMNS) do fields[id] = saved[id] ~= false end
    return fields
end

function Hover.SetPreviewFieldVisible(id, visible)
    if not COLUMN_KEYS[id] or not Addon.db then return false end
    Addon.db.settings.previewColumns[id] = visible == true
    return true
end

function Hover.ResetPreviewFields()
    if not Addon.db then return end
    local columns = Addon.db.settings.previewColumns
    for key in pairs(columns) do columns[key] = nil end
end

-------------------------------------------------------------------------------
-- Model
-------------------------------------------------------------------------------

-- The plan the hover describes: the page's working plan once it has been
-- loaded, saved or generated in this session; otherwise the current saved
-- plan, else the most recently updated one. nil when there is none.
function Hover.Source()
    local S = Addon.Session
    local state = S and S.state or {}
    if state.plan and (state.planID or state.result) then
        local label = state.planID and state.planName or T("planDraft")
        if state.dirty and state.planID then label = T("planDraftDirty", label) end
        return { name = label, plan = state.plan, view = S.GetView() }
    end
    local store = Addon.db
    if not store then return nil end
    local entry = store.current and store.plans[store.current]
    if not entry then
        local list = Addon.Data.ListPlans(store)
        entry = list[1] and list[1].entry
    end
    if not (entry and type(entry.plan) == "table" and type(entry.plan.characters) == "table") then return nil end
    local result, view = entry.result, nil
    if type(result) == "table" and result.status == "ok" and type(result.plans) == "table" then
        view = result.plans[result.view or "primary"] or result.plans.primary
    end
    return { name = entry.name or T("planDraft"), plan = entry.plan, view = view }
end

-- A target profession counts as learned when the character has it now. Core
-- reports professions only to the root; a branch target is complete once
-- the root is learned unless the player recorded a different branch.
local function Learned(index, actual, target)
    for _, node in ipairs(actual) do
        if Model.IsUnder(index, node, target) or node == Model.GetRoot(index, target) then return true end
    end
    return false
end

-- status: "pending" (count = steps still to do), "done", "notScanned",
-- "notCreated" (new character), "missing" (deleted character).
local function Status(plan, char, targets, records)
    if not char.existing then return "notCreated" end
    local record = not char.missing and (records[char.key]
        or Addon.core.Characters:Get(char.key, { identityOnly = true }))
    if not record then return "missing" end
    local info = Addon.Data.ReadCharacter(record)
    if not info.profKnown then return "notScanned" end
    local index, pending = Index(), 0
    for _, target in ipairs(targets) do
        if not Learned(index, info.profs, target) then pending = pending + 1 end
    end
    return pending > 0 and "pending" or "done", pending
end

function Hover.Model(context)
    local source = Hover.Source()
    if not source then return { empty = true } end
    local records = {}
    for _, character in ipairs(context and context.characters or {}) do records[character.id] = character end
    local fields = Model.ProfFields(Addon.professionSlots)
    local model = { name = source.name, rows = {}, existing = 0, new = 0, pending = 0 }
    for _, char in ipairs(source.plan.characters) do
        local targets = {}
        for _, field in ipairs(fields) do
            local value = Addon.Data.TargetValue(source.plan, source.view, char.key, field)
            if value then targets[#targets + 1] = value end
        end
        local status, count = Status(source.plan, char, targets, records)
        local label, color = Addon.Format.Character(source.plan, char.key)
        model.rows[#model.rows + 1] = { key = char.key, name = label, color = color, targets = targets,
            status = status, count = count or 0 }
        if char.existing then model.existing = model.existing + 1 else model.new = model.new + 1 end
        model.pending = model.pending + (count or 0)
    end
    return model
end

-------------------------------------------------------------------------------
-- Text (shared by rendering, measuring and tests)
-------------------------------------------------------------------------------

function Hover.TargetText(row)
    if #row.targets == 0 then return T("valueNone") end
    local parts = {}
    for _, node in ipairs(row.targets) do parts[#parts + 1] = Addon.Format.Node(node) end
    return table.concat(parts, T("hoverProfJoin"))
end

function Hover.StatusText(row)
    if row.status == "pending" then return T("hoverPending", row.count) end
    if row.status == "done" then return T("hoverDone") end
    if row.status == "notScanned" then return T("notScanned") end
    if row.status == "notCreated" then return T("hoverNotCreated") end
    return T("missingCharacter")
end

function Hover.SummaryText(model)
    return T("hoverSummary", model.existing, model.new, model.pending)
end

-------------------------------------------------------------------------------
-- Layout
-------------------------------------------------------------------------------

Hover.ROW_H = 26
Hover.GAP = 16
Hover.MIN_WIDTH = 320
Hover.MAX_WIDTH = 760

local function Columns(model, fields, context)
    local theme = Theme()
    local body = theme.Font.body
    local columns = {}
    for _, id in ipairs(Hover.COLUMNS) do
        if fields[id] then columns[#columns + 1] = { id = id, title = T(COLUMN_KEYS[id]), width = W.Measure(body, T(COLUMN_KEYS[id])) } end
    end
    if context and context.OrderFields then columns = context:OrderFields(columns) end
    table.insert(columns, 1, { id = "character", title = T("colCharacter"), width = W.Measure(body, T("colCharacter")) })
    for _, row in ipairs(model.rows or {}) do
        for _, column in ipairs(columns) do
            local text = column.id == "character" and row.name
                or (column.id == "targets" and Hover.TargetText(row) or Hover.StatusText(row))
            column.width = math.max(column.width, W.Measure(body, text))
        end
    end
    for _, column in ipairs(columns) do column.width = math.ceil(column.width) + Hover.GAP end
    return columns
end

-- Content geometry for a model: width, fixed (title area) and rows height.
function Hover.Measure(model, fields, context)
    local theme = Theme()
    local inset = theme.Geometry.previewInset or theme.Space.xs
    local head = theme.Size.standard
    if model.empty then
        local width = math.max(Hover.MIN_WIDTH, math.min(Hover.MAX_WIDTH, W.Measure(theme.Font.body, T("hoverEmpty")) + inset * 2))
        local lines = math.max(1, math.ceil(W.Measure(theme.Font.body, T("hoverEmpty")) / (width - inset * 2)))
        return { width = width, fixed = inset * 2 + lines * head, rows = 0 }
    end
    local columns = Columns(model, fields or Hover.GetPreviewFields(), context)
    local tableWidth = 0
    for _, column in ipairs(columns) do tableWidth = tableWidth + column.width end
    local titleWidth = math.max(W.Measure(theme.Font.body, T("hoverPlanTitle", model.name)),
        W.Measure(theme.Font.assist, Hover.SummaryText(model)))
    local width = math.max(Hover.MIN_WIDTH, math.min(Hover.MAX_WIDTH, math.max(tableWidth, titleWidth) + inset * 2))
    local rows = math.max(1, #model.rows) * Hover.ROW_H
    return { width = width, fixed = inset * 2 + head * 2 + Hover.ROW_H, rows = rows, columns = columns }
end

function Hover.GetHoverMetrics(context)
    local theme = Theme()
    local measured = Hover.Measure(Hover.Model(context), nil, context)
    local shellWidth = theme.Geometry.shellBorder * 2
    local shellHeight = theme.Geometry.titleBar + theme.Geometry.shellBorder * 2
    local minRows = math.min(measured.rows, Hover.ROW_H)
    return {
        minWidth = measured.width + shellWidth, preferredWidth = measured.width + shellWidth,
        minHeight = measured.fixed + minRows + shellHeight, preferredHeight = measured.fixed + measured.rows + shellHeight,
        scrollContentHeight = measured.rows, scrollFixedHeight = measured.fixed,
        horizontalOverflow = "content", verticalOverflow = "content",
    }
end

-------------------------------------------------------------------------------
-- Rendering (inside the roster page frame; Core owns the window)
-------------------------------------------------------------------------------

local function RowFactory(parent)
    local theme = Theme()
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(Hover.ROW_H)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.cells = {}
    for i = 1, 1 + #Hover.COLUMNS do
        row.cells[i] = W.Text(row, theme.Font.body)
        row.cells[i]:SetWordWrap(false)
    end
    return row
end

function Hover.Create(page)
    local theme = Theme()
    local hover = CreateFrame("Frame", nil, page)
    hover:SetAllPoints()
    hover:Hide()
    hover.title = W.Text(hover, theme.Font.body)
    hover.summary = W.Text(hover, theme.Font.assist, theme.Colors.muted)
    hover.message = W.Text(hover, theme.Font.body, theme.Colors.muted)
    hover.message:SetWordWrap(true)
    hover.header = RowFactory(hover)
    hover.scroll = theme:CreateScrollFrame(hover)
    hover.content = CreateFrame("Frame", nil, hover.scroll)
    hover.scroll:SetScrollChild(hover.content)
    hover.rows = W.Pool(hover.content, RowFactory)
    page.hover = hover
    return hover
end

local function FillRow(row, columns, values, color, index)
    local theme = Theme()
    local x = 0
    for i, cell in ipairs(row.cells) do
        local column = columns[i]
        cell:SetShown(column ~= nil)
        if column then
            cell:ClearAllPoints(); cell:SetPoint("LEFT", row, "LEFT", x, 0)
            cell:SetWidth(column.width - Hover.GAP / 2)
            cell:SetText(values[i])
            local c = (i == 1 and color) or (values.colors and values.colors[i]) or theme.Colors.text
            cell:SetTextColor(c[1], c[2], c[3], c[4] or 1)
            x = x + column.width
        end
    end
    if index then
        local bg = theme:GetDataRowColor(index)
        row.bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 1)
    else
        row.bg:SetColorTexture(0, 0, 0, 0)
    end
end

local STATUS_COLOR = { pending = "goalAdded", done = "success", notScanned = "muted", notCreated = "muted", missing = "muted" }

function Hover.Render(page, context)
    local theme = Theme()
    local hover = page.hover or Hover.Create(page)
    hover:Show()
    local model = Hover.Model(context)
    local fields = Hover.GetPreviewFields()
    local measured = Hover.Measure(model, fields, context)
    local inset = theme.Geometry.previewInset or theme.Space.xs
    local width = math.max(1, page:GetWidth() - inset * 2)
    local head = theme.Size.standard
    hover.lastModel = model
    hover.title:SetShown(not model.empty)
    hover.summary:SetShown(not model.empty)
    hover.header:SetShown(not model.empty)
    hover.scroll:SetShown(not model.empty)
    hover.message:SetShown(model.empty == true)
    hover.rows:Begin()
    if model.empty then
        hover.message:SetText(T("hoverEmpty"))
        hover.message:ClearAllPoints(); hover.message:SetPoint("TOPLEFT", hover, "TOPLEFT", inset, -inset)
        hover.message:SetWidth(width)
        hover.scroll:SetContentHeight(0)
        return model
    end
    hover.title:SetText(T("hoverPlanTitle", model.name))
    hover.title:ClearAllPoints(); hover.title:SetPoint("TOPLEFT", hover, "TOPLEFT", inset, -inset)
    hover.title:SetSize(width, head)
    hover.summary:SetText(Hover.SummaryText(model))
    hover.summary:ClearAllPoints(); hover.summary:SetPoint("TOPLEFT", hover, "TOPLEFT", inset, -(inset + head))
    hover.summary:SetSize(width, head)
    local columns = measured.columns
    hover.header:ClearAllPoints(); hover.header:SetPoint("TOPLEFT", hover, "TOPLEFT", inset, -(inset + head * 2))
    hover.header:SetWidth(width)
    local titles = {}
    for i, column in ipairs(columns) do titles[i] = column.title end
    FillRow(hover.header, columns, titles, theme.Colors.muted, nil)
    for i = 2, #columns do hover.header.cells[i]:SetTextColor(theme.Colors.muted[1], theme.Colors.muted[2], theme.Colors.muted[3], 1) end
    local top = inset + head * 2 + Hover.ROW_H
    hover.scroll:ClearAllPoints()
    hover.scroll:SetPoint("TOPLEFT", hover, "TOPLEFT", inset, -top)
    hover.scroll:SetPoint("BOTTOMRIGHT", hover, "BOTTOMRIGHT", -inset, inset)
    hover.content:SetSize(width, measured.rows)
    for index, data in ipairs(model.rows) do
        local row = hover.rows:Take()
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", hover.content, "TOPLEFT", 0, -(index - 1) * Hover.ROW_H)
        row:SetWidth(width)
        local values, colors = { data.name }, {}
        for i = 2, #columns do
            local id = columns[i].id
            values[i] = id == "targets" and Hover.TargetText(data) or Hover.StatusText(data)
            if id == "pending" then colors[i] = theme.Colors[STATUS_COLOR[data.status]] end
        end
        values.colors = colors
        FillRow(row, columns, values, data.color, index)
        row.data = data
    end
    hover.scroll:SetContentHeight(measured.rows)
    return model
end

-------------------------------------------------------------------------------
-- Entry registration
-------------------------------------------------------------------------------

-- Idempotent: a second call returns the entry registered first.
function Addon.RegisterEntry()
    if Addon.entry then return Addon.entry end
    local entry, err = Addon.core.Entry:RegisterBusinessEntry(name, {
        id = Hover.ENTRY_ID, pageID = Addon.pageID, text = "[Yibo] " .. T("title"), icon = Addon.ICON,
        defaultChannels = { minimap = Hover.DEFAULT_CHANNELS.minimap, broker = Hover.DEFAULT_CHANNELS.broker,
            builtinBar = Hover.DEFAULT_CHANNELS.builtinBar },
    })
    if not entry then return nil, err end
    Addon.entry = entry
    return entry
end
