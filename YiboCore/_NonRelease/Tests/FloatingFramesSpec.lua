-- Core.FloatingFrames (UI/FloatingFrames.lua, design §6.4-6.6, §7.1, §3.8).
-- Boots the real target manifests, drives fake `display.readings` and
-- `display.feeds` providers through the real Core.Contracts and checks the
-- frame layer: anchor / growth / clamp, reposition on UI scale change,
-- stable width (value change) vs recompute (item add), appearance defaults
-- and normalization, outline forced without background, character names,
-- Alt detail mouse + tooltip, feed sections / footer / Activate, combat and
-- clickThrough for feeds, master switch, runtime toggle and /yco float,
-- per-frame eye flag, empty frame hidden, SetFrameVisible on hide/show,
-- frame delete, capability.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/FloatingFramesSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local function Start(target)
    local env, core, event, flush = Boot(target, nil)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    return env, core, event, flush
end

local function ReadingsProvider(core, owner, providerID)
    local fake = { values = {}, reads = 0 }
    core:RegisterAddon(owner, { requiredAPI = 16 })
    local methods = {
        Read = function(request)
            fake.reads = fake.reads + 1
            local readings = {}
            for index, ref in ipairs(request.refs) do
                local key = tostring(ref.objectID)
                readings[index] = { status = fake.status and fake.status[key] or "ok", kind = "count", value = fake.values[key] or 1,
                    observedAt = 1792339000, detail = { "Detail " .. key }, tone = fake.tone and fake.tone[key] }
            end
            return { readings = readings }
        end,
        Describe = function(request)
            local items = {}
            for index, ref in ipairs(request.refs) do
                items[index] = { title = "Title " .. tostring(ref.objectID), shortTitle = "T" .. tostring(ref.objectID), providerTitle = "Fake Source" }
            end
            return { items = items }
        end,
        Search = function() return { rows = {} } end,
    }
    fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.readings", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
    fake.notify = function(change) return core.Contracts:NotifyChanged(owner, fake.ref, change or {}) end
    return fake
end

