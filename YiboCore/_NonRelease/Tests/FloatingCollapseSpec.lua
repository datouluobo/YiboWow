-- Core.FloatingFrames collapse / badge (design §6.7) and display conditions
-- (§7.2).  Boots the real target manifests with fake `display.readings` and
-- `display.feeds` providers and checks: collapse / expand at the same anchor
-- corner, persisted flag, icon / dot / bar styles, icon fallback chain,
-- attention / firstValue / none badges, gray error dot, flash only when the
-- attention count rises, collapsedMouse on/off, the Alt collapse button,
-- condition normalization, combat fade / collapse (temporary) / hide,
-- instance, pet battle gated by target-features, restOnly, mouseoverFade
-- through Alt, and that reads stop only when a condition hides the frame.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/FloatingCollapseSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local world = {}
local function Configure(env)
    env.IsInInstance = function() return world.instance == true, world.instance and (world.instanceType or "party") or "none" end
    env.IsResting = function() return world.resting == true end
    env.C_PetBattles = { IsInBattle = function() return world.petBattle == true end }
    env.IsAltKeyDown = function() return world.alt == true end
end

local function Start(target)
    for key in pairs(world) do world[key] = nil end
    local env, core, event, flush = Boot(target, nil, nil, Configure)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    return env, core, event, flush
end

local function ReadingsProvider(core, owner, providerID)
    local fake = { values = {}, attention = {}, status = {}, icons = {} }
    core:RegisterAddon(owner, { requiredAPI = 16 })
    local methods = {
        Read = function(request)
            local readings = {}
            for index, ref in ipairs(request.refs) do
                local key = tostring(ref.objectID)
                readings[index] = { status = fake.status[key] or "ok", kind = "count", value = fake.values[key] or 1,
                    attention = fake.attention[key], icon = fake.icons[key] }
            end
            return { readings = readings }
        end,
        Describe = function(request)
            local items = {}
            for index, ref in ipairs(request.refs) do
                items[index] = { title = "Title " .. tostring(ref.objectID), shortTitle = "T" .. tostring(ref.objectID) }
            end
            return { items = items }
        end,
        Search = function() return { rows = {} } end,
    }
    fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.readings", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
    fake.notify = function() return core.Contracts:NotifyChanged(owner, fake.ref, {}) end
    return fake
end

