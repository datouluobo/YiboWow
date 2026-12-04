-- Core settings page 角色 (settings-workbench:2): one roster list in the
-- custom character order plus a detail pane for the selected character.
-- Replaces the separately paged short-name and order/cache lists.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local AddText = Helpers.AddText
local Settings = Helpers.Settings
local Kit = AccountView._settingsKit

local DETAIL_MIN, LIST_MIN = 280, 200

Kit:RegisterKind("roster-search", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.input = Theme:CreateInput(row, { width = 200, maxLetters = 32, placeholder = "",
        OnChanged = function(text, userInput, control)
            if userInput and type(control.onSearch) == "function" then control.onSearch(text) end
        end })
    row.input:SetHeight(Theme.Size.standard)
    row.count = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    return row
end)

Kit:RegisterKind("roster-title", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(44)
    row.name = Theme:CreateText(row, Theme.Font.section, COLORS.text, "LEFT")
    row.name:SetPoint("TOPLEFT", 0, 0); row.name:SetPoint("TOPRIGHT", 0, 0); row.name:SetHeight(22)
    row.meta = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "LEFT")
    row.meta:SetPoint("TOPLEFT", 0, -22); row.meta:SetPoint("TOPRIGHT", 0, -22); row.meta:SetHeight(20)
    return row
end)

Kit:RegisterKind("short-name", function(content)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(Theme.Size.standard)
    row.label = AddText(row, "GameFontNormalSmall", nil, COLORS.muted)
    row.input = Theme:CreateInput(row, { width = 140, maxLetters = 32 })
    row.input:SetHeight(Theme.Size.standard)
    row.clear = Helpers.CreateChromeButton(row, 60, Theme.Size.standard, Core:Text("CORE.CLEAR"))
    row.error = Theme:CreateText(row, Theme.Font.assist, COLORS.danger, "LEFT")
    return row
end)

local function FormatSeen(timestamp)
    timestamp = tonumber(timestamp)
    if not timestamp or timestamp <= 0 then return Core:Text("SETTINGS.ROSTER_NEVER_SEEN") end
    return date("%Y-%m-%d %H:%M", timestamp)
end

local function Matches(character, query)
    if query == "" then return true end
    local haystack = string.lower(Core.Characters:DisplayName(character, { realmMode = "full" }) .. " "
        .. Core.Characters:DisplayName(character, { nameMode = "short" }))
    return string.find(haystack, string.lower(query), 1, true) ~= nil
end

local function RosterState(parent)
    parent.roster = parent.roster or { page = 1, query = "" }
    return parent.roster
end

local function ListRow(form, character, orderIndex, selected, hidden, current, width)
    local row = form:Take("list-row")
    row.number:ClearAllPoints(); row.number:SetPoint("LEFT", 4, 0); row.number:SetWidth(26)
    row.number:SetText(tostring(orderIndex))
    row.meta:ClearAllPoints(); row.meta:SetPoint("RIGHT", -6, 0); row.meta:SetWidth(54)
    local status = hidden and Core:Text("SETTINGS.ROSTER_HIDDEN_TAG") or (current and Core:Text("SETTINGS.ROSTER_CURRENT_TAG") or "")
    row.meta:SetText(status ~= "" and status or tostring(character.level or "?"))
    row.meta:SetTextColor(unpack(current and COLORS.accent or COLORS.muted))
    row.name:ClearAllPoints(); row.name:SetPoint("LEFT", 36, 0); row.name:SetPoint("RIGHT", row.meta, "LEFT", -4, 0)
    row.name:SetText(Core.Characters:DisplayName(character, { nameMode = "short" }))
    local r, g, b = Theme:GetCharacterNameColor(character.class)
    if hidden then r, g, b = COLORS.muted[1], COLORS.muted[2], COLORS.muted[3] end
    row.name:SetTextColor(r, g, b)
    row.marker:SetShown(selected)
    row:SetBackdropColor(unpack(selected and COLORS.selected or { 0, 0, 0, 0 }))
    row:SetAlpha(1)
    row.characterID = character.id
    row.settingKey = "roster:" .. character.id
    Theme:BindTooltip(row, Core.Characters:DisplayName(character, { realmMode = "full" }), {
        Core:Text("SETTINGS.ROSTER_TOOLTIP_LEVEL", tostring(character.level or "?")),
        Core:Text("SETTINGS.ROSTER_LAST_SEEN", FormatSeen(character.lastSeenAt)),
    })
    form:At(row, 0, form.y, width, Kit.LIST_ROW)
    form:Advance(Kit.LIST_ROW, 2)
    return row
