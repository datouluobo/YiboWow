-- Offline Core-only control; no business addon loaded. Lua 5.1, repository root.
local boot = dofile('_NonRelease/CoreRetailR2/Harness.lua')
local function nodes(t)
    if type(t) ~= 'table' then return 1 end
    local n = 1
    for _,v in pairs(t) do n = n + nodes(v) end
    return n
end
for _,target in ipairs({'Mists','Forever','Retail'}) do
    local e,core,fire,flush = boot(target)
    fire('ADDON_LOADED'); fire('PLAYER_LOGIN'); flush()
    assert(core:IsInitialized() and core.API_VERSION == 16)
    local c,v = core.Contracts,{major=1}
    local npc = assert(c:Resolve('npc.locations',v))
    assert(npc.owner=='YiboCore' and npc.version.minor==0)
    for _,name in ipairs({'action.targets','action.opportunities','display.readings','display.feeds','character-archive.fields','action.todo'}) do
        assert(#c:List(name,v)==0,name)
    end
    for _,name in ipairs({'vault.items','mail.items','boss.target-catalog','boss.raid-evidence','task.boss-targets','action.demands','crafting.recipes'}) do
        assert(not c:Resolve(name,v),name)
    end
    assert(not core.Addons:IsFeatureAvailable('action-center'))
    print('control',target,'location',tostring(core.DataDomains._definitions.location~=nil))
    local name,owner='fixture.discovery','Probe039'
    assert(core:RegisterAddon(owner,{requiredAPI=16}))
    local events, refs, defs = 0,{},{}
    for _,event in ipairs({'BUSINESS_CONTRACT_REGISTERED','BUSINESS_CONTRACT_UNREGISTERED','BUSINESS_CONTRACT_CHANGED'}) do
        core.Events:Register(event,refs,function(_,d) if d.name==name then events=events+1 end end)
    end
    local function query(r) r[1].value=2; return r end
    for i=1,20 do
        defs[i]={name=name,owner=owner,kind='provider',providerID=owner..':'..string.format('%02d',21-i),version={major=1,minor=0},methods={Query=query}}
    end
    for _,k in ipairs({1,5,20}) do
        events=0
        for i=1,k do
            refs[i]=assert(c:Register(owner,defs[i])); assert(c:Register(owner,defs[i])==refs[i])
            assert(c:NotifyChanged(owner,refs[i],{}))
        end
        local list=c:List(name,v); assert(#list==k and events==2*k)
        for i=2,k do assert(list[i-1].providerID<list[i].providerID) end
        local request={}; for i=1,k do request[i]={value=1} end
        local ref=list[1]
        local function bench(observe)
            local get,call,resolve=c.List,c.Call,c.Resolve
            local n,volume=0,0
            if observe then
                c.List=function(...) n=n+1; return get(...) end
                c.Resolve=function(...) n=n+1; return resolve(...) end
                c.Call=function(self,caller,d,m,r)
                    local result,err,details=call(self,caller,d,m,r)
                    n=n+1; volume=volume+nodes(r)+nodes(result)
                    return result,err,details
                end
            end
            local function round()
                assert(#c:List(name,v)==k and c:Resolve('npc.locations',v).registrationRef==npc.registrationRef)
                local result=assert(c:Call(owner,ref,'Query',request))
                assert(#result==k and result[1].value==2 and request[1].value==1)
            end
            for i=1,30 do round() end
            n,volume=0,0
            collectgarbage('collect'); local before=collectgarbage('count')
            local elapsed={}
            for j=1,21 do
                local start=os.clock()
                for i=1,500 do round() end
                elapsed[j]=(os.clock()-start)*1000
            end
            table.sort(elapsed)
            c.List,c.Call,c.Resolve=get,call,resolve
            if observe then assert(n==31500 and volume==10500*(4*k+2)) end
            local median,p95,peak=elapsed[11],elapsed[20],elapsed[21]; elapsed=nil
            collectgarbage('collect')
            print(string.format('%s K=%d mode=%s nodes/round=%d ms/500 median=%.2f p95=%.2f max=%.2f gcDeltaKiB=%.2f',target,k,observe and 'count' or 'plain',volume/10500,median,p95,peak,collectgarbage('count')-before))
        end
        bench(false); bench(true)
        for i=1,k do assert(c:Unregister(owner,refs[i])) end
        assert(events==3*k and #c:List(name,v)==0)
        local again=assert(c:Register(owner,defs[k])); assert(again~=ref.registrationRef)
        local result,err=c:Call(owner,ref,'Query',request); assert(not result and err=='unregistered')
        assert(c:Unregister(owner,again) and events==3*k+2)
    end
end
