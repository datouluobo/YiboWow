local now=2000000000
GetServerTime=function() return now end
dofile('YiboTodo/Namespace.lua')
dofile('YiboTodo/Database.lua')
local todo=YiboTodo
todo.Database:Initialize();todo.initialized=true
local cutoff=now-90*86400
local provider=todo.Database:GetProvider('C','daily-quest',true)
provider.days={old={observedAt=cutoff-2,state='completed'},boundary={observedAt=cutoff,state='in-progress'},
    recent={observedAt=now,state='actionable'},unknown={state='completed'}}
provider.cookingDays={baseline={observedAt=cutoff-100,state='completed'}}
provider.activityDays={one={old={nextResetAt=cutoff-1},new={nextResetAt=now+86400}},two={old={observedAt=1}}}
provider.activityDays.one.reobserved={nextResetAt=cutoff-100,observedAt=now}
provider.observations={cooldown={readyAt=now+500}}
-- Force one maintenance pass after fixture population.
now=now+3600
assert(todo.Database:PruneProviderHistory(provider,now)==3)
assert(not provider.days.old and not provider.days.boundary and provider.days.recent and provider.days.unknown)
assert(provider.cookingDays.baseline and provider.activityDays.two.old,'last eligibility baselines survive retention')
assert(not provider.activityDays.one.old and provider.activityDays.one.new)
assert(provider.activityDays.one.reobserved,'recent evidence overrides an older expiry timestamp')
assert(provider.observations.cooldown.readyAt==now-3600+500,'current cooldown facts are untouched')
provider.days.newOld={observedAt=1}
assert(todo.Database:PruneProviderHistory(provider,now)==0 and provider.days.newOld,'maintenance is throttled')
now=now+3600;todo.Database:GetProvider('C','daily-quest',false)
assert(not provider.days.newOld,'normal provider access runs due maintenance')

-- The TaskHub 0.x goal-history pruning half was removed with YiboTaskHub 1.0
-- (needs keep no history; see YiboTaskHub/CHANGELOG.md 1.0.0).
print('PASS: 90-day history bounds, exact cutoff, unknown dates, eligibility baseline, live maintenance throttling')
