-- Hub feed (redo plan §5.1, §5.2, §8.3): `display.feeds` v1 provider
-- "YiboTaskHub:hub". Core owns the feed frame (placement, appearance,
-- collapse, badge, flash); this module only maps the Opportunities snapshot
-- to FeedRows and answers clicks.
--   Describe  -> title, icon, defaultAnchor RIGHT
--   GetRows   -> sections here / current / others (others: one row per
--                character), priority -> tone, priority 1 -> attention
--   Activate  -> LeftButton default action (map pin, else open source),
--                RightButton context menu (snooze / ignore / zone / interest /
--                open source), "__more" opens the hub panel
-- On the first registration the feed frame starts collapsed (quiet default,
-- §8.3) through the public Core.FloatingFrames:Collapse.
local Addon = _G.YiboTaskHub
local HubFeed = {
    PROVIDER_ID = "YiboTaskHub:hub",
    CONTRACT = "display.feeds",
    MORE_ROW_ID = "__more",
    ROW_ID_LENGTH = 64,
    DETAIL_LINES = 6,
    ICON = "Interface\\AddOns\\YiboTaskHub\\Media\\YiboTaskHubIcon-32",
    rows = {},
}
Addon.HubFeed = HubFeed

local TONES = { [1] = "warn", [3] = "muted" }
local GROUPS = { "here", "current" }

local function Core() return Addon.Core end
local function T(...) return Addon:T(...) end

---------------------------------------------------------------------------
-- Names and ids
---------------------------------------------------------------------------
function HubFeed.ShortName(characterID)
    local characters = Core().Characters
    local ok, character = pcall(characters.Get, characters, characterID, { identityOnly = true })
    local name = ok and type(character) == "table" and characters:DisplayName(character, { nameMode = "short", realmMode = "omit" })
    return type(name) == "string" and name ~= "" and name or tostring(characterID)
end

-- Core draws FeedRow forWhom / emphasis (floating-display:2, Core Mists
-- 1.28.0 / Forever 0.18.0 / Retail 0.15.0).
function HubFeed.RichRows()
    local core = Core()
    return core and type(core.HasCapability) == "function" and core:HasCapability("floating-display", 2) or false
end

local function StructuredTooltip()
    local feeds = Core().FloatingFeeds
    return HubFeed.RichRows() and feeds and feeds.STRUCTURED_TOOLTIP
end

function HubFeed.Names(ids)
    local names = {}
    for index, id in ipairs(ids or {}) do names[index] = HubFeed.ShortName(id) end
    return table.concat(names, T("HUB.NAME_SEPARATOR"))
end

-- djb2, enough to keep long opportunity ids stable within the 64-char limit.
local function Hash(text)
    local hash = 5381
    for index = 1, #text do hash = (hash * 33 + text:byte(index)) % 4294967296 end
    return string.format("%08x", hash)
end
function HubFeed.RowID(prefix, key)
    key = tostring(key or "")
    local id = prefix .. key
    if #id <= HubFeed.ROW_ID_LENGTH and not id:find("[|%c]") then return id end
    return prefix .. "#" .. Hash(key) .. ":" .. #key
end

