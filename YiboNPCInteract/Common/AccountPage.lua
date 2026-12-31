local YQB = _G.YNI
if not (_G.YiboCore and _G.YiboCore.UITheme) then return end
local Core = _G.YiboCore
local Theme = _G.YiboCore.UITheme

local Page = {}
YQB.AccountPage = Page

local ROW_H, GROUP_H, STATUS_HIT = Theme.Table.rowHeight, Theme.Table.groupHeight, 20
local COLORS = Theme.Colors

-- 「全局屏蔽」/「Block (all)」 is measured with Core so the header never clips
-- in either language; 36 stays the floor for the checkbox cell.
local function GlobalWidth()
    return math.max(36, Theme:MeasureText(Theme.Font.assist, YQB.T("PAGE.GLOBAL")) + Theme.Table.cellPadding * 2)
end

local function Text(parent, template, color, size)
    local font = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormalSmall")
    Theme:ApplyTextStyle(font, size or (template == "GameFontNormalLarge" and Theme.Font.title or Theme.Font.assist))
    font:SetJustifyH("LEFT")
    font:SetJustifyV("MIDDLE")
    if color then font:SetTextColor(color[1], color[2], color[3]) end
    return font
end

local function Button(parent, label, width, kind)
    return Theme:CreateButton(parent, width or 84, label, kind or "secondary")
end

local function Check(parent, label)
    return Theme:CreateCheckbox(parent, label)
end

local function HideTooltip()
    if not GameTooltip then return end
    GameTooltip:Hide()
    if GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
end

local function StatusCheck(parent)
    local check = Check(parent, "")
    check:SetSize(STATUS_HIT, STATUS_HIT)
    check.box:ClearAllPoints(); check.box:SetPoint("CENTER")
    check.label:Hide()
    check.mark:SetVertexColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
    -- Matrix states use red/teal semantics; the generic green hover outline
    -- would otherwise make a blocked state look briefly unblocked.
    check.disableHoverAccent = true
    -- The cell explains what checking it does (who stops taking the quest).
    check:HookScript("OnEnter", function(self)
        if self.tooltipTitle then Theme:ShowTooltip(self, self.tooltipTitle, { self.tooltipText }) end
    end)
    check:HookScript("OnLeave", HideTooltip)
    return check
end

local function CharacterDisplayName(characterID)
    local character = Core.Characters:Get(characterID, { identityOnly = true })
    if not character then return "?" end
    return Core.Characters:FormatName(character, { nameMode = "short" }) or character.name or "?"
end

local function DB()
    return YQB.GetDatabase()
end

local function IsGroupExpanded(groupKey)
    local settings = DB().settings or {}
    settings.groupExpanded = settings.groupExpanded or { blocked = true, current = true }
    return settings.groupExpanded[groupKey] ~= false
end

local function SetGroupExpanded(instance, groupKey, expanded)
    local db = DB()
    db.settings = db.settings or {}
    db.settings.groupExpanded = db.settings.groupExpanded or { blocked = true, current = true }
    db.settings.groupExpanded[groupKey] = expanded == true
    YQB.PersistDB()
    if instance.context and instance.context.preview and Core.Entry and Core.Entry.SuppressPreviewClose then
        Core.Entry:SuppressPreviewClose(0.75)
    end
    if instance.context then
        instance.context:Refresh()
        -- Re-measure once the scroll child has received the new row count.
        -- The first refresh updates the matrix immediately; the next frame
        -- lets Core's measured-height pass shrink or grow the outer shell too.
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if instance:IsShown() and instance.context then instance.context:Refresh() end
            end)
        end
    end
end

local function ClassColor(characterID)
    local character = _G.YiboCore.Characters:Get(characterID, { identityOnly = true })
    local class = character and character.class
    return class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or COLORS.text
end

local function IsAllRealms(context)
    return context and context.scope == "all"
end

