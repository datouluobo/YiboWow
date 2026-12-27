-- Run from the workspace root. Only the injected clock drives evaluation.
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("NeedsScheduleSpec")
local OWNER, A, B = "FixtureSource", "FixtureSource:a", "FixtureSource:b"
local function Intent(providerID, id)
    return { providerID = providerID, objectID = id, scope = { mode = "character", characterID = "Player-Hub-1" } }
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local function Check(value, label) C.Check(value, target .. ": " .. label) end
    local hub = H.Boot(target)
    local core, needs = hub.core, hub.addon.Needs
    H.Owner(core, OWNER)
    local function Change(source) assert(core.Contracts:NotifyChanged(OWNER, source.ref, {})) end
    local a, b, hook, nested
    a = H.Targets(hub, OWNER, A, { onEvaluate = function(goals, results)
        Change(a)
        nested = needs:Evaluate() -- reentrant probe, not a scheduling step
        if hook then hook(goals, results) end
    end })
    b = H.Targets(hub, OWNER, B, { repeatPolicy = "recurring" })
    hub.run(1)
    local first = assert(needs:Add(Intent(A, 1))).id
    local second = assert(needs:Add(Intent(A, 2))).id
    local other = assert(needs:Add(Intent(B, 3))).id
    b.completed[3] = true
    for i = 1, 50 do Change(a) end
    Check(a.evaluates == 0 and not needs:GetEvaluation(first), "add and burst deferred")
    hub.run(3)
    Check(nested == 0 and a.evaluates == 1 and b.evaluates == 1, "one batch per source, no recursive evaluation")
    Check(needs:GetEvaluation(second).task.state == "active" and needs:Get(other).state == "active", "active and recurring retained")
    local completions = 0
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", "spec", function(_, descriptor, change)
        if descriptor.name == "action.demands" and change.reason == "need-completed" then
            completions = completions + 1
            Change(a)
        end
    end)
    a.completed[1], a.completed[2] = true, true
    hook = function(_, results)
        results[first].task.freshness.validUntil = hub.server
        results[second].invalid = true
    end
    for i = 1, 50 do Change(a) end
    hub.run(1)
    Check(a.evaluates == 2 and b.evaluates == 1 and completions == 0, "expired and invalid rejected, unrelated source cached")
    hook = function(_, results)
        results[first].task.freshness.validUntil = hub.server + 1
        results[second].task.freshness.state = "partial"
    end
    Change(a); hub.run(5)
    Check(needs:Get(first).state == "completed" and needs:Get(second).state == "active", "only known unexpired once evidence completes")
    Check(completions == 1 and a.evaluates == 3 and b.evaluates == 1, "completion echo does not re-evaluate siblings")
    hook = function() needs:Pause(second) end
    Change(a); hub.run(1)
    Check(needs:Get(second).state == "paused" and not needs:GetEvaluation(second), "pause in callback discards stale completion")
    Change(a); hub.run(1)
    Check(a.evaluates == 4, "paused and completed excluded")
    hook, a.completed[2] = nil, nil
    assert(needs:Resume(second)); hub.run(1)
    Check(a.evaluates == 5 and needs:GetEvaluation(second).task.state == "active", "resume schedules")
    a.unregister(); hub.run(1)
    Check(needs:GetEvaluation(second).unavailable and needs:Get(second).state == "active", "unregister replaces stale result")
    a = H.Targets(hub, OWNER, A); hub.run(1)
    Check(a.evaluates == 1 and not needs:GetEvaluation(second).unavailable, "late registration recovers")
    assert(needs:Pause(other)); hub.run(1)
    Change(a); needs:Shutdown(); Change(a); hub.run(1)
    Check(a.evaluates == 1 and not needs:GetEvaluation(second) and not needs.pending, "shutdown drops pending and later events")
    local login = H.Boot(target, { saved = hub.env[hub.sv], skipLoaded = true })
    H.Owner(login.core, OWNER)
    local ready = H.Targets(login, OWNER, A)
    local paused = H.Targets(login, OWNER, B)
    ready.completed[2] = true
    login.event("ADDON_LOADED", "YiboTaskHub"); login.run(2)
    Check(ready.evaluates == 1 and paused.evaluates == 0, "login restores active needs with already registered providers")
    Check(login.addon.Needs:Get(second).state == "completed", "restored need completes automatically")
end
C.Done()
