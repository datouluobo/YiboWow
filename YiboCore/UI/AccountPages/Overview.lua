-- Internal account pages are loaded after AccountView.lua.  They own page-specific
-- presentation while AccountView remains the shared shell and public API.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local Helpers = AccountView._internal
local AddText = Helpers.AddText
local Copy = Helpers.Copy
local PageEnabled = Helpers.PageEnabled
local INSET = Theme.Geometry.mainInset
local SUMMARY_TOP, SUMMARY_PITCH, ACTION_PITCH = INSET + Theme.Size.compact + Theme.Space.xs, 30, 32

local function CreateOverviewRow(parent, index, titleWidth)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
    row:SetBackdropColor(unpack(Theme:GetDataRowColor(index)))
    row.title = AddText(row, "GameFontNormalSmall", nil, COLORS.text)
    row.title:SetPoint("LEFT", 8, 0)
    row.title:SetWidth(titleWidth)
    row.title:SetWordWrap(false)
    row.text = AddText(row, "GameFontNormalSmall", nil, COLORS.muted)
    row.text:SetPoint("LEFT", row.title, "RIGHT", 8, 0)
    row.text:SetPoint("RIGHT", -22, 0)
    row.text:SetWordWrap(false)
    local arrow = Theme:CreateText(row, Theme.Font.assist, COLORS.muted, "RIGHT")
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetText(">")
    row:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(COLORS.toolbar))
        Theme:ShowTooltip(self, self.title:GetText(), { self.text:GetText() })
    end)
    row:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(Theme:GetDataRowColor(index)))
        GameTooltip:Hide()
        if GameTooltip.YiboOpaqueBackground then GameTooltip.YiboOpaqueBackground:Hide() end
    end)
    row:SetScript("OnClick", function(self) AccountView:ShowPage(self.pageID) end)
    return row
end

local function CreateOverview(parent)
    parent.scroll = Theme:CreateScrollFrame(parent)
    parent.scroll:SetPoint("TOPLEFT", 0, 0); parent.scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    parent.content = CreateFrame("Frame", nil, parent.scroll); parent.scroll:SetScrollChild(parent.content)
    local content = parent.content
    parent.scroll:HookScript("OnSizeChanged", function(_, width)
        content:SetWidth(math.max(1, width))
    end)
    parent.heading = AddText(content, "GameFontNormalLarge", nil, COLORS.text); parent.heading:SetPoint("TOPLEFT", INSET, -INSET); parent.heading:SetText(Core:Text("CORE.ADDON_SUMMARIES"))
    parent.characterSummary = AddText(content, "GameFontNormalSmall", nil, COLORS.muted); parent.characterSummary:Hide()
    parent.actionHeading = AddText(content, "GameFontNormalSmall", nil, COLORS.muted); parent.actionHeading:SetPoint("TOPLEFT", 20, -47); parent.actionHeading:SetText(Core:Text("CORE.NEXT_ACTIONS"))
    parent.lines = {}
    parent.actions = {}
end

