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

-- Builds the explorer region list (account catalog) and, from the same read,
-- the logged-in character's own explored flags. A region without any boolean
-- reading is left out of `observed`, so it never replaces an older reading.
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
            end
            local area = { region = row.id, id = criterion.asset, name = criterion.name }
            region.areas[#region.areas + 1] = area
            explorer.areas[#explorer.areas + 1] = area
            if type(criterion.done) == "boolean" then
                observed[row.id] = observed[row.id] or {}
                observed[row.id][criterion.asset] = criterion.done
            end
        end
    end
end

-- Character-layer re-read of one region's explored flags (type 43 criteria
-- are the logged-in character's own). nil when nothing could be read.
local function ObserveRegion(region)
    local seen, any = {}, false
    for index = 1, GetAchievementNumCriteria(region.id) or 0 do
        local _, kind, done, _, _, _, _, asset = GetAchievementCriteriaInfo(region.id, index)
        if kind == 43 and asset and type(done) == "boolean" then seen[asset], any = done, true end
    end
    return any and seen or nil
end

function Addon.ExplorationMapArt(mapID)
    if not (mapID and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return end
    local layers = C_Map.GetMapArtLayers(mapID)
    local layer = layers and layers[1]
    if not layer then return end
    local width, height = tonumber(layer.layerWidth) or 0, tonumber(layer.layerHeight) or 0
    local tileWidth, tileHeight = tonumber(layer.tileWidth) or 0, tonumber(layer.tileHeight) or 0
    if not (width > 0 and height > 0 and tileWidth > 0 and tileHeight > 0) then return end
    local textures = C_Map.GetMapArtLayerTextures(mapID, 1)
    local columns = math.ceil(width / tileWidth)
    local rows = math.ceil(height / tileHeight)
    if not textures or #textures ~= rows * columns then return end
    return { width = width, height = height, tileWidth = tileWidth,
        tileHeight = tileHeight, columns = columns, textures = textures }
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

-- Every capture bumps the revision; view caches (hover model) key on it so
-- they are rebuilt only after data changed.
Addon.revision = 0
function Addon.Invalidate()
    Addon.revision = Addon.revision + 1
    Addon.hoverCache = nil
end

local function Ready()
    local constants = Constants and Constants.LegacyConsts
    local currentID = Addon.core.Characters:GetCurrentID()
    local mode = C_GameRules and C_GameRules.GetActiveGameMode and C_GameRules.GetActiveGameMode()
    if not (currentID and mode and constants and constants.LEGACY_POINTS_TRAIT_CURRENCY_ID
        and constants.LEGACY_REWARD_TRACK_FACTION_ID and C_Traits
        and C_MajorFactions and C_MajorFactions.GetCurrentRenownLevel) then return end
    return constants, currentID, mode
end

local function ReadEarned(constants)
    local ok, earned = pcall(C_MajorFactions.GetCurrentRenownLevel, constants.LEGACY_REWARD_TRACK_FACTION_ID)
    return ok and type(earned) == "number" and earned or nil
end

-- Account layer: the challenge catalog with account completion, account
-- points, reward track and the explorer region list. This is the expensive
-- read (every achievement category and criterion). On success it also
-- returns the logged-in character's explored flags from the same read.
function Addon.CaptureAccount()
    local constants, _, mode = Ready()
    if not (constants and GetCategoryList and GetCategoryInfo and GetCategoryNumAchievements and GetAchievementInfo
        and GetAchievementNumCriteria and GetAchievementCriteriaInfo and C_Traits.GetTraitCurrencyForAchievement) then return end
    local faction, currency = constants.LEGACY_REWARD_TRACK_FACTION_ID, constants.LEGACY_POINTS_TRAIT_CURRENCY_ID
    local earned = ReadEarned(constants)
    if not earned then return end
    local list, byID = ReadChallenges(currency)
    if #list == 0 then return end
    local observed
    local explorer = byID[62382]
    if explorer then
        explorer.areas, explorer.regions, observed = {}, {}, {}
        ReadExploration(explorer, byID, observed, explorer)
    end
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
    Addon.Invalidate()
    return true, observed
end

-- Character-layer exploration: re-reads only the explorer regions already in
-- the account catalog. nil when the achievement API is not usable.
local function ObserveExploration()
    local explorer = Addon.account and Addon.account.byID[62382]
    if not (explorer and explorer.regions and GetAchievementNumCriteria and GetAchievementCriteriaInfo) then return end
    local ok, observed = pcall(function()
        local result = {}
        for _, region in ipairs(explorer.regions) do result[region.id] = ObserveRegion(region) end
        return result
    end)
    return ok and observed or nil
end

-- Character layer: class, level, committed traits and explored places of the
-- logged-in character. Cheap; used for level/trait events and at logout.
-- Never replaces stored data with an empty read: a missing level, trait or
-- region reading keeps the previous value, and regions that were not read
-- (new client regions, achievement API unavailable at logout) stay as they
-- were. `observed` is the exploration already read by CaptureAccount.
function Addon.CaptureCharacter(observed)
    local constants, currentID, mode = Ready()
    if not constants then return end
    local character = Addon.db.characters[currentID] or {}
    local previous = character[mode]
    local _, class = UnitClass("player")
    local level = UnitLevel("player")
    if type(level) ~= "number" or level <= 0 then level = previous and previous.level end
    class = class or (previous and previous.class)
    if not (class and level) then return end
    local now = GetServerTime()
    local row = { capturedAt = now, class = class, level = level, exploration = {} }
    for regionID, areas in pairs(previous and previous.exploration or {}) do row.exploration[regionID] = areas end
    for regionID, areas in pairs(observed or ObserveExploration() or {}) do
        -- A discovered place stays discovered: a degraded read (false where
        -- the stored reading is true) never takes a place away.
        local merged, old = {}, row.exploration[regionID] or {}
        for areaID, done in pairs(areas) do merged[areaID] = done or old[areaID] == true end
        for areaID, done in pairs(old) do if merged[areaID] == nil then merged[areaID] = done end end
        row.exploration[regionID] = merged
    end
    local earned, traits = ReadEarned(constants), nil
    -- Account renown never drops. A lower read than this session's account
    -- or the stored snapshot (data not loaded, e.g. during logout) is treated
    -- as no read, so it cannot turn real traits into a "locked" snapshot.
    local floor = Addon.account and Addon.account.earned or 0
    local old = previous and previous.traits
    if old and old.accountEarned then floor = math.max(floor, old.accountEarned) end
    if old and not old.locked then floor = math.max(floor, 1) end
    if earned and earned < floor then earned = nil end
    if earned then
        local ok, result = pcall(ReadTraits, constants, constants.LEGACY_POINTS_TRAIT_CURRENCY_ID, earned)
        traits = ok and result or nil
    end
    if traits then
        -- Account points at capture time: an offline snapshot taken before
        -- the account earned more points is shown as possibly out of date.
        traits.capturedAt, traits.accountEarned = now, earned
    end
    row.traits = traits or (previous and previous.traits)
    Addon.db.characters[currentID] = character
    character[mode] = row
    Addon.Invalidate()
    return true
end

-- Full capture: account layer, then the character layer from the same read.
function Addon.Capture()
    local ok, observed = Addon.CaptureAccount()
    if not ok then return end
    Addon.CaptureCharacter(observed)
    return true
end

function Addon.CharacterSnapshot(id)
    local character = Addon.db.characters[id]
    return Addon.account and character and character[Addon.account.mode]
end

-- Stored traits that the account has outgrown: taken while Legacy was still
-- locked (schema-1 `locked` snapshots) or before the account earned more
-- points. Shown as "may be out of date" until that character logs in again.
function Addon.TraitsStale(traits, account)
    if not (traits and account and account.earned > 0) then return false end
    if traits.locked then return true end
    return traits.accountEarned ~= nil and traits.accountEarned < account.earned
end

-- Places that the character's snapshot has no reading for (regions added to
-- the client after that character's last capture) are not counted as
-- explored or listed as missing; they are counted in `unknown` so the
-- remaining number can say "含 n 处未采集". Only a list without any reading
-- is unscanned.
local function ExplorationProgress(snapshot, areas, detail)
    local done, unknown, missing = 0, 0, detail and {} or nil
    for _, area in ipairs(areas) do
        local region = snapshot.exploration[area.region]
        local explored = region and region[area.id]
        if explored == nil then unknown = unknown + 1
        elseif explored then done = done + 1
        elseif missing then missing[#missing + 1] = area end
    end
    if unknown == #areas then return end
    return done, #areas, missing, snapshot.capturedAt, nil, unknown
end

-- Core profession profile of one character. Inside a page refresh the
-- (deep-copied) profile is read once per character and reused.
local function ProfessionData(characterID)
    local render = Addon.View and Addon.View.render
    local cached = render and render.skills[characterID]
    if cached ~= nil then return cached or nil end
    local profile = Addon.core.DataDomains:Get(characterID, "professions")
    local data = profile and profile.state == "known" and profile.data or false
    if render then render.skills[characterID] = data end
    return data or nil
end

-- A character's own skill on a profession challenge ladder, from the Core
-- profession profile. Returns skill, state ("known"/"unlearned"/"unscanned"), observedAt.
function Addon.CharacterSkill(characterID, skillLine)
    local data = ProfessionData(characterID)
    if not data or not data.skillLineIDsAuthoritative then return nil, "unscanned" end
    for _, profession in pairs(data.primaryProfessions) do
        if profession.id == skillLine or profession.id == parentProfession[skillLine] then
            return profession.skillLevel, "known", data.observedAt
        end
    end
    return nil, "unlearned", data.observedAt
end

function Addon.CharacterProgress(challenge, characterID, region)
    -- Professions come from the Core profile, not the Legacy snapshot, so
    -- 全部 and 专业 agree for characters without a Legacy capture yet.
    if challenge.group == "profession" and not classByAchievement[challenge.id] then
        local criterion = challenge.criteria[1]
        if not criterion or criterion.kind ~= 7 then return end
        local skill, state, observedAt = Addon.CharacterSkill(characterID, criterion.asset)
        if state == "known" then return math.min(skill, criterion.goal), criterion.goal, nil, observedAt end
        if state == "unlearned" then return nil, nil, nil, observedAt, "unlearned" end
        return
    end
    local snapshot = Addon.CharacterSnapshot(characterID)
    if not snapshot then return nil end
    local classRule = classByAchievement[challenge.id]
    if classRule then
        if snapshot.class == classRule.class then
            return math.min(snapshot.level, classRule.goal), classRule.goal, nil, snapshot.capturedAt
        end
    elseif region then
        return ExplorationProgress(snapshot, region.areas, true)
    elseif challenge.areas and #challenge.areas > 0 then
        return ExplorationProgress(snapshot, challenge.areas)
    end
end