end

local function Detail(form, parent, character, orderIndex, total)
    local characterID = character.id
    local current = Core.Characters:GetCurrentID() == characterID
    local hidden = Settings().hiddenCharacters[characterID] == true

    local title = form:Take("roster-title")
    title.name:SetText(Core.Characters:DisplayName(character, { realmMode = "full" }))
    title.name:SetTextColor(Theme:GetCharacterNameColor(character.class))
    local meta = Core:Text("SETTINGS.ROSTER_META", tostring(character.level or "?"), FormatSeen(character.lastSeenAt))
    if current then meta = meta .. Core:Text("SETTINGS.ROSTER_META_CURRENT") end
    title.meta:SetText(meta)
    form:At(title, 0, form.y, form.width, 44)
    form:Advance(44)

    -- Short name: shown everywhere the character is listed compactly.
    local labelText = Core:Text("SETTINGS.ROSTER_SHORT_NAME")
    local row = form:Take("short-name")
    local labelWidth = Kit:Measure(labelText, Theme.Font.assist) + Kit.LABEL_GAP
    local clearWidth = math.max(60, Kit:Measure(Core:Text("CORE.CLEAR")) + 24)
    local inputWidth = math.max(90, math.min(160, form.width - labelWidth - clearWidth - Kit.GAP))
    row.label:ClearAllPoints(); row.label:SetPoint("LEFT", 0, 0); row.label:SetWidth(labelWidth - Kit.LABEL_GAP)
    row.label:SetText(labelText)
    row.input:ClearAllPoints(); row.input:SetPoint("LEFT", labelWidth, 0); row.input:SetWidth(inputWidth)
    row.clear:ClearAllPoints(); row.clear:SetPoint("LEFT", row.input, "RIGHT", Kit.GAP, 0); row.clear:SetWidth(clearWidth)
    row.clear:SetText(Core:Text("CORE.CLEAR"))
    local originalName = Core.Characters:DisplayName(character)
    local function Saved()
        local shortName = Core.Characters:DisplayName(character, { nameMode = "short" })
        return shortName == originalName and "" or shortName
    end
    if not row.input:HasFocus() then row.input:SetText(Saved()) end
    row.input.placeholder:SetText(originalName)
    row.input.placeholder:SetShown((row.input:GetText() or "") == "")
    row.characterID = characterID
    row.clear:SetState(Saved() == "" and "disabled" or "default")
    row.clear:SetScript("OnClick", function(control)
        if control.state == "disabled" then return end
        Core.Characters:SetShortName(characterID, "")
        AccountView:RefreshPage()
    end)
    row.error:Hide()
    Kit:BindCommit(row.input, Saved, function(value)
        local result, problem = Core.Characters:SetShortName(characterID, value)
        if result == nil then return false, problem end
        return true, result
    end, nil, form, function(message)
        if message then Core:Print(Core:Text("CORE.COULD_NOT_SAVE_SHORT_NAME") .. tostring(message)) end
    end)
    form:At(row, 0, form.y, form.width, Kit.ROW)
    form:Advance(Kit.ROW)
    local savedShort = Saved()
    if savedShort ~= "" and Core.Characters:GetShortNameDuplicates()[savedShort] then
        form:Note(Core:Text("SETTINGS.ROSTER_DUPLICATE", savedShort), COLORS.warning)
    else
        form:Note(Core:Text("SETTINGS.ROSTER_SHORT_NAME_NOTE"))
    end

    form:Check(Core:Text("SETTINGS.ROSTER_HIDE"), hidden, function(value) AccountView:SetCharacterHidden(characterID, value) end,
        { key = "roster.hidden" })
    form:Note(Core:Text("SETTINGS.ROSTER_HIDE_NOTE"))

    form:Heading(Core:Text("SETTINGS.ROSTER_ORDER", orderIndex, total), "order")
    local function Move(delta)
        AccountView:MoveCustomCharacter(characterID, delta)
        AccountView:RefreshPage()
    end
    form:Buttons({
        { label = Core:Text("SETTINGS.ROSTER_TOP"), disabled = orderIndex <= 1, onClick = function() Move(-total) end, key = "roster.top", minWidth = 64 },
        { label = Core:Text("CORE.UP"), disabled = orderIndex <= 1, onClick = function() Move(-1) end, key = "roster.up", minWidth = 64 },
        { label = Core:Text("CORE.DOWN"), disabled = orderIndex >= total, onClick = function() Move(1) end, key = "roster.down", minWidth = 64 },
        { label = Core:Text("SETTINGS.ROSTER_BOTTOM"), disabled = orderIndex >= total, onClick = function() Move(total) end, key = "roster.bottom", minWidth = 64 },
    })
    form:Note(Core:Text("SETTINGS.ROSTER_ORDER_NOTE"))

    form:Heading(Core:Text("SETTINGS.ROSTER_DATA"), "data", COLORS.warning)
    local canDelete, reason = Core.Characters:CanDelete(characterID)
    form:Buttons({ { label = Core:Text("SETTINGS.ROSTER_DELETE"), kind = "danger", disabled = not canDelete, key = "roster.delete",
        onClick = function()
            parent.roster.deleteIndex = orderIndex
            local show = Helpers.ShowCharacterDeleteConfirmation
            if type(show) == "function" then show(characterID) else Core:Print(Core:Text("CORE.CANNOT_READ_CHARACTER_CACHE")) end
        end } })
    form:Note(canDelete and Core:Text("SETTINGS.ROSTER_DELETE_NOTE") or tostring(reason), canDelete and COLORS.muted or COLORS.warning)
