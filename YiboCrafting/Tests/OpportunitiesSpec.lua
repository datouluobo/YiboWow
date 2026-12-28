-- OpportunitiesSpec: YiboCrafting `action.opportunities` v1 provider
-- ("YiboCrafting:opportunities") with the real Core target manifest, the real
-- YiboTaskHub target manifest and the real YiboCrafting target manifest, on
-- Mists and Forever.
--   * merchant-sells-unlearned: Forever verified catalog, Mists live merchant list;
--   * unlearned-recipes-nearby: with npc.locations positions (mapPin) and
--     without (zone label / observed map, "本区有商人", no x/y), one row per NPC
--     with detail lines, and without the optional npc-locations capability;
--   * can-craft-for-need: crafting need (Mists real GoalTargets) and item need
--     (product index), Vault material counts, other-crafter account scope;
--   * caches: index built once, map lookup and merchant read reused, TaskHub
--     cache hit does not call Evaluate;
--   * Activate openSource opens the Crafting page on the recipe;
--   * version gate: no registration below API16 / without business-providers.
-- Run from the workspace root: lua YiboCrafting/Tests/OpportunitiesSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboCrafting OpportunitiesSpec")
local Check = C.Check

local PROVIDER = "YiboCrafting:opportunities"
local MERCHANT = "YiboCrafting:merchant-sells-unlearned"
local NEARBY = "YiboCrafting:unlearned-recipes-nearby"
local CRAFT = "YiboCrafting:can-craft-for-need"
local CURRENT, ALT_A, ALT_B, OTHER_REALM = "Player-Hub-1", "Player-Alt-A", "Player-Alt-B", "Player-Far-C"

