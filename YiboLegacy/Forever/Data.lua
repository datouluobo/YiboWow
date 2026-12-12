local _, Addon = ...

local groups = {
    [15568] = "class", [15586] = "profession", [15593] = "dungeon",
    [15594] = "raid", [15596] = "adventure", [15595] = "pvp",
}
Addon.challengeGroups = { "class", "profession", "adventure", "dungeon", "raid", "pvp", "other" }
local groupOrder = {}
for index, group in ipairs(Addon.challengeGroups) do groupOrder[group] = index end

-- Exploration achievement ID to Forever UiMapID. Criterion assets are not UiMapIDs.
local explorationMaps = {
    [760] = 1416, [761] = 1417, [765] = 1418, [766] = 1419, [775] = 1428,
    [777] = 1430, [627] = 1426, [778] = 1431, [771] = 1423, [776] = 1429,
    [772] = 1424, [773] = 1425, [779] = 1432, [780] = 1433, [62354] = 2548,
    [774] = 1427, [769] = 1421, [781] = 1434, [782] = 1435, [768] = 1420,
    [770] = 1422, [802] = 1436, [841] = 1437, [845] = 1440, [852] = 1447,
    [750] = 1413, [844] = 1439, [848] = 1443, [728] = 1411, [850] = 1445,
    [853] = 1448, [849] = 1444, [855] = 1450, [62356] = 2482, [736] = 1412,
    [63684] = 2652, [856] = 1451, [847] = 1442, [851] = 1446, [842] = 1438,
    [846] = 1441, [854] = 1449, [857] = 1452,
}

local classChallenges = {
    DRUID = {61502, 61503, 61504}, HUNTER = {61989, 61992, 61993},
    MAGE = {61994, 61995, 61996}, PALADIN = {61997, 61998, 61999},
    PRIEST = {62000, 62001, 62002}, ROGUE = {62003, 62004, 62005},
    SHAMAN = {62006, 62007, 62008}, WARLOCK = {62009, 62010, 62011},
    WARRIOR = {61499, 61500, 61501},
}
local levels = {25, 45, 60}
local classByAchievement = {}
for class, achievements in pairs(classChallenges) do
    for index, id in ipairs(achievements) do
        classByAchievement[id] = { class = class, goal = levels[index] }
    end
end

local parentProfession = {
    [2937] = 171, [2938] = 164, [2940] = 333,
    [2941] = 202, [2945] = 165, [2948] = 197,
}
-- Stable criterion skill lines of the six profession challenge ladders.
Addon.professionLines = { 2937, 2938, 2940, 2941, 2945, 2948 }
Addon.classChallenges = classChallenges
Addon.parentProfession = parentProfession
Addon.classOrder = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

function Addon.ClassRule(id)
    return classByAchievement[id]
end