local function Without(ids, excluded)
    local skip, result = {}, {}
    for _, id in ipairs(excluded or {}) do skip[id] = true end
    for _, id in ipairs(ids or {}) do if not skip[id] then result[#result + 1] = id end end
    return result
end

local function HasOther(ids, currentID)
    for _, id in ipairs(ids or {}) do if id ~= currentID then return true end end
    return false
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
function HubFeed:Detail(opportunity, routes, tooltip)
    local lines = {}
    local forOthers = Without(opportunity.forWhom, opportunity.who)
    if #forOthers > 0 then lines[#lines + 1] = T("HUB.DETAIL_FOR", HubFeed.Names(forOthers)) end
    local route
    if opportunity.needID and Addon.Needs then
        local need = Addon.Needs:Get(opportunity.needID)
        if need then lines[#lines + 1] = T("HUB.DETAIL_NEED", need.title) end
        route = routes and routes[opportunity.needID]
    end
    -- A need's row shows its suggested route (computed for this GetRows call
    -- only); the source's own detail lines fill what room is left.
    if route and #route.steps > 1 then
        for _, line in ipairs(Addon.Routes:DetailLines(route, opportunity.id, self.DETAIL_LINES - #lines)) do
            lines[#lines + 1] = line
        end
    end
    if tooltip then
        -- The structured heading already carries beneficiary IDs.
        for index = #forOthers > 0 and 2 or 1, #lines do tooltip[#tooltip + 1] = { text = lines[index] } end
    end
    for _, line in ipairs(opportunity.detail or {}) do
        if #lines >= self.DETAIL_LINES then break end
        lines[#lines + 1] = line
    end
    return lines
end

function HubFeed:OpportunityRow(opportunity, group, currentID, routes)
    local text = opportunity.title
    -- "Here" rows lead with the place, unless the source's title already
    -- names it (Crafting: "<vendor> 在卖 N 个未学配方"), so it never repeats.
    local label = group == "here" and opportunity.where and opportunity.where.label
    if type(label) == "string" and label ~= "" and not (type(text) == "string" and text:find(label, 1, true)) then
        text = T("HUB.WHERE_TITLE", label, text)
    end
    -- floating-display:2 Core draws "为 <names>" in class colour from
    -- `forWhom` and the place in the accent colour from `emphasis`; older
    -- Core gets the plain names in the text as before.
    local rich = HubFeed.RichRows()
    local forOthers = Without(opportunity.forWhom, opportunity.who)
    if #forOthers > 0 and not rich then text = text .. " " .. T("HUB.FOR", HubFeed.Names(forOthers)) end
    local row = { id = HubFeed.RowID("o:", opportunity.id), section = T("HUB.SECTION." .. group), text = text,
        tone = TONES[opportunity.priority], attention = opportunity.priority == 1, expiresAt = opportunity.expiresAt }
    if rich then
        if #forOthers > 0 then row.forWhom = forOthers end
        if type(label) == "string" and label ~= "" then row.emphasis = label end
    end
    if opportunity.feedTitle and StructuredTooltip() then
        row.text = opportunity.feedTitle
        row.tooltip = { { text = row.text, forWhom = row.forWhom } }
    end
    row.detail = self:Detail(opportunity, routes, row.tooltip)
    if row.tooltip then
        for _, line in ipairs(opportunity.feedDetail or {}) do row.tooltip[#row.tooltip + 1] = line end
    end
    if HasOther(opportunity.who, currentID) then row.who = opportunity.who end
    return row
end

-- Providers may supply a name-free summary and a separate sequence of
-- material and holder lines. Keep IDs intact until Core draws the tooltip.
local function OtherTitle(item, name)
    if item.feedSummary then return item.feedSummary end
    local title = item.title
    if name and title:sub(1, #name) == name then
        local rest = title:sub(#name + 1)
        if rest:match("^%s") or rest:match("^:") or rest:match("^：") then
            rest = rest:gsub("^：", ""):gsub("^:?%s*", "")
            if rest ~= "" then return rest end
        end
    end
    return title
end

-- Other characters: one summary row per character, in priority order.
function HubFeed:OtherRows(list)
    local byCharacter, order = {}, {}
    for _, opportunity in ipairs(list or {}) do
        local ids = #opportunity.who > 0 and opportunity.who or { "" }
        for _, id in ipairs(ids) do
            if not byCharacter[id] then byCharacter[id] = {}; order[#order + 1] = id end
            table.insert(byCharacter[id], opportunity)
        end
    end
    local rows, entries = {}, {}
    for _, characterID in ipairs(order) do
        local items = byCharacter[characterID]
        local first, attention, detail, tooltip = items[1], false, {}, {}
        local name = characterID ~= "" and HubFeed.ShortName(characterID)
        local summary = OtherTitle(first, name)
        for _, opportunity in ipairs(items) do
            if opportunity.priority == 1 then attention = true end
            local title = opportunity.feedTitle or OtherTitle(opportunity, name)
            if #detail < self.DETAIL_LINES then detail[#detail + 1] = title end
            tooltip[#tooltip + 1] = { text = title, forWhom = opportunity.feedTitle and Without(opportunity.forWhom, opportunity.who) }
            for _, line in ipairs(opportunity.feedDetail or {}) do tooltip[#tooltip + 1] = line end
        end
        local row = { id = HubFeed.RowID("c:", characterID ~= "" and characterID or "-"), section = T("HUB.SECTION.others"),
            text = #items == 1 and summary or T("HUB.OTHERS_ROW", summary, #items),
            tooltip = StructuredTooltip() and tooltip or nil,
            tone = TONES[first.priority], attention = attention, detail = detail }
        if characterID ~= "" then row.who = { characterID } end
        rows[#rows + 1] = row
        entries[row.id] = { characterID = characterID, opportunities = items }
    end
    return rows, entries
end

local function EmptySnapshot()
    return { groups = { here = {}, current = {}, others = {} }, overflowTotal = 0, attentionCount = 0, total = 0 }
end

function HubFeed:Snapshot()
    local O = Addon.Opportunities
    if not (O and O.started) then return EmptySnapshot() end
    return O:GetSnapshot()
end

-- BuildRows(snapshot, limit) -> { rows, total, attentionCount }; keeps the
-- row index used by Activate.
function HubFeed:BuildRows(snapshot, limit)
    snapshot = snapshot or EmptySnapshot()
    local all, index = {}, {}
    local currentID = Core().Characters:GetCurrentID()
    local routes
    for _, group in ipairs(GROUPS) do
        for _, opportunity in ipairs(snapshot.groups[group] or {}) do
            if opportunity.needID and not routes and Addon.Routes then routes = Addon.Routes:BuildAll() end
            local row = self:OpportunityRow(opportunity, group, currentID, routes)
            if not index[row.id] then
                all[#all + 1] = row
                index[row.id] = { opportunity = opportunity }
            end
        end
    end
    local others, entries = self:OtherRows(snapshot.groups.others)
    for _, row in ipairs(others) do all[#all + 1] = row; index[row.id] = entries[row.id] end
    self.rows = index
    local rows = {}
    limit = tonumber(limit)
    for position, row in ipairs(all) do
        if limit and position > limit then break end
        rows[#rows + 1] = row
    end
    return { rows = rows, total = #all + (snapshot.overflowTotal or 0), attentionCount = snapshot.attentionCount or 0 }
end

---------------------------------------------------------------------------
-- Contract methods
---------------------------------------------------------------------------
function HubFeed:Describe()
    return { title = T("HUB.TITLE"), icon = self.ICON, defaultAnchor = "RIGHT" }
end

function HubFeed:GetRows(request)
    return self:BuildRows(self:Snapshot(), type(request) == "table" and request.limit or nil)
end

function HubFeed:OpenPanel(tab)
    if Addon.HubPanel and Addon.HubPanel.Open then Addon.HubPanel:Open(tab or "now") end
    return { action = "panel" }
end

function HubFeed:OpenSource(opportunity)
    local result, err = Addon.Opportunities:Activate(opportunity.id, "openSource")
    if not result then
        Addon:Print(T("HUB.SOURCE_UNAVAILABLE"))
        return nil, err or "source-unavailable"
    end
    return { action = "openSource" }
end

function HubFeed:DefaultAction(opportunity)
    if opportunity.where and Addon.MapPin then
        local placed = Addon.MapPin:Place(opportunity.where, opportunity.title)
        if placed then return { action = "mapPin", result = placed } end
    end
    return self:OpenSource(opportunity)
end

function HubFeed:Activate(request)
    request = type(request) == "table" and request or {}
    local rowID, button = request.rowID, request.button or "LeftButton"
    if rowID == self.MORE_ROW_ID then return self:OpenPanel("now") end
    local entry = self.rows[rowID]
    if not entry then return nil, "unknown-row" end
    if not entry.opportunity then return self:OpenPanel("now") end
    if button == "RightButton" then
        self:OpenMenu(entry.opportunity)
        return { action = "menu" }
    end
    return self:DefaultAction(entry.opportunity)
end

---------------------------------------------------------------------------
-- Context menu (§5.2, §8.3)
---------------------------------------------------------------------------
local function CurrentMap()
    local last = Addon.Context and Addon.Context.last
    return last and type(last.uiMapID) == "number" and last.uiMapID or nil
end

local function MapName(uiMapID)
    if not (C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, uiMapID)
    return ok and type(info) == "table" and type(info.name) == "string" and info.name or nil
end

-- Menu model; each item: { id, label, header?, disabled?, run() }.
function HubFeed:GetMenuItems(opportunity)
    local Snooze, uiMapID = Addon.Snooze, CurrentMap()
    local zoneOK = opportunity.scope == "here" and uiMapID ~= nil
    return {
        { id = "snooze", label = T("MENU.SNOOZE"), header = true },
        { id = "snooze-session", label = T("MENU.SNOOZE_SESSION"), run = function() return Snooze:Snooze(opportunity, "session") end },
        { id = "snooze-1h", label = T("MENU.SNOOZE_HOUR"), run = function() return Snooze:Snooze(opportunity, "1h") end },
        { id = "snooze-tomorrow", label = T("MENU.SNOOZE_TOMORROW"), run = function() return Snooze:Snooze(opportunity, "tomorrow") end },
        { id = "ignore", label = T("MENU.IGNORE"), run = function() return Snooze:Ignore(opportunity) end },
        { id = "zone-skip", label = T("MENU.ZONE_SKIP"), disabled = not zoneOK, run = function() return Snooze:SkipZone(uiMapID) end },
        { id = "zone-block", label = T("MENU.ZONE_BLOCK"), disabled = not zoneOK,
            run = function() return Snooze:BlockZone(uiMapID, MapName(uiMapID)) end },
        { id = "interest-off", label = T("MENU.INTEREST_OFF"), run = function() return Snooze:DisableInterest(opportunity.interestID) end },
        { id = "open-source", label = T("MENU.OPEN_SOURCE"), run = function() return HubFeed:OpenSource(opportunity) end },
    }
end

function HubFeed:RunMenuItem(itemID)
    for _, item in ipairs(self.menuItems or {}) do
        if item.id == itemID then
            if item.header or item.disabled then return nil, "disabled" end
            if self.menu then self.menu:Hide() end
            return item.run()
        end
    end
    return nil, "unknown-item"
end

-- Mouse over a shown frame: the region method Frame:IsMouseOver() (never the
-- legacy global MouseIsOver, missing or broken on Forever, 2026-12-19).
local function IsOver(frame)
    local Theme = Core().UITheme
    if Theme and Theme.IsMouseInside then return Theme:IsMouseInside(frame) end
    if not (frame and frame.IsShown and frame:IsShown() and frame.IsMouseOver) then return false end
    local ok, over = pcall(frame.IsMouseOver, frame)
    return ok and over == true
end

-- Rows: Core's flat menu rows when available (Core 1.28.0 / 0.17.0 / 0.14.0
-- worktree), otherwise the older themed buttons.
local function NewRow(menu)
    local Theme = Core().UITheme
    local row = Theme.CreateMenuRow and Theme:CreateMenuRow(menu) or Theme:CreateButton(menu, 1, "", "secondary")
    -- A press starting on a row is inside the menu whatever the hit test says.
    row:HookScript("OnMouseDown", function() menu.yiboPressInside = true end)
    return row
end

function HubFeed:EnsureMenu()
    if self.menu then return self.menu end
    local Theme = Core().UITheme
    local menu = CreateFrame("Frame", "YiboTaskHubFeedMenu", UIParent, "BackdropTemplate")
    Theme:ApplyPixelBackdrop(menu)
    local panel, line = Theme.Colors.panel, Theme.Colors.line
    menu:SetBackdropColor(panel[1], panel[2], panel[3], 0.96); menu:SetBackdropBorderColor(unpack(line))
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:SetToplevel(true)
    menu.buttons, menu.headers = {}, {}
    menu:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "YiboTaskHubFeedMenu") end
    -- Close on a press outside the menu, checked one frame later so a press
    -- on a row is never closed on mouse DOWN before its OnClick (mouse UP).
    pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_DOWN")
    menu:SetScript("OnEvent", function(control)
        if not control:IsShown() then return end
        local serial = control.yiboMenuSerial
        if IsOver(control) then control.yiboPressInside = true end
        Addon:After(0, function()
            local inside = control.yiboPressInside == true
            control.yiboPressInside = nil
            if control.yiboMenuSerial ~= serial or not control:IsShown() then return end
            if not inside and not IsOver(control) then control:Hide() end
        end)
    end)
    self.menu = menu
    return menu
end

function HubFeed:OpenMenu(opportunity)
    local items = self:GetMenuItems(opportunity)
    self.menuItems, self.menuOpportunity = items, opportunity
    if not (CreateFrame and UIParent and Core().UITheme) then return items end
    local Theme = Core().UITheme
    local menu = self:EnsureMenu()
    menu.yiboMenuSerial, menu.yiboPressInside = (menu.yiboMenuSerial or 0) + 1, nil
    local metrics = Theme.MenuRow
    local inset = metrics and metrics.inset or Theme.Space.xxs
    local height = metrics and metrics.height or Theme.Size.standard
    local padding = metrics and metrics.padding or Theme.Space.md
    local width = 160
    for _, item in ipairs(items) do width = math.max(width, Theme:MeasureText(Theme.Font.body, item.label) + padding * 2) end
    for _, button in ipairs(menu.buttons) do button:Hide() end
    for _, header in ipairs(menu.headers) do header:Hide() end
    local y, buttons, headers = inset, 0, 0
    for _, item in ipairs(items) do
        if item.header then
            headers = headers + 1
            local header = menu.headers[headers] or Theme:CreateText(menu, Theme.Font.assist, Theme.Colors.muted, "LEFT")
            menu.headers[headers] = header
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", inset + padding, -y - 4)
            header:SetText(item.label)
            header:Show()
            y = y + Theme.Size.compact
        else
            buttons = buttons + 1
            local button = menu.buttons[buttons] or NewRow(menu)
            menu.buttons[buttons] = button
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", inset, -y)
            button:SetPoint("RIGHT", menu, "RIGHT", -inset, 0)
            button:SetHeight(height)
            button:SetText(item.label)
            button:SetEnabled(not item.disabled)
            button:SetState(item.disabled and "disabled" or "default")
            button.itemID = item.id
            button:SetScript("OnClick", function(control)
                if control.state == "disabled" then return end
                HubFeed:RunMenuItem(control.itemID)
            end)
            button:Show()
            y = y + height
        end
    end
    menu:SetSize(width + inset * 2, y + inset)
    menu:ClearAllPoints()
    local x, cursorY = 0, 0
    if GetCursorPosition then
        local scale = UIParent:GetEffectiveScale() or 1
        x, cursorY = GetCursorPosition()
        x, cursorY = (x or 0) / scale, (cursorY or 0) / scale
    end
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, cursorY)
    menu:Show()
    return items
end

---------------------------------------------------------------------------
-- Frame state through Core's public APIs
---------------------------------------------------------------------------
function HubFeed:GetFrameID()
    local feeds = Core().FloatingFeeds
    return feeds and feeds.FindFrame and feeds:FindFrame(self.PROVIDER_ID) or nil
end

-- Collapsed by default, once per TaskHub store, and only for a frame Core
-- created for this registration (a frame the player already had keeps its
-- state). Retried on the next change if Core has not created the frame yet.
function HubFeed:ApplyDefaultCollapse()
    local settings = Addon.db.settings
    if settings.hubFeedDefaulted then return false end
    local frameID = self:GetFrameID()
    if not frameID then return false end
    settings.hubFeedDefaulted = true
    if self.frameExisted then return false end
    local frames = Core().FloatingFrames
    if not (frames and frames.Collapse) then return false end
    return frames:Collapse(frameID) == true
end

function HubFeed:Expand()
    local frames, frameID = Core().FloatingFrames, self:GetFrameID()
    if not (frames and frameID and frames.Expand) then return false end
    if frames.IsCollapsed and not frames:IsCollapsed(frameID) then return false end
    return frames:Expand(frameID) == true
end

function HubFeed:Changed()
    if not self.ref then return end
    self:ApplyDefaultCollapse()
    Core().Contracts:NotifyChanged(Addon.NAME, self.ref, {})
end

function HubFeed:Start()
    if self.ref then return true end
    local core = Core()
    self.frameExisted = self:GetFrameID() ~= nil
    self.definition = self.definition or { name = self.CONTRACT, kind = "provider", providerID = self.PROVIDER_ID,
        version = { major = 1, minor = 0 }, methods = {
            Describe = function() return HubFeed:Describe() end,
            GetRows = function(request) return HubFeed:GetRows(request) end,
            Activate = function(request) return HubFeed:Activate(request) end,
        } }
    local ref, err = core.Contracts:Register(Addon.NAME, self.definition)
    if not ref then return nil, err end
    self.ref = ref
    self:ApplyDefaultCollapse()
    self.token = self.token or Addon.Opportunities:Subscribe(function() HubFeed:Changed() end)
    return true
end
