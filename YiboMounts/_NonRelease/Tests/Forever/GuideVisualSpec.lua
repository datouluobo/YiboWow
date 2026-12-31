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
        return nil, spells[id], 9000 + id, nil, nil, nil, nil, false, nil, nil, owned
    end }
    assert(ns.CoreIntegration:Initialize())
    ns.CollectionState:Initialize()
    ns:GetSettings().collectionStatus.showModels = false
    core.AccountView:Toggle('mounts'); flush()
    local g, c = ns.Guide, core.UITheme.Colors
    color(g.summary, c.muted)
    local plain, highlighted = g.summary:GetText():gsub('|cff%x%x%x%x%x%x(%d+)|r', '%1')
    assert(highlighted == 2 and plain == string.format(ns:L('GUIDE_COUNT'), #g.results, #g.snapshot.rows))
    assert(g.tabs.buttons.book:GetHeight() == g.tabs:GetHeight())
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
    local function boundary()
        flush()
        local scroll, inset = g.scroll, g.inset
        local bar = scroll.ScrollBar
        local _, _, _, left = scroll:GetPoint(1)
        local right = left + scroll:GetWidth()
        assert(g.body:GetWidth() == scroll:GetWidth())
        assert(bar:IsShown() == (g.body:GetHeight() > scroll:GetHeight() + 1))
        if bar:IsShown() then
            local _, anchor, side, dx = bar:GetPoint(1)
            assert(anchor == scroll and side == 'TOPRIGHT' and dx == 1)
            right = right + dx + bar:GetWidth()
            assert(right == g.width - inset - 1, right)
        else
            assert(right == g.width - inset)
        end
        return right
    end
    local edge
    function slot:SetBackdropBorderColor(...) edge = { ... } end
    for _, width in ipairs({ 660, 1120, 659, 660 }) do
        g:Refresh(g.parent, { surfaceAvailableWidth = width, surfaceAvailableHeight = 600 })
        boundary()
        g.tabs.buttons.book:Fire('OnClick')
        local right = boundary()
        assert(g.columns == math.floor((width - g.inset * 2 - 16) / 158))
        local inline, stacked = 0, 0
        for _, card in ipairs(g.slots) do
            if card.row then
                local name, badge = card.label, card.badge
                local _, _, _, x, y = name:GetPoint(1)
                local _, _, _, dx, by = badge:GetPoint(1)
                local badgeLeft = card:GetWidth() + dx - badge:GetWidth()
                assert(name:GetJustifyH() == 'LEFT' and badge:GetJustifyH() == 'RIGHT')
                assert(badge:GetStringWidth() <= badge:GetWidth() and badgeLeft >= 0)
                assert(x >= 0 and x + name:GetWidth() <= card:GetWidth())
                if y == by then
                    assert(name:GetStringWidth() <= name:GetWidth() and x + name:GetWidth() + 4 <= badgeLeft)
                    inline = inline + 1
                else
                    assert(y >= by + badge:GetHeight() and y + name:GetHeight() <= 42)
                    assert(x + name:GetStringWidth() + 4 > badgeLeft)
                    stacked = stacked + 1
                end
            end
        end
        assert(inline + stacked == g.columns * math.ceil(g.scroll:GetHeight() / 156))
        print(language, width, 'track right', right, 'inline/stacked', inline, stacked)
        slot:Fire('OnClick'); boundary()
        g.back:Fire('OnClick'); boundary(); assert(slot.state == 'selected' and edge[1] == c.accent[1])
        g.tabs.buttons.stats:Fire('OnClick'); boundary()
    end
    g.tabs.buttons.book:Fire('OnClick')
    -- Exercise both caption layouts on one slot regardless of catalog ordering.
    local original = slot.row.name
    for _, length in ipairs({ 1, 12, 1 }) do
        slot.row.name = string.rep(language == 'zhCN' and '马' or 'M', length)
        g:Release(); g:BindGrid()
        local y = select(5, slot.label:GetPoint(1))
        local by = select(5, slot.badge:GetPoint(1))
        assert((y == by) == (length == 1))
    end
    slot.row.name = original
    g:Release(); g:BindGrid()
    g.scroll:SetVerticalScroll(156); g:BindGrid()
    assert(edge[4] == c.lineSoft[4])
    slot:Fire('OnEnter'); assert(edge[1] == c.accent[1])
    slot:Fire('OnLeave'); assert(edge[4] == c.lineSoft[4])
    g.search:SetText('no-match-999999999'); g.search:Fire('OnTextChanged', true); boundary()
    assert(#g.results == 0 and not g.scroll.ScrollBar:IsShown())
    g.search.clearButton:Fire('OnClick'); boundary()
    assert(g.filter.query == '' and g.scroll.ScrollBar:IsShown() and g.scroll:GetVerticalScroll() == 0)
    print(language, 'guide hover/detail/back/stats', w, h, checked)
end
