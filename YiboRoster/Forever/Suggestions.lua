local _, Addon = ...
-- Infeasible state: conflict summary and suggestion cards (checkbox, "accept
-- only this", combo cards accepted as a whole, mutually exclusive cards
-- greyed with the reason) and the footer "n selected · about m plans" with
-- "accept selected and regenerate".
local W = Addon.Widgets
local Suggestions = {}
Addon.Suggestions = Suggestions

local function T(key, ...) return Addon:T(key, ...) end
local function Theme() return Addon.core.UITheme end
local Color = W.Color

local CARD_GAP = 6

local function CreateCard(parent)
    local theme = Theme()
    local card = W.Panel(parent, W.Colors().row, W.Colors().soft)
    card.check = theme:CreateCheckbox(card, "")
    card.check:SetPoint("TOPLEFT", 10, -6)
    card.title = W.Text(card, theme.Font.body)
    card.detail = W.Text(card, theme.Font.assist, theme.Colors.muted)
    card.detail:SetWordWrap(true)
    card.estimate = W.Text(card, theme.Font.meta, theme.Colors.muted)
    card.reason = W.Text(card, theme.Font.meta, W.Colors().amber)
    card.only = W.Button(card, T("onlyThis"))
    card.only:SetHeight(theme.Size.compact)
    return card
end

function Suggestions.Create(parent)
    local theme = Theme()
    local view = CreateFrame("Frame", nil, parent)
    view.title = W.Text(view, theme.Font.body, W.Colors().red)
    view.conflicts = W.Text(view, theme.Font.assist, theme.Colors.muted)
    view.conflicts:SetWordWrap(true)
    view.scroll = theme:CreateScrollFrame(view)
    view.list = CreateFrame("Frame", nil, view.scroll)
    view.scroll:SetScrollChild(view.list)
    view.cards = W.Pool(view.list, CreateCard)
    view.footer = CreateFrame("Frame", nil, view)
    view.footer.rule = theme:CreatePixelRule(view.footer, "horizontal", { color = theme.Colors.lineSoft })
    view.footer.rule:SetPoint("TOPLEFT"); view.footer.rule:SetPoint("TOPRIGHT")
    view.footer.text = W.Text(view.footer, theme.Font.assist, theme.Colors.muted)
    view.footer.accept = W.Button(view.footer, T("acceptSelected"), "primary")
    view.empty = W.Text(view, theme.Font.assist, theme.Colors.muted)
    view.empty:SetWordWrap(true)
    return view
end

