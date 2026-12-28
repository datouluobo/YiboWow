local Addon, Core = _G.YiboCrafting, _G.YiboCore or {}
local Details = {}
Addon.RecipeDetails = Details

-- Read only active ScrollBox frames. A recycled button (or its child icon)
-- cannot identify a recipe without the current tree node.
function Details:FindNativeRow(page, ancestors, visible)
    local list = page.RecipeList
    local box = list and list.ScrollBox
    if not visible(page) or not visible(list) or not visible(box) then return end
    local row, node
    box:ForEachFrame(function(button, element)
        if ancestors[button] and visible(button) then row, node = button, element end
    end)
    return row, node
end

function Details:NativeRecipe(page, row, visible)
    local api = C_TradeSkillUI
    if not visible(page) or api.IsTradeSkillReady() ~= true or api.IsTradeSkillLinked() ~= false then return end
    for _, key in ipairs({ "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
        if api[key] and api[key]() ~= false then return end
    end
    local info
    if row then
        local _, node = self:FindNativeRow(page, { [row] = true }, visible)
        local data = node and node:GetData()
        if not data or data.categoryInfo or data.isDivider or not data.recipeInfo then return end
        info = data.recipeInfo
        if info.isDummyRecipe then return end
        if Professions and Professions.GetHighestLearnedRecipe then
            info = Professions.GetHighestLearnedRecipe(info) or info
        end
    else
        if not visible(page.SchematicForm) then return end
        info = page.SchematicForm:GetRecipeInfo()
    end
    if not info or info.learned ~= true or info.isDummyRecipe then return end
    if not Addon.Store:Integer(info.recipeID, 1, 2147483647) then return end
    local base = api.GetBaseProfessionInfo()
    local profession = api.GetProfessionInfoByRecipeID(info.recipeID)
    local id = base.parentProfessionID or base.professionID
    if not Addon.Store:Integer(id, 1, 2147483647) then return end
    if id ~= (profession.parentProfessionID or profession.professionID) then return end
    return { professionID = id, id = info.recipeID }
end

local function LocalizedName(labels, zh, en)
    if not labels then return end
    if Core.Locale:GetLanguage() == "en" then zh, en = en, zh end
    if labels[zh] ~= "" then return labels[zh] end
    if labels[en] ~= "" then return labels[en] end
end

local function ItemName(itemID, unresolved, teachingItem)
    local info = Core.ItemResolver:GetInfo(itemID)
    local name = info.name or LocalizedName(Addon.RecipeItemNames[itemID], 1, 2)
    if unresolved and not name and info.state ~= "failed" then unresolved[itemID] = true end
    local reference = not name and LocalizedName(Addon.RecipeItemNameReferences[itemID], 1, 2)
    if not name and not reference then return Addon:T("FOREVER.ITEM_NAME_UNKNOWN", itemID) end
    name = name or reference
    if teachingItem then
        name = Addon:T("FOREVER.RECIPE_BOOK_TITLE", name)
        local quality = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
        if quality and quality.hex then name = quality.hex .. name .. "|r" end
    end
    return reference and Addon:T("FOREVER.RECIPE_REFERENCE_NAME", name) or name
end

local function VendorLocation(npcID)
    local labels = Addon.RecipeVendorNames[npcID]
    local map = LocalizedName(labels, 1, 3)
    local name = LocalizedName(labels, 2, 4)
    return Addon:T("FOREVER.RECIPE_VENDOR_LOCATION", map or Addon:T("FOREVER.RECIPE_VENDOR_MAP_UNKNOWN"),
        name or Addon:T("FOREVER.RECIPE_VENDOR_NAME_UNKNOWN", npcID))
end

local factions = { [92] = "FOREVER.GELKIS", [93] = "FOREVER.MAGRAM" }
local standings = { [5] = "FOREVER.HONORED", [8] = "FOREVER.EXALTED" }

local function Verified(text)
    return Addon:T("UI.SOURCE_EVIDENCE_LINE", text, Addon:T("UI.SOURCE_VERIFIED"))
end

local function AddTeachingItem(lines, recipe, itemID, unresolved)
    lines[#lines + 1] = Addon:T("FOREVER.RECIPE_TEACHING_ITEM", ItemName(itemID, unresolved, true))
    for _, offer in ipairs(recipe.vendors or {}) do
        local item, npc, faction, standing, costItem, quantity = unpack(offer)
        if item == itemID then
            lines[#lines + 1] = Verified(Addon:T("FOREVER.RECIPE_REPUTATION_VENDOR", VendorLocation(npc),
                Addon:T(factions[faction]), Addon:T(standings[standing]), quantity, ItemName(costItem, unresolved)))
        end
    end
    for _, source in ipairs(recipe.itemVendorsVerified or {}) do
        if source[1] == itemID then
            lines[#lines + 1] = Verified(Addon:T("FOREVER.RECIPE_VENDOR_SOURCE", VendorLocation(source[2])))
        end
    end
    for _, hint in ipairs(recipe.itemVendorsHints or {}) do
        if hint[1] == itemID then
            lines[#lines + 1] = Addon:T("FOREVER.RECIPE_VENDOR_HINT", VendorLocation(hint[2]))
        end
    end
    for _, source in ipairs(recipe.itemQuestsVerified or {}) do
        if source[1] == itemID then
            lines[#lines + 1] = Verified(Addon:T("FOREVER.RECIPE_QUEST_SOURCE", source[2]))
        end
    end
    for _, hint in ipairs(recipe.itemQuestsHints or {}) do
        if hint[1] == itemID then
            lines[#lines + 1] = Addon:T("FOREVER.RECIPE_QUEST_HINT", hint[2])
        end
    end
end

local function CatalogRecipe(entry)
    local profession = Addon.RecipeCatalog[entry.professionID]
    return profession and profession[entry.id]
end

function Details.GetSourceEvidence(entry, kind)
    local recipe = CatalogRecipe(entry)
    if not recipe then return end
    if kind == "trainer" then
        return recipe.trainerVerified, recipe.trainerHints and not recipe.trainerVerified
    end
    if kind == "quest" then return recipe.itemQuestsVerified, recipe.itemQuestsHints end
    return recipe.itemVendorsVerified or recipe.vendors, recipe.itemVendorsHints
end

function Details:MatchesProduct(entry, query, exactID)
    local recipe = CatalogRecipe(entry)
    for _, item in ipairs(recipe and recipe.products or {}) do
        if exactID then
            if item == exactID then return true end
        else
            if tostring(item):find(query, 1, true) then return true end
            local labels = Addon.RecipeItemNames[item] or Addon.RecipeItemNameReferences[item]
            for _, name in ipairs(labels or {}) do
                if name:lower():find(query, 1, true) then return true end
            end
            if C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(item) then
                local name = Core.ItemResolver:GetInfo(item).name
                if name and name:lower():find(query, 1, true) then return true end
            end
        end
    end
end

function Details:GetMaterials(entry)
    local recipe = CatalogRecipe(entry)
    return recipe and recipe.materials
end

Details.ItemName = ItemName

function Details:AppendLines(lines, entry, unresolved, appendMaterials)
    local recipe = CatalogRecipe(entry)
    for _, item in ipairs(recipe and recipe.products or {}) do
        lines[#lines + 1] = Addon:T("FOREVER.RECIPE_PRODUCT", ItemName(item, unresolved))
    end
    if appendMaterials then appendMaterials()
    elseif recipe and recipe.materials then
        lines[#lines + 1] = {kind="section", text=Addon:T("FOREVER.RECIPE_MATERIALS")}
        for _, ingredient in ipairs(recipe.materials) do
            lines[#lines + 1] = Addon:T("FOREVER.RECIPE_INGREDIENT", ItemName(ingredient[1], unresolved), ingredient[2])
        end
    end
    if appendMaterials then lines[#lines + 1] = {kind="section", text=Addon:T("UI.RECIPE_SOURCES")} end
    local firstSource = #lines + 1
    if recipe then
        for _, item in ipairs(recipe.teachingItems or {}) do
            AddTeachingItem(lines, recipe, item, unresolved)
        end
        if recipe.grantSkill then
            lines[#lines + 1] = recipe.grantSkill <= 1 and Addon:T("FOREVER.RECIPE_LEARN_WITH_PROFESSION")
                or Addon:T("FOREVER.RECIPE_SKILL_GRANT", recipe.grantSkill)
        end
        if recipe.trainerHints then
            lines[#lines + 1] = recipe.trainerVerified and Verified(Addon:T("FOREVER.RECIPE_TRAINER_SOURCE"))
                or Addon:T("FOREVER.RECIPE_TRAINER_HINT")
        end
    end
    local teachingCount = recipe and #(recipe.teachingItems or {}) or 0
    if appendMaterials and #lines < firstSource + teachingCount then
        lines[#lines + 1] = Addon:T("UI.RECIPE_SOURCE_UNKNOWN")
    end
end

local function RenderRecipeDetails(row, unresolved)
    local entry = row.recipeDetailEntry
    if not entry or (not CatalogRecipe(entry) and not row.openRecipeDetails) then return end
    local lines = {}
    Details:AppendLines(lines, entry, unresolved)
    if row.openRecipeDetails then lines[#lines + 1] = Addon:T("FOREVER.CLICK_FOR_DETAILS") end
    Core.UITheme:ShowTooltip(row, entry.name, lines)
end

local function ShowRecipeDetails(row)
    local entry = row.recipeDetailEntry
    local unresolved = {}
    RenderRecipeDetails(row, unresolved)
    for itemID in pairs(unresolved) do
        Core.ItemResolver:Request(itemID, function(info)
            if info.name and row.recipeDetailEntry == entry and GameTooltip:IsOwned(row) then
                RenderRecipeDetails(row)
            end
        end)
    end
end

local function HideRecipeDetails(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

function Details:Bind(row, entry, openDetails)
    row.recipeDetailEntry = entry
    row.openRecipeDetails = openDetails
    row:SetScript("OnClick", openDetails or nil)
    if row.recipeDetailsBound then return end
    row.recipeDetailsBound = true
    row:SetScript("OnEnter", ShowRecipeDetails)
    row:SetScript("OnLeave", HideRecipeDetails)
    row:HookScript("OnHide", HideRecipeDetails)
end

local ICON_SIZE = 21
local ICON_INSET = 8

function Details:Paint(row, entry, width, tagWidth, visible)
    local recipe = visible and CatalogRecipe(entry)
    local products = recipe and recipe.products
    local itemID = products and #products == 1 and products[1] or nil
    row.icon:SetPoint("LEFT", row, "LEFT", ICON_INSET, 0)
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    Addon.RecipeProduct:Apply(row, itemID, recipe and recipe.productIcon, itemID ~= nil)
    local nameLeft = ICON_INSET + ICON_SIZE + Core.UITheme.Table.iconTextGap
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", nameLeft, 0)
    row.name:SetWidth(math.max(1, width - nameLeft - ICON_INSET - tagWidth))
    row.name:SetText(entry.name)
    row.name:SetShown(visible)
end
