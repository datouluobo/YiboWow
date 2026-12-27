local Core = _G.YiboCore
if Core.FloatingLayout then return end

-- Placement mode for floating frames (design §6.1-6.5, phase 1).
--
-- Enter() turns Core.FloatingFrames into edit mode: every non-empty frame is
-- shown expanded (eye-hidden ones at FF.EDIT_HIDDEN_ALPHA, condition-hidden
-- and switched-off ones too), each frame gets a title strip (drag = move the
-- frame, or merge it into another) and item rows get a dot handle on the
-- left (drag = reorder, move to another frame, or split into a new one).  An
-- edit bar at the top centre offers Undo / Cancel / Done.
--
-- Changes are applied live (frame.layout is written and the frame re-placed
-- on every drop, items move through FloatingReadings) so what the player
-- sees is what is saved.  A snapshot of every frame (layout, items,
-- appearance, conditions) and the frame order is taken on Enter; Cancel
-- restores it (after a confirmation when anything changed), including frames
-- created by a split and frames removed by a merge.  Done, Esc and combat
-- start keep the live state; on Done an item frame emptied during the
-- session is deleted.  The undo stack (UNDO_LIMIT steps) only lives for the
-- session.
--
-- Frame drops (design §6.3-6.4, phase 2 delivered in phase 1 on 2026-12-18):
-- unless Shift is held, each axis snaps once on drop to the closest
-- candidate within EDGE_PIXELS physical pixels: the screen edges (4 px
-- margin, preferred on ties) or another frame's edges (2 px gap edge to
-- edge) and centre lines.  The 9-grid anchor is then chosen from the third
-- of the screen the frame centre is in and { anchor, x, y } is stored
-- relative to the same UIParent point.  A frame handle whose cursor dwells
-- MERGE_DWELL seconds inside another item frame turns the drop into a merge:
-- every item goes in at the insertion line, the target keeps its appearance
-- and conditions, the source frame is deleted.
--
-- Row drops: inside its own frame = reorder; inside another item frame =
-- move there at the insertion line (a duplicate PinRef shows 已在此框 and
-- the drop is cancelled); outside every frame = a new frame 新悬浮框 N at
-- the cursor with the source frame's appearance and conditions.  Feed
-- frames never merge nor receive rows.  Grid snap is not implemented.
--
-- Alt move (2026-12-18 MoP feedback, design §6.6): outside placement mode,
-- holding Alt (out of combat) and left-dragging a frame body, one of its
-- rows or its collapsed widget moves the whole frame through the same frame
-- drag: free follow, the same snap on drop (screen edges + other frames,
-- Shift skips it) and the same 9-grid anchor save.  It never merges, never
-- reorders rows and never touches the undo stack (that only exists in
-- placement mode).  A press only becomes a drag after ALT_DRAG_THRESHOLD
-- units of movement, so a plain Alt click keeps its meaning (feed row click,
-- collapsed widget expand).  Releasing Alt mid-drag drops; combat start
-- cancels the drag (the saved layout is kept).
local Layout = { _active = false, _undo = {}, _handles = {} }
Core.FloatingLayout = Layout

Layout.UNDO_LIMIT = 30
Layout.EDGE_PIXELS = 8
Layout.FRAME_GAP = 2
Layout.MERGE_DWELL = 0.3
Layout.HANDLE_HEIGHT = 16
Layout.ROW_HANDLE_WIDTH = 10
Layout.ROW_DROP_SLACK = 16
Layout.ALT_DRAG_THRESHOLD = 4
Layout.BAR_NAME = "YiboCoreFloatingLayoutBar"
Layout.CANCEL_POPUP = "YIBO_CORE_FLOATING_LAYOUT_CANCEL"
-- Reference height WoW UI units are defined against.
Layout.UI_BASE_HEIGHT = 768

local function DefaultClock() return (GetTime and GetTime()) or os.clock() end
Layout._clock = DefaultClock
-- SetClock(clock): injectable dwell clock for specs; nil restores GetTime.
function Layout:SetClock(clock) self._clock = type(clock) == "function" and clock or DefaultClock end

local function FF() return Core.FloatingFrames end
local function Readings() return Core.FloatingReadings end
local function Theme() return Core.UITheme end
local function Finite(value) return type(value) == "number" and value == value and value > -math.huge and value < math.huge end
local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, inner in pairs(value) do result[key] = Copy(inner) end
    return result
end

local function Color(key)
    local theme = Theme()
    local color = theme and theme.Colors and theme.Colors[key]
    if not color then return 1, 1, 1 end
    return color[1], color[2], color[3]
end

local function Store()
    local db = Core.Database and Core.Database:GetDB()
    local display = type(db) == "table" and type(db.settings) == "table" and db.settings.floatingDisplay
    if type(display) ~= "table" or type(display.frames) ~= "table" or type(display.frameOrder) ~= "table" then return nil end
    return display
end

local function SavedFrame(frameID)
    local display = Store()
    local frame = display and type(frameID) == "string" and display.frames[frameID]
    return type(frame) == "table" and frame or nil
end

-- Re-apply anchors after a layout change; handles follow (strip side).
local function Replace(frameID)
    FF():Reposition()
    local widget = frameID and FF():GetWidget(frameID)
    if widget and widget:IsShown() then Layout:DecorateFrame(frameID, widget) end
end

---------------------------------------------------------------------------
-- Geometry (pure; UI units, origin at the bottom-left of UIParent)
---------------------------------------------------------------------------
-- PixelsToUnits(pixels, physicalHeight, effectiveScale): physical screen
-- pixels -> UI units.  Unknown physical size falls back to 1 pixel = 1 unit.
function Layout.PixelsToUnits(pixels, physicalHeight, effectiveScale)
    if not Finite(physicalHeight) or physicalHeight <= 0 or not Finite(effectiveScale) or effectiveScale <= 0 then return pixels end
    return pixels * Layout.UI_BASE_HEIGHT / (physicalHeight * effectiveScale)
end

-- Snap threshold for the current client (EDGE_PIXELS converted by UI scale).
function Layout:GetSnapThreshold()
    local _, height = Core.Client:ReadPhysicalScreenSize()
    local scale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
    return Layout.PixelsToUnits(Layout.EDGE_PIXELS, height, scale)
end

-- SnapToEdges(left, bottom, width, height, screenWidth, screenHeight,
-- threshold, margin) -> left, bottom, xEdge, yEdge.  Each axis on its own:
-- an edge within `threshold` of the screen edge (or past it) snaps to
-- `margin`; when both edges qualify the closer wins (left / bottom on ties).
function Layout.SnapToEdges(left, bottom, width, height, screenWidth, screenHeight, threshold, margin)
    local xEdge, yEdge
    local dLeft, dRight = left, screenWidth - (left + width)
    if dLeft <= threshold and dLeft <= dRight then left, xEdge = margin, "LEFT"
    elseif dRight <= threshold then left, xEdge = screenWidth - width - margin, "RIGHT" end
    local dBottom, dTop = bottom, screenHeight - (bottom + height)
    if dBottom <= threshold and dBottom <= dTop then bottom, yEdge = margin, "BOTTOM"
    elseif dTop <= threshold then bottom, yEdge = screenHeight - height - margin, "TOP" end
    return left, bottom, xEdge, yEdge
end

-- AnchorFor(centerX, centerY, screenWidth, screenHeight) -> 9-grid point by
-- the third of the screen the centre falls in (borders go to the middle).
function Layout.AnchorFor(centerX, centerY, screenWidth, screenHeight)
    local horizontal = centerX < screenWidth / 3 and "LEFT" or centerX > screenWidth * 2 / 3 and "RIGHT" or ""
    local vertical = centerY < screenHeight / 3 and "BOTTOM" or centerY > screenHeight * 2 / 3 and "TOP" or ""
    local anchor = vertical .. horizontal
    return anchor == "" and "CENTER" or anchor
