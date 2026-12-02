local Core = _G.YiboCore
local Theme = Core.UITheme

-- Attached panels (API 15 / attached-panel:1).
--
-- A business addon registers a small entry button and an expandable panel
-- that sit beside a native Blizzard window (the "host", e.g. GossipFrame).
-- Core owns the button, the panel shell, positioning, host following, the
-- scroll viewport and the lifecycle; the business addon only renders rows into
-- the content frame with Core controls.  See UI guideline 8.4 and the size
-- contract 11.1.  Panels never touch the host's own regions, never run
-- protected actions, and fail closed (no button) when a host is unavailable.
local Attached = {}
Core.AttachedPanel = Attached

Theme.Geometry.attached = {
    buttonSize = Theme.Size.compact,
    iconSize = 18,
    hostGap = Theme.Space.xxs,
    buttonGap = Theme.Space.xs,
    panelGap = Theme.Space.xxs,
    minWidth = 240,
    maxWidth = 420,
    defaultWidth = 300,
    titleHeight = Theme.Size.standard,
    inset = Theme.Space.xs,
    safety = 16,
}
local G = Theme.Geometry.attached

local handles, handleOrder = {}, {}
local hostStates = {}
local nameCounter = 0

local function Color(color) return color[1], color[2], color[3], color[4] or 1 end

local function Resolve(value, ...)
    if type(value) == "function" then
        local ok, result = pcall(value, ...)
        if ok then return result end
        return nil
    end
    return value
end

local function ReportError(handle, err)
    if handle.errorReported then return end
    handle.errorReported = true
    if Core.Print then
        Core:Print(Core:Text("CORE.ATTACHED_PANEL_FAILED") .. tostring(handle.id) .. ": " .. tostring(err))
    end
end

local function HideTooltip()
    if not GameTooltip then return end
    GameTooltip:Hide()
    if GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
end

local function ScreenWidth() return UIParent:GetWidth() or 0 end
local function ScreenHeight() return UIParent:GetHeight() or 0 end

-- Convert a host edge into UIParent units: hosts may use their own scale.
local function HostEdge(host, edge)
    local value = host[edge] and host[edge](host)
    if type(value) ~= "number" then return nil end
    local hostScale = host:GetEffectiveScale() or 1
    local rootScale = UIParent:GetEffectiveScale() or 1
    if rootScale <= 0 then return value end
    return value * hostScale / rootScale
end

local function HostUsable(host)
    if not host or not host:IsShown() then return false end
    if host.IsVisible and not host:IsVisible() then return false end
    local width, height = host:GetWidth() or 0, host:GetHeight() or 0
    return width > 0 and height > 0 and HostEdge(host, "GetRight") ~= nil and HostEdge(host, "GetTop") ~= nil
end

local function SortHandles(left, right)
    if left.addonName ~= right.addonName then return left.addonName < right.addonName end
    return left.id < right.id
end

-- ---------------------------------------------------------------------------
-- Panel shell
-- ---------------------------------------------------------------------------

local function CreateCloseButton(parent, onClick)
    local button = Theme:CreateButton(parent, Theme.Size.compact, "×")
    button:SetHeight(Theme.Size.compact)
    button.label:SetFont(STANDARD_TEXT_FONT, Theme.Font.section)
    -- Same light affordance as the account window close: never a red button.
    button.SetState = function(control)
        control:SetBackdropColor(0, 0, 0, 0)
        control:SetBackdropBorderColor(0, 0, 0, 0)
        control.label:SetTextColor(Color(Theme.Colors.muted))
    end
    button:SetState()
    button:SetScript("OnEnter", function(control) control.label:SetTextColor(Color(Theme.Colors.text)) end)
    button:SetScript("OnLeave", function(control) control:SetState() end)
    button:SetScript("OnClick", onClick)
    return button
end

