-- Lua 5.1, one existing spec per process. Observe actual Core, not test doubles.
local load, run, envOf, assign = loadfile, dofile, getfenv, setfenv
local function attach(env, target, session)
    local core = env.YiboCore
    local c = core.Contracts
    local active, counts = {}, {}
    local function count(k) counts[k] = (counts[k] or 0) + 1 end
    local function emit(event, d)
        local ref = d.registrationRef
        if event == '+' then assert(not active[ref]); active[ref] = true
        else assert(active[ref]); active[ref] = nil end
        print('DEV039',target,event,d.owner,d.kind,d.name,d.providerID,d.version.major..'.'..d.version.minor,ref,session)
    end
    core.Events:Register('BUSINESS_CONTRACT_REGISTERED',active,function(_,d) emit('+',d) end)
    core.Events:Register('BUSINESS_CONTRACT_UNREGISTERED',active,function(_,d) emit('-',d) end)
    local call = c.Call
    function c:Call(owner,d,method,request)
        if d and (d.name == 'boss.raid-evidence' or d.name == 'action.opportunities' or d.name == 'vault.items' or d.name == 'crafting.recipes') then
            count(d.name..':'..method)
        end
        return call(self,owner,d,method,request)
    end
    return counts
end
local all = {}
local function installed(env)
    local core = env.YiboCore
    local t = core._private and core._private.target
    all[#all+1] = attach(env,t and t.id or 'Fixture',#all+1)
end
local function contracts(path) return path:gsub('\\','/'):match('YiboCore/Runtime/Contracts.lua$') end
function loadfile(path)
    local chunk,err = load(path)
    if not chunk or not contracts(path) then return chunk,err end
    return function(...)
        local env = envOf(1)
        assign(chunk,env)(...)
        installed(env)
    end
end
function dofile(path)
    if not contracts(path) then return run(path) end
    run(path); installed(_G)
end
local path = table.remove(arg,1)
arg[0] = path
run(path)
for i,counts in ipairs(all) do
    for k,n in pairs(counts) do print('COUNT',i,k,n) end
end
