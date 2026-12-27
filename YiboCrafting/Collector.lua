local Addon = _G.YiboCrafting
local Core = _G.YiboCore
local Collector = {}
Addon.Collector = Collector

local NON_CATEGORY_HEADERS = { ["全部"] = true, ["搜索"] = true, All = true, Search = true }

local Legacy = Addon.LegacyTradeSkill
local RecipeID, OwnWindowShown, CurrentProfession = Legacy.RecipeID, Legacy.OwnWindowShown, Legacy.CurrentProfession

function Collector:Scan(reason)
    if not OwnWindowShown() then return nil, "own-window-unavailable" end
    if not (Core and Core.Characters and Core.Characters.GetCurrentID) then return nil, "core-unavailable" end
    local characterID = Core.Characters:GetCurrentID()
    local professionID = CurrentProfession(characterID)
    if not professionID then return nil, "profession-unconfirmed" end
    if type(GetNumTradeSkills) ~= "function" or type(GetTradeSkillInfo) ~= "function" or
        type(GetTradeSkillRecipeLink) ~= "function" then
        Addon.Store:RecordAttempt(characterID, professionID, reason, "unavailable")
        return nil, "legacy-api-unavailable"
    end
    local ok, result = pcall(function()
        local count = GetNumTradeSkills()
        if type(count) ~= "number" or count < 0 or count > 10000 then error("invalid-row-count") end
        local ids, seen, outputItemIDs, recipeCategories = {}, {}, {}, {}
        local category, subcategory
        for index = 1, count do
            local name, difficulty = GetTradeSkillInfo(index)
            if difficulty == "header" then
                category, subcategory = not NON_CATEGORY_HEADERS[name] and name or nil, nil
            elseif difficulty == "subheader" then
                subcategory = name
            elseif difficulty then
                local id = RecipeID(GetTradeSkillRecipeLink(index))
                if id then
                    if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
                    if type(category) == "string" and category ~= "" then
                        recipeCategories[id] = subcategory and (category .. " · " .. subcategory) or category
                    end
                    local outputLink
                    if type(GetTradeSkillItemLink) == "function" then
                        local linkOK, link = pcall(GetTradeSkillItemLink, index)
                        if linkOK then outputLink = link end
                    end
                    local itemID = type(outputLink) == "string" and tonumber(outputLink:match("item:(%d+)"))
                    if itemID and itemID > 0 then outputItemIDs[id] = itemID end
                end
            end
        end
        return { ids = ids, outputItemIDs = outputItemIDs, recipeCategories = recipeCategories, rowCount = count }
    end)
    if not ok then
        Addon.Store:RecordAttempt(characterID, professionID, reason, "error")
        return nil, "legacy-api-error"
    end
    local catalog = Addon.RecipeCatalog
    local recipeIDs = {}
    local boundaryActionCount = 0
    for _, id in ipairs(result.ids) do
        if catalog and catalog.boundaryActions and catalog.boundaryActions[id] then
            boundaryActionCount = boundaryActionCount + 1
        else
            recipeIDs[#recipeIDs + 1] = id
        end
    end
    result.ids = recipeIDs
    result.boundaryActionCount = boundaryActionCount
    local added, changed = Addon.Store:ApplyObservation(characterID, professionID, recipeIDs, reason, "partial", result.outputItemIDs, result.recipeCategories)
    if not added then return nil, "store-unavailable" end
    result.professionID, result.added = professionID, added
    if changed and Addon.RecipeService then Addon.RecipeService:NotifyChanged() end
    if changed and Addon.NotifyPageChanged then Addon:NotifyPageChanged() end
    return result
end
