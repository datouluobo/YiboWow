-- Shared TaskHub spec boot. Loads the real Core target manifest
-- (_NonRelease/CoreRetailR2/Harness.lua) and then the real YiboTaskHub
-- target manifest into the same isolated environment, with an injected
-- clock, timer and profiler.
--
--   local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
--   local hub = H.Boot("Mists", { saved = ..., configure = function(env) end })
--   hub.env, hub.core, hub.addon, hub.event(...), hub.run(seconds), hub.clock
local BootCore = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local H = {}

function H.Checker(name)
    local state = { count = 0 }
    function state.Check(value, label)
        state.count = state.count + 1
        if not value then error(name .. " failed: " .. tostring(label), 2) end
    end
    function state.Done() print(name .. ": " .. state.count .. " checks passed") end
    return state
end

-- options: saved (table for target store), legacy (YiboTaskHubDB value),
-- configure(env) before TaskHub loads, skipLoaded (do not fire ADDON_LOADED),
-- projectID override (wrong client), coreAPI (fake lower API).
function H.Boot(target, options)
    options = options or {}
    local env, core, event, flush, load = BootCore(target, nil, options.coreProjectID)
    env.TEST_GUID = options.guid or "Player-Hub-1"
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); flush()
    assert(core:IsInitialized(), target .. ": Core ready")
    local hub = { env = env, core = core, flush = flush, load = load, timers = {}, now = 1000, server = 1792339474, cpu = 0 }
    hub.sv = target == "Forever" and "YiboTaskHubForeverDB" or "YiboTaskHubMistsDB"
    env.WOW_PROJECT_MISTS_CLASSIC = 19
    if options.projectID then env.WOW_PROJECT_ID = options.projectID end
    env.YiboTaskHubDB = options.legacy
    env[hub.sv] = options.saved
    env.GetQuestResetTime = function() return 3600 end
    env.C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 86400 * 3 end }
    env.IsInInstance = function() return false end
    env.IsResting = function() return true end
    if options.configure then options.configure(env, core) end
    -- Raw Core events go through the native frame path, like the client.
    function hub.event(name, ...)
        local args = { ... }
        for _, frame in ipairs(env.TEST_FRAMES) do
            if frame.events and frame.events[name] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, name, unpack(args)) end
        end
    end
    hub.coreFrames = #env.TEST_FRAMES
    local manifest = "YiboTaskHub/YiboTaskHub_" .. target .. ".toc"
    hub.loaded = {}
    for line in io.lines(manifest) do
        line = line:gsub("\r", "")
        local version = line:match("^## Version:%s*(%S+)")
        if version then hub.tocVersion = version end
        local saved = line:match("^## SavedVariables:%s*(.-)%s*$")
        if saved then hub.tocSaved = saved end
        if line:match("%.lua$") then
            local path = "YiboTaskHub/" .. line:gsub("\\", "/")
            hub.loaded[#hub.loaded + 1] = path
            local chunk = assert(loadfile(path)); setfenv(chunk, env); chunk("YiboTaskHub", {})
        end
    end
    local addon = env.YiboTaskHub
    hub.addon = addon
    addon:SetClock({
        time = function() return hub.now end,
        server = function() return hub.server end,
        after = function(delay, callback) hub.timers[#hub.timers + 1] = { at = hub.now + (delay or 0), callback = callback } end,
        profile = function() return hub.cpu end,
    })
    -- run(seconds): advance the clock, firing due timers in time order.
    function hub.run(seconds)
        local target = hub.now + (seconds or 0)
        while true do
            local index, best
            for i, timer in ipairs(hub.timers) do
                if timer.at <= target and (not best or timer.at < best.at) then index, best = i, timer end
            end
            if not best then break end
            table.remove(hub.timers, index)
            if best.at > hub.now then hub.server = hub.server + (best.at - hub.now); hub.now = best.at end
            best.callback()
        end
        hub.server = hub.server + (target - hub.now)
        hub.now = target
    end
    if not options.skipLoaded then hub.event("ADDON_LOADED", "YiboTaskHub") end
    return hub
end

-- Registers a fake owner addon with Core.
function H.Owner(core, name)
    assert(core:RegisterAddon(name, { requiredAPI = 16 }))
end

-- Fake `action.opportunities` provider. spec: { triggers, types, needs?,
-- produce(request) -> list, cost (ms per Evaluate), throws }.
function H.Provider(hub, owner, providerID, spec)
    local core = hub.core
    local fake = { calls = {}, describes = 0, spec = spec, activations = {} }
    local methods = {
        GetInterestTypes = function() fake.describes = fake.describes + 1; return { types = spec.types } end,
        GetTriggers = function() return { triggers = spec.triggers, needs = spec.needs } end,
        Evaluate = function(request)
            fake.calls[#fake.calls + 1] = request
            hub.cpu = hub.cpu + (spec.cost or 0)
            if spec.throws then error("provider boom") end
            if spec.bad then return "nope" end
            return { opportunities = spec.produce and spec.produce(request) or {}, complete = true }
        end,
        Activate = function(request) fake.activations[#fake.activations + 1] = request; return true end,
    }
    function fake.register()
        fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "action.opportunities", providerID = providerID,
            version = { major = spec.major or 1, minor = 0 }, methods = methods }))
        return fake.ref
    end
    function fake.unregister() return core.Contracts:Unregister(owner, fake.ref) end
    function fake.notify(change) return core.Contracts:NotifyChanged(owner, fake.ref, change or {}) end
    return fake
end

-- Fake `action.targets` provider (Normalize + Evaluate) for item needs.
-- Missing count -> needsConfiguration; identity per object+character.
function H.Targets(hub, owner, providerID, options)
    options = options or {}
    local core = hub.core
    local fake = { evaluates = 0, normalizes = 0, completed = {} }
    local methods = {
        GetEntry = function() return { title = owner, pageID = "x" } end,
        Normalize = function(request)
            fake.normalizes = fake.normalizes + 1
            fake.restarts = fake.restarts or {}
            fake.restarts[#fake.restarts + 1] = request.restart == true
            local intent = request.intent
            if type(intent.objectID) ~= "number" then return nil, "invalid-object" end
            local conditions = intent.conditions or {}
            if conditions.missing then return { needsConfiguration = true, fields = { "count" } } end
            local scope = intent.scope or {}
            if scope.mode ~= "account" and type(scope.characterID) ~= "string" then return { needsConfiguration = true, fields = { "character" } } end
            local clean = { providerID = providerID, objectID = intent.objectID, targetType = "item",
                scope = scope.mode == "account" and { mode = "account", characterIDs = scope.characterIDs or {} } or { mode = "character", characterID = scope.characterID },
                conditions = { count = tonumber(conditions.count) or 1 }, repeatPolicy = options.repeatPolicy or "once" }
            local identity = options.noIdentity and nil
                or (providerID .. ":" .. intent.objectID .. ":" .. tostring(clean.scope.characterID or "account"))
            return { intent = clean, identity = identity, title = "Item " .. intent.objectID }
        end,
        Evaluate = function(request)
            fake.evaluates = fake.evaluates + 1
            local evaluations = {}
            for _, goal in ipairs(request.goals) do
                local done = fake.completed[goal.intent.objectID]
                evaluations[goal.id] = { task = { title = goal.title, state = done and "completed" or "active",
                    freshness = { state = "known" }, temporal = { kind = "persistent" } } }
            end
            if options.onEvaluate then options.onEvaluate(request.goals, evaluations) end
            return { sourceEpoch = owner .. ":epoch", revision = 1, evaluations = evaluations }
        end,
    }
    fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "action.targets", providerID = providerID,
        version = { major = 1, minor = 1 }, methods = methods }))
    function fake.unregister() return core.Contracts:Unregister(owner, fake.ref) end
    return fake
end

return H
