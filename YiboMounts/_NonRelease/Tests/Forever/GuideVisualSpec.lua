-- From repository root, Lua 5.1. Use the live manifest without fixing a catalog size.
local boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
local function color(text, expected)
    for i = 1, 3 do assert(text.textColor[i] == expected[i], text:GetText()) end
end

for _, language in ipairs({ 'zhCN', 'enUS' }) do
    local env, core, event, flush = boot('Forever', nil, nil, function(e)
        e.GetLocale = function() return language end
    end)
    event('ADDON_LOADED'); event('PLAYER_LOGIN'); event('PLAYER_ENTERING_WORLD'); flush()
    local ns, spells = {}, {}
    for line in io.lines('YiboMounts/YiboMounts_Forever.toc') do
        local path = line:match('^([^#]+%.lua)')
        if path then
            local chunk = assert(loadfile('YiboMounts/' .. path:gsub('\\', '/')))
            setfenv(chunk, env); chunk('YiboMounts', ns)
        end
    end
    for _, record in ipairs(ns.CatalogStats:Records()) do
        spells[record.ids.mountJournalID] = record.ids.spellIDs[1]
    end
    env.C_MountJournal = { GetMountInfoByID = function(id)
        local owned
        if id % 3 ~= 0 then owned = id % 3 == 1 end
        return nil, spells[id], 9000 + id, nil, nil, nil, nil, nil, nil, nil, owned
    end }
    assert(ns.CoreIntegration:Initialize())
    ns.CollectionState:Initialize()
    ns:GetSettings().collectionStatus.showModels = false
    core.AccountView:Toggle('mounts'); flush()
    local g, c = ns.Guide, core.UITheme.Colors
    local palette = { collected = c.accent, uncollected = c.warning, unknown = c.muted, total = c.text }
    local slot, seen = g.slots[1], {}
    local w, h = slot:GetWidth(), slot:GetHeight()
    assert(h == 150 and w == g.cell - 6 and not slot.model)
    for _, card in ipairs(g.slots) do
        if card.row then
            local row = card.row
            assert(card.label:GetText() == row.name and card.badge:GetText() == g:Label('states', row.state))
            color(card.label, c.text); color(card.badge, palette[row.state]); seen[row.state] = true
        end
    end
    assert(seen.collected and seen.uncollected and seen.unknown)
    local row = slot.row
    slot:Fire('OnEnter'); assert(slot.actionHovered); color(slot.badge, palette[row.state])
    slot:Fire('OnLeave'); assert(not slot.actionHovered)
    slot:Fire('OnClick'); assert(g.detail == row.id and g.summary:GetText() == row.name)
    assert(g.description:GetText():find(row.detail, 1, true)); color(g.summary, c.accent)
    g.back:Fire('OnClick'); assert(slot.row.id == row.id and slot.state == 'selected')
    slot:Fire('OnEnter'); slot:Fire('OnLeave'); color(slot.label, c.accent); color(slot.badge, palette[row.state])
    assert(slot:GetWidth() == w and slot:GetHeight() == h)
    g.tabs.buttons.stats:Fire('OnClick'); flush(); color(g.summary, c.muted)
    local checked = 0
    for _, line in ipairs(g.lines) do
        local counts = line.item and line.item.counts
        if counts then
            for i, key in ipairs({ 'total', 'collected', 'uncollected', 'unknown' }) do
                local label = line.cells[i].label
                assert(label:GetText() == tostring(counts[key]))
                color(label, counts[key] == 0 and c.muted or palette[key]); checked = checked + 1
            end
            assert(line.ratio:GetText() == (counts.total == 0 and '—' or string.format('%.1f%%', 100 * counts.collected / counts.total)))
        end
    end
    assert(checked > 0)
    print(language, 'guide hover/detail/back/stats', w, h, checked)
end
