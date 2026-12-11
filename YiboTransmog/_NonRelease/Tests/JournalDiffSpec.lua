-- YiboTransmog journal snapshot-diff spec: entries are recorded without
-- TRANSMOG_COLLECTION_SOURCE_ADDED (client 1.60.1.71346 does not send it),
-- the event and diff paths never double-record, the owned set is persisted and
-- a later session records what it finds at login (detected = true), the
-- first-ever boot only freezes the baseline, hidden visuals never count and a
-- 0.1.0 save without the new field still loads.
-- Run from the repository root: lua YiboTransmog/_NonRelease/Tests/JournalDiffSpec.lua
local M = dofile("YiboTransmog/_NonRelease/Tests/Mocks.lua")

local function World()
    local w = M.NewWorld()
    M.AddAppearance(w, 1, 100, { { id = 1001, itemID = 501, subclassID = 2, owned = true } }, { usable = true })
    M.AddAppearance(w, 1, 200, { { id = 2001, itemID = 502, subclassID = 4 }, { id = 2002, itemID = 503, subclassID = 4 } })
    M.AddAppearance(w, 1, 300, { { id = 3001, itemID = 504, subclassID = 4 } })
    M.AddAppearance(w, 1, 900, { { id = 9001, itemID = 509, subclassID = 4 } }, { hide = true })
    return w
end

local function Boot(world, options)
    options = options or {}
    local addon, core = M.Boot(world, nil, { now = options.now or M.At(2026, 12, 10, 18), db = options.db })
    M.check(addon:Initialize(), "initialize")
    M.RunTimers()
    return addon, core
end

-- (a) No SOURCE_ADDED, only TRANSMOG_COLLECTION_UPDATED: recorded after the debounce.
do
    local world = World()
    local addon = Boot(world)
    local baseline = addon.Journal:GetBaseline()
    M.equal(baseline.appearances, 1, "baseline frozen at first build")
    M.now = M.now + 600
    world.owned[2001] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    M.FireEvent("CHAT_MSG_LOOT", "You receive loot")
    M.FireEvent("BAG_UPDATE_DELAYED")
    M.equal(addon.Journal:GetCount(), 0, "nothing recorded before the debounce")
    M.RunTimers()
    local list = addon.Journal:List()
    M.equal(#list, 1, "UPDATED alone records one entry")
    local entry = list[1]
    M.check(entry and entry.visualID == 200 and entry.sourceID == 2001, "entry uses the owned representative source")
    M.check(entry and entry.newAppearance == true, "new appearance")
    M.check(entry and entry.detected == nil, "in-session diff is not flagged detected")
    M.equal(entry and entry.at, M.now, "stamped at detection")
    M.equal(entry and entry.itemID, 502, "item of the representative source")
    -- No item link names visual 200, so no targeted pass can see it: the
    -- fallback rebuild (UPDATED with no targeted change) records it.
    M.equal(addon.Index.lastBuild.reason, "fallback", "fallback rebuild ran")
    M.equal(addon.diagnostics.fallbackBuilds, 1, "one fallback build")
    M.equal(addon.diagnostics.recorded.diff, 1, "diff path counted")
    M.equal(addon.diagnostics.updated, 1, "UPDATED counted")
    M.equal(addon.diagnostics.sourceAdded, 0, "no SOURCE_ADDED counted")
    -- Nothing new: a further burst records nothing and does not rebuild.
    M.FireEvent("LOOT_CLOSED"); M.FireEvent("QUEST_TURNED_IN", 1, 0, 0)
    M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "no duplicate on later bursts")
    M.equal(addon.diagnostics.fallbackBuilds, 1, "loot / quest bursts never rebuild")
    -- A second source of an already-owned appearance is not new for the diff.
    world.owned[2002] = true
    M.FireEvent("TRANSMOG_COLLECTION_ITEM_UPDATE"); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "extra source of an owned appearance not recorded by the diff")
    -- The page shows it with the source-based method, not 登录时发现.
    local cells = addon.Pages.tabs.journal.EntryCells(entry)
    M.check(not cells[4]:find("登录时发现", 1, true), "in-session row keeps the source-based method")
end

