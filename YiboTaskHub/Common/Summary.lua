-- Account summary page (redo plan §5.3, §7.2): the read-only TaskHub page
-- in Core's account window, page id "taskhub" (the id Core's AddonCatalog
-- already lists for sidebar discovery). Two views on one page:
--   全部角色  one row per character Core admits to the page, in "worth
--             logging in" order; needs progress, opportunity count and
--             the top item. Click -> hub panel 现在 filtered to that
--             character.
--   全部备忘  every note grouped by character (Core character order, then
--             notes without a character). Click -> hub panel 需求 with the
--             note highlighted.
-- Nothing is edited here; management stays in the hub panel.
--
-- "Worth logging in" score (decision recorded in redo plan §11):
--   score = 3 x (priority-1 opportunities)
--         + 1 x (priority-2 opportunities)
--         + 2 x (opportunities expiring within 24 hours)
-- priority-3 opportunities do not raise the score. Equal scores keep Core's
-- character order for the page (Core.CharacterOrder), so the player's own
-- ordering decides ties. An opportunity belongs to the character that can
-- act on it (`who`); one without doers belongs to the logged-in character.
local Addon = _G.YiboTaskHub
local Summary = {
    PAGE_ID = "taskhub",
    VIEWS = { "characters", "notes" },
    WEIGHTS = { high = 3, normal = 1, expiring = 2 },
    EXPIRING_WINDOW = 86400,
    view = "characters",
}
Addon.Summary = Summary

local function Core() return Addon.Core end
local function T(...) return Addon:T(...) end
local function ShortName(id) return Addon.HubFeed.ShortName(id) end

---------------------------------------------------------------------------
-- Model
---------------------------------------------------------------------------
-- Score(opportunities, now) -> score, high, normal, expiring
function Summary:Score(opportunities, now)
    local high, normal, expiring = 0, 0, 0
    for _, opportunity in ipairs(opportunities) do
        if opportunity.priority == 1 then high = high + 1
        elseif opportunity.priority == 2 then normal = normal + 1 end
        if opportunity.expiresAt and opportunity.expiresAt > now and opportunity.expiresAt - now <= self.EXPIRING_WINDOW then
            expiring = expiring + 1
        end
    end
    local w = self.WEIGHTS
    return high * w.high + normal * w.normal + expiring * w.expiring, high, normal, expiring
end

