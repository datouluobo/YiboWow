-- Offline WoW / YiboCore mocks for YiboTransmog specs. Run specs from the
-- repository root: lua YiboTransmog/_NonRelease/Tests/<Spec>.lua
local M = {}

M.passed, M.failed = 0, 0
function M.check(condition, message)
    if condition then M.passed = M.passed + 1
    else M.failed = M.failed + 1; io.stderr:write("FAIL: " .. tostring(message) .. "\n") end
end
function M.equal(actual, expected, message)
    M.check(actual == expected, string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end
function M.finish(name)
    print(string.format("%s: %d passed, %d failed", name, M.passed, M.failed))
    if M.failed > 0 then os.exit(1) end
end

local function DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = DeepCopy(item) end
    return copy
end
M.DeepCopy = DeepCopy

-- World ------------------------------------------------------------------
-- world.categories[categoryID] = { { visualID, isHideVisual, sources = { sourceID, ... } }, ... }
-- world.sources[sourceID] = { visualID, itemID, categoryID, sourceType, quality }
-- world.owned[sourceID] = true | "conditional"; world.items[itemID] = { classID, subclassID, equipLoc, name, cached }
-- world.usable[visualID] = true when the current character can use it
function M.NewWorld()
    return { categories = {}, sources = {}, owned = {}, items = {}, usable = {}, calls = { has = 0 },
        secretSources = {}, failingSources = {} }
end

function M.AddAppearance(world, categoryID, visualID, sources, options)
    options = options or {}
    world.categories[categoryID] = world.categories[categoryID] or {}
    local ids = {}
    for _, source in ipairs(sources) do
        ids[#ids + 1] = source.id
        world.sources[source.id] = { visualID = visualID, itemID = source.itemID, categoryID = categoryID,
            sourceType = source.sourceType or 4, quality = source.quality or 2 }
        if source.itemID and not world.items[source.itemID] then
            world.items[source.itemID] = { classID = source.classID or (categoryID <= 11 and 4 or 2),
                subclassID = source.subclassID or 1, equipLoc = source.equipLoc or "INVTYPE_HEAD",
                name = source.name or ("Item " .. source.itemID), cached = source.cached ~= false }
        end
        if source.owned then world.owned[source.id] = source.owned end
    end
    table.insert(world.categories[categoryID], { visualID = visualID, isHideVisual = options.hide == true, sources = ids })
    if options.usable then world.usable[visualID] = true end
end

local function VisualOwned(world, visualID)
    for _, entry in pairs(world.categories) do
        for _, appearance in ipairs(entry) do
            if appearance.visualID == visualID then
                for _, id in ipairs(appearance.sources) do if world.owned[id] then return true end end
            end
        end
    end
    return false
end

local timers = {}
M.timers = timers
function M.RunTimers(limit)
    local count = 0
    while #timers > 0 and count < (limit or 10000) do
        local batch = {}
        for index, callback in ipairs(timers) do batch[index] = callback end
        for index = #timers, 1, -1 do timers[index] = nil end
        for _, callback in ipairs(batch) do callback(); count = count + 1 end
    end
    return count
end

-- Widget mock ------------------------------------------------------------------
-- One explicit method table for frames, textures, font strings and lines. There
-- is no catch-all: a page calling a WoW method the mock lacks fails with
-- "attempt to call a nil value" instead of passing silently.
local Region = {}
Region.__index = Region
local function Noop() end
for _, name in ipairs({ "SetDrawLayer", "SetJustifyH", "SetJustifyV", "SetWordWrap", "SetFont", "SetBackdrop",
    "SetFrameStrata", "SetToplevel", "EnableMouse", "EnableMouseWheel", "SetClipsChildren", "SetStartPoint",
    "SetEndPoint", "SetThickness", "SetTexture", "SetVertexColor", "SetAlpha", "RegisterForClicks", "SetMovable",
    "SetHitRectInsets", "SetIgnoreParentAlpha", "SetTexCoord", "SetMaxLines", "SetNonSpaceWrap" }) do
    Region[name] = Noop
end
function Region:GetFont() return "test-font" end
function Region:SetAtlas(atlas) self.atlas = atlas end
function Region:SetScript(name, handler) self.scripts[name] = handler end
function Region:GetScript(name) return self.scripts[name] end
function Region:HookScript(name, handler) self.scripts[name] = handler end
function Region:RegisterEvent(event)
    if M.badEvents and M.badEvents[event] then error("unknown event " .. event) end
    self.events[event] = true
end
function Region:UnregisterEvent(event) self.events[event] = nil end
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false end
function Region:SetShown(shown) self.shown = shown and true or false end
-- Effective visibility: hidden when any ancestor is hidden.
function Region:IsVisible()
    local region = self
    while region do
        if not region.shown then return false end
        region = region.parent
    end
    return true
end
function Region:IsShown() return self.shown end
function Region:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Region:ClearAllPoints() self.points = {} end
function Region:SetAllPoints(target) self.points = { { "ALL", target } } end
function Region:GetNumPoints() return #self.points end
function Region:SetSize(width, height)
    assert(type(width) == "number" and type(height) == "number", "SetSize needs numbers")
    self.width, self.height = width, height
end
function Region:SetWidth(width) assert(type(width) == "number", "SetWidth needs a number"); self.width = width end
function Region:SetHeight(height) assert(type(height) == "number", "SetHeight needs a number"); self.height = height end
function Region:GetWidth() return self.width or 0 end
function Region:GetHeight() return self.height or 0 end
function Region:GetSize() return self:GetWidth(), self:GetHeight() end
function Region:SetParent(parent) self.parent = parent end
function Region:GetParent() return self.parent end
function Region:SetFrameLevel(level) self.level = level end
function Region:GetFrameLevel() return self.level or 1 end
function Region:GetFrameStrata() return "DIALOG" end
function Region:GetName() return self.name end
function Region:SetText(text)
    assert(text == nil or type(text) == "string" or type(text) == "number", "SetText needs a string")
    self.text = text ~= nil and tostring(text) or ""
end
function Region:GetText() return self.text or "" end
function Region:GetStringWidth() return #(self.text or "") * 7 end
function Region:SetFormattedText(fmt, ...) self.text = string.format(fmt, ...) end
function Region:SetTextColor(r, g, b, a)
    assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetTextColor needs numbers")
    self.textColor = { r, g, b, a or 1 }
end
function Region:SetColorTexture(r, g, b, a)
    assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetColorTexture needs numbers")
    self.color = { r, g, b, a or 1 }
end
function Region:SetBackdropColor(r, g, b, a) self.backdropColor = { r, g, b, a } end
function Region:SetBackdropBorderColor(r, g, b, a) self.borderColor = { r, g, b, a } end
function Region:SetScrollChild(child) self.scrollChild = child; child.parent = self end
function Region:SetVerticalScroll(value) self.verticalScroll = value end
function Region:GetVerticalScroll() return self.verticalScroll or 0 end
function Region:Click() if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end
function Region:CreateTexture() return M.NewRegion("Texture", self) end
function Region:CreateFontString() return M.NewRegion("FontString", self) end
function Region:CreateLine() return M.NewRegion("Line", self) end

function M.NewRegion(kind, parent)
    local region = setmetatable({ kind = kind, parent = parent, scripts = {}, events = {}, points = {}, shown = true,
        children = {} }, Region)
    if parent and parent.children then parent.children[#parent.children + 1] = region end
    return region
end

function M.NewFrame(frameType, name, parent, template)
    local frame = M.NewRegion(frameType or "Frame", parent)
    frame.name, frame.template = name, template
    M.frames = M.frames or {}
    M.frames[#M.frames + 1] = frame
    return frame
end

-- Every font string under root (depth first) whose text is shown and visible.
function M.VisibleTexts(root, out)
    out = out or {}
    for _, child in ipairs(root.children or {}) do
        if child:IsVisible() then
            if child.kind == "FontString" and child.text and child.text ~= "" then out[#out + 1] = child.text end
            M.VisibleTexts(child, out)
        end
    end
    return out
end

-- Installs WoW globals for a world. Returns env helpers.
function M.InstallWoW(world, options)
    options = options or {}
    M.frames = {}
    for index = #timers, 1, -1 do timers[index] = nil end
    _G.SLASH_YIBOTRANSMOG1, _G.YiboTransmogForeverDB = nil, options.db
    _G.WOW_PROJECT_CAMELOT = 18
    _G.WOW_PROJECT_ID = options.projectID or 18
    _G.Enum = { TransmogCollectionType = { None = 0 } }
    for id = 1, 29 do _G.Enum.TransmogCollectionType["C" .. id] = id end
    M.now = options.now or 1765324800 -- 2025-12-10 00:00 UTC
    _G.GetServerTime = function() return M.now end
    _G.time = function(fields) return fields and os.time(fields) or M.now end
    _G.date = function(fmt, stamp) return os.date(fmt, stamp or M.now) end
    _G.IsLoggedIn = function() return options.loggedIn ~= false end
    _G.GetBuildInfo = function() return "1.60.1", "71346", "Dec 1 2026", 16001 end
    M.clock = 0
    _G.debugprofilestop = function() M.clock = M.clock + (M.clockStep or 0.001); return M.clock end
    _G.C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
    _G.issecretvalue = function(value) return type(value) == "table" and value.__secret == true end
    _G.SlashCmdList = _G.SlashCmdList or {}
    M.printed = {}
    _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) M.printed[#M.printed + 1] = text end }
    M.badEvents = options.badEvents
    _G.CreateFrame = function(frameType, name, parent, template) return M.NewFrame(frameType, name, parent, template) end
    _G.UIParent = _G.UIParent or M.NewRegion("Frame")
    _G.STANDARD_TEXT_FONT = "Fonts\\STANDARD.TTF"
    _G.ITEM_QUALITY_COLORS = {}
    for quality = 0, 7 do _G.ITEM_QUALITY_COLORS[quality] = { r = 0.5 + quality / 20, g = 0.5, b = 0.5 } end
    _G.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid", PALADIN = "Paladin", MAGE = "Mage", WARRIOR = "Warrior" }
    M.tooltip = { shown = false }
    _G.GameTooltip = {
        SetOwner = function(self, owner) self.owner = owner end,
        SetItemByID = function(self, itemID) self.itemID = itemID end,
        Show = function(self) M.tooltip.shown = true end,
        Hide = function(self) M.tooltip.shown = false end,
    }
    _G.C_TransmogCollection = {
        GetCategoryAppearances = function(categoryID)
            if world.failCategory == categoryID then error("boom") end
            local list = {}
            for _, appearance in ipairs(world.categories[categoryID] or {}) do
                local owned = VisualOwned(world, appearance.visualID)
                list[#list + 1] = { visualID = appearance.visualID, isHideVisual = appearance.isHideVisual,
                    isCollected = owned and world.usable[appearance.visualID] == true,
                    isUsable = world.usable[appearance.visualID] == true }
            end
            return list
        end,
        GetAllAppearanceSources = function(visualID)
            for _, entry in pairs(world.categories) do
                for _, appearance in ipairs(entry) do
                    if appearance.visualID == visualID then return DeepCopy(appearance.sources) end
                end
            end
            return {}
        end,
        PlayerHasTransmogItemModifiedAppearance = function(sourceID)
            world.calls.has = world.calls.has + 1
            if world.failingSources[sourceID] then error("unreadable") end
            if world.secretSources[sourceID] then return { __secret = true } end
            return world.owned[sourceID] ~= nil
        end,
        GetSourceInfo = function(sourceID)
            local source = world.sources[sourceID]
            if not source then return nil end
            return { sourceID = sourceID, visualID = source.visualID, itemID = source.itemID,
                categoryID = source.categoryID, sourceType = source.sourceType, quality = source.quality,
                name = world.items[source.itemID] and world.items[source.itemID].name }
        end,
        GetAppearanceInfoBySource = function(sourceID)
            local source = world.sources[sourceID]
            if not source then return nil end
            local owned = world.owned[sourceID]
            return { appearanceID = source.visualID, sourceIsCollected = owned ~= nil,
                sourceIsCollectedPermanent = owned == true, sourceIsCollectedConditional = owned == "conditional",
                appearanceIsCollected = VisualOwned(world, source.visualID) and world.usable[source.visualID] == true,
                appearanceIsUsable = world.usable[source.visualID] == true }
        end,
        GetItemInfo = function(itemRef)
            -- Item links resolve like their item ID (no modifiers in the mock).
            if type(itemRef) == "string" then itemRef = tonumber(itemRef:match("|Hitem:(%d+)")) end
            for sourceID, source in pairs(world.sources) do
                if source.itemID == itemRef then return source.visualID, sourceID end
            end
            return nil, nil
        end,
    }
    if options.missingApi then _G.C_TransmogCollection[options.missingApi] = nil end
    -- Client chat format strings (Retail enUS wording); options.noChatGlobals
    -- removes them, options.chatGlobals overrides them (e.g. the zhCN text).
    local chat = options.chatGlobals or {}
    _G.ERR_LEARN_TRANSMOG_S = chat.learn or "%s has been added to your appearance collection."
    _G.ERR_REVOKE_TRANSMOG_S = chat.revoke or "%s has been removed from your appearance collection."
    if options.noChatGlobals then _G.ERR_LEARN_TRANSMOG_S, _G.ERR_REVOKE_TRANSMOG_S = nil, nil end
    _G.C_Item = {
        GetItemInfoInstant = function(itemRef)
            local item = world.items[itemRef]
            if not item then return nil end
            return itemRef, "type", "sub", item.equipLoc, 0, item.classID, item.subclassID
        end,
        GetItemInfo = function(itemID)
            local item = world.items[itemID]
            if not item or not item.cached then return nil end
            return item.name, "link", item.quality or 2, 10, 1, "t", "s", 1, item.equipLoc, 12345
        end,
        IsItemDataCachedByID = function(itemID) local item = world.items[itemID]; return item ~= nil and item.cached end,
        RequestLoadItemDataByID = function(itemID) world.requested = world.requested or {}; world.requested[itemID] = true end,
    }
end

-- Core UI mock -----------------------------------------------------------------
-- Theme tokens and widget constructors shaped like YiboCore/UI/Theme.lua and
-- Input.lua (same signatures and returned control methods). The chart widgets
-- are the real YiboCore/UI/Charts.lua loaded against this theme.
local CHARTS_PATH = "YiboCore/UI/Charts.lua"

function M.InstallTheme(core)
    local Theme = {}
    local function RGB(r, g, b) return { r / 255, g / 255, b / 255, 1 } end
    local accent, warning = { 0.43, 0.85, 0.74 }, { 0.96, 0.70, 0.25 }
    local function Ramp(alpha) return { accent[1], accent[2], accent[3], alpha } end
    Theme.Colors = {
        bg = { 0.06, 0.07, 0.08, 1 }, nav = { 0.092, 0.104, 0.119, 1 }, panel = { 0.112, 0.126, 0.144, 1 },
        toolbar = { 0.176, 0.196, 0.216, 1 }, row = { 0.086, 0.098, 0.112, 0.98 }, alternate = { 0.119, 0.133, 0.149, 0.98 },
        line = { 0.36, 0.40, 0.43, 0.85 }, lineSoft = { 0.31, 0.35, 0.38, 0.54 }, matrixLine = { 0.27, 0.31, 0.34, 0.58 },
        text = { 0.90, 0.96, 0.97 }, muted = { 0.67, 0.72, 0.76 }, accent = accent, warning = warning,
        chart = {
            c1 = RGB(94, 200, 176), c2 = RGB(232, 170, 70), c3 = RGB(92, 150, 220), c4 = RGB(170, 130, 220),
            c5 = RGB(226, 118, 100), c6 = RGB(170, 200, 90), c7 = RGB(214, 120, 170), c8 = RGB(190, 170, 130),
            other = RGB(120, 130, 138), unknown = RGB(82, 90, 98),
            ramp1 = Ramp(0.20), ramp2 = Ramp(0.35), ramp3 = Ramp(0.50), ramp4 = Ramp(0.68), ramp5 = Ramp(0.85),
            up = { accent[1], accent[2], accent[3], 1 }, down = { warning[1], warning[2], warning[3], 1 },
        },
    }
    Theme.Space = { xxs = 4, xs = 8, sm = 12, md = 16, lg = 20, xl = 24 }
    Theme.Size = { compact = 26, standard = 30, action = 34, double = 46, title = 48 }
    Theme.Font = { title = 18, section = 16, body = 16, assist = 14, meta = 12 }
    Theme.Geometry = { mainInset = 6, scrollbarGutter = 16 }
    local function Color(color) return color[1], color[2], color[3], color[4] or 1 end

    function Theme:CreateText(parent, size, color, justify)
        local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetFont(STANDARD_TEXT_FONT, size or self.Font.body)
        text:SetJustifyH(justify or "LEFT")
        if color then text:SetTextColor(Color(color)) end
        return text
    end
    function Theme:MeasureText(size, value)
        assert(type(size) == "number", "MeasureText(size, value)")
        return math.ceil(#tostring(value or "") * size * 0.5)
    end
    function Theme:ApplyPixelBackdrop(frame) frame.pixelBackdrop = true end
    function Theme:GetDataRowColor(index)
        return tonumber(index) and index % 2 == 0 and self.Colors.alternate or self.Colors.row
    end
    function Theme:CreateButton(parent, width, label, kind)
        local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
        button:SetSize(width or 84, self.Size.standard)
        button.kind = kind or "default"
        if button.kind == "view" then button.viewMarker = button:CreateTexture() end
        button.label = self:CreateText(button, self.Font.body, self.Colors.text, "CENTER")
        button.label:SetAllPoints()
        button.label:SetText(label or "")
        button.SetText = function(control, text) control.label:SetText(text or "") end
        button.GetText = function(control) return control.label:GetText() end
        button.SetState = function(control, state)
            assert(state == "default" or state == "selected" or state == "disabled" or state == "hover", "button state " .. tostring(state))
            control.state = state
        end
        button:SetState("default")
        return button
    end
    function Theme:CreateDropdown(parent, width, options, kind)
        local dropdown = self:CreateButton(parent, width or 220, "", kind == "character" and "character" or "secondary")
        dropdown.options, dropdown.value = {}, nil
        function dropdown:SetOptions(nextOptions)
            assert(type(nextOptions) == "table", "SetOptions needs a list")
            for _, option in ipairs(nextOptions) do
                assert(option.value ~= nil and type(option.label) == "string", "dropdown option needs value and string label")
            end
            self.options = nextOptions
        end
        function dropdown:SetValue(value)
            self.value = value
            local label = ""
            for _, option in ipairs(self.options) do
                if option.value == value then label = option.label or tostring(value); break end
            end
            self:SetText(label)
        end
        function dropdown:SetOnValueChanged(callback) self.onValueChanged = callback end
        -- Spec helper: what a menu click does in Core.
        function dropdown:Choose(value)
            self:SetValue(value)
            if self.onValueChanged then self.onValueChanged(value) end
        end
        dropdown:SetOptions(options or {})
        return dropdown
    end
    function Theme:CreateInput(parent, options)
        options = options or {}
        local input = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
        input:SetSize(options.width or 240, self.Size[options.size or "standard"] or self.Size.standard)
        if options.height then input:SetHeight(options.height) end
        input.placeholder = self:CreateText(input, self.Font.assist, self.Colors.muted, "LEFT")
        input.placeholder:SetText(options.placeholder or "")
        function input:SetValue(value, notify)
            self:SetText(value or "")
            if notify ~= false and options.OnChanged then options.OnChanged(self:GetText(), false, self) end
        end
        -- Spec helper: user typing.
        function input:Type(value)
            self:SetText(value)
            if options.OnChanged then options.OnChanged(self:GetText(), true, self) end
        end
        return input
    end
    function Theme:CreateScrollFrame(parent)
        local scroll = CreateFrame("ScrollFrame", nil, parent)
        function scroll:SetContentHeight(height) self.contentHeight = math.max(0, tonumber(height) or 0) end
        return scroll
    end
    function Theme:CreateBusinessTabs(parent, definitions, onSelect)
        local tabs = CreateFrame("Frame", nil, parent)
        tabs:SetHeight(self.Size.action)
        tabs.buttons = {}
        local left = 0
        for _, definition in ipairs(definitions) do
            assert(type(definition.id) == "string" and type(definition.title) == "string", "tab needs id and title")
            local width = math.max(definition.width or 112, self:MeasureText(self.Font.body, definition.title) + self.Space.md * 2)
            local button = self:CreateButton(tabs, width, definition.title, "view")
            button:SetPoint("TOPLEFT", left, 0)
            local id = definition.id
            button:SetScript("OnClick", function() if onSelect then onSelect(id) end end)
            tabs.buttons[id] = button
            left = left + width
        end
        function tabs:SetActive(id)
            self.activeID = self.buttons[id] and id or nil
            for key, button in pairs(self.buttons) do button:SetState(key == id and "selected" or "default") end
        end
        return tabs
    end
    core.UITheme = Theme
    local previous = _G.YiboCore
    _G.YiboCore = core
    assert(loadfile(CHARTS_PATH))()
    _G.YiboCore = previous
    return Theme
end

-- AccountView / Entry with the real option validation (YiboCore/UI/AccountView.lua
-- RegisterPage, YiboCore/UI/Entry.lua RegisterBusinessEntry) and a spec-driven
-- page host: M.OpenPage creates the instance and calls Create / Refresh with a
-- Core-shaped context; NotifyPageChanged refreshes the visible page on the next
-- timer tick like Core does.
function M.InstallAccountView(core, options)
    local view = { _pages = {}, notified = {}, toggled = {}, width = options.pageWidth or 960 }
    core.AccountView = view
    function view:RegisterPage(addonName, definition)
        if type(addonName) ~= "string" or type(definition) ~= "table" then return nil, "invalid-page" end
        if type(definition.id) ~= "string" or definition.id == "" or type(definition.title) ~= "string" then return nil, "id-title" end
        if type(definition.Create) ~= "function" or type(definition.Refresh) ~= "function" then return nil, "create-refresh" end
        for _, key in ipairs({ "HasCharacterSnapshot", "ShowScopeBar", "GetEligibleCharacters" }) do
            if definition[key] ~= nil and type(definition[key]) ~= "function" then return nil, key end
        end
        if definition.scope ~= nil and not (type(definition.scope) == "table" and definition.scope.mode == "realms") then
            if type(definition.scope) ~= "table" or type(definition.scope.default) ~= "string" then return nil, "scope" end
        end
        if not core.registered[addonName] then return nil, "addon-not-registered" end
        if self._pages[definition.id] then return nil, "page-in-use" end
        if options.failPage then return nil, "page-refused" end
        local page = DeepCopy(definition)
        page.Create, page.Refresh = definition.Create, definition.Refresh
        page.HasCharacterSnapshot, page.ShowScopeBar = definition.HasCharacterSnapshot, definition.ShowScopeBar
        page.addonName = addonName
        self._pages[page.id] = page
        return page
    end
    function view:BuildContext(page)
        -- Like Core, snapshot admission only shapes the realm buttons; every
        -- directory character in scope reaches the page.
        local characters, admitted = {}, {}
        for _, id in ipairs(core.characterOrder) do
            local character = core.directory[id]
            characters[#characters + 1] = DeepCopy(character)
            if page.HasCharacterSnapshot then admitted[id] = page.HasCharacterSnapshot(DeepCopy(character)) == true end
        end
        page.admitted = admitted
        return { page = page, characters = characters, surfaceAvailableWidth = self.width, surfaceAvailableHeight = 600 }
    end
    function view:ShowPage(pageID)
        local page = assert(self._pages[pageID], "no page " .. tostring(pageID))
        self.activePageID = pageID
        local context = self:BuildContext(page)
        if not page.instance then
            page.instance = CreateFrame("Frame", nil, UIParent)
            page.instance:SetSize(self.width, 600)
            page.Create(page.instance, context)
        end
        page.Refresh(page.instance, context)
        page.refreshes = (page.refreshes or 0) + 1
        page.lastContext = context
        page.scopeBarShown = page.ShowScopeBar == nil or page.ShowScopeBar(context) ~= false
        return page
    end
    function view:NotifyPageChanged(pageID)
        self.notified[pageID] = (self.notified[pageID] or 0) + 1
        if self.activePageID ~= pageID or self.queued then return end
        self.queued = true
        C_Timer.After(0, function()
            self.queued = nil
            if self.activePageID == pageID then self:ShowPage(pageID) end
        end)
    end
    function view:Toggle(pageID)
        self.toggled[#self.toggled + 1] = pageID or false
        -- Core: closes only when called without a page ID; Toggle(pageID) shows that page.
        if self.activePageID and not pageID then self.activePageID = nil; return end
        self:ShowPage(pageID or self.activePageID)
    end
    core.Entry = { businessEntries = {} }
    function core.Entry:RegisterBusinessEntry(addonName, definition)
        if type(addonName) ~= "string" or type(definition) ~= "table" or type(definition.id) ~= "string"
            or definition.id == "" or type(definition.pageID) ~= "string" then return nil, "entry-shape" end
        if not core.registered[addonName] then return nil, "addon-not-registered" end
        if definition.brokerName ~= nil and (type(definition.brokerName) ~= "string" or definition.brokerName == "") then
            return nil, "broker-name"
        end
        if definition.defaultChannels ~= nil then
            if type(definition.defaultChannels) ~= "table" then return nil, "channels" end
            for key, value in pairs(definition.defaultChannels) do
                if (key ~= "broker" and key ~= "minimap" and key ~= "builtinBar") or type(value) ~= "boolean" then
                    return nil, "channels"
                end
            end
        end
        local page = view._pages[definition.pageID]
        if not page then return nil, "page-missing" end
        if page.addonName ~= addonName then return nil, "page-owner" end
        if options.failEntryOnce and not self.failedOnce then self.failedOnce = true; return nil, "entry-refused" end
        if self.businessEntries[definition.id] then return nil, "entry-in-use" end
        self.businessEntries[definition.id] = DeepCopy(definition)
        return self.businessEntries[definition.id]
    end
end

-- Opens a registered page the way Core's ShowPage does; returns the page record.
function M.OpenPage(core, pageID) return core.AccountView:ShowPage(pageID) end

-- Core mock ------------------------------------------------------------------
function M.InstallCore(options)
    options = options or {}
    local core = { API_VERSION = options.api or 15, registered = {}, owners = {}, listeners = {} }
    core.characterID = options.characterID or "Player-1-0001"
    core.character = { id = core.characterID, name = "Tester", class = options.class or "DRUID", level = options.level or 27 }
    function core:IsInitialized() return options.initialized ~= false end
    function core:CheckAPIVersion(version) return self.API_VERSION >= version, self.API_VERSION end
    local missing = options.missingCapability
    function core:HasCapability(name, version)
        if name == missing then return false end
        return true
    end
    function core:RegisterAddon(name, metadata)
        self.registered[name] = (self.registered[name] or 0) + 1
        return true
    end
    core.Defaults = { Copy = function(self, value) return DeepCopy(value) end }
    -- Character directory: the current character plus options.characters.
    core.directory = { [core.characterID] = core.character }
    core.characterOrder = { core.characterID }
    for _, character in ipairs(options.characters or {}) do
        core.directory[character.id] = DeepCopy(character)
        core.characterOrder[#core.characterOrder + 1] = character.id
    end
    core.Characters = {
        GetCurrentID = function() return core.characterID end,
        GetCurrent = function() return DeepCopy(core.character) end,
        Get = function(_, id) return core.directory[id] and DeepCopy(core.directory[id]) or nil end,
        -- Real Core contract: always a non-empty string, even for nil / malformed identities.
        DisplayName = function(_, identity)
            if type(identity) == "table" and type(identity.name) == "string" and identity.name ~= "" then return identity.name end
            return "Unknown character"
        end,
        GetDisplayColor = function(_, identity)
            local class = type(identity) == "table" and identity.class or nil
            if class == "DRUID" then return 1, 0.49, 0.04 elseif class == "PALADIN" then return 0.96, 0.55, 0.73 end
            return 0.90, 0.96, 0.97
        end,
    }
    function core:Text(key) return key end
    core.Capabilities = { Register = function() end }
    M.InstallTheme(core)
    M.InstallAccountView(core, options)
    core.CharacterCleanup = { RegisterOwner = function(_, name, owner)
        if core.owners[name] then return nil, "already" end
        core.owners[name] = owner; return true end }
    core.Events = {
        Register = function(_, event, owner, callback)
            core.listeners[event] = core.listeners[event] or {}
            core.listeners[event][owner] = callback
        end,
    }
    function core:Fire(event, ...)
        for owner, callback in pairs(self.listeners[event] or {}) do callback(owner, ...) end
    end
    core.Target = { Has = function(_, feature) return feature ~= "transmog" or options.noTransmog ~= true end }
    -- Real-shaped locale service (resource registration + fallback).
    local resources, missingKeys = {}, {}
    core.language = options.language or "zh"
    core.Locale = {
        GetLanguage = function() return core.language end,
        Register = function(_, owner, language, entries)
            resources[owner] = resources[owner] or {}
            resources[owner][language] = resources[owner][language] or {}
            for key, value in pairs(entries) do
                assert(resources[owner][language][key] == nil or resources[owner][language][key] == value, "conflict " .. key)
                resources[owner][language][key] = value
            end
        end,
        Get = function(_, owner, key, ...)
            local catalog = resources[owner] or {}
            local value = (catalog[core.language] or {})[key] or (catalog.zh or {})[key] or (catalog.en or {})[key]
            if not value then missingKeys[key] = true; return "[" .. owner .. ":" .. key .. "]" end
            if select("#", ...) == 0 then return value end
            return string.format(value, ...)
        end,
    }
    core.resources, core.missingKeys = resources, missingKeys
    if options.noLocale then core.Locale = nil end
    _G.YiboCore = core
    return core
end

-- Loads the Forever manifest file list in order into a fresh private table.
function M.ReadToc(path)
    local files, meta = {}, {}
    for line in io.lines(path) do
        line = line:gsub("\r", "")
        local key, value = line:match("^##%s*([^:]+):%s*(.*)$")
        if key then meta[key] = value
        elseif line:match("%S") then files[#files + 1] = line:gsub("\\", "/") end
    end
    return files, meta
end

function M.LoadAddon(root, toc)
    local files, meta = M.ReadToc(root .. "/" .. toc)
    local addon = {}
    for _, file in ipairs(files) do
        local chunk = assert(loadfile(root .. "/" .. file))
        chunk("YiboTransmog", addon)
    end
    return addon, files, meta
end

function M.FireEvent(event, ...)
    for _, frame in ipairs(M.frames or {}) do
        if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
end

-- Native item hyperlink as the client prints it.
function M.ItemLink(itemID, name)
    return "|cff1eff00|Hitem:" .. itemID .. "::::::::|h[" .. (name or ("Item " .. itemID)) .. "]|h|r"
end

-- Local-time stamp (specs compare against the same local calendar the
-- addon uses, so results do not depend on the machine's time zone).
function M.At(year, month, day, hour, minute)
    return os.time({ year = year, month = month, day = day, hour = hour or 12, min = minute or 0, sec = 0 })
end

-- Installs WoW + Core for a world and loads the Forever manifest.
function M.Boot(world, coreOptions, wowOptions)
    M.InstallWoW(world, wowOptions)
    local core = M.InstallCore(coreOptions)
    local addon = M.LoadAddon("YiboTransmog", "YiboTransmog_Forever.toc")
    return addon, core
end

-- Listens to every internal message; returns the log { [message] = { payload, ... } }.
function M.Listen(addon)
    local log = {}
    for _, message in pairs(addon.MESSAGE) do
        log[message] = {}
        addon.Messages:Register(message, log, function(_, payload) table.insert(log[message], payload) end)
    end
    return log
end

return M
