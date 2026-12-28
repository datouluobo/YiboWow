-- action.opportunities v1 provider for YiboCrafting (Action Center redo plan
-- §4, §6.1, §6.3, §7.1, §8.1). providerID "YiboCrafting:opportunities".
--
-- Interests (all on by default):
--   merchant-sells-unlearned  trigger merchant: recipes the open merchant sells
--                             that a character with the profession has not learned.
--                             Forever: verified recipe -> vendor NPC catalog data;
--                             Mists: the open merchant's own list (read once per
--                             merchant through MerchantRecipes:Find) and kept as
--                             an account-level observation for "nearby".
--   unlearned-recipes-nearby  trigger zone: vendors on context.uiMapID that sell
--                             unlearned recipes, merged into one row per NPC.
--                             Positions come only from Core `npc.locations`
--                             (npc-locations:1, optional). Without a position the
--                             row still says "本区有商人" and carries no x/y.
--   can-craft-for-need        triggers login, tradeSkill, bags: active crafting
--                             needs, or item needs whose item is a known product,
--                             that a character has learned. Material coverage uses
--                             MaterialPlan's Vault reader (vault.items 1.1).
--
-- Performance (§8.1): the catalog is walked once per session to build the
-- vendor/product/zone indexes (lazy); a map's vendor lookup is cached by
-- (uiMapID, npc.locations revision, observation revision). Each Evaluate only
-- touches the recipes of one merchant, one map or the active needs, and
-- returns at most PER_INTEREST rows per interest with <= 6 detail lines.
local Addon, Core = _G.YiboCrafting, _G.YiboCore
local O = {
    PROVIDER = "YiboCrafting:opportunities",
    CONTRACT = "action.opportunities",
    PER_INTEREST = 3,
    DETAIL_LINES = 6,
    OBSERVED_LIMIT = 200,
    stats = { indexBuilds = 0, mapLookups = 0, merchantReads = 0, evaluations = 0 },
}
Addon.Opportunities = O

local MERCHANT = "YiboCrafting:merchant-sells-unlearned"
local NEARBY = "YiboCrafting:unlearned-recipes-nearby"
local CRAFT = "YiboCrafting:can-craft-for-need"
O.INTEREST_IDS = { merchant = MERCHANT, nearby = NEARBY, craft = CRAFT }
local TARGETS_PROVIDER = "YiboCrafting:targets"

local function L(key, ...) return Core.Locale:Get(Addon.NAME, "OPPORTUNITY." .. key, ...) end
local function UI(key, ...) return Core.Locale:Get(Addon.NAME, "UI." .. key, ...) end
local function PositiveID(value) return type(value) == "number" and value >= 1 and value % 1 == 0 end
local function Now() return (GetServerTime and GetServerTime()) or time() end

---------------------------------------------------------------------------
-- Catalog access (both targets)
---------------------------------------------------------------------------
local function Catalog()
    local catalog = Addon.RecipeCatalog
    return catalog and catalog.professions or catalog or {}
end
local function IsForever() return Addon.RecipeCatalog ~= nil and Addon.RecipeCatalog.professions == nil end
local function Entry(professionID, recipeID)
    local recipes = Catalog()[professionID]
    return type(recipes) == "table" and recipes[recipeID] or nil
end
local function Products(entry)
    return entry and (entry.products or entry.outputItemIDs) or {}
end
local function RefKey(professionID, recipeID) return professionID .. ":" .. recipeID end

