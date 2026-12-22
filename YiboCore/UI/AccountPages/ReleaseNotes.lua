-- 「更新说明」 account page (Docs/玩家更新说明规范.md §5.3): the release notes
-- bundled with every installed package, up to five versions each, regardless
-- of what this account has already seen.  Same content as the login popup.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local AddText = AccountView._internal.AddText
local Notes = Core._private.ReleaseNotes
local Renderer = Core._private.ReleaseNotesRenderer

local function CreateReleaseNotes(parent)
    parent.scroll = Theme:CreateScrollFrame(parent)
    parent.scroll:SetPoint("TOPLEFT", 0, 0)
    parent.scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    parent.content = CreateFrame("Frame", nil, parent.scroll)
    parent.content:SetPoint("TOPLEFT")
    parent.scroll:SetScrollChild(parent.content)
    local inset = Theme.Geometry.mainInset
    parent.title = AddText(parent.content, "GameFontNormalLarge", Theme.Font.title, COLORS.text)
    parent.title:SetPoint("TOPLEFT", inset, -inset)
    parent.intro = AddText(parent.content, "GameFontNormalSmall", Theme.Font.assist, COLORS.muted)
    parent.intro:SetPoint("TOPLEFT", parent.title, "BOTTOMLEFT", 0, -Theme.Space.xs)
    parent.intro:SetWordWrap(true)
    parent.notes = CreateFrame("Frame", nil, parent.content)

    local function Layout(scroll)
        local width = math.max(1, scroll:GetWidth() or 1)
        local textWidth = math.max(1, width - inset * 2 - Theme.Geometry.scrollbarGutter)
        parent.content:SetWidth(width)
        parent.title:SetText(Core:Text("RELEASE_NOTES.PAGE_TITLE"))
        local groups = parent.groups or {}
        parent.intro:SetText(Core:Text(#groups > 0 and "RELEASE_NOTES.PAGE_INTRO" or "RELEASE_NOTES.EMPTY"))
        parent.intro:SetWidth(textWidth)
        local y = inset + parent.title:GetStringHeight() + Theme.Space.xs + parent.intro:GetStringHeight() + Theme.Space.lg
        parent.notes:ClearAllPoints()
        parent.notes:SetPoint("TOPLEFT", parent.content, "TOPLEFT", inset, -y)
        parent.notes:SetWidth(textWidth)
        local notesHeight = Renderer:Render(parent.notes, groups, textWidth)
        parent.notes:SetHeight(math.max(1, notesHeight))
        local contentHeight = y + notesHeight + inset
        parent.content:SetHeight(contentHeight)
        scroll:SetContentHeight(contentHeight)
        scroll:RefreshScrollbar()
    end
    parent.Layout = Layout
    parent.scroll:SetScript("OnSizeChanged", Layout)
end

local function RefreshReleaseNotes(parent)
    parent.groups = Notes:GetAllGroups()
    if parent.Layout and parent.scroll then parent.Layout(parent.scroll) end
end

AccountView._pages["release-notes"] = Core.Locale:Bind(function() return {
    id = "release-notes", title = Core:Text("RELEASE_NOTES.PAGE_TITLE"), order = 990, internal = true,
    Create = CreateReleaseNotes, Refresh = RefreshReleaseNotes,
    GetSurfaceMetrics = AccountView._internal.GetAboutSurfaceMetrics,
} end)