local function ConflictText(plan, result)
    local parts, seen = {}, {}
    for _, ref in ipairs(result.conflicts or {}) do
        local text = Addon.Format.Ref(plan, ref)
        if not seen[text] then
            seen[text] = true
            parts[#parts + 1] = text
        end
        if #parts >= 4 then break end
    end
    return #parts > 0 and T("conflictsTitle", table.concat(parts, T("listJoin"))) or nil
end

-- Lines of wrapped text in a given width (Theme measurement, assist font).
local function Lines(text, width)
    return math.max(1, math.ceil(W.Measure(Theme().Font.assist, text) / math.max(1, width)))
end

function Suggestions.Render(view, opts)
    local theme, C, S = Theme(), W.Colors(), Addon.Session
    local plan, result = opts.plan, opts.result
    local width, height = opts.width, opts.height
    view:SetSize(width, height)
    local busy = S.IsSolving()
    view.title:SetText(T(result.searchLimited and "searchNoResult" or "infeasibleTitle"))
    view.title:ClearAllPoints(); view.title:SetPoint("TOPLEFT", view, "TOPLEFT", 12, -8); view.title:SetWidth(width - 24)
    local y = 34
    local conflicts = ConflictText(plan, result)
    if result.truncated then conflicts = (conflicts and (conflicts .. "  ") or "") .. T("truncatedDiag") end
    view.conflicts:SetShown(conflicts ~= nil)
    if conflicts then
        local lines = Lines(conflicts, width - 24)
        view.conflicts:SetText(conflicts)
        view.conflicts:ClearAllPoints(); view.conflicts:SetPoint("TOPLEFT", view, "TOPLEFT", 12, -y)
        view.conflicts:SetSize(width - 24, lines * 18)
        y = y + lines * 18 + 6
    end
    local list = S.GetSuggestions()
    local footerH = 40
    view.empty:SetShown(#list == 0)
    view.footer:SetShown(#list > 0)
    view.scroll:SetShown(#list > 0)
    if #list == 0 then
        view.empty:SetText(T("noSuggestions"))
        view.empty:ClearAllPoints(); view.empty:SetPoint("TOPLEFT", view, "TOPLEFT", 12, -y)
        view.empty:SetSize(width - 24, 40)
        return
    end
    view.scroll:ClearAllPoints()
    view.scroll:SetPoint("TOPLEFT", view, "TOPLEFT", 8, -y)
    view.scroll:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -20, footerH)
    local listWidth = width - 28
    view.list:SetWidth(listWidth)
    view.cards:Begin()
    local cy = 0
    for i, s in ipairs(list) do
        local card = view.cards:Take()
        local title, details = Addon.Format.Suggestion(plan, s)
        local selected = S.state.sugSelected[i] == true
        local blocked = not selected and S.IsSuggestionBlocked(i)
        local textX = 36
        local onlyWidth = W.FitButton(card.only, T("onlyThis"))
        local textWidth = listWidth - textX - onlyWidth - 20
        card.title:SetText(title)
        card.title:SetTextColor(Color(blocked and C.muted or C.text))
        card.title:ClearAllPoints(); card.title:SetPoint("TOPLEFT", card, "TOPLEFT", textX, -8); card.title:SetWidth(textWidth)
        local detail = table.concat(details, "\n")
        local detailLines = 0
        for _, line in ipairs(details) do detailLines = detailLines + Lines(line, textWidth) end
        card.detail:SetText(detail)
        card.detail:SetShown(#details > 0)
        card.detail:ClearAllPoints(); card.detail:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -2)
        card.detail:SetSize(textWidth, detailLines * 18)
        local estimate = Addon.Format.Estimate(s)
        card.estimate:SetText(estimate)
        card.estimate:ClearAllPoints()
        card.estimate:SetPoint("TOPLEFT", card, "TOPLEFT", textX, -(8 + 22 + detailLines * 18 + 2))
        card.estimate:SetWidth(textWidth)
        card.reason:SetShown(blocked)
        card.reason:SetText(T("sugExclusive"))
        card.reason:ClearAllPoints(); card.reason:SetPoint("LEFT", card.estimate, "LEFT", W.Measure(theme.Font.meta, estimate) + 12, 0)
        card.reason:SetWidth(W.Measure(theme.Font.meta, T("sugExclusive")))
        local cardHeight = 8 + 22 + detailLines * 18 + 18 + 10
        card:ClearAllPoints(); card:SetPoint("TOPLEFT", view.list, "TOPLEFT", 0, -cy)
        card:SetSize(listWidth, cardHeight)
        card:SetBackdropBorderColor(Color(selected and C.accent or C.soft))
        card.check:SetWidth(20)
        card.check:SetChecked(selected)
        card.check:SetEnabled(not blocked and not busy)
        card.check:SetScript("OnClick", function() S.ToggleSuggestion(i) end)
        card.only:ClearAllPoints(); card.only:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -6)
        W.SetEnabled(card.only, not busy)
        card.only:SetScript("OnClick", function() S.AcceptSuggestions({ i }) end)
        cy = cy + cardHeight + CARD_GAP
    end
    view.list:SetHeight(math.max(1, cy))
    view.scroll:SetContentHeight(cy)
    -- Footer
    view.footer:ClearAllPoints()
    view.footer:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, 0)
    view.footer:SetSize(width, footerH)
    local count, plans = S.SelectionEstimate()
    view.footer.text:SetText(T("sugFooter", count, plans))
    view.footer.text:ClearAllPoints(); view.footer.text:SetPoint("LEFT", view.footer, "LEFT", 12, 0)
    local acceptWidth = W.FitButton(view.footer.accept, T("acceptSelected"))
    view.footer.text:SetWidth(math.max(40, width - acceptWidth - 36))
    view.footer.accept:ClearAllPoints(); view.footer.accept:SetPoint("RIGHT", view.footer, "RIGHT", -10, 0)
    W.SetEnabled(view.footer.accept, count > 0 and not busy)
    view.footer.accept:SetScript("OnClick", function() S.AcceptSelected() end)
end
