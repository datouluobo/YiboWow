local name, Addon = ...
local T = Addon.Text
local icon = "Interface\\AddOns\\YiboHunterPets\\Media\\YiboHunterPetsIcon"

-- Main window: one table of all 152 ranks grouped by ability, with filters.
-- Hover preview: tracked items grouped by hunter. Both read Tracking/View state.

local ROW = { group = 28, rank = 26, beast = 26, beasthead = 24, sort = 32, gap = 6 }
local INDENT = 16
local view = { characterID = nil }

local function Theme() return Addon.core.UITheme end

local function Notify() Addon.NotifyChanged() end

local function Measure(size, text) return Theme():MeasureText(size, text) end

local function ApplyColor(text, color)
    text:SetTextColor(color[1], color[2], color[3], color[4] or 1)
end

local function Background(frame, color, alpha)
    if not frame.bg then
        frame.bg = frame:CreateTexture(nil, "BACKGROUND")
        frame.bg:SetAllPoints()
    end
    frame.bg:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1)
    frame.bgColor = color
end

-- Characters ----------------------------------------------------------------

local function Eligible(characters, preview)
    local result = {}
    for _, character in ipairs(characters or {}) do
        local record = character.class == "HUNTER" and Addon.Record(character.id)
        if record and (not preview or next(record.tracked) ~= nil) then result[#result + 1] = character end
    end
    return result
end
Addon.EligibleCharacters = Eligible

local function FormatCharacter(character)
    local core = Addon.core
    return core.Characters:FormatName(character) or character.name or "?"
end

local function SelectCharacter(characters)
    local current = Addon.CurrentID()
    local wanted = view.characterID
    local first
    for _, character in ipairs(characters) do
        first = first or character
        if character.id == wanted then return character end
    end
    for _, character in ipairs(characters) do
        if character.id == current then view.characterID = current; return character end
    end
    view.characterID = first and first.id or nil
    return first
end

-- Columns -----------------------------------------------------------------

local SLOT_TEXT = { active = "slotActive", stable1 = "slotStable1", stable2 = "slotStable2" }

local function Pad() return Theme().Table.cellPadding * 2 + Theme().Table.iconTextRasterTolerance end

local function MaxWidth(font, list)
    local width = 0
    for _, text in ipairs(list) do width = math.max(width, Measure(font, text)) end
    return width + Pad()
end

-- Language-dependent minimum widths, measured once per language.
local function ColumnWidths()
    local font = Theme().Font.body
    local rankTexts, requireTexts = { T("colRank") }, { T("colRequire") }
    for _, id in Addon.EachRank() do
        rankTexts[#rankTexts + 1] = Addon.RankLabel(id)
    end
    requireTexts[#requireTexts + 1] = T("requirement", 60, 25)
    local petTexts = { T("slotActive"), T("slotStable1"), T("petTrainable"), T("petNeedHunter"), T("petHunterUnknown"),
        T("petLevel", 60), T("petPoints", 25), T("petUnread"), T("petUnknown"), T("petBlocked") }
    local trackTexts = { T("colTrack"), T("trackNone"), T("trackHunter"), T("trackPet", "Wwwwwww") }
    return {
        rank = math.min(MaxWidth(font, rankTexts), 240),
        require = MaxWidth(font, requireTexts),
        hunter = MaxWidth(font, { T("colHunter"), T("known"), T("unlearned"), T("unknown") }),
        pet = math.min(MaxWidth(font, petTexts), 130),
        where = MaxWidth(font, { T("colWhere"), T("whereBeasts", 20) .. "  +", T("whereTrainer") }) + 8,
        track = math.min(MaxWidth(font, trackTexts) + 20, 170),
    }
end

local PET_HEADER_MAX = 200
local function PetHeaderSecond(record, slot)
    local pet, read = Addon.PetInSlot(record, slot)
    if not pet then return T(read and "petEmpty" or "petUnread") end
    return T("petHeaderName", Addon.PetDisplayName(pet), tostring(pet.level or "?"))
end

-- Every column keeps its measured minimum; the remaining width is shared out
-- by weight among the data columns so the table fills the window. The
-- "where" and "track" controls keep their measured width and stay adjacent.
local WEIGHTS = { rank = 2, require = 1, hunter = 1, active = 1.5, stable1 = 1.5, stable2 = 1.5, where = 0, track = 0 }
local ORDER = { "rank", "require", "hunter", "active", "stable1", "stable2", "where", "track" }

local function Layout(width, record)
    local w = Addon.widthCache
    if not w or w.language ~= Addon.core.Locale:GetLanguage() then
        w = ColumnWidths()
        w.language = Addon.core.Locale:GetLanguage()
        Addon.widthCache = w
    end
    local minimum = { rank = w.rank, require = w.require, hunter = w.hunter, where = w.where, track = w.track }
    local fixed, weights = 0, 0
    for _, slot in ipairs(Addon.PET_SLOTS) do minimum[slot] = w.pet end
    for _, key in ipairs(ORDER) do fixed, weights = fixed + minimum[key], weights + WEIGHTS[key] end
    local extra = math.max(0, (width or 0) - fixed)
    -- Spare width first lets each pet header show its full second line, then
    -- the rest is shared by weight.
    local widths = {}
    for _, key in ipairs(ORDER) do widths[key] = minimum[key] end
    for _, slot in ipairs(Addon.PET_SLOTS) do
        local wanted = record and math.min(Measure(Theme().Font.assist, PetHeaderSecond(record, slot)) + Pad(), PET_HEADER_MAX) or 0
        local grow = math.min(extra, math.max(0, wanted - widths[slot]))
        widths[slot], extra = widths[slot] + grow, extra - grow
    end
    local columns, x = {}, 0
    for _, key in ipairs(ORDER) do
        local columnWidth = math.floor(widths[key] + extra * WEIGHTS[key] / weights)
        columns[key] = { x = x, w = columnWidth }
        columns[#columns + 1] = key
        x = x + columnWidth
    end
    columns.total = x
    columns.min = fixed
    return columns
end

-- Beast sub-table: measured from the beasts of the expanded rank; the action
-- column follows the data columns directly.
local BEAST_COLUMNS = { "name", "family", "level", "zone", "coords", "class", "action" }
local BEAST_TITLES = { name = "colBeastName", family = "colBeastFamily", level = "colBeastLevel", zone = "colBeastZone",
    coords = "colBeastCoords", class = "colBeastClass", action = "colBeastAction" }

local function BeastCells(entry)
    local beast = entry.beast
    local coords = beast.coords or {}
    local zone = entry.zone or T("beastUnknownZone")
    if entry.here then zone = zone .. " · " .. T("beastHere") end
    return {
        name = entry.verifiedTeaching and (entry.name .. " · " .. entry.verifiedTeaching) or entry.name,
        family = beast.family and Addon.FamilyName(beast.family) or T("unknownValue"),
        level = Addon.LevelText(beast),
        zone = zone,
        coords = (coords[1] and coords[2]) and T("beastCoords", coords[1], coords[2]) or T("beastNoCoords"),
        class = Addon.BeastClassText(beast) or "",
    }
end

local function MarkWidth() return Measure(Theme().Font.body, T("mapMark")) + 20 end

local function BeastLayout(beasts, available, markable)
    local theme = Theme()
    local widths = {}
    for _, key in ipairs(BEAST_COLUMNS) do
        widths[key] = key == "action" and 0 or Measure(theme.Font.assist, T(BEAST_TITLES[key]))
    end
    for _, entry in ipairs(beasts) do
        for key, text in pairs(BeastCells(entry)) do widths[key] = math.max(widths[key], Measure(theme.Font.body, text)) end
    end
    if markable then widths.action = math.max(MarkWidth(), Measure(theme.Font.assist, T("colBeastAction"))) end
    local total = 0
    for _, key in ipairs(BEAST_COLUMNS) do
        if widths[key] > 0 then widths[key] = widths[key] + Pad() end
        total = total + widths[key]
    end
    -- Too narrow: shorten name and zone first (full text stays in the row tooltip).
    local over = total - available
    for _, key in ipairs({ "zone", "name" }) do
        if over > 0 then
            local floor = theme.Font.body * 6 + Pad()
            local cut = math.min(over, math.max(0, widths[key] - floor))
            widths[key], over = widths[key] - cut, over - cut
        end
    end
    local columns, x = {}, 0
    for _, key in ipairs(BEAST_COLUMNS) do
        columns[key] = { x = x, w = widths[key] }
        x = x + widths[key]
    end
    columns.total = x
    return columns
end

local function Place(region, row, column, height)
    region:ClearAllPoints()
    local pad = Theme().Table.cellPadding
    region:SetPoint("TOPLEFT", row, "TOPLEFT", column.x + pad, 0)
    region:SetSize(math.max(1, column.w - pad * 2), height)
end

-- Toolbar -------------------------------------------------------------------

local function DropdownOptions(prefix, values)
    local options = {}
    for _, value in ipairs(values) do options[#options + 1] = { value = value[1], label = T(value[2]) } end
    return options
end

local FILTER_MENUS = {
    { key = "source", options = { { "all", "sourceAll" }, { "trainer", "sourceTrainer" }, { "wild", "sourceWild" } } },
    { key = "hunter", options = { { "all", "hunterAll" }, { "known", "hunterKnown" }, { "unlearned", "hunterUnlearned" } } },
    { key = "pet", options = { { "all", "petAll" }, { "active", "petActive" }, { "stable1", "petStable1" }, { "stable2", "petStable2" } } },
    { key = "status", options = { { "all", "statusAll" }, { "trainable", "statusTrainable" }, { "blocked", "statusBlocked" }, { "known", "statusKnown" } } },
    { key = "level", options = { { "all", "levelAll" }, { "pet", "levelPet" } } },
}

local function FitDropdown(dropdown, options)
    local width = 0
    for _, option in ipairs(options) do width = math.max(width, Measure(Theme().Font.body, option.label)) end
    dropdown:SetWidth(width + 40)
end

local function CreateToolbar(page)
    local theme = Theme()
    page.tools = {}
    page.characterSelect = theme:CreateDropdown(page, 180, {}, "character")
    page.characterSelect:SetMenuPageSize(12)
    page.characterSelect:SetOnValueChanged(function(value) view.characterID = value; Notify() end)
    page.tools[#page.tools + 1] = page.characterSelect
    page.search = theme:CreateInput(page, { width = 210, placeholder = T("searchPlaceholder"), clearable = true,
        OnChanged = function(value, userInput)
            if userInput then Addon.Filters().search = value or ""; Notify() end
        end,
        clearButtonOptions = { OnClear = function() Addon.Filters().search = ""; Notify() end } })
    page.tools[#page.tools + 1] = page.search
    page.filterMenus = {}
    for _, menu in ipairs(FILTER_MENUS) do
        local options = DropdownOptions(menu.key, menu.options)
        local dropdown = theme:CreateDropdown(page, 140, options)
        FitDropdown(dropdown, options)
        dropdown:SetOnValueChanged(function(value) Addon.Filters()[menu.key] = value; Notify() end)
        page.filterMenus[menu.key] = dropdown
        page.tools[#page.tools + 1] = dropdown
    end
    page.trackedOnly = theme:CreateCheckbox(page, T("onlyTracked"))
    page.trackedOnly:SetWidth(Measure(theme.Font.body, T("onlyTracked")) + 32)
    page.trackedOnly:SetScript("OnClick", function(control)
        Addon.Filters().tracked = not control:GetChecked()
        Notify()
    end)
    page.tools[#page.tools + 1] = page.trackedOnly
    page.clear = theme:CreateButton(page, Measure(theme.Font.body, T("clearFilters")) + 24, T("clearFilters"), "secondary")
    page.clear:SetScript("OnClick", function() Addon.ClearFilters(); page.search:SetValue(""); Notify() end)
    page.tools[#page.tools + 1] = page.clear
    page.summary = theme:CreateText(page, theme.Font.assist, theme.Colors.muted, "LEFT")
end

-- Flow toolbar controls left to right, wrapping when the row is full.
local function FlowToolbar(page, width)
    local theme = Theme()
    local inset, gap, rowHeight = theme.Geometry.mainInset, theme.Space.xxs, theme.Size.standard
    local x, y = 0, 0
    for _, control in ipairs(page.tools) do
        local w = control:GetWidth()
        if x > 0 and x + w > width then x, y = 0, y + rowHeight + gap end
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", page, "TOPLEFT", inset + x, -(inset + y))
        x = x + w + gap
    end
    local summaryWidth = Measure(theme.Font.assist, page.summary:GetText() or "")
    if x > 0 and x + summaryWidth > width then x, y = 0, y + rowHeight + gap end
    page.summary:ClearAllPoints()
    page.summary:SetPoint("TOPLEFT", page, "TOPLEFT", inset + x + theme.Space.xs, -(inset + y))
    page.summary:SetSize(math.max(1, width - x - theme.Space.xs), rowHeight)
    return y + rowHeight
end

-- Header --------------------------------------------------------------------

local function PetHeaderLines(record, slot)
    local pet, read = Addon.PetInSlot(record, slot)
    local title = T(SLOT_TEXT[slot])
    if not pet then
        return title, PetHeaderSecond(record, slot), { T(read and "petEmpty" or "petUnreadHint") }
    end
    local family = pet.family and Addon.FamilyName(pet.family) or pet.familyName or T("unknownValue")
    local line1 = T("petHeader", Addon.PetDisplayName(pet), family, tostring(pet.level or "?"))
    local at = pet.at and date("%m-%d %H:%M", pet.at) or ""
    local line2 = type(pet.trainingPoints) == "number" and T("petHeaderPoints", pet.trainingPoints, at) or T("petHeaderTime", at)
    return title, PetHeaderSecond(record, slot), { line1, line2 }
end

local function CreateHeader(page)
    local theme = Theme()
    page.header = CreateFrame("Frame", nil, page)
    Background(page.header, theme.Colors.toolbar)
    page.header.cells = {}
    for _, key in ipairs(ORDER) do
        local cell = CreateFrame("Frame", nil, page.header)
        cell:EnableMouse(true)
        cell.title = theme:CreateText(cell, theme.Font.body, theme.Colors.muted, "LEFT")
        cell.sub = theme:CreateText(cell, theme.Font.assist, theme.Colors.muted, "LEFT")
        page.header.cells[key] = cell
    end
    page.header.rule = theme:CreatePixelRule(page.header, "horizontal", { color = theme.Colors.lineSoft })
    page.header.rule:SetPoint("BOTTOMLEFT"); page.header.rule:SetPoint("BOTTOMRIGHT")
end

local function RefreshHeader(page, record, columns)
    local theme = Theme()
    local height = theme.Size.double
    local titles = { rank = "colRank", require = "colRequire", hunter = "colHunter", where = "colWhere", track = "colTrack" }
    for key, cell in pairs(page.header.cells) do
        local column = columns[key]
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", page.header, "TOPLEFT", column.x + theme.Table.cellPadding, 0)
        cell:SetSize(math.max(1, column.w - theme.Table.cellPadding * 2), height)
        cell.title:ClearAllPoints(); cell.sub:ClearAllPoints()
        if titles[key] then
            -- Single-line titles sit on the vertical centre of the double header.
            cell.title:SetPoint("LEFT", cell, "LEFT", 0, 0); cell.title:SetPoint("RIGHT", cell, "RIGHT", 0, 0)
            cell.title:SetHeight(height)
            cell.title:SetText(T(titles[key])); cell.sub:SetText(""); cell.sub:Hide()
            theme:ClearTooltip(cell)
        else
            -- Pet columns: line 1 slot name, line 2 pet name and level.
            cell.title:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, -3); cell.title:SetPoint("TOPRIGHT", cell, "TOPRIGHT", 0, -3)
            cell.title:SetHeight(theme.Font.body + 4)
            cell.sub:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", 0, 4); cell.sub:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", 0, 4)
            cell.sub:SetHeight(theme.Font.assist + 4)
            local title, sub, lines = PetHeaderLines(record, key)
            cell.title:SetText(title); cell.sub:SetText(sub); cell.sub:Show()
            theme:BindTooltip(cell, title .. " · " .. sub, lines)
        end
    end
end

-- Rows ----------------------------------------------------------------------

local function HideTooltip()
    if not GameTooltip then return end
    GameTooltip:Hide()
    if GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
end

-- Whole-row hover: the same quiet white overlay Core uses for its list rows
-- and navigation. A child control keeps the row lit while the mouse is inside.
local function LeaveRow(row)
    if row.IsMouseOver and row:IsMouseOver() then return end
    row.hover:Hide()
    if row.tooltipShown then row.tooltipShown = nil; HideTooltip() end
end

local function BindRowHover(row)
    row.hover = row:CreateTexture(nil, "BORDER")
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(1, 1, 1, 0.055)
    row.hover:Hide()
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        if self.ShowRowTooltip then self.tooltipShown = self:ShowRowTooltip() end
    end)
    row:SetScript("OnLeave", LeaveRow)
end

local function KeepRowHover(row, control)
    control:HookScript("OnEnter", function() row.hover:Show() end)
    control:HookScript("OnLeave", function() LeaveRow(row) end)
end

-- Rows of the expanded block sit on the panel surface behind a left rule.
local function PanelChrome(row)
    local theme = Theme()
    row.rule = theme:CreatePixelRule(row, "vertical", { color = theme.Colors.line })
    row.rule:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.rule:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
end

local function BeastTooltip(row)
    local theme, entry = Theme(), row.entry
    if not entry then return false end
    local cells = BeastCells(entry)
    local coords = entry.beast.coords or {}
    local lines = {
        { kind = "pair", label = T("colBeastFamily"), value = cells.family },
        { kind = "pair", label = T("colBeastLevel"), value = cells.level },
        { kind = "pair", label = T("colBeastZone"), value = cells.zone },
        { kind = "pair", label = T("colBeastCoords"), value = T("beastCoordCount", math.floor(#coords / 2)) },
    }
    if entry.verifiedTeaching then
        lines[#lines + 1] = { text = entry.verifiedTeaching, color = theme.Colors.success }
    end
    if cells.class ~= "" then lines[#lines + 1] = { kind = "pair", label = T("colBeastClass"), value = cells.class } end
    local others = {}
    for _, id in ipairs(Addon.TeachesOf(entry.id) or {}) do
        if id ~= row.rankID then others[#others + 1] = Addon.RankLabel(id) end
    end
    lines[#lines + 1] = { kind = "spacer" }
    if #others > 0 then
        lines[#lines + 1] = { kind = "section", text = T("beastAlsoTeaches") }
        for _, label in ipairs(others) do lines[#lines + 1] = { text = label, color = theme.Colors.text } end
    else
        lines[#lines + 1] = { text = T("beastTeachesOnly"), color = theme.Colors.muted }
    end
    return theme:ShowTooltip(row, entry.name, lines)
end

local PROVIDER_LABELS = { tomtom = "providerTomTom", waypointui = "providerWaypointUI", handynotes = "providerHandyNotes" }

local function MarkTooltip(button)
    local lines = { T("mapMarkHint") }
    for _, key in ipairs(Addon.Maps.EnabledProviders()) do lines[#lines + 1] = "· " .. T(PROVIDER_LABELS[key]) end
    Theme():ShowTooltip(button, T("mapMark"), lines)
end

local function NewRow(page, kind)
    local theme = Theme()
    local row = CreateFrame("Frame", nil, page.content)
    row.kind = kind
    if kind == "group" then
        Background(row, theme.Colors.toolbar, 0.7)
        row.text = theme:CreateText(row, theme.Font.body, theme.Colors.text, "LEFT")
        row.text:SetPoint("LEFT", theme.Table.cellPadding, 0); row.text:SetPoint("RIGHT", -theme.Table.cellPadding, 0)
        row:EnableMouse(true)
    elseif kind == "rank" then
        Background(row, theme.Colors.row)
        BindRowHover(row)
        row.cells = {}
        for _, key in ipairs({ "rank", "require", "hunter", "active", "stable1", "stable2" }) do
            row.cells[key] = theme:CreateText(row, theme.Font.body, theme.Colors.text, "LEFT")
        end
        row.where = theme:CreateButton(row, 100, "", "disclosure")
        row.where:SetHeight(ROW.rank - 4)
        row.where.label:ClearAllPoints(); row.where.label:SetPoint("LEFT", 6, 0); row.where.label:SetPoint("RIGHT", -6, 0)
        row.where.label:SetJustifyH("LEFT")
        row.where:SetScript("OnClick", function(control)
            Addon.expandedRank = Addon.expandedRank ~= control.rankID and control.rankID or nil
            Notify()
        end)
        KeepRowHover(row, row.where)
        row.whereText = theme:CreateText(row, theme.Font.body, theme.Colors.muted, "LEFT")
        row.track = theme:CreateDropdown(row, 120, {})
        row.track:SetHeight(ROW.rank - 2)
        row.track:SetOnValueChanged(function(value)
            local goal = value
            if value == "none" then goal = nil end
            Addon.SetTracked(view.characterID, row.rankID, goal)
        end)
        KeepRowHover(row, row.track)
    elseif kind == "beast" then
        Background(row, theme.Colors.row)
        BindRowHover(row)
        PanelChrome(row)
        row.ShowRowTooltip = BeastTooltip
        row.cells = {}
        for _, key in ipairs(BEAST_COLUMNS) do
            if key ~= "action" then row.cells[key] = theme:CreateText(row, theme.Font.body, theme.Colors.text, "LEFT") end
        end
        row.mark = theme:CreateButton(row, MarkWidth(), T("mapMark"), "secondary")
        row.mark:SetHeight(ROW.beast - 4)
        row.mark:SetScript("OnClick", function(control)
            Addon.Maps.Mark(control.entry, control.rankID)
            Notify()
        end)
        row.mark:HookScript("OnEnter", MarkTooltip)
        row.mark:HookScript("OnLeave", HideTooltip)
        KeepRowHover(row, row.mark)
        row.bottom = theme:CreatePixelRule(row, "horizontal", { color = theme.Colors.lineSoft })
        row.bottom:SetPoint("BOTTOMLEFT"); row.bottom:SetPoint("BOTTOMRIGHT")
    elseif kind == "beasthead" then
        Background(row, theme.Colors.toolbar)
        PanelChrome(row)
        row.cells = {}
        for _, key in ipairs(BEAST_COLUMNS) do
            row.cells[key] = theme:CreateText(row, theme.Font.assist, theme.Colors.muted, "LEFT")
            row.cells[key]:SetText(T(BEAST_TITLES[key]))
        end
    else -- sort: toolbar at the top of the expanded panel
        Background(row, theme.Colors.panel)
        PanelChrome(row)
        row.level = theme:CreateButton(row, Measure(theme.Font.body, T("beastSortLevel")) + 24, T("beastSortLevel"), "view")
        row.zone = theme:CreateButton(row, Measure(theme.Font.body, T("beastSortZone")) + 24, T("beastSortZone"), "view")
        row.level:SetHeight(ROW.sort - 6); row.zone:SetHeight(ROW.sort - 6)
        row.level:SetScript("OnClick", function() Addon.Filters().beastSort = "level"; Notify() end)
        row.zone:SetScript("OnClick", function() Addon.Filters().beastSort = "zone"; Notify() end)
        row.clearNav = theme:CreateButton(row, 100, "", "secondary")
        row.clearNav:SetHeight(ROW.sort - 6)
        row.clearNav:SetScript("OnClick", function() Addon.Maps.ClearPlaced(); Notify() end)
        row.clearNav:HookScript("OnEnter", function(control)
            theme:ShowTooltip(control, T("mapClear"), { T("mapClearHint") })
        end)
        row.clearNav:HookScript("OnLeave", HideTooltip)
        row.note = theme:CreateText(row, theme.Font.assist, theme.Colors.muted, "LEFT")
    end
    return row
end

local function Acquire(page, kind)
    local pool = page.pools[kind]
    pool.used = pool.used + 1
    local row = pool[pool.used]
    if not row then
        row = NewRow(page, kind)
        pool[pool.used] = row
    end
    row:Show()
    return row
end

local function TrackOptions(record, id)
    local options = { { value = "none", label = T("trackNone") }, { value = "hunter", label = T("trackHunter") } }
    for _, item in ipairs(Addon.OwnPets(record)) do
        if Addon.FamilyCanLearn(item.pet.family, id) then
            options[#options + 1] = { value = item.pet.petNumber, label = T("trackPet", Addon.PetDisplayName(item.pet)) }
        end
    end
    return options
end

local function FillRank(page, row, entry, columns, index)
    local theme, record, id = Theme(), page.record, entry.id
    local rank = Addon.Rank(id)
    Background(row, theme:GetDataRowColor(index))
    for key, text in pairs(row.cells) do Place(text, row, columns[key], ROW.rank) end
    row.cells.rank:SetText(Addon.RankLabel(id))
    local level, points = Addon.Requirement(record, id)
    row.cells.require:SetText(T("requirement", level and tostring(level) or "?", points and tostring(points) or "?"))
    ApplyColor(row.cells.require, theme.Colors.muted)
    local hunter = Addon.HunterState(record, id)
    row.cells.hunter:SetText(Addon.HunterText(hunter)); ApplyColor(row.cells.hunter, Addon.HunterColor(hunter))
    for _, slot in ipairs(Addon.PET_SLOTS) do
        local pet, read = Addon.PetInSlot(record, slot)
        local state, detail = Addon.PetStatus(record, pet, id, page.characterID, read)
        row.cells[slot]:SetText(Addon.PetText(state, detail)); ApplyColor(row.cells[slot], Addon.PetColor(state))
    end
    local where = columns.where
    row.where:ClearAllPoints(); row.whereText:ClearAllPoints()
    if rank.source == "wild" and #rank.teachers > 0 then
        row.where.rankID = id
        row.where:SetPoint("TOPLEFT", row, "TOPLEFT", where.x + 2, -2)
        row.where:SetWidth(math.max(1, math.min(where.w - 4, Measure(theme.Font.body, T("whereBeasts", 99) .. "  +") + 16)))
        row.where:SetText(T("whereBeasts", #rank.teachers) .. (Addon.expandedRank == id and "  -" or "  +"))
        row.where:SetState(Addon.expandedRank == id and "selected" or "default")
        row.where:Show(); row.whereText:Hide()
    else
        Place(row.whereText, row, where, ROW.rank)
        row.whereText:SetText(rank.source == "trainer" and T("whereTrainer") or T("whereNone"))
        row.where:Hide(); row.whereText:Show()
    end
    local track = columns.track
    row.rankID = id
    row.track:ClearAllPoints()
    row.track:SetPoint("TOPLEFT", row, "TOPLEFT", track.x + 2, -1)
    row.track:SetWidth(math.max(1, math.min(track.w - 4, Addon.widthCache.track)))
    local goal = record.tracked[id]
    row.track:SetOptions(TrackOptions(record, id))
    row.track:SetValue(goal and (goal.petNumber or "hunter") or "none")
end

-- Inner padding of the expanded panel (its rows already start at INDENT).
local function PanelInset() return Theme().Space.xs end

local function FillBeastHead(page, row)
    local columns = page.beastColumns
    for _, key in ipairs(BEAST_COLUMNS) do
        local cell = row.cells[key]
        Place(cell, row, { x = PanelInset() + columns[key].x, w = columns[key].w }, ROW.beasthead)
        cell:SetShown(columns[key].w > 0)
    end
end

local function FillBeast(page, row, entry, index)
    local theme, columns = Theme(), page.beastColumns
    Background(row, theme:GetDataRowColor(index))
    row.entry, row.rankID = entry.beast, entry.id
    local cells = BeastCells(entry.beast)
    for key, text in pairs(row.cells) do
        Place(text, row, { x = PanelInset() + columns[key].x, w = columns[key].w }, ROW.beast)
        text:SetText(cells[key])
    end
    ApplyColor(row.cells.name, entry.beast.here and theme.Colors.accent or theme.Colors.text)
    ApplyColor(row.cells.family, theme.Colors.muted)
    ApplyColor(row.cells.level, theme.Colors.text)
    ApplyColor(row.cells.zone, entry.beast.here and theme.Colors.accent or theme.Colors.text)
    ApplyColor(row.cells.coords, theme.Colors.muted)
    ApplyColor(row.cells.class, theme.Colors.warning)
    local canMark = Addon.Maps.CanMark(entry.beast)
    row.mark.entry, row.mark.rankID = entry.beast, entry.id
    row.mark:ClearAllPoints()
    if canMark then
        local action = columns.action
        row.mark:SetPoint("LEFT", row, "LEFT", PanelInset() + action.x + Theme().Table.cellPadding, 0)
        row.mark:SetWidth(MarkWidth())
    end
    row.mark:SetShown(canMark)
end

local function FillSort(row)
    local theme, sort = Theme(), Addon.Filters().beastSort
    local inset = PanelInset() + theme.Space.xs
    row.level:ClearAllPoints(); row.level:SetPoint("LEFT", row, "LEFT", inset, 0)
    row.zone:ClearAllPoints(); row.zone:SetPoint("LEFT", row.level, "RIGHT", theme.Space.xxs, 0)
    row.level:SetState(sort == "level" and "selected" or "default")
    row.zone:SetState(sort == "zone" and "selected" or "default")
    local count = Addon.Maps.PlacedCount()
    local label = T("mapClearCount", count)
    row.clearNav:SetText(label)
    row.clearNav:SetWidth(Measure(theme.Font.body, label) + 24)
    row.clearNav:ClearAllPoints(); row.clearNav:SetPoint("LEFT", row.zone, "RIGHT", theme.Space.sm, 0)
    row.clearNav:SetShown(count > 0)
    local anchor = count > 0 and row.clearNav or row.zone
    row.note:ClearAllPoints(); row.note:SetPoint("LEFT", anchor, "RIGHT", theme.Space.sm, 0); row.note:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.note:SetHeight(ROW.sort)
    row.note:SetText(Addon.Maps.IsEnabled("handynotes") and T("mapHandyNotes") or "")
end

local function Entries(ids)
    local entries, y, lastAbility = {}, 0, nil
    local expanded
    for _, id in ipairs(ids) do
        local rank = Addon.Rank(id)
        if rank.ability ~= lastAbility then
            lastAbility = rank.ability
            entries[#entries + 1] = { kind = "group", id = id, y = y, h = ROW.group }
            y = y + ROW.group
        end
        entries[#entries + 1] = { kind = "rank", id = id, y = y, h = ROW.rank }
        y = y + ROW.rank
        if Addon.expandedRank == id and rank.source == "wild" then
            local beasts = Addon.SortedBeasts(id, Addon.Filters().beastSort)
            expanded = beasts
            entries[#entries + 1] = { kind = "sort", id = id, y = y, h = ROW.sort }
            y = y + ROW.sort
            entries[#entries + 1] = { kind = "beasthead", id = id, y = y, h = ROW.beasthead }
            y = y + ROW.beasthead
            for index, beast in ipairs(beasts) do
                entries[#entries + 1] = { kind = "beast", id = id, beast = beast, index = index, y = y, h = ROW.beast }
                y = y + ROW.beast
            end
            y = y + ROW.gap
        end
    end
    return entries, y, expanded
end

local function RenderVisible(page)
    if not page.entries then return end
    for _, pool in pairs(page.pools) do pool.used = 0 end
    local offset = page.scroll:GetVerticalScroll() or 0
    local height = math.max(page.scroll:GetHeight() or 0, 200)
    local top, bottom = offset - ROW.rank * 2, offset + height + ROW.rank * 2
    local width, columns = page.tableWidth, page.columns
    local rankIndex = 0
    for _, entry in ipairs(page.entries) do
        if entry.kind == "rank" then rankIndex = rankIndex + 1 end
        if entry.y + entry.h >= top and entry.y <= bottom then
            local row = Acquire(page, entry.kind)
            row:ClearAllPoints()
            if entry.kind == "rank" or entry.kind == "group" then
                row:SetPoint("TOPLEFT", page.content, "TOPLEFT", 0, -entry.y)
                row:SetSize(width, entry.h)
            else
                -- The expanded block is indented under its rank and only as
                -- wide as its sub-table (or its toolbar), never the window.
                row:SetPoint("TOPLEFT", page.content, "TOPLEFT", INDENT, -entry.y)
                row:SetSize(math.max(1, page.panelWidth - INDENT), entry.h)
            end
            if entry.kind == "group" then
                local rank = Addon.Rank(entry.id)
                local text = T("groupHeader", Addon.AbilityName(rank.ability),
                    T(rank.source == "trainer" and "groupTrainer" or "groupWild"), Addon.FamiliesText(entry.id))
                row.text:SetText(text)
                Theme():BindTooltip(row, Addon.AbilityName(rank.ability), { Addon.FamiliesText(entry.id) })
            elseif entry.kind == "rank" then
                FillRank(page, row, entry, columns, rankIndex)
            elseif entry.kind == "beast" then
                FillBeast(page, row, entry, entry.index)
            elseif entry.kind == "beasthead" then
                FillBeastHead(page, row)
            else
                FillSort(row)
            end
        end
    end
    for _, pool in pairs(page.pools) do
        for index = pool.used + 1, #pool do pool[index]:Hide() end
    end
end

-- Hover preview -----------------------------------------------------------

local function HoverLines(context)
    local theme, lines = Theme(), {}
    local sort = Addon.Filters().beastSort
    for _, character in ipairs(context.characters or {}) do
        local record = Addon.Record(character.id)
        if record and next(record.tracked) then
            local r, g, b = theme:GetCharacterNameColor(character.class)
            lines[#lines + 1] = { text = FormatCharacter(character), color = { r, g, b }, indent = 0, size = theme.Font.section }
            for _, id in Addon.EachRank() do
                local goal = record.tracked[id]
                if goal then
                    local step, detail = Addon.TrackStep(record, id, character.id)
                    if step == "hunterLearn" then detail = Addon.HunterState(record, id) end
                    local target = goal.petNumber and (Addon.PetDisplayName(Addon.PetByNumber(record, goal.petNumber))
                        or T("petFallbackName", tostring(goal.petNumber))) or T("hoverHunterTarget")
                    lines[#lines + 1] = { text = T("hoverItem", Addon.RankLabel(id), target, Addon.StepText(step, detail)),
                        color = Addon.StepColor(step), indent = 1 }
                    if step == "hunterLearn" then
                        local rank = Addon.Rank(id)
                        if rank.source == "trainer" then
                            lines[#lines + 1] = { text = T("whereTrainer"), color = theme.Colors.muted, indent = 2 }
                        else
                            for _, beast in ipairs(Addon.SortedBeasts(id, sort)) do
                                lines[#lines + 1] = { text = Addon.BeastLine(beast),
                                    color = beast.here and theme.Colors.accent or theme.Colors.muted, indent = 2 }
                            end
                        end
                    end
                end
            end
        end
    end
    if #lines == 0 then lines[1] = { text = T("hoverEmpty"), color = theme.Colors.muted, indent = 0 } end
    return lines
end
Addon.HoverLines = HoverLines

local function HoverSize(lines)
    local theme, width = Theme(), 0
    for _, line in ipairs(lines) do
        width = math.max(width, Measure(line.size or theme.Font.body, line.text) + line.indent * INDENT)
    end
    return width + theme.Geometry.previewInset * 2 + theme.Table.iconTextRasterTolerance, #lines * ROW.rank + theme.Geometry.previewInset * 2
end

local function RefreshPreview(page, context)
    local theme = Theme()
    local lines = HoverLines(context)
    local inset = theme.Geometry.previewInset
    page.lineUsed = 0
    for index, line in ipairs(lines) do
        local text = page.lines[index]
        if not text then
            text = theme:CreateText(page.content, theme.Font.body, theme.Colors.text, "LEFT")
            page.lines[index] = text
        end
        text:SetFont(STANDARD_TEXT_FONT, line.size or theme.Font.body)
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", page.content, "TOPLEFT", line.indent * INDENT, -(index - 1) * ROW.rank)
        text:SetPoint("RIGHT", page.content, "RIGHT", 0, 0)
        text:SetHeight(ROW.rank)
        text:SetText(line.text)
        ApplyColor(text, line.color)
        text:Show()
    end
    for index = #lines + 1, #page.lines do page.lines[index]:Hide() end
    local height = #lines * ROW.rank
    local width = Addon.core.AccountView:GetScrollSurfaceWidth(context, page, height, 0)
    page.content:SetSize(math.max(1, width - inset * 2), math.max(1, height))
    page.scroll:SetContentHeight(height)
end

-- Page ----------------------------------------------------------------------

-- Core reuses one page instance for the main window and the hover preview, so
-- each mode lives in its own lazily created container.
local function Container(instance)
    local frame = CreateFrame("Frame", nil, instance)
    frame:SetAllPoints(instance)
    frame.scroll = Theme():CreateScrollFrame(frame)
    frame.content = CreateFrame("Frame", nil, frame.scroll)
    frame.content:SetSize(480, 1)
    frame.scroll:SetScrollChild(frame.content)
    return frame
end

local function EnsurePreview(instance)
    if instance.previewFrame then return instance.previewFrame end
    local page = Container(instance)
    local inset = Theme().Geometry.previewInset
    page.lines = {}
    page.scroll:SetPoint("TOPLEFT", page, "TOPLEFT", inset, -inset)
    page.scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -inset, inset)
    page.scroll:BindScrollbarGutter(page.content)
    instance.previewFrame = page
    return page
end

local function EnsureMain(instance)
    if instance.mainFrame then return instance.mainFrame end
    local theme = Theme()
    local inset = theme.Geometry.mainInset
    local page = Container(instance)
    instance.mainFrame = page
    page.pools = { group = { used = 0 }, rank = { used = 0 }, beast = { used = 0 }, beasthead = { used = 0 }, sort = { used = 0 } }
    CreateToolbar(page)
    CreateHeader(page)
    page.scroll:HookScript("OnVerticalScroll", function() RenderVisible(page) end)
    page.empty = CreateFrame("Frame", nil, page)
    page.empty.text = theme:CreateText(page.empty, theme.Font.body, theme.Colors.muted, "LEFT")
    page.empty.text:SetPoint("TOPLEFT", 0, 0); page.empty.text:SetPoint("TOPRIGHT", 0, 0)
    page.empty.text:SetHeight(theme.Size.standard)
    page.empty.clear = theme:CreateButton(page.empty, Measure(theme.Font.body, T("clearFilters")) + 24, T("clearFilters"), "primary")
    page.empty.clear:SetPoint("TOPLEFT", 0, -(theme.Size.standard + theme.Space.xs))
    page.empty.clear:SetScript("OnClick", function() Addon.ClearFilters(); page.search:SetValue(""); Notify() end)
    page.inset = inset
    return page
end

local function CreatePage() end

local function RefreshMain(page, context)
    local theme = Theme()
    local inset = theme.Geometry.mainInset
    local characters = context.characters or {}
    local character = SelectCharacter(characters)
    local record = character and Addon.Record(character.id)
    page.record, page.characterID = record, character and character.id

    local options = {}
    for _, item in ipairs(characters) do
        options[#options + 1] = { value = item.id, label = FormatCharacter(item), class = item.class }
    end
    page.characterSelect:SetOptions(options)
    page.characterSelect:SetValue(page.characterID)
    local filters = Addon.Filters()
    if not page.search:HasFocus() then page.search:SetValue(filters.search) end
    for key, dropdown in pairs(page.filterMenus) do dropdown:SetValue(filters[key]) end
    page.trackedOnly:SetChecked(filters.tracked)
    page.clear:SetEnabled(Addon.FiltersActive())
    page.clear:SetState(Addon.FiltersActive() and "default" or "disabled")
    local known = record and record.known
    page.summary:SetText(record and (known.complete and T("knownSummary", date("%m-%d %H:%M", known.at)) or T("knownMissing")) or "")

    local available = math.max(1, (context.surfaceAvailableWidth or page:GetWidth()) - inset * 2)
    local toolbarHeight = FlowToolbar(page, available)
    local top = inset + toolbarHeight + theme.Space.xs
    page.fixedHeight = top + theme.Size.double

    if not record then
        page.header:Hide(); page.scroll:Hide()
        page.entries = nil
        page.empty:ClearAllPoints()
        page.empty:SetPoint("TOPLEFT", page, "TOPLEFT", inset, -top)
        page.empty:SetPoint("RIGHT", page, "RIGHT", -inset, 0)
        page.empty:SetHeight(theme.Size.standard * 2 + theme.Space.xs)
        page.empty.text:SetText(T("noHunters"))
        page.empty.clear:Hide()
        page.empty:Show()
        return
    end

    local ids, reason = Addon.FilterRanks(record, page.characterID)
    page.visibleRanks = ids
    page.emptyReason = reason
    local entries, height, expanded = Entries(ids)
    local tableWidth = Addon.core.AccountView:GetScrollSurfaceWidth(context, page, height, page.fixedHeight) - inset * 2
    local columns = Layout(tableWidth, record)
    page.columns, page.entries = columns, entries
    page.tableWidth = math.max(tableWidth, columns.min)
    page.beastColumns, page.panelWidth = nil, page.tableWidth
    if expanded then
        local markable = false
        for _, entry in ipairs(expanded) do markable = markable or Addon.Maps.CanMark(entry) end
        local inner = PanelInset()
        local beastColumns = BeastLayout(expanded, page.tableWidth - INDENT - inner * 2, markable)
        local toolbar = INDENT + inner * 2 + theme.Space.xxs + theme.Space.sm * 2
            + Measure(theme.Font.body, T("beastSortLevel")) + Measure(theme.Font.body, T("beastSortZone")) + 48
            + Measure(theme.Font.body, T("mapClearCount", 99)) + 24
            + (Addon.Maps.IsEnabled("handynotes") and Measure(theme.Font.assist, T("mapHandyNotes")) or 0)
        page.beastColumns = beastColumns
        page.panelWidth = math.min(page.tableWidth, math.max(INDENT + inner * 2 + beastColumns.total, toolbar))
    end

    page.header:ClearAllPoints()
    page.header:SetPoint("TOPLEFT", page, "TOPLEFT", inset, -top)
    page.header:SetSize(page.tableWidth, theme.Size.double)
    RefreshHeader(page, record, columns)
    page.header:Show()

    page.scroll:ClearAllPoints()
    page.scroll:SetPoint("TOPLEFT", page, "TOPLEFT", inset, -(top + theme.Size.double))
    page.scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -inset, inset)
    page.content:SetSize(page.tableWidth, math.max(1, height))
    page.scroll:SetContentHeight(height)
    page.scroll:Show()

    if reason then
        page.empty:ClearAllPoints()
        page.empty:SetPoint("TOPLEFT", page.scroll, "TOPLEFT", 0, -theme.Space.sm)
        page.empty:SetPoint("RIGHT", page, "RIGHT", -inset, 0)
        page.empty:SetHeight(theme.Size.standard * 2 + theme.Space.xs)
        page.empty.text:SetText(reason == "emptySearch" and T(reason, filters.search) or T(reason))
        page.empty.clear:Show()
        page.empty:Show()
    else
        page.empty:Hide()
    end
    RenderVisible(page)
end

local function Refresh(instance, context)
    if context.preview then
        if instance.mainFrame then instance.mainFrame:Hide() end
        local page = EnsurePreview(instance)
        page:Show()
        RefreshPreview(page, context)
    else
        if instance.previewFrame then instance.previewFrame:Hide() end
        local page = EnsureMain(instance)
        page:Show()
        RefreshMain(page, context)
    end
end

local function SurfaceMetrics(context)
    local theme = Theme()
    if context.preview then
        local width, height = HoverSize(HoverLines(context))
        return { minContentWidth = math.min(width, 360), naturalContentWidth = width,
            minContentHeight = math.min(height, ROW.rank * 3), naturalContentHeight = height,
            verticalOverflow = "content", scrollContentHeight = height, scrollFixedHeight = 0 }
    end
    local columns = Layout(0, nil)
    local inset = theme.Geometry.mainInset
    return { minContentWidth = columns.min + inset * 2, naturalContentWidth = columns.min + inset * 2 + 240,
        minContentHeight = 360, naturalContentHeight = 620, verticalOverflow = "content" }
end

-- Settings (Core settings workbench, business settings section) ------------

local SETTING_LABELS = { unlearned = "settingUnlearned", learned = "settingLearned", unconfirmed = "settingUnconfirmed",
    tracking = "settingTracking", attack = "settingAttack" }

local function CreateSettingsPanel(parent, context)
    local theme = Theme()
    local tooltip = Addon.db.settings.tooltip
    local maps = Addon.db.settings.maps
    local rows = #Addon.TOOLTIP_KEYS
    local height = 74 + rows * theme.Size.standard + theme.Space.sm
    local mapHeight = 74 + #Addon.MAP_PROVIDERS * theme.Size.standard + theme.Space.sm
    local panel = parent.yiboHunterPetsSettings
    if not panel then
        local section = context.createSection(parent, T("settingsTooltip"), parent:GetWidth(), height)
        section:ClearAllPoints()
        section:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        local note = context.createText(section, theme.Font.assist, theme.Colors.muted, "LEFT")
        note:SetPoint("TOPLEFT", 12, -40); note:SetPoint("TOPRIGHT", -12, -40)
        note:SetText(T("settingsTooltipNote"))
        panel = { section = section, checks = {}, mapChecks = {} }
        for index, key in ipairs(Addon.TOOLTIP_KEYS) do
            local check = context.createCheckbox(section, T(SETTING_LABELS[key]))
            check:SetPoint("TOPLEFT", 12, -64 - (index - 1) * theme.Size.standard)
            check:SetPoint("RIGHT", section, "RIGHT", -12, 0)
            check:SetScript("OnClick", function(control)
                tooltip[key] = not control:GetChecked()
                control:SetChecked(tooltip[key])
            end)
            panel.checks[key] = check
        end
        local mapSection = context.createSection(parent, T("settingsMaps"), parent:GetWidth(), mapHeight)
        mapSection:ClearAllPoints()
        mapSection:SetPoint("TOPLEFT", section, "BOTTOMLEFT", 0, -theme.Space.sm)
        local mapNote = context.createText(mapSection, theme.Font.assist, theme.Colors.muted, "LEFT")
        mapNote:SetPoint("TOPLEFT", 12, -40); mapNote:SetPoint("TOPRIGHT", -12, -40)
        mapNote:SetText(T("settingsMapsNote"))
        for index, key in ipairs(Addon.MAP_PROVIDERS) do
            local check = context.createCheckbox(mapSection, "")
            check:SetPoint("TOPLEFT", 12, -64 - (index - 1) * theme.Size.standard)
            check:SetPoint("RIGHT", mapSection, "RIGHT", -12, 0)
            check:SetScript("OnClick", function(control)
                if not Addon.Maps.IsAvailable(key) then control:SetChecked(false); return end
                maps[key] = not control:GetChecked()
                control:SetChecked(maps[key])
                if key == "handynotes" then Addon.Maps.NotifyHandyNotes() end
                Notify()
            end)
            panel.mapChecks[key] = check
        end
        panel.mapSection = mapSection
        parent.yiboHunterPetsSettings = panel
    end
    panel.section:SetWidth(parent:GetWidth())
    panel.section:Show()
    panel.mapSection:SetWidth(parent:GetWidth())
    panel.mapSection:Show()
    for key, check in pairs(panel.checks) do check:SetChecked(tooltip[key]) end
    for key, check in pairs(panel.mapChecks) do
        local available = Addon.Maps.IsAvailable(key)
        local label = T(PROVIDER_LABELS[key])
        check.label:SetText(available and label or T("providerMissing", label))
        ApplyColor(check.label, available and theme.Colors.text or theme.Colors.muted)
        check.disableHoverAccent = not available
        check:SetEnabled(available)
        check:SetChecked(available and maps[key] ~= false)
        check.available = available
    end
    return height + theme.Space.sm + mapHeight
end
Addon.CreateSettingsPanel = CreateSettingsPanel

function Addon.RegisterPage()
    local core = Addon.core
    if Addon.pageRegistered then return true end
    if not Addon.cleanupRegistered then
        local ok, err = core.CharacterCleanup:RegisterOwner(name, {
            Inspect = function(character)
                return { hasData = Addon.db.characters[character.id] ~= nil, label = T("title") }
            end,
            Delete = function(character)
                Addon.db.characters[character.id] = nil
                if view.characterID == character.id then view.characterID = nil end
                Notify()
                return true
            end,
        })
        if not ok then return nil, err end
        Addon.cleanupRegistered = true
    end
    local page, err = core.AccountView:RegisterPage(name, {
        id = Addon.pageID, title = T("title"), icon = icon, defaultEnabled = true,
        previewEnabled = true, characterFilter = false,
        settings = { title = T("settingsTitle"), CreateSettingsPanel = CreateSettingsPanel },
        GetEligibleCharacters = function(characters, context) return Eligible(characters, context and context.preview) end,
        HasCharacterSnapshot = function(character)
            return character.class == "HUNTER" and Addon.Record(character.id) ~= nil
        end,
        Create = CreatePage, Refresh = Refresh,
        GetSurfaceMetrics = SurfaceMetrics,
    })
    if not page then return nil, err end
    local entry
    entry, err = core.Entry:RegisterBusinessEntry(name, {
        id = "ypt", pageID = Addon.pageID, text = "[Yibo] " .. T("title"), icon = icon,
        defaultChannels = { minimap = false, broker = false, builtinBar = false },
    })
    if not entry then core.AccountView:UnregisterPage(Addon.pageID); return nil, err end
    Addon.pageRegistered = true
    return true
end

function Addon.SetViewCharacter(characterID) view.characterID = characterID end
function Addon.GetViewCharacter() return view.characterID end
