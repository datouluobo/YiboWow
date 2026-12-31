-- Real Forever Core registry and Mounts integration; run from repository root.
local boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
local env, core, event, flush = boot('Forever')
event('ADDON_LOADED'); event('PLAYER_LOGIN'); event('PLAYER_ENTERING_WORLD'); flush()
local ns = {}
for line in io.lines('YiboMounts/YiboMounts_Forever.toc') do
    local path = line:match('^([^#]+%.lua)')
    if path then
        local fn = assert(loadfile('YiboMounts/' .. path:gsub('\\', '/')))
        setfenv(fn, env); fn('YiboMounts', ns)
    end
end
local policy = assert(core._private.target.addons.YiboMounts, 'Forever metadata must support YiboMounts')
core._private.target.addons.YiboMounts = nil
assert(not ns.CoreIntegration:Initialize(), 'missing target metadata must reject business entry')
assert(not ns.CoreIntegration:IsCollectionStatusAvailable(), 'failed registration must not mark business ready')
core._private.target.addons.YiboMounts = policy
local input = core.UITheme.CreateInput
core.UITheme.CreateInput = nil
assert(not ns.CoreIntegration:Initialize() and not env.YiboMountsForeverDB)
core.UITheme.CreateInput = input
assert(ns.CoreIntegration:Initialize(), 'actual Core must accept Mounts business entry')
assert(core.Addons:IsAvailable('YiboMounts'), 'Mounts must be available')
assert(core.Entry:GetEntryAvailability('YiboMounts'), 'business entry must be available')
assert(ns.CoreIntegration:Initialize(), 'reinitialization must be harmless')
local channels = core.Entry:GetEntryChannels('YiboMounts')
assert(not channels.minimap and not channels.broker and not channels.builtinBar, 'every channel defaults to off')
local mountEntry = core.Entry.businessEntries.YiboMounts
assert(mountEntry.pageID == 'mounts' and not mountEntry.settingsPanelID)
assert(core.Entry:SetEntryChannel('YiboMounts', 'broker', true), 'Broker channel can be enabled')
assert(core.Entry:SetEntryChannel('YiboMounts', 'minimap', true) and mountEntry.button and mountEntry.button:IsShown(),
    'minimap channel shows the button')
assert(mountEntry.button.icon:GetTexture() == 'Interface\\AddOns\\YiboMounts\\Media\\YiboMountsIcon', 'button uses the panel icon')
core.Entry:SetBuiltinBarEnabled(true)
assert(core.Entry:SetEntryChannel('YiboMounts', 'builtinBar', true))
local barButton
for _, button in ipairs(core.EntryBar.buttons) do
    if button.entryID == 'YiboMounts' then barButton = button end
end
assert(barButton and barButton:IsShown())
local function checkHover()
    flush()
    local frame = core.AccountView.frame
    assert(not core.Entry.previewOwner and not (frame and frame:IsShown()), 'hover must not open even an empty frame')
    assert(not ns.Guide.mode, 'hover must not render the guide')
end
barButton:Fire('OnEnter')
checkHover()
mountEntry.button:Fire('OnEnter')
checkHover()
assert(not core.Entry:ShowEntryPreview('YiboMounts', env.Minimap, 'broker'))
checkHover()
assert(not core.AccountView:ShowPreview('mounts', env.Minimap))
assert(ns.CoreIntegration:Initialize())
channels = core.Entry:GetEntryChannels('YiboMounts')
assert(channels.minimap and channels.broker and channels.builtinBar)
barButton:Fire('OnClick', 'LeftButton')
assert(core.AccountView.activePageID == 'mounts')
assert(ns.Guide.mode == 'book' and #ns.Guide.results == 139)
barButton:Fire('OnClick', 'RightButton')
assert(core.AccountView.activePageID == 'settings')
local toggle
for _, frame in ipairs(env.TEST_FRAMES) do
    if frame.yiboMountsSettings then toggle = frame.yiboMountsSettings.controls.showModels end
end
assert(toggle and toggle:IsShown())
toggle:Fire('OnClick')
assert(not ns:GetSettings().collectionStatus.showModels)
print('Forever Core and Mounts registration, page-only hover, navigation and workbench passed')
