local env, core, ns, event, flush = dofile('YiboMounts/_NonRelease/Tests/Forever/GuideSpec.lua')
local g = ns.Guide
local function settle() for i = 1, 5 do flush() end end
local function click(button) button:Fire('OnClick'); settle() end
env.date = os.date
env.IsLoggedIn = function() return true end
event('PLAYER_LOGIN'); settle()
assert(g.ref and not g.journalButton)
env.MountJournal = env.CreateFrame('Frame', nil, env.UIParent)
event('ADDON_LOADED', 'Blizzard_Collections')
local button = assert(g.journalButton)
env.MountJournal.selectedMountID = 3085
click(button); assert(g.focus == 3085 and g.scroll:GetVerticalScroll() > 0)
g.search:SetValue('none!', true)
env.MountJournal.selectedMountID = 6
click(button); assert(g.focus == 6 and #g.results == 139)
click(g.back); assert(g.filter.query == 'none!')
env.MountJournal.selectedMountID = nil
click(button); assert(not g.focus and #g.results == 139 and g.scroll:GetVerticalScroll() == 0)
click(g.slots[1]); assert(g.detail == 6)
local original = g.description:GetText()
local row = { factionID = 72, name = 'Stormwind', reaction = 5, currentReactionThreshold = 3000,
    nextReactionThreshold = 9000, currentStanding = 8800, isHeader = false, isHeaderWithRep = false, isAccountWide = false }
env.C_Reputation = {
    GetNumFactions = function() return 1 end,
    GetFactionDataByIndex = function() return row end,
    GetFactionDataByID = function(id) if id == 72 then return row end end,
}
for line in io.lines('YiboReputation/YiboReputation_Forever.toc') do
    local path = line:match('^([^#]+%.lua)')
    if path then
        local fn = assert(loadfile('YiboReputation/' .. path)); setfenv(fn, env); fn('YiboReputation', {})
    end
end
event('ADDON_LOADED', 'YiboReputation'); event('PLAYER_ENTERING_WORLD'); settle()
local rep = env.YiboReputation
assert(rep.MountRewards.ref and not core.Contracts:Resolve('reputation.threshold', { major = 2 }))
assert(g.description:GetText():find('33200'), g.description:GetText() .. table.concat(env.TEST_MESSAGES))
row.reaction, row.currentReactionThreshold, row.nextReactionThreshold, row.currentStanding = 8, 42000, 43000, 42000
event('UPDATE_FACTION'); settle()
assert(g.description:GetText():find(string.format(ns:L('GUIDE_STANDING'), 42000, 0), 1, true))
event('PLAYER_LEAVING_WORLD'); settle(); assert(g.description:GetText() == original)
event('PLAYER_ENTERING_WORLD'); settle(); assert(g.description:GetText() ~= original)
assert(core.Contracts:Unregister(rep.NAME, rep.MountRewards.ref)); settle(); assert(g.description:GetText() == original)
core.AccountView:Toggle('reputation'); settle()
local reward
for _, frame in ipairs(env.TEST_FRAMES) do if frame.reward and frame.reward:IsShown() then reward = frame.reward end end
assert(reward, table.concat(env.TEST_MESSAGES))
click(reward); assert(g.focus == 6 and g.mode == 'book')
core.AccountView:Toggle('reputation'); settle()
assert(core.Contracts:Unregister(ns.NAME, g.ref)); settle(); assert(not reward:IsShown())
print('Guide links: native selection, fallback, restore; late scan, 33200 -> 0, stale, unregister, reverse jump passed')
