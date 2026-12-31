local _, Addon = ...

-- Account page shell: one Core account-view page with four business tabs
-- (总览 / 收藏 / 职业 / 记录). Tab modules register here and draw into one
-- shared vertical scroll body; Core owns the window, navigation, scope bar
-- and entry. Pages only read the data layer (Docs/数据层接口.md); WoW data
-- APIs and target-specific UI globals stay behind the Collection adapter.
-- Unknown is never drawn as 0: readers that return nil / ready = false are
-- shown as 「未知」 or 「正在统计」.
local Pages = { tabs = {}, activeTab = "overview" }
Addon.Pages = Pages

Pages.PAGE_ID = "transmog"
Pages.ENTRY_ID = "ytm"
Pages.ICON = "Interface\\AddOns\\YiboTransmog\\Media\\YiboTransmogIcon"
Pages.TAB_ORDER = { "overview", "collection", "characters", "journal" }
-- Addon-private chart domain (the shared transmog-source domain is Core's).
Pages.ARMOR_DOMAIN = "YiboTransmog.armor"
Pages.ARMOR_SLOTS = { cloth = "c1", leather = "c2", mail = "c3", plate = "c4", common = "c5", other = "other",
    unknown = "unknown" }

function Pages:Theme() return Addon.Core.UITheme end

function Pages.RGB(color) return color[1], color[2], color[3], color[4] or 1 end

function Pages:RegisterTab(id, module)
    module.id = id
    self.tabs[id] = module
end

-- Formatting ------------------------------------------------------------------

function Pages:Unknown() return Addon:T("COMMON.UNKNOWN") end

-- Number or the unknown text (never 0 for nil).
function Pages:Count(value)
    if type(value) ~= "number" then return self:Unknown() end
    return tostring(value)
end

-- "MM-DD", "MM-DD HH:MM" or "HH:MM" in the local calendar; unknown when the
-- calendar helper cannot read the stamp.
function Pages:FormatDate(stamp, mode)
    local t = type(stamp) == "number" and Addon.Collection:DateTable(stamp) or nil
    if not t then return self:Unknown() end
    if mode == "time" then return string.format("%02d:%02d", t.hour, t.min) end
    if mode == "datetime" then return string.format("%02d-%02d %02d:%02d", t.month, t.day, t.hour, t.min) end
    return string.format("%02d-%02d", t.month, t.day)
end

function Pages:Weekday(stamp)
    local t = type(stamp) == "number" and Addon.Collection:DateTable(stamp) or nil
    return t and Addon:T("WEEKDAY." .. t.wday) or ""
end

function Pages:SourceLabel(sourceType)
    if type(sourceType) ~= "number" or sourceType == 0 then return Addon:T("SOURCE.UNKNOWN") end
    return Addon:T(Addon.Catalog:GetSourceTypeLabelKey(sourceType))
end

-- Item name for a visible row: { text, r, g, b, state = "loaded"|"loading"|"failed" }.
-- Loads on demand; ITEM_DATA_LOADED triggers the page refresh.
function Pages:ItemName(itemID)
    local theme = self:Theme()
    local display = itemID and Addon.Collection:GetItemDisplay(itemID)
    if not display or display.failed then
        local r, g, b = self.RGB(theme.Colors.muted)
        return { text = Addon:T("COMMON.UNKNOWN_ITEM"), r = r, g = g, b = b, state = "failed" }
    end
    if not display.loaded then
        local r, g, b = self.RGB(theme.Colors.muted)
        return { text = Addon:T("COMMON.LOADING"), r = r, g = g, b = b, state = "loading" }
    end
    local r, g, b = Addon.Collection:GetQualityColor(display.quality)
    if not r then r, g, b = self.RGB(theme.Colors.text) end
    return { text = display.name, r = r, g = g, b = b, state = "loaded" }
end

-- Core character label and class color (character-display-name:1). Row
-- labels and filter options use the short name (AGENTS.md: nameMode is always
-- explicit); the realm part stays with Core (omitted here, none on Forever).
Pages.NAME_OPTIONS = { nameMode = "short", realmMode = "omit" }
function Pages:CharacterLabel(characterID)
    local characters = Addon.Core.Characters
    local record = type(characterID) == "string" and characters:Get(characterID) or nil
    local text = characters:DisplayName(record or (characterID and { id = characterID }) or nil, self.NAME_OPTIONS)
    local r, g, b = characters:GetDisplayColor(record)
    return text, r, g, b, record
end

-- Index state line for blocks that cannot draw yet.
function Pages:IndexStateText()
    local status = Addon.Index:GetStatus()
    if status.state == "building" then
        return Addon:T("COMMON.COUNTING", status.done or 0, status.total or 0)
    elseif status.state == "unavailable" then
        return Addon:T("COMMON.UNAVAILABLE")
    end
    return Addon:T("COMMON.NOT_COUNTED")
end

-- Widgets ------------------------------------------------------------------

-- Simple region pool: Begin, Acquire as needed, Finish hides the rest.
function Pages:NewPool(create)
    return { items = {}, used = 0, create = create }
end

function Pages:Acquire(pool)
    pool.used = pool.used + 1
    local item = pool.items[pool.used]
    if not item then
        item = pool.create(pool.used)
        pool.items[pool.used] = item
    end
    item:Show()
    return item
end

function Pages:Finish(pool)
    for index = pool.used + 1, #pool.items do pool.items[index]:Hide() end
end

function Pages:Begin(pool) pool.used = 0 end

Pages.PANEL_PAD = 12
Pages.PANEL_HEADER = 34

-- Section panel: background, title and one muted note on the title line.
function Pages:CreatePanel(parent)
    local theme = self:Theme()
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    theme:ApplyPixelBackdrop(panel)
    panel:SetBackdropColor(self.RGB(theme.Colors.panel))
    panel:SetBackdropBorderColor(self.RGB(theme.Colors.lineSoft))
    panel.title = theme:CreateText(panel, theme.Font.section, theme.Colors.text)
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", self.PANEL_PAD, -self.PANEL_PAD + 2)
    panel.note = theme:CreateText(panel, theme.Font.meta, theme.Colors.muted)
    return panel
end

function Pages:PlacePanel(panel, x, y, width, height, title, note)
    local theme = self:Theme()
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", panel:GetParent(), "TOPLEFT", x, -y)
    panel:SetSize(width, height)
    panel.title:SetText(title or "")
    local titleWidth = theme:MeasureText(theme.Font.section, title or "")
    panel.title:SetSize(titleWidth + 2, 20)
    panel.note:ClearAllPoints()
    panel.note:SetPoint("TOPLEFT", panel, "TOPLEFT", self.PANEL_PAD + titleWidth + theme.Space.sm, -self.PANEL_PAD + 2)
    panel.note:SetSize(math.max(1, width - titleWidth - theme.Space.sm - self.PANEL_PAD * 2), 20)
    panel.note:SetText(note or "")
    panel:Show()
end

-- Positions a chart widget inside a panel (top-left anchor plus explicit
-- size: Core charts read their own frame size when drawing).
function Pages:PlaceChart(chart, parent, x, y, width, height)
    local frame = chart:GetFrame()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    frame:SetSize(math.max(1, width), math.max(1, height))
end

function Pages:CreateDropdown(parent, width, onChange)
    local dropdown = self:Theme():CreateDropdown(parent, width, {})
    dropdown:SetOnValueChanged(function(value) onChange(value) end)
    return dropdown
end

-- Page shell ---------------------------------------------------------------

function Pages:Notify()
    local core = Addon.Core
    if Addon.PAGE_ID and core and core.AccountView then core.AccountView:NotifyPageChanged(Addon.PAGE_ID) end
end

function Pages:SelectTab(id)
    if not self.tabs[id] then return end
    if self.activeTab ~= id then
        self.activeTab = id
        if self.instance then self.instance.scroll:SetVerticalScroll(0) end
    end
    self:Notify()
end

function Pages:GetView(instance, id)
    local view = instance.views[id]
    if view then return view end
    local frame = CreateFrame("Frame", nil, instance.body)
    frame:SetPoint("TOPLEFT", instance.body, "TOPLEFT", 0, 0)
    view = { id = id, frame = frame, instance = instance }
    self.tabs[id].Create(view)
    instance.views[id] = view
    return view
end

local function CreatePage(instance)
    local theme = Pages:Theme()
    instance.views = {}
    local definitions = {}
    for _, id in ipairs(Pages.TAB_ORDER) do
        definitions[#definitions + 1] = { id = id, title = Addon:T(Pages.tabs[id].titleKey), width = 72 }
    end
    instance.tabBar = theme:CreateBusinessTabs(instance, definitions, function(id) Pages:SelectTab(id) end)
    instance.note = theme:CreateText(instance, theme.Font.assist, theme.Colors.muted, "RIGHT")
    instance.scroll = theme:CreateScrollFrame(instance)
    instance.body = CreateFrame("Frame", nil, instance.scroll)
    instance.body:SetSize(1, 1)
    instance.scroll:SetScrollChild(instance.body)
    Pages.instance = instance
end

-- 「全账号 · 统计于 12-10 13:52 · 口径」; the short form when it does not fit.
function Pages:ScopeNote(room)
    local theme = self:Theme()
    local now = Addon:Now()
    local stamp = now and self:FormatDate(now, "datetime") or self:Unknown()
    local full = Addon:T("PAGE.SCOPE_NOTE", stamp)
    if not room or theme:MeasureText(theme.Font.assist, full) <= room then return full end
    local short = Addon:T("PAGE.SCOPE_NOTE_SHORT", stamp)
    if theme:MeasureText(theme.Font.assist, short) <= room then return short end
    return ""
end

local function RefreshPage(instance, context)
    local theme = Pages:Theme()
    local inset = theme.Geometry.mainInset
    local width = math.max(1, (tonumber(context.surfaceAvailableWidth) or instance:GetWidth() or 1) - inset * 2)
    instance.tabBar:SetActive(Pages.activeTab)
    local tabsWidth = 0
    if instance.tabBar.FitBusinessTabs then
        tabsWidth = instance.tabBar:FitBusinessTabs(width)
    else
        for _, id in ipairs(Pages.TAB_ORDER) do tabsWidth = tabsWidth + instance.tabBar.buttons[id]:GetWidth() end
    end
    local room = width - tabsWidth - theme.Space.sm
    instance.note:ClearAllPoints()
    instance.note:SetPoint("TOPRIGHT", instance, "TOPRIGHT", -inset, -inset)
    instance.note:SetSize(math.max(1, room), theme.Size.action)
    instance.note:SetText(Pages:ScopeNote(room))
    local top = inset + theme.Size.action + theme.Space.sm
    instance.scroll:ClearAllPoints()
    instance.scroll:SetPoint("TOPLEFT", instance, "TOPLEFT", inset, -top)
    instance.scroll:SetPoint("BOTTOMRIGHT", instance, "BOTTOMRIGHT", -inset, inset)
    -- The scrollbar takes the gutter only on overflow; content never sits under it.
    local bodyWidth = math.max(1, width - theme.Geometry.scrollbarGutter)
    local active = Pages.activeTab
    local view = Pages:GetView(instance, active)
    for id, other in pairs(instance.views) do other.frame:SetShown(id == active) end
    local height = Pages.tabs[active].Refresh(view, context, bodyWidth) or 1
    view.frame:SetSize(bodyWidth, height)
    instance.body:SetSize(bodyWidth, height)
    instance.scroll:SetContentHeight(height)
    Pages.lastRefresh = { tab = active, revision = Addon:GetRevision(), width = bodyWidth, height = height }
end

local function RegisterChartCategories(theme)
    for key, slot in pairs(Pages.ARMOR_SLOTS) do theme:RegisterChartCategory(Pages.ARMOR_DOMAIN, key, slot) end
end

-- Single registration, re-entrant: a failed entry registration is retried by
-- the next Initialize without registering the page twice.
function Pages:Register()
    local core = Addon.Core
    if not self.pageRegistered then
        RegisterChartCategories(core.UITheme)
        local page, err = core.AccountView:RegisterPage(Addon.NAME, {
            id = self.PAGE_ID, title = Addon:T("TITLE"), icon = self.ICON,
            defaultEnabled = true, previewEnabled = false,
            settings = { title = Addon:T("TITLE"),
                CreateSettingsPanel = function(parent, context) return Addon.Settings:CreatePanel(parent, context) end },
            ShowScopeBar = function() return false end,
            Create = CreatePage,
            Refresh = RefreshPage,
        })
        if not page then return nil, err end
        self.pageRegistered = true
        Addon.PAGE_ID = self.PAGE_ID
    end
    if not self.entryRegistered then
        local entry, err = core.Entry:RegisterBusinessEntry(Addon.NAME, {
            id = self.ENTRY_ID, brokerName = Addon.NAME, pageID = self.PAGE_ID,
            text = Addon:T("PAGE.ENTRY"), icon = self.ICON,
            defaultChannels = { minimap = false, broker = false, builtinBar = false },
        })
        if not entry then return nil, err end
        self.entryRegistered = true
    end
    return true
end

function Pages:Toggle()
    local core = Addon.Core
    if Addon.PAGE_ID and core then core.AccountView:Toggle(Addon.PAGE_ID) end
end

-- DATA_CHANGED already notifies Core (Namespace FlushChanged). Item names and
-- build progress arrive without a data revision, so they notify here.
Addon.Messages:Register(Addon.MESSAGE.ITEM_DATA_LOADED, Pages, function() Pages:Notify() end)
Addon.Messages:Register(Addon.MESSAGE.INDEX_PROGRESS, Pages, function() Pages:Notify() end)
