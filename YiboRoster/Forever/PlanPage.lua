local name, Addon = ...
-- Page controller (round2 design): a header line with the Core business
-- tabs 规划 / 已保存, the page summary, the plan dropdown and 保存方案;
-- then three blocks top-down: 条件 (summary rows 范围 / 必须 / 偏好 with a
-- fixed label column), 结果 (primary / A / B, stats, regenerate, table or
-- suggestion cards) and 详情 (reasons and handoff). Only the result block
-- grows with the height. Narrow surfaces drop race / role / solo columns,
-- merge the preferences into one chip and the detail panes into tabs; the
-- table pages rows through the Core pager. No horizontal scrolling.
--
-- Vertical budget (2026-12-10, Page.Budget): the result table is the main
-- task. When the height does not hold min(characters, MIN_ROWS) rows, the
-- other blocks are compressed in a fixed order and the first stage that
-- fits wins: conditions one line per row (+n chip) -> conditions one summary
-- line -> detail at its minimum (tabs + 3 lines, inner scroll) -> detail
-- tabs only (click a tab to peek as an overlay). Only then the whole page
-- scrolls through Core (GetSurfaceMetrics.minContentHeight). The stage is
-- a pure function of the viewport height and the content, so it cannot
-- flip between two modes, and a taller window restores in reverse order.
local Model, W = Addon.Model, Addon.Widgets
local Page = {}
Addon.Page = Page
Addon.pageID = "roster"
-- Page and entry icon (Media/YiboRosterIcon.tga, 64px; design record Docs/Design/YiboRoster-Logo).
Addon.ICON = "Interface\\AddOns\\YiboRoster\\Media\\YiboRosterIcon"

-- 起名 was removed in 0.2.1 (product doc §13.1); unknown tab IDs fall back
-- to the plan tab.
local TABS = { "plan", "saved" }
local TAB_KEYS = { plan = "tabPlan", saved = "tabSaved" }
Page.COMPACT_BELOW = 940
-- Vertical budget constants (the only place to tune them).
Page.MIN_ROWS = 6                                  -- guaranteed result rows: min(characters, MIN_ROWS)
Page.RESULT_CHROME = W.PANE_HEAD_H + W.TABLE_HEAD_H + W.LEGEND_H
Page.RESULT_MIN = Page.RESULT_CHROME + W.ROW_H
Page.STAGES = {                                    -- compression order, first that fits wins
    { cond = "full", detail = "full" },
    { cond = "line", detail = "full" },
    { cond = "summary", detail = "full" },
    { cond = "summary", detail = "min" },
    { cond = "summary", detail = "collapsed" },
}

local function T(key, ...) return Addon:T(key, ...) end
local function Theme() return Addon.core.UITheme end
local function Color(c) return c[1], c[2], c[3], c[4] or 1 end
local NEW_PLAN = "__new"

Page.tab = "plan"

function Page.SelectTab(tab)
    Page.tab = TAB_KEYS[tab] and tab or "plan"
    if Addon.CellEditor then Addon.CellEditor.Close() end
    if Addon.ConditionEditor and Addon.ConditionEditor.open then Addon.ConditionEditor.open = false end
    Addon.Notify()
end

-------------------------------------------------------------------------------
-- Creation
-------------------------------------------------------------------------------

local function CreatePane(parent)
    local theme = Theme()
    local pane = W.Panel(parent)
    pane.head = CreateFrame("Frame", nil, pane)
    pane.head:SetHeight(W.PANE_HEAD_H)
    pane.head:SetPoint("TOPLEFT"); pane.head:SetPoint("TOPRIGHT")
    pane.head.rule = theme:CreatePixelRule(pane.head, "horizontal", { color = theme.Colors.lineSoft })
    pane.head.rule:SetPoint("BOTTOMLEFT"); pane.head.rule:SetPoint("BOTTOMRIGHT")
    return pane
end

local function Dot(parent)
    local dot = parent:CreateTexture(nil, "ARTWORK")
    dot:SetSize(8, 8)
    return dot
end

function Page.SwitchPlan(id)
    local S = Addon.Session
    if S.IsSolving() then return end
    local source = S.GetPlan()
    local function Switch()
        if S.GetPlan() ~= source or S.IsSolving() then return end
        if id == NEW_PLAN then
            S.NewDraft()
            Addon.Notify()
        elseif S.Load(id) then
            Page.SelectTab("plan")
        end
    end
    if S.state.dirty then
        -- Restore the actual selection even if the player cancels the popup.
        Addon.Notify()
        W.Confirm("YIBO_ROSTER_SWITCH_PLAN", T("discardPlan", S.state.planName or T("planDraft")), Switch)
    else
        Switch()
    end
