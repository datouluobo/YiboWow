-- Real Core and Mounts manifests, isolated clients, synthetic journal and Lua saves.
local boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
local function encode(value)
    if type(value) == 'string' then return string.format('%q', value) end
    if type(value) ~= 'table' then return tostring(value) end
    local fields = {}
    for key, item in pairs(value) do
        fields[#fields + 1] = '[' .. encode(key) .. ']=' .. encode(item)
    end
    return '{' .. table.concat(fields, ',') .. '}'
end
local function reload(db)
    local file = assert(io.tmpfile())
    file:write('YiboMountsForeverDB = ', encode(db)); file:seek('set')
    local chunk = assert(loadstring(file:read('*a'))); file:close()
    local env = {}; setfenv(chunk, env); chunk()
    return env.YiboMountsForeverDB
end

local clock = 1800000000
local function login(side, db, unavailable)
    local env, core, event, flush = boot('Forever', nil, nil, function(e)
        e.GetLocale = function() return arg[1] or 'zhCN' end
        e.UnitFactionGroup = function() return side end
        e.time = function() return clock end
    end)
    env.YiboMountsForeverDB = db or { settings = { collectionStatus = { showModels = false } }, keep = 8 }
    local ns, entries, reads = {}, {}, 0
    for line in io.lines('YiboMounts/YiboMounts_Forever.toc') do
        local path = line:match('^([^#]+%.lua)')
        if path then
            local chunk = assert(loadfile('YiboMounts/' .. path:gsub('\\', '/')))
            setfenv(chunk, env); chunk('YiboMounts', ns)
        end
    end
    for _, record in ipairs(ns.CatalogStats:Records()) do
        local id = record.ids.mountJournalID
        entries[id] = { spell = record.ids.spellIDs[1], side = id % 2, flag = id == 6 or id == 7 }
    end
    local secret = {}
    env.issecretvalue = function(v) return rawequal(v, secret) end
    local ids = {}
    for id in pairs(entries) do ids[#ids + 1] = id end
    env.C_MountJournal = { GetMountIDs = function() return unavailable and {} or ids end,
    GetMountInfoByID = function(id)
        reads = reads + 1
        local e = entries[id]
        if unavailable or e.error then error('unavailable') end
        local owned = false
        if e.side == (side == 'Alliance' and 1 or 0) then owned = e.flag end
        return nil, e.spell, nil, nil, nil, nil, nil, true, e.side, nil, owned
    end }
    event('ADDON_LOADED'); event('ADDON_LOADED', 'YiboMounts'); event('PLAYER_LOGIN')
    event('PLAYER_ENTERING_WORLD'); flush()
    if unavailable then
        assert(not env.YiboMountsForeverDB.collection)
        unavailable = false; flush()
    end
    local save = env.YiboMountsForeverDB
    assert(save.keep == 8 and not save.settings.collectionStatus.showModels and save.collection)
    assert(not ns.Guide.visible and not ns.Guide.snapshot and not ns.CollectionState.pending)
    local function change(name, attempts)
        local before = reads
        for i = 1, 5 do event(name) end
        for i = 1, 6 do flush() end
        assert(reads - before == 139 * (attempts or 1), reads - before)
        assert(not ns.CollectionState.pending)
        return ns.Guide:Snapshot()
    end
    return ns, save, entries, change, env, core, secret
end

for _, first in ipairs({'Alliance', 'Horde'}) do
    local other = first == 'Alliance' and 'Horde' or 'Alliance'
    local ns, db = login(first, nil, true)
    local s = ns.Guide:Snapshot()
    assert(s.totals.unknown > 0 and s.totals.collected == 1 and not next(db.collection[other:lower()]))
    local one = first == 'Alliance' and 7 or 6
    local missing = first == 'Alliance' and 6 or 7
    assert(s.byID[missing].unknownReason == 'OPPOSITE' and s.byID[one].state == 'collected')
    local n, save, rows, change, env, core, secret = login(other, reload(db))
    local g = n.Guide
    local merged = g:Snapshot()
    assert(merged.totals.total == 139 and merged.totals.unknown == 0 and merged.totals.collected == 2)
    assert(merged.byID[one].nativeReason == 'OPPOSITE' and merged.byID[one].savedSide == first:lower())
    assert(merged.byID[one].detail:find(n:L('GUIDE_' .. first:upper()), 1, true))
    assert(n.CollectionState:Get(merged.byID[one].record, rows[one].spell) == true)
    local service = assert(core.Contracts:Resolve('mounts.reputation', { major = 1 }))
    local match = core.Contracts:Call(n.NAME, service, 'Lookup', { factionID = 72 })
    assert(match and match.state == 'collected')
    local lines = {}
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, line) lines[#lines + 1] = line end }
    env.SlashCmdList.YIBOMOUNTS('unknown')
    assert(lines[1]:find(n:L('GUIDE_DIAG_NATIVE'):format(139, 1, s.totals.unknown - 1, 139 - s.totals.unknown), 1, true))
    assert(lines[3] == n:L('GUIDE_DIAG_TOTAL'):format(139, 2, 137, 0))
    local a, h = n.CollectionState:Coverage(merged, 'alliance'), n.CollectionState:Coverage(merged, 'horde')
    local stamp = env.date('%Y-%m-%d %H:%M', clock)
    assert(lines[4] == n:L('GUIDE_DIAG_COVERAGE'):format(a, stamp, h, stamp))
    assert(not lines[4]:find('24h') and not lines[4]:find('24 小时'))
    for _, item in ipairs(g:Breakdown()) do
        if item.counts then
            for _, state in ipairs(n.CatalogStats.states) do
                item.filter.states = { [state] = true }
                assert(#n.CatalogStats:Filter(merged, item.filter) == item.counts[state])
            end
        end
    end
    local id, remote
    for key, e in pairs(rows) do
        if not e.flag then
            if e.side == rows[missing].side then id = key else remote = key end
        end
    end
    local own = save.collection[other:lower()]
    assert(not own[one] and not own[remote] and own[id].owned == false)
    local remoteEntry = save.collection[first:lower()][remote]
    assert(remoteEntry and not remoteEntry.owned)
    assert(n.CollectionState:Get(merged.byID[remote].record, rows[remote].spell) == false)
    local original = remoteEntry.spell
    remoteEntry.spell = -1
    assert(n.CollectionState:Get(merged.byID[remote].record, rows[remote].spell) == nil)
    remoteEntry.spell = original
    local previous = own[id]
    rows[id].flag = secret
    assert(change('COMPANION_UPDATE', 4).byID[id].state == 'unknown' and own[id] == previous)
    rows[id].flag = true
    assert(change('NEW_MOUNT_ADDED').totals.collected == 3 and own[id].owned)
    local at = own[id].at
    clock = clock + 60
    rows[id].flag = false
    assert(change('MOUNT_JOURNAL_SEARCH_UPDATED').byID[id].state == 'collected' and own[id].at == at)
    rows[id].flag = secret
    assert(change('NEW_MOUNT_ADDED', 4).byID[id].state == 'collected' and own[id].at == at)
    rows[id].error = true
    assert(change('PLAYER_ENTERING_WORLD', 4).byID[id].state == 'collected' and own[id].at == at)
    rows[id].error, rows[id].flag = nil, false
    rows[remote].spell = -1
    assert(change('NEW_MOUNT_ADDED', 4).byID[remote].unknownReason == 'SPELL_MISMATCH')
    local nextNS = login(first, reload(save))
    assert(nextNS.Guide:Snapshot().totals.collected == 3)
    local old = login(other, reload(save))
    local snapshot = old.Guide:Snapshot()
    assert(snapshot.byID[remote].state == 'uncollected' and not snapshot.expires and not old.Guide.wakeAt)
    clock = clock + 86401
    assert(old.Guide:Snapshot() == snapshot)
    for _, days in ipairs({0, 365}) do
        clock = clock + days * 86400
        local restored, copy = login(other, reload(save))
        local current = restored.Guide:Snapshot()
        local row = current.byID[remote]
        assert(row.state == 'uncollected' and row.observedAt == remoteEntry.at)
        assert(current.totals.unknown == 0 and current.totals.collected == 3)
        assert(restored.CollectionState:Get(row.record, original) == false)
        local count, last = restored.CollectionState:Coverage(current, first:lower())
        assert(count == (first == 'Alliance' and a or h) and last == remoteEntry.at)
        assert(copy.collection[other:lower()][missing].at == clock)
        assert(restored.CollectionState:Resolve(remote, {original}, nil, original, 'CONFLICT') == nil)
    end
    local back, updated, journal, refresh = login(first, reload(save))
    assert(updated.collection[first:lower()][remote].at == clock)
    journal[remote].flag = true
    assert(refresh('NEW_MOUNT_ADDED').byID[remote].state == 'collected')
    local again = login(other, reload(updated))
    assert(again.Guide:Snapshot().byID[remote].state == 'collected')
    for key, bad in pairs({ version = 2, target = 'Mists' }) do
        local copy = reload(save); copy.collection[key] = bad
        local isolated = login(other, copy)
        assert(isolated.Guide:Snapshot().byID[one].state == 'unknown' and copy.collection[key] == bad)
    end
end
print('Account collection: both login orders, disk reload, event coalescing/retry, source, service, filters, diagnostics, year-long retention and isolation passed')
