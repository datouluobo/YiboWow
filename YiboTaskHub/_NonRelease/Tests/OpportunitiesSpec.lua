-- OpportunitiesSpec: Context + Interests + Opportunities with fake
-- `action.opportunities` providers registered through the real Core
-- Contracts (redo plan §4, §8.1, §8.2, §8.3).
-- Performance counters:
--   * one bag change calls only providers declaring "bags";
--   * 20 bag events coalesce into <= 2 computations;
--   * a cache hit calls no provider;
--   * combat performs 0 computations and flushes once on regen;
--   * 5 ms budget overruns x3 downgrade a provider (slow flag).
-- Plus normalization, dedupe, cap 3 per interest with overflow, groups,
-- interest defaults/notify, and missing / late / unregister / error /
-- incompatible providers.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/OpportunitiesSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("OpportunitiesSpec")
local Check = C.Check

local function Opp(id, interestID, extra)
    local value = { id = id, title = "T " .. id, interestID = interestID, kind = "buy", scope = "character", priority = 2 }
    for k, v in pairs(extra or {}) do value[k] = v end
    return value
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target)
    local core, addon = hub.core, hub.addon
    local O, Ctx, I = addon.Opportunities, addon.Context, addon.Interests
    local bag = { 1, 2, 3 }
    local mapID = 1415
    Ctx:SetReaders({ bagItems = function() return bag end, uiMapID = function() return mapID end,
        interactionNPCID = function() return 5555 end, combat = function() return false end })
    H.Owner(core, "BagSource"); H.Owner(core, "ZoneSource"); H.Owner(core, "LoginSource")

    -- No providers: events compute nothing and raise nothing.
    hub.event("PLAYER_ENTERING_WORLD", true, false)
    hub.run(2)
    Check(O.stats.computations == 0 and O.stats.evaluateCalls == 0 and not Ctx.lastError, target .. ": no providers -> no computation")

    local bagProduce = function(request)
        local list = {}
        for _, interest in ipairs(request.interests) do
            list[#list + 1] = Opp("bag:" .. interest.id .. ":" .. #(request.context.changedItemIDs or {}), interest.id, { kind = "send", scope = "account", who = { "Alt-2" } })
        end
        return list
    end
    local bags = H.Provider(hub, "BagSource", "BagSource:opps", { triggers = { "bags", "mailbox" },
        types = { { id = "BagSource:needed", title = "Needed items", defaultEnabled = true, priority = 1 },
            { id = "BagSource:off", title = "Off by default", defaultEnabled = false } }, produce = bagProduce, needs = true })
    local zoneProduce = function(request)
        local list = {}
        for _, interest in ipairs(request.interests) do
            list[#list + 1] = Opp("zone:" .. tostring(request.context.uiMapID) .. ":" .. interest.id, interest.id,
                { scope = "here", where = { uiMapID = request.context.uiMapID, npcID = 5, x = 0.5, y = 0.5, label = "NPC", junk = {} } })
        end
        return list
    end
    local zone = H.Provider(hub, "ZoneSource", "ZoneSource:opps", { triggers = { "zone", "merchant" },
        types = { { id = "ZoneSource:vendors", title = "Vendors", defaultEnabled = true,
            params = { { id = "professions", default = { "tailoring" } } } } }, produce = zoneProduce })
    local login = H.Provider(hub, "LoginSource", "LoginSource:opps", { triggers = { "login" },
        types = { { id = "LoginSource:mail", title = "Mail", defaultEnabled = true, priority = 3 } },
        produce = function() return { Opp("mail:1", "LoginSource:mail", { kind = "collect" }) } end })
    local snapshots = {}
    local token = O:Subscribe(function(snapshot, reason) snapshots[#snapshots + 1] = { snapshot = snapshot, reason = reason } end)
    Check(token and O:Subscribe(1) == nil, target .. ": Subscribe validates")
    bags.register(); zone.register(); login.register()
    hub.run(1)
    Check(bags.describes == 1 and zone.describes == 1 and login.describes == 1, target .. ": catalog described once per registration")
    Check(#bags.calls == 1 and #zone.calls == 1 and #login.calls == 1, target .. ": late registration computes each provider once")
    Check(#bags.calls[1].interests == 1 and bags.calls[1].interests[1].id == "BagSource:needed", target .. ": only enabled interests are passed")
    Check(zone.calls[1].interests[1].params.professions[1] == "tailoring", target .. ": interest params default from provider")
    Check(#zone.calls[1].needs == 0 and type(bags.calls[1].needs) == "table", target .. ": needs only for providers that accept them")
    Check(#snapshots >= 1 and snapshots[#snapshots].snapshot.total == 3, target .. ": subscribers receive the snapshot")

    -- Interests defaults and notify modes.
    Check(I:GetNotify("BagSource:needed") == "both" and I:GetNotify("ZoneSource:vendors") == "hub" and I:GetNotify("LoginSource:mail") == "hub",
        target .. ": chat default only for priority 1")
    Check(I:IsEnabled("BagSource:needed") and not I:IsEnabled("BagSource:off"), target .. ": defaultEnabled honored")
    Check(I:SetNotify("LoginSource:mail", "chat") and I:GetNotify("LoginSource:mail") == "chat", target .. ": notify override")
    Check(I:SetNotify("LoginSource:mail", "loud") == nil, target .. ": invalid notify refused")
    Check(#I:List() == 4, target .. ": interest list from all providers")
    Check(hub.env[hub.sv].interests["LoginSource:mail"].notify == "chat", target .. ": interest settings persist")
    Check(I:SetParam("ZoneSource:vendors", "professions", { "alchemy" }) and I:GetParams("ZoneSource:vendors").professions[1] == "alchemy",
        target .. ": param override")

    O:ResetStats()
    local b0, z0, l0 = #bags.calls, #zone.calls, #login.calls
    -- Param change re-evaluated only that provider (via refresh).
    hub.run(1)
    Check(#zone.calls == z0 + 1 and #bags.calls == b0 and #login.calls == l0, target .. ": param change refreshes only its provider")
    Check(zone.calls[#zone.calls].interests[1].params.professions[1] == "alchemy", target .. ": new params passed")

    ---------------------------------------------------------------------------
    -- One bag change calls only bag providers.
    ---------------------------------------------------------------------------
    O:ResetStats()
    b0, z0, l0 = #bags.calls, #zone.calls, #login.calls
    bag = { 1, 2, 3, 4 }
    hub.event("BAG_UPDATE_DELAYED")
    hub.run(0.5)
    Check(#bags.calls == b0, target .. ": bag trigger waits for its 0.6s delay")
    hub.run(0.2)
    Check(#bags.calls == b0 + 1 and #zone.calls == z0 and #login.calls == l0, target .. ": one bag change calls only the bags provider")
    Check(O.stats.computations == 1 and O.stats.evaluateCalls == 1, target .. ": one computation, one Evaluate")
    local ctx = bags.calls[#bags.calls].context
    Check(ctx.changedItemIDs and #ctx.changedItemIDs == 1 and ctx.changedItemIDs[1] == 4, target .. ": changedItemIDs carries only the diff")
    Check(ctx.characterID == "Player-Hub-1" and ctx.uiMapID == 1415 and ctx.level == 5 and ctx.isResting == true and ctx.inInstance == false,
        target .. ": context fields from Core readers")
    hub.event("BAG_UPDATE_DELAYED")
    hub.run(1)
    Check(#bags.calls == b0 + 1, target .. ": unchanged bags do not compute")

    ---------------------------------------------------------------------------
    -- 20 bag events -> <= 2 computations.
    ---------------------------------------------------------------------------
    O:ResetStats()
    b0 = #bags.calls
    for index = 1, 20 do
        bag[#bag + 1] = 100 + index
        hub.event("BAG_UPDATE_DELAYED")
        hub.run(0.05)
    end
    hub.run(2)
    Check(O.stats.computations <= 2 and O.stats.computations >= 1, target .. ": 20 bag events -> " .. O.stats.computations .. " computations")
    Check(#bags.calls - b0 == O.stats.computations, target .. ": bag provider calls match computations")
    Check(#zone.calls == z0 and #login.calls == l0, target .. ": bag burst never wakes other providers")

    ---------------------------------------------------------------------------
    -- Cache hit: same zone context -> provider not called.
    ---------------------------------------------------------------------------
    O:ResetStats()
    z0 = #zone.calls
    hub.event("ZONE_CHANGED_NEW_AREA")
    hub.run(1)
    Check(#zone.calls == z0 and O.stats.evaluateCalls == 0 and O.stats.computations == 0, target .. ": cache hit calls no provider")
    mapID = 1519
    hub.event("ZONE_CHANGED_NEW_AREA")
    hub.run(0.4)
    Check(#zone.calls == z0 + 1 and zone.calls[#zone.calls].context.uiMapID == 1519, target .. ": new map recomputes")
    -- Same-zone throttle: second recompute >= 1s after the previous.
    Ctx.SAME_ZONE_INTERVAL = 1
    local dispatches = Ctx.dispatches
    hub.event("ZONE_CHANGED_NEW_AREA")
    hub.run(0.4)
    Check(Ctx.dispatches == dispatches, target .. ": same-zone recompute held under 1s")
    hub.run(1)
    Check(Ctx.dispatches == dispatches + 1, target .. ": same-zone recompute released after 1s")

    -- Merchant window: trigger + npc id, close clears.
    z0 = #zone.calls
    hub.event("MERCHANT_SHOW"); hub.run(0.3)
    Check(#zone.calls == z0 + 1 and zone.calls[#zone.calls].context.merchantNPCID == 5555 and zone.calls[#zone.calls].trigger == "merchant",
        target .. ": merchant trigger carries merchantNPCID")
    hub.event("MERCHANT_CLOSED"); hub.run(0.3)
    Check(zone.calls[#zone.calls].context.merchantNPCID == nil, target .. ": merchant close clears the npc")
    -- Mailbox trigger reaches the bag provider (declared "mailbox").
    b0 = #bags.calls
    hub.event("MAIL_SHOW"); hub.run(0.3)
    Check(#bags.calls == b0 + 1 and bags.calls[#bags.calls].context.mailboxOpen == true, target .. ": mailbox trigger")
    hub.event("MAIL_CLOSED"); hub.run(0.3)

    ---------------------------------------------------------------------------
    -- Combat: 0 computations; flush on regen.
    ---------------------------------------------------------------------------
    O:ResetStats()
    b0, z0 = #bags.calls, #zone.calls
    hub.event("PLAYER_REGEN_DISABLED")
    for index = 1, 5 do bag[#bag + 1] = 500 + index; hub.event("BAG_UPDATE_DELAYED"); hub.run(0.3) end
    mapID = 1637
    hub.event("ZONE_CHANGED_NEW_AREA")
    O:Run("bags", Ctx:Build("bags"), {})
    hub.run(10)
    Check(O.stats.computations == 0 and #bags.calls == b0 and #zone.calls == z0, target .. ": combat performs 0 computations")
    Check(Ctx.pending.bags and Ctx.pending.zone, target .. ": combat keeps triggers dirty")
    hub.event("PLAYER_REGEN_ENABLED")
    Check(O.stats.computations == 0, target .. ": regen event itself does not compute synchronously")
    hub.run(0)
    Check(#bags.calls == b0 + 1 and #zone.calls == z0 + 1, target .. ": one flush per dirty trigger after combat")
    Check(O.stats.computations == 2 and not Ctx.pending.bags, target .. ": combat flush done")

    ---------------------------------------------------------------------------
    -- Budget: 3 overruns -> slow flag and reduced frequency.
    ---------------------------------------------------------------------------
    bags.spec.cost = 8
    for index = 1, 3 do bag[#bag + 1] = 900 + index; hub.event("BAG_UPDATE_DELAYED"); hub.run(1) end
    local status
    for _, row in ipairs(O:GetProviderStatus()) do if row.providerID == "BagSource:opps" then status = row end end
    Check(status.slow == true and status.lastMs == 8, target .. ": three 8ms evaluations mark the provider slow")
    Check(O.lastDiagnostic and O.lastDiagnostic.providerID == "BagSource:opps", target .. ": slow diagnostic recorded")
    b0 = #bags.calls
    for index = 1, 4 do bag[#bag + 1] = 950 + index; hub.event("BAG_UPDATE_DELAYED"); hub.run(1) end
    Check(#bags.calls == b0, target .. ": slow provider skipped inside its interval")
    bags.spec.cost = 0
    hub.run(O.SLOW_INTERVAL)
    Check(#bags.calls == b0 + 1, target .. ": slow provider evaluated once after the interval")
    for index = 1, 2 do
        bag[#bag + 1] = 970 + index; hub.event("BAG_UPDATE_DELAYED"); hub.run(O.SLOW_INTERVAL + 1)
    end
    for _, row in ipairs(O:GetProviderStatus()) do if row.providerID == "BagSource:opps" then status = row end end
    Check(not status.slow and #bags.calls == b0 + 3, target .. ": three in-budget runs clear the slow flag")
    local zoneStatus
    for _, row in ipairs(O:GetProviderStatus()) do if row.providerID == "ZoneSource:opps" then zoneStatus = row end end
    Check(not zoneStatus.slow, target .. ": other providers unaffected")
    -- Two overruns then a fast call reset the streak.
    zone.spec.cost = 9
    mapID = 2001; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    mapID = 2002; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    zone.spec.cost = 1
    mapID = 2003; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    zone.spec.cost = 9
    mapID = 2004; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    for _, row in ipairs(O:GetProviderStatus()) do if row.providerID == "ZoneSource:opps" then zoneStatus = row end end
    Check(not zoneStatus.slow, target .. ": overrun streak must be consecutive")
    zone.spec.cost = 0

    ---------------------------------------------------------------------------
    -- Dedupe, cap 3 per interest, groups, normalization.
    ---------------------------------------------------------------------------
    H.Owner(core, "BulkSource")
    local bulk = H.Provider(hub, "BulkSource", "BulkSource:opps", { triggers = { "levelUp" },
        types = { { id = "BulkSource:a", title = "A", defaultEnabled = true }, { id = "BulkSource:b", title = "B", defaultEnabled = true } },
        produce = function()
            return {
                Opp("a1", "BulkSource:a", { priority = 3, scope = "here" }),
                Opp("a2", "BulkSource:a", { priority = 1, scope = "here" }),
                Opp("a3", "BulkSource:a", { priority = 2, scope = "character" }),
                Opp("a4", "BulkSource:a", { priority = 2, scope = "account", who = { "Alt-2", "Alt-3" } }),
                Opp("a5", "BulkSource:a", { priority = 3, scope = "account", who = { "Alt-2" } }),
                Opp("a2", "BulkSource:a", { priority = 1, scope = "here", title = "duplicate" }),
                Opp("b1", "BulkSource:b", { kind = "dance", scope = "weird", detail = { "1", "2", "3", "4", "5", "6", "7", 8 } }),
                Opp("b2", "Unknown:interest"),
                { id = "", title = "no id", interestID = "BulkSource:b" },
                Opp("b3", "BulkSource:b", { expiresAt = hub.server - 1 }),
                "garbage",
            }
        end })
    bulk.register(); hub.run(1)
    hub.event("PLAYER_LEVEL_UP", 6); hub.run(1)
    local snapshot = O:GetSnapshot()
    local ids = {}
    for group, list in pairs(snapshot.groups) do for _, o in ipairs(list) do ids[o.id] = group end end
    Check(ids.a2 == "here" and ids.a3 == "current" and ids.a4 == "others", target .. ": groups here / current / others")
    Check(ids.a1 == nil and ids.a5 == nil and snapshot.overflow["BulkSource:a"] == 2, target .. ": cap 3 per interest, rest overflow")
    Check(snapshot.duplicates >= 1, target .. ": duplicate id dropped")
    for index = 2, #snapshot.groups.here do
        Check(snapshot.groups.here[index - 1].priority <= snapshot.groups.here[index].priority, target .. ": group sorted by priority")
    end
    local b1
    for _, o in ipairs(snapshot.groups.current) do if o.id == "b1" then b1 = o end end
    Check(b1 and b1.kind == "info" and b1.scope == "character" and #b1.detail == 6, target .. ": kind/scope/detail normalized")
    Check(ids.b2 == nil and ids.b3 == nil and ids[""] == nil, target .. ": unknown interest, missing id, expired dropped")
    Check(bulk.calls[#bulk.calls].context.level == 6, target .. ": level from PLAYER_LEVEL_UP payload")
    Check(snapshot.othersByCharacter["Alt-2"] and snapshot.attentionCount >= 1, target .. ": others summarized per character, attention counted")
    local zoneOpp
    for _, o in ipairs(snapshot.groups.here) do if o.providerID == "ZoneSource:opps" then zoneOpp = o end end
    Check(zoneOpp and zoneOpp.where.label == "NPC" and zoneOpp.where.junk == nil, target .. ": where sanitized")
    -- Cross-provider dedupe by id.
    H.Owner(core, "Twin")
    local twin = H.Provider(hub, "Twin", "Twin:opps", { triggers = { "levelUp" }, types = { { id = "Twin:a", title = "Twin", defaultEnabled = true } },
        produce = function() return { Opp("a3", "Twin:a", { priority = 1 }) } end })
    twin.register(); hub.run(1)
    snapshot = O:GetSnapshot()
    local count = 0
    for _, list in pairs(snapshot.groups) do for _, o in ipairs(list) do if o.id == "a3" then count = count + 1 end end end
    Check(count == 1, target .. ": same id from two providers shown once")
    twin.unregister(); hub.run(1)

    ---------------------------------------------------------------------------
    -- Interest disabled / enabled.
    ---------------------------------------------------------------------------
    local bulkCalls = #bulk.calls
    I:SetEnabled("BulkSource:a", false); hub.run(1)
    snapshot = O:GetSnapshot()
    for _, list in pairs(snapshot.groups) do for _, o in ipairs(list) do Check(o.interestID ~= "BulkSource:a", target .. ": disabled interest hidden") end end
    Check(#bulk.calls == bulkCalls, target .. ": disabling does not call the provider")
    I:SetEnabled("BulkSource:a", true); hub.run(1)
    Check(#bulk.calls == bulkCalls + 1 and #bulk.calls[#bulk.calls].interests == 1 and bulk.calls[#bulk.calls].interests[1].id == "BulkSource:a",
        target .. ": enabling recomputes only that interest")
    I:SetEnabled("BagSource:off", true); hub.run(1)
    Check(bags.calls[#bags.calls].interests[1].id == "BagSource:off" and #bags.calls[#bags.calls].interests == 1, target .. ": dirty unit only")

    ---------------------------------------------------------------------------
    -- Provider change notification: dirty units only.
    ---------------------------------------------------------------------------
    local z1 = #zone.calls
    zone.notify({ interestIDs = { "ZoneSource:vendors" } }); hub.run(1)
    Check(#zone.calls == z1 + 1 and zone.calls[#zone.calls].trigger == "refresh", target .. ": provider change refreshes")
    local l1 = #login.calls
    login.spec.types[2] = { id = "LoginSource:new", title = "New", defaultEnabled = true }
    login.notify({ catalog = true }); hub.run(1)
    Check(#login.calls == l1 + 1 and I:Get("LoginSource:new") ~= nil, target .. ": catalog change re-described")

    -- Needs change marks needs-accepting providers dirty.
    local b2 = #bags.calls
    addon.Needs:AddNote("x") -- notes never wake providers
    hub.run(1)
    Check(#bags.calls == b2, target .. ": notes do not trigger providers")
    H.Targets(hub, "BagSource", "BagSource:targets")
    addon.Needs:Add({ providerID = "BagSource:targets", objectID = 77, scope = { mode = "character", characterID = "Player-Hub-1" } })
    hub.run(1)
    Check(#bags.calls == b2 + 1 and #bags.calls[#bags.calls].needs == 1 and bags.calls[#bags.calls].needs[1].objectID == 77,
        target .. ": need change re-evaluates needs-accepting provider with the need")
    Check(#zone.calls == z1 + 1, target .. ": providers without needs not woken by needs")

    ---------------------------------------------------------------------------
    -- Errors, invalid results, unregister, incompatible major.
    ---------------------------------------------------------------------------
    local before = O:GetSnapshot()
    local beforeIDs = {}
    for _, list in pairs(before.groups) do for _, o in ipairs(list) do beforeIDs[o.id] = true end end
    zone.spec.throws = true
    mapID = 3001; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    for _, row in ipairs(O:GetProviderStatus()) do if row.providerID == "ZoneSource:opps" then zoneStatus = row end end
    Check(zoneStatus.error == "provider-error", target .. ": provider error isolated and recorded")
    local after = O:GetSnapshot()
    local zoneKept = false
    for _, list in pairs(after.groups) do for _, o in ipairs(list) do if o.providerID == "ZoneSource:opps" then zoneKept = true end end end
    Check(zoneKept, target .. ": previous results kept after an error")
    zone.spec.throws, zone.spec.bad = false, true
    mapID = 3002; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    for _, row in ipairs(O:GetProviderStatus()) do if row.providerID == "ZoneSource:opps" then zoneStatus = row end end
    Check(zoneStatus.error == "invalid-result", target .. ": malformed result isolated")
    zone.spec.bad = false
    mapID = 3003; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    for _, row in ipairs(O:GetProviderStatus()) do if row.providerID == "ZoneSource:opps" then zoneStatus = row end end
    Check(zoneStatus.error == nil, target .. ": provider recovers")
    local b3 = #bags.calls
    bag[#bag + 1] = 7777; hub.event("BAG_UPDATE_DELAYED"); hub.run(1)
    Check(#bags.calls == b3 + 1, target .. ": healthy provider unaffected by another's errors")

    local removedNote
    O:Subscribe(function(_, reason) if reason == "provider-removed" then removedNote = true end end)
    zone.unregister()
    snapshot = O:GetSnapshot()
    for _, list in pairs(snapshot.groups) do for _, o in ipairs(list) do Check(o.providerID ~= "ZoneSource:opps", target .. ": unregistered results removed") end end
    Check(removedNote and I:Get("ZoneSource:vendors") == nil, target .. ": unregister publishes and drops catalog")
    mapID = 4001; hub.event("ZONE_CHANGED_NEW_AREA"); hub.run(2)
    Check(#zone.calls > 0 and zone.calls[#zone.calls].context.uiMapID ~= 4001, target .. ": unregistered provider not called")
    zone.register(); hub.run(1)
    Check(zone.calls[#zone.calls].trigger == "refresh" and I:Get("ZoneSource:vendors") ~= nil, target .. ": re-registration rediscovered")

    H.Owner(core, "Future")
    local future = H.Provider(hub, "Future", "Future:opps", { major = 2, triggers = { "bags" }, types = { { id = "Future:x", title = "x", defaultEnabled = true } } })
    future.register(); hub.run(1)
    bag[#bag + 1] = 8888; hub.event("BAG_UPDATE_DELAYED"); hub.run(1)
    Check(#future.calls == 0 and future.describes == 0, target .. ": incompatible major never called")

    -- Activate forwards to the owner.
    local any = O:GetSnapshot().groups.others[1]
    Check(any and O:Activate(any.id, "mapPin") == true, target .. ": Activate forwarded")
    Check(O:Activate("nope", "x") == nil, target .. ": unknown opportunity")

    -- Idle: no timers left after work completes.
    hub.run(30)
    Check(#hub.timers == 0, target .. ": no pending timers when idle")
    O:Unsubscribe(token)
end

---------------------------------------------------------------------------
-- Resets: a saved boundary passed before login fires "reset" once with
-- resetKind; reload without a passed boundary does not.
---------------------------------------------------------------------------
for _, target in ipairs({ "Mists", "Forever" }) do
    local first = H.Boot(target)
    first.env.YiboTaskHub.Context:SetReaders({ bagItems = function() return {} end, combat = function() return false end })
    local loginAt = first.server
    first.event("PLAYER_ENTERING_WORLD", true, false); first.run(1)
    local saved = first.env[first.sv]
    Check(saved.resets.daily == loginAt + 3600 and saved.resets.weekly == loginAt + 3 * 86400,
        target .. ": daily/weekly boundaries recorded from the client timers")
    saved.resets.daily = first.server - 10
    saved.resets.weekly = first.server + 99999
    local hub = H.Boot(target, { saved = saved })
    H.Owner(hub.core, "Reset")
    local provider = H.Provider(hub, "Reset", "Reset:opps", { triggers = { "reset", "login" },
        types = { { id = "Reset:x", title = "x", defaultEnabled = true } }, produce = function() return {} end })
    provider.register(); hub.run(1)
    local before = #provider.calls
    hub.addon.Context:SetReaders({ bagItems = function() return {} end, combat = function() return false end })
    hub.event("PLAYER_ENTERING_WORLD", true, false); hub.run(1)
    local resets, logins = 0, 0
    for index = before + 1, #provider.calls do
        local call = provider.calls[index]
        if call.trigger == "reset" then resets = resets + 1; Check(call.context.resetKind == "daily", target .. ": resetKind daily") end
        if call.trigger == "login" then logins = logins + 1 end
    end
    Check(resets == 1, target .. ": passed daily boundary fires one reset trigger")
    Check(saved.resets.daily > hub.server, target .. ": boundary advanced from the client timer")
    hub.event("PLAYER_ENTERING_WORLD", false, false); hub.run(1)
    local count = 0
    for index = before + 1, #provider.calls do if provider.calls[index].trigger == "reset" then count = count + 1 end end
    Check(count == 1, target .. ": zoning does not re-fire reset")
end

C.Done()
