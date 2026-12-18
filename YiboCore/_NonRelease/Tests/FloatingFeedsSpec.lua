-- Core.FloatingFeeds (Runtime/FloatingFeeds.lua, design §3.8).
-- Boots the real target manifests and drives fake `display.feeds` providers
-- through the real Core.Contracts. Covers: discovery, late registration,
-- unregistration, incompatible major, isolated provider errors; Describe
-- snapshot; auto-created feed frame (visible by default, player hide kept,
-- frame kept when provider missing); feed frames vs FloatingReadings
-- (Sanitize, 10-frame item limit, AddItem/MoveItem rejection); FeedRow
-- normalization; provider order and stable ids; expiry with an injected
-- clock; overflow "__more"; Activate forwarding; throttled refetch only
-- for shown frames; subscribers.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/FloatingFeedsSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local function Start(target)
    local env, core, event, flush = Boot(target, nil)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    return env, core, event, flush
end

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

-- Fake feed provider: rows from `fake.rows`; records calls.
local function Provider(core, owner, providerID, options)
    options = options or {}
    local fake = { gets = {}, getTimes = {}, describes = 0, activates = {}, rows = {}, title = options.title or owner }
    local methods = {
        Describe = function()
            fake.describes = fake.describes + 1
            if fake.throwDescribe then error("describe boom") end
            return { title = fake.title, icon = 134400, defaultAnchor = fake.anchor or "TOPRIGHT" }
        end,
        GetRows = function(request)
            fake.gets[#fake.gets + 1] = request
            if options.clock then fake.getTimes[#fake.getTimes + 1] = options.clock() end
            if fake.throwRows then error("rows boom") end
            if fake.badResult then return "nope" end
            return { rows = fake.rows, total = fake.total, attentionCount = fake.attentionCount }
        end,
    }
    if not options.noActivate then
        methods.Activate = function(request)
            fake.activates[#fake.activates + 1] = request
            if fake.throwActivate then error("activate boom") end
            return true
        end
    end
    core:RegisterAddon(owner, { requiredAPI = 16 })
    fake.register = function()
        fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.feeds", providerID = providerID,
            version = { major = options.major or 1, minor = 0 }, methods = methods }))
        return fake.ref
    end
    fake.unregister = function() return core.Contracts:Unregister(owner, fake.ref) end
    fake.notify = function(change) return core.Contracts:NotifyChanged(owner, fake.ref, change or {}) end
    return fake
end

local function Rows(count, prefix)
    local rows = {}
    for index = 1, count do rows[index] = { id = (prefix or "r") .. index, text = "Row " .. index } end
    return rows