local function ReadChallenges(currencyID)
    local list, byID, categories = {}, {}, {}
    for _, category in ipairs(GetCategoryList() or {}) do
        local _, parent = GetCategoryInfo(category)
        categories[category] = parent
        local count = math.max(GetCategoryNumAchievements(category) or 0, GetCategoryNumAchievements(category, true) or 0)
        for index = 1, count do
            local id, name, _, completed, month, day, year, description, _, icon = GetAchievementInfo(category, index)
            if id and not byID[id] then
                local row = { id = id, title = name, completed = completed, description = description,
                    category = category, ordinal = index, icon = icon,
                    points = C_Traits.GetTraitCurrencyForAchievement(currencyID, id), criteria = {} }
                if completed and month and month > 0 and day and day > 0 and year and year > 0 then
                    row.completedOn = { year = year + 2000, month = month, day = day }
                end
                byID[id] = row
                if (row.points or 0) > 0 then list[#list + 1] = row end
                for criterion = 1, GetAchievementNumCriteria(id) or 0 do
                    local text, kind, done, amount, goal, _, _, asset = GetAchievementCriteriaInfo(id, criterion)
                    row.criteria[#row.criteria + 1] = {
                        name = text, kind = kind, done = done, amount = amount, goal = goal, asset = asset,
                    }
                end
            end
        end
    end
    for _, row in ipairs(list) do
        local category = row.category
        while category and not groups[category] do category = categories[category] end
        row.group = groups[category] or "other"
        local class = classByAchievement[row.id]
        row.class = class and class.class
    end
    table.sort(list, function(a, b)
        if a.group ~= b.group then return groupOrder[a.group] < groupOrder[b.group] end
        if a.category ~= b.category then return a.category < b.category end
        return a.ordinal < b.ordinal
    end)
    return list, byID
end

local function ReadExploration(row, byID, observed, explorer, parentName)
    local region
    for _, criterion in ipairs(row.criteria) do
        if criterion.kind == 8 and byID[criterion.asset] then
            ReadExploration(byID[criterion.asset], byID, observed, explorer, row.title)
        elseif criterion.kind == 43 and criterion.asset and criterion.name then
            if not region then
                region = { id = row.id, name = row.title, parentName = parentName, completed = row.completed, areas = {} }
                region.mapID, region.completedOn = explorationMaps[row.id], row.completedOn
                explorer.regions[#explorer.regions + 1] = region
                observed[row.id] = {}
            end
            local area = { region = row.id, id = criterion.asset, name = criterion.name }
            region.areas[#region.areas + 1] = area
            explorer.areas[#explorer.areas + 1] = area
            if type(criterion.done) == "boolean" then observed[row.id][criterion.asset] = criterion.done end
        end
    end
end

function Addon.ExplorationMapArt(mapID)
    if not (mapID and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return end
    local layers = C_Map.GetMapArtLayers(mapID)
    local layer = layers and layers[1]
    if not (layer and layer.layerWidth > 0 and layer.layerHeight > 0 and layer.tileWidth > 0 and layer.tileHeight > 0) then return end
    local textures = C_Map.GetMapArtLayerTextures(mapID, 1)
    local columns = math.ceil(layer.layerWidth / layer.tileWidth)
    local rows = math.ceil(layer.layerHeight / layer.tileHeight)
    if not textures or #textures ~= rows * columns then return end
    return { width = layer.layerWidth, height = layer.layerHeight, tileWidth = layer.tileWidth,
        tileHeight = layer.tileHeight, columns = columns, textures = textures }
end

local function ReadTraits(constants, currencyID, earned)
    if earned == 0 then return { locked = true, spent = 0, available = 0, trees = {} } end
    if not (C_Traits.GetConfigIDByTreeID and C_Traits.GetTreeCurrencyInfo
        and C_Traits.ConfigHasStagedChanges and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then return end

    local trees = {
        {"professions", constants.LEGACY_TREE_PROFESSIONS_ID},
        {"adventure", constants.LEGACY_TREE_ADVENTURE_ID},
        {"progression", constants.LEGACY_TREE_PROGRESSION_ID},
    }
    local result = { trees = {} }
    for _, tree in ipairs(trees) do
        local key, treeID = tree[1], tree[2]
        if not treeID then return end
        local config = C_Traits.GetConfigIDByTreeID(treeID)
        if not config or C_Traits.ConfigHasStagedChanges(config) ~= false then return end
        local currency
        for _, entry in ipairs(C_Traits.GetTreeCurrencyInfo(config, treeID, true) or {}) do
            if entry.traitCurrencyID == currencyID then currency = entry; break end
        end
        local nodes = C_Traits.GetTreeNodes(treeID)
        if not currency or not nodes then return end
        result.spent, result.available = currency.spent, currency.quantity
        local treeData = { key = key, spent = currency.spentInTree, nodes = {} }
        result.trees[#result.trees + 1] = treeData
        for _, nodeID in ipairs(nodes) do
            local node = C_Traits.GetNodeInfo(config, nodeID)
            if not node then return end
            if (node.ranksPurchased or 0) > 0 then
                local entry = node.activeEntry and node.activeEntry.entryID
                entry = entry and C_Traits.GetEntryInfo and C_Traits.GetEntryInfo(config, entry)
                local definition = entry and entry.definitionID and C_Traits.GetDefinitionInfo
                    and C_Traits.GetDefinitionInfo(entry.definitionID)
                treeData.nodes[#treeData.nodes + 1] = {
                    id = nodeID, rank = node.ranksPurchased, maxRanks = node.maxRanks,
                    spell = definition and definition.spellID,
                }
            end
        end
    end
    if type(result.spent) == "number" and type(result.available) == "number" then return result end
end

local function ReadRewards(faction)
    local rewards = {}
    if not (C_MajorFactions.GetRenownLevels and C_MajorFactions.GetRenownRewardsForLevel) then return rewards end
    for _, level in ipairs(C_MajorFactions.GetRenownLevels(faction) or {}) do
        for _, reward in ipairs(C_MajorFactions.GetRenownRewardsForLevel(faction, level.level) or {}) do
            local name = reward.name or reward.toastDescription
            if name and name ~= "" then
                -- itemID / icon / description are the native reward fields
                -- (build 71139); absent fields stay nil.
                rewards[#rewards + 1] = { level = level.level, name = name,
                    locked = level.locked, collected = reward.isCollected,
                    itemID = reward.itemID, icon = reward.icon, description = reward.description }
            end
        end
    end
    table.sort(rewards, function(a, b) return a.level < b.level end)
    return rewards
end

function Addon.Capture()
    local constants = Constants and Constants.LegacyConsts
    local currentID = Addon.core.Characters:GetCurrentID()
    local mode = C_GameRules and C_GameRules.GetActiveGameMode and C_GameRules.GetActiveGameMode()
    if not (currentID and mode and constants and constants.LEGACY_POINTS_TRAIT_CURRENCY_ID
        and constants.LEGACY_REWARD_TRACK_FACTION_ID and GetCategoryList and GetCategoryInfo
        and GetCategoryNumAchievements and GetAchievementInfo and GetAchievementNumCriteria and GetAchievementCriteriaInfo
        and C_Traits and C_Traits.GetTraitCurrencyForAchievement
        and C_MajorFactions and C_MajorFactions.GetCurrentRenownLevel) then return end
    local faction, currency = constants.LEGACY_REWARD_TRACK_FACTION_ID, constants.LEGACY_POINTS_TRAIT_CURRENCY_ID
    local earned = C_MajorFactions.GetCurrentRenownLevel(faction)
    if type(earned) ~= "number" then return end
    local list, byID = ReadChallenges(currency)
    if #list == 0 then return end
    local _, class = UnitClass("player")
    local now = GetServerTime()
    local row = { capturedAt = now, class = class, level = UnitLevel("player"), exploration = {} }
    local explorer = byID[62382]
    if explorer then
        explorer.areas, explorer.regions = {}, {}
        ReadExploration(explorer, byID, row.exploration, explorer)
    end
    local character = Addon.db.characters[currentID] or {}
    Addon.db.characters[currentID] = character
    local traits = ReadTraits(constants, currency, earned)
    if traits then traits.capturedAt = now end
    row.traits = traits or (character[mode] and character[mode].traits)
    character[mode] = row
    local earnedCount, totalPoints = 0, 0
    for _, challenge in ipairs(list) do
        if challenge.completed then earnedCount = earnedCount + 1 end
        totalPoints = totalPoints + challenge.points
    end
    -- The limited maximum is the per-character spend cap (16 in build 71139);
    -- the unlimited maximum is the account total. Missing reads stay nil.
    local function Maximum(limited)
        if not C_Traits.GetMaxAvailableTraitCurrency then return end
        local ok, value = pcall(C_Traits.GetMaxAvailableTraitCurrency, currency, limited)
        return ok and type(value) == "number" and value > 0 and value or nil
    end
    Addon.account = { mode = mode, earned = earned, earnedCount = earnedCount,
        totalPoints = Maximum(false) or totalPoints, characterCap = Maximum(true),
        challenges = list, byID = byID, rewards = ReadRewards(faction) }
    return true
end

function Addon.CharacterSnapshot(id)
    local character = Addon.db.characters[id]
    return Addon.account and character and character[Addon.account.mode]
end

local function ExplorationProgress(snapshot, areas, detail)
    local done, missing = 0, detail and {} or nil
    for _, area in ipairs(areas) do
        local region = snapshot.exploration[area.region]
        local explored = region and region[area.id]
        if explored == nil then return end
        if explored then done = done + 1
        elseif missing then missing[#missing + 1] = area end
    end
    return done, #areas, missing, snapshot.capturedAt
end

-- A character's own skill on a profession challenge ladder, from the Core
-- profession profile. Returns skill, state ("known"/"unlearned"/"unscanned"), observedAt.
function Addon.CharacterSkill(characterID, skillLine)
    local profile = Addon.core.DataDomains:Get(characterID, "professions")
    local data = profile and profile.state == "known" and profile.data
    if not data or not data.skillLineIDsAuthoritative then return nil, "unscanned" end
    for _, profession in pairs(data.primaryProfessions) do
        if profession.id == skillLine or profession.id == parentProfession[skillLine] then
            return profession.skillLevel, "known", data.observedAt
        end
    end
    return nil, "unlearned", data.observedAt
end

function Addon.CharacterProgress(challenge, characterID, region)
    local snapshot = Addon.CharacterSnapshot(characterID)
    if not snapshot then return nil end
    local classRule = classByAchievement[challenge.id]
    if classRule then
        if snapshot.class == classRule.class then
            return math.min(snapshot.level, classRule.goal), classRule.goal, nil, snapshot.capturedAt
        end
    elseif challenge.group == "profession" then
        local criterion = challenge.criteria[1]
        if not criterion or criterion.kind ~= 7 then return end
        local skill, state, observedAt = Addon.CharacterSkill(characterID, criterion.asset)
        if state == "known" then return math.min(skill, criterion.goal), criterion.goal, nil, observedAt end
        if state == "unlearned" then return nil, nil, nil, observedAt, "unlearned" end
    elseif region then
        return ExplorationProgress(snapshot, region.areas, true)
    elseif challenge.areas and #challenge.areas > 0 then
        return ExplorationProgress(snapshot, challenge.areas)
    end
end
