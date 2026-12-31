-- Player release notes presentation (Docs/玩家更新说明规范.md §5.2, §5.3).
-- One renderer feeds both the login popup and the 「更新说明」 account page.
local Core = _G.YiboCore
local Theme = Core.UITheme
local COLORS = Theme.Colors
local FOREVER = Core.Target and Core.Target:GetID() == "Forever"
local Notes = Core._private.ReleaseNotes

local Renderer = {}
Core._private.ReleaseNotesRenderer = Renderer

local SECTION_KEYS = { added = "RELEASE_NOTES.ADDED", improved = "RELEASE_NOTES.IMPROVED", fixed = "RELEASE_NOTES.FIXED" }
local INDENT = Theme.Space.sm

local function Acquire(content, kind, size, color)
    local pool = content.releaseNotePool
    pool.used[kind] = (pool.used[kind] or 0) + 1
    pool[kind] = pool[kind] or {}
    local region = pool[kind][pool.used[kind]]
    if not region then
        if kind == "rule" then
            region = Theme:CreatePixelRule(content, "horizontal", { color = COLORS.lineSoft })
        else
            region = Theme:CreateText(content, size, color, "LEFT")
            region:SetWordWrap(true)
            region:SetJustifyV("TOP")
        end
        pool[kind][pool.used[kind]] = region
    end
    if kind ~= "rule" then
        Theme:ApplyTextStyle(region, size)
        region:SetJustifyV("TOP")
        region:SetTextColor(color[1], color[2], color[3])
    end
    region:ClearAllPoints()
    region:Show()
    return region
end

-- Renders groups into `content` at `width`; returns the content height.
function Renderer:Render(content, groups, width)
    content.releaseNotePool = content.releaseNotePool or {}
    local pool = content.releaseNotePool
    for kind, regions in pairs(pool) do
        if kind ~= "used" then for _, region in ipairs(regions) do region:Hide() end end
    end
    pool.used = {}
    width = math.max(1, width or 1)
    local y = 0
    local function Text(kind, size, color, value, indent, gapBefore)
        local text = Acquire(content, kind, size, color)
        y = y + (gapBefore or 0)
        text:SetWidth(math.max(1, width - (indent or 0)))
        text:SetText(value)
        text:SetPoint("TOPLEFT", content, "TOPLEFT", indent or 0, -y)
        y = y + math.max(size, text:GetStringHeight())
        return text
    end
    for groupIndex, group in ipairs(groups or {}) do
        Text("addon", FOREVER and Theme.Font.title or Theme.Font.section, COLORS.controlEdge and COLORS.text or COLORS.accent, group.displayName or group.name, 0, groupIndex > 1 and Theme.Space.lg or 0)
        local rule = Acquire(content, "rule")
        y = y + Theme.Space.xxs
        rule:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        rule:SetPoint("TOPRIGHT", content, "TOPLEFT", width, -y)
        y = y + 1
        for releaseIndex, release in ipairs(group.releases) do
            local heading = release.date and Core:Text("RELEASE_NOTES.VERSION_DATE", release.version, release.date)
                or Core:Text("RELEASE_NOTES.VERSION", release.version)
            Text("version", Theme.Font.body, COLORS.text, heading, 0, releaseIndex > 1 and Theme.Space.md or Theme.Space.xs)
            if release.notice then
                Text("notice", Theme.Font.assist, COLORS.warning,
                    Core:Text("RELEASE_NOTES.NOTICE", Notes.PickText(release.notice)), INDENT, Theme.Space.xxs)
            end
            for _, section in ipairs(Notes.SECTIONS) do
                local items = release[section]
                if items then
                    Text("section", FOREVER and Theme.Font.assist or Theme.Font.meta, COLORS.controlEdge and COLORS.muted or COLORS.accent, Core:Text(SECTION_KEYS[section]), INDENT, Theme.Space.xs)
                    for _, item in ipairs(items) do
                        Text("item", Theme.Font.assist, COLORS.text,
                            Core:Text("RELEASE_NOTES.ITEM", Notes.PickText(item)), INDENT, FOREVER and Theme.Space.xxs or 2)
                    end
                end
            end
        end
    end
    return math.ceil(y)
