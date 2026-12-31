local Core = _G.YiboCore

-- AccountView 是共享窗口壳。页面布局与业务数据仍由注册插件负责。
local AccountView = {}
Core.AccountView = AccountView
AccountView._pages = AccountView._pages or {}
AccountView._pageOrder = AccountView._pageOrder or {}
AccountView._navigationHistory = AccountView._navigationHistory or {}
AccountView._sessionPageCharacterFilters = AccountView._sessionPageCharacterFilters or {}
AccountView._sessionPageScopes = AccountView._sessionPageScopes or {}
AccountView._sessionArchiveFilters = AccountView._sessionArchiveFilters or {}
AccountView._sessionRealmScope = AccountView._sessionRealmScope or "all"

local Theme = Core.UITheme
local COLORS = Theme.Colors
local FOREVER_SHELL = Core.Target and Core.Target:GetID() == "Forever"
local SORT_MODES = { "recent", "name", "level", "custom" }
local SORT_LABELS = Core.Locale:Bind(function() return { recent = Core:Text("CORE.RECENT_LOGIN"), name = Core:Text("CORE.CHARACTER_NAME"), level = Core:Text("CORE.CHARACTER_LEVEL"), custom = Core:Text("CORE.CUSTOM") } end)
local Settings

local CORE_ENTRY_MODES = { none = true, broker = true, minimap = true, both = true }

local function Copy(value)
    return Core.Defaults:Copy(value)
end

Settings = function()
    local db = Core.Database:GetDB()
    db.settings.accountView = db.settings.accountView or {}
    local settings = db.settings.accountView
    settings.pages = settings.pages or {}
    settings.pageCharacterFilters = type(settings.pageCharacterFilters) == "table" and settings.pageCharacterFilters or {}
    settings.fields = settings.fields or {}
    settings.fieldOrders = type(settings.fieldOrders) == "table" and settings.fieldOrders or {}
    settings.firstUseHints = type(settings.firstUseHints) == "table" and settings.firstUseHints or {}
    settings.pageViewModes = type(settings.pageViewModes) == "table" and settings.pageViewModes or {}
    settings.hiddenCharacters = settings.hiddenCharacters or {}
    settings.characterSort = Core.CharacterSort:NormalizeSettings(settings.characterSort)
    settings.pageCharacterSorts = type(settings.pageCharacterSorts) == "table" and settings.pageCharacterSorts or {}
    if settings.pageSizeSchema ~= 2 then
        settings.pageSizes = {}
        settings.pageSizeSchema = 2
    else
        settings.pageSizes = type(settings.pageSizes) == "table" and settings.pageSizes or {}
    end
    settings.columnPages = type(settings.columnPages) == "table" and settings.columnPages or {}
    settings.columnPageStructures = type(settings.columnPageStructures) == "table" and settings.columnPageStructures or {}
    settings.customCharacterOrder = Core.CharacterSort:NormalizeOrder(settings.customCharacterOrder)
    settings.windowSize = type(settings.windowSize) == "table" and settings.windowSize or {}
    if settings.anchorVersion ~= 2 then
        settings.point, settings.relativePoint = "TOPLEFT", "TOPLEFT"
        settings.x, settings.y = Theme.Geometry.mainDefaultLeft, -Theme.Geometry.mainDefaultTop
        settings.anchorVersion = 2
    end
    settings.entry = Core.EntryConfig:Normalize(settings.entry)
    return settings
end

function AccountView:GetSettings()
    return Settings()
end

-- Core settings pages (settings-workbench:2), in navigation order.  The
-- group title "Core 常规设置" is only a header that opens 常规.
AccountView.CORE_SETTINGS_PAGES = {
    { id = "general", titleKey = "SETTINGS.NAV_GENERAL" },
    { id = "window", titleKey = "SETTINGS.NAV_WINDOW" },
    { id = "roster", titleKey = "SETTINGS.NAV_ROSTER" },
    { id = "ordering", titleKey = "SETTINGS.NAV_ORDERING" },
    { id = "entries", titleKey = "SETTINGS.NAV_ENTRIES" },
    { id = "fields", titleKey = "SETTINGS.NAV_FIELDS" },
    { id = "bar", titleKey = "SETTINGS.NAV_BAR" },
}
-- Target IDs used before settings-workbench:2.  Deep links from business
-- addons and saved navigation keep working through this table.
AccountView.SETTINGS_TARGET_ALIASES = {
    core = "general", sorting = "ordering", filters = "ordering", display = "entries",
}

function AccountView:NormalizeSettingsTarget(targetID)
    return self.SETTINGS_TARGET_ALIASES[targetID] or targetID
end

function AccountView:IsCoreSettingsTarget(targetID)
    targetID = self:NormalizeSettingsTarget(targetID)
    for _, item in ipairs(self.CORE_SETTINGS_PAGES) do
        if item.id == targetID then return true end
    end
    return false
end

-- One owner for scroll-track geometry in both window sizing and table rendering.
local function ScrollSurfaceGutter(bodyHeight, height, fixedHeight)
    return math.max(0, tonumber(bodyHeight) or 0) > math.max(1, (tonumber(height) or 0) - (tonumber(fixedHeight) or 0)) + 0.0001
        and Theme.Geometry.scrollbarGutter or 0
end
function AccountView:GetScrollSurfaceWidth(context, parent, bodyHeight, fixedHeight)
    local width = tonumber(context and context.surfaceAvailableWidth) or parent:GetWidth()
    return math.max(1, width - ScrollSurfaceGutter(bodyHeight, parent:GetHeight(), fixedHeight))
end
local function CopyScrollMetrics(target, source)
    if type(source.scrollContentHeight) == "number" and source.scrollContentHeight >= 0 and source.scrollContentHeight < math.huge
        and type(source.scrollFixedHeight) == "number" and source.scrollFixedHeight >= 0 and source.scrollFixedHeight < math.huge then
        target.scrollContentHeight, target.scrollFixedHeight = source.scrollContentHeight, source.scrollFixedHeight
    end
end

-- Resolve one shared width for a repeated matrix column.  A complete roster
-- may compact down to its semantic minimum before column pagination begins.
function AccountView:FitRepeatedColumnWidth(availableWidth, fixedWidth, columnCount, preferredWidth, minimumWidth)
    local preferred = math.max(1, tonumber(preferredWidth) or 1)
    local minimum = math.max(1, math.min(preferred, tonumber(minimumWidth) or preferred))
    local count = math.max(0, math.floor(tonumber(columnCount) or 0))
    if count == 0 then return preferred end
    -- Keep the fractional remainder.  Flooring each repeated column discards
    -- almost one logical pixel per character; across a full roster that turns
    -- into a conspicuous blank strip at the trailing edge of the matrix.
    local fitted = (math.max(1, tonumber(availableWidth) or 1) - math.max(0, tonumber(fixedWidth) or 0)) / count
    return math.max(minimum, math.min(preferred, fitted))
end

local function ColumnIdentity(column, index)
    if type(column) == "table" then
        return column.id or column.key or column.characterID or (column.character and column.character.id) or index
    end
    return column
end

local function ResizingColumn(view, pageID, key)
    local pages = view._resizingColumnAnchors
    return pages and pages[pageID] and pages[pageID][key]
end

local function RememberFirstColumn(view, pageID, key, column, index)
    if not view.frame or view.frame.preview then return end
    view._visibleColumnAnchors = view._visibleColumnAnchors or {}
    local pages = view._visibleColumnAnchors
    pages[pageID] = pages[pageID] or {}
    pages[pageID][key] = ColumnIdentity(column, index)
end

