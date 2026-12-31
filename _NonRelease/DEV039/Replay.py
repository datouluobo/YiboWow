"""Run from repo root with Python 3 and Lua 5.1. No files generated."""
from collections import Counter
from shutil import which
from subprocess import run

lua = which('lua5.1') or which('lua') or which('lua.exe')
if not lua or run([lua, '-e', 'assert(_VERSION=="Lua 5.1")']).returncode:
    raise SystemExit('Lua 5.1 required')
root = '_NonRelease/DEV039/'
fixture = '_NonRelease/TaskGoalIntegration/'
expected, seen = set(), set()


def expect(ends, owner, suffix, name, minor=0, kind='provider'):
    for end in ends:
        addon = 'Yibo' + owner
        expected.add((end, addon, kind, name, addon + ':' + suffix, '1.' + str(minor)))


for owner in 'AltoBoss Builds Crafting Currency Legendary Mail Reputation Todo Vault'.split():
    expect('M', owner, 'targets', 'action.targets', 2 if owner in ('AltoBoss', 'Crafting', 'Todo') else 1)
    if owner not in ('Legendary', 'Todo'):
        expect('F', owner, 'targets', 'action.targets', 2 if owner == 'Crafting' else 1)
for owner in 'Builds Crafting Currency Mail Reputation'.split():
    expect('MF', owner, 'readings', 'display.readings', 1 if owner == 'Builds' else 0)
for owner in 'Crafting Currency Mail Todo Vault'.split():
    expect('MF', owner, 'opportunities', 'action.opportunities')
for suffix in ('nomi', 'profession-cooldown', 'activities'):
    expect('M', 'Todo', suffix, 'action.todo')
expect('M', 'AltoBoss', 'planned-targets', 'action.todo')
expect('MF', 'Mail', 'inbox-collection', 'action.todo')
expect('MF', 'Currency', 'archive-currency', 'character-archive.fields')
expect('MF', 'TaskHub', 'hub', 'display.feeds')
for ends, owner, suffix, name, minor in [
    ('F','Reputation','threshold','reputation.threshold',0), ('F','Mounts','reputation','mounts.reputation',0),
    ('MFR','Core','npc-locations','npc.locations',0), ('MF','Vault','inventory','vault.items',3),
    ('MF','Mail','inbox','mail.items',2), ('MF','Crafting','recipes','crafting.recipes',0),
    ('MF','TaskHub','demands','action.demands',1), ('M','TaskHub','boss-targets','task.boss-targets',0),
    ('M','AltoBoss','raid-evidence','boss.raid-evidence',0), ('M','AltoBoss','target-catalog','boss.target-catalog',0)]:
    expect(ends, owner, suffix, name, minor, 'service')


def execute(*args):
    return run([lua, *args], stdout=-1, check=True).stdout.decode('utf8', 'replace').splitlines()


def replay(path, owners):
    # Only count actual owners exercised by this fixture. Some other owners are mocks.
    plain = execute(path)
    lines = execute(root+'Observe.lua', path)
    assert plain == [x for x in lines if not x.startswith(('COUNT\t','DEV039\t'))], path
    active, totals, changes = {}, Counter(), Counter()
    for line in lines:
        if line.startswith('COUNT\t'):
            _, session, method, n = line.split('\t')
            totals[method] += int(n)
        if not line.startswith('DEV039\t'):
            continue
        _, target, sign, owner, kind, name, pid, version, ref, session = line.split('\t')
        if owner[4:] not in owners.split():
            continue
        if target == 'Fixture':
            assert path.startswith(fixture)
            target = 'Mists'  # Mists modules, NOT a manifest boot
        if pid == 'YiboAltoBoss:old' and version == '2.0' and path.endswith('LegendaryWeeklySpec.lua'):
            continue  # deliberate major mismatch
        row = (target[0], owner, kind, name, pid, version)
        assert row in expected, (path, row)
        key = session, row
        if sign == '+':
            assert key not in active, key
            active[key] = ref
            seen.add(row)
        else:
            assert active.pop(key) == ref, key
        changes[sign] += 1
    print(path, dict(changes), dict(sorted(totals.items())))


if __name__ == '__main__':
    if not __debug__:
        raise SystemExit('Run without -O')
    for owner in ('Crafting','Currency','Mail','Todo','Vault'):
        tests = 'Tests/' if owner in ('Crafting','Todo') else '_NonRelease/Tests/'
        replay('Yibo'+owner+'/'+tests+'OpportunitiesSpec.lua', owner+' Core TaskHub')
    replay('YiboTodo/Tests/ForeverSpec.lua', 'Todo')
    replay('YiboMounts/_NonRelease/Tests/Forever/GuideLinksSpec.lua', 'Mounts Reputation')
    replay('YiboReputation/_NonRelease/Tests/DisplayReadingsSpec.lua', 'Reputation')
    replay('YiboBuilds/_NonRelease/Tests/CraftingLinksSpec.lua', 'Builds')
    replay('YiboAltoBoss/_NonRelease/Tests/ForeverActionTargetsSpec.lua', 'AltoBoss')
    replay(fixture+'BossGoalsSpec.lua', 'AltoBoss')
    replay(fixture+'LegendaryWeeklySpec.lua', 'AltoBoss')
    replay(fixture+'GoalSourcesSpec.lua', 'Legendary')
    # Control boots all three Core manifests and asserts absence of business sources.
    for line in execute(root+'Observe.lua', root+'Baseline.lua'):
        if line.startswith('DEV039\t'):
            _, target, sign, owner, kind, name, pid, version, ref, session = line.split('\t')
            if owner == 'YiboCore' and sign == '+':
                seen.add((target[0], owner, kind, name, pid, version))
        elif not line.startswith('COUNT\t'):
            print(line)
    print('Expected/observed:', len(expected), len(seen), Counter(x[0] for x in seen))
    assert expected == seen, (expected-seen, seen-expected)
    for path in [root+'PilotSpec.lua', root+'CandidateChange.lua', 'YiboTaskHub/_NonRelease/Tests/NeedsScheduleSpec.lua',
                 root+'HoldingSpec.lua', fixture+'GoalsSpec.lua', fixture+'CraftingCastSpec.lua',
                 fixture+'CustomBossGoalsSpec.lua', '_NonRelease/MatrixBudget/Spec.lua',
                 'YiboCore/_NonRelease/Tests/ContractsSpec.lua','YiboTaskHub/_NonRelease/Tests/OpportunitiesSpec.lua',
                 'YiboVault/_NonRelease/Tests/MailProviderSpec.lua','YiboCurrency/_NonRelease/Tests/VaultIntegrationSpec.lua',
                 'YiboHunterPets/_NonRelease/Tests/Core13IntegrationSpec.lua']:
        output = execute(path)
        print(path, *(output if path.endswith('HoldingSpec.lua') else output[-1:]), sep='\n')

    # The frozen spec also loads live YiboCore files. Redirect only its legacy addon paths.
    path = '_NonRelease/_Archive/YiboBeastPaths/_NonRelease/Tests/Core13IntegrationSpec.lua'
    redirect = '''
        local original = loadfile
        function loadfile(file)
            return original((file:gsub('^YiboBeastPaths/', '_NonRelease/_Archive/YiboBeastPaths/')))
        end
    '''
    print(path, *execute('-e', redirect, path)[-1:], sep='\n')