end

-- Login popup: small, fixed size, scrolls, only a close button.
local Popup = {}
Core.ReleaseNotesPopup = Popup
local POPUP_WIDTH, POPUP_HEIGHT = 460, 420

function Popup:Create()
    if self.frame then return self.frame end
    local frame = CreateFrame("Frame", "YiboCoreReleaseNotes", UIParent, "BackdropTemplate")
    self.frame = frame
    frame:SetFrameStrata("DIALOG"); frame:SetToplevel(true); frame:SetClampedToScreen(true)
    frame:EnableMouse(true); frame:SetMovable(true); frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(control) control:StartMoving() end)
    frame:SetScript("OnDragStop", function(control) control:StopMovingOrSizing() end)
    Theme:ApplyPixelBackdrop(frame)
    frame:SetBackdropColor(unpack(COLORS.bg)); frame:SetBackdropBorderColor(unpack(COLORS.line))
    if UISpecialFrames then table.insert(UISpecialFrames, "YiboCoreReleaseNotes") end

    local inset = Theme.Space.sm
    frame.close = Theme:CreateButton(frame, Theme.Size.compact, "×")
    frame.close:SetHeight(Theme.Size.compact)
    frame.close:SetPoint("TOPRIGHT", -inset + 4, -inset + 4)
    frame.close.label:SetFont(STANDARD_TEXT_FONT, Theme.Font.section)
    frame.close:SetScript("OnClick", function() frame:Hide() end)
    Theme:BindTooltip(frame.close, Core:Text("RELEASE_NOTES.CLOSE"))

    frame.title = Theme:CreateText(frame, Theme.Font.title, COLORS.text, "LEFT")
    frame.title:SetPoint("TOPLEFT", inset, -inset)
    frame.title:SetPoint("RIGHT", frame.close, "LEFT", -Theme.Space.xs, 0)
    frame.title:SetText(Core:Text("RELEASE_NOTES.POPUP_TITLE"))

    frame.scroll = Theme:CreateScrollFrame(frame)
    frame.scroll:SetPoint("TOPLEFT", inset, -(inset + Theme.Size.compact + Theme.Space.xs))
    -- The scroll frame moves its right edge by the gutter while its bar shows;
    -- content width always reserves that gutter so text never reflows.
    frame.scroll:SetPoint("BOTTOMRIGHT", -inset, inset)
    frame.content = CreateFrame("Frame", nil, frame.scroll)
    frame.content:SetPoint("TOPLEFT")
    frame.scroll:SetScrollChild(frame.content)
    return frame
end

function Popup:Show(groups)
    if type(groups) ~= "table" or #groups == 0 then return false end
    local frame = self:Create()
    local width = math.min(POPUP_WIDTH, math.max(320, (UIParent:GetWidth() or POPUP_WIDTH) - 32))
    local height = math.min(POPUP_HEIGHT, math.max(240, (UIParent:GetHeight() or POPUP_HEIGHT) - 32))
    frame:SetSize(width, height)
    frame:ClearAllPoints(); frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    frame.title:SetText(Core:Text("RELEASE_NOTES.POPUP_TITLE"))
    frame.groups = groups
    frame:Show()
    local contentWidth = width - Theme.Space.sm * 2 - Theme.Geometry.scrollbarGutter
    frame.content:SetWidth(contentWidth)
    local contentHeight = Renderer:Render(frame.content, groups, contentWidth)
    frame.content:SetHeight(math.max(1, contentHeight))
    frame.scroll:SetVerticalScroll(0)
    frame.scroll:SetContentHeight(contentHeight)
    frame.scroll:RefreshScrollbar()
    return true
end

function Popup:IsShown()
    return self.frame ~= nil and self.frame:IsShown()
end