---------------------------------------------------------------------------
-- Indexes: built once, lazily (catalog data is static per session)
---------------------------------------------------------------------------
-- vendorIndex[npcID] = { { professionID, recipeID, itemID } } (Forever verified data)
-- productIndex[itemID] = { { professionID, recipeID } }
-- zoneIndex[lower(zone name)] = { npcID, ... } (Forever vendor names, both languages)
function O:Indexes()
    if self.indexes then return self.indexes end
    self.stats.indexBuilds = self.stats.indexBuilds + 1
    local vendors, products, zones = {}, {}, {}
    local function AddVendor(npcID, professionID, recipeID, itemID)
        if not PositiveID(npcID) then return end
        local list = vendors[npcID] or {}
        vendors[npcID] = list
        for _, ref in ipairs(list) do
            if ref.professionID == professionID and ref.recipeID == recipeID then return end
        end
        list[#list + 1] = { professionID = professionID, recipeID = recipeID, itemID = itemID }
    end
    for professionID, recipes in pairs(Catalog()) do
        if type(professionID) == "number" and type(recipes) == "table" then
            for recipeID, entry in pairs(recipes) do
                if type(recipeID) == "number" and type(entry) == "table" then
                    for _, itemID in ipairs(Products(entry)) do
                        local refs = products[itemID] or {}
                        products[itemID] = refs
                        refs[#refs + 1] = { professionID = professionID, recipeID = recipeID }
                    end
                    for _, source in ipairs(entry.itemVendorsVerified or {}) do AddVendor(source[2], professionID, recipeID, source[1]) end
                    for _, offer in ipairs(entry.vendors or {}) do AddVendor(offer[2], professionID, recipeID, offer[1]) end
                end
            end
        end
    end
    local function Sort(list)
        table.sort(list, function(a, b)
            if a.professionID ~= b.professionID then return a.professionID < b.professionID end
            return a.recipeID < b.recipeID
        end)
    end
    for _, list in pairs(vendors) do Sort(list) end
    for _, list in pairs(products) do Sort(list) end
    for npcID, labels in pairs(Addon.RecipeVendorNames or {}) do
        if vendors[npcID] and type(labels) == "table" then
            for _, index in ipairs({ 1, 3 }) do
                local zone = type(labels[index]) == "string" and labels[index]:lower() or ""
                if zone ~= "" then
                    zones[zone] = zones[zone] or {}
                    table.insert(zones[zone], npcID)
                end
            end
        end
    end
    for _, list in pairs(zones) do table.sort(list) end
    self.indexes = { vendors = vendors, products = products, zones = zones }
    return self.indexes
end

---------------------------------------------------------------------------
-- Mists merchant observations (account level, small and capped)
---------------------------------------------------------------------------
local function ObservedStore()
    local db = Addon.Store and Addon.Store.db
    if not db or IsForever() then return nil end
    db.observedMerchantRecipes = type(db.observedMerchantRecipes) == "table" and db.observedMerchantRecipes or {}
    return db.observedMerchantRecipes
end

function O:Observe(npcID, refs, uiMapID)
    local store = ObservedStore()
    if not store or not PositiveID(npcID) then return end
    local list = {}
    for _, ref in ipairs(refs) do list[#list + 1] = { ref.professionID, ref.recipeID, ref.itemID } end
    store[npcID] = { observedAt = Now(), uiMapID = PositiveID(uiMapID) and uiMapID or nil, recipes = list }
    local count, oldestID, oldestAt = 0, nil, nil
    for id, record in pairs(store) do
        count = count + 1
        local at = type(record) == "table" and tonumber(record.observedAt) or 0
        if not oldestAt or at < oldestAt then oldestID, oldestAt = id, at end
    end
    if count > self.OBSERVED_LIMIT and oldestID then store[oldestID] = nil end
    self.observedRevision = (self.observedRevision or 0) + 1
end

local function ObservedRefs(npcID)
    local store = ObservedStore()
    local record = store and store[npcID]
    if type(record) ~= "table" or type(record.recipes) ~= "table" then return nil end
    local refs = {}
    for _, row in ipairs(record.recipes) do
        if type(row) == "table" and PositiveID(row[1]) and PositiveID(row[2]) and Entry(row[1], row[2]) then
            refs[#refs + 1] = { professionID = row[1], recipeID = row[2], itemID = row[3] }
        end
    end
    return refs
end

local function VendorRefs(npcID)
    if IsForever() then return O:Indexes().vendors[npcID] end
    return ObservedRefs(npcID)
end

-- Mists: the open merchant's recipes. MerchantRecipeDisplay binds only the
-- visible page, so the full list is read once per merchant visit through the
-- same MerchantRecipes:Find mapping and cached for that NPC.
function O:LiveMerchant(npcID, uiMapID)
    local cache = self.live
    local count = type(GetMerchantNumItems) == "function" and GetMerchantNumItems() or 0
    local open = type(count) == "number" and count > 0
        and not (MerchantFrame and MerchantFrame.IsShown and not MerchantFrame:IsShown())
    if not open then return cache and cache.npcID == npcID and cache.refs or ObservedRefs(npcID) end
    if cache and cache.npcID == npcID and cache.count == count then return cache.refs end
    self.stats.merchantReads = self.stats.merchantReads + 1
    local refs, seen = {}, {}
    local recipes = Addon.MerchantRecipes
    for index = 1, count do
        local link = type(GetMerchantItemLink) == "function" and GetMerchantItemLink(index) or nil
        local recipe = link and recipes:Find(link)
        if recipe and not seen[recipe] then
            seen[recipe] = true
            local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
            refs[#refs + 1] = { professionID = recipe.professionID, recipeID = recipe.recipeID, itemID = itemID }
        end
    end
    self.live = { npcID = npcID, count = count, refs = refs }
    if #refs > 0 then self:Observe(npcID, refs, uiMapID) end
    return refs
end

---------------------------------------------------------------------------
-- Roster and account recipe state (learned / unlearned / unknown / not-applicable)
---------------------------------------------------------------------------
local function BuildRoster(currentID)
    local current = currentID and Core.Characters:Get(currentID, { identityOnly = true })
    local roster = { currentID = currentID, current = current, byID = {}, list = {} }
    for _, character in ipairs(Core.Characters:GetAllCached({ identityOnly = true }) or {}) do
        local profile = Core.DataDomains:Get(character.id, "professions")
        local professions
        if profile and profile.state == "known" and type(profile.data) == "table" then
            professions = {}
            for _, profession in ipairs(profile.data.professions or {}) do professions[profession.id] = profession end
        end
        local role = { id = character.id, character = character, professions = professions, domain = profile }
        roster.byID[character.id] = role
        roster.list[#roster.list + 1] = role
    end
    return roster
end

local function ReadState(characterID, professionID, recipeID)
    local read = Addon.MerchantRecipes and Addon.MerchantRecipes.readState
    if read then return read(characterID, { professionID = professionID, recipeID = recipeID }) end
    return Addon.Store:GetRecipeState(characterID, professionID, recipeID)
end

function O:AccountState(role, professionID, recipeID)
    if not role.professions then return "unknown" end
    if not role.professions[professionID] then return "not-applicable" end
    return ReadState(role.id, professionID, recipeID)
end

local function SameRealm(roster, role)
    local current = roster.current
    if not current or not current.realm or current.realm == "" then return true end
    local realm = role.character.realm
    return not realm or realm == "" or realm == current.realm
end

-- Characters that have the profession but not the recipe (same realm as the
-- buyer: a bought recipe can be mailed to them).
function O:Missing(roster, professionID, recipeID)
    local missing, unknown = {}, {}
    for _, role in ipairs(roster.list) do
        if SameRealm(roster, role) then
            local state = self:AccountState(role, professionID, recipeID)
            if state == "unlearned" then missing[#missing + 1] = role.id
            elseif state == "unknown" and role.professions then unknown[#unknown + 1] = role.id end
        end
    end
    return missing, unknown
end

---------------------------------------------------------------------------
-- Display helpers
---------------------------------------------------------------------------
local function CharacterName(roster, id)
    local role = roster.byID[id]
    local character = role and role.character or Core.Characters:Get(id, { identityOnly = true })
    if not character then return UI("UNKNOWN_CHARACTER") end
    local reference = roster.current and roster.current.realm
    return Core.Characters:DisplayName(character, { nameMode = "short", realmMode = "sameRealm", referenceRealm = reference })
end

local function Names(roster, ids)
    local names = {}
    for _, id in ipairs(ids) do names[#names + 1] = CharacterName(roster, id) end
    return table.concat(names, L("SEPARATOR"))
end

local function LocalizedPair(labels, zh, en)
    if type(labels) ~= "table" then return nil end
    if Core.Locale:GetLanguage() == "en" then zh, en = en, zh end
    if type(labels[zh]) == "string" and labels[zh] ~= "" then return labels[zh] end
    if type(labels[en]) == "string" and labels[en] ~= "" then return labels[en] end
end

local function ItemName(itemID)
    if not PositiveID(itemID) then return nil end
    local info = Core.ItemResolver:GetInfo(itemID)
    return info and info.name or LocalizedPair(Addon.RecipeItemNames and Addon.RecipeItemNames[itemID], 1, 2)
end

local function SpellName(recipeID)
    if C_Spell and type(C_Spell.GetSpellName) == "function" then
        local ok, name = pcall(C_Spell.GetSpellName, recipeID)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    if type(GetSpellInfo) == "function" then
        local ok, name = pcall(GetSpellInfo, recipeID)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
end

local function TeachingItem(ref)
    if PositiveID(ref.itemID) then return ref.itemID end
    local entry = Entry(ref.professionID, ref.recipeID)
    if not entry then return nil end
    if entry.teachingItems and entry.teachingItems[1] then return entry.teachingItems[1] end
    return entry.teachingItemID
end

-- "[图纸：xxx]" when the teaching item is known, else the product or spell name.
local function RecipeName(ref)
    local name = ItemName(TeachingItem(ref))
    if name then return name end
    local product = Products(Entry(ref.professionID, ref.recipeID))[1]
    return ItemName(product) or SpellName(ref.recipeID) or UI("RECIPE_ID", ref.recipeID)
end

local function ProductName(itemID, ref)
    return ItemName(itemID) or (ref and SpellName(ref.recipeID)) or UI("RECIPE_ITEM_ID", itemID or 0)
end

local function VendorLabel(npcID, located)
    local name = located and located.name
    if type(name) == "string" and name ~= "" then return name end
    name = LocalizedPair(Addon.RecipeVendorNames and Addon.RecipeVendorNames[npcID], 2, 4)
    return name or L("VENDOR_ID", npcID)
end

local function Limit(lines, max)
    while #lines > max do table.remove(lines) end
    return lines
end

---------------------------------------------------------------------------
-- npc.locations (optional: npc-locations:1)
---------------------------------------------------------------------------
local function LocationService()
    if not O.hasLocations then return nil end
    return Core.Contracts:Resolve("npc.locations", { major = 1 })
end
local function CallLocations(method, request)
    local descriptor = LocationService()
    if not descriptor then return nil end
    local result = Core.Contracts:Call(Addon.NAME, descriptor, method, request)
    return type(result) == "table" and result or nil
end
local function LocationRevision()
    local result = CallLocations("GetRevision", {})
    return result and tonumber(result.revision) or 0
end

local function MapName(uiMapID)
    if not (C_Map and type(C_Map.GetMapInfo) == "function") then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, uiMapID)
    return ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" and info.name or nil
end

-- Vendors on one map: { { npcID, point?, name? } }, cached by data revision.
function O:MapVendors(uiMapID)
    local key = table.concat({ uiMapID, LocationRevision(), self.observedRevision or 0, self.hasLocations and 1 or 0 }, ":")
    local cache = self.mapCache
    if cache and cache.key == key then return cache.list end
    self.stats.mapLookups = self.stats.mapLookups + 1
    local list, placed = {}, {}
    for _, entry in ipairs(CallLocations("FindOnMap", { uiMapID = uiMapID }) or {}) do
        local npcID = entry.npcID
        local refs = PositiveID(npcID) and VendorRefs(npcID)
        local point = type(entry.points) == "table" and entry.points[1]
        if refs and #refs > 0 and point then
            placed[npcID] = true
            list[#list + 1] = { npcID = npcID, point = point, name = entry.name }
        end
    end
    -- Vendors known to stand on this map without a recorded point are listed
    -- without position. Forever: verified zone label equals the map name;
    -- Mists: the merchant was observed on this map.
    local named
    if IsForever() then
        local zone = MapName(uiMapID)
        named = zone and self:Indexes().zones[zone:lower()]
    else
        named = {}
        for npcID, record in pairs(ObservedStore() or {}) do
            if type(record) == "table" and record.uiMapID == uiMapID then named[#named + 1] = npcID end
        end
        table.sort(named)
    end
    if named then
        local pending = {}
        for _, npcID in ipairs(named) do if not placed[npcID] then pending[#pending + 1] = npcID end end
        local known = #pending > 0 and CallLocations("Get", { npcIDs = pending, uiMapIDs = { uiMapID } }) or {}
        for _, npcID in ipairs(pending) do
            local entry = known[npcID]
            if not (entry and type(entry.points) == "table" and #entry.points > 0) then
                list[#list + 1] = { npcID = npcID }
            end
        end
    end
    table.sort(list, function(a, b) return a.npcID < b.npcID end)
    self.mapCache = { key = key, list = list }
    return list
end

---------------------------------------------------------------------------
-- Interest: merchant sells unlearned
---------------------------------------------------------------------------
-- Activation targets of the rows last returned, per interest (replaced on
-- each evaluation of that interest, so the table never outgrows the rows).
function O:Activation(id, ref, characterID, itemID)
    self.collecting[id] = { professionID = ref.professionID, recipeID = ref.recipeID, characterID = characterID, itemID = itemID }
end

function O:Merchant(context, roster)
    local npcID = context.merchantNPCID
    if not PositiveID(npcID) then return {} end
    local refs = IsForever() and VendorRefs(npcID) or self:LiveMerchant(npcID, context.uiMapID)
    local rows = {}
    for _, ref in ipairs(refs or {}) do
        local missing, unknown = self:Missing(roster, ref.professionID, ref.recipeID)
        if #missing > 0 then rows[#rows + 1] = { ref = ref, missing = missing, unknown = unknown } end
    end
    table.sort(rows, function(a, b)
        if #a.missing ~= #b.missing then return #a.missing > #b.missing end
        if a.ref.professionID ~= b.ref.professionID then return a.ref.professionID < b.ref.professionID end
        return a.ref.recipeID < b.ref.recipeID
    end)
    local result = {}
    for index = 1, math.min(#rows, self.PER_INTEREST) do
        local row, ref = rows[index], rows[index].ref
        local id = self.PROVIDER .. ":merchant:" .. npcID .. ":" .. RefKey(ref.professionID, ref.recipeID)
        local detail = { L("UNLEARNED_BY", Names(roster, row.missing)) }
        if #row.unknown > 0 then detail[#detail + 1] = L("UNCONFIRMED", Names(roster, row.unknown)) end
        if index == self.PER_INTEREST and #rows > index then detail[#detail + 1] = L("MORE_RECIPES", #rows - index) end
        result[#result + 1] = { id = id, baseKey = "recipe:" .. RefKey(ref.professionID, ref.recipeID), kind = "buy",
            title = L("BUY_RECIPE", RecipeName(ref)), who = { roster.currentID }, forWhom = row.missing, interestID = MERCHANT,
            priority = 1, scope = "here", step = 1, itemID = TeachingItem(ref), detail = Limit(detail, self.DETAIL_LINES),
            actions = { "openSource" } }
        self:Activation(id, ref, row.missing[1], TeachingItem(ref))
    end
    return result
end

---------------------------------------------------------------------------
-- Interest: unlearned recipes nearby (one row per NPC)
---------------------------------------------------------------------------
function O:Nearby(context, roster)
    local uiMapID = context.uiMapID
    if not PositiveID(uiMapID) or context.inInstance then return {} end
    local rows = {}
    for _, vendor in ipairs(self:MapVendors(uiMapID)) do
        local recipes, forWhom, seen = {}, {}, {}
        for _, ref in ipairs(VendorRefs(vendor.npcID) or {}) do
            local missing = self:Missing(roster, ref.professionID, ref.recipeID)
            if #missing > 0 then
                recipes[#recipes + 1] = { ref = ref, missing = missing }
                for _, id in ipairs(missing) do if not seen[id] then seen[id] = true; forWhom[#forWhom + 1] = id end end
            end
        end
        if #recipes > 0 then rows[#rows + 1] = { vendor = vendor, recipes = recipes, forWhom = forWhom } end
    end
    table.sort(rows, function(a, b)
        if (a.vendor.point ~= nil) ~= (b.vendor.point ~= nil) then return a.vendor.point ~= nil end
        if #a.recipes ~= #b.recipes then return #a.recipes > #b.recipes end
        return a.vendor.npcID < b.vendor.npcID
    end)
    local result = {}
    for index = 1, math.min(#rows, self.PER_INTEREST) do
        local row, vendor = rows[index], rows[index].vendor
        local label = VendorLabel(vendor.npcID, vendor)
        local where = { uiMapID = uiMapID, npcID = vendor.npcID, label = label }
        if vendor.point then where.x, where.y = vendor.point.x, vendor.point.y end
        local detail, itemIDs = {}, {}
        local shown = math.min(#row.recipes, vendor.point and self.DETAIL_LINES - 1 or self.DETAIL_LINES - 2)
        if not vendor.point then detail[#detail + 1] = L("NO_POSITION") end
        for line = 1, shown do
            local recipe = row.recipes[line]
            detail[#detail + 1] = L("RECIPE_LINE", RecipeName(recipe.ref), Names(roster, recipe.missing))
        end
        if #row.recipes > shown then detail[#detail + 1] = L("MORE_RECIPES", #row.recipes - shown) end
        for _, recipe in ipairs(row.recipes) do
            local itemID = TeachingItem(recipe.ref)
            if itemID then itemIDs[#itemIDs + 1] = itemID end
        end
        local id = self.PROVIDER .. ":vendor:" .. vendor.npcID
        result[#result + 1] = { id = id, baseKey = "npc:" .. vendor.npcID, kind = "buy",
            title = L(vendor.point and "VENDOR_HERE" or "VENDOR_IN_ZONE", label, #row.recipes),
            where = where, who = { roster.currentID }, forWhom = row.forWhom, interestID = NEARBY, priority = 2, scope = "here",
            step = 1, itemIDs = itemIDs, detail = Limit(detail, self.DETAIL_LINES),
            actions = vendor.point and { "mapPin", "openSource" } or { "openSource" } }
        self:Activation(id, row.recipes[1].ref, row.recipes[1].missing[1], itemIDs[1])
    end
    return result
end

---------------------------------------------------------------------------
-- Interest: can craft for a need
---------------------------------------------------------------------------
local pendingNames = {}
local function MaterialName(itemID)
    local name = ItemName(itemID)
    if name then return name end
    if not pendingNames[itemID] then
        pendingNames[itemID] = true
        Core.ItemResolver:Request(itemID, function(info)
            pendingNames[itemID] = nil
            if info and info.name then O:NotifyChanged({ CRAFT }, "material-name") end
        end)
    end
    return UI("RECIPE_ITEM_ID", itemID)
end

-- Vault reports holdings, not whether an individual stack can be mailed.
-- Keep other characters and the crafter's bank out of the ready count.
local function Locations(stock, ids, names, crafterID)
    local fresh, stale = {}, {}
    local function Location(id, label, quantity, status)
        local function Format(name)
            local text = L("LOCATION", name, label, quantity)
            return status and L(status, text) or text
        end
        return { who = { id }, text = Format(""), plain = Format(names[id]) }
    end
    for _, id in ipairs(ids) do
        local locations = stock and stock.byCharacter[id]
        for _, source in ipairs({ "bags", "bank" }) do
            local amount = locations and locations[source]
            if amount and (id ~= crafterID or source ~= "bags") then
                local label = UI(source == "bags" and "PLAN_BAGS" or "PLAN_BANK")
                if amount.observed > 0 then
                    fresh[#fresh + 1] = Location(id, label, amount.observed, id ~= crafterID and "CHECK_TRANSFER")
                end
                if amount.stale > 0 then
                    stale[#stale + 1] = Location(id, label, amount.stale, "STALE_LOCATION")
                end
            end
        end
    end
    return fresh, stale
end

function O:Coverage(entry, crafterID, roster)
    local materials = entry and entry.materials
    if not materials or #materials == 0 then return nil, {}, {} end
    local realm = roster.byID[crafterID].character.realm or ""
    local ids, names = {}, {}
    local shared = realm ~= "" or (Core:HasCapability("target-features", 1) and Core.Target:GetFeatureState("realm-name") == "absent")
    for _, role in ipairs(roster.list) do
        if shared and role.id ~= crafterID and (role.character.realm or "") == realm then
            ids[#ids + 1] = role.id
            names[role.id] = Core.Characters:DisplayName(role.character, { nameMode = "short", realmMode = "omit" })
        end
    end
    ids[#ids + 1], names[crafterID] = crafterID, CharacterName(roster, crafterID)
    local itemIDs, required = {}, {}
    for _, material in ipairs(materials) do
        local id = material[1]
        if not required[id] then itemIDs[#itemIDs + 1] = id end
        required[id] = (required[id] or 0) + material[2]
    end
    local plan = Addon.MaterialPlan
    local inventory = plan and plan.ReadInventory({ characterIDs = ids, itemIDs = itemIDs })
    local times, complete, rows = nil, true, {}
    for index, id in ipairs(itemIDs) do
        local stock = inventory and inventory[id]
        local coverage = stock and stock.bagCoverage[crafterID]
        local own = stock and stock.byCharacter[crafterID]
        local bags = own and own.bags
        local observed, stale = bags and bags.observed or 0, bags and bags.stale or 0
        local have = "?"
        if coverage and coverage.scanStatus == "complete" and stale == 0 then
            have = tostring(observed)
            local count = math.floor(observed / required[id])
            times = times and math.min(times, count) or count
        else
            complete = false
            if stale > 0 or coverage and coverage.scanStatus == "stale" then have = L("STALE", observed + stale) end
        end
        local fresh, history = Locations(stock, ids, names, crafterID)
        local rank = #fresh > 0 and 1 or #history > 0 and 2 or 3
        for _, location in ipairs(history) do fresh[#fresh + 1] = location end
        local name = MaterialName(id)
        local text = L("MATERIAL_LINE", name, have, required[id])
        rows[index] = { text = text, name = name, locations = fresh, rank = rank, index = index }
    end
    -- Keep stocked materials first in the compact panel projection.
    table.sort(rows, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.index < b.index
    end)
    local lines, feed = {}, {}
    for _, row in ipairs(rows) do
        feed[#feed + 1] = { text = row.text }
        for _, location in ipairs(row.locations) do
            feed[#feed + 1] = { text = location.text, who = location.who }
        end
        local first = row.locations[1]
        lines[#lines + 1] = first and L("WITH_STOCK", row.text, first.plain) or row.text
    end
    for _, row in ipairs(rows) do
        for i = 2, #row.locations do
            if #lines >= self.DETAIL_LINES then break end
            lines[#lines + 1] = L("WITH_STOCK", row.name, row.locations[i].plain)
        end
    end
    return complete and times or nil, lines, feed
end

local function NeedRecipes(need)
    local conditions = type(need.conditions) == "table" and need.conditions or {}
    if need.providerID == TARGETS_PROVIDER then
        if not PositiveID(conditions.professionID) or not PositiveID(need.objectID) or not Entry(conditions.professionID, need.objectID) then return nil end
        local itemID = PositiveID(conditions.outputItemID) and conditions.outputItemID
            or Products(Entry(conditions.professionID, need.objectID))[1]
        return { { professionID = conditions.professionID, recipeID = need.objectID } }, itemID,
            tonumber(conditions.quantity) or 1, true
    end
    if PositiveID(need.objectID) then
        local refs = O:Indexes().products[need.objectID]
        if refs then return refs, need.objectID, tonumber(conditions.quantity or conditions.count) or 1, false end
    end
end

-- Only our shared targets with an explicit realm have a derived roster.
-- Legacy lists without that scope and other providers' lists stay fixed.
local function Allowed(need, isCraftingNeed)
    local scope = type(need.scope) == "table" and need.scope or {}
    if isCraftingNeed then
        local c = need.conditions
        if scope.mode == "character" or scope.characterID or c.executorMode == "character" then
            local id = scope.characterID
            if Addon.Store.ResolveCharacterID then id = Addon.Store:ResolveCharacterID(id) end
            return type(id) == "string" and { [id] = true } or {}
        end
        if scope.mode ~= "account" or (c.executorMode ~= nil and c.executorMode ~= "any") then return {} end
        if c.realmScope ~= nil then
            if type(c.realmScope) ~= "string" or (c.realmScope ~= "all" and not c.realmScope:match("^realm:.+")) then return {} end
            return nil, c.realmScope
        end
    end
    if scope.mode == "account" and type(scope.characterIDs) == "table" then
        local set = {}
        for _, id in ipairs(scope.characterIDs) do set[id] = true end
        return set
    end
    if isCraftingNeed then return {} end
end

local function CanCraft(role, ref, isCraftingNeed, realmScope)
    if isCraftingNeed then
        return Addon.GoalTargets:CanCraft(role.character, role.domain, ref.professionID, ref.recipeID, realmScope)
    end
    return O:AccountState(role, ref.professionID, ref.recipeID) == "learned"
end

local function Beneficiary(need, isCraftingNeed)
    local scope = type(need.scope) == "table" and need.scope or {}
    if not isCraftingNeed and scope.mode == "character" and type(scope.characterID) == "string" then return scope.characterID end
end

-- Needs arrive oldest first, not in opportunity priority order. Reserve the
-- limited slots for current crafts first; defer material queries until selected.
local function CraftCandidates(roster, needs, limit)
    local current, others = {}, {}
    for _, need in ipairs(needs or {}) do
        if #current >= limit then break end
        local refs, itemID, quantity, isCraftingNeed = NeedRecipes(need)
        local allowed, realmScope = Allowed(need, isCraftingNeed)
        local best
        for _, ref in ipairs(refs or {}) do
            local crafters = {}
            for _, role in ipairs(roster.list) do
                if (not allowed or allowed[role.id]) and CanCraft(role, ref, isCraftingNeed, realmScope) then
                    if role.id == roster.currentID then table.insert(crafters, 1, role.id) else crafters[#crafters + 1] = role.id end
                end
            end
            if #crafters > 0 then
                local selfCraft = crafters[1] == roster.currentID
                if not best or (selfCraft and not best.selfCraft) then best = { ref = ref, crafters = crafters, selfCraft = selfCraft } end
                if selfCraft then break end
            end
        end
        if best then
            local list = best.selfCraft and current or others
            if #list < limit then
                best.need, best.itemID, best.quantity = need, itemID, quantity
                best.beneficiary = Beneficiary(need, isCraftingNeed)
                list[#list + 1] = best
            end
        end
    end
    for i = 1, math.min(#others, limit - #current) do current[#current + 1] = others[i] end
    return current
end

function O:Craft(context, roster, needs)
    local result = {}
    for _, best in ipairs(CraftCandidates(roster, needs, self.PER_INTEREST)) do
        local need, itemID, quantity = best.need, best.itemID, best.quantity
        local ref, crafterID = best.ref, best.crafters[1]
        local beneficiary = best.beneficiary
        local forName = beneficiary and beneficiary ~= crafterID and CharacterName(roster, beneficiary)
        local product = L("PRODUCT", ProductName(itemID, ref), quantity)
        local times, detail, feed = self:Coverage(Entry(ref.professionID, ref.recipeID), crafterID, roster)
        if quantity > 1 then table.insert(detail, 1, L("NEED_LINE", need.title or product, quantity)) end
        local title
        if best.selfCraft then
            if forName then title = L(times and "CRAFT_SELF" or "CRAFT_SELF_UNKNOWN", forName, product, times)
            else title = L(times and "SELF" or "SELF_UNKNOWN", product, times) end
        else
            local crafter = CharacterName(roster, crafterID)
            if forName then title = L(times and "CRAFT_OTHER" or "CRAFT_OTHER_UNKNOWN", crafter, forName, product, times)
            else title = L(times and "OTHER" or "OTHER_UNKNOWN", crafter, product, times) end
        end
        if #best.crafters > 1 then detail[#detail + 1] = L("CRAFTERS", Names(roster, { unpack(best.crafters, 1, math.min(3, #best.crafters)) })) end
        local id = self.PROVIDER .. ":craft:" .. need.id .. ":" .. RefKey(ref.professionID, ref.recipeID)
        result[#result + 1] = { id = id, baseKey = "craft:" .. need.id .. ":" .. RefKey(ref.professionID, ref.recipeID), kind = "craft",
            feedSummary = L("CRAFT_SUMMARY", product), feedTitle = L(times and "SELF" or "SELF_UNKNOWN", product, times), feedDetail = feed,
            title = title, who = { unpack(best.crafters, 1, math.min(3, #best.crafters)) }, forWhom = beneficiary and { beneficiary } or {},
            needID = need.id, interestID = CRAFT, priority = best.selfCraft and 1 or 2,
            scope = best.selfCraft and "character" or "account",
            step = 3, itemID = itemID, detail = Limit(detail, self.DETAIL_LINES), actions = { "openSource" } }
        self:Activation(id, ref, crafterID, itemID)
    end
    return result
end

---------------------------------------------------------------------------
-- Contract methods
---------------------------------------------------------------------------
function O:GetInterestTypes()
    return { types = {
        { id = MERCHANT, title = L("MERCHANT_TITLE"), description = L("MERCHANT_DESCRIPTION"), defaultEnabled = true, priority = 1 },
        { id = NEARBY, title = L("NEARBY_TITLE"), description = L("NEARBY_DESCRIPTION"), defaultEnabled = true, priority = 2 },
        { id = CRAFT, title = L("CRAFT_TITLE"), description = L("CRAFT_DESCRIPTION"), defaultEnabled = true, priority = 1 },
    } }
end

function O:GetTriggers()
    return { triggers = { "login", "merchant", "zone", "tradeSkill", "bags" }, needs = { "crafting", "inventory", "item" } }
end

function O:Evaluate(request)
    request = type(request) == "table" and request or {}
    local context = type(request.context) == "table" and request.context or {}
    local wanted = {}
    for _, interest in ipairs(type(request.interests) == "table" and request.interests or {}) do
        if type(interest) == "table" and type(interest.id) == "string" then wanted[interest.id] = true end
    end
    self.stats.evaluations = self.stats.evaluations + 1
    local result = {}
    if not next(wanted) then return { opportunities = result, complete = true } end
    local roster = BuildRoster(context.characterID or Core.Characters:GetCurrentID())
    local function Run(interestID, compute)
        if not wanted[interestID] then return end
        self.collecting = {}
        for _, row in ipairs(compute()) do result[#result + 1] = row end
        self.activations[interestID], self.collecting = self.collecting, nil
    end
    Run(MERCHANT, function() return self:Merchant(context, roster) end)
    Run(NEARBY, function() return self:Nearby(context, roster) end)
    Run(CRAFT, function() return self:Craft(context, roster, request.needs) end)
    return { opportunities = result, complete = true }
end

function O:Activate(request)
    if type(request) ~= "table" or type(request.opportunityID) ~= "string" then return nil, "invalid-request" end
    local target
    for _, targets in pairs(self.activations) do target = target or targets[request.opportunityID] end
    if not target then return nil, "not-found" end
    if request.action ~= nil and request.action ~= "openSource" then return nil, "unsupported-action" end
    return Addon.RecipeService:Open(target.professionID, target.recipeID, target.characterID)
end

---------------------------------------------------------------------------
-- Change propagation: learned states and NPC positions mark units dirty.
---------------------------------------------------------------------------
function O:NotifyChanged(interestIDs, reason)
    if not self.ref then return end
    Core.Contracts:NotifyChanged(Addon.NAME, self.ref, { reason = reason, interestIDs = interestIDs })
end

function O:OnContractChanged(_, descriptor)
    if type(descriptor) ~= "table" then return end
    if descriptor.providerID == Addon.NAME .. ":recipes" then
        self:NotifyChanged({ MERCHANT, NEARBY, CRAFT }, "recipes")
    elseif descriptor.name == "npc.locations" then
        self.mapCache = nil
        self:NotifyChanged({ NEARBY }, "npc-locations")
    end
end

function O:Register()
    if self.ref then return true end
    if not (Core and Core:CheckAPIVersion(16) and Core:HasCapability("business-providers", 1)) then
        self.unavailable = "core"
        return nil, "core-api"
    end
    self.unavailable = nil
    self.hasLocations = Core:HasCapability("npc-locations", 1) == true
    self.activations = {}
    local ref, err = Core.Contracts:Register(Addon.NAME, { kind = "provider", name = self.CONTRACT, providerID = self.PROVIDER,
        version = { major = 1, minor = 0 }, methods = {
            GetInterestTypes = function() return O:GetInterestTypes() end,
            GetTriggers = function() return O:GetTriggers() end,
            Evaluate = function(request) return O:Evaluate(request) end,
            Activate = function(request) return O:Activate(request) end,
        } })
    if not ref then return nil, err end
    self.ref = ref
    for _, event in ipairs({ "BUSINESS_CONTRACT_CHANGED", "BUSINESS_CONTRACT_REGISTERED", "BUSINESS_CONTRACT_UNREGISTERED" }) do
        Core.Events:Register(event, self, function(owner, descriptor, change)
            if descriptor.name == "vault.items" then
                local source = type(change) == "table" and change.source
                if not source or source == "bags" or source == "bank" then owner:NotifyChanged({ CRAFT }, "inventory") end
            elseif event == "BUSINESS_CONTRACT_CHANGED" then
                owner:OnContractChanged(nil, descriptor)
            end
        end)
    end
    Core.Events:Register("DATA_DOMAIN_UPDATED", self, function(owner, snapshot)
        if snapshot.domainID == "professions" then owner:NotifyChanged({ MERCHANT, NEARBY, CRAFT }, "professions") end
    end)
    return true
end
