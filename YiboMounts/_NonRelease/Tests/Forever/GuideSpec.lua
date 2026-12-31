-- Real Forever manifests and Core controls; simulated journal, frames and model completions.
local boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
local language = arg and arg[1] == 'enUS' and 'enUS' or 'zhCN'
local env, core, event, flush = boot('Forever', nil, nil, function(client)
    client.GetLocale = function() return language end
end)
event('ADDON_LOADED'); event('PLAYER_LOGIN'); event('PLAYER_ENTERING_WORLD'); flush()
local ns, models, create = {}, {}, env.CreateFrame
function env.CreateFrame(kind, ...)
    local frame = create(kind, ...)
    if kind == 'PlayerModel' then
        models[#models + 1] = frame
        function frame:ClearModel() self.display = nil end
        function frame:GetDisplayInfo() return self.display end
        function frame:SetDisplayInfo(id) self.display = id end
        function frame:IsLoaded() return not self.waiting end
    end
    return frame
end
for line in io.lines('YiboMounts/YiboMounts_Forever.toc') do
    local path = line:match('^([^#]+%.lua)')
    if path then
        local fn = assert(loadfile('YiboMounts/' .. path:gsub('\\', '/')))
        setfenv(fn, env); fn('YiboMounts', ns)
    end
end
local g, index = ns.Guide, {}
for _, record in ipairs(ns.CatalogStats:Records()) do index[record.ids.mountJournalID] = record.ids.spellIDs[1] end
env.C_MountJournal = {
    GetMountInfoByID = function(id)
        local state
        if id % 3 ~= 0 then state = id % 3 == 1 end
        return nil, index[id], 9000 + id, nil, nil, nil, nil, nil, nil, nil, state
    end,
    GetMountInfoExtraByID = function(id) if id ~= 7 then return 10000 + id end end,
}
assert(ns.CoreIntegration:Initialize())
assert(ns.CoreIntegration:Initialize())
local channels = core.Entry:GetEntryChannels('YiboMounts')
assert(not channels.minimap and not channels.broker and not channels.builtinBar)
assert(core.Entry.businessEntries.YiboMounts.pageID == 'mounts')
ns.CollectionState:Initialize()
local function active()
    local n = 0
    for _, model in ipairs(models) do if model.display then n = n + 1 end end
    return n
end
local function click(button) button:Fire('OnClick') end
core.AccountView:Toggle('mounts'); flush()
assert(g.results, table.concat(env.TEST_MESSAGES, '\n'))
assert(g.results[1].name == g.results[1].record.identity.names[language])
for key, value in pairs(ns.Locale.enUS) do
    if key:match('^GUIDE_') then
        local other = assert(ns.Locale.zhCN[key])
        assert(select(2, value:gsub('%%d', '')) == select(2, other:gsub('%%d', '')))
    end
end
assert(#g.results == 139 and #g.results[1].paths == 4)
assert(active() > 0 and g.slots[2].icon:IsShown())
local scroll = g.scroll
local function size()
    return table.concat({ scroll:GetWidth(), scroll:GetHeight(), g.body:GetHeight(), scroll:GetVerticalScrollRange(), scroll.scrollRange }, '/')
end
local initial = size()
for _, box in ipairs(g.boxes) do
    click(box); flush()
    assert(box.menu:IsShown() and box.menu:GetParent() ~= g.body)
    assert(size() == initial)
    box.menu:Fire('OnKeyDown', 'ESCAPE'); assert(not box.menu:IsShown())
    click(box); box.menu:Fire('OnEvent', 'GLOBAL_MOUSE_DOWN'); assert(not box.menu:IsShown())
end
local b = g.boxes[1]
click(b); click(b.menu.checks[1]); click(b.menu.checks[2]); flush()
assert(#g.results == g.snapshot.totals.collected + g.snapshot.totals.uncollected)
assert(b.menu:IsShown() and scroll:GetHeight() == tonumber(initial:match('^%d+/(%d+)')))
local filtered = size()
click(g.boxes[3]); assert(not b.menu:IsShown()); click(g.boxes[3].menu.checks[1]); flush()
for _, row in ipairs(g.results) do assert(row.conditions.reputation and row.state ~= 'unknown') end
click(g.chips[1]); assert(not g.filter.states.collected)
click(g.reset); flush(); assert(size() == initial)
click(g.boxes[2]); click(g.boxes[2].menu.checks[#g.options.sources]); flush()
assert(#g.results == 54 and g.boxes[2].menu:IsShown())
click(g.reset); flush(); assert(size() == initial)
g.search:SetValue('Katie Hunter', true); assert(#g.results > 0 and #g.results < 139)
g.search:SetValue('灰狼', true); assert(g.results[1].id == 7)
g.search:SetValue('not-a-mount', true); assert(#g.results == 0 and active() == 0)
click(g.reset); flush()
local old = g.slots[1].model:GetScript('OnModelLoaded')
g.slots[1].model.waiting = true
scroll:SetVerticalScroll(317); old(); assert(g.slots[1].icon:IsShown())
g.slots[1].model.waiting = false
local peak = 0
for y = 0, scroll:GetVerticalScrollRange(), 47 do
    scroll:SetVerticalScroll(y)
    local visible = 0
    for _, slot in ipairs(g.slots) do
        if slot.row then
            local _, _, _, _, top = slot:GetPoint(1)
            assert(-top < y + scroll:GetHeight() and -top + slot:GetHeight() > y)
            visible = visible + 1
            if slot.binding then assert(slot.model.display == 10000 + slot.row.id) end
        end
    end
    assert(active() <= visible)
    peak = math.max(peak, active())
end
assert(#models <= g.columns * (math.ceil(scroll:GetHeight() / 156) + 1))
scroll:SetVerticalScroll(312)
local target = g.slots[1].row.id
click(g.slots[1]); assert(g.detail == target and active() == 0)
click(g.back); assert(scroll:GetVerticalScroll() == 312 and g.focus == target)
g.search:SetValue('conflict', true)
local count, allocated = 0, #models
click(g.tabs.buttons.stats); flush()
assert(#models == allocated and active() == 0)
scroll:SetVerticalScroll(70)
for _, line in ipairs(g.lines) do
    if line.item and line.item.counts then
        for i, key in ipairs({ 'total', 'collected', 'uncollected', 'unknown' }) do
            local expected = line.item.counts[key]
            click(line.cells[i]); assert(#g.results == expected and g.filter.query == '')
            click(g.back); assert(g.mode == 'stats' and active() == 0 and scroll:GetVerticalScroll() == 70)
            count = count + 1
        end
    end
end
click(g.tabs.buttons.book); click(g.reset); assert(active() > 0)
assert(count == 84)
local panel = env.CreateFrame('Frame', nil, env.UIParent)
ns.CoreIntegration:CreateSettingsPanel(panel, {
    createSection = function(parent) return env.CreateFrame('Frame', nil, parent) end,
    createCheckbox = function(parent, title)
        local control = core.UITheme:CreateCheckbox(parent, title)
        control.label.SetFontObject = function() end
        return control
    end,
})
local toggle = panel.yiboMountsSettings.controls.showModels
click(toggle); assert(active() == 0 and g.slots[1].icon:IsShown())
click(toggle); assert(active() > 0)
core.AccountView:Toggle('overview'); assert(active() == 0)
core.AccountView:Toggle('mounts'); assert(active() > 0)
g.parent:Hide(); assert(active() == 0)
core.AccountView:Toggle('overview')
print('Guide: viewport W/H/content/range/Core ' .. initial .. ' -> open unchanged -> selected ' .. filtered .. '; peak ' .. peak .. ', allocated ' .. #models .. ', closed 0; drilldowns ' .. count)
return env, core, ns, event, flush, active
