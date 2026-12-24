local _,ui=...
if not ui.target then return end
local fields={"character","talent","spec","role","class","zone"}
local zones={none=true,party=true,raid=true,arena=true,pvp=true}
local roles={TANK=true,HEALER=true,DAMAGER=true}

function ui.validStore(s)
    if s.schema==1 then return true end
    if s.reviewed~=nil then
        if type(s.reviewed)~="table" then return false end
        for _,items in pairs(s.reviewed) do if type(items)~="table" then return false end end
    end
    if s.schema~=2 or type(s.profiles)~="table" or type(s.rules)~="table" or not s.profiles[s.default] then return false end
    for _,p in ipairs(s.profiles) do
        if type(p)~="table" or (p.preset and not ui.presets[p.preset]) or (p.themePreset and not ui.presets[p.themePreset]) or (p.mode and p.mode~="focus" and p.mode~="mixed" and p.mode~="theme" and p.mode~="off") then return false end
    end
    for _,r in ipairs(s.rules) do
        if type(r)~="table" or not s.profiles[r.id] or type(r.when)~="table" or not next(r.when) then return false end
    end
    return true
end

function ui.loadProfiles(saved)
    if not saved or saved.schema==1 then
        local first={}
        for k,v in pairs(saved or {}) do first[k]=v end
        saved={target=ui.target,schema=2,default=1,profiles={first},rules={},paused=first.paused,disabled=first.mode=="off"}
        first.target,first.schema,first.paused=nil,nil,nil
    end
    ui.store,ui.active,ui.db=saved,saved.default,saved.profiles[saved.default]
    for _,event in ipairs({"PLAYER_REGEN_ENABLED","ZONE_CHANGED_NEW_AREA","GROUP_ROSTER_UPDATE","PLAYER_ROLES_ASSIGNED"}) do
        ui.frame:RegisterEvent(event)
    end
    for _,event in ipairs(ui.talentEvents) do pcall(ui.frame.RegisterEvent,ui.frame,event) end
end

local function context()
    local _,class=UnitClass("player")
    local _,zone
    if IsInInstance then _,zone=IsInInstance() end
    local spec,talent,role,config=ui.talents()
    local assigned=UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
    if roles[assigned] then role=assigned end
    local function scoped(value)
        if class and type(value)=="number" and value>0 then return class.." #"..value end
    end
    local character=ui.core.Characters:GetCurrentID()
    local binding=scoped(talent)
    if type(config)=="number" and config>0 then
        binding=character and (character.."@"..config)
    end
    return {character=character,class=class,zone=zones[zone] and zone,
        role=roles[role] and role,spec=scoped(spec),talent=binding}
end

local function selectProfile(store)
    if #store.rules>0 then
        local now=context()
        for i,r in ipairs(store.rules) do
            local match=not r.disabled
            for key,value in pairs(r.when) do
                if not now[key] or now[key]~=value then match=false;break end
            end
            if match then return r.id,i end
        end
    end
    return store.default
end

function ui.resolve(initial)
    local id,hit=selectProfile(ui.store)
    local pending=id~=ui.active and ui.core.Client:IsInCombat()
    local changed=ui.hit~=hit or ui.pending~=pending or id~=ui.active
    ui.hit,ui.pending=hit,pending
    if not pending and id~=ui.active then
        ui.active,ui.db=id,ui.store.profiles[id]
        ui.apply()
    elseif initial then ui.apply() end
    if ui.refreshPanel and (changed or ui.editingProfiles) then ui.refreshPanel() end
end

local t=ui.text
function ui.profileStatus()
    local why=ui.hit and t("RULE")..ui.hit or t("DEFAULT")
    return t("PROFILE")..ui.active.." · "..why..(ui.pending and " · "..t("PENDING") or "")
end

local function describe(key,value)
    if key=="character" then
        local chars=ui.core.Characters
        local record=chars:Get(value)
        value=record and chars:DisplayName(record,{nameMode="short"}) or t("UNKNOWN")
    elseif key=="talent" and value:find("@") then
        value="#"..value:match("@(.+)$")
    elseif key=="role" or key=="zone" then value=t(value) end
    return t("F_"..key).." "..value
end

function ui.copyProfile(src)
    local out={}
    for k,v in pairs(src) do out[k]=type(v)=="table" and ui.copyProfile(v) or v end
    return out
end

local function rank(when)
    if next(when,(next(when))) then return 0 end
    for i,k in ipairs(fields) do if when[k] then return i end end
    return #fields+1
end

function ui.profilePanel(panel,width,y,label,button,redraw)
    local store,now=ui.store,context()
    local list,rules=store.profiles,store.rules
    local selected=panel.selected
    local function update()
        ui.resolve()
    end
    y=label(ui.profileStatus().." · "..t("DEFAULT").." #"..store.default,y)
    y=label(t("BIND_NOTE"),y)
    local w=(width-12)/3
    button("‹",0,y,w,function() panel.selected=(selected-2)%#list+1;redraw() end)
    button(t("PROFILE")..selected.." · "..t(ui.modeLabel(list[selected])),w+6,y,w,function() panel.selected=ui.active;redraw() end)
    button("›",2*w+12,y,w,function() panel.selected=selected%#list+1;redraw() end)
    y=y+36
    local half=(width-6)/2
    button(t("COPY"),0,y,half,function()
        list[#list+1]=ui.copyProfile(list[selected])
        panel.selected=#list
        redraw()
    end)
    button(t("SET_DEFAULT"),half+6,y,half,function() store.default=selected;update() end)
    y=y+40
    local conditions={}
    for i,k in ipairs(fields) do
        local value=now[k]
        if panel.filters[k]~=value then panel.filters[k]=nil end
        if panel.filters[k] then conditions[k]=value end
        local text=value and describe(k,value) or t("F_"..k).." · "..t("UNKNOWN")
        button((panel.filters[k] and "✓ " or "")..text,(i-1)%2*(half+6),y,half,function()
            if value then
                if panel.filters[k] then panel.filters[k]=nil else panel.filters[k]=value end
                redraw()
            end
        end)
        if i%2==0 then y=y+34 end
    end
    if next(conditions) then
        button(t("BIND").." #"..selected,0,y,width,function()
            local pos=#rules+1
            if not store.manual then
                for i,r in ipairs(rules) do if rank(conditions)<rank(r.when) then pos=i;break end end
            end
            table.insert(rules,pos,{id=selected,when=conditions})
            panel.filters={}
            update()
        end)
        y=y+36
    end
    for i,r in ipairs(rules) do
        local parts={}
        for _,k in ipairs(fields) do if r.when[k] then parts[#parts+1]=describe(k,r.when[k]) end end
        y=label((i==ui.hit and "• " or "")..i..". "..table.concat(parts," + ").." → "..t("PROFILE")..r.id,y)
        button(t(r.disabled and "ENABLE" or "DISABLE"),0,y,half,function() r.disabled=not r.disabled;update() end)
        if i>1 then button("↑",half+6,y,half,function()
            rules[i],rules[i-1]=rules[i-1],r
            store.manual=true
            update()
        end) end
        y=y+36
    end
    button(t("BACK"),0,y,width,function() panel.stage="current";redraw() end)
    return y+34
end
