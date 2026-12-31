-- Real guide snapshot and slash handler; the distribution below is synthetic.
local env, core, ns = dofile('YiboMounts/_NonRelease/Tests/Forever/GuideSpec.lua')
local records, positions = ns.CatalogStats:Records(), {}
for i, record in ipairs(records) do positions[record.ids.mountJournalID] = i end
local secret = setmetatable({}, { __tostring = function() error('secret formatted') end })
env.issecretvalue = function(value) return rawequal(value, secret) end
env.UnitFactionGroup = function() return 'Alliance' end
local calls = 0
env.C_MountJournal.GetMountInfoByID = function(id)
    calls = calls + 1
    local i = positions[id]
    local spell, specific, faction, flag = records[i].ids.spellIDs[1], false, nil, false
    if i == 1 then error('private error')
    elseif i == 2 then spell = secret
    elseif i == 3 then spell = nil
    elseif i == 4 then spell, flag = -1, true
    elseif i == 5 then specific, flag = secret, secret
    elseif i == 6 then specific, faction = true, 3
    elseif i == 7 then specific, faction = true, 0
    elseif i == 8 then flag = secret
    elseif i == 9 then flag = 1
    elseif i <= 47 then flag = nil
    elseif i == 48 then specific, flag = secret, true
    elseif i == 49 then specific, faction, flag = true, 'Horde', true
    elseif i == 50 then specific, faction = true, 1 end
    return 'private name', spell, nil, nil, nil, nil, nil, specific, faction, nil, flag
end
local reasons = { 'API_ERROR', 'SPELL_SECRET', 'SPELL_MISSING', 'SPELL_MISMATCH', 'SCOPE_SECRET',
    'SCOPE_UNKNOWN', 'OPPOSITE', 'FLAG_SECRET', 'FLAG_INVALID' }
local g = ns.Guide
g.snapshot = nil
local snapshot = g:Snapshot()
assert(snapshot.totals.unknown == 47 and snapshot.totals.bySource.unknown == 54)
for i, row in ipairs(snapshot.rows) do
    if i <= 47 then
        assert(row.state == 'unknown' and row.unknownReason == (reasons[i] or 'FLAG_INVALID'))
    else
        assert(not row.unknownReason and row.state == (i <= 49 and 'collected' or 'uncollected'))
    end
end
local lines = {}
env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) table.insert(lines, text) end }
ns:RegisterCommands()
local command = env.SlashCmdList.YIBOMOUNTS
local before = calls
for run = 1, 2 do
    lines = {}
    command('unknown')
    assert(calls == before and g.snapshot == snapshot and #lines == 2 * (1 + #reasons) + 1)
    assert(lines[1] == ns:L('GUIDE_DIAG_NATIVE'):format(139, 2, 90, 47))
    assert(lines[2+#reasons] == ns:L('GUIDE_DIAG_TOTAL'):format(139, 2, 90, 47))
    local sum = 0
    for i, reason in ipairs(reasons) do
        local n, ids = i == 9 and 39 or 1, {}
        for j = i, i + math.min(3, n) - 1 do table.insert(ids, records[j].ids.mountJournalID) end
        assert(lines[i+1] == ns:L('GUIDE_DIAG_GROUP'):format(ns:L('GUIDE_DIAG_' .. reason), n, table.concat(ids, ', ')))
        sum = sum + n
    end
    assert(sum == snapshot.totals.unknown)
end
local flip = false
env.C_MountJournal.GetMountInfoByID = function()
    flip = not flip
    return nil, records[1].ids.spellIDs[1], nil, nil, nil, nil, nil, nil, nil, nil, flip
end
local merged = ns.CatalogStats:Build({ records[1], records[1] })
assert(merged.totals.unknown == 1 and merged.rows[1].unknownReason == 'CONFLICT')
env.C_MountJournal = nil
g.snapshot, lines = nil, {}
command('unknown')
assert(#lines == 5 and g.snapshot.totals.unknown == 139 and g.snapshot.rows[1].unknownReason == 'API_MISSING')
print('Guide unknown: 47/47 attributed once, 54 source gaps separate, cached reads 0, conflicts and missing API passed')