local function CreatePanel(handle)
    nameCounter = nameCounter + 1
    local name = "YiboCoreAttachedPanel" .. nameCounter
    local panel = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    panel.frameName = name
    panel:Hide()
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:SetMovable(true)
    Theme:ApplyPixelBackdrop(panel)
    panel:SetBackdropColor(Color(Theme.Colors.bg))
    panel:SetBackdropBorderColor(Color(Theme.Colors.line))

    local titleBar = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    titleBar:SetPoint("TOPLEFT")
    titleBar:SetPoint("TOPRIGHT")
    titleBar:SetHeight(G.titleHeight)
    titleBar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    titleBar:SetBackdropColor(Color(Theme.Colors.toolbar))
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function() if handle.detached then panel:StartMoving() end end)
    titleBar:SetScript("OnDragStop", function() panel:StopMovingOrSizing() end)
    local rule = Theme:CreatePixelRule(titleBar, "horizontal", { color = Theme.Colors.lineSoft })
    rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT")

    panel.close = CreateCloseButton(titleBar, function()
        -- Beside the host, × is the same as collapsing from the entry button.
        -- A detached panel only ends; the expansion preference is kept.
        if handle.detached then handle:Close() else handle:Collapse() end
    end)
    panel.close:SetPoint("RIGHT", titleBar, "RIGHT", -Theme.Space.xxs, 0)
    panel.title = Theme:CreateText(titleBar, Theme.Font.section, Theme.Colors.text, "LEFT")
    panel.title:SetPoint("LEFT", titleBar, "LEFT", G.inset, 0)
    panel.title:SetPoint("RIGHT", panel.close, "LEFT", -Theme.Space.xxs, 0)
    -- Truncated titles keep their full text in the native tooltip.
    titleBar:SetScript("OnEnter", function()
        local text = panel.title:GetText()
        if text and panel.title.IsTruncated and panel.title:IsTruncated() then Theme:ShowTooltip(titleBar, text) end
    end)
    titleBar:SetScript("OnLeave", HideTooltip)
    panel.titleBar = titleBar

    local scroll = Theme:CreateScrollFrame(panel)
    scroll:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", G.inset, -G.inset)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -G.inset, G.inset)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    panel.scroll, panel.content = scroll, content

    panel.empty = Theme:CreateText(content, Theme.Font.assist, Theme.Colors.muted, "LEFT")
    panel.empty:SetPoint("TOPLEFT")
    panel.empty:SetPoint("TOPRIGHT")
    panel.empty:SetWordWrap(true)
    panel.empty:Hide()

    panel:SetScript("OnHide", function()
        HideTooltip()
        if handle.detached then handle:EndDetached() end
        handle.expanded = false
        if handle.button then handle.button:SetState("default") end
        if handle.spec.onCollapse then pcall(handle.spec.onCollapse, handle) end
    end)
    return panel
end

