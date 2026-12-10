local _, Addon = ...
-- Detail area: reasons of the selected character and the handoff order.
-- Wide surfaces show two panes side by side; narrow ones merge them into
-- tabs (Core business tabs) sharing one pane.
local Model, W = Addon.Model, Addon.Widgets
local Detail = {}
Addon.Detail = Detail

local function T(key, ...) return Addon:T(key, ...) end
local function Theme() return Addon.core.UITheme end
local Color = W.Color

Detail.HEIGHT = 170
Detail.TWO_PANES_FROM = 980

local function CreatePane(parent)
    local theme = Theme()
    local pane = W.Panel(parent)
    pane.head = CreateFrame("Frame", nil, pane)
    pane.head:SetHeight(W.PANE_HEAD_H)
    pane.head:SetPoint("TOPLEFT"); pane.head:SetPoint("TOPRIGHT")
    pane.head.rule = theme:CreatePixelRule(pane.head, "horizontal", { color = theme.Colors.lineSoft })
    pane.head.rule:SetPoint("BOTTOMLEFT"); pane.head.rule:SetPoint("BOTTOMRIGHT")
    pane.title = W.Text(pane.head, theme.Font.body)
    pane.title:SetPoint("LEFT", 12, 0)
    pane.meta = W.Text(pane.head, theme.Font.assist, theme.Colors.muted)
    pane.lines = W.Pool(pane, function(owner)
        local line = CreateFrame("Frame", nil, owner)
        line:SetHeight(26)
        line.key = W.Text(line, theme.Font.assist, theme.Colors.muted)
        line.text = W.Text(line, theme.Font.assist)
        line.side = W.Text(line, theme.Font.meta, theme.Colors.muted, "RIGHT")
        line.number = W.Panel(line, W.Colors().bg, W.Colors().accent)
        line.number:SetSize(20, 20)
        line.number.label = W.Text(line.number, theme.Font.meta, theme.Colors.accent, "CENTER")
        line.number.label:SetAllPoints()
        line.rule = theme:CreatePixelRule(line, "horizontal", { color = theme.Colors.lineSoft })
        line.rule:SetPoint("BOTTOMLEFT"); line.rule:SetPoint("BOTTOMRIGHT")
        return line
    end)
    pane.empty = W.Text(pane, theme.Font.assist, theme.Colors.muted)
    return pane
end

function Detail.Create(parent)
    local detail = CreateFrame("Frame", nil, parent)
    detail.reasons = CreatePane(detail)
    detail.handoff = CreatePane(detail)
    detail.tabs = Theme():CreateBusinessTabs(detail.reasons.head, {
        { id = "reasons", title = T("detailReasons"), width = 90 },
        { id = "handoff", title = T("detailHandoff"), width = 90 },
    }, function(id)
        Detail.tab = id
        Addon.Notify()
    end)
    Detail.tab = Detail.tab or "reasons"
    return detail
end

local function FieldOrder()
    local list = { "race", "class", "build" }
    for _, field in ipairs(Model.ProfFields(Addon.professionSlots)) do list[#list + 1] = field end
    return list
end

local function ReasonLines(plan, view, key)
    local lines = {}
    local byField = view and key and view.reasons[key]
    if not byField then return lines end
    local row = view.characters[key]
    for _, field in ipairs(FieldOrder()) do
        for _, reason in ipairs(byField[field] or {}) do
            lines[#lines + 1] = { key = Addon.Format.Value(field, row and row[field]), text = Addon.Format.Reason(plan, reason),
                side = Addon.Format.Source(reason.source) }
        end
    end
    -- Changes away from the current state also get a line (e.g. "放弃采矿").
    for _, change in ipairs(view.changes or {}) do
        if change.char == key and change.from and (change.cost or 0) > 0 and Model.IsProfField(change.field or "") and not change.to then
            lines[#lines + 1] = { key = Addon.Format.Node(change.from), text = T("step_drop", Addon.Format.CharacterPlain(plan, key),
                Addon.Format.Node(change.from)), side = "" }
        end
    end
    return lines
end

