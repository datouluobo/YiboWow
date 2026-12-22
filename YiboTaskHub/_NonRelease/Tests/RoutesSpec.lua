-- RoutesSpec: suggested routes (redo plan §2.3, Common/Routes.lua).
-- Covers: steps chained from opportunities whose needID matches; ordering by
-- kind (buy -> learn -> craft -> collect -> send) then source `step`;
-- routes are recomputed on demand and never persisted (store unchanged,
-- finished steps disappear on the next call); shared materials between two
-- active needs ("与需求 X 共用"); paused needs have no route; the panel's
-- 需求 expansion and the hub row `detail` show the route; per-interest
-- display cap does not truncate a route.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/RoutesSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("RoutesSpec")
local Check = C.Check

local GUID = "Player-Hub-1"
local function Opp(id, extra)
    local value = { id = id, title = "T " .. id, interestID = "RouteSource:steps", kind = "info", scope = "account", priority = 2 }
    for k, v in pairs(extra or {}) do value[k] = v end
    return value
end
local function Ids(route)
    local ids = {}
    for index, step in ipairs(route.steps) do ids[index] = step.id end
    return table.concat(ids, ",")
end
local function Has(list, text)
    for _, line in ipairs(list or {}) do if type(line) == "string" and line:find(text, 1, true) then return true end end
    return false
