local YQB = _G.YNI
if not (_G.YiboCore and _G.YiboCore.UITheme) then return end
local Core = _G.YiboCore
local Theme = Core.UITheme

-- NPC attached panel (product plan §3.1, UI guideline 8.4, API v15).
-- Core owns the entry button, the shell, positioning and the lifecycle; this
-- file only renders the current NPC's quests with Core controls and binds the
-- two block checkboxes to the existing rule API (Common/Rules.lua).
local Panel = {}
YQB.NPCPanel = Panel

local PANEL_ID = "YiboNPCInteract.npc"
local ICON = "Interface\\AddOns\\YiboNPCInteract\\Media\\YiboNPCInteractIcon"
local DEFAULT_WIDTH, MIN_NAME_WIDTH, CHECK_HIT = 320, 140, 20
-- Statuses for the current character (plan §3.2).  可接 and 未接 are one
-- status 未接 (accent) since 2026-12-02; the tooltip says whether the NPC
-- offers it this time.  Completed uses the success token, the
-- other-character marker stays muted with its own label.
local STATUS = {
    notTaken = { key = "NPC.STATUS_NOT_TAKEN", color = "accent" },
    active = { key = "NPC.STATUS_ACTIVE", color = "muted" },
    complete = { key = "NPC.STATUS_COMPLETE", color = "success" },
    otherDone = { key = "NPC.STATUS_OTHER_DONE", color = "muted" },
    cycle = { key = "NPC.STATUS_CYCLE", color = "success" },
    external = { key = "NPC.STATUS_EXTERNAL", color = "muted" },
    done = { key = "NPC.STATUS_DONE", color = "success" },
}
local STATUS_ORDER = { "complete", "notTaken", "active", "otherDone", "cycle", "external", "done" }
local OPTION_TYPES = { "gossip", "vendor", "banker", "auction", "trainer", "taxi", "binder", "other" }
local OPTION_TYPE_KEYS = YQB.NPCChoices.TYPE_LABEL_KEYS
-- Priority cell: a compact Core secondary button carrying the rank.
local RANK_WIDTH, RANK_HEIGHT = 24, 20

local handle
local header
local externalHeader, collapsedNPC
local dialogueHeader
local stateLine, hideCompleted
local completedFilters = setmetatable({}, { __mode = "k" })

local function ToggleCompletedFilter(self)
    -- Replacing the Core button's OnClick also replaces its default toggle.
    local checked = not self:GetChecked()
    YQB.GetPanelSettings().hideCompleted = checked
    YQB.PersistDB()
    for control in pairs(completedFilters) do control:SetChecked(checked) end
    Panel.Refresh()
end

function Panel.CreateCompletedFilter(parent)
    local control = Theme:CreateCheckbox(parent, YQB.T("NPC.HIDE_COMPLETED"))
    control:SetScript("OnClick", ToggleCompletedFilter)
    completedFilters[control] = true
    return control
end
local rows = {}
local optionRows = {}

local function Color(color) return color[1], color[2], color[3], color[4] or 1 end

-- Column widths follow the localized labels; the name column takes the rest.
-- Returns status, block-check and 优先级 column widths.
local function Columns()
    local pad = Theme.Table.cellPadding
    local statusWidth = 0
    for _, status in ipairs(STATUS_ORDER) do
        statusWidth = math.max(statusWidth, Theme:MeasureText(Theme.Font.assist, YQB.T(STATUS[status].key)))
    end
    for _, kind in ipairs(OPTION_TYPES) do
        statusWidth = math.max(statusWidth, Theme:MeasureText(Theme.Font.assist, YQB.T(OPTION_TYPE_KEYS[kind])))
    end
    local checkWidth = 36
    for _, key in ipairs({ "NPC.COLUMN_CHARACTER", "NPC.COLUMN_GLOBAL" }) do
        checkWidth = math.max(checkWidth, Theme:MeasureText(Theme.Font.assist, YQB.T(key)))
    end
    local autoWidth = math.max(RANK_WIDTH + 4, Theme:MeasureText(Theme.Font.assist, YQB.T("NPC.COLUMN_PRIORITY")))
    return math.ceil(statusWidth + pad * 2), math.ceil(checkWidth + pad * 2), math.ceil(autoWidth + pad * 2)
end

-- Wide enough for the localized check columns plus a readable quest name;
-- Core clamps the panel to 240–420.
local function PanelWidth()
    local statusWidth, checkWidth, autoWidth = Columns()
    local inset = (Theme.Geometry.attached and Theme.Geometry.attached.inset or Theme.Space.xs) * 2
    return math.max(DEFAULT_WIDTH, MIN_NAME_WIDTH + statusWidth + checkWidth * 2 + autoWidth + inset)
