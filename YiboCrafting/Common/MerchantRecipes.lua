local Addon, Core = _G.YiboCrafting, _G.YiboCore
local Recipes = {}
Addon.MerchantRecipes = Recipes

function Recipes:Configure(catalog, teachingItems, readState)
    local byItem, bySpell = {}, {}
    for professionID, entries in pairs(catalog) do
        for recipeID, entry in pairs(entries) do
            local items = teachingItems(entry, recipeID)
            local recipe = { professionID = professionID, recipeID = recipeID }
            local outputs = entry.products or entry.outputItemIDs
            if items and outputs and #outputs == 1 and type(outputs[1]) == "number" and outputs[1] > 0 then
                recipe.productID = outputs[1]
            end
            if bySpell[recipeID] == nil then bySpell[recipeID] = recipe
            else bySpell[recipeID] = false end
            if items then
                for _, itemID in ipairs(items) do
                    if byItem[itemID] == nil then byItem[itemID] = recipe
                    elseif byItem[itemID] ~= recipe then byItem[itemID] = false end
                end
            end
        end
    end
    self.byItem, self.bySpell, self.readState = byItem, bySpell, readState
end

function Recipes:Find(link)
    if type(issecretvalue) == "function" and issecretvalue(link) then return end
    if type(link) == "number" and link == link then return self.byItem[link] end
    if type(link) ~= "string" then return end
    local payload = link:match("|H([^|]+)|h") or link
    local spell = payload:match("^enchant:(%d+)") or payload:match("^spell:(%d+)")
    if spell then return self.bySpell[tonumber(spell)] end
    if not payload:match("^item:") then return end
    local items = Core.ItemResolver:Parse(link, { allowID = false })
    return items and items[1] and self.byItem[items[1].itemID]
end

function Recipes:Profession(characterID, professionID)
    local profile = Core.DataDomains:Get(characterID, "professions")
    if not profile or profile.state ~= "known" or not profile.data then return end
    for _, profession in ipairs(profile.data.professions or {}) do
        if profession.id == professionID then return profession end
    end
end

function Recipes:Summarize(recipe, currentID, characters)
    local rows, professionName = {}
    local learned, unlearned = 0, 0
    for _, character in ipairs(characters) do
        local current = character.id == currentID
        local profession = self:Profession(character.id, recipe.professionID)
        if profession then
            local state = self.readState(character.id, recipe)
            professionName = professionName or profession.name
            local row = { character = character, state = state,
                skillLevel = profession.skillLevel, maxSkillLevel = profession.maxSkillLevel }
            if current then table.insert(rows, 1, row)
            else rows[#rows + 1] = row end
            if state == "learned" then learned = learned + 1
            elseif state == "unlearned" then unlearned = unlearned + 1 end
        end
    end
    local badge = "unknown"
    if learned > 0 and unlearned > 0 then badge = "mixed"
    elseif learned > 0 and learned == #rows then badge = "learned"
    elseif unlearned > 0 and unlearned == #rows then badge = "unlearned" end
    return badge, rows, professionName
end
