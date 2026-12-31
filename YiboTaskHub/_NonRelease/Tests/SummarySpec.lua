-- SummarySpec: the read-only account summary page (redo plan §5.3, §7.2,
-- Common/Summary.lua) registered on Core's real AccountView as "taskhub".
-- Covers: page registration on both targets (id matches Core's
-- AddonCatalog accountPageID; catalog lists TaskHub for Mists and Forever);
-- 全部角色 rows from Core's admitted characters (hidden characters
-- excluded) with needs progress, opportunity count and top item; the
-- "worth logging in" score (3 x priority-1 + priority-2 + 2 x expiring
-- within 24 h) ordering, ties in Core character order; 全部备忘 grouped by
-- character with unassigned last; row click opens the hub panel at the
-- character (现在 filtered) or note (需求 highlighted); view switch; the
-- real Core page Create/Refresh path renders and refreshes on changes.
-- Run from the workspace root: lua YiboTaskHub/_NonRelease/Tests/SummarySpec.lua
local H = dofile("YiboTaskHub/_NonRelease/Tests/Harness.lua")
local C = H.Checker("SummarySpec")
local Check = C.Check

local GUID = "Player-Hub-1"
local ALT, ALT3, ALT4 = "Player-Alt-2", "Player-Alt-3", "Player-Alt-4"
local function Opp(id, extra)
    local value = { id = id, title = "T " .. id, interestID = "SumSource:all", kind = "info", scope = "account", priority = 2 }
    for k, v in pairs(extra or {}) do value[k] = v end
    return value
