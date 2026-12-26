-- Real Forever Core registry and Mounts integration; run from repository root.
local boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
local env, core, event, flush = boot('Forever')
event('ADDON_LOADED'); event('PLAYER_LOGIN'); event('PLAYER_ENTERING_WORLD'); flush()
local ns = {}
for _, path in ipairs({ 'Forever/Target.lua', 'Common/Namespace.lua', 'Locale/enUS.lua', 'Locale/zhCN.lua', 'Common/CoreIntegration.lua' }) do
    local fn = assert(loadfile('YiboMounts/' .. path)); setfenv(fn, env); fn('YiboMounts', ns)
end
local policy = assert(core._private.target.addons.YiboMounts, 'Forever metadata must support YiboMounts')
core._private.target.addons.YiboMounts = nil
assert(not ns.CoreIntegration:Initialize(), 'missing target metadata must reject settings entry')
assert(not ns.CoreIntegration:IsCollectionStatusAvailable(), 'failed registration must not mark business ready')
core._private.target.addons.YiboMounts = policy
assert(ns.CoreIntegration:Initialize(), 'actual Core must accept Mounts settings entry')
assert(core.Addons:IsAvailable('YiboMounts'), 'Mounts must be available')
assert(core.Entry:GetEntryAvailability('YiboMounts'), 'settings entry must be available')
assert(ns.CoreIntegration:Initialize(), 'reinitialization must be harmless')
local channels = core.Entry:GetEntryChannels('YiboMounts')
assert(not channels.minimap and not channels.broker and not channels.builtinBar, 'every channel defaults to off')
local mountEntry = core.Entry.businessEntries.YiboMounts
assert(mountEntry.supportsBroker and mountEntry.supportsMinimap, 'settings-entry:5 Core offers Broker and minimap')
assert(core.Entry:SetEntryChannel('YiboMounts', 'broker', true), 'Broker channel can be enabled')
assert(core.Entry:SetEntryChannel('YiboMounts', 'minimap', true) and mountEntry.button and mountEntry.button:IsShown(),
    'minimap channel shows the button')
assert(mountEntry.button.icon:GetTexture() == 'Interface\\AddOns\\YiboMounts\\Media\\YiboMountsIcon', 'button uses the panel icon')
print('Forever Core and Mounts registration passed')
