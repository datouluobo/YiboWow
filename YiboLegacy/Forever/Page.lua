local _, Addon = ...
-- Page controller. Layout follows the sibling Yibo account pages rather than
-- the concept image: a header line (business tabs, page summary, refresh), an
-- optional sub-category row (Core adaptive choice: tabs when wide, dropdown
-- when narrow), a toolbar (search, 待获点/全部, 仅看当前角色) and one table.
-- Characters appear only as Core character columns on pages that compare them.
-- Presenters live in Presenters.lua; drawing in Grid.lua.
local T = Addon.Text
local pageID = "legacy"
Addon.pageID = pageID
local TABS = { "challenges", "points", "rewards" }

local function Notify()
    Addon.core.AccountView:NotifyPageChanged(pageID)
end
Addon.NotifyPage = Notify

-- Reward item names / quality arrive asynchronously. Panels.ItemInfo records
-- the items it could not read yet; GET_ITEM_INFO_RECEIVED for one of them
-- schedules a single repaint (several items arriving together merge into it).
local ITEM_REPAINT_DELAY = 0.5
function Addon.WatchItemInfo()
    local watcher = Addon.itemWatcher
    if not watcher then
        watcher = CreateFrame("Frame")
        Addon.itemWatcher = watcher
        watcher:SetScript("OnEvent", function(self, _, itemID)
            local pending = Addon.Panels.pendingItems
            if not (pending and pending[itemID]) then return end
            pending[itemID] = nil
            if next(pending) == nil then self:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end
            if self.repaintQueued then return end
            self.repaintQueued = true
            local function Repaint()
                self.repaintQueued = nil
                Notify()
            end
            if C_Timer and C_Timer.After then C_Timer.After(ITEM_REPAINT_DELAY, Repaint) else Repaint() end
        end)
    end
    watcher:RegisterEvent("GET_ITEM_INFO_RECEIVED")
end

-- 仅看当前角色 applies to the pages that compare characters side by side:
-- 挑战·全部 / 专业 / 冒险 and 配点. Elsewhere it is ignored and not shown.
local SCOPED_SUBS = { all = true, profession = true, adventure = true }
local function ScopeApplies(page)
    if page.tab == "points" then return true end
    return page.tab == "challenges" and SCOPED_SUBS[page.sub] == true
end
Addon.ScopeApplies = ScopeApplies

local function OpenNative(id)
    if type(ShowLegacyChallenge) == "function" then ShowLegacyChallenge(id, false)
    elseif DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(T("unavailableDetail")) end
end

local function SubTabLabel(group, counts)
    local entry = counts[group]
    return T("subTab", T(group == "all" and "allCategories" or group), entry.earned, entry.total)
end

local function ResetScroll(page)
    page.grid.scroll:SetVerticalScroll(0)
end

local function SelectCategory(page, group)
    page.sub, page.expanded = group, nil
    page.category:SetValue(group)
    ResetScroll(page)
end

local function HandleAction(page, action)
    if action.kind == "category" then
        SelectCategory(page, action.group)
    elseif action.kind == "expand" then
        local key, open = action.key, page.expanded
        local same = open and open.region == key.region and open.character == key.character
        page.expanded = not same and key or nil
    elseif action.kind == "challenge" then
        if Addon.account and Addon.account.earned > 0 then OpenNative(action.challenge.id) end
        return
    end
    Notify()
end

