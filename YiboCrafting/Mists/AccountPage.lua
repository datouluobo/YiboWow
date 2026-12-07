local Addon, Core = _G.YiboCrafting, _G.YiboCore
if not (Core and Core.UITheme) then return end
local function L(key, ...)
    local fullKey = "UI." .. key
    return Core.Locale:Get("YiboCrafting", fullKey, ...)
end
local Theme = Core.UITheme
local Matrix, Product = Addon.RecipeMatrix, Addon.RecipeProduct
local Panel, Row, ClearRows = Matrix.Panel, Matrix.Row, Matrix.ClearRows
local PositionScroll, RenderVisibleRows, BindVisibleRows = Matrix.PositionScroll, Matrix.RenderVisibleRows, Matrix.BindVisibleRows
local Page = {}
Addon.AccountPage = Page

Page.BindVisibleRows = BindVisibleRows

local ID = "crafting"
local C = Theme.Colors
local H = Theme.Table.rowHeight
local professions = {
    [129] = "PROFESSION_129", [164] = "PROFESSION_164", [165] = "PROFESSION_165", [171] = "PROFESSION_171",
    [185] = "PROFESSION_185", [186] = "PROFESSION_186", [197] = "PROFESSION_197",
    [202] = "PROFESSION_202", [333] = "PROFESSION_333", [755] = "PROFESSION_755", [773] = "PROFESSION_773", [960] = "PROFESSION_960",
}
local EXCLUDED_PROFESSIONS = { [182] = true, [393] = true, [356] = true, [794] = true }
local PROFESSION_ORDER = {
    [171] = 10, [164] = 20, [333] = 30, [202] = 40,
    [773] = 60, [755] = 70, [165] = 80, [186] = 90,
    [197] = 110, [960] = 120, [185] = 200, [129] = 210,
}
local UNKNOWN_CATEGORY = "unknown"
local function CategoryKey(professionID, category, categoryID)
    return tostring(professionID) .. ":" .. tostring(categoryID or category or UNKNOWN_CATEGORY)
end
Page.CategoryKey = CategoryKey
local cachedProductNames = {}

-- GetItemInfo can initiate a server request. Filtering thousands of recipes
-- must never call it for uncached items or subscribe one request per recipe.
local function CachedProductName(itemID)
    local cached = cachedProductNames[itemID]
    if cached ~= nil then return cached or nil end
    cachedProductNames[itemID] = false
    if C_Item and type(C_Item.IsItemDataCachedByID) == "function" and C_Item.IsItemDataCachedByID(itemID) then
        local info = Core.ItemResolver:GetInfo(itemID)
        local name = info and info.name
        cachedProductNames[itemID] = name or false
        return name
    end
end

function Page:WatchProductNames(input, query, refresh)
    local watches = self.productNameWatches or {}
    self.productNameWatches = watches
    local pending
    watches[#watches + 1] = function(name)
        local search = (query() or ""):match("^%s*(.-)%s*$"):lower()
        if not pending and input:IsVisible() and search ~= "" and name:lower():find(search, 1, true) then
            pending = true
            local function Refresh()
                pending = nil
                if input:IsVisible() and (query() or ""):match("^%s*(.-)%s*$"):lower() == search then refresh() end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0.15, Refresh) else Refresh() end
        end
    end
    if self.productNameEvents then return self.productNameEvents end
    local frame = CreateFrame("Frame")
    self.productNameEvents = frame
    frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    frame:SetScript("OnEvent", function(_, _, itemID, success)
        if not success or not self.catalogItemIDs or not self.catalogItemIDs[itemID] or cachedProductNames[itemID] then return end
        local info = Core.ItemResolver:GetInfo(itemID)
        local name = info and info.name
        cachedProductNames[itemID] = name or false
        if name then for _, notify in ipairs(watches) do notify(name) end end
    end)
    return frame
end

local function Label(parent, size, color, justify)
    return Theme:CreateText(parent, size or Theme.Font.body, color or C.text, justify or "LEFT")
end

local function SetColor(text, color)
    text:SetTextColor(color[1], color[2], color[3])
end

-- Width of the panels' Core pixel border in UI units.  Content sits exactly
-- inside it, so insets use one border and budgets use two.
local function BorderPixel(panel)
    return Theme:GetPixelSize(panel, 1)
end

local function CharacterName(character, context)
    return Core.Characters:FormatName({
        id = character.id, name = character.name or L("UNKNOWN_CHARACTER"), realm = character.realm or L("UNKNOWN_REALM"),
    }, { nameMode = "original", realmMode = context.scope == "all" and "full" or "omit" })
end

local function ProfessionName(id, names)
    return (professions[id] and L(professions[id])) or names[id] or L("PROFESSION_ID", id)
end

local function CharacterHasProfession(characterID, professionID)
    local domain = Core.DataDomains:Get(characterID, "professions")
    if domain and domain.state == "known" and domain.data and type(domain.data.professions) == "table" then
        for _, profession in ipairs(domain.data.professions) do
            if profession.id == professionID then return true end
        end
        return false
    end
    local stored = Addon.Store:GetProfession(characterID, professionID)
    return stored and (next(stored.learnedRecipeIDs or {}) ~= nil or stored.recipeSpellSnapshot ~= nil) or false
end