-- (b) SOURCE_ADDED and UPDATED both fire: one entry, whichever comes first.
do
    local world = World()
    local addon = Boot(world)
    -- Event first, then the diff.
    M.now = M.now + 60
    world.owned[2001] = true
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 2001)
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "event then diff: one entry")
    M.equal(addon.diagnostics.recorded.event, 1, "recorded by the event path")
    M.equal(addon.diagnostics.recorded.diff, 0, "diff skipped the covered visual")
    -- Diff first, then a late event for the same source and visual.
    M.now = M.now + 60
    world.owned[3001] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED")
    M.RunTimers()
    M.equal(addon.Journal:GetCount(), 2, "diff recorded the second appearance")
    M.FireEvent("TRANSMOG_COLLECTION_SOURCE_ADDED", 3001)
    M.RunTimers()
    M.equal(addon.Journal:GetCount(), 2, "late event for the same source not recorded twice")
    M.equal(addon.diagnostics.lastReject, "event:duplicate", "rejection reason reported")
    local newCount = 0
    for _, entry in ipairs(addon.Journal:List()) do if entry.newAppearance then newCount = newCount + 1 end end
    M.equal(newCount, 2, "each appearance counted once")
    M.equal(addon.diagnostics.sourceAdded, 2, "SOURCE_ADDED counted")
    -- Status shows the diagnostics without missing keys.
    M.printed = {}
    _G.SlashCmdList.YIBOTRANSMOG("status")
    local text = table.concat(M.printed, "\n")
    M.check(text:find("SOURCE_ADDED 2", 1, true) ~= nil, "status SOURCE_ADDED count")
    M.check(text:find("event:duplicate", 1, true) ~= nil, "status last rejection")
    M.check(not text:find("%[YiboTransmog:"), "status keys present")
end