local function ScopeControlsWidth(context)
    return 40 + (#(context and context.scopeDefinition and context.scopeDefinition.values or {}) * 96)
end

-- The task column is 250px.  At narrow windows (Core minimum width, English
-- 「Block (all)」 header) it yields width, down to its own header, so the
-- global column and at least one character column stay fully visible.
-- Truncated quest names remain readable in the cell tooltips.
local TASK_WIDTH = 250
local function TaskWidth(availableWidth, showGlobal, firstColumnWidth)
    local floor = Theme:MeasureText(Theme.Font.assist, YQB.T("PAGE.QUEST")) + Theme.Table.cellPadding * 2 + 12
    local fit = math.floor(availableWidth - (showGlobal and GlobalWidth() or 0) - (firstColumnWidth or 0))
    return math.max(math.min(TASK_WIDTH, floor), math.min(TASK_WIDTH, fit))
end

-- Footer (2026-12-02, user feedback): the page has no top toolbar row any
-- more.  The single bottom bar carries, left to right,
--   任务 ID [input] [+ 当前角色] [+ 全局] ........ [日常] [普通] [隐藏已完成]
-- with the view filters right-aligned at its right end.  Function switches
-- live in the settings workbench; pause is the title-bar button.
-- Fitting (Core MeasureText): the ID input yields width first (108 → 48);
-- only if the filters still do not fit beside the add buttons does the
-- filter group wrap, intact and right-aligned, onto a second footer row.
-- The Mists-only 放弃 button follows the same rule, left of the filters.
-- If the left group still overflows, 「任务 ID」 becomes the input placeholder.
local VIEW_FILTERS = { "PAGE.DAILY", "PAGE.NORMAL", "PAGE.HIDE_COMPLETE" }
local INPUT_MAX, INPUT_MIN = 108, 48
local LABEL_GAP, INPUT_GAP, BUTTON_GAP = 6, 8, 6

local function MainControls(width)
    local pad, gap, groupGap, height = Theme.Space.xs, Theme.Space.xxs, Theme.Space.sm, Theme.Size.standard
    local available = math.max(1, width - pad * 2)
    local filters, filtersWidth = {}, 0
    for index, key in ipairs(VIEW_FILTERS) do
        filters[index] = Theme:MeasureText(Theme.Font.body, YQB.T(key)) + 26
        filtersWidth = filtersWidth + filters[index] + (index > 1 and gap or 0)
    end
    if filtersWidth > available then
        -- Pathological width: share the row evenly; labels truncate.
        local each = math.floor((available - gap * (#filters - 1)) / #filters)
        for index in ipairs(filters) do filters[index] = each end
        filtersWidth = each * #filters + gap * (#filters - 1)
    end
    local labelWidth = Theme:MeasureText(Theme.Font.assist, YQB.T("PAGE.QUEST_ID"))
    local addWidths = {
        math.max(86, Theme:MeasureText(Theme.Font.body, YQB.T("PAGE.ADD_CURRENT")) + 14),
        math.max(62, Theme:MeasureText(Theme.Font.body, YQB.T("PAGE.ADD_GLOBAL")) + 14),
    }
    -- Last resort: when even the minimum input does not fit beside its label
    -- and the add buttons, the label moves into the input's placeholder.
    local showLabel = labelWidth + LABEL_GAP + INPUT_MIN + INPUT_GAP + addWidths[1] + BUTTON_GAP + addWidths[2] <= available
    if not showLabel then labelWidth = 0 end
    local leftFixed = (showLabel and (labelWidth + LABEL_GAP) or 0) + INPUT_GAP + addWidths[1] + BUTTON_GAP + addWidths[2]
    local abandonWidth = 0
    if YQB.AbandonRejectedQuestsInLog then
        abandonWidth = math.min(available, math.max(174, Theme:MeasureText(Theme.Font.body, YQB.T("PAGE.ABANDON")) + 14,
            Theme:MeasureText(Theme.Font.body, YQB.T("PAGE.PAUSED_ABANDON")) + 14))
    end
    -- Input: as wide as the row allows next to the filters, within 48–108.
    local inputWidth = math.min(INPUT_MAX, math.max(INPUT_MIN, available - leftFixed - groupGap - filtersWidth))
    if leftFixed + inputWidth + groupGap + filtersWidth > available then
        -- Filters wrap; the input gets its natural width back if it fits.
        inputWidth = math.min(INPUT_MAX, math.max(INPUT_MIN, available - leftFixed))
    end
    local leftWidth = leftFixed + inputWidth
    -- Right-aligned groups, placed from the right end: filters, then 放弃.
    -- `right` is the group's distance from the footer's right edge.
    local row, used, capacity = 1, 0, available - leftWidth - groupGap
    local function Place(size)
        if used + size > capacity then row, used, capacity = row + 1, 0, available end
        local placed = { row = row, right = pad + used }
        used = used + size + groupGap
        return placed
    end
    local filterGroup = Place(filtersWidth)
    local abandon = abandonWidth > 0 and Place(abandonWidth) or nil
    local rowStep = height + Theme.Space.xs
    local function Y(placed) return (placed.row - 1) * rowStep end
    local positions, right = {}, filterGroup.right
    for index = #filters, 1, -1 do
        positions[index] = { right = right, y = Y(filterGroup), width = filters[index] }
        right = right + filters[index] + gap
    end
    return {
        filters = positions, filtersWidth = filtersWidth, filterRow = filterGroup.row,
        input = inputWidth, add = addWidths, label = labelWidth, showLabel = showLabel, leftWidth = leftWidth,
        abandon = abandon and { width = abandonWidth, right = abandon.right, y = Y(abandon) } or nil,
        rows = row, height = row * height + (row - 1) * Theme.Space.xs, available = available,
    }
end
YQB.FooterLayout = MainControls

local function ClearRows(instance)
    for _, row in ipairs(instance.rows) do row:Hide() end
    instance.ruleCount = 0
    instance.rowCount = 0
    instance.dataRowCount = 0
end

local function Row(instance)
    instance.rowCount = instance.rowCount + 1
    local index = instance.rowCount
    local row = instance.rows[index]
    if not row then
        row = CreateFrame("Frame", nil, instance.content, "BackdropTemplate")
        row:SetHeight(ROW_H)
        -- Fill only; the stacked-row rules come from SetRowBorder so each
        -- shared boundary is painted once.
        row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        row.task = Text(row, "GameFontNormalSmall", COLORS.text, Theme.Font.body); row.task:SetPoint("LEFT", 8, 0)
        row.global = StatusCheck(row)
        row.cells = {}
        row.characterBands = {}
        row.characterBandEdges = {}
        instance.rows[index] = row
    end
    row.rowIndex = index
    row:ClearAllPoints(); row:SetPoint("TOPLEFT", instance.content, "TOPLEFT", 0, -((index - 1 + instance.ruleCount) * ROW_H))
    row:SetPoint("RIGHT", instance.content, "RIGHT", 0, 0)
    row:Show()
    return row
end

-- Stacked rows share one pixel boundary: every row draws its sides and
-- bottom, and only the first row draws the matrix's top edge.
local function SetRowBorder(row, color)
    Theme:CreatePixelBorder(row, { color = color, sides = { top = row.rowIndex == 1, right = true, bottom = true, left = true } })
end

local function SetCharacterBands(row, characters, startX, widths, showCharacters)
    if not showCharacters then
        for _, tint in ipairs(row.columnTints or {}) do tint:Hide() end
        return
    end
    local columns = {}
    for _, id in ipairs(characters) do columns[#columns + 1] = widths[id] end
    Theme:ApplyDataColumnTints(row, columns, ROW_H, startX)
end

local function FinishCharacterColumnBorder(instance, characters)
    -- Positioning happens after the content height is known in Refresh.
end

local function AddCell(row, index)
    local cell = row.cells[index]
    if not cell then
        cell = StatusCheck(row)
        row.cells[index] = cell
    end
    return cell
end

local function SetStatusCheckbox(button, blocked, currentCharacter)
    button.blocked = blocked
    button.currentCharacter = currentCharacter == true
    button.visualizer = function(control)
        if control.blocked then
            control.box:SetBackdropColor(COLORS.blocked[1], COLORS.blocked[2], COLORS.blocked[3], COLORS.blocked[4])
            control.box:SetBackdropBorderColor(COLORS.danger[1], COLORS.danger[2], COLORS.danger[3], 0.92)
        else
            control.box:SetBackdropColor(COLORS.chrome[1], COLORS.chrome[2], COLORS.chrome[3], 0.96)
            control.box:SetBackdropBorderColor(COLORS.line[1], COLORS.line[2], COLORS.line[3], 0.72)
        end
    end
    button:SetChecked(blocked)
end

local function Header(instance, characters, showGlobal, showCharacters, context)
    local showRealms = IsAllRealms(context)
    local headerHeight = Theme:GetCharacterHeaderHeight(context)
    instance.header:SetHeight(headerHeight)
    instance.headerTask:SetWidth(instance.taskWidth - 12)
    instance.headerTask:SetText(YQB.T("PAGE.QUEST"))
    instance.headerGlobal:SetText(YQB.T("PAGE.GLOBAL")); instance.headerGlobal:SetWidth(GlobalWidth())
    instance.headerGlobal:SetShown(showGlobal)
    instance.headerGlobal:ClearAllPoints()
    if showGlobal then instance.headerGlobal:SetPoint("LEFT", instance.header, "LEFT", instance.globalColumnX, 0) end
    for _, cell in ipairs(instance.headerCharacters) do cell:Hide() end
    local x = instance.characterColumnsX
    instance.currentCharacterX, instance.currentCharacterWidth = nil, nil
    if showCharacters then
        for index, key in ipairs(characters) do
            local characterWidth = instance.characterColumnWidths[key]
            local cell = instance.headerCharacters[index]
            if not cell then
                cell = Theme:CreateMatrixHeader(instance.header)
                instance.headerCharacters[index] = cell
            end
            local color = ClassColor(key)
            Theme:SetCharacterHeader(cell, instance.characterRecords[key], context, { color=color })
            cell:ClearAllPoints(); cell:SetPoint("LEFT", instance.header, "LEFT", x, 0)
            cell:SetSize(characterWidth, headerHeight)
            if key == YQB.GetCurrentCharacterID() then
                instance.currentCharacterX, instance.currentCharacterWidth = x, characterWidth
            end
            cell:Show()
            x = x + characterWidth
        end
    end
end

local function RenderQuest(instance, item, characters, showGlobal, showCharacters, currentTask)
    local row = Row(instance)
    instance.dataRowCount = instance.dataRowCount + 1
    if row.groupArrow then row.groupArrow:Hide() end
    row.task:ClearAllPoints(); row.task:SetPoint("LEFT", row, "LEFT", 8, 0)
    local protection = YQB.GetQuestProtection and YQB.GetQuestProtection(item.id)
    local inLog = not currentTask and YQB.IsQuestInLog and YQB.IsQuestInLog(item.id)
    local taskText = "[" .. item.id .. "] " .. tostring(item.name or YQB.T("PAGE.UNKNOWN_QUEST"))
    local handlingStatus = not currentTask and YQB.GetQuestHandlingStatus and YQB.GetQuestHandlingStatus(item.id)
    if handlingStatus then
        taskText = taskText .. YQB.T("FOREVER.ABANDON_ROW", YQB.T(handlingStatus))
    elseif inLog then
        taskText = taskText .. YQB.T("FOREVER.IN_LOG")
    end
    row.task:SetText(taskText)
    if protection then
        local warning = COLORS.warning
        row.task:SetTextColor(warning[1], warning[2], warning[3])
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetText(taskText)
            GameTooltip:AddLine(protection, warning[1], warning[2], warning[3], true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    else
        row.task:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3])
        row:SetScript("OnEnter", nil)
        row:SetScript("OnLeave", nil)
        row:EnableMouse(false)
    end
    row.task:SetWidth(instance.taskWidth - 12)
    -- Keep row parity readable even for the current-task group. Its border
    -- carries that state, so the fill remains comparable with adjacent rows.
    local tone = Theme:GetDataRowColor(instance.dataRowCount)
    row:SetBackdropColor(tone[1], tone[2], tone[3], 0.94)
    SetRowBorder(row, currentTask and COLORS.line or COLORS.matrixLine)
    local status = YQB.GetBlockStatus(item.id)
    row.global:ClearAllPoints(); row.global:SetShown(showGlobal)
    if showGlobal then
        row.global:SetPoint("LEFT", row, "LEFT", instance.globalColumnX + math.floor((GlobalWidth() - STATUS_HIT) / 2), 0); SetStatusCheckbox(row.global, status.global, false)
        row.global.tooltipTitle, row.global.tooltipText = taskText, YQB.T("PAGE.TOOLTIP_BLOCK_GLOBAL")
        row.global:SetScript("OnClick", function()
            if status.global then YQB.RemoveBlock(item.id, "global") else YQB.AddBlock(item.id, "global", item.name) end
        end)
    end
    local x = instance.characterColumnsX
    SetCharacterBands(row, characters, x, instance.characterColumnWidths, showCharacters)
    for index, key in ipairs(characters) do
        local characterWidth = instance.characterColumnWidths[key]
        local cell = AddCell(row, index); cell:ClearAllPoints(); cell:SetPoint("LEFT", row, "LEFT", x + math.floor((characterWidth - STATUS_HIT) / 2), 0)
        cell:SetShown(showCharacters); SetStatusCheckbox(cell, status[key], key == YQB.GetCurrentCharacterID())
        cell.tooltipTitle, cell.tooltipText = taskText, YQB.T("PAGE.TOOLTIP_BLOCK_CHARACTER", CharacterDisplayName(key))
        cell:SetScript("OnClick", function()
            if status[key] then YQB.RemoveCharBlock(item.id, key) else YQB.AddCharBlock(item.id, key, item.name) end
        end)
        x = x + characterWidth
    end
    for index = #characters + 1, #row.cells do row.cells[index]:Hide() end
end

local function RenderGroup(instance, title, characters, showGlobal, showCharacters, groupKey)
    local row = Row(instance)
    local expanded = IsGroupExpanded(groupKey)
    row.groupArrow = row.groupArrow or row:CreateTexture(nil, "OVERLAY")
    row.groupArrow:SetSize(16, 16)
    row.groupArrow:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.groupArrow:SetTexture(expanded and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    row.groupArrow:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
    row.groupArrow:Show()
    row.task:ClearAllPoints(); row.task:SetPoint("LEFT", row, "LEFT", 28, 0)
    row.task:SetText(title); row.task:SetWidth(600)
    row.task:SetTextColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3])
    row:SetBackdropColor(COLORS.toolbar[1], COLORS.toolbar[2], COLORS.toolbar[3], 0.98)
    SetRowBorder(row, COLORS.matrixLine)
    row.global:Hide(); for _, cell in ipairs(row.cells) do cell:Hide() end
    SetCharacterBands(row, characters or {}, instance.characterColumnsX, instance.characterColumnWidths, showCharacters)
    row:EnableMouse(true)
    row:SetScript("OnMouseUp", function()
        SetGroupExpanded(instance, groupKey, not IsGroupExpanded(groupKey))
    end)
    return expanded
end

-- Separate row pool: rule actions must never leak into recycled quest cells
-- or the read-only matrix preview. Bound the number of live controls.
local RULE_PAGE = 8
local function RenderRules(instance, width)
    local choices = YQB.NPCChoices
    local items = choices.Overview()
    local pages = math.max(1, math.ceil(#items / RULE_PAGE))
    local page = math.min(instance.rulePage or 1, pages)
    instance.rulePage = page
    instance.ruleRows = instance.ruleRows or {}
    local function Line(index, label, actions, muted)
        local row = instance.ruleRows[index]
        if not row then
            row = CreateFrame("Frame", nil, instance.content, "BackdropTemplate")
            row:SetHeight(ROW_H)
            row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
            row.label = Text(row, nil, COLORS.text, Theme.Font.body)
            row.label:SetPoint("LEFT", 8, 0)
            row.label:SetWordWrap(false)
            row.buttons = {}
            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self) Theme:ShowTooltip(self, self.label:GetText(), { YQB.T("RULE.HELP") }) end)
            row:SetScript("OnLeave", HideTooltip)
            instance.ruleRows[index] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", instance.content, "TOPLEFT", 0, -instance.ruleCount * ROW_H)
        row:SetWidth(width)
        local tone = COLORS.toolbar
        if index > 1 then
            tone = YQB.Target.id == "Forever" and Theme:GetDataRowColor(index - 1) or COLORS.background or COLORS.toolbar
        end
        row:SetBackdropColor(unpack(tone))
        row.label:SetText(label)
        local color = muted and COLORS.muted or index == 1 and COLORS.accent or COLORS.text
        row.label:SetTextColor(color[1], color[2], color[3])
        for _, button in ipairs(row.buttons) do button:Hide() end
        local right = 4
        for i, action in ipairs(actions) do
            local text = YQB.T(action[1])
            local size = math.ceil(Theme:MeasureText(Theme.Font.body, text)) + 22
            local button = row.buttons[i] or Button(row, text, size)
            row.buttons[i] = button
            button:ClearAllPoints()
            button:SetPoint("RIGHT", row, "RIGHT", -right, 0)
            button:SetSize(size, ROW_H - 2)
            button:SetText(text)
            button:SetScript("OnClick", action[2])
            button:Show()
            right = right + size + 4
        end
        row.label:SetWidth(math.max(1, width - right - 12))
        row:Show()
        instance.ruleCount = instance.ruleCount + 1
    end
    local navigation = {}
    local function Jump(to)
        instance.rulePage = to
        instance.context:Refresh()
    end
    if page < pages then navigation[#navigation + 1] = { "RULE.NEXT", function() Jump(page + 1) end } end
    if page > 1 then navigation[#navigation + 1] = { "RULE.PREV", function() Jump(page - 1) end } end
    Line(1, YQB.T("RULE.TITLE", #items, page, pages), navigation)
    if #items == 0 then Line(2, YQB.T("RULE.HELP"), {}) end
    for i = 1, RULE_PAGE do
        local item = items[(page - 1) * RULE_PAGE + i]
        if not item then break end
        local entry, rank, key = item.entry, item.rank, item.key
        local title = item.name and (item.name .. " (" .. key .. ")") or key
        if item.recent then title = YQB.T("RULE.RECENT", title) end
        local label = YQB.T("RULE.PATH")
        if entry.kind == "automatic" then
            label = YQB.T(entry.optionType == "gossip" and "SETTINGS.AUTO_SINGLE_DIALOGUE" or "SETTINGS.SERVICE_SHORTCUT")
                .. ": " .. YQB.T(choices.TYPE_LABEL_KEYS[entry.optionType] or "NPC.OPTION_TYPE_OTHER")
        elseif rank then
            local action = entry.optionText or (entry.kind == "option" and tostring(entry.optionID))
                or YQB.T((entry.kind == "turnIn" or entry.kind == "turnInAll") and "SETTINGS.ORDER_TURN_IN" or "SETTINGS.ORDER_ACCEPT")
            label = rank .. ". " .. action .. (entry.questID and (" #" .. entry.questID) or "")
        end
        local actions = { { entry.disabled and "RULE.ENABLE" or "RULE.DISABLE", function()
            choices.SetDisabled(key, entry, not entry.disabled)
        end } }
        local function Move(delta)
            if choices.GetList(key)[rank] == entry then choices.Move(key, rank, delta) end
        end
        if rank and rank < item.count then actions[#actions + 1] = { "RULE.DOWN", function() Move(1) end } end
        if rank and rank > 1 then actions[#actions + 1] = { "RULE.UP", function() Move(-1) end } end
        Line(i + 1, title .. "   " .. label, actions, entry.disabled)
    end
end

function Page.Create(instance)
    local mainInset = Theme:GetMatrixInsets(false)
    instance.title = Text(instance, "GameFontNormalLarge", COLORS.text); instance.title:Hide()
    instance.summary = Text(instance, "GameFontNormalSmall", COLORS.muted); instance.summary:Hide()
    -- No top toolbar row (2026-12-02): the matrix header starts directly
    -- under the title bar; the view filters live in the footer (addPanel).
    instance.addPanel = CreateFrame("Frame", nil, instance, "BackdropTemplate"); instance.addPanel:SetPoint("BOTTOMLEFT", mainInset.left, mainInset.bottom); instance.addPanel:SetPoint("BOTTOMRIGHT", -mainInset.right, mainInset.bottom); instance.addPanel:SetHeight(Theme.Size.standard)
    instance.daily = Check(instance.addPanel, YQB.T("PAGE.DAILY"))
    instance.normal = Check(instance.addPanel, YQB.T("PAGE.NORMAL"))
    instance.hideComplete = Check(instance.addPanel, YQB.T("PAGE.HIDE_COMPLETE"))
    -- One pause/resume control for both the main window and the hover
    -- preview: Core places it in whichever title bar is showing this page.
    instance.pauseButton = Button(instance, "", 28)
    instance.pauseButton:Hide()
    instance.pauseButton.icon = instance.pauseButton:CreateTexture(nil, "ARTWORK")
    instance.pauseButton.icon:SetSize(12, 13)
    instance.pauseButton.icon:SetPoint("CENTER")
    instance.pauseButton.icon:SetDesaturated(true)
    instance.pauseButton.icon:SetBlendMode("ADD")
    instance.pauseButton.icon:SetVertexColor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 1)
    instance.pauseButton:SetScript("OnClick", function()
        YQB.SetProcessingOption("paused", not YQB.IsProcessingPaused())
    end)
    instance.pauseButton:HookScript("OnEnter", function(self)
        local paused = YQB.IsProcessingPaused()
        Theme:ShowTooltip(self, YQB.T(paused and "PAGE.RESUME" or "PAGE.PAUSE"),
            { YQB.T(paused and "PAGE.PAUSED_TOOLTIP" or "PAGE.PAUSE_TOOLTIP") })
    end)
    instance.pauseButton:HookScript("OnLeave", HideTooltip)
    -- Legacy level-expression input: kept for saved filters, never shown.
    instance.level = Theme:CreateInput(instance, {
        width = 104, height = 20, maxLetters = 80, placeholder = YQB.T("PAGE.LEVEL"),
        Validate = function(text)
            local valid, normalized, badToken = YQB.ValidateLevelExpr(text)
            if valid then return true end
            return false, YQB.T("PAGE.INVALID_LEVEL", tostring(badToken or text))
        end,
        OnInvalid = function(message) Core:Print(message) end,
        OnSubmit = function(text, input)
            local valid, normalized = YQB.ValidateLevelExpr(text)
            if valid then DB().filters.levelExpr = normalized; YQB.PersistDB(); if instance.context then instance.context:Refresh() end end
        end,
    })
    instance.level:SetPoint("RIGHT", -7, 0)
    instance.level:Hide()
    instance.levelLabel = Text(instance, "GameFontNormalSmall", COLORS.muted); instance.levelLabel:SetPoint("RIGHT", instance.level, "LEFT", -6, 0); instance.levelLabel:SetText(YQB.T("PAGE.LEVEL"))
    instance.header = CreateFrame("Frame", nil, instance); instance.header:SetPoint("TOPLEFT", mainInset.left, -mainInset.top); instance.header:SetPoint("TOPRIGHT", -mainInset.right, -mainInset.top); instance.header:SetHeight(GROUP_H)
    instance.header.bg = instance.header:CreateTexture(nil, "BACKGROUND"); instance.header.bg:SetAllPoints(); instance.header.bg:SetColorTexture(COLORS.chrome[1], COLORS.chrome[2], COLORS.chrome[3], 0.98)
    instance.headerTask = Text(instance.header, "GameFontNormalSmall", COLORS.muted); instance.headerTask:SetPoint("LEFT", 8, 0); instance.headerTask:SetText(YQB.T("PAGE.QUEST"))
    instance.headerGlobal = Text(instance.header, "GameFontNormalSmall", COLORS.muted); instance.headerGlobal:SetWidth(GlobalWidth()); instance.headerGlobal:SetJustifyH("CENTER"); instance.headerGlobal:SetText(YQB.T("PAGE.GLOBAL"))
    instance.scroll = Theme:CreateScrollFrame(instance); instance.scroll:BindScrollbarGutter(instance.header); instance.scroll:SetPoint("TOPLEFT", instance.header, "BOTTOMLEFT", 0, 0)
    instance.content = CreateFrame("Frame", nil, instance.scroll); instance.content:SetWidth(700); instance.scroll:SetScrollChild(instance.content)
    instance.rows, instance.headerCharacters, instance.rowCount = {}, {}, 0
    instance.scopeButtons = {}
    instance.scroll:SetPoint("BOTTOMRIGHT", instance.addPanel, "TOPRIGHT", 0, Theme.Space.xs)
    Theme:ApplyPixelBackdrop(instance.addPanel, { background = true, pixels = 1 }); instance.addPanel:SetBackdropColor(COLORS.toolbar[1], COLORS.toolbar[2], COLORS.toolbar[3], 0.9); instance.addPanel:SetBackdropBorderColor(COLORS.line[1], COLORS.line[2], COLORS.line[3], 0.52)
    instance.manualLabel = Text(instance.addPanel, "GameFontNormalSmall", COLORS.muted, Theme.Font.assist); instance.manualLabel:SetPoint("LEFT", 7, 0); instance.manualLabel:SetText(YQB.T("PAGE.QUEST_ID"))
    instance.manual = Theme:CreateInput(instance.addPanel, { width = 108, height = 20, maxLetters = 12, numeric = true })
    instance.manual:SetPoint("LEFT", instance.manualLabel, "RIGHT", 6, 0)
    instance.addChar = Button(instance.addPanel, YQB.T("PAGE.ADD_CURRENT"), 92, "primary"); instance.addChar:SetPoint("LEFT", instance.manual, "RIGHT", 8, 0)
    instance.addGlobal = Button(instance.addPanel, YQB.T("PAGE.ADD_GLOBAL"), 68); instance.addGlobal:SetPoint("LEFT", instance.addChar, "RIGHT", 6, 0)
    if YQB.AbandonRejectedQuestsInLog then
        instance.abandon = Button(instance.addPanel, YQB.T("PAGE.ABANDON"), 174, "danger")
        instance.abandon:SetScript("OnClick", function()
            if not YQB.IsProcessingPaused() then YQB.AbandonRejectedQuestsInLog() end
        end)
    end
    local function RefreshFromControl() if instance.context then instance.context:Refresh() end end
    instance.daily:SetScript("OnClick", function(self) self:SetChecked(not self:GetChecked()); DB().filters.showDaily = self:GetChecked(); YQB.PersistDB(); RefreshFromControl() end)
    instance.normal:SetScript("OnClick", function(self) self:SetChecked(not self:GetChecked()); DB().filters.showNormal = self:GetChecked(); YQB.PersistDB(); RefreshFromControl() end)
    instance.hideComplete:SetScript("OnClick", function(self) self:SetChecked(not self:GetChecked()); DB().filters.hideComplete = self:GetChecked(); YQB.PersistDB(); RefreshFromControl() end)
    local function Add(scope)
        local id = tonumber(instance.manual:GetText())
        if not id or id <= 0 or id ~= math.floor(id) then return end
        YQB.AddBlock(id, scope); instance.manual:SetValue("")
    end
    instance.addChar:SetScript("OnClick", function() Add("char") end)
    instance.addGlobal:SetScript("OnClick", function() Add("global") end)
end

function Page.Refresh(instance, context)
    instance.context = context
    local db, filters = DB(), DB().filters or {}
    local preview = context.preview == true
    instance.title:Hide(); instance.summary:Hide()
    instance.addPanel:SetShown(not preview)
    instance.daily:SetShown(not preview); instance.daily.label:SetShown(not preview)
    instance.normal:SetShown(not preview); instance.normal.label:SetShown(not preview)
    instance.hideComplete:SetShown(not preview); instance.hideComplete.label:SetShown(not preview)
    -- Character admission is configured centrally in Core 常规设置 → 角色过滤.
    instance.level:Hide(); instance.levelLabel:Hide()
    instance.manualLabel:SetShown(not preview); instance.manual:SetShown(not preview); instance.addChar:SetShown(not preview); instance.addGlobal:SetShown(not preview)
    if instance.abandon then instance.abandon:SetShown(not preview) end
    for _, control in ipairs(instance.scopeButtons or {}) do control:Hide() end
    instance.header:ClearAllPoints(); instance.scroll:ClearAllPoints()
    local inset = Theme:GetMatrixInsets(preview)
    -- Pause/resume sits in the title bar of both the main window and the
    -- hover preview (same icon, state colours and `paused` setting).
    local paused = YQB.IsProcessingPaused()
    instance.pauseButton.icon:SetTexture(paused and "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up"
        or "Interface\\TimeManager\\PauseButton")
    -- Only the center symbol is needed. The themed button supplies the frame.
    instance.pauseButton.icon:SetTexCoord(0.29, 0.70, 0.28, 0.74)
    instance.pauseButton:SetState(paused and "selected" or "default")
    -- State colour (user request 2026-12-02): running green, paused red.
    local tint = paused and COLORS.limitReached or COLORS.success
    instance.pauseButton.icon:SetVertexColor(tint[1], tint[2], tint[3], 1)
    context:SetTitleBarControl(instance.pauseButton)
    if preview then
        instance.header:SetPoint("TOPLEFT", instance, "TOPLEFT", inset.left, -inset.top); instance.header:SetPoint("TOPRIGHT", instance, "TOPRIGHT", -inset.right, -inset.top)
        instance.scroll:SetPoint("TOPLEFT", instance.header, "BOTTOMLEFT", 0, 0); instance.scroll:SetPoint("BOTTOMRIGHT", -inset.right, inset.bottom)
    else
        -- Main-page regions: the matrix header starts directly under the
        -- title bar (shared matrix inset, no toolbar row) and the matrix
        -- stops one `Space.xs` above the footer, which keeps the shell inset.
        local mainInset = Theme:GetMatrixInsets(false)
        local width = context.surfaceAvailableWidth or instance:GetWidth()
        local layout = MainControls(width - mainInset.left - mainInset.right)
        instance.footerLayout = layout
        instance.addPanel:SetHeight(layout.height)
        instance.manualLabel:ClearAllPoints()
        instance.manualLabel:SetPoint("TOPLEFT", instance.addPanel, "TOPLEFT", Theme.Space.xs, 0)
        instance.manualLabel:SetHeight(Theme.Size.standard)
        instance.manualLabel:SetShown(layout.showLabel)
        instance.manual:ClearAllPoints()
        if layout.showLabel then
            instance.manual:SetPoint("LEFT", instance.manualLabel, "RIGHT", LABEL_GAP, 0)
        else
            instance.manual:SetPoint("LEFT", instance.addPanel, "TOPLEFT", Theme.Space.xs, -math.floor(Theme.Size.standard / 2))
        end
        instance.manual.placeholder:SetText(layout.showLabel and "" or YQB.T("PAGE.QUEST_ID"))
        instance.manual:SetWidth(layout.input)
        instance.addChar:SetWidth(layout.add[1]); instance.addGlobal:SetWidth(layout.add[2])
        -- View filters: right-aligned at the footer's right end.
        for index, control in ipairs({ instance.daily, instance.normal, instance.hideComplete }) do
            local position = layout.filters[index]
            control:ClearAllPoints()
            control:SetPoint("TOPRIGHT", instance.addPanel, "TOPRIGHT", -position.right, -position.y)
            control:SetWidth(position.width)
            if control.label then control.label:SetWordWrap(false) end
        end
        if instance.abandon and layout.abandon then
            instance.abandon:ClearAllPoints()
            instance.abandon:SetPoint("TOPRIGHT", instance.addPanel, "TOPRIGHT", -layout.abandon.right,
                -(layout.abandon.y + math.floor((Theme.Size.standard - (instance.abandon:GetHeight() or Theme.Size.standard)) / 2)))
            instance.abandon:SetWidth(layout.abandon.width)
        end
        instance.header:SetPoint("TOPLEFT", instance, "TOPLEFT", mainInset.left, -mainInset.top); instance.header:SetPoint("TOPRIGHT", instance, "TOPRIGHT", -mainInset.right, -mainInset.top)
        instance.scroll:SetPoint("TOPLEFT", instance.header, "BOTTOMLEFT", 0, 0); instance.scroll:SetPoint("BOTTOMRIGHT", instance.addPanel, "TOPRIGHT", 0, Theme.Space.xs)
    end
    instance.title:SetText(YQB.T("PAGE.TITLE"))
    instance.daily:SetChecked(filters.showDaily); instance.normal:SetChecked(filters.showNormal); instance.hideComplete:SetChecked(filters.hideComplete)
    if instance.abandon then
        instance.abandon:SetState(paused and "disabled" or "default")
        instance.abandon:SetText(paused and YQB.T("PAGE.PAUSED_ABANDON") or YQB.T("PAGE.ABANDON"))
    end
    instance.level:SetValue(filters.levelExpr or "")
    local globalCount, charCount, total = YQB.GetStats()
    instance.summary:SetText(YQB.T("PAGE.SUMMARY", globalCount, charCount, total))
    local allCharacters, characters = {}, {}
    instance.characterRecords = instance.characterRecords or {}
    for _, character in ipairs(context.characters or {}) do
        allCharacters[#allCharacters + 1] = character
        instance.characterRecords[character.id] = character
    end
    local showGlobal = context:GetFieldVisible("global")
    -- Hover is the same complete account projection as the main matrix.
    -- Its cells remain interactive while the pointer stays within the preview.
    local showCharacters = context:GetFieldVisible("characters")
    instance.taskWidth = TASK_WIDTH
    local fixedWidth = instance.taskWidth + (showGlobal and GlobalWidth() or 0)
    local metrics, widths, widest = Page.GetSurfaceMetrics(context)
    instance.characterColumnWidths = widths
    local availableWidth = math.max(1, Core.AccountView:GetScrollSurfaceWidth(context, instance, metrics.scrollContentHeight, metrics.scrollFixedHeight) - inset.left - inset.right)
    if not preview then
        instance.taskWidth = TaskWidth(availableWidth, showGlobal, widest)
        fixedWidth = instance.taskWidth + (showGlobal and GlobalWidth() or 0)
    end
    local visibleCharacters, pageInfo = allCharacters, nil
    if showCharacters then
        visibleCharacters, pageInfo = Core.AccountView:GetColumnPageByWidth("quest-blocker", "characters",
            allCharacters, availableWidth, fixedWidth, function(character) return widths[character.id] end, YQB.GetCurrentCharacterID())
    end
    Core.AccountView:UpdateColumnPager(instance, "quest-blocker", "characters", pageInfo, instance.header, YQB.T("PAGE.CHARACTER"))
    local width = fixedWidth
    if showCharacters then
        for _, character in ipairs(visibleCharacters) do
            characters[#characters + 1] = character.id
            width = width + widths[character.id]
        end
    end
    local charactersFirst = context.fields and context.fields[1] and context.fields[1].id == "characters"
    instance.globalColumnX = instance.taskWidth
    instance.characterColumnsX = instance.taskWidth
    if charactersFirst then
        for _, key in ipairs(characters) do instance.globalColumnX = instance.globalColumnX + widths[key] end
    elseif showGlobal then
        instance.characterColumnsX = instance.characterColumnsX + GlobalWidth()
    end
    Header(instance, characters, showGlobal, showCharacters, context)
    ClearRows(instance)
    for _, row in ipairs(instance.ruleRows or {}) do row:Hide() end
    if not preview then RenderRules(instance, math.max(480, availableWidth)) end
    local blocked = YQB.GetBlockedQuestList()
    local blockedGroupKey = (YQB.Target and YQB.Target.blockedGroup) or "PAGE.BLOCKED_GROUP"
    local blockedExpanded = RenderGroup(instance, YQB.T(blockedGroupKey, #blocked), characters, showGlobal, showCharacters, "blocked")
    if blockedExpanded then
        for _, item in ipairs(blocked) do RenderQuest(instance, item, characters, showGlobal, showCharacters, false) end
    end
    local current = YQB.GetCurrentQuestList()
    local currentVisible = false
    for _, character in ipairs(allCharacters) do if character.id == YQB.GetCurrentCharacterID() then currentVisible = true; break end end
    if currentVisible then
        local offers = YQB.GetQuestOffers and not YQB.IsProcessingPaused() and YQB.GetQuestOffers()
        if offers and #offers > 0 and RenderGroup(instance, YQB.T("FOREVER.OFFERS", #offers), characters, showGlobal, showCharacters, "offers") then
            for _, item in ipairs(offers) do RenderQuest(instance, item, characters, showGlobal, showCharacters, true) end
        end
        local currentExpanded = RenderGroup(instance, CharacterDisplayName(YQB.GetCurrentCharacterID()), characters, showGlobal, showCharacters, "current")
        if currentExpanded then
            for _, item in ipairs(current) do
                if not YQB.IsQuestBlockedByAny(item.id) then RenderQuest(instance, item, characters, showGlobal, showCharacters, true) end
            end
        end
    end
    FinishCharacterColumnBorder(instance, characters)
    -- Keep the scroll child exactly aligned with the rendered matrix.  Using a
    -- wider value here leaves trailing space after the final character and
    -- makes that column appear wider, especially beside mixed CJK/Latin names.
    -- The hover preview stays content-sized.  In the main window, extend row
    -- surfaces across the viewport so a small character set still reads as
    -- one table instead of an abruptly truncated block beside empty space.
    local contentWidth
    if preview then
        -- Keep the preview matrix content-sized.  The scroll frame is wider by
        -- one dedicated gutter; painting rows into that gutter made it look
        -- like a nameless character column, especially with few characters.
        contentWidth = width
    else
        contentWidth = math.max(480, width, instance.scroll:GetWidth() or 0)
    end
    instance.content:SetWidth(contentWidth); instance.content:SetHeight(math.max(44, (instance.ruleCount + instance.rowCount) * ROW_H))
    instance.scroll:SetContentHeight(instance.content:GetHeight())
    Theme:UpdateCurrentCharacterColumnOutline(instance, instance.header, instance.scroll, instance.currentCharacterX, instance.currentCharacterWidth, showCharacters and instance.currentCharacterX ~= nil)
    if preview then instance.scroll:SetVerticalScroll(0) end
    instance.scroll:RefreshScrollbar()
end

function Page.GetSurfaceMetrics(context)
    local fixedWidth = 250 + (context:GetFieldVisible("global") and GlobalWidth() or 0)
    local widths, characterColumns, widest = {}, 0, 0
    if context:GetFieldVisible("characters") then
        for _, character in ipairs(context.characters or {}) do
            local width = math.max(STATUS_HIT, Theme:GetCharacterMatrixColumnWidth(context, { character }, { compact = true }))
            widths[character.id] = width
            characterColumns = characterColumns + width
            widest = math.max(widest, width)
        end
    end
    local globalColumn = context:GetFieldVisible("global") and GlobalWidth() or 0
    local blocked = #(YQB.GetBlockedQuestList() or {})
    local characters, currentKey, currentVisible = context.characters or {}, YQB.GetCurrentCharacterID(), false
    for _, character in ipairs(characters) do
        if character.id == currentKey then currentVisible = true; break end
    end
    local current = 0
    if currentVisible then
        for _, item in ipairs(YQB.GetCurrentQuestList() or {}) do
            if not YQB.IsQuestBlockedByAny(item.id) then current = current + 1 end
        end
    end
    local rows = (IsGroupExpanded("blocked") and (blocked + 1) or 1)
    if not context.preview then rows = rows + 1 + math.max(1, math.min(RULE_PAGE, #YQB.NPCChoices.Overview())) end
    if currentVisible then
        rows = rows + (IsGroupExpanded("current") and (current + 1) or 1)
        local offers = YQB.GetQuestOffers and not YQB.IsProcessingPaused() and YQB.GetQuestOffers()
        if offers and #offers > 0 then rows = rows + 1 + (IsGroupExpanded("offers") and #offers or 0) end
    end
    local mainInset = Theme:GetMatrixInsets(false)
    local previewInset = Theme:GetMatrixInsets(true)
    -- The hover shell is content-sized.  Its table already anchors to the
    -- preview matrix inset, so using the full main-page `Space.lg` margin here
    -- created a visibly wider blank tail after the last character column.
    local sideInset = context.preview and previewInset or mainInset
    -- The fixed regions mirror the actual anchors in Refresh: header
    -- (directly under the title bar), data gap, bottom action panel, and the shared shell insets.
    -- Keeping this formula structural prevents a future title/control change
    -- from creating a window taller than the matrix it contains.
    local headerHeight = Theme:GetCharacterHeaderHeight(context)
    local width = (context.surfaceAvailableWidth or Theme.Geometry.compactAccountWidth - Theme:GetNavigationWidth()) - mainInset.left - mainInset.right
    local actionHeight = MainControls(width).height
    local mainFixedHeight = mainInset.top + headerHeight + Theme.Space.xs + actionHeight + mainInset.bottom
    local previewFixedHeight = previewInset.top + headerHeight + previewInset.bottom
    return {
        minContentWidth = fixedWidth + widest + sideInset.left + sideInset.right,
        naturalContentWidth = fixedWidth + characterColumns + sideInset.left + sideInset.right,
        minContentHeight = (context.preview and previewFixedHeight or mainFixedHeight) + ROW_H,
        naturalContentHeight = (context.preview and previewFixedHeight or mainFixedHeight) + rows * ROW_H,
        scrollContentHeight = math.max(44, rows * ROW_H),
        scrollFixedHeight = context.preview and previewFixedHeight or mainFixedHeight,
        fixedLeftWidth = 250 + globalColumn,
        fixedTopHeight = headerHeight,
        horizontalOverflow = "paginate",
        verticalOverflow = "content",
    }, widths, widest
end

function Page.GetMeasuredHeight(instance)
    local pageHeight = instance:GetHeight() or 0
    local viewportHeight = instance.scroll and instance.scroll:GetHeight() or 0
    local bodyHeight = instance.content and instance.content:GetHeight() or 0
    if pageHeight <= 0 or viewportHeight <= 0 or bodyHeight <= 0 then return nil end
    return pageHeight - viewportHeight + bodyHeight
end

-- Legacy readers can keep loading during the API-v5 migration. New pages use
-- the content-only contract above, so these adapters no longer drive layout.
function Page.GetPreviewSize(context)
    local metrics = Page.GetSurfaceMetrics(context)
    return metrics.naturalContentWidth + 2, metrics.naturalContentHeight + Theme.Geometry.titleBar + 2
end

function Page.GetLayoutMetrics(context)
    local metrics = Page.GetSurfaceMetrics(context)
    local geometry = Theme.Geometry
    local shellWidth = geometry.navigation + geometry.shellBorder * 2 + 1
    local shellHeight = geometry.titleBar + geometry.shellBorder * 2
    return { minWidth = metrics.minContentWidth + shellWidth, preferredWidth = metrics.naturalContentWidth + shellWidth, minHeight = metrics.minContentHeight + shellHeight, preferredHeight = metrics.naturalContentHeight + shellHeight, horizontalOverflow = metrics.horizontalOverflow, verticalOverflow = metrics.verticalOverflow }
end

function Page.GetHoverMetrics(context)
    local metrics = Page.GetSurfaceMetrics(context)
    local shell = Theme.Geometry.shellBorder * 2
    return { minWidth = 420, preferredWidth = metrics.naturalContentWidth + shell,
        minHeight = metrics.minContentHeight + Theme.Geometry.titleBar + shell, preferredHeight = metrics.naturalContentHeight + Theme.Geometry.titleBar + shell,
        scrollContentHeight = metrics.scrollContentHeight, scrollFixedHeight = metrics.scrollFixedHeight,
        horizontalOverflow = "paginate", verticalOverflow = "content" }
end
