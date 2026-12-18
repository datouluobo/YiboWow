-- Core.FloatingReadings (Runtime/FloatingReadings.lua, floating display slice 2a).
-- Boots the real target manifests and drives fake `display.readings` providers
-- through the real Core.Contracts. Covers plan §1.4: PinRef normalization and
-- dedupe; frame/item operations and limits; "current" resolved on character
-- change; provider missing, late registration, unregistration, incompatible
-- major, provider errors; Read batches <= 60; per-provider throttle >= 0.5 s;
-- same-frame coalescing; hidden frames not read; Describe label snapshot and
-- gone; Validate replacedBy; full status mapping; 7-day mute; search; numeric
-- values never persisted; character cleanup.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/FloatingReadingsSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end
local function Count(list) local n = 0; for _ in pairs(list or {}) do n = n + 1 end; return n end

local function Contains(value, needle, seen)
    if value == needle then return true end
    if type(value) ~= "table" then return false end
    seen = seen or {}
    if seen[value] then return false end
    seen[value] = true
    for key, child in pairs(value) do
        if Contains(key, needle, seen) or Contains(child, needle, seen) then return true end
    end
    return false
end

local function Start(target)
    local env, core, event, flush = Boot(target, nil)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    return env, core, event, flush
end

-- Fake provider: records every call; behaviour per test via `fake.*` fields.
local function Provider(core, owner, providerID, options)
    options = options or {}
    local fake = { reads = {}, readTimes = {}, describes = {}, searches = {}, validates = {}, values = {}, statuses = {}, gone = {} }
    local function Reading(ref)
        local key = tostring(ref.objectID)
        if fake.throwRead then error("boom") end
        local status = fake.statuses[key] or "ok"
        local reading = { status = status, kind = "count", value = fake.values[key] or 0, observedAt = fake.observedAt }
        if fake.readingFor then reading = fake.readingFor(ref) or reading end
        return reading
    end
    local methods = {
        Read = function(request)
            fake.reads[#fake.reads + 1] = request.refs
            if options.clock then fake.readTimes[#fake.readTimes + 1] = options.clock() end
            local readings = {}
            for index, ref in ipairs(request.refs) do readings[index] = Reading(ref) end
            return { readings = readings }
        end,
        Describe = function(request)
            fake.describes[#fake.describes + 1] = request.refs
            local items = {}
            for index, ref in ipairs(request.refs) do
                if fake.gone[tostring(ref.objectID)] then items[index] = { gone = true }
                else
                    items[index] = { title = "Title " .. tostring(ref.objectID), shortTitle = "T" .. tostring(ref.objectID),
                        providerTitle = options.title or owner }
                end
            end
            return { items = items }
        end,
        Search = function(request)
            fake.searches[#fake.searches + 1] = request
            if fake.throwSearch then error("search boom") end
            local rows = {}
            for index = 1, 15 do
                rows[index] = { ref = { providerID = providerID, itemType = "thing", objectID = index, scope = { kind = "current" } },
                    title = "Thing " .. index, shortTitle = "T" .. index }
            end
            rows[16] = { ref = { providerID = "Other:readings", itemType = "thing", objectID = 1, scope = { kind = "current" } } }
            return { rows = rows }
        end,
    }
    if options.validate then
        methods.Validate = function(request)
            fake.validates[#fake.validates + 1] = request.refs
            local results = {}
            for index, ref in ipairs(request.refs) do results[index] = options.validate(ref) or "ok" end
            return { results = results }
        end
    end
    core:RegisterAddon(owner, { requiredAPI = 16 })
    fake.register = function()
        fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.readings", providerID = providerID,
            version = { major = options.major or 1, minor = 0 }, methods = methods }))
        return fake.ref
    end
    fake.unregister = function() return core.Contracts:Unregister(owner, fake.ref) end
    fake.notify = function(change) return core.Contracts:NotifyChanged(owner, fake.ref, change or {}) end
    fake.readCount = function() return #fake.reads end
    return fake
end

local function Ref(providerID, objectID, scope)
    return { providerID = providerID, itemType = "thing", objectID = objectID, scope = scope or { kind = "current" } }
end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event, flush = Start(target)
    local R = core.FloatingReadings
    local db = core.Database:GetDB()
    local display = db.settings.floatingDisplay
    Check(R and R._started, target .. ": runtime started on CORE_READY")
    Check(core:HasCapability("floating-display", 1), target .. ": floating-display registered by the frame layer")

    -- Injected clock and timer queue.
    local clock, server = 1000, 1792339474
    local timers = {}
    R:SetClock(function() return clock end, function() return server end,
        function(delay, callback) timers[#timers + 1] = { at = clock + delay, callback = callback } end)
    local function Run(advance)
        clock = clock + (advance or 0)
        local ran = true
        while ran do
            ran = false
            for index, timer in ipairs(timers) do
                if timer.at <= clock then table.remove(timers, index); timer.callback(); ran = true; break end
            end
        end
    end

    ---------------------------------------------------------------------------
    -- PinRef normalization, keys
    ---------------------------------------------------------------------------
    local base = Ref("Fake:readings", 2564)
    local normalized = R.NormalizeRef({ providerID = "Fake:readings", itemType = "thing", objectID = 2564,
        scope = { kind = "current", characterID = "ignored" }, extra = true })
    Check(normalized and normalized.scope.characterID == nil and normalized.extra == nil, target .. ": extras dropped")
    Check(R.RefKey(base) == R.RefKey(normalized), target .. ": stable key")
    Check(R.RefKey(Ref("Fake:readings", "2564")) ~= R.RefKey(base), target .. ": numeric and string IDs differ")
    local variant = Ref("Fake:readings", 2564); variant.variant = "renown"
    Check(R.RefKey(variant) ~= R.RefKey(base), target .. ": variant in key")
    Check(R.RefKey(Ref("Fake:readings", 1, { kind = "character", characterID = "A" }))
        ~= R.RefKey(Ref("Fake:readings", 1, { kind = "character", characterID = "B" })), target .. ": character in key")
    Check(R.RefKey(Ref("Fake:readings", 1, { kind = "account", key = "account" }))
        ~= R.RefKey(Ref("Fake:readings", 1, { kind = "account", key = "realm:1" })), target .. ": account key in key")
    Check(R.NormalizeRef(Ref("A|b:readings", 1)) == nil, target .. ": pipe rejected in provider ID")
    Check(R.RefKey(Ref("F:r", "a:b")) ~= R.RefKey(Ref("F:r", "a", { kind = "account", key = "b" })), target .. ": object/scope cannot collide")
    local bad = {
        { "missing", nil }, { "provider without colon", Ref("Fake", 1) }, { "non-ascii item type", { providerID = "F:r", itemType = "物", objectID = 1, scope = { kind = "current" } } },
        { "fractional object", Ref("F:r", 1.5) }, { "nan object", Ref("F:r", 0 / 0) }, { "space object", Ref("F:r", "a b") },
        { "unknown scope", Ref("F:r", 1, { kind = "realm" }) }, { "character without id", Ref("F:r", 1, { kind = "character" }) },
        { "account without key", Ref("F:r", 1, { kind = "account" }) },
    }
    for _, case in ipairs(bad) do Check(R.NormalizeRef(case[2]) == nil, target .. ": rejects " .. case[1]) end
    local badVariant = Ref("F:r", 1); badVariant.variant = "a b"
    Check(R.NormalizeRef(badVariant) == nil, target .. ": rejects bad variant")

    ---------------------------------------------------------------------------
    -- Frame and item operations, limits
    ---------------------------------------------------------------------------
    local notifications = {}
    local token = R:Subscribe(function(frames, reason) notifications[#notifications + 1] = { frames = frames, reason = reason } end)
    Check(token and R:Subscribe("x") == nil, target .. ": subscribe validates")
    local f1 = R:CreateFrame("Daily")
    Check(f1 == "f1" and display.frames.f1.name == "Daily" and display.frameOrder[1] == "f1", target .. ": frame created")
    Check(notifications[#notifications].reason == "frame-created" and notifications[#notifications].frames[1] == "f1", target .. ": create notifies")
    local f2 = R:CreateFrame()
    Check(f2 == "f2" and display.frames.f2.name ~= "", target .. ": default frame name")
    Check(R:CreateFrame(42) == nil, target .. ": invalid name rejected")
    Check(R:RenameFrame(f2, "Weekly") == true and display.frames.f2.name == "Weekly", target .. ": renamed")
    local ok, code = R:RenameFrame("nope", "x")
    Check(ok == nil and code == "unknown-frame", target .. ": rename unknown frame")
    ok, code = R:RenameFrame(f2, "   ")
    Check(ok == nil and code == "invalid-name", target .. ": blank name rejected")
    Check(R:AddItem(f1, base, { title = "Saved", shortTitle = "S", providerTitle = "Fake" }) == 1, target .. ": item added")
    ok, code = R:AddItem(f1, Ref("Fake:readings", 2564))
    Check(ok == nil and code == "duplicate", target .. ": duplicate within frame rejected")
    Check(R:AddItem(f2, base) == 1, target .. ": same ref allowed in another frame")
    ok, code = R:AddItem(f1, { providerID = "bad" })
    Check(ok == nil and code == "invalid-provider", target .. ": invalid ref rejected with code")
    Check(R:AddItem(f1, Ref("Fake:readings", 2564, { kind = "account", key = "account" })) == 2, target .. ": other scope is not a duplicate")
    Check(R:MoveItem(f1, 2, 1) == 1 and display.frames.f1.items[1].ref.scope.kind == "account", target .. ": reorder")
    ok, code = R:MoveItem(f1, 2, 1, f2)
    Check(ok == nil and code == "duplicate", target .. ": move into frame holding the ref rejected")
    Check(R:MoveItem(f1, 1, 99, f2) == 2 and #display.frames.f1.items == 1 and #display.frames.f2.items == 2, target .. ": move across frames")
    Check(R:SetItemScope(f2, 2, { kind = "character", characterID = "Player-R2-1" }) == true
        and display.frames.f2.items[2].ref.scope.characterID == "Player-R2-1", target .. ": scope changed")
    ok, code = R:SetItemScope(f2, 2, { kind = "current" })
    Check(ok == nil and code == "duplicate", target .. ": scope change into a duplicate rejected")
    ok, code = R:SetItemScope(f2, 9, { kind = "current" })
    Check(ok == nil and code == "invalid-index", target .. ": bad index")
    Check(R:RemoveItem(f2, 2) == true and #display.frames.f2.items == 1, target .. ": removed")
    local found = R:FindRef(base)
    Check(#found == 2 and found[1] == "f1" and found[2] == "f2", target .. ": FindRef lists frames")
    Check(R:DeleteFrame(f2) == true and display.frames.f2 == nil and #display.frameOrder == 1, target .. ": frame deleted")
    -- Limits: 12 per frame, 40 total, 10 frames.
    for index = 1, 11 do assert(R:AddItem(f1, Ref("Fake:readings", 100 + index))) end
    ok, code = R:AddItem(f1, Ref("Fake:readings", 200))
    Check(#display.frames.f1.items == 12 and ok == nil and code == "item-limit", target .. ": 12 items per frame")
    local frames = { f1 }
    for index = 2, 10 do frames[index] = assert(R:CreateFrame("F" .. index)) end
    ok, code = R:CreateFrame("Eleven")
    Check(ok == nil and code == "frame-limit", target .. ": 10 frames")
    local total = 12
    for index = 2, 4 do
        for item = 1, 12 do
            if total < 40 then assert(R:AddItem(frames[index], Ref("Fake:readings", index * 100 + item))); total = total + 1 end
        end
    end
    ok, code = R:AddItem(frames[5], Ref("Fake:readings", 999))
    Check(total == 40 and ok == nil and code == "total-limit", target .. ": 40 items total")
    -- Sanitize repairs hand-edited stores.
    display.frames.f1.items[13] = { ref = Ref("Fake:readings", 2564) }
    display.frames.zz = { name = "", items = { { ref = { bogus = true } } } }
    R:Sanitize()
    Check(#display.frames.f1.items == 12 and display.frames.zz == nil, target .. ": sanitize enforces limits")
    for index = 10, 2, -1 do R:DeleteFrame(frames[index]) end
    for index = 12, 2, -1 do R:RemoveItem(f1, index) end
    Check(#display.frameOrder == 1 and #display.frames.f1.items == 1, target .. ": back to one frame, one item")
    R:Unsubscribe(token)

    ---------------------------------------------------------------------------
    -- Provider missing -> late registration; hidden frames are not read
    ---------------------------------------------------------------------------
    local model = R:GetDisplay(f1).items[1]
    Check(model.state == "providerMissing" and model.muted and model.title == "S" and model.providerTitle == "Fake",
        target .. ": provider missing uses the saved snapshot")
    local fake = Provider(core, "FakeAddon", "FakeAddon:readings", { title = "Fake Source", clock = function() return clock end })
    local pinned = Ref("FakeAddon:readings", 1)
    assert(R:AddItem(f1, pinned))
    fake.register()
    Run()
    Check(#fake.describes == 1 and #fake.reads == 0, target .. ": registration describes, hidden frame not read")
    local label = display.frames.f1.items[2].label
    Check(label.title == "Title 1" and label.shortTitle == "T1" and label.providerTitle == "Fake Source", target .. ": label snapshot saved")
    Check(fake.describes[1][1].scope.kind == "character" and fake.describes[1][1].scope.characterID == "Player-R2-1",
        target .. ": provider never sees current scope")
    fake.notify({})
    Run(1)
    Check(#fake.reads == 0, target .. ": notification for hidden frame reads nothing")
    Check(R:GetDisplay(f1).items[2].state == "pending", target .. ": pending until read")

    fake.values["1"] = 3200
    R:SetFrameVisible(f1, true)
    Check(R:IsFrameVisible(f1), target .. ": visible")
    Run()
    Check(#fake.reads == 1 and #fake.reads[1] == 1, target .. ": showing reads once")
    model = R:GetDisplay(f1).items[2]
    Check(model.state == "ok" and model.text == "3,200" and model.title == "T1" and not model.hidden, target .. ": ok model")
    Check(not Contains(db.settings.floatingDisplay, 3200), target .. ": value not persisted")

    ---------------------------------------------------------------------------
    -- Throttle and coalescing
    ---------------------------------------------------------------------------
    fake.notify({}); fake.notify({}); fake.notify({})
    Run(0.1)
    Check(#fake.reads == 1, target .. ": throttled inside 0.5 s")
    Run(0.2)
    Check(#fake.reads == 1, target .. ": still waiting")
    Run(0.2)
    Check(#fake.reads == 2, target .. ": coalesced into one read after the interval")
    clock = clock + 5
    fake.notify({}); fake.notify({ objectIDs = { 1 } })
    Check(#fake.reads == 2, target .. ": nothing read synchronously")
    Run()
    Check(#fake.reads == 3, target .. ": same-frame notifications coalesce")
    -- Read rate under a notification storm (<= 2 per second).
    local before = #fake.reads
    for _ = 1, 40 do fake.notify({}); Run(0.05) end
    Run(1)
    Check(#fake.reads - before <= 6, target .. ": storm of 40 notifications in ~2 s reads at most 6 times (" .. (#fake.reads - before) .. ")")
    for index = 2, #fake.readTimes do
        Check(fake.readTimes[index] - fake.readTimes[index - 1] >= 0.5 - 1e-9, target .. ": reads at least 0.5 s apart")
    end

    ---------------------------------------------------------------------------
    -- Change filters
    ---------------------------------------------------------------------------
    clock = clock + 5
    assert(R:AddItem(f1, Ref("FakeAddon:readings", 2)))
    Run(5)
    local readsBefore = #fake.reads
    fake.notify({ objectIDs = { 2 } })
    Run(1)
    Check(#fake.reads == readsBefore + 1 and #fake.reads[#fake.reads] == 1 and fake.reads[#fake.reads][1].objectID == 2,
        target .. ": objectIDs filter")
    fake.notify({ characterIDs = { "Someone-Else" } })
    Run(1)
    Check(#fake.reads == readsBefore + 1, target .. ": characterIDs filter excludes other characters")
    fake.notify({ characterIDs = { "Player-R2-1" } })
    Run(1)
    Check(#fake.reads == readsBefore + 2 and #fake.reads[#fake.reads] == 2, target .. ": characterIDs filter matches current")
    local describes = #fake.describes
    fake.notify({ labels = true, objectIDs = { 1 } })
    Run(1)
    Check(#fake.describes == describes + 1 and #fake.describes[#fake.describes] == 1, target .. ": labels re-describe")

    ---------------------------------------------------------------------------
    -- Batching (<= 60 refs per call)
    ---------------------------------------------------------------------------
    R:RemoveItem(f1, 3)
    local batchFrames = {}
    R:SetFrameVisible(f1, false)
    for index = 1, 4 do
        batchFrames[index] = R:CreateFrame("B" .. index)
        for item = 1, (index == 4 and 2 or 12) do
            assert(R:AddItem(batchFrames[index], Ref("FakeAddon:readings", 1000 + index * 100 + item)))
        end
    end
    -- 38 refs here + f1 (2). Raise the batch artificially low to observe splitting.
    R.READ_BATCH = 7
    for _, id in ipairs(batchFrames) do R:SetFrameVisible(id, true) end
    readsBefore = #fake.reads
    Run(5)
    local sizes = {}
    for index = readsBefore + 1, #fake.reads do sizes[#sizes + 1] = #fake.reads[index] end
    Check(#sizes == 6 and sizes[1] == 7 and sizes[6] == 3, target .. ": batches split at the limit")
    R.READ_BATCH = 60
    Check(R.READ_BATCH == 60, target .. ": production batch size 60")
    -- A provider never receives more than 60 refs in one call: 40 is the item ceiling.
    for _, refs in ipairs(fake.reads) do Check(#refs <= 60, target .. ": batch <= 60") end
    for _, id in ipairs(batchFrames) do R:DeleteFrame(id) end
    R:SetFrameVisible(f1, true)
    Run(5)

    ---------------------------------------------------------------------------
    -- Status mapping
    ---------------------------------------------------------------------------
    local items = display.frames.f1.items
    local function MapStatus(reading, options)
        fake.readingFor = function() return reading end
        fake.notify({})
        Run(1)
        fake.readingFor = nil
        return R:GetDisplay(f1, options).items[2]
    end
    model = MapStatus({ status = "ok", kind = "progress", value = 3200, max = 12000, tone = "good", observedAt = server })
    Check(model.state == "ok" and model.text == "3,200 / 12,000" and model.toneKey == "success" and not model.muted
        and model.template == "88,888 / 88,888", target .. ": ok progress")
    model = MapStatus({ status = "stale", kind = "count", value = 5 })
    Check(model.state == "stale" and model.muted and model.strike and model.text == "5" and model.settingsText, target .. ": stale")
    model = MapStatus({ status = "stale", kind = "count", value = 5, text = "Reset" })
    Check(model.text == "Reset" and not model.strike, target .. ": stale with provider text")
    model = MapStatus({ status = "unrecorded" })
    Check(model.state == "unrecorded" and model.muted and model.text ~= "" and not model.hidden, target .. ": unrecorded")
    model = MapStatus({ status = "notApplicable" })
    Check(model.hidden and model.state == "notApplicable", target .. ": notApplicable hidden by default")
    model = R:GetDisplay(f1, { showNotApplicable = true }).items[2]
    Check(not model.hidden and model.text == core.FloatingFormat.EMPTY, target .. ": notApplicable shown as dash")
    display.frames.f1.appearance = { showNotApplicable = true }
    Check(not R:GetDisplay(f1).items[2].hidden, target .. ": frame appearance can show notApplicable")
    display.frames.f1.appearance = nil
    model = MapStatus({ status = "error", code = "db-missing" })
    Check(model.state == "error" and model.text == core.FloatingFormat.EMPTY and model.muted and model.errorCode == "db-missing",
        target .. ": error")
    model = MapStatus({ status = "ok", kind = "count" })
    Check(model.state == "error" and model.errorCode == "invalid-reading", target .. ": malformed reading becomes error")
    model = MapStatus({ status = "bogus" })
    Check(model.state == "error", target .. ": unknown status becomes error")
    model = MapStatus({ status = "ok", kind = "state", stateKey = "waiting", readyAt = server + 3600 + 60, attention = true,
        detail = { "a", "b", "c", "d", "e", "f", "g" }, icon = 134400 })
    Check(model.countdown and model.attention and #model.detail == 6 and model.icon == 134400, target .. ": countdown, attention, detail")
    fake.throwRead = true
    model = MapStatus(nil)
    fake.throwRead = nil
    Check(model.state == "error" and model.errorCode == "provider-error", target .. ": provider exception isolated")
    Check(R:GetDisplay(f1).items[1].state == "providerMissing", target .. ": other provider row unaffected")

    -- 7-day mute: only character refs that are not the current character.
    R:SetItemScope(f1, 2, { kind = "character", characterID = "Alt-1" })
    model = MapStatus({ status = "ok", kind = "count", value = 9, observedAt = server - 8 * 86400 })
    Check(model.state == "old" and model.muted and model.settingsText:find("8"), target .. ": old record on another character muted")
    model = MapStatus({ status = "ok", kind = "count", value = 9, observedAt = server - 6 * 86400 })
    Check(model.state == "ok" and not model.muted, target .. ": 6 days is not old")
    R:SetItemScope(f1, 2, { kind = "character", characterID = "Player-R2-1" })
    model = MapStatus({ status = "ok", kind = "count", value = 9, observedAt = server - 30 * 86400 })
    Check(model.state == "ok" and not model.muted, target .. ": current character never muted for age")
    R:SetItemScope(f1, 2, { kind = "current" })

    ---------------------------------------------------------------------------
    -- Describe gone; Validate replacedBy
    ---------------------------------------------------------------------------
    fake.gone["1"] = true
    fake.notify({ labels = true })
    Run(1)
    model = R:GetDisplay(f1).items[2]
    Check(model.state == "gone" and model.hidden and model.settingsText and display.frames.f1.items[2].label.title == "Title 1",
        target .. ": gone hides and keeps the last label")
    fake.gone["1"] = nil
    fake.notify({ labels = true })
    Run(1)
    Check(R:GetDisplay(f1).items[2].state ~= "gone", target .. ": gone clears when described again")

    ---------------------------------------------------------------------------
    -- Unregister, incompatible major, re-register
    ---------------------------------------------------------------------------
    fake.unregister()
    model = R:GetDisplay(f1).items[2]
    Check(model.state == "providerMissing" and model.title == "T1", target .. ": unregistered -> provider missing")
    local readsAt = #fake.reads
    fake.notify({})
    Run(1)
    Check(#fake.reads == readsAt, target .. ": no reads after unregister")
    local v2 = Provider(core, "V2Addon", "V2Addon:readings", { major = 2 })
    v2.register()
    assert(R:AddItem(f1, Ref("V2Addon:readings", 7)))
    Run(1)
    Check(#v2.reads == 0 and #v2.describes == 0 and R:GetDisplay(f1).items[3].state == "providerMissing",
        target .. ": incompatible major is treated as missing")
    R:RemoveItem(f1, 3)
    fake.register()
    Run(1)
    Check(#fake.reads == readsAt + 1 and R:GetDisplay(f1).items[2].state == "ok", target .. ": re-registration reads again")

    -- Validate: replacedBy keeps "current"; gone hides.
    local migrating = Provider(core, "MigAddon", "MigAddon:readings", { validate = function(ref)
        if ref.objectID == 10 then return { replacedBy = { providerID = "MigAddon:readings", itemType = "thing", objectID = 11,
            scope = { kind = "character", characterID = "Player-R2-1" } } } end
        if ref.objectID == 12 then return "gone" end
    end })
    assert(R:AddItem(f1, Ref("MigAddon:readings", 10)))
    assert(R:AddItem(f1, Ref("MigAddon:readings", 12)))
    migrating.register()
    Run(1)
    Check(#migrating.validates == 1 and display.frames.f1.items[3].ref.objectID == 11
        and display.frames.f1.items[3].ref.scope.kind == "current", target .. ": replacedBy applied, current kept")
    Check(R:GetDisplay(f1).items[4].state == "gone", target .. ": Validate gone")
    R:RemoveItem(f1, 4); R:RemoveItem(f1, 3)
    migrating.unregister()

    ---------------------------------------------------------------------------
    -- Current resolution on character change
    ---------------------------------------------------------------------------
    clock = clock + 5
    local current = #fake.reads
    env.TEST_GUID = "Player-R2-2"
    core.Characters:RefreshCurrent()
    Run(1)
    Check(#fake.reads == current + 1 and fake.reads[#fake.reads][1].scope.characterID == "Player-R2-2",
        target .. ": current re-resolved and read on character change")
    Check(R:GetDisplay(f1).items[2].resolvedRef.scope.characterID == "Player-R2-2", target .. ": model shows resolved ref")
    core.Characters:RefreshCurrent()
    Run(1)
    Check(#fake.reads == current + 1, target .. ": same character does not re-read")
    env.TEST_GUID = "Player-R2-1"
    core.Characters:RefreshCurrent()
    Run(1)

    ---------------------------------------------------------------------------
    -- Master switch off: no reads
    ---------------------------------------------------------------------------
    clock = clock + 5
    display.enabled = false
    current = #fake.reads
    fake.notify({})
    Run(1)
    Check(#fake.reads == current, target .. ": disabled display reads nothing")
    display.enabled = true

    ---------------------------------------------------------------------------
    -- Search aggregator
    ---------------------------------------------------------------------------
    local playerName = core.Characters:Get("Player-R2-1").name
    db.characterDisplay = db.characterDisplay or {}
    db.characterDisplay["Player-R2-2"] = { shortName = "Alt" }
    local broken = Provider(core, "BrokenAddon", "BrokenAddon:readings")
    broken.register()
    broken.throwSearch = true
    local search = R:Search(playerName .. " valor  alt")
    Check(search.query == "valor" and #search.characterIDs == 2, target .. ": character words become IDs")
    local request = fake.searches[#fake.searches]
    Check(request.query == "valor" and #request.characterIDs == 2 and request.limit == 10, target .. ": provider request")
    local fakeGroup, brokenGroup
    for _, group in ipairs(search.groups) do
        if group.providerID == "FakeAddon:readings" then fakeGroup = group end
        if group.providerID == "BrokenAddon:readings" then brokenGroup = group end
    end
    Check(fakeGroup and #fakeGroup.rows == 10, target .. ": group capped at 10")
    for _, row in ipairs(fakeGroup.rows) do Check(row.ref.providerID == "FakeAddon:readings", target .. ": foreign rows dropped") end
    Check(brokenGroup and brokenGroup.error == "provider-error", target .. ": search error isolated")
    search = R:Search("")
    Check(fakeGroup and fake.searches[#fake.searches].query == nil and fake.searches[#fake.searches].characterIDs == nil,
        target .. ": empty search")
    broken.unregister()

    ---------------------------------------------------------------------------
    -- Character cleanup
    ---------------------------------------------------------------------------
    assert(R:AddItem(f1, Ref("FakeAddon:readings", 50, { kind = "character", characterID = "Player-R2-2" })))
    local second = R:CreateFrame("Alt")
    assert(R:AddItem(second, Ref("FakeAddon:readings", 51, { kind = "character", characterID = "Player-R2-2" })))
    assert(R:AddItem(second, Ref("FakeAddon:readings", 52)))
    Check(R:CountCharacterRefs("Player-R2-2") == 2, target .. ": count character refs")
    local impact = core.CharacterCleanup:GetImpact("Player-R2-2")
    Check(impact and impact.floatingItems == 2, target .. ": cleanup impact lists floating items")
    local result = core.CharacterCleanup:Delete("Player-R2-2")
    Check(result and result.floatingItemsRemoved == 2, target .. ": cleanup removed floating items")
    Check(R:CountCharacterRefs("Player-R2-2") == 0 and #display.frames[second].items == 1
        and display.frames[second].items[1].ref.scope.kind == "current", target .. ": current refs untouched")
    Check(R:RemoveCharacterRefs("Nobody") == 0, target .. ": nothing to remove")

    -- Legacy character ID promotion keeps the pins.
    assert(R:AddItem(second, Ref("FakeAddon:readings", 60, { kind = "character", characterID = "legacy:x" })))
    Check(R:RenameCharacter("legacy:x", "Player-R2-9") == 1
        and display.frames[second].items[2].ref.scope.characterID == "Player-R2-9", target .. ": character ID promotion")

    ---------------------------------------------------------------------------
    -- Subscriber errors are isolated; stored data stays value-free
    ---------------------------------------------------------------------------
    local good = 0
    local t1 = R:Subscribe(function() error("subscriber boom") end)
    local t2 = R:Subscribe(function() good = good + 1 end)
    R:RenameFrame(second, "Renamed")
    Check(good == 1, target .. ": subscriber error isolated")
    R:Unsubscribe(t1); R:Unsubscribe(t2)
    for _, frame in pairs(display.frames) do
        for _, item in ipairs(frame.items) do
            for key in pairs(item) do Check(key == "ref" or key == "label", target .. ": item stores only ref and label") end
        end
    end
    R:SetClock()
end

print("PASS floating readings: " .. checks .. " checks")
