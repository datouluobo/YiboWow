-- OpportunitiesSpec: YiboVault `action.opportunities` v1.0 provider
-- (Common/Opportunities.lua) against the real Core and real TaskHub 1.0 on
-- both targets (Mists, Forever).
-- Covers: registration gate (Core API16 + business-providers:1, Vault's own
-- minimum unchanged), interest types and triggers; need-holders (send /
-- collect, guild bank, excludes the need's own character, cap 3, stable ids
-- + baseKey, step hints); unknown is not zero (unscanned recipient, unscanned
-- holder sources, pending index -> complete=false); in-transit mentioned but
-- not counted; bank-for-need only with the bank open; bag-full-with-needed;
-- trigger routing (login / bags / bank wake Vault, zone does not); no client
-- scans and no Items:Query inside Evaluate; Activate opens the Vault page
-- searching the item; route ordering through TaskHub Routes.
-- Run from the workspace root: lua YiboVault/_NonRelease/Tests/OpportunitiesSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("YiboVault OpportunitiesSpec")
local Check = C.Check

local GUID = "Player-Hub-1"
local ALT2, ALT3, ALT4, ALT5 = "Player-Alt-2", "Player-Alt-3", "Player-Alt-4", "Player-Alt-5"
local HOLDERS, BANK, BAG_FULL = "YiboVault:need-holders", "YiboVault:bank-for-need", "YiboVault:bag-full-needed"
local ITEM_A, ITEM_B, ITEM_C = 5000, 6000, 7000

local function Rec(source, characterID, container, slot, itemID, quantity, extra)
    local record = { sourceID = source .. ":" .. characterID .. ":" .. container .. ":" .. slot, source = source,
        sourceClass = source == "mail" and "external" or "physical", itemID = itemID, itemKey = "item:" .. itemID,
        variantKey = "item:" .. itemID, quantity = quantity, characterID = characterID, observedAt = 1,
        location = { container = container, slot = slot } }
    for key, value in pairs(extra or {}) do record[key] = value end
    return record
end
local function Cov(freeSlots, totalSlots, bagType)
    return { completedScan = true, status = "known", observedAt = 1, recordCount = 1,
        capacity = totalSlots and { totalSlots = totalSlots, freeSlots = freeSlots, bagType = bagType } or nil }
end

-- Loads the Vault target manifest into the TaskHub harness environment.
local function LoadVault(hub, target)
    local toc = "YiboVault/YiboVault_" .. target .. ".toc"
    local version
    for line in io.lines(toc) do
        line = line:gsub("\r", "")
        version = version or line:match("^## Version:%s*(%S+)")
        if line:match("%.lua$") then
            local chunk = assert(loadfile("YiboVault/" .. line:gsub("\\", "/")))
            setfenv(chunk, hub.env); chunk("YiboVault", {})
        end
    end
    hub.event("ADDON_LOADED", "YiboVault")
    return hub.env.YiboVault, version
end

local function FlushAll(hub)
    for _ = 1, 50 do
        if #hub.env.TEST_TIMERS == 0 then return end
        hub.flush()
    end
end