function Page:CharactersForProfession(characters, professionID)
    if not professionID then return characters or {} end
    local visible = {}
    for _, character in ipairs(characters or {}) do
        if CharacterHasProfession(character.id, professionID) then
            visible[#visible + 1] = character
        end
    end
    return visible
end

local function ItemIcon(itemID)
    if not itemID then return nil end
    if C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        local ok, _, _, _, _, icon = pcall(C_Item.GetItemInfoInstant, itemID)
        if ok and icon then return icon end
    end
    if type(GetItemInfoInstant) == "function" then
        local ok, _, _, _, _, icon = pcall(GetItemInfoInstant, itemID)
        if ok and icon then return icon end
    end
    if type(GetItemIcon) == "function" then
        local ok, icon = pcall(GetItemIcon, itemID)
        if ok and icon then return icon end
    end
end

local function RecipeInfo(id)
    local name = GetSpellInfo and GetSpellInfo(id)
    local icon = GetSpellTexture and GetSpellTexture(id)
    return name or L("RECIPE_ID", id), icon
end

function Page:Snapshot(context)
    local names, ids, records = {}, {}, {}
    for _, character in ipairs(context.characters or {}) do
        local domain = Core.DataDomains:Get(character.id, "professions")
        for _, profession in ipairs(domain and domain.data and domain.data.professions or {}) do
            if profession.id and profession.name then names[profession.id] = profession.name end
        end
        for _, profession in ipairs(domain and domain.data and domain.data.professions or {}) do
            if profession.id and not EXCLUDED_PROFESSIONS[profession.id] then ids[profession.id] = true end
        end
    end
    -- The offline directory supplies evidence-backed candidate rows. Its
    -- evidence labels do not prove availability or completeness.
    local catalog = Addon.RecipeCatalog
    for professionID, recipes in pairs(catalog and catalog.professions or {}) do
        if not EXCLUDED_PROFESSIONS[professionID] then
            ids[professionID] = true
            for recipeID, data in pairs(recipes) do
                local key = professionID .. ":" .. recipeID
                local name, spellIcon = RecipeInfo(recipeID)
                local outputItemID = #data.outputItemIDs == 1 and data.outputItemIDs[1] or nil
                records[key] = {
                    key = key, id = recipeID, professionID = professionID,
                    name = name, spellIcon = spellIcon, outputItemID = outputItemID,
                    outputItemIDs = data.outputItemIDs, outputItemNames = data.outputItemNames,
                    categoryIDs = data.categoryIDs,
                    evidence = data.evidence, directoryStatus = catalog.status,
                    category = Addon.CategoryCatalog:Get(professionID, recipeID),
                }
            end
        end
    end
    -- Merge positive character facts, including historical spells outside the
    -- provisional directory. Scope changes only the character columns.
    for _, stored in pairs(Addon.Store.db.characters) do
        for professionID, profession in pairs(stored.professions or {}) do
            if not EXCLUDED_PROFESSIONS[professionID] then
                for recipeID in pairs(profession.learnedRecipeIDs or {}) do
                    if type(recipeID) == "number" and type(professionID) == "number"
                        and not (catalog and catalog.boundaryActions and catalog.boundaryActions[recipeID]) then
                        local key = professionID .. ":" .. recipeID
                        if not records[key] then
                            local name, spellIcon = RecipeInfo(recipeID)
                            records[key] = {
                                key = key, id = recipeID, professionID = professionID,
                                name = name, spellIcon = spellIcon,
                                category = (profession.recipeCategories and profession.recipeCategories[recipeID])
                                    or Addon.CategoryCatalog:Get(professionID, recipeID),
                            }
                            ids[professionID] = true
                        end
                        local outputItemID = profession.outputItemIDs and profession.outputItemIDs[recipeID]
                        local category = profession.recipeCategories and profession.recipeCategories[recipeID]
                        if category and not records[key].category then records[key].category = category end
                        if outputItemID and not next(records[key].outputItemIDs or {}) then
                            records[key].outputItemID = outputItemID
                            records[key].outputItemIDs = { outputItemID }
                        end
                    end
                end
            end
        end
    end
    local list, professionList, professionLabels, itemIDs = {}, {}, {}, {}
    for _, entry in pairs(records) do
        entry.categoryID = Addon.CategoryCatalog and Addon.CategoryCatalog.GetID and Addon.CategoryCatalog:GetID(entry.professionID, entry.id)
        entry.icon = ItemIcon(entry.outputItemID) or entry.spellIcon
        for _, itemID in ipairs(entry.outputItemIDs or {}) do itemIDs[itemID] = true end
        list[#list + 1] = entry
    end
    self.catalogItemIDs = itemIDs
    for professionID in pairs(ids) do
        local name = ProfessionName(professionID, names)
        professionLabels[professionID] = name
        professionList[#professionList + 1] = { id = professionID, name = name }
    end
    table.sort(professionList, function(a, b)
        local left, right = PROFESSION_ORDER[a.id] or 150, PROFESSION_ORDER[b.id] or 150
        if left ~= right then return left < right end
        return a.name < b.name
    end)
    table.sort(list, function(a, b)
        local leftOrder, rightOrder = PROFESSION_ORDER[a.professionID] or 150, PROFESSION_ORDER[b.professionID] or 150
        if leftOrder ~= rightOrder then return leftOrder < rightOrder end
        local left, right = professionLabels[a.professionID], professionLabels[b.professionID]
        if left ~= right then return left < right end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return list, professionList, names
end

function Page:ProfessionsForCharacter(professionList, characterID)
    if not characterID then return professionList end
    local visible = {}
    for _, profession in ipairs(professionList) do
        if CharacterHasProfession(characterID, profession.id) then visible[#visible + 1] = profession end
    end
    return visible
end

local function RecipeState(entry, characterID)
    return Addon.Store:GetRecipeState(characterID, entry.professionID, entry.id)
end

local function MatchesCategory(entry, category)
    return CategoryKey(entry.professionID, entry.category, entry.categoryID) == category
end

local function MatchesProduct(entry, query, exactID)
    for _, itemID in ipairs(entry.outputItemIDs or {}) do
        if exactID then
            if itemID == exactID then return true end
        else
            if tostring(itemID):find(query, 1, true) then return true end
            local cached = CachedProductName(itemID)
            local catalog = entry.outputItemNames and entry.outputItemNames[itemID]
            if (cached and cached:lower():find(query, 1, true))
                or (catalog and catalog:lower():find(query, 1, true)) then return true end
        end
    end
end

local function CatalogRecipe(entry)
    local profession = Addon.RecipeCatalog.professions[entry.professionID]
    return profession and profession[entry.id]
end

local function SourceEvidence(entry, kind)
    local recipe = CatalogRecipe(entry)
    if not recipe then return end
    if kind == "trainer" then return recipe.trainerVerified end
    if kind == "quest" then return recipe.questID ~= nil end
    return recipe.vendorEvidence == "verified", recipe.vendorEvidence == "review"
end

function Page:Filtered(entries, characters, state)
    state.getSourceEvidence = SourceEvidence
    if state.status and state.status:match("^account%-") then
        local known = {}
        state.accountState = function(entry, id)
            if known[id] == nil then
                local profile = Core.DataDomains:Get(id, "professions")
                known[id] = false
                if profile and profile.state == "known" then
                    local professionsByID = {}
                    for _, profession in ipairs(profile.data.professions) do professionsByID[profession.id] = true end
                    known[id] = professionsByID
                end
            end
            if known[id] and not known[id][entry.professionID] then return "not-applicable" end
            return RecipeState(entry, id)
        end
    end
    return Matrix:Filter(entries, characters, state, RecipeState, MatchesCategory, MatchesProduct)
end

function Page:OpenRecipeDetails(parent, context, entry, preferredCrafter)
    local recipe = CatalogRecipe(entry)
    local options = {
        context = context, crafters = self:CharactersForProfession(context.characters, entry.professionID),
        getState = RecipeState, materials = recipe and recipe.materials, preferredCrafter = preferredCrafter,
        itemName = function(id, unresolved)
            local info = Core.ItemResolver:GetInfo(id)
            if unresolved and not info.name and info.state ~= "failed" then unresolved[id] = true end
            return info.name or L("RECIPE_ITEM_ID", id)
        end,
    }
    options.appendDetails = function(lines, unresolved, appendMaterials)
        appendMaterials()
        lines[#lines + 1] = { kind = "section", text = L("RECIPE_SOURCES") }
        local firstSource = #lines + 1
        if recipe and recipe.teachingItemID then
            lines[#lines + 1] = L("RECIPE_TEACHING_ITEM", options.itemName(recipe.teachingItemID, unresolved))
        end
        if recipe and recipe.vendorEvidence then
            local label = recipe.honorCost and L("RECIPE_SOURCE_HONOR", recipe.honorCost) or L("SOURCE_VENDOR")
            lines[#lines + 1] = L("SOURCE_EVIDENCE_LINE", label,
                L(recipe.vendorEvidence == "verified" and "SOURCE_VERIFIED" or "SOURCE_REVIEW"))
        end
        if recipe and recipe.trainerVerified then
            lines[#lines + 1] = L("SOURCE_EVIDENCE_LINE", L("SOURCE_TRAINER"), L("SOURCE_VERIFIED"))
        end
        if recipe and recipe.questID then
            lines[#lines + 1] = L("SOURCE_EVIDENCE_LINE", L("SOURCE_QUEST_ID", recipe.questID), L("SOURCE_VERIFIED"))
        end
        if #lines < firstSource then lines[#lines + 1] = L("RECIPE_SOURCE_UNKNOWN") end
    end
    Matrix:OpenDetails(parent, entry, options)
end

-- `top` is the content offset below the panel's top border; pass
-- `absoluteTop` when it is measured from the panel edge (title areas).
-- Core re-runs the anchor after every pixel-size change.
function Page:Create(parent, backToComparison)
    parent.crafting = { backToComparison = backToComparison }
    local ui = parent.crafting
    ui.toolbar = CreateFrame("Frame", nil, parent)
    ui.search = Theme:CreateInput(ui.toolbar, {
        maxLetters = 512, height = 28, placeholder = L("SEARCH"),
        OnSubmit = function()
            ui.searchGeneration = (ui.searchGeneration or 0) + 1
            if ui.search:IsShown() and ui.renderedSearch ~= ui.state.search then Page:RenderResults(parent) end
        end,
        OnChanged = function(text, userInput)
            if not userInput then return end
            ui.state.search = text or ""
            ui.searchGeneration = (ui.searchGeneration or 0) + 1
            local generation = ui.searchGeneration
            if C_Timer and C_Timer.After then
                C_Timer.After(0.15, function()
                    if generation == ui.searchGeneration and ui.search:IsShown()
                        and ui.renderedSearch ~= ui.state.search then Page:RenderResults(parent) end
                end)
            elseif ui.search:IsShown() then Page:RenderResults(parent) end
        end,
        OnFocus = function(focused, input)
            input.placeholder:SetShown(not focused and input:GetText() == "")
        end,
    })
    Theme:AttachClearButton(ui.search, { OnClear = function()
        ui.state.search = ""
        ui.searchGeneration = (ui.searchGeneration or 0) + 1
        if ui.search:IsShown() then Page:RenderResults(parent) end
    end })
    ui.searchHint = ui.search.placeholder
    ui.profession = Theme:CreateDropdown(ui.toolbar, 130)
    ui.category = Theme:CreateDropdown(ui.toolbar, 110)
    ui.character = Theme:CreateDropdown(ui.toolbar, 120, nil, "character")
    ui.status = Theme:CreateDropdown(ui.toolbar, 110)
    ui.sourceFilters = Matrix:CreateSourceFilters(ui.toolbar, function()
        self.sourceKind, self.sourceEvidence = ui.sourceFilters.kind.value, ui.sourceFilters.evidence.value
        ui.matrix.scroll:SetVerticalScroll(0); ui.list.scroll:SetVerticalScroll(0)
        Core.AccountView:NotifyPageChanged(ID)
    end)
    ui.modeRecipe = Theme:CreateButton(ui.toolbar, 66, L("RECIPES"), "view")
    ui.modeProfession = Theme:CreateButton(ui.toolbar, 66, L("PROFESSIONS"), "view")
    for mode, button in pairs({ recipes = ui.modeRecipe, professions = ui.modeProfession }) do
        button:SetScript("OnClick", function()
            if mode == "professions" and ui.state.professionFilter then
                ui.state.profession = ui.state.professionFilter
                ui.state.selectedRecipe = nil
                ui.list.scroll:SetVerticalScroll(0)
            end
            ui.state.category = nil
            Addon.Store.db.settings.viewMode = mode
            Core.AccountView:NotifyPageChanged(ID)
        end)
    end
    if backToComparison then
        ui.modeProfession.label:SetText(L("RECIPE_COMPARISON"))
        ui.modeProfession:SetScript("OnClick", backToComparison)
    end
    ui.matrix = Matrix:Create(parent)
    self.matrixPanel = ui.matrix -- Pixel-size reference for surface metrics.
    ui.professions = Panel(parent)
    ui.professions.title = Label(ui.professions, Theme.Font.section, C.text)
    ui.professions.title:SetText(L("PROFESSIONS"))
    ui.professions.scroll = Theme:CreateScrollFrame(ui.professions)
    ui.professions.body = CreateFrame("Frame", nil, ui.professions.scroll)
    ui.professions.scroll:SetScrollChild(ui.professions.body)
    ui.professions.rows = {}
    ui.professions.empty = Label(ui.professions, Theme.Font.assist, C.muted, "CENTER")
    ui.professions.empty:SetPoint("CENTER", ui.professions, "CENTER", 0, -12)
    ui.professions.empty:SetHeight(80)
    ui.professions.empty:SetWordWrap(true)
    ui.list = Panel(parent)
    ui.list.header = Label(ui.list, Theme.Font.assist, C.muted)
    ui.list.scroll = Theme:CreateScrollFrame(ui.list)
    ui.list.body = CreateFrame("Frame", nil, ui.list.scroll)
    ui.list.scroll:SetScrollChild(ui.list.body)
    ui.list.rows = {}
    BindVisibleRows(ui.list)
    ui.list.empty = Label(ui.list, Theme.Font.body, C.muted, "CENTER")
    ui.list.empty:SetPoint("CENTER", ui.list, "CENTER")
    ui.list.empty:SetWordWrap(true)
    ui.detail = Panel(parent)
    ui.detail.title = Label(ui.detail, Theme.Font.section, C.text)
    local detailsLabel = L("OPEN_RECIPE_DETAILS")
    ui.detail.open = Theme:CreateButton(ui.detail, Theme:GetIconTextColumnWidth(0, Theme.Font.body, detailsLabel, 1), detailsLabel, "secondary")
    ui.detail.open:SetPoint("TOPRIGHT", -12, -5)
    ui.detail.icon = ui.detail:CreateTexture(nil, "ARTWORK")
    ui.detail.name = Label(ui.detail, Theme.Font.section, C.accent)
    ui.detail.meta = Label(ui.detail, Theme.Font.body, C.text)
    ui.detail.note = Label(ui.detail, Theme.Font.assist, C.warning)
    ui.detail.note:SetWordWrap(true)
    ui.detail.characters = Theme:CreateScrollFrame(ui.detail)
    ui.detail.scroll = ui.detail.characters
    ui.detail.body = CreateFrame("Frame", nil, ui.detail.characters)
    ui.detail.characters:SetScrollChild(ui.detail.body)
    ui.detail.rows = {}
    BindVisibleRows(ui.detail)
    ui.detail.empty = Label(ui.detail, Theme.Font.assist, C.muted, "CENTER")
    ui.detail.empty:SetPoint("CENTER", ui.detail.characters, "CENTER")
    ui.detail.empty:SetText(L("NO_OWNERS"))
    ui.footer = Label(parent, Theme.Font.assist, C.muted)
    ui.rolePagerAnchor = CreateFrame("Frame", nil, parent)
    ui.rolePagerAnchor:SetSize(1, 26)
    ui.state = { search = "" }
    ui.itemEvents = self:WatchProductNames(ui.search, function() return ui.state.search end, function() self:RenderResults(parent) end)
end

local function ToolbarHeight(context, width)
    if not context.preview then return 70 end
    local function Field(label, minimum) return math.max(minimum, Theme:GetIconTextColumnWidth(16, Theme.Font.body, label, 1)) end
    local fields = Field(L("ALL_CHARACTERS"), 96) + Field(L("ALL_PROFESSIONS"), 88)
        + Field(L("SELECT_PROFESSION"), 88) + Field(L("ACCOUNT_UNLEARNED"), 88) + 34 + 12
    return fields + 120 > width and 70 or 32
end
-- Profession names are shown in the recipe column header, not as rows.
local function MatrixBodyHeight(entries)
    return #entries * H
end
local function MatrixFixedHeight(context, width, headerHeight, px)
    local inset = Theme:GetMatrixInsets(false)
    return inset.top + inset.bottom + ToolbarHeight(context, width) + 5 + (headerHeight or 42) + 2 * px + 32
end
function Page:GetMatrixEntries(context, entries, state, toolbarHeight)
    local characters = self:CharactersForProfession(context.characters, state.professionFilter)
    local filtered = self:Filtered(entries, characters, { search = state.search, profession = state.professionFilter,
        category = state.category, character = state.character, status = state.status, accountCharacters = context.characters,
        sourceKind = not context.preview and self.sourceKind, sourceEvidence = not context.preview and self.sourceEvidence })
    if not context.preview then return filtered, #filtered, characters end
    local subset, used, last = {}, 0, nil
    local budget = math.max(H + 26, math.min(360, context.surfaceAvailableHeight or 360) - (toolbarHeight + 72 + 48))
    for _, entry in ipairs(filtered) do
        local cost = H + (last ~= entry.professionID and 26 or 0)
        if used + cost > budget then break end
        subset[#subset + 1], used, last = entry, used + cost, entry.professionID
    end
    return subset, #filtered, characters
end
function Page:GetMatrixSurfaceMetrics(context)
    local state = (context.preview and self.previewFilterState or self.filterState) or { search = "" }
    local characters = self:CharactersForProfession(context.characters, state.professionFilter)
    local recipeWidth = Matrix:GetRecipeWidth()
    local inset = Theme:GetMatrixInsets(false)
    local px = BorderPixel(self.matrixPanel)
    local _, characterWidth = Matrix:GetRecipeCharacterWidths(context, characters)
    local naturalWidth = math.max(760, recipeWidth + characterWidth + inset.left + inset.right + 2 * px)
    local width = math.max(1, math.min(naturalWidth, context.surfaceAvailableWidth or naturalWidth) - inset.left - inset.right)
    local snapshot = context.craftingSurfaceSnapshot
    if not snapshot then
        local entries, professions, names = self:Snapshot(context)
        snapshot = { entries = entries, professions = professions, names = names }; context.craftingSurfaceSnapshot = snapshot
    end
    local entries = self:GetMatrixEntries(context, snapshot.entries, state, ToolbarHeight(context, width))
    local fixedHeight = MatrixFixedHeight(context, width, nil, px)
    return { minContentWidth = 760, naturalContentWidth = naturalWidth,
        minContentHeight = context.preview and 180 or 470,
        naturalContentHeight = context.preview and math.min(360, context.surfaceAvailableHeight or 360) or 640,
        scrollContentHeight = MatrixBodyHeight(entries), scrollFixedHeight = fixedHeight,
        horizontalOverflow = "paginate", verticalOverflow = "content" }
end

function Page:Layout(parent, context, mode)
    local ui = parent.crafting
    local inset = Theme:GetMatrixInsets(false)
    local width = math.max(1, (context.surfaceAvailableWidth or parent:GetWidth() or 900) - inset.left - inset.right)
    ui.toolbar:ClearAllPoints(); ui.toolbar:SetPoint("TOPLEFT", parent, "TOPLEFT", inset.left, -inset.top)
    ui.toolbar:SetSize(width, 32)
    local modeButtonWidth = math.max(66, Theme:GetIconTextColumnWidth(0, Theme.Font.body, L("PROFESSIONS"), 1))
    ui.modeRecipe:SetWidth(modeButtonWidth); ui.modeProfession:SetWidth(modeButtonWidth)
    local modeWidth = modeButtonWidth * 2 + 4
    ui.modeRecipe:SetShown(not context.preview and not ui.backToComparison)
    ui.modeProfession:SetShown(not context.preview)
    ui.sourceFilters:SetShown(not context.preview)
    if ui.backToComparison then
        ui.comparisonButtonWidth = math.max(66, Theme:GetIconTextColumnWidth(0, Theme.Font.body, L("RECIPE_COMPARISON"), 1))
        ui.modeProfession:SetWidth(ui.comparisonButtonWidth)
        modeWidth = ui.comparisonButtonWidth
    end
    if context.preview then modeWidth = 0 end
    local gapBudget = mode == "recipes" and 34 or 28
    local function FilterWidth(label, base)
        return math.max(base, Theme:GetIconTextColumnWidth(16, Theme.Font.body, label, 1))
    end
    local characterWidth = FilterWidth(L("ALL_CHARACTERS"), 96)
    local professionWidth = mode == "recipes" and FilterWidth(L("ALL_PROFESSIONS"), 88) or 0
    local categoryWidth = FilterWidth(L("SELECT_PROFESSION"), 88)
    local statusWidth = FilterWidth(L("ACCOUNT_UNLEARNED"), 88)
    local fixedWidth = characterWidth + professionWidth + categoryWidth + statusWidth + modeWidth + gapBudget + 12
    local searchWidth = math.max(120, math.min(300, width - fixedWidth))
    ui.profession:SetWidth(professionWidth); ui.character:SetWidth(characterWidth)
    ui.category:SetWidth(categoryWidth); ui.status:SetWidth(statusWidth)
    ui.modeProfession:ClearAllPoints(); ui.modeProfession:SetPoint("RIGHT", ui.toolbar, "RIGHT", -2, 0)
    ui.modeRecipe:ClearAllPoints(); ui.modeRecipe:SetPoint("RIGHT", ui.modeProfession, "LEFT", 0, 0)
    ui.search:ClearAllPoints(); ui.search:SetPoint("LEFT", ui.toolbar, "LEFT", 6, 0)
    ui.search:SetWidth(searchWidth)
    ui.character:ClearAllPoints(); ui.character:SetPoint("LEFT", ui.search, "RIGHT", 6, 0)
    ui.profession:ClearAllPoints(); ui.profession:SetPoint("LEFT", ui.character, "RIGHT", 4, 0)
    ui.profession:SetShown(mode == "recipes")
    if mode ~= "recipes" then ui.profession.menu:Hide() end
    ui.category:ClearAllPoints()
    if mode == "recipes" then ui.category:SetPoint("LEFT", ui.profession, "RIGHT", 4, 0)
    else ui.category:SetPoint("LEFT", ui.character, "RIGHT", 6, 0) end
    ui.status:ClearAllPoints(); ui.status:SetPoint("LEFT", ui.category, "RIGHT", 4, 0)
    if ToolbarHeight(context, width) > 32 then
        ui.toolbar:SetHeight(70)
        local sourceWidth = context.preview and 0 or math.min(300, math.max(150, width - modeWidth - 148))
        ui.search:SetWidth(math.max(120, width - modeWidth - sourceWidth - 28))
        ui.search:ClearAllPoints(); ui.search:SetPoint("TOPLEFT", ui.toolbar, "TOPLEFT", 6, -2)
        ui.modeProfession:ClearAllPoints(); ui.modeProfession:SetPoint("TOPRIGHT", ui.toolbar, "TOPRIGHT", -2, -2)
        ui.character:ClearAllPoints(); ui.character:SetPoint("TOPLEFT", ui.toolbar, "TOPLEFT", 6, -38)
        if not context.preview then
            ui.sourceFilters:ClearAllPoints()
            ui.sourceFilters:SetSize(sourceWidth, Theme.Size.standard)
            ui.sourceFilters:SetPoint("TOPRIGHT", ui.backToComparison and ui.modeProfession or ui.modeRecipe, "TOPLEFT", -8, 0)
        end
    end
    local contentTop = ui.toolbar
    ui.footer:ClearAllPoints(); ui.footer:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset.left, inset.bottom)
    ui.footer:SetWidth(math.max(240, width - 4)); ui.footer:SetHeight(28); ui.footer:SetWordWrap(true)
    ui.rolePagerAnchor:ClearAllPoints()
    ui.rolePagerAnchor:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset.right, inset.bottom)
    if mode == "recipes" then
        ui.matrixWidth = width
        ui.professions:Hide(); ui.list:Hide(); ui.detail:Hide(); ui.matrix:Show()
        ui.matrix:ClearAllPoints(); ui.matrix:SetPoint("TOPLEFT", contentTop, "BOTTOMLEFT", 0, -Theme.Space.xs)
        ui.matrix:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset.right, inset.bottom + 32)
    else
        ui.matrix:Hide(); ui.professions:Show(); ui.list:Show(); ui.detail:Show()
        local left = math.min(140, math.max(126, math.floor(width * 0.15)))
        local right = math.min(325, math.max(300, math.floor(width * 0.36)))
        local middle = math.max(180, width - left - right - 10)
        ui.professionWidth, ui.listWidth, ui.detailWidth = left, middle, right
        ui.professions:ClearAllPoints(); ui.professions:SetPoint("TOPLEFT", contentTop, "BOTTOMLEFT", 0, -Theme.Space.xs)
        ui.professions:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset.left, inset.bottom + 32)
        ui.professions:SetWidth(left)
        ui.list:ClearAllPoints(); ui.list:SetPoint("TOPLEFT", ui.professions, "TOPRIGHT", 5, 0)
        ui.list:SetPoint("BOTTOMLEFT", ui.professions, "BOTTOMRIGHT", 5, 0); ui.list:SetWidth(middle)
        ui.detail:ClearAllPoints(); ui.detail:SetPoint("TOPLEFT", ui.list, "TOPRIGHT", 5, 0)
        ui.detail:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset.right, inset.bottom + 32)
    end
end

local function RenderSimpleList(panel, entries, selected, width, click)
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -11)
    PositionScroll(panel, 42, true)
    width = math.max(1, width - 2 * BorderPixel(panel))
    for index, entry in ipairs(entries) do
        local row = Row(panel, index)
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 0, -(index - 1) * 38)
        row:SetSize(width, 38)
        local fill = selected == entry.id and C.selected or (Theme:GetDataRowColor(index))
        row:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
        row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", row, "LEFT", 9, 0); row.icon:SetSize(25, 25)
        row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.name:SetPoint("RIGHT", row, "RIGHT", -4, 0); row.name:SetText(entry.name)
        row.meta:Hide()
        row:SetScript("OnClick", function() click(entry.id) end)
        row:Show()
    end
    ClearRows(panel, #entries + 1)
    panel.body:SetSize(width, math.max(1, #entries * 38))
    panel.scroll:SetContentHeight(#entries * 38); panel.scroll:RefreshScrollbar()
end

local function HasGameTooltipContent()
    return GameTooltip:NumLines() > 0
end

function Page:ShowRecipeTooltip(owner, entry)
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:ClearLines()
    local shown = false
    if GameTooltip.SetSpellByID then
        local ok = pcall(GameTooltip.SetSpellByID, GameTooltip, entry.id)
        shown = ok and HasGameTooltipContent()
    end
    if not shown and GameTooltip.SetHyperlink then
        GameTooltip:ClearLines()
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. entry.id)
        shown = ok and HasGameTooltipContent()
    end
    if not shown then
        GameTooltip:ClearLines()
        GameTooltip:SetText(entry.name)
    end
    GameTooltip:Show()
end

local function SetRecipeNameHit(row, entry, left, width, onClick)
    local hit = row.nameHit
    if not hit then
        hit = CreateFrame("Button", nil, row)
        row.nameHit = hit
    end
    hit:ClearAllPoints(); hit:SetPoint("LEFT", row, "LEFT", left, 0)
    hit:SetSize(math.max(1, width), row:GetHeight())
    hit:SetScript("OnEnter", function(self) Page:ShowRecipeTooltip(self, entry) end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hit:SetScript("OnClick", onClick)
    hit:Show()
    row:SetScript("OnEnter", nil); row:SetScript("OnLeave", nil)
end

function Page:RenderCompactRecipeList(panel, entries, onSelect)
    local rowHeight, inset, iconWidth = Theme.Table.rowHeight, Theme.Geometry.compactColumnInset, 16
    local nameLeft = inset + iconWidth + Theme.Table.iconTextGap
    local items = {}
    for index, entry in ipairs(entries) do
        items[index] = { entry = entry, top = (index - 1) * rowHeight, height = rowHeight }
    end
    RenderVisibleRows(panel, items, #items * rowHeight, function(row, item, index)
        local entry = item.entry
        local fill = entry.key == panel.selectedKey and C.selected or Theme:GetDataRowColor(index)
        row:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
        row.icon:SetPoint("LEFT", inset, 0)
        row.icon:SetSize(iconWidth, iconWidth)
        row.name:SetPoint("LEFT", nameLeft, 0)
        row.name:SetPoint("RIGHT", -inset, 0)
        row.name:SetWordWrap(false)
        row.name:SetText(entry.name)
        row.meta:Hide()
        local function Select() onSelect(entry) end
        row:SetScript("OnClick", Select)
        SetRecipeNameHit(row, entry, nameLeft, panel.contentWidth - nameLeft - inset, Select)
        Product:Apply(row, entry.outputItemID, entry.icon, true, Select)
        if Addon.GoalTargets and Addon.GoalTargets.ref then Addon.GoalTargets:BindRecipeHits(row, entry) end
    end)
end

local function PaintMatrixRecipe(row, entry, recipeWidth, tagWidth, showNames)
    row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", row, "LEFT", 7, 0); row.icon:SetSize(21, 21)
    local actionPadding = Addon.GoalTargets and Addon.GoalTargets.ref and 18 or 0
    row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row.icon, "RIGHT", 6 + actionPadding, 0)
    row.name:SetWidth(math.max(1, recipeWidth - 36 - 2 * actionPadding - tagWidth)); row.name:SetText(entry.name); SetColor(row.name, C.text)
    row.name:SetShown(showNames)
end

local function BindMatrixCells(row, entry, characters, ui, panel, showNames, recipeWidth, openDetails)
    local function SelectRecipe()
        ui.state.selectedRecipe = entry.key
        panel.renderVisible(true)
    end
    local actionPadding = Addon.GoalTargets and Addon.GoalTargets.ref and 18 or 0
    row:SetScript("OnClick", SelectRecipe)
    SetRecipeNameHit(row, entry, 34 + actionPadding, recipeWidth - 36 - actionPadding, openDetails or SelectRecipe)
    Product:Apply(row, entry.outputItemID, entry.icon, showNames, SelectRecipe)
    row.nameHit:SetShown(showNames)
    if Addon.GoalTargets and Addon.GoalTargets.ref then
        row.goalHits = row.goalHits or {}
        Addon.GoalTargets:Bind(row, entry, nil, SelectRecipe, false)
        Addon.GoalTargets:BindRecipeHits(row, entry)
        for index, character in ipairs(characters) do
            local hit = row.goalHits[index] or CreateFrame("Button", nil, row)
            row.goalHits[index] = hit
            hit:SetAllPoints(row.cells[index])
            hit:SetFrameLevel(row:GetFrameLevel() + 2)
            if RecipeState(entry, character.id) == "learned" then
                Addon.GoalTargets:Bind(hit, entry, character.id, SelectRecipe)
                hit:Show()
            else
                Core.BusinessItemActions:Unbind(hit)
                hit:Hide()
            end
        end
        for index = #characters + 1, #row.goalHits do row.goalHits[index]:Hide() end
    end
end

function Page:RenderMatrix(parent, context, entries, names)
    local ui, panel = parent.crafting, parent.crafting.matrix
    local characters = context.characters or {}
    local showNames = not context.GetFieldVisible or context:GetFieldVisible("recipe-name")
    local showStates = not context.GetFieldVisible or context:GetFieldVisible("recipe-state")
    local hasFilter = ui.state.search ~= "" or ui.state.professionFilter or ui.state.category or ui.state.character or ui.state.status
        or (not context.preview and (self.sourceKind or self.sourceEvidence))
    Matrix:Render(parent, panel, context, entries, characters, {
        pageKey = "characters", inlinePager = true,
        fixedHeight = MatrixFixedHeight(context, ui.matrixWidth, 0, BorderPixel(panel)),
        showNames = showNames, showProfessions = showNames, showLearning = showStates,
        selectedKey = ui.state.selectedRecipe, getState = RecipeState,
        emptyText = hasFilter and L("EMPTY_FILTER") or L("EMPTY_CATALOG"),
        professionName = function(id) return ProfessionName(id, names) end,
        paintRecipe = function(row, entry, width, tagWidth) PaintMatrixRecipe(row, entry, width, tagWidth, showNames) end,
        bindCells = function(row, entry, visible, width)
            local openDetails = not context.preview and function() self:OpenRecipeDetails(parent, ui.snapshot.context, entry) end
            BindMatrixCells(row, entry, visible, ui, panel, showNames, width, openDetails)
        end,
    })
    if #characters == 0 then
        ui.footer:SetText(ui.state.professionFilter
            and L("NO_CONFIRMED_OWNERS")
            or L("NO_CHARACTERS"))
    else ui.footer:SetText(L("STATE_NOTE")) end
end

function Page:RenderDetail(parent, context, entry, names)
    local detail = parent.crafting.detail
    detail.title:ClearAllPoints(); detail.title:SetPoint("TOPLEFT", detail, "TOPLEFT", 12, -11)
    detail.title:SetText(L("DETAILS"))
    detail.open:SetShown(entry ~= nil)
    detail.open:SetScript("OnClick", entry and function() self:OpenRecipeDetails(parent, context, entry) end or nil)
    detail.icon:ClearAllPoints(); detail.icon:SetPoint("TOPLEFT", detail, "TOPLEFT", 14, -50)
    detail.icon:SetSize(42, 42)
    detail.name:ClearAllPoints(); detail.name:SetPoint("LEFT", detail.icon, "RIGHT", 10, 0)
    detail.name:SetPoint("RIGHT", detail, "RIGHT", -10, 0)
    detail.meta:ClearAllPoints(); detail.meta:SetPoint("TOPLEFT", detail.icon, "BOTTOMLEFT", 0, -16)
    detail.meta:SetPoint("RIGHT", detail, "RIGHT", -10, 0); detail.meta:SetHeight(64)
    detail.note:ClearAllPoints(); detail.note:SetPoint("TOPLEFT", detail.meta, "BOTTOMLEFT", 0, -10)
    detail.note:SetPoint("RIGHT", detail, "RIGHT", -10, 0); detail.note:SetHeight(80)
    detail.characters:ClearAllPoints(); detail.characters:SetPoint("TOPLEFT", detail.note, "BOTTOMLEFT", 0, -12)
    detail.characters:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -12, 10)
    local hit = Product:Apply(detail, entry and entry.outputItemID, entry and entry.icon, entry ~= nil)
    if hit and hit:IsShown() and Addon.GoalTargets and Addon.GoalTargets.ref then
        Addon.GoalTargets:BindProductHit(hit, entry)
    end
    detail.name:SetText(entry and entry.name or L("SELECT_RECIPE"))
    detail.meta:SetText(entry and L("DETAIL_META", ProfessionName(entry.professionID, names),
        entry.category or L("UNCATEGORIZED"), entry.id,
        L(entry.directoryStatus == "provisional" and "CATALOG_SOURCE" or "CHARACTER_SOURCE")) or "")
    detail.note:SetText(entry and (entry.directoryStatus == "provisional"
        and L("DETAIL_NOTE")
        or L("RECORDED_NOTE")) or L("DETAIL_EMPTY"))
    local width = math.max(1, parent.crafting.detailWidth - 26)
    local recipeKey = entry and entry.key
    if detail.currentRecipeKey ~= recipeKey then
        detail.currentRecipeKey = recipeKey
        detail.characters:SetVerticalScroll(0)
    end
    local items = {}
    for _, character in ipairs(entry and context.characters or {}) do
        if CharacterHasProfession(character.id, entry.professionID) then
            items[#items + 1] = { character = character, top = #items * 32, height = 32 }
        end
    end
    detail.contentWidth = width
    RenderVisibleRows(detail, items, #items * 32, function(row, item, index)
        local character = item.character
        local fill = Theme:GetDataRowColor(index)
        row:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
        row.icon:Hide(); row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row, "LEFT", 7, 0)
        row.name:SetWidth(math.max(1, width - 95)); row.name:SetText(CharacterName(character, context))
        row.meta:ClearAllPoints(); row.meta:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row.meta:SetWidth(80)
        local state = Addon.Store:GetRecipeState(character.id, entry.professionID, entry.id)
        row.meta:SetText(state == "learned" and L("LEARNED") or (state == "unlearned" and L("UNLEARNED") or L("UNKNOWN")))
        SetColor(row.meta, state == "learned" and C.accent or (state == "unlearned" and C.muted or C.warning))
        row:SetScript("OnClick", nil)
    end)
    detail.empty:SetShown(entry ~= nil and #items == 0)
end

function Page:RenderProfessionMode(parent, context, entries, professionList, names)
    local ui = parent.crafting
    local visibleProfessions = self:ProfessionsForCharacter(professionList, ui.state.character)
    local foundProfession = false
    for _, profession in ipairs(visibleProfessions) do
        if profession.id == ui.state.profession then foundProfession = true; break end
    end
    if not foundProfession then
        ui.state.profession = visibleProfessions[1] and visibleProfessions[1].id
        ui.state.selectedRecipe = nil
        ui.list.scroll:SetVerticalScroll(0)
    end
    local professionRows = {}
    for _, profession in ipairs(visibleProfessions) do
        local icon
        for _, character in ipairs(context.characters) do
            local domain = Core.DataDomains:Get(character.id, "professions")
            for _, item in ipairs(domain and domain.data and domain.data.professions or {}) do
                if item.id == profession.id then icon = item.icon; break end
            end
            if icon then break end
        end
        professionRows[#professionRows + 1] = { id = profession.id, name = profession.name, icon = icon }
    end
    RenderSimpleList(ui.professions, professionRows, ui.state.profession, ui.professionWidth, function(id)
        ui.state.profession = id; ui.state.selectedRecipe = nil; ui.state.category = nil
        ui.list.scroll:SetVerticalScroll(0)
        Core.AccountView:NotifyPageChanged(ID)
    end)
    ui.professions.empty:SetWidth(math.max(110, ui.professionWidth - 20))
    ui.professions.empty:SetText(ui.state.character and L("SYNC_PROFESSIONS") or L("NO_PROFESSION_DATA"))
    ui.professions.empty:SetShown(#professionRows == 0)
    local selected = {}
    for _, entry in ipairs(entries) do
        if entry.professionID == ui.state.profession then selected[#selected + 1] = entry end
    end
    ui.list.header:ClearAllPoints(); ui.list.header:SetPoint("TOPLEFT", ui.list, "TOPLEFT", 12, -12)
    ui.list.header:SetText(L("RECIPE_COUNT", #selected))
    PositionScroll(ui.list, 42, true)
    local width = math.max(1, ui.listWidth - 2 * BorderPixel(ui.list))
    local selectedEntry
    for _, entry in ipairs(selected) do
        if entry.key == ui.state.selectedRecipe then selectedEntry = entry; break end
    end
    if not selectedEntry and selected[1] then
        selectedEntry = selected[1]; ui.state.selectedRecipe = selectedEntry.key
    end
    local items = {}
    for index, entry in ipairs(selected) do
        items[index] = { entry = entry, top = (index - 1) * 42, height = 42 }
    end
    ui.list.contentWidth = width
    RenderVisibleRows(ui.list, items, #selected * 42, function(row, item, index)
        local entry = item.entry
        row.goalHits = row.goalHits or {}
        local fill = entry.key == ui.state.selectedRecipe and C.selected or (Theme:GetDataRowColor(index))
        row:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
        row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", row, "LEFT", 8, 0); row.icon:SetSize(27, 27)
        local actionPadding = Addon.GoalTargets and Addon.GoalTargets.ref and 18 or 0
        row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row.icon, "RIGHT", 8 + actionPadding, 0)
        row.name:SetPoint("RIGHT", row, "RIGHT", -4 - actionPadding, 0); row.name:SetText(entry.name); SetColor(row.name, C.text)
        row.meta:Hide()
        local function SelectRecipe()
            ui.state.selectedRecipe = entry.key
            ui.list.renderVisible(true)
            self:RenderDetail(parent, context, entry, names)
        end
        row:SetScript("OnClick", SelectRecipe)
        SetRecipeNameHit(row, entry, 43 + actionPadding, width - 47 - actionPadding, SelectRecipe)
        Product:Apply(row, entry.outputItemID, entry.icon, true, SelectRecipe)
        if Addon.GoalTargets and Addon.GoalTargets.ref then Addon.GoalTargets:BindRecipeHits(row, entry) end
    end)
    ui.list.empty:ClearAllPoints(); ui.list.empty:SetPoint("CENTER", ui.list, "CENTER", 0, -12)
    ui.list.empty:SetWidth(math.max(140, width - 32))
    local emptyText = ""
    if #visibleProfessions == 0 then
        emptyText = ui.state.character and L("NO_CHARACTER_PROFESSIONS") or L("NO_PROFESSIONS")
    elseif #selected == 0 then
        emptyText = #entries == 0
            and L("EMPTY_RECORDED")
            or L("EMPTY_PROFESSION")
    end
    ui.list.empty:SetText(emptyText)
    ui.list.empty:SetShown(#selected == 0)
    self:RenderDetail(parent, context, selectedEntry, names)
    ui.footer:SetText(L("FOOTER"))
end

function Page:RenderResults(parent)
    local ui = parent.crafting
    if not ui or not ui.snapshot then return end
    GameTooltip:Hide()
    local snapshot = ui.snapshot
    local mode = not snapshot.context.preview and not ui.backToComparison and Addon.Store.db.settings.viewMode == "professions" and "professions" or "recipes"
    if ui.renderedSearch ~= ui.state.search then
        ui.matrix.scroll:SetVerticalScroll(0)
        ui.list.scroll:SetVerticalScroll(0)
    end
    local context = snapshot.context
    if mode == "recipes" then
        local scoped = {}
        for key, value in pairs(context) do scoped[key] = value end
        scoped.characters = self:CharactersForProfession(context.characters, ui.state.professionFilter)
        context = scoped
    end
    if context.preview then
        local subset, total = self:GetMatrixEntries(context, snapshot.entries, ui.state, ui.toolbar:GetHeight())
        self:RenderMatrix(parent, context, subset, snapshot.names)
        ui.footer:SetText(L("PREVIEW_REMAINDER", #subset, total))
        ui.renderedSearch = ui.state.search
        return
    end
    local filtered = self:Filtered(snapshot.entries, context.characters or {}, {
        search = ui.state.search, profession = mode == "recipes" and ui.state.professionFilter or nil,
        category = ui.state.category, character = ui.state.character, status = ui.state.status,
        sourceKind = self.sourceKind, sourceEvidence = self.sourceEvidence,
        accountCharacters = snapshot.context.characters,
    })
    if mode == "recipes" then self:RenderMatrix(parent, context, filtered, snapshot.names)
    else self:RenderProfessionMode(parent, snapshot.context, filtered, snapshot.professionList, snapshot.names) end
    ui.renderedSearch = ui.state.search
end

function Page:Refresh(parent, context)
    local ui = parent.crafting
    if context.preview then self.previewFilterState = ui.state
    else
        self.filterState = ui.state
        ui.sourceFilters.kind:SetValue(self.sourceKind)
        ui.sourceFilters.evidence:SetValue(self.sourceEvidence)
    end
    ui.searchGeneration = (ui.searchGeneration or 0) + 1
    local cached = context.craftingSurfaceSnapshot
    local entries, professionList, names
    if cached then
        entries, professionList, names = cached.entries, cached.professions, cached.names
        context.craftingSurfaceSnapshot = nil -- Consume only this measurement-to-render handoff.
    else entries, professionList, names = self:Snapshot(context) end
    local mode = not context.preview and not ui.backToComparison and Addon.Store.db.settings.viewMode == "professions" and "professions" or "recipes"
    ui.modeRecipe:SetState(mode == "recipes" and "selected" or "default")
    ui.modeProfession:SetState(mode == "professions" and "selected" or "default")
    local professionOptions = { { value = nil, label = L("ALL_PROFESSIONS") } }
    for _, profession in ipairs(professionList) do
        professionOptions[#professionOptions + 1] = { value = profession.id, label = profession.name }
    end
    ui.profession:SetOptions(professionOptions)
    ui.profession:SetValue(ui.state.professionFilter)
    ui.profession:SetOnValueChanged(function(value)
        ui.state.professionFilter = value; ui.state.category = nil
        if value then ui.state.profession = value; ui.state.selectedRecipe = nil end
        ui.matrix.scroll:SetVerticalScroll(0); Core.AccountView:NotifyPageChanged(ID)
    end)
    local characterOptions = { { value = nil, label = L("ALL_CHARACTERS") } }
    local selectedCharacterPresent = ui.state.character == nil
    local selectableCharacters = self:CharactersForProfession(context.characters,
        mode == "recipes" and ui.state.professionFilter or nil)
    for _, character in ipairs(selectableCharacters) do
        if character.id == ui.state.character then selectedCharacterPresent = true end
        characterOptions[#characterOptions + 1] = { value = character.id, label = CharacterName(character, context), class = character.class }
    end
    if not selectedCharacterPresent then
        ui.state.character = nil
        ui.state.profession = nil
        ui.state.selectedRecipe = nil
        ui.professions.scroll:SetVerticalScroll(0)
        ui.list.scroll:SetVerticalScroll(0)
    end
    ui.character:SetOptions(characterOptions)
    ui.character:SetValue(ui.state.character)
    ui.character:SetOnValueChanged(function(value)
        ui.state.character = value
        ui.state.profession = nil
        ui.state.selectedRecipe = nil
        ui.state.category = nil
        ui.professions.scroll:SetVerticalScroll(0)
        ui.matrix.scroll:SetVerticalScroll(0); ui.list.scroll:SetVerticalScroll(0)
        Core.AccountView:NotifyPageChanged(ID)
    end)
    ui.status:SetOptions(Matrix:StatusOptions())
    ui.status:SetValue(ui.state.status)
    ui.status:SetOnValueChanged(function(value)
        ui.state.status = value
        ui.matrix.scroll:SetVerticalScroll(0); ui.list.scroll:SetVerticalScroll(0)
        Core.AccountView:NotifyPageChanged(ID)
    end)
    ui.searchHint:SetShown(not ui.search:HasFocus() and ui.search:GetText() == "")
    self:Layout(parent, context, mode)
    ui.snapshot = { context = context, entries = entries, professionList = professionList, names = names }
    self:RenderResults(parent)
    local selectedProfession = mode == "recipes" and ui.state.professionFilter or ui.state.profession
    local categoryOptions = { { value = nil, label = selectedProfession and L("ALL_CATEGORIES") or L("SELECT_PROFESSION") } }
    local categoryLabels = {}
    for _, entry in ipairs(entries) do
        if selectedProfession and entry.professionID == selectedProfession then
            local key = CategoryKey(entry.professionID, entry.category, entry.categoryID)
            if not categoryLabels[key] then
                categoryLabels[key] = entry.category or L("UNCATEGORIZED")
            end
        end
    end
    local ordered = {}
    for key, label in pairs(categoryLabels) do ordered[#ordered + 1] = { value = key, label = label } end
    table.sort(ordered, function(a, b) return a.label < b.label end)
    local categoryPresent = ui.state.category == nil
    for _, option in ipairs(ordered) do
        categoryOptions[#categoryOptions + 1] = option
        if option.value == ui.state.category then categoryPresent = true end
    end
    if not categoryPresent then
        ui.state.category = nil
        self:RenderResults(parent)
    end
    ui.category:SetOptions(categoryOptions)
    ui.category:SetValue(ui.state.category)
    if selectedProfession then ui.category:Enable(); ui.category:SetState("default")
    else ui.category:Disable(); ui.category:SetState("disabled") end
    ui.category:SetOnValueChanged(function(value)
        ui.state.category = value
        ui.matrix.scroll:SetVerticalScroll(0); ui.list.scroll:SetVerticalScroll(0)
        self:RenderResults(parent)
    end)
    local function OpenDetails(entry, preferredCrafter) self:OpenRecipeDetails(parent, context, entry, preferredCrafter) end
    if not Addon.RecipeService:ApplyOpen(context, entries, OpenDetails) then
        Matrix:RefreshDetails(parent, entries, OpenDetails)
    end
end

function Page:Register()
    local page, err = Core.AccountView:RegisterPage(Addon.NAME, {
        id = ID, title = L("PAGE_TITLE"), order = 50, defaultEnabled = true,
        previewEnabled = true, autoFitWidth = true,
        compactLayout = true,
        fields = {
            { id = "recipe-name", title = L("RECIPE_NAME"), defaultVisible = true },
            { id = "recipe-state", title = L("LEARNING_STATE"), defaultVisible = true },
        },
        HasCharacterSnapshot = function(character)
            local record = Addon.Store.db.characters[character.id]
            return record and next(record.professions or {}) ~= nil or false
        end,
        GetEligibleCharacters = function(characters, context)
            if not context.preview then return characters end
            local result = {}
            for _, character in ipairs(characters) do
                local record = Addon.Store.db.characters[character.id]
                if record and next(record.professions or {}) ~= nil then result[#result + 1] = character end
            end
            return result
        end,
        GetPreviewFields = function() return Core.Defaults:Copy(Addon.Store.db.settings.previewColumns) end,
        SetPreviewFieldVisible = function(id, shown)
            if id == "recipe-name" or id == "recipe-state" then
                Addon.Store.db.settings.previewColumns[id] = shown == true
                Addon:NotifyPageChanged()
            end
        end,
        settings = {
            title = L("PAGE_TITLE"), description = L("SETTINGS_DESCRIPTION"),
            CreateSettingsPanel = function(parent)
                parent.craftingInfo = parent.craftingInfo or Label(parent, Theme.Font.body, C.text)
                parent.craftingInfo:SetPoint("TOPLEFT", 12, -12)
                parent.craftingInfo:SetPoint("TOPRIGHT", -12, -12)
                parent.craftingInfo:SetWordWrap(true)
                parent.craftingInfo:SetText(L("SETTINGS_DESCRIPTION"))
                parent.craftingInfo:SetHeight(80); parent.craftingInfo:Show()
                parent:SetHeight(104)
                return parent
            end,
        },
        scope = { mode = "realms", allTitle = L("ALL_REALMS") },
        GetSurfaceMetrics = function(context)
            if not context.preview and not Page.showRecipeMatrix and Addon.Store.db.settings.viewMode == "professions" then
                local count = #Page:CharactersForProfession(context.characters, Page.filterState and Page.filterState.professionFilter)
                return { minContentWidth = 760, naturalContentWidth = math.max(760, 235 + Matrix:GetCharacterWidth() * count), minContentHeight = 470,
                    naturalContentHeight = 640, verticalOverflow = "content" }
            end
            return Page:GetMatrixSurfaceMetrics(context)
        end,
        GetHoverMetrics = function(context)
            local metrics = Page:GetMatrixSurfaceMetrics(context)
            local shell = Theme.Geometry.shellBorder * 2
            return { minWidth = metrics.minContentWidth + shell, preferredWidth = metrics.naturalContentWidth + shell,
                minHeight = metrics.minContentHeight + Theme.Geometry.titleBar + shell,
                preferredHeight = metrics.naturalContentHeight + Theme.Geometry.titleBar + shell,
                scrollContentHeight = metrics.scrollContentHeight, scrollFixedHeight = metrics.scrollFixedHeight,
                horizontalOverflow = "paginate", verticalOverflow = "content" }
        end,
        Create = function(parent) parent:SetClipsChildren(true) end,
        Refresh = function(parent, context) Page:RenderAccountPage(parent, context) end,
    })
    if not page then return nil, err end
    local entry, entryError = Core.Entry:RegisterBusinessEntry(Addon.NAME, {
        id = "ycr", brokerName = "YiboCrafting", pageID = ID,
        text = L("ENTRY_TITLE"),
        icon = "Interface\\AddOns\\YiboCrafting\\Media\\YiboCraftingIcon",
        defaultChannels = { minimap = false, broker = false, builtinBar = false },
    })
    if not entry then return nil, entryError end
    return page
end

function Addon:NotifyPageChanged()
    Core.AccountView:NotifyPageChanged(ID)
end
