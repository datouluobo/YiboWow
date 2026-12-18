-- Real Core account shell across the shipping targets and both session languages.
local Boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
local checks = 0
local function Check(value, label)
    checks = checks + 1
    assert(value, label)
end

for _, target in ipairs({ 'Forever', 'Mists', 'Retail' }) do
    for _, language in ipairs({ 'zhCN', 'enUS' }) do
        local cursorX, cursorY = 0, 0
        local function Configure(e)
            e.GetLocale = function() return language end
            e.GetCursorPosition = function() return cursorX, cursorY end
            e.UIParent:SetSize(1280, 720)
            local frame = getmetatable(e.UIParent).__index
            frame.GetRegions = function() end
        end
        local env, core, event, flush = Boot(target, nil, nil, Configure, nil, target == 'Forever' and arg and arg[1] or nil,
            target == 'Forever' and arg and arg[1] and 'YiboCore.toc' or nil)
        event('ADDON_LOADED'); event('PLAYER_LOGIN'); flush()
        local view, theme = core.AccountView, core.UITheme
        local parent = env.CreateFrame("Frame", nil, env.UIParent)
        local custom = env.CUSTOM_CLASS_COLORS
        env.CUSTOM_CLASS_COLORS = { MAGE = {r = 0.2, g = 0.6, b = 0.9} }
        local role = theme:CreateDropdown(parent, 130, {
            { value = "one", label = "One", class = "MAGE" }, { value = "two", label = "All" },
        }, "character")
        local filter = theme:CreateDropdown(parent, 130)
        local tab = theme:CreateButton(parent, 130, "Tab", "view")
        Check(role.characterMarker and not role.characterMarker:IsShown(), "blank character picker has no active marker")
        Check(not filter.characterMarker and tab.viewMarker and not tab.characterMarker,
            "regular filters and tabs retain their original styles")
        role.menu:Show()
        role:SetValue("one")
        Check(role.characterMarker:IsShown() and role.menu.buttons[1].characterMarker:IsShown()
            and not role.menu.buttons[2].characterMarker:IsShown(), "the shared character style identifies the selected option")
        Check(role.label.textColor[1] == 0.2 and role.menu.buttons[1].label.textColor[2] == 0.6,
            "custom class color reaches the selected value and its menu option")
        role:SetValue("two")
        Check(not role.menu.buttons[1].characterMarker:IsShown() and role.menu.buttons[2].characterMarker:IsShown(),
            "switching roles moves the selection marker")
        Check(role.label.textColor[1] == theme.Colors.text[1],
            "switching to an option without a class clears the previous color")
        role:SetOptions({ { value = "two", label = "All" } })
        Check(role.menu.buttons[1].label.textColor[1] == theme.Colors.text[1], "reused menu rows clear the previous class")
        env.CUSTOM_CLASS_COLORS = custom
        role.menu:Hide()
        local function Paint(parent, context)
            parent.surfaceWidth, parent.surfaceHeight = context.surfaceAvailableWidth, context.surfaceAvailableHeight
        end
        local columnCount = 8
        for n = 1, 16 do
            local owner = 'LayoutFixture' .. n
            Check(core:RegisterAddon(owner, { requiredAPI = 13 }), 'fixture owner')
            Check(view:RegisterPage(owner, {
                id = 'layout.' .. n, title = 'Layout ' .. n,
                icon = 'Interface/Icons/INV_Misc_Book_11',
                columnPager = n == 2,
                Create = function() end, Refresh = n == 2 and function(parent, context)
                    Paint(parent, context)
                    local columns = {}
                    for index = 1, columnCount do columns[index] = index end
                    local width = context.surfaceAvailableHeight >= 480 and 4 or 3
                    local _, info = view:GetColumnPage('layout.2', 'fields', columns, width, 0, 1, 1)
                    view:UpdateColumnPager(parent, 'layout.2', 'fields', info, parent)
                end or n == 3 and function(parent, context)
                    parent.columns, parent.slice = view:GetColumnPageByWidth('layout.3', 'fields',
                        { 'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h' }, context.surfaceAvailableWidth, 100,
                        function() return 100 end)
                end or Paint,
                GetSurfaceMetrics = n == 1 and function()
                    return { minContentWidth = 880, minContentHeight = 560, naturalContentWidth = 1200 }
                end or function() return { minContentWidth = 120, minContentHeight = 120 } end,
            }), 'fixture page')
        end

        local settings = view:GetSettings()
        settings.width, settings.height = 1190, 690
        settings.pageSizes['characters:default'] = { width = 960, height = 350 }
        settings.pageSizes['layout.1:default'] = { width = 1100, height = 650 }
        view:Toggle('characters'); flush()
        local frame = view.frame
        local function Fixed(label)
            Check(frame:GetWidth() == 800 and frame:GetHeight() == 544, label)
        end
        Fixed('archive uses the common shell')
        Check(view:SetWindowDimension('width', '1100'), 'title test has room for the full identity')
        local coreIcon = 'Interface\\AddOns\\YiboCore\\Media\\YiboCoreIcon'
        for _, pageID in ipairs({ 'characters', 'overview', 'characters' }) do
            view:ShowPage(pageID); flush()
            local _, _, _, titleInset = frame.title:GetPoint(1)
            Check(frame.pageIcon:IsShown() and frame.pageIcon:GetTexture() == coreIcon and titleInset == 44,
                pageID .. ' uses the Core title icon and the standard icon inset')
        end
        Check(view:SetWindowDimension('width', '800'), 'restore the standard shell width')
        flush()
        local archive = frame.instances.characters
        local budget = frame:GetWidth() - frame.nav:GetWidth() - 3
        Check(not archive.listHeader:IsShown() or archive.listHeader:GetWidth() <= budget, 'archive fields fit their paginated viewport')
        local fieldSettings = settings.characterArchive.fields
        local definitions = core.Fields:GetByConsumer('character-archive')
        for _, field in ipairs(definitions) do
            fieldSettings[field.id] = field.id == 'character.identity' or field.id == 'character.level'
        end
        view:RefreshPage(); flush()
        local current = core.Characters:GetCurrent()
        local nameWidth = theme:GetCompactColumnWidth(core:Text('CORE.CHARACTER'),
            { core.Characters:DisplayName(current, { realmMode = 'full' }) })
        local levelWidth = theme:GetCompactColumnWidth(core:Text('CORE.LEVEL'), { tostring(current.level) }, nil, theme.Font.body + 1)
        -- The identity column is sized to the visible name but capped at a share of the
        -- paged budget (GetPagedArchiveColumns); a realm-qualified name (Mists) can
        -- exceed it. Read the share from source instead of freezing a width.
        local archiveSource = assert(io.open('YiboCore/UI/AccountPages/CharacterArchive.lua')):read('*a')
        local identityShare = tonumber(archiveSource:match('local fixed = identity and math%.min%(widths%[identity%], math%.max%(1, math%.floor%(budget %* ([%d%.]+)%)%)%)'))
        Check(identityShare and identityShare > 0 and identityShare < 1, 'archive identity share is read from source')
        local identityWidth = archive.listHeader.dynamicCells[1]:GetWidth()
        Check(identityWidth == nameWidth or (identityWidth < nameWidth and identityWidth <= budget * identityShare),
            'archive sizes the identity column to the visible name, capped by the identity share')
        Check(archive.listHeader.dynamicCells[2]:GetWidth() == levelWidth, 'numeric field keeps its content width on a wide page')
        Check(archive.rows[1].dynamicCells[1]:GetWidth() == identityWidth
            and archive.rows[1].dynamicCells[2]:GetWidth() == levelWidth, 'archive headers and rows share the measured widths')
        env.wipe(fieldSettings)
        view:RefreshPage(); flush()
        local navWidth = frame.nav:GetWidth()
        local count = 0
        for _, button in ipairs(frame.navButtons) do if button:IsShown() then count = count + 1 end end
        Check(count >= 20 and frame.navButtons[1].pageID == 'overview', 'main navigation retains every page and starts at overview')
        Check(frame.navScroll.contentHeight > frame:GetHeight() - theme.Geometry.titleBar, 'navigation can scroll past one screen')
        Check(frame.navButtons[count].pageID == 'about', 'about remains last navigation item')

        local togglePoint = frame.navToggle:GetPoint(1)
        local _, _, _, _, bottomInset = frame.navScroll:GetPoint(2)
        Check(togglePoint == 'BOTTOMLEFT' and bottomInset == theme.Size.standard + theme.Space.xs,
            'sidebar toggle is pinned below the scroll viewport')
        frame.navToggle:Fire("OnClick")
        Fixed('collapse keeps the outer shell size')
        Check(frame.navMode == 'icons' and #frame.navHeadings > 0 and not frame.navHeadings[1]:IsShown(),
            'compact mode removes labels and headings')
        local firstIcon, secondIcon = frame.navButtons[1], frame.navButtons[2]
        local _, firstX, firstY = firstIcon:GetPoint(1)
        local _, secondX, secondY = secondIcon:GetPoint(1)
        Check(firstX < secondX and firstY == secondY, 'too many icons for one column produce two columns')
        Check(secondIcon.icon:IsShown() and not secondIcon.label:IsShown() and secondIcon.tooltipTitle,
            'collapsed route retains icon and tooltip')
        firstIcon:Fire("OnClick")
        Check(view.activePageID == 'overview' and frame.navMode == 'icons', 'icon changes page without expanding sidebar')
        view:ShowSettings('general')
        Check(not frame.navToggle:IsShown() and frame.nav:GetWidth() == navWidth, 'settings keep their full navigation')
        local _, _, _, _, settingsInset = frame.navScroll:GetPoint(2)
        Check(settingsInset == 0, 'settings recover the full height of the navigation scroll viewport')
        Check(frame.navButtons[1].settingsTargetID == 'general' and not frame.navButtons[1].icon:IsShown(),
            'settings navigation starts with Core and has no redundant back route')
        local standaloneIcon = 'Interface/Icons/INV_Misc_Note_01'
        Check(core:RegisterSettingsPanel('LayoutFixture1', { id = 'layout.settings-only', title = 'Standalone',
            icon = standaloneIcon, CreateSettingsPanel = function() return 20 end }), 'standalone settings fixture')
        view:SelectSettingsTarget('sorting')
        local hostedIcon, standalone
        for _, button in ipairs(frame.navButtons) do
            if button.settingsTargetID == 'layout.1' then hostedIcon = button.icon end
            if button.settingsTargetID == 'addon-settings:layout.settings-only' then standalone = button.icon end
        end
        Check(hostedIcon and hostedIcon:IsShown() and hostedIcon:GetTexture() == 'Interface/Icons/INV_Misc_Book_11',
            'hosted settings show the source page icon')
        Check(standalone and standalone:IsShown() and standalone:GetTexture() == standaloneIcon,
            'standalone settings show the registered icon')
        Check(frame.settingsButton.label:GetText() == core:Text('NAV.RETURN_TO_MAIN')
            and frame.settingsButton.kind == 'primary', 'settings header shows the primary return action')
        frame.settingsButton:Fire('OnClick')
        Check(view.activePageID == 'overview' and frame.navMode == 'icons' and frame.nav:GetWidth() < navWidth,
            'header returns to the originating page and restores the collapsed sidebar')
        Check(frame.settingsButton.label:GetText() == core:Text('CORE.SETTINGS')
            and frame.settingsButton.kind == 'secondary', 'main window restores its settings action')
        Check(view:GoBack() and view.activePageID == 'characters', 'programmatic history skips settings')
        firstIcon:Fire('OnClick')
        for n = 8, 16 do settings.pages['layout.' .. n] = false end
        local discoveryVisibility = {}
        for _, addon in ipairs(core.AddonCatalog) do
            if addon.accountPageID and not view._pages[addon.accountPageID] then
                discoveryVisibility[addon.accountPageID] = settings.pages[addon.accountPageID] == nil and 'unset' or settings.pages[addon.accountPageID]
                settings.pages[addon.accountPageID] = false
            end
        end
        view:RefreshPage()
        local _, compactX, compactY = secondIcon:GetPoint(1)
        Check(firstX == compactX and firstY > compactY, 'a list that fits reflows to one column')
        Check(frame.instances.overview:GetParent() == frame.content, 'collapsed navigation keeps the page in the normal content host')
        for n = 8, 16 do settings.pages['layout.' .. n] = nil end
        for id, value in pairs(discoveryVisibility) do
            if value == 'unset' then settings.pages[id] = nil else settings.pages[id] = value end
        end
        frame.navToggle:Fire("OnClick")
        Fixed('expand keeps the outer shell size')
        Check(frame.nav:GetWidth() == navWidth and frame.navHeadings[1]:IsShown()
            and secondIcon.label:IsShown(), 'expand restores grouped navigation and labels')

        local setSize, writes = frame.SetSize, 0
        frame.SetSize = function(self, ...)
            writes = writes + 1
            return setSize(self, ...)
        end

        view:ShowPage('layout.1'); flush()
        Fixed('wide business page uses the same shell')
        local instance = frame.instances['layout.1']
        Check(frame.pageViewport.instance == instance and frame.pageViewport.horizontal:IsShown(), 'wide controls get a horizontal viewport')
        Check(instance.surfaceWidth == 880 and instance.surfaceHeight == 560, 'business page still receives its declared minimum content size')
        frame.pageViewport.horizontal:SetValue(120)
        local _, _, _, offset = instance:GetPoint(1)
        Check(offset == -120, 'slider exposes the right side of the page')
        view:RefreshPage()
        Check(frame.pageViewport.offset == 120, 'ordinary refresh keeps horizontal reading position')
        view:ShowPage('layout.2')
        Fixed('regular business page uses the same shell')
        Check(not frame.pageViewport:IsShown() and instance:GetParent() == frame.content, 'overflow viewport detaches cleanly')
        Check(frame.instances['layout.2'].surfaceWidth == budget, 'regular business page receives the actual pane width')
        local paged = frame.instances['layout.2']
        local _, _, _, _, bottomInset = paged:GetPoint(2)
        Check(frame.columnPagerFooter:IsShown() and paged.yiboColumnPager.next:GetParent() == frame.columnPagerFooter,
            'column pager lives in the Core footer')
        Check(bottomInset == theme.Size.compact + theme.Space.xs, 'page content stops above the pager')
        local pagedHeight = paged.surfaceHeight
        paged.yiboColumnPager.next:GetScript('OnClick')()
        Check(settings.columnPages['layout.2'].fields == 2,
            'next keeps the selected page when the footer changes the column count')
        columnCount = 4
        view:RefreshPage()
        local _, _, _, _, singleInset = paged:GetPoint(2)
        Check(not frame.columnPagerFooter:IsShown() and singleInset == 0
            and paged.surfaceHeight == pagedHeight + bottomInset, 'single page gets the entire pager height back')
        columnCount = 8
        view:RefreshPage()
        Check(frame.columnPagerFooter:IsShown() and paged.surfaceHeight == pagedHeight,
            'bringing back the pager restores the previous data height')

        -- settings-workbench:2 pages plus the legacy IDs that alias onto them.
        for _, section in ipairs({ 'general', 'window', 'roster', 'ordering', 'entries', 'fields', 'bar',
            'core', 'sorting', 'filters', 'display' }) do
            local previousTarget = view:NormalizeSettingsTarget(view.settingsTargetPageID or '')
            view:ShowSettings(section)
            local changedTarget = previousTarget ~= view:NormalizeSettingsTarget(section)
            view:ShowPage('settings'); flush()
            Fixed('settings share the same shell')
            Check(not frame.columnPagerFooter:IsShown(), 'settings hide the previous page pager')
            local page = frame.instances.settings
            Check(page.content:GetWidth() < budget and page.settingsContentHeight > 0, 'settings fit and measure the actual content pane')
            local _, _, _, _, top = page.scroll:GetPoint(1)
            Check(top == -(theme.Geometry.mainInset + theme.Size.standard + theme.Space.xs), 'settings viewport follows the single heading row')
            Check(not frame.sortButton:IsShown() and frame.controls:GetWidth() == frame.settingsButton:GetWidth() + frame.close:GetWidth() + 6,
                'hidden sort button releases its header space')
            Check(not changedTarget or page.scroll:GetVerticalScroll() == 0, 'new settings section starts at its heading')
            Check(view:IsCoreSettingsTarget(section), 'legacy and current Core settings IDs resolve to a Core page: ' .. section)
            page.scroll:SetVerticalScroll(60)
            Check(frame.nav:GetWidth() == navWidth, 'switching navigation groups keeps the left divider fixed')
        end
        view:ShowPage('about'); flush()
        local about = frame.instances.about
        -- Expected list = target display policy (<Target>/Metadata.lua target.addons)
        -- ∩ catalog supportedTargets read from Data/AddonCatalog.lua source, so a
        -- newly adapted addon updates the expectation instead of a frozen count.
        local policies, expectedCount = core._private.target.addons or {}, 0
        local source = assert(io.open('YiboCore/Data/AddonCatalog.lua')):read('*a')
        for name, targets in source:gmatch('name = "([%w_]+)".-supportedTargets = (%b{})') do
            if policies[name] and targets:find('%f[%w]' .. target .. ' = true') then expectedCount = expectedCount + 1 end
        end
        Check(expectedCount > 0 and #about.addonRows == expectedCount, 'About lists every supported project for the current target')
        Check(about.hero.title:GetText():find(core:GetVersion(), 1, true)
            and about.hero.metadata:GetText():find(core:Text('CORE.ABOUT_TARGET_' .. target:upper()), 1, true),
            'About shows the running version and localized client target')
        if target == 'Forever' then
            local rows = about.addonRowsByName
            Check(rows.YiboAltoBoss.name:GetText() == core:Text('CORE.ABOUT_FOREVER_ALTOBOSS')
                and rows.YiboQuestBlocker and rows.YiboAutoOpen.relation == 'core-child',
                'Forever includes the three missing projects and the target-specific dependency')
        elseif target == 'Mists' then
            Check(about.addonRowsByName.YiboTaskHub.linkButton and about.addonRowsByName.YiboAutoOpen.isOptionalCore,
                'Mists exposes the TaskHub project link and preserves optional Core integration for AutoOpen')
        end
        view:ShowPage('help'); flush()
        local help = frame.instances.help
        -- Help builds one card per target policy that declares `operation`
        -- (<Target>/Metadata.lua) plus Core's own card, and shows a business
        -- card only while Core.Addons:IsAvailable (supported AND connected).
        -- It does not consult catalog supportedTargets, so it is checked
        -- against policies rather than the About list above.
        local operations, helpCards = {}, 1
        for name, policy in pairs(policies) do
            if policy.operation then operations[name] = true; helpCards = helpCards + 1 end
        end
        local coreCard, cardsMatch, visibleCards = false, true, 0
        for _, card in ipairs(help.cards) do
            local isCore = card.addonName == core.NAME
            coreCard = coreCard or isCore
            cardsMatch = cardsMatch and (isCore or operations[card.addonName] == true)
                and card:IsShown() == (isCore or core.Addons:IsAvailable(card.addonName))
            if card:IsShown() then visibleCards = visibleCards + 1 end
        end
        Check(helpCards > 1 and #help.cards == helpCards and coreCard and cardsMatch and visibleCards >= 1,
            'Help covers the current target and includes Core controls')
        Check(help.notes[1]:GetText():find(core:Text('CORE.CHOOSE_A_BUSINESS_PAGE_ON_THE_LEFT'), 1, true),
            'Help describes the current account window controls')
        view:ShowPage('overview'); flush()
        Fixed('built-in pages share the same shell')
        Check(writes == 0, 'normal page, settings and refresh routes never resize the shell')
        Check(settings.width == 1190 and settings.height == 690 and settings.pageSizes['layout.1:default'].width == 1100,
            'older saved sizes are kept for rollback')

        local padding = theme.Geometry.compactColumnInset * 2 + theme.Geometry.compactColumnTolerance
        local textWidth = theme:MeasureText(theme.Font.body, 'Sample')
        Check(theme:GetCompactColumnWidth('', { 'Sample', '?' }) == textWidth + padding, 'status columns measure only displayed values')
        Check(theme:GetCompactColumnWidth('', { 'Sample' }, 16) == textWidth + 16 + theme.Table.iconTextGap + padding,
            'icon-text columns reserve one icon and one gap')

        local function SizeIs(width, height)
            return frame:GetWidth() == width and frame:GetHeight() == height
        end
        local _, _, _, anchorX, anchorY = frame:GetPoint(1)
        local function SameAnchor()
            local point, _, relative, x, y = frame:GetPoint(1)
            return point == 'TOPLEFT' and relative == 'TOPLEFT' and x == anchorX and y == anchorY
        end
        local function SettingRow(key)
            for _, row in ipairs(frame.instances.settings.rows) do
                if row.settingKey == key and row:IsShown() then return row end
            end
        end
        view:ShowSettings('window')
        local widthRow = SettingRow('window.width')
        Check(widthRow, 'window page exposes the width input')
        local widthInput = widthRow.input
        widthInput:SetFocus()
        widthInput:InputText('960')
        view:RefreshPage()
        Check(widthInput:GetText() == '960' and SizeIs(800, 544), 'refresh preserves a draft without applying it')
        widthInput:Fire('OnEnterPressed')
        Check(SizeIs(960, 544) and SameAnchor(), 'Enter applies width only from the same top-left')
        Check(view:SetWindowDimension('height', '600') and SizeIs(960, 600) and SameAnchor(), 'height applies independently')
        Check(not view:SetWindowDimension('width', '5000') and SizeIs(960, 600), 'invalid sizes are rejected')
        view:ShowPage('layout.1')
        view:ShowSettings('display')
        view:ShowSettings('window')
        view:RefreshPage()
        Check(SizeIs(960, 600) and SameAnchor() and frame.nav:GetWidth() == navWidth,
            'page and settings refreshes keep size, anchor, and navigation width')
        settings.entry.showPreviewWhileMainWindowOpen = true
        Check(view:ShowPreview('overview') and not frame.resizeGrip:IsShown(), 'preview owns its own geometry and omits the grip')
        view:HidePreview()
        Check(SizeIs(960, 600) and SameAnchor() and frame.resizeGrip:IsShown(), 'return from preview restores the custom size')

        view:SetWindowAspectLocked(true)
        Check(SizeIs(960, 600) and SameAnchor(), 'enabling the ratio does not resize')
        Check(view:SetWindowDimension('width', '880') and SizeIs(880, 550) and SameAnchor(), 'locked width changes height')
        Check(view:SetWindowDimension('width', '887') and SizeIs(887, 554), 'rounding the locked height does not shrink the edited width')
        view:RefreshPage()
        Check(SizeIs(887, 554) and SameAnchor(), 'locked sizes do not drift after refresh')
        Check(view:SetWindowDimension('height', '600') and SizeIs(960, 600) and SameAnchor(), 'locked height changes width')
        view:SetWindowAspectLocked(false)
        view:ResetWindowSize()
        Check(SizeIs(800, 544) and SameAnchor(), 'restoring only the size preserves the anchor')

        view:ShowPage('layout.3')
        view:SetColumnPage('layout.3', 'fields', 2, 2)
        local matrix = frame.instances['layout.3']
        local firstVisible = matrix.columns[1]
        Check(matrix.slice.page == 2 and firstVisible ~= 'a', 'matrix starts on its manually selected page')
        Check(view:SetWindowDimension('width', '960'), 'matrix width updates')
        local found
        for _, column in ipairs(matrix.columns) do if column == firstVisible then found = true end end
        Check(found and matrix.slice.page == 1, 'resized column pages keep the previous leading column visible')
        view:ResetWindowSize()

        local grip = frame.resizeGrip
        grip:Fire('OnDragStart')
        cursorX, cursorY = 160, -40
        local beforeResize = writes
        for index = 1, 30 do
            cursorX = 130 + index
            frame:Fire('OnUpdate', 0.016)
        end
        Check(SizeIs(800, 544) and SameAnchor() and grip.readout:IsShown()
            and grip.outline:GetWidth() == 960 and grip.outline:GetHeight() == 584
            and writes == beforeResize, 'drag moves only the outline, without resizing the business viewport')
        view:RefreshPage()
        Check(SizeIs(800, 544) and settings.windowSize.width == nil, 'refresh does not replace or commit the active drag')
        grip:Fire('OnDragStop')
        Check(SizeIs(960, 584) and settings.windowSize.width == 960 and settings.windowSize.height == 584
            and not grip.readout:IsShown() and writes == beforeResize + 1, 'drag release commits one shared size')

        settings.x, settings.y = 32, -92
        view:RefreshWindowLayout()
        view:ResetWindowLayout()
        Check(SizeIs(960, 584) and SameAnchor(), 'resetting position preserves the saved size')
        view:Toggle()
        view:Toggle('overview')
        Check(SizeIs(960, 584) and SameAnchor(), 'close and reopen preserve the custom size')

        settings.y = 0
        view:RefreshWindowLayout()
        local _, _, _, _, topEdge = frame:GetPoint(1)
        Check(topEdge == 0 and SizeIs(960, 584), 'a saved top-edge anchor survives refresh')
        view:Toggle()
        view:Toggle('overview')
        local _, _, _, _, reopenedTop = frame:GetPoint(1)
        Check(reopenedTop == 0 and SizeIs(960, 584), 'reopening restores the top-edge anchor')

        settings.x, settings.y = 320, -136
        view:RefreshWindowLayout()
        view:Toggle()
        view:Toggle('overview')
        local _, _, _, rightEdge, bottomEdge = frame:GetPoint(1)
        Check(rightEdge == 320 and bottomEdge == -136 and SizeIs(960, 584),
            'reopening preserves the bottom-right corner and window size')
        view:ResetWindowLayout()
        Check(SameAnchor() and SizeIs(960, 584), 'reset uses the default position below the screen edge')

        env.UIParent:SetSize(700, 500)
        event('DISPLAY_SIZE_CHANGED'); flush()
        Check(frame:GetWidth() < 800 and frame:GetHeight() < 544, 'small screens cap the common outer dimensions')
        Check(settings.windowSize.width == 960 and settings.windowSize.height == 584, 'screen clamping leaves the custom preference intact')
        env.UIParent:SetSize(1280, 720)
        event('DISPLAY_SIZE_CHANGED'); flush()
        Check(SizeIs(960, 584) and SameAnchor(), 'available space restores the preferred size')

        local _, reloaded, reloadEvent, reloadFlush = Boot(target, core.Database:GetDB(), nil, Configure)
        reloadEvent('ADDON_LOADED'); reloadEvent('PLAYER_LOGIN'); reloadFlush()
        reloaded.AccountView:Toggle('overview')
        Check(reloaded.AccountView.frame:GetWidth() == 960 and reloaded.AccountView.frame:GetHeight() == 584,
            'loading existing SavedVariables restores the last committed size')
    end
end

print('PASS unified account shell: ' .. checks .. ' checks across three targets and two languages')
