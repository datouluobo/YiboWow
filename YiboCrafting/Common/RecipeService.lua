local Addon, Core = _G.YiboCrafting, _G.YiboCore
local Service = {}
Addon.RecipeService = Service

local PAGE_ID = "crafting"

local function PositiveID(value)
    return type(value) == "number" and value >= 1 and value <= 2147483647 and value % 1 == 0
end

local function CharacterID(value) return type(value) == "string" and value ~= "" end

local function IsArray(values, valid)
    if type(values) ~= "table" then return false end
    local count = 0
    for index, value in pairs(values) do
        if not PositiveID(index) or index > #values or not valid(value) then return false end
        count = count + 1
    end
    return count == #values
end

local function ProductIndex(catalog, productField)
    local index = {}
    for professionID, recipes in pairs(catalog) do
        for recipeID, recipe in pairs(recipes) do
            local ref = { professionID = professionID, recipeID = recipeID }
            for _, itemID in ipairs(recipe[productField] or {}) do
                index[itemID] = index[itemID] or {}
                index[itemID][#index[itemID] + 1] = ref
            end
        end
    end
    for _, refs in pairs(index) do
        table.sort(refs, function(a, b)
            if a.professionID == b.professionID then return a.recipeID < b.recipeID end
            return a.professionID < b.professionID
        end)
    end
    return index
end

function Service:Register(catalog, productField, isLearned)
    if self.ref then return true end
    local index
    local function LookupProducts(request)
        if type(request) ~= "table" or not IsArray(request.itemIDs, PositiveID)
            or not IsArray(request.characterIDs, CharacterID) then return nil, "invalid-request" end
        local results = {}
        if Core.AccountView:GetSettings().pages[PAGE_ID] == false then return { recipes = results } end
        local roster, seenCharacters = {}, {}
        for _, id in ipairs(request.characterIDs) do
            if not seenCharacters[id] and Core.Characters:Get(id, { identityOnly = true }) then
                seenCharacters[id] = true
                local profile = Core.DataDomains:Get(id, "professions")
                local skills
                if profile and profile.state == "known" then
                    skills = {}
                    for _, profession in ipairs(profile.data.professions) do skills[profession.id] = true end
                end
                roster[#roster + 1] = { id = id, skills = skills }
            end
        end
        if #roster == 0 then return { recipes = results } end
        index = index or ProductIndex(catalog, productField)
        local seenProducts, makersByRecipe = {}, {}
        for _, itemID in ipairs(request.itemIDs) do
            if not seenProducts[itemID] then
                seenProducts[itemID] = true
                for _, recipe in ipairs(index[itemID] or {}) do
                    local makers = makersByRecipe[recipe]
                    if not makers then
                        makers = {}
                        for _, role in ipairs(roster) do
                            if (not role.skills or role.skills[recipe.professionID]) and isLearned(role.id, recipe) then
                                makers[#makers + 1] = role.id
                            end
                        end
                        makersByRecipe[recipe] = makers
                    end
                    if #makers > 0 then
                        results[#results + 1] = { itemID = itemID, recipeID = recipe.recipeID,
                            professionID = recipe.professionID, characterIDs = makers }
                    end
                end
            end
        end
        return { recipes = results }
    end
    local function OpenRecipe(request)
        if type(request) ~= "table" or not PositiveID(request.itemID) or not PositiveID(request.professionID)
            or not PositiveID(request.recipeID) or not CharacterID(request.characterID) then return nil, "invalid-request" end
        if Core.Client:IsInCombat() then return nil, "combat" end
        local result = LookupProducts({itemIDs = {request.itemID}, characterIDs = {request.characterID}})
        for _, recipe in ipairs(result.recipes) do
            if recipe.professionID == request.professionID and recipe.recipeID == request.recipeID then
                local open = { professionID = recipe.professionID, recipeID = recipe.recipeID, characterID = request.characterID }
                self.pending = open
                Core.AccountView:ShowPage(PAGE_ID)
                self.pending = nil
                if open.opened then return true end
                break
            end
        end
        return nil, "recipe-unavailable"
    end
    local ref, err = Core.Contracts:Register(Addon.NAME, {
        name = "crafting.recipes", kind = "service", providerID = Addon.NAME .. ":recipes", version = {major = 1, minor = 0},
        methods = {LookupProducts = LookupProducts, OpenRecipe = OpenRecipe},
    })
    self.ref = ref
    return ref ~= nil, err
end

-- Opens the Crafting page on a recipe whatever its learned state (used by
-- action.opportunities Activate). Returns true when the page was shown; the
-- second value tells whether the recipe details were opened as well.
function Service:Open(professionID, recipeID, characterID)
    if not (PositiveID(professionID) and PositiveID(recipeID)) then return nil, "invalid-request" end
    if Core.Client:IsInCombat() then return nil, "combat" end
    local open = { professionID = professionID, recipeID = recipeID,
        characterID = CharacterID(characterID) and characterID or Core.Characters:GetCurrentID() }
    self.pending = open
    Core.AccountView:ShowPage(PAGE_ID)
    self.pending = nil
    return true, open.opened == true
end

function Service:ApplyOpen(context, entries, open)
    local request = self.pending
    if not request or context.preview then return end
    self.pending = nil
    for _, character in ipairs(context.characters) do
        if character.id == request.characterID then
            for _, entry in ipairs(entries) do
                if entry.professionID == request.professionID and entry.id == request.recipeID then
                    open(entry, request.characterID)
                    request.opened = true
                    return true
                end
            end
            return
        end
    end
end

function Service:NotifyChanged()
    if self.ref then Core.Contracts:NotifyChanged(Addon.NAME, self.ref, { reason = "recipes" }) end
end