local function ByInterest(list, interestID)
    local result = {}
    for _, opportunity in ipairs(list) do if opportunity.interestID == interestID then result[#result + 1] = opportunity end end
    return result
end
local function Has(lines, text)
    for _, line in ipairs(lines or {}) do if line:find(text, 1, true) then return true end end
    return false
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target, { guid = GUID })
    local core, hubAddon, env = hub.core, hub.addon, hub.env
    local vault, tocVersion = LoadVault(hub, target)
    FlushAll(hub)
    Check(vault and vault.initialized, target .. ": Vault initialized on the real Core next to TaskHub")
    Check(vault.VERSION == tocVersion, target .. ": version constant matches the TOC")
    Check(vault.REQUIRED_CORE_API == 15, target .. ": Vault's overall minimum Core API is unchanged")
    local O = vault.Opportunities
    Check(O and O.ref, target .. ": provider registered on Core API16 with business-providers:1")
    local descriptor
    for _, ref in ipairs(core.Contracts:List("action.opportunities", { major = 1 }) or {}) do
        if ref.providerID == "YiboVault:opportunities" then descriptor = ref end
    end
    Check(descriptor and descriptor.owner == "YiboVault" and descriptor.version.minor == 0,
        target .. ": action.opportunities v1.0 YiboVault:opportunities")

    -- Characters known to Core.
    local db = core.Database:GetDB()
    for id, name in pairs({ [ALT2] = "Shiny", [ALT3] = "Stormy", [ALT4] = "Thunder", [ALT5] = "Fresh" }) do
        db.characters.byID[id] = { id = id, name = name, realm = "ProbeRealm", class = "MAGE" }
    end
    db.characterDisplay = db.characterDisplay or {}
    db.characterDisplay[ALT2] = { shortName = "Sun" }
    db.characterDisplay[ALT3] = { shortName = "Rain" }
    core.Characters:InvalidateAllCache()

    -- Vault data: personal snapshots, a guild bank and an in-transit mail.
    local store = vault.db
    store.byCharacter = {
        [GUID] = { bags = { ["0"] = { Rec("bags", GUID, 0, 1, ITEM_A, 3), Rec("bags", GUID, 0, 2, ITEM_C, 2) } },
            bank = { ["-1"] = { Rec("bank", GUID, -1, 1, ITEM_B, 7) } }, equipment = {}, mail = {}, auction = {},
            coverage = { bags = { ["0"] = Cov(1, 16, 0), ["1"] = Cov(0, 12, 8) }, bank = { ["-1"] = Cov(10, 28) },
                equipment = {}, mail = {}, auction = {} } },
        [ALT2] = { bags = { ["0"] = { Rec("bags", ALT2, 0, 1, ITEM_A, 4) } }, bank = { ["-1"] = { Rec("bank", ALT2, -1, 1, ITEM_A, 6) } },
            equipment = {}, mail = {}, auction = {},
            coverage = { bags = { ["0"] = Cov(5, 16, 0) }, bank = { ["-1"] = Cov(5, 28) }, equipment = {}, mail = {}, auction = {} } },
        -- The need's own character holds 2 and has 5 in the mail to it.
        [ALT3] = { bags = { ["0"] = { Rec("bags", ALT3, 0, 1, ITEM_A, 2) } }, bank = {}, equipment = {}, auction = {},
            mail = { transit = { Rec("mail", ALT3, "in-transit", 1, ITEM_A, 5, { mailStatus = "in-transit", state = "in-transit", senderCharacterID = ALT2 }) } },
            coverage = { bags = { ["0"] = Cov(5, 16, 0) }, bank = { ["-1"] = Cov(28, 28) }, equipment = { equipment = Cov() }, mail = {}, auction = {} } },
        -- Bags scanned empty, bank never scanned: holds 1 in a bank record
        -- only (records without coverage still count as known for the index).
        [ALT4] = { bags = { ["0"] = {} }, bank = { ["-1"] = { Rec("bank", ALT4, -1, 1, ITEM_A, 1) } }, equipment = {}, mail = {}, auction = {},
            coverage = { bags = { ["0"] = Cov(16, 16, 0) }, bank = {}, equipment = {}, mail = {}, auction = {} } },
    }
    store.byGuild = { ["guild:test"] = { guildName = "Probe Guild", realm = "ProbeRealm",
        tabs = { ["1"] = { { itemID = ITEM_A, quantity = 20, sourceID = "guild:1:1", source = "guild-bank", sourceClass = "physical",
            itemKey = "item:" .. ITEM_A, variantKey = "item:" .. ITEM_A, guildKey = "guild:test", observedAt = 1, location = { container = 1, slot = 1 } } } },
        coverage = { ["1"] = { completedScan = true, status = "known", visitorCharacterID = ALT2 } } } }
    store.revision = (store.revision or 0) + 1
    vault.Items:WarmPersonalCountsIndex()

    -- Unknown is not zero: while the index is pending Evaluate is incomplete.
    local pending = O:Evaluate({ trigger = "login", context = { characterID = GUID },
        interests = { { id = HOLDERS } }, needs = { { id = "n", targetType = "item", objectID = ITEM_A, scope = { mode = "character", characterID = ALT3 }, conditions = { count = 1 } } } })
    Check(pending.complete == false and #pending.opportunities == 0, target .. ": pending counts index -> complete=false, nothing claimed")
    FlushAll(hub)
    O.guildCache = nil

    -- Needs: Vault's own inventory goal and a generic item need.
    local Needs = hubAddon.Needs
    local needA = assert(Needs:Add({ providerID = "YiboVault:targets", objectID = ITEM_A, targetType = "inventory",
        scope = { mode = "character", characterID = ALT3 },
        conditions = { quantity = 10, storage = "personal", mode = "once", scopeMode = "character" } }))
    H.Owner(core, "FixtureItems")
    H.Targets(hub, "FixtureItems", "FixtureItems:items")
    local needB = assert(Needs:Add({ providerID = "FixtureItems:items", objectID = ITEM_B, scope = { mode = "character", characterID = ALT2 }, conditions = { count = 3 } }))
    local needC = assert(Needs:Add({ providerID = "FixtureItems:items", objectID = ITEM_C, scope = { mode = "character", characterID = ALT5 }, conditions = { count = 4 } }))
    Check(needA.id and needB.id and needC.id, target .. ": needs added through Core contracts")

    -- Interests and triggers as TaskHub sees them.
    local hubO = hubAddon.Opportunities
    hub.run(1)
    local provider = hubO.providers["YiboVault:opportunities"]
    Check(provider and provider.interestTypes[HOLDERS] and provider.interestTypes[BANK] and provider.interestTypes[BAG_FULL],
        target .. ": three interest types discovered")
    Check(hubAddon.Interests:IsEnabled(HOLDERS) and hubAddon.Interests:IsEnabled(BANK) and hubAddon.Interests:IsEnabled(BAG_FULL),
        target .. ": all interests on by default")
    Check(provider.triggers.login and provider.triggers.bags and provider.triggers.bank and not provider.triggers.zone
        and not provider.triggers.merchant, target .. ": triggers login, bags, bank only")
    Check(provider.acceptsNeeds and provider.acceptsNeeds.inventory and provider.acceptsNeeds.item, target .. ": receives item needs")

    -- No scans inside Evaluate: count client container reads and full queries.
    local reads = 0
    local container = env.C_Container
    local wrapped = {}
    for key, fn in pairs(container) do
        if type(fn) == "function" then wrapped[key] = function(...) reads = reads + 1; return fn(...) end else wrapped[key] = fn end
    end
    env.C_Container = wrapped
    local queries, warms = 0, 0
    local query, warm = vault.Items.Query, vault.Items.WarmPersonalCountsIndex
    -- TaskHub may also run action.targets on this clock. Account for its
    -- inventory reads separately, keeping the zero-query budget for opportunities.
    local goals, targetQueries, inTarget = vault.GoalTargets, 0, false
    local evaluateTarget = goals.Evaluate
    function goals:Evaluate(request)
        inTarget = true
        local result = evaluateTarget(self, request)
        inTarget = false
        return result
    end
    vault.Items.Query = function(...)
        if inTarget then targetQueries = targetQueries + 1 else queries = queries + 1 end
        return query(...)
    end
    vault.Items.WarmPersonalCountsIndex = function(...) warms = warms + 1; return warm(...) end

    -- TaskHub reuses a unit while the context is unchanged; each trigger
    -- below moves the map so the trigger itself is what wakes Vault.
    local mapID, bagIDs = 100, { ITEM_A }
    hubAddon.Context:SetReaders({ uiMapID = function() return mapID end, bagItems = function() return bagIDs end,
        combat = function() return false end })
    local function Move() mapID = mapID + 1 end

    -- Login trigger wakes Vault.
    local before = O.stats.evaluate
    Move(); hubAddon.Context:Queue("login"); hub.run(1)
    Check(O.stats.evaluate == before + 1, target .. ": login trigger evaluates Vault once")
    local all = hubO:Collect()
    local holders = ByInterest(all, HOLDERS)
    Check(#holders == 3, target .. ": need-holders capped at 3 (more holders exist)")
    for _, opportunity in ipairs(holders) do
        Check(opportunity.who[1] ~= ALT3, target .. ": the need's own character is never a holder")
        Check(opportunity.baseKey and opportunity.id:find("^YiboVault:holder:"), target .. ": stable id and baseKey")
        Check(#opportunity.detail <= 6, target .. ": detail within 6 lines")
    end
    local raw = O:Evaluate({ trigger = "login", context = { characterID = GUID }, interests = { { id = HOLDERS } },
        needs = { { id = needA.id, title = "A", providerID = "YiboVault:targets", targetType = "inventory", objectID = ITEM_A,
            scope = { mode = "character", characterID = ALT3 }, conditions = { quantity = 10, storage = "personal" } } } })
    Check(#raw.opportunities == 3 and raw.complete == true, target .. ": Evaluate returns at most 3 per interest")
    local byHolder = {}
    for _, opportunity in ipairs(raw.opportunities) do
        if not opportunity.id:find("guild:", 1, true) then byHolder[opportunity.who[1] or "none"] = opportunity end
    end
    local here = byHolder[GUID]
    Check(here and here.kind == "send" and here.scope == "here" and here.step == 5 and here.priority == 2,
        target .. ": current character's bags -> send, scope here, step 5, priority 2")
    Check(here.forWhom[1] == ALT3 and here.needID == needA.id and here.itemID == ITEM_A, target .. ": forWhom, needID, itemID")
    local hereCount = 0
    for _, opportunity in ipairs(holders) do if opportunity.scope == "here" then hereCount = hereCount + 1 end end
    Check(hereCount == 3, target .. ": across needs the cap keeps the current character's rows first")
    local shiny = byHolder[ALT2]
    Check(shiny and shiny.kind == "send" and shiny.scope == "account", target .. ": other character's bags -> send, scope account")
    Check(shiny.title:find("Rain", 1, true) and Has(shiny.detail, "Sun"),
        target .. ": send title and holder detail use Core short names")
    Check(shiny.title:find("×4", 1, true), target .. ": send title uses the bag quantity")
    local guild
    for _, opportunity in ipairs(raw.opportunities) do if opportunity.id:find("guild:test", 1, true) then guild = opportunity end end
    Check(guild and guild.kind == "collect" and guild.step == 4 and guild.who[1] == ALT2, target .. ": guild bank -> collect step 4 by the visitor")
    Check(Has(guild.detail, "20"), target .. ": guild stock in detail")
    -- Remaining = 10 - 2 held; in-transit 5 is not counted but mentioned.
    local L = function(...) return vault:T(...) end
    Check(Has(here.detail, L("OPP.RECIPIENT_HELD", "Rain", 2)), target .. ": recipient held excludes in-transit")
    Check(Has(here.detail, L("OPP.IN_TRANSIT", 5, "Rain")), target .. ": in-transit mentioned in detail")
    Check(guild.title:find("×8", 1, true), target .. ": collect amount capped by the remaining need (not reduced by transit)")
    local again = O:Evaluate({ trigger = "bags", context = { characterID = GUID }, interests = { { id = HOLDERS } },
        needs = { { id = needA.id, title = "A", providerID = "YiboVault:targets", targetType = "inventory", objectID = ITEM_A,
            scope = { mode = "character", characterID = ALT3 }, conditions = { quantity = 10, storage = "personal" } } } })
    local ids1, ids2 = {}, {}
    for i, o in ipairs(raw.opportunities) do ids1[i] = o.id end
    for i, o in ipairs(again.opportunities) do ids2[i] = o.id end
    Check(table.concat(ids1, ",") == table.concat(ids2, ","), target .. ": ids stable across evaluations")

    -- Unknown is not zero for an unscanned recipient: full quantity remains.
    local unknown = O:Evaluate({ trigger = "login", context = { characterID = GUID }, interests = { { id = HOLDERS } },
        needs = { { id = "need:unknown", title = "U", targetType = "item", objectID = ITEM_C, scope = { mode = "character", characterID = ALT5 }, conditions = { count = 4 } } } })
    Check(#unknown.opportunities == 1 and Has(unknown.opportunities[1].detail, L("OPP.RECIPIENT_UNKNOWN", "Fresh")),
        target .. ": unscanned recipient shown as unknown, not as zero held")
    Check(unknown.opportunities[1].title:find("×2", 1, true), target .. ": holder offers what it has toward the full need")
    -- Unknown holder source: Alt4's bank has records but bags only were
    -- scanned; a holder whose bags are unknown is not read as zero.
    store.byCharacter[ALT4].bags, store.byCharacter[ALT4].coverage.bags = {}, {}
    store.revision = store.revision + 1
    warm(vault.Items); FlushAll(hub)
    local counts = vault.Items:GetPersonalCounts({ itemIDs = { ITEM_A }, scope = { mode = "characters", characterIDs = { ALT4 } } })
    Check(counts.characters[ALT4].items[ITEM_A].bags == nil, target .. ": (fixture) Alt4 bags unknown")
    warms = 0

    -- Recipient fully satisfied -> no holder rows.
    local satisfied = O:Evaluate({ trigger = "login", context = { characterID = GUID }, interests = { { id = HOLDERS } },
        needs = { { id = "need:done", targetType = "item", objectID = ITEM_A, scope = { mode = "character", characterID = ALT3 }, conditions = { count = 2 } } } })
    Check(#satisfied.opportunities == 0, target .. ": satisfied need yields nothing")

    -- Bank-for-need: only with the bank open.
    Check(#ByInterest(hubO:Collect(), BANK) == 0, target .. ": no bank row while the bank is closed")
    before = O.stats.evaluate
    hubAddon.Context:OnEvent("BANKFRAME_OPENED"); hub.run(1)
    Check(O.stats.evaluate == before + 1, target .. ": bank trigger evaluates Vault")
    local bank = ByInterest(hubO:Collect(), BANK)
    Check(#bank == 1 and bank[1].kind == "collect" and bank[1].priority == 1 and bank[1].scope == "here" and bank[1].step == 4,
        target .. ": bank-for-need -> collect, priority 1, scope here, step 4")
    Check(bank[1].needID == needB.id and bank[1].forWhom[1] == ALT2 and bank[1].title == L("OPP.COLLECT_BANK_TITLE", vault:T("OPP.ITEM_FALLBACK", ITEM_B), 3)
        or bank[1].title:find("×3", 1, true), target .. ": withdraw amount capped by the need")
    local dupe = 0
    for _, opportunity in ipairs(hubO:Collect()) do
        if opportunity.interestID == HOLDERS and opportunity.needID == needB.id and opportunity.who[1] == GUID then dupe = dupe + 1 end
    end
    Check(dupe == 0, target .. ": bank-only holding of the current character is not repeated as a holder row")
    hubAddon.Context:OnEvent("BANKFRAME_CLOSED"); hub.run(1)
    Check(#ByInterest(hubO:Collect(), BANK) == 0, target .. ": bank row gone after closing")

    -- Bag-full-with-needed: 1 free general slot (profession bag ignored).
    local full = ByInterest(hubO:Collect(), BAG_FULL)
    Check(#full == 1 and full[1].priority == 1 and full[1].scope == "character" and full[1].baseKey == "YiboVault:bag-full",
        target .. ": bag-full row, priority 1, scope character")
    local itemSet = {}
    for _, id in ipairs(full[1].items) do itemSet[id] = true end
    Check(itemSet[ITEM_A] and itemSet[ITEM_C] and not itemSet[ITEM_B], target .. ": lists needed items in the bags only")
    before = O.stats.evaluate
    store.byCharacter[GUID].coverage.bags["0"].capacity.freeSlots = 6
    Move(); bagIDs = { ITEM_A, ITEM_C }
    hubAddon.Context:Queue("bags"); hub.run(1)
    Check(O.stats.evaluate == before + 1, target .. ": bags trigger evaluates Vault")
    Check(#ByInterest(hubO:Collect(), BAG_FULL) == 0, target .. ": bag-full row gone once slots are free")
    local roomy = O:Evaluate({ trigger = "bags", context = { characterID = GUID }, interests = { { id = BAG_FULL } },
        needs = { { id = "n", targetType = "item", objectID = ITEM_A, scope = { mode = "character", characterID = ALT3 }, conditions = { count = 1 } } } })
    Check(#roomy.opportunities == 0, target .. ": enough free slots -> no row")
    store.byCharacter[GUID].coverage.bags["0"].capacity.freeSlots = nil
    local unknownSlots = O:Evaluate({ trigger = "bags", context = { characterID = GUID }, interests = { { id = BAG_FULL } },
        needs = { { id = "n", targetType = "item", objectID = ITEM_A, scope = { mode = "character", characterID = ALT3 }, conditions = { count = 1 } } } })
    Check(#unknownSlots.opportunities == 0, target .. ": unknown free slots are not 'full'")
    store.byCharacter[GUID].coverage.bags["0"].capacity.freeSlots = 1

    -- Zone does not wake Vault.
    before = O.stats.evaluate
    Move(); hubAddon.Context:Queue("zone"); hub.run(2)
    Check(O.stats.evaluate == before, target .. ": zone trigger does not call Vault")

    Check(reads == 0, target .. ": Evaluate performed no client container reads")
    goals.Evaluate = evaluateTarget
    Check(not inTarget and targetQueries == 1, target .. ": automatic target assessment used one inventory query")
    Check(queries == 0, target .. ": opportunity Evaluate never ran a full Items:Query")
    Check(warms == 0, target .. ": Evaluate never rebuilt the counts index")
    env.C_Container, vault.Items.Query, vault.Items.WarmPersonalCountsIndex = container, query, warm

    -- Guild cache rebuilt only on guild-bank changes.
    local cache = O.guildCache
    O:Evaluate({ trigger = "bags", context = { characterID = GUID }, interests = { { id = HOLDERS } }, needs = {} })
    Check(O.guildCache == cache, target .. ": guild counts cache reused")
    vault.Items.Events:Fire("VAULT_ITEMS_CHANGED", { source = "guild-bank", changedItemIDs = {} })
    Check(O.guildCache == nil, target .. ": guild-bank change drops the guild cache")

    -- Route through TaskHub: another source provides buy / craft for need A.
    -- The 3-row cap is per interest across all needs, so the other needs are
    -- paused to give need A the whole Vault segment.
    Needs:Pause(needB.id); Needs:Pause(needC.id); hub.run(1)
    H.Owner(core, "RouteCraft")
    local craft = H.Provider(hub, "RouteCraft", "RouteCraft:opps", { triggers = { "login" }, needs = true,
        types = { { id = "RouteCraft:steps", title = "Steps", defaultEnabled = true } },
        produce = function(request)
            local list = {}
            for _, need in ipairs(request.needs) do
                if need.objectID == ITEM_A then
                    list[#list + 1] = { id = "craft:" .. need.id, title = "Craft", kind = "craft", needID = need.id, scope = "account", itemID = ITEM_A }
                    list[#list + 1] = { id = "buy:" .. need.id, title = "Buy", kind = "buy", needID = need.id, scope = "account", itemID = 9000 }
                end
            end
            return list
        end })
    craft.register(); hub.run(1)
    hubAddon.Context:Queue("refresh", { all = true }); hub.run(1)
    local route = hubAddon.Routes:Build(needA.id)
    local kinds = {}
    for index, step in ipairs(route.steps) do kinds[index] = step.kind end
    local text = table.concat(kinds, ",")
    Check(text:match("^buy,craft,") and text:find("collect", 1, true) and text:match("send$"), target .. ": route buy -> craft -> collect -> send (" .. text .. ")")
    local lastCollect, firstSend
    for index, step in ipairs(route.steps) do
        if step.kind == "collect" then lastCollect = index end
        if step.kind == "send" and not firstSend then firstSend = index end
    end
    Check(lastCollect < firstSend and route.steps[lastCollect].step == 4 and route.steps[firstSend].step == 5,
        target .. ": Vault collect (step 4) before send (step 5)")

    -- Activate opens the Vault page searching the item.
    local opened = hubO:Activate(here.id, "openSource")
    Check(opened == true, target .. ": Activate handled by Vault")
    Check(core.AccountView.activePageID == vault.AccountPage.ID, target .. ": Vault page shown")
    local page = vault.StoragePage and vault.StoragePage.page or vault.AccountPage.host
    Check(page and page.search:GetText() == tostring(ITEM_A), target .. ": page search set to the item")
    local _, code = O:Activate({ opportunityID = "missing" })
    Check(code == "not-found", target .. ": unknown opportunity not activated")

    -- Version gate: below API16 or without business-providers the provider
    -- is not registered and Vault keeps running.
    core.Contracts:Unregister("YiboVault", O.ref)
    O.ref = nil
    local api = core.API_VERSION
    core.API_VERSION = 15
    Check(O:Initialize() == false and O.ref == nil and O.unavailable == "core-api", target .. ": Core API15 -> no provider")
    core.API_VERSION = api
    local hasCapability = core.HasCapability
    core.HasCapability = function(self, name, version)
        if name == "business-providers" then return false end
        return hasCapability(self, name, version)
    end
    Check(O:Initialize() == false and O.ref == nil, target .. ": missing business-providers:1 -> no provider")
    core.HasCapability = hasCapability
    Check(vault.initialized and vault.Items:Query({}) ~= nil, target .. ": Vault keeps working without the provider")
    Check(O:Initialize() == true and O.ref ~= nil, target .. ": registers again once Core qualifies")
end

C.Done()