end

-- LayoutFor(left, bottom, width, height, screenWidth, screenHeight) ->
-- { anchor, x, y }: the frame's anchor point relative to the same UIParent
-- point.
function Layout.LayoutFor(left, bottom, width, height, screenWidth, screenHeight)
    local anchor = Layout.AnchorFor(left + width / 2, bottom + height / 2, screenWidth, screenHeight)
    local fraction = FF().ANCHORS[anchor]
    return { anchor = anchor, x = left + width * fraction[1] - screenWidth * fraction[1],
        y = bottom + height * fraction[2] - screenHeight * fraction[2] }
end

local function ScreenSize()
    return UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
end

-- The widget a frame is drawn with: its collapsed widget while that is
-- shown (never in placement mode), else the expanded one.
local function DisplayedWidget(frameID)
    local frames = FF()
    local collapsed = frames.GetCollapsedWidget and frames:GetCollapsedWidget(frameID)
    if collapsed and collapsed:IsShown() then return collapsed end
    return frames:GetWidget(frameID)
end
Layout.DisplayedWidget = function(_, frameID) return DisplayedWidget(frameID) end

-- Rect of a placed frame from its saved layout (same maths as FF's Place),
-- independent of what the client reports for GetLeft / GetBottom.
function Layout:GetFrameRect(frameID)
    local frames = FF()
    local widget = DisplayedWidget(frameID)
    if not widget then return nil end
    local width, height = widget:GetWidth() or 0, widget:GetHeight() or 0
    local screenWidth, screenHeight = ScreenSize()
    local layout = frames:GetLayout(frameID)
    local x, y = frames.ClampOffset(layout.anchor, layout.x, layout.y, width, height, screenWidth, screenHeight)
    local fraction = frames.ANCHORS[layout.anchor]
    return { left = screenWidth * fraction[1] + x - width * fraction[1], bottom = screenHeight * fraction[2] + y - height * fraction[2],
        width = width, height = height }
end

-- Cursor in UI units.
function Layout:ReadCursor()
    local x, y = Core.Client:ReadCursorPosition()
    if not x then return nil end
    local scale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    if not Finite(scale) or scale <= 0 then scale = 1 end
    return x / scale, y / scale
end

---------------------------------------------------------------------------
-- Snapshot and undo
---------------------------------------------------------------------------
-- Full copies of the given frames (false = did not exist) plus frameOrder.
local function Capture(ids)
    local display = Store()
    local state = { frames = {}, order = Copy(display and display.frameOrder or {}) }
    for _, id in ipairs(ids or {}) do
        local frame = display and display.frames[id]
        state.frames[id] = type(frame) == "table" and Copy(frame) or false
    end
    return state
end

-- Puts captured frames and the order back, re-reading restored items.
local function RestoreState(state)
    local display = Store()
    if not display then return end
    local changed = {}
    for id, frame in pairs(state.frames) do
        display.frames[id] = frame and Copy(frame) or nil
        changed[id] = true
    end
    local order = {}
    for _, id in ipairs(state.order) do if display.frames[id] then order[#order + 1] = id end end
    for _, id in ipairs(display.frameOrder) do
        local listed = false
        for _, kept in ipairs(order) do if kept == id then listed = true; break end end
        if not listed and display.frames[id] then order[#order + 1] = id end
    end
    display.frameOrder = order
    local R = Readings()
    R:Notify(changed, "layout-restored")
    for id in pairs(changed) do
        local frame = display.frames[id]
        local seen = {}
        for _, item in ipairs(frame and frame.items or {}) do
            local providerID = item.ref.providerID
            if not seen[providerID] then seen[providerID] = true; R:MarkDirty(providerID, { frameID = id }) end
        end
    end
    FF():Sync()
end

local function TakeSnapshot()
    local display = Store()
    local ids = {}
    for id, frame in pairs(display and display.frames or {}) do if type(frame) == "table" then ids[#ids + 1] = id end end
    local state = Capture(ids)
    state.itemCounts = {}
    for id, frame in pairs(state.frames) do state.itemCounts[id] = frame and #(frame.items or {}) or 0 end
    return state
end

-- Cancel: every frame back as it was on Enter (frames created by a split go,
-- frames removed by a merge return).  A pin added meanwhile from elsewhere
-- stays in its frame when that frame still exists.
local function RestoreSnapshot(snapshot)
    local display = Store()
    if not display then return end
    local known = {}
    for id, frame in pairs(snapshot.frames) do
        for _, item in ipairs(frame and frame.items or {}) do known[Readings().RefKey(item.ref)] = true end
    end
    local extra = {}
    for id, frame in pairs(display.frames) do
        if type(frame) == "table" and snapshot.frames[id] then
            for _, item in ipairs(frame.items or {}) do
                if not known[Readings().RefKey(item.ref)] then extra[#extra + 1] = { id = id, item = Copy(item) } end
            end
        end
    end
    local state = { frames = Copy(snapshot.frames), order = Copy(snapshot.order) }
    for id in pairs(display.frames) do if state.frames[id] == nil then state.frames[id] = false end end
    for _, entry in ipairs(extra) do
        local frame = state.frames[entry.id]
        if frame then frame.items[#frame.items + 1] = entry.item end
    end
    RestoreState(state)
end

local function Push(self, entry)
    local undo = self._undo
    undo[#undo + 1] = entry
    while #undo > Layout.UNDO_LIMIT do table.remove(undo, 1) end
    self._changes = (self._changes or 0) + 1
    self:UpdateBar()
end

function Layout:CanUndo() return self._active and #self._undo > 0 end
function Layout:GetUndoCount() return #self._undo end
function Layout:HasChanges() return self._active and (self._changes or 0) > 0 end

function Layout:Undo()
    if not self._active then return nil, "inactive" end
    if self._drag then self:CancelDrag() end
    local entry = table.remove(self._undo)
    if not entry then return nil, "empty" end
    if entry.kind == "state" then
        RestoreState(entry.state)
    else
        local frame = SavedFrame(entry.frameID)
        if frame then
            if entry.kind == "layout" then
                frame.layout = Copy(entry.before)
                Replace(entry.frameID)
            elseif entry.kind == "order" then
                Readings():MoveItem(entry.frameID, entry.to, entry.from)
                FF():Flush()
            end
        end
    end
    self:UpdateBar()
    return true
end

---------------------------------------------------------------------------
-- Visual pieces: edit bar, edge highlights, handles
---------------------------------------------------------------------------
local function NewText(parent, size)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetFont(STANDARD_TEXT_FONT, size, "")
    text:SetJustifyH("CENTER")
    if text.SetWordWrap then text:SetWordWrap(false) end
    return text
end

local function NewButton(parent, width, key, onClick)
    local theme = Theme()
    local button
    if theme and theme.CreateButton then
        button = theme:CreateButton(parent, width, Core:Text(key))
    else
        button = CreateFrame("Button", nil, parent)
        button:SetSize(width, 26)
        button.label = NewText(button, 12); button.label:SetAllPoints(button); button.label:SetText(Core:Text(key))
    end
    button.textKey = key
    button:SetScript("OnClick", onClick)
    return button
end

function Layout:EnsureBar()
    if self._bar then return self._bar end
    local theme = Theme()
    local bar = CreateFrame("Frame", Layout.BAR_NAME, UIParent, "BackdropTemplate")
    bar:SetFrameStrata("DIALOG")
    bar:SetPoint("TOP", UIParent, "TOP", 0, -8)
    bar:SetSize(440, 34)
    bar:EnableMouse(true)
    if theme and theme.ApplyPixelBackdrop then theme:ApplyPixelBackdrop(bar) end
    if bar.SetBackdropColor and theme then
        bar:SetBackdropColor(Color("bg")); bar:SetBackdropBorderColor(Color("accent"))
    end
    bar.title = NewText(bar, 14)
    bar.title:SetPoint("LEFT", bar, "LEFT", 12, 0)
    bar.title:SetTextColor(Color("text"))
    bar.done = NewButton(bar, 64, "FLOATING.LAYOUT_DONE", function() Layout:Exit(true) end)
    bar.done:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    bar.cancel = NewButton(bar, 64, "FLOATING.LAYOUT_CANCEL", function() Layout:Cancel() end)
    bar.cancel:SetPoint("RIGHT", bar.done, "LEFT", -4, 0)
    bar.undo = NewButton(bar, 64, "FLOATING.LAYOUT_UNDO", function() Layout:Undo() end)
    bar.undo:SetPoint("RIGHT", bar.cancel, "LEFT", -4, 0)
    bar.hint = NewText(bar, 11)
    bar.hint:SetPoint("TOP", bar, "BOTTOM", 0, -4)
    bar.hint:SetTextColor(Color("muted"))
    bar:Hide()
    -- Esc closes UISpecialFrames by hiding them; that hide means "Done".
    bar:SetScript("OnHide", function()
        if Layout._active and not Layout._closing then Layout:Exit(true) end
    end)
    if type(UISpecialFrames) == "table" then
        local registered = false
        for _, name in ipairs(UISpecialFrames) do if name == Layout.BAR_NAME then registered = true; break end end
        if not registered then table.insert(UISpecialFrames, Layout.BAR_NAME) end
    end
    self._bar = bar
    return bar
end

function Layout:UpdateBar()
    local bar = self._bar
    if not bar then return end
    bar.title:SetText(Core:Text("FLOATING.LAYOUT_TITLE"))
    bar.hint:SetText(Core:Text("FLOATING.LAYOUT_HINT"))
    for _, button in ipairs({ bar.done, bar.cancel, bar.undo }) do
        if button.SetText then button:SetText(Core:Text(button.textKey)) end
    end
    local canUndo = #self._undo > 0
    bar.undo:SetEnabled(canUndo)
    bar.undo:SetAlpha(canUndo and 1 or 0.4)
end

function Layout:EnsureOverlay()
    if self._overlay then return self._overlay end
    local overlay = CreateFrame("Frame", nil, UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata("HIGH")
    overlay:EnableMouse(false)
    overlay.edges = {}
    local r, g, b = Color("accent")
    for _, edge in ipairs({ "LEFT", "RIGHT", "TOP", "BOTTOM" }) do
        local texture = overlay:CreateTexture(nil, "OVERLAY")
        texture:SetColorTexture(r, g, b, 0.9)
        if edge == "LEFT" or edge == "RIGHT" then
            texture:SetPoint("TOP" .. edge, overlay, "TOP" .. edge, 0, 0)
            texture:SetPoint("BOTTOM" .. edge, overlay, "BOTTOM" .. edge, 0, 0)
            texture:SetWidth(3)
        else
            texture:SetPoint(edge .. "LEFT", overlay, edge .. "LEFT", 0, 0)
            texture:SetPoint(edge .. "RIGHT", overlay, edge .. "RIGHT", 0, 0)
            texture:SetHeight(3)
        end
        texture:Hide()
        overlay.edges[edge] = texture
    end
    -- Snap guides (other frames / centre lines) and the cursor hint.
    overlay.guides = {}
    for _, axis in ipairs({ "x", "y" }) do
        local guide = overlay:CreateTexture(nil, "OVERLAY")
        guide:SetColorTexture(r, g, b, 0.7)
        if axis == "x" then guide:SetWidth(1) else guide:SetHeight(1) end
        guide:Hide()
        overlay.guides[axis] = guide
    end
    overlay.cursorHint = NewText(overlay, 12)
    local wr, wg, wb = Color("warning")
    overlay.cursorHint:SetTextColor(wr, wg, wb)
    overlay.cursorHint:Hide()
    overlay:Hide()
    self._overlay = overlay
    return overlay
end

-- Edges currently highlighted (spec helper).
function Layout:GetHighlightedEdges()
    local result = {}
    local overlay = self._overlay
    if not overlay or not overlay:IsShown() then return result end
    for edge, texture in pairs(overlay.edges) do if texture.shown then result[edge] = true end end
    return result
end

local function ShowEdges(xEdge, yEdge)
    local overlay = Layout:EnsureOverlay()
    overlay:Show()
    for edge, texture in pairs(overlay.edges) do
        if edge == xEdge or edge == yEdge then texture:Show() else texture:Hide() end
    end
end

-- Guide lines at UI-unit coordinates (nil hides that axis).
local function ShowGuides(xLine, yLine)
    local overlay = Layout:EnsureOverlay()
    overlay:Show()
    local x, y = overlay.guides.x, overlay.guides.y
    x:ClearAllPoints(); y:ClearAllPoints()
    if xLine then
        x:SetPoint("TOPLEFT", overlay, "TOPLEFT", xLine, 0); x:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", xLine, 0)
        x:Show()
    else x:Hide() end
    if yLine then
        y:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", 0, yLine); y:SetPoint("BOTTOMRIGHT", overlay, "BOTTOMRIGHT", 0, yLine)
        y:Show()
    else y:Hide() end
    overlay.guideX, overlay.guideY = xLine, yLine
end

local function ShowCursorHint(x, y, text)
    local overlay = Layout:EnsureOverlay()
    overlay:Show()
    local hint = overlay.cursorHint
    hint:ClearAllPoints()
    hint:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", x + 12, y - 18)
    hint:SetText(text)
    hint:Show()
end

local function HideEdges()
    local overlay = Layout._overlay
    if not overlay then return end
    for _, texture in pairs(overlay.edges) do texture:Hide() end
    overlay.guides.x:Hide(); overlay.guides.y:Hide()
    overlay.guideX, overlay.guideY = nil, nil
    overlay.cursorHint:Hide()
    overlay:Hide()
end

-- Snap guide coordinates currently shown (spec helper).
function Layout:GetSnapGuides()
    local overlay = self._overlay
    if not overlay or not overlay:IsShown() then return {} end
    return { x = overlay.guides.x.shown and overlay.guideX or nil, y = overlay.guides.y.shown and overlay.guideY or nil }
end

function Layout:GetCursorHint()
    local overlay = self._overlay
    if not overlay or not overlay:IsShown() or not overlay.cursorHint.shown then return nil end
    return overlay.cursorHint.text
end

-- Six-dot grip drawn with textures (no glyph, so any font renders it).
local function NewRowHandle(widget)
    local handle = CreateFrame("Button", nil, widget)
    handle:SetSize(Layout.ROW_HANDLE_WIDTH, 12)
    handle.dots = {}
    local r, g, b = Color("muted")
    for column = 0, 1 do
        for line = 0, 2 do
            local dot = handle:CreateTexture(nil, "OVERLAY")
            dot:SetColorTexture(r, g, b, 1)
            dot:SetSize(2, 2)
            dot:SetPoint("CENTER", handle, "CENTER", column * 4 - 2, 4 - line * 4)
            handle.dots[#handle.dots + 1] = dot
        end
    end
    if handle.RegisterForClicks then handle:RegisterForClicks("LeftButtonUp") end
    handle:SetScript("OnMouseDown", function(control, button)
        if button and button ~= "LeftButton" then return end
        local x, y = Layout:ReadCursor()
        if x then Layout:BeginRowDrag(control.widget.frameID, control.itemIndex, x, y) end
    end)
    handle:SetScript("OnMouseUp", function() Layout:DropAtCursor() end)
    handle.widget = widget
    return handle
end

local function EnsureHandles(frameID, widget)
    local handles = Layout._handles[frameID]
    if handles and handles.widget == widget then return handles end
    handles = { widget = widget, rows = {} }
    local strip = CreateFrame("Button", nil, widget, "BackdropTemplate")
    strip.frameID = frameID
    strip:SetHeight(Layout.HANDLE_HEIGHT)
    local theme = Theme()
    if theme and theme.ApplyPixelBackdrop and strip.SetBackdrop then theme:ApplyPixelBackdrop(strip) end
    strip.text = NewText(strip, 11)
    strip.text:SetPoint("LEFT", strip, "LEFT", 4, 0)
    strip.text:SetPoint("RIGHT", strip, "RIGHT", -4, 0)
    strip:SetScript("OnMouseDown", function(control, button)
        if button and button ~= "LeftButton" then return end
        local x, y = Layout:ReadCursor()
        if x then Layout:BeginFrameDrag(control.frameID, x, y) end
    end)
    strip:SetScript("OnMouseUp", function() Layout:DropAtCursor() end)
    handles.strip = strip
    handles.line = widget:CreateTexture(nil, "OVERLAY")
    local r, g, b = Color("warning")
    handles.line:SetColorTexture(r, g, b, 1)
    handles.line:SetHeight(2)
    handles.line:Hide()
    -- Drop-target feedback: yellow wash over the frame and a hint below it.
    handles.highlight = widget:CreateTexture(nil, "OVERLAY")
    handles.highlight:SetAllPoints(widget)
    handles.highlight:SetColorTexture(r, g, b, 0.18)
    handles.highlight:Hide()
    handles.hint = NewText(widget, 11)
    handles.hint:SetPoint("TOP", widget, "BOTTOM", 0, -2)
    handles.hint:SetTextColor(r, g, b)
    handles.hint:Hide()
    Layout._handles[frameID] = handles
    return handles
end

local function StripColors(strip, dragging)
    if not strip.SetBackdropColor then return end
    strip:SetBackdropColor(0, 0, 0, 0.85)
    local r, g, b = Color(dragging and "warning" or "accent")
    strip:SetBackdropBorderColor(r, g, b, 1)
    strip.text:SetTextColor(Color(dragging and "warning" or "text"))
end

-- Called by FloatingFrames after every expanded layout pass in edit mode.
function Layout:DecorateFrame(frameID, widget)
    if not self._active or not widget then return end
    local handles = EnsureHandles(frameID, widget)
    local frame = SavedFrame(frameID)
    local strip = handles.strip
    strip.text:SetText(frame and frame.name or frameID)
    StripColors(strip, self._drag and self._drag.kind == "frame" and self._drag.frameID == frameID)
    strip:ClearAllPoints()
    -- Above the frame; inside its top when the frame touches the screen top.
    local rect = self:GetFrameRect(frameID)
    local _, screenHeight = ScreenSize()
    if rect and rect.bottom + rect.height + Layout.HANDLE_HEIGHT > screenHeight then
        strip:SetPoint("TOPLEFT", widget, "BOTTOMLEFT", 0, -1); strip:SetPoint("TOPRIGHT", widget, "BOTTOMRIGHT", 0, -1)
        strip.side = "BOTTOM"
    else
        strip:SetPoint("BOTTOMLEFT", widget, "TOPLEFT", 0, 1); strip:SetPoint("BOTTOMRIGHT", widget, "TOPRIGHT", 0, 1)
        strip.side = "TOP"
    end
    if strip.SetFrameLevel then strip:SetFrameLevel((widget:GetFrameLevel() or 1) + 10) end
    strip:EnableMouse(true)
    strip:Show()
    local count = 0
    if widget.kind ~= "feed" then
        for _, row in ipairs(widget.rows) do
            if row.shown ~= false and row:IsShown() and row.model and row.kind == "item" then
                count = count + 1
                local handle = handles.rows[count] or NewRowHandle(widget)
                handles.rows[count] = handle
                handle.itemIndex, handle.row = row.model.index, row
                handle:ClearAllPoints()
                handle:SetPoint("RIGHT", row, "LEFT", 1, 0)
                handle:SetHeight(math.max(8, row:GetHeight() or 12))
                if handle.SetFrameLevel then handle:SetFrameLevel((widget:GetFrameLevel() or 1) + 10) end
                handle:EnableMouse(true)
                handle:Show()
            end
        end
    end
    for index = count + 1, #handles.rows do handles.rows[index]:Hide(); handles.rows[index]:EnableMouse(false) end
    -- A refresh during a drag re-placed the widget: put it back under the cursor.
    local drag = self._drag
    if drag and drag.frameID == frameID and drag.kind == "frame" and drag.left then
        widget:ClearAllPoints()
        widget:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", drag.left, drag.bottom)
    end
end

local function HideHandles()
    for _, handles in pairs(Layout._handles) do
        handles.strip:Hide(); handles.strip:EnableMouse(false)
        handles.line:Hide(); handles.highlight:Hide(); handles.hint:Hide()
        for _, handle in ipairs(handles.rows) do handle:Hide(); handle:EnableMouse(false) end
        for _, row in ipairs(handles.widget.rows) do row:SetAlpha(1) end
    end
end

function Layout:GetHandles(frameID) return self._handles[frameID] end

---------------------------------------------------------------------------
-- Dragging
---------------------------------------------------------------------------
local function StartDriver()
    local driver = Layout._driver
    if not driver then
        driver = CreateFrame("Frame", nil, UIParent)
        Layout._driver = driver
    end
    driver:SetScript("OnUpdate", function()
        local drag = Layout._drag
        -- An Alt drag whose button-up was lost (released off the widget).
        if drag and drag.alt and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
            Layout:AltMouseUp(); return
        end
        local x, y = Layout:ReadCursor()
        if x then Layout:DragTo(x, y, IsShiftKeyDown and IsShiftKeyDown() or false) end
    end)
    driver:Show()
end

local function StopDriver()
    if Layout._driver then Layout._driver:SetScript("OnUpdate", nil) end
end

-- Shown item rows of a widget, in display order.
local function ShownRows(widget)
    local rows = {}
    for _, row in ipairs(widget and widget.rows or {}) do
        if row.shown ~= false and row:IsShown() and row.model and row.kind == "item" then rows[#rows + 1] = row end
    end
    return rows
end

-- Rects of every other shown expanded frame (snap candidates, drop targets).
local function OtherRects(skipID)
    local display = Store()
    local result = {}
    for _, id in ipairs(display and display.frameOrder or {}) do
        local widget = id ~= skipID and DisplayedWidget(id)
        if widget and widget:IsShown() then
            local rect = Layout:GetFrameRect(id)
            if rect then
                rect.frameID, rect.feed, rect.collapsed = id, display.frames[id].kind == "feed", widget.isCollapsed == true
                result[#result + 1] = rect
            end
        end
    end
    return result
end

local function Inside(rect, x, y)
    return x >= rect.left and x <= rect.left + rect.width and y >= rect.bottom and y <= rect.bottom + rect.height
end

-- Item frame (not feed, not skipID) whose content holds the cursor.
local function ItemFrameAt(x, y, skipID)
    for _, rect in ipairs(OtherRects(skipID)) do
        if not rect.feed and not rect.collapsed and Inside(rect, x, y) then return rect.frameID, rect end
    end
end
Layout.ItemFrameAt = function(_, x, y, skipID) return ItemFrameAt(x, y, skipID) end

-- SnapAxis(low, size, screen, others, threshold, margin, gap) -> position,
-- guide, edge.  One axis: candidate positions for the frame's low edge from
-- the screen edges / centre and from every other frame's edges (gap apart
-- edge to edge, flush when aligned) and centre line; the closest within
-- threshold wins, the screen on ties.  others: { { low, size } }.
function Layout.SnapAxis(low, size, screen, others, threshold, margin, gap)
    local best, bestDistance, bestGuide, bestEdge
    local function Try(position, guide, edge, screenCandidate)
        local distance = math.abs(position - low)
        if distance > threshold then return end
        if not best or distance < bestDistance - 1e-9 or (math.abs(distance - bestDistance) <= 1e-9 and screenCandidate and not bestEdge) then
            best, bestDistance, bestGuide, bestEdge = position, distance, guide, screenCandidate and edge or nil
        end
    end
    -- Screen first so ties keep it.
    if low <= threshold then Try(margin, nil, "LOW", true) end
    if screen - (low + size) <= threshold then Try(screen - size - margin, nil, "HIGH", true) end
    Try(screen / 2 - size / 2, screen / 2, "CENTER", true)
    for _, other in ipairs(others or {}) do
        local oLow, oHigh = other[1], other[1] + other[2]
        Try(oHigh + gap, oHigh, "AFTER")              -- our low edge after their high edge
        Try(oLow - size - gap, oLow, "BEFORE")        -- our high edge before their low edge
        Try(oLow, oLow, "LOW_ALIGN")                  -- low edges aligned
        Try(oHigh - size, oHigh, "HIGH_ALIGN")        -- high edges aligned
        Try(other[1] + other[2] / 2 - size / 2, other[1] + other[2] / 2, "CENTER_ALIGN")
    end
    if not best then return low end
    -- Screen-edge snaps report LOW / HIGH for the edge highlight; centre
    -- and frame snaps report a guide line.
    if bestEdge == "LOW" or bestEdge == "HIGH" then return best, nil, bestEdge end
    if bestEdge == "CENTER" then return best, screen / 2, nil end
    return best, bestGuide, nil
end

local function NewFrameDrag(frameID, cursorX, cursorY)
    local widget = DisplayedWidget(frameID)
    local rect = Layout:GetFrameRect(frameID)
    local frame = SavedFrame(frameID)
    if not widget or not widget:IsShown() or not rect or not frame then return nil end
    return { kind = "frame", frameID = frameID, widget = widget, startX = cursorX, startY = cursorY, rect = rect,
        left = rect.left, bottom = rect.bottom, feed = frame.kind == "feed", others = OtherRects(frameID) }
end

function Layout:BeginFrameDrag(frameID, cursorX, cursorY)
    if not self._active or self._drag then return nil, "busy" end
    local drag = NewFrameDrag(frameID, cursorX, cursorY)
    if not drag then return nil, "unknown-frame" end
    self._drag = drag
    local handles = self._handles[frameID]
    if handles then StripColors(handles.strip, true) end
    StartDriver()
    return true
end

-- Rows: frameID + item index (the saved items index, not the shown row).
function Layout:BeginRowDrag(frameID, itemIndex, cursorX, cursorY)
    if not self._active or self._drag then return nil, "busy" end
    local widget = FF():GetWidget(frameID)
    local frame = SavedFrame(frameID)
    if not widget or not widget:IsShown() or not frame or frame.kind == "feed" then return nil, "unknown-frame" end
    if type(itemIndex) ~= "number" or not frame.items[itemIndex] then return nil, "invalid-index" end
    local rows = ShownRows(widget)
    self._drag = { kind = "row", frameID = frameID, from = itemIndex, rows = rows, startX = cursorX, startY = cursorY,
        key = Readings().RefKey(frame.items[itemIndex].ref) }
    for _, row in ipairs(rows) do if row.model.index == itemIndex then row:SetAlpha(0.4) end end
    StartDriver()
    return true
end

-- Frame drag maths: new rect from the cursor delta, kept on screen, plus the
-- snap result unless Shift is held.
local function FramePosition(drag, cursorX, cursorY, shift)
    local screenWidth, screenHeight = ScreenSize()
    local rect = drag.rect
    local left = rect.left + (cursorX - drag.startX)
    local bottom = rect.bottom + (cursorY - drag.startY)
    left = math.max(0, math.min(left, screenWidth - rect.width))
    bottom = math.max(0, math.min(bottom, screenHeight - rect.height))
    local xEdge, yEdge, xGuide, yGuide
    if not shift then
        local threshold, margin = Layout:GetSnapThreshold(), FF().SCREEN_MARGIN
        local horizontal, vertical = {}, {}
        for _, other in ipairs(drag.others or {}) do
            horizontal[#horizontal + 1] = { other.left, other.width }
            vertical[#vertical + 1] = { other.bottom, other.height }
        end
        local xSide, ySide
        left, xGuide, xSide = Layout.SnapAxis(left, rect.width, screenWidth, horizontal, threshold, margin, Layout.FRAME_GAP)
        bottom, yGuide, ySide = Layout.SnapAxis(bottom, rect.height, screenHeight, vertical, threshold, margin, Layout.FRAME_GAP)
        xEdge = xSide == "LOW" and "LEFT" or xSide == "HIGH" and "RIGHT" or nil
        yEdge = ySide == "LOW" and "BOTTOM" or ySide == "HIGH" and "TOP" or nil
    end
    return left, bottom, xEdge, yEdge, xGuide, yGuide
end

-- Insertion slot (1..#rows + 1) in `rows` of `frameID` for a cursor, or nil
-- outside that frame.  slack widens the frame horizontally.
local function SlotIn(frameID, rows, cursorX, cursorY, slack)
    local rect = Layout:GetFrameRect(frameID)
    if not rect then return nil end
    slack = slack or 0
    if cursorX < rect.left - slack or cursorX > rect.left + rect.width + slack
        or cursorY < rect.bottom or cursorY > rect.bottom + rect.height then return nil end
    local rowHeight = rows[1] and rows[1]:GetHeight() or 1
    if rowHeight <= 0 then rowHeight = 1 end
    local top = rect.bottom + rect.height - FF().PADDING
    local slot = math.floor((top - cursorY) / rowHeight + 0.5) + 1
    return math.max(1, math.min(slot, #rows + 1)), rowHeight
end

local function ShowLine(frameID, slot, rowHeight)
    local handles = Layout._handles[frameID]
    if not handles then return end
    local line = handles.line
    if slot then
        line:ClearAllPoints()
        local y = -(FF().PADDING + (slot - 1) * (rowHeight or 1))
        line:SetPoint("TOPLEFT", handles.widget, "TOPLEFT", 2, y + 1)
        line:SetPoint("TOPRIGHT", handles.widget, "TOPRIGHT", -2, y + 1)
        line:Show()
    else
        line:Hide()
    end
end

-- Target frame feedback: highlight + optional hint under it.
local function SetTarget(drag, frameID, hint)
    if drag.target and drag.target ~= frameID then
        local old = Layout._handles[drag.target]
        if old then old.highlight:Hide(); old.hint:Hide(); old.line:Hide() end
    end
    drag.target = frameID
    local handles = frameID and Layout._handles[frameID]
    if handles then
        handles.highlight:Show()
        if hint then handles.hint:SetText(hint); handles.hint:Show() else handles.hint:Hide() end
    end
end

local function HasKey(frameID, key)
    local frame = SavedFrame(frameID)
    for _, item in ipairs(frame and frame.items or {}) do if Readings().RefKey(item.ref) == key then return true end end
    return false
end

-- Row target for a cursor: { kind = "reorder" | "move" | "duplicate" | "new", frameID, slot }.
local function RowTarget(drag, cursorX, cursorY)
    local slot, rowHeight = SlotIn(drag.frameID, drag.rows, cursorX, cursorY, Layout.ROW_DROP_SLACK)
    if slot then return { kind = "reorder", frameID = drag.frameID, slot = slot, rowHeight = rowHeight } end
    local targetID = ItemFrameAt(cursorX, cursorY, drag.frameID)
    if targetID then
        if HasKey(targetID, drag.key) then return { kind = "duplicate", frameID = targetID } end
        local rows = ShownRows(FF():GetWidget(targetID))
        local targetSlot, targetHeight = SlotIn(targetID, rows, cursorX, cursorY, 0)
        return { kind = "move", frameID = targetID, slot = targetSlot or #rows + 1, rowHeight = targetHeight, rows = rows }
    end
    -- Over a feed frame: nothing (feeds never receive rows).
    for _, rect in ipairs(OtherRects(drag.frameID)) do
        if rect.feed and Inside(rect, cursorX, cursorY) then return { kind = "none" } end
    end
    return { kind = "new" }
end

-- DragTo(cursorX, cursorY, shift): live preview.
function Layout:DragTo(cursorX, cursorY, shift)
    local drag = self._drag
    if not drag then return nil end
    if drag.kind == "frame" then
        local left, bottom, xEdge, yEdge, xGuide, yGuide = FramePosition(drag, cursorX, cursorY, shift)
        -- The frame follows the cursor freely; the snap applies on drop.
        local free, freeBottom = FramePosition(drag, cursorX, cursorY, true)
        drag.left, drag.bottom = free, freeBottom
        drag.snapLeft, drag.snapBottom = left, bottom
        local widget = drag.widget or FF():GetWidget(drag.frameID)
        if widget then
            widget:ClearAllPoints()
            widget:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", free, freeBottom)
        end
        HideEdges()
        if xEdge or yEdge then ShowEdges(xEdge, yEdge) end
        if xGuide or yGuide then ShowGuides(xGuide, yGuide) end
        drag.xEdge, drag.yEdge, drag.xGuide, drag.yGuide = xEdge, yEdge, xGuide, yGuide
        -- Merge: the cursor dwelling MERGE_DWELL inside another item frame.
        local targetID = not drag.feed and not drag.alt and ItemFrameAt(cursorX, cursorY, drag.frameID) or nil
        local now = self._clock()
        if targetID ~= drag.hoverID then drag.hoverID, drag.hoverSince = targetID, now end
        if targetID and now - drag.hoverSince >= Layout.MERGE_DWELL then
            local rows = ShownRows(FF():GetWidget(targetID))
            local slot, rowHeight = SlotIn(targetID, rows, cursorX, cursorY, 0)
            drag.merge = { frameID = targetID, slot = slot or #rows + 1, rows = rows }
            SetTarget(drag, targetID, Core:Text("FLOATING.LAYOUT_MERGE_HERE"))
            ShowLine(targetID, drag.merge.slot, rowHeight)
        else
            drag.merge = nil
            SetTarget(drag, nil)
        end
        return true
    end
    local target = RowTarget(drag, cursorX, cursorY)
    drag.rowTarget = target
    drag.slot = target.kind == "reorder" and target.slot or nil
    ShowLine(drag.frameID, drag.slot, target.rowHeight)
    HideEdges()
    if target.kind == "move" then
        SetTarget(drag, target.frameID)
        ShowLine(target.frameID, target.slot, target.rowHeight)
    elseif target.kind == "duplicate" then
        SetTarget(drag, target.frameID, Core:Text("FLOATING.LAYOUT_ALREADY_HERE"))
    else
        SetTarget(drag, nil)
        if target.kind == "new" then ShowCursorHint(cursorX, cursorY, Core:Text("FLOATING.LAYOUT_NEW_FRAME_HINT")) end
    end
    return true
end

local function EndDrag(self)
    local drag = self._drag
    self._drag = nil
    StopDriver()
    HideEdges()
    if drag then SetTarget(drag, nil) end
    local handles = drag and self._handles[drag.frameID]
    if handles then
        handles.line:Hide()
        StripColors(handles.strip, false)
        for _, row in ipairs(handles.widget.rows) do row:SetAlpha(1) end
    end
    return drag
end

function Layout:CancelDrag()
    local drag = EndDrag(self)
    if drag and drag.kind == "frame" then Replace(drag.frameID) end
    return drag ~= nil
end

-- Saved item index for an insertion slot among shown rows (hidden models
-- keep their place).
local function SlotIndex(rows, slot, frameID)
    if slot <= #rows then return rows[slot].model.index end
    if #rows > 0 then return rows[#rows].model.index + 1 end
    local frame = SavedFrame(frameID)
    return #(frame and frame.items or {}) + 1
end

local function NewFrameName()
    local display = Store()
    local count = 0
    for _, id in ipairs(display and display.frameOrder or {}) do
        if display.frames[id].kind ~= "feed" then count = count + 1 end
    end
    return Core:Text("ITEM_ACTIONS.NEW_FRAME_NAME", count + 1)
end

-- Row into a new frame at the cursor: 新悬浮框 N, source appearance and
-- conditions copied, top-left corner at the cursor.
local function SplitToNewFrame(self, drag, cursorX, cursorY)
    local R = Readings()
    local source = SavedFrame(drag.frameID)
    local before = Capture({ drag.frameID })
    local id, code = R:CreateFrame(NewFrameName())
    if not id then return nil, code end
    before.frames[id] = false
    local frame = SavedFrame(id)
    for _, field in ipairs({ "appearance", "conditions" }) do
        if type(source[field]) == "table" then frame[field] = Copy(source[field]) end
    end
    -- Place it at the cursor (top-left corner), then pick the anchor.
    local screenWidth, screenHeight = ScreenSize()
    local widget = FF():GetWidget(drag.frameID)
    local width, height = widget and widget:GetWidth() or 100, (drag.rows[1] and drag.rows[1]:GetHeight() or 18) + FF().PADDING * 2
    local left = math.max(0, math.min(cursorX, screenWidth - width))
    local bottom = math.max(0, math.min(cursorY - height, screenHeight - height))
    frame.layout = Layout.LayoutFor(left, bottom, width, height, screenWidth, screenHeight)
    local moved, moveCode = R:MoveItem(drag.frameID, drag.from, 1, id)
    if not moved then R:DeleteFrame(id); return nil, moveCode end
    Push(self, { kind = "state", state = before })
    FF():Sync()
    return { kind = "row", changed = true, newFrameID = id, from = drag.from }
end

-- Drop(cursorX, cursorY, shift) -> result table or nil, code.
function Layout:Drop(cursorX, cursorY, shift)
    local drag = self._drag
    if not drag then return nil, "no-drag" end
    self:DragTo(cursorX, cursorY, shift)
    EndDrag(self)
    local frame = SavedFrame(drag.frameID)
    if not frame then FF():Sync(); return nil, "unknown-frame" end
    if drag.kind == "frame" then
        local merge = drag.merge
        if merge and SavedFrame(merge.frameID) then return self:MergeFrames(drag.frameID, merge.frameID, merge.slot, merge.rows) end
        local screenWidth, screenHeight = ScreenSize()
        local left, bottom = drag.snapLeft, drag.snapBottom
        local layout = Layout.LayoutFor(left, bottom, drag.rect.width, drag.rect.height, screenWidth, screenHeight)
        local before = Copy(frame.layout)
        local previous = FF():GetLayout(drag.frameID)
        if previous.anchor == layout.anchor and math.abs(previous.x - layout.x) < 0.01 and math.abs(previous.y - layout.y) < 0.01 then
            Replace(drag.frameID)
            return { kind = "frame", layout = layout, changed = false }
        end
        frame.layout = layout
        if not drag.alt then Push(self, { kind = "layout", frameID = drag.frameID, before = before }) end
        Replace(drag.frameID)
        return { kind = "frame", layout = Copy(layout), changed = true, xEdge = drag.xEdge, yEdge = drag.yEdge,
            xGuide = drag.xGuide, yGuide = drag.yGuide, alt = drag.alt }
    end
    local target = drag.rowTarget or { kind = "none" }
    if target.kind == "duplicate" then return nil, "duplicate" end
    if target.kind == "new" then return SplitToNewFrame(self, drag, cursorX, cursorY) end
    if target.kind == "move" then
        local toIndex = SlotIndex(target.rows, target.slot, target.frameID)
        local before = Capture({ drag.frameID, target.frameID })
        local moved, code = Readings():MoveItem(drag.frameID, drag.from, toIndex, target.frameID)
        if not moved then return nil, code end
        Push(self, { kind = "state", state = before })
        FF():Sync()
        return { kind = "row", changed = true, from = drag.from, to = moved, toFrameID = target.frameID }
    end
    local slot = drag.slot
    if not slot then return nil, "outside" end
    local targetIndex = SlotIndex(drag.rows, slot, drag.frameID)
    if targetIndex > drag.from then targetIndex = targetIndex - 1 end
    if targetIndex == drag.from then return { kind = "row", changed = false } end
    local moved, code = Readings():MoveItem(drag.frameID, drag.from, targetIndex)
    if not moved then return nil, code end
    Push(self, { kind = "order", frameID = drag.frameID, from = drag.from, to = moved })
    FF():Flush()
    return { kind = "row", changed = true, from = drag.from, to = moved }
end

-- MergeFrames(sourceID, targetID, slot?, rows?) -> result or nil, code.
-- Every source item goes into the target at the slot (end by default), in
-- order; duplicates already in the target are dropped; the target keeps its
-- appearance and conditions; the source frame is deleted.  All or nothing
-- against the per-frame item limit.
function Layout:MergeFrames(sourceID, targetID, slot, rows)
    local R = Readings()
    local source, target = SavedFrame(sourceID), SavedFrame(targetID)
    if not source or not target or sourceID == targetID then return nil, "unknown-frame" end
    if source.kind == "feed" or target.kind == "feed" then return nil, "feed-frame" end
    local present, incoming = {}, {}
    for _, item in ipairs(target.items) do present[R.RefKey(item.ref)] = true end
    for _, item in ipairs(source.items) do
        local key = R.RefKey(item.ref)
        if not present[key] then present[key] = true; incoming[#incoming + 1] = item end
    end
    if #target.items + #incoming > R.LIMITS.itemsPerFrame then
        Core:Print(Core:Text("ITEM_ACTIONS.PIN_ITEM_LIMIT", R.LIMITS.itemsPerFrame))
        Replace(sourceID)
        return nil, "item-limit"
    end
    local before = Capture({ sourceID, targetID })
    local at = rows and slot and SlotIndex(rows, slot, targetID) or #target.items + 1
    at = math.max(1, math.min(at, #target.items + 1))
    for offset, item in ipairs(incoming) do table.insert(target.items, at + offset - 1, Copy(item)) end
    local seen = {}
    for _, item in ipairs(incoming) do
        if not seen[item.ref.providerID] then seen[item.ref.providerID] = true; R:MarkDirty(item.ref.providerID, { frameID = targetID }) end
    end
    R:Notify({ [targetID] = true }, "frame-merged")
    R:DeleteFrame(sourceID)
    Push(self, { kind = "state", state = before })
    FF():Sync()
    return { kind = "merge", changed = true, frameID = targetID, merged = #incoming, at = at }
end

function Layout:DropAtCursor()
    if not self._drag then return end
    local x, y = self:ReadCursor()
    if not x then self:CancelDrag(); return end
    self:Drop(x, y, IsShiftKeyDown and IsShiftKeyDown() or false)
end

function Layout:GetDrag() return self._drag end

---------------------------------------------------------------------------
-- Alt move outside placement mode (2026-12-18)
---------------------------------------------------------------------------
local function InCombat()
    local frames = FF()
    return (frames and frames._inCombat == true) or Core.Client:IsInCombat() == true
end

-- CanAltMove() -> true, or false, reason ("editing", "combat", "no-alt").
function Layout:CanAltMove()
    local frames = FF()
    if self._active or (frames and frames._editMode) then return false, "editing" end
    if InCombat() then return false, "combat" end
    if not (frames and frames._alt) then return false, "no-alt" end
    return true
end

local function StopPending(self)
    if not self._altPending then return false end
    self._altPending = nil
    if not self._drag then StopDriver() end
    return true
end

-- BeginAltDrag(frameID, cursorX, cursorY, control?) -> true or nil, code.
-- Starts the frame drag right away (AltMouseDown waits for movement first).
function Layout:BeginAltDrag(frameID, cursorX, cursorY, control)
    local ok, reason = self:CanAltMove()
    if not ok then return nil, reason end
    if self._drag then return nil, "busy" end
    local drag = NewFrameDrag(frameID, cursorX, cursorY)
    if not drag then return nil, "unknown-frame" end
    drag.alt, drag.control = true, control
    self._altPending = nil
    self._drag = drag
    StartDriver()
    return true
end

function Layout:IsAltDragging() return self._drag ~= nil and self._drag.alt == true end

-- UpdateAltPending(cursorX?, cursorY?, shift?) -> true when the pending
-- press turned into a drag, false while still under the threshold, nil when
-- nothing is pending (or the press was abandoned).
function Layout:UpdateAltPending(cursorX, cursorY, shift)
    local pending = self._altPending
    if not pending then return nil end
    if not self:CanAltMove() or (IsMouseButtonDown and not IsMouseButtonDown("LeftButton")) then StopPending(self); return nil end
    if not cursorX then cursorX, cursorY = self:ReadCursor() end
    if not cursorX then return false end
    local dx, dy = cursorX - pending.x, cursorY - pending.y
    local threshold = Layout.ALT_DRAG_THRESHOLD
    if dx * dx + dy * dy < threshold * threshold then return false end
    if not self:BeginAltDrag(pending.frameID, pending.x, pending.y, pending.control) then StopPending(self); return nil end
    if shift == nil then shift = IsShiftKeyDown and IsShiftKeyDown() or false end
    self:DragTo(cursorX, cursorY, shift)
    return true
end

-- AltMouseDown(frameID, control?, cursorX?, cursorY?) -> true when a press
-- is pending: a left press on a frame body, row or collapsed widget with Alt
-- held.  Nothing moves until the cursor travels ALT_DRAG_THRESHOLD units.
function Layout:AltMouseDown(frameID, control, cursorX, cursorY)
    if not self:CanAltMove() or self._drag then return false end
    if not cursorX then cursorX, cursorY = self:ReadCursor() end
    if not cursorX or not SavedFrame(frameID) then return false end
    self._altPending = { frameID = frameID, control = control, x = cursorX, y = cursorY }
    if control then control.yiboSuppressClick = nil end
    local driver = Layout._driver
    if not driver then
        driver = CreateFrame("Frame", nil, UIParent)
        Layout._driver = driver
    end
    driver:SetScript("OnUpdate", function() Layout:UpdateAltPending() end)
    driver:Show()
    return true
end

-- Ends an Alt drag with a drop; the pressed control swallows the click its
-- button-up would otherwise fire.
local function FinishAlt(self, cursorX, cursorY, shift)
    local drag = self._drag
    if drag.control then drag.control.yiboSuppressClick = true end
    if not cursorX then cursorX, cursorY = self:ReadCursor() end
    if not cursorX then self:CancelDrag(); return nil, "no-cursor" end
    if shift == nil then shift = IsShiftKeyDown and IsShiftKeyDown() or false end
    return self:Drop(cursorX, cursorY, shift)
end

-- AltMouseUp(cursorX?, cursorY?, shift?) -> the drop result when a drag
-- ended; nil for a plain click (left to the control's OnClick).
function Layout:AltMouseUp(cursorX, cursorY, shift)
    if StopPending(self) then return nil end
    if not self:IsAltDragging() then return nil end
    return FinishAlt(self, cursorX, cursorY, shift)
end

-- Alt released mid-drag: the drag ends with a drop where the cursor is.
function Layout:OnAltReleased(cursorX, cursorY, shift)
    StopPending(self)
    if self:IsAltDragging() then return FinishAlt(self, cursorX, cursorY, shift) end
end

-- Combat start / placement mode: an Alt drag is cancelled (saved layout kept).
function Layout:CancelAltDrag()
    local cancelled = StopPending(self)
    if self:IsAltDragging() then return self:CancelDrag() end
    return cancelled
end

-- ConsumeClick(control) -> true once after an Alt drag ended on `control`:
-- its OnClick must not also expand / activate.
function Layout.ConsumeClick(control)
    if control and control.yiboSuppressClick then control.yiboSuppressClick = nil; return true end
    return false
end

-- Called by FloatingFrames after placing a widget: a refresh during an Alt
-- drag keeps the widget under the cursor.
function Layout:FollowDrag(frameID, widget)
    local drag = self._drag
    if not drag or not drag.alt or drag.frameID ~= frameID or not drag.left then return false end
    drag.widget = widget
    widget:ClearAllPoints()
    widget:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", drag.left, drag.bottom)
    return true
end

---------------------------------------------------------------------------
-- Settings workbench
---------------------------------------------------------------------------
local function Workbench()
    local view = Core.AccountView
    local frame = view and view.frame
    if not frame or not frame:IsShown() or frame.preview or view.activePageID ~= "settings" then return nil end
    return view
end

local function ReopenWorkbench(self)
    local target = self._reopenSettings
    if not target then return end
    local view = Core.AccountView
    if not view or not view.ShowSettings then self._reopenSettings = nil; return end
    if Core.Client:IsInCombat() then self._reopenAfterCombat = true; return end
    self._reopenSettings, self._reopenAfterCombat = nil, nil
    view:ShowSettings(type(target) == "string" and target or nil)
end

---------------------------------------------------------------------------
-- Enter / Exit / Cancel
---------------------------------------------------------------------------
function Layout:IsActive() return self._active == true end

local function Placeable()
    local display = Store()
    local count = 0
    for _, id in ipairs(display and display.frameOrder or {}) do
        local frame = display.frames[id]
        if type(frame) == "table" and (frame.kind == "feed" or #(frame.items or {}) > 0) then count = count + 1 end
    end
    return count
end

-- Toggle() -> quick entry (design §6.1, 2026-12-18): Alt lock button, the
-- collapsed widget's menu, /yco float edit, the Core entry menu and the key
-- binding.  Enters, or leaves with Done when already editing.  Enter's own
-- combat / no-frames refusals print their reason.
function Layout:Toggle()
    if self._active then return self:Exit(true), "exited" end
    return self:Enter()
end

-- Enter() -> true, or false, reason ("active", "combat", "not-ready", "no-frames").
function Layout:Enter()
    if self._active then return false, "active" end
    local frames = FF()
    if not frames or not frames._started or not Readings() or not Store() then return false, "not-ready" end
    if Core.Client:IsInCombat() then
        Core:Print(Core:Text("FLOATING.LAYOUT_IN_COMBAT"))
        return false, "combat"
    end
    if Placeable() == 0 then
        Core:Print(Core:Text("FLOATING.LAYOUT_NO_FRAMES"))
        return false, "no-frames"
    end
    self:CancelAltDrag()
    self._active, self._undo, self._changes, self._drag = true, {}, 0, nil
    self._snapshot = TakeSnapshot()
    local view = Workbench()
    if view then
        self._reopenSettings = view.settingsTargetPageID or true
        view.frame:Hide()
    end
    if frames.SetAltDown then frames:SetAltDown(false) end
    local bar = self:EnsureBar()
    self:UpdateBar()
    bar:Show()
    frames:SetEditMode(true, function(frameID, widget) Layout:DecorateFrame(frameID, widget) end)
    return true
end

-- Exit(save): leave edit mode.  save == false restores the snapshot first.
function Layout:Exit(save)
    if not self._active then return false end
    if self._drag then self:CancelDrag() end
    if self._confirming then
        self._confirming = nil
        Core.Client:HidePopup(Layout.CANCEL_POPUP)
    end
    if save == false and self._snapshot then RestoreSnapshot(self._snapshot)
    elseif self._snapshot then self:DeleteEmptiedFrames() end
    self._active = false
    self._undo, self._snapshot, self._changes = {}, nil, 0
    HideHandles()
    HideEdges()
    if self._bar and self._bar:IsShown() then
        self._closing = true
        self._bar:Hide()
        self._closing = nil
    end
    Readings():RetryTemplates()
    FF():SetEditMode(false)
    ReopenWorkbench(self)
    return true
end

-- Done: an item frame that had items on Enter and is empty now (its rows
-- were dragged away or merged out) is deleted (design §5 空框). A profile
-- frame can still own other lists even when the active one is empty.
function Layout:DeleteEmptiedFrames()
    local display = Store()
    local counts = self._snapshot and self._snapshot.itemCounts or {}
    local removed = {}
    for _, id in ipairs(display and Copy(display.frameOrder) or {}) do
        local frame = display.frames[id]
        if frame and frame.kind ~= "feed" and not frame.templateKey and #(frame.items or {}) == 0 and (counts[id] or 0) > 0 then
            Readings():DeleteFrame(id)
            removed[#removed + 1] = id
        end
    end
    return removed
end

-- Cancel(force?): restore the snapshot; asks first when anything changed.
function Layout:Cancel(force)
    if not self._active then return false end
    if not force and self:HasChanges() then
        self._confirming = true
        local popup = Core.Client:ShowPopup(Layout.CANCEL_POPUP)
        if popup then return false, "confirm" end
        self._confirming = nil
    end
    return self:Exit(false)
end

StaticPopupDialogs[Layout.CANCEL_POPUP] = Core.Locale:Bind(function() return {
    text = Core:Text("FLOATING.LAYOUT_CONFIRM_CANCEL"),
    button1 = Core:Text("FLOATING.LAYOUT_DISCARD"),
    button2 = Core:Text("FLOATING.LAYOUT_KEEP"),
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    OnAccept = function()
        Layout._confirming = nil
        if Layout._active then Layout:Exit(false) end
    end,
    OnCancel = function() Layout._confirming = nil end,
} end)

-- Combat start: keep the live state, leave edit mode and say so.
function Layout:OnCombatStart()
    self:CancelAltDrag()
    if not self._active then return end
    self:Exit(true)
    Core:Print(Core:Text("FLOATING.LAYOUT_COMBAT_EXIT"))
end

function Layout:OnCombatEnd()
    if self._reopenAfterCombat then ReopenWorkbench(self) end
end

if CreateFrame then
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then Layout:OnCombatStart() else Layout:OnCombatEnd() end
    end)
    Layout._eventFrame = events
end