local function FillPane(pane, items, width, height, numbered, emptyText)
    local theme = Theme()
    pane.lines:Begin()
    local top = W.PANE_HEAD_H + 4
    local capacity = math.max(0, math.floor((height - top - 4) / 26))
    pane.empty:SetShown(#items == 0)
    if #items == 0 then
        pane.empty:SetText(emptyText)
        pane.empty:ClearAllPoints(); pane.empty:SetPoint("TOPLEFT", pane, "TOPLEFT", 12, -(top + 4))
        pane.empty:SetWidth(width - 24)
        return
    end
    local keyWidth = numbered and 24 or 96
    for i, item in ipairs(items) do
        if i > capacity then break end
        local line = pane.lines:Take()
        line:ClearAllPoints(); line:SetPoint("TOPLEFT", pane, "TOPLEFT", 12, -(top + (i - 1) * 26)); line:SetWidth(width - 24)
        line.number:SetShown(numbered); line.key:SetShown(not numbered)
        if numbered then
            line.number:ClearAllPoints(); line.number:SetPoint("LEFT", line, "LEFT", 0, 0)
            line.number.label:SetText(tostring(i))
        else
            line.key:SetText(item.key or "")
            line.key:ClearAllPoints(); line.key:SetPoint("LEFT", line, "LEFT", 0, 0); line.key:SetWidth(keyWidth - 6)
        end
        local sideWidth = item.side and item.side ~= "" and (W.Measure(theme.Font.meta, item.side) + 4) or 0
        line.side:SetText(item.side or "")
        line.side:ClearAllPoints(); line.side:SetPoint("RIGHT", line, "RIGHT", 0, 0); line.side:SetWidth(sideWidth)
        line.text:SetText(item.text)
        line.text:ClearAllPoints(); line.text:SetPoint("LEFT", line, "LEFT", keyWidth + 4, 0)
        line.text:SetWidth(math.max(20, width - 24 - keyWidth - 4 - sideWidth - 8))
    end
end

local function HandoffItems(plan, view)
    local items = {}
    for _, step in ipairs(view and view.handoff or {}) do
        items[#items + 1] = { text = Addon.Format.Step(plan, step), side = Addon.Format.StepAfter(step) or "" }
    end
    return items
end

-- opts: { width, height, plan, view, selected }
function Detail.Render(detail, opts)
    local theme = Theme()
    local width, height, plan, view = opts.width, opts.height, opts.plan, opts.view
    detail:SetSize(width, height)
    local two = width >= Detail.TWO_PANES_FROM
    local selectedName = opts.selected and Model.GetCharacter(plan, opts.selected) and Addon.Format.CharacterPlain(plan, opts.selected)
    local reasonItems = ReasonLines(plan, view, opts.selected)
    local steps = HandoffItems(plan, view)
    local changeCount = Addon.Session.ChangeCount(view)
    local reasonsEmpty = not view and T("noResultDetail") or (selectedName and T("noReasons") or T("noSelection"))
    local handoffEmpty = not view and T("noResultDetail") or T("noHandoff")
    local reasons, handoff = detail.reasons, detail.handoff
    if two then
        local gap = theme.Space.xs
        local half = math.floor((width - gap) / 2)
        detail.tabs:Hide()
        reasons:ClearAllPoints(); reasons:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, 0); reasons:SetSize(half, height)
        handoff:ClearAllPoints(); handoff:SetPoint("TOPLEFT", detail, "TOPLEFT", half + gap, 0); handoff:SetSize(width - half - gap, height)
        handoff:Show()
        reasons.title:Show(); reasons.title:SetText(T("detailReasons"))
        reasons.title:SetWidth(W.Measure(theme.Font.body, T("detailReasons")))
        reasons.meta:SetText(selectedName or "")
        reasons.meta:ClearAllPoints(); reasons.meta:SetPoint("LEFT", reasons.title, "RIGHT", 10, 0)
        reasons.meta:SetWidth(math.max(10, half - reasons.title:GetWidth() - 40))
        FillPane(reasons, reasonItems, half, height, false, reasonsEmpty)
        handoff.title:SetText(T("detailHandoff"))
        handoff.title:SetWidth(W.Measure(theme.Font.body, T("detailHandoff")))
        handoff.meta:SetText(view and T("handoffMeta", changeCount, #steps) or "")
        handoff.meta:ClearAllPoints(); handoff.meta:SetPoint("LEFT", handoff.title, "RIGHT", 10, 0)
        handoff.meta:SetWidth(math.max(10, width - half - gap - handoff.title:GetWidth() - 40))
        FillPane(handoff, steps, width - half - gap, height, true, handoffEmpty)
        return
    end
    -- Narrow: one pane with Core business tabs in its header.
    handoff:Hide()
    reasons:ClearAllPoints(); reasons:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, 0); reasons:SetSize(width, height)
    reasons.title:Hide()
    local tab = Detail.tab or "reasons"
    detail.tabs.buttons.handoff:SetText(T("handoffTab", #steps))
    local w1 = math.max(90, W.Measure(theme.Font.body, T("detailReasons")) + theme.Space.md * 2)
    local w2 = math.max(90, W.Measure(theme.Font.body, T("handoffTab", #steps)) + theme.Space.md * 2)
    detail.tabs.buttons.reasons:SetWidth(w1)
    detail.tabs.buttons.handoff:ClearAllPoints(); detail.tabs.buttons.handoff:SetPoint("TOPLEFT", w1, 0)
    detail.tabs.buttons.handoff:SetWidth(w2)
    detail.tabs:ClearAllPoints(); detail.tabs:SetPoint("TOPLEFT", reasons.head, "TOPLEFT", 1, -1)
    detail.tabs:SetSize(w1 + w2, W.PANE_HEAD_H - 2)
    for _, button in pairs(detail.tabs.buttons) do button:SetHeight(W.PANE_HEAD_H - 2) end
    detail.tabs:SetActive(tab)
    detail.tabs:Show()
    reasons.meta:SetText(tab == "reasons" and (selectedName or "") or (view and T("handoffMeta", changeCount, #steps) or ""))
    reasons.meta:ClearAllPoints(); reasons.meta:SetPoint("LEFT", reasons.head, "LEFT", w1 + w2 + 12, 0)
    reasons.meta:SetWidth(math.max(10, width - w1 - w2 - 24))
    if tab == "reasons" then FillPane(reasons, reasonItems, width, height, false, reasonsEmpty)
    else FillPane(reasons, steps, width, height, true, handoffEmpty) end
end