end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event, flush = Start(target)
    local F, R = core.FloatingFeeds, core.FloatingReadings
    local db = core.Database:GetDB()
    local display = db.settings.floatingDisplay
    Check(F and F._started, target .. ": feeds runtime started on CORE_READY")

    local clock, server = 1000, 1792339474
    local timers = {}
    local function Timer(delay, callback) timers[#timers + 1] = { at = clock + delay, callback = callback } end
    F:SetClock(function() return clock end, function() return server end, Timer)
    R:SetClock(function() return clock end, function() return server end, Timer)
    local function Run(advance)
        clock = clock + (advance or 0)
        server = server + (advance or 0)
        local ran = true
        while ran do
            ran = false
            for index, timer in ipairs(timers) do
                if timer.at <= clock then table.remove(timers, index); timer.callback(); ran = true; break end
            end
        end
    end

    local notes = {}
    local token = F:Subscribe(function(frames, reason) notes[#notes + 1] = { frames = frames, reason = reason } end)
    Check(token and F:Subscribe(42) == nil, target .. ": subscribe validates")

    ---------------------------------------------------------------------------
    -- Registration: describe, auto frame, visible by default, not fetched while hidden
    ---------------------------------------------------------------------------
    local hub = Provider(core, "HubAddon", "HubAddon:feed", { title = "Hub", clock = function() return clock end })
    hub.rows = Rows(3)
    hub.register()
    Run()
    local frameID = F:FindFrame("HubAddon:feed")
    local frame = display.frames[frameID]
    Check(frameID == "feed:HubAddon:feed" and frame.kind == "feed" and frame.providerID == "HubAddon:feed", target .. ": feed frame auto-created")
    Check(frame.visible == true and #frame.items == 0 and frame.name == "Hub" and frame.label.title == "Hub", target .. ": visible by default, titled")
    Check(display.frameOrder[#display.frameOrder] == frameID, target .. ": appended to frame order")
    Check(hub.describes == 1 and #hub.gets == 0, target .. ": described, hidden frame not fetched")
    Check(notes[#notes].reason == "provider-registered" and notes[#notes].frames[1] == frameID, target .. ": registration notifies")
    local feed = F:GetFeed(frameID)
    Check(feed.kind == "feed" and feed.title == "Hub" and feed.icon == 134400 and feed.defaultAnchor == "TOPRIGHT"
        and feed.state == "pending" and #feed.rows == 0, target .. ": pending feed with Describe info")
    Check(F:GetFeed("nope") == nil and F:GetRows("nope") == nil, target .. ": unknown frame")
    local ids = F:GetFrameIDs()
    Check(#ids == 1 and ids[1] == frameID, target .. ": GetFrameIDs")

    -- Show -> one fetch with the row limit.
    Check(F:SetFrameVisible(frameID, true) == true and F:IsFrameVisible(frameID), target .. ": shown")
    Check(F:SetFrameVisible("nope", true) == nil, target .. ": SetFrameVisible unknown frame")
    Run()
    Check(#hub.gets == 1 and hub.gets[1].limit == F.ROW_LIMIT, target .. ": shown frame fetched once with limit")
    local rows = F:GetRows(frameID)
    Check(rows.state == "ok" and #rows.rows == 3 and rows.total == 3 and rows.attentionCount == 0
        and rows.shownLimit == F.ROW_LIMIT and rows.more == nil, target .. ": rows returned")
    Check(rows.rows[1].id == "r1" and rows.rows[3].id == "r3", target .. ": provider order")

    ---------------------------------------------------------------------------
    -- Feed frames and FloatingReadings
    ---------------------------------------------------------------------------
    local ok, code = R:AddItem(frameID, { providerID = "X:readings", itemType = "thing", objectID = 1, scope = { kind = "current" } })
    Check(ok == nil and code == "feed-frame", target .. ": AddItem rejects feed frame")
    ok, code = R:DeleteFrame(frameID)
    Check(ok == nil and code == "feed-frame", target .. ": readings cannot delete a feed frame")
    local itemFrames = {}
    for index = 1, 10 do itemFrames[index] = assert(R:CreateFrame("I" .. index)) end
    ok, code = R:CreateFrame("Eleven")
    Check(ok == nil and code == "frame-limit" and #display.frameOrder == 11, target .. ": feed frame not counted against 10 item frames")
    assert(R:AddItem(itemFrames[1], { providerID = "X:readings", itemType = "thing", objectID = 1, scope = { kind = "current" } }))
    ok, code = R:MoveItem(itemFrames[1], 1, 1, frameID)
    Check(ok == nil and code == "feed-frame", target .. ": MoveItem into feed frame rejected")
    -- Hand-edited store: feed frame survives sanitize, junk on it is repaired.
    frame.items = { { ref = { providerID = "X:readings", itemType = "thing", objectID = 2, scope = { kind = "current" } } } }
    frame.layout = "bad"
    display.frames.zfeed = { kind = "feed", providerID = "HubAddon:feed" }       -- duplicate provider
    display.frames.zbad = { kind = "feed" }                                      -- no provider
    display.frames.zitem = { name = "Twelfth", items = {} }                      -- 11th item frame
    R:Sanitize()
    Check(display.frames[frameID] and display.frames[frameID].kind == "feed" and #display.frames[frameID].items == 0
        and display.frames[frameID].layout == nil and display.frames[frameID].providerID == "HubAddon:feed", target .. ": sanitize keeps and repairs feed frame")
    Check(display.frames.zfeed == nil and display.frames.zbad == nil and display.frames.zitem == nil, target .. ": sanitize drops bad feed frames and extra item frames")
    Check(#display.frameOrder == 11, target .. ": order holds 10 item frames and the feed frame")
    -- A feed frame listed last still leaves room for 10 item frames; a
    -- repeated ID in the order is collapsed, not dropped.
    for index, id in ipairs(display.frameOrder) do if id == frameID then table.remove(display.frameOrder, index); break end end
    display.frameOrder[#display.frameOrder + 1] = frameID
    display.frameOrder[#display.frameOrder + 1] = frameID
    R:Sanitize()
    Check(#display.frameOrder == 11 and display.frameOrder[11] == frameID and display.frames[frameID], target .. ": limits count only item frames")
    Check(R:GetDisplay(frameID).kind == "feed" and R:GetDisplay(itemFrames[1]).kind == "items", target .. ": readings display reports kind")
    for index = 10, 1, -1 do R:DeleteFrame(itemFrames[index]) end
    Check(#display.frameOrder == 1, target .. ": only the feed frame left")
    -- Many feed frames: capped separately.
    local saved = R.LIMITS.feedFrames
    R.LIMITS.feedFrames = 1
    display.frames.zz = { kind = "feed", providerID = "Other:feed" }
    R:Sanitize()
    Check(display.frames.zz == nil and display.frames[frameID], target .. ": feed frame cap enforced")
    R.LIMITS.feedFrames = saved

    ---------------------------------------------------------------------------
    -- FeedRow normalization
    ---------------------------------------------------------------------------
    clock = clock + 5
    hub.rows = {
        { id = "a", section = "here", text = "Grim \1 sells", who = { "Player-R2-1", "Player-R2-1", 5, "" }, tone = "good",
          icon = 1234, attention = true, detail = { "d1", 7, "d2", "d3", "d4", "d5", "d6", "d7" }, extra = "x" },
        { id = "b", section = "there", value = { status = "ok", kind = "count", value = 12345 }, tone = "purple", icon = "bad|icon" },
        { id = "a", text = "duplicate id" },
        { id = "", text = "empty id" },
        { id = 5, text = "numeric id" },
        { id = "__more", text = "reserved id" },
        { id = "c" },                                                     -- neither text nor value
        { id = "d", value = { status = "ok", kind = "count" }, text = "bad value kept as text" },
        { id = "e", section = "here", text = "Later here", attention = "yes" },
        "junk",
    }
    hub.notify({})
    Run()
    rows = F:GetRows(frameID)
    Check(#rows.rows == 4 and rows.rows[1].id == "a" and rows.rows[2].id == "b" and rows.rows[3].id == "d" and rows.rows[4].id == "e",
        target .. ": invalid and duplicate rows dropped, order kept")
    local a, b, d, e = rows.rows[1], rows.rows[2], rows.rows[3], rows.rows[4]
    Check(a.text == "Grim   sells" or (a.text and not a.text:find("\1")), target .. ": control chars cleaned")
    Check(#a.who == 1 and a.who[1] == "Player-R2-1" and a.whoNames[1] and a.whoNames[1] ~= "", target .. ": who normalized and named")
    Check(a.tone == "good" and a.toneKey == "success" and a.icon == 1234 and a.attention == true and a.extra == nil, target .. ": tone, icon, attention")
    Check(#a.detail == 6 and a.detail[1] == "d1" and a.detail[2] == "d2", target .. ": detail cleaned and capped at 6")
    Check(b.tone == nil and b.toneKey == "text" and b.icon == nil and b.text == nil and b.valueText == "12,345", target .. ": value formatted, bad tone/icon dropped")
    Check(d.value == nil and d.text == "bad value kept as text", target .. ": malformed value dropped")
    Check(e.attention == false, target .. ": attention must be boolean")
    Check(#rows.sections == 2 and rows.sections[1] == "here" and rows.sections[2] == "there", target .. ": sections in first-seen order")
    Check(rows.total == 4 and rows.attentionCount == 1, target .. ": total and attention never below shown rows")
    Check(not Contains(db.settings.floatingDisplay, "Grim   sells") and not Contains(db.settings.floatingDisplay, 12345), target .. ": rows not persisted")
    Check(F.NormalizeRow({ id = string.rep("x", 65), text = "t" }) == nil, target .. ": over-long id rejected")

    ---------------------------------------------------------------------------
    -- Limit, total, overflow footer
    ---------------------------------------------------------------------------
    clock = clock + 5
    hub.rows = Rows(20)
    hub.rows[2].attention = true
    hub.total, hub.attentionCount = 37, 5
    hub.notify({})
    Run()
    rows = F:GetRows(frameID)
    Check(#rows.rows == 12 and rows.total == 37 and rows.attentionCount == 5 and rows.shownLimit == 12, target .. ": capped at limit")
    Check(rows.more and rows.more.id == "__more" and rows.more.count == 25 and rows.more.text:find("25"), target .. ": overflow footer")
    display.frames[frameID].appearance = { maxRows = 5 }
    clock = clock + 5
    hub.notify({})
    Run()
    Check(hub.gets[#hub.gets].limit == 5 and #F:GetRows(frameID).rows == 5 and F:GetRows(frameID).shownLimit == 5, target .. ": appearance.maxRows")
    display.frames[frameID].appearance = { maxRows = 999 }
    Check(F:GetRowLimit(frameID) == F.MAX_ROW_LIMIT, target .. ": maxRows clamped")
    display.frames[frameID].appearance = nil
    hub.total, hub.attentionCount = nil, nil

    ---------------------------------------------------------------------------
    -- Activate
    ---------------------------------------------------------------------------
    clock = clock + 5
    hub.rows = Rows(3)
    hub.notify({})
    Run()
    Check(F:Activate(frameID, "r2", "RightButton") == true and hub.activates[1].rowID == "r2" and hub.activates[1].button == "RightButton",
        target .. ": Activate forwarded")
    Check(F:Activate(frameID, "__more") == true and hub.activates[2].rowID == "__more" and hub.activates[2].button == "LeftButton",
        target .. ": overflow footer forwarded with default button")
    ok, code = F:Activate(frameID, "nope")
    Check(ok == nil and code == "unknown-row" and #hub.activates == 2, target .. ": unknown row not forwarded")
    hub.throwActivate = true
    ok, code = F:Activate(frameID, "r1")
    Check(ok == nil and code == "provider-error", target .. ": Activate error isolated")
    hub.throwActivate = nil

    ---------------------------------------------------------------------------
    -- Expiry (injected server clock)
    ---------------------------------------------------------------------------
    clock = clock + 5
    hub.rows = { { id = "x", text = "soon", attention = true, expiresAt = server + 10 }, { id = "y", text = "later", expiresAt = server + 100 },
        { id = "z", text = "past", expiresAt = server - 1 } }
    hub.notify({})
    Run()
    rows = F:GetRows(frameID)
    Check(#rows.rows == 2 and rows.rows[1].id == "x" and rows.total == 2 and rows.attentionCount == 1, target .. ": already expired row filtered")
    local fetches = #hub.gets
    local before = #notes
    Run(11)
    rows = F:GetRows(frameID)
    Check(#rows.rows == 1 and rows.rows[1].id == "y" and rows.attentionCount == 0 and rows.total == 1, target .. ": row expires on the clock")
    Check(#notes > before and notes[#notes].reason == "expired" and #hub.gets == fetches, target .. ": expiry notifies without refetch")
    Check(#F:GetRows(frameID, { now = server + 1000 }).rows == 0, target .. ": options.now honoured")

    ---------------------------------------------------------------------------
    -- Throttle, coalescing, hidden frames not fetched
    ---------------------------------------------------------------------------
    clock = clock + 5
    hub.rows = Rows(2)
    local start = #hub.gets
    hub.notify({}); hub.notify({}); hub.notify({})
    Check(#hub.gets == start, target .. ": nothing fetched synchronously")
    Run()
    Check(#hub.gets == start + 1, target .. ": same-frame notifications coalesce")
    hub.notify({})
    Run(0.2)
    Check(#hub.gets == start + 1, target .. ": throttled inside 0.5 s")
    Run(0.3)
    Check(#hub.gets == start + 2, target .. ": deferred fetch after interval")
    start = #hub.gets
    for _ = 1, 40 do hub.notify({}); Run(0.05) end
    Run(1)
    Check(#hub.gets - start <= 6, target .. ": storm fetches at most 6 times (" .. (#hub.gets - start) .. ")")
    for index = 2, #hub.getTimes do
        Check(hub.getTimes[index] - hub.getTimes[index - 1] >= 0.5 - 1e-9, target .. ": fetches at least 0.5 s apart")
    end
    clock = clock + 5
    F:SetFrameVisible(frameID, false)
    start = #hub.gets
    hub.notify({})
    Run(1)
    Check(#hub.gets == start, target .. ": hidden frame not fetched")
    F:SetFrameVisible(frameID, true)
    Run(1)
    Check(#hub.gets == start + 1, target .. ": re-shown frame fetched once")
    display.enabled = false
    hub.notify({})
    Run(1)
    Check(#hub.gets == start + 1, target .. ": master switch off fetches nothing")
    display.enabled = true

    -- labels change re-describes.
    hub.title = "Hub 2"
    hub.notify({ labels = true })
    Run(1)
    Check(hub.describes == 2 and F:GetFeed(frameID).title == "Hub 2" and display.frames[frameID].label.title == "Hub 2"
        and display.frames[frameID].name == "Hub", target .. ": labels re-describe, player name untouched")

    ---------------------------------------------------------------------------
    -- Provider errors isolated
    ---------------------------------------------------------------------------
    clock = clock + 5
    hub.throwRows = true
    hub.notify({})
    Run(1)
    rows = F:GetRows(frameID)
    Check(rows.state == "error" and rows.errorCode == "provider-error" and #rows.rows == 0, target .. ": GetRows error isolated")
    hub.throwRows, hub.badResult = nil, true
    clock = clock + 5
    hub.notify({})
    Run(1)
    Check(F:GetRows(frameID).state == "error" and F:GetRows(frameID).errorCode == "invalid-result", target .. ": malformed result")
    hub.badResult = nil
    clock = clock + 5
    hub.notify({})
    Run(1)
    Check(F:GetRows(frameID).state == "ok", target .. ": recovers")
    local broken = Provider(core, "BrokenAddon", "BrokenAddon:feed")
    broken.throwDescribe = true
    broken.register()
    local brokenFrame = F:FindFrame("BrokenAddon:feed")
    Check(brokenFrame and display.frames[brokenFrame].name == "BrokenAddon:feed", target .. ": Describe error still gets a frame")
    F:SetFrameVisible(brokenFrame, true)
    broken.throwRows = true
    Run(1)
    Check(F:GetRows(brokenFrame).state == "error" and F:GetRows(frameID).state == "ok", target .. ": other provider unaffected")
    local good = 0
    local t1 = F:Subscribe(function() error("subscriber boom") end)
    local t2 = F:Subscribe(function() good = good + 1 end)
    clock = clock + 5
    hub.notify({})
    Run(1)
    Check(good >= 1, target .. ": subscriber error isolated")
    F:Unsubscribe(t1); F:Unsubscribe(t2)

    ---------------------------------------------------------------------------
    -- Player hide, unregister, incompatible major, late re-registration
    ---------------------------------------------------------------------------
    display.frames[frameID].visible = false
    hub.unregister()
    Check(display.frames[frameID] and display.frames[frameID].kind == "feed", target .. ": frame kept when provider missing")
    feed = F:GetFeed(frameID)
    Check(feed.state == "providerMissing" and feed.title == "Hub 2" and feed.text and #feed.rows == 0, target .. ": provider missing uses snapshot")
    ok, code = F:Activate(frameID, "r1")
    Check(ok == nil and code == "provider-missing", target .. ": Activate needs provider")
    start = #hub.gets
    local v2 = Provider(core, "V2Addon", "V2Addon:feed", { major = 2 })
    v2.register()
    Run(1)
    Check(F:FindFrame("V2Addon:feed") == nil and v2.describes == 0, target .. ": incompatible major ignored")
    local readingsDisplay = R:Sanitize()
    Check(readingsDisplay.frames[frameID], target .. ": readings sanitize keeps orphan feed frame")
    hub.register()
    Run(1)
    Check(F:FindFrame("HubAddon:feed") == frameID and display.frames[frameID].visible == false, target .. ": player hide persists across registration")
    Check(#hub.gets == start + 1 and F:GetRows(frameID).state == "ok", target .. ": re-registration fetches shown frame")
    ok, code = F:DeleteFrame(frameID)
    Check(ok == nil and code == "provider-registered", target .. ": registered provider frame cannot be deleted")
    broken.unregister()
    Check(F:DeleteFrame(brokenFrame) == true and display.frames[brokenFrame] == nil, target .. ": orphan feed frame deletable")

    -- Late registration of a brand-new provider creates its frame.
    local late = Provider(core, "LateAddon", "LateAddon:feed", { title = "Late" })
    late.rows = Rows(1)
    late.register()
    Check(F:FindFrame("LateAddon:feed") and F:GetFeed(F:FindFrame("LateAddon:feed")).title == "Late", target .. ": late provider gets a frame")

    F:Unsubscribe(token)
    F:SetClock(); R:SetClock()
end

print("PASS floating feeds: " .. checks .. " checks")
