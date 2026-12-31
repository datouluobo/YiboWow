-- Internal account page for documenting quick operations across Yibo plugins.
local Core = _G.YiboCore
local AccountView = Core.AccountView
local Theme = Core.UITheme
local COLORS = Theme.Colors
local FOREVER = Core.Target and Core.Target:GetID() == "Forever"
local AddText = AccountView._internal.AddText

local function HelpRows(kind, coreTitle, coreBody)
    local rows = { { Core:Text(coreTitle), Core:Text(coreBody), addonName = Core.NAME } }
    local target = Core._private and Core._private.target
    local policies = target and target.addons or {}
    local names = {}
    for name in pairs(policies) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local keys = policies[name][kind]
        if keys then rows[#rows + 1] = { Core:Text(keys[1]), Core:Text(keys[2]), addonName = name } end
    end
    return rows
end
local OPERATIONS = Core.Locale:Bind(function()
    return HelpRows("operation", "CORE.YIBOCORE_ACCOUNT_OVERVIEW", "CORE.BROKER_MINIMAP_LEFT_CLICK_TO_TOGGLE_THE")
end)
local USAGE_NOTES = Core.Locale:Bind(function()
    return HelpRows("note", "CORE.ACCOUNT_OVERVIEW_355", "CORE.CHOOSE_A_BUSINESS_PAGE_ON_THE_LEFT")
end)

local function CreateHelp(parent)
    parent.scroll = Theme:CreateScrollFrame(parent)
    parent.scroll:SetPoint("TOPLEFT", 0, 0)
    parent.scroll:SetPoint("BOTTOMRIGHT", 0, 0)

    parent.content = CreateFrame("Frame", nil, parent.scroll)
    parent.scroll:SetScrollChild(parent.content)
    parent.title = AddText(parent.content, "GameFontNormalLarge", Theme.Font.title, COLORS.text)
    parent.title:SetPoint("TOPLEFT", Theme.Geometry.mainInset, -Theme.Geometry.mainInset)
    parent.title:SetText(Core:Text("CORE.QUICK_CONTROLS"))

    parent.intro = AddText(parent.content, "GameFontNormalSmall", Theme.Font.assist, COLORS.muted)
    parent.intro:SetPoint("TOPLEFT", parent.title, "BOTTOMLEFT", 0, -9)
    parent.intro:SetPoint("RIGHT", -20, 0); parent.intro:SetWordWrap(true)
    parent.intro:SetText("");parent.intro:Hide()
    parent.cards = {}

    for index, operation in ipairs(OPERATIONS) do
        local card = CreateFrame("Frame", nil, parent.content, "BackdropTemplate")
        Theme:ApplyPixelBackdrop(card)
        card:SetBackdropColor(COLORS.panel[1], COLORS.panel[2], COLORS.panel[3], 0.72)
        card:SetBackdropBorderColor(unpack(COLORS.lineSoft))

        card.addonName = operation.addonName
        card.title = AddText(card, "GameFontNormal", Theme.Font.body, COLORS.text)
        card.title:SetPoint("TOPLEFT", Theme.Space.xs, -Theme.Space.xs)
        card.title:SetWordWrap(true)
        card.title:SetText(operation[1])
        card.description = AddText(card, "GameFontNormalSmall", Theme.Font.assist, COLORS.muted)
        card.description:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
        card.description:SetPoint("RIGHT", card, "RIGHT", -Theme.Space.xs, 0)
        card.description:SetWordWrap(true)
        card.description:SetText(operation[2])
        parent.cards[index] = card
    end
    local notesHeading = AddText(parent.content, "GameFontNormal", Theme.Font.section, COLORS.controlEdge and COLORS.text or COLORS.accent)
    notesHeading:SetText(Core:Text("CORE.INTERFACE_GUIDE"))
    parent.notesHeading = notesHeading
    parent.notes = {}
    for index, note in ipairs(USAGE_NOTES) do
        local line = AddText(parent.content, "GameFontNormalSmall", Theme.Font.assist, COLORS.muted)
        line:SetWordWrap(true)
        local title = note[1] .. Core:Text("FORMAT.COLON")
        if FOREVER then title = AccountView._settingsKit:Colorize(title, COLORS.text) end
        line:SetText(title .. note[2])
        line.addonName = note.addonName
        parent.notes[index] = line
    end

    local function Layout(scroll)
        local width = math.max(1, scroll:GetWidth() or 1)
        parent.content:SetWidth(width)
        local inset, gap = Theme.Geometry.mainInset, Theme.Space.xs
        local paragraphGap = FOREVER and gap or Theme.Space.xxs
        if FOREVER then
            parent.title:SetWordWrap(true)
            parent.notesHeading:SetWordWrap(true)
            parent.title:SetWidth(math.max(1, width - 2 * inset))
            parent.notesHeading:SetWidth(math.max(1, width - 2 * inset))
        end
        local columns = width >= 600 and 2 or 1
        local cardWidth = math.max(1, math.floor((width - 2 * inset - (columns - 1) * gap) / columns))
        local contentHeight = inset + parent.title:GetStringHeight() + gap
        -- Cards for a business addon appear only while it is available on
        -- this target (`addon-availability:1`); Core's own card always shows.
        local visible = {}
        for _, card in ipairs(parent.cards) do
            local shown = card.addonName == Core.NAME or Core.Addons:IsAvailable(card.addonName)
            card:SetShown(shown)
            if shown then visible[#visible + 1] = card end
        end
        for first = 1, #visible, columns do
            local last = math.min(first + columns - 1, #visible)
            local height = 0
            for index = first, last do
                local card = visible[index]
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", parent.content, "TOPLEFT", inset + (index - first) * (cardWidth + gap), -contentHeight)
                card:SetWidth(cardWidth)
                card.title:SetWidth(math.max(1, cardWidth - Theme.Space.xs * 2))
                card.description:SetWidth(math.max(1, cardWidth - Theme.Space.xs * 2))
                height = math.max(height, Theme.Space.xs * 2 + Theme.Space.xxs + card.title:GetStringHeight() + card.description:GetStringHeight())
            end
            for index = first, last do visible[index]:SetHeight(height) end
            contentHeight = contentHeight + height + gap
        end
        parent.notesHeading:ClearAllPoints()
        parent.notesHeading:SetPoint("TOPLEFT", parent.content, "TOPLEFT", inset, -contentHeight - gap)
        local previous = parent.notesHeading
        contentHeight = contentHeight + gap + parent.notesHeading:GetStringHeight()
        for _, line in ipairs(parent.notes) do
            local shown = line.addonName == Core.NAME or Core.Addons:IsAvailable(line.addonName)
            line:SetShown(shown)
            if shown then
                line:ClearAllPoints()
                line:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -paragraphGap)
                line:SetWidth(math.max(1, width - 2 * inset))
                previous = line
                contentHeight = contentHeight + math.max(18, line:GetStringHeight()) + paragraphGap
            end
        end
        parent.content:SetHeight(contentHeight)
        scroll:SetContentHeight(contentHeight)
        scroll:RefreshScrollbar()
    end
    parent.Layout = Layout
    Layout(parent.scroll)
    parent.scroll:SetScript("OnSizeChanged", Layout)
end

local function RefreshHelp(parent)
    if parent.Layout and parent.scroll then parent.Layout(parent.scroll) end
    if parent.scroll then parent.scroll:RefreshScrollbar() end
end

AccountView._pages.help = Core.Locale:Bind(function() return {
    id = "help", title = Core:Text("CORE.HELP"), order = 990, internal = true,
    Create = CreateHelp, Refresh = RefreshHelp,
    GetSurfaceMetrics = AccountView._internal.GetAboutSurfaceMetrics,
} end)