-- Top item: the most urgent opportunity (priority, then soonest expiry,
-- then the engine's stable order); else the first active need.
local function TopItem(opportunities, needs)
    local best
    for index, opportunity in ipairs(opportunities) do
        if not best then best = { opportunity = opportunity, index = index }
        else
            local current = best.opportunity
            local a, b = opportunity.expiresAt or math.huge, current.expiresAt or math.huge
            if opportunity.priority < current.priority or (opportunity.priority == current.priority and a < b) then
                best = { opportunity = opportunity, index = index }
            end
        end
    end
    if best then return best.opportunity.title, "opportunity" end
    for _, need in ipairs(needs) do if need.state == "active" then return need.title, "need" end end
end

-- CharacterRows(characters) -> sorted rows. characters: Core page context
-- (already admitted, filtered and ordered by Core).
function Summary:CharacterRows(characters)
    local opportunities = Addon.Opportunities:Collect()
    local now, rows = Addon:Now(), {}
    for position, character in ipairs(characters or {}) do
        local id = character.id
        local mine = {}
        for _, opportunity in ipairs(opportunities) do
            if Addon.HubPanel.ServesCharacter(opportunity, id) then mine[#mine + 1] = opportunity end
        end
        local needs = Addon.Needs:List({ characterID = id })
        local completed, active = 0, 0
        for _, need in ipairs(needs) do
            if need.state == "completed" then completed = completed + 1 elseif need.state == "active" then active = active + 1 end
        end
        local score, high, normal, expiring = self:Score(mine, now)
        local top = TopItem(mine, needs)
        rows[#rows + 1] = { characterID = id, name = ShortName(id), class = character.class, position = position,
            score = score, high = high, normal = normal, expiring = expiring, opportunities = #mine,
            needs = { total = #needs, completed = completed, active = active },
            notes = #Addon.Needs:ListNotes({ characterID = id, includeDone = false }), top = top }
    end
    table.sort(rows, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.position < b.position
    end)
    return rows
end

-- NoteGroups(characters) -> { { characterID?, title, notes } } in Core
-- character order, then notes without a character. Notes of characters the
-- page does not admit follow Core's admission and are not listed.
function Summary:NoteGroups(characters)
    local byCharacter, unassigned = {}, {}
    for _, note in ipairs(Addon.Needs:ListNotes()) do
        if note.characterID then
            byCharacter[note.characterID] = byCharacter[note.characterID] or {}
            table.insert(byCharacter[note.characterID], note)
        else
            unassigned[#unassigned + 1] = note
        end
    end
    local groups = {}
    for _, character in ipairs(characters or {}) do
        local notes = byCharacter[character.id]
        if notes then groups[#groups + 1] = { characterID = character.id, title = ShortName(character.id), notes = notes } end
    end
    if #unassigned > 0 then groups[#groups + 1] = { title = T("SUMMARY.UNASSIGNED"), notes = unassigned } end
    return groups
end

local function CharacterSub(row)
    local parts = { T("SUMMARY.NEEDS", row.needs.completed, row.needs.total), T("SUMMARY.OPPORTUNITIES", row.opportunities) }
    if row.high > 0 then parts[#parts + 1] = T("SUMMARY.HIGH", row.high) end
    if row.expiring > 0 then parts[#parts + 1] = T("SUMMARY.EXPIRING", row.expiring) end
    if row.notes > 0 then parts[#parts + 1] = T("SUMMARY.NOTES", row.notes) end
    parts[#parts + 1] = row.top and T("SUMMARY.TOP", row.top) or T("SUMMARY.NOTHING")
    return table.concat(parts, " · "), parts[1], table.concat(parts, " · ", 2, #parts - 1), parts[#parts]
end

-- BuildRows(view, characters) -> display rows:
--   { kind = "section"|"text"|"item", id, text, sub?, tone?, open() }
function Summary:BuildRows(view, characters)
    local rows = {}
    if view == "notes" then
        local groups = self:NoteGroups(characters)
        if #groups == 0 then rows[1] = { kind = "text", text = T("SUMMARY.NOTES_EMPTY") } end
        for _, group in ipairs(groups) do
            rows[#rows + 1] = { kind = "section", id = "group:" .. (group.characterID or "-"), text = group.title }
            for _, note in ipairs(group.notes) do
                rows[#rows + 1] = { kind = "item", id = "note:" .. note.id, text = note.text,
                    sub = note.done and T("SUMMARY.DONE") or nil, tone = note.done and "muted" or nil,
                    open = function() return Addon.HubPanel:LocateNote(note.id) end }
            end
        end
        return rows
    end
    local list = self:CharacterRows(characters)
    if #list == 0 then rows[1] = { kind = "text", text = T("SUMMARY.CHARACTERS_EMPTY") } end
    for _, row in ipairs(list) do
        local sub, progress, counts, action = CharacterSub(row)
        rows[#rows + 1] = { kind = "item", id = "character:" .. row.characterID, text = row.name, class = row.class,
            sub = sub, progress = progress, counts = counts, action = action,
            tone = row.score == 0 and "muted" or nil, score = row.score, model = row,
            open = function() return Addon.HubPanel:LocateCharacter(row.characterID) end }
    end
    return rows
end

-- Activates a row of the last render (row click; specs).
function Summary:Open(rowID)
    for _, row in ipairs(self.lastRows or {}) do
        if row.id == rowID and row.open then return row.open() end
    end
    return nil, "unknown-row"
end

function Summary:SelectView(view)
    local valid = false
    for _, id in ipairs(self.VIEWS) do if id == view then valid = true end end
    if not valid then return nil, "invalid-view" end
    self.view = view
    self:Changed()
    if self.parent and self.context then self:Refresh(self.parent, self.context) end
    return true
end

---------------------------------------------------------------------------
-- Rendering (Core theme, inside the account page frame)
---------------------------------------------------------------------------
function Summary:Create(parent)
    local Th = Core().UITheme
    local definitions = {}
    for _, id in ipairs(self.VIEWS) do definitions[#definitions + 1] = { id = id, title = T("SUMMARY.VIEW." .. id) } end
    parent.tabs = Th:CreateBusinessTabs(parent, definitions, function(id) Summary:SelectView(id) end)
    parent.hint = Th:CreateText(parent, Th.Font.assist, Th.Colors.muted, "LEFT")
    if Addon.target == "Forever" then
        parent.hint:SetWordWrap(true)
        parent.hint:SetNonSpaceWrap(true)
    end
    parent.hint:SetPoint("TOPLEFT", parent.tabs, "BOTTOMLEFT", 0, -Th.Space.xs)
    parent.hint:SetPoint("RIGHT", parent, "RIGHT", -Th.Geometry.mainInset, 0)
    local scroll = Th:CreateScrollFrame(parent)
    scroll:SetPoint("TOPLEFT", parent.hint, "BOTTOMLEFT", 0, -Th.Space.xs)
    scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -Th.Geometry.mainInset, Th.Geometry.mainInset)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    parent.scroll, parent.content, parent.pool = scroll, content, {}
    self.parent = parent
end

local function Widget(parent, index)
    local widget = parent.pool[index]
    if widget then return widget end
    local Th = Core().UITheme
    widget = CreateFrame("Button", nil, parent.content)
    widget.text = Th:CreateText(widget, Th.Font.body, Th.Colors.text, "LEFT")
    widget.sub = Th:CreateText(widget, Th.Font.assist, Th.Colors.muted, "LEFT")
    widget:SetScript("OnClick", function(control) if control.row and control.row.open then control.row.open() end end)
    parent.pool[index] = widget
    return widget
end

-- Share column stops across the entire roster, including rows below the fold.
local function CharacterLayout(Th, rows, width)
    if Addon.target ~= "Forever" or not rows[1] or not rows[1].model then return end
    local name, progress, counts, action = 0, 0, 0, 0
    for _, row in ipairs(rows) do
        name = math.max(name, Th:MeasureText(Th.Font.body, row.text))
        progress = math.max(progress, Th:MeasureText(Th.Font.body, row.progress))
        counts = math.max(counts, Th:MeasureText(Th.Font.assist, row.counts))
        action = math.max(action, Th:MeasureText(Th.Font.body, row.action))
    end
    local gap, pad = Th.Space.sm, Th.Space.xs
    local right = width - pad
    local middle = pad + name + gap
    local third = middle + progress + gap
    local last = third + counts + gap
    if last + math.min(action, Th.Font.body * 10) > right then third, last = nil, nil end
    if middle + progress > right then middle = pad end
    return { left = pad, middle = middle, third = third, last = last, right = right, gap = gap }
end

local function CharacterLine(widget, key, value, size, color, x, y, right)
    local label = widget[key]
    if not label then
        label = Core().UITheme:CreateText(widget, size, color, "LEFT")
        label:SetWordWrap(true)
        label:SetNonSpaceWrap(true)
        widget[key] = label
    end
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", widget, "TOPLEFT", x, -y)
    label:SetWidth(math.max(1, right - x))
    label:SetTextColor(unpack(color))
    label:SetText(value)
    label:Show()
    return y + math.ceil(label:GetStringHeight())
end

local function RenderCharacter(Th, widget, row, layout, index)
    if not widget.stripe then
        widget.stripe = widget:CreateTexture(nil, "BACKGROUND")
        widget.stripe:SetAllPoints()
        widget:SetScript("OnEnter", function(self) self.stripe:SetColorTexture(unpack(Th.Colors.toolbar)) end)
        widget:SetScript("OnLeave", function(self) self.stripe:SetColorTexture(unpack(Th:GetDataRowColor(index))) end)
    end
    widget.stripe:SetColorTexture(unpack(Th:GetDataRowColor(index)))
    widget.stripe:Show()
    local pad, gap = Th.Space.xxs, Th.Space.xxs
    local left, middle, last, right = layout.left, layout.middle, layout.last, layout.right
    local color = row.tone and Th.Colors[row.tone] or Th.Colors.text
    local nameColor = { Th:GetCharacterNameColor(row.class) }
    local nameEnd = CharacterLine(widget, "identity", row.text, Th.Font.body, nameColor, left, pad,
        middle == left and right or middle - layout.gap)
    local progressEnd = CharacterLine(widget, "progress", row.progress, Th.Font.body, color, middle,
        middle == left and nameEnd + gap or pad, layout.third and layout.third - layout.gap or right)
    local bottom = math.max(nameEnd, progressEnd)
    local actionColor = row.model.top and Th.Colors.text or Th.Colors.muted
    if last then
        bottom = math.max(bottom,
            CharacterLine(widget, "counts", row.counts, Th.Font.assist, Th.Colors.muted, layout.third, pad, last - layout.gap),
            CharacterLine(widget, "action", row.action, Th.Font.body, actionColor, last, pad, right))
    else
        bottom = CharacterLine(widget, "counts", row.counts, Th.Font.assist, Th.Colors.muted, left, bottom + gap, right)
        bottom = CharacterLine(widget, "action", row.action, Th.Font.body, actionColor, left, bottom + gap, right)
    end
    widget:EnableMouse(true)
    return math.max(Th.Size.standard, bottom + pad)
end

function Summary:Render(parent, rows)
    local Th = Core().UITheme
    local width = math.max(1, (parent.scroll:GetWidth() or 0) - Th.Space.xs)
    local layout = CharacterLayout(Th, rows, width)
    parent.content:SetWidth(width)
    for _, widget in ipairs(parent.pool) do widget:Hide() end
    local y = 0
    for index, row in ipairs(rows) do
        local widget = Widget(parent, index)
        widget.row = row
        widget.text:ClearAllPoints(); widget.sub:ClearAllPoints()
        widget.sub:SetText(""); widget.sub:Hide()
        local height = Th.Size.standard
        widget.text:SetShown(not layout)
        if not layout and widget.identity then
            widget.stripe:Hide()
            widget.identity:Hide(); widget.progress:Hide(); widget.counts:Hide(); widget.action:Hide()
        end
        if layout then
            height = RenderCharacter(Th, widget, row, layout, index)
        elseif row.kind == "section" then
            widget.text:SetFont(STANDARD_TEXT_FONT, Th.Font.section)
            widget.text:SetTextColor(unpack(Th.Colors.muted))
            widget.text:SetPoint("LEFT", widget, "LEFT", 0, 0)
            widget:EnableMouse(false)
        elseif row.kind == "text" then
            widget.text:SetFont(STANDARD_TEXT_FONT, Th.Font.assist)
            widget.text:SetTextColor(unpack(Th.Colors.muted))
            widget.text:SetPoint("LEFT", widget, "LEFT", 0, 0)
            widget:EnableMouse(false)
        else
            local color = row.tone and Th.Colors[row.tone] or Th.Colors.text
            widget.text:SetFont(STANDARD_TEXT_FONT, Th.Font.body)
            widget.text:SetTextColor(unpack(color))
            widget.text:SetPoint("TOPLEFT", widget, "TOPLEFT", Th.Space.sm, -2)
            widget.text:SetPoint("RIGHT", widget, "RIGHT", -Th.Space.sm, 0)
            if row.sub then
                widget.sub:SetPoint("TOPLEFT", widget.text, "BOTTOMLEFT", 0, -2)
                widget.sub:SetPoint("RIGHT", widget, "RIGHT", -Th.Space.sm, 0)
                widget.sub:SetText(row.sub); widget.sub:Show()
                height = Th.Size.double
            end
            widget:EnableMouse(true)
        end
        widget.text:SetText(row.text)
        if Addon.target == "Forever" and not layout then
            local inset = row.kind == "item" and Th.Space.sm or 0
            for _, label in ipairs({ widget.text, widget.sub }) do
                label:SetWordWrap(true)
                label:SetNonSpaceWrap(true)
                label:SetWidth(math.max(1, width - inset * 2))
            end
            local lines = widget.text:GetStringHeight() + (row.sub and widget.sub:GetStringHeight() + 2 or 0)
            height = math.max(height, math.ceil(lines) + Th.Space.xxs)
        end
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", parent.content, "TOPLEFT", 0, -y)
        widget:SetPoint("RIGHT", parent.content, "RIGHT", 0, 0)
        widget:SetHeight(height)
        widget:Show()
        y = y + height + Th.Space.xxs
    end
    parent.content:SetHeight(math.max(1, y))
    if parent.scroll.UpdateScrollbar then pcall(parent.scroll.UpdateScrollbar, parent.scroll) end
end

function Summary:Refresh(parent, context)
    self.parent, self.context = parent, context
    parent.tabs:SetActive(self.view)
    parent.hint:SetText(T(self.view == "notes" and "SUMMARY.HINT_NOTES" or "SUMMARY.HINT_CHARACTERS"))
    local rows = self:BuildRows(self.view, context and context.characters or {})
    self.lastRows = rows
    self:Render(parent, rows)
end

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------
function Summary:Changed()
    local view = Core() and Core().AccountView
    if self.page and view and view.NotifyPageChanged then view:NotifyPageChanged(self.PAGE_ID) end
end

-- Standalone entry for the page (AGENTS.md 统一入口: every addon with an
-- account page registers one; all three channels off until the player opts
-- in under 设置 › 页面与入口). Optional: an older Core without
-- account-entry:2 keeps the page reachable from the sidebar only.
Summary.ENTRY_ID = "yth"
Summary.ICON = "Interface\\AddOns\\YiboTaskHub\\Media\\YiboTaskHubIcon"

function Summary:RegisterEntry()
    if self.entry then return true end
    local core = Core()
    local entryAPI = core and core.Entry
    if not (self.page and type(core.HasCapability) == "function" and core:HasCapability("account-entry", 2)
        and entryAPI and type(entryAPI.RegisterBusinessEntry) == "function") then
        return nil, "account-entry-unavailable"
    end
    local entry, err = entryAPI:RegisterBusinessEntry(Addon.NAME, {
        id = self.ENTRY_ID, brokerName = Addon.NAME, pageID = self.PAGE_ID,
        text = T("HUB.TITLE"), icon = self.ICON,
        defaultChannels = { minimap = false, broker = false, builtinBar = false },
    })
    if not entry then return nil, err end
    self.entry = entry
    return true
end

function Summary:Register()
    if self.page then
        if not self.entry then self:RegisterEntry() end
        return true
    end
    local view = Core().AccountView
    if not (view and type(view.RegisterPage) == "function") then return nil, "account-view-unavailable" end
    local page, err = view:RegisterPage(Addon.NAME, {
        id = self.PAGE_ID, title = T("HUB.TITLE"), icon = "Interface\\AddOns\\YiboTaskHub\\Media\\YiboTaskHubIcon-128",
        defaultEnabled = true, previewEnabled = false,
        settings = {
            CreateSettingsPanel = function(parent, host) return Addon.Settings:CreatePanel(parent, host) end,
        },
        Create = function(parent) Summary:Create(parent) end,
        Refresh = function(parent, context) Summary:Refresh(parent, context) end,
        GetSummary = function(characters) return T("SUMMARY.COUNT", #(characters or {}), #Addon.Needs:ListNotes()) end,
    })
    if not page then return nil, err end
    self.page = page
    local changed = function() Summary:Changed() end
    Addon.Needs:Subscribe(changed)
    Addon.Opportunities:Subscribe(changed)
    local entered, entryErr = self:RegisterEntry()
    if not entered and entryErr ~= "account-entry-unavailable" then Addon:Print(T("ERROR.ENTRY", tostring(entryErr))) end
    return true
end