end
local function Snapshot(value)
    -- Stable dump of the saved store (sorted keys) to prove nothing is written.
    if type(value) ~= "table" then return tostring(value) end
    local keys, parts = {}, {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do parts[#parts + 1] = tostring(key) .. "=" .. Snapshot(value[key]) end
    return "{" .. table.concat(parts, ",") .. "}"
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target, { guid = GUID })
    local core, addon, env = hub.core, hub.addon, hub.env
    local Routes, Needs, Panel, Feed = addon.Routes, addon.Needs, addon.HubPanel, addon.HubFeed
    local L = function(...) return addon:T(...) end
    Check(Routes and Routes.KIND_ORDER.buy < Routes.KIND_ORDER.learn and Routes.KIND_ORDER.learn < Routes.KIND_ORDER.craft
        and Routes.KIND_ORDER.craft < Routes.KIND_ORDER.collect and Routes.KIND_ORDER.collect < Routes.KIND_ORDER.send, target .. ": kind order")

    local db = core.Database:GetDB()
    db.characters.byID["Player-Alt-2"] = { id = "Player-Alt-2", name = "Shiny", realm = "ProbeRealm", class = "MAGE" }
    db.characters.byID["Player-Alt-3"] = { id = "Player-Alt-3", name = "Stormy", realm = "ProbeRealm", class = "WARRIOR" }
    if core.Characters.InvalidateAllCache then core.Characters:InvalidateAllCache() end

    H.Owner(core, "RouteSource")
    H.Targets(hub, "RouteSource", "RouteSource:items")
    local needA = Needs:Add({ providerID = "RouteSource:items", objectID = 5000, scope = { mode = "character", characterID = "Player-Alt-3" }, conditions = { count = 3 } })
    local needB = Needs:Add({ providerID = "RouteSource:items", objectID = 6000, scope = { mode = "character", characterID = GUID }, conditions = { count = 1 } })
    local needC = Needs:Add({ providerID = "RouteSource:items", objectID = 7000, scope = { mode = "character", characterID = GUID }, conditions = { count = 1 } })

    -- Segments arrive unordered and from one source; `step` orders within a kind.
    local state = { craftDone = false, pausedLeftover = true }
    local produce = function()
        local list = {
            Opp("a:send", { kind = "send", needID = needA.id, who = { "Player-Alt-2" }, forWhom = { "Player-Alt-3" }, itemID = 5000 }),
            Opp("a:collect", { kind = "collect", needID = needA.id, who = { "Player-Alt-2" }, itemID = 5000 }),
            Opp("a:buy-2", { kind = "buy", needID = needA.id, who = { "Player-Alt-2" }, step = 2, itemIDs = { 9001 } }),
            Opp("a:buy-1", { kind = "buy", needID = needA.id, who = { "Player-Alt-2" }, step = 1, itemID = 9000,
                scope = "here", where = { uiMapID = 1453, label = "Stormwind" } }),
            Opp("a:learn", { kind = "learn", needID = needA.id, who = { "Player-Alt-2" } }),
            Opp("b:buy", { kind = "buy", needID = needB.id, who = { GUID }, itemID = 9000 }),
            Opp("c:info", { kind = "do", needID = needC.id, who = { GUID } }),
            Opp("free", { kind = "buy" }),
        }
        if not state.craftDone then
            list[#list + 1] = Opp("a:craft", { kind = "craft", needID = needA.id, who = { "Player-Alt-2" }, itemIDs = { 9000, 9001 } })
        end
        return list
    end
    local source = H.Provider(hub, "RouteSource", "RouteSource:opps", { triggers = { "zone" }, needs = true,
        types = { { id = "RouteSource:steps", title = "Steps", defaultEnabled = true } }, produce = produce })
    source.register(); hub.run(1)
    addon.Context:Queue("refresh", { all = true }); hub.run(1)

    local saved = Snapshot(env[hub.sv])
    local routes = Routes:BuildAll()
    local a = routes[needA.id]
    Check(a and #a.steps == 6, target .. ": route chains every opportunity of the need (beyond the per-interest display cap)")
    Check(Ids(a) == "a:buy-1,a:buy-2,a:learn,a:craft,a:collect,a:send", target .. ": kind order, then source step")
    Check(a.steps[1].index == 1 and a.steps[6].index == 6 and a.steps[1].here == true, target .. ": numbered steps, here flag")
    Check(not routes.free and routes[needB.id] and #routes[needB.id].steps == 1, target .. ": only opportunities with a needID join routes")
    local snapshotCap = 0
    for _, list in pairs(addon.Opportunities:GetSnapshot().groups) do snapshotCap = snapshotCap + #list end
    Check(snapshotCap < 9, target .. ": (display snapshot is capped per interest)")

    -- Shared materials: item 9000 is used by need A (buy-1, craft) and need B.
    local shared = a.steps[1].shared
    Check(#shared == 1 and shared[1].needID == needB.id and shared[1].itemID == 9000, target .. ": shared step names the other need")
    Check(#a.steps[2].shared == 0 and #a.steps[3].shared == 0, target .. ": unshared steps not marked")
    Check(#a.steps[4].shared == 1 and a.shared[9000][1] == needB.id, target .. ": craft step consuming the item is marked")
    Check(#routes[needB.id].steps[1].shared == 1 and routes[needB.id].steps[1].shared[1].needID == needA.id, target .. ": marked on both needs")
    Check(Routes:StepText(a.steps[1]):find(L("ROUTE.SHARED", Needs:Get(needB.id).title), 1, true), target .. ": shared text")
    Check(Routes:StepText(a.steps[1]):find("Stormwind", 1, true) and Routes:StepText(a.steps[1]):find("Shiny", 1, true), target .. ": step text with who and where")
    Check(Routes:StepText(a.steps[1]):sub(1, 3) == "1. ", target .. ": step number")

    -- Not persisted; recomputed on demand.
    Check(Snapshot(env[hub.sv]) == saved, target .. ": building routes writes nothing to the saved store")
    Check(Routes.cache == nil and Routes.routes == nil, target .. ": no route cache kept on the module")
    state.craftDone = true
    source.notify(); hub.run(1)
    a = Routes:Build(needA.id)
    Check(Ids(a) == "a:buy-1,a:buy-2,a:learn,a:collect,a:send", target .. ": finished step disappears on the next build")
    Check(Snapshot(env[hub.sv]) == saved, target .. ": still nothing saved")

    -- Paused needs have no route and no longer share materials.
    Needs:Pause(needB.id)
    routes = Routes:BuildAll()
    Check(routes[needB.id] == nil and #routes[needA.id].steps[1].shared == 0, target .. ": paused need has no route and shares nothing")
    Check(Routes:Build("need:missing") == nil, target .. ": unknown need has no route")
    Needs:Resume(needB.id)

    -- Same need item referenced by two needs (objectID) marks shared too.
    local needD = Needs:Add({ providerID = "RouteSource:items", objectID = 5000, scope = { mode = "character", characterID = "Player-Alt-2" }, conditions = { count = 1 } })
    routes = Routes:BuildAll()
    Check(routes[needA.id].shared[5000] and routes[needA.id].shared[5000][1] == needD.id, target .. ": two needs for the same item share it")
    Check(#routes[needA.id].steps[#routes[needA.id].steps].shared >= 1, target .. ": send step of item 5000 marked shared")
    Needs:Remove(needD.id)

    -- Panel 需求 expansion shows the route.
    hub.run(1)
    Panel:LocateNeed(needA.id)
    local found = {}
    for _, row in ipairs(Panel.lastRows) do if row.id and row.id:find("^route:" .. needA.id) then found[#found + 1] = row.text end end
    Check(#found == 5 and found[1]:sub(1, 3) == "1. " and found[1]:find("T a:buy-1", 1, true), target .. ": panel lists the route steps in order")
    local hasTitle = false
    for _, row in ipairs(Panel.lastRows) do if row.text == L("ROUTE.TITLE", 5) then hasTitle = true end end
    Check(hasTitle, target .. ": panel route heading")
    Panel:LocateNeed(needC.id)
    local cRows = 0
    for _, row in ipairs(Panel.lastRows) do if row.id and row.id:find("^route:" .. needC.id) then cRows = cRows + 1 end end
    Check(cRows == 1, target .. ": single-step route shown")
    Panel:Close()

    -- Hub row detail: the row of a step shows the whole route, its step marked.
    local built = Feed:BuildRows(addon.Opportunities:GetSnapshot())
    local hereRow
    for _, row in ipairs(built.rows) do if row.id == "o:a:buy-1" then hereRow = row end end
    Check(hereRow and Has(hereRow.detail, L("ROUTE.TITLE", 5)), target .. ": hub row detail carries the route")
    Check(hereRow and Has(hereRow.detail, L("ROUTE.CURRENT", "")) and Has(hereRow.detail, "T a:learn"), target .. ": row's own step marked, other steps listed")
    Check(hereRow and #hereRow.detail <= Feed.DETAIL_LINES, target .. ": detail stays within the line limit")
end

C.Done()
