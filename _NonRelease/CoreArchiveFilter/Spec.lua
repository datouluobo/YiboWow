-- Exercise the actual settings controls and selected manifests, then reboot
-- with a detached SavedVariables snapshot (synthetic client persistence).
local Boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
for _, target in ipairs({ 'Mists', 'Forever', 'Retail' }) do
    for _, language in ipairs({ 'zhCN', 'enUS' }) do
        local env, core, fire, flush = Boot(target, nil, nil, function(e)
            e.GetLocale = function() return language end
            e.UnitLevel = function() return 9 end
        end)
        fire('ADDON_LOADED'); fire('PLAYER_LOGIN'); flush()
        local view = core.AccountView
        local helpers = view._internal
        local function Open()
            view:ShowSettings('sorting'); flush()
            assert(not view._pages.settings.lastError)
        end
        local function Input(key)
            -- settings-workbench:2: archive filters are rows of the 排序与过滤 table.
            local pageID = key == 'CORE.TABLE_LEVEL_FILTER' and 'characters:page' or 'characters:preview'
            for attempt = 1, 2 do
                for _, row in ipairs(view.frame.instances.settings.rows) do
                    if row.controlType == 'order-row' and row.shown ~= false and row.pageID == pageID then return row.input end
                end
                if view.settingsTargetPageID ~= 'ordering' or view.activePageID ~= 'settings' then Open() end
            end
            error('missing input: ' .. key)
        end
        local function Expect(page, preview)
            local filters = helpers.ArchiveSettings().filters
            assert(filters.page.levelExpr == page, 'page expression lost')
            assert(filters.preview.levelExpr == preview, 'preview expression lost')
        end
        Open()
        Input('CORE.TABLE_LEVEL_FILTER'):SetText(' >= 85 ')
        Input('CORE.TABLE_LEVEL_FILTER'):Fire('OnEnterPressed')
        Input('CORE.HOVER_LEVEL_FILTER'):SetText('1-20,90')
        Input('CORE.HOVER_LEVEL_FILTER'):Fire('OnEditFocusLost')
        Expect('>=85', '1-20,90')
        view:ShowSettings('general'); flush()
        assert(view:GoBack()); flush()
        Expect('>=85', '1-20,90')
        assert(Input('CORE.TABLE_LEVEL_FILTER'):GetText() == '>=85')
        Input('CORE.TABLE_LEVEL_FILTER'):SetText('invalid')
        Input('CORE.TABLE_LEVEL_FILTER'):Fire('OnEnterPressed')
        Expect('>=85', '1-20,90')
        Input('CORE.HOVER_LEVEL_FILTER'):SetText('80')
        Input('CORE.HOVER_LEVEL_FILTER'):Fire('OnEscapePressed')
        Expect('>=85', '1-20,90')
        view.frame:Hide()
        Open()
        Expect('>=85', '1-20,90')
        local saved = core.Defaults:Copy(core.Database:GetDB())
        local _, reboot, event, tick = Boot(target, saved)
        event('ADDON_LOADED'); event('PLAYER_LOGIN'); tick()
        local restored = reboot.AccountView._internal.ArchiveSettings().filters
        assert(restored.page.levelExpr == '>=85' and restored.preview.levelExpr == '1-20,90')
        -- Clearing either input is a durable edit, independent of the other.
        Input('CORE.TABLE_LEVEL_FILTER'):SetText('')
        Input('CORE.TABLE_LEVEL_FILTER'):Fire('OnEditFocusLost')
        view.frame:Hide(); Open(); Expect('', '1-20,90')
        Input('CORE.HOVER_LEVEL_FILTER'):SetText('0')
        Input('CORE.HOVER_LEVEL_FILTER'):Fire('OnEnterPressed')
        view.frame:Hide(); Open(); Expect('', '0')
        assert(helpers.SetArchiveLevelFilter('preview', '>=60'))
        view.frame:Hide()
        assert(view:ShowPreview('characters', env.Minimap))
        local archive = view.frame.instances.characters
        -- settings-workbench:2: level filters live on 排序与过滤.
        local settingsLabel = core:Text('SETTINGS.NAV_ORDERING')
        assert(archive.emptyMessage:IsShown() and not archive.listHeader:IsShown() and not archive.scroll:IsShown())
        assert(archive.emptyMessage:GetText() == core:Text('CORE.ARCHIVE_EMPTY_LEVEL',
            core:Text('CORE.HOVER_LEVEL_FILTER'), '>=60', settingsLabel))
        Expect('', '>=60')
        view:HidePreview()
        view:Toggle('characters')
        assert(not view._pages.characters.lastError, view._pages.characters.lastError)
        assert(not archive.emptyMessage:IsShown() and archive.listHeader:IsShown() and archive.rows[1]:IsShown())
        assert(helpers.SetArchiveLevelFilter('page', '>=60'))
        view:RefreshPage(); flush()
        assert(archive.emptyMessage:GetText() == core:Text('CORE.ARCHIVE_EMPTY_LEVEL',
            core:Text('CORE.TABLE_LEVEL_FILTER'), '>=60', settingsLabel))
        assert(not archive.rows[1]:IsShown())
        assert(helpers.SetArchiveLevelFilter('preview', ''))
        view.frame:Hide()
        assert(view:ShowPreview('characters', env.Minimap))
        assert(not archive.emptyMessage:IsShown() and archive.scroll:IsShown() and archive.rows[1]:IsShown())
        helpers.Settings().hiddenCharacters[env.TEST_GUID] = true
        assert(view:ShowPreview('characters', env.Minimap, true))
        assert(archive.emptyMessage:GetText() == core:Text('CORE.ARCHIVE_EMPTY_FILTERED', settingsLabel))
        view._pages.characters.Refresh(archive, { characters = {}, preview = true })
        assert(archive.emptyMessage:GetText() == core:Text('CORE.ARCHIVE_EMPTY_NO_DATA'))
        -- Session filters on the archive toolbar (not in settings).
        view:HidePreview()
        assert(helpers.SetArchiveLevelFilter('page', ''))
        view:Toggle('characters'); flush()
        local toolbar = archive.toolbar
        assert(toolbar and toolbar:IsShown() and toolbar.hidden:IsShown(), 'archive toolbar is shown on the page')
        assert(toolbar.hidden.label:GetText() == core:Text('SETTINGS.ARCHIVE_FILTER_HIDDEN'))
        local filters = helpers.ArchiveSettings().filters
        -- Default page filter includes hidden characters.
        assert(filters.page.includeHidden == true and toolbar.hidden:GetChecked())
        assert(archive.rows[1]:IsShown(), 'hidden current character still listed while include hidden is on')
        toolbar.hidden:Fire('OnClick'); flush()
        assert(filters.page.includeHidden == false and not toolbar.hidden:GetChecked())
        assert(archive.emptyMessage:IsShown() and archive.emptyMessage:GetText() == core:Text('CORE.ARCHIVE_EMPTY_TOOLBAR'),
            'empty result points to the toolbar, not to settings')
        assert(not archive.emptyMessage:GetText():find(core:Text('CORE.CHARACTERS_SORTING'), 1, true))
        assert(toolbar:IsShown(), 'toolbar stays visible on an empty result so the filter can be undone')
        toolbar.hidden:Fire('OnClick'); flush()
        assert(filters.page.includeHidden == true and archive.rows[1]:IsShown())
        toolbar.profile.onValueChanged('missing', { value = 'missing' }); flush()
        assert(helpers.ArchiveSettings().filters.page.profile == 'missing' and toolbar.profile:GetValue() == 'missing')
        -- Closing the window resets session filters; level filters persist.
        assert(helpers.SetArchiveLevelFilter('page', '>=1'))
        view.frame:Hide(); view:Toggle('characters'); flush()
        filters = helpers.ArchiveSettings().filters
        assert(filters.page.profile == 'all' and filters.page.includeHidden == true and filters.page.levelExpr == '>=1',
            'session filters reset on close; level filter is an account preference')
        assert(toolbar.profile:GetValue() == 'all')
        helpers.Settings().hiddenCharacters[env.TEST_GUID] = nil
        -- Settings no longer render archive profile / hidden controls anywhere.
        for _, section in ipairs({ 'general', 'window', 'roster', 'ordering', 'entries', 'fields', 'bar' }) do
            view:ShowSettings(section); flush()
            for _, row in ipairs(view.frame.instances.settings.rows) do
                if row:IsShown() and row.label and row.label.GetText then
                    local text = row.label:GetText() or ''
                    assert(text ~= core:Text('CORE.TABLE_FILTER') and text ~= core:Text('CORE.INCLUDE_HIDDEN_CHARACTERS_IN_TABLE_FILTER'),
                        'archive session filter rendered in settings: ' .. section)
                end
            end
        end
        print('PASS archive level settings: ' .. target .. '/' .. language)
    end
end