local function RefreshOverview(parent, context)
    local lines = {}
    local actions = {}
    local actionsPerPage = {}
    local pageCharacters = {}
    local function CollectPageValue(page, callbackName)
        local ok, result = xpcall(function()
            if not pageCharacters[page.id] then pageCharacters[page.id] = AccountView:BuildContext(page).characters end
            return page[callbackName](pageCharacters[page.id])
        end, function(message) return tostring(message) end)
        if not ok then
            page.lastError = result
            return nil
        end
        return result
    end
    for _, page in ipairs(AccountView._pageOrder) do
        if PageEnabled(page) and type(page.GetSummary) == "function" then
            local summary = CollectPageValue(page, "GetSummary")
            if summary and summary ~= "" then lines[#lines + 1] = { title = page.title, text = summary, pageID = page.id } end
        end
        if PageEnabled(page) and type(page.GetActions) == "function" then
            for _, suppliedAction in ipairs(CollectPageValue(page, "GetActions") or {}) do
                if type(suppliedAction) == "table" and (actionsPerPage[page.id] or 0) < 3 then
                    local action = Copy(suppliedAction)
                    action.pageID = page.id
                    action.pageTitle = page.title
                    action.addonName = page.addonName
                    actions[#actions + 1] = action
                    actionsPerPage[page.id] = (actionsPerPage[page.id] or 0) + 1
                end
            end
        end
    end
    table.sort(actions, function(left, right)
        if (left.priority or 0) ~= (right.priority or 0) then return (left.priority or 0) > (right.priority or 0) end
        if tostring(left.pageTitle) ~= tostring(right.pageTitle) then return tostring(left.pageTitle) < tostring(right.pageTitle) end
        return tostring(left.title) < tostring(right.title)
    end)
    for index, line in ipairs(lines) do
        local button = parent.lines[index]
        if not button then
            local y = -SUMMARY_TOP - ((index - 1) * SUMMARY_PITCH)
            button = CreateOverviewRow(parent.content, index, 125)
            button:SetHeight(SUMMARY_PITCH)
            button:SetPoint("TOPLEFT", INSET, y)
            button:SetPoint("TOPRIGHT", -INSET, y)
            parent.lines[index] = button
        end
        button.title:SetText(line.title); button.text:SetText(line.text); button.pageID = line.pageID; button:Show()
    end
    for index = #lines + 1, #parent.lines do parent.lines[index]:Hide() end
    local actionBase = SUMMARY_TOP + #lines * SUMMARY_PITCH + (#lines > 0 and Theme.Space.md or 0)
    parent.actionHeading:ClearAllPoints(); parent.actionHeading:SetPoint("TOPLEFT", INSET, -actionBase)
    local actionLimit = 8
    if context and context.preview then
        -- 悬停预览没有滚动区。按当前内容区高度收紧行动条数，确保每一条
        -- 都完整落在窗口内，而不是让底部条目溢出预览框。
        local availableHeight = parent:GetHeight() or 0
        local firstActionBottom = actionBase + 24 + ACTION_PITCH
        if availableHeight >= firstActionBottom then
            actionLimit = math.min(8, 1 + math.floor((availableHeight - firstActionBottom) / ACTION_PITCH))
        else
            actionLimit = 0
        end
    end
    local visibleActionCount = math.min(#actions, actionLimit)
    parent.actionHeading:SetText(#actions > 0 and (Core:Text("FORMAT.NEXT_ACTIONS", visibleActionCount, #actions)) or Core:Text("CORE.NO_ACCOUNT_ACTIONS_NEED_ATTENTION"))
    local contentHeight = actionBase + 24
    local paneWidth = context.surfaceAvailableWidth or parent.scroll:GetWidth()
    for index = 1, visibleActionCount do
        local action = actions[index]
        local button = parent.actions[index]
        if not button then
            button = CreateOverviewRow(parent.content, index, 210)
            parent.actions[index] = button
        end
        local y = -contentHeight
        button.title:SetWidth(math.max(1, math.min(320, math.floor((paneWidth - 48) * 0.42))))
        button.title:SetWordWrap(not context.preview)
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", parent.content, "TOPLEFT", INSET, y); button:SetPoint("TOPRIGHT", parent.content, "TOPRIGHT", -INSET, y)
        button.title:SetText((action.pageTitle or Core:Text("CORE.ADDON")) .. " · " .. (action.title or Core:Text("CORE.CHARACTER"))); button.text:SetText(action.text or "")
        local height = context.preview and ACTION_PITCH or math.max(ACTION_PITCH, button.title:GetStringHeight() + 6)
        button:SetHeight(height)
        contentHeight = contentHeight + height
        button.pageID = action.pageID; button:Show()
    end
    for index = visibleActionCount + 1, #parent.actions do parent.actions[index]:Hide() end
    contentHeight = contentHeight + INSET
    parent.content:SetSize(math.max(1, parent.scroll:GetWidth() or 1), math.max(1, contentHeight))
    parent.scroll:SetContentHeight(parent.content:GetHeight())
    parent.scroll:RefreshScrollbar()
end

AccountView._pages.overview = Core.Locale:Bind(function() return {
    id = "overview", title = Core:Text("CORE.OVERVIEW"), order = -20, internal = true, previewEnabled = true,
    firstUseTip = { title = Core:Text("CORE.ACCOUNT_OVERVIEW_355"), lines = { Core:Text("CORE.CHOOSE_A_BUSINESS_PAGE_ON_THE_LEFT") } },
    Create = CreateOverview, Refresh = RefreshOverview,
    GetSurfaceMetrics = Helpers.GetOverviewSurfaceMetrics,
} end)