end

local function HideTooltip()
    if not GameTooltip then return end
    GameTooltip:Hide()
    if GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
end

local function CreateCheck(parent)
    local check = Theme:CreateCheckbox(parent, "")
    check:SetSize(CHECK_HIT, CHECK_HIT)
    -- Whole-unit inset instead of CENTER so the 1-pixel box border stays on
    -- the pixel grid.
    local inset = math.floor((CHECK_HIT - (check.box:GetWidth() or 16)) / 2)
    check.box:ClearAllPoints(); check.box:SetPoint("LEFT", check, "LEFT", inset, 0)
    check.label:Hide()
    return check
end

-- Column header and section headers both use the Core matrix header style.
local function CreateHeader(content)
    local frame = Theme:CreateMatrixHeader(content)
    frame.character = Theme:CreateText(frame, Theme.Font.assist, Theme.Colors.muted, "CENTER")
    frame.global = Theme:CreateText(frame, Theme.Font.assist, Theme.Colors.muted, "CENTER")
    frame.auto = Theme:CreateText(frame, Theme.Font.assist, Theme.Colors.muted, "CENTER")
    return frame
end

local function IsBlocked(id, scope)
    local db = YQB.GetDatabase()
    if scope == "global" then return db.globalBlocked[id] == true end
    local character = db.characterData[YQB.GetCurrentCharacterID()]
    return character ~= nil and character.blocked ~= nil and character.blocked[id] == true
end

local function ToggleRule(row, scope)
    local id, title = row.questID, row.questTitle
    if not id then return end
    if IsBlocked(id, scope) then
        YQB.RemoveBlock(id, scope)
    else
        -- Protected quests open the existing confirmation; the rule (and the
        -- tick) only appears after it is accepted.  Every saved rule change
        -- refreshes this panel through YQB.NotifyCorePageChanged.
        YQB.AddBlock(id, scope, title)
    end
end

-- ---------------------------------------------------------------------------
-- 优先级 column (plan §3.4): one ordered list per NPC across both sections
-- ---------------------------------------------------------------------------

local function NPCKey()
    local npc = YQB.NPCInteraction.GetNPC()
    return npc and npc.key or nil
end

-- What clicking an unranked row would append; nil when the row cannot carry
-- an entry (quest statuses other than 可交 / 未接 offered now, missing rows).
local function RowChoice(row)
    if row.kind == "option" then return { kind = "option", option = row.option } end
    if row.kind == "step" then return { kind = row.step } end
    if row.kind == "missing" then return nil end
    if row.statusCode == "complete" then return { kind = "turnIn", questID = row.questID } end
    if row.statusCode == "notTaken" and row.offered then return { kind = "accept", questID = row.questID } end
end

-- The row's rank in the NPC's list, or nil.  Missing rows carry their own.
local function RowRank(row, key)
    if row.kind == "missing" then return row.rank end
    local choice = key and RowChoice(row)
    return choice and YQB.NPCChoices.RankOf(key, choice) or nil
end

