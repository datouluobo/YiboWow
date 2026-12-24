local _,ui=...
if not ui.target then return end

local function opacity(state,value)
    if state.power then state.power:SetAlpha(value) end
    if state.class then state.class:SetAlpha(value) end
end

local function over(bar)
    return bar and bar:IsShown() and bar:IsMouseOver()
end

local function update(state)
    local db=ui.db
    local base=1
    if not ui.core.Client:IsInCombat() then
        if db.travel~=false and (IsMounted() or UnitOnTaxi("player")) then
            base=.35
        elseif (db.restHide or (db.restHide==nil and db.preset=="immersive")) and IsResting() then
            base=0
        end
    end
    local hover=base<1 and db.hoverWake~=false
    if hover and (over(state.power) or over(state.class)) then state.leave=1.5 end
    local timed=state.leave>0 or state.action>0 or state.manual>0 or state.combat>0
    local value=(timed or state.casting) and 1 or base
    if state.value~=value then
        opacity(state,value)
        state.value=value
    end
    local ticking=hover or timed
    if ticking~=state.ticking then
        state.ticking=ticking
        state:SetScript("OnUpdate",ticking and state.tick or nil)
    end
end

local function tick(state,elapsed)
    state.elapsed=state.elapsed+elapsed
    if state.elapsed<.1 then return end
    for _,key in ipairs(state.timers) do
        state[key]=math.max(0,state[key]-state.elapsed)
    end
    state.elapsed=0
    update(state)
end

local function changed(state,event)
    if event=="PLAYER_ENTERING_WORLD" or event:find("^UNIT_SPELLCAST") then state.casting=not not ui.isCasting() end
    if event=="PLAYER_TARGET_CHANGED" and UnitExists("target") then state.action=3 end
    if event=="PLAYER_REGEN_ENABLED" then state.combat=2 end
    update(state)
end

function ui.reveal()
    ui.revealNative()
    local state=ui.scene
    if not state or not (state.power or state.class) then return end
    state.manual=10
    update(state)
end

function ui.scenes(enabled,showPower)
    ui.nativeScenes(enabled and ui.db.autoScene~=false)
    local state=ui.scene
    if state then
        state:UnregisterAllEvents()
        state:SetScript("OnUpdate",nil)
        state.ticking=false
        opacity(state,1)
        state.power,state.class=nil,nil
    end
    local db=ui.db
    if not enabled or db.autoScene==false then return end
    local power=showPower and ui.hud and ui.hud.power
    local class=db.classBar and ui.classRow
    if not power and not class then return end
    if not state then
        state=CreateFrame("Frame")
        state.tick=tick
        state.timers={"leave","action","manual","combat"}
        state:SetScript("OnEvent",changed)
        ui.scene=state
    end
    state.power,state.class=power,class
    state.elapsed,state.value=0,nil
    state.casting=not not ui.isCasting()
    for _,key in ipairs(state.timers) do state[key]=0 end
    for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_UPDATE_RESTING","PLAYER_MOUNT_DISPLAY_CHANGED",
        "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_TARGET_CHANGED","PLAYER_CONTROL_LOST","PLAYER_CONTROL_GAINED"}) do
        state:RegisterEvent(event)
    end
    for _,suffix in ipairs({"START","STOP","CHANNEL_START","CHANNEL_STOP","FAILED","INTERRUPTED"}) do
        state:RegisterUnitEvent("UNIT_SPELLCAST_"..suffix,"player")
    end
    update(state)
end
