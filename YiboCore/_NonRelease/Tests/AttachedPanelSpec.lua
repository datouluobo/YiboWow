-- Offline contract for API 15 / attached-panel:1.  Run from the repository root:
--   lua YiboCore/_NonRelease/Tests/AttachedPanelSpec.lua
local checks = 0
local function Check(value, label) checks = checks + 1; assert(value, label) end

-- Minimal frame model with scripts, anchors and a resolved geometry for the
-- host.  Only what AttachedPanel / Theme rely on is modelled.
local Methods = {}
local RegionMT = { __index = function(_, key)
    if Methods[key] then return Methods[key] end
    if type(key) == "string" and key:match("^%u") then return function() end end
end }
local function NewRegion(kind, parent, name)
    local region = setmetatable({ kind = kind, parent = parent, points = {}, textures = {}, scripts = {}, hooks = {},
        shown = true, width = 0, height = 0, level = 1, strata = "MEDIUM", events = {} }, RegionMT)
    if name then _G[name] = region end
    return region
end
function Methods:CreateTexture() local t = NewRegion("Texture", self); self.textures[#self.textures + 1] = t; return t end
function Methods:CreateFontString() local f = NewRegion("FontString", self); f.text = ""; return f end
function Methods:SetText(text) self.text = text end
function Methods:GetText() return self.text end
function Methods:GetStringHeight() return 16 end
function Methods:GetStringWidth() return #(self.text or "") * 7 end
function Methods:SetSize(w, h) self.width, self.height = w, h end
function Methods:SetWidth(w) self.width = w end
function Methods:SetHeight(h) self.height = h end
function Methods:GetWidth() return self.width end
function Methods:GetHeight() return self.height end
function Methods:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Methods:ClearAllPoints() self.points = {} end
function Methods:GetNumPoints() return #self.points end
function Methods:GetPoint(i) return unpack(self.points[i]) end
function Methods:SetColorTexture(...) self.color = { ... } end
function Methods:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Methods:Show()
    if self.shown then return end
    self.shown = true
    if self.scripts.OnShow then self.scripts.OnShow(self) end
    for _, hook in ipairs(self.hooks.OnShow or {}) do hook(self) end
end
function Methods:Hide()
    if not self.shown then return end
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
    for _, hook in ipairs(self.hooks.OnHide or {}) do hook(self) end
end
function Methods:IsShown() return self.shown end
function Methods:IsVisible() return self.shown and (not self.parent or self.parent == UIParent or self.parent:IsVisible()) end
function Methods:SetScript(name, fn) self.scripts[name] = fn end
function Methods:GetScript(name) return self.scripts[name] end
function Methods:HookScript(name, fn) self.hooks[name] = self.hooks[name] or {}; table.insert(self.hooks[name], fn) end
function Methods:Fire(name, ...) if self.scripts[name] then self.scripts[name](self, ...) end
    for _, hook in ipairs(self.hooks[name] or {}) do hook(self, ...) end end
function Methods:GetFrameLevel() return self.level end
function Methods:SetFrameLevel(level) self.level = level end
function Methods:GetFrameStrata() return self.strata end
function Methods:SetFrameStrata(strata) self.strata = strata end
function Methods:GetEffectiveScale() return self.scale or 1 end
function Methods:GetParent() return self.parent end
function Methods:SetBackdrop(info) self.backdrop = info end
function Methods:SetBackdropColor(...) self.fill = { ... } end
function Methods:GetBackdropColor() return unpack(self.fill or { 1, 1, 1, 1 }) end
function Methods:SetBackdropBorderColor(...) self.border = { ... } end
function Methods:GetBackdropBorderColor() return unpack(self.border or { 1, 1, 1, 1 }) end
function Methods:SetTexture(path) self.texturePath = path end
function Methods:RegisterEvent(event) self.events[event] = true end
function Methods:UnregisterAllEvents() self.events = {} end
function Methods:GetVerticalScrollRange() return 0 end
function Methods:GetVerticalScroll() return 0 end
function Methods:SetScrollChild(child) self.child = child end
function Methods:SetMinMaxValues(a, b) self.min, self.max = a, b end
function Methods:SetValue(v) self.value = v end
function Methods:GetThumbTexture() return self.thumb or NewRegion("Texture", self) end
function Methods:SetThumbTexture(t) self.thumb = t end
-- Geometry: explicit edges for hosts; other frames resolve their first
-- anchor against the related region (enough for TOP*/BOTTOM* corners).
local function Resolve(self)
    local p = self.points[1]
    if not p then return nil, nil end
    local point, rel, relPoint, x, y = p[1], p[2], p[3] or p[1], p[4] or 0, p[5] or 0
    if type(rel) ~= "table" then return nil, nil end
    local rx = relPoint:find("RIGHT") and rel:GetRight() or rel:GetLeft()
    local ry = relPoint:find("BOTTOM") and rel:GetBottom() or rel:GetTop()
    if not (rx and ry) then return nil, nil end
    local left = point:find("RIGHT") and (rx + x - self.width) or (rx + x)
    local top = point:find("BOTTOM") and (ry + y + self.height) or (ry + y)
    return left, top
end
function Methods:GetLeft() if self.left then return self.left end; return (Resolve(self)) end
function Methods:GetRight() local l = self:GetLeft(); return l and l + self.width end
function Methods:GetTop() if self.top then return self.top end; local _, t = Resolve(self); return t end
function Methods:GetBottom() local t = self:GetTop(); return t and t - self.height end
local function Point(region, name)
    for _, point in ipairs(region.points) do if point[1] == name then return point end end
end

_G.UIParent = NewRegion("Frame", nil, "UIParent"); UIParent.width, UIParent.height = 1920, 1080
UIParent.left, UIParent.top = 0, 1080
local allFrames = {}
_G.CreateFrame = function(kind, name, parent)
    local frame = NewRegion(kind, parent or UIParent, name)
    allFrames[#allFrames + 1] = frame
    return frame
end
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.GetPhysicalScreenSize = function() return 1920, 1080 end
_G.C_Timer = { After = function(_, callback) callback() end }
_G.WOW_PROJECT_ID, _G.WOW_PROJECT_MISTS_CLASSIC = 19, 19
_G.UISpecialFrames = {}
_G.tinsert = table.insert
local tooltip = NewRegion("Frame", nil, "GameTooltip"); tooltip.shown = false
function tooltip:SetOwner(owner) self.owner = owner end
function tooltip:ClearLines() self.lines = {} end
function tooltip:AddLine(text) self.lines[#self.lines + 1] = text end
function tooltip:AddDoubleLine(a) self.lines[#self.lines + 1] = a end
function tooltip:GetOwner() return self.owner end
tooltip.YiboOpaqueBackground = false -- plain field, not a widget method

_G.YiboCore = {}
dofile("YiboCore/Bootstrap.lua")
local Core = _G.YiboCore
dofile("YiboCore/Mists/Target.lua")
dofile("YiboCore/Runtime/Capabilities.lua")
dofile("YiboCore/Runtime/Events.lua")
dofile("YiboCore/Runtime/Client.lua")
dofile("YiboCore/Common/ClientSurface.lua")
dofile("YiboCore/Mists/Surface.lua")
Core.Locale = { Bind = function(_, factory) return setmetatable({}, { __index = function(_, key) return factory()[key] end }) end }
Core.Text = function(_, key) return key end
local printed = {}
Core.Print = function(_, message) printed[#printed + 1] = message end
dofile("YiboCore/UI/Theme.lua")
dofile("YiboCore/UI/AttachedPanel.lua")
local Theme, Attached = Core.UITheme, Core.AttachedPanel
local G = Theme.Geometry.attached

-- Version and capability.
Check(Core:CheckAPIVersion(15) == true, "Core publishes API 15")
Check(Core:HasCapability("attached-panel", 1), "attached-panel:1 is registered")
Check(Core:HasCapability("pixel-line", 1), "pixel-line:1 is still registered")
Check(type(Attached.Register) == "function", "AttachedPanel:Register exists")

-- Registration validation.
Check(not pcall(Attached.Register, Attached, "", {}), "empty id is rejected")
Check(not pcall(Attached.Register, Attached, "x", { addonName = "A", hosts = {} }), "spec without hosts/render is rejected")

-- A visible host on the left half of the screen.
local host = NewRegion("Frame", UIParent, "GossipFrame")
host.left, host.top, host.width, host.height = 100, 900, 384, 512
host.level, host.strata = 5, "HIGH"

local renders, rows = 0, 3
local npc = Attached:Register("YiboNPCInteract.npc", {
    addonName = "YiboNPCInteract",
    hosts = { "GossipFrame", "QuestFrame" },
    icon = "Interface\\Icons\\INV_Misc_Note_01",
    title = function() return "NPC Name" end,
    tooltipText = "Quest rules for this NPC",
    emptyText = "No known quests",
    width = 320,
    keepOnHostHide = true,
    render = function(_, content, width)
        renders = renders + 1
        content.lastWidth = width
        return rows * Theme.Size.standard
    end,
})
Check(Attached:Get("YiboNPCInteract.npc") == npc, "handle is retrievable by id")
Check(Attached:Register("YiboNPCInteract.npc", { addonName = "X", hosts = { host }, render = function() end }) == npc,
    "repeated registration returns the existing handle")
Check(npc.button.shown, "button shows for an already visible host")
Check(npc.button.width == G.buttonSize and npc.button.height == G.buttonSize, "entry button is a compact square")
-- Intentionally changed 2026-12-02 (user report, merchant widened by a skin):
-- the button sits ABOVE the host, right-aligned to its top-right corner (was:
-- TOPLEFT to the host's TOPRIGHT, outside the right edge).
local p = Point(npc.button, "BOTTOMRIGHT")
Check(p and p[2] == host and p[3] == "TOPRIGHT" and p[4] == 0 and p[5] == G.hostGap, "button sits above the host's top-right corner")
Check(npc.button:GetBottom() == host.top + G.hostGap and npc.button:GetRight() == host.left + host.width,
    "button is outside the host, over its close button area")
Check(npc.button.strata == "HIGH" and npc.button.level > host.level, "button shares the host strata above its level")
Check(not npc.panel.shown and not npc:IsExpanded(), "panel starts collapsed")
Check(npc.button.icon.texturePath == "Interface\\Icons\\INV_Misc_Note_01", "business icon is applied")

-- Tooltip: title, business line and the Core toggle hint.
npc.button.scripts.OnEnter(npc.button)
Check(tooltip.shown and tooltip.owner == npc.button, "button hover shows the native tooltip")
Check(tooltip.lines[1] == "YiboNPCInteract" and tooltip.lines[3] == "CORE.ATTACHED_PANEL_TOGGLE", "tooltip lists name, usage and toggle hint")
npc.button.scripts.OnLeave(npc.button)
Check(not tooltip.shown, "leaving the button hides the tooltip")

-- Expand to the right when there is room.
npc.button.scripts.OnClick(npc.button)
Check(npc:IsExpanded() and npc.panel.shown, "clicking the button expands the panel")
Check(npc.button.state == "selected", "expanded button uses the selected state")
p = Point(npc.panel, "TOPLEFT")
-- Intentionally changed 2026-12-02: no button offset (was hostGap + buttonSize + panelGap).
Check(p and p[2] == host and p[3] == "TOPRIGHT" and p[4] == G.hostGap and p[5] == 0,
    "panel opens directly right of the host, top-aligned")
Check(npc.panel.width == 320, "declared width is used")
Check(npc.panel.height == G.titleHeight + G.inset * 2 + rows * Theme.Size.standard, "height follows the reported content")
Check(npc.panel.title.text == "NPC Name", "title comes from the business")
Check(npc.panel.content.lastWidth == 320 - G.inset * 2, "content renders inside the inset")
Check(not npc.panel.empty.shown, "empty state hidden when rows exist")

-- Clicking again collapses; the preference is remembered.
npc.button.scripts.OnClick(npc.button)
Check(not npc.panel.shown and npc.button.state == "default" and not npc.wantExpanded, "second click collapses")

-- Empty content shows the business empty text.
rows = 0
npc:Expand()
Check(npc.panel.empty.shown and npc.panel.empty.text == "No known quests", "empty state uses the business text")
Check(npc.panel.height == G.titleHeight + G.inset * 2 + Theme.Size.standard, "empty panel keeps one standard row of height")
rows = 3

-- Width clamps to the contract range.
npc.spec.width = 9999; npc:Layout()
Check(npc.panel.width == G.maxWidth, "width is clamped to the maximum")
npc.spec.width = 10; npc:Layout()
Check(npc.panel.width == G.minWidth, "width is clamped to the minimum")
npc.spec.width = 320; npc:Collapse()

-- Side is chosen per host session: a host near the right edge puts the
-- panel on its left (user test 2026-12-01, DialogueUI).  Intentionally
-- changed 2026-12-02: the button stays above the host's top-right corner
-- (was: button moved to the host's left edge, panel outside the button).
host:Hide()
host.left = 1920 - 384 - 40
host:Show()
npc:Expand()
p = Point(npc.button, "BOTTOMRIGHT")
Check(p and p[2] == host and p[3] == "TOPRIGHT", "button stays above the host when the panel goes left")
p = Point(npc.panel, "TOPRIGHT")
Check(p and p[2] == host and p[3] == "TOPLEFT" and p[4] == -G.hostGap and p[5] == 0,
    "panel opens directly left of the host")
host.left = 100; host:Fire("OnSizeChanged")
Check(Point(npc.panel, "TOPRIGHT") ~= nil and Point(npc.button, "BOTTOMRIGHT") ~= nil, "side does not flip while the host stays shown")
-- A host that widens sideways keeps the button on its (moved) corner.
host.width = 700; host:Fire("OnSizeChanged")
Check(npc.button:GetRight() == host.left + host.width and npc.button:GetBottom() == host.top + G.hostGap,
    "button follows a host widened to two columns")
host.width = 384; host:Fire("OnSizeChanged")
npc:Collapse()
host:Hide(); host:Show()
npc:Expand()
p = Point(npc.panel, "TOPLEFT")
Check(p and p[2] == host and p[3] == "TOPRIGHT", "a new host session re-evaluates the side (right again)")
npc:Collapse()

-- Overflow: tall content caps at the safe height and renders under the gutter.
rows = 100
npc:Expand()
local maxHeight = math.min(1080 - G.safety * 2, host.top - G.safety)
Check(npc.panel.height == maxHeight, "panel height is capped by the safe area")
Check(npc.panel.content.lastWidth == 320 - G.inset * 2 - Theme.Geometry.scrollbarGutter, "overflowing content reserves the scrollbar gutter")
rows = 3; npc:Layout()

-- Host hides with keepOnHostHide: the panel detaches and stays.
host:Hide()
Check(not npc.button.shown, "button hides with the host")
Check(npc.panel.shown and npc:IsDetached(), "panel is kept after the host closes")
p = Point(npc.panel, "TOPLEFT")
Check(p and p[2] == UIParent and p[3] == "BOTTOMLEFT", "detached panel is anchored to the screen")
local registered = false
for _, name in ipairs(UISpecialFrames) do if name == npc.panel.frameName then registered = true end end
Check(registered, "detached panel closes with Esc")
npc.panel.close.scripts.OnClick(npc.panel.close)
Check(not npc.panel.shown and not npc:IsDetached(), "× ends a detached panel")
registered = false
for _, name in ipairs(UISpecialFrames) do if name == npc.panel.frameName then registered = true end end
Check(not registered, "ended panel leaves the Esc list")
Check(npc.wantExpanded == true, "closing a detached panel keeps the expansion preference")

-- Next host session re-expands automatically.
host:Show()
Check(npc.button.shown and npc.panel.shown and not npc:IsDetached(), "preference re-expands beside the reopened host")
Check(Point(npc.panel, "TOPLEFT")[2] == host, "re-expanded panel is attached to the host again")

-- A detached panel re-attaches when the host reopens.
host:Hide(); Check(npc:IsDetached(), "detached again on host close")
host:Show()
Check(not npc:IsDetached() and Point(npc.panel, "TOPLEFT")[2] == host, "reopening the host re-attaches the kept panel")

-- × beside the host collapses (same as the button).
npc.panel.close.scripts.OnClick(npc.panel.close)
Check(not npc.panel.shown and not npc.wantExpanded, "× beside the host collapses")

-- Without keepOnHostHide the panel closes with the host but keeps preference.
npc.spec.keepOnHostHide = false
npc:Expand(); host:Hide()
Check(not npc.panel.shown and npc.wantExpanded, "panel closes with the host and remembers it was expanded")
host:Show(); Check(npc.panel.shown, "reopened host restores the expanded panel")
npc:Collapse()

-- Stacked buttons on one host, alphabetical; only one panel expanded.
local other = Attached:Register("YiboAltoBoss.test", {
    addonName = "YiboAltoBoss", hosts = { host }, render = function() return 30 end,
})
-- Intentionally changed 2026-12-02: above the host the stack extends
-- leftwards from the corner (was: downwards, TOPLEFT to BOTTOMLEFT).
p = Point(other.button, "BOTTOMRIGHT")
Check(p and p[2] == host and p[3] == "TOPRIGHT", "alphabetically first addon takes the corner slot")
p = Point(npc.button, "BOTTOMRIGHT")
Check(p and p[2] == other.button and p[3] == "BOTTOMLEFT" and p[4] == -G.buttonGap and p[5] == 0,
    "second button stacks leftwards with the Core gap")
Check(npc.button:GetRight() == other.button:GetLeft() - G.buttonGap and npc.button:GetBottom() == other.button:GetBottom(),
    "stacked buttons share one row above the host")
npc:Expand(); other:Expand()
Check(other.panel.shown and not npc.panel.shown, "expanding one panel collapses the other on the same host")
other:Collapse()

-- Availability gate, disabled handles and render errors fail closed.
other.spec.isAvailable = function() return false end
host:Hide(); host:Show()
Check(not other.button.shown, "unavailable handle hides its button")
p = Point(npc.button, "BOTTOMRIGHT")
Check(p and p[2] == host, "remaining button moves to the corner slot")
other.spec.isAvailable = function() error("boom") end
host:Hide(); host:Show()
Check(not other.button.shown and #printed == 1, "isAvailable errors hide the button and report once")
other.spec.isAvailable = nil
npc:SetEnabled(false)
Check(not npc.button.shown, "disabled handle hides its button")
npc:SetEnabled(true)
Check(npc.button.shown, "re-enabled handle shows again")
local broken = Attached:Register("YiboZ.broken", { addonName = "YiboZ", hosts = { host }, render = function() error("bad render") end })
Check(broken:Expand() and broken.panel.empty.shown, "render errors fall back to the empty state")
broken:Collapse()

-- Unusable hosts get no button and no error.
host:Hide(); host.width = 0; host:Show()
Check(not npc.button.shown and not other.button.shown, "zero-sized host shows no buttons")
host.width = 384; host:Hide(); host:Show()

-- Top-edge fallback (2026-12-02): a host whose top is within button size +
-- safety of the screen top keeps the previous outside-right/left placement.
local topHost = NewRegion("Frame", UIParent, "TopHost")
topHost.left, topHost.top, topHost.width, topHost.height = 100, 1080 - G.buttonSize - G.safety + 1, 384, 512
topHost.shown = false
local topA = Attached:Register("YiboA.top", { addonName = "YiboA", hosts = { topHost }, render = function() return 30 end })
local topB = Attached:Register("YiboB.top", { addonName = "YiboB", hosts = { topHost }, render = function() return 30 end })
topHost:Show()
p = Point(topA.button, "TOPLEFT")
Check(p and p[2] == topHost and p[3] == "TOPRIGHT" and p[4] == G.hostGap and p[5] == 0,
    "no room above: button falls back outside the host's right edge")
p = Point(topB.button, "TOPLEFT")
Check(p and p[2] == topA.button and p[3] == "BOTTOMLEFT" and p[5] == -G.buttonGap, "fallback stack extends downwards")
topA:Expand()
p = Point(topA.panel, "TOPLEFT")
Check(p and p[2] == topHost and p[3] == "TOPRIGHT" and p[4] == G.hostGap + G.buttonSize + G.panelGap,
    "fallback panel sits outside the button")
topA:Collapse()
topHost:Hide(); topHost.left = 1920 - 384 - 40; topHost:Show()
p = Point(topA.button, "TOPRIGHT")
Check(p and p[2] == topHost and p[3] == "TOPLEFT" and p[4] == -G.hostGap, "fallback near the right edge uses the left side")
topA:Expand()
p = Point(topA.panel, "TOPRIGHT")
Check(p and p[4] == -(G.hostGap + G.buttonSize + G.panelGap), "fallback left panel sits outside the button")
topA:Collapse()
-- Exactly enough room above: the stack goes above again on the next session.
topHost:Hide(); topHost.left = 100; topHost.top = 1080 - G.buttonSize - G.safety; topHost:Show()
p = Point(topA.button, "BOTTOMRIGHT")
Check(p and p[2] == topHost and p[3] == "TOPRIGHT", "button size + safety above the host is enough for the above placement")
topHost:Hide()
Check(not topA.button.shown and not topB.button.shown, "top-edge host hides its buttons")

-- Late hosts resolve on ADDON_LOADED.
local late = Attached:Register("YiboNPCInteract.quest", {
    addonName = "YiboNPCInteract", hosts = { "LateQuestFrame" }, render = function() return 30 end,
})
Check(late.hostRefs[1] == "LateQuestFrame", "missing host stays pending")
local lateHost = NewRegion("Frame", UIParent, "LateQuestFrame")
lateHost.left, lateHost.top, lateHost.width, lateHost.height = 200, 800, 300, 400
-- The first handle's second host also arrives late (hidden).
local questHost = NewRegion("Frame", UIParent, "QuestFrame")
questHost.shown = false
-- Fire the resolver frame's ADDON_LOADED handler.
local listening = 0
for _, frame in ipairs(allFrames) do
    if frame.events.ADDON_LOADED and frame.scripts.OnEvent then
        listening = listening + 1
        frame.scripts.OnEvent(frame, "ADDON_LOADED")
    end
end
Check(listening == 1, "exactly one resolver listens while a host is pending")
Check(late.hostRefs[1] == lateHost, "host resolves after ADDON_LOADED")
Check(late.button.shown, "late host that is already visible gets its button")
listening = 0
for _, frame in ipairs(allFrames) do if frame.events.ADDON_LOADED then listening = listening + 1 end end
Check(listening == 0, "resolver stops listening once every host resolved")

print("AttachedPanelSpec: " .. checks .. " checks passed")
