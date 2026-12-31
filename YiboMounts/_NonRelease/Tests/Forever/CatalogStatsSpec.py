"""Run from the repo root with Python -B and Lua 5.1 on PATH."""
import json
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'Tools'))
from generate_forever_catalog import DEFAULT_JSON, DEFAULT_LUA, journal_lua, lua_value

lua = shutil.which('lua5.1') or shutil.which('lua') or shutil.which('lua.exe')
if not lua:
    raise SystemExit('Lua 5.1 required')
records = json.loads(DEFAULT_JSON.read_text(encoding='utf-8'))['mounts']
assert DEFAULT_LUA.with_name('JournalGaps.lua').read_text(encoding='utf8') == journal_lua({'mounts': records})
spec = r'''
assert(_VERSION == 'Lua 5.1')
local ns = { CLIENT_SUPPORTED = true, CoreIntegration = {
    IsCollectionStatusAvailable = function() return true end,
} }
for _, path in ipairs({'Forever/Data/MountCatalog', 'Forever/Data/JournalGaps', 'Common/Catalog',
                       'Forever/CollectionState', 'Forever/CatalogStats'}) do
    assert(loadfile('YiboMounts/' .. path .. '.lua'))('YiboMounts', ns)
end
local stats = ns.CatalogStats
local runtime, index = 0, {}
for _ in ns.Catalog:IterateMounts() do runtime = runtime + 1 end
assert(runtime == 85 and #records == 139)
for _, record in ipairs(records) do
    local id = record.ids.mountJournalID
    assert(not index[id])
    index[id] = record
    local live = ns.Catalog:GetByMountKey(record.mountKey)
    if #record.sources == 0 then
        assert(not live)
    else
        assert(live and live.ids.mountJournalID == id and #live.sources == #record.sources)
        for i, source in ipairs(record.sources) do
            assert(live.sources[i].sourceID == source.sourceID and live.sources[i].type == source.type)
        end
        for _, spell in ipairs(record.ids.spellIDs) do assert(ns.Catalog:GetBySpellID(spell) == live) end
    end
end
local full = stats:Records()
assert(#full == 139)
for _, record in ipairs(full) do
    local ref = index[record.ids.mountJournalID]
    assert(ref.identity.names.enUS == record.identity.names.enUS and ref.ids.spellIDs[1] == record.ids.spellIDs[1])
end
local offline = stats:Build(full)
local t = offline.totals
assert(t.total == 139 and t.unknown == 139 and t.uncollected == 0 and t.collected == 0)
assert(t.bySource.unknown == 54 and t.bySource.reputation_vendor == 57)
assert(#stats:SelectIDs(offline, 'unknown', 'unknown') == 54)
assert(#stats:SelectIDs(offline, 'uncollected') == 0)
assert(#index[6].sources == 4 and #index[7].sources == 0)

-- Simulated journal booleans only; not evidence of ownership or availability.
local secret = {}
function issecretvalue(value) return value == secret end
C_MountJournal = { GetMountInfoByID = function(id)
    local value = secret
    if id == 6 then value = false elseif id == 7 then value = true end
    return nil, index[id].ids.spellIDs[1], nil,nil,nil,nil,nil,false,nil,nil,value
end }
local sample = stats:Build({index[6], index[7], index[6], index[3085]})
assert(#sample.byID[6].paths == 4 and sample.byID[6].conditions.reputation)
local totals = sample.totals
assert(totals.bySource.reputation_vendor == 1 and totals.bySource.legacy_reward == 1)
C_MountJournal = nil
assert(stats:SelectIDs(sample, 'collected', 'unknown')[1] == 7)
assert(stats:SelectIDs(sample, 'uncollected', 'reputation_vendor')[1] == 6)
assert(stats:SelectIDs(sample, 'unknown', 'legacy_reward')[1] == 3085)
assert(#stats:SelectIDs(sample, 'uncollected', 'unknown') == 0)
assert(#stats:SelectIDs(sample) == 3 and totals.total == 3 and totals.unknown == 1)
assert(totals.collected == 1 and totals.uncollected == 1 and t.total == 139)
print('Forever stats passed: 139 IDs, 85 runtime, 54 gaps, 57 reputation vendors (unique mounts)')
'''
subprocess.run([lua, '-'], input=('local records = ' + lua_value(records) + '\n' + spec).encode(), check=True)