end
local function Find(rows, id) for _, row in ipairs(rows or {}) do if row.id == id then return row end end end
local function Order(rows)
    local ids = {}
    for _, row in ipairs(rows) do if row.kind == "item" then ids[#ids + 1] = row.id end end
    return table.concat(ids, ",")
end

for _, target in ipairs({ "Mists", "Forever" }) do
    local hub = H.Boot(target, { guid = GUID })
    local core, addon = hub.core, hub.addon
    local Summary, Needs, Panel, View = addon.Summary, addon.Needs, addon.HubPanel, core.AccountView
    local L = function(...) return addon:T(...) end

    -- Registration: same page id Core's catalog uses for this target.
    local catalog
    for _, entry in ipairs(core.AddonCatalog) do if entry.name == "YiboTaskHub" then catalog = entry end end
    Check(catalog and catalog.accountPageID == "taskhub", target .. ": Core catalog lists TaskHub with page taskhub on this target")
    Check(Summary.page and View._pages.taskhub and View._pages.taskhub.addonName == "YiboTaskHub", target .. ": page registered on Core AccountView")
    Check(View._pages.taskhub.title == L("HUB.TITLE"), target .. ": page title")
    Check(core.Registry:Get("YiboTaskHub") and Summary:Register() == true, target .. ": registration idempotent")

    -- Standalone entry: one Core business entry bound to the page, all
    -- channels off by default; the player can turn each one on.
    local entryCount = 0
    for _, item in pairs(core.Entry.businessEntries) do if item.addonName == "YiboTaskHub" then entryCount = entryCount + 1 end end
    local hubEntry = core.Entry:GetBusinessEntryByPageID("taskhub")
    Check(entryCount == 1 and hubEntry and hubEntry.id == "yth" and Summary.entry == hubEntry, target .. ": one entry yth bound to taskhub")
    Check(hubEntry.icon == "Interface\\AddOns\\YiboTaskHub\\Media\\YiboTaskHubIcon" and hubEntry.text == L("HUB.TITLE")
        and hubEntry.brokerName == "YiboTaskHub", target .. ": entry icon, text and Broker name")
    local channels = core.Entry:GetEntryChannels("yth")
    Check(not channels.minimap and not channels.broker and not channels.builtinBar, target .. ": entry channels default off")
    Check(core.Entry:SetEntryChannel("yth", "minimap", true) and hubEntry.button and hubEntry.button:IsShown(), target .. ": minimap channel")
    Check(core.Entry:SetEntryChannel("yth", "broker", true) and hubEntry.broker and hubEntry.broker.type == "launcher", target .. ": Broker channel")
    Check(core.Entry:SetEntryChannel("yth", "builtinBar", true), target .. ": built-in bar channel")
    hubEntry.button:Fire("OnClick", "LeftButton")
    Check(View.activePageID == "taskhub", target .. ": left click opens the taskhub page")
    for _, key in ipairs({ "minimap", "broker", "builtinBar" }) do core.Entry:SetEntryChannel("yth", key, false) end

    -- Characters: current + three alts; ALT4 hidden in Core (not admitted).
    local db = core.Database:GetDB()
    db.characters.byID[ALT] = { id = ALT, name = "Shiny", realm = "ProbeRealm", class = "MAGE", level = 90, lastSeenAt = 300 }
    db.characters.byID[ALT3] = { id = ALT3, name = "Stormy", realm = "ProbeRealm", class = "WARRIOR", level = 90, lastSeenAt = 200 }
    db.characters.byID[ALT4] = { id = ALT4, name = "Hidden", realm = "ProbeRealm", class = "PRIEST", level = 90, lastSeenAt = 100 }
    if core.Characters.InvalidateAllCache then core.Characters:InvalidateAllCache() end
    View:GetSettings().hiddenCharacters[ALT4] = true

    H.Owner(core, "SumSource")
    H.Targets(hub, "SumSource", "SumSource:items")
    local needAlt = Needs:Add({ providerID = "SumSource:items", objectID = 11, scope = { mode = "character", characterID = ALT }, conditions = { count = 1 } })
    Needs:Add({ providerID = "SumSource:items", objectID = 12, scope = { mode = "character", characterID = ALT }, conditions = { count = 1 } })
    local needCur = Needs:Add({ providerID = "SumSource:items", objectID = 13, scope = { mode = "character", characterID = GUID }, conditions = { count = 1 } })
    addon.db.needs.byID[needAlt.id].state = "completed"

    local now = hub.server
    -- Scores: ALT3 = 1 high (3) + 1 expiring normal (1 + 2) = 6
    --         ALT  = 2 high (6) + 1 low (0)              = 6 -> tie with ALT3
    --         GUID = here (no who) normal 1 + 1 normal   = 2
    --         ALT4 = hidden, never listed.
    local produce = function()
        return {
            Opp("a3:high", { who = { ALT3 }, priority = 1, title = "Collect · " .. string.rep("材料", 16) }),
            Opp("a3:exp", { who = { ALT3 }, priority = 2, expiresAt = now + 3600 }),
            Opp("a2:h1", { who = { ALT }, priority = 1, expiresAt = now + 86400 * 5 }),
            Opp("a2:h2", { who = { ALT }, priority = 1, expiresAt = now + 86400 * 2 }),
            Opp("a2:low", { who = { ALT }, priority = 3 }),
            Opp("here", { scope = "here", priority = 2 }),
            Opp("cur", { scope = "character", priority = 2, needID = needCur.id }),
            Opp("hidden", { who = { ALT4 }, priority = 1 }),
        }
    end
    local source = H.Provider(hub, "SumSource", "SumSource:opps", { triggers = { "zone" }, needs = true,
        types = { { id = "SumSource:all", title = "All", defaultEnabled = true } }, produce = produce })
    source.register(); hub.run(1)
    addon.Context:Queue("refresh", { all = true }); hub.run(1)

    -- Score weights.
    Check(Summary.WEIGHTS.high == 3 and Summary.WEIGHTS.normal == 1 and Summary.WEIGHTS.expiring == 2 and Summary.EXPIRING_WINDOW == 86400,
        target .. ": documented weights")
    local score = Summary:Score({ { priority = 1 }, { priority = 2, expiresAt = now + 10 }, { priority = 3, expiresAt = now + 90000 } }, now)
    Check(score == 3 + 1 + 2, target .. ": score = 3*p1 + p2 + 2*expiring(24h); p3 and later expiry add nothing")

    -- Show the real Core page.
    View:Toggle("taskhub"); hub.flush()
    Check(View.frame and View.frame:IsShown() and View.activePageID == "taskhub", target .. ": Core account window shows the page")
    local instance = View.frame.instances.taskhub
    Check(instance and instance.tabs and instance.tabs.activeID == "characters", target .. ": Create built the view tabs; 全部角色 default")
    local rows = Summary.lastRows
    local function Score(id) return Find(rows, "character:" .. id).score end
    Check(Find(rows, "character:" .. ALT4) == nil, target .. ": Core-hidden character not admitted")
    Check(Score(ALT3) == 6 and Score(ALT) == 6 and Score(GUID) == 2, target .. ": per-character scores")
    -- Tie order follows Core's character order for the page.
    local coreOrder = {}
    for index, character in ipairs(View:BuildContext(View._pages.taskhub).characters) do coreOrder[character.id] = index end
    local first, second = coreOrder[ALT] < coreOrder[ALT3] and ALT or ALT3, coreOrder[ALT] < coreOrder[ALT3] and ALT3 or ALT
    Check(Order(rows) == "character:" .. first .. ",character:" .. second .. ",character:" .. GUID, target .. ": sorted by score, ties in Core order")
    local altRow = Find(rows, "character:" .. ALT)
    Check(altRow.model.needs.total == 2 and altRow.model.needs.completed == 1 and altRow.model.opportunities == 3, target .. ": needs progress and opportunity count")
    Check(altRow.sub:find(L("SUMMARY.NEEDS", 1, 2), 1, true) and altRow.sub:find(L("SUMMARY.OPPORTUNITIES", 3), 1, true), target .. ": row text shows progress and count")
    Check(altRow.model.top == "T a2:h2" and altRow.sub:find(L("SUMMARY.TOP", "T a2:h2"), 1, true), target .. ": top item = highest priority, soonest expiry")
    Check(Find(rows, "character:" .. ALT3).model.expiring == 1 and Find(rows, "character:" .. ALT3).sub:find(L("SUMMARY.EXPIRING", 1), 1, true), target .. ": expiring count shown")
    local curRow = Find(rows, "character:" .. GUID)
    Check(curRow.model.opportunities == 2 and curRow.model.needs.active == 1, target .. ": opportunities without doers count for the logged-in character")
    Check(Order(rows):find(GUID, 1, true) and #instance.pool >= 3 and instance.pool[1].shown, target .. ": rows rendered in the Core page")

    if target == "Forever" then
        local theme = core.UITheme
        for id, button in pairs(instance.tabs.buttons) do
            local measured = theme:MeasureText(theme.Font.body, L("SUMMARY.VIEW." .. id))
            Check(button:GetHeight() == 34 and button:GetWidth() == math.max(112, measured + 32), "Core business tab size")
        end
        hub.env.CUSTOM_CLASS_COLORS = { MAGE = { r = 0.2, g = 0.6, b = 1 } }
        db.characterDisplay = db.characterDisplay or {}
        db.characterDisplay[ALT] = { shortName = "Ice" }
        for _, widget in ipairs(instance.pool) do
            widget.stripe.SetColorTexture = function(self, ...) self.fill = table.concat({ ... }, ",") end
            widget.identity.SetTextColor = function(self, ...) self.rgb = table.concat({ ... }, ",") end
        end
        for _, width in ipairs({ 1280, 920, 240, 920 }) do
            instance.scroll:SetWidth(width)
            View._pages.taskhub.Refresh(instance, View:BuildContext(View._pages.taskhub))
            local firstWidget = instance.pool[1]
            for i, row in ipairs(Summary.lastRows) do
                local w = instance.pool[i]
                Check(w.identity:GetText() == row.text and table.concat({ w.progress:GetText(), w.counts:GetText(), w.action:GetText() }, " · ") == row.sub,
                    "all summary fields preserved")
                Check(w.progress.points[1][4] == firstWidget.progress.points[1][4] and w.action.points[1][4] == firstWidget.action.points[1][4], "shared column stops")
                if row.model.characterID == ALT then
                    Check(w.identity:GetText() == "Ice" and w.identity.rgb == "0.2,0.6,1", "short name and Core class color")
                end
                local fill = table.concat(theme:GetDataRowColor(i), ",")
                Check(w.stripe:IsShown() and w.stripe.fill == fill, "Core row stripe")
                w:Fire("OnEnter")
                Check(w.stripe.fill == table.concat(theme.Colors.toolbar, ",") and w.stripe.fill ~= fill, "hover highlights row")
                w:Fire("OnLeave")
                Check(w.stripe.fill == fill, "hover restores stripe")
                if width == 240 then
                    Check(w.action.points[1][5] <= w.counts.points[1][5] - w.counts:GetStringHeight(), "action below counts")
                else
                    local right = 0
                    for _, label in ipairs({ w.identity, w.progress, w.counts, w.action }) do
                        Check(label.points[1][5] == w.identity.points[1][5] and label.points[1][4] > right, "four separate columns on one row")
                        right = label.points[1][4] + label:GetWidth()
                    end
                    Check(w.counts.points[1][4] == firstWidget.counts.points[1][4], "shared counts column")
                    Check(width ~= 1280 or w:GetHeight() == theme.Size.standard, "single line at full width")
                end
                for _, label in ipairs({ w.identity, w.progress, w.counts, w.action }) do
                    Check(label.points[1][4] + label:GetWidth() <= width and -label.points[1][5] + label:GetStringHeight() <= w:GetHeight(), "text fits row")
                end
                if row.model.characterID == ALT3 then
                    print("TaskHub", width, w.progress.points[1][4], w.action.points[1][4], w:GetHeight())
                    Check(width ~= 240 or w.action:GetStringHeight() > core.UITheme.Font.body, "long action wraps")
                end
            end
        end
    else
        Check(not instance.pool[1].identity and instance.pool[1].sub:GetText() == rows[1].sub, "Mists retains original summary")
    end

    -- Row click -> hub panel 现在 filtered to that character.
    Check(Summary:Open("character:" .. ALT3) == true and Panel:IsShown() and Panel.tab == "now" and Panel.characterFilter == ALT3,
        target .. ": character row opens the hub panel at that character")
    local shown = {}
    for _, row in ipairs(Panel.lastRows) do if row.id and row.id:find("^opp:") then shown[#shown + 1] = row.id end end
    table.sort(shown)
    Check(table.concat(shown, ",") == "opp:a3:exp,opp:a3:high", target .. ": panel 现在 lists only that character's items")
    Check(Find(Panel.lastRows, "character-filter") ~= nil, target .. ": panel shows the character filter")
    Panel:Run("character-filter", "clear")
    Check(Panel.characterFilter == nil and Find(Panel.lastRows, "character-filter") == nil and Find(Panel.lastRows, "opp:a2:h1") ~= nil,
        target .. ": filter can be cleared")
    Summary:Open("character:" .. GUID)
    Check(Find(Panel.lastRows, "opp:here") and Find(Panel.lastRows, "opp:cur") and not Find(Panel.lastRows, "opp:a2:h1"), target .. ": current character keeps here / own items")
    Panel:Close()
    Check(Panel.characterFilter == nil, target .. ": closing the panel drops the filter")
    -- The widget click path runs the same action.
    instance.pool[1].scripts.OnClick(instance.pool[1])
    Check(Panel:IsShown() and Panel.characterFilter == first, target .. ": clicking the first row widget opens its character")
    Panel:Close()

    -- 全部备忘: grouped by character in Core order, unassigned last.
    local n1 = Needs:AddNote("bank the ore", ALT3)
    local n2 = Needs:AddNote("buy flasks")
    local n3 = Needs:AddNote("level fishing", ALT)
    local n4 = Needs:AddNote("hidden alt chore", ALT4)
    Needs:SetNoteDone(n3.id, true)
    instance.tabs.buttons.notes.scripts.OnClick(instance.tabs.buttons.notes)
    hub.flush()
    Check(Summary.view == "notes" and instance.tabs.activeID == "notes", target .. ": view switch to 全部备忘")
    if target == "Forever" then
        Check(instance.pool[1].text:IsShown() and not instance.pool[1].action:IsShown()
            and not instance.pool[1].stripe:IsShown(), "notes reuse rows without stale actions or stripes")
    end
    rows = Summary.lastRows
    local sections = {}
    for _, row in ipairs(rows) do if row.kind == "section" then sections[#sections + 1] = row.id end end
    local expected = coreOrder[ALT] < coreOrder[ALT3] and ("group:" .. ALT .. ",group:" .. ALT3) or ("group:" .. ALT3 .. ",group:" .. ALT)
    Check(table.concat(sections, ",") == expected .. ",group:-", target .. ": groups in Core character order, unassigned last")
    Check(Find(rows, "note:" .. n4.id) == nil, target .. ": notes of a non-admitted character not listed")
    Check(Find(rows, "note:" .. n3.id).sub == L("SUMMARY.DONE") and Find(rows, "note:" .. n2.id).text == "buy flasks", target .. ": done notes marked, text shown")
    Check(Find(rows, "group:-").text == L("SUMMARY.UNASSIGNED"), target .. ": unassigned group title")
    Check(Summary:Open("note:" .. n1.id) == true and Panel.tab == "needs" and Panel.focusNote == n1.id, target .. ": note row opens 需求 at that note")
    Check(Find(Panel.lastRows, "note:" .. n1.id).highlight == true, target .. ": note highlighted in the panel")
    Panel:Close()
    Check(Summary:Open("note:missing") == nil and Summary:SelectView("bogus") == nil, target .. ": unknown row / view refused")

    -- Read-only: no editing actions on the page rows.
    for _, row in ipairs(Summary.lastRows) do Check(row.actions == nil, target .. ": summary row " .. tostring(row.id) .. " is read-only") end

    -- Live refresh: a new note appears after Core's notify path.
    local before = #Summary.lastRows
    Needs:AddNote("new one")
    hub.run(1); hub.flush()
    Check(#Summary.lastRows == before + 1, target .. ": page refreshes on data change")

    Summary:SelectView("characters")
    Check(Summary.view == "characters" and Find(Summary.lastRows, "character:" .. GUID), target .. ": back to 全部角色")
    Check(View._pages.taskhub.GetSummary({ 1, 2 }) == L("SUMMARY.COUNT", 2, #Needs:ListNotes()), target .. ": page summary text")
end

C.Done()
