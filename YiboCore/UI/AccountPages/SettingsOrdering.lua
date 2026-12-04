-- Core settings page 排序与过滤 (settings-workbench:2): the system character
-- order plus one table row per page with its order (follow / override, via
-- Core.CharacterOrder) and level filter.  Character Archive's account-wide
-- level filters are part of the same table.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local Settings = Helpers.Settings
local Kit = AccountView._settingsKit

local SORT_MODES = Helpers.SORT_MODES
local SORT_LABELS = Helpers.SORT_LABELS
local Copy = Helpers.Copy
local DefaultDirection = Helpers.DefaultDirection

local FILTER_WIDTH = 104
local COUNT_WIDTH = 64

Kit:RegisterKind("order-row", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = Theme:CreateText(row, Theme.Font.body, COLORS.text, "LEFT")
    row.sort = Theme:CreateDropdown(row, 160, {})
    row.fixed = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    row.input = Theme:CreateInput(row, { width = FILTER_WIDTH, maxLetters = 64 })
    row.input:SetHeight(Theme.Size.standard)
    row.count = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "RIGHT")
    row.error = Theme:CreateText(row, Theme.Font.assist, COLORS.danger, "LEFT")
    row:EnableMouse(true)
    return row
end)

local function SortOptions()
    local system = Core.CharacterOrder:FormatValue(Core.CharacterOrder:GetSystem())
    local options = { { value = "inherit", label = Core:Text("CORE.ORDER_FOLLOW_OPTION", system) } }
    for _, mode in ipairs(SORT_MODES) do
        if mode == "custom" then
            options[#options + 1] = { value = mode, label = SORT_LABELS[mode], mode = mode }
        else
            local first = DefaultDirection(mode)
            for _, direction in ipairs({ first, first == "asc" and "desc" or "asc" }) do
                options[#options + 1] = { value = mode .. ":" .. direction, mode = mode, direction = direction,
                    label = Core.CharacterOrder:FormatValue({ mode = mode, direction = direction }) }
            end
        end
    end
    return options
end

local function CurrentSortValue(pageID)
    local resolved = Core.CharacterOrder:Resolve(pageID)
    if resolved.source ~= "page" then return "inherit" end
    return resolved.mode == "custom" and "custom" or (resolved.mode .. ":" .. resolved.direction)
end

local function CountMatches(expression)
    local matcher = Core.LevelFilter:Compile(expression or "")
    if not matcher then return nil end
    local visible = AccountView:GetVisibleCharacters({ identityOnly = true })
    local count = 0
    for _, character in ipairs(visible) do if matcher:Matches(character.level) then count = count + 1 end end
    return count, #visible
end

local function ValidateLevel(text)
    local valid, normalized, badToken = Core.LevelFilter:Validate(text)
    if not valid then return false, normalized, Core:Text("SETTINGS.FILTER_INVALID_TOKEN", tostring(badToken)) end
    return true, normalized
end

-- Rows of the page table.  Archive rows have a fixed system order.
local function TableRows()
    local rows = {}
    local archive = Helpers.ArchiveSettings()
    rows[#rows + 1] = { id = "characters:page", title = Core:Text("SETTINGS.ORDER_ARCHIVE_TABLE"), internal = true,
        get = function() return Helpers.ArchiveSettings().filters.page.levelExpr end,
        set = function(value) return Helpers.SetArchiveLevelFilter("page", value) end, archive = archive }
    rows[#rows + 1] = { id = "characters:preview", title = Core:Text("SETTINGS.ORDER_ARCHIVE_HOVER"), internal = true,
        get = function() return Helpers.ArchiveSettings().filters.preview.levelExpr end,
        set = function(value) return Helpers.SetArchiveLevelFilter("preview", value) end, archive = archive }
    for _, page in ipairs(AccountView._pageOrder) do
        if not page.internal then
            local filter = page.characterFilter
            rows[#rows + 1] = {
                id = page.id, title = page.title, page = page,
                get = filter and function() return filter.GetExpression() or "" end or nil,
                set = filter and function(value)
                    local ok, result = filter.SetExpression(value)
                    if ok == false then return false, result end
                    return true
                end or nil,
            }
        end
    end
    return rows
end

local function Columns(form, rows, options)
    local optionWidth = 0
    for _, option in ipairs(options) do optionWidth = math.max(optionWidth, Kit:Measure(option.label)) end
    local function Header(key) return Kit:Measure(Core:Text(key), Theme.Font.assist) end
    local sortWidth = math.min(220, math.max(130, optionWidth + 40, Header("SETTINGS.ORDER_COL_SORT")))
    -- Filter and result columns are as wide as their measured headers.
    local filterWidth = math.max(FILTER_WIDTH, Header("SETTINGS.ORDER_COL_FILTER"))
    local countWidth = math.max(COUNT_WIDTH, Header("SETTINGS.ORDER_COL_RESULT"))
    local titleWidth = Header("SETTINGS.ORDER_COL_PAGE")
    for _, row in ipairs(rows) do titleWidth = math.max(titleWidth, Kit:Measure(row.title)) end
    local controls = sortWidth + filterWidth + countWidth + Kit.GAP * 3
    local available = form.width - controls
    local stacked = available < 96
    titleWidth = stacked and form.width or math.min(titleWidth + Kit.GAP, available)
    return { title = titleWidth, sort = sortWidth, filter = filterWidth, count = countWidth, stacked = stacked }
end

local function Header(form, columns)
    local row = form:Take("table-header")
    local labels = { { "SETTINGS.ORDER_COL_PAGE", 0, columns.title } }
    local x = columns.stacked and 0 or columns.title
    labels[#labels + 1] = { "SETTINGS.ORDER_COL_SORT", x, columns.sort }
    labels[#labels + 1] = { "SETTINGS.ORDER_COL_FILTER", x + columns.sort + Kit.GAP, columns.filter }
    labels[#labels + 1] = { "SETTINGS.ORDER_COL_RESULT", x + columns.sort + columns.filter + Kit.GAP * 2, columns.count }
    if columns.stacked then table.remove(labels, 1) end
    for index, item in ipairs(labels) do
        local label = row.labels[index] or Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
        row.labels[index] = label
        label:ClearAllPoints(); label:SetPoint("LEFT", item[2], 0); label:SetWidth(item[3])
        label:SetJustifyH(index == #labels and "RIGHT" or "LEFT")
        label:SetText(Core:Text(item[1])); label:Show()
    end
    for index = #labels + 1, #row.labels do row.labels[index]:Hide() end
    form:At(row, 0, form.y, form.width, Theme.Size.compact)
    form:Advance(Theme.Size.compact, Theme.Space.xxs)
end

local function TableRow(form, item, columns, options)
    local row = form:Take("order-row")
    local height = columns.stacked and (22 + Kit.ROW) or Kit.ROW
    local controlY = columns.stacked and -22 or 0
    local x = columns.stacked and 0 or columns.title
    row.label:ClearAllPoints()
    row.label:SetPoint("TOPLEFT", 0, 0); row.label:SetWidth(math.max(1, columns.title - Kit.GAP)); row.label:SetHeight(columns.stacked and 22 or Kit.ROW)
    row.label:SetText(item.title)
    row.pageID = item.id
    row.settingKey = "ordering:" .. item.id
    Theme:BindTooltip(row, item.title, nil)
    -- Order: dropdown for business pages, fixed text for Core pages.
    row.sort:ClearAllPoints(); row.fixed:ClearAllPoints()
    if item.internal then
        row.sort:Hide()
        row.fixed:SetPoint("TOPLEFT", x + Kit.GAP, controlY); row.fixed:SetSize(columns.sort - Kit.GAP, Kit.ROW)
        row.fixed:SetText(Core:Text("SETTINGS.ORDER_ALWAYS_SYSTEM")); row.fixed:Show()
    else
        row.fixed:Hide()
        row.sort:SetPoint("TOPLEFT", x, controlY); row.sort:SetSize(columns.sort, Kit.ROW)
        row.sort:SetOptions(options); row.sort:SetValue(CurrentSortValue(item.id))
        local pageID = item.id
        row.sort:SetOnValueChanged(function(value, option)
            if value == "inherit" then Core.CharacterOrder:FollowSystem(pageID)
            else Core.CharacterOrder:SetPage(pageID, { mode = option.mode, direction = option.direction }) end
            AccountView:RefreshPage()
        end)
        row.sort:Show()
    end
    -- Level filter.
    local filterX = x + columns.sort + Kit.GAP
    -- The input keeps its compact width; the column may be wider for its header.
    row.input:ClearAllPoints(); row.input:SetPoint("TOPLEFT", filterX, controlY); row.input:SetSize(math.min(columns.filter, FILTER_WIDTH), Kit.ROW)
    row.count:ClearAllPoints(); row.count:SetPoint("TOPLEFT", filterX + columns.filter + Kit.GAP, controlY); row.count:SetSize(columns.count, Kit.ROW)
    row.error:ClearAllPoints(); row.error:Hide()
    if item.get then
        row.input:Show()
        row.input:SetEnabled(true); row.input:SetAlpha(1)
        local saved = item.get() or ""
        if not row.input:HasFocus() then row.input:SetText(saved) end
        row.input.placeholder:SetText(Core:Text("SETTINGS.FILTER_PLACEHOLDER"))
        row.input.placeholder:SetShown((row.input:GetText() or "") == "")
        local matched, total = CountMatches(saved)
        row.count:SetText(matched and Core:Text("SETTINGS.ORDER_RESULT", matched, total) or "")
        Kit:BindCommit(row.input, function() return item.get() or "" end, item.set, ValidateLevel, form, function(message)
            row.count:SetText(message and "" or row.count:GetText())
            if message then
                row.error:SetPoint("TOPLEFT", row.input, "BOTTOMLEFT", 0, -2)
                row.error:SetWidth(math.max(1, form.width - filterX)); row.error:SetText(message); row.error:Show()
            else row.error:Hide() end
        end)
    else
        row.input:Hide()
        row.count:SetText("—")
    end
    form:At(row, 0, form.y, form.width, height)
    form:Advance(height, Theme.Space.xxs)
    return row
end

local function SystemSection(form)
    local system = Core.CharacterOrder:GetSystem()
    local options = {}
    for _, mode in ipairs(SORT_MODES) do options[#options + 1] = { value = mode, label = SORT_LABELS[mode] } end
    form:Heading(Core:Text("SETTINGS.ORDER_SYSTEM"), "system")
    form:LabelWidth({ Core:Text("CORE.DEFAULT_CHARACTER_SORTING") }, 160)
    form:Dropdown(Core:Text("CORE.DEFAULT_CHARACTER_SORTING"), system.mode, options, function(mode)
        local nextSettings = Copy(system); nextSettings.mode = mode; nextSettings.direction = DefaultDirection(mode)
        Core.CharacterOrder:SetSystem(nextSettings)
    end, { key = "characterSort.mode", maxWidth = 200 })
    if system.mode ~= "custom" then
        form:Buttons({ { label = Core:Text("CORE.SORT_DIRECTION") .. Core:Text(system.direction == "asc" and "CORE.ASCENDING" or "CORE.DESCENDING"),
            key = "characterSort.direction", onClick = function()
                local nextSettings = Copy(system); nextSettings.direction = system.direction == "asc" and "desc" or "asc"
                Core.CharacterOrder:SetSystem(nextSettings)
                AccountView:RefreshPage()
            end } })
    else
        form:Note(Core:Text("SETTINGS.ORDER_CUSTOM_NOTE"))
    end
    form:Check(Core:Text("CORE.PIN_CURRENT_CHARACTER"), system.pinCurrent == true, function(value)
        local nextSettings = Copy(system); nextSettings.pinCurrent = value; Core.CharacterOrder:SetSystem(nextSettings)
    end, { key = "characterSort.pinCurrent" })
end

local function ResetFilters()
    local settings = Settings()
    for key in pairs(settings.pageCharacterFilters) do settings.pageCharacterFilters[key] = nil end
    for _, page in ipairs(AccountView._pageOrder) do
        local filter = page.characterFilter
        if not page.internal and filter and (filter.GetExpression() or "") ~= (filter.defaultExpression or "") then
            filter.SetExpression(filter.defaultExpression or "")
        end
    end
    Helpers.SetArchiveLevelFilter("page", "")
    Helpers.SetArchiveLevelFilter("preview", "")
end

Kit.pages.ordering = {
    titleKey = "SETTINGS.NAV_ORDERING",
    Render = function(form)
        SystemSection(form)
        form:Heading(Core:Text("SETTINGS.ORDER_PAGES"), "pages")
        form:Note(Core:Text("SETTINGS.ORDER_PAGES_NOTE"))
        local options = SortOptions()
        local rows = TableRows()
        local columns = Columns(form, rows, options)
        Header(form, columns)
        for _, item in ipairs(rows) do TableRow(form, item, columns, options) end
        local overrides = Core.CharacterOrder:ListOverrides()
        local unloaded = {}
        for _, entry in ipairs(overrides) do if not entry.registered then unloaded[#unloaded + 1] = entry end end
        for _, entry in ipairs(unloaded) do
            form:Note(Core:Text("SETTINGS.ORDER_UNLOADED_OVERRIDE", Core:Text("CORE.ORDER_UNLOADED_PAGE", entry.pageID), Core.CharacterOrder:FormatValue(entry)))
        end
        form:Note(Core:Text("CORE.RULES_90_LEVEL_90_ONLY_1_20"))
        form:Space(Theme.Space.xs)
        form:Buttons({
            { label = Core:Text("CORE.ORDER_RESET_ALL_PAGES"), disabled = #overrides == 0, key = "ordering.followAll",
                onClick = function() Core.CharacterOrder:ResetAllPages(); AccountView:RefreshPage() end },
            { label = Core:Text("SETTINGS.ORDER_RESET_FILTERS"), key = "ordering.resetFilters",
                onClick = function() ResetFilters(); AccountView:RefreshPage() end },
        })
    end,
}
