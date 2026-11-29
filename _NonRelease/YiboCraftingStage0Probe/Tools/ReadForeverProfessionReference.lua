-- Read the installed DungeonsForever data in an offline Lua environment.
local ns = { IsForever = true, IsTitan = true }
local env = {
    _G = { DF_NS = ns }, assert = assert, error = error, tonumber = tonumber, tostring = tostring,
    pairs = pairs, ipairs = ipairs, next = next, type = type, setmetatable = setmetatable,
    getmetatable = getmetatable, rawset = rawset, rawget = rawget, math = { floor = math.floor },
}
for _, name in ipairs({ "Data_ProfLearningSources.lua", "Data_ProfRecipes.lua" }) do
    setfenv(assert(loadfile(arg[1] .. "/" .. name)), env)()
end

local function Emit(slug, recipeID, recipe, record)
    local materials, teachingItems, trainers, itemSources = {}, {}, {}, {}
    for _, ingredient in ipairs(recipe and recipe[12] or {}) do
        if ingredient[1] > 0 and ingredient[2] > 0 then
            materials[#materials + 1] = ingredient[1] .. ":" .. ingredient[2]
        end
    end
    for _, route in ipairs(record and record.routes or {}) do
        if route.status == "confirmed" and route.conditionsKnown then
            if route.kind == "item" then
                local item = route.teachingItemID
                teachingItems[#teachingItems + 1] = item
                local acquisition = route.acquisition or {}
                for _, kind in ipairs({ "vendors", "quests" }) do
                    for _, source in ipairs(acquisition[kind] or {}) do
                        local id = tonumber(source.id or source.npcID or source.questID)
                        if id and id > 0 then
                            itemSources[#itemSources + 1] = table.concat({kind, item, id}, ":")
                        end
                    end
                end
            elseif route.kind == "trainer" then
                for _, id in ipairs(route.trainerIDs or {}) do trainers[#trainers + 1] = id end
            end
        end
    end
    print(table.concat({ slug, recipeID, recipe and recipe[2] or "", table.concat(materials, ","),
        table.concat(teachingItems, ","), table.concat(trainers, ","), table.concat(itemSources, ",") }, "\t"))
end

for index = 2, #arg do
    local slug = arg[index]
    local recipes = {}
    for _, row in ipairs((ns.ProfRecipes[slug] or {}).rows or {}) do recipes[row[1]] = row end
    for recipeID, record in ns.ProfLearningSources.Each(slug) do
        Emit(slug, recipeID, recipes[recipeID], record)
        recipes[recipeID] = nil
    end
    for recipeID, recipe in pairs(recipes) do Emit(slug, recipeID, recipe) end
end
