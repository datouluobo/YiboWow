-- YiboTransmog event-path spec: loot / bag / quest / collection bursts
-- re-evaluate only candidate visuals (+1 s, +5 s, +15 s) and never rebuild
-- the index; the full rebuild is a fallback after TRANSMOG_COLLECTION_UPDATED
-- with no targeted change, at most once per 60 s; finished builds release
-- their build-time lists. Builds are counted by wrapping Index:Build.
-- Run from the repository root: lua YiboTransmog/_NonRelease/Tests/EventPathSpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local function World()
    local w = M.NewWorld()
    M.AddAppearance(w, 1, 100, { { id = 1001, itemID = 501, subclassID = 2, owned = true } }, { usable = true })
    M.AddAppearance(w, 1, 200, { { id = 2001, itemID = 502, subclassID = 4 }, { id = 2002, itemID = 503, subclassID = 4 } })
    M.AddAppearance(w, 1, 300, { { id = 3001, itemID = 504, subclassID = 4 } })
    M.AddAppearance(w, 1, 400, { { id = 4001, itemID = 505, subclassID = 4 } })
    M.AddAppearance(w, 1, 900, { { id = 9001, itemID = 509, subclassID = 4 } }, { hide = true })
    for itemID = 600, 699 do M.AddAppearance(w, 2, itemID * 10, { { id = itemID * 10 + 1, itemID = itemID } }) end
    return w
end

