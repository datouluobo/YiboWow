local Addon = _G.YiboTaskHub
local Page = Addon.AccountPage
local function ContentTop(theme)
    return theme.Geometry.mainInset + theme.Size.action + theme.Space.xs
end
local CreateOverview, RefreshOverview, OverviewMetrics = Page.Create, Page.Refresh, Page.GetSurfaceMetrics
function Page.Create(frame)
    local Theme = Addon.Core.UITheme
    local contentTop = ContentTop(Theme)
    frame.overview = CreateFrame("Frame", nil, frame)
    frame.overview:SetPoint("TOPLEFT", 0, -contentTop); frame.overview:SetPoint("BOTTOMRIGHT")
    CreateOverview(frame.overview)
    frame.targets = CreateFrame("Frame", nil, frame)
    frame.targets:SetPoint("TOPLEFT", 0, -(contentTop + Theme.Size.standard + Theme.Space.xs)); frame.targets:SetPoint("BOTTOMRIGHT")
    Addon.TargetsPage.Create(frame.targets)
    frame.goals = CreateFrame("Frame", nil, frame)
    frame.goals:SetPoint("TOPLEFT", 0, -contentTop); frame.goals:SetPoint("BOTTOMRIGHT")
    Addon.GoalEditor.Create(frame.goals)
    frame.back = Addon.Core.UITheme:CreateButton(frame, 180, Addon:T("TEXT.BACK_TO_GOAL_MANAGEMENT.D16267"), "secondary")
    frame.back:SetPoint("TOPLEFT", Theme.Geometry.mainInset, -contentTop)
    frame.back:SetScript("OnClick", function() Page.activeTab = "goals"; Addon.Core.AccountView:NotifyPageChanged(Addon.PAGE_ID) end)
    frame.tabs = Addon.Core.UITheme:CreateBusinessTabs(frame, { { id = "overview", title = Addon:T("TEXT.OVERVIEW.5F32FF") }, { id = "goals", title = Addon:T("GOALS_TAB") } }, function(id)
        Page.activeTab = id; Page.Refresh(frame, frame.context); Addon.Core.AccountView:NotifyPageChanged(Addon.PAGE_ID)
    end)
end
function Page.Refresh(frame, context)
    if not frame.overview then return RefreshOverview(frame, context) end
    frame.context = context
    local preview, targets = context.preview, Page.activeTab == "targets" and not context.preview
    frame.tabs:SetShown(not preview); frame.tabs:SetActive(targets and "goals" or (Page.activeTab or "overview"))
    frame.back:SetShown(targets)
    local goals = Page.activeTab == "goals" and not preview
    frame.goals:SetShown(goals)
    frame.overview:SetShown(not targets and not goals); frame.targets:SetShown(targets)
    frame.overview:ClearAllPoints(); frame.overview:SetPoint("TOPLEFT", 0, preview and 0 or -ContentTop(Addon.Core.UITheme)); frame.overview:SetPoint("BOTTOMRIGHT")
    if goals then Addon.GoalEditor.Refresh(frame.goals, context) elseif targets then Addon.TargetsPage.Refresh(frame.targets, context) else RefreshOverview(frame.overview, context) end
end
function Page.GetSurfaceMetrics(context)
    if not context.preview and (Page.activeTab == "targets" or Page.activeTab == "goals") then
        local editor = Addon.GoalEditor
        local height = Page.activeTab == "targets" and 418 or math.max(380, editor.draft and editor.requiredHeight or 0)
        return { minContentWidth = 466, naturalContentWidth = 1040, minContentHeight = height, naturalContentHeight = math.max(530, height), horizontalOverflow = "none", verticalOverflow = "none" }
    end
    local result = OverviewMetrics(context)
    if not context.preview then
        local contentTop = ContentTop(Addon.Core.UITheme)
        result.minContentHeight = result.minContentHeight + contentTop
        result.naturalContentHeight = result.naturalContentHeight + contentTop
    end
    return result
end