-- (c) Owned set persisted; a later session finds one extra visual at login.
do
    local world = World()
    local install = M.At(2026, 12, 1, 18)
    local addon = Boot(world, { now = install })
    M.equal(#addon.Store:GetOwnedVisuals(), 1, "owned set saved at first build")
    M.equal(addon.Store:GetOwnedVisuals()[1], 100, "owned set holds the owned visual only (hidden excluded)")
    M.equal(addon.Journal:GetCount(), 0, "first-ever build records nothing")
    local saved = M.DeepCopy(_G.YiboTransmogForeverDB)
    -- Offline (or SOURCE_ADDED missed and logged out before any burst): 300 collected.
    local world2 = World()
    world2.owned[3001] = true
    local later = M.At(2026, 12, 5, 20)
    local addon2 = Boot(world2, { now = later, db = saved })
    local list = addon2.Journal:List()
    M.equal(#list, 1, "one detected entry")
    local entry = list[1]
    M.check(entry and entry.visualID == 300 and entry.detected == true, "entry flagged detected")
    M.equal(entry and entry.at, later, "stamped at detection, no fabricated date")
    M.check(entry and entry.newAppearance == true, "detected new appearance")
    M.equal(addon2.Journal:GetBaseline().at, install, "baseline stamp unchanged")
    M.equal(addon2.Journal:GetBaseline().appearances, 1, "baseline count unchanged")
    M.equal(addon2.diagnostics.recorded.login, 1, "login path counted")
    M.equal(#addon2.Store:GetOwnedVisuals(), 2, "saved set updated")
    -- Login provenance is preserved separately from the item source.
    local journalTab = addon2.Pages.tabs.journal
    local cells, _, note = journalTab.EntryCells(entry)
    M.equal(cells[4], "世界掉落", "source column keeps the item source at login")
    M.equal(note, "登录时发现", "login note in Chinese")
    _G.YiboCore.language = "en"
    _, _, note = journalTab.EntryCells(entry)
    M.equal(note, "Found at login", "login note in English")
    _G.YiboCore.language = "zh"
    -- Reloading again in the same world does not repeat it.
    local saved2 = M.DeepCopy(_G.YiboTransmogForeverDB)
    local addon3 = Boot(world2, { now = later + 60, db = saved2 })
    M.equal(addon3.Journal:GetCount(), 1, "reload keeps the one detected entry")
    M.equal(addon3.diagnostics.recorded.login, 0, "nothing new at the second login")
end

-- (c2) Reload in the same world with nothing new: no detected entries.
do
    local world = World()
    local addon = Boot(world)
    world.owned[2001] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED"); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "in-session entry")
    local saved = M.DeepCopy(_G.YiboTransmogForeverDB)
    local addon2 = Boot(world, { db = saved })
    M.equal(addon2.Journal:GetCount(), 1, "reload adds no detected entry")
    M.equal(addon2.diagnostics.recorded.login, 0, "nothing found at login")
end

-- (d) First-ever boot: baseline only, even with many owned appearances.
do
    local world = World()
    world.owned[2001], world.owned[3001] = true, true
    local addon = Boot(world)
    M.equal(addon.Journal:GetCount(), 0, "first boot records no entries")
    M.equal(addon.Journal:GetBaseline().appearances, 3, "everything goes to the baseline")
    M.equal(addon.diagnostics.recorded.login + addon.diagnostics.recorded.diff, 0, "no diff/login records")
end

-- (e) Hidden visual never recorded, by any path.
do
    local world = World()
    local addon = Boot(world)
    world.owned[9001] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED"); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 0, "hidden visual not recorded by the diff")
    local saved = M.DeepCopy(_G.YiboTransmogForeverDB)
    local world2 = World(); world2.owned[9001] = true
    local addon2 = Boot(world2, { db = saved })
    M.equal(addon2.Journal:GetCount(), 0, "hidden visual not recorded at login")
    for _, id in ipairs(addon2.Store:GetOwnedVisuals()) do M.check(id ~= 900, "hidden visual not in the saved set") end
end

-- (f) A 0.1.0 save (schema 1, no ownedVisuals) loads; it starts the set
-- without fabricating entries; malformed sets are refused untouched.
do
    local old = { schema = 1, clientScope = { target = "Forever", projectID = 18 }, settings = {},
        journal = { entries = {}, nextID = 1, baseline = { at = M.At(2026, 12, 1, 18), appearances = 1, nextID = 1 } },
        usage = {}, indexMeta = {} }
    local world = World()
    world.owned[3001] = true -- gained while 0.1.0 could not see it: unknowable, not fabricated
    local addon = Boot(world, { db = old })
    M.check(addon.Store:IsReady(), "old save adopted")
    M.equal(addon.Journal:GetCount(), 0, "no entries fabricated for an old save")
    M.equal(#addon.Store:GetOwnedVisuals(), 2, "owned set started")
    M.equal(addon.Journal:GetBaseline().appearances, 1, "old baseline untouched")
    -- From now on the diff works.
    world.owned[2001] = true
    M.FireEvent("TRANSMOG_COLLECTION_UPDATED"); M.RunTimers()
    M.equal(addon.Journal:GetCount(), 1, "diff works after upgrade")
    -- Store validation of the new optional fields.
    local Store = addon.Store
    M.check(Store:ValidOwnedVisuals(nil), "absent set valid")
    M.check(Store:ValidOwnedVisuals({}), "empty set valid")
    M.check(Store:ValidOwnedVisuals({ 1, 5, 9 }), "ascending set valid")
    M.check(not Store:ValidOwnedVisuals({ 5, 1 }), "unsorted set refused")
    M.check(not Store:ValidOwnedVisuals({ 1, 1 }), "duplicate refused")
    M.check(not Store:ValidOwnedVisuals({ 1, "x" }), "non-ID refused")
    M.check(not Store:ValidOwnedVisuals({ [1] = 1, [3] = 3 }), "sparse refused")
    M.check(not Store:ValidOwnedVisuals("x"), "non-table refused")
    M.check(Store:ValidEntry({ id = 1, sourceID = 1, at = 1, detected = true }), "detected entry valid")
    M.check(not Store:ValidEntry({ id = 1, sourceID = 1, at = 1, detected = "yes" }), "non-boolean detected refused")
    local bad = M.DeepCopy(_G.YiboTransmogForeverDB)
    bad.ownedVisuals = { 3, 2 }
    local addonBad = M.Boot(World(), nil, { db = bad })
    M.check(not addonBad:Initialize(), "corrupt owned set refused")
    M.check(_G.YiboTransmogForeverDB == bad and bad.ownedVisuals[1] == 3, "corrupt owned set left untouched")
    -- NewDB carries the field and validates.
    M.check(Store:Validate(Store:NewDB()), "new db validates")
    M.check(type(Store:NewDB().ownedVisuals) == "table", "new db has the owned set")
end

M.finish("JournalDiffSpec")
