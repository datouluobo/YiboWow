local _, NS = ...

NS.SourceFormatter = {}

local TYPE_KEYS = {
    boss_drop = "SOURCE_BOSS_DROP",
    rare_drop = "SOURCE_RARE_DROP",
    achievement = "SOURCE_ACHIEVEMENT",
    reputation_vendor = "SOURCE_REPUTATION_VENDOR",
    vendor = "SOURCE_VENDOR",
    quest = "SOURCE_QUEST",
    class_reward = "SOURCE_CLASS_REWARD",
    holiday = "SOURCE_HOLIDAY",
    event = "SOURCE_EVENT",
    promotion = "SOURCE_PROMOTION",
    china_exclusive = "SOURCE_CHINA_EXCLUSIVE",
    legacy_reward = "SOURCE_LEGACY_REWARD",
    pvp_vendor = "SOURCE_PVP_VENDOR",
    store = "SOURCE_STORE",
    auction_house = "SOURCE_AUCTION_HOUSE",
    crafted = "SOURCE_CRAFTED",
    container = "SOURCE_CONTAINER",
    research = "SOURCE_RESEARCH",
}

local DIFFICULTY_KEYS = {
    NORMAL = "DIFFICULTY_NORMAL",
    HEROIC = "DIFFICULTY_HEROIC",
    TEN = "DIFFICULTY_10",
    TWENTY_FIVE = "DIFFICULTY_25",
}

local AVAILABILITY_KEYS = {
    limited_time = "LIMITED_TIME",
    unavailable = "NO_LONGER_OBTAINABLE",
}

local function Join(values, separator)
    local result = {}
    for _, value in ipairs(values or {}) do
        if type(value) == "string" and value ~= "" then
            table.insert(result, value)
        end
    end
    return table.concat(result, separator)
end

local function FormatMoney(amountCopper)
    if type(amountCopper) ~= "number" or amountCopper < 0 then return nil end
    local gold = math.floor(amountCopper / 10000)
    local silver = math.floor((amountCopper % 10000) / 100)
    local copper = amountCopper % 100
    local result = {}
    if gold > 0 then table.insert(result, gold .. "g") end
    if silver > 0 then table.insert(result, silver .. "s") end
    if copper > 0 or #result == 0 then table.insert(result, copper .. "c") end
    return table.concat(result, " ")
end