end

local function CreatePage(page)
    local theme = Theme()
    page.main = CreateFrame("Frame", nil, page)
    page.main:SetAllPoints()
    local main = page.main
    local tabs = {}
    for _, id in ipairs(TABS) do tabs[#tabs + 1] = { id = id, title = T(TAB_KEYS[id]), width = 72 } end
    page.tabs = theme:CreateBusinessTabs(main, tabs, Page.SelectTab)
    page.summary = W.Text(main, theme.Font.assist, theme.Colors.muted)
    page.planPicker = theme:CreateDropdown(main, 200, {})
    page.planPicker:SetMenuPageSize(10)
    page.save = W.Button(main, T("savePlan"), "primary")
    page.copy = W.Button(main, T("saveCopy"))
    page.newPlan = W.Button(main, T("startPlan"))
    page.newPlan:SetScript("OnClick", function() Page.SwitchPlan(NEW_PLAN) end)

    -- Conditions
    page.cond = CreatePane(main)
    page.cond.title = W.Text(page.cond.head, theme.Font.body)
    page.cond.title:SetPoint("LEFT", 12, 0)
    page.cond.meta = W.Text(page.cond.head, theme.Font.assist, theme.Colors.muted)
    page.cond.edit = W.Button(page.cond.head, T("editConditions"))
    page.cond.edit:SetScript("OnClick", function()
        if Addon.ConditionEditor.IsOpen() then Addon.ConditionEditor.Close() else Addon.ConditionEditor.Open() end
    end)
    page.cond.undo = W.Button(page.cond.head, T("undoAccept"))
    page.cond.undo:SetScript("OnClick", function() Addon.Session.UndoAccept() end)
    page.cond.labels = {}
    for i, key in ipairs({ "rowScope", "rowMust", "rowPrefer" }) do
        page.cond.labels[i] = W.Text(page.cond, theme.Font.assist, theme.Colors.muted)
        page.cond.labels[i].key = key
    end
    page.cond.chips = W.Pool(page.cond, W.Chip)

    -- Result
    page.result = CreatePane(main)
    page.result.segment = theme:CreateAdaptiveChoice(page.result.head, { height = theme.Size.standard,
        onSelect = function(value) Addon.Session.SetView(value) end })
    page.result.stats = {}
    for i = 1, 3 do
        local stat = CreateFrame("Frame", nil, page.result.head)
        stat:SetHeight(W.PANE_HEAD_H)
        stat.dot = Dot(stat)
        stat.dot:SetPoint("LEFT", 0, 0)
        stat.text = W.Text(stat, theme.Font.assist, theme.Colors.muted)
        page.result.stats[i] = stat
    end
    page.result.note = W.Text(page.result.head, theme.Font.assist, theme.Colors.muted)
    page.result.run = W.Button(page.result.head, T("regenerate"), "primary")
    page.result.run:SetScript("OnClick", function() Addon.Session.Generate() end)
    page.result.cancel = W.Button(page.result.head, T("cancel"))
    page.result.cancel:SetScript("OnClick", function() Addon.Session.Cancel() end)
    page.result.grid = Addon.Grid.Create(page.result)
    page.result.suggestions = Addon.Suggestions.Create(page.result)
    page.result.message = W.Text(page.result, theme.Font.body, theme.Colors.muted)
    page.result.message:SetWordWrap(true)

    page.detail = Addon.Detail.Create(main)

    -- Saved plans tab
    page.saved = Addon.SavedList.Create(main)
    Page.instance = page
end

-------------------------------------------------------------------------------
-- Header line
-------------------------------------------------------------------------------

local function SummaryText(short)
    local S = Addon.Session
    local plan = S.GetPlan()
    local counts = S.Counts()
    local base
    if short then
        base = T("summaryShort", Addon.Format.Faction(plan.faction), counts.total)
    else
        base = T("summary", T("targetForever"), Addon.Format.Faction(plan.faction), counts.total, counts.existing, counts.new)
    end
    local round = S.state.round or 0
    if round > 0 and not short then base = T("summaryRound", base, round) end
    return base
end

local function PlanOptions()
    local S = Addon.Session
    local options = {}
    for _, item in ipairs(Addon.Data.ListPlans(Addon.db)) do
        options[#options + 1] = { value = item.id, label = item.entry.name or item.id }
    end
    if not S.state.planID then
        table.insert(options, 1, { value = "__draft", label = T("planDraft") })
    end
    options[#options + 1] = { value = NEW_PLAN, label = T("newPlan") }
    return options
end

local function LayoutHeader(page, x, y, width)
    local theme, S = Theme(), Addon.Session
    local tabsWidth = 0
    for _, id in ipairs(TABS) do tabsWidth = tabsWidth + page.tabs.buttons[id]:GetWidth() end
    page.tabs:ClearAllPoints(); page.tabs:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
    page.tabs:SetSize(tabsWidth, theme.Size.action)
    page.tabs:SetActive(Page.tab)
    local planTab = Page.tab == "plan"
    -- Bind the action to the target shown, not a later selection awaiting repaint.
    local target, source = S.state.planID, S.GetPlan()
    local existing = target ~= nil
    local function Save(copy)
        if target ~= S.state.planID or source ~= S.GetPlan() then Addon.Notify(); return end
        if copy or not existing or S.state.dirty then S.Save(copy) end
    end
    page.save:SetScript("OnClick", function() Save(false) end)
    page.copy:SetScript("OnClick", function() Save(true) end)
    local saved = existing and not S.state.dirty
    local gap, actions = theme.Space.xs, 0
    local function Action(button, key, visible, enabled)
        button:SetShown(planTab and visible)
        if not planTab or not visible then return end
        button:ClearAllPoints()
        button:SetPoint("TOPRIGHT", page.main, "TOPLEFT", x + width - actions, -(y + 2))
        W.SetEnabled(button, enabled and not S.IsSolving())
        actions = actions + W.FitButton(button, T(key)) + gap
    end
    Action(page.save, saved and "savedPlan" or existing and "updatePlan" or "savePlan", true, not saved)
    Action(page.copy, "saveCopy", existing, true)
    if page.tabs.FitBusinessTabs then
        local reserve = planTab and (actions + 60 + theme.Space.sm * 2) or 0
        tabsWidth = page.tabs:FitBusinessTabs(width - reserve)
        page.tabs:SetWidth(tabsWidth)
    end
    local available = width - tabsWidth - theme.Space.sm * 2
    -- The picker also contains New on the smallest surfaces.
    Action(page.newPlan, "startPlan", available - actions >= page.newPlan:GetWidth() + gap + 120, true)
    local options = PlanOptions()
    page.planPicker:SetOptions(options)
    local current = S.state.planID or "__draft"
    page.planPicker:SetValue(current)
    local label = S.state.planName or T("planDraft")
    if S.state.dirty and S.state.planID then label = T("planDraftDirty", label) end
    page.planPicker:SetText(label)
    page.planPicker:SetOnValueChanged(function(value)
        if value ~= "__draft" and value ~= S.state.planID then Page.SwitchPlan(value) end
    end)
    local pickerWidth = math.min(240, math.max(60, available - actions), math.max(140, W.Measure(theme.Font.body, label) + 40))
    page.planPicker:SetSize(pickerWidth, theme.Size.standard)
    page.planPicker:ClearAllPoints()
    page.planPicker:SetPoint("TOPRIGHT", page.main, "TOPLEFT", x + width - actions, -(y + 2))
    page.planPicker:SetShown(planTab)
    W.SetEnabled(page.planPicker, not S.IsSolving())
    local rightWidth = planTab and (actions + pickerWidth) or 0
    local room = width - tabsWidth - rightWidth - theme.Space.sm * 2
    local text = SummaryText(false)
    if W.Measure(theme.Font.assist, text) > room then text = SummaryText(true) end
    page.summary:SetShown(W.Measure(theme.Font.assist, text) <= room)
    page.summary:SetText(text)
    page.summary:ClearAllPoints(); page.summary:SetPoint("TOPLEFT", page.main, "TOPLEFT", x + tabsWidth + theme.Space.sm, -y)
    page.summary:SetSize(math.max(1, room), theme.Size.action)
    return y + theme.Size.action + theme.Space.xs
end

-------------------------------------------------------------------------------
-- Conditions summary
-------------------------------------------------------------------------------

local function ScopeChips(plan, highlight)
    local S, C = Addon.Session, W.Colors()
    local counts = S.Counts()
    local eligible = 0
    for _, info in ipairs(S.state.roster or {}) do
        if info.eligible and info.faction == plan.faction then eligible = eligible + 1 end
    end
    local open = function() Addon.ConditionEditor.Open() end
    local hl = highlight and highlight.scope
    local items = {
        { Addon.Format.Faction(plan.faction), { onClick = open } },
        { T("chipExisting", counts.existing - counts.missing, eligible), { onClick = open, highlight = hl } },
        { T("chipNew", counts.new), { onClick = open, highlight = hl } },
    }
    local allowed = 0
    for _ in pairs(plan.options.allowChange or {}) do allowed = allowed + 1 end
    if plan.options.keepExisting then
        items[#items + 1] = { T("chipKeepExisting"), { onClick = open, highlight = hl } }
        if allowed > 0 then items[#items + 1] = { T("chipAllowSome", allowed), { onClick = open, highlight = hl } } end
    else
        items[#items + 1] = { T("chipAllowExisting"), { onClick = open } }
    end
    local policy = plan.options.protection or {}
    for _, key in ipairs({ "build", "profession", "branch" }) do
        if policy[key] then items[#items + 1] = { T("policy_" .. key), { onClick = open } } end
    end
    if policy.empty then items[#items + 1] = { T("empty_" .. policy.empty), { onClick = open } } end
    for _, key in ipairs({ "maxCharacters", "maxProfessions" }) do
        if policy[key] then
            items[#items + 1] = { T("countMode", T("policy_" .. key), tostring(policy[key])), { onClick = open } }
        end
    end
    return items
end

local function MustChips(plan, highlight)
    local C = W.Colors()
    local items = {}
    local open = function() Addon.ConditionEditor.Open() end
    for i, c in ipairs(plan.constraints) do
        local text = Addon.Format.Constraint(plan, c)
        local hl = highlight and highlight.constraints[i]
        if c.disabled then
            items[#items + 1] = { text, { tag = T("chipRemoved"), tagColor = C.muted, muted = true, onClick = open, highlight = hl } }
        else
            items[#items + 1] = { text, { tag = T("mustTag"), border = hl and C.accent or C.red, onClick = open, highlight = hl } }
        end
    end
    items[#items + 1] = { T("addCondition"), { dashed = true, onClick = open, extra = true } }
    return items
end

local function PreferChips(plan, merged)
    local C = W.Colors()
    local open = function() Addon.ConditionEditor.Open() end
    if #plan.preferences == 0 then return { { T("noPreferences"), { muted = true, onClick = open } } } end
    if merged then
        local parts = {}
        for _, name in ipairs(plan.preferences) do parts[#parts + 1] = Addon.Format.PreferenceShort(name) end
        return { { table.concat(parts, T("prefJoin")), { tag = "1", tagColor = C.accent, onClick = open } } }
    end
    local items = {}
    for i, name in ipairs(plan.preferences) do
        items[#items + 1] = { Addon.Format.Preference(name), { tag = tostring(i), tagColor = C.accent, onClick = open } }
    end
    return items
end

local function LabelWidth()
    local theme, width = Theme(), 0
    for _, key in ipairs({ "rowScope", "rowMust", "rowPrefer" }) do
        width = math.max(width, W.Measure(theme.Font.assist, T(key)))
    end
    return width + 16
end

-- Chip rows of the full / line modes (same items in both).
local function ConditionRows(plan, width, compact, highlight)
    local chipWidth = width - (12 + LabelWidth()) - 12
    local prefer = PreferChips(plan, false)
    if compact or W.ChipsWidth(prefer) > chipWidth then prefer = PreferChips(plan, true) end
    return { ScopeChips(plan, highlight), MustChips(plan, highlight), prefer }, chipWidth
end

-- Height of the conditions pane in a mode, without touching frames.
-- full: rows wrap; line: one line per row (+n chip); summary: head only.
function Page.ConditionsHeight(mode, width, compact)
    if mode == "summary" then return W.PANE_HEAD_H end
    if mode == "line" then return W.PANE_HEAD_H + 6 + 3 * (W.CHIP_H + 6) + 4 end
    local plan = Addon.Session.GetPlan()
    local rows, chipWidth = ConditionRows(plan, width, compact, nil)
    local cy = W.PANE_HEAD_H + 6
    for _, items in ipairs(rows) do cy = cy + W.FlowHeight(items, chipWidth) + 6 end
    return cy + 4
end

local function SummaryLine(plan, counts)
    local parts = {}
    for _, item in ipairs(ScopeChips(plan, nil)) do parts[#parts + 1] = item[1] end
    return T("condSummaryLine", table.concat(parts, T("listJoin")), counts.active, counts.preferences)
end

local function MoreChip(n, hidden)
    local lines = {}
    for _, item in ipairs(hidden) do lines[#lines + 1] = item[1] end
    return { T("chipMore", n), { muted = false, onClick = function() Addon.ConditionEditor.Open() end,
        tooltip = #lines > 0 and T("chipMoreTitle", n) or nil, tooltipLines = lines } }
end

local function LayoutConditions(page, x, y, width, compact, mode)
    local theme, S = Theme(), Addon.Session
    local plan = S.GetPlan()
    local pane = page.cond
    mode = mode or "full"
    pane:ClearAllPoints(); pane:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
    pane:SetWidth(width)
    pane.mode = mode
    local counts = S.Counts()
    local summary = mode == "summary"
    pane.title:SetText(T("conditions"))
    pane.title:SetWidth(W.Measure(theme.Font.body, T("conditions")))
    pane.meta:SetText(summary and SummaryLine(plan, counts) or T("conditionsMeta", counts.active, counts.preferences))
    pane.meta:ClearAllPoints(); pane.meta:SetPoint("LEFT", pane.title, "RIGHT", 10, 0)
    local editWidth = W.FitButton(pane.edit, T("editConditions"))
    pane.edit:ClearAllPoints(); pane.edit:SetPoint("RIGHT", pane.head, "RIGHT", -10, 0)
    pane.edit:SetState(Addon.ConditionEditor.IsOpen() and "selected" or "default")
    local undo = S.state.lastAccept ~= nil
    pane.undo:SetShown(undo)
    local undoWidth = 0
    if undo then
        undoWidth = W.FitButton(pane.undo, T("undoAccept")) + 8
        pane.undo:ClearAllPoints(); pane.undo:SetPoint("RIGHT", pane.edit, "LEFT", -8, 0)
        W.SetEnabled(pane.undo, not S.IsSolving())
    end
    pane.meta:SetWidth(math.max(10, width - pane.title:GetWidth() - editWidth - undoWidth - 50))
    pane.chips:Begin()
    pane.hiddenChips = 0
    for _, label in ipairs(pane.labels) do label:SetShown(not summary) end
    if summary then
        pane:SetHeight(W.PANE_HEAD_H)
        return y + W.PANE_HEAD_H + theme.Space.xs
    end
    -- Rows with a fixed label column.
    local labelWidth = LabelWidth()
    for _, label in ipairs(pane.labels) do label:SetText(T(label.key)) end
    local chipX = 12 + labelWidth
    local rows, chipWidth = ConditionRows(plan, width, compact, S.state.highlight)
    local cy = W.PANE_HEAD_H + 6
    for i, items in ipairs(rows) do
        local label = pane.labels[i]
        label:ClearAllPoints(); label:SetPoint("TOPLEFT", pane, "TOPLEFT", 12, -cy)
        label:SetSize(labelWidth, W.CHIP_H)
        if mode == "line" then
            pane.hiddenChips = pane.hiddenChips + W.LineChips(pane.chips, pane, chipX, cy, chipWidth, items, MoreChip)
            cy = cy + W.CHIP_H + 6
        else
            cy = cy + W.FlowChips(pane.chips, pane, chipX, cy, chipWidth, items) + 6
        end
    end
    local height = cy + 4
    pane:SetHeight(height)
    return y + height + theme.Space.xs
end

-------------------------------------------------------------------------------
-- Result block
-------------------------------------------------------------------------------

local function SetStat(stat, text, dotColor)
    local theme = Theme()
    stat.text:SetText(text)
    stat.dot:SetShown(dotColor ~= nil)
    if dotColor then stat.dot:SetColorTexture(Color(dotColor)) end
    stat.text:ClearAllPoints(); stat.text:SetPoint("LEFT", stat, "LEFT", dotColor and 14 or 0, 0)
    local w = W.Measure(theme.Font.assist, text)
    stat.text:SetWidth(w)
    stat:SetWidth(w + (dotColor and 14 or 0))
    return stat:GetWidth()
end

function Addon.OnProgress()
    local page = Page.instance
    if not (page and page.result and page:IsShown()) then return end
    local S = Addon.Session
    page.result.note:SetText(T("solving", math.floor((S.state.progress or 0) * 100)))
end

local function LayoutResultHead(page, width, view, compact)
    local theme, S, C = Theme(), Addon.Session, W.Colors()
    local pane = page.result
    local result = S.state.result
    local solving = S.IsSolving()
    -- Right: run / cancel.
    local runLabel = result and T("regenerate") or T("generate")
    local runWidth = W.FitButton(pane.run, runLabel)
    pane.run:ClearAllPoints(); pane.run:SetPoint("RIGHT", pane.head, "RIGHT", -10, 0)
    pane.run:SetShown(not solving)
    W.SetEnabled(pane.run, #S.GetPlan().characters > 0)
    local cancelWidth = W.FitButton(pane.cancel, T("cancel"))
    pane.cancel:ClearAllPoints(); pane.cancel:SetPoint("RIGHT", pane.head, "RIGHT", -10, 0)
    pane.cancel:SetShown(solving)
    local right = width - 10 - (solving and cancelWidth or runWidth) - 12
    -- Left: segmented primary / A / B when there is a result.
    local left = 10
    local options = {}
    if view then
        options[#options + 1] = { value = "primary", label = T("segPrimary") }
        if result.plans.altA then options[#options + 1] = { value = "altA", label = T("segAltA") } end
        if result.plans.altB then options[#options + 1] = { value = "altB", label = T("segAltB") } end
    end
    pane.segment:SetShown(#options > 0)
    if #options > 0 then
        pane.segment:SetOptions(options)
        pane.segment:SetValue(S.state.view or "primary")
        pane.segment:ClearAllPoints(); pane.segment:SetPoint("LEFT", pane.head, "LEFT", left, 0)
        local _, used = pane.segment:Layout(math.max(80, right - left - 200))
        left = left + used + 12
    end
    for _, stat in ipairs(pane.stats) do stat:Hide() end
    local note, noteColor
    if solving then
        note, noteColor = T("solving", math.floor((S.state.progress or 0) * 100)), C.text
    elseif view then
        local counts = S.Counts()
        local items = {
            { T("statMust", view.constraints.met, view.constraints.total), C.ok },
            { T("statChanges", S.ChangeCount(view)), C.amber },
            { T("statStates", counts.locks, counts.musts), nil },
        }
        local sx = left
        for i, item in ipairs(items) do
            local stat = pane.stats[i]
            local w = SetStat(stat, item[1], item[2])
            if sx + w > right then break end
            stat:ClearAllPoints(); stat:SetPoint("LEFT", pane.head, "LEFT", sx, 0)
            stat:Show()
            sx = sx + w + 16
        end
        left = sx
        if S.state.stale then note, noteColor = T("stale"), C.amber
        elseif result.truncated then note, noteColor = T("truncated"), C.muted
        elseif #options == 1 then note, noteColor = T("noAlternatives"), C.muted
        elseif result.solutionsFound and (next(view.countResults or {}) or next(view.goalResults or {})) then
            note, noteColor = T("searchCandidates", result.solutionsFound), C.muted
        end
    elseif S.state.message then
        note, noteColor = S.state.message, C.muted
    elseif not result then
        note, noteColor = T("draftHint"), C.muted
    end
    pane.note:SetShown(note ~= nil)
    if note then
        pane.note:SetText(note); pane.note:SetTextColor(Color(noteColor))
        pane.note:ClearAllPoints(); pane.note:SetPoint("LEFT", pane.head, "LEFT", left, 0)
        pane.note:SetWidth(math.max(10, right - left))
    end
end

local function LayoutResult(page, x, y, width, height, compact)
    local S = Addon.Session
    local pane = page.result
    pane:ClearAllPoints(); pane:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
    pane:SetSize(width, height)
    local result = S.state.result
    local view = S.GetView()
    LayoutResultHead(page, width, view, compact)
    local bodyY, bodyH = W.PANE_HEAD_H, height - W.PANE_HEAD_H
    local infeasible = result and result.status == "infeasible"
    local failed = result and (result.status == "invalid" or result.status == "error")
    pane.grid:SetShown(not infeasible and not failed)
    pane.suggestions:SetShown(infeasible == true)
    pane.message:SetShown(failed == true)
    if infeasible then
        pane.suggestions:ClearAllPoints(); pane.suggestions:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -bodyY)
        Addon.Suggestions.Render(pane.suggestions, { plan = S.GetPlan(), result = result, width = width, height = bodyH })
        Addon.core.AccountView:UpdateColumnPager(pane.grid.legend, Addon.pageID, "rows", nil, pane.grid.pagerAnchor)
    elseif failed then
        local detail = result.error
        if result.status == "invalid" then
            local codes = {}
            for _, e in ipairs(result.errors or {}) do codes[#codes + 1] = e.code end
            detail = table.concat(codes, T("listJoin"))
            pane.message:SetText(T("invalidPlan", detail))
        else
            pane.message:SetText(T("solveError", tostring(detail)))
        end
        pane.message:ClearAllPoints(); pane.message:SetPoint("TOPLEFT", pane, "TOPLEFT", 12, -(bodyY + 12))
        pane.message:SetSize(width - 24, 60)
        Addon.core.AccountView:UpdateColumnPager(pane.grid.legend, Addon.pageID, "rows", nil, pane.grid.pagerAnchor)
    else
        pane.grid:ClearAllPoints(); pane.grid:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -bodyY)
        Addon.Grid.Render(pane.grid, { width = width, height = bodyH, compact = compact, plan = S.GetPlan(),
            view = view, pageID = Addon.pageID })
    end
end

-------------------------------------------------------------------------------
-- Refresh
-------------------------------------------------------------------------------

local function Geometry(context, page)
    local theme = Theme()
    local inset = theme.Geometry.mainInset
    local width = math.max(1, (tonumber(context.surfaceAvailableWidth) or page:GetWidth()) - inset * 2)
    local height = math.max(1, (tonumber(context.surfaceAvailableHeight) or page:GetHeight()) - inset * 2)
    return inset, width, height
end

local function RosterSignature(characters)
    local ids = {}
    for i, character in ipairs(characters or {}) do ids[i] = tostring(character.id) end
    return table.concat(ids, "\31")
end

local function RefreshPage(page, context)
    -- Core reuses this page frame for the entry hover (context.preview); the
    -- main blocks and the editor overlays stay hidden while it is shown.
    page.main:SetShown(not context.preview)
    if context.preview then
        for _, editor in ipairs({ Addon.CellEditor, Addon.ConditionEditor }) do
            if editor.frame then editor.frame:Hide() end
        end
        Addon.EntryHover.Render(page, context)
        return
    end
    if page.hover then page.hover:Hide() end
    local S = Addon.Session
    local signature = RosterSignature(context.characters)
    if not S.IsSolving() and (Addon.rosterDirty or signature ~= Page.rosterSignature or not S.GetPlan()) then
        S.RefreshRoster(context.characters)
        Page.rosterSignature, Addon.rosterDirty = signature, nil
    end
    local theme = Theme()
    local inset, width, height = Geometry(context, page)
    local compact = width < Page.COMPACT_BELOW
    local x, top = inset, inset
    if not TAB_KEYS[Page.tab] then Page.tab = "plan" end
    local y = LayoutHeader(page, x, top, width)
    local planTab = Page.tab == "plan"
    for _, frame in ipairs({ page.cond, page.result, page.detail }) do frame:SetShown(planTab) end
    page.saved:SetShown(Page.tab == "saved")
    local bottom = top + height
    if Page.tab == "saved" then
        page.saved:ClearAllPoints(); page.saved:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
        Addon.SavedList.Render(page.saved, width, math.max(1, bottom - y))
    end
    if not planTab then
        Addon.core.AccountView:UpdateColumnPager(page.result.grid.legend, Addon.pageID, "rows", nil, page.result.grid.pagerAnchor)
        Addon.ConditionEditor.Render(page)
        Addon.CellEditor.Render(page)
        return
    end
    local editorTop = y
    local gap = theme.Space.xs
    local budget = Page.Budget(bottom - y, width, compact)
    Page.layout = budget
    y = LayoutConditions(page, x, y, width, compact, budget.cond)
    LayoutResult(page, x, y, width, budget.resultHeight, compact)
    y = y + budget.resultHeight + gap
    page.detail:ClearAllPoints(); page.detail:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
    local S2 = Addon.Session
    Addon.Detail.Render(page.detail, { width = width, height = budget.detailHeight, plan = S2.GetPlan(), view = S2.GetView(),
        selected = S2.state.selected, mode = budget.detail,
        -- The peek overlay may cover the table up to its head, never the page header.
        peekMax = budget.detailHeight + budget.resultHeight - W.PANE_HEAD_H })
    Addon.ConditionEditor.Render(page, x, editorTop, width, math.max(200, bottom - editorTop))
    Addon.CellEditor.Render(page)
end

-- Result rows that fit a result pane of this height.
function Page.RowsFor(resultHeight)
    return math.max(0, math.floor((resultHeight - Page.RESULT_CHROME) / W.ROW_H + 0.0001))
end

-- Vertical budget below the header line. available: height for conditions,
-- result and detail (two block gaps included). The goal is every character
-- without a pager, so a stage is "enough" when it holds all of them: the
-- first such stage of Page.STAGES wins and nothing more is compressed.
-- When even the last stage cannot hold everyone, it is used and the Core
-- pager pages by the rows that fit, which are at least min(characters,
-- MIN_ROWS). When it cannot hold that minimum either, the result pane keeps
-- MIN_ROWS rows and scroll = true (Core scrolls the whole page through
-- GetSurfaceMetrics.minContentHeight). The stage only depends on the
-- height and the content, and never decreases as the height grows, so a
-- taller window restores the blocks in reverse order and nothing flips.
function Page.Budget(available, width, compact)
    local gap = Theme().Space.xs
    local count = #(Addon.Session.GetPlan().characters)
    local need = math.max(1, math.min(count, Page.MIN_ROWS))
    local all = math.max(1, count)
    local b
    for index in ipairs(Page.STAGES) do
        b = Page.StageLayout(index, available, width, compact)
        if b.rows >= all then return b end
    end
    if b.rows >= need then return b end
    b.resultHeight = Page.RESULT_CHROME + need * W.ROW_H
    b.rows, b.scroll = need, true
    b.contentHeight = b.condHeight + b.resultHeight + b.detailHeight + gap * 2
    return b
end

-- Heights of one compression stage for the available height.
function Page.StageLayout(index, available, width, compact)
    local gap = Theme().Space.xs
    local stage = Page.STAGES[index]
    local count = #(Addon.Session.GetPlan().characters)
    local cond = Page.ConditionsHeight(stage.cond, width, compact)
    local detail = Addon.Detail.HeightFor(stage.detail)
    local result = available - cond - detail - gap * 2
    return { stage = index, cond = stage.cond, detail = stage.detail, condHeight = cond, detailHeight = detail,
        resultHeight = result, rows = Page.RowsFor(result), need = math.max(1, math.min(count, Page.MIN_ROWS)),
        scroll = false }
end

-------------------------------------------------------------------------------
-- Registration
-------------------------------------------------------------------------------

function Addon.RegisterPage()
    local core, Hover = Addon.core, Addon.EntryHover
    return core.AccountView:RegisterPage(name, {
        id = Addon.pageID, title = T("title"), icon = Addon.ICON, defaultEnabled = true,
        -- Entry hover (EntryHover.lua): hover-only columns in settings.previewColumns.
        previewEnabled = true,
        GetHoverMetrics = Hover.GetHoverMetrics,
        fieldOrder = 1,
        GetPreviewFieldDefinitions = Hover.GetPreviewFieldDefinitions,
        GetPreviewFields = Hover.GetPreviewFields,
        SetPreviewFieldVisible = Hover.SetPreviewFieldVisible,
        ResetPreviewFields = Hover.ResetPreviewFields,
        settings = { title = T("title"), CreateSettingsPanel = function(parent, host) return Addon.Settings.CreatePanel(parent, host) end },
        Create = function(page) CreatePage(page) end,
        Refresh = RefreshPage,
        -- The page fills the surface and never asks for width. It asks for
        -- height only when the fully compressed blocks plus min(characters,
        -- MIN_ROWS) rows do not fit; Core then scrolls the whole page
        -- vertically. Independent of the current height, so no feedback loop.
        GetSurfaceMetrics = function()
            return { minContentWidth = 0, minContentHeight = Page.MinContentHeight() }
        end,
    })
end

-- Smallest plan-tab content (last stage, MIN_ROWS rows) with page insets.
function Page.MinContentHeight()
    local theme = Theme()
    if Page.tab ~= "plan" or not (Addon.Session and Addon.Session.GetPlan()) then return 0 end
    local count = #Addon.Session.GetPlan().characters
    local need = math.max(1, math.min(count, Page.MIN_ROWS))
    local last = Page.STAGES[#Page.STAGES]
    local header = theme.Size.action + theme.Space.xs
    return theme.Geometry.mainInset * 2 + header + Page.ConditionsHeight(last.cond, 0, true)
        + Addon.Detail.HeightFor(last.detail) + theme.Space.xs * 2 + Page.RESULT_CHROME + need * W.ROW_H
end