local function FeedProvider(core, owner, providerID, anchor)
    local fake = { rows = {}, activates = {} }
    core:RegisterAddon(owner, { requiredAPI = 16 })
    local methods = {
        Describe = function() return { title = "Hub", defaultAnchor = anchor } end,
        GetRows = function() return { rows = fake.rows, total = fake.total, attentionCount = 0 } end,
        Activate = function(request) fake.activates[#fake.activates + 1] = request; return true end,
    }
    fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.feeds", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
    fake.notify = function(change) return core.Contracts:NotifyChanged(owner, fake.ref, change or {}) end
    return fake
end

local function Ref(objectID, scope)
    return { providerID = "FakeAddon:readings", itemType = "thing", objectID = objectID, scope = scope or { kind = "current" } }
end

local function ShownRows(widget)
    local rows = {}
    for _, row in ipairs(widget.rows) do if row.shown then rows[#rows + 1] = row end end
    return rows
end

local function Point(widget) return widget.points[1] or {} end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event = Start(target)
    local FF, R, F = core.FloatingFrames, core.FloatingReadings, core.FloatingFeeds
    local display = core.Database:GetDB().settings.floatingDisplay
    Check(FF and FF._started, target .. ": frame layer started on CORE_READY")
    Check(core:HasCapability("floating-display", 1), target .. ": floating-display:1 registered")

    local clock, server, timers = 1000, 1792339474, {}
    local function Timer(delay, callback) timers[#timers + 1] = { at = clock + delay, callback = callback } end
    R:SetClock(function() return clock end, function() return server end, Timer)
    F:SetClock(function() return clock end, function() return server end, Timer)
    FF:SetTimer(Timer)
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
    -- Appearance defaults and normalization
    ---------------------------------------------------------------------------
    local D = FF.APPEARANCE_DEFAULTS
    Check(D.background == true and D.backgroundColor == "theme" and D.backgroundAlpha == 0.55 and D.border == false
        and D.outline == "none" and D.shadow == true and D.fontScale == 1 and D.alpha == 1 and D.spacing == "standard"
        and D.characterName == "auto" and D.classColor == true and D.align == "split" and D.showNotApplicable == false
        and D.collapseStyle == "icon" and D.collapseSize == 24 and D.badge == "attention" and D.collapsedMouse == true,
        target .. ": appearance defaults per §7.1")
    local n = FF.NormalizeAppearance({ backgroundColor = "pink", fontScale = 9, alpha = 0, backgroundAlpha = -1, spacing = "huge",
        align = "split", collapseSize = 99, maxRows = 0.5, characterName = "never" })
    Check(n.backgroundColor == "theme" and n.fontScale == 1.5 and n.alpha == 0.3 and n.backgroundAlpha == 0 and n.spacing == "standard"
        and n.collapseSize == 64 and n.maxRows == 1 and n.characterName == "never", target .. ": invalid values fall back, numbers clamped")
    local bare = FF.NormalizeAppearance({ background = false, outline = "none" })
    Check(bare.outline == "thin", target .. ": no background forces at least a thin outline")
    Check(FF.NormalizeAppearance({ background = false, outline = "thick" }).outline == "thick"
        and FF.NormalizeAppearance({ outline = "none" }).outline == "none", target .. ": outline kept otherwise")
    Check(FF.NormalizeAppearance(nil).countMode == "auto" and FF.NormalizeAppearance(nil).progressMode == "fraction",
        target .. ": value format defaults")

    ---------------------------------------------------------------------------
    -- Item frame: shown, positioned, runtime told
    ---------------------------------------------------------------------------
    local source = ReadingsProvider(core, "FakeAddon", "FakeAddon:readings")
    source.values["1"], source.values["2"] = 5, 12
    local f1 = assert(R:CreateFrame("Daily"))
    Run()
    Check(FF:GetWidget(f1) == nil or not FF:GetWidget(f1):IsShown(), target .. ": empty item frame hidden")
    Check(not R:IsFrameVisible(f1), target .. ": empty frame not visible to runtime")
    R:AddItem(f1, Ref(1)); R:AddItem(f1, Ref(2))
    Run()
    local widget = FF:GetWidget(f1)
    Check(widget and widget:IsShown() and R:IsFrameVisible(f1), target .. ": frame shown and runtime visible")
    Check(widget.strata == "MEDIUM" and widget.parent == env.UIParent, target .. ": MEDIUM strata under UIParent")
    local p = Point(widget)
    Check(p[1] == "CENTER" and p[2] == env.UIParent and p[3] == "CENTER" and math.abs(p[4]) <= 0.5 and math.abs(p[5]) <= 0.5,
        target .. ": new item centered")
    display.frames[f1].layout = nil
    FF:Reposition()
    p = Point(widget)
    Check(p[1] == "TOPRIGHT" and p[2] == env.UIParent and p[3] == "TOPRIGHT" and p[4] == -24 and p[5] == -180,
        target .. ": legacy layout TOPRIGHT -24,-180")
    local rows = ShownRows(widget)
    Check(#rows == 2 and rows[1].name.text:find("T1", 1, true) and rows[1].value.text == "5" and rows[2].value.text == "12",
        target .. ": shortTitle and formatted value")
    Check(rows[1].name.text:find("当前", 1, true) and not rows[1].name.text:find("ProbeCharacter", 1, true),
        target .. ": current-scope row shows a muted 当前 tag (auto)")
    Check(rows[1].value.justifyH == "RIGHT", target .. ": split alignment puts value right")
    Check(rows[1].name.fontSize == 16, target .. ": base font = Theme body 16")
    Check(not FF:IsFrameMouseEnabled(f1), target .. ": item frame click-through")

    -- Width stable on value change, recomputed on item add.
    local width, computations, layouts = widget.width, FF._widthComputations, FF._layouts
    source.values["1"] = 87654
    source.notify({})
    Run(1)
    Check(ShownRows(widget)[1].value.text ~= "5", target .. ": value refreshed")
    Check(widget.width == width and FF._widthComputations == computations, target .. ": width not recomputed on value change")
    Check(FF._layouts == layouts + 1, target .. ": one layout pass per update")
    R:AddItem(f1, Ref(3))
    Run(1)
    Check(FF._widthComputations > computations and #ShownRows(widget) == 3, target .. ": width recomputed on item add")
    computations = FF._widthComputations
    display.frames[f1].appearance = { fontScale = 1.5 }
    FF:InvalidateLayout(f1); Run()
    Check(FF._widthComputations == computations + 1 and widget.width > width and ShownRows(widget)[1].name.fontSize == 24,
        target .. ": appearance change recomputes width")
    display.frames[f1].appearance = { align = "compact" }
    FF:InvalidateLayout(f1); Run()
    Check(ShownRows(widget)[1].value.justifyH == "LEFT", target .. ": compact alignment")

    -- Tone and muted.
    source.tone = { ["2"] = "good" }
    source.status = { ["3"] = "unrecorded" }
    source.notify({}); Run(1)
    rows = ShownRows(widget)
    local good = core.UITheme.Colors.success
    Check(rows[2].value.textColor[1] == good[1] and rows[2].value.textColor[2] == good[2], target .. ": tone colour")
    local muted = core.UITheme.Colors.muted
    Check(rows[3].name.textColor[1] == muted[1] and rows[3].value.text ~= "", target .. ": muted row")

    -- Hidden (notApplicable) rows leave the frame.
    source.status = { ["3"] = "notApplicable" }
    source.notify({}); Run(1)
    Check(#ShownRows(widget) == 2, target .. ": hidden model not displayed")
    display.frames[f1].appearance = { showNotApplicable = true }
    FF:InvalidateLayout(f1); Run()
    Check(#ShownRows(widget) == 3, target .. ": showNotApplicable from appearance")
    display.frames[f1].appearance = nil
    source.status = nil
    -- FloatingReadings shares the defaults: no frame/global value -> built-in.
    Check(R:GetDisplay(f1) ~= nil, target .. ": GetDisplay still works with shared defaults")
    display.defaults.appearance = { countMode = "full" }
    Check(FF:GetAppearance(f1).countMode == "full", target .. ": global defaults override built-in")
    display.defaults.appearance = nil
    FF:InvalidateLayout(f1); Run()

    -- Character names.
    local currentID = R:GetCurrentCharacterID()
    display.frames[f1].appearance = { characterName = "always" }
    R:AddItem(f1, Ref(4, { kind = "character", characterID = currentID }))
    Run(1)
    rows = ShownRows(widget)
    local last = rows[#rows].name.text
    Check(last:find("ProbeCharacter", 1, true) and last:find("|cff", 1, true) and last:find("T4", 1, true),
        target .. ": always shows class-coloured short name")
    Check(rows[1].name.text:find("ProbeCharacter", 1, true), target .. ": always also names a resolved current-scope item")
    display.frames[f1].appearance = { characterName = "always", classColor = false }
    FF:InvalidateLayout(f1); Run()
    rows = ShownRows(widget)
    Check(not rows[#rows].name.text:find("|cff", 1, true), target .. ": class colour off")
    display.frames[f1].appearance = nil
    FF:InvalidateLayout(f1); Run()
    rows = ShownRows(widget)
    Check(rows[#rows].name.text:find("ProbeCharacter", 1, true) and not rows[#rows].name.text:find("当前", 1, true),
        target .. ": auto always names a specific character (even the current one)")
    Check(rows[1].name.text:find("当前", 1, true) and not rows[1].name.text:find("ProbeCharacter", 1, true),
        target .. ": auto tags a current-scope row 当前 without a name")
    -- Scope markers (§7.1, 2026-12-18): specific vs current vs account.
    R:AddItem(f1, Ref(5, { kind = "account", key = "all" }))
    Run(1)
    rows = ShownRows(widget)
    Check(rows[#rows].name.text:find("账号", 1, true), target .. ": account row tagged 账号")
    display.frames[f1].appearance = { characterName = "never" }
    FF:InvalidateLayout(f1); Run()
    rows = ShownRows(widget)
    local currentRow, specificRow, accountRow = rows[1].name.text, rows[#rows - 1].name.text, rows[#rows].name.text
    Check(not currentRow:find("当前", 1, true) and currentRow:find("WHITE8x8", 1, true), target .. ": never keeps a texture marker for current")
    Check(not specificRow:find("ProbeCharacter", 1, true) and specificRow:find("WHITE8x8", 1, true), target .. ": never keeps a texture marker for specific")
    Check(currentRow:match("|T.-|t") ~= specificRow:match("|T.-|t"), target .. ": current and specific markers differ")
    Check(not accountRow:find("WHITE8x8", 1, true) and not accountRow:find("账号", 1, true), target .. ": never shows no account tag")
    Check(not currentRow:find("[][i][b]"), target .. ": no ◎ glyph")
    display.frames[f1].appearance = nil
    FF:InvalidateLayout(f1); Run()
    -- Tooltip names the scope.
    rows = ShownRows(widget)
    local function TooltipHas(row, text)
        for _, line in ipairs(FF:GetTooltipLines(row)) do if line:find(text, 1, true) then return true end end
        return false
    end
    Check(TooltipHas(rows[1], "跟随当前角色：ProbeCharacter"), target .. ": tooltip 跟随当前角色：<name>")
    Check(TooltipHas(rows[#rows - 1], "指定：ProbeCharacter"), target .. ": tooltip 指定：<name>")
    Check(TooltipHas(rows[#rows], "账号合计"), target .. ": tooltip 账号合计")
    R:RemoveItem(f1, 5); R:RemoveItem(f1, 4); Run(1)

    ---------------------------------------------------------------------------
    -- Anchor, growth, clamp, reposition
    ---------------------------------------------------------------------------
    local x, y = FF.ClampOffset("TOPRIGHT", 100, 50, 200, 100, 1600, 1000)
    Check(x == -4 and y == -4, target .. ": clamped into the screen with margin")
    x, y = FF.ClampOffset("BOTTOMLEFT", 10, 20, 200, 100, 1600, 1000)
    Check(x == 10 and y == 20, target .. ": in-screen offset kept")
    x, y = FF.ClampOffset("CENTER", 0, 0, 200, 100, 1600, 1000)
    Check(x == 0 and y == 0, target .. ": centre anchor")
    display.frames[f1].layout = { anchor = "BOTTOMLEFT", x = 10, y = 20 }
    FF:InvalidateLayout(f1); Run()
    p = Point(widget)
    Check(p[1] == "BOTTOMLEFT" and p[3] == "BOTTOMLEFT" and p[4] == 10 and p[5] == 20, target .. ": bottom-left anchor grows up/right")
    display.frames[f1].layout = { anchor = "RIGHT", x = -10, y = 0 }
    FF:InvalidateLayout(f1); Run()
    Check(Point(widget)[1] == "RIGHT" and Point(widget)[3] == "RIGHT", target .. ": right anchor grows left")
    display.frames[f1].layout = { anchor = "TOPLEFT", x = 1500, y = -10 }
    FF:InvalidateLayout(f1); Run()
    Check(Point(widget)[4] == 1600 - widget.width - 4, target .. ": offscreen offset clamped")
    display.frames[f1].layout = { anchor = "TOPLEFT", x = 700, y = -10 }
    FF:InvalidateLayout(f1); Run()
    Check(Point(widget)[4] == 700, target .. ": offset applied")
    env.UIParent:SetSize(800, 600)
    event("UI_SCALE_CHANGED")
    Check(Point(widget)[4] == 800 - widget.width - 4, target .. ": repositioned on UI_SCALE_CHANGED")
    env.UIParent:SetSize(1600, 1000)
    event("DISPLAY_SIZE_CHANGED")
    Check(Point(widget)[4] == 700, target .. ": repositioned on DISPLAY_SIZE_CHANGED")
    Check(display.frames[f1].layout.x == 700, target .. ": clamp never rewrites the saved layout")
    display.frames[f1].layout = nil
    FF:InvalidateLayout(f1); Run()

    ---------------------------------------------------------------------------
    -- Alt detail
    ---------------------------------------------------------------------------
    event("MODIFIER_STATE_CHANGED", "LALT", 1)
    Check(FF:IsFrameMouseEnabled(f1), target .. ": Alt enables mouse")
    rows = ShownRows(widget)
    rows[1]:Fire("OnEnter")
    local tip = env.GameTooltip
    local text = {}
    for _, line in ipairs(tip.lines or {}) do text[#text + 1] = line.text end
    text = table.concat(text, "\n")
    Check(tip.owner == rows[1] and tip.shown, target .. ": tooltip shown for row")
    Check(text:find("Detail 1", 1, true) and text:find("记录于", 1, true) and text:find("Fake Source", 1, true)
        and text:find("Title 1", 1, true), target .. ": tooltip has detail, observedAt and source")
    event("MODIFIER_STATE_CHANGED", "RALT", 1)
    event("MODIFIER_STATE_CHANGED", "LALT", 0)
    Check(not FF:IsFrameMouseEnabled(f1) and not tip.shown, target .. ": Alt up restores click-through, hides tooltip")
    event("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    Check(not FF:IsFrameMouseEnabled(f1), target .. ": other modifiers ignored")

    ---------------------------------------------------------------------------
    -- Feed frame
    ---------------------------------------------------------------------------
    local hub = FeedProvider(core, "HubAddon", "HubAddon:feed", "TOPLEFT")
    hub.rows = {
        { id = "a", section = "Here", text = "Alpha", who = { currentID } },
        { id = "x", text = "Loose" },
        { id = "b", section = "There", text = "Bravo", value = { status = "ok", kind = "count", value = 3 }, tone = "warn" },
        { id = "c", section = "Here", text = "Charlie", attention = true },
    }
    hub.total = 20
    Run()
    local feedID = F:FindFrame("HubAddon:feed")
    local feed = FF:GetWidget(feedID)
    Check(feed and feed:IsShown() and F:IsFrameVisible(feedID), target .. ": feed frame shown, runtime visible")
    local fp = Point(feed)
    Check(fp[1] == "CENTER" and fp[3] == "CENTER" and math.abs(fp[4]) <= 0.5 and math.abs(fp[5]) <= 0.5,
        target .. ": new feed centered")
    display.frames[feedID].layout = nil
    FF:Reposition()
    fp = Point(feed)
    Check(fp[1] == "TOPLEFT" and fp[4] == 24 and fp[5] == -180, target .. ": provider defaultAnchor used for the default layout")
    rows = ShownRows(feed)
    local labels = {}
    for index, row in ipairs(rows) do labels[index] = row.kind .. ":" .. (row.rowID or row.name.text) end
    Check(table.concat(labels, ",") == "row:x,section:Here,row:a,row:c,section:There,row:b,more:__more",
        target .. ": sections in first-appearance order, footer last")
    Check(rows[3].name.text:find("ProbeCharacter", 1, true) and rows[3].name.text:find("Alpha", 1, true), target .. ": who short names")
    Check(rows[4].marker.shown and not rows[3].marker.shown, target .. ": attention marker")
    Check(rows[6].value.text == "3", target .. ": value via formatter")
    Check(rows[7].name.text:find("16", 1, true), target .. ": more footer text")
    Check(FF:IsFrameMouseEnabled(feedID) and rows[3].yiboMouse and not rows[2].yiboMouse, target .. ": feed rows interactive, headers not")
    rows[3]:Fire("OnClick", "RightButton")
    rows[7]:Fire("OnClick", "LeftButton")
    Check(#hub.activates == 2 and hub.activates[1].rowID == "a" and hub.activates[1].button == "RightButton"
        and hub.activates[2].rowID == "__more", target .. ": clicks Activate row and footer")
    rows[4]:Fire("OnEnter")
    Check(env.GameTooltip.owner == rows[4] and env.GameTooltip.lines[1].text == "Charlie", target .. ": feed row tooltip")
    rows[4]:Fire("OnLeave")

    -- Combat: click-through, then restored.
    event("PLAYER_REGEN_DISABLED")
    Check(not FF:IsFrameMouseEnabled(feedID), target .. ": combat makes feed click-through")
    rows[3]:Fire("OnClick", "LeftButton")
    Check(#hub.activates == 2, target .. ": no Activate while click-through")
    event("MODIFIER_STATE_CHANGED", "LALT", 1)
    Check(not FF:IsFrameMouseEnabled(feedID), target .. ": Alt does not override combat")
    event("MODIFIER_STATE_CHANGED", "LALT", 0)
    event("PLAYER_REGEN_ENABLED")
    Check(FF:IsFrameMouseEnabled(feedID), target .. ": interactive again after combat")
    display.frames[feedID].appearance = { clickThrough = true }
    FF:InvalidateLayout(feedID); Run()
    Check(not FF:IsFrameMouseEnabled(feedID), target .. ": clickThrough appearance")
    event("MODIFIER_STATE_CHANGED", "LALT", 1)
    Check(FF:IsFrameMouseEnabled(feedID), target .. ": Alt makes a click-through feed usable")
    event("MODIFIER_STATE_CHANGED", "LALT", 0)
    display.frames[feedID].appearance = { maxRows = 2 }
    F:MarkDirty("HubAddon:feed"); Run(1)
    FF:InvalidateLayout(feedID); Run()
    rows = ShownRows(feed)
    Check(rows[#rows].rowID == "__more" and rows[#rows].name.text:find("18", 1, true), target .. ": maxRows limits rows")
    display.frames[feedID].appearance = nil

    ---------------------------------------------------------------------------
    -- Font clarity (2026-12-18 MoP report: blurry text)
    ---------------------------------------------------------------------------
    -- Whole-number font sizes for every fontScale, never below Theme body.
    Check(FF.BASE_FONT == core.UITheme.Font.body, target .. ": floating body size = Theme body size")
    for step = 0, 70 do
        local scale = 0.8 + step * 0.01
        local appearance = FF.NormalizeAppearance({ fontScale = scale })
        local body, section = FF.FontSize(appearance), FF.FontSize(appearance, "section")
        Check(body % 1 == 0 and section % 1 == 0 and section < body and body >= 12, target .. ": integer font sizes at scale " .. scale)
    end
    for _, scale in ipairs({ 0.9, 1.1, 1.25, 1.33 }) do
        display.frames[feedID].appearance = { fontScale = scale }
        display.frames[f1].appearance = { fontScale = scale }
        FF:InvalidateLayout(feedID); FF:InvalidateLayout(f1); Run()
        for _, frame in ipairs({ feed, widget }) do
            for _, row in ipairs(ShownRows(frame)) do
                Check(row.name.fontSize % 1 == 0 and row.value.fontSize % 1 == 0, target .. ": rendered size integer at " .. scale)
            end
        end
    end
    display.frames[feedID].appearance, display.frames[f1].appearance = nil, nil
    -- No frame scaling: text frames are sized through SetFont only.
    local source = assert(io.open("YiboCore/UI/FloatingFrames.lua")):read("*a")
    Check(not source:find(":SetScale(", 1, true), target .. ": FloatingFrames never calls SetScale")
    local scaled = false
    for _, frame in ipairs({ feed, widget }) do
        frame.SetScale = function() scaled = true end
        for _, row in ipairs(frame.rows) do row.SetScale = function() scaled = true end end
    end
    -- Offsets snap to physical pixels (1080p, UI scale 1: 1.40625 px/unit).
    env.GetPhysicalScreenSize = function() return 1920, 1080 end
    core.UITheme:RefreshPixelLines()
    display.frames[feedID].layout = { anchor = "TOPLEFT", x = 100.3, y = -200.7 }
    FF:InvalidateLayout(feedID); FF:InvalidateLayout(f1); Run()
    Check(not scaled, target .. ": layout never scales a text frame")
    local ratio = 1080 / 768
    local function Whole(value) local pixels = value * ratio; return math.abs(pixels - math.floor(pixels + 0.5)) < 1e-6 end
    local placed = Point(feed)
    -- TOPLEFT: screen left = x, screen bottom = UIParent height + y - height.
    Check(Whole(placed[4]) and Whole(env.UIParent:GetHeight() + placed[5] - feed.height), target .. ": frame corner on whole pixels")
    Check(Whole(feed.width) and Whole(feed.height), target .. ": frame size on whole pixels")
    for _, row in ipairs(ShownRows(feed)) do
        local p, np, vp = Point(row), row.name.points[1], row.value.points[1]
        Check(Whole(p[4]) and Whole(p[5]) and Whole(row.height) and Whole(np[4]) and Whole(np[5]) and Whole(vp[5]),
            target .. ": row and text offsets on whole pixels")
    end
    for _, row in ipairs(ShownRows(widget)) do
        Check(Whole(Point(row)[5]) and Whole(row.height) and Whole(row.name.points[1][5]), target .. ": item row offsets on whole pixels")
    end
    env.GetPhysicalScreenSize = nil
    core.UITheme:RefreshPixelLines()
    display.frames[feedID].layout = nil
    FF:InvalidateLayout(feedID); FF:InvalidateLayout(f1); Run()
    for _, frame in ipairs({ feed, widget }) do
        frame.SetScale = nil
        for _, row in ipairs(frame.rows) do row.SetScale = nil end
    end

    -- Other-character rows: the name comes from `who` via Core identity, in
    -- class colour, before the provider's text; current rows unchanged.
    hub.rows = {
        { id = "me", section = "Here", text = "Mine" },
        { id = "alt", section = "There", text = "Farm and 9 tasks", who = { currentID } },
    }
    F:MarkDirty("HubAddon:feed"); Run(1)
    FF:InvalidateLayout(feedID); Run()
    local byID = {}
    for _, row in ipairs(ShownRows(feed)) do if row.rowID then byID[row.rowID] = row end end
    local cr, cg, cb = core.Characters:GetDisplayColor(core.Characters:Get(currentID))
    local hex = string.format("|cff%02x%02x%02x", math.floor(cr * 255 + 0.5), math.floor(cg * 255 + 0.5), math.floor(cb * 255 + 0.5))
    Check(byID.me.name.text == "Mine", target .. ": row without who unchanged")
    Check(byID.alt.name.text:find(hex .. "ProbeCharacter|r", 1, true) == 1 and byID.alt.name.text:find("|cff%x+9|r"),
        target .. ": who name class-coloured first, count highlighted")

    local long = string.rep("long item ", 12) .. "end"
    hub.rows = {
        { id = "wrapped", text = long, tooltip = { { text = "|cffff0000" .. long .. "|r", who = { currentID } } } },
        { id = "next", text = "Next" },
    }
    F:MarkDirty("HubAddon:feed"); Run(1)
    FF:InvalidateLayout(feedID); Run()
    local wrapped, following = unpack(ShownRows(feed))
    Check(wrapped.name.text == long and wrapped.name:GetStringHeight() > following.rowHeight,
        target .. ": structured summary uses full text past feed width")
    Check(wrapped.rowHeight >= wrapped.name:GetStringHeight() and following.offsetY >= wrapped.offsetY + wrapped.rowHeight,
        target .. ": wrapped text has room before next row")
    Check(FF:GetTooltipLines(wrapped)[1] == "    " .. hex .. "ProbeCharacter|r " .. long,
        target .. ": tooltip strips provider markup, keeps full text and Core colour")

    -- floating-display:2 (2026-12-19 Forever report: "此处" rows all white):
    -- forWhom names follow the text in class colour, emphasis in accent.
    Check(core:HasCapability("floating-display", 2), target .. ": floating-display:2 registered")
    hub.rows = {
        { id = "vendor", section = "Here", text = "Grim sells 3", emphasis = "Grim", forWhom = { currentID } },
        { id = "bad", section = "Here", text = "Nobody here", emphasis = "Absent", forWhom = { 5, "" } },
    }
    F:MarkDirty("HubAddon:feed"); Run(1)
    FF:InvalidateLayout(feedID); Run()
    byID = {}
    for _, row in ipairs(ShownRows(feed)) do if row.rowID then byID[row.rowID] = row end end
    local ar, ag, ab = core.UITheme.Colors.accent[1], core.UITheme.Colors.accent[2], core.UITheme.Colors.accent[3]
    local accent = string.format("|cff%02x%02x%02x", math.floor(ar * 255 + 0.5), math.floor(ag * 255 + 0.5), math.floor(ab * 255 + 0.5))
    local vendorText = byID.vendor.name.text
    Check(vendorText:find(accent .. "Grim|r sells 3", 1, true) == 1, target .. ": emphasis drawn in accent")
    Check(vendorText:find(core:Text("FLOATING.FOR_WHOM", hex .. "ProbeCharacter|r"), 1, true),
        target .. ": forWhom names class-coloured after the text")
    Check(byID.bad.name.text == "Nobody here", target .. ": emphasis absent from text and invalid forWhom ignored")
    ---------------------------------------------------------------------------
    -- Master switch, runtime toggle, per-frame flag, delete
    ---------------------------------------------------------------------------
    Check(FF:SetEnabled(false) == false and display.enabled == false, target .. ": master switch persisted")
    Check(not widget:IsShown() and not feed:IsShown() and not R:IsFrameVisible(f1) and not F:IsFrameVisible(feedID),
        target .. ": master off hides all and stops reads")
    FF:SetEnabled(true)
    Check(widget:IsShown() and feed:IsShown() and R:IsFrameVisible(f1) and F:IsFrameVisible(feedID), target .. ": master on shows all")
    Check(FF:ToggleAll() == false and not widget:IsShown() and not R:IsFrameVisible(f1) and display.enabled == true,
        target .. ": ToggleAll hides at runtime without persisting")
    Check(FF:ToggleAll() == true and widget:IsShown() and F:IsFrameVisible(feedID), target .. ": ToggleAll shows again")
    local messages = #env.TEST_MESSAGES
    env.SlashCmdList.YIBOCORE("float")
    Check(not widget:IsShown() and #env.TEST_MESSAGES == messages + 1, target .. ": /yco float toggles with feedback")
    env.SlashCmdList.YIBOCORE(" FLOAT ")
    Check(widget:IsShown(), target .. ": /yco float toggles back")
    display.enabled = false
    env.SlashCmdList.YIBOCORE("float")
    Check(FF:IsAllShown() and env.TEST_MESSAGES[#env.TEST_MESSAGES]:find("设置", 1, true), target .. ": disabled master explains instead")
    display.enabled = true
    FF:Sync()
    Check(FF:SetFrameShown(f1, false) == false and not widget:IsShown() and not R:IsFrameVisible(f1) and feed:IsShown(),
        target .. ": per-frame eye flag")
    FF:SetFrameShown(f1, true)
    Check(widget:IsShown() and R:IsFrameVisible(f1), target .. ": per-frame shown again")
    Check(FF:ShouldShow(f1) == true and FF:IsCollapsed(f1) == false, target .. ": condition and collapse hooks")
    -- Public appearance API (2026-12-18): GetAppearance(frameID, key) / SetAppearance.
    Check(FF:GetAppearance(f1, "collapseSize") == 24 and display.frames[f1].appearance == nil, target .. ": GetAppearance(key) default")
    Check(FF:SetAppearance(f1, "collapseSize", 40) == 40 and display.frames[f1].appearance.collapseSize == 40
        and FF:GetAppearance(f1).collapseSize == 40, target .. ": SetAppearance saves a size")
    Check(FF:SetAppearance(f1, "collapseSize", 200) == 64 and FF:SetAppearance(f1, "collapseSize", 1) == 16
        and FF:SetAppearance(f1, "collapseSize", 33.6) == 34, target .. ": SetAppearance clamps and rounds")
    Check(select(2, FF:SetAppearance(f1, "collapseSize", "big")) == "invalid-value" and FF:GetAppearance(f1, "collapseSize") == 34,
        target .. ": invalid value refused, saved value kept")
    Check(select(2, FF:SetAppearance(f1, "bogus", 1)) == "unknown-key" and select(2, FF:SetAppearance("nope", "alpha", 1)) == "unknown-frame",
        target .. ": unknown key / frame refused")
    Check(select(2, FF:SetAppearance(f1, "outline", "neon")) == "invalid-value" and FF:SetAppearance(f1, "outline", "thick") == "thick"
        and FF:SetAppearance(f1, "shadow", false) == false, target .. ": enums and booleans validated")
    display.defaults.appearance = { collapseSize = 30 }
    Check(FF:SetAppearance(f1, "collapseSize", nil) == 30, target .. ": nil falls back to the global default")
    display.defaults.appearance = nil
    display.frames[f1].appearance = nil
    FF:InvalidateLayout(f1); Run()
    for index = #display.frames[f1].items, 1, -1 do R:RemoveItem(f1, index) end
    Run()
    Check(not widget:IsShown() and not R:IsFrameVisible(f1), target .. ": frame emptied -> hidden, reads stop")
    R:AddItem(f1, Ref(1)); Run()
    Check(widget:IsShown() and R:IsFrameVisible(f1), target .. ": refilled frame shown")
    R:DeleteFrame(f1); Run()
    Check(FF:GetWidget(f1) == nil and not widget:IsShown() and FF._active[f1] == nil, target .. ": deleted frame removed")
    print(target .. ": ok")
end

print("PASS floating frames: " .. checks .. " checks")