end

Kit.pages.roster = {
    titleKey = "SETTINGS.NAV_ROSTER",
    Render = function(form, parent)
        local state = RosterState(parent)
        local characters = Core.Characters:GetAllCached({ identityOnly = true })
        local byID = {}
        for _, character in ipairs(characters) do byID[character.id] = character end
        local order = AccountView:GetCustomCharacterOrder()
        local ordered, positions = {}, {}
        for index, characterID in ipairs(order) do
            if byID[characterID] then ordered[#ordered + 1] = byID[characterID]; positions[characterID] = index end
        end
        if #ordered == 0 then
            form:Note(Core:Text("SETTINGS.ROSTER_EMPTY"))
            return
        end
        local hidden = Settings().hiddenCharacters
        local currentID = Core.Characters:GetCurrentID()

        -- Selection survives deletes: the row at the same position (or the
        -- last row) becomes selected, so deleting on the last page works.
        if not (state.selected and byID[state.selected]) then
            local fallback = state.deleteIndex and ordered[math.min(state.deleteIndex, #ordered)]
            state.selected = (fallback and fallback.id) or (byID[currentID] and currentID) or ordered[1].id
            state.deleteIndex = nil
        end

        local filtered = {}
        for _, character in ipairs(ordered) do
            if Matches(character, state.query or "") then filtered[#filtered + 1] = character end
        end

        local stacked = form.width < LIST_MIN + DETAIL_MIN + Theme.Space.md
        local listWidth = stacked and form.width or math.max(LIST_MIN, math.min(300, form.width - DETAIL_MIN - Theme.Space.md))

        -- Search and count.
        local search = form:Take("roster-search")
        search.input:ClearAllPoints(); search.input:SetPoint("LEFT", 0, 0); search.input:SetWidth(math.min(listWidth, 220))
        search.input.placeholder:SetText(Core:Text("SETTINGS.ROSTER_SEARCH"))
        if not search.input:HasFocus() and search.input:GetText() ~= (state.query or "") then search.input:SetValue(state.query or "") end
        search.input.placeholder:SetShown((search.input:GetText() or "") == "")
        search.input.onSearch = function(text) state.query = text or ""; state.page = 1; AccountView:RefreshPage() end
        search.count:ClearAllPoints(); search.count:SetPoint("LEFT", search.input, "RIGHT", Kit.GAP, 0)
        search.count:SetWidth(math.max(1, form.width - math.min(listWidth, 220) - Kit.GAP))
        local hiddenCount = 0
        for _, character in ipairs(ordered) do if hidden[character.id] then hiddenCount = hiddenCount + 1 end end
        search.count:SetText(Core:Text("SETTINGS.ROSTER_COUNT", #ordered, hiddenCount))
        search.settingKey = "roster.search"
        form:At(search, 0, form.y, form.width, Kit.ROW)
        form:Advance(Kit.ROW)

        local top = form.y
        local list = form:Sub(0, listWidth)
        local viewport = parent.scroll:GetHeight() or 400
        local perPage = math.max(6, math.floor((viewport - top - Kit.ROW * 2 - 24) / (Kit.LIST_ROW + 2)))
        if stacked then perPage = math.min(perPage, 10) end
        local pages = math.max(1, math.ceil(#filtered / perPage))
        -- Keep the selected character on screen when it is in the result.
        if state.followSelection ~= false then
            for index, character in ipairs(filtered) do
                if character.id == state.selected then state.page = math.floor((index - 1) / perPage) + 1; break end
            end
        end
        state.followSelection = true
        state.page = math.max(1, math.min(state.page or 1, pages))
        local first = (state.page - 1) * perPage + 1
        for index = first, math.min(#filtered, first + perPage - 1) do
            local character = filtered[index]
            local row = ListRow(list, character, positions[character.id], character.id == state.selected,
                hidden[character.id] == true, character.id == currentID, listWidth)
            row:SetScript("OnClick", function(control) state.selected = control.characterID; AccountView:RefreshPage() end)
        end
        if #filtered == 0 then list:Note(Core:Text("SETTINGS.ROSTER_NO_MATCH")) end
        list:Pager(state.page, pages, function(page) state.page = page; state.followSelection = false; AccountView:RefreshPage() end)

        local detail
        if stacked then
            form:Join(list)
            form:Rule()
            detail = form:Sub(0, form.width)
        else
            detail = form:Sub(listWidth + Theme.Space.md, form.width - listWidth - Theme.Space.md)
            detail.y = top
        end
        local selected = byID[state.selected]
        Detail(detail, parent, selected, positions[selected.id], #order)
        form:Join(list, detail)

        form:Heading(Core:Text("SETTINGS.ROSTER_REBUILD"), "rebuild")
        form:Buttons({
            { label = Core:Text("CORE.REBUILD_BY_RECENT_LOGIN"), onClick = function() AccountView:RebuildCustomCharacterOrder("recent"); AccountView:RefreshPage() end, key = "roster.rebuildRecent" },
            { label = Core:Text("CORE.RESTORE_REGISTRATION_ORDER"), onClick = function() AccountView:RebuildCustomCharacterOrder("seen"); AccountView:RefreshPage() end, key = "roster.rebuildSeen" },
        })
        form:Note(Core:Text("SETTINGS.ROSTER_REBUILD_NOTE"))
    end,
}
