-- BossTargetsSpec (TaskHub 1.0, Mists only): `task.boss-targets` v1 is a
-- read-only projection of boss needs (providerID YiboAltoBoss:targets,
-- targetType "boss") for YiboAltoBoss/Mists/PlannedTargets.lua. The result
-- is checked with the same shape rules PlannedTargets:Configuration applies.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/BossTargetsSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("BossTargetsSpec")
local Check = C.Check

-- PlannedTargets:Configuration acceptance rules (YiboAltoBoss/Mists/PlannedTargets.lua).
local function AcceptedByAltoBoss(value, ids)
    if type(value) ~= "table" or type(value.targets) ~= "table" or type(value.sourceEpoch) ~= "string"
        or type(value.revision) ~= "number" or type(value.autoDisplay) ~= "boolean" then return false end
    for _, id in ipairs(ids) do
        if type(value.targets[id]) ~= "table" then return false end
        for _, target in ipairs(value.targets[id]) do
            if type(target) ~= "table" or type(target.id) ~= "string" or type(target.catalogID) ~= "string"
                or type(target.title) ~= "string" or type(target.active) ~= "boolean" or type(target.encounterIDs) ~= "table"
                or not ({ world = true, holiday = true, instance = true, custom = true })[target.kind]
                or not ({ all = true, boss = true })[target.scope]
                or (target.kind == "instance" and type(target.difficultyID) ~= "number") then return false end
        end
    end
    return true
end

local hub = H.Boot("Mists")
local core, addon = hub.core, hub.addon
local Needs = addon.Needs
local service = core.Contracts:Resolve("task.boss-targets", { major = 1 })
Check(service and service.providerID == "YiboTaskHub:boss-targets", "Mists registers task.boss-targets v1")
H.Owner(core, "YiboAltoBoss")

-- Empty: every requested character has an empty list.
local value = core.Contracts:Call("YiboAltoBoss", service, "Query", { scope = { characterIDs = { "A", "B", "A" } } })
Check(AcceptedByAltoBoss(value, { "A", "B" }) and #value.targets.A == 0 and #value.characterIDs == 2, "empty projection accepted, ids deduped")
Check(core.Contracts:Call("YiboAltoBoss", service, "Query", { scope = { characterIDs = { [2] = "A" } } }) == nil, "sparse scope rejected")
Check(core.Contracts:Call("YiboAltoBoss", service, "Query", {}) == nil, "scope required")

-- AltoBoss-style action.targets source for boss needs.
core.Contracts:Register("YiboAltoBoss", { name = "action.targets", kind = "provider", providerID = "YiboAltoBoss:targets",
    version = { major = 1, minor = 1 }, methods = {
        Normalize = function(r)
            local intent = r.intent
            local raw = intent.conditions or {}
            if raw.kind == "instance" and type(raw.difficultyID) ~= "number" then return { needsConfiguration = true, fields = {} } end
            local clean = { providerID = "YiboAltoBoss:targets", objectID = raw.catalogID, targetType = "boss",
                scope = { mode = "character", characterID = intent.scope.characterID }, repeatPolicy = intent.repeatPolicy or "recurring",
                conditions = { catalogID = raw.catalogID, kind = raw.kind, scope = raw.scope or "all", difficultyID = raw.difficultyID,
                    encounterIDs = raw.encounterIDs or {}, title = raw.title } }
            return { intent = clean, title = raw.title, identity = "boss:" .. intent.scope.characterID .. ":" .. raw.catalogID .. ":" .. tostring(raw.difficultyID or 0) }
        end,
        Evaluate = function(r)
            local evaluations = {}
            for _, goal in ipairs(r.goals) do evaluations[goal.id] = { task = { state = "active", freshness = { state = "known" } } } end
            return { sourceEpoch = "alto", evaluations = evaluations }
        end } })
local changes = 0
core.Events:Register("BUSINESS_CONTRACT_CHANGED", "spec", function(_, d) if d.name == "task.boss-targets" then changes = changes + 1 end end)
local function Add(characterID, conditions)
    return Needs:Add({ providerID = "YiboAltoBoss:targets", objectID = conditions.catalogID, scope = { mode = "character", characterID = characterID },
        conditions = conditions })
end
local world = assert(Add("A", { catalogID = "world:sha", kind = "world", title = "Sha of Anger" }))
local raid = assert(Add("A", { catalogID = "raid:soo", kind = "instance", difficultyID = 14, scope = "boss", encounterIDs = { 1, 2 }, title = "Siege" }))
local other = assert(Add("B", { catalogID = "world:galleon", kind = "world", title = "Galleon" }))
Check(changes == 3, "each boss need change notifies AltoBoss")
Check(Add("A", { catalogID = "raid:hof", kind = "instance", title = "HoF" }).needsConfiguration, "incomplete boss need not stored")
Check(Add("A", { catalogID = "world:sha", kind = "world", title = "dup" }).existing, "duplicate boss need deduped")
-- Non-boss needs from other sources are not projected.
H.Owner(core, "Other")
H.Targets(hub, "Other", "Other:items")
Needs:Add({ providerID = "Other:items", objectID = 9, scope = { mode = "character", characterID = "A" } })

value = core.Contracts:Call("YiboAltoBoss", service, "Query", { scope = { characterIDs = { "A", "B", "C" } } })
Check(AcceptedByAltoBoss(value, { "A", "B", "C" }), "projection passes AltoBoss validation")
Check(#value.targets.A == 2 and #value.targets.B == 1 and #value.targets.C == 0, "per-character boss lists")
local byCatalog = {}
for _, target in ipairs(value.targets.A) do byCatalog[target.catalogID] = target end
Check(byCatalog["raid:soo"].difficultyID == 14 and byCatalog["raid:soo"].encounterIDs[2] == 2 and byCatalog["raid:soo"].scope == "boss",
    "instance conditions carried")
Check(byCatalog["world:sha"].id == world.id and byCatalog["world:sha"].active == true, "target id is the need id; active state")
Check(value.autoDisplay == true and value.sourceEpoch == hub.env.YiboTaskHubMistsDB.sourceEpoch, "autoDisplay setting and source epoch")

-- Pause -> inactive; remove -> gone; revision follows needs.
local revision = value.revision
Needs:Pause(raid.id)
value = core.Contracts:Call("YiboAltoBoss", service, "Query", { scope = { characterIDs = { "A" } } })
for _, target in ipairs(value.targets.A) do if target.id == raid.id then Check(target.active == false, "paused need is inactive") end end
Check(value.revision > revision, "revision advances")
Needs:Remove(other.id)
value = core.Contracts:Call("YiboAltoBoss", service, "Query", { scope = { characterIDs = { "B" } } })
Check(#value.targets.B == 0, "removed need disappears")
-- Results are copies.
value.targets.B[1] = { id = "x" }
Check(#core.Contracts:Call("YiboAltoBoss", service, "Query", { scope = { characterIDs = { "B" } } }).targets.B == 0, "projection copied")

-- Forever has no task.boss-targets.
local forever = H.Boot("Forever")
Check(forever.core.Contracts:Resolve("task.boss-targets", { major = 1 }) == nil and forever.addon.BossTargets == nil, "Forever has no boss projection")

C.Done()
