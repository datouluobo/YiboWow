local Addon, Core = _G.YiboCrafting, _G.YiboCore or {}
local Page, Theme, Matrix = {}, Core.UITheme, Addon.RecipeMatrix
Addon.AccountPage = Page
local ROW_HEIGHT = 34
local catalogNames = {}

local function HasSnapshot(character)
    local record = Addon.Store.db.characters[character.id]
    return record and next(record.professions) ~= nil or false
end

function Page:Fields()
    return {
        {id="profession", title=Addon:T("FOREVER.PROFESSION"), defaultVisible=true, orderable=false},
        {id="recipe", title=Addon:T("FOREVER.RECIPE"), defaultVisible=true, orderable=false},
        {id="learned", title=Addon:T("FOREVER.LEARNING"), defaultVisible=true},
        {id="state", title=Addon:T("FOREVER.DATA_STATE"), defaultVisible=true},
    }
end

function Page:Status()
    local keys = {partial="FOREVER.PARTIAL", pending="FOREVER.PENDING", external="FOREVER.EXTERNAL",
        profile="FOREVER.PROFILE_PENDING", error="FOREVER.ERROR", unavailable="FOREVER.UNAVAILABLE", closed="FOREVER.CLOSED"}
    return Addon:T(keys[Addon.Scanner.state] or "FOREVER.UNKNOWN")
end

local function RecipeDetail(entry, characterID)
    if not (entry.observations and entry.observations[characterID]) then return end
    local fresh = Addon.Store:IsFresh(characterID, entry.professionID, entry.id)
    return Addon:T(fresh and "FOREVER.OBSERVED" or "FOREVER.OLD")
end

local function ObservedAt(entry, characterID)
    local observation = entry.observations and entry.observations[characterID]
    if observation and observation.observedAt > 0 then
        return Addon:T("UI.OBSERVED_AT", date(Addon:T("FOREVER.OBSERVATION_DATE_FORMAT"), observation.observedAt))
    end
end