local function CreateMain(page)
    local theme = Addon.core.UITheme
    local main = CreateFrame("Frame", nil, page)
    main:SetAllPoints()
    page.main = main
    -- Header line: business tabs left, refresh right, the account summary
    -- between them (its own line when the window is too narrow).
    local tabs = {}
    for _, key in ipairs(TABS) do tabs[#tabs + 1] = { id = key, title = T(key), width = 72 } end
    page.tabs = theme:CreateBusinessTabs(main, tabs, function(tab)
        page.tab = tab
        ResetScroll(page)
        Notify()
    end)
    page.refresh = theme:CreateButton(main, 72, T("refresh"), "secondary")
    page.refresh:SetWidth(math.max(60, theme:MeasureText(theme.Font.body, T("refresh")) + theme.Space.md * 2))
    page.refresh:SetScript("OnClick", function()
        -- A failed read keeps the previous data and says so on the header
        -- line until the next successful capture.
        Addon.refreshFailed = not Addon.Capture() or nil
        Notify()
    end)
    page.summary = theme:CreateText(main, theme.Font.body, theme.Colors.text)
    page.summary:SetWordWrap(false)
    -- Challenge categories with earned/total points (Core adaptive choice).
    page.category = theme:CreateAdaptiveChoice(main, { height = theme.Size.standard, dropdownMaxWidth = 260,
        onSelect = function(group)
            SelectCategory(page, group)
            Notify()
        end })
    -- Toolbar, in the sibling order: search, view filter, scope.
    page.toolbar = CreateFrame("Frame", nil, main)
    page.toolbar:SetHeight(theme.Size.standard)
    page.search = theme:CreateInput(page.toolbar, {
        width = 220, height = theme.Size.standard, maxLetters = 80, clearable = true,
        placeholder = T("search"), OnChanged = function() ResetScroll(page); Notify() end,
    })
    page.filterButtons = {}
    for index, key in ipairs({ "pending", "all" }) do
        local button = theme:CreateButton(page.toolbar, 72, T(key), "view")
        button:SetScript("OnClick", function()
            page.showAll = key == "all"
            ResetScroll(page)
            Notify()
        end)
        page.filterButtons[index] = button
    end
    page.onlyCurrentBox = theme:CreateCheckbox(page.toolbar, T("onlyCurrent"))
    page.onlyCurrentBox:SetWidth(24 + theme:MeasureText(theme.Font.body, T("onlyCurrent")))
    page.onlyCurrentBox:SetScript("OnClick", function(control)
        control:SetChecked(not control:GetChecked())
        page.onlyCurrent = control:GetChecked()
        Notify()
    end)
    page.track = Addon.Panels.CreateTrack(main)
    page.rewardStrip = Addon.Panels.CreateRewardStrip(main)
    page.grid = Addon.Grid.Create(main)
end

local function CreatePreview(page)
    local theme = Addon.core.UITheme
    local hover = CreateFrame("Frame", nil, page)
    hover:SetAllPoints()
    page.hover = hover
    hover.title = theme:CreateText(hover, theme.Font.body, theme.Colors.text)
    hover.track = Addon.Panels.CreateTrack(hover)
    hover.grid = Addon.Grid.Create(hover)
    hover.hint = theme:CreateText(hover, theme.Font.meta, theme.Colors.muted)
    hover.hint:SetText(T("hoverHint"))
end

local function CreatePage(page)
    page.tab, page.sub = "challenges", "all"
    CreateMain(page)
    CreatePreview(page)
end

local function ContentCharacters(page, characters)
    if not (page.onlyCurrent and ScopeApplies(page)) then return characters end
    local currentID, result = Addon.core.Characters:GetCurrentID(), {}
    for _, character in ipairs(characters) do
        if character.id == currentID then result[#result + 1] = character end
    end
    return result
end

-- Header line. Returns the y offset below it.
local function LayoutHeader(page, account, x, y, width)
    local theme = Addon.core.UITheme
    local tabsWidth = 0
    -- `buttons` (indexed by tab ID) is part of the documented return value of
    -- Core `CreateBusinessTabs` (API v6 增量接入指南), not a private field.
    for _, key in ipairs(TABS) do tabsWidth = tabsWidth + page.tabs.buttons[key]:GetWidth() end
    page.tabs:ClearAllPoints(); page.tabs:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
    page.tabs:SetSize(tabsWidth, theme.Size.action)
    page.tabs:SetActive(page.tab)
    local refreshWidth = page.refresh:GetWidth()
    page.refresh:ClearAllPoints(); page.refresh:SetPoint("TOPRIGHT", page.main, "TOPLEFT", x + width, -(y + 2))
    local summary = Addon.View.Summary(account)
    local gap = theme.Space.sm
    local room = width - tabsWidth - refreshWidth - gap * 2
    -- Full sentence when it fits beside the tabs; otherwise the short form
    -- ("1/65 点 · 下一奖励 14"); only then its own line. A failed 刷新 keeps
    -- the previous data and puts the notice in front of the summary.
    local failed = Addon.refreshFailed and account
    if failed then summary = T("refreshFailed", summary) end
    local inline = theme:MeasureText(theme.Font.body, summary) <= room
    if not inline and account then
        local short = Addon.View.Summary(account, true)
        if failed then short = T("refreshFailed", short) end
        if theme:MeasureText(theme.Font.body, short) <= room then summary, inline = short, true end
    end
    page.summaryText = summary
    page.summary:SetText(summary)
    page.summaryInline = inline
    page.summary:ClearAllPoints()
    if inline then
        page.summary:SetPoint("TOPLEFT", page.main, "TOPLEFT", x + tabsWidth + gap, -y)
        page.summary:SetSize(math.max(1, room), theme.Size.action)
        page.summary:SetJustifyH("RIGHT")
        return y + theme.Size.action + theme.Space.xs
    end
    y = y + theme.Size.action + theme.Space.xxs
    page.summary:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
    page.summary:SetSize(width, 20)
    page.summary:SetJustifyH("LEFT")
    return y + 20 + theme.Space.xs
end

-- Toolbar. Search is flexible; the filter and scope controls keep their size.
local function LayoutToolbar(page, x, y, width, withSearch, withScope)
    local theme = Addon.core.UITheme
    page.toolbar:ClearAllPoints(); page.toolbar:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
    page.toolbar:SetSize(width, theme.Size.standard); page.toolbar:Show()
    local right = width
    page.onlyCurrentBox:SetShown(withScope)
    if withScope then
        page.onlyCurrentBox:ClearAllPoints(); page.onlyCurrentBox:SetPoint("TOPRIGHT", page.toolbar, "TOPLEFT", right, 0)
        page.onlyCurrentBox:SetChecked(page.onlyCurrent == true)
        right = right - page.onlyCurrentBox:GetWidth() - theme.Space.sm
    end
    for index = #page.filterButtons, 1, -1 do
        local button = page.filterButtons[index]
        button:SetShown(withSearch)
        if withSearch then
            local label = T(index == 1 and "pending" or "all")
            local buttonWidth = math.max(48, theme:MeasureText(theme.Font.body, label) + 14 * 2)
            button:SetSize(buttonWidth, theme.Size.standard)
            button:ClearAllPoints(); button:SetPoint("TOPRIGHT", page.toolbar, "TOPLEFT", right, 0)
            button:SetState((index == 2) == (page.showAll == true) and "selected" or "default")
            right = right - buttonWidth
        end
    end
    page.search:SetShown(withSearch)
    if withSearch then
        page.search:ClearAllPoints(); page.search:SetPoint("TOPLEFT", page.toolbar, "TOPLEFT", 0, 0)
        page.search:SetSize(math.max(80, right - theme.Space.sm), theme.Size.standard)
    end
    return y + theme.Size.standard + theme.Space.xs
end

local function RenderGrid(page, model, context, x, y, width, bottom, options)
    page.lastModel = model
    page.grid:ClearAllPoints(); page.grid:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
    page.grid:Show()
    options.context, options.width, options.height = context, width, math.max(1, bottom - y)
    options.pagerParent, options.pagerAnchor = page, page.grid.header
    options.onAction = function(action) HandleAction(page, action) end
    return Addon.Grid.Render(page.grid, model, options)
end

local function RefreshMain(page, context)
    local theme = Addon.core.UITheme
    local account = Addon.account
    local inset = theme.Geometry.mainInset
    local width = math.max(1, (tonumber(context.surfaceAvailableWidth) or page:GetWidth()) - inset * 2)
    local bottom = math.max(1, (tonumber(context.surfaceAvailableHeight) or page:GetHeight()) - inset)
    local x = inset
    page.category:Hide(); page.toolbar:Hide(); page.track:Hide(); page.rewardStrip:Hide()
    local y = LayoutHeader(page, account, x, inset, width)
    if not account then
        RenderGrid(page, { rows = {}, emptyText = T("unavailable") }, context, x, y, width, bottom, { pageKey = "none" })
        return
    end
    local characters = ContentCharacters(page, context.characters)
    if page.tab == "challenges" then
        local counts, options, valid = Addon.View.CategoryCounts(account), {}, {}
        for _, group in ipairs(Addon.View.SubTabList(account)) do
            valid[group] = true
            options[#options + 1] = { value = group, label = SubTabLabel(group, counts) }
        end
        if not valid[page.sub] then page.sub = "all" end
        page.category:SetOptions(options)
        page.category:SetValue(page.sub)
        page.category:ClearAllPoints(); page.category:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
        local _, _, choiceHeight = page.category:Layout(width)
        page.category:Show()
        y = y + choiceHeight + theme.Space.xs
        local state = { showAll = page.showAll, query = Addon.View.Query(page.search:GetText()), expanded = page.expanded }
        local model = Addon.View.builders[page.sub](account, characters, state)
        y = LayoutToolbar(page, x, y, width, true, ScopeApplies(page))
        RenderGrid(page, model, context, x, y, width, bottom,
            { pageKey = "challenges-" .. page.sub, canOpen = account.earned > 0 })
    elseif page.tab == "points" then
        y = LayoutToolbar(page, x, y, width, false, true)
        RenderGrid(page, Addon.Panels.TraitsModel(account, characters), context, x, y, width, bottom,
            { pageKey = "traits", cellMax = 240, labelMax = 110 })
    else
        -- 奖励: milestone track with the native reward icons, a strip of
        -- reward tiles (icon, quality name, threshold, state) and the table.
        local rewards = Addon.View.Rewards(account)
        page.rewardsModel = rewards
        page.track:ClearAllPoints(); page.track:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
        Addon.Panels.RefreshTrack(page.track, rewards, width, nil, true)
        page.track:Show()
        y = y + Addon.Panels.RICH_TRACK_HEIGHT + theme.Space.xs
        if #rewards.items > 0 then
            page.rewardStrip:ClearAllPoints(); page.rewardStrip:SetPoint("TOPLEFT", page.main, "TOPLEFT", x, -y)
            local stripHeight = Addon.Panels.RefreshRewardStrip(page.rewardStrip, rewards.items, width)
            page.rewardStrip:Show()
            y = y + stripHeight + theme.Space.sm
        end
        RenderGrid(page, rewards.table, context, x, y, width, bottom, { pageKey = "rewards" })
    end
end

local function RefreshPreview(page, context)
    local theme = Addon.core.UITheme
    local hover, account = page.hover, Addon.account
    local width = math.max(1, page:GetWidth() - theme.Space.xs * 2)
    local layout = Addon.Panels.HoverLayout(#context.characters)
    hover.title:ClearAllPoints(); hover.title:SetPoint("TOPLEFT", theme.Space.xs, -layout.titleTop)
    hover.title:SetSize(width, layout.titleHeight)
    hover.hint:ClearAllPoints(); hover.hint:SetPoint("BOTTOMLEFT", theme.Space.xs, layout.bottomInset)
    hover.hint:SetSize(width, layout.hintHeight)
    if not account then
        hover.title:SetText(T("unavailable"))
        hover.track:Hide(); hover.grid:Hide()
        return
    end
    local summary, model = Addon.HoverModels(context.characters)
    page.hoverModel = summary
    hover.title:SetText(summary.title)
    hover.track:ClearAllPoints(); hover.track:SetPoint("TOPLEFT", theme.Space.xs, -layout.trackTop)
    Addon.Panels.RefreshTrack(hover.track, { earned = account.earned, total = account.totalPoints, marks = summary.marks }, width)
    hover.track:Show()
    hover.grid:ClearAllPoints(); hover.grid:SetPoint("TOPLEFT", theme.Space.xs, -layout.gridTop)
    hover.grid:Show()
    -- The grid gets exactly its measured height (header + rows + footer); it
    -- only shrinks, and only then scrolls, when Core clamped the hover to the
    -- safe screen height.
    local room = page:GetHeight() - layout.gridTop - (layout.total - layout.gridTop - layout.gridHeight)
    Addon.Grid.Render(hover.grid, model, { context = context, width = width, preview = true, pageKey = "hover",
        height = math.max(1, math.min(layout.gridHeight, room)), labelMax = 150, cellMax = 260 })
end

-- Hover model shared by GetHoverMetrics and RefreshPreview. Keyed on the
-- capture revision, the language and the admitted character IDs; any capture
-- invalidates it (Addon.Invalidate).
function Addon.HoverModels(characters)
    local account = Addon.account
    if not account then return end
    local ids = {}
    for index, character in ipairs(characters) do ids[index] = tostring(character.id) end
    local key = table.concat(ids, "\001") .. "\002" .. tostring(T("title"))
    local cache = Addon.hoverCache
    if cache and cache.revision == Addon.revision and cache.key == key then return cache.summary, cache.model end
    local summary, model = Addon.View.Render(account, Addon.Panels.HoverModel, account, characters)
    Addon.hoverCache = { revision = Addon.revision, key = key, summary = summary, model = model }
    return summary, model
end

-- Data comes from the capture events in Bootstrap.lua (login, level, traits,
-- achievements, logout) and the 刷新 button; a page refresh captures only
-- when nothing has been read yet this session.
local function RefreshPage(page, context)
    if not Addon.account then Addon.Capture() end
    page.main:SetShown(not context.preview)
    page.hover:SetShown(context.preview == true)
    if context.preview then RefreshPreview(page, context)
    else Addon.View.Render(Addon.account, RefreshMain, page, context) end
end

function Addon.RegisterPage(name)
    local core = Addon.core
    local icon = "Interface\\AddOns\\YiboLegacy\\Media\\YiboLegacyIcon"
    local page, err = core.AccountView:RegisterPage(name, {
        id = pageID, title = T("title"), icon = icon, previewEnabled = true, defaultEnabled = true, columnPager = true,
        Create = CreatePage, Refresh = RefreshPage,
        HasCharacterSnapshot = function(character) return Addon.CharacterSnapshot(character.id) ~= nil end,
        GetEligibleCharacters = function(characters, context)
            -- Sibling admission rule (YiboCrafting / YiboReputation): a
            -- character appears once it has a Legacy snapshot. The logged-in
            -- character is admitted on the main page even before its first
            -- capture so a brand-new character shows up immediately; the hover
            -- lists snapshots only (AGENTS.md hover rule). Characters that
            -- were never captured -- e.g. deleted in game before Legacy
            -- existed -- stay out; Core 角色与排序 removes cached characters.
            local currentID = not context.preview and Addon.core.Characters:GetCurrentID() or nil
            local eligible = {}
            for _, character in ipairs(characters) do
                if Addon.CharacterSnapshot(character.id) or character.id == currentID then
                    eligible[#eligible + 1] = character
                end
            end
            return eligible
        end,
        GetHoverMetrics = function(context)
            local natural
            if Addon.account then
                local _, model = Addon.HoverModels(context.characters)
                natural = Addon.Panels.HoverNaturalWidth(model)
            end
            return Addon.Panels.HoverMetrics(#context.characters, natural)
        end,
    })
    if not page then return nil, err end
    return core.Entry:RegisterBusinessEntry(name, { id = "ylc", pageID = pageID,
        text = "[Yibo] " .. T("title"), icon = icon,
        defaultChannels = { minimap = false, broker = false, builtinBar = false } })
end