-- Boots Core + TaskHub (harness) and loads the Crafting manifest into the same env.
local function Boot(target, options)
    options = options or {}
    local hub = H.Boot(target)
    local env, core = hub.env, hub.core
    env.GetServerTime = function() return hub.server end
    env.C_Map = env.C_Map or {}
    env.C_Map.GetMapInfo = function(uiMapID) return options.maps and options.maps[uiMapID] and { name = options.maps[uiMapID] } or nil end
    if options.beforeCrafting then options.beforeCrafting(env, core) end
    for line in io.lines("YiboCrafting/YiboCrafting_" .. target .. ".toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then hub.load("YiboCrafting/" .. line:gsub("\\", "/"), "YiboCrafting") end
    end
    hub.event("ADDON_LOADED", "YiboCrafting"); hub.event("PLAYER_LOGIN")
    hub.crafting = env.YiboCrafting
    return hub
end

local function FeedClock(hub)
    local function Timer(delay, callback)
        hub.timers[#hub.timers + 1] = { at = hub.now + delay, callback = callback }
    end
    hub.core.FloatingFeeds:SetClock(function() return hub.now end, function() return hub.server end, Timer)
    hub.core.FloatingFrames:SetTimer(Timer)
end

-- Core roster: alts with profession domains (same realm, plus one other realm).
local function Roster(hub, professions)
    local db = hub.core.Database:GetDB()
    local current = db.characters.byID[CURRENT]
    local function Professions(list)
        local rows = {}
        for _, id in ipairs(list) do rows[#rows + 1] = { id = id, name = "Profession " .. id, skillLevel = 300, maxSkillLevel = 450 } end
        return { state = "known", revision = 1, updatedAt = hub.server, schemaVersion = 1, data = { professions = rows } }
    end
    for id, list in pairs(professions) do
        local record = db.characters.byID[id]
        if not record then
            record = hub.core.Defaults:Copy(current)
            record.id, record.name, record.seenOrder = id, id:match("(%w+)$"), (#id % 7) + 2
            if id == OTHER_REALM then record.realm = "FarRealm" end
            record.domains = { identity = hub.core.Defaults:Copy(current.domains.identity) }
            record.domains.identity.data.id, record.domains.identity.data.name, record.domains.identity.data.realm = id, record.name, record.realm
            db.characters.byID[id] = record
        end
        record.domains.professions = list and Professions(list) or nil
    end
    hub.core.Characters:InvalidateAllCache()
end

-- Recipe learned states through each target's own store format.
local function SetStates(hub, target, characterID, professionID, states)
    local a = hub.crafting
    if target == "Forever" then
        local db = a.Store.db
        db.characters[characterID] = db.characters[characterID] or { professions = {} }
        local profession = db.characters[characterID].professions[professionID] or { recipes = {}, observedAt = 1 }
        db.characters[characterID].professions[professionID] = profession
        for recipeID, learned in pairs(states) do
            profession.recipes[recipeID] = { recipeID = recipeID, name = "R" .. recipeID, learned = learned, observedAt = 1 }
        end
    else
        local character = a.Store.db.characters[characterID] or { professions = {} }
        a.Store.db.characters[characterID] = character
        local profession = character.professions[professionID] or { learnedRecipeIDs = {} }
        character.professions[professionID] = profession
        local snapshot = profession.recipeSpellSnapshot or { source = "IsPlayerSpell", catalogVersion = a.RecipeCatalog.catalogVersion, states = {} }
        for recipeID, learned in pairs(states) do snapshot.states[recipeID] = learned end
        profession.recipeSpellSnapshot = snapshot
    end
end

-- Fake vault.items 1.1 answering the real MaterialPlan reader.
local function Vault(hub, stock)
    H.Owner(hub.core, "YiboVault")
    local calls = { query = 0, bank = {}, status = {} }
    calls.ref = assert(hub.core.Contracts:Register("YiboVault", { kind = "service", name = "vault.items", providerID = "YiboVault:items",
        version = { major = 1, minor = 1 }, methods = {
            HasCapability = function() return true end,
            Query = function(request)
                calls.query = calls.query + 1
                local records, coverage = {}, { bags = {} }
                for _, id in ipairs(request.scope.characterIDs) do
                    coverage.bags[id] = { scanStatus = calls.status[id] or "complete" }
                    for source, items in pairs({ bags = stock[id], bank = calls.bank[id] }) do
                        local quantity = items[request.itemID]
                        if quantity then records[#records + 1] = { characterID = id, source = source,
                            state = calls.status[id] == "stale" and "stale" or "observed", quantity = quantity } end
                    end
                end
                return { records = records, coverage = coverage }
            end } }))
    return calls
end

local function Units(hub, interestID)
    local units = hub.addon.Opportunities.units[PROVIDER] or {}
    return units[interestID] and units[interestID].opportunities or {}
end
local function Find(list, prefix)
    for _, row in ipairs(list) do if row.id:sub(1, #prefix) == prefix then return row end end
end
local function Has(list, value)
    for _, item in ipairs(list or {}) do if item == value then return true end end
    return false
end
local function DetailHas(row, text)
    for _, line in ipairs(row.detail or {}) do if line:find(text, 1, true) then return true end end
    return false
end
local function Evaluate(hub, request)
    local descriptor
    for _, ref in ipairs(hub.core.Contracts:List("action.opportunities", { major = 1 })) do
        if ref.providerID == PROVIDER then descriptor = ref end
    end
    return hub.core.Contracts:Call("YiboTaskHub", descriptor, "Evaluate", request)
end

local function T(hub, key, ...) return hub.core.Locale:Get("YiboCrafting", "OPPORTUNITY." .. key, ...) end
-- The localized "materials for N" tail of a craft title (text after the product).
local function CoverageTail(hub, key, count)
    local text = key == "CRAFT_SELF" and T(hub, key, "\1", "\2", count) or T(hub, key, "\0", "\1", "\2", count)
    return text:sub(text:find("\2", 1, true) + 1)
end
local function EndsWith(text, tail) return text:sub(-#tail) == tail end

-------------------------------------------------------------------------------
-- Forever
-------------------------------------------------------------------------------
do
    local target = "Forever"
    -- 84: Stormwind City; 2805 sells First Aid 7929 (16112) and 10840 (16113).
    local hub = Boot(target, { maps = { [84] = "暴风城", [1415] = "Somewhere" } })
    local core, addon, a = hub.core, hub.addon, hub.crafting
    local O, Ctx = addon.Opportunities, addon.Context
    local P = a.Opportunities
    Check(a.initialized and P.ref and P.hasLocations == true, target .. ": provider registered with npc-locations")
    local npc, mapID = 2805, 1415
    Ctx:SetReaders({ uiMapID = function() return mapID end, interactionNPCID = function() return npc end,
        combat = function() return false end, bagItems = function() return {} end })
    Roster(hub, { [CURRENT] = { 129, 197 }, [ALT_A] = { 129, 197 }, [ALT_B] = { 197, 185, 333 }, [OTHER_REALM] = { 129 } })
    SetStates(hub, target, CURRENT, 129, { [7929] = true, [10840] = true })
    SetStates(hub, target, ALT_A, 129, { [7929] = false, [10840] = true })
    SetStates(hub, target, OTHER_REALM, 129, { [7929] = false, [10840] = false })
    hub.run(2)
    Check(addon.Opportunities.providers[PROVIDER] ~= nil, target .. ": TaskHub discovered the provider")
    local triggers = addon.Opportunities.providers[PROVIDER].triggers
    Check(triggers.login and triggers.merchant and triggers.zone and triggers.tradeSkill and triggers.bags, target .. ": declared triggers")
    Check(addon.Interests:IsEnabled(MERCHANT) and addon.Interests:IsEnabled(NEARBY) and addon.Interests:IsEnabled(CRAFT), target .. ": interests on by default")

    -- Merchant: verified catalog for NPC 2805.
    hub.event("MERCHANT_SHOW"); hub.run(1)
    local merchant = Units(hub, MERCHANT)
    Check(#merchant == 1, target .. ": one unlearned recipe at this merchant (" .. #merchant .. ")")
    local buy = merchant[1]
    Check(buy.id == PROVIDER .. ":merchant:2805:129:7929" and buy.baseKey == "recipe:129:7929", target .. ": stable id and recipe baseKey")
    Check(buy.kind == "buy" and buy.priority == 1 and buy.scope == "here" and buy.step == 1 and buy.items[1] == 16112, target .. ": buy row fields")
    Check(buy.who[1] == CURRENT and #buy.forWhom == 1 and buy.forWhom[1] == ALT_A, target .. ": buyer current, beneficiary the same-realm alt missing it")
    Check(not Has(buy.forWhom, OTHER_REALM) and not Has(buy.forWhom, ALT_B), target .. ": other realm and no-profession roles excluded")
    hub.event("MERCHANT_CLOSED"); hub.run(1)
    Check(#Units(hub, MERCHANT) == 0, target .. ": merchant row disappears once closed")
    Check(next(P.activations[MERCHANT]) == nil and select(2, addon.Opportunities:Activate(buy.id, "openSource")) == "not-found",
        target .. ": closed merchant row leaves no activation behind")
    -- Activate path through Core: unknown id and unsupported action are refused.
    local descriptor
    for _, ref in ipairs(core.Contracts:List("action.opportunities", { major = 1 })) do if ref.providerID == PROVIDER then descriptor = ref end end
    Check(select(2, core.Contracts:Call("YiboTaskHub", descriptor, "Activate", { opportunityID = "nope" })) == "not-found", target .. ": unknown id refused")

    -- Nearby with positions: NPC 1347 (4 tailoring recipes) recorded on map 1415 by Core.
    SetStates(hub, target, CURRENT, 197, { [1257013] = true })
    SetStates(hub, target, ALT_B, 197, { [1257013] = false, [7639] = false, [12091] = false, [1257017] = false })
    local client = core.Client
    local readNPC = client.ReadInteractionNPC
    client.ReadInteractionNPC = function() return { guid = "Creature-0-1-2-3-1347-0000", name = "Alexandra", uiMapID = 1415, x = 0.41, y = 0.62 } end
    core.NPCLocations:Observe("vendor")
    client.ReadInteractionNPC = readNPC
    hub.flush()
    hub.run(1)
    local nearby = Units(hub, NEARBY)
    local vendor = Find(nearby, PROVIDER .. ":vendor:1347")
    Check(vendor ~= nil, target .. ": positioned vendor listed on its map")
    Check(vendor.where and vendor.where.uiMapID == 1415 and vendor.where.npcID == 1347 and vendor.where.x == 0.41 and vendor.where.y == 0.62
        and vendor.where.label == "Alexandra", target .. ": where filled from npc.locations")
    Check(vendor.priority == 2 and vendor.scope == "here" and vendor.kind == "buy" and vendor.baseKey == "npc:1347", target .. ": nearby row fields")
    Check(vendor.title == T(hub, "VENDOR_HERE", "Alexandra", 4), target .. ": four recipes merged into one NPC row: " .. vendor.title)
    Check(#vendor.detail == 4 and Has(vendor.forWhom, ALT_B) and #vendor.items == 4, target .. ": one detail line per merged recipe")
    Check(#nearby == 1, target .. ": only NPCs with unlearned recipes")

    -- Cache: same map again -> TaskHub cache hit; direct re-evaluation reuses the map lookup.
    local stats = addon.Opportunities.stats.byProvider[PROVIDER]
    local before, lookups, builds = stats.evaluate, P.stats.mapLookups, P.stats.indexBuilds
    hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    Check(stats.evaluate == before, target .. ": same zone context does not call Evaluate")
    local direct = Evaluate(hub, { trigger = "zone", context = { characterID = CURRENT, uiMapID = 1415 }, interests = { { id = NEARBY } }, needs = {} })
    Check(direct and #direct.opportunities == 1 and P.stats.mapLookups == lookups and P.stats.indexBuilds == builds and builds == 1,
        target .. ": map vendors cached by revision, index built once")

    -- Nearby without positions: zone label "暴风城" names map 84; no npc.locations point.
    -- ALT_B misses recipes from five Stormwind vendors (340, 1318, 5494, 13435, 258568).
    SetStates(hub, target, ALT_B, 185, { [3370] = false, [3371] = false, [7751] = false, [21144] = false })
    SetStates(hub, target, ALT_B, 333, { [7443] = false })
    mapID = 84
    hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    nearby = Units(hub, NEARBY)
    Check(#nearby == 3, target .. ": at most 3 vendors per interest (" .. #nearby .. ")")
    Check(not Find(nearby, PROVIDER .. ":vendor:1347"), target .. ": vendor recorded on another map is not listed here")
    local unplaced = nearby[1]
    Check(unplaced.where and unplaced.where.uiMapID == 84 and unplaced.where.npcID and unplaced.where.x == nil and unplaced.where.y == nil,
        target .. ": vendor without position has no coordinates")
    Check(unplaced.title == T(hub, "VENDOR_IN_ZONE", unplaced.where.label, #unplaced.detail - 1) and unplaced.detail[1] == T(hub, "NO_POSITION"),
        target .. ": says 本区有商人 without position: " .. unplaced.title)
    Check(P.stats.mapLookups == lookups + 1, target .. ": a new map is looked up once")

    -- Craft for need: item need for 6451 (First Aid 7929, materials 4306 x2); Vault bag counts.
    mapID = 1415
    local vault = Vault(hub, { [CURRENT] = { [4306] = 7 } })
    H.Owner(core, "ItemSource")
    H.Targets(hub, "ItemSource", "ItemSource:targets")
    local need = assert(addon.Needs:Add({ providerID = "ItemSource:targets", objectID = 6451,
        scope = { mode = "character", characterID = ALT_A }, conditions = { count = 5 } }))
    hub.run(2)
    local craft = Units(hub, CRAFT)
    Check(#craft == 1 and craft[1].needID == need.id, target .. ": craft row for the item need")
    local row = craft[1]
    Check(row.kind == "craft" and row.step == 3 and row.priority == 1 and row.scope == "character" and row.items[1] == 6451,
        target .. ": current character can craft -> priority 1, character scope")
    Check(row.who[1] == CURRENT and row.forWhom[1] == ALT_A, target .. ": crafter current, beneficiary the need's character")
    Check(EndsWith(row.title, CoverageTail(hub, "CRAFT_SELF", 3)), target .. ": 7 in bags / 2 per craft -> materials for 3: " .. row.title)
    Check(row.title:find(core.Characters:DisplayName(core.Characters:Get(ALT_A), { nameMode = "short" }), 1, true) ~= nil, target .. ": title names the beneficiary")
    Check(row.detail[#row.detail]:find("7", 1, true) and row.detail[#row.detail]:find("2", 1, true), target .. ": material line with bag count and per-craft amount")
    Check(vault.query >= 1, target .. ": Vault queried through MaterialPlan")
    hub.event("TRADE_SKILL_SHOW"); hub.run(1)
    Check(Units(hub, CRAFT)[1].scope == "character", target .. ": profession window is not a location")
    hub.event("TRADE_SKILL_CLOSE"); hub.run(1)

    -- Other crafter: 10840 -> 8544; the current character has not learned it, ALT_A has.
    SetStates(hub, target, CURRENT, 129, { [10840] = false })
    local other = assert(addon.Needs:Add({ providerID = "ItemSource:targets", objectID = 8544,
        scope = { mode = "account", characterIDs = { CURRENT, ALT_A } }, conditions = { count = 1 } }))
    hub.run(2)
    local suggestion
    for _, candidate in ipairs(Units(hub, CRAFT)) do if candidate.needID == other.id then suggestion = candidate end end
    Check(suggestion and suggestion.scope == "account" and suggestion.priority == 2 and suggestion.who[1] == ALT_A,
        target .. ": another character's recipe -> account-scope suggestion for that crafter")

    -- Activate: openSource opens the Crafting page on the recipe.
    local shown = {}
    local show = core.AccountView.ShowPage
    core.AccountView.ShowPage = function(_, pageID) shown[#shown + 1] = { pageID = pageID, pending = a.RecipeService.pending } end
    local result = addon.Opportunities:Activate(row.id, "openSource")
    core.AccountView.ShowPage = show
    Check(result == true and shown[1] and shown[1].pageID == "crafting" and shown[1].pending.professionID == 129
        and shown[1].pending.recipeID == 7929, target .. ": Activate openSource opens the recipe")
end

-------------------------------------------------------------------------------
-- Mists
-------------------------------------------------------------------------------
do
    local target = "Mists"
    local hub = Boot(target)
    local core, addon, a = hub.core, hub.addon, hub.crafting
    local env, Ctx = hub.env, addon.Context
    local P = a.Opportunities
    Check(a.initialized and P.ref, target .. ": provider registered")
    FeedClock(hub)
    -- Two blacksmithing recipes whose teaching items the merchant list maps.
    local picks = {}
    local recipes = a.RecipeCatalog.professions[164]
    local ids = {}
    for recipeID in pairs(recipes) do ids[#ids + 1] = recipeID end
    table.sort(ids)
    for _, recipeID in ipairs(ids) do
        local items = a.MistsTeachingItems[recipeID]
        local item = recipes[recipeID].teachingItemID or (items and items[1])
        local found = item and a.MerchantRecipes:Find(item)
        if found and found.recipeID == recipeID and #picks < 2 and recipes[recipeID].materials then picks[#picks + 1] = { recipeID = recipeID, itemID = item } end
    end
    Check(#picks == 2, target .. ": two blacksmithing teaching items")
    local npc, mapID = 44444, 390
    env.MerchantFrame = nil
    local merchantItems = { picks[1].itemID, 2589, picks[2].itemID }
    env.GetMerchantNumItems = function() return #merchantItems end
    env.GetMerchantItemLink = function(index) return "|cffffffff|Hitem:" .. merchantItems[index] .. "::::::::90:::::|h[x]|h|r" end
    Ctx:SetReaders({ uiMapID = function() return mapID end, interactionNPCID = function() return npc end,
        combat = function() return false end, bagItems = function() return {} end })
    Roster(hub, { [CURRENT] = { 164 }, [ALT_A] = { 164 }, [ALT_B] = { 171 } })
    SetStates(hub, target, CURRENT, 164, { [picks[1].recipeID] = true, [picks[2].recipeID] = true })
    SetStates(hub, target, ALT_A, 164, { [picks[1].recipeID] = false, [picks[2].recipeID] = false })
    hub.run(2)

    -- Merchant: live list read once per merchant.
    hub.event("MERCHANT_SHOW"); hub.run(1)
    local merchant = Units(hub, MERCHANT)
    Check(#merchant == 2, target .. ": both unlearned recipes from the live list (" .. #merchant .. ")")
    Check(merchant[1].who[1] == CURRENT and merchant[1].forWhom[1] == ALT_A and merchant[1].priority == 1 and merchant[1].scope == "here",
        target .. ": buy row for the alt")
    Check(P.stats.merchantReads == 1, target .. ": merchant list read once")
    Evaluate(hub, { trigger = "merchant", context = { characterID = CURRENT, merchantNPCID = npc, uiMapID = mapID }, interests = { { id = MERCHANT } }, needs = {} })
    Check(P.stats.merchantReads == 1, target .. ": same merchant list reused")
    local observed = a.Store.db.observedMerchantRecipes[npc]
    Check(observed and observed.uiMapID == mapID and #observed.recipes == 2, target .. ": merchant observation kept with its map")
    hub.event("MERCHANT_CLOSED"); hub.run(1)

    -- Nearby without npc.locations point: observed map, no coordinates.
    mapID = 391; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    mapID = 390; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    local nearby = Units(hub, NEARBY)
    Check(#nearby == 1 and nearby[1].where.npcID == npc and nearby[1].where.x == nil and DetailHas(nearby[1], T(hub, "NO_POSITION")),
        target .. ": observed merchant listed without position")
    Check(nearby[1].title == T(hub, "VENDOR_IN_ZONE", T(hub, "VENDOR_ID", npc), 2) and #nearby[1].detail == 3,
        target .. ": two recipes merged in one row: " .. nearby[1].title)
    -- With a Core point.
    local client = core.Client
    local readNPC = client.ReadInteractionNPC
    client.ReadInteractionNPC = function() return { guid = "Creature-0-1-2-3-" .. npc .. "-0000", name = "Smith", uiMapID = 390, x = 0.2, y = 0.3 } end
    core.NPCLocations:Observe("vendor")
    client.ReadInteractionNPC = readNPC
    hub.flush(); hub.run(1)
    nearby = Units(hub, NEARBY)
    Check(#nearby == 1 and nearby[1].where.x == 0.2 and nearby[1].where.y == 0.3 and nearby[1].where.label == "Smith"
        and nearby[1].title == T(hub, "VENDOR_HERE", "Smith", 2), target .. ": npc.locations point fills where")

    -- Craft for a crafting need (real Mists GoalTargets) with Vault material counts.
    local entry = recipes[picks[1].recipeID]
    local stock = {}
    for _, material in ipairs(entry.materials) do stock[material[1]] = material[2] * 2 + 1 end
    Vault(hub, { [CURRENT] = stock })
    local product = entry.outputItemIDs[1]
    local need = assert(addon.Needs:Add({ providerID = "YiboCrafting:targets", objectID = picks[1].recipeID,
        scope = { mode = "character", characterID = CURRENT },
        conditions = { professionID = 164, outputItemID = product, quantity = 2, executorMode = "character", mode = product and "holding" or "craft-times" } }))
    Check(need.id ~= nil, target .. ": crafting need added")
    hub.run(2)
    local craft = Units(hub, CRAFT)
    Check(#craft == 1 and craft[1].needID == need.id and craft[1].priority == 1 and craft[1].step == 3, target .. ": craft row for crafting need")
    Check(EndsWith(craft[1].title, CoverageTail(hub, "CRAFT_SELF", 2)), target .. ": materials enough for 2: " .. craft[1].title)
    Check(craft[1].title:find("×2", 1, true) ~= nil, target .. ": requested quantity in compact title")
    -- One material short of a third craft: still 2; drop to 1 per material: 0.
    stock[entry.materials[1][1]] = entry.materials[1][2] - 1
    addon.Opportunities:NeedsChanged(); hub.run(2)
    Check(EndsWith(Units(hub, CRAFT)[1].title, CoverageTail(hub, "CRAFT_SELF", 0)), target .. ": material counts follow Vault: " .. Units(hub, CRAFT)[1].title)
    Check(#craft[1].detail >= 1 + #entry.materials, target .. ": need line plus one line per material")
    local frames, id = core.FloatingFrames, addon.HubFeed:GetFrameID()
    frames:Expand(id)
    local function VisibleSections()
        hub.flush(); hub.run(2)
        local sections, section = {}
        for _, row in ipairs(frames:GetWidget(id).rows) do
            if row:IsShown() then
                if row.kind == "section" then section = row.name.text end
                if row.model and row.name.text:find("Smith", 1, true) then sections.vendor = section end
                if row.model and row.rowID == addon.HubFeed.RowID("o:", craft[1].id) then sections.craft = section end
            end
        end
        return sections
    end
    hub.event("TRADE_SKILL_SHOW")
    local sections = VisibleSections()
    Check(sections.vendor == addon:T("HUB.SECTION.here") and sections.craft == addon:T("HUB.SECTION.current"), "vendor here, craft current")
    mapID = 391; hub.event("ZONE_CHANGED_NEW_AREA")
    sections = VisibleSections()
    Check(not sections.vendor and sections.craft == addon:T("HUB.SECTION.current"), "leaving vendor map removes only local row")
end

-------------------------------------------------------------------------------
-- Real TaskHub + Core feed normalization, including the four-material MoP rifle.
for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = Boot(target)
    local core, addon = hub.core, hub.addon
    local mists = target == "Mists"
    core.Locale.previewLanguage = mists and "zh" or "en"
    local prof, recipe, product = mists and 202 or 129, mists and 54353 or 7929, mists and 39688 or 6451
    local item = mists and 40533 or 4306
    if not mists then
        local current = core.Database:GetDB().characters.byID[CURRENT]
        current.realm, current.domains.identity.data.realm = "", ""
    end
    Roster(hub, { [CURRENT] = { prof }, [ALT_A] = {}, [ALT_B] = {}, [OTHER_REALM] = {} })
    SetStates(hub, target, CURRENT, prof, { [recipe] = true })
    assert(core.Characters:SetShortName(ALT_A, "Alt"))
    assert(core.Characters:SetShortName(ALT_B, "Bob"))
    if hub.crafting.RecipeItemNames then hub.crafting.RecipeItemNames[item] = nil end
    local loaded, requested = false, 0
    local read = core.Client.ReadItemInfo
    function core.Client:ReadItemInfo(id)
        if id == item then return loaded and { name = mists and "胡桃木枪托" or "Silk Cloth" } or {} end
        if id == product then return { name = mists and "S型火枪" or "Bandage" } end
        return read(self, id)
    end
    function core.Client:RequestItemData(id)
        if id == item then requested = requested + 1; return true end
        return false
    end
    hub.run(2)
    assert(addon.Needs:Add({ providerID = "YiboCrafting:targets", objectID = recipe,
        scope = { mode = "character", characterID = CURRENT },
        conditions = { professionID = prof, outputItemID = product, quantity = 1, executorMode = "character", mode = "craft-times" } }))
    hub.run(1)
    local function Row()
        local feeds = core.FloatingFeeds
        local frame = addon.HubFeed:GetFrameID()
        feeds:SetFrameVisible(frame, true)
        feeds:Fetch("YiboTaskHub:hub")
        return assert(feeds:GetRows(frame, { now = hub.server }).rows[1])
    end
    local unknown = Row().text
    local stock = { [ALT_A] = { [item] = 17 }, [OTHER_REALM] = { [item] = 999 } }
    local vault = Vault(hub, stock)
    vault.bank[ALT_B] = { [mists and 36913 or item] = 23 }
    hub.run(2)
    local row = Row()
    Check(EndsWith(row.text, CoverageTail(hub, "CRAFT_SELF", 0)) and row.text ~= unknown, target .. ": confirmed empty crafter bags only")
    Check(requested == 1, target .. ": one pending name request")
    loaded = true
    core.ItemResolver:Finish(item, true)
    hub.run(2)
    row = Row()
    print(target, row.text, #row.detail, table.concat(row.detail, " | "))
    Check(#row.detail == (mists and 5 or 3), target .. ": one Task need plus materials and additional locations")
    Check(DetailHas(row, mists and "胡桃木枪托" or "Silk Cloth"), target .. ": resolved material replaces ID")
    Check(DetailHas(row, mists and "Alt背包17" or "Alt Bags 17") and DetailHas(row, mists and "Bob银行23" or "Bob Bank 23"), target .. ": visible short names, sources and counts")
    Check(not DetailHas(row, "999") and DetailHas(row, mists and "转移待确认" or "check transfer"), target .. ": no cross-realm or promised transfer")
    local function Changed()
        core.Contracts:NotifyChanged("YiboVault", vault.ref, { source = "bags" })
        hub.run(2)
        return Row()
    end
    vault.status[CURRENT] = "partial"
    Check(Changed().text == unknown, target .. ": partial coverage is not zero")
    vault.status[CURRENT], vault.status[ALT_A] = "stale", "stale"
    stock[CURRENT] = { [item] = 90 }
    row = Changed()
    Check(row.text == unknown and DetailHas(row, mists and "过期90" or "90 stale") and DetailHas(row, mists and "17（过期）" or "17 (stale)"), target .. ": stale counts labeled, not ready")
    core.Contracts:Unregister("YiboVault", vault.ref)
    hub.run(2)
    Check(not DetailHas(Row(), "Alt"), target .. ": removed Vault clears locations")
end

-- An earlier alt need must not displace the third current craft.
for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = Boot(target)
    local core, addon = hub.core, hub.addon
    core.Locale.previewLanguage = "zh"
    FeedClock(hub)
    local frames = core.FloatingFrames
    local mists = target == "Mists"
    local prof, altProf = mists and 202 or 129, mists and 165 or 129
    local first, second, alt, third = unpack(mists and { 54353, 139176, 70555, 127121 } or { 7928, 7929, 10840, 10841 })
    local a, b, other, c = unpack(mists and { 39688, 94113, 49894, 77537 } or { 6450, 6451, 8544, 8545 })
    Roster(hub, { [CURRENT] = { prof }, [ALT_A] = { altProf } })
    SetStates(hub, target, CURRENT, prof, { [first] = true, [second] = true, [third] = true })
    SetStates(hub, target, ALT_A, altProf, { [alt] = true })
    local names = mists and { [a] = "S型火枪", [b] = "贾德的特制能量源", [other] = "塞纳里奥祝福之靴", [c] = "充能视网膜屏保护器" }
        or { [a] = "丝质绷带", [b] = "厚丝质绷带", [other] = "魔纹绷带", [c] = "厚魔纹绷带" }
    local read = core.Client.ReadItemInfo
    function core.Client:ReadItemInfo(id)
        if names[id] then return { name = names[id] } end
        return read(self, id)
    end
    local vault = Vault(hub, { [CURRENT] = { [72096] = 110 } })
    H.Owner(core, "Daily")
    H.Provider(hub, "Daily", "Daily:opps", { triggers = { "login" },
        types = { { id = "Daily:farm", title = "Farm", defaultEnabled = true } },
        produce = function() return { { id = "farm", title = "完成农场操作", scope = "character", who = { CURRENT } } } end }).register()
    local function Settle()
        hub.run(2); hub.flush(); hub.run(2)
    end
    Settle()
    local function Add(who, prof, recipe, product)
        local need = assert(addon.Needs:Add({ providerID = "YiboCrafting:targets", objectID = recipe,
            scope = { mode = "character", characterID = who },
            conditions = { professionID = prof, outputItemID = product, quantity = 1, executorMode = "character", mode = "craft-times" } }))
        Settle()
        return need.id
    end
    local firstID = Add(CURRENT, prof, first, a)
    Add(CURRENT, prof, second, b)
    Add(ALT_A, altProf, alt, other)
    local id = addon.HubFeed:GetFrameID()
    frames:Expand(id); Settle()
    local function Display()
        local widget, labels = assert(frames:GetWidget(id)), {}
        for _, row in ipairs(widget.rows) do
            if row:IsShown() then labels[#labels + 1] = row.name.text end
        end
        return table.concat(labels, " / ") .. " height=" .. widget:GetHeight()
    end
    Check(Display():find("制作" .. names[other], 1, true), "alt craft visible before fourth need: " .. Display())
    Add(CURRENT, prof, third, c)
    local baseline = Display()
    Check(#Units(hub, CRAFT) == 3 and baseline:find("当前角色", 1, true) and baseline:find("完成农场操作", 1, true), baseline)
    for _, product in ipairs({ a, b, c }) do
        Check(baseline:find("制作" .. names[product] .. " ×1", 1, true), baseline)
    end
    Check(not baseline:find("此处", 1, true) and not baseline:find("制作" .. names[other], 1, true), baseline)
    for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE" }) do
        hub.event(event); Settle()
        Check(Display() == baseline, event .. ": " .. Display())
        local before = hub.crafting.Opportunities.stats.evaluations
        core.Contracts:NotifyChanged("YiboVault", vault.ref, { source = "bags" })
        Settle()
        Check(hub.crafting.Opportunities.stats.evaluations > before and Display() == baseline, "inventory: " .. Display())
    end
    assert(addon.Needs:Pause(firstID)); Settle()
    Check(Display():find("制作" .. names[other], 1, true) and not Display():find("制作" .. names[a], 1, true), "alt fills vacancy: " .. Display())
end

-- Expand the real feed and hover its grouped row, not a hand-built FeedRow.
do
    local hub = Boot("Mists")
    local core, addon = hub.core, hub.addon
    core.Locale.previewLanguage = "zh"
    FeedClock(hub)
    Roster(hub, { [CURRENT] = {}, [ALT_A] = { 202 }, [ALT_B] = {} })
    hub.env.RAID_CLASS_COLORS.MAGE = { r = 0.25, g = 0.78, b = 0.92 }
    local holder = core.Database:GetDB().characters.byID[ALT_B]
    holder.class, holder.domains.identity.data.class = "MAGE", "MAGE"
    SetStates(hub, "Mists", ALT_A, 202, { [54353] = true })
    assert(core.Characters:SetShortName(ALT_A, "图腾"))
    assert(core.Characters:SetShortName(ALT_B, "暴风矿石店"))
    assert(core.Characters:SetShortName(CURRENT, "仓库"))
    local long = string.rep("长材料名", 12) .. "末尾"
    local names = { [39688] = "S型火枪", [36913] = "萨隆邪铁锭", [40533] = long }
    local read = core.Client.ReadItemInfo
    function core.Client:ReadItemInfo(id)
        if names[id] then return { name = names[id] } end
        return read(self, id)
    end
    local vault = Vault(hub, { [ALT_B] = { [36913] = 12345 }, [CURRENT] = { [36913] = 67 } })
    vault.bank[ALT_B] = { [36913] = 89 }
    vault.status[ALT_A] = "partial"
    hub.run(2)
    assert(addon.Needs:Add({ providerID = "YiboCrafting:targets", objectID = 54353,
        scope = { mode = "character", characterID = ALT_A },
        conditions = { professionID = 202, outputItemID = 39688, quantity = 1, executorMode = "character", mode = "craft-times" } }))
    hub.run(2)
    local frames, id = core.FloatingFrames, addon.HubFeed:GetFrameID()
    hub.flush()
    hub.run(2)
    frames:Expand(id)
    hub.flush()
    hub.run(2)
    local widget = assert(frames:GetWidget(id))
    local row
    for _, button in ipairs(widget.rows) do if button.rowID == "c:" .. ALT_A then row = button end end
    assert(row, "missing grouped crafter")
    local colors = { [ALT_A] = "|cffff7d0a图腾|r", [ALT_B] = "|cff40c7eb暴风矿石店|r", [CURRENT] = "|cffff7d0a仓库|r" }
    local function Colored(id) return colors[id] end
    Check(row.name.text == Colored(ALT_A) .. " 制作S型火枪 ×1", "short summary, one class-coloured crafter")
    local tip, lines = hub.env.GameTooltip, {}
    local add = tip.AddLine
    function tip:AddLine(text, r, g, b, wrap)
        Check(wrap == true, "tooltip wrap enabled")
        return add(self, text, r, g, b, wrap)
    end
    row:Fire("OnEnter")
    for _, line in ipairs(tip.lines) do lines[#lines + 1] = line.text end
    Check(tip.owner == row and tip.shown and #lines == 9, "header, task, four materials, three locations")
    Check(lines[1] == Colored(ALT_A) and lines[2] == "制作S型火枪 ×1（背包未确认）", "task appears once")
    Check(lines[3] == "萨隆邪铁锭：背包?/每次10", "material on separate line")
    local text = table.concat(lines, "\n")
    Check(text:find(long, 1, true) and not text:find("…", 1, true), "full material past width and six-line limits")
    for _, suffix in ipairs({ Colored(ALT_B) .. " 背包12345", Colored(ALT_B) .. " 银行89", Colored(CURRENT) .. " 背包67" }) do
        Check(Has(lines, "    " .. suffix .. "（转移待确认）"), "separate holder: " .. suffix)
    end
end

-- Without npc-locations: positions skipped, base features stay.
-------------------------------------------------------------------------------
do
    local hub = Boot("Forever", { maps = { [84] = "暴风城" }, beforeCrafting = function(_, core)
        local has = core.HasCapability
        core.HasCapability = function(self, name, version) if name == "npc-locations" then return false end return has(self, name, version) end
    end })
    local P = hub.crafting.Opportunities
    Check(P.ref and P.hasLocations == false, "Forever: registers without npc-locations")
    Roster(hub, { [CURRENT] = { 197 }, [ALT_B] = { 197 } })
    SetStates(hub, "Forever", ALT_B, 197, { [7639] = false })
    local result = Evaluate(hub, { trigger = "zone", context = { characterID = CURRENT, uiMapID = 84 }, interests = { { id = NEARBY } }, needs = {} })
    local any = result.opportunities[1]
    Check(any and any.where.x == nil and any.where.uiMapID == 84, "Forever: no npc-locations -> listed without coordinates")
end

-------------------------------------------------------------------------------
-- Version gate
-------------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = Boot(target, { beforeCrafting = function(_, core) core.API_VERSION = 15 end })
    Check(hub.crafting.initialized and not hub.crafting.Opportunities.ref and hub.crafting.Opportunities.unavailable == "core",
        target .. ": API15 keeps Crafting running without the opportunities provider")
    hub.run(2)
    Check(#hub.addon.Opportunities.order == 0, target .. ": TaskHub sees no Crafting provider")
    local gated = Boot(target, { beforeCrafting = function(_, core)
        local has = core.HasCapability
        core.HasCapability = function(self, name, version) if name == "business-providers" then return false end return has(self, name, version) end
    end })
    Check(gated.crafting.Opportunities.ref == nil, target .. ": business-providers:1 required")
end

C.Done()
