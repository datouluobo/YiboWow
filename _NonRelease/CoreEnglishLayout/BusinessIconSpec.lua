local boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
for _, target in ipairs({ 'Forever', 'Mists', 'Retail' }) do
    for _, language in ipairs({ 'zhCN', 'enUS' }) do
        local env, core, event, flush = boot(target, nil, nil, function(e)
            e.GetLocale = function() return language end
        end)
        event('ADDON_LOADED'); event('PLAYER_LOGIN'); flush()
        local view, theme = core.AccountView, core.UITheme
        local icon = 'Interface\\Icons\\INV_Misc_Book_11'
        local title = core:Text('CORE.MAIL_ASSISTANT')
        local narrow, control = false, env.CreateFrame('Frame', nil, env.UIParent)
        assert(core:RegisterAddon('IconFixture', { requiredAPI = 13, icon = icon }))
        assert(view:RegisterPage('IconFixture', {
            id = 'icon.fixture', title = title, Create = function() end,
            Refresh = function()
                if narrow then
                    local frame = view.frame
                    local width = frame:GetWidth() - frame.controls:GetWidth() - 2 * theme.Space.sm
                        - 14 - 16 - theme:MeasureText(theme.Font.title, title) - 2
                    view:SetTitleBarControl(control, width)
                end
            end,
        }))
        view:Toggle('icon.fixture'); flush()
        local frame = view.frame
        local function checkIcon()
            assert(frame.pageIcon:IsShown() == (target == 'Forever'))
            if target == 'Forever' then assert(frame.pageIcon:GetTexture() == icon) end
        end
        checkIcon()
        narrow = true; view:RefreshPage()
        assert(not frame.pageIcon:IsShown() and frame.title:GetText() == title)
        narrow = false; view:RefreshPage(); checkIcon()
        print(target, language, 'business title icon and narrow fallback passed')
    end
end