-- Page against the current table viewport, after measuring fixed and repeated columns.
function AccountView:GetColumnPage(pageID, stateKey, columns, availableWidth, fixedWidth, columnWidth, currentID)
    local count = #(columns or {})
    local usableWidth = math.max(1, tonumber(availableWidth) or 1) - math.max(0, tonumber(fixedWidth) or 0)
    local resolvedColumnWidth = math.max(1, tonumber(columnWidth) or 1)
    -- FitRepeatedColumnWidth can intentionally return a fractional width that
    -- fills the viewport exactly.  Tolerate floating-point residue here so an
    -- exact 13-column fit cannot collapse to a 12-column page.
    local capacity = math.max(1, math.floor((usableWidth / resolvedColumnWidth) + 0.0001))
    local totalPages = math.max(1, math.ceil(count / capacity))
    local pages = Settings().columnPages
    pages[pageID] = pages[pageID] or {}
    local current = math.max(1, math.min(tonumber(pages[pageID][stateKey]) or 1, totalPages))
    -- A structural change (roster, order, range, or capacity) returns the
    -- initial view to the page containing the current character. Subsequent
    -- ordinary refreshes preserve the user's manually selected page.
    local settings = Settings()
    settings.columnPageStructures[pageID] = settings.columnPageStructures[pageID] or {}
    local identities, currentIndex, resizeIndex = {}, nil, nil
    local resizeAnchor = ResizingColumn(self, pageID, stateKey)
    local currentCharacter = Core.Characters and Core.Characters:GetCurrent({ identityOnly = true })
    local currentIdentity = currentID or (currentCharacter and currentCharacter.id)
    for index, column in ipairs(columns or {}) do
        local identity = type(column) == "table" and (column.id or column.characterID or (column.character and column.character.id)) or column
        identities[index] = tostring(identity or index)
        if resizeAnchor and resizeAnchor == ColumnIdentity(column, index) then resizeIndex = index end
        if currentIdentity and (identity == currentIdentity or (type(column) == "table" and column.character and column.character.id == currentIdentity)) then currentIndex = index end
    end
    local structure = table.concat(identities, "\31") .. "|" .. tostring(capacity)
    if settings.columnPageStructures[pageID][stateKey] ~= structure then
        settings.columnPageStructures[pageID][stateKey] = structure
        if currentIndex then current = math.max(1, math.ceil(currentIndex / capacity)) end
    end
    if resizeIndex then current = math.ceil(resizeIndex / capacity) end
    pages[pageID][stateKey] = current
    local first = count > 0 and ((current - 1) * capacity + 1) or 0
    local last = count > 0 and math.min(count, current * capacity) or 0
    RememberFirstColumn(self, pageID, stateKey, count > 0 and columns[first], first)
    local visible = {}
    for index = first, last do visible[#visible + 1] = columns[index] end
    return visible, { page = current, pages = totalPages, first = first, last = last, capacity = capacity, total = count }
end

function AccountView:GetColumnPageByWidth(pageID, stateKey, columns, availableWidth, fixedWidth, getWidth, currentID)
    local count = #(columns or {})
    local limit = math.max(1, tonumber(availableWidth) or 1)
    local base = math.max(0, tonumber(fixedWidth) or 0)
    local allPages, currentPage, used = {}, {}, base
    local resizeAnchor, resizePage = ResizingColumn(self, pageID, stateKey), nil
    for index, column in ipairs(columns or {}) do
        local width = math.max(1, tonumber(getWidth(column)) or 1)
        -- Repeated-column fitting intentionally produces fractional widths.
        -- Accept a tiny accumulated residue so an exact fit never ejects the
        -- final column into an otherwise empty page.
        if #currentPage > 0 and used + width > limit + 0.0001 then
            allPages[#allPages + 1], currentPage, used = currentPage, {}, base
        end
        currentPage[#currentPage + 1], used = column, used + width
        if resizeAnchor and resizeAnchor == ColumnIdentity(column, index) then resizePage = #allPages + 1 end
    end
    if #currentPage > 0 or #allPages == 0 then allPages[#allPages + 1] = currentPage end
    local settings = Settings()
    local pages = settings.columnPages
    pages[pageID] = pages[pageID] or {}
    local current = math.max(1, math.min(tonumber(pages[pageID][stateKey]) or 1, #allPages))
    if currentID then
        local structure, currentCharacterPage = {}, nil
        for page, slice in ipairs(allPages) do
            for index, column in ipairs(slice) do
                local identity = ColumnIdentity(column, index)
                structure[#structure + 1] = tostring(identity)
                if identity == currentID then currentCharacterPage = page end
            end
            structure[#structure + 1] = ""
        end
        local signature = table.concat(structure, "\31")
        settings.columnPageStructures[pageID] = settings.columnPageStructures[pageID] or {}
        if settings.columnPageStructures[pageID][stateKey] ~= signature then
            settings.columnPageStructures[pageID][stateKey] = signature
            current = currentCharacterPage or current
        end
    end
    current = resizePage or current
    pages[pageID][stateKey] = current
    local first = 1
    for index = 1, current - 1 do first = first + #allPages[index] end
    local visible = allPages[current]
    RememberFirstColumn(self, pageID, stateKey, visible[1], first)
    return visible, { page = current, pages = #allPages, first = first, last = first + #visible - 1, total = count }
end

function AccountView:SetColumnPage(pageID, stateKey, page, totalPages)
    local pages = Settings().columnPages
    pages[pageID] = pages[pageID] or {}
    pages[pageID][stateKey] = math.max(1, math.min(tonumber(page) or 1, tonumber(totalPages) or 1))
    self:RefreshPage()
end

function AccountView:GetColumnPagerWidth(noun, total)
    local count = math.max(1, tonumber(total) or 20)
    local label = string.format("%s %d–%d / %d · %d/%d", noun or Core:Text("CORE.CHARACTER"), count, count, count, count, count)
    return Theme:MeasureText(Theme.Font.assist, label) + Theme.Space.xs + Theme.Space.xxs + Theme.Size.compact * 2
end

function AccountView:UpdateColumnPager(parent, pageID, stateKey, info, anchor, noun)
    local frame = self.frame
    local page = self._pages[pageID]
    local footer = frame and not frame.preview and self.activePageID == pageID and page and page.columnPager
        and frame.columnPagerFooter
    local owner = footer or parent
    parent.yiboColumnPager = parent.yiboColumnPager or {}
    local pager = parent.yiboColumnPager
    self._columnPagers = self._columnPagers or {}
    self._columnPagers[pager] = true
    pager.previous = pager.previous or Theme:CreateButton(parent, Theme.Size.compact, "‹", "secondary")
    pager.next = pager.next or Theme:CreateButton(parent, Theme.Size.compact, "›", "secondary")
    pager.label = pager.label or Theme:CreateText(parent, Theme.Font.assist, COLORS.text, "RIGHT")
    for _, control in ipairs({ pager.previous, pager.next, pager.label }) do
        if control:GetParent() ~= owner then control:SetParent(owner) end
    end
    pager.previous:ClearAllPoints(); pager.next:ClearAllPoints(); pager.label:ClearAllPoints()
    if footer then
        pager.next:SetPoint("RIGHT", footer, "RIGHT")
        pager.label:SetPoint("LEFT", footer, "LEFT")
        pager.label:SetWordWrap(false)
    else
        pager.next:SetPoint("TOPRIGHT", anchor or parent, "TOPRIGHT", 0, 0)
    end
    pager.previous:SetPoint("RIGHT", pager.next, "LEFT", -Theme.Space.xxs, 0)
    pager.label:SetPoint("RIGHT", pager.previous, "LEFT", -Theme.Space.xs, 0)
    local show = info and info.pages > 1
    pager.previous:SetShown(show); pager.next:SetShown(show); pager.label:SetShown(show)
    if footer then footer:SetShown(show == true) end
    if not show then return end
    local text = string.format("%s %d–%d / %d · %d/%d", noun or Core:Text("CORE.CHARACTER"), info.first, info.last, info.total, info.page, info.pages)
    pager.label:SetText(text)
    if not footer then pager.label:SetWidth(Theme:MeasureText(Theme.Font.assist, text)) end
    pager.previous:SetState(info.page > 1 and "default" or "disabled")
    pager.next:SetState(info.page < info.pages and "default" or "disabled")
    pager.previous:SetScript("OnClick", function() if info.page > 1 then AccountView:SetColumnPage(pageID, stateKey, info.page - 1, info.pages) end end)
    pager.next:SetScript("OnClick", function() if info.page < info.pages then AccountView:SetColumnPage(pageID, stateKey, info.page + 1, info.pages) end end)
end

function AccountView:HideColumnPagers()
    local frame = self.frame
    if frame and frame.columnPagerFooter then frame.columnPagerFooter:Hide() end
    for pager in pairs(self._columnPagers or {}) do
        if pager.previous then pager.previous:Hide() end
        if pager.next then pager.next:Hide() end
        if pager.label then pager.label:Hide() end
    end
end

local function SafeRect(preview)
    local safety = preview and Theme.Geometry.previewSafety or Theme.Geometry.mainSafety
    local width = UIParent:GetWidth() or 1600
    local height = UIParent:GetHeight() or 900
    return {
        left = safety.left, right = math.max(safety.left + 1, width - safety.right),
        bottom = safety.bottom, top = math.max(safety.bottom + 1, height - safety.top),
        width = math.max(1, width - safety.left - safety.right),
        height = math.max(1, height - safety.top - safety.bottom),
    }
end

local function ScreenBounds()
    local safe = SafeRect(false)
    return safe.width, safe.height
end

local function SetResizeBounds(frame, minWidth, minHeight, maxWidth, maxHeight)
    if frame.SetResizeBounds then
        frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
    else
        if frame.SetMinResize then frame:SetMinResize(minWidth, minHeight) end
        if frame.SetMaxResize then frame:SetMaxResize(maxWidth, maxHeight) end
    end
end

local function ShellMetrics(preview, navigationWidth)
    local geometry = Theme.Geometry
    if preview then
        return geometry.shellBorder * 2, geometry.titleBar + geometry.shellBorder * 2
    end
    return (navigationWidth or Theme:GetNavigationWidth()) + geometry.shellBorder * 2 + 1, geometry.titleBar + geometry.shellBorder * 2
end

local function Clamp(value, lower, upper)
    return math.max(lower, math.min(value, upper))
end

local function Round(value)
    return math.floor(value + 0.5)
end

local function WindowPreference()
    local saved = Settings().windowSize
    local width, height, ratio = tonumber(saved.width), tonumber(saved.height), tonumber(saved.ratio)
    local geometry = Theme.Geometry
    width = width and width > 0 and width < math.huge and width or geometry.compactAccountWidth
    height = height and height > 0 and height < math.huge and height or geometry.compactAccountHeight
    ratio = ratio and ratio > 0 and ratio < math.huge and ratio or nil
    return width, height, ratio
end

local function WindowBounds(frame)
    local settings, safe = Settings(), SafeRect(false)
    local screenTop = UIParent:GetHeight()
    local drag = frame and frame.windowDrag
    local left = drag and drag.left or tonumber(settings.x) or Theme.Geometry.mainDefaultLeft
    local top = drag and drag.top or (tonumber(settings.y) or -Theme.Geometry.mainDefaultTop)
    if not drag and settings.relativePoint ~= "BOTTOMLEFT" then top = screenTop + top end
    local minWidth = math.min(Theme.Geometry.accountMinimumWidth, safe.width)
    local minHeight = math.min(Theme.Geometry.accountMinimumHeight, safe.height)
    left = Clamp(left, safe.left, safe.right - minWidth)
    top = Clamp(top, safe.bottom + minHeight, safe.top)
    return {
        left = left, top = top, minWidth = minWidth, minHeight = minHeight,
        maxWidth = math.floor(safe.right - left), maxHeight = math.floor(top - safe.bottom),
    }
end

local function FitWindowSize(width, height, ratio, bounds)
    if not ratio then
        return Clamp(Round(width), math.min(math.ceil(bounds.minWidth), bounds.maxWidth), bounds.maxWidth),
            Clamp(Round(height), math.min(math.ceil(bounds.minHeight), bounds.maxHeight), bounds.maxHeight)
    end
    -- Use one interval for the pair, so clamping at either edge preserves the ratio.
    local maxWidth = math.max(1, math.floor(math.min(bounds.maxWidth, bounds.maxHeight * ratio) + 0.0001))
    local minWidth = math.min(maxWidth, math.ceil(math.max(bounds.minWidth, bounds.minHeight * ratio) - 0.0001))
    width = Clamp(Round(width), minWidth, maxWidth)
    return width, Clamp(Round(width / ratio), 1, bounds.maxHeight)
end

local function MainWindowSize(frame)
    local bounds = WindowBounds(frame)
    local width, height, ratio = WindowPreference()
    local resize = frame and frame.windowDrag
    if resize then return resize.width, resize.height, bounds end
    width, height = FitWindowSize(width, height, ratio, bounds)
    return width, height, bounds
end

function AccountView:RefreshWindowLayout()
    self._resizingColumnAnchors = self._visibleColumnAnchors and Copy(self._visibleColumnAnchors)
    self:RefreshPage()
    self._resizingColumnAnchors = nil
end

local function AnchorMainWindow(frame, bounds)
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    local offsetY = bounds.top - UIParent:GetHeight()
    if point == "TOPLEFT" and relative == UIParent and relativePoint == "TOPLEFT"
        and x == bounds.left and y == offsetY then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", bounds.left, offsetY)
end

function AccountView:GetWindowSizeSettings()
    local width, height, bounds = MainWindowSize(self.frame)
    local preferredWidth, preferredHeight, ratio = WindowPreference()
    local minWidth, minHeight = FitWindowSize(0, 0, ratio, bounds)
    local maxWidth, maxHeight = FitWindowSize(bounds.maxWidth, bounds.maxHeight, ratio, bounds)
    return { width = width, height = height, ratio = ratio, preferredWidth = preferredWidth, preferredHeight = preferredHeight,
        minWidth = minWidth, minHeight = minHeight, maxWidth = maxWidth, maxHeight = maxHeight }
end

function AccountView:SetWindowDimension(axis, input)
    if Core.Client:IsInCombat() or (self.frame and self.frame.preview) then return false end
    local value = tonumber(input)
    local size = self:GetWindowSizeSettings()
    local changingWidth = axis == "width"
    local lower, upper = size.minHeight, size.maxHeight
    if changingWidth then lower, upper = size.minWidth, size.maxWidth end
    if not value or value < lower or value > upper or value ~= math.floor(value) then return false, lower, upper end
    if value == size[axis] then return true end
    local saved = Settings().windowSize
    if size.ratio then
        local width = changingWidth and value or Round(value * size.ratio)
        saved.width, saved.height = FitWindowSize(width, Round(width / size.ratio), size.ratio, WindowBounds(self.frame))
    else
        saved[axis] = value
    end
    self:RefreshWindowLayout()
    return true
end

function AccountView:SetWindowAspectLocked(locked)
    if Core.Client:IsInCombat() or (self.frame and self.frame.preview) then return end
    local size = self:GetWindowSizeSettings()
    local saved = Settings().windowSize
    if locked then
        saved.ratio = size.width / size.height
        saved.height = Round(size.preferredWidth / saved.ratio)
    else
        saved.ratio = nil
    end
end

function AccountView:ResetWindowSize()
    if Core.Client:IsInCombat() then return end
    local saved = Settings().windowSize
    saved.width, saved.height = nil, nil
    if saved.ratio then saved.ratio = Theme.Geometry.compactAccountWidth / Theme.Geometry.compactAccountHeight end
    self:RefreshWindowLayout()
end

function AccountView:ResetWindowLayout()
    if Core.Client:IsInCombat() then return end
    local settings = Settings()
    settings.point, settings.relativePoint = "TOPLEFT", "TOPLEFT"
    settings.x, settings.y = Theme.Geometry.mainDefaultLeft, -Theme.Geometry.mainDefaultTop
    self:RefreshWindowLayout()
end

local function UpdateWindowClamp(frame, height)
    if frame.SetClampRectInsets and not (Core.Client:IsInCombat()) then
        -- Keep the title and close button reachable even for a tall settings
        -- window. Clamping the entire body can prevent all vertical dragging.
        frame:SetClampRectInsets(0, 0, 0, frame.preview and 0 or math.max(0, height - Theme.Geometry.titleBar))
    end
end

local function FinishWindowDrag(frame)
    local drag = frame.windowDrag
    if not drag then return end
    frame.windowDrag = nil; frame:SetScript("OnUpdate", drag.previousUpdate)
    local settings = Settings()
    settings.point, settings.relativePoint = "TOPLEFT", "TOPLEFT"
    settings.x, settings.y = drag.left, drag.top - UIParent:GetHeight()
    if not Core.Client:IsInCombat() then AccountView:RefreshWindowLayout() end
end

local function BeginWindowDrag(frame)
    if frame.preview or frame.windowDrag or frame.windowResize or Core.Client:IsInCombat() then return end
    local scale = frame:GetEffectiveScale()
    local cursorX, cursorY = Core.Client:ReadCursorPosition()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top or not cursorX or not cursorY or not scale or scale <= 0 then return end
    frame.windowDrag = { offsetX = cursorX / scale - left, offsetY = cursorY / scale - top, left = left, top = top,
        width = frame:GetWidth(), height = frame:GetHeight(),
        previousUpdate = frame:GetScript("OnUpdate") }
    frame:SetScript("OnUpdate", function(self, elapsed)
        local drag = self.windowDrag
        if not drag then return end
        if Core.Client:IsInCombat() then FinishWindowDrag(self); return end
        local x, y = Core.Client:ReadCursorPosition()
        local effectiveScale = self:GetEffectiveScale()
        if not x or not y or not effectiveScale or effectiveScale <= 0 then FinishWindowDrag(self); return end
        x, y = x / effectiveScale - drag.offsetX, y / effectiveScale - drag.offsetY
        local safe = SafeRect(false)
        drag.left = Clamp(x, safe.left, math.max(safe.left, safe.right - self:GetWidth()))
        drag.top = Clamp(y, math.min(safe.top, safe.bottom + self:GetHeight()), safe.top)
        AnchorMainWindow(self, drag)
        if drag.previousUpdate then drag.previousUpdate(self, elapsed) end
    end)
end

local function PaintResizeGrip(grip, active)
    local color = active and COLORS.accent or COLORS.muted
    for _, line in ipairs(grip.lines) do
        line:SetColorTexture(color[1], color[2], color[3], active and 1 or 0.85)
    end
end

local function FinishWindowResize(frame, commit)
    local resize = frame.windowResize
    if not resize then return end
    frame.windowResize = nil
    frame:SetScript("OnUpdate", resize.previousUpdate)
    frame.resizeGrip.outline:Hide()
    PaintResizeGrip(frame.resizeGrip, false)
    if commit and not Core.Client:IsInCombat() then
        local widthChanged, heightChanged = resize.width ~= resize.startWidth, resize.height ~= resize.startHeight
        if widthChanged or heightChanged then
            local saved = Settings().windowSize
            if widthChanged or resize.ratio then saved.width = resize.width end
            if heightChanged or resize.ratio then saved.height = resize.height end
            AccountView:RefreshWindowLayout()
        end
    end
end

local function BeginWindowResize(frame)
    if frame.preview or frame.windowDrag or frame.windowResize or Core.Client:IsInCombat() then return end
    local cursorX, cursorY = Core.Client:ReadCursorPosition()
    local scale = frame:GetEffectiveScale()
    if not cursorX or not cursorY or not scale or scale <= 0 then return end
    GameTooltip:Hide()
    local width, height = Round(frame:GetWidth()), Round(frame:GetHeight())
    local _, _, ratio = WindowPreference()
    local resize = {
        startX = cursorX / scale, startY = cursorY / scale,
        startWidth = width, startHeight = height, width = width, height = height,
        ratio = ratio, bounds = WindowBounds(frame), previousUpdate = frame:GetScript("OnUpdate"),
    }
    frame.windowResize = resize
    PaintResizeGrip(frame.resizeGrip, true)
    frame.resizeGrip.readout.text:SetText(string.format("%d × %d", width, height))
    frame.resizeGrip.outline:SetSize(width, height)
    frame.resizeGrip.outline:Show()
    frame:SetScript("OnUpdate", function(self, elapsed)
        if Core.Client:IsInCombat() then FinishWindowResize(self, false); return end
        local x, y = Core.Client:ReadCursorPosition()
        local effectiveScale = self:GetEffectiveScale()
        if x and y and effectiveScale > 0 then
            local width = resize.startWidth + x / effectiveScale - resize.startX
            local height = resize.startHeight + resize.startY - y / effectiveScale
            if ratio then
                -- Project the pointer onto the locked diagonal; neither axis takes over at a threshold.
                width = (width + height / ratio) / (1 + 1 / (ratio * ratio))
            end
            width, height = FitWindowSize(width, height, ratio, resize.bounds)
            if width ~= resize.width or height ~= resize.height then
                resize.width, resize.height = width, height
                self.resizeGrip.outline:SetSize(width, height)
                self.resizeGrip.readout.text:SetText(string.format("%d × %d", width, height))
            end
        end
        if resize.previousUpdate then resize.previousUpdate(self, elapsed) end
    end)
end

local function CreateWindowResizeGrip(frame)
    local grip = CreateFrame("Button", nil, frame)
    local inset = Theme.Space.xxs / 2
    -- Keep the part inside the window within the existing eight-unit content inset.
    grip:SetPoint("CENTER", frame, "BOTTOMRIGHT", inset, -inset)
    grip:SetSize(Theme.Geometry.accountResizeGrip, Theme.Geometry.accountResizeGrip)
    grip:SetFrameLevel(frame:GetFrameLevel() + 12)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    grip.lines = {}
    for index = 1, 3 do
        local size = 2 + index * 2
        local line = grip:CreateLine(nil, "ARTWORK")
        line:SetThickness(1)
        line:SetStartPoint("CENTER", grip, -size - inset, 2 + inset)
        line:SetEndPoint("CENTER", grip, -2 - inset, size + inset)
        grip.lines[index] = line
    end
    PaintResizeGrip(grip, false)
    local outline = CreateFrame("Frame", nil, frame)
    outline:SetPoint("TOPLEFT", frame)
    outline:SetFrameLevel(grip:GetFrameLevel() + 1)
    Theme:CreatePixelBorder(outline, { color = COLORS.accent })
    outline:Hide()
    grip.outline = outline
    local readout = CreateFrame("Frame", nil, outline, "BackdropTemplate")
    readout:SetPoint("BOTTOMRIGHT", outline, "BOTTOMRIGHT", -Theme.Space.xs, Theme.Geometry.accountResizeGrip)
    Theme:ApplyPixelBackdrop(readout)
    readout:SetBackdropColor(unpack(COLORS.chrome))
    readout:SetBackdropBorderColor(unpack(COLORS.line))
    readout:SetSize(112, Theme.Size.compact)
    readout.text = Theme:CreateText(readout, Theme.Font.assist, COLORS.text, "CENTER")
    readout.text:SetPoint("CENTER")
    grip.readout = readout
    grip:SetScript("OnEnter", function(self)
        if frame.windowResize or Core.Client:IsInCombat() then return end
        PaintResizeGrip(self, true)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine(Core:Text("CORE.WINDOW_RESIZE_DRAG"))
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function(self)
        if not frame.windowResize then PaintResizeGrip(self, false) end
        GameTooltip:Hide()
    end)
    grip:SetScript("OnDragStart", function() BeginWindowResize(frame) end)
    grip:SetScript("OnDragStop", function() FinishWindowResize(frame, true) end)
    return grip
end

local function SurfaceMetrics(page, context)
    local metrics = { minContentWidth = 0, minContentHeight = 0 }
    local callback = page.GetSurfaceMetrics or page.GetLayoutMetrics
    if type(callback) ~= "function" then return metrics end
    local ok, supplied = xpcall(function() return callback(context) end, function(message) return tostring(message) end)
    if not ok or type(supplied) ~= "table" then
        return metrics
    end
    -- GetLayoutMetrics is the removed window-sized API.  Retain it only as a
    -- load-safe adapter for third-party pages while bundled pages migrate.
    local legacy = type(page.GetSurfaceMetrics) ~= "function"
    local widthShell, heightShell = ShellMetrics(false)
    local values = legacy and {
        minContentWidth = (tonumber(supplied.minWidth) or 0) - widthShell,
        naturalContentWidth = (tonumber(supplied.preferredWidth) or 0) - widthShell,
        minContentHeight = (tonumber(supplied.minHeight) or 0) - heightShell,
        naturalContentHeight = (tonumber(supplied.preferredHeight) or 0) - heightShell,
    } or supplied
    metrics.minContentWidth = math.max(0, math.ceil(tonumber(values.minContentWidth) or 0))
    metrics.minContentHeight = math.max(0, math.ceil(tonumber(values.minContentHeight) or 0))
    return metrics
end

local function AddText(parent, template, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    local resolvedSize = size
    if not resolvedSize then
        if template == "GameFontNormalLarge" then resolvedSize = Theme.Font.title
        elseif template == "GameFontNormalSmall" then resolvedSize = Theme.Font.assist
        else resolvedSize = Theme.Font.body end
    end
    Theme:ApplyTextStyle(text, resolvedSize)
    if color then text:SetTextColor(color[1], color[2], color[3]) end
    text:SetJustifyH("LEFT")
    text:SetJustifyV("MIDDLE")
    return text
end

local CORE_ICON = "Interface\\AddOns\\YiboCore\\Media\\YiboCoreIcon"

local function BusinessIcon(page, settings)
    if page.icon then return page.icon end
    if FOREVER_SHELL and not settings and not page.internal and page.addonName then
        local entry = Core.Entry and Core.Entry:GetBusinessEntryByPageID(page.id)
        if entry and entry.addonName == page.addonName and entry.icon then return entry.icon end
        local registered = Core.Registry:Get(page.addonName)
        local metadata = registered and registered.metadata
        if metadata and metadata.icon then return metadata.icon end
    end
    for _, addon in ipairs(Core.AddonCatalog) do
        if addon.name == page.addonName then return addon.icon end
    end
end

local function GetHeaderIdentity(page)
    local addonName = page and page.addonName or Core.NAME or "YiboCore"
    local registered = Core.Registry and Core.Registry:Get(addonName)
    local version = registered and registered.version
    if not version and addonName == (Core.NAME or "YiboCore") and Core.GetVersion then
        version = Core:GetVersion()
    end
    -- A renamed addon keeps its Core owner key; the title shows its install name.
    local displayName = registered and registered.metadata and registered.metadata.displayName
    if type(displayName) == "string" and displayName ~= "" then addonName = displayName end
    return addonName, tostring(version or "?")
end

local function SetHeaderIdentity(frame, page, subtitle)
    local addonName, version = GetHeaderIdentity(page)
    local pageTitle = subtitle or (page and page.title) or ""
    local icon = page and page.icon
    if page and (page.id == "overview" or page.id == "characters") then
        icon = CORE_ICON
    elseif FOREVER_SHELL and not frame.preview and page and not page.internal then
        icon = BusinessIcon(page)
    end
    if icon then frame.pageIcon:SetTexture(icon) end
    -- Use complete identity levels instead of a clipped title or the old
    -- redundant “账号角色预览” suffix.
    local scopeWidth = frame.scopeBar and frame.scopeBar:IsShown() and not frame.scopeOwnRow
        and ((frame.scopeBar:GetWidth() or 0) + Theme.Space.sm) or 0
    -- Hover previews hide normal controls.  Reserving their invisible width
    -- caused both an empty title bar and server controls outside the shell.
    local controlsWidth = not frame.preview and frame.controls and frame.controls:IsShown() and (frame.controls:GetWidth() or 0) or 0
    -- A business page may place one compact state/action control in the
    -- title bar.  It is laid out by Core, so identity text never overlaps it.
    local pageControlWidth = frame.pageTitleControl and frame.pageTitleControl:IsShown()
        and ((frame.pageTitleControlWidth or frame.pageTitleControl:GetWidth() or 0) + Theme.Space.sm) or 0
    local pagerWidth = 0
    for pager in pairs(AccountView._columnPagers or {}) do
        if pager.chrome == frame.titleBar and ((pager.previous and pager.previous:IsShown()) or (pager.next and pager.next:IsShown())) then
            pagerWidth = math.max(pagerWidth, pager.width or (Theme.Size.compact * 2 + Theme.Space.xxs * 2))
        end
    end
    local pageFirst = FOREVER_SHELL and not frame.preview
    local function Identity(technical)
        if pageFirst then return pageTitle .. " · " .. technical end
        return technical .. " · " .. pageTitle
    end
    local candidates = {
        { text = Identity(addonName .. " v" .. version), icon = true },
        { text = Identity(addonName), icon = true },
        { text = pageTitle, icon = true }, { text = pageTitle, icon = false }, { text = "", icon = false },
    }
    local selected, selectedAvailable = candidates[#candidates], 1
    for _, candidate in ipairs(candidates) do
        local leftInset = candidate.icon and icon and 44 or 16
        local rightInset = frame.preview and Theme.Space.xxs or (14 + Theme.Space.sm)
        local available = math.max(0, (frame:GetWidth() or 0) - controlsWidth - scopeWidth - pageControlWidth - pagerWidth - leftInset - rightInset)
        if Theme:MeasureText(Theme.Font.title, candidate.text) <= available then selected, selectedAvailable = candidate, available; break end
    end
    -- Measure plain text before tinting the technical part (prefix in previews).
    local title = selected.text
    if FOREVER_SHELL and #title > #pageTitle then
        local muted = COLORS.muted
        local technical = pageFirst and title:sub(#pageTitle + 1) or title:sub(1, #title - #pageTitle)
        local secondary = string.format("|cff%02x%02x%02x%s|r", math.floor(muted[1] * 255 + 0.5),
            math.floor(muted[2] * 255 + 0.5), math.floor(muted[3] * 255 + 0.5), technical)
        title = pageFirst and (pageTitle .. secondary) or (secondary .. pageTitle)
    end
    frame.title:SetText(title); frame.title:SetWidth(math.max(1, selectedAvailable)); frame.title:SetShown(title ~= "")
    frame.version:Hide(); frame.subtitle:Hide()
    local showIcon = selected.icon and icon ~= nil
    frame.pageIcon:SetShown(showIcon)
    frame.title:ClearAllPoints()
    frame.title:SetPoint("LEFT", frame.titleBar, "LEFT", showIcon and 44 or 16, 0)
    if frame.identityHit then
        local identityWidth = math.max(1, (frame:GetWidth() or 0) - controlsWidth - scopeWidth - pageControlWidth - pagerWidth - Theme.Space.sm)
        frame.identityHit:SetWidth(identityWidth)
        -- The title bar is a drag handle, not a duplicate page description.
        -- Keep it mouse-enabled for dragging while deliberately leaving it
        -- without a hover tooltip on every account page.
        Theme:ClearTooltip(frame.identityHit)
    end
end

local function CreateChromeButton(parent, width, height, label, destructive)
    width = math.max(width or 0, Theme:MeasureText(Theme.Font.body, label or "") + 18)
    local button = Theme:CreateButton(parent, width, label, destructive and "danger" or "default")
    button:SetHeight(height or Theme.Size.standard)
    return button
end

local function PageEnabled(page)
    if page.internal then return true end
    local saved = Settings().pages[page.id]
    return saved == nil and page.defaultEnabled ~= false or saved == true
end

local function SortPages(left, right)
    if not left.internal and not right.internal and left.addonName ~= right.addonName then
        return tostring(left.addonName) < tostring(right.addonName)
    end
    if (left.order or 100) ~= (right.order or 100) then
        return (left.order or 100) < (right.order or 100)
    end
    if not left.internal and not right.internal then return left.id < right.id end
    return left.title < right.title
end

function AccountView:RegisterPage(addonName, definition)
    if type(definition) == "table" and definition.GetFieldDefinitions ~= nil
        and type(definition.GetFieldDefinitions) ~= "function" then return nil, "invalid-field-definitions" end
    if type(definition) == "table" and definition.GetFieldOrderDefinitions ~= nil
        and type(definition.GetFieldOrderDefinitions) ~= "function" then return nil, "invalid-field-definitions" end
    if type(addonName) ~= "string" or type(definition) ~= "table" then
        return nil, Core:Text("CORE.INVALID_PAGE_REGISTRATION")
    end
    if type(definition.id) ~= "string" or definition.id == "" or type(definition.title) ~= "string" then
        return nil, Core:Text("CORE.PAGES_REQUIRE_ID_AND_TITLE")
    end
    if type(definition.Create) ~= "function" or type(definition.Refresh) ~= "function" then
        return nil, Core:Text("CORE.PAGES_REQUIRE_CREATE_AND_REFRESH")
    end
    if definition.GetEligibleCharacters ~= nil and type(definition.GetEligibleCharacters) ~= "function" then
        return nil, Core:Text("CORE.PAGE_GETELIGIBLECHARACTERS_MUST_BE_A_FUNCTION")
    end
    -- `characterFilter = false` (settings-workbench:2) opts a page out of the
    -- shared level filter; a table supplies the page's own storage.
    if definition.characterFilter ~= nil and definition.characterFilter ~= false then
        local filter = definition.characterFilter
        if type(filter) ~= "table" or type(filter.GetExpression) ~= "function" or type(filter.SetExpression) ~= "function" then
            return nil, Core:Text("CORE.PAGE_CHARACTERFILTER_REQUIRES_GETEXPRESSION_AND_SETEXPRESSION")
        end
    end
    if definition.GetSurfaceMetrics ~= nil and type(definition.GetSurfaceMetrics) ~= "function" then
        return nil, Core:Text("CORE.PAGE_GETSURFACEMETRICS_MUST_BE_A_FUNCTION")
    end
    if definition.GetLayoutMetrics ~= nil and type(definition.GetLayoutMetrics) ~= "function" then
        return nil, Core:Text("CORE.PAGE_GETLAYOUTMETRICS_MUST_BE_A_FUNCTION")
    end
    if definition.GetMeasuredHeight ~= nil and type(definition.GetMeasuredHeight) ~= "function" then
        return nil, Core:Text("CORE.PAGE_GETMEASUREDHEIGHT_MUST_BE_A_FUNCTION")
    end
    if definition.viewModes ~= nil then
        if type(definition.viewModes) ~= "table" or #definition.viewModes < 2 then
            return nil, Core:Text("CORE.PAGE_VIEWMODES_REQUIRES_AT_LEAST_TWO_OPTIONS")
        end
        local ids = {}
        for _, mode in ipairs(definition.viewModes) do
            if type(mode) ~= "table" or type(mode.id) ~= "string" or mode.id == "" or type(mode.title) ~= "string" then
                return nil, Core:Text("CORE.PAGE_VIEWMODES_REQUIRES_ID_AND_TITLE")
            end
            if ids[mode.id] then return nil, Core:Text("CORE.DUPLICATE_PAGE_VIEWMODE_ID") .. mode.id end
            ids[mode.id] = true
        end
    end
    if definition.GetHoverMetrics ~= nil and type(definition.GetHoverMetrics) ~= "function" then
        return nil, Core:Text("CORE.PAGE_GETHOVERMETRICS_MUST_BE_A_FUNCTION")
    end
    if definition.HasCharacterSnapshot ~= nil and type(definition.HasCharacterSnapshot) ~= "function" then
        return nil, Core:Text("CORE.PAGE_HASCHARACTERSNAPSHOT_MUST_BE_A_FUNCTION")
    end
    if definition.scope ~= nil then
        if type(definition.scope) == "table" and definition.scope.mode == "realms" then
            if definition.scope.GetSnapshotCharacters ~= nil and type(definition.scope.GetSnapshotCharacters) ~= "function" then
                return nil, "invalid-snapshot-character-reader"
            end
            -- Realm scopes are derived by Core from its character directory and
            -- the page's business-snapshot admission callback.
        elseif type(definition.scope) ~= "table" or type(definition.scope.default) ~= "string" or type(definition.scope.values) ~= "table" then
            return nil, Core:Text("CORE.PAGE_SCOPE_REQUIRES_DEFAULT_AND_VALUES")
        else
            local scopeIDs = {}
            for _, value in ipairs(definition.scope.values) do
                if type(value) ~= "table" or type(value.id) ~= "string" or value.id == "" or type(value.title) ~= "string" then
                    return nil, Core:Text("CORE.PAGE_SCOPE_VALUES_REQUIRES_ID_AND_TITLE")
                end
                if scopeIDs[value.id] then return nil, Core:Text("CORE.DUPLICATE_PAGE_SCOPE_ID") .. value.id end
                scopeIDs[value.id] = true
            end
            if not scopeIDs[definition.scope.default] then
                return nil, Core:Text("CORE.PAGE_SCOPE_DEFAULT_MUST_EXIST_IN_SCOPE")
            end
        end
    end
    if not (Core.Registry and Core.Registry:Get(addonName)) then
        return nil, Core:Text("CORE.PAGE_S_ADDON_HAS_NOT_REGISTERED_THROUGH") .. addonName
    end
    if definition.settings ~= nil and type(definition.settings) ~= "table" then
        return nil, Core:Text("CORE.PAGE_SETTINGS_MUST_BE_A_TABLE")
    end
    if type(definition.settings) == "table" and definition.settings.title ~= nil and type(definition.settings.title) ~= "string" then
        return nil, Core:Text("CORE.PAGE_SETTINGS_TITLE_MUST_BE_A_STRING")
    end
    if type(definition.settings) == "table" and definition.settings.description ~= nil and type(definition.settings.description) ~= "string" then
        return nil, Core:Text("CORE.PAGE_SETTINGS_DESCRIPTION_MUST_BE_A_STRING")
    end
    local fieldIDs = {}
    for _, field in ipairs(definition.fields or {}) do
        if type(field.id) ~= "string" or field.id == "" then return nil, Core:Text("CORE.PAGE_FIELDS_REQUIRE_ID") end
        if fieldIDs[field.id] then return nil, Core:Text("CORE.DUPLICATE_PAGE_FIELD_ID") .. field.id end
        fieldIDs[field.id] = true
    end
    if self._pages[definition.id] then
        return nil, Core:Text("CORE.PAGE_ID_IS_ALREADY_IN_USE") .. definition.id
    end
    local claimed, claimError = Core:ClaimResource("page", definition.id, addonName)
    if not claimed then return nil, claimError end
    local page = Copy(definition)
    page.addonName = addonName
    page.fields = page.fields or {}
    -- A business page may opt into its own filter storage, but it must never
    -- disappear from the shared role-filter workbench merely because it has
    -- no special filtering needs.  Core owns this neutral fallback so every
    -- account page has one consistent filter control.
    if page.characterFilter == false then
        page.characterFilter = nil
        page.characterFilterOptOut = true
    elseif not page.internal and not page.characterFilter then
        page.characterFilter = {
            defaultExpression = "",
            GetExpression = function()
                return Settings().pageCharacterFilters[page.id] or ""
            end,
            SetExpression = function(expression)
                local valid, normalized, badToken = Core.LevelFilter:Validate(expression or "")
                if not valid then return false, Core:Text("CORE.INVALID_LEVEL_RULE") .. tostring(badToken) end
                local filters = Settings().pageCharacterFilters
                local changed = (filters[page.id] or "") ~= normalized
                filters[page.id] = normalized
                AccountView:NotifyPageChanged(page.id)
                if changed then Core.Events:FireIsolated("ACCOUNT_VIEW_CHARACTERS_CHANGED", { reason = "page-filter", pageID = page.id }) end
                return true, normalized
            end,
        }
    end
    self._pages[page.id] = page
    self._pageOrder[#self._pageOrder + 1] = page
    table.sort(self._pageOrder, SortPages)
    if self.frame and self.frame:IsShown() then self:RefreshNavigation() end
    Core.Events:Fire("ACCOUNT_VIEW_PAGE_REGISTERED", page.id, addonName)
    return page
end

function AccountView:UnregisterPage(pageID)
    local page = self._pages[pageID]
    if not page or page.internal then return false end
    if Core.Entry and Core.Entry.UnregisterEntriesForPage then Core.Entry:UnregisterEntriesForPage(pageID) end
    if Core.Registry then Core.Registry:ReleaseResource("page", pageID, page.addonName) end
    self._pages[pageID] = nil
    for index = #self._pageOrder, 1, -1 do
        if self._pageOrder[index].id == pageID then table.remove(self._pageOrder, index) end
    end
    if self.frame and self.frame.instances[pageID] then
        self.frame.instances[pageID]:Hide()
        -- A new registration owns a new Create/Refresh lifecycle. Retaining
        -- this slot would silently reuse the previous registration's controls.
        self.frame.instances[pageID] = nil
    end
    if self.activePageID == pageID then self.activePageID = "overview" end
    if self.previewPageID == pageID then self:HidePreview() end
    self:RefreshPage()
    Core.Events:Fire("ACCOUNT_VIEW_PAGE_UNREGISTERED", pageID, page.addonName)
    return true
end

local function PageError(instance, page, errorMessage)
    page.lastError = tostring(errorMessage)
    if not instance.errorText then
        instance.errorText = AddText(instance, "GameFontNormal", nil, { 1, 0.48, 0.5 })
        instance.errorText:SetPoint("TOPLEFT", 20, -20); instance.errorText:SetPoint("TOPRIGHT", -20, -20)
        instance.errorText:SetJustifyV("TOP"); instance.errorText:SetWordWrap(true)
    end
    instance.errorText:SetText(Core:Text("CORE.THIS_PAGE_IS_TEMPORARILY_UNAVAILABLE_N") .. page.lastError)
    instance.errorText:Show()
end

local function CallPage(instance, page, phase, context)
    local callback = phase == Core:Text("CORE.CREATE") and page.Create or page.Refresh
    local ok, errorMessage = xpcall(function() callback(instance, context) end, function(message) return tostring(message) end)
    if not ok then PageError(instance, page, errorMessage); return false end
    if instance.errorText then instance.errorText:Hide() end
    page.lastError = nil
    return true
end

function AccountView:SupportsFieldOrder(page)
    return page and type(page.fieldOrder) == "number" and Core:HasCapability("account-field-order", page.fieldOrder)
end

function AccountView:GetFieldDefinitions(pageID, orderOnly)
    local page = self._pages[pageID]
    if not page then return {} end
    local fields = not orderOnly and page.fields or {}
    local getDefinitions = page.GetFieldDefinitions
    if orderOnly then getDefinitions = page.GetFieldOrderDefinitions end
    if getDefinitions then
        local ok, result = pcall(getDefinitions)
        if not ok then return {}, "field-definitions-error" end
        fields = result
    end
    if type(fields) ~= "table" then return {}, "invalid-field-definitions" end
    local seen = {}
    for _, field in ipairs(fields) do
        if type(field) ~= "table" or type(field.id) ~= "string" or field.id == ""
            or type(field.title) ~= "string" or seen[field.id] then return {}, "invalid-field-definitions" end
        seen[field.id] = true
    end
    for key in pairs(fields) do
        if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > #fields then return {}, "invalid-field-definitions" end
    end
    -- Optional `IsAvailable()` (settings-workbench:2): a field that is not
    -- available right now is absent from the main table, hover and settings.
    local available = {}
    for _, field in ipairs(fields) do
        local keep = true
        if type(field.IsAvailable) == "function" then
            local ok, result = pcall(field.IsAvailable)
            keep = ok and result ~= false
        end
        if keep then available[#available + 1] = field end
    end
    return Copy(available)
end

-- Sort a projection by its registered field IDs without modifying the caller's list.
function AccountView:OrderFields(pageID, fields, getID)
    local saved = Settings().fieldOrders[pageID]
    if type(saved) ~= "table" then return fields end
    local buckets, ordered, remaining = {}, {}, {}
    local known = {}
    for _, id in ipairs(saved) do known[id] = true end
    for _, field in ipairs(fields) do
        local id
        if getID then id = getID(field) else id = field.id end
        if id and known[id] then
            local bucket = buckets[id] or {}
            bucket[#bucket + 1], buckets[id] = field, bucket
        else
            remaining[#remaining + 1] = field
        end
    end
    for _, id in ipairs(saved) do
        for _, field in ipairs(buckets[id] or {}) do ordered[#ordered + 1] = field end
        buckets[id] = nil
    end
    for _, field in ipairs(remaining) do ordered[#ordered + 1] = field end
    return ordered
end

function AccountView:MoveField(pageID, fields, subset, sourceID, targetID, after)
    if sourceID == targetID then return false end
    local ids, positions, moved = {}, {}, {}
    local seen, selected = {}, {}
    local orders = Settings().fieldOrders
    for _, field in ipairs(subset) do selected[field.id] = true end
    local function Add(id)
        if type(id) ~= "string" or seen[id] then return end
        seen[id] = true
        ids[#ids + 1] = id
        if selected[id] then
            positions[#positions + 1] = #ids
            if id ~= sourceID then moved[#moved + 1] = id end
        end
    end
    for _, id in ipairs(type(orders[pageID]) == "table" and orders[pageID] or {}) do Add(id) end
    for _, field in ipairs(fields) do Add(field.id) end
    if not (selected[sourceID] and seen[sourceID]) then return false end
    for index, id in ipairs(moved) do
        if id == targetID then
            table.insert(moved, index + (after and 1 or 0), sourceID)
            local changed
            for offset, position in ipairs(positions) do
                if ids[position] ~= moved[offset] then changed = true end
                ids[position] = moved[offset]
            end
            if not changed then return false end
            orders[pageID] = ids
            self:RefreshPage()
            return true
        end
    end
    return false
end

function AccountView:ResetFieldOrder(pageID)
    Settings().fieldOrders[pageID] = nil
end

function AccountView:GetFieldVisible(pageID, field, overrides)
    local fieldID = type(field) == "table" and field.id or field
    if overrides and overrides[fieldID] ~= nil then
        return overrides[fieldID] == true
    end
    if type(field) ~= "table" then
        for _, definition in ipairs(self:GetFieldDefinitions(pageID)) do if definition.id == fieldID then field = definition; break end end
    end
    local default = type(field) ~= "table" or field.defaultVisible ~= false
    local saved = Settings().fields[pageID] and Settings().fields[pageID][fieldID]
    return saved == nil and default or saved == true
end

function AccountView:SetFieldVisible(pageID, fieldID, visible)
    local fields = Settings().fields
    fields[pageID] = fields[pageID] or {}
    fields[pageID][fieldID] = not not visible
    self:RefreshPage()
end

function AccountView:GetPageViewMode(pageID, modes)
    local saved = Settings().pageViewModes[pageID]
    for _, mode in ipairs(modes or {}) do
        if mode.id == saved then return saved end
    end
    return modes and modes[1] and modes[1].id or nil
end

function AccountView:SetPageViewMode(pageID, modeID)
    local page = self._pages[pageID]
    for _, mode in ipairs(page and page.viewModes or {}) do
        if mode.id == modeID then
            Settings().pageViewModes[pageID] = modeID
            self:RefreshPage()
            return true
        end
    end
    return false
end

local function GetPreviewFieldVisible(page, field)
    local fields = type(page.GetPreviewFields) == "function" and page.GetPreviewFields() or page.previewFields
    return type(fields) == "table" and fields[field.id] == true
end

-- Hover is a projection of the main table: a hover choice for a field that
-- is hidden in the main table is kept in storage but never shown (UI
-- guideline §12).  Fields the page only offers in hover are unaffected.
function AccountView:GetEffectivePreviewFields(page)
    local fields = type(page.GetPreviewFields) == "function" and page.GetPreviewFields() or page.previewFields
    if type(fields) ~= "table" then return fields end
    local effective = {}
    for key, value in pairs(fields) do effective[key] = value end
    for _, field in ipairs(self:GetFieldDefinitions(page.id)) do
        if effective[field.id] == true and not self:GetFieldVisible(page.id, field) then effective[field.id] = false end
    end
    return effective
end

function AccountView:GetVisibleFields(pageID, overrides)
    local visible = {}
    local saved = Settings().fields[pageID] or {}
    for _, field in ipairs(self:GetFieldDefinitions(pageID)) do
        local enabled
        if overrides then enabled = overrides[field.id] end
        if enabled == nil then enabled = saved[field.id] end
        if enabled == true or (enabled == nil and field.defaultVisible ~= false) then
            visible[#visible + 1] = field
        end
    end
    return self:SupportsFieldOrder(self._pages[pageID]) and self:OrderFields(pageID, visible) or visible
end

function AccountView:GetVisibleCharacters(options)
    local hidden = Settings().hiddenCharacters
    local visible = {}
    local roster = options and options.identityOnly and Core.Characters:GetAllCached({ identityOnly = true }) or Core.Characters:GetAllCached()
    for _, character in ipairs(roster) do
        if not hidden[character.id] then visible[#visible + 1] = character end
    end
    return visible
end

-- Compatibility APIs.  All resolution lives in Core.CharacterOrder
-- (character-order:1); these keep their historical shapes.
function AccountView:GetDefaultCharacterSort()
    return Core.CharacterOrder:GetSystem()
end

-- Follow → { mode = "inherit" }.  Override → { mode, direction, pinCurrent }
-- where pinCurrent is the system value (pages never own it).
function AccountView:GetPageCharacterSort(pageID)
    local resolved = Core.CharacterOrder:Resolve(pageID)
    if resolved.source ~= "page" then return { mode = "inherit" } end
    return { mode = resolved.mode, direction = resolved.direction, pinCurrent = resolved.pinCurrent }
end

function AccountView:GetEffectiveCharacterSort(pageID)
    local resolved = Core.CharacterOrder:Resolve(pageID)
    return {
        mode = resolved.mode, direction = resolved.direction, pinCurrent = resolved.pinCurrent,
        inherited = resolved.source == "system", source = resolved.source,
    }
end

function AccountView:SetDefaultCharacterSort(value)
    return Core.CharacterOrder:SetSystem(value)
end

-- pinCurrent is ignored; mode "inherit" (or a value equal to the system
-- order) stores "follow".  Core pages always follow and return nil.
function AccountView:SetPageCharacterSort(pageID, value)
    if not self._pages[pageID] or Core.CharacterOrder:IsInternalPage(pageID) then return nil end
    Core.CharacterOrder:SetPage(pageID, value)
    return self:GetPageCharacterSort(pageID)
end

function AccountView:ResetPageCharacterSort(pageID)
    if not self._pages[pageID] or Core.CharacterOrder:IsInternalPage(pageID) then return false end
    Core.CharacterOrder:FollowSystem(pageID)
    return true
end

function AccountView:GetCustomCharacterOrder()
    local settings = Settings()
    local characters = Core.Characters:GetAllCached({ identityOnly = true })
    local known, order, present = {}, {}, {}
    for _, character in ipairs(characters) do known[character.id] = true end
    for _, characterID in ipairs(Core.CharacterSort:NormalizeOrder(settings.customCharacterOrder)) do
        if known[characterID] then order[#order + 1] = characterID; present[characterID] = true end
    end
    for _, characterID in ipairs(Core.CharacterSort:BuildCustomOrder(characters)) do
        if not present[characterID] then order[#order + 1] = characterID; present[characterID] = true end
    end
    settings.customCharacterOrder = order
    return Copy(order)
end

function AccountView:MoveCustomCharacter(characterID, delta)
    local order, moved = Core.CharacterSort:MoveCharacter(self:GetCustomCharacterOrder(), characterID, delta)
    if not moved then return false end
    Settings().customCharacterOrder = order
    Core.CharacterOrder:NotifyChanged("*", "custom-order")
    return true
end

function AccountView:RebuildCustomCharacterOrder(mode)
    local characters = Core.Characters:GetAllCached({ identityOnly = true })
    if mode == "recent" then
        characters = Core.CharacterSort:Sort(characters, { mode = "recent", direction = "desc" })
        local order = {}
        for _, character in ipairs(characters) do order[#order + 1] = character.id end
        Settings().customCharacterOrder = order
    else
        Settings().customCharacterOrder = Core.CharacterSort:BuildCustomOrder(characters)
    end
    Core.CharacterOrder:NotifyChanged("*", "custom-order")
end

local function DefaultDirection(mode)
    return mode == "name" and "asc" or "desc"
end

-- Header caption candidates from widest to narrowest.  The widest one that
-- fits the width budget is used; the tooltip always carries the full text.
local function SortCaptions(resolved)
    local value = Core.CharacterOrder:FormatValue(resolved)
    if resolved.source == "page" then
        return { Core:Text("CORE.ORDER_HEADER_PAGE", value), Core:Text("CORE.ORDER_HEADER_PAGE_SHORT", value), value }
    end
    return { Core:Text("CORE.ORDER_HEADER_FOLLOW", value), Core:Text("CORE.ORDER_HEADER_FOLLOW_SHORT", value), value }
end

local SORT_BUTTON_MIN, SORT_BUTTON_PADDING = 110, 28
function AccountView:FitSortCaption(resolved, frameWidth)
    local captions = SortCaptions(resolved)
    if FOREVER_SHELL then
        local label = Core:Text("CORE.CHARACTER_SORTING")
        if Core.Locale:GetLanguage() == "en" then
            -- The existing English prefix is shorter than the settings heading.
            label = Core:Text("CORE.SORT"):gsub(":%s*$", "")
        end
        -- Match the dropdown's left inset, arrow gap and right inset.
        local padding = 10 + 6 + Theme:MeasureText(Theme.Font.assist, "v") + 8
        return label, Theme:MeasureText(Theme.Font.body, label) + padding, captions[1]
    end
    local budget = math.max(SORT_BUTTON_MIN, math.floor((tonumber(frameWidth) or 0) * 0.3))
    for _, caption in ipairs(captions) do
        local width = Theme:MeasureText(Theme.Font.body, caption) + SORT_BUTTON_PADDING
        if width <= budget then return caption, math.max(SORT_BUTTON_MIN, width), captions[1] end
    end
    local last = captions[#captions]
    return last, math.max(SORT_BUTTON_MIN, math.min(budget, Theme:MeasureText(Theme.Font.body, last) + SORT_BUTTON_PADDING)), captions[1]
end

local SORT_GAP = FOREVER_SHELL and Theme.Space.xs or 10
local CLOSE_GAP = FOREVER_SHELL and Theme.Space.xxs or 6

function AccountView:UpdateHeaderControls(pageID)
    local frame = self.frame
    if not (frame and frame.sortButton) then return end
    pageID = pageID or self.activePageID or "overview"
    local page = self._pages[pageID]
    local settings = pageID == "settings"
    local label = Core:Text(settings and "NAV.RETURN_TO_MAIN" or "CORE.SETTINGS")
    if frame.settingsButton.label:GetText() ~= label or frame.settingsButton.kind == "default" then
        frame.settingsButton:SetText(label)
        frame.settingsButton:SetWidth(math.max(62, Theme:MeasureText(Theme.Font.body, label) + 18))
        frame.settingsButton.kind = settings and "primary" or "secondary"
        frame.settingsButton:SetState("default")
    end
    local show = not frame.preview and page and not settings and pageID ~= "about" and pageID ~= "release-notes"
    frame.sortButton:SetShown(show)
    if not show then
        frame.sortButton.menu:Hide()
        frame.controls:SetWidth(frame.settingsButton:GetWidth() + frame.close:GetWidth() + CLOSE_GAP)
        return
    end
    local internal = Core.CharacterOrder:IsInternalPage(pageID)
    local resolved = Core.CharacterOrder:Resolve(pageID)
    local systemValue = Core.CharacterOrder:FormatValue(resolved.system)
    local options = { { value = "inherit", label = Core:Text("CORE.ORDER_FOLLOW_OPTION", systemValue) } }
    if internal then
        -- Core pages always use the system order.  Changing it is a global
        -- decision, so it happens in Settings rather than silently here.
        options[2] = { value = "open-settings", label = Core:Text("CORE.ORDER_OPEN_SETTINGS") }
    else
        for _, mode in ipairs(SORT_MODES) do
            if mode == "custom" then
                options[#options + 1] = { value = mode, label = SORT_LABELS[mode], mode = mode }
            else
                for _, direction in ipairs({ DefaultDirection(mode), DefaultDirection(mode) == "asc" and "desc" or "asc" }) do
                    local caption = SORT_LABELS[mode] .. " · " .. Core:Text(direction == "asc" and "CORE.ASCENDING" or "CORE.DESCENDING")
                    options[#options + 1] = { value = mode .. ":" .. direction, label = caption, mode = mode, direction = direction }
                end
            end
        end
    end
    local current = "inherit"
    if resolved.source == "page" then current = resolved.mode == "custom" and "custom" or (resolved.mode .. ":" .. resolved.direction) end
    local button = frame.sortButton
    if button.pageID ~= pageID then button.menu:Hide(); button.pageID = pageID end
    button:SetOptions(options)
    button:SetValue(current)
    local caption, width, fullCaption = self:FitSortCaption(resolved, frame:GetWidth())
    button:SetText(caption)
    button:SetWidth(width)
    button.sortCaption, button.sortSource = fullCaption, resolved.source
    button:SetOnValueChanged(function(value, option)
        if value == "open-settings" then
            button:SetValue("inherit")
            self:ShowSettings("ordering")
            return
        end
        -- SetValue writes the option label even when reselecting emits no refresh.
        if FOREVER_SHELL then button:SetText(caption) end
        if internal then return end
        if value == "inherit" then Core.CharacterOrder:FollowSystem(pageID); return end
        Core.CharacterOrder:SetPage(pageID, { mode = option.mode, direction = option.direction })
    end)
    if frame.controls and frame.settingsButton and frame.close then
        frame.controls:SetWidth(frame.sortButton:GetWidth() + frame.settingsButton:GetWidth() + frame.close:GetWidth() + SORT_GAP + CLOSE_GAP)
    end
    frame.sortButton.sortDescription = Core:Text(internal and "CORE.ORDER_TIP_INTERNAL"
        or (resolved.source == "page" and "CORE.ORDER_TIP_PAGE" or "CORE.ORDER_TIP_FOLLOW"))
end

local function ReportSnapshotReadFailure(page, errorMessage)
    if page.snapshotReadReported then return end
    page.snapshotReadReported = true
    Core:Print(Core:Text("CORE.ACCOUNT_PAGE_161") .. tostring(page.title or page.id) .. Core:Text("CORE.COULD_NOT_READ_CHARACTER_SNAPSHOTS") .. errorMessage)
end

local function GetScopeDefinition(page, characters, preview)
    if type(page) == "table" and page.scope and page.scope.mode == "realms" then
        if (page.scope.previewOnly and not preview) or (page.scope.mainOnly and preview) then return nil end
        local current = Core.Characters:GetCurrent({ identityOnly = true })
        local native = not current and Core.Client and Core.Client:ReadNameRealm()
        local currentRealm = (current and current.realm) or (native and native.realm) or "Unknown"
        -- A realmless client (Forever reads GetRealmName as "") has no realm
        -- to scope by: characters observed before and after that change must
        -- share one roster, so only the account-wide value is offered.
        local live = Core.Client and Core.Client:ReadNameRealm()
        if live and live.realm == nil then
            local allTitle = page.scope.allTitle or Core:Text("CORE.ALL_REALMS")
            return { default = "all", values = { { id = "all", title = allTitle } }, mode = "realms" }
        end
        local realms = {}
        characters = characters or Core.Characters:GetAllCached()
        local readBatch = page.scope.GetSnapshotCharacters
        if readBatch then
            local ok, result = xpcall(function() return readBatch(characters) end, tostring)
            if not ok then ReportSnapshotReadFailure(page, result) end
            characters = ok and type(result) == "table" and result or {}
        end
        for _, character in ipairs(characters) do
            local admitted = true
            if not readBatch and type(page.HasCharacterSnapshot) == "function" then
                local ok, result = xpcall(function() return page.HasCharacterSnapshot(character) end, function(message) return tostring(message) end)
                admitted = ok and result == true
                if not ok then ReportSnapshotReadFailure(page, result) end
            end
            if admitted and character.realm and character.realm ~= "" then realms[character.realm] = true end
        end
        -- Keep the current realm first only when this page has an admitted
        -- character there; empty realm buttons are deliberately not rendered.
        local currentAdmitted = realms[currentRealm] == true
        local others = {}
        for realm in pairs(realms) do if realm ~= currentRealm then others[#others + 1] = realm end end
        table.sort(others)
        local values = {}
        if currentAdmitted then values[#values + 1] = { id = "realm:" .. currentRealm, title = currentRealm } end
        for _, realm in ipairs(others) do values[#values + 1] = { id = "realm:" .. realm, title = realm } end
        values[#values + 1] = { id = "all", title = page.scope.allTitle or Core:Text("CORE.ALL_REALMS") }
        return { default = currentAdmitted and ("realm:" .. currentRealm) or "all", values = values, mode = "realms" }
    end
    return type(page) == "table" and type(page.scope) == "table" and page.scope or nil
end

local function IsKnownScope(scopeDefinition, scopeID)
    for _, value in ipairs(scopeDefinition and scopeDefinition.values or {}) do
        if value.id == scopeID then return true end
    end
    return false
end

function AccountView:GetPageScope(pageID, scopeDefinition)
    local page = self._pages[pageID]
    local preview = self.frame and self.frame.preview and self.previewPageID == pageID
    scopeDefinition = scopeDefinition or GetScopeDefinition(page, self:GetVisibleCharacters(), preview)
    if not scopeDefinition then return nil end
    local saved = scopeDefinition.mode == "realms" and self._sessionRealmScope or self._sessionPageScopes[pageID]
    if IsKnownScope(scopeDefinition, saved) then return saved end
    return scopeDefinition.default
end

function AccountView:SetPageScope(pageID, scopeID)
    local page = self._pages[pageID]
    local preview = self.frame and self.frame.preview and self.previewPageID == pageID
    local scopeDefinition = GetScopeDefinition(page, self:GetVisibleCharacters(), preview)
    if not scopeDefinition or not IsKnownScope(scopeDefinition, scopeID) then return false end
    if scopeDefinition.mode == "realms" then self._sessionRealmScope = scopeID else self._sessionPageScopes[pageID] = scopeID end
    if self.frame and self.frame.preview and self.previewPageID == pageID then
        -- Scope can materially change the number of matrix columns.  Reopen
        -- the same preview against its original anchor so both dimensions and
        -- edge clamping are recomputed before the page is rendered again.
        -- A scope selection changes the preview's data set even when its
        -- page and entry anchor are unchanged.  Force a rebuild; otherwise
        -- ShowPreview's same-page fast path returns before the new range is
        -- rendered.
        self:ShowPreview(pageID, self.previewAnchor, true)
    elseif self.activePageID == pageID then
        self:ShowPage(pageID)
    end
    return true
end

function AccountView:SetCharacterHidden(characterID, hidden)
    local nextHidden = not not hidden
    local changed = (Settings().hiddenCharacters[characterID] == true) ~= nextHidden
    Settings().hiddenCharacters[characterID] = nextHidden
    self:RefreshPage()
    if changed then Core.Events:FireIsolated("ACCOUNT_VIEW_CHARACTERS_CHANGED", { reason = "visibility", characterID = characterID }) end
end

local function GetScopeControlMetrics(scope, selectedScope)
    if not (scope and #scope.values > 2) then return nil end
    local realms, allValue = {}, nil
    for _, value in ipairs(scope.values) do
        if value.id == "all" then allValue = value else realms[#realms + 1] = value end
    end
    local current = realms[1]
    if not current or not allValue then return nil end
    local selectedOther
    for index = 2, #realms do if realms[index].id == selectedScope then selectedOther = realms[index]; break end end
    local currentWidth = math.max(88, Theme:MeasureText(Theme.Font.assist, current.title) + 24)
    local otherCount = math.max(0, #realms - 1)
    local directOther = otherCount == 1 and realms[2] or nil
    local otherTitle = directOther and directOther.title or (selectedOther and selectedOther.title or Core:Text("CORE.OTHER_V"))
    local otherWidth = math.max(82, Theme:MeasureText(Theme.Font.assist, otherTitle) + 24)
    local allWidth = math.max(72, Theme:MeasureText(Theme.Font.assist, allValue.title) + 24)
    return {
        current = current, allValue = allValue, selectedOther = selectedOther, directOther = directOther,
        currentWidth = currentWidth, otherWidth = otherWidth, allWidth = allWidth,
        otherTitle = otherTitle, width = currentWidth + otherWidth + allWidth + Theme.Space.xs * 2,
    }
end

local function RefreshScopeBar(frame, context)
    local scope, bar = context.scopeDefinition, frame.scopeBar
    local pageAllowsScope = not (context.page and type(context.page.ShowScopeBar) == "function")
        or context.page.ShowScopeBar(context) ~= false
    frame.scopeOwnRow = false
    if not (pageAllowsScope and scope and #scope.values > 2) then
        bar:Hide()
        if bar.menu then bar.menu:Hide() end
        frame.compactTitle = false
        return false
    end
    -- A server range is never a linear strip of realm buttons.  It is the
    -- responsive three-control selector required by the window contract:
    -- current realm, an explicit Other menu, and All realms.
    local scopeMetrics = GetScopeControlMetrics(scope, context.scope)
    if not scopeMetrics then bar:Hide(); return false end
    local current, allValue = scopeMetrics.current, scopeMetrics.allValue
    local selectedOther, directOther = scopeMetrics.selectedOther, scopeMetrics.directOther
    local currentWidth, otherWidth, allWidth = scopeMetrics.currentWidth, scopeMetrics.otherWidth, scopeMetrics.allWidth
    local otherTitle, barWidth = scopeMetrics.otherTitle, scopeMetrics.width
    local titleWidth = Theme:MeasureText(Theme.Font.title, context.page.title) + Theme.Space.md
    frame.scopeOwnRow = not frame.preview and barWidth + frame.controls:GetWidth() + titleWidth + Theme.Space.sm * 3 > frame:GetWidth()
    if frame.scopeOwnRow then
        local budget = frame:GetWidth() - ShellMetrics(false, frame.nav:GetWidth()) - Theme.Space.xs * 4
        local scale = math.min(1, math.max(3, budget) / (currentWidth + otherWidth + allWidth))
        currentWidth = math.max(1, math.floor(currentWidth * scale))
        otherWidth = math.max(1, math.floor(otherWidth * scale))
        allWidth = math.max(1, math.floor(allWidth * scale))
        barWidth = currentWidth + otherWidth + allWidth + Theme.Space.xs * 2
    end
    bar.current = bar.current or Theme:CreateButton(bar, currentWidth, "", "secondary")
    bar.other = bar.other or Theme:CreateButton(bar, otherWidth, "", "secondary")
    bar.all = bar.all or Theme:CreateButton(bar, allWidth, "", "secondary")
    bar:ClearAllPoints(); bar:SetSize(barWidth, Theme.Size.standard)
    if frame.preview then
        -- No hidden normal controls may reserve title-bar space in a preview.
        bar:SetPoint("RIGHT", frame.titleBar, "RIGHT", -Theme.Space.sm, 0)
    elseif frame.scopeOwnRow then
        bar:SetPoint("TOPLEFT", frame.content, "TOPLEFT", Theme.Space.xs, -Theme.Space.xxs)
    else
        bar:SetPoint("RIGHT", frame.controls, "LEFT", -Theme.Space.sm, 0)
    end
    bar.current:SetSize(currentWidth, Theme.Size.standard); bar.current:ClearAllPoints(); bar.current:SetPoint("LEFT", bar, "LEFT", 0, 0)
    bar.other:SetSize(otherWidth, Theme.Size.standard); bar.other:ClearAllPoints(); bar.other:SetPoint("LEFT", bar.current, "RIGHT", Theme.Space.xs, 0)
    bar.all:SetSize(allWidth, Theme.Size.standard); bar.all:ClearAllPoints(); bar.all:SetPoint("LEFT", bar.other, "RIGHT", Theme.Space.xs, 0)
    bar.current:SetText(current.title); bar.current:SetState(context.scope == current.id and "selected" or "default")
    bar.other:SetText(otherTitle); bar.other:SetState(selectedOther and "selected" or "default")
    bar.all:SetText(allValue.title); bar.all:SetState(context.scope == allValue.id and "selected" or "default")
    bar.current:SetScript("OnClick", function() if bar.menu then bar.menu:Hide() end; context:SetScope(current.id) end)
    bar.all:SetScript("OnClick", function() if bar.menu then bar.menu:Hide() end; context:SetScope(allValue.id) end)
    -- The realm menu must belong to the account frame.  A UIParent popup is
    -- outside hover-preview hit testing, so entering it immediately closes
    -- the preview before an option can receive its click.
    bar.menu = bar.menu or CreateFrame("Frame", nil, frame, "BackdropTemplate")
    bar.menu:SetFrameStrata(frame:GetFrameStrata() or "DIALOG")
    bar.menu:SetFrameLevel((frame:GetFrameLevel() or 0) + 30)
    bar.menu:SetToplevel(true)
    bar.menu:EnableMouse(true)
    Theme:ApplyPixelBackdrop(bar.menu)
    bar.menu:SetBackdropColor(COLORS.panel[1], COLORS.panel[2], COLORS.panel[3], 1)
    bar.menu:SetBackdropBorderColor(COLORS.line[1], COLORS.line[2], COLORS.line[3], COLORS.line[4])
    bar.menu.buttons = bar.menu.buttons or {}
    local function ToggleOtherMenu()
        if bar.menu:IsShown() then bar.menu:Hide(); return end
        bar.menu:ClearAllPoints(); bar.menu:SetPoint("TOPRIGHT", bar.other, "BOTTOMRIGHT", 0, -Theme.Space.xxs)
        local width = otherWidth
        local realms = {}
        for _, value in ipairs(scope.values) do if value.id ~= "all" then realms[#realms + 1] = value end end
        for index = 2, #realms do width = math.max(width, Theme:MeasureText(Theme.Font.assist, realms[index].title) + 24) end
        bar.menu:SetSize(width, math.max(1, #realms - 1) * Theme.Size.standard + Theme.Space.xxs * 2)
        for index = 2, #realms do
            local option = bar.menu.buttons[index - 1] or Theme:CreateButton(bar.menu, width - Theme.Space.xs, "", "secondary")
            bar.menu.buttons[index - 1] = option
            option:SetFrameLevel((bar.menu:GetFrameLevel() or 0) + 1)
            option:SetSize(width - Theme.Space.xs, Theme.Size.standard); option:ClearAllPoints(); option:SetPoint("TOPLEFT", bar.menu, "TOPLEFT", Theme.Space.xxs, -Theme.Space.xxs - (index - 2) * Theme.Size.standard)
            option:SetText(realms[index].title); option:SetState(realms[index].id == context.scope and "selected" or "default")
            local scopeID = realms[index].id
            option:SetScript("OnClick", function() bar.menu:Hide(); context:SetScope(scopeID) end); option:Show()
        end
        for index = #realms, #bar.menu.buttons do bar.menu.buttons[index]:Hide() end
        bar.menu:Show()
    end
    if directOther then
        -- A single alternative realm is a direct range switch, not a menu.
        bar.other:SetScript("OnClick", function()
            if bar.menu then bar.menu:Hide() end
            context:SetScope(directOther.id)
        end)
    else
        bar.other:SetScript("OnClick", ToggleOtherMenu)
    end
    bar.current:Show(); bar.other:Show(); bar.all:Show()
    for _, control in ipairs(bar.buttons) do control:Hide() end
    frame.compactTitle = not frame.scopeOwnRow and (frame.titleBar:GetWidth() or 0) < (barWidth + (frame.preview and 72 or 330))
    bar:Show()
    return frame.scopeOwnRow
end

-- The account shell can contain secure action controls supplied by a business
-- page.  A normal Lua Frame:Hide() is therefore blocked once combat starts.
-- This state handler runs the visibility change in WoW's secure environment.
function AccountView:EnsureCombatWindowHider()
    if self.combatWindowHider or not self.frame or (Core.Client:IsInCombat()) then return end
    local hider = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    hider:SetFrameRef("accountFrame", self.frame)
    hider:SetAttribute("_onstate-combat", [[
        local accountFrame = self:GetFrameRef("accountFrame")
        if newstate == 1 or newstate == "1" then
            local restoreWindow = accountFrame:IsShown()
                and (accountFrame:GetAttribute("isHoverPreview") ~= "1"
                    or accountFrame:GetAttribute("restoreMainAfterPreview") == "1")
            self:SetAttribute("restoreWindow", restoreWindow and 1 or nil)
            accountFrame:Hide()
        elseif self:GetAttribute("restoreWindow") == 1 then
            self:SetAttribute("restoreWindow", nil)
            accountFrame:Show()
        end
    ]])
    if not Core.Client:RegisterCombatDriver(hider) then return end
    self.combatWindowHider = hider
end

function AccountView:CreateFrame()
    if self.frame then return self.frame end
    -- The secure driver must be able to operate on the shell even when the
    -- current page has no secure action buttons of its own.
    local frame = CreateFrame("Frame", "YiboCoreAccountView", UIParent, "BackdropTemplate,SecureHandlerBaseTemplate")
    local width, height, bounds = MainWindowSize()
    frame:SetSize(width, height)
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", bounds.left, bounds.top - UIParent:GetHeight())
    frame:SetMovable(true)
    -- The grip applies Core's bounds while the same shell also hosts the natural-size preview.
    frame:SetResizable(true)
    SetResizeBounds(frame, 1, 1, ScreenBounds())
    frame:SetClampedToScreen(true)
    UpdateWindowClamp(frame, frame:GetHeight())
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", BeginWindowDrag)
    frame:SetScript("OnDragStop", FinishWindowDrag)
    frame:SetScript("OnSizeChanged", function(self, _, height)
        UpdateWindowClamp(self, height)
    end)
    frame:SetScript("OnShow", function(self)
        if not self.preview then self:Raise() end
    end)
    frame:SetScript("OnHide", function(self)
        FinishWindowResize(self, false)
        FinishWindowDrag(self)
        if self.scopeBar and self.scopeBar.menu then self.scopeBar.menu:Hide() end
        -- UISpecialFrames closes the frame directly.  A hover preview must
        -- therefore restore its normal shell here as well, otherwise the next
        -- ordinary open would inherit tooltip layout and strata.
        if self.preview then
            self.preview = false
            AccountView.previewPageID, AccountView.previewPageOptions, AccountView.previewAnchor = nil, nil, nil
            if Core.Client:IsInCombat() then
                AccountView._restoreLayoutAfterCombat = true
            else
                AccountView:ApplyNormalLayout()
            end
        elseif not Core.Client:IsInCombat() then
            -- A real close ends this browsing session.  Keep durable display
            -- preferences in SavedVariables, but discard navigation and the
            -- shared, window-only role filters/scopes.
            wipe(AccountView._navigationHistory)
            wipe(AccountView._sessionPageCharacterFilters)
            wipe(AccountView._sessionPageScopes)
            wipe(AccountView._sessionArchiveFilters)
            AccountView._sessionRealmScope = "all"
            AccountView.activePageID = nil
            AccountView.settingsTargetPageID = nil
            AccountView.activePageOptions = nil
            AccountView._activeNavigationState = nil
            AccountView._settingsReturnPageID = nil
        end
        if not (Core.Client:IsInCombat()) then
            self:SetAttribute("isHoverPreview", nil)
            self:SetAttribute("restoreMainAfterPreview", nil)
        end
    end)
    Theme:ApplyPixelBackdrop(frame)
    frame:SetBackdropColor(COLORS.bg[1], COLORS.bg[2], COLORS.bg[3], COLORS.bg[4])
    frame:SetBackdropBorderColor(COLORS.line[1], COLORS.line[2], COLORS.line[3], COLORS.line[4])

    -- Keep the shell header in its own, higher frame level.  Page instances
    -- are child frames of `content` and can otherwise cover shell regions
    -- when a page is rebuilt or switched into preview mode.
    frame.titleBar = CreateFrame("Frame", nil, frame)
    frame.titleBar:SetPoint("TOPLEFT", 1, -1)
    frame.titleBar:SetPoint("TOPRIGHT", -1, -1)
    frame.titleBar:SetHeight(Theme.Geometry.titleBar)
    frame.titleBar:SetFrameLevel(frame:GetFrameLevel() + 10)
    frame.titleBar:EnableMouse(true); frame.titleBar:RegisterForDrag("LeftButton")
    frame.titleBar:SetScript("OnDragStart", function() BeginWindowDrag(frame) end)
    frame.titleBar:SetScript("OnDragStop", function() FinishWindowDrag(frame) end)
    frame.top = frame.titleBar:CreateTexture(nil, "BACKGROUND")
    frame.top:SetAllPoints()
    frame.top:SetColorTexture(COLORS.chrome[1], COLORS.chrome[2], COLORS.chrome[3], COLORS.chrome[4])
    frame.brand = AddText(frame.titleBar, "GameFontNormalLarge", nil, COLORS.accent)
    frame.brand:Hide()
    frame.title = AddText(frame.titleBar, "GameFontNormalLarge", nil, COLORS.text)
    frame.title:SetPoint("LEFT", frame.titleBar, "LEFT", 16, 0); frame.title:SetText(Core:Text("CORE.ACCOUNT_OVERVIEW"))
    frame.pageIcon = frame.titleBar:CreateTexture(nil, "ARTWORK")
    frame.pageIcon:SetSize(22, 22); frame.pageIcon:SetPoint("LEFT", frame.titleBar, "LEFT", 16, 0); frame.pageIcon:Hide()
    frame.identityHit = CreateFrame("Frame", nil, frame.titleBar)
    frame.identityHit:SetPoint("TOPLEFT", frame.titleBar, "TOPLEFT", 0, 0)
    frame.identityHit:SetPoint("BOTTOMLEFT", frame.titleBar, "BOTTOMLEFT", 0, 0)
    frame.identityHit:SetWidth(1); frame.identityHit:EnableMouse(true); frame.identityHit:RegisterForDrag("LeftButton")
    frame.identityHit:SetScript("OnDragStart", function() BeginWindowDrag(frame) end)
    frame.identityHit:SetScript("OnDragStop", function() FinishWindowDrag(frame) end)
    frame.version = AddText(frame.titleBar, "GameFontNormalSmall", Theme.Font.meta, COLORS.muted)
    frame.version:SetPoint("BOTTOMLEFT", frame.title, "BOTTOMRIGHT", 7, 1); frame.version:SetText("v?")
    frame.subtitle = AddText(frame.titleBar, "GameFontNormalSmall", nil, COLORS.muted)
    frame.subtitle:SetPoint("BOTTOMLEFT", frame.version, "BOTTOMRIGHT", 12, 1); frame.subtitle:SetText(Core:Text("CORE.CHARACTER_STATUS"))
    frame.controls = CreateFrame("Frame", nil, frame.titleBar)
    frame.controls:SetSize(256, Theme.Size.standard)
    frame.controls:SetPoint("RIGHT", frame.titleBar, "RIGHT", -Theme.Space.xs, 0)
    frame.sortButton = Theme:CreateDropdown(frame.controls, 150)
    frame.sortButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(self.sortCaption or self.label:GetText() or Core:Text("CORE.CHARACTER_SORTING"), COLORS.text[1], COLORS.text[2], COLORS.text[3])
        GameTooltip:AddLine(self.sortDescription or "", COLORS.muted[1], COLORS.muted[2], COLORS.muted[3], true)
        GameTooltip:Show()
    end)
    frame.sortButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.settingsButton = CreateChromeButton(frame.controls, 62, Theme.Size.standard, Core:Text("CORE.SETTINGS"))
    frame.sortButton:SetPoint("RIGHT", frame.settingsButton, "LEFT", -SORT_GAP, 0)
    frame.settingsButton:SetScript("OnClick", function()
        if AccountView.activePageID == "settings" then
            AccountView:ReturnToMain()
        else
            AccountView:ShowSettings()
        end
    end)
    frame.close = CreateChromeButton(frame.controls, 28, Theme.Size.standard, "×", false)
    frame.close:SetPoint("RIGHT", frame.controls, "RIGHT")
    frame.settingsButton:SetPoint("RIGHT", frame.close, "LEFT", -CLOSE_GAP, 0)
    frame.close.label:SetFont(STANDARD_TEXT_FONT, Theme.Font.section)
    frame.controls:SetWidth(frame.sortButton:GetWidth() + frame.settingsButton:GetWidth() + frame.close:GetWidth() + SORT_GAP + CLOSE_GAP)
    -- Closing is an icon affordance, not a destructive text action.  Keep it
    -- visually light beside Settings instead of showing a second red button.
    frame.close.SetState = function(control)
        control:SetBackdropColor(0, 0, 0, 0)
        control:SetBackdropBorderColor(0, 0, 0, 0)
        control.label:SetTextColor(unpack(COLORS.muted))
    end
    frame.close:SetState()
    frame.close:SetScript("OnEnter", function(control) control.label:SetTextColor(COLORS.text[1], COLORS.text[2], COLORS.text[3]) end)
    frame.close:SetScript("OnLeave", function(control) control:SetState() end)
    frame.close:SetScript("OnClick", function() frame:Hide() end)
    frame.resizeGrip = CreateWindowResizeGrip(frame)
    frame.nav = CreateFrame("Frame", nil, frame)
    frame.nav:SetPoint("TOPLEFT", 1, -(Theme.Geometry.titleBar + 1)); frame.nav:SetPoint("BOTTOMLEFT", 1, 1); frame.nav:SetWidth(Theme:GetNavigationWidth())
    frame.nav.bg = frame.nav:CreateTexture(nil, "BACKGROUND"); frame.nav.bg:SetAllPoints(); frame.nav.bg:SetColorTexture(COLORS.nav[1], COLORS.nav[2], COLORS.nav[3], COLORS.nav[4])
    frame.navScroll = Theme:CreateScrollFrame(frame.nav)
    frame.navScroll:SetPoint("TOPLEFT", frame.nav, "TOPLEFT")
    frame.navScroll:SetPoint("BOTTOMRIGHT", frame.nav, "BOTTOMRIGHT")
    frame.navToggle = Theme:CreateButton(frame.nav, Theme.Size.standard, "", "disclosure")
    frame.navToggle:SetPoint("BOTTOMLEFT", Theme.Space.xs, Theme.Space.xxs)
    frame.navToggle:SetPoint("BOTTOMRIGHT", -Theme.Space.xs, Theme.Space.xxs)
    frame.navToggle:SetScript("OnClick", function()
        if Core.Client:IsInCombat() then return end
        local settings = Settings()
        settings.navigationCollapsed = not settings.navigationCollapsed
        AccountView:RefreshPage()
    end)
    frame.navContent = CreateFrame("Frame", nil, frame.navScroll)
    frame.navContent:SetPoint("TOPLEFT", frame.navScroll, "TOPLEFT")
    frame.navScroll:SetScrollChild(frame.navContent)
    frame.content = CreateFrame("Frame", nil, frame)
    frame.content:SetPoint("TOPLEFT", frame.nav, "TOPRIGHT", 1, 0); frame.content:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.columnPagerFooter = CreateFrame("Frame", nil, frame.content)
    frame.columnPagerFooter:SetPoint("BOTTOMLEFT", Theme.Space.xs, Theme.Space.xs)
    frame.columnPagerFooter:SetPoint("BOTTOMRIGHT", -Theme.Space.xs, Theme.Space.xs)
    frame.columnPagerFooter:SetHeight(Theme.Size.compact)
    frame.columnPagerFooter:Hide()
    frame.scopeBar = CreateFrame("Frame", nil, frame.titleBar)
    frame.scopeBar:SetSize(1, Theme.Size.standard); frame.scopeBar.buttons = {}; frame.scopeBar:Hide()
    frame.navButtons, frame.instances = {}, {}
    frame:Hide()
    if UISpecialFrames then
        local registered = false
        for _, frameName in ipairs(UISpecialFrames) do if frameName == "YiboCoreAccountView" then registered = true; break end end
        if not registered then tinsert(UISpecialFrames, "YiboCoreAccountView") end
    end
    self.frame = frame
    self:EnsureCombatWindowHider()
    return frame
end

local UNGROUPED_NAVIGATION = { title = "NAV.OTHER" }
-- Group by the player's purpose. See Docs/UI视觉系统与页面准则.md for placement rules.
local NAVIGATION_GROUPS = {
    { title = "NAV.ACCOUNT", pages = { "overview", "characters" },
        addons = { YiboBuilds = true, YiboRoster = true } },
    { title = "NAV.ACTIONS", addons = { YiboQuestBlocker = true, YiboTaskHub = true, YiboTodo = true } },
    { title = "NAV.PROGRESS",
        addons = { YiboAltoBoss = true, YiboHunterPets = true, YiboLegacy = true, YiboLegendary = true, YiboReputation = true } },
    { title = "NAV.RESOURCES", addons = { YiboCrafting = true, YiboCurrency = true, YiboMail = true, YiboVault = true } },
    { title = "NAV.COLLECTIONS", addons = { YiboBeastPaths = true, YiboMounts = true, YiboTransmog = true } },
    UNGROUPED_NAVIGATION,
    { title = "NAV.HELP", pages = { "help", "release-notes", "about" } },
}

local NAVIGATION_ICONS = {
    overview = CORE_ICON,
    characters = "Interface\\Icons\\INV_Misc_Book_11",
    help = "Interface\\Icons\\INV_Misc_QuestionMark",
    about = "Interface\\Icons\\INV_Misc_Note_01",
    ["release-notes"] = "Interface\\Icons\\INV_Scroll_03",
}

local function NavigationGroup(page)
    for _, group in ipairs(NAVIGATION_GROUPS) do
        if group.addons and group.addons[page.addonName] then return group end
        for _, pageID in ipairs(group.pages or {}) do
            if pageID == page.id then return group end
        end
    end
    return UNGROUPED_NAVIGATION
end

local function NavigationIcon(page, settings)
    local icon = BusinessIcon(page, settings)
    if icon then return icon end
    if not settings then return NAVIGATION_ICONS[page.id] or NAVIGATION_ICONS.overview end
end

local function NavigationPages(activePageID)
    local pages = {}
    if activePageID == "settings" then
        -- The group title is only a header; it opens 常规 but is never shown
        -- as the selected page (settings-workbench:2).
        pages[#pages + 1] = { id = "settings-core-heading", title = Core:Text("SETTINGS.NAV_CORE_GROUP"), settingsTargetID = "general", coreHeading = true }
        for _, item in ipairs(AccountView.CORE_SETTINGS_PAGES) do
            pages[#pages + 1] = { id = "settings-" .. item.id, title = Core:Text(item.titleKey), settingsTargetID = item.id, coreChild = true }
        end
        local businessSettings = {}
        for _, page in ipairs(AccountView._pageOrder) do
            if not page.internal and not page.hideFromSettings then businessSettings[#businessSettings + 1] = { id = "settings-" .. page.id, title = page.title, settingsTargetID = page.id, addonName = page.addonName or page.id, icon = page.icon } end
        end
        for _, panel in ipairs(Core:GetRegisteredSettingsPanels()) do
            businessSettings[#businessSettings + 1] = { id = "addon-settings:" .. panel.id, title = panel.title, settingsTargetID = "addon-settings:" .. panel.id, addonName = panel.addonName, icon = panel.icon }
        end
        table.sort(businessSettings, function(left, right) return left.addonName < right.addonName end)
        for _, item in ipairs(businessSettings) do pages[#pages + 1] = item end
    else
        local groups = {}
        for _, group in ipairs(NAVIGATION_GROUPS) do
            local groupPages = {}
            for _, pageID in ipairs(group.pages or {}) do
                groupPages[#groupPages + 1] = AccountView._pages[pageID]
            end
            groups[group] = groupPages
        end
        for _, page in ipairs(AccountView._pageOrder) do
            if not page.internal and PageEnabled(page) then
                local group = groups[NavigationGroup(page)]
                group[#group + 1] = page
            end
        end
        for _, addon in ipairs(Core.AddonCatalog or {}) do
            local pageID = addon.accountPageID
            if pageID and not AccountView._pages[pageID] and Settings().pages[pageID] ~= false then
                local status = Core.AddonStatus:Get(addon.name, addon.installName)
                local page = { id = pageID, addonName = addon.name, title = addon.title, icon = addon.icon,
                    discovery = true, discoveryState = status.state }
                local group = groups[NavigationGroup(page)]
                group[#group + 1] = page
            end
        end
        for _, group in ipairs(NAVIGATION_GROUPS) do
            local groupPages, businessPages = groups[group], {}
            local fixedCount = #(group.pages or {})
            for index = fixedCount + 1, #groupPages do businessPages[#businessPages + 1] = groupPages[index] end
            table.sort(businessPages, SortPages)
            for index = 1, fixedCount do pages[#pages + 1] = groupPages[index] end
            for _, page in ipairs(businessPages) do pages[#pages + 1] = page end
        end
    end
    return pages
end

local NAV_HEADING_FONT = FOREVER_SHELL and Theme.Font.meta or Theme.Font.assist
local NAV_ICON_SIZE = 22
local NAV_TOGGLE_HEIGHT = Theme.Size.standard + Theme.Space.xs
local NAV_CELL = Theme.Size.standard + Theme.Geometry.compactNavigationGap

local function NavigationLayout(pageID, windowHeight)
    local pages = NavigationPages(pageID)
    local settings = pageID == "settings"
    local compact = not settings and Settings().navigationCollapsed == true
    local toggleHeight = settings and 0 or NAV_TOGGLE_HEIGHT
    local viewportHeight = windowHeight - Theme.Geometry.titleBar - toggleHeight - 2
    local columns = compact and #pages * NAV_CELL + Theme.Space.xs > viewportHeight and 2 or 1
    local height = compact and Theme.Size.standard or Theme.Size.compact
    local step = height + (compact and Theme.Geometry.compactNavigationGap or 0)
    local y = Theme.Geometry.mainInset
    local rows, headings = {}, {}
    local headingHeight = NAV_HEADING_FONT + Theme.Space.xxs
    local gap = Theme.Space.sm
    if not compact and not settings then
        local lastGroup
        for index, page in ipairs(pages) do
            local group = NavigationGroup(page)
            if group ~= lastGroup then
                headings[#headings + 1] = { title = Core:Text(group.title), first = index }
                lastGroup = group
            end
        end
        if FOREVER_SHELL and #headings > 1 then
            -- Reserve every row and both insets before spending space on group gaps.
            local spare = viewportHeight - 2 * y - #pages * step - #headings * headingHeight
            local perGap = spare / (#headings - 1)
            if perGap < Theme.Space.xs then gap = Theme.Space.xxs
            elseif perGap < Theme.Space.sm then gap = Theme.Space.xs end
        end
    end
    local nextHeading = 1
    for index = 1, #pages do
        local heading = headings[nextHeading]
        if heading and heading.first == index then
            if nextHeading > 1 then y = y + gap end
            heading.y = y
            y = y + headingHeight
            nextHeading = nextHeading + 1
        end
        rows[index] = { y = y, column = (index - 1) % columns }
        if index % columns == 0 or index == #pages then y = y + step end
    end
    local contentHeight = y + Theme.Geometry.mainInset
    local gutter = contentHeight > viewportHeight and Theme.Geometry.scrollbarGutter or 0
    return {
        pages = pages, rows = rows, headings = headings, height = height,
        settings = settings, compact = compact, columns = columns,
        toggleHeight = toggleHeight, contentHeight = contentHeight, gutter = gutter,
    }
end

local function MainNavigationWidth(layout)
    if layout.compact then return layout.columns * NAV_CELL + Theme.Space.xs + layout.gutter end
    local measured = Theme.Geometry.navigation
    for _, mode in ipairs({ "overview", "settings" }) do
        for _, item in ipairs(NavigationPages(mode)) do
            local settings = mode == "settings"
            local inset = settings and not item.addonName and 40 or NAV_ICON_SIZE + 44
            measured = math.max(measured, Theme:MeasureText(settings and Theme.Font.assist or Theme.Font.body, item.title) + inset)
        end
    end
    local safeWidth = ScreenBounds()
    return math.min(measured, Theme.Geometry.accountNavigationMax, math.max(1, math.floor(safeWidth / 3)))
end

function AccountView:ApplyPageSize(page, context)
    local frame = self:CreateFrame()
    if frame.preview then return end
    local width, height, bounds = MainWindowSize(frame)
    local navWidth = MainNavigationWidth(NavigationLayout(page and page.id or self.activePageID, height))
    AnchorMainWindow(frame, bounds)
    if math.abs(frame.nav:GetWidth() - navWidth) > 0.01 then frame.nav:SetWidth(navWidth) end
    if math.abs(frame:GetWidth() - width) > 0.01 or math.abs(frame:GetHeight() - height) > 0.01 then
        SetResizeBounds(frame, 1, 1, ScreenBounds())
        frame:SetSize(width, height)
    end
    local shellWidth, shellHeight = ShellMetrics(false, navWidth)
    context.surfaceAvailableWidth = math.max(1, width - shellWidth)
    context.surfaceAvailableHeight = math.max(1, height - shellHeight)
end

local function CreatePageViewport(parent)
    local host = CreateFrame("Frame", nil, parent)
    host.scroll = Theme:CreateScrollFrame(host)
    host.body = CreateFrame("Frame", nil, host.scroll)
    host.body:SetPoint("TOPLEFT", host.scroll, "TOPLEFT")
    host.scroll:SetScrollChild(host.body)

    local bar = CreateFrame("Slider", nil, host, "BackdropTemplate")
    bar:SetOrientation("HORIZONTAL")
    bar:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT")
    bar:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT")
    bar:SetHeight(Theme.Geometry.scrollbarGutter)
    bar:SetValueStep(1)
    Theme:ApplyPixelBackdrop(bar)
    bar:SetBackdropColor(unpack(COLORS.bg))
    bar:SetBackdropBorderColor(unpack(COLORS.lineSoft))
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(24, 10)
    thumb:SetColorTexture(unpack(COLORS.muted))
    bar:SetThumbTexture(thumb)
    bar:SetScript("OnValueChanged", function(_, offset)
        host.offset = offset
        if host.instance then
            host.instance:ClearAllPoints()
            host.instance:SetPoint("TOPLEFT", host.body, "TOPLEFT", -offset, 0)
        end
    end)
    host.horizontal = bar
    return host
end

local function PlacePage(frame, instance, page, context, scopeRow, showColumnPager)
    local widthShell, heightShell = ShellMetrics(context.preview, frame.nav:GetWidth())
    local scopeHeight = scopeRow and Theme.Size.standard + Theme.Space.xs or 0
    local width = math.max(1, frame:GetWidth() - widthShell)
    context.columnPagerInFooter = not context.preview and page.columnPager == true
    local footerHeight = showColumnPager and Theme.Size.compact + Theme.Space.xs or 0
    local height = math.max(1, frame:GetHeight() - heightShell - scopeHeight - footerHeight)
    context.surfaceAvailableWidth, context.surfaceAvailableHeight = width, height
    local metrics = not context.preview and page.addonName and not page.compactLayout and SurfaceMetrics(page, context)
    local contentWidth = math.max(width, metrics and metrics.minContentWidth or 0)
    local contentHeight = math.max(height, metrics and metrics.minContentHeight or 0)
    local horizontal, vertical = contentWidth > width, contentHeight > height
    local gutter = Theme.Geometry.scrollbarGutter
    if horizontal then vertical = contentHeight > height - gutter and metrics.minContentHeight > height - gutter end
    if vertical then horizontal = contentWidth > width - gutter and metrics.minContentWidth > width - gutter end

    local host = frame.pageViewport
    if host and host.instance and (host.instance ~= instance or not (horizontal or vertical)) then
        local preceding = host.instance
        host.instance = nil
        preceding:SetParent(frame.content)
        preceding:ClearAllPoints()
        preceding:SetAllPoints(frame.content)
        host:Hide()
    end
    if not (horizontal or vertical) then
        instance:ClearAllPoints()
        instance:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -scopeHeight)
        instance:SetPoint("BOTTOMRIGHT", frame.content, "BOTTOMRIGHT", 0, footerHeight)
        return
    end

    if not host then
        host = CreatePageViewport(frame.content)
        frame.pageViewport = host
    end
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -scopeHeight)
    host:SetPoint("BOTTOMRIGHT", frame.content, "BOTTOMRIGHT", 0, footerHeight)
    local viewportWidth = math.max(1, width - (vertical and gutter or 0))
    local viewportHeight = math.max(1, height - (horizontal and gutter or 0))
    contentWidth = math.max(viewportWidth, metrics.minContentWidth)
    contentHeight = math.max(viewportHeight, metrics.minContentHeight)
    host.scroll:ClearAllPoints()
    host.scroll:SetPoint("TOPLEFT", host, "TOPLEFT")
    host.scroll:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, horizontal and gutter or 0)
    host.scroll:EnableMouseWheel(vertical)
    if host.instance ~= instance then
        host.instance, host.offset = instance, 0
        instance:SetParent(host.body)
        host.scroll:SetVerticalScroll(0)
    end
    host:Show()
    host.body:SetSize(viewportWidth, contentHeight)
    host.scroll:SetContentHeight(contentHeight)
    host.horizontal:SetMinMaxValues(0, math.max(0, contentWidth - viewportWidth))
    host.horizontal:SetValue(math.min(host.offset or 0, contentWidth - viewportWidth))
    host.horizontal:SetShown(horizontal)
    instance:ClearAllPoints()
    instance:SetPoint("TOPLEFT", host.body, "TOPLEFT", -(host.offset or 0), 0)
    instance:SetSize(contentWidth, contentHeight)
    context.surfaceAvailableWidth, context.surfaceAvailableHeight = contentWidth, contentHeight
end

function AccountView:SetPreviewHoverCallbacks(onEnter, onLeave)
    self.previewOnEnter, self.previewOnLeave = onEnter, onLeave
    if self.frame then
        self.frame:SetScript("OnEnter", onEnter)
        self.frame:SetScript("OnLeave", onLeave)
    end
end

function AccountView:RefreshNavigation()
    local frame = self:CreateFrame()
    if frame.preview then return end
    local layout = NavigationLayout(self.activePageID, frame:GetHeight())
    if layout.compact and math.abs(frame.nav:GetWidth() - MainNavigationWidth(layout)) > 0.01 then
        -- Late page registration can change the number of icon columns.
        self:RefreshPage()
        return
    end
    local pages, height = layout.pages, layout.height
    local contentWidth = math.max(1, frame.nav:GetWidth() - layout.gutter)
    if frame.navToggleHeight ~= layout.toggleHeight then
        frame.navScroll:ClearAllPoints()
        frame.navScroll:SetPoint("TOPLEFT", frame.nav, "TOPLEFT")
        frame.navScroll:SetPoint("BOTTOMRIGHT", frame.nav, "BOTTOMRIGHT", 0, layout.toggleHeight)
        frame.navToggleHeight = layout.toggleHeight
    end
    frame.navToggle:SetShown(not layout.settings)
    if not layout.settings then
        local label = Core:Text(layout.compact and "NAV.EXPAND" or "NAV.COLLAPSE")
        frame.navToggle:SetText(layout.compact and "»" or ("«  " .. label))
        if frame.navToggle.tooltipTitle ~= label then Theme:BindTooltip(frame.navToggle, label) end
    end
    frame.navContent:SetSize(contentWidth, layout.contentHeight)
    frame.navScroll:SetContentHeight(layout.contentHeight)
    local mode = layout.settings and "settings" or layout.compact and "icons" or "pages"
    if frame.navMode ~= mode then
        frame.navMode = mode
        frame.navScroll:SetVerticalScroll(0)
    end
    frame.navHeadings = frame.navHeadings or {}
    for index, heading in ipairs(layout.headings) do
        local text = frame.navHeadings[index]
        if not text then
            text = Theme:CreateText(frame.navContent, NAV_HEADING_FONT, COLORS.muted, "LEFT")
            frame.navHeadings[index] = text
        end
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", Theme.Space.sm, -heading.y)
        text:SetText(heading.title)
        text:Show()
    end
    for index = #layout.headings + 1, #frame.navHeadings do frame.navHeadings[index]:Hide() end
    for index, page in ipairs(pages) do
        local button = frame.navButtons[index]
        if not button then
            button = CreateFrame("Button", nil, frame.navContent, "BackdropTemplate")
            button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
            button.label = AddText(button, "GameFontNormalSmall", nil, COLORS.text); button.label:SetPoint("LEFT", 9, 0); button.label:SetPoint("RIGHT", -6, 0)
            button.label:SetWordWrap(false)
            button.icon = button:CreateTexture(nil, "ARTWORK")
            button.icon:SetSize(NAV_ICON_SIZE, NAV_ICON_SIZE)
            button.marker = Theme:CreatePixelRule(button, "vertical", { color = COLORS.accent, pixels = 2 })
            button.marker:SetPoint("TOPLEFT", 0, -4)
            button.marker:SetPoint("BOTTOMLEFT", 0, 4)
            local hover = button:CreateTexture(nil, "HIGHLIGHT")
            hover:SetAllPoints()
            if FOREVER_SHELL then button.navHover = hover
            else hover:SetColorTexture(1, 1, 1, 0.055) end
            button:SetHighlightTexture(hover)
            button:SetScript("OnClick", function(self)
                if self.discoveryAddon then
                    AccountView:ShowPage("about", { discoveryAddon = self.discoveryAddon, discoveryState = self.discoveryState })
                elseif self.settingsTargetID then AccountView:SelectSettingsTarget(self.settingsTargetID)
                else AccountView:ShowPage(self.pageID) end
            end)
            frame.navButtons[index] = button
        end
        local coreChild = page.coreChild == true
        local inset = coreChild and 16 or Theme.Space.xs
        local row = layout.rows[index]
        local x = layout.compact and Theme.Space.xxs + row.column * NAV_CELL or inset
        local font = layout.settings and Theme.Font.assist or Theme.Font.body
        local icon = NavigationIcon(page, layout.settings)
        local labelInset = icon and NAV_ICON_SIZE + Theme.Space.md or 9
        if button.navigationX ~= x or button.navigationY ~= row.y or button.navigationMode ~= mode or button.navigationLabelInset ~= labelInset then
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", x, -row.y)
            if layout.compact then
                button:SetWidth(Theme.Size.standard)
            else
                button:SetPoint("TOPRIGHT", -Theme.Space.xs, -row.y)
            end
            button:SetHeight(height)
            button.icon:ClearAllPoints()
            button.icon:SetPoint(layout.compact and "CENTER" or "LEFT", layout.compact and 0 or Theme.Space.xs, 0)
            button.label:ClearAllPoints()
            button.label:SetPoint("LEFT", labelInset, 0)
            button.label:SetPoint("RIGHT", -Theme.Space.xxs, 0)
            Theme:ApplyTextStyle(button.label, font)
            button.navigationX, button.navigationY, button.navigationMode = x, row.y, mode
            button.navigationLabelInset = labelInset
        end
        button.pageID, button.settingsTargetID = page.id, page.settingsTargetID
        button.discoveryAddon, button.discoveryState = page.discovery and page.addonName or nil, page.discoveryState
        local statusKeys = { missing = "CORE.NOT_INSTALLED", connected = "CORE.ADDON_REGISTERED", ["installed-disabled"] = "CORE.INSTALLED_DISABLED",
            ["enabled-not-connected"] = "CORE.ENABLED_NOT_CONNECTED", unavailable = "CORE.ADDON_STATUS_UNAVAILABLE" }
        local title = page.title
        if page.discovery then title = title .. " · " .. Core:Text(statusKeys[page.discoveryState] or "CORE.UNKNOWN_STATUS") end
        button.icon:SetTexture(icon)
        button.icon:SetShown(icon ~= nil)
        button.label:SetShown(not layout.compact)
        if button.label:GetText() ~= title then button.label:SetText(title) end
        if layout.compact or Theme:MeasureText(font, title) + inset + labelInset + 12 > contentWidth then
            if button.tooltipTitle ~= title then Theme:BindTooltip(button, title) end
        elseif button.tooltipTitle then
            Theme:ClearTooltip(button)
        end
        local selected = not page.coreHeading and (page.settingsTargetID and self:NormalizeSettingsTarget(self.settingsTargetPageID) == page.settingsTargetID
            or self.activePageID == page.id)
        button.marker:SetShown(selected)
        local labelColor = (FOREVER_SHELL or page.coreHeading or page.discovery) and COLORS.muted or COLORS.text
        button.label:SetTextColor(unpack(selected and COLORS.accent or labelColor))
        if FOREVER_SHELL then
            button.navHover:SetColorTexture(COLORS.text[1], COLORS.text[2], COLORS.text[3], selected and 0 or 0.055)
        end
        if selected then button:SetBackdropColor(unpack(COLORS.selected))
        else button:SetBackdropColor(0, 0, 0, 0) end
        button:Show()
    end
    for index = #pages + 1, #frame.navButtons do frame.navButtons[index]:Hide() end
end

-- Page-owned title-bar controls are deliberately constrained to one compact
-- control.  The title remains the left-side identity, while state/actions
-- occupy the right side before scope controls and the window's own buttons.
function AccountView:ClearTitleBarControl()
    local frame = self.frame
    if not frame then return end
    if frame.pageTitleControl then frame.pageTitleControl:Hide() end
    frame.pageTitleControl, frame.pageTitleControlWidth = nil, nil
end

function AccountView:SetTitleBarControl(control, width)
    local frame = self:CreateFrame()
    if frame.pageTitleControl and frame.pageTitleControl ~= control then frame.pageTitleControl:Hide() end
    if not control then self:ClearTitleBarControl(); return end
    width = width or control:GetWidth()
    local scope = frame.scopeBar and frame.scopeBar:IsShown() and not frame.scopeOwnRow and frame.scopeBar
    if frame.preview and control.menu then
        local reserved = scope and (scope:GetWidth() + Theme.Space.sm) or 0
        width = math.min(width, math.max(1, frame.titleBar:GetWidth() - reserved - Theme.Space.sm * 2))
        control:SetWidth(width)
    end
    frame.pageTitleControl, frame.pageTitleControlWidth = control, width
    control:SetParent(frame.titleBar)
    control:SetFrameLevel((frame.titleBar:GetFrameLevel() or 0) + 2)
    control:ClearAllPoints()
    if scope then
        control:SetPoint("RIGHT", scope, "LEFT", -Theme.Space.sm, 0)
    elseif not frame.preview and frame.controls then
        -- Main window (account-title-control:1): the page control sits left
        -- of the window's own sort/settings/close group, never on top of it.
        -- SetHeaderIdentity already reserves its width for the identity.
        control:SetPoint("RIGHT", frame.controls, "LEFT", -Theme.Space.sm, 0)
    else
        control:SetPoint("RIGHT", frame.titleBar, "RIGHT", -Theme.Space.sm, 0)
    end
    control:Show()
end

function AccountView:BuildContext(page, options)
    options = options or {}
    local overrides = options.fieldOverrides
    -- Character archive owns its own inclusion filters.  Business pages keep
    -- the account-wide hidden-character admission rule.
    local characters
    if page == self._pages.settings then
        -- The Core settings renderer consumes its own metadata queries, not
        -- full business domains. Hosted addon panels receive a separate host
        -- context; default business page contexts remain complete snapshots.
        characters = self:GetVisibleCharacters({ identityOnly = true })
    elseif page and page.id == "characters" then
        characters = options.identityOnly and Core.Characters:GetAllCached({ identityOnly = true }) or Core.Characters:GetAllCached()
    else characters = self:GetVisibleCharacters(options) end
    local scopeDefinition = GetScopeDefinition(page, characters, options.preview == true)
    local scope = scopeDefinition and self:GetPageScope(page.id, scopeDefinition) or nil
    local baseContext = {
        page = page,
        scope = scope,
        scopeDefinition = scopeDefinition,
        preview = options.preview == true,
    }
    if type(page.GetEligibleCharacters) == "function" then
        local ok, eligible = xpcall(function()
            return page.GetEligibleCharacters(characters, baseContext)
        end, function(message) return tostring(message) end)
        if ok and type(eligible) == "table" then
            characters = eligible
        else
            if not page.eligibilityReported then
                page.eligibilityReported = true
                local reason = ok and Core:Text("CORE.CHARACTER_ELIGIBILITY_MUST_RETURN_A_TABLE")
                    or Core:Text("CORE.CHARACTER_ELIGIBILITY_FAILED") .. tostring(eligible)
                Core:Print(Core:Text("CORE.ACCOUNT_PAGE") .. page.title .. Core:Text("FORMAT.QUOTE_OPEN_PAREN") .. tostring(page.addonName or "Core") .. reason)
            end
            characters = {}
        end
    end
    if page.characterFilter then
        local expression = page.characterFilter.GetExpression() or ""
        local matcher = Core.LevelFilter:Compile(expression)
        local filtered = {}
        for _, character in ipairs(characters) do
            if matcher:Matches(character.level) then filtered[#filtered + 1] = character end
        end
        characters = filtered
    end
    if scopeDefinition and scopeDefinition.mode == "realms" and scope ~= "all" then
        local realm, filtered = scope:match("^realm:(.+)$"), {}
        for _, character in ipairs(characters) do
            if realm and character.realm == realm then filtered[#filtered + 1] = character end
        end
        characters = filtered
    end
    local sortedCharacters, resolvedOrder = Core.CharacterOrder:Apply(characters, page.id)
    characters = sortedCharacters
    local characterSort = {
        mode = resolvedOrder.mode, direction = resolvedOrder.direction, pinCurrent = resolvedOrder.pinCurrent,
        inherited = resolvedOrder.source == "system", source = resolvedOrder.source,
    }
    -- Keep the legacy 20-character default. Pages that support a full account
    -- table can explicitly retain every admitted character and scroll only
    -- when their measured content reaches the safe screen boundary.
    if options.preview and page.id ~= "characters" then
        local requestedLimit = options.characterLimit
        if requestedLimit == nil then requestedLimit = page.previewCharacterLimit end
        local limit = requestedLimit ~= false and math.max(1, math.floor(tonumber(requestedLimit) or 20)) or nil
        if limit and #characters > limit then
            local limited = {}
            for index = 1, limit do limited[index] = characters[index] end
            characters = limited
        end
    end
    return {
        page = page,
        characters = characters,
        fields = self:GetVisibleFields(page.id, overrides),
        OrderFields = self:SupportsFieldOrder(page) and function(_, fields, getID)
            return self:OrderFields(page.id, fields, getID)
        end or nil,
        GetFieldVisible = function(_, field) return self:GetFieldVisible(page.id, field, overrides) end,
        viewMode = self:GetPageViewMode(page.id, page.viewModes),
        scope = scope,
        scopeDefinition = scopeDefinition,
        SetScope = function(_, scopeID) return self:SetPageScope(page.id, scopeID) end,
        Refresh = function() self:RefreshPage() end,
        SetTitleBarControl = function(_, control, width) return self:SetTitleBarControl(control, width) end,
        ClearTitleBarControl = function() self:ClearTitleBarControl() end,
        preview = options.preview == true,
        characterSort = characterSort,
    }
end

local function CopyStringMap(source)
    local result = {}
    for key, value in pairs(source or {}) do if type(key) == "string" and type(value) == "string" then result[key] = value end end
    return result
end

local function NavigationState(view, pageID)
    return {
        pageID = pageID,
        pageCharacterFilters = CopyStringMap(view._sessionPageCharacterFilters),
        pageScopes = CopyStringMap(view._sessionPageScopes),
        archiveFilters = Copy(view._sessionArchiveFilters),
        realmScope = view._sessionRealmScope,
    }
end

function AccountView:ReturnToMain()
    if self.activePageID ~= "settings" or Core.Client:IsInCombat() then return false end
    self:ShowPage(self._settingsReturnPageID or "overview", { noHistory = true })
    return true
end

function AccountView:GoBack()
    if Core.Client:IsInCombat() then return false end
    if self.activePageID == "settings" then return self:ReturnToMain() end
    while #self._navigationHistory > 0 do
        local state = table.remove(self._navigationHistory)
        local page = self._pages[state.pageID]
        if page and PageEnabled(page) then
            self._sessionPageCharacterFilters = CopyStringMap(state.pageCharacterFilters)
            self._sessionPageScopes = CopyStringMap(state.pageScopes)
            self._sessionArchiveFilters = Copy(state.archiveFilters or {})
            self._sessionRealmScope = state.realmScope or "all"
            self:ShowPage(state.pageID, { noHistory = true })
            return true
        end
    end
    self:RefreshNavigation()
    return false
end

function AccountView:ShowPage(pageID, options)
    options = options or {}
    -- Some hosted pages (for example YiboTodo) contain secure action buttons.
    -- Switching pages hides every inactive page instance, which WoW forbids
    -- while in combat when any of them is protected.  Keep the requested
    -- refresh and apply it immediately after combat instead.
    if Core.Client:IsInCombat() then
        self._pendingPageID = pageID
        self._pendingPageOptions = options
        self._refreshPendingAfterCombat = true
        return false
    end
    -- Internal tabs can be clicked inside an interactive hover projection.
    -- Keep that navigation inside preview mode so its page identity, metrics,
    -- anchor and subsequent pager refresh all describe the same page.
    if self.frame and self.frame.preview and not options.preview then
        return self:ShowPreview(pageID, self.previewAnchor, true)
    end
    local page = self._pages[pageID] or self._pages.overview
    if not page or (not page.internal and not PageEnabled(page)) then page = self._pages.overview end
    if not options.preview then
        local previousID = self.activePageID
        if page.id == "settings" and previousID ~= "settings" then
            self._settingsReturnPageID = previousID
        elseif page.id ~= "settings" then
            self._settingsReturnPageID = nil
            if not options.noHistory and previousID and previousID ~= "settings" and previousID ~= page.id then
                self._navigationHistory[#self._navigationHistory + 1] = self._activeNavigationState or NavigationState(self, previousID)
            end
        end
        options.noHistory = nil
    end
    self:CreateFrame()
    local context = options.context or self:BuildContext(page, options)
    if not options.preview then
        self.frame = self.frame or self:CreateFrame()
        if not (Core.Client:IsInCombat()) then
            self.frame:SetAttribute("isHoverPreview", nil)
            self.frame:SetAttribute("restoreMainAfterPreview", nil)
        end
    end
    if not options.preview then self:ApplyPageSize(page, context) end
    self:HideColumnPagers()
    for id, instance in pairs(self.frame.instances) do if id ~= page.id then instance:Hide() end end
    local instance = self.frame.instances[page.id]
    local creating = not instance
    if creating then
        instance = CreateFrame("Frame", nil, self.frame.content)
        self.frame.instances[page.id] = instance
    end
    self:UpdateHeaderControls(page.id)
    local scopeRow = RefreshScopeBar(self.frame, context)
    PlacePage(self.frame, instance, page, context, scopeRow)
    if creating then CallPage(instance, page, Core:Text("CORE.CREATE"), context) end
    instance:Show()
    if options.preview then
        -- 悬停投影不能改变正式窗口最后打开的页面；否则 Core 默认入口会
        -- 被业务入口的预览反向影响，产生页面和尺寸来回跳变。
        self.previewPageID = page.id
        self.previewPageOptions = options
    else
        self.activePageID = page.id
        options.autoFit = nil
        self.activePageOptions = options
        self._activeNavigationState = page.id ~= "settings" and NavigationState(self, page.id) or nil
    end
    -- The refreshing page may opt back in through context.SetTitleBarControl.
    -- Hide the previous page's control first so page switches never leave
    -- stale actions in the shared chrome.
    self:ClearTitleBarControl()
    local pagerSettings = context.columnPagerInFooter and Settings()
    local previousPages = pagerSettings and Copy(pagerSettings.columnPages[page.id])
    local previousStructures = pagerSettings and Copy(pagerSettings.columnPageStructures[page.id])
    CallPage(instance, page, Core:Text("CORE.REFRESH"), context)
    if page.id == "about" and options.discoveryAddon and instance.ShowAddon then
        instance:ShowAddon(options.discoveryAddon, options.discoveryState)
        options.discoveryAddon, options.discoveryState = nil, nil
    end
    if pagerSettings and self.frame.columnPagerFooter:IsShown() then
        -- Measure with the full pane first. A visible footer can reduce row
        -- capacity and introduce a scrollbar. Only the final slice should
        -- update the selection and the structure used to preserve that page.
        pagerSettings.columnPages[page.id] = previousPages
        pagerSettings.columnPageStructures[page.id] = previousStructures
        PlacePage(self.frame, instance, page, context, scopeRow, true)
        CallPage(instance, page, Core:Text("CORE.REFRESH"), context)
    end
    -- Pages may create or hide a title-bar pager while refreshing. Resolve
    -- the identity only after that chrome is final for this pass.
    SetHeaderIdentity(self.frame, page, page.title)
    self:RefreshNavigation()
    if not options.preview and type(page.firstUseTip) == "table" then
        Theme:ShowFirstUseTooltip(tostring(page.id), self.frame.titleBar,
            page.firstUseTip.title or (page.title .. Core:Text("CORE.CONTROLS")), page.firstUseTip.lines or {})
    end
end

function AccountView:RefreshPage()
    if not (self.frame and self.frame:IsShown()) then return end
    if Core.Client:IsInCombat() then
        self._refreshPendingAfterCombat = true
        return false
    end
    if self.frame.preview and self.previewPageID then
        -- Preview geometry is derived from page metrics before rendering.  A
        -- fold/unfold changes those metrics, so rebuild the same preview from
        -- its original anchor instead of only repainting the old-sized page.
        -- ShowPreview's same-anchor fast path is for pointer movement only;
        -- a data notification must render the new page state.
        self:ShowPreview(self.previewPageID, self.previewAnchor, true)
    elseif self.activePageID then
        self:ShowPage(self.activePageID, self.activePageOptions)
    end
end

function AccountView:NotifyPageChanged(pageID)
    if not (self.frame and self.frame:IsShown()) then return end
    local visibleID = self.frame.preview and self.previewPageID or self.activePageID
    if visibleID ~= pageID then return end
    self._changedPages = self._changedPages or {}
    self._changedPages[pageID] = true
    if self._pageChangeQueued then return end
    self._pageChangeQueued = true
    local function Flush()
        local changed = self._changedPages
        self._changedPages, self._pageChangeQueued = nil, nil
        if not (self.frame and self.frame:IsShown()) then return end
        local currentID = self.frame.preview and self.previewPageID or self.activePageID
        if changed and changed[currentID] then self:RefreshPage() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Flush) else Flush() end
end

function AccountView:GetRegisteredPages()
    local pages = {}
    for _, page in ipairs(self._pageOrder) do pages[#pages + 1] = page end
    return pages
end

function AccountView:ApplyNormalLayout()
    local frame = self:CreateFrame()
    frame.preview = false
    UpdateWindowClamp(frame, frame:GetHeight())
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", nil)
    frame:SetScript("OnLeave", nil)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    SetResizeBounds(frame, 1, 1, ScreenBounds())
    self:ApplyPageSize(nil, {})
    frame.resizeGrip:Show()
    frame.nav:Show(); frame.settingsButton:Show(); frame.close:Show(); self:UpdateHeaderControls()
    SetHeaderIdentity(frame, self._pages.overview, Core:Text("CORE.ACCOUNT_OVERVIEW_CHARACTER_STATUS"))
    frame.content:ClearAllPoints()
    frame.content:SetPoint("TOPLEFT", frame.nav, "TOPRIGHT", 1, 0)
    frame.content:SetPoint("BOTTOMRIGHT", -1, 1)
    if frame:IsShown() then frame:Raise() end
end

function AccountView:GetPreviewPage()
    -- Core 入口可选择任一支持悬停预览且当前可用的页面；业务入口会显式
    -- 传入自己的 pageID，因此不受该偏好影响。无效的旧值安全回退到概览。
    local settings = Settings()
    local page = self._pages[settings.entry.previewPageID]
    if page and page.previewEnabled and (page.internal or PageEnabled(page)) then return page end
    settings.entry.previewPageID = "overview"
    return self._pages.overview
end

function AccountView:GetPreviewPageOptions()
    local options = {}
    local overview = self._pages.overview
    if overview and overview.previewEnabled then options[#options + 1] = overview end
    local characters = self._pages.characters
    if characters and characters.previewEnabled then options[#options + 1] = characters end
    for _, page in ipairs(self._pageOrder) do
        if page.previewEnabled and not page.internal and PageEnabled(page) then
            options[#options + 1] = page
        end
    end
    return options
end

local function HoverMetrics(page, context)
    -- Hover previews are content-sized.  A legacy 150 px global floor was
    -- applied in addition to each page's own measured minimum and left an
    -- empty footer beneath compact two-row tables.
    local metrics = { minWidth = 1, preferredWidth = 820, minHeight = 1, preferredHeight = 360, horizontalOverflow = "content", verticalOverflow = "content" }
    -- A page can use a compact hover projection with different row cadence
    -- from its full matrix.  Prefer that explicit contract; falling back to
    -- surface metrics here was what kept the Core character preview taller
    -- than its thirteen rendered rows.
    if type(page.GetHoverMetrics) == "function" then
        local ok, supplied = xpcall(function() return page.GetHoverMetrics(context) end, function(message) return tostring(message) end)
        if ok and type(supplied) == "table" then
            for _, key in ipairs({ "minWidth", "preferredWidth", "minHeight", "preferredHeight" }) do
                local value = tonumber(supplied[key])
                if value and value > 0 then metrics[key] = (key == "minWidth" or key == "preferredWidth") and math.ceil(value) or math.floor(value + 0.5) end
            end
            CopyScrollMetrics(metrics, supplied)
            metrics.horizontalOverflow = supplied.horizontalOverflow == "paginate" and "paginate" or supplied.horizontalOverflow == "matrix" and "matrix" or "content"
            metrics.verticalOverflow = supplied.verticalOverflow == "none" and "none" or "content"
        end
    elseif type(page.GetSurfaceMetrics) == "function" then
        local ok, supplied = xpcall(function() return page.GetSurfaceMetrics(context) end, function(message) return tostring(message) end)
        if ok and type(supplied) == "table" then
            local shellWidth, shellHeight = ShellMetrics(true)
            metrics.minWidth = math.max(metrics.minWidth, (tonumber(supplied.minContentWidth) or 0) + shellWidth)
            metrics.preferredWidth = math.max(metrics.minWidth, (tonumber(supplied.naturalContentWidth) or 0) + shellWidth)
            metrics.minHeight = math.max(metrics.minHeight, (tonumber(supplied.minContentHeight) or 0) + shellHeight)
            metrics.preferredHeight = math.max(metrics.minHeight, (tonumber(supplied.naturalContentHeight) or 0) + shellHeight)
            CopyScrollMetrics(metrics, supplied)
            metrics.horizontalOverflow = supplied.horizontalOverflow == "paginate" and "paginate" or supplied.horizontalOverflow == "matrix" and "matrix" or "content"
            metrics.verticalOverflow = supplied.verticalOverflow == "none" and "none" or "content"
        end
    elseif type(page.GetPreviewSize) == "function" then
        local width, height = page.GetPreviewSize(context)
        metrics.preferredWidth, metrics.preferredHeight = tonumber(width) or metrics.preferredWidth, tonumber(height) or metrics.preferredHeight
    end
    metrics.preferredWidth = math.max(metrics.minWidth, metrics.preferredWidth)
    metrics.preferredHeight = math.max(metrics.minHeight, metrics.preferredHeight)
    local scopeMetrics = GetScopeControlMetrics(context.scopeDefinition, context.scope)
    if scopeMetrics then
        -- Previews hide normal buttons, but their selectable realm range
        -- remains interactive and must stay completely inside the shell.
        local selectorWidth = scopeMetrics.width + Theme.Space.sm * 2
        metrics.minWidth = math.max(metrics.minWidth, selectorWidth)
        metrics.preferredWidth = math.max(metrics.preferredWidth, selectorWidth)
    end
    return metrics
end

-- A preview contains buttons owned by business pages.  WoW does not reliably
-- bubble mouse enter/leave events from those children to this parent frame, so
-- each mouse-enabled descendant participates in the same hover lifetime.
function AccountView:TrackPreviewControls(root)
    local function Track(control)
        if control.previewHoverTracked or not (control.IsMouseEnabled and control:IsMouseEnabled()) then return end
        control.previewHoverTracked = true
        control:HookScript("OnEnter", function()
            if AccountView.frame and AccountView.frame.preview and AccountView.previewOnEnter then AccountView.previewOnEnter() end
        end)
        control:HookScript("OnLeave", function()
            if AccountView.frame and AccountView.frame.preview and AccountView.previewOnLeave then AccountView.previewOnLeave() end
        end)
    end
    local function Visit(control)
        Track(control)
        local children = { control:GetChildren() }
        for _, child in ipairs(children) do Visit(child) end
    end
    Visit(root)
end

function AccountView:ShowPreview(pageID, anchor, forceRefresh)
    if Core.Client:IsInCombat() then return false end
    local page = self._pages[pageID] or self:GetPreviewPage()
    local frame = self:CreateFrame()
    self:EnsureCombatWindowHider()
    local rebuildingVisiblePreview = frame:IsShown() and frame.preview
    local anchorFrame = anchor and type(anchor.GetLeft) == "function" and anchor or nil
    local previousAnchor = self.previewAnchor
    local preservePosition = rebuildingVisiblePreview and previousAnchor == anchorFrame
    local previousLeft = preservePosition and frame:GetLeft() or nil
    local previousTop = preservePosition and frame:GetTop() or nil
    local allowWhileMainWindowOpen = Settings().entry.showPreviewWhileMainWindowOpen == true
    if not page or not page.previewEnabled or (not page.internal and not PageEnabled(page)) or (frame:IsShown() and not frame.preview and not allowWhileMainWindowOpen) then return false end

    -- The shared shell can temporarily become a preview when the player has
    -- opted in.  Remember that it was a normal window so it is restored when
    -- the pointer leaves the entry instead of remaining in preview layout.
    if not rebuildingVisiblePreview then
        self.restoreNormalWindowAfterPreview = frame:IsShown() and not frame.preview
        FinishWindowResize(frame, false)
        FinishWindowDrag(frame)
    end
    frame:SetAttribute("isHoverPreview", "1")
    frame:SetAttribute("restoreMainAfterPreview", self.restoreNormalWindowAfterPreview and "1" or nil)

    local fields = self:GetEffectivePreviewFields(page)
    if not forceRefresh and frame:IsShown() and frame.preview and self.previewPageID == page.id and self.previewAnchor == anchorFrame then
        return true
    end

    -- Replacing an interactive preview hides the old tab/button hierarchy.
    -- WoW emits OnLeave for those controls even though the pointer remains
    -- inside the same visible window. Suppress only a real rebuild under the
    -- pointer; repeated Broker tooltip callbacks and refreshes after the
    -- pointer has left must not keep extending the close deadline.
    if rebuildingVisiblePreview and Core.Entry and Core.Entry.SuppressPreviewClose
        and Core.Entry:IsMouseOverPreview() then
        Core.Entry:SuppressPreviewClose(0.20)
    end
    local context = self:BuildContext(page, { preview = true, fieldOverrides = fields })
    local safe = SafeRect(true)
    context.surfaceAvailableWidth = safe.width
    local roomHeight, opensDown = safe.height, false
    if anchorFrame and not (preservePosition and previousLeft and previousTop) then
        local top, bottom = anchorFrame:GetTop(), anchorFrame:GetBottom()
        opensDown = ((top or 0) + (bottom or 0)) / 2 >= (safe.bottom + safe.top) / 2
        roomHeight = opensDown and ((bottom or safe.top) - safe.bottom) or (safe.top - (top or safe.bottom))
    end
    local _, shellHeight = ShellMetrics(true)
    context.surfaceAvailableHeight = math.max(1, math.min(safe.height, roomHeight) - shellHeight)
    local metrics = HoverMetrics(page, context)
    local width, height = metrics.preferredWidth, metrics.preferredHeight
    width = math.max(math.min(metrics.minWidth, safe.width), math.min(width, safe.width))

    if metrics.scrollContentHeight then
        local limitHeight = preservePosition and previousLeft and previousTop and safe.height or math.min(safe.height, roomHeight)
        local budgetHeight = math.max(math.min(metrics.minHeight, safe.height), math.min(height, math.max(1, limitHeight)))
        local gutter = ScrollSurfaceGutter(metrics.scrollContentHeight, budgetHeight - shellHeight, metrics.scrollFixedHeight)
        width = math.min(safe.width, math.max(width, math.ceil(metrics.preferredWidth + gutter)))
    end
    frame.preview = true
    frame.resizeGrip:Hide()
    UpdateWindowClamp(frame, frame:GetHeight())
    -- The normal window installs a large minimum resize bound.  A hover is
    -- intentionally allowed to shrink to its measured content height.
    SetResizeBounds(frame, metrics.minWidth, metrics.minHeight,
        math.max(metrics.minWidth, safe.width), math.max(metrics.minHeight, safe.height))
    frame:SetMovable(false)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", self.previewOnEnter)
    frame:SetScript("OnLeave", self.previewOnLeave)
    -- The account preview is an interactive window, not the Broker's native
    -- tooltip. Keep it below TOOLTIP so the Broker tooltip always remains
    -- readable when both are visible.
    frame:SetFrameStrata("DIALOG")
    frame:ClearAllPoints()
    self.previewAnchor = anchorFrame
    if preservePosition and previousLeft and previousTop then
        -- Switching tabs or pages rebuilds the preview at a different natural
        -- size. Keep its top-left corner stable so the control being clicked
        -- does not jump out from under the cursor and trigger hover dismissal.
        height = math.max(math.min(metrics.minHeight, safe.height), math.min(height, safe.height))
        local clampedLeft = math.max(safe.left, math.min(previousLeft, safe.right - width))
        local clampedTop = math.max(safe.bottom + height, math.min(previousTop, safe.top))
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", clampedLeft, clampedTop)
    elseif anchorFrame then
        local left, right = anchorFrame:GetLeft(), anchorFrame:GetRight()
        local centerX = ((left or 0) + (right or 0)) / 2
        -- A broker preview must be reachable by moving straight up or down.
        -- The former corner-to-corner anchor left a diagonal gap, so the
        -- hover closed before the pointer could enter it.
        local gap = 0
        local roomWidth = safe.width
        width = math.max(math.min(metrics.minWidth, safe.width), math.min(width, math.max(1, roomWidth)))
        height = math.max(math.min(metrics.minHeight, safe.height), math.min(height, math.max(1, roomHeight)))
        local offsetX = math.max(safe.left + width / 2 - centerX, math.min(safe.right - width / 2 - centerX, 0))
        frame:SetPoint(opensDown and "TOP" or "BOTTOM", anchorFrame, opensDown and "BOTTOM" or "TOP", offsetX, opensDown and -gap or gap)
    else
        height = math.max(math.min(metrics.minHeight, safe.height), math.min(height, safe.height))
        frame:SetPoint("CENTER", UIParent, "CENTER")
    end
    frame:SetSize(width, height)
    frame.nav:Hide(); frame.sortButton:Hide(); frame.settingsButton:Hide(); frame.close:Hide()
    frame.content:ClearAllPoints()
    frame.content:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -(Theme.Geometry.titleBar + 1))
    frame.content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    SetHeaderIdentity(frame, page, page.title)
    frame:Show()
    self:ShowPage(page.id, { preview = true, fieldOverrides = fields, context = context })
    self:TrackPreviewControls(frame)
    if rebuildingVisiblePreview and self.previewOnEnter then self.previewOnEnter() end
    return true
end

local function ClosePreview(view, renderPreviousPage)
    local frame = view.frame
    if not frame or not frame.preview then return end
    -- The secure combat driver owns visibility until combat ends.
    if Core.Client:IsInCombat() then return end
    local restoreNormalWindow = view.restoreNormalWindowAfterPreview == true
    frame:Hide()
    -- Direct API navigation also owns the preview lifetime. Invalidate delayed
    -- Broker retries so they cannot reopen a preview over the destination.
    if Core.Entry then
        if Core.Entry.CancelPreviewClose then Core.Entry:CancelPreviewClose() end
        if Core.Entry.StopPreviewWatch then Core.Entry:StopPreviewWatch() end
        Core.Entry.previewOwner = nil
    end
    if not (Core.Client:IsInCombat()) then
        frame:SetAttribute("isHoverPreview", nil)
        frame:SetAttribute("restoreMainAfterPreview", nil)
    end
    -- OnHide restores the shell for both explicit close and UISpecialFrames.
    -- Only do it here if the native hide did not run that handler.
    if frame.preview then view:ApplyNormalLayout() end
    view.previewPageID = nil
    view.previewPageOptions = nil
    view.previewAnchor = nil
    view.restoreNormalWindowAfterPreview = nil
    if restoreNormalWindow then
        frame:Show()
        if renderPreviousPage then view:ShowPage(view.activePageID or "overview", view.activePageOptions) end
    end
end

function AccountView:HidePreview()
    ClosePreview(self, true)
end

-- Entry clicks navigate immediately. Preserve the old window's visibility for
-- toggle semantics, but let the destination render instead of the old page.
if Core._private then
    Core._private.HidePreviewForNavigation = function() ClosePreview(AccountView, false) end
end

function AccountView:Toggle(pageID)
    if Core.Client:IsInCombat() then
        return false
    end
    local frame = self:CreateFrame()
    if frame.preview then
        ClosePreview(self, false)
        frame:Show()
        self:ShowPage(pageID or self.activePageID or "overview")
        return
    end
    if frame:IsShown() and not pageID then frame:Hide(); return end
    local opening = not frame:IsShown()
    frame:Show(); self:ShowPage(pageID or self.activePageID or "overview", { autoFit = opening })
end

-- Accepts current page IDs, legacy aliases (core/sorting/filters/display),
-- business page IDs and addon-settings:<id>.  Stores the current page ID.
-- options.section asks the page to scroll a named section into view once.
local function SetSettingsTarget(view, targetID, options)
    local settingsOnlyID = type(targetID) == "string" and targetID:match("^addon%-settings:(.+)$")
    if settingsOnlyID then
        if not (Core.SettingsRegistry and Core.SettingsRegistry._panels[settingsOnlyID]) then return false end
    elseif view:IsCoreSettingsTarget(targetID) then
        -- Legacy "core" was only deep-linked for 添加到行动中心 (TaskHub).
        if targetID == "core" and not (type(options) == "table" and options.section) then options = { section = "itemActions" } end
        targetID = view:NormalizeSettingsTarget(targetID)
    else
        local page = view._pages[targetID]
        if not page or page.internal then return false end
    end
    view.settingsTargetPageID = targetID
    view.settingsSection = type(options) == "table" and type(options.section) == "string" and options.section or nil
    return true
end

function AccountView:ShowSettings(targetID, options)
    if Core.Client:IsInCombat() then
        Core:Print(Core:Text("CORE.CANNOT_OPEN_SETTINGS_IN_COMBAT_TRY_AGAIN"))
        return false
    end
    self:CreateFrame()
    self:EnsureCombatWindowHider()
    if targetID then
        -- Entry shortcuts provide the business page explicitly.  Validate it
        -- before changing state so a stale/unregistered entry falls back to
        -- the normal settings landing page instead of rendering a blank host.
        -- Toggle below renders the selected target. Do not render it once
        -- through SelectSettingsTarget and then immediately a second time.
        if SetSettingsTarget(self, targetID, options) == false then targetID = nil end
    end
    if not targetID and self.activePageID and self.activePageID ~= "settings" then
        local active = self._pages[self.activePageID]
        self.settingsTargetPageID = active and not active.internal and active.id or "general"
    end
    self:Toggle("settings")
    return true
end

-- Refreshing a hosted page can hide another page instance.  That operation is
-- deferred until combat ends; visibility itself is handled by the secure
-- state driver installed above.
Core.Events:Register("PLAYER_REGEN_ENABLED", AccountView, function(view)
    view:EnsureCombatWindowHider()
    -- Recover a preview if a driver could not be installed or did not run.
    if view.frame and view.frame.preview then ClosePreview(view, true) end
    if view._restoreLayoutAfterCombat then
        view._restoreLayoutAfterCombat = nil
        view.restoreNormalWindowAfterPreview = nil
        view.frame:SetAttribute("isHoverPreview", nil)
        view.frame:SetAttribute("restoreMainAfterPreview", nil)
        view:ApplyNormalLayout()
    end
    if view._refreshPendingAfterCombat then
        local pageID = view._pendingPageID
        local options = view._pendingPageOptions
        view._refreshPendingAfterCombat = nil
        view._pendingPageID = nil
        view._pendingPageOptions = nil
        if pageID then
            view:ShowPage(pageID, options)
        else
            view:RefreshPage()
        end
    end
end)

function AccountView:SelectSettingsTarget(targetID, options)
    if not SetSettingsTarget(self, targetID, options) then return false end
    if self.activePageID == "settings" then self:RefreshPage() end
    return true
end

local function GetAboutLayoutMetrics()
    return { minWidth = 760, preferredWidth = 942, minHeight = 740, preferredHeight = 760, verticalOverflow = "content" }
end

local function GetOverviewSurfaceMetrics()
    local visiblePages = 0
    for _, page in ipairs(AccountView._pageOrder) do if PageEnabled(page) and not page.internal then visiblePages = visiblePages + 1 end end
    local rows = math.min(visiblePages, 8) + math.min(visiblePages * 2, 8)
    return { minContentWidth = 582, naturalContentWidth = 680, minContentHeight = 150, naturalContentHeight = 84 + rows * 34, verticalOverflow = "content" }
end

local function GetAboutSurfaceMetrics()
    if Core.AddonCatalog and #Core.AddonCatalog == 0 then
        return { minContentWidth = 582, naturalContentWidth = 764, minContentHeight = 180, naturalContentHeight = 180, verticalOverflow = "content" }
    end
    return { minContentWidth = 582, naturalContentWidth = 764, minContentHeight = 693, naturalContentHeight = 713, verticalOverflow = "content" }
end

-- Page modules receive these intentionally narrow implementation helpers.  This
-- keeps the public AccountView API stable while separating concrete page views.
AccountView._internal = {
    AddText = AddText,
    CreateChromeButton = CreateChromeButton,
    Settings = Settings,
    Copy = Copy,
    DefaultDirection = DefaultDirection,
    PageEnabled = PageEnabled,
    SORT_MODES = SORT_MODES,
    SORT_LABELS = SORT_LABELS,
    GetPreviewFieldVisible = GetPreviewFieldVisible,
    GetOverviewSurfaceMetrics = GetOverviewSurfaceMetrics,
    GetAboutSurfaceMetrics = GetAboutSurfaceMetrics,
}
Core.Events:Register("CHARACTER_ID_CHANGED", AccountView, function(self, oldID, newID)
    local settings = Settings()
    local order, changed = Core.CharacterSort:ReplaceCharacterID(settings.customCharacterOrder, oldID, newID)
    if changed then settings.customCharacterOrder = order end
    if settings.hiddenCharacters[oldID] ~= nil then
        if settings.hiddenCharacters[newID] == nil then settings.hiddenCharacters[newID] = settings.hiddenCharacters[oldID] end
        settings.hiddenCharacters[oldID] = nil
        changed = true
    end
    if changed then self:RefreshPage() end
end)
Core.Events:Register("CHARACTER_CACHE_DELETED", AccountView, function(self)
    self:RefreshPage()
end)
-- One refresh per frame for any order write (system, page, custom order).
-- The visible page re-resolves its order, header and hover projection.
Core.Events:Register("CHARACTER_ORDER_CHANGED", AccountView, function(self)
    if self._orderRefreshQueued then return end
    self._orderRefreshQueued = true
    local function Flush()
        self._orderRefreshQueued = nil
        self:RefreshPage()
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, Flush) else Flush() end
end)
local function RefreshWindowGeometry(view)
    if view.frame then FinishWindowResize(view.frame, false) end
    view:RefreshWindowLayout()
end
Core.Events:Register("DISPLAY_SIZE_CHANGED", AccountView, RefreshWindowGeometry)
Core.Events:Register("UI_SCALE_CHANGED", AccountView, RefreshWindowGeometry)
Core.Capabilities:Register("account-view", 2)
Core.Capabilities:Register("account-dynamic-fields", 1)
Core.Capabilities:Register("account-field-order", 1)
Core.Capabilities:Register("account-preview-characters", 1)
Core.Capabilities:Register("account-character-admission", 1)
Core.Capabilities:Register("account-surface-realm-scope", 2)
Core.Capabilities:Register("account-surface-budget", 2)
Core.Capabilities:Register("account-compact-layout", 2)

Core.Capabilities:Register("account-identity-context", 1)
-- context:SetTitleBarControl also places one compact page control in the
-- main window title bar, left of the window's own controls (2026-12-02).
Core.Capabilities:Register("account-title-control", 1)
