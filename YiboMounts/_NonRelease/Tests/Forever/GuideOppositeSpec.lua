-- Real guide and catalog, simulated journal. Run from the repository root.
local env, _, ns = dofile('YiboMounts/_NonRelease/Tests/Forever/GuideSpec.lua')
local note = arg[1] == 'enUS' and "Opposite faction. This character can't confirm collection status."
    or '对立阵营，当前角色无法确认收藏'
local g, entries = ns.Guide, {}
local covered, gaps = 0, 0
for _, row in ipairs(g:Snapshot().rows) do
    local opposite
    if #row.paths > 0 then
        covered = covered + 1
        opposite = covered <= 24
    else
        gaps = gaps + 1
        opposite = gaps <= 23
    end
    entries[row.id] = { spell = row.record.ids.spellIDs[1], opposite = opposite,
        owned = covered > 24 and covered <= 26 and #row.paths > 0 }
end
assert(covered == 85 and gaps == 54)
env.UnitFactionGroup = function() return 'Alliance' end
local function snapshot(side)
    env.C_MountJournal.GetMountInfoByID = function(id)
        local e = entries[id]
        return nil, e.spell, nil, nil, nil, nil, nil, e.opposite or e.owned, e.owned and 0 or side, nil, e.owned
    end
    g.snapshot = nil
    local result = g:Snapshot()
    local t = result.totals
    assert(t.total == 139 and t.collected == 2 and t.uncollected == 90 and t.unknown == 47)
    assert(t.bySource.unknown == 54)
    return result
end
local baseline = snapshot(3)
for _, row in ipairs(snapshot(0).rows) do
    local before = baseline.byID[row.id]
    assert(before.state == row.state and before.search == row.search)
    assert(not before.detail:find(note, 1, true) and not table.concat(before.tip):find(note, 1, true))
    local tip, detail = table.concat(before.tip, '\n'), before.detail
    if entries[row.id].opposite then
        assert(before.unknownReason == 'SCOPE_UNKNOWN' and row.unknownReason == 'OPPOSITE')
        tip = note .. '\n' .. tip
        detail = detail:gsub('\n', '\n' .. note .. '\n', 1)
    end
    assert(table.concat(row.tip, '\n') == tip and row.detail == detail)
end
print('Guide opposite: 24 covered + 23 gaps; other unknowns and known states unchanged; 139 = 2 + 90 + 47')