local function FeedProvider(core, owner, providerID, icon)
    local fake = { rows = {} }
    core:RegisterAddon(owner, { requiredAPI = 16 })
    local methods = {
        Describe = function() return { title = "Hub", icon = icon } end,
        GetRows = function() return { rows = fake.rows, total = #fake.rows } end,
        Activate = function() return true end,
    }
    fake.ref = assert(core.Contracts:Register(owner, { kind = "provider", name = "display.feeds", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
    fake.notify = function() return core.Contracts:NotifyChanged(owner, fake.ref, {}) end
    return fake
end

local function Ref(objectID, providerID)
    return { providerID = providerID or "FakeAddon:readings", itemType = "thing", objectID = objectID, scope = { kind = "current" } }
end

local function Point(widget) return widget.points[1] or {} end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event = Start(target)
    local FF, R, F = core.FloatingFrames, core.FloatingReadings, core.FloatingFeeds
    local display = core.Database:GetDB().settings.floatingDisplay
    local clock, timers = 1000, {}
    local function Timer(delay, callback) timers[#timers + 1] = { at = clock + delay, callback = callback } end
    R:SetClock(function() return clock end, function() return 1792339474 end, Timer)
    F:SetClock(function() return clock end, function() return 1792339474 end, Timer)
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
    local function Alt(down) world.alt = down; event("MODIFIER_STATE_CHANGED", "LALT", down and 1 or 0) end

    ---------------------------------------------------------------------------
    -- Normalization
    ---------------------------------------------------------------------------
    local C = FF.CONDITION_DEFAULTS
    Check(C.combat == "fade" and C.instance == "show" and C.petBattle == "hide" and C.restOnly == false and C.mouseoverFade == false,
        target .. ": condition defaults per §7.2")
    local nc = FF.NormalizeConditions({ combat = "explode", instance = "hide", petBattle = 3, restOnly = "yes", mouseoverFade = true })
    Check(nc.combat == "fade" and nc.instance == "hide" and nc.petBattle == "hide" and nc.restOnly == false and nc.mouseoverFade == true,
        target .. ": invalid conditions fall back to defaults")
    local base = FF.NormalizeConditions({ combat = "hide" })
    Check(FF.NormalizeConditions({}, base).combat == "hide" and FF.NormalizeConditions({ combat = "show" }, base).combat == "show",
        target .. ": base layer and frame override")
    Check(FF.APPEARANCE_DEFAULTS.badgeFlash == true and FF.NormalizeAppearance({ badgeFlash = "x" }).badgeFlash == true
        and FF.NormalizeAppearance({ badgeFlash = false }).badgeFlash == false, target .. ": badgeFlash default and boolean")
    Check(FF.NormalizeAppearance({ badge = "first" }).badge == "firstValue" and FF.NormalizeAppearance({ badge = "bogus" }).badge == "attention",
        target .. ": badge modes clamped")
    Check(FF.ShortValue("12") == "12" and FF.ShortValue("12,345") == "12," .. core.FloatingFormat.ELLIPSIS
        and FF.ShortValue("|cffff0000日常任务|r") == "日常任务", target .. ": badge value truncated to 4 characters")

    ---------------------------------------------------------------------------
    -- Collapse / expand
    ---------------------------------------------------------------------------
    local source = ReadingsProvider(core, "FakeAddon", "FakeAddon:readings")
    source.values["1"], source.values["2"] = 5, 12345
    local f1 = assert(R:CreateFrame("Daily"))
    R:AddItem(f1, Ref(1)); R:AddItem(f1, Ref(2))
    display.frames[f1].layout = { anchor = "BOTTOMLEFT", x = 30, y = 40 }
    FF:InvalidateLayout(f1); Run()
    local widget = FF:GetWidget(f1)
    Check(widget:IsShown() and not FF:IsCollapsed(f1), target .. ": expanded by default")
    Check(FF:Collapse(f1) == true and display.frames[f1].collapsed == true, target .. ": Collapse persists frame.collapsed")
    local collapsed = FF:GetCollapsedWidget(f1)
    Check(collapsed and collapsed:IsShown() and not widget:IsShown(), target .. ": collapsed widget replaces the frame")
    local p = Point(collapsed)
    Check(p[1] == "BOTTOMLEFT" and p[3] == "BOTTOMLEFT" and p[4] == 30 and p[5] == 40, target .. ": collapsed at the anchor corner")
    Check(R:IsFrameVisible(f1), target .. ": collapsed frame keeps reads")
    Check(FF:Expand(f1) == true and display.frames[f1].collapsed == nil and widget:IsShown() and not collapsed:IsShown(),
        target .. ": Expand restores the frame")
    p = Point(widget)
    Check(p[1] == "BOTTOMLEFT" and p[4] == 30 and p[5] == 40, target .. ": expanded at the same corner")
    Check(FF:ToggleCollapsed(f1) == true and FF:ToggleCollapsed(f1) == false, target .. ": ToggleCollapsed")
    Check(FF:Collapse("nope") == nil, target .. ": unknown frame rejected")
    display.frames[f1].collapsed = true
    FF:Sync()
    Check(collapsed:IsShown() and not widget:IsShown(), target .. ": persisted flag honoured on sync (reload)")
    event("UI_SCALE_CHANGED")
    Check(Point(collapsed)[1] == "BOTTOMLEFT", target .. ": collapsed repositioned on scale change")

    ---------------------------------------------------------------------------
    -- Styles and icon fallback chain
    ---------------------------------------------------------------------------
    Check(collapsed.style == "icon" and collapsed.width == 24 and collapsed.icon.shown, target .. ": icon style default 24px")
    Check(collapsed.summary.iconSource == "core" and collapsed.icon.texture == FF.CORE_ICON, target .. ": Core default icon last")
    core.AddonCatalog[#core.AddonCatalog + 1] = { name = "FakeAddon", icon = "Interface\\FakeOwner" }
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.summary.iconSource == "owner" and collapsed.icon.texture == "Interface\\FakeOwner", target .. ": owner addon icon")
    core.AddonCatalog[#core.AddonCatalog] = nil
    core.Entry.businessEntries.fakeEntry = { addonName = "FakeAddon", icon = "Interface\\FakeEntry" }
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.icon.texture == "Interface\\FakeEntry", target .. ": owner icon from business entry")
    core.Entry.businessEntries.fakeEntry = nil
    source.icons["1"] = 134400
    source.notify(); Run(1)
    Check(collapsed.summary.iconSource == "item" and collapsed.icon.texture == 134400, target .. ": first item reading icon")
    Check(collapsed.iconCropped == true, target .. ": game icon (file ID) cropped")
    Check(FF:ResolveCollapsedIcon(f1, true) == 134400 and FF:ResolveCollapsedIcon("nope") == nil, target .. ": ResolveCollapsedIcon automatic")
    Check(FF.IsGameIcon("Interface\\Icons\\INV_Misc_Bag_08") and not FF.IsGameIcon("Interface\\AddOns\\X\\Icon"), target .. ": IsGameIcon")
    display.frames[f1].appearance = { collapseIcon = 236000, collapseSize = 99 }
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.icon.texture == 236000 and collapsed.width == 64, target .. ": collapseIcon wins, size clamped to 64")
    Check(FF:ResolveCollapsedIcon(f1) == 236000 and FF:ResolveCollapsedIcon(f1, true) == 134400, target .. ": chosen vs automatic icon")
    -- collapseIcon = false: explicitly automatic over a global default icon.
    display.defaults = display.defaults or {}
    display.defaults.appearance = { collapseIcon = 237000 }
    display.frames[f1].appearance = nil
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.icon.texture == 237000, target .. ": global default icon inherited")
    Check(FF:SetAppearance(f1, "collapseIcon", false) == nil and display.frames[f1].appearance.collapseIcon == false, target .. ": false = automatic override")
    Run()
    Check(collapsed.icon.texture == 134400 and collapsed.summary.iconSource == "item", target .. ": automatic wins over the inherited icon")
    FF:SetAppearance(f1, "collapseIcon", nil); Run()
    Check(display.frames[f1].appearance == nil and collapsed.icon.texture == 237000, target .. ": reset removes the empty override table")
    display.defaults.appearance = nil
    display.frames[f1].appearance = { collapseIcon = 236000, collapseSize = 99 }
    FF:InvalidateLayout(f1); Run()
    -- Size range 16-64 (2026-12-18): icon, badge font, badge offset and error dot scale.
    Check(FF.COLLAPSE_SIZE_RANGE[1] == 16 and FF.COLLAPSE_SIZE_RANGE[2] == 64 and FF.NormalizeAppearance({ collapseSize = 3 }).collapseSize == 16
        and FF.NormalizeAppearance({ collapseSize = 40.4 }).collapseSize == 40, target .. ": collapseSize 16-64, whole pixels")
    local m24, m16, m64 = FF.CollapsedMetrics(24), FF.CollapsedMetrics(16), FF.CollapsedMetrics(64)
    Check(m24.badgeFont == FF.BADGE_FONT and m24.badgeOffset == 3 and m24.errorDot == 6, target .. ": 24 px keeps the original metrics")
    Check(m16.badgeFont < m24.badgeFont and m64.badgeFont > m24.badgeFont and m64.errorDot > m24.errorDot and m16.badgeFont >= 8,
        target .. ": metrics scale with the size")
    source.attention["2"] = true
    for _, size in ipairs({ 16, 64 }) do
        display.frames[f1].appearance = { collapseSize = size }
        FF:InvalidateLayout(f1); source.notify(); Run(1)
        local metrics = FF.CollapsedMetrics(size)
        Check(collapsed.width == size and collapsed.height == size and collapsed.icon.shown and collapsed.badge.shown
            and collapsed.badge.fontSize == metrics.badgeFont, target .. ": icon renders at " .. size .. " px with a scaled badge")
        local badgePoint = collapsed.badge.points[1]
        Check(badgePoint[1] == "TOPRIGHT" and badgePoint[4] == metrics.badgeOffset, target .. ": badge offset scales at " .. size)
    end
    source.attention["2"] = nil
    source.notify(); Run(1)
    display.frames[f1].appearance = { collapseSize = 99 }
    FF:InvalidateLayout(f1); Run()
    display.frames[f1].appearance = { collapseStyle = "dot" }
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.style == "dot" and collapsed.width == 10 and collapsed.dot.shown and not collapsed.icon.shown
        and collapsed.dotTone == "accent", target .. ": dot style 10px, calm colour")
    source.attention["2"] = true
    source.notify(); Run(1)
    Check(collapsed.dotTone == "warning" and collapsed.badgeText == nil, target .. ": dot colour follows attention")
    source.attention["2"] = nil
    display.frames[f1].appearance = { collapseStyle = "bar" }
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.style == "bar" and collapsed.text.shown and collapsed.text.text == "Daily 5", target .. ": bar = name + first value")
    R:RenameFrame(f1, "VeryLongFrameNameHere"); Run()
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.text.text:find(core.FloatingFormat.ELLIPSIS, 1, true) and collapsed.text.text:find(" 5", 1, true),
        target .. ": bar name shortened")
    display.frames[f1].appearance = nil

    -- Feed icon from Describe.
    local hub = FeedProvider(core, "HubAddon", "HubAddon:feed", 132000)
    hub.rows = { { id = "a", text = "Alpha", attention = true }, { id = "b", text = "Bravo", value = { status = "ok", kind = "count", value = 7 } } }
    Run()
    local feedID = F:FindFrame("HubAddon:feed")
    FF:Collapse(feedID)
    local feedCollapsed = FF:GetCollapsedWidget(feedID)
    Check(feedCollapsed:IsShown() and feedCollapsed.summary.iconSource == "describe" and feedCollapsed.icon.texture == 132000,
        target .. ": feed Describe icon")
    -- A feed's own (Describe) icon beats its rows' icons: the hub keeps its
    -- identity while rows come and go (2026-12-18).
    hub.rows[1].icon = 135000
    F:MarkDirty("HubAddon:feed"); Run(1); FF:InvalidateLayout(feedID); Run()
    Check(feedCollapsed.summary.iconSource == "describe" and feedCollapsed.icon.texture == 132000, target .. ": Describe icon before row icons")
    hub.rows[1].icon = nil
    FF:SetAppearance(feedID, "collapseIcon", 136000); Run()
    Check(feedCollapsed.icon.texture == 136000 and feedCollapsed.iconCropped, target .. ": chosen feed icon rendered")
    FF:SetAppearance(feedID, "collapseSize", 40); Run()
    Check(feedCollapsed:GetWidth() == 40, target .. ": chosen feed icon size rendered")
    FF:SetAppearance(feedID, "collapseIcon", nil); FF:SetAppearance(feedID, "collapseSize", nil); Run()
    Check(feedCollapsed.icon.texture == 132000 and feedCollapsed:GetWidth() == 24, target .. ": back to the automatic icon")
    Check(feedCollapsed.badgeText == "1" and F:IsFrameVisible(feedID), target .. ": feed attention badge, reads kept")
    Check(Point(feedCollapsed)[1] == FF:GetLayout(feedID).anchor, target .. ": feed collapsed at its anchor")

    -- Collapsed feed tooltip (§6.7, 2026-12-18): sections, class-coloured
    -- other-character names via Core identity, attention marker, values
    -- right-aligned, row cap + 还有 N 项, one small footer.
    env.RAID_CLASS_COLORS.MAGE = { r = 0.25, g = 0.78, b = 0.92 }
    local altID = "Player-Spec-Stormy"
    local characterStore = core.Database:GetDB().characters
    characterStore.byID[altID] = { id = altID, name = "Stormy", realm = "Realm", class = "MAGE", level = 90 }
    core.Characters:InvalidateAllCache()
    local hr, hg, hb = core.Characters:GetDisplayColor(core.Characters:Get(altID))
    local mageHex = string.format("|cff%02x%02x%02x", math.floor(hr * 255 + 0.5), math.floor(hg * 255 + 0.5), math.floor(hb * 255 + 0.5))
    hub.rows = {
        { id = "c1", section = "当前角色", text = "制作 贾德的特制能量源", attention = true },
        { id = "c2", section = "当前角色", text = "完成 附魔", value = { status = "ok", kind = "count", value = 3 } },
        { id = "o1", section = "其他角色", text = "农场操作 等 9 项待办", who = { altID } },
    }
    for index = 1, 8 do hub.rows[#hub.rows + 1] = { id = "x" .. index, section = "其他角色", text = "Extra " .. index, who = { altID } } end
    F:MarkDirty("HubAddon:feed"); Run(1)
    FF:Collapse(feedID); Run()
    feedCollapsed:Fire("OnEnter")
    local feedTip = FF:GetCollapsedTooltipLines(feedID)
    Check(feedTip[1].kind == "section" and feedTip[1].name == "当前角色" and feedTip[1].font == "small", target .. ": tooltip opens with a small section header")
    Check(feedTip[2].kind == "row" and feedTip[2].attention and feedTip[2].name:find("WHITE8x8", 1, true)
        and feedTip[2].name:find("贾德", 1, true), target .. ": attention row carries the warn marker")
    Check(feedTip[3].value == "3" and env.GameTooltip.lines[3].label and env.GameTooltip.lines[3].value == "3", target .. ": value right-aligned (double line)")
    Check(feedTip[4].kind == "section" and feedTip[4].name == "其他角色", target .. ": other characters section")
    local other = feedTip[5].name
    Check(mageHex == "|cff40c7eb" and other:find(mageHex .. "Stormy|r", 1, true) == 1, target .. ": other character name first, in class colour from Core identity")
    Check(other:find("农场操作 等 ", 1, true) and other:find("|cff[%x]+9|r") and other:find(" 项待办", 1, true), target .. ": summary in normal colour with the count highlighted")
    local rowCount, moreLine = 0, nil
    for _, line in ipairs(feedTip) do
        if line.kind == "row" then rowCount = rowCount + 1 end
        if line.kind == "more" then moreLine = line end
    end
    Check(rowCount == FF.TOOLTIP_ROWS and moreLine and moreLine.name == "还有 3 项" and moreLine.font == "small", target .. ": rows capped, 还有 N 项 muted")
    Check(feedTip[#feedTip].kind == "footer", target .. ": footer last")
    for _, line in ipairs(env.GameTooltip.lines) do
        Check((line.text or line.label) ~= "Hub", target .. ": feed tooltip has no title")
    end
    feedCollapsed:Fire("OnLeave")
    FF:Expand(feedID); Run()
    -- Expanded feed: the same coloured name, smaller section headers.
    local feedWidget = FF:GetWidget(feedID)
    local sectionRow, otherRow
    for _, row in ipairs(feedWidget.rows) do
        if row:IsShown() and row.kind == "section" and not sectionRow then sectionRow = row end
        if row:IsShown() and row.rowID == "o1" then otherRow = row end
    end
    Check(otherRow and otherRow.name.text:find(mageHex .. "Stormy|r", 1, true) == 1, target .. ": expanded row names the character in class colour")
    Check(sectionRow and sectionRow.name.fontSize < otherRow.name.fontSize and sectionRow.name.fontSize % 1 == 0,
        target .. ": section header smaller, whole-number size")
    local mr = core.UITheme.Colors.muted
    Check(sectionRow.name.textColor[1] == mr[1], target .. ": section header muted")
    hub.rows = { { id = "a", text = "Alpha", attention = true }, { id = "b", text = "Bravo", value = { status = "ok", kind = "count", value = 7 } } }
    F:MarkDirty("HubAddon:feed"); Run(1)
    FF:Expand(feedID)

    ---------------------------------------------------------------------------
    -- Badges, error dot, flash
    ---------------------------------------------------------------------------
    source.notify(); Run(1)
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.style == "icon" and collapsed.badgeText == nil and not collapsed.badge.shown, target .. ": attention badge hidden at 0")
    local flashes, own = FF._flashes or 0, collapsed.flashCount or 0
    source.attention["1"], source.attention["2"] = true, true
    source.notify(); Run(1)
    Check(collapsed.badgeText == "2" and collapsed.badge.shown and collapsed.badgeTone == "warning", target .. ": attention count in warn colour")
    local warn = core.UITheme.Colors.warning
    Check(collapsed.badge.textColor[1] == warn[1], target .. ": warn colour applied")
    Check((FF._flashes or 0) == flashes + 1 and collapsed.flashCount == own + 1, target .. ": flash once on increase")
    source.notify(); Run(1)
    Check((FF._flashes or 0) == flashes + 1, target .. ": no flash without change")
    source.attention["2"] = nil
    source.notify(); Run(1)
    Check(collapsed.badgeText == "1" and (FF._flashes or 0) == flashes + 1, target .. ": no flash on decrease")
    display.frames[f1].appearance = { badgeFlash = false }
    source.attention["2"] = true
    FF:InvalidateLayout(f1); Run(); source.notify(); Run(1)
    Check((FF._flashes or 0) == flashes + 1 and collapsed.badgeText == "2", target .. ": badgeFlash off")
    display.frames[f1].appearance = { badge = "firstValue" }
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.badgeText == "5" and collapsed.badgeTone == "text", target .. ": firstValue badge")
    source.values["1"] = 123456
    source.notify(); Run(1)
    local expected = FF.ShortValue((core.FloatingFormat.Format({ status = "ok", kind = "count", value = 123456 }, { now = 1792339474 })))
    Check(collapsed.badgeText == expected and core.FloatingFormat.DisplayWidth(collapsed.badgeText) <= 8
        and expected:find(core.FloatingFormat.ELLIPSIS, 1, true), target .. ": firstValue truncated to 4 characters")
    display.frames[f1].appearance = { badge = "none" }
    FF:InvalidateLayout(f1); Run()
    Check(collapsed.badgeText == nil and not collapsed.badge.shown, target .. ": badge none")
    display.frames[f1].appearance = nil
    source.attention = {}
    Check(not collapsed.errorDot.shown, target .. ": no error dot when healthy")
    source.status["2"] = "error"
    source.notify(); Run(1)
    Check(collapsed.errorDot.shown and collapsed.hasError, target .. ": gray dot on error item")
    source.status["2"] = nil
    R:AddItem(f1, Ref(9, "GoneAddon:readings")); Run(1)
    Check(collapsed.errorDot.shown, target .. ": gray dot on provider-missing item")
    R:RemoveItem(f1, 3); source.notify(); Run(1)
    Check(not collapsed.errorDot.shown, target .. ": gray dot cleared")

    ---------------------------------------------------------------------------
    -- Mouse: collapsedMouse, tooltip, Alt collapse button
    ---------------------------------------------------------------------------
    Check(FF:IsFrameMouseEnabled(f1) and collapsed.yiboMouse, target .. ": collapsed widget takes the mouse by default")
    collapsed:Fire("OnEnter")
    local tip = env.GameTooltip
    Check(tip.owner == collapsed and tip.shown, target .. ": tooltip shown")
    for _, line in ipairs(tip.lines) do
        Check((line.text or line.label) ~= "VeryLongFrameNameHere", target .. ": tooltip has no title line")
    end
    local lines = FF:GetCollapsedTooltipLines(f1)
    Check(lines[1].kind == "row" and lines[1].name == "T1" and lines[2].name == "T2" and lines[2].value ~= nil,
        target .. ": tooltip starts with the rows, each with its value")
    Check(tip.lines[1].label == "T1", target .. ": tooltip rows rendered as name/value pairs")
    local footers = 0
    for _, line in ipairs(lines) do if line.kind == "footer" then footers = footers + 1 end end
    Check(footers == 1 and lines[#lines].kind == "footer" and lines[#lines].font == "small", target .. ": one small footer line, last")
    Check(lines[#lines].name == "左键展开 · 右键菜单 · Alt+拖动移动（Shift 不贴边）", target .. ": footer merges click, menu and Alt move")
    collapsed:Fire("OnLeave")
    collapsed:Fire("OnClick", "LeftButton")
    Check(not FF:IsCollapsed(f1) and widget:IsShown() and display.frames[f1].collapsed == nil, target .. ": left click expands")
    FF:Collapse(f1)
    display.frames[f1].appearance = { collapsedMouse = false }
    FF:InvalidateLayout(f1); Run()
    Check(not FF:IsFrameMouseEnabled(f1), target .. ": collapsedMouse off -> click-through")
    collapsed:Fire("OnClick", "LeftButton")
    Check(FF:IsCollapsed(f1), target .. ": click ignored while click-through")
    Alt(true)
    Check(FF:IsFrameMouseEnabled(f1), target .. ": Alt makes it clickable")
    collapsed:Fire("OnClick", "LeftButton")
    Check(not FF:IsCollapsed(f1), target .. ": Alt + click expands")
    local function CheckToolbar(owner)
        local minus, close = owner.collapseButton, owner.closeButton
        local right = 0
        for _, control in ipairs({ close, minus }) do
            local point = Point(control)
            Check(control.shown and control.yiboMouse and point[1] == "TOPRIGHT" and point[2] == owner
                and point[3] == "TOPRIGHT", target .. ": active inside toolbar")
            Check(control:GetWidth() > 0 and control:GetHeight() > 0 and point[4] <= right
                and point[4] - control:GetWidth() >= -owner:GetWidth(), target .. ": separate horizontal hit areas")
            local top = Point(owner.rows[1])[5]
            Check(point[5] <= top and point[5] - control:GetHeight() >= top - owner.rows[1]:GetHeight(),
                target .. ": buttons inside first row")
            right = point[4] - control:GetWidth()
        end
    end
    CheckToolbar(widget)
    local button = widget.collapseButton
    button:Fire("OnEnter")
    Check(env.GameTooltip.owner == button and env.GameTooltip.lines[1].text == "收缩", target .. ": collapse button tooltip 收缩")
    button:Fire("OnLeave")
    button:Fire("OnClick", "LeftButton")
    Check(FF:IsCollapsed(f1) and display.frames[f1].collapsed == true, target .. ": collapse button collapses")
    FF:Expand(f1)
    Alt(false)
    Check(not button.shown and not button.yiboMouse, target .. ": Alt up hides the collapse button")

    ---------------------------------------------------------------------------
    local L = core.FloatingLayout
    local height, top = widget:GetHeight(), Point(widget.rows[1])[5]
    local function Geometry(owner)
        local rect = L:GetFrameRect(owner.frameID)
        local parts = { owner:GetWidth(), owner:GetHeight(), rect.left, rect.bottom, rect.width, rect.height }
        local function Add(control)
            for _, v in ipairs(Point(control)) do parts[#parts + 1] = tostring(v) end
        end
        Add(owner)
        for _, row in ipairs(owner.rows) do if row:IsShown() then Add(row); Add(row.value); Add(row.name) end end
        return table.concat(parts, "|")
    end
    local before = Geometry(widget)
    Alt(true)
    Check(Geometry(widget) == before, target .. ": Alt down preserves all geometry")
    Alt(false)
    Check(Geometry(widget) == before, target .. ": Alt up preserves all geometry")
    Alt(true)
    local close = widget.closeButton
    local savedLayout = display.frames[f1].layout
    display.frames[f1].layout = { anchor = "TOPRIGHT", x = 100, y = 100 }
    FF:SetAppearance(f1, "background", false); Run()
    CheckToolbar(widget)
    local edge = Geometry(widget)
    Alt(false)
    Check(Geometry(widget) == edge, target .. ": top edge release")
    Alt(true)
    Check(Geometry(widget) == edge and display.frames[f1].layout.x == 100 and display.frames[f1].layout.y == 100,
        target .. ": top edge Alt never saves clamped position")
    Check(Point(widget)[4] <= 0 and Point(widget)[5] <= 0, target .. ": toolbar clamped inside top-right edge")
    display.frames[f1].layout = savedLayout
    FF:SetAppearance(f1, "background", nil); Run()
    close:Fire("OnEnter")
    Check(env.GameTooltip.owner == close and env.GameTooltip.lines[1].text == "关闭悬浮框", target .. ": close tooltip")
    close:Fire("OnLeave")
    close:Fire("OnClick", "LeftButton")
    Check(not widget:IsShown() and display.frames[f1].visible == false, target .. ": close hides without deleting")
    FF:SetFrameShown(f1, true); Run()
    Alt(false)
    Check(widget:GetHeight() == height and Point(widget.rows[1])[5] == top and not close.yiboMouse,
        target .. ": Alt release restores original geometry")
    world.alt = true
    FF:SetInCombat(true)
    FF:SetAltDown(true)
    Check(not close.shown and widget.collapseButton.shown, target .. ": combat keeps collapse only")
    FF:SetInCombat(false)
    Alt(false)
    -- Item frames are click-through: hovering without Alt shows nothing.
    widget:Fire("OnEnter")
    Check(not FF:AreQuickButtonsShown(f1) and widget.yiboBodyMouse == false, target .. ": click-through item frame: no hover buttons without Alt")
    -- Collapsed right-click menu: 展开 / 编辑摆放 / 设置.
    display.frames[f1].appearance = nil
    FF:Collapse(f1); FF:InvalidateLayout(f1); Run()
    collapsed:Fire("OnClick", "RightButton")
    local menu = env.YiboCoreFloatingMenu
    Check(menu and menu:IsShown() and FF:IsCollapsed(f1), target .. ": right click opens the menu, frame stays collapsed")
    local labels = {}
    for index, item in ipairs(FF.menuItems) do labels[index] = item.label end
    Check(table.concat(labels, "/") == "展开/编辑摆放/外观…/设置", target .. ": menu 展开 / 编辑摆放 / 外观… / 设置")
    Check(menu.buttons[1]:IsShown() and menu.buttons[4]:IsShown(), target .. ": menu buttons shown")
    -- Restyle (2026-12-19): flat 24 px rows with body text in one panel, a
    -- separator between 展开 and the settings group.
    local MR = core.UITheme.MenuRow
    Check(menu.buttons[1]:GetHeight() == MR.height and menu.buttons[1].label.fontSize == core.UITheme.Font.body
        and menu.buttons[1].label:GetJustifyH() == "LEFT" and menu.buttons[1].template == nil, target .. ": flat 24 px rows, body font, left aligned")
    Check(menu.separators[1] and menu.separators[1].shown and Point(menu.buttons[2])[5] == -(MR.inset + MR.height + MR.separator),
        target .. ": separator between 展开 and the settings group")
    Check(menu:GetHeight() == MR.inset * 2 + MR.height * 4 + MR.separator, target .. ": panel height fits rows + separator")
    menu.buttons[2]:Fire("OnEnter")
    Check(menu.buttons[2].fill.shown and menu.buttons[2].bar.shown, target .. ": hover row: fill + accent bar")
    menu.buttons[2]:Fire("OnLeave")
    Check(not menu.buttons[2].fill.shown, target .. ": leave clears the highlight")
    -- Click inside on a client without the MouseIsOver global (Forever,
    -- 2026-12-19 “右键菜单点了没反应”): GLOBAL_MOUSE_DOWN with the cursor over a row,
    -- then the row's OnClick, must run the item.
    Check(env.MouseIsOver == nil, target .. ": MouseIsOver global absent in this client")
    env.TEST_MOUSE_OVER = menu.buttons[1]
    event("GLOBAL_MOUSE_DOWN", "LeftButton"); Run()
    Check(menu:IsShown(), target .. ": press on a row keeps the menu open")
    menu.buttons[1]:Fire("OnClick")
    Check(not FF:IsCollapsed(f1) and not menu:IsShown(), target .. ": 展开 expands and closes the menu")
    env.TEST_MOUSE_OVER = nil
    -- A legacy global that errors (Forever) is never consulted.
    FF:Collapse(f1); Run()
    env.MouseIsOver = function() error("removed internals") end
    FF:OpenCollapsedMenu(f1, collapsed)
    env.TEST_MOUSE_OVER = menu.buttons[2]
    event("GLOBAL_MOUSE_DOWN", "LeftButton"); Run()
    Check(menu:IsShown(), target .. ": erroring MouseIsOver global ignored")
    -- Row hit test missed (IsMouseOver false) but the row saw the press.
    env.TEST_MOUSE_OVER = nil
    event("GLOBAL_MOUSE_DOWN", "LeftButton"); menu.buttons[1]:Fire("OnMouseDown", "LeftButton"); Run()
    Check(menu:IsShown(), target .. ": press flagged by the row keeps the menu open")
    env.MouseIsOver = nil
    -- Outside press closes (deferred one frame).
    event("GLOBAL_MOUSE_DOWN", "LeftButton")
    Check(menu:IsShown(), target .. ": outside press closes only after the deferred check")
    Run()
    Check(not menu:IsShown() and FF:IsCollapsed(f1), target .. ": outside press closes the menu")
    -- A close check left over from an earlier press does not hide a re-opened menu.
    FF:OpenCollapsedMenu(f1, collapsed)
    event("GLOBAL_MOUSE_DOWN", "LeftButton")
    FF:OpenCollapsedMenu(f1, collapsed); Run()
    Check(menu:IsShown(), target .. ": re-open cancels the pending close")
    menu:Hide()
    -- Combat: disabled rows are muted and do nothing.
    FF:SetInCombat(true)
    FF:OpenCollapsedMenu(f1, collapsed)
    Check(menu.buttons[2].state == "disabled" and not menu.buttons[2]:IsEnabled(), target .. ": combat rows disabled")
    menu.buttons[2]:Fire("OnEnter")
    Check(not menu.buttons[2].fill.shown, target .. ": disabled rows never highlight")
    Check(select(2, FF:RunMenuItem("edit")) == "disabled", target .. ": disabled item refused")
    menu:Hide()
    FF:SetInCombat(false)
    FF:Expand(f1); Run()
    FF:Collapse(f1); Run()
    FF:OpenCollapsedMenu(f1, collapsed)
    Check(FF:RunMenuItem("edit") and L:IsActive(), target .. ": 编辑摆放 enters placement mode")
    L:Exit(true)
    FF:OpenCollapsedMenu(f1, collapsed)
    FF:RunMenuItem("settings")
    Check(core.AccountView.frame:IsShown() and core.AccountView.activePageID == "settings"
        and core.AccountView.settingsTargetPageID == "floating", target .. ": 设置 opens the floating settings page")
    core.AccountView.frame:Hide()
    -- 外观… deep link: 悬浮框 · 外观 with this frame selected.
    FF:OpenCollapsedMenu(f1, collapsed)
    FF:RunMenuItem("appearance")
    Check(core.AccountView.frame:IsShown() and core.AccountView.settingsTargetPageID == "floatingAppearance"
        and core.AccountView._settingsKit.floating.appearanceSelected == f1, target .. ": 外观… opens the appearance page on this frame")
    core.AccountView.frame:Hide()
    FF:SetInCombat(true)
    local combatItems = FF:GetCollapsedMenuItems(f1)
    Check(not combatItems[1].disabled and combatItems[2].disabled and combatItems[3].disabled and combatItems[4].disabled,
        target .. ": combat disables edit, appearance and settings")
    FF:SetInCombat(false)
    FF:SetInCombat(true)
    local combatTip = FF:GetCollapsedTooltipLines(f1)
    Check(combatTip[#combatTip].name == "左键展开 · 右键菜单" and not combatTip[#combatTip].name:find("Alt", 1, true),
        target .. ": combat footer drops the drag hint")
    FF:SetInCombat(false)
    local tipLines = FF:GetCollapsedTooltipLines(f1)
    Check(tipLines[#tipLines].name:find("右键菜单", 1, true), target .. ": tooltip mentions the right-click menu")
    -- /yco float edit toggles placement mode.
    env.SlashCmdList.YIBOCORE("float edit")
    Check(L:IsActive(), target .. ": /yco float edit enters")
    env.SlashCmdList.YIBOCORE("float edit")
    Check(not L:IsActive(), target .. ": /yco float edit again = Done")
    FF:Expand(f1); Run()
    button:Fire("OnClick", "LeftButton")
    Check(not FF:IsCollapsed(f1), target .. ": hidden button does nothing")
    display.frames[f1].appearance = nil
    FF:InvalidateLayout(f1); Run()

    ---------------------------------------------------------------------------
    -- Hover quick buttons on an interactive feed frame (2026-12-19)
    ---------------------------------------------------------------------------
    FF:Expand(feedID); Run()
    local feedWidget = FF:GetWidget(feedID)
    Check(feedWidget:IsShown() and feedWidget.yiboBodyMouse == true and feedWidget.yiboHoverable,
        target .. ": interactive feed takes the mouse for hover detection")
    Check(not FF:AreQuickButtonsShown(feedID), target .. ": no quick buttons before hover")
    env.TEST_MOUSE_OVER = feedWidget
    feedWidget:Fire("OnEnter")
    Check(not FF:AreQuickButtonsShown(feedID), target .. ": hover alone never opens toolbar")
    env.TEST_MOUSE_OVER = nil
    feedWidget:Fire("OnLeave")
    local normalHeight, normalGeometry = feedWidget:GetHeight(), Geometry(feedWidget)
    Alt(true)
    CheckToolbar(feedWidget)
    Check(Geometry(feedWidget) == normalGeometry, target .. ": feed Alt geometry")
    Alt(false)
    Check(Geometry(feedWidget) == normalGeometry, target .. ": feed Alt release geometry")
    Alt(true)
    feedWidget.collapseButton:Fire("OnClick", "LeftButton"); Run()
    Check(FF:IsCollapsed(feedID) and not feedWidget:IsShown(), target .. ": Alt feed collapse")
    FF:Expand(feedID); Run()
    feedWidget.closeButton:Fire("OnClick", "LeftButton"); Run()
    Check(not feedWidget:IsShown() and display.frames[feedID].visible == false, target .. ": Alt feed close")
    FF:SetFrameShown(feedID, true); Alt(false); Run()
    Check(feedWidget:GetHeight() == normalHeight, target .. ": feed restores normal size")
    -- Combat: no hover buttons; click-through feeds only with Alt.
    FF:SetInCombat(true)
    feedWidget:Fire("OnEnter")
    Check(not FF:AreQuickButtonsShown(feedID) and not feedWidget.yiboHoverable, target .. ": no hover buttons in combat")
    FF:SetInCombat(false)
    FF:SetAppearance(feedID, "clickThrough", true); Run()
    feedWidget:Fire("OnEnter")
    Check(not FF:AreQuickButtonsShown(feedID) and feedWidget.yiboBodyMouse == false, target .. ": click-through feed: no hover buttons")
    Alt(true)
    Check(FF:AreQuickButtonsShown(feedID) and feedWidget.closeButton.shown, target .. ": click-through feed: buttons while Alt is held")
    Alt(false)
    Check(not FF:AreQuickButtonsShown(feedID), target .. ": Alt up hides them")
    FF:SetAppearance(feedID, "clickThrough", nil); Run()
    FF:Collapse(feedID); Run()
    env.TEST_MOUSE_OVER = nil

    ---------------------------------------------------------------------------
    -- Conditions: combat
    ---------------------------------------------------------------------------
    Check(FF:GetFrameAlpha(f1) == 1, target .. ": full alpha out of combat")
    event("PLAYER_REGEN_DISABLED")
    Check(math.abs(FF:GetFrameAlpha(f1) - 0.3) < 1e-9 and widget:IsShown() and R:IsFrameVisible(f1), target .. ": combat fade to 30%, reads kept")
    event("PLAYER_REGEN_ENABLED")
    Check(FF:GetFrameAlpha(f1) == 1, target .. ": alpha restored after combat")
    display.frames[f1].appearance = { alpha = 0.5 }
    FF:InvalidateLayout(f1); Run()
    event("PLAYER_REGEN_DISABLED")
    Check(math.abs(FF:GetFrameAlpha(f1) - 0.15) < 1e-9, target .. ": fade multiplies appearance alpha")
    event("PLAYER_REGEN_ENABLED")
    display.frames[f1].appearance = nil
    display.frames[f1].conditions = { combat = "collapse" }
    FF:InvalidateLayout(f1); Run()
    event("PLAYER_REGEN_DISABLED")
    Check(FF:IsCollapsed(f1) and collapsed:IsShown() and display.frames[f1].collapsed == nil, target .. ": combat collapse not persisted")
    Check(R:IsFrameVisible(f1) and FF:GetFrameAlpha(f1) == 1, target .. ": combat collapse keeps reads, no fade")
    event("PLAYER_REGEN_ENABLED")
    Check(not FF:IsCollapsed(f1) and widget:IsShown(), target .. ": restored after combat")
    event("PLAYER_REGEN_DISABLED")
    FF:Expand(f1)
    Check(not FF:IsCollapsed(f1) and widget:IsShown(), target .. ": manual expand during combat collapse")
    event("PLAYER_REGEN_ENABLED"); event("PLAYER_REGEN_DISABLED")
    Check(FF:IsCollapsed(f1), target .. ": next fight collapses again")
    event("PLAYER_REGEN_ENABLED")
    display.frames[f1].collapsed = true
    FF:Sync()
    event("PLAYER_REGEN_DISABLED"); event("PLAYER_REGEN_ENABLED")
    Check(FF:IsCollapsed(f1) and display.frames[f1].collapsed == true, target .. ": persisted collapse survives combat")
    FF:Expand(f1)
    display.frames[f1].conditions = { combat = "hide" }
    FF:Sync()
    event("PLAYER_REGEN_DISABLED")
    Check(not FF:ShouldShow(f1) and not widget:IsShown() and not R:IsFrameVisible(f1), target .. ": combat hide stops reads")
    event("PLAYER_REGEN_ENABLED")
    Check(widget:IsShown() and R:IsFrameVisible(f1), target .. ": shown again after combat")
    display.frames[f1].conditions = { combat = "show" }
    FF:Sync()
    event("PLAYER_REGEN_DISABLED")
    Check(FF:GetFrameAlpha(f1) == 1 and widget:IsShown(), target .. ": combat show")
    event("PLAYER_REGEN_ENABLED")
    -- Global defaults override.
    display.frames[f1].conditions = nil
    display.defaults.conditions = { combat = "hide" }
    FF:Sync()
    event("PLAYER_REGEN_DISABLED")
    Check(not widget:IsShown(), target .. ": defaults.conditions override built-in")
    event("PLAYER_REGEN_ENABLED")
    display.defaults.conditions = nil
    FF:Sync()

    ---------------------------------------------------------------------------
    -- Conditions: instance, rest, pet battle
    ---------------------------------------------------------------------------
    world.instance = true
    event("ZONE_CHANGED_NEW_AREA")
    Check(widget:IsShown() and R:IsFrameVisible(f1), target .. ": instance show by default")
    display.frames[f1].conditions = { instance = "hide" }
    FF:Sync()
    Check(not widget:IsShown() and not R:IsFrameVisible(f1), target .. ": instance hide stops reads")
    world.instance = false
    event("PLAYER_ENTERING_WORLD")
    Check(widget:IsShown() and R:IsFrameVisible(f1), target .. ": leaving the instance shows it")
    display.frames[f1].conditions = { restOnly = true }
    FF:Sync()
    Check(not widget:IsShown() and not R:IsFrameVisible(f1), target .. ": restOnly hides outside rest")
    world.resting = true
    event("PLAYER_UPDATE_RESTING")
    Check(widget:IsShown() and R:IsFrameVisible(f1), target .. ": restOnly shows while resting")
    world.resting = false
    event("PLAYER_UPDATE_RESTING")
    Check(not widget:IsShown(), target .. ": rest left -> hidden")
    FF:Collapse(f1)
    Check(not collapsed:IsShown() and not R:IsFrameVisible(f1), target .. ": hidden beats collapsed")
    FF:Expand(f1)
    display.frames[f1].conditions = nil
    FF:Sync()

    local supports = core.Target:Has("pet-battles")
    Check(FF:SupportsPetBattles() == supports, target .. ": pet battles follow target-features")
    Check((FF._eventFrame.events.PET_BATTLE_OPENING_START == true) == supports
        and (FF._eventFrame.events.PET_BATTLE_CLOSE == true) == supports, target .. ": pet battle events only where supported")
    Check(FF._eventFrame.events.PLAYER_UPDATE_RESTING and FF._eventFrame.events.ZONE_CHANGED_NEW_AREA
        and FF._eventFrame.events.PLAYER_ENTERING_WORLD and not FF._eventFrame.events.OnUpdate, target .. ": condition events registered")
    world.petBattle = true
    event("PET_BATTLE_OPENING_START"); event("ZONE_CHANGED_NEW_AREA")
    if supports then
        Check(not widget:IsShown() and not R:IsFrameVisible(f1), target .. ": pet battle hides by default")
        display.frames[f1].conditions = { petBattle = "show" }
        FF:Sync()
        Check(widget:IsShown(), target .. ": pet battle show")
        display.frames[f1].conditions = nil
        FF:Sync()
    else
        Check(widget:IsShown() and R:IsFrameVisible(f1), target .. ": pet battle ignored on unsupported target")
    end
    world.petBattle = false
    event("PET_BATTLE_CLOSE"); event("ZONE_CHANGED_NEW_AREA")
    Check(widget:IsShown() and R:IsFrameVisible(f1), target .. ": shown after the pet battle")

    ---------------------------------------------------------------------------
    -- mouseoverFade through Alt
    ---------------------------------------------------------------------------
    display.frames[f1].conditions = { mouseoverFade = true }
    FF:Sync()
    widget:Fire("OnEnter")
    Check(FF:GetFrameAlpha(f1) == 1, target .. ": no hover fade without Alt")
    Alt(true)
    Check(widget.yiboBodyMouse == true, target .. ": frame takes the mouse with Alt")
    widget:Fire("OnEnter")
    Check(math.abs(FF:GetFrameAlpha(f1) - 0.2) < 1e-9, target .. ": Alt + hover fades to 20%")
    widget:Fire("OnLeave")
    Check(FF:GetFrameAlpha(f1) == 1, target .. ": leave restores alpha")
    widget:Fire("OnEnter")
    Alt(false)
    Check(FF:GetFrameAlpha(f1) == 1, target .. ": Alt up restores alpha")
    display.frames[f1].conditions = nil
    FF:Sync()

    ---------------------------------------------------------------------------
    -- Master switch / delete with collapsed frames
    ---------------------------------------------------------------------------
    FF:Collapse(f1)
    FF:SetAllShown(false)
    Check(not collapsed:IsShown() and not R:IsFrameVisible(f1), target .. ": runtime hide hides collapsed widget")
    FF:SetAllShown(true)
    Check(collapsed:IsShown() and R:IsFrameVisible(f1), target .. ": collapsed widget back")
    R:DeleteFrame(f1); Run()
    Check(FF:GetCollapsedWidget(f1) == nil and not collapsed:IsShown(), target .. ": deleted collapsed frame removed")
    print(target .. ": ok")
end

print("PASS floating collapse: " .. checks .. " checks")