function NS.SourceFormatter:FormatSource(record, source)
    if not source or record.status == "rejected" or source.type == "research" then return nil, nil end

    local typeKey = TYPE_KEYS[source.type]
    local sourceLabel = typeKey and NS:L(typeKey) or source.type
    local path = {}
    local hasInstance = false
    local sourcePath = source.path or {}
    for _, node in ipairs(sourcePath) do
        if node.kind == "instance" then
            hasInstance = true
            break
        end
    end
    for index, node in ipairs(sourcePath) do
        -- An instance is the actionable destination. Its containing zone stays
        -- in the catalogue for auditing but is redundant in the tooltip.
        local omitInstanceZone = hasInstance
            and (source.type == "boss_drop" or source.type == "rare_drop")
            and node.kind == "zone"
        -- The hand-maintained table intentionally stores readable path text,
        -- not node roles. A three-level drop path follows region > instance >
        -- boss; the region is context, while instance > boss is actionable.
        local omitLeadingDropRegion = not hasInstance
            and (source.type == "boss_drop" or source.type == "rare_drop")
            and #sourcePath >= 3
            and index == 1
            and (node.kind == "zone" or node.kind == "custom")
        local omitVendorFaction = source.type == "vendor" and node.kind == "faction"
        -- Generated catalogs tag continents (UiMap type 2). They are context
        -- only, so drop them whenever a deeper node follows.
        local omitContinent = node.role == "continent" and index < #sourcePath
        if not omitInstanceZone and not omitLeadingDropRegion and not omitVendorFaction and not omitContinent then
            local text = NS:GetLocalizedText(node.labels)
            if text and text ~= "" and path[#path] ~= text then table.insert(path, text) end
        end
    end

    local pathText = Join(path, NS:L("PATH_SEPARATOR"))
    if pathText == "" then return nil, nil end
    -- CN-only acquisition channels (NetEase/雷火 bundles, game-time gifts,
    -- CN store exclusives) are a catalog dimension foreign databases miss.
    -- The flag is hand-maintained; see Docs/数据Schema.md.
    if source.category == "cn_exclusive" then
        pathText = NS:L("SOURCE_CN_EXCLUSIVE") .. NS:L("PATH_SEPARATOR") .. pathText
    end
    local primary = sourceLabel .. NS:L("SOURCE_LABEL_SEPARATOR") .. pathText

    local requirements = source.requirements or {}
    local conditions = {}
    local difficultyLabels = {}
    for _, difficulty in ipairs(requirements.difficulties or {}) do
        table.insert(difficultyLabels, NS:L(DIFFICULTY_KEYS[difficulty] or difficulty))
    end
    local difficulties = Join(difficultyLabels, " / ")
    -- Dungeon/raid mounts carry the size and mode in their instance path
    -- (for example, "Icecrown Citadel 25H").  Keep encounter-only rules in
    -- the condition line without repeating that qualification.
    if difficulties ~= "" and not requirements.difficultyInPath then
        table.insert(conditions, difficulties)
    end

    if requirements.reputation and requirements.reputation.standing then
        local standing = NS:L("STANDING_" .. requirements.reputation.standing)
        local faction = NS:GetLocalizedText(requirements.reputation.factionName)
        table.insert(conditions, faction and (faction .. " " .. standing) or standing)
    end

    local costs = {}
    local priceText = NS:GetLocalizedText(requirements.price)
    if priceText and priceText ~= "" then
        table.insert(costs, priceText)
    end
    for _, cost in ipairs(requirements.costs or {}) do
        if cost.type == "money" then
            local formatted = FormatMoney(cost.amountCopper)
            if formatted then table.insert(costs, formatted) end
        elseif cost.type == "currency" and cost.currencyID and cost.amount then
            local name = NS.Target.GetCurrencyName and NS.Target:GetCurrencyName(cost.currencyID)
            table.insert(costs, tostring(cost.amount) .. " " .. (name or ("currency:" .. tostring(cost.currencyID))))
        elseif cost.type == "item" and cost.itemID and cost.amount then
            local resolver = _G.YiboCore and _G.YiboCore.ItemResolver
            local info = resolver and resolver:GetInfo(cost.itemID)
            table.insert(costs, tostring(cost.amount) .. " " .. (info and info.name or ("item:" .. tostring(cost.itemID))))
        end
    end
    local costText = Join(costs, " / ")

    -- `notes` is maintenance evidence and must never leak into the player UI.
    -- Only an explicitly curated, short tooltip note may enter this line.
    local tooltipNote = NS:GetLocalizedText(requirements.tooltipNote)
    if tooltipNote and tooltipNote ~= "" then
        table.insert(conditions, tooltipNote)
    end

    local availabilityKey = AVAILABILITY_KEYS[source.availability]
    if availabilityKey then
        table.insert(conditions, NS:L(availabilityKey))
    end

    local secondary = Join(conditions, NS:L("CONDITION_SEPARATOR"))
    return primary, secondary ~= "" and secondary or nil, costText ~= "" and costText or nil
end

function NS.SourceFormatter:Format(record)
    local primary, secondary, cost = self:FormatSource(record, NS.Catalog:GetPrimarySource(record))
    local result = Join({ cost or "", secondary or "" }, NS:L("CONDITION_SEPARATOR"))
    return primary, result ~= "" and result or nil
end

-- Vendors selling the same mount under the same terms fold into one entry
-- (the first, i.e. primary/highest priority, names the place). Other source
-- types only drop exact duplicates: two quests are two different routes.
local FOLDABLE_TYPES = { reputation_vendor = true, vendor = true, pvp_vendor = true }

local function IsForeignFaction(source, playerFaction)
    local side = source.faction
    return type(playerFaction) == "string" and (side == "alliance" or side == "horde") and side ~= playerFaction
end

-- Prefer local routes without dropping or folding another faction's vendors.
function NS.SourceFormatter:FormatCompact(record, playerFaction)
    local sources = NS.Catalog:GetTooltipSources(record)
    local entries, byKey = {}, {}
    for _, foreign in ipairs({ false, true }) do
        for _, source in ipairs(sources) do
            if IsForeignFaction(source, playerFaction) == foreign then
                local primary, secondary, cost = self:FormatSource(record, source)
                if primary then
                    if source.faction == "alliance" or source.faction == "horde" then
                        local label = NS:L("GUIDE_" .. source.faction:upper())
                        secondary = secondary and (secondary .. NS:L("CONDITION_SEPARATOR") .. label) or label
                    end
                    local terms = (secondary or "") .. "\031" .. (cost or "")
                    local key = FOLDABLE_TYPES[source.type] and (source.type .. "\031" .. terms)
                        or ("route\031" .. primary .. "\031" .. terms)
                    local entry = byKey[key]
                    if entry then
                        if FOLDABLE_TYPES[source.type] then entry.places = entry.places + 1 end
                    else
                        entry = { primary = primary, secondary = secondary, cost = cost, places = 1, sourceID = source.sourceID }
                        byKey[key] = entry
                        table.insert(entries, entry)
                    end
                end
            end
        end
    end
    return entries
end

function NS.SourceFormatter:FormatAll(record)
    local entries = {}
    local seen = {}
    for _, source in ipairs(NS.Catalog:GetTooltipSources(record)) do
        local primary, secondary, cost = self:FormatSource(record, source)
        local signature = primary and (primary .. "\031" .. (secondary or "") .. "\031" .. (cost or ""))
        if signature and not seen[signature] then
            seen[signature] = true
            table.insert(entries, { primary = primary, secondary = secondary, cost = cost, sourceID = source.sourceID })
        end
    end
    return entries
end
