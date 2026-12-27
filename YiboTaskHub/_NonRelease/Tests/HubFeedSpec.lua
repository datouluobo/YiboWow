-- HubFeedSpec: the hub `display.feeds` v1 provider over the real Core
-- FloatingFeeds / FloatingFrames, fed by fake `action.opportunities`
-- providers (redo plan §5.1, §5.2, §8.3).
-- Covers: rows from opportunities, sections here / current / others (one row
-- per other character), short names, priority -> tone / attention, detail,
-- expiresAt, stable ids, "__more" footer, Activate left (map pin / open
-- source) / right (menu wired to Snooze) / more (panel), the collapsed
-- default on first registration and NotifyChanged on publish; MapPin native
-- and text fallbacks.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/HubFeedSpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("HubFeedSpec")
local Check = C.Check

local GUID = "Player-Hub-1"
local function Opp(id, interestID, extra)
    local value = { id = id, title = "T " .. id, interestID = interestID, kind = "buy", scope = "character", priority = 2 }
    for k, v in pairs(extra or {}) do value[k] = v end
    return value
end
local function Find(rows, id) for _, row in ipairs(rows) do if row.id == id then return row end end end
local function Has(list, text) for _, line in ipairs(list or {}) do if line == text then return true end end; return false end

for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target, { guid = GUID })
    local env, core, addon = hub.env, hub.core, hub.addon
    local Feed, O, L = addon.HubFeed, addon.Opportunities, function(...) return addon:T(...) end
    local FF, F = core.FloatingFrames, core.FloatingFeeds
    local currentID = core.Characters:GetCurrentID()

    -- Registration and collapsed default.
    Check(Feed.ref and addon.initialized, target .. ": hub feed registered at startup")
    local list = core.Contracts:List("display.feeds", { major = 1 })
    Check(#list == 1 and list[1].providerID == "YiboTaskHub:hub", target .. ": providerID YiboTaskHub:hub")
    local frameID = Feed:GetFrameID()
    Check(frameID and FF:IsCollapsed(frameID), target .. ": feed frame starts collapsed")
    Check(env[hub.sv].settings.hubFeedDefaulted == true, target .. ": collapsed default recorded once")
    FF:Expand(frameID)
    Check(not FF:IsCollapsed(frameID), target .. ": player can expand")
    Check(Feed:ApplyDefaultCollapse() == false and not FF:IsCollapsed(frameID), target .. ": default never re-applied")
    local describe = Feed:Describe()
    Check(describe.title == L("HUB.TITLE") and describe.defaultAnchor == "RIGHT" and type(describe.icon) == "string", target .. ": Describe")
    local info = F._info["YiboTaskHub:hub"]
    Check(info and info.title == L("HUB.TITLE") and info.defaultAnchor == "RIGHT", target .. ": Core accepted Describe")

    -- Characters for short names.
    local db = core.Database:GetDB()
    db.characters.byID["Player-Alt-2"] = { id = "Player-Alt-2", name = "Stormy", realm = "ProbeRealm", class = "MAGE" }
    db.characters.byID["Player-Alt-3"] = { id = "Player-Alt-3", name = "Shiny", realm = "ProbeRealm", class = "PRIEST" }
    if core.Characters.InvalidateAllCache then core.Characters:InvalidateAllCache() end
    Check(Feed.ShortName("Player-Alt-2") == "Stormy" and Feed.ShortName("Unknown-9") == "Unknown-9", target .. ": short names with id fallback")

    -- Opportunities.
    H.Owner(core, "FeedSource")
    local EXPIRY = hub.server + 600
    local long = "FeedSource:" .. string.rep("x", 80)
    local produce = function(request)
        local i, a = "FeedSource:all", "FeedSource:alts"
        local list = {
            Opp("here:1", i, { scope = "here", priority = 1, where = { uiMapID = 1415, npcID = 5, x = 0.4, y = 0.6, label = "Grim" },
                who = { currentID }, forWhom = { "Player-Alt-2" }, detail = { "sells A", "sells B" }, expiresAt = EXPIRY }),
            Opp("cur:1", i, { priority = 3, who = { currentID } }),
            Opp(long, i, { priority = 2 }),
            Opp("alt:1", a, { scope = "account", who = { "Player-Alt-2" } }),
            Opp("alt:2", a, { scope = "account", who = { "Player-Alt-2" }, priority = 1, title = "Stormy: T alt:2" }),
            Opp("alt:3", a, { scope = "account", who = { "Player-Alt-3" } }),
        }
        local enabled, result = {}, {}
        for _, interest in ipairs(request.interests) do enabled[interest.id] = true end
        for _, value in ipairs(list) do if enabled[value.interestID] then result[#result + 1] = value end end
        return result
    end
    local notified = 0
    core.Events:Register("BUSINESS_CONTRACT_CHANGED", {}, function(_, descriptor)
        if descriptor.providerID == "YiboTaskHub:hub" then notified = notified + 1 end
    end)
    local source = H.Provider(hub, "FeedSource", "FeedSource:opps", { triggers = { "zone" },
        types = { { id = "FeedSource:all", title = "All", defaultEnabled = true }, { id = "FeedSource:alts", title = "Alts", defaultEnabled = true } }, produce = produce })
    source.register()
    hub.run(1)
    Check(notified >= 1, target .. ": NotifyChanged when Opportunities publish")
    local result = Feed:GetRows({ limit = 12 })
    local rows = result.rows
    local here = Find(rows, "o:here:1")
    Check(here and here.section == L("HUB.SECTION.here") and here.attention == true and here.tone == "warn", target .. ": here row, priority 1 attention + warn tone")
    -- floating-display:2 Core: names leave the text and ride in forWhom (Core
    -- class-colours them); the place is the emphasis phrase.
    Check(Feed.RichRows() == true, target .. ": Core floating-display:2 detected")
    Check(here.text:find("Grim", 1, true) and not here.text:find("Stormy", 1, true)
        and here.forWhom and here.forWhom[1] == "Player-Alt-2" and here.emphasis == "Grim", target .. ": where label, forWhom ids, emphasis")
    local saved = Feed.RichRows
    Feed.RichRows = function() return false end
    local legacy = Feed:OpportunityRow({ title = "sells 3", where = { label = "Grim" }, who = { currentID }, forWhom = { "Player-Alt-2" } }, "here", currentID)
    Check(legacy.text:find(L("HUB.FOR", "Stormy"), 1, true) and legacy.forWhom == nil and legacy.emphasis == nil,
        target .. ": older Core keeps plain names in the text")
    Feed.RichRows = saved
    -- A title that already names the place is not prefixed again (Crafting
    -- vendor rows, 2026-12-19 Forever screenshot "塔琳·闪线 · 塔琳·闪线 在卖…").
    local named = Feed:OpportunityRow({ title = "Grim sells 3", where = { label = "Grim" }, who = { currentID }, forWhom = {} }, "here", currentID)
    local _, repeats = named.text:gsub("Grim", "")
    Check(repeats == 1, target .. ": where label not repeated when the title names it")
    local plain = Feed:OpportunityRow({ title = "sells 3", where = { label = "Grim" }, who = { currentID }, forWhom = {} }, "here", currentID)
    Check(plain.text == L("HUB.WHERE_TITLE", "Grim", "sells 3"), target .. ": where label prefixed otherwise")
    Check(here.who == nil, target .. ": current character alone is not repeated as who")
    Check(Has(here.detail, "sells A") and Has(here.detail, L("HUB.DETAIL_FOR", "Stormy")), target .. ": detail lines")
    Check(here.expiresAt == EXPIRY, target .. ": expiresAt forwarded")
    local cur = Find(rows, "o:cur:1")
    Check(cur and cur.section == L("HUB.SECTION.current") and cur.tone == "muted" and cur.attention == false, target .. ": current row, priority 3 muted")
    local hashed
    for _, row in ipairs(rows) do if row.id:sub(1, 3) == "o:#" then hashed = row end end
    Check(hashed and #hashed.id <= 64 and hashed.id == Feed.RowID("o:", long), target .. ": long ids hashed stably within 64 chars")
    local alt2, alt3 = Find(rows, "c:Player-Alt-2"), Find(rows, "c:Player-Alt-3")
    Check(alt2 and alt3 and alt2.section == L("HUB.SECTION.others"), target .. ": others summarized one row per character")
    Check(alt2.text == L("HUB.OTHERS_ROW", "T alt:2", 2) and alt2.attention == true and alt2.who[1] == "Player-Alt-2", target .. ": summary row text, attention, who")
    Check(#alt2.tooltip == 2 and alt2.tooltip[1].text == "T alt:2" and alt2.tooltip[2].text == "T alt:1",
        target .. ": one tooltip line per task, no repeated owner or summary")
    -- who/text split (2026-12-18): the character goes in `who` as a Core
    -- character ID, never baked into text, so Core draws the class-coloured name.
    Check(#alt2.who == 1 and not alt2.text:find("Stormy", 1, true) and not alt3.text:find("Shiny", 1, true)
        and alt3.who[1] == "Player-Alt-3", target .. ": others rows carry who IDs and name-free text")
    Check(#rows == 5 and result.total == 5 and result.attentionCount == 2, target .. ": totals")
    Check(rows[1].id == "o:here:1" and rows[#rows].section == L("HUB.SECTION.others"), target .. ": section order here -> current -> others")

    -- Core side: normalized rows, sections, "__more" footer.
    local stored = env.YiboCoreDB and core.Database:GetDB().settings.floatingDisplay.frames[frameID]
    stored.appearance = stored.appearance or {}; stored.appearance.maxRows = 3
    F:SetFrameVisible(frameID, true); F:MarkDirty("YiboTaskHub:hub"); hub.flush()
    F:Fetch("YiboTaskHub:hub")
    local view = F:GetRows(frameID, { now = hub.server })
    Check(view.state == "ok" and #view.rows == 3 and view.total == 5, target .. ": Core shows the limit")
    Check(view.more and view.more.id == "__more" and view.more.count == 2, target .. ": more footer counts the rest")
    Check(#view.sections == 2 and view.sections[1] == L("HUB.SECTION.here"), target .. ": Core sections")
    Check(view.rows[1].whoNames == nil and view.attentionCount >= 1, target .. ": Core row model")
    if core.FloatingFrames and core.FloatingFrames.WhoLabel then
        local label = core.FloatingFrames.WhoLabel(alt2)
        local r, g, b = core.Characters:GetDisplayColor(core.Characters:Get("Player-Alt-2"))
        local hex = string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
        Check(label == hex .. "Stormy|r", target .. ": Core resolves the who ID to the class-coloured name")
    end

    -- Activate: more -> panel.
    local opened
    local realOpen = addon.HubPanel.Open
    addon.HubPanel.Open = function(_, tab) opened = tab; return true end
    Check(F:Activate(frameID, "__more", "LeftButton").action == "panel" and opened == "now", target .. ": __more opens the hub panel")
    addon.HubPanel.Open = realOpen

    -- Activate left: map pin (native when supported, else text), else open source.
    local waypoint, tracked
    env.UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, x = x, y = y } end }
    env.C_SuperTrack = { SetSuperTrackedUserWaypoint = function(v) tracked = v end }
    env.C_Map.SetUserWaypoint = function(point) waypoint = point end
    env.C_Map.CanSetUserWaypointOnMap = function(m) return m == 1415 end
    local left = F:Activate(frameID, "o:here:1", "LeftButton")
    Check(left.action == "mapPin" and left.result == "native" and waypoint.uiMapID == 1415 and waypoint.x == 0.4 and tracked == true,
        target .. ": left click places a native waypoint")
    env.C_Map.SetUserWaypoint, env.C_Map.CanSetUserWaypointOnMap = nil, nil
    local before = #env.TEST_MESSAGES
    left = F:Activate(frameID, "o:here:1", "LeftButton")
    Check(left.result == "text" and #env.TEST_MESSAGES == before + 1 and env.TEST_MESSAGES[#env.TEST_MESSAGES]:find("40.0, 60.0", 1, true),
        target .. ": no waypoint API -> location text")
    Check(addon.MapPin:Place({ label = "only" }, "x") == "text" and addon.MapPin:Place({}, "x") == nil, target .. ": label-only and empty locations")
    env.C_Map.SetUserWaypoint = function(point) waypoint = point end
    env.C_Map.CanSetUserWaypointOnMap = function() return false end
    Check(addon.MapPin:Place({ uiMapID = 99, x = 0.1, y = 0.2 }, "x") == "text", target .. ": refused map falls back to text")
    env.C_Map.SetUserWaypoint, env.C_Map.CanSetUserWaypointOnMap, env.UiMapPoint, env.C_SuperTrack = nil, nil, nil, nil
    local cur1 = F:Activate(frameID, "o:cur:1", "LeftButton")
    Check(cur1.action == "openSource" and source.activations[#source.activations].opportunityID == "cur:1"
        and source.activations[#source.activations].action == "openSource", target .. ": no location -> source Activate(openSource)")
    Check(F:Activate(frameID, "c:Player-Alt-2", "LeftButton") == nil, target .. ": rows beyond the shown limit are not activatable via Core")
    local summary = Feed:Activate({ rowID = "c:Player-Alt-2", button = "LeftButton" })
    Check(summary.action == "panel", target .. ": character summary row opens the panel")
    Check(Feed:Activate({ rowID = "nope" }) == nil, target .. ": unknown row refused")

    -- Activate right: context menu wired to Snooze.
    addon.Context.last = addon.Context.last or {}
    addon.Context.last.uiMapID = 1415
    local menu = F:Activate(frameID, "o:here:1", "RightButton")
    Check(menu.action == "menu" and Feed.menu and Feed.menu:IsShown(), target .. ": right click opens the menu")
    local labels = {}
    for _, item in ipairs(Feed.menuItems) do labels[#labels + 1] = item.label end
    for _, key in ipairs({ "MENU.SNOOZE_SESSION", "MENU.SNOOZE_HOUR", "MENU.SNOOZE_TOMORROW", "MENU.IGNORE", "MENU.ZONE_SKIP",
        "MENU.ZONE_BLOCK", "MENU.INTEREST_OFF", "MENU.OPEN_SOURCE" }) do
        Check(Has(labels, L(key)), target .. ": menu has " .. key)
    end
    local shownButtons = 0
    for _, button in ipairs(Feed.menu.buttons) do if button:IsShown() then shownButtons = shownButtons + 1 end end
    Check(shownButtons == 8, target .. ": menu renders 8 actions")
    local Theme = core.UITheme
    Check(Feed.menu.buttons[1]:GetHeight() == Theme.MenuRow.height and Feed.menu.buttons[1].label.fontSize == Theme.Font.body,
        target .. ": flat Core menu rows")
    -- 2026-12-19 Forever: a press on a row (GLOBAL_MOUSE_DOWN, no MouseIsOver
    -- global) must not close the menu before the row's OnClick.
    Check(env.MouseIsOver == nil, target .. ": MouseIsOver global absent")
    env.TEST_MOUSE_OVER = Feed.menu.buttons[1]
    hub.event("GLOBAL_MOUSE_DOWN", "LeftButton"); hub.run(0)
    Check(Feed.menu:IsShown(), target .. ": press on a row keeps the menu open")
    env.TEST_MOUSE_OVER = nil
    Feed.menu.buttons[1].scripts.OnClick(Feed.menu.buttons[1])
    Check(not Feed.menu:IsShown() and addon.Snooze.session["buy:here:1"], target .. ": 本次登录内 snoozes for the session")
    hub.run(1)
    Check(Find(Feed:GetRows({ limit = 12 }).rows, "o:here:1") == nil, target .. ": snoozed row leaves the feed")
    addon.Snooze:Restore("snoozed", "buy:here:1"); hub.run(1)
    Feed:OpenMenu(Find(O:GetSnapshot().groups.current, "cur:1") or { id = "cur:1", kind = "buy", title = "T cur:1", interestID = "FeedSource:all", scope = "character" })
    local zoneSkip
    for _, item in ipairs(Feed.menuItems) do if item.id == "zone-skip" then zoneSkip = item end end
    Check(zoneSkip.disabled == true, target .. ": zone items disabled outside the here group")
    local hereOpp
    for _, opportunity in ipairs(O:GetSnapshot().groups.here) do if opportunity.id == "here:1" then hereOpp = opportunity end end
    Feed:OpenMenu(hereOpp)
    hub.event("GLOBAL_MOUSE_DOWN", "LeftButton")
    Check(Feed.menu:IsShown(), target .. ": outside press closes only after the deferred check")
    hub.run(0)
    Check(not Feed.menu:IsShown(), target .. ": outside press closes the menu")
    Feed:OpenMenu(hereOpp)
    Check(Feed:RunMenuItem("snooze-1h") and addon.db.snooze.snoozed["buy:here:1"].untilAt == hub.server + 3600, target .. ": 1 小时")
    addon.Snooze:Restore("snoozed", "buy:here:1")
    Feed:OpenMenu(hereOpp)
    Check(Feed:RunMenuItem("snooze-tomorrow") and addon.db.snooze.snoozed["buy:here:1"].untilAt > hub.server, target .. ": 明天")
    addon.Snooze:Restore("snoozed", "buy:here:1")
    Feed:OpenMenu(hereOpp); Feed:RunMenuItem("ignore")
    Check(addon.db.snooze.ignored["buy:here:1"], target .. ": 忽略此条")
    addon.Snooze:Restore("ignored", "buy:here:1")
    Feed:OpenMenu(hereOpp); Feed:RunMenuItem("zone-skip")
    Check(addon.Snooze.zoneSkips[1415], target .. ": 本区域本次不提醒")
    addon.Snooze:Restore("zone", 1415)
    Feed:OpenMenu(hereOpp); Feed:RunMenuItem("zone-block")
    Check(addon.db.snooze.zonesBlocked[1415], target .. ": 本区域永久不提醒")
    addon.Snooze:Restore("zone", 1415)
    local activations = #source.activations
    Feed:OpenMenu(hereOpp); Feed:RunMenuItem("open-source")
    Check(#source.activations == activations + 1, target .. ": 打开来源")
    Feed:OpenMenu(hereOpp); Feed:RunMenuItem("interest-off")
    Check(addon.Interests:IsEnabled("FeedSource:all") == false, target .. ": 不再提醒这一类")
    hub.run(1)
    Check(#Feed:GetRows({}).rows == 2 and not Find(Feed:GetRows({}).rows, "o:cur:1"), target .. ": disabled interest leaves the feed")
    addon.Interests:SetEnabled("FeedSource:all", true); hub.run(1)
    Check(#Feed:GetRows({}).rows == 5, target .. ": re-enabled interest returns")

    -- Reload with the saved store: the default stays consumed and the
    -- expanded state the player chose is kept.
    local coreSaved = core.Database:GetDB()
    Check(coreSaved.settings.floatingDisplay.frames[frameID].collapsed == nil, target .. ": expanded state persisted in Core")
end

C.Done()
