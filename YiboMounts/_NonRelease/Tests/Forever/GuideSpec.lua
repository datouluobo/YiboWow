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
        function frame:GetModelFileID() return self.file or 1 end
        function frame:SetAlpha(value) self.alpha = value end
        function frame:SetCamDistanceScale(value) self.distance = value end
        function frame:SetPortraitZoom(value) self.zoom = value end
        function frame:RefreshCamera() self.refreshed = self.distance end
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
        return nil, index[id], 9000 + id, nil, nil, nil, nil, false, nil, nil, state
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
-- Exercise Core's actual clear button. Only vary host EditBox event delivery.
local input = g.search
local function clearSearch(defer)
    assert(input.clearButton:IsShown() and input:GetText() ~= '')
    if defer then input:SetFocus() else input:ClearFocus() end
    local fire, draw, draws, pending = input.Fire, g.Draw, 0
    function g:Draw(...) draws = draws + 1; return draw(self, ...) end
    if defer then
        function input:Fire(name, ...)
            if name == 'OnTextChanged' then pending = {...}; return end
            return fire(self, name, ...)
        end
    end
    click(input.clearButton)
    input.Fire = fire
    local immediate = input:GetText() == '' and g.filter.query == '' and g.slots[1].row == g.results[1]
    if defer then fire(input, 'OnTextChanged', unpack(assert(pending))) end
    assert(immediate and g.filter.query == '', 'clear left query: ' .. g.filter.query .. ', hits: ' .. #g.results)
    assert(g.offsets.book == 0 and scroll:GetVerticalScroll() == 0)
    assert(draws == 1 and not input.clearButton:IsShown())
    g.Draw = draw
end
input:InputText('a')
assert(#g.results < 139 and scroll:GetVerticalScrollRange() > 0)
scroll:SetVerticalScroll(156)
assert(g.offsets.book > 0)
clearSearch(false)
assert(#g.results == 139 and size() == initial and g.slots[1].row == g.results[1])
click(b); click(b.menu.checks[1]); click(b)
local summary, first = g.summary:GetText(), g.results[1]
input:InputText('not-a-mount')
assert(#g.results == 0 and not g.slots[1].row and g.summary:GetText():find(ns:L('GUIDE_EMPTY'), 1, true))
clearSearch(true)
assert(g.filter.states.collected and #g.results == g.snapshot.totals.collected)
assert(g.summary:GetText() == summary and g.slots[1].row == first and g.chips[1]:IsShown())
input:InputText('not-a-mount'); input:InputText('')
assert(g.summary:GetText() == summary and g.slots[1].row == first)
input:InputText('not-a-mount'); click(g.reset)
assert(input:GetText() == '' and #g.results == 139 and not g.chips[1]:IsShown())
-- Search and clear reuse slots that previously held ready models.
for _, query in ipairs({'魔', 'Devilsaur'}) do
    g.search:SetValue(query, true); flush()
    scroll:SetVerticalScroll(scroll:GetVerticalScrollRange()); flush()
    local found = 0
    for _, cell in ipairs(g.slots) do
        if cell.row and cell.row.id >= 3120 and cell.row.id <= 3124 then
            found = found + 1
            assert(cell.artName:IsShown() and cell.artName:GetText() == cell.row.name)
            assert(not cell.icon:IsShown() and not cell.placeholder:IsShown())
            assert(not cell.model or not cell.model:IsShown())
        end
    end
    assert(found == 5, query)
    click(g.reset); flush(); assert(size() == initial)
end
-- Replay the screenshot identities through one recycled viewport slot.
local slot, results = g.slots[1], g.results
local model, journal = slot.model, env.C_MountJournal
local info, extra = journal.GetMountInfoByID, journal.GetMountInfoExtraByID
local function bind(id)
    g:Release()
    g.results = { assert(g.snapshot.byID[id]) }
    g:BindGrid()
end
local function checkCamera(distance, ...)
    for _, id in ipairs({...}) do
        bind(id)
        assert(model.display == 10000 + id and model.alpha == 1 and model.zoom == 0)
        assert(model.refreshed == distance and model.distance == distance, id)
    end
end
checkCamera(1.16, 70, 71, 72, 73, 74)
checkCamera(1.18, 76, 101, 102, 103)
checkCamera(1.30, 3037, 3067)
checkCamera(1.24, 3089, 3090)
checkCamera(1.42, 3085)
checkCamera(0.80, 3111)
checkCamera(1.70, 3130)
-- Positive journal values and successful API calls cannot prove usable pixels.
local stale = model:GetScript('OnModelLoaded')
local setDisplay, setTexture = model.SetDisplayInfo, slot.icon.SetTexture
local requests = 0
model.SetDisplayInfo = function() requests = requests + 1 end
slot.icon.SetTexture = function() requests = requests + 1 end
for _, enabled in ipairs({true, false}) do
    ns:GetSettings().collectionStatus.showModels = enabled
    for id = 3120, 3124 do
        bind(id); stale(); flush()
        assert(requests == 0 and not slot.pending and not slot.binding)
        assert(not model:IsShown() and not slot.icon:IsShown() and not slot.placeholder:IsShown())
        assert(slot.artName:IsShown() and slot.artName:GetText() == slot.row.record.identity.names[language])
    end
end
ns:GetSettings().collectionStatus.showModels = true
model.SetDisplayInfo, slot.icon.SetTexture = setDisplay, setTexture
model.file = 0
bind(3130)
assert(not slot.artName:IsShown())
assert(slot.icon:IsShown() and slot.icon:GetWidth() == 58 and model.alpha == 0)
model.file = 1
model:Fire('OnModelLoaded')
assert(model.alpha == 1 and model.distance == 1.70 and not slot.icon:IsShown())
model.waiting = true
bind(3085)
model.waiting, model.display = false, 13120
model:Fire('OnModelLoaded')
assert(model.alpha == 0 and slot.icon:IsShown())
model.display = 13085
flush()
assert(model.alpha == 1 and model.distance > 1 and not slot.icon:IsShown())
journal.GetMountInfoExtraByID = function() return 0 end
journal.GetMountInfoByID = function(id) return nil, index[id], 0 end
bind(71)
assert(slot.icon:IsShown() and slot.icon.texture == 'Interface\\Icons\\INV_Misc_QuestionMark' and not model.display)
journal.GetMountInfoByID, journal.GetMountInfoExtraByID = info, extra
flush()
assert(model.display == 10071 and slot.icon.texture == 9071)
journal.GetMountInfoExtraByID = function() error('unavailable') end
bind(72)
assert(slot.icon:IsShown() and not model.display)
journal.GetMountInfoExtraByID = extra
bind(6); flush()
assert(model.display == 10006 and model.distance == 1 and not slot.icon:IsShown())
assert(not slot.placeholder:IsShown())
model.SetDisplayInfo = function() return false end
slot.icon.SetTexture = function(self) self.texture = nil end
bind(73)
assert(not model:IsShown() and slot.placeholder:IsShown() and slot.placeholder:GetWidth() == 58)
model.SetDisplayInfo = function() error('invalid display') end
slot.icon.SetTexture = setTexture
bind(74)
assert(not model:IsShown() and slot.icon:IsShown() and slot.icon.texture == 9074)
model.SetDisplayInfo = setDisplay
local loaded = model.IsLoaded
model.IsLoaded = nil
bind(6)
assert(model.alpha == 0 and slot.icon:IsShown())
model:Fire('OnModelLoaded')
assert(model.alpha == 1 and not slot.icon:IsShown())
model.IsLoaded = loaded
g:Release(); g.results = results; g:BindGrid()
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
            click(line.cells[i]); assert(#g.results == expected and g.filter.query == '' and input:GetText() == '')
            if key == 'collected' and expected > 0 then
                input:InputText('not-a-mount'); assert(#g.results == 0)
                clearSearch(true)
                assert(#g.results == expected and g.filter.states.collected and g.drilled)
            end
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