function Page:OpenRecipeDetails(parent, context, entry, getState, preferredCrafter)
    local details = Addon.RecipeDetails
    Matrix:OpenDetails(parent, entry, {
        context = context, getState = getState, observationText = ObservedAt,
        materials = details:GetMaterials(entry), itemName = details.ItemName, preferredCrafter = preferredCrafter,
        appendDetails = function(lines, unresolved, appendMaterials)
            local unlearned = {}
            for _, character in ipairs(context.characters) do
                local time = getState(entry, character.id) == "unlearned" and ObservedAt(entry, character.id)
                if time then
                    local name = Matrix:CharacterName(character)
                    unlearned[#unlearned + 1] = Addon:T("UI.MANUFACTURER_OBSERVED", name, time)
                end
            end
            if #unlearned > 0 then
                lines[#lines + 1] = {kind="section", text=Addon:T("UI.HAS_UNLEARNED")}
                for _, role in ipairs(unlearned) do lines[#lines + 1] = role end
            end
            details:AppendLines(lines, entry, unresolved, appendMaterials)
        end,
    })
    Core.AccountView:UpdateColumnPager(parent, Addon.PAGE_ID, "recipe-matrix")
end

local function BuildSnapshot(characters, observedOnly)
    local entries, professions, byProfession, knownProfessions, ownedProfessions = {}, {}, {}, {}, {}
    for _, character in ipairs(characters) do
        local record = Addon.Store.db.characters[character.id]
        local profile = Core.DataDomains:Get(character.id, "professions")
        local known = profile and profile.state == "known"
        local names = {}
        ownedProfessions[character.id] = names
        for _, profession in ipairs(known and profile.data.professions or {}) do
            names[profession.id] = profession.name
            professions[profession.id] = profession.name
        end
        if known and profile.data.skillLineIDsAuthoritative then knownProfessions[character.id] = names end
        for id, snapshot in pairs(record and record.professions or {}) do
            if (names[id] or not known) and next(snapshot.recipes) then
                local group = byProfession[id]
                if not group then
                    group = {}
                    byProfession[id] = group
                end
                professions[id] = names[id] or professions[id] or Addon:T("FOREVER.MATRIX_PROFESSION_ID", id)
                names[id] = professions[id]
                for recipeID, observation in pairs(snapshot.recipes) do
                    local entry = group[recipeID]
                    if not entry then
                        entry = {id=recipeID, professionID=id, name=observation.name, observations={}}
                        group[recipeID] = entry
                        entries[#entries + 1] = entry
                    end
                    entry.observations[character.id] = observation
                end
            end
        end
    end
    if not observedOnly then
        local getSpellName = C_Spell and C_Spell.GetSpellName or GetSpellInfo
        for professionID, recipes in pairs(Addon.RecipeCatalog) do
            professions[professionID] = professions[professionID] or Addon:T("UI.PROFESSION_" .. professionID)
            local observed = byProfession[professionID]
            for recipeID in pairs(recipes) do
                if not observed or not observed[recipeID] then
                    local name = catalogNames[recipeID]
                    if not name and getSpellName then
                        name = getSpellName(recipeID)
                        catalogNames[recipeID] = name
                    end
                    entries[#entries + 1] = {id=recipeID, professionID=professionID,
                        name=name or Addon:T("UI.RECIPE_ID", recipeID)}
                end
            end
        end
    end
    table.sort(entries, function(a, b)
        if a.professionID ~= b.professionID then return a.professionID < b.professionID end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return entries, professions, knownProfessions, ownedProfessions
end

local function SetOptions(dropdown, options, values)
    local previous = dropdown.value
    dropdown:SetOptions(options)
    dropdown:SetValue(values[previous] and previous or "all")
end

function Page:Create(parent)
    local list = CreateFrame("Frame", nil, parent)
    list:SetAllPoints(parent)
    parent.recipeListSurface = list
    parent.RestoreRecipeList = function() Core.AccountView:NotifyPageChanged(Addon.PAGE_ID) end
    local ui = {panel=Matrix:Create(list), filters={main={}, preview={}}}
    parent.crafting = ui
    parent:SetClipsChildren(true)
    local function Changed()
        ui.panel.scroll:SetVerticalScroll(0)
        Addon:NotifyChanged()
    end
    ui.heading = Theme:CreateText(list, Theme.Font.body, Theme.Colors.text)
    ui.refresh = Theme:CreateButton(list, 100, Addon:T("FOREVER.REFRESH"), "secondary")
    ui.refresh:SetScript("OnClick", function() Addon.Scanner:Scan() end)
    ui.refresh:HookScript("OnEnter", function(button)
        Theme:ShowTooltip(button, button.label:GetText(), {ui.refreshStatus})
    end)
    local function HideRefreshTooltip(button)
        if GameTooltip.IsOwned and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    end
    ui.refresh:HookScript("OnLeave", HideRefreshTooltip)
    ui.refresh:HookScript("OnHide", HideRefreshTooltip)
    local observedLabel = Addon:T("FOREVER.OBSERVED_ONLY")
    ui.observedOnly = Theme:CreateCheckbox(list, observedLabel)
    ui.observedOnly:SetWidth(24 + Theme:MeasureText(Theme.Font.body, observedLabel))
    ui.observedOnly:SetScript("OnClick", function(control)
        control:SetChecked(not control:GetChecked())
        Changed()
    end)
    ui.toolbar = CreateFrame("Frame", nil, list)
    local function SearchChanged(text)
        if ui.search:IsShown() and ui.search:GetText() == text then Changed() end
    end
    ui.search = Theme:CreateInput(ui.toolbar, {maxLetters=512, height=Theme.Size.standard, placeholder=Addon:T("FOREVER.SEARCH"),
        OnSubmit=SearchChanged,
        OnChanged=function(text)
            if C_Timer and C_Timer.After then C_Timer.After(0.15, function() SearchChanged(text) end)
            else SearchChanged(text) end
        end})
    Theme:AttachClearButton(ui.search)
    ui.character = Theme:CreateDropdown(ui.toolbar, 136, nil, "character")
    ui.profession = Theme:CreateDropdown(ui.toolbar, 128)
    ui.learning = Theme:CreateDropdown(ui.toolbar, 126, Matrix:StatusOptions("all"))
    ui.learning:SetValue("all")
    for _, dropdown in ipairs({ui.character, ui.profession, ui.learning}) do dropdown:SetOnValueChanged(Changed) end
    ui.sourceFilters = Matrix:CreateSourceFilters(list, Changed)
    ui.footer = Theme:CreateText(list, Theme.Font.assist, Theme.Colors.muted)
    list:HookScript("OnHide", function()
        for _, control in ipairs({ui.character, ui.profession, ui.learning}) do control.menu:Hide() end
        ui.search:ClearFocus()
    end)
end

local function Layout(parent, ui, context, summary)
    local inset, gap, step = Theme.Geometry.mainInset, Theme.Space.xs, Theme.Size.standard + Theme.Space.xs
    local width = (context.surfaceAvailableWidth or parent:GetWidth()) - inset * 2
    local top = inset
    ui.refresh:SetShown(not context.preview)
    ui.observedOnly:SetShown(not context.preview)
    ui.heading:SetShown(not context.preview and summary ~= "")
    if not context.preview then
        ui.refresh:SetPoint("TOPRIGHT", -inset, -top)
        ui.observedOnly:SetPoint("TOPRIGHT", ui.refresh, "TOPLEFT", -Theme.Space.sm, 0)
        ui.heading:SetPoint("TOPLEFT", inset, -top)
        ui.heading:SetPoint("RIGHT", ui.observedOnly, "LEFT", -Theme.Space.sm, 0)
        ui.heading:SetText(summary)
        ui.heading:SetWordWrap(true)
        local height = math.max(Theme.Size.standard, ui.heading:GetStringHeight())
        ui.heading:SetHeight(height)
        top = top + height + gap
    end
    ui.toolbar:SetPoint("TOPLEFT", inset, -top)
    ui.toolbar:SetPoint("TOPRIGHT", -inset, -top)
    local searchGap = context.preview and gap or Theme.Space.sm
    local filterGap = context.preview and gap or Theme.Space.xxs
    local usable = width - searchGap - filterGap * 2
    local dropdownWidth = math.min(160, math.floor((usable - 124) / 3))
    local statusWidth = Theme:GetIconTextColumnWidth(16, Theme.Font.body, Addon:T("UI.ACCOUNT_UNLEARNED"), 1)
    local filterWidth = math.max(72, math.min(dropdownWidth, math.floor((usable - 124 - statusWidth) / 2)))
    ui.search:SetHeight(context.preview and 28 or Theme.Size.standard)
    ui.search:SetWidth(usable - filterWidth * 2 - statusWidth)
    ui.search:SetPoint("LEFT")
    local last = ui.search
    for _, dropdown in ipairs({ui.character, ui.profession, ui.learning}) do
        dropdown:SetWidth(dropdown == ui.learning and statusWidth or filterWidth)
        dropdown:SetPoint("LEFT", last, "RIGHT", last == ui.search and searchGap or filterGap, 0)
        last = dropdown
    end
    ui.toolbar:SetHeight(Theme.Size.standard)
    top = top + step
    ui.sourceFilters:SetShown(not context.preview)
    if not context.preview then
        ui.sourceFilters:SetPoint("TOPLEFT", inset, -top)
        ui.sourceFilters:SetSize(math.min(300, width), Theme.Size.standard)
        top = top + step
    end
    ui.panel:SetPoint("TOPLEFT", inset, -top)
    ui.panel:SetPoint("BOTTOMRIGHT", -inset, inset + step)
    ui.footer:SetPoint("BOTTOMLEFT", inset, inset)
    ui.footer:SetPoint("BOTTOMRIGHT", -inset, inset)
    ui.footer:SetHeight(Theme.Size.standard)
    return top + inset + step + 2 * Theme:GetPixelSize(ui.panel, 1)
end

local function DetailWidth()
    return math.max(Theme:MeasureText(Theme.Font.assist, Addon:T("FOREVER.OBSERVED")),
        Theme:MeasureText(Theme.Font.assist, Addon:T("FOREVER.OLD"))) + Theme.Table.cellInset * 2
end

function Page:Refresh(parent, context)
    local ui = parent.crafting
    if context.preview and parent.recipeDetails then parent.recipeDetails:Hide() end
    local surface = context.preview and "preview" or "main"
    if ui.surface ~= surface then
        if ui.surface then
            ui.filters[ui.surface] = {search=ui.search:GetText(), character=ui.character.value,
                profession=ui.profession.value, status=ui.learning.value,
                sourceKind=ui.sourceFilters.kind.value, sourceEvidence=ui.sourceFilters.evidence.value}
        end
        local filters = ui.filters[surface]
        ui.surface = surface
        ui.search:SetValue(filters.search or "")
        ui.character:SetValue(filters.character or "all")
        ui.profession:SetValue(filters.profession or "all")
        ui.learning:SetValue(filters.status or "all")
        ui.sourceFilters.kind:SetValue(filters.sourceKind)
        ui.sourceFilters.evidence:SetValue(filters.sourceEvidence)
        ui.panel.scroll:SetVerticalScroll(0)
    end
    local observedOnly = context.preview or ui.observedOnly:GetChecked()
    local entries, professions, knownProfessions, ownedProfessions = BuildSnapshot(context.characters, observedOnly)
    local function RecipeState(entry, characterID)
        local observation = entry.observations and entry.observations[characterID]
        if observation then return observation.learned and "learned" or "unlearned" end
        local known = knownProfessions[characterID]
        return known and not known[entry.professionID] and "not-applicable" or "unknown"
    end
    local admitted = {}
    local current = Core.Characters:GetCurrentID()
    for _, character in ipairs(context.characters) do
        if context.preview or HasSnapshot(character) or character.id == current then
            admitted[character.id] = true
        end
    end
    local selected = admitted[ui.character.value] and ui.character.value
    local allowed = selected and ownedProfessions[selected]
    local options, validProfessions = {}, {}
    for id, name in pairs(professions) do
        if not allowed or allowed[id] then
            validProfessions[id] = true
            options[#options + 1] = {value=id, label=name}
        end
    end
    table.sort(options, function(a, b) return a.label == b.label and a.value < b.value or a.label < b.label end)
    table.insert(options, 1, {value="all", label=Addon:T("UI.ALL_PROFESSIONS")})
    SetOptions(ui.profession, options, validProfessions)

    local professionID = validProfessions[ui.profession.value] and ui.profession.value or nil
    local characters, selectable = {}, {}
    options = {{value="all", label=Addon:T("UI.ALL_CHARACTERS")}}
    for _, character in ipairs(context.characters) do
        if admitted[character.id] and (not professionID or ownedProfessions[character.id][professionID]) then
            selectable[character.id] = true
            options[#options + 1] = {value=character.id, label=Matrix:CharacterName(character), class=character.class}
            if not selected or selected == character.id then characters[#characters + 1] = character end
        end
    end
    SetOptions(ui.character, options, selectable)
    local status = ui.learning.value
    local filtered = Matrix:Filter(entries, characters, {
        profession = professionID, allowedProfessions = allowed,
        search = ui.search:GetText():match("^%s*(.-)%s*$"),
        status = status ~= "all" and status or nil,
        accountCharacters = context.characters,
        sourceKind = not context.preview and ui.sourceFilters.kind.value,
        sourceEvidence = not context.preview and ui.sourceFilters.evidence.value,
        getSourceEvidence = Addon.RecipeDetails.GetSourceEvidence,
    }, RecipeState, nil, function(entry, query, itemID)
        return Addon.RecipeDetails:MatchesProduct(entry, query, itemID)
    end)
    local summary = {}
    local profile = Addon:GetProfessionProfile()
    if profile and profile.state == "known" then
        for _, profession in ipairs(profile.data.professions) do
            summary[#summary + 1] = Addon:T("FOREVER.PROFILE_LINE", profession.name, profession.skillLevel, profession.maxSkillLevel)
        end
    end
    ui.refreshStatus = profile and profile.state == "known" and self:Status() or Addon:T("FOREVER.PROFILE_PENDING")
    ui.refresh:SetState(Addon.Scanner.inWorld and Addon.Scanner.open and "default" or "disabled")
    local fixedHeight = Layout(parent, ui, context, table.concat(summary, " · "))
    local function Visible(id)
        return not context.GetFieldVisible or context:GetFieldVisible(id)
    end
    local horizontalInsets = Theme.Geometry.mainInset * 2
    local detailWidth = Visible("state") and DetailWidth() or nil
    local total = #filtered
    if context.preview then
        local _, rolesWidth = Matrix:GetRecipeCharacterWidths(context, characters, detailWidth)
        local width = (context.surfaceAvailableWidth or parent:GetWidth()) - horizontalInsets - 2 * Theme:GetPixelSize(ui.panel, 1)
        local headerHeight = (detailWidth or Visible("learned")) and #characters > 1
            and Matrix:GetRecipeWidth() + rolesWidth > width + 0.0001 and 72 or 42
        local limit = math.max(1, math.min(6, math.floor((parent:GetHeight() - fixedHeight - headerHeight) / ROW_HEIGHT)))
        for index = limit + 1, total do filtered[index] = nil end
    end
    ui.footer:SetText(context.preview and total > 0 and Addon:T("UI.PREVIEW_REMAINDER", #filtered, total)
        or Addon:T(observedOnly and "FOREVER.MATRIX_COUNTS" or "FOREVER.CATALOG_COUNTS", total, #entries))
    local showRecipes = Visible("recipe")
    local stateFirst = false
    for _, field in ipairs(context.fields or {}) do
        if field.id == "state" then stateFirst = true; break end
        if field.id == "learned" then break end
    end
    Matrix:Render(parent, ui.panel, context, filtered, characters, {
        pageKey = context.preview and "recipe-preview" or "recipe-matrix", inlinePager = context.preview,
        fixedHeight = fixedHeight, horizontalInsets = horizontalInsets, rowHeight = ROW_HEIGHT,
        showNames = showRecipes, showProfessions = Visible("profession"), showLearning = Visible("learned"),
        paintRecipe = function(row, entry, width, tagWidth)
            Addon.RecipeDetails:Paint(row, entry, width, tagWidth, showRecipes)
        end,
        bindCells = function(row, entry, visible)
            local openDetails = showRecipes and not context.preview and function()
                self:OpenRecipeDetails(parent, context, entry, RecipeState)
            end
            Addon.RecipeDetails:Bind(row, showRecipes and entry or nil, openDetails)
            -- Action Center (加入行动中心): learned cells and the product icon.
            if Addon.GoalTargets then
                Addon.GoalTargets:BindMatrixCells(row, entry, visible or {}, openDetails, context.preview)
            end
        end,
        getState = RecipeState, getDetail = Visible("state") and RecipeDetail or nil,
        detailWidth = detailWidth, detailFirst = stateFirst,
        professionName = function(id) return professions[id] end,
        emptyText = #entries == 0 and self:Status() or Addon:T("FOREVER.NO_MATCH"),
    })
    local function OpenDetails(entry, preferredCrafter) self:OpenRecipeDetails(parent, context, entry, RecipeState, preferredCrafter) end
    if not context.preview then
        if not Addon.RecipeService:ApplyOpen(context, entries, OpenDetails) then
            Matrix:RefreshDetails(parent, entries, OpenDetails)
        end
    end
end

function Page:Register()
    local ok, err = Core.AccountView:RegisterPage(Addon.NAME, {
        id=Addon.PAGE_ID, columnPager=true, title=Addon:T("FOREVER.TITLE"), fields=self:Fields(),fieldOrder=1,
        defaultEnabled=true, previewEnabled=true, scope={mode="realms"},
        settings = { title = Addon:T("FOREVER.TITLE"), CreateSettingsPanel = Addon.MerchantRecipeDisplay.CreateSettingsPanel },
        HasCharacterSnapshot=HasSnapshot,
        GetEligibleCharacters=function(characters, context)
            if not context.preview then return characters end
            local result = {}
            for _, character in ipairs(characters) do
                if HasSnapshot(character) then result[#result + 1] = character end
            end
            return result
        end,
        GetPreviewFields=function() return Core.Defaults:Copy(Addon.Store.db.settings.previewColumns) end,
        SetPreviewFieldVisible=function(id, shown)
            Addon.Store.db.settings.previewColumns[id] = shown == true
            Addon:NotifyChanged()
        end,
        GetSurfaceMetrics=function(context)
            local detailWidth = context:GetFieldVisible("state") and DetailWidth() or nil
            local characters, current = {}, Core.Characters:GetCurrentID()
            if detailWidth or context:GetFieldVisible("learned") then
                for _, character in ipairs(context.characters) do
                    if context.preview or HasSnapshot(character) or character.id == current then
                        characters[#characters + 1] = character
                    end
                end
            end
            local _, characterWidth = Matrix:GetRecipeCharacterWidths(context, characters, detailWidth)
            return {
                minContentWidth=540, naturalContentWidth=math.max(600, Matrix:GetRecipeWidth() + characterWidth + 24),
                minContentHeight=context.preview and 200 or 337, naturalContentHeight=context.preview and 370 or 537,
                horizontalOverflow="paginate", verticalOverflow="content",
            }
        end,
        Create=function(parent) Page:Create(parent) end,
        Refresh=function(parent, context) Page:Refresh(parent, context) end,
    })
    if not ok then return nil, err end
    return Core.Entry:RegisterBusinessEntry(Addon.NAME, {id="ycr", brokerName="YiboCrafting", pageID=Addon.PAGE_ID,
        text=Addon:T("FOREVER.TITLE"), icon="Interface\\AddOns\\YiboCrafting\\Media\\YiboCraftingIcon",
        defaultChannels={minimap=false, broker=false, builtinBar=false}})
end