local function ShowPriorityTooltip(cell, row, extra)
    local lines = {}
    local key = NPCKey()
    if not key then
        lines[1] = { text = YQB.T("NPC.TOOLTIP_PRIORITY_NO_KEY"), color = Theme.Colors.muted }
    else
        lines[1] = { text = YQB.T("NPC.TOOLTIP_PRIORITY"), color = Theme.Colors.muted }
        local rank = RowRank(row, key)
        if rank then lines[#lines + 1] = { text = YQB.T("NPC.TOOLTIP_PRIORITY_RANK", rank), color = Theme.Colors.text } end
        if row.kind == "missing" then
            lines[#lines + 1] = { text = YQB.T(row.saved and "NPC.TOOLTIP_SAVED_SERVICE" or "NPC.TOOLTIP_SAVED_MISSING"),
                color = Theme.Colors.muted }
        elseif row.kind == "step" then
            lines[#lines + 1] = { text = YQB.T(row.step == "turnInAll" and "NPC.TOOLTIP_STEP_TURN_IN" or "NPC.TOOLTIP_STEP_ACCEPT"),
                color = Theme.Colors.muted }
        elseif row.kind ~= "option" then
            local choice = RowChoice(row)
            local tip = not choice and "NPC.TOOLTIP_PRIORITY_UNAVAILABLE"
                or (choice.kind == "turnIn" and "NPC.TOOLTIP_PRIORITY_TURN_IN" or "NPC.TOOLTIP_PRIORITY_ACCEPT")
            lines[#lines + 1] = { text = YQB.T(tip), color = Theme.Colors.muted }
        end
        if not rank and RowChoice(row) and YQB.NPCChoices.IsFull(key) then extra = extra or "NPC.TOOLTIP_PRIORITY_FULL" end
        if extra then lines[#lines + 1] = { text = YQB.T(extra), color = Theme.Colors.muted } end
    end
    Theme:ShowTooltip(cell, YQB.T("NPC.COLUMN_PRIORITY"), lines)
end

-- Ranked: remove (later ranks move up).  Unranked: append, ignored with a
-- muted hint when the list is full.
local function TogglePriority(row)
    local key = NPCKey()
    if not key then return end
    local rank = RowRank(row, key)
    if rank then
        YQB.NPCChoices.RemoveAt(key, rank)
        return
    end
    local choice = RowChoice(row)
    if not choice then return end
    local ok, reason = YQB.NPCChoices.Add(key, choice)
    if not ok and reason == "full" then
        row.auto.fullHint = true
        ShowPriorityTooltip(row.auto, row, "NPC.TOOLTIP_PRIORITY_FULL")
    end
end

-- Disabled entries use the Core disabled state; ranked ones the selected
-- state with the rank as the label.
local function SetPriorityState(cell, enabled, rank)
    cell.rank, cell.autoEnabled = rank, enabled
    local entry = rank and YQB.NPCChoices.GetList(NPCKey())[rank]
    cell:SetText(rank and ((entry and entry.disabled and "–" or "") .. rank) or "")
    cell:SetState(not enabled and "disabled" or (rank and "selected" or "default"))
end

local function CreatePriority(row)
    local cell = Theme:CreateButton(row, RANK_WIDTH, "", "secondary")
    cell:SetSize(RANK_WIDTH, RANK_HEIGHT)
    cell:SetScript("OnClick", function()
        if cell.autoEnabled then TogglePriority(row) end
    end)
    local enter = cell:GetScript("OnEnter")
    cell:SetScript("OnEnter", function(self)
        if enter then enter(self) end
        ShowPriorityTooltip(self, row)
    end)
    local leave = cell:GetScript("OnLeave")
    cell:SetScript("OnLeave", function(self)
        if leave then leave(self) end
        self.fullHint = nil
        HideTooltip()
    end)
    return cell
end

local function CreateRow(content)
    local row = CreateFrame("Frame", nil, content, "BackdropTemplate")
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    row:EnableMouse(true)
    row.name = Theme:CreateText(row, Theme.Font.body, Theme.Colors.text, "LEFT")
    row.status = Theme:CreateText(row, Theme.Font.assist, Theme.Colors.muted, "LEFT")
    row.character = CreateCheck(row)
    row.global = CreateCheck(row)
    row.auto = CreatePriority(row)
    row.character:SetScript("OnClick", function() ToggleRule(row, "char") end)
    row.global:SetScript("OnClick", function() ToggleRule(row, "global") end)
    -- The checkboxes block the quest (2026-12-02 user feedback: the column
    -- titles alone did not say so).
    for scope, check in pairs({ char = row.character, global = row.global }) do
        local key = scope == "char" and "NPC.TOOLTIP_BLOCK_CHARACTER" or "NPC.TOOLTIP_BLOCK_GLOBAL"
        check:HookScript("OnEnter", function(self) Theme:ShowTooltip(self, YQB.T(key)) end)
        check:HookScript("OnLeave", HideTooltip)
    end
    row:SetScript("OnEnter", function(self)
        local lines = {
            { text = YQB.T("NPC.TOOLTIP_ID", self.questID), color = Theme.Colors.muted },
            { text = self.statusText, color = self.statusColor },
        }
        if self.offered then
            lines[#lines + 1] = { text = YQB.T("NPC.TOOLTIP_OFFERED"), color = Theme.Colors.accent }
        elseif self.statusCode == "notTaken" then
            lines[#lines + 1] = { text = YQB.T("NPC.TOOLTIP_NOT_OFFERED"), color = Theme.Colors.muted }
        end
        local names = YQB.NPCCatalog.FormatCharacters(self.completedBy)
        if #names > 0 then
            lines[#lines + 1] = { text = YQB.T("NPC.TOOLTIP_COMPLETED_BY", table.concat(names, YQB.T("NPC.NAME_SEPARATOR"))),
                color = Theme.Colors.muted }
        end
        Theme:ShowTooltip(self, self.questTitle, lines)
    end)
    row:SetScript("OnLeave", HideTooltip)
    return row
end

-- One gossip option or service row: text (truncated, full text in the
-- tooltip), type label and the 优先级 cell.  `missing` rows show a saved
-- priority entry that this menu does not contain, with its rank.
local function CreateOptionRow(content)
    local row = CreateFrame("Frame", nil, content, "BackdropTemplate")
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    row:EnableMouse(true)
    row.name = Theme:CreateText(row, Theme.Font.body, Theme.Colors.text, "LEFT")
    row.name:SetWordWrap(false)
    row.status = Theme:CreateText(row, Theme.Font.assist, Theme.Colors.muted, "LEFT")
    row.auto = CreatePriority(row)
    row:SetScript("OnEnter", function(self)
        local lines = { { text = self.statusText, color = Theme.Colors.muted } }
        if self.kind == "missing" then
            lines[#lines + 1] = { text = YQB.T(self.saved and "NPC.TOOLTIP_SAVED_SERVICE" or "NPC.TOOLTIP_SAVED_MISSING"),
                color = Theme.Colors.muted }
        end
        Theme:ShowTooltip(self, self.fullText, lines)
    end)
    row:SetScript("OnLeave", HideTooltip)
    return row
end

local function Snap(row, value)
    value = math.floor(value + 0.5)
    return Theme.SnapToPixel and Theme:SnapToPixel(row, value) or value
end

local function PlaceRow(row, index, top, width)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", row:GetParent(), "TOPLEFT", 0, -top)
    row:SetSize(width, Theme.Table.rowHeight)
    local tone = Theme:GetDataRowColor(index)
    row:SetBackdropColor(tone[1], tone[2], tone[3], 0.94)
    -- Stacked rows share one pixel boundary, as in the account matrix.
    Theme:CreatePixelBorder(row, { color = Theme.Colors.matrixLine, sides = { top = index == 1, right = true, bottom = true, left = true } })
end

-- Section header (Core matrix header style), left aligned, with optional
-- column titles over the check columns.
local function LayoutHeader(frame, top, width, title, columns)
    Theme:SetMatrixHeader(frame, title, { justify = "LEFT" })
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", frame:GetParent(), "TOPLEFT", 0, -top)
    frame:SetWidth(width)
    for _, field in ipairs({ "character", "global", "auto" }) do
        local label, column = frame[field], columns and columns[field]
        label:ClearAllPoints()
        if column then
            label:SetPoint("LEFT", frame, "LEFT", column.x, 0)
            label:SetWidth(column.width); label:SetText(YQB.T(column.key)); label:Show()
        else
            label:SetText(""); label:Hide()
        end
    end
    -- Column titles sit on the header: keep its own title clear of them.
    local first = columns and (columns.character or columns.auto)
    if first then
        frame.label:ClearAllPoints()
        frame.label:SetPoint("TOPLEFT", Theme.Table.cellPadding, 0)
        frame.label:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", first.x, 0)
    end
    return Theme.Table.headerHeight
end

local function LayoutRow(row, index, item, top, width, layout)
    local pad = Theme.Table.cellPadding
    local status = STATUS[item.status] or STATUS.notTaken
    local title = item.title or YQB.T("PAGE.UNKNOWN_QUEST")
    row.kind = "quest"
    row.questID, row.questTitle, row.completedBy, row.offered = item.id, title, item.others, item.offered == true
    row.statusCode = item.status
    row.statusText, row.statusColor = YQB.T(status.key), Theme.Colors[status.color]
    PlaceRow(row, index, top, width)
    row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row, "LEFT", pad, 0)
    row.name:SetWidth(math.max(1, layout.nameWidth - pad * 2)); row.name:SetText(title)
    row.status:ClearAllPoints(); row.status:SetPoint("LEFT", row, "LEFT", layout.nameWidth + pad, 0)
    row.status:SetWidth(math.max(1, layout.statusWidth - pad * 2)); row.status:SetText(row.statusText)
    row.status:SetTextColor(Color(row.statusColor))
    -- Snap checkbox positions to the pixel grid: the panel width (and so the
    -- name column) can be fractional, which put the 1-pixel box border
    -- between pixels and dropped its left or right edge (user test
    -- 2026-12-02).
    row.character:ClearAllPoints(); row.character:SetPoint("LEFT", row, "LEFT", Snap(row, layout.character), 0)
    row.character:SetChecked(IsBlocked(item.id, "char"))
    row.global:ClearAllPoints(); row.global:SetPoint("LEFT", row, "LEFT", Snap(row, layout.global), 0)
    row.global:SetChecked(IsBlocked(item.id, "global"))
    row.auto:ClearAllPoints(); row.auto:SetPoint("LEFT", row, "LEFT", Snap(row, layout.auto), 0)
    SetPriorityState(row.auto, layout.key ~= nil and RowChoice(row) ~= nil, RowRank(row, layout.key))
    row.auto:Show()
    row:Show()
    return Theme.Table.rowHeight
end

local function OptionText(text)
    return (type(text) == "string" and text ~= "") and text or YQB.T("NPC.UNNAMED_OPTION")
end

local function LayoutOptionRow(row, index, item, top, width, layout)
    local pad = Theme.Table.cellPadding
    row.kind, row.option, row.rank, row.step = item.kind, item.option, item.rank, item.step
    local kindKey = OPTION_TYPE_KEYS[item.type] or OPTION_TYPE_KEYS.other
    -- A missing quest choice reads like the status it was saved for.
    if item.type == "turnIn" then kindKey = STATUS.complete.key elseif item.type == "accept" then kindKey = STATUS.notTaken.key end
    if item.type == "turnInAll" or item.type == "acceptAll" then kindKey = "NPC.OPTION_TYPE_QUESTS" end
    row.statusText = YQB.T(kindKey)
    local text = OptionText(item.text)
    row.saved = item.saved == true
    row.fullText = item.kind == "missing" and YQB.T(item.saved and "NPC.SAVED_ENTRY" or "NPC.SAVED_MISSING", text) or text
    PlaceRow(row, index, top, width)
    row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row, "LEFT", pad, 0)
    row.name:SetWidth(math.max(1, layout.optionNameWidth - pad * 2)); row.name:SetText(row.fullText)
    row.name:SetTextColor(Color(item.kind == "missing" and Theme.Colors.muted or Theme.Colors.text))
    row.status:ClearAllPoints(); row.status:SetPoint("LEFT", row, "LEFT", layout.optionNameWidth + pad, 0)
    row.status:SetWidth(math.max(1, layout.statusWidth - pad * 2)); row.status:SetText(row.statusText)
    row.auto:ClearAllPoints(); row.auto:SetPoint("LEFT", row, "LEFT", Snap(row, layout.auto), 0)
    SetPriorityState(row.auto, layout.key ~= nil, RowRank(row, layout.key))
    row:Show()
    return Theme.Table.rowHeight
end

-- Option rows: this menu's options, then (2026-12-05) one 交付任务 and one
-- 接取任务 row when the menu also has options, so this NPC's list can rank
-- the quest steps against its dialogue and services ("1 商店, 2 交付任务").
local STEP_TEXT_KEYS = { turnInAll = "NPC.STEP_TURN_IN", acceptAll = "NPC.STEP_ACCEPT" }

local function OptionItems(quests)
    local items = {}
    for _, option in ipairs(YQB.NPCInteraction.GetOptions()) do
        items[#items + 1] = { kind = "option", option = option, text = option.text, type = option.type }
    end
    if #items > 0 and quests > 0 then
        for _, step in ipairs({ "turnInAll", "acceptAll" }) do
            items[#items + 1] = { kind = "step", step = step, text = YQB.T(STEP_TEXT_KEYS[step]), type = step }
        end
    end
    return items
end

-- Muted 已保存（本次未出现） rows, one per priority entry this menu cannot
-- show: an option that is not listed, or a quest that is not 可交 / offered
-- as saved.  Each keeps its rank.
local function MissingItems(list, items, stepsShown)
    local result = {}
    local options = YQB.NPCInteraction.GetOptions()
    for rank, entry in ipairs(list) do
        local item
        if STEP_TEXT_KEYS[entry.kind] then
            if not stepsShown then
                item = { kind = "missing", rank = rank, type = entry.kind, text = YQB.T(STEP_TEXT_KEYS[entry.kind]) }
            end
        elseif entry.kind == "option" then
            if #YQB.NPCChoices.MatchOptions(entry, options) == 0 then
                item = { kind = "missing", rank = rank, text = entry.optionText, type = entry.optionType or "other" }
            end
        else
            local id, title, present = tonumber(entry.questID), nil, false
            for _, row in ipairs(items) do
                if row.id == id then
                    title = row.title
                    if (entry.kind == "turnIn" and row.status == "complete")
                        or (entry.kind == "accept" and row.status == "notTaken" and row.offered) then present = true end
                end
            end
            if not present then
                item = { kind = "missing", rank = rank, type = entry.kind, text = title or YQB.GetQuestName(id) or tostring(id) }
            end
        end
        if item then result[#result + 1] = item end
    end
    return result
end

local function Render(_, content, width)
    local items = YQB.NPCInteraction.GetRows()
    local key = NPCKey()
    local list = key and YQB.NPCChoices.GetList(key) or {}
    -- Quest-step rows only when this menu has quests they can act on
    -- (可交, or 未接 offered now); catalog-only rows do not count.
    local actionable = 0
    for _, item in ipairs(items) do
        if item.status == "complete" or item.offered then actionable = actionable + 1 end
    end
    local optionItems = OptionItems(actionable)
    local liveOptions = #optionItems
    local stepsShown = false
    for _, item in ipairs(optionItems) do if item.kind == "step" then stepsShown = true end end
    -- While a service window of this NPC is shown (2026-12-02) there is no
    -- live gossip menu: the 对话与服务 section lists the saved priority
    -- entries as 「已保存：…」 rows.  Otherwise the section only exists when
    -- the menu has options; without them the missing rows close the 任务
    -- section instead.
    local service = YQB.NPCInteraction.GetService and YQB.NPCInteraction.GetService()
    local missing = MissingItems(list, items, stepsShown)
    local hasQuests = #items > 0
    local settings = YQB.GetPanelSettings()
    if settings.hideCompleted then
        local visible = {}
        for _, item in ipairs(items) do
            if item.status ~= "done" then visible[#visible + 1] = item end
        end
        items = visible
    end
    local questMissing = {}
    for _, item in ipairs(missing) do
        if service then
            item.saved = true
            optionItems[#optionItems + 1] = item
        elseif liveOptions > 0 then optionItems[#optionItems + 1] = item
        elseif #items > 0 then questMissing[#questMissing + 1] = item end
    end
    if header then header:Hide() end
    if externalHeader then externalHeader:Hide() end
    if dialogueHeader then dialogueHeader:Hide() end
    if stateLine then stateLine:Hide() end
    for _, row in ipairs(rows) do row:Hide() end
    for _, row in ipairs(optionRows) do row:Hide() end
    -- No quests and no options: Core shows the empty text.
    if hideCompleted then hideCompleted:Hide() end
    if not hasQuests and #optionItems == 0 then return 0 end
    local top = 0
    if YQB.AutoQuest then
        stateLine = stateLine or Theme:CreateText(content, Theme.Font.assist, Theme.Colors.muted, "LEFT")
        stateLine:ClearAllPoints()
        stateLine:SetPoint("TOPLEFT", content, "TOPLEFT", Theme.Table.cellPadding, 0)
        stateLine:SetWidth(math.max(1, width - Theme.Table.cellPadding * 2))
        stateLine:SetWordWrap(true)
        stateLine:SetText(YQB.AutoQuest.GetStateText())
        stateLine:Show()
        top = math.ceil(stateLine:GetStringHeight() or Theme.Size.standard) + Theme.Space.xs
    end
    if hasQuests then
        if not hideCompleted then hideCompleted = Panel.CreateCompletedFilter(content) end
        hideCompleted.label:SetText(YQB.T("NPC.HIDE_COMPLETED"))
        hideCompleted:SetChecked(settings.hideCompleted)
        hideCompleted:ClearAllPoints()
        hideCompleted:SetPoint("TOPLEFT", content, "TOPLEFT", Theme.Table.cellPadding, -top)
        hideCompleted:SetWidth(width - Theme.Table.cellPadding * 2)
        hideCompleted:Show()
        top = top + hideCompleted:GetHeight() + Theme.Space.xs
    end
    local statusWidth, checkWidth, autoWidth = Columns()
    local offset = math.floor((checkWidth - CHECK_HIT) / 2)
    local autoOffset = math.floor((autoWidth - RANK_WIDTH) / 2)
    local autoX = width - autoWidth
    local layout = {
        statusWidth = statusWidth, key = key,
        nameWidth = math.max(1, width - statusWidth - checkWidth * 2 - autoWidth),
        optionNameWidth = math.max(1, width - statusWidth - autoWidth),
        auto = autoX + autoOffset,
    }
    layout.character = layout.nameWidth + statusWidth + offset
    layout.global = layout.nameWidth + statusWidth + checkWidth + offset
    if #optionItems > 0 then
        dialogueHeader = dialogueHeader or CreateHeader(content)
        top = top + LayoutHeader(dialogueHeader, top, width, YQB.T("NPC.SECTION_DIALOGUE"),
            { auto = { x = autoX, width = autoWidth, key = "NPC.COLUMN_PRIORITY" } })
        for index, item in ipairs(optionItems) do
            optionRows[index] = optionRows[index] or CreateOptionRow(content)
            top = top + LayoutOptionRow(optionRows[index], index, item, top, width, layout)
        end
        if #items > 0 then top = top + Theme.Space.xs end
    end
    if #items > 0 then
        header = header or CreateHeader(content)
        local questColumns = {
            character = { x = layout.nameWidth + statusWidth, width = checkWidth, key = "NPC.COLUMN_CHARACTER" },
            global = { x = layout.nameWidth + statusWidth + checkWidth, width = checkWidth, key = "NPC.COLUMN_GLOBAL" },
            auto = { x = autoX, width = autoWidth, key = "NPC.COLUMN_PRIORITY" },
        }
        if items[1].status ~= "external" then
            top = top + LayoutHeader(header, top, width, YQB.T("NPC.SECTION_QUESTS"), questColumns)
        end
        for index, item in ipairs(items) do
            if item.status == "external" and (index == 1 or items[index - 1].status ~= "external") then
                externalHeader = externalHeader or CreateHeader(content)
                local prefix = collapsedNPC == key and "+ " or "− "
                top = top + LayoutHeader(externalHeader, top, width, prefix .. YQB.T("NPC.STATUS_EXTERNAL")
                    .. " (" .. (#items - index + 1) .. ")", questColumns)
                externalHeader:EnableMouse(true)
                externalHeader:SetScript("OnMouseUp", function()
                    if collapsedNPC == key then collapsedNPC = nil else collapsedNPC = key end
                    Panel.Refresh()
                end)
                if collapsedNPC == key then break end
            end
            rows[index] = rows[index] or CreateRow(content)
            top = top + LayoutRow(rows[index], index, item, top, width, layout)
        end
        for offsetIndex, item in ipairs(questMissing) do
            local index = #optionItems + offsetIndex
            optionRows[index] = optionRows[index] or CreateOptionRow(content)
            top = top + LayoutOptionRow(optionRows[index], #items + offsetIndex, item, top, width, layout)
        end
    end
    return top
end

local function Title()
    local npc = YQB.NPCInteraction.GetNPC()
    return npc and npc.name or YQB.T("PAGE.TITLE")
end

-- ---------------------------------------------------------------------------
-- Expansion default (plan §3.1 items 4-5)
-- ---------------------------------------------------------------------------
-- The panel follows the NPC dialog: Core closes it with the host.  When a
-- new interaction shows a host, the saved default decides whether the panel
-- opens.  Only the player's own toggles (entry button, ×) record the last
-- state; collapses caused by the host hiding or by this file do not.

-- Native dialogs plus known replacement dialogs.  DialogueUI mutes and hides
-- GossipFrame/QuestFrame and shows its own DUIQuestFrame (user test,
-- 2026-12-01); Core resolves the name once that addon has loaded.  Service
-- windows opened from the NPC (MerchantFrame, BankFrame, ClassTrainerFrame,
-- TaxiFrame, FlightMapFrame where the client has it) are hosts too, so the
-- panel stays reachable when a priority entry or 服务直达 skips the menu
-- (user report 2026-12-02).  Load-on-demand frames resolve late.
local HOSTS = {}
for _, name in ipairs(YQB.NPCInteraction.DIALOG_FRAMES) do HOSTS[#HOSTS + 1] = name end
for _, name in ipairs(YQB.NPCInteraction.SERVICE_FRAMES) do HOSTS[#HOSTS + 1] = name end
local hookedHosts = {}
local interactionOpen, pendingDefault

local function HostShown(host)
    return type(host) == "table" and type(host.IsShown) == "function" and host:IsShown() == true
end

local function AnyHostShown()
    for _, name in ipairs(HOSTS) do
        if HostShown(_G[name]) then return true end
    end
    return false
end

local function ApplyDefault()
    if not (handle and pendingDefault) then return end
    if YQB.GetPanelDefaultExpanded() then
        if handle:IsExpanded() or handle:Expand() then pendingDefault = nil end
    else
        handle:Collapse()
        pendingDefault = nil
    end
end

local function OnHostShow()
    -- Gossip -> quest detail of the same interaction keeps the current state.
    if not interactionOpen then
        interactionOpen = true
        pendingDefault = true
    end
    ApplyDefault()
end

-- Next frame, with no dialog shown: the interaction is over.  Core is asked
-- to re-check its host too, because its own OnHide hook may have been
-- dropped (see HookHosts).
local function FinishIfClosed()
    if AnyHostShown() then return false end
    interactionOpen, pendingDefault = nil, nil
    if handle then handle:Refresh() end
    return true
end

local function OnHostHide()
    if C_Timer and C_Timer.After then C_Timer.After(0, FinishIfClosed) else FinishIfClosed() end
end

-- GOSSIP_CLOSED / QUEST_FINISHED: the hook-independent close path.
-- DialogueUI hides its frame 0.1 s after GOSSIP_CLOSED and 0.03–0.5 s after
-- QUEST_FINISHED (DialogueUI Code/Core.lua EL:OnEvent, DialogueUI.lua
-- GetQuestFinishedDelay), so the host is checked on the next frame and again
-- after those delays.  A dialog that is shown again (next interaction or the
-- NPC's list returning) simply makes the checks do nothing.
local CLOSE_CHECKS = { 0, 0.15, 0.6 }
local closeTicket

local function OnCloseEvent()
    local ticket = {}
    closeTicket = ticket
    if not (C_Timer and C_Timer.After) then
        FinishIfClosed()
        return
    end
    for _, delay in ipairs(CLOSE_CHECKS) do
        C_Timer.After(delay, function()
            if closeTicket == ticket and FinishIfClosed() then closeTicket = nil end
        end)
    end
end

-- DialogueUI's GhostCatcher calls SetScript("OnHide", ...) on DUIQuestFrame
-- on every show and while hiding, which drops all HookScript hooks on
-- OnHide (user test 2026-12-01: the panel stayed open after the dialog
-- closed).  For replacement hosts the OnHide hook is re-installed on each
-- OnShow (hooks run after the frame's own OnShow script, i.e. after the
-- reset); a token makes a hook that survived a show a no-op.  Native frames
-- are hooked once.  The close events above stay the authoritative path,
-- because the reset made while hiding can drop the hook for that hide.
local REHOOK_ON_SHOW = { DUIQuestFrame = true }
local hideTokens = {}

local function HookHide(name, host)
    local token = {}
    hideTokens[name] = token
    host:HookScript("OnHide", function()
        if hideTokens[name] == token then OnHostHide() end
    end)
end

local function HookHosts()
    for _, name in ipairs(HOSTS) do
        local host = _G[name]
        if not hookedHosts[name] and type(host) == "table" and type(host.HookScript) == "function" then
            hookedHosts[name] = true
            host:HookScript("OnShow", function(self)
                if REHOOK_ON_SHOW[name] then HookHide(name, self) end
                OnHostShow()
            end)
            HookHide(name, host)
            if HostShown(host) then OnHostShow() end
        end
    end
end


function Panel.Refresh()
    if not handle then return end
    handle:Refresh()
    ApplyDefault()
end

function Panel.GetHandle() return handle end

local function IsAvailable()
    local interaction = YQB.NPCInteraction
    if not interaction.IsAvailable() then return false end
    if not interaction.GetService() then return true end
    local key = NPCKey()
    return (key and #YQB.NPCChoices.GetList(key) > 0) or #interaction.GetRows() > 0
end

function Panel.Initialize()
    if handle then return handle end
    handle = Core.AttachedPanel:Register(PANEL_ID, {
        addonName = "YiboNPCInteract",
        hosts = HOSTS,
        render = Render,
        icon = ICON,
        title = Title,
        tooltipTitle = "YiboNPCInteract",
        tooltipText = function() return YQB.T("NPC.TOOLTIP") end,
        emptyText = function() return YQB.T("NPC.EMPTY") end,
        width = PanelWidth,
        isAvailable = IsAvailable,
    })
    -- Only the player's own toggles record the last state: the entry button
    -- (Handle:Toggle) and × (the panel's close button).  Core's host-hide
    -- path (OnHostHidden -> panel:Hide -> onCollapse) never reaches these.
    local toggle = handle.Toggle
    handle.Toggle = function(self, ...)
        local result = toggle(self, ...)
        YQB.SetPanelLastExpanded(self:IsExpanded())
        return result
    end
    local close = handle:GetPanel().close
    local closeClick = close and close:GetScript("OnClick")
    if closeClick then
        close:SetScript("OnClick", function(...)
            closeClick(...)
            YQB.SetPanelLastExpanded(false)
        end)
    end
    -- Enabled by Bootstrap once the whole addon has initialized.
    handle:SetEnabled(YQB.initialized == true)
    YQB.NPCInteraction.AddListener(Panel.Refresh)
    HookHosts()
    -- Replacement dialogs (DialogueUI) may load at any time, also after
    -- login, so keep listening to ADDON_LOADED until every host is hooked.
    local function AllHooked()
        for _, name in ipairs(HOSTS) do
            if not hookedHosts[name] then return false end
        end
        return true
    end
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:RegisterEvent("PLAYER_LOGIN")
    loader:SetScript("OnEvent", function(self)
        HookHosts()
        if AllHooked() then self:UnregisterAllEvents() end
    end)
    local closer = CreateFrame("Frame")
    closer:RegisterEvent("GOSSIP_CLOSED")
    closer:RegisterEvent("QUEST_FINISHED")
    for _, event in ipairs(YQB.NPCInteraction.SERVICE_CLOSE_EVENTS) do YQB.NPCInteraction.RegisterOptional(closer, event) end
    closer:SetScript("OnEvent", OnCloseEvent)
    return handle
end

function Panel.SetEnabled(enabled)
    if not handle then return end
    handle:SetEnabled(enabled)
    if enabled then ApplyDefault() end
end