-- Delay-aware clock: C_Timer.After callbacks run when Advance reaches them;
-- server time (whole seconds) follows.
local clock = {}
local function InstallClock()
    clock.t, clock.queue, clock.seq, clock.base = 0, {}, 0, M.now
    _G.C_Timer.After = function(delay, callback)
        clock.seq = clock.seq + 1
        clock.queue[#clock.queue + 1] = { at = clock.t + (delay or 0), seq = clock.seq, fn = callback }
    end
end
local function Advance(seconds)
    local target = clock.t + seconds
    while true do
        local best
        for index, item in ipairs(clock.queue) do
            local current = best and clock.queue[best]
            if item.at <= target and (not current or item.at < current.at
                or (item.at == current.at and item.seq < current.seq)) then best = index end
        end
        if not best then break end
        local item = table.remove(clock.queue, best)
        clock.t = math.max(clock.t, item.at)
        M.now = clock.base + math.floor(clock.t)
        item.fn()
    end
    clock.t = target
    M.now = clock.base + math.floor(clock.t)
end

local function Boot(world)
    local addon = M.Boot(world, nil, { now = M.At(2026, 12, 10, 18) })
    M.check(addon:Initialize(), "initialize")
    M.RunTimers()
    InstallClock()
    local builds = {}
    local Build = addon.Index.Build
    addon.Index.Build = function(index, reason)
        builds[#builds + 1] = { reason = reason, t = clock.t }
        return Build(index, reason)
    end
    return addon, builds
end

local function Loot(itemID) return "You receive loot: " .. M.ItemLink(itemID) .. "." end

-- (1) 200 loot bursts: no full build, the index tables stay the same, the
-- candidate set stays bounded and is cleared after each burst.
do
    local world = World()
    local addon, builds = Boot(world)
    local visuals = addon.Index.visuals
    for burst = 1, 200 do
        M.FireEvent("CHAT_MSG_LOOT", Loot(600 + burst % 100))
        M.FireEvent("BAG_UPDATE_DELAYED")
        M.FireEvent("LOOT_CLOSED")
        M.FireEvent("CHAT_MSG_LOOT", Loot(505))
        M.FireEvent("BAG_UPDATE_DELAYED")
        Advance(20)
    end
    M.equal(#builds, 0, "200 loot bursts cause no full build")
    M.check(addon.Index.visuals == visuals, "index tables not replaced")
    M.equal(addon.diagnostics.passes, 600, "three targeted passes per burst")
    M.equal(addon.candidateCount, 0, "candidates cleared after the burst")
    M.equal(#clock.queue, 0, "no timer left behind")
    -- Many links in one window: the set is capped.
    for itemID = 600, 699 do M.FireEvent("CHAT_MSG_LOOT", Loot(itemID)) end
    M.equal(addon.candidateCount, addon.CANDIDATE_CAP, "candidate set capped")
    Advance(20)
    M.equal(addon.candidateCount, 0, "capped set cleared")
    M.equal(#builds, 0, "still no full build")
    M.equal(addon.Journal:GetCount(), 0, "nothing journaled")
end

-- (2) A new owned visual from a loot link is journaled after the +1 s pass.
do
    local world = World()
    local addon, builds = Boot(world)
    world.owned[2001] = true
    M.FireEvent("CHAT_MSG_LOOT", Loot(502))
    M.FireEvent("BAG_UPDATE_DELAYED")
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    Advance(0.9)
    M.equal(addon.Journal:GetCount(), 0, "nothing before +1 s")
    Advance(0.1)
    local entry = addon.Journal:List()[1]
    M.check(entry and entry.visualID == 200 and entry.sourceID == 2001, "journaled at the +1 s pass")
    M.check(entry and entry.newAppearance == true, "new appearance")
    M.equal(addon.diagnostics.recorded.diff, 1, "diff path counted")
    M.equal(addon.Index:GetVisualState(200), "owned", "index refreshed in place")
    M.equal(addon.Stats:GetTotals().total, 2, "totals follow")
    local saved = {}
    for _, id in ipairs(addon.Store:GetOwnedVisuals()) do saved[id] = true end
    M.check(saved[200], "owned set saved by the targeted diff")
    Advance(20)
    M.equal(#builds, 0, "UPDATED explained by the targeted change: no full build")
    M.equal(addon.Journal:GetCount(), 1, "later passes do not duplicate")
end

-- (3) Ownership readable only at +5 s (latency) is caught by the +5 s pass.
do
    local world = World()
    local addon, builds = Boot(world)
    M.FireEvent("CHAT_MSG_LOOT", Loot(504))
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    Advance(1)
    M.equal(addon.Journal:GetCount(), 0, "not owned yet at +1 s")
    Advance(2)
    world.owned[3001] = true
    M.FireEvent("BAG_UPDATE_DELAYED") -- later event in the window: no new schedule
    Advance(1.9)
    M.equal(addon.Journal:GetCount(), 0, "no pass between +1 s and +5 s")
    Advance(0.1)
    local entry = addon.Journal:List()[1]
    M.check(entry and entry.visualID == 300, "caught at the +5 s pass")
    M.equal(addon.diagnostics.passes, 2, "one pass per delay")
    Advance(10)
    M.equal(addon.diagnostics.passes, 3, "+15 s pass ran once")
    M.equal(#builds, 0, "no full build")
    -- Quest reward links are candidates too.
    _G.GetNumQuestRewards = function() return 1 end
    _G.GetNumQuestChoices = function() return 0 end
    _G.GetQuestItemLink = function(kind, index) return kind == "reward" and index == 1 and M.ItemLink(505) or nil end
    world.owned[4001] = true
    M.FireEvent("QUEST_TURNED_IN", 1, 0, 0)
    Advance(1)
    M.equal(addon.Journal:GetCount(), 2, "quest reward journaled at +1 s")
    _G.GetNumQuestRewards, _G.GetNumQuestChoices, _G.GetQuestItemLink = nil, nil, nil
    Advance(20)
    M.equal(#builds, 0, "still no full build")
end

-- (4) UPDATED with no targeted change: at most one full build per 60 s; the
-- fallback still finds a change no candidate covered.
do
    local world = World()
    local addon, builds = Boot(world)
    world.owned[2002] = true -- no link anywhere: only a rebuild can see it
    for _ = 1, 60 do -- 180 s of UPDATED every 3 s
        M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
        M.FireEvent("BAG_UPDATE_DELAYED")
        Advance(3)
    end
    Advance(30)
    M.check(#builds >= 1, "fallback build ran")
    M.check(#builds <= 4, "at most one build per 60 s (" .. #builds .. ")")
    for index = 2, #builds do
        M.check(builds[index].t - builds[index - 1].t >= 60, "builds at least 60 s apart")
    end
    for _, build in ipairs(builds) do M.equal(build.reason, "fallback", "fallback reason") end
    M.equal(addon.Journal:GetCount(), 1, "fallback rebuild journaled the uncovered change")
    -- A throttled UPDATED stays pending and is served by the next burst
    -- once 60 s have passed; after that, bursts without UPDATED never fall back.
    M.FireEvent("BAG_UPDATE_DELAYED"); Advance(70)
    local count = #builds
    M.check(addon.collectionUpdatedAt == nil, "no UPDATED pending")
    for _ = 1, 10 do M.FireEvent("BAG_UPDATE_DELAYED"); Advance(70) end
    M.equal(#builds, count, "no fallback without UPDATED")
    -- Level-up and /ytm rebuild still build in full.
    M.FireEvent("PLAYER_LEVEL_UP")
    _G.SlashCmdList.YIBOTRANSMOG("rebuild")
    M.equal(builds[#builds - 1].reason, "level-up", "level-up builds")
    M.equal(builds[#builds].reason, "manual", "manual rebuild builds")
end

-- (5) Index:Finish releases the build-time data.
do
    local world = World()
    local addon = Boot(world)
    local Finish, released = addon.Index.Finish, nil
    addon.Index.Finish = function(index)
        local job = index.job
        Finish(index)
        released = job.lists == nil and job.order == nil and job.has == nil and job.dirty == nil
            and job.visuals == nil and job.sourceToVisual == nil and job.categories == nil
    end
    addon.Index:Build("manual")
    Advance(1)
    M.check(released == true, "job lists released after the build")
    M.check(addon.Index.job == nil, "no job retained")
    M.check(addon.Index:PeekVisual(200) ~= nil and addon.Index:GetVisualIDForSource(2001) == 200, "index still complete")
end

-- 0.1.4: loot lines with |cn quality colors or no color wrapper still yield links.
do
    local addon = M.Boot(M.NewWorld())
    local links = addon.Collection:ExtractItemLinks(
        "你获得了物品：|cnIQ2:|Hitem:6677::::::::|h[塑法魔杖]|h|r 和 |Hitem:2139::::::::|h[简易匕首]|h 以及 |cff1eff00|Hitem:25::::::::|h[短剑]|h|r", 8)
    M.equal(#links, 3, "loot links found for |cn, uncolored and |cff forms")
    M.check(links[1]:find("|Hitem:6677", 1, true) ~= nil, "first loot link is the |cn item")
end

M.finish("EventPathSpec")
