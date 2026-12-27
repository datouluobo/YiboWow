-- Feed frame visibility (design §3.8, 2026-12-18 MoP report: the TaskHub hub
-- frame was enabled but nothing showed).  Boots the real target manifests,
-- registers a `display.feeds` provider only after Core is ready (like
-- YiboTaskHub), with 0 rows, collapses it on first registration (TaskHub's
-- quiet default) and checks: the collapsed widget is shown, has no badge,
-- sits at the provider's defaultAnchor clear of the side action bars and
-- inside the screen; expanded with 0 rows (and while rows are still pending,
-- and when the provider is gone) the frame stays shown with its title and a
-- muted placeholder line; rows replace the placeholder; frames above other
-- MEDIUM widgets.
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/FloatingFeedVisibilitySpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local env, core, event, flush = Boot(target)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    local FF, F = core.FloatingFrames, core.FloatingFeeds
    local clock, timers = 1000, {}
    local function Timer(delay, callback) timers[#timers + 1] = { at = clock + delay, callback = callback } end
    F:SetClock(function() return clock end, function() return 1792339474 end, Timer)
    FF:SetTimer(Timer)
    local function Run()
        clock = clock + 1
        local ran = true
        while ran do
            ran = false
            for index, timer in ipairs(timers) do
                if timer.at <= clock then table.remove(timers, index); timer.callback(); ran = true; break end
            end
        end
    end
    local UI = env.UIParent
    local SW, SH = UI:GetWidth(), UI:GetHeight()

    -- Late registration (after CORE_READY), 0 rows, collapsed at once.
    local rows = {}
    core:RegisterAddon("HubAddon", { requiredAPI = 16 })
    local ref = assert(core.Contracts:Register("HubAddon", { kind = "provider", name = "display.feeds", providerID = "HubAddon:hub",
        version = { major = 1, minor = 0 }, methods = {
            Describe = function() return { title = "Hub", icon = "Interface\\Icons\\INV_Misc_Note_01", defaultAnchor = "RIGHT" } end,
            GetRows = function() return { rows = rows, total = #rows, attentionCount = 0 } end,
            Activate = function() return true end,
        } }))
    local frameID = F:FindFrame("HubAddon:hub")
    Check(frameID ~= nil, target .. ": feed frame created on late registration")
    Check(FF:Collapse(frameID) == true, target .. ": provider collapses its new frame")
    Run(); Run()
    local display = core.Database:GetDB().settings.floatingDisplay
    Check(display.enabled ~= false and display.frames[frameID].visible == true, target .. ": enabled and eye on")
    Check(FF:IsActive(frameID) and F:IsFrameVisible(frameID), target .. ": 0-row feed frame is active and fetched")
    Check(F:GetRows(frameID).state == "ok" and #F:GetRows(frameID).rows == 0, target .. ": provider returned 0 rows")

    local collapsed = FF:GetCollapsedWidget(frameID)
    Check(collapsed and collapsed:IsShown(), target .. ": collapsed widget shown with 0 rows")
    Check(collapsed.badgeText == nil and not collapsed.badge.shown, target .. ": no badge without attention")
    Check(collapsed.icon.shown and collapsed.icon.texture == "Interface\\Icons\\INV_Misc_Note_01", target .. ": describe icon shown")
    Check(collapsed:GetFrameLevel() == FF.FRAME_LEVEL, target .. ": raised above other MEDIUM frames")
    local center = collapsed.points[1]
    Check(center[1] == "CENTER" and center[3] == "CENTER" and center[4] == 0 and center[5] == 0, target .. ": centered collapsed feed")
    display.frames[frameID].layout = nil -- legacy provider placement
    FF:Reposition()
    local layout = FF:GetLayout(frameID)
    local point = collapsed.points[1]
    Check(layout.anchor == "RIGHT" and point[1] == "RIGHT" and point[3] == "RIGHT", target .. ": placed at the provider's RIGHT anchor")
    Check(point[4] == -FF.SIDE_EDGE_INSET and point[5] == 0, target .. ": inset clear of the right side action bars")
    -- Rect within the screen.
    local width, height = collapsed:GetWidth(), collapsed:GetHeight()
    local right = SW + point[4]
    local left, bottom, top = right - width, SH / 2 + point[5] - height / 2, SH / 2 + point[5] + height / 2
    Check(left >= 0 and right <= SW and bottom >= 0 and top <= SH, target .. ": collapsed widget inside the screen")
    -- Corner anchors keep the plain -24 offset.
    local corner = FF:GetLayout("missing")
    Check(corner.anchor == "TOPRIGHT" and corner.x == -24, target .. ": unknown frame uses TOPRIGHT default")

    -- Expanded with 0 rows: title + muted placeholder, not hidden.
    FF:Expand(frameID); Run()
    local widget = FF:GetWidget(frameID)
    Check(widget and widget:IsShown() and not collapsed:IsShown(), target .. ": expanded 0-row feed frame shown")
    Check(widget.feedEmpty == true, target .. ": marked empty")
    local shown = {}
    for _, row in ipairs(widget.rows) do if row.shown then shown[#shown + 1] = row end end
    Check(#shown == 2 and shown[1].kind == "title" and shown[1].name.text == "Hub", target .. ": title line")
    Check(shown[2].kind == "empty" and shown[2].name.text == "暂无可做的事", target .. ": muted 'nothing to do' line")
    local muted = core.UITheme.Colors.muted
    Check(shown[2].name.textColor[1] == muted[1] and shown[2].name.textColor[2] == muted[2], target .. ": placeholder is muted")
    Check(not shown[1].yiboMouse and not shown[2].yiboMouse, target .. ": placeholder lines are not clickable")
    Check(widget:GetWidth() >= FF.FEED_MIN_WIDTH, target .. ": minimum feed width")
    Check(widget.points[1][1] == "RIGHT", target .. ": expanded frame at the same anchor")

    -- English placeholder.
    core.Locale.previewLanguage = "en"
    FF:InvalidateLayout(frameID); Run()
    shown = {}
    for _, row in ipairs(widget.rows) do if row.shown then shown[#shown + 1] = row end end
    Check(shown[2].name.text == "Nothing to do right now", target .. ": English placeholder")
    core.Locale.previewLanguage = nil

    -- Rows replace the placeholder.
    rows = { { id = "a", text = "Alpha" } }
    core.Contracts:NotifyChanged("HubAddon", ref, {}); Run(); Run()
    shown = {}
    for _, row in ipairs(widget.rows) do if row.shown then shown[#shown + 1] = row end end
    Check(widget:IsShown() and not widget.feedEmpty and #shown == 1 and shown[1].name.text == "Alpha", target .. ": rows replace the placeholder")

    -- Rows gone again: placeholder back, frame still shown.
    rows = {}
    core.Contracts:NotifyChanged("HubAddon", ref, {}); Run(); Run()
    Check(widget:IsShown() and widget.feedEmpty, target .. ": back to placeholder when rows disappear")

    -- Provider unregistered: placeholder names the state, frame still shown.
    core.Contracts:Unregister("HubAddon", ref); Run()
    shown = {}
    for _, row in ipairs(widget.rows) do if row.shown then shown[#shown + 1] = row end end
    Check(widget:IsShown() and shown[2] and shown[2].name.text == "插件未加载", target .. ": provider missing placeholder")

    -- Master switch still hides it.
    FF:SetEnabled(false)
    Check(not widget:IsShown(), target .. ": master switch hides the feed frame")
    FF:SetEnabled(true)
    Check(widget:IsShown(), target .. ": shown again")
end

print("PASS floating feed visibility: " .. checks .. " checks")
