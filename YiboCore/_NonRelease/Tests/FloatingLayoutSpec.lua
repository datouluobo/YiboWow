-- Core.FloatingLayout (UI/FloatingLayout.lua, design §6.1-6.5, phase 1).
-- Boots the real target manifests with a fake `display.readings` and
-- `display.feeds` provider and checks placement mode: Enter / Exit / Cancel,
-- combat refusal and auto-exit, eye-hidden / condition-hidden / collapsed
-- frames shown in edit mode and restored, empty frames not shown, frame
-- handles and row handles, frame drag with 9-grid anchor selection, screen
-- edge snap and Shift bypass, pixel -> UI unit conversion, row reorder, row
-- drop outside every frame -> new frame, undo (max 30), Cancel restoring the
-- snapshot (with confirmation), Esc = Done, feed frames movable, settings
-- workbench hidden and reopened; Alt move outside placement mode (no edit
-- mode, snapping, 9-grid save, no undo / merge / reorder, click without drag
-- unchanged, feed and collapsed frames movable, Alt release drops, combat
-- blocks and cancels).
-- Run from the workspace root: lua YiboCore/_NonRelease/Tests/FloatingLayoutSpec.lua
local Boot = dofile("_NonRelease/CoreRetailR2/Harness.lua")
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

local function ReadingsProvider(core, owner, providerID)
    core:RegisterAddon(owner, { requiredAPI = 16 })
    local methods = {
        Read = function(request)
            local readings = {}
            for index, ref in ipairs(request.refs) do
                readings[index] = { status = "ok", kind = "count", value = ref.objectID, observedAt = 1792339000 }
            end
            return { readings = readings }
        end,
        Describe = function(request)
            local items = {}
            for index, ref in ipairs(request.refs) do items[index] = { title = "Title " .. ref.objectID, shortTitle = "T" .. ref.objectID } end
            return { items = items }
        end,
        Search = function() return { rows = {} } end,
    }
    assert(core.Contracts:Register(owner, { kind = "provider", name = "display.readings", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
end

local function FeedProvider(core, owner, providerID)
    core:RegisterAddon(owner, { requiredAPI = 16 })
    local methods = {
        Describe = function() return { title = "Hub", defaultAnchor = "TOPLEFT" } end,
        GetRows = function() return { rows = { { id = "a", text = "Alpha" } }, total = 1, attentionCount = 0 } end,
        Activate = function() return true end,
    }
    assert(core.Contracts:Register(owner, { kind = "provider", name = "display.feeds", providerID = providerID,
        version = { major = 1, minor = 0 }, methods = methods }))
end

local function Ref(objectID)
    return { providerID = "FakeAddon:readings", itemType = "thing", objectID = objectID, scope = { kind = "current" } }
end

local function Order(display, frameID)
    local result = {}
    for index, item in ipairs(display.frames[frameID].items) do result[index] = item.ref.objectID end
    return table.concat(result, ",")
end

local function ShownItemRows(widget)
    local rows = {}
    for _, row in ipairs(widget.rows) do if row.shown and row.model then rows[#rows + 1] = row end end
    return rows
end

for _, target in ipairs({ "Mists", "Forever", "Retail" }) do
    local world = { combat = false, popups = {} }
    local env, core, event, flush = Boot(target, nil, nil, function(env)
        env.InCombatLockdown = function() return world.combat end
        env.IsResting = function() return world.resting == true end
        env.StaticPopup_Show = function(name, ...)
            world.popups[#world.popups + 1] = name
            return { which = name }
        end
        env.StaticPopup_Hide = function(name) world.hidden = name end
    end)
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    Check(core:IsInitialized(), target .. ": Core ready")
    local FF, R, F, L = core.FloatingFrames, core.FloatingReadings, core.FloatingFeeds, core.FloatingLayout
    Check(L and type(L.Enter) == "function" and type(L.Exit) == "function" and type(L.Cancel) == "function"
        and type(L.IsActive) == "function", target .. ": Core.FloatingLayout API exposed")
    local display = core.Database:GetDB().settings.floatingDisplay
    local clock, timers = 1000, {}
    local function Timer(delay, callback) timers[#timers + 1] = { at = clock + delay, callback = callback } end
    R:SetClock(function() return clock end, function() return 1792339474 end, Timer)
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

    ---------------------------------------------------------------------------
    -- Pure geometry
    ---------------------------------------------------------------------------
    Check(L.AnchorFor(100, 900, SW, SH) == "TOPLEFT" and L.AnchorFor(800, 900, SW, SH) == "TOP"
        and L.AnchorFor(1500, 900, SW, SH) == "TOPRIGHT" and L.AnchorFor(100, 500, SW, SH) == "LEFT"
        and L.AnchorFor(800, 500, SW, SH) == "CENTER" and L.AnchorFor(1500, 500, SW, SH) == "RIGHT"
        and L.AnchorFor(100, 100, SW, SH) == "BOTTOMLEFT" and L.AnchorFor(800, 100, SW, SH) == "BOTTOM"
        and L.AnchorFor(1500, 100, SW, SH) == "BOTTOMRIGHT", target .. ": 9-grid anchor by screen thirds")
    local lay = L.LayoutFor(1400, 700, 100, 50, SW, SH)
    Check(lay.anchor == "TOPRIGHT" and lay.x == -100 and lay.y == -250, target .. ": TOPRIGHT offset from the same UIParent point")
    lay = L.LayoutFor(750, 475, 100, 50, SW, SH)
    Check(lay.anchor == "CENTER" and lay.x == 0 and lay.y == 0, target .. ": CENTER offset")
    lay = L.LayoutFor(10, 20, 100, 50, SW, SH)
    Check(lay.anchor == "BOTTOMLEFT" and lay.x == 10 and lay.y == 20, target .. ": BOTTOMLEFT offset")
    local left, bottom, xe, ye = L.SnapToEdges(1600 - 100 - 6, 500, 100, 50, SW, SH, 8, 4)
    Check(left == 1496 and bottom == 500 and xe == "RIGHT" and ye == nil, target .. ": right edge within 8 snaps with 4 margin")
    left, bottom, xe, ye = L.SnapToEdges(5, 3, 100, 50, SW, SH, 8, 4)
    Check(left == 4 and bottom == 4 and xe == "LEFT" and ye == "BOTTOM", target .. ": horizontal and vertical snap independently")
    left, bottom, xe, ye = L.SnapToEdges(20, 500, 100, 50, SW, SH, 8, 4)
    Check(left == 20 and xe == nil and ye == nil, target .. ": beyond threshold no snap")
    Check(L.PixelsToUnits(8, 768, 1) == 8, target .. ": 768 px at scale 1 -> 1 px per unit")
    Check(math.abs(L.PixelsToUnits(8, 1536, 1) - 4) < 1e-9, target .. ": high-res screen halves the unit threshold")
    Check(math.abs(L.PixelsToUnits(8, 768, 0.5) - 16) < 1e-9, target .. ": UI scale 0.5 doubles it")
    Check(L.PixelsToUnits(8, nil, 1) == 8, target .. ": unknown physical size falls back to 1:1")
    Check(L:GetSnapThreshold() == 8, target .. ": no GetPhysicalScreenSize -> 8 units")
    env.GetPhysicalScreenSize = function() return 3072, 1536 end
    Check(math.abs(L:GetSnapThreshold() - 4) < 1e-9, target .. ": threshold converted by physical size")
    UI.GetEffectiveScale = function() return 0.5 end
    Check(math.abs(L:GetSnapThreshold() - 8) < 1e-9, target .. ": threshold converted by UI scale")
    env.GetPhysicalScreenSize, UI.GetEffectiveScale = nil, nil

    ---------------------------------------------------------------------------
    -- Frames
    ---------------------------------------------------------------------------
    Check(L:Enter() == false, target .. ": Enter refused without placeable frames")
    ReadingsProvider(core, "FakeAddon", "FakeAddon:readings")
    FeedProvider(core, "HubAddon", "HubAddon:feed")
    local f1 = assert(R:CreateFrame("Main"))
    for id = 1, 4 do R:AddItem(f1, Ref(id)) end
    local fEye = assert(R:CreateFrame("Eye"))
    R:AddItem(fEye, Ref(10))
    local fRest = assert(R:CreateFrame("Rest"))
    R:AddItem(fRest, Ref(20))
    local fCollapsed = assert(R:CreateFrame("Folded"))
    R:AddItem(fCollapsed, Ref(30))
    local fEmpty = assert(R:CreateFrame("Empty"))
    -- Exercise drag, undo and cancel with a pre-center save (no explicit offsets).
    for _, id in ipairs(display.frameOrder) do display.frames[id].layout = nil end
    display.frames[fRest].conditions = { restOnly = true }
    Run()
    FF:SetFrameShown(fEye, false)
    FF:Collapse(fCollapsed)
    Run()
    local feedID = F:FindFrame("HubAddon:feed")
    Check(feedID and FF:GetWidget(feedID):IsShown(), target .. ": feed frame shown")
    Check(not (FF:GetWidget(fEye) and FF:GetWidget(fEye):IsShown()), target .. ": eye-hidden frame hidden normally")
    Check(not (FF:GetWidget(fRest) and FF:GetWidget(fRest):IsShown()), target .. ": restOnly frame hidden outside rest")
    Check(FF:GetCollapsedWidget(fCollapsed):IsShown(), target .. ": collapsed frame shows its badge")

    -- Combat refusal.
    world.combat = true
    local ok, reason = L:Enter()
    Check(ok == false and reason == "combat" and not L:IsActive(), target .. ": Enter refused in combat")
    world.combat = false

    -- Settings workbench open before Enter.
    core.AccountView:ShowSettings("general")
    local view = core.AccountView
    Check(view.frame:IsShown() and view.activePageID == "settings", target .. ": workbench open")

    local messages = #env.TEST_MESSAGES
    local entered, enterReason = L:Enter()
    Check(entered == true and L:IsActive() and FF:IsEditMode(), target .. ": Enter (" .. tostring(enterReason) .. ")")
    Check(L:Enter() == false, target .. ": Enter twice refused")
    Check(not view.frame:IsShown(), target .. ": workbench hidden on Enter")
    local bar = env[L.BAR_NAME]
    Check(bar and bar:IsShown() and bar.title.text == "编辑摆放" and bar.done.label.text == "完成"
        and bar.cancel.label.text == "取消" and bar.undo.label.text == "撤销", target .. ": edit bar with title, Undo, Cancel, Done")
    local special = false
    for _, name in ipairs(env.UISpecialFrames) do if name == L.BAR_NAME then special = true end end
    Check(special, target .. ": edit bar closes on Esc (UISpecialFrames)")
    Check(not bar.undo.enabled, target .. ": Undo disabled with an empty stack")
    Check(FF:GetWidget(fEye):IsShown() and FF:GetFrameAlpha(fEye) == 0.5, target .. ": eye-hidden frame shown at 50%")
    Check(FF:GetWidget(fRest):IsShown() and FF:GetFrameAlpha(fRest) == 1, target .. ": condition-hidden frame shown")
    Check(FF:GetWidget(fCollapsed):IsShown() and not FF:GetCollapsedWidget(fCollapsed):IsShown(),
        target .. ": collapsed frame shown expanded")
    Check(display.frames[fCollapsed].collapsed == true, target .. ": collapsed flag untouched")
    Check(not (FF:GetWidget(fEmpty) and FF:GetWidget(fEmpty):IsShown()), target .. ": empty frame not shown")
    Check(R:IsFrameVisible(fEye) and R:IsFrameVisible(fRest), target .. ": shown frames get data in edit mode")

    -- Handles.
    local handles = L:GetHandles(f1)
    Check(handles and handles.strip:IsShown() and handles.strip.text.text == "Main", target .. ": frame handle shows frame name")
    Check(handles.strip.side == "TOP" and handles.strip.points[1][1] == "BOTTOMLEFT", target .. ": title strip above the frame")
    local shownHandles = 0
    for _, handle in ipairs(handles.rows) do if handle.shown then shownHandles = shownHandles + 1 end end
    Check(shownHandles == 4 and #handles.rows[1].dots == 6 and handles.rows[1].itemIndex == 1,
        target .. ": one six-dot row handle per item row (textures, no glyph)")
    local feedHandles = L:GetHandles(feedID)
    local feedRowHandles = 0
    for _, handle in ipairs(feedHandles.rows) do if handle.shown then feedRowHandles = feedRowHandles + 1 end end
    Check(feedHandles.strip:IsShown() and feedRowHandles == 0, target .. ": feed frame has a title strip, no row handles")
    Check(not FF:IsFrameMouseEnabled(feedID), target .. ": feed clicks off in edit mode")

    ---------------------------------------------------------------------------
    -- Frame drag
    ---------------------------------------------------------------------------
    local rect = L:GetFrameRect(f1)
    local w, h = rect.width, rect.height
    Check(math.abs(rect.left - (SW - 24 - w)) < 1e-6 and math.abs(rect.bottom - (SH - 180 - h)) < 1e-6,
        target .. ": rect from default TOPRIGHT layout")
    -- Drag to the bottom-left third, away from edges.
    local sx, sy = rect.left + 5, rect.bottom + 5
    Check(L:BeginFrameDrag(f1, sx, sy) == true, target .. ": frame drag starts")
    Check(L:BeginRowDrag(f1, 1, sx, sy) == nil, target .. ": one drag at a time")
    local tx, ty = 200 - rect.left, 150 - rect.bottom
    L:DragTo(sx + tx, sy + ty, false)
    local result = assert(L:Drop(sx + tx, sy + ty, false))
    Check(result.changed and result.layout.anchor == "BOTTOMLEFT" and math.abs(result.layout.x - 200) < 1e-6
        and math.abs(result.layout.y - 150) < 1e-6, target .. ": drop picks BOTTOMLEFT anchor with offset")
    Check(display.frames[f1].layout.anchor == "BOTTOMLEFT", target .. ": layout applied live")
    local p = FF:GetWidget(f1).points[1]
    Check(p[1] == "BOTTOMLEFT" and p[3] == "BOTTOMLEFT" and math.abs(p[4] - 200) < 1e-6, target .. ": Reposition used the new anchor (growth follows)")
    Check(L:GetUndoCount() == 1 and bar.undo.enabled, target .. ": drop pushes one undo step")

    -- Edge snap to the right edge, with highlight.
    rect = L:GetFrameRect(f1)
    sx, sy = rect.left, rect.bottom
    L:BeginFrameDrag(f1, sx, sy)
    local dx = (SW - w - 5) - rect.left
    local dy = (SH / 2 - h / 2) - rect.bottom
    L:DragTo(sx + dx, sy + dy, false)
    local edges = L:GetHighlightedEdges()
    Check(edges.RIGHT and not edges.LEFT and not edges.TOP, target .. ": right edge highlighted while within threshold")
    result = assert(L:Drop(sx + dx, sy + dy, false))
    Check(result.layout.anchor == "RIGHT" and math.abs(result.layout.x - (-4)) < 1e-6, target .. ": snapped to right with 4 px margin, RIGHT anchor")
    Check(next(L:GetHighlightedEdges()) == nil, target .. ": highlight cleared on drop")

    -- Shift bypasses snapping.
    rect = L:GetFrameRect(f1)
    sx, sy = rect.left, rect.bottom
    L:BeginFrameDrag(f1, sx, sy)
    dx = (SW - w - 6) - rect.left
    L:DragTo(sx + dx, sy, true)
    Check(next(L:GetHighlightedEdges()) == nil, target .. ": Shift shows no edge")
    result = assert(L:Drop(sx + dx, sy, true))
    Check(math.abs(result.layout.x - (-6)) < 1e-6, target .. ": Shift drop keeps exact position")

    -- Top-left corner snaps both axes.
    rect = L:GetFrameRect(f1)
    sx, sy = rect.left, rect.bottom
    L:BeginFrameDrag(f1, sx, sy)
    result = assert(L:Drop(sx + (3 - rect.left), sy + ((SH - h - 2) - rect.bottom), false))
    Check(result.layout.anchor == "TOPLEFT" and math.abs(result.layout.x - 4) < 1e-6 and math.abs(result.layout.y + 4) < 1e-6,
        target .. ": corner snap anchors TOPLEFT on both edges")
    Check(L:GetHandles(f1).strip.side == "BOTTOM", target .. ": strip moves below a frame touching the screen top")
    Check(L:GetUndoCount() == 4, target .. ": four frame moves recorded")

    -- Feed frame movable.
    rect = L:GetFrameRect(feedID)
    L:BeginFrameDrag(feedID, rect.left, rect.bottom)
    result = assert(L:Drop(800, 500, true))
    Check(result.changed and display.frames[feedID].layout and display.frames[feedID].layout.anchor == "CENTER",
        target .. ": feed frame moved, CENTER anchor")

    ---------------------------------------------------------------------------
    -- Row reorder
    ---------------------------------------------------------------------------
    Check(Order(display, f1) == "1,2,3,4", target .. ": initial order")
    local widget = FF:GetWidget(f1)
    rect = L:GetFrameRect(f1)
    local rows = ShownItemRows(widget)
    local rowHeight = rows[1]:GetHeight()
    local top = rect.bottom + rect.height - FF.PADDING
    local function SlotY(slot) return top - (slot - 1) * rowHeight end
    Check(L:BeginRowDrag(f1, 1, rect.left + 2, SlotY(1) - 2) == true, target .. ": row drag starts")
    L:DragTo(rect.left + 2, SlotY(4) + 1, false)
    Check(L:GetHandles(f1).line.shown, target .. ": insertion line previewed")
    result = assert(L:Drop(rect.left + 2, SlotY(4) + 1, false))
    Check(result.changed and Order(display, f1) == "2,3,1,4", target .. ": row moved before slot 4 via MoveItem")
    Check(not L:GetHandles(f1).line.shown, target .. ": insertion line hidden after drop")
    Run()
    -- Drop to end.
    L:BeginRowDrag(f1, 2, rect.left + 2, SlotY(2))
    result = assert(L:Drop(rect.left + 2, SlotY(5) + 1, false))
    Check(Order(display, f1) == "2,1,4,3", target .. ": row moved to end")
    Run()
    -- Outside every frame: a new frame (phase 2, see below); undone here.
    L:BeginRowDrag(f1, 1, rect.left + 2, SlotY(1))
    local split = L:Drop(rect.left + rect.width + 200, rect.bottom - 200, false)
    Check(split and split.newFrameID and Order(display, f1) == "1,4,3" and L:GetDrag() == nil,
        target .. ": row dropped outside every frame splits into a new frame")
    Check(L:Undo() and display.frames[split.newFrameID] == nil and Order(display, f1) == "2,1,4,3",
        target .. ": undo removes the split frame and puts the row back")
    Run()
    -- Same slot: no change.
    L:BeginRowDrag(f1, 1, rect.left + 2, SlotY(1))
    result = L:Drop(rect.left + 2, SlotY(1) + 1, false)
    Check(result and result.changed == false and L:GetUndoCount() == 7, target .. ": no-op drop not recorded")

    -- Undo: order then layout.
    Check(L:Undo() and Order(display, f1) == "2,3,1,4", target .. ": undo reverts the last reorder")
    Check(L:Undo() and Order(display, f1) == "1,2,3,4", target .. ": undo reverts the first reorder")
    Check(L:Undo() and display.frames[feedID].layout == nil, target .. ": undo restores the feed layout")
    Check(L:Undo() and display.frames[f1].layout.anchor == "RIGHT" and math.abs(display.frames[f1].layout.x + 6) < 1e-6,
        target .. ": undo restores the previous frame layout")

    -- Undo stack limit.
    for i = 1, 35 do
        rect = L:GetFrameRect(f1)
        L:BeginFrameDrag(f1, rect.left, rect.bottom)
        L:Drop(rect.left + ((i % 2 == 0) and 40 or -40), rect.bottom, true)
    end
    Check(L:GetUndoCount() == 30, target .. ": undo stack capped at 30")
    local undone = 0
    while L:Undo() do undone = undone + 1 end
    Check(undone == 30 and not bar.undo.enabled, target .. ": 30 undo steps, then empty")

    ---------------------------------------------------------------------------
    -- Cancel restores the snapshot (confirm when changed)
    ---------------------------------------------------------------------------
    Check(L:HasChanges(), target .. ": session has changes")
    local popups = #world.popups
    local cancelled, why = L:Cancel()
    Check(cancelled == false and why == "confirm" and world.popups[popups + 1] == L.CANCEL_POPUP and L:IsActive(),
        target .. ": Cancel with changes asks first")
    env.StaticPopupDialogs[L.CANCEL_POPUP].OnCancel()
    Check(L:IsActive(), target .. ": keep editing")
    -- Make a change, then accept the discard.
    rect = L:GetFrameRect(f1)
    L:BeginFrameDrag(f1, rect.left, rect.bottom)
    L:Drop(300, 300, true)
    L:BeginRowDrag(f1, 4, rect.left, SlotY(4))
    local layoutBefore = display.frames[f1].layout
    rect = L:GetFrameRect(f1)
    top = rect.bottom + rect.height - FF.PADDING
    L:Drop(rect.left + 2, top - 2, false)
    Check(Order(display, f1) == "4,1,2,3", target .. ": reorder before cancel")
    L:Cancel()
    env.StaticPopupDialogs[L.CANCEL_POPUP].OnAccept()
    Run()
    Check(not L:IsActive() and not FF:IsEditMode(), target .. ": discard exits")
    Check(display.frames[f1].layout == nil and Order(display, f1) == "1,2,3,4" and display.frames[feedID].layout == nil,
        target .. ": snapshot restored (layout and order)")
    Check(layoutBefore ~= nil, target .. ": a layout existed before the discard")
    Check(not bar:IsShown(), target .. ": bar hidden")
    Check(view.frame:IsShown() and view.activePageID == "settings", target .. ": workbench reopened on exit")
    Check(not FF:GetWidget(fEye):IsShown() and not FF:GetWidget(fRest):IsShown(), target .. ": hidden frames hidden again")
    Check(FF:GetCollapsedWidget(fCollapsed):IsShown() and not FF:GetWidget(fCollapsed):IsShown(), target .. ": collapsed state restored")
    Check(not L:GetHandles(f1).strip:IsShown() and not L:GetHandles(f1).rows[1]:IsShown(), target .. ": handles gone")
    Check(not R:IsFrameVisible(fEye), target .. ": hidden frame stops reads again")

    -- Cancel without changes exits immediately.
    view.frame:Hide()
    Check(L:Enter() and L:Cancel() == true and not L:IsActive(), target .. ": unchanged Cancel exits without confirmation")
    Check(not view.frame:IsShown(), target .. ": workbench not reopened when it was closed")

    ---------------------------------------------------------------------------
    -- Done and Esc keep changes
    ---------------------------------------------------------------------------
    L:Enter()
    rect = L:GetFrameRect(f1)
    L:BeginFrameDrag(f1, rect.left, rect.bottom)
    L:Drop(300, 300, true)
    Check(L:Exit(true) and display.frames[f1].layout ~= nil, target .. ": Done keeps the layout")
    Check(L:GetUndoCount() == 0, target .. ": undo history dropped on exit")
    local kept = display.frames[f1].layout
    L:Enter()
    bar:Hide() -- Esc through UISpecialFrames
    Check(not L:IsActive() and display.frames[f1].layout == kept, target .. ": Esc = Done")

    ---------------------------------------------------------------------------
    -- Combat auto-exit
    ---------------------------------------------------------------------------
    L:Enter()
    rect = L:GetFrameRect(f1)
    L:BeginFrameDrag(f1, rect.left, rect.bottom)
    L:DragTo(rect.left + 50, rect.bottom, true)
    messages = #env.TEST_MESSAGES
    world.combat = true
    event("PLAYER_REGEN_DISABLED")
    Check(not L:IsActive() and not FF:IsEditMode() and L:GetDrag() == nil, target .. ": combat start exits edit mode")
    Check(display.frames[f1].layout == kept, target .. ": in-flight drag dropped, saved layout kept")
    local printed = env.TEST_MESSAGES[messages + 1]
    Check(printed and printed:find("进入战斗", 1, true), target .. ": localized combat notice printed")
    Check(L:Enter() == false, target .. ": cannot re-enter in combat")
    world.combat = false
    event("PLAYER_REGEN_ENABLED")

    ---------------------------------------------------------------------------
    -- Phase 2 (delivered 2026-12-18): inter-frame snap, cross-frame rows,
    -- split to a new frame, whole-frame merge, empty frames on Done
    ---------------------------------------------------------------------------
    local pos, guide, side = L.SnapAxis(305, 100, 1600, { { 100, 200 } }, 8, 4, 2)
    Check(pos == 302 and guide == 300 and side == nil, target .. ": snaps 2 px after another frame's edge")
    pos, guide = L.SnapAxis(103, 100, 1600, { { 100, 200 } }, 8, 4, 2)
    Check(pos == 100 and guide == 100, target .. ": aligns low edges")
    pos, guide = L.SnapAxis(147, 100, 1600, { { 100, 200 } }, 8, 4, 2)
    Check(pos == 150 and guide == 200, target .. ": aligns centre lines")
    pos, guide = L.SnapAxis(753, 100, 1600, {}, 8, 4, 2)
    Check(pos == 750 and guide == 800, target .. ": screen centre line")
    pos, guide, side = L.SnapAxis(6, 100, 1600, { { 4, 50 } }, 8, 4, 2)
    Check(pos == 4 and side == "LOW", target .. ": screen edge wins a tie with a frame")
    Check(L.SnapAxis(500, 100, 1600, { { 100, 200 } }, 8, 4, 2) == 500, target .. ": nothing within threshold")

    local clockNow = 0
    L:SetClock(function() return clockNow end)
    local fA = assert(R:CreateFrame("A"))
    for id = 41, 43 do R:AddItem(fA, Ref(id)) end
    local fB = assert(R:CreateFrame("B"))
    R:AddItem(fB, Ref(51)); R:AddItem(fB, Ref(41))
    display.frames[fA].layout = { anchor = "BOTTOMLEFT", x = 200, y = 200 }
    display.frames[fB].layout = { anchor = "BOTTOMLEFT", x = 600, y = 200 }
    display.frames[fA].appearance = { fontScale = 1.2 }
    display.frames[fA].conditions = { combat = "hide" }
    Run()
    Check(L:Enter() == true, target .. ": enter for phase 2")
    local rectA, rectB = L:GetFrameRect(fA), L:GetFrameRect(fB)

    -- Inter-frame magnetic snap: B's left lands 2 px right of A's right edge.
    local want = rectA.left + rectA.width + 2
    L:BeginFrameDrag(fB, rectB.left, rectB.bottom)
    local dropX, dropY = want + 5, rectB.bottom + 3
    L:DragTo(dropX, dropY, false)
    local guides = L:GetSnapGuides()
    Check(guides.x == rectA.left + rectA.width, target .. ": snap guide at the other frame's edge while dragging")
    Check(math.abs(FF:GetWidget(fB).points[1][4] - (want + 5)) < 1e-6, target .. ": frame follows the cursor freely (snap on drop)")
    assert(L:Drop(dropX, dropY, false))
    local placed = L:GetFrameRect(fB)
    Check(math.abs(placed.left - want) < 1e-6, target .. ": dropped 2 px from the other frame")
    Check(math.abs(placed.bottom - rectA.bottom) < 1e-6, target .. ": vertical axis aligned independently")
    Check(next(L:GetSnapGuides()) == nil, target .. ": guides cleared on drop")
    local undoBefore = L:GetUndoCount()
    rectB = L:GetFrameRect(fB)
    L:BeginFrameDrag(fB, rectB.left, rectB.bottom)
    assert(L:Drop(rectB.left + 4, rectB.bottom + 3, true))
    placed = L:GetFrameRect(fB)
    Check(math.abs(placed.left - (rectB.left + 4)) < 1e-6 and math.abs(placed.bottom - (rectB.bottom + 3)) < 1e-6,
        target .. ": Shift disables frame snapping")
    Check(L:GetUndoCount() == undoBefore + 1 and L:Undo() and L:Undo() and display.frames[fB].layout.x == 600,
        target .. ": snap moves undoable")
    Run()
    rectA, rectB = L:GetFrameRect(fA), L:GetFrameRect(fB)

    -- Cross-frame row drag with insertion line.
    local hA = ShownItemRows(FF:GetWidget(fA))[1]:GetHeight()
    local topA = rectA.bottom + rectA.height - FF.PADDING
    local topB = rectB.bottom + rectB.height - FF.PADDING
    L:BeginRowDrag(fA, 2, rectA.left + 2, topA - hA - 2)
    L:DragTo(rectB.left + 10, topB - 1, false)
    Check(L:GetHandles(fB).highlight.shown and L:GetHandles(fB).line.shown, target .. ": target frame highlighted with insertion line")
    local result2 = assert(L:Drop(rectB.left + 10, topB - 1, false))
    Check(result2.toFrameID == fB and Order(display, fB) == "42,51,41" and Order(display, fA) == "41,43",
        target .. ": row moved into another frame at the insertion line")
    Check(not L:GetHandles(fB).highlight.shown, target .. ": highlight cleared")
    Run()
    Check(L:Undo() and Order(display, fA) == "41,42,43" and Order(display, fB) == "51,41", target .. ": cross-frame move undone")
    Run()
    rectA, rectB = L:GetFrameRect(fA), L:GetFrameRect(fB)
    topA = rectA.bottom + rectA.height - FF.PADDING
    -- Duplicate PinRef: 已在此框, cancelled.
    L:BeginRowDrag(fA, 1, rectA.left + 2, topA - 2)
    L:DragTo(rectB.left + 10, rectB.bottom + 4, false)
    Check(L:GetHandles(fB).hint.shown and L:GetHandles(fB).hint.text == "已在此框", target .. ": duplicate shows 已在此框")
    local none, code = L:Drop(rectB.left + 10, rectB.bottom + 4, false)
    Check(none == nil and code == "duplicate" and Order(display, fA) == "41,42,43" and Order(display, fB) == "51,41",
        target .. ": duplicate drop cancelled")
    -- Feed frames never receive rows.
    local feedRect = L:GetFrameRect(feedID)
    L:BeginRowDrag(fA, 1, rectA.left + 2, topA - 2)
    none, code = L:Drop(feedRect.left + 4, feedRect.bottom + 4, false)
    Check(none == nil and code == "outside" and #display.frames[feedID].items == 0, target .. ": feed frame refuses rows")

    -- Row outside every frame: 新悬浮框 N at the cursor, appearance and conditions copied.
    local frameCount = #display.frameOrder
    L:BeginRowDrag(fA, 3, rectA.left + 2, rectA.bottom + 4)
    L:DragTo(1000, 120, false)
    Check(L:GetCursorHint() == "松手新建框", target .. ": new-frame hint at the cursor")
    result2 = assert(L:Drop(1000, 120, false))
    local newID = result2.newFrameID
    local newFrame = display.frames[newID]
    Check(newFrame and #display.frameOrder == frameCount + 1 and newFrame.name:find("新悬浮框", 1, true),
        target .. ": new frame named 新悬浮框 N")
    Check(Order(display, newID) == "43" and Order(display, fA) == "41,42", target .. ": row moved into the new frame")
    Check(newFrame.appearance.fontScale == 1.2 and newFrame.conditions.combat == "hide", target .. ": source appearance and conditions copied")
    Run()
    local newRect = L:GetFrameRect(newID)
    Check(FF:GetWidget(newID):IsShown() and math.abs(newRect.left - 1000) < 1e-6
        and math.abs(newRect.bottom + newRect.height - 120) < 1e-6, target .. ": new frame's top-left at the cursor")
    Check(L:Undo() and display.frames[newID] == nil and Order(display, fA) == "41,42,43", target .. ": split undone")
    Run()

    -- Whole-frame merge needs a 0.3 s dwell over the target.
    rectA, rectB = L:GetFrameRect(fA), L:GetFrameRect(fB)
    L:BeginFrameDrag(fB, rectB.left + 5, rectB.bottom + rectB.height + 4)
    local overX, overY = rectA.left + 10, rectA.bottom + rectA.height - FF.PADDING - 1
    clockNow = 10; L:DragTo(overX, overY, true)
    clockNow = 10.2; L:DragTo(overX, overY, true)
    Check(not L:GetHandles(fA).highlight.shown, target .. ": no merge preview before 0.3 s")
    clockNow = 10.31; L:DragTo(overX, overY, true)
    Check(L:GetHandles(fA).highlight.shown and L:GetHandles(fA).hint.text == "合并到此框" and L:GetHandles(fA).line.shown,
        target .. ": merge preview after dwelling 0.3 s")
    result2 = assert(L:Drop(overX, overY, true))
    Check(result2.kind == "merge" and display.frames[fB] == nil, target .. ": source frame deleted on merge")
    Check(Order(display, fA) == "51,41,42,43", target .. ": items inserted at the line, duplicate PinRef dropped")
    Check(display.frames[fA].appearance.fontScale == 1.2, target .. ": target keeps its appearance")
    Run()
    Check(L:Undo() and display.frames[fB] and Order(display, fB) == "51,41" and Order(display, fA) == "41,42,43",
        target .. ": merge undone (source frame back)")
    Run()
    -- Leaving before the dwell: a plain move.
    rectA, rectB = L:GetFrameRect(fA), L:GetFrameRect(fB)
    L:BeginFrameDrag(fB, rectB.left, rectB.bottom)
    clockNow = 20; L:DragTo(rectA.left + 10, rectA.bottom + 4, true)
    clockNow = 20.1
    result2 = assert(L:Drop(rectB.left + 300, rectB.bottom + 300, true))
    Check(result2.kind == "frame" and display.frames[fB] ~= nil, target .. ": short hover does not merge")
    L:Undo(); Run()
    -- Feed frames never merge, nothing merges into them.
    rectA = L:GetFrameRect(fA)
    feedRect = L:GetFrameRect(feedID)
    L:BeginFrameDrag(feedID, feedRect.left, feedRect.bottom)
    clockNow = 30; L:DragTo(rectA.left + 10, rectA.bottom + 4, true)
    clockNow = 31; result2 = assert(L:Drop(rectA.left + 10, rectA.bottom + 4, true))
    Check(result2.kind == "frame" and display.frames[feedID] ~= nil and #display.frames[fA].items == 3, target .. ": feed frame never merges")
    L:Undo(); Run()
    rectB = L:GetFrameRect(fB)
    feedRect = L:GetFrameRect(feedID)
    L:BeginFrameDrag(fB, rectB.left, rectB.bottom)
    clockNow = 40; L:DragTo(feedRect.left + 4, feedRect.bottom + 4, true)
    clockNow = 41; result2 = assert(L:Drop(feedRect.left + 4, feedRect.bottom + 4, true))
    Check(result2.kind == "frame" and display.frames[fB] ~= nil, target .. ": nothing merges into a feed frame")
    L:Undo(); Run()

    -- Emptied frame deleted on Done.
    rectA, rectB = L:GetFrameRect(fA), L:GetFrameRect(fB)
    L:BeginRowDrag(fB, 1, rectB.left + 2, rectB.bottom + rectB.height - FF.PADDING - 2)
    assert(L:Drop(rectA.left + 10, rectA.bottom + 2, false))
    Run()
    rectB = L:GetFrameRect(fB)
    L:BeginRowDrag(fB, 1, rectB.left + 2, rectB.bottom + rectB.height - FF.PADDING - 2)
    assert(L:Drop(1000, 120, false))
    Run()
    Check(display.frames[fB] and #display.frames[fB].items == 0, target .. ": B emptied during the session")
    Check(not (FF:GetWidget(fB) and FF:GetWidget(fB):IsShown()), target .. ": empty frame not shown while editing")
    L:Exit(true)
    Check(display.frames[fB] == nil, target .. ": emptied frame deleted on Done")
    Check(#display.frames[fA].items == 4, target .. ": target kept its new row")
    -- Cancel brings merged frames back.
    local fC = assert(R:CreateFrame("C")); R:AddItem(fC, Ref(61))
    display.frames[fC].layout = { anchor = "BOTTOMLEFT", x = 900, y = 600 }
    Run()
    local framesBefore = #display.frameOrder
    L:Enter()
    Check(L:MergeFrames(fC, fA) and display.frames[fC] == nil, target .. ": MergeFrames API")
    L:Cancel(true)
    Run()
    Check(display.frames[fC] and Order(display, fC) == "61" and #display.frames[fA].items == 4 and #display.frameOrder == framesBefore,
        target .. ": Cancel brings the merged frame back")
    -- Merge refused past the per-frame limit; feed frames refused.
    L:Enter()
    for id = 70, 70 + R.LIMITS.itemsPerFrame - 2 do R:AddItem(fC, Ref(id)) end
    none, code = L:MergeFrames(fC, fA)
    Check(none == nil and code == "item-limit" and display.frames[fC] ~= nil, target .. ": merge refused past the item limit")
    Check(select(2, L:MergeFrames(feedID, fA)) == "feed-frame", target .. ": MergeFrames refuses feed frames")
    L:Exit(true)

    ---------------------------------------------------------------------------
    -- Alt move outside placement mode (2026-12-18 MoP feedback)
    ---------------------------------------------------------------------------
    Run()
    local cursor = { 0, 0 }
    env.GetCursorPosition = function() return cursor[1], cursor[2] end
    local function Alt(down) event("MODIFIER_STATE_CHANGED", "LALT", down and 1 or 0) end
    local orderA = Order(display, fA)
    Check(not L:CanAltMove(), target .. ": no Alt move without Alt")
    Check(L:AltMouseDown(fA, nil, 10, 10) == false, target .. ": press without Alt ignored")
    Alt(true)
    Check(L:CanAltMove() == true and not L:IsActive(), target .. ": Alt move available outside placement mode")
    local widgetA = FF:GetWidget(fA)
    Check(widgetA.yiboBodyMouse == true, target .. ": frame body takes the mouse while Alt is held")

    -- Press without movement: a click, nothing moves.
    local savedA = display.frames[fA].layout and { anchor = display.frames[fA].layout.anchor, x = display.frames[fA].layout.x,
        y = display.frames[fA].layout.y }
    rectA = L:GetFrameRect(fA)
    Check(L:AltMouseDown(fA, widgetA, rectA.left + 5, rectA.bottom + 5) == true, target .. ": Alt press pending")
    Check(L:UpdateAltPending(rectA.left + 6, rectA.bottom + 6, false) == false and not L:IsAltDragging(),
        target .. ": under the threshold stays a click")
    Check(L:AltMouseUp() == nil and L:GetDrag() == nil, target .. ": release without movement is not a drag")
    Check(display.frames[fA].layout.x == savedA.x and display.frames[fA].layout.y == savedA.y, target .. ": click keeps the layout")

    -- Feed row click without movement keeps activating the row.
    local activated = 0
    local activate = F.Activate
    F.Activate = function(self, ...) activated = activated + 1; return activate(self, ...) end
    local feedWidget = FF:GetWidget(feedID)
    local feedRow
    for _, row in ipairs(feedWidget.rows) do if row.shown and row.rowID == "a" then feedRow = row end end
    feedRect = L:GetFrameRect(feedID)
    cursor[1], cursor[2] = feedRect.left + 10, feedRect.bottom + 10
    feedRow:Fire("OnMouseDown", "LeftButton"); feedRow:Fire("OnMouseUp", "LeftButton"); feedRow:Fire("OnClick", "LeftButton")
    Check(activated == 1 and display.frames[feedID].layout == nil, target .. ": Alt click on a feed row still activates it")

    -- Drag: free follow, snap to the screen edge on drop, 9-grid anchor saved, no undo entry.
    rectA = L:GetFrameRect(fA)
    local startX, startY = rectA.left + 5, rectA.bottom + 5
    L:AltMouseDown(fA, widgetA, startX, startY)
    Check(L:UpdateAltPending(startX + 40, startY + 40, false) == true and L:IsAltDragging(), target .. ": movement starts the Alt drag")
    Check(not L:IsActive() and not FF:IsEditMode(), target .. ": no placement mode needed")
    local wantBottom = 300
    L:DragTo(6 + 5, wantBottom + 5, false)
    Check(L:GetHighlightedEdges().LEFT, target .. ": screen edge highlighted during the Alt drag")
    local altResult = assert(L:AltMouseUp(6 + 5, wantBottom + 5, false))
    placed = L:GetFrameRect(fA)
    Check(altResult.alt == true and altResult.changed and math.abs(placed.left - FF.SCREEN_MARGIN) < 1e-6
        and math.abs(placed.bottom - wantBottom) < 1e-6, target .. ": Alt drop snaps to the screen edge")
    local expected = L.LayoutFor(placed.left, placed.bottom, placed.width, placed.height, SW, SH)
    Check(display.frames[fA].layout.anchor == expected.anchor and math.abs(display.frames[fA].layout.x - expected.x) < 1e-6,
        target .. ": Alt drop saved with the 9-grid anchor")
    Check(L:GetUndoCount() == 0 and Order(display, fA) == orderA, target .. ": no undo entry, rows never reordered")
    Check(L:GetDrag() == nil and next(L:GetSnapGuides()) == nil and not next(L:GetHighlightedEdges()), target .. ": overlay cleared")
    Check(widgetA.yiboSuppressClick == true, target .. ": the release click is swallowed")
    widgetA.yiboSuppressClick = nil
    -- Shift skips snapping.
    rectA = L:GetFrameRect(fA)
    L:BeginAltDrag(fA, rectA.left, rectA.bottom)
    assert(L:AltMouseUp(10, 500, true))
    placed = L:GetFrameRect(fA)
    Check(math.abs(placed.left - 10) < 1e-6 and math.abs(placed.bottom - 500) < 1e-6, target .. ": Shift disables Alt snapping")
    -- Other frames snap (2 px gap), never merge.
    rectA = L:GetFrameRect(fA)
    local rectC = L:GetFrameRect(fC)
    L:BeginAltDrag(fC, rectC.left, rectC.bottom)
    altResult = assert(L:AltMouseUp(rectA.left + rectA.width + 5, rectA.bottom + 3, false))
    local placedC = L:GetFrameRect(fC)
    Check(math.abs(placedC.left - (rectA.left + rectA.width + 2)) < 1e-6 and math.abs(placedC.bottom - rectA.bottom) < 1e-6,
        target .. ": Alt drop snaps 2 px from another frame")
    rectC = L:GetFrameRect(fC)
    local countA, countC = #display.frames[fA].items, #display.frames[fC].items
    L:BeginAltDrag(fC, rectC.left, rectC.bottom)
    clockNow = 50; L:DragTo(rectA.left + 10, rectA.bottom + 4, true)
    clockNow = 52; altResult = assert(L:AltMouseUp(rectA.left + 10, rectA.bottom + 4, true))
    Check(altResult.kind == "frame" and display.frames[fC] and #display.frames[fC].items == countC
        and #display.frames[fA].items == countA, target .. ": Alt drag never merges")
    L:BeginAltDrag(fC, L:GetFrameRect(fC).left, L:GetFrameRect(fC).bottom)
    assert(L:AltMouseUp(900, 600, true))

    -- Feed frames move too.
    feedRect = L:GetFrameRect(feedID)
    L:AltMouseDown(feedID, feedRow, feedRect.left + 5, feedRect.bottom + 5)
    L:UpdateAltPending(700, 400, true)
    altResult = assert(L:AltMouseUp(700, 400, true))
    placed = L:GetFrameRect(feedID)
    Check(display.frames[feedID].layout and math.abs(placed.left - 695) < 1e-6, target .. ": feed frame moved with Alt")
    local activatedBefore = activated
    feedRow:Fire("OnClick", "LeftButton")
    Check(activated == activatedBefore, target .. ": a drag on a feed row does not activate it")
    feedRow:Fire("OnClick", "LeftButton")
    Check(activated == activatedBefore + 1, target .. ": the next plain click activates again")

    -- Releasing Alt mid-drag drops where the cursor is.
    rectA = L:GetFrameRect(fA)
    L:AltMouseDown(fA, widgetA, rectA.left + 5, rectA.bottom + 5)
    L:UpdateAltPending(rectA.left + 205, rectA.bottom + 105, true)
    cursor[1], cursor[2] = rectA.left + 205, rectA.bottom + 105
    Alt(false)
    placed = L:GetFrameRect(fA)
    Check(L:GetDrag() == nil and math.abs(placed.left - (rectA.left + 200)) < 1e-6 and math.abs(placed.bottom - (rectA.bottom + 100)) < 1e-6,
        target .. ": Alt release ends the drag with a drop")
    Check(widgetA.yiboBodyMouse == false, target .. ": body mouse released with Alt")
    widgetA.yiboSuppressClick = nil

    -- Collapsed widget: Alt drag moves it, a plain click still expands.
    Alt(true)
    FF:Collapse(fC)
    local collapsedC = FF:GetCollapsedWidget(fC)
    rectC = L:GetFrameRect(fC)
    Check(collapsedC:IsShown() and rectC.width == collapsedC:GetWidth(), target .. ": collapsed rect from the collapsed widget")
    L:AltMouseDown(fC, collapsedC, rectC.left + 2, rectC.bottom + 2)
    L:UpdateAltPending(rectC.left - 300, rectC.bottom - 200, true)
    Check(collapsedC.points[1][1] == "BOTTOMLEFT" and math.abs(collapsedC.points[1][4] - (rectC.left - 302)) < 1e-6,
        target .. ": collapsed widget follows the cursor")
    assert(L:AltMouseUp(rectC.left - 300, rectC.bottom - 200, true))
    collapsedC:Fire("OnClick", "LeftButton")
    Check(FF:IsCollapsed(fC) and collapsedC:IsShown(), target .. ": drag release does not expand")
    placed = L:GetFrameRect(fC)
    Check(math.abs(placed.left - (rectC.left - 302)) < 1e-6, target .. ": collapsed frame position saved")
    cursor[1], cursor[2] = placed.left + 2, placed.bottom + 2
    collapsedC:Fire("OnMouseDown", "LeftButton"); collapsedC:Fire("OnMouseUp", "LeftButton"); collapsedC:Fire("OnClick", "LeftButton")
    Check(not FF:IsCollapsed(fC), target .. ": Alt click without movement still expands")

    -- Combat: no Alt move; combat start cancels a running drag.
    world.combat = true
    event("PLAYER_REGEN_DISABLED")
    Check(select(2, L:CanAltMove()) == "combat" and L:AltMouseDown(fA, widgetA, 10, 10) == false, target .. ": Alt move blocked in combat")
    Check(widgetA.yiboBodyMouse == false, target .. ": frame body stays click-through in combat")
    world.combat = false
    event("PLAYER_REGEN_ENABLED")
    Alt(false); Alt(true)
    savedA = { x = display.frames[fA].layout.x, y = display.frames[fA].layout.y }
    rectA = L:GetFrameRect(fA)
    L:BeginAltDrag(fA, rectA.left, rectA.bottom)
    L:DragTo(rectA.left + 300, rectA.bottom + 100, true)
    world.combat = true
    event("PLAYER_REGEN_DISABLED")
    Check(L:GetDrag() == nil and display.frames[fA].layout.x == savedA.x and display.frames[fA].layout.y == savedA.y,
        target .. ": combat start cancels the Alt drag, layout kept")
    world.combat = false
    event("PLAYER_REGEN_ENABLED")

    -- Placement mode: Alt move off, undo stack untouched by earlier Alt moves.
    Check(L:Enter() == true and L:GetUndoCount() == 0 and select(2, L:CanAltMove()) == "editing",
        target .. ": placement mode owns dragging; empty undo stack")
    Check(L:AltMouseDown(fA, widgetA, 10, 10) == false, target .. ": Alt press ignored in placement mode")
    rectA = L:GetFrameRect(fA)
    L:BeginFrameDrag(fA, rectA.left, rectA.bottom)
    assert(L:Drop(rectA.left + 50, rectA.bottom + 50, true))
    Check(L:GetUndoCount() == 1, target .. ": edit-mode drags still push undo")
    L:Exit(true)
    Alt(false)
    F.Activate = activate
    env.GetCursorPosition = nil
    L:SetClock(nil)
end

print("PASS floating layout: " .. checks .. " checks")