local function CreateEntryButton(handle)
    local button = Theme:CreateButton(UIParent, G.buttonSize, "", "secondary")
    button:SetSize(G.buttonSize, G.buttonSize)
    button:Hide()
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(G.iconSize, G.iconSize)
    button.icon:SetPoint("CENTER")
    if handle.spec.icon then button.icon:SetTexture(handle.spec.icon) end
    button:SetScript("OnClick", function() handle:Toggle() end)
    local nativeEnter = button:GetScript("OnEnter")
    local nativeLeave = button:GetScript("OnLeave")
    button:SetScript("OnEnter", function(control)
        if nativeEnter then nativeEnter(control) end
        local lines = {}
        local text = Resolve(handle.spec.tooltipText, handle, handle.host)
        if text and text ~= "" then lines[#lines + 1] = text end
        local unavailable = control.state == "disabled" and Resolve(handle.spec.disabledText, handle, handle.host)
        if unavailable and unavailable ~= "" then lines[#lines + 1] = { text = unavailable, color = Theme.Colors.warning } end
        lines[#lines + 1] = { text = Core:Text("CORE.ATTACHED_PANEL_TOGGLE"), color = Theme.Colors.muted }
        Theme:ShowTooltip(control, Resolve(handle.spec.tooltipTitle, handle, handle.host) or handle.addonName, lines)
    end)
    button:SetScript("OnLeave", function(control)
        if nativeLeave then nativeLeave(control) end
        HideTooltip()
    end)
    return button
end

-- ---------------------------------------------------------------------------
-- Host bookkeeping
-- ---------------------------------------------------------------------------

local LayoutHost

local function HostState(host)
    local state = hostStates[host]
    if state then return state end
    state = { host = host, handles = {} }
    hostStates[host] = state
    host:HookScript("OnShow", function() LayoutHost(host) end)
    host:HookScript("OnHide", function()
        state.side, state.placement = nil, nil
        for _, handle in ipairs(state.handles) do
            if handle.host == host then handle:OnHostHidden() end
        end
    end)
    -- Skins and resizes change the host's edges; anchors follow on their
    -- own, but the expansion side and height cap are re-evaluated.
    host:HookScript("OnSizeChanged", function()
        for _, handle in ipairs(state.handles) do
            if handle.host == host and handle.expanded and not handle.detached then handle:Layout() end
        end
    end)
    return state
end

-- Button placement per host session (user report 2026-12-02): "above" puts
-- the button stack on top of the host, right-aligned to its top-right corner
-- (over the native close button area), so hosts that widen sideways or
-- service windows reskinned by other addons never push it off screen.  When
-- the host top is within button size + safety of the screen top, the stack
-- falls back to the outside-right/left edge ("side").
local function HostPlacement(state, host)
    if state.placement then return state.placement end
    local top = HostEdge(host, "GetTop") or ScreenHeight()
    state.placement = (ScreenHeight() - top >= G.buttonSize + G.safety) and "above" or "side"
    return state.placement
end

-- Horizontal room the panel needs on one side of the host.  Above the host
-- the buttons take no side room; on the side the panel sits outside them.
local function SideNeed(placement, width)
    if placement == "above" then return G.hostGap + width + G.safety end
    return G.hostGap + G.buttonSize + G.panelGap + width + G.safety
end

local function HostSide(state, host, handles)
    -- One side per host session for every panel (and, in the side
    -- placement, the button stack): right when it fits inside the safe area,
    -- otherwise left.  Chosen when the host shows and kept while it stays
    -- shown.
    if state.side then return state.side end
    local width = G.minWidth
    for _, handle in ipairs(handles) do width = math.max(width, handle:GetWidth()) end
    local right, left = HostEdge(host, "GetRight") or 0, HostEdge(host, "GetLeft") or 0
    local need = SideNeed(HostPlacement(state, host), width)
    local spaceRight, spaceLeft = ScreenWidth() - right, left
    if spaceRight >= need then state.side = "right"
    elseif spaceLeft >= need then state.side = "left"
    else state.side = spaceRight >= spaceLeft and "right" or "left" end
    return state.side
end

LayoutHost = function(host)
    local state = hostStates[host]
    if not state then return end
    local usable = HostUsable(host)
    if not usable then state.side, state.placement = nil, nil end
    local shown = {}
    for _, handle in ipairs(state.handles) do
        local available = false
        if usable and handle.enabled then
            local ok, result = pcall(handle.spec.isAvailable or function() return true end, handle, host)
            if ok then available = result ~= false else ReportError(handle, result) end
        end
        if available then
            -- A panel that outlived a previous host session re-attaches here.
            if handle.detached then handle:EndDetached() end
            handle.host = host
            shown[#shown + 1] = handle
        elseif handle.host == host then
            handle.button:Hide()
            if handle.expanded and not handle.detached then handle.panel:Hide() end
        end
    end
    table.sort(shown, SortHandles)
    local side = #shown > 0 and HostSide(state, host, shown) or nil
    local above = #shown > 0 and HostPlacement(state, host) == "above"
    local previous
    for _, handle in ipairs(shown) do
        local button = handle.button
        handle.side = side
        button:ClearAllPoints()
        if above and previous then
            -- Above the host the stack extends leftwards.
            button:SetPoint("BOTTOMRIGHT", previous, "BOTTOMLEFT", -G.buttonGap, 0)
        elseif above then
            button:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", 0, G.hostGap)
        elseif previous then
            button:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -G.buttonGap)
        elseif side == "left" then
            button:SetPoint("TOPRIGHT", host, "TOPLEFT", -G.hostGap, 0)
        else
            button:SetPoint("TOPLEFT", host, "TOPRIGHT", G.hostGap, 0)
        end
        button:SetFrameStrata(host:GetFrameStrata() or "MEDIUM")
        button:SetFrameLevel((host:GetFrameLevel() or 0) + 10)
        button:Show()
        previous = button
    end
    for _, handle in ipairs(shown) do
        if handle.wantExpanded and not handle.expanded then
            handle:Expand()
        elseif handle.expanded then
            handle:Layout()
        end
    end
end

local function TryResolveHosts(handle)
    local missing = false
    for index, host in ipairs(handle.hostRefs) do
        if type(host) == "string" then
            local frame = _G[host]
            if type(frame) == "table" and type(frame.HookScript) == "function" then
                handle.hostRefs[index] = frame
                local state = HostState(frame)
                state.handles[#state.handles + 1] = handle
                if frame:IsShown() then LayoutHost(frame) end
            else
                missing = true
            end
        end
    end
    return missing
end

-- Some hosts are created by load-on-demand Blizzard addons.  Retry on each
-- ADDON_LOADED until every registered host name resolves, then go quiet.
local resolver = CreateFrame("Frame")
local function ResolvePending()
    local missing = false
    for _, handle in ipairs(handleOrder) do
        if TryResolveHosts(handle) then missing = true end
    end
    if not missing then resolver:UnregisterAllEvents() end
end
resolver:SetScript("OnEvent", ResolvePending)

-- ---------------------------------------------------------------------------
-- Handle
-- ---------------------------------------------------------------------------

local Handle = {}
Handle.__index = Handle

function Handle:IsExpanded() return self.expanded == true end
function Handle:IsDetached() return self.detached == true end
function Handle:GetHost() return self.host end
function Handle:GetContent() return self.panel.content end
function Handle:GetPanel() return self.panel end

function Handle:SetEnabled(enabled)
    self.enabled = enabled ~= false
    if not self.enabled then
        self.button:Hide()
        if self.expanded then self.panel:Hide() end
    elseif self.host then
        LayoutHost(self.host)
    end
end

function Handle:Toggle()
    if self.expanded then self:Collapse() else self:Expand() end
end

function Handle:Expand()
    local host = self.host
    if not host or not HostUsable(host) or not self.button:IsShown() then return false end
    -- One expanded panel per host.
    local state = hostStates[host]
    for _, other in ipairs(state and state.handles or {}) do
        if other ~= self and other.host == host and other.expanded and not other.detached then other:Collapse() end
    end
    self.wantExpanded = true
    self.expanded = true
    self.side = nil
    self.button:SetState("selected")
    self.panel:Show()
    self:Layout()
    if self.spec.onExpand then pcall(self.spec.onExpand, self, host) end
    return true
end

function Handle:Collapse()
    self.wantExpanded = false
    if self.expanded then self.panel:Hide() end
end

-- The close button and business code end the panel for this host session
-- without changing the remembered expansion preference.
function Handle:Close()
    local keep = self.wantExpanded
    self.panel:Hide()
    self.wantExpanded = keep
end

function Handle:Refresh()
    -- Host re-check: a host may have hidden without our OnHide hook running
    -- (a replacement dialog that calls SetScript("OnHide", ...) drops every
    -- HookScript hook).  Business code calls Refresh from its own close
    -- events; a host that is no longer shown takes the normal host-hide path.
    local host = self.host
    if host and not self.detached and (self.button:IsShown() or self.expanded) and not host:IsShown() then
        if hostStates[host] then hostStates[host].side, hostStates[host].placement = nil, nil end
        self:OnHostHidden()
        return
    end
    if host and hostStates[host] then LayoutHost(host) end
    if self.expanded then self:Layout() end
end

-- Choose the expansion side once per expansion; never flip while open.
function Handle:ChooseSide(width)
    local host = self.host
    local right, left = HostEdge(host, "GetRight") or 0, HostEdge(host, "GetLeft") or 0
    local screen = ScreenWidth()
    local state = hostStates[host]
    local placement = state and HostPlacement(state, host) or "side"
    local needRight = SideNeed(placement, width)
    local needLeft = G.panelGap + width + G.safety
    local spaceRight, spaceLeft = screen - right, left
    if spaceRight >= needRight then return "right" end
    if spaceLeft >= needLeft then return "left" end
    return spaceRight >= spaceLeft and "right" or "left"
end

function Handle:GetWidth()
    local width = tonumber(Resolve(self.spec.width, self, self.host)) or G.defaultWidth
    return math.max(G.minWidth, math.min(G.maxWidth, math.floor(width + 0.5)))
end

function Handle:RenderContent(width)
    local content, panel = self.panel.content, self.panel
    content:SetWidth(width)
    local ok, height = pcall(self.spec.render, self, content, width, self.host)
    if not ok then
        ReportError(self, height)
        height = 0
    end
    height = math.max(0, tonumber(height) or 0)
    if height <= 0 then
        local text = Resolve(self.spec.emptyText, self, self.host) or Core:Text("CORE.ATTACHED_PANEL_EMPTY")
        panel.empty:SetText(text)
        panel.empty:Show()
        height = math.max(Theme.Size.standard, math.ceil(panel.empty:GetStringHeight() or 0))
    else
        panel.empty:Hide()
    end
    return height
end

function Handle:Layout()
    if not self.expanded then return end
    local panel, host = self.panel, self.host
    local width = self:GetWidth()
    if not self.detached then
        if not HostUsable(host) then panel:Hide(); return end
        -- Buttons above the host: the panel sits directly beside the host.
        -- Side placement (no room above): same side as the button stack,
        -- outside the buttons.
        local state = hostStates[host]
        self.side = (state and state.side) or self.side or self:ChooseSide(width)
        panel:ClearAllPoints()
        local above = state and HostPlacement(state, host) == "above"
        local offset = above and G.hostGap or (G.hostGap + G.buttonSize + G.panelGap)
        if self.side == "right" then
            panel:SetPoint("TOPLEFT", host, "TOPRIGHT", offset, 0)
        else
            panel:SetPoint("TOPRIGHT", host, "TOPLEFT", -offset, 0)
        end
        panel:SetFrameStrata(host:GetFrameStrata() or "MEDIUM")
        panel:SetFrameLevel((host:GetFrameLevel() or 0) + 10)
    end
    local title = Resolve(self.spec.title, self, host)
    panel.title:SetText(title or self.addonName)

    local chrome = G.titleHeight + G.inset * 2
    local top = self.detached and (panel:GetTop() or ScreenHeight()) or (HostEdge(host, "GetTop") or ScreenHeight())
    local available = math.max(chrome + Theme.Size.standard, math.min(ScreenHeight() - G.safety * 2, top - G.safety))
    local viewport = width - G.inset * 2
    local height = self:RenderContent(viewport)
    if chrome + height > available then
        -- Overflow: the Core scrollbar takes its gutter once; render again at
        -- the narrower width so rows never sit under the track.
        height = self:RenderContent(viewport - Theme.Geometry.scrollbarGutter)
    end
    panel:SetWidth(width)
    panel:SetHeight(math.min(available, chrome + height))
    panel.content:SetHeight(height)
    panel.scroll:SetContentHeight(height)
end

function Handle:OnHostHidden()
    self.button:Hide()
    HideTooltip()
    if not self.expanded then return end
    if self.spec.keepOnHostHide then
        self:BeginDetached()
    else
        local keep = self.wantExpanded
        self.panel:Hide()
        self.wantExpanded = keep
    end
end

function Handle:BeginDetached()
    local panel = self.panel
    local left, top = panel:GetLeft(), panel:GetTop()
    if not (left and top) then
        local keep = self.wantExpanded
        panel:Hide(); self.wantExpanded = keep
        return
    end
    self.detached = true
    panel:ClearAllPoints()
    local width, height = panel:GetWidth() or 0, panel:GetHeight() or 0
    left = math.max(G.safety, math.min(left, ScreenWidth() - width - G.safety))
    top = math.min(ScreenHeight() - G.safety, math.max(top, height + G.safety))
    panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    if UISpecialFrames then
        local registered = false
        for _, name in ipairs(UISpecialFrames) do if name == panel.frameName then registered = true; break end end
        if not registered then tinsert(UISpecialFrames, panel.frameName) end
    end
    if self.spec.onDetach then pcall(self.spec.onDetach, self) end
end

function Handle:EndDetached()
    self.detached = false
    self.side = nil
    if UISpecialFrames then
        for index = #UISpecialFrames, 1, -1 do
            if UISpecialFrames[index] == self.panel.frameName then table.remove(UISpecialFrames, index) end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Public registration
-- ---------------------------------------------------------------------------

-- spec fields:
--   addonName (string, required)  ordering key for stacked buttons
--   hosts (array, required)        global frame names or frames
--   render(handle, content, width, host) -> contentHeight  (required)
--   icon, title, tooltipTitle, tooltipText, emptyText, width (value or function)
--   isAvailable(handle, host) -> boolean; keepOnHostHide (boolean)
--   onExpand(handle, host), onCollapse(handle), onDetach(handle)
function Attached:Register(id, spec)
    if type(id) ~= "string" or id == "" then error("YiboCore.AttachedPanel:Register requires a non-empty id.") end
    if handles[id] then return handles[id] end
    if type(spec) ~= "table" or type(spec.addonName) ~= "string" or type(spec.render) ~= "function"
        or type(spec.hosts) ~= "table" or #spec.hosts == 0 then
        error("YiboCore.AttachedPanel:Register requires addonName, hosts and render.")
    end
    local handle = setmetatable({ id = id, addonName = spec.addonName, spec = spec, enabled = true, hostRefs = {} }, Handle)
    for index, host in ipairs(spec.hosts) do handle.hostRefs[index] = host end
    handle.panel = CreatePanel(handle)
    handle.button = CreateEntryButton(handle)
    handles[id] = handle
    handleOrder[#handleOrder + 1] = handle
    for index, host in ipairs(handle.hostRefs) do
        if type(host) == "table" then
            local state = HostState(host)
            state.handles[#state.handles + 1] = handle
            handle.hostRefs[index] = host
        end
    end
    if TryResolveHosts(handle) then
        resolver:RegisterEvent("ADDON_LOADED")
        resolver:RegisterEvent("PLAYER_LOGIN")
    end
    for _, host in ipairs(handle.hostRefs) do
        if type(host) == "table" and host:IsShown() then LayoutHost(host) end
    end
    return handle
end

function Attached:Get(id) return handles[id] end

Core.Capabilities:Register("attached-panel", 1)
