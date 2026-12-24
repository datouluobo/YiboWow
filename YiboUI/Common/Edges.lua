local _,ui=...
if not ui.target then return end

ui.edgeKeys={"CHAT","MAP","ACTIONS","STATS","QUEST","PARTY","RAID",
    "BUFF","DEBUFF","TARGET","FOCUS","BOSS","WARNING","ERRORS"}
-- Keep native frame dimensions, button spacing and parentage intact.
local presets={
    balanced={CHAT={"BOTTOMLEFT",28,46},MAP={"TOPRIGHT",-26,-24},ACTIONS={"BOTTOM",0,52},
        QUEST={"TOPRIGHT",-26,-220},PARTY={"TOPLEFT",28,-136},RAID={"TOPLEFT",24,-136}},
    focus={CHAT={"BOTTOMLEFT",22,32},MAP={"TOPLEFT",26,-24},ACTIONS={"BOTTOM",0,38},
        QUEST={"TOPRIGHT",-24,-144},PARTY={"TOPLEFT",24,-216},RAID={"TOPLEFT",18,-216}},
    immersive={CHAT={"BOTTOMLEFT",18,26},MAP={"TOPLEFT",18,-22},ACTIONS={"BOTTOM",0,24},
        QUEST={"TOPRIGHT",-18,-130},PARTY={"TOPLEFT",18,-206},RAID={"TOPLEFT",16,-206}},
    classic={CHAT={"BOTTOMLEFT",30,64},MAP={"TOPRIGHT",-20,-20},ACTIONS={"BOTTOM",0,8},
        QUEST={"TOPRIGHT",-32,-244},PARTY={"TOPLEFT",30,-222},RAID={"TOPLEFT",30,-222}},
}
local partyFrames={"CompactPartyFrame","PartyFrame","CompactRaidFrameContainer"}
local raidFrames={"CompactRaidFrameContainer"}
local groupManagers={"Cell","Grid2","VuhDo","HealBot","EllesmereUIRaidFrames","ShadowedUnitFrames"}
local units={"EllesmereUIUnitFrames","ShadowedUnitFrames","PitBull4","XPerl","ZPerl"}
local auras={"EllesmereUIUnitFrames","Bison"}
local managers={
    BUFF=auras,DEBUFF=auras,TARGET=units,FOCUS=units,BOSS=units,
    PLATE={"Plater","ThreatPlates","TidyPlates_ThreatPlates","EllesmereUINameplates","Kui_Nameplates","NeatPlates"},
    ERRORS={"ErrorMonster"},WARNING={},
    QUEST={"Questie","EllesmereUIQuestTracker","KalielsTracker","!KalielsTracker"},
    PARTY=groupManagers,RAID=groupManagers,
    CHAT={"EllesmereUIChat","Prat-3.0","Chatter"},
    MAP={"EllesmereUIMinimap","SexyMap","BasicMinimap"},
    ACTIONS={"EllesmereUIActionBars","Bartender4","Dominos"},
}
local function managed(key)
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not loaded then return true end
    if loaded("ElvUI") or loaded("NDui") then return true end
    for _,id in ipairs(managers[key]) do if loaded(id) then return true end end
end

local function accessible(frame)
    return frame and frame.GetNumPoints and not (frame.IsForbidden and frame:IsForbidden())
end

local function visibleSource(names)
    for _,id in ipairs(names) do
        local frame=_G[id]
        if accessible(frame) and frame:IsShown() then return frame end
    end
end

local function contains(parent,child)
    while child and child~=UIParent do
        if child==parent then return true end
        child=child:GetParent()
    end
    return false
end

function ui.plateAvailable()
    if managed("PLATE") then return false,"OTHER_OWNER" end
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit and UnitCanAttack) then return false,"NO_SOURCE" end
    return true
end

function ui.edgeSource(key)
    if ui.core.Client:IsInCombat() then return nil,"EDGE_COMBAT" end
    if key=="STATS" then
        for _,id in ipairs(ui.meterWindows) do
            local f=_G[id]
            if accessible(f) and f.CreateTexture then return f,id end
        end
        return nil,"NO_SOURCE"
    end
    if managed(key) then return nil,"OTHER_OWNER" end
    if (key=="PARTY" or key=="RAID") and not (IsInGroup and IsInRaid) then return nil,"NO_SOURCE" end
    local f
    if ui.combatFrames[key] then
        f=_G[ui.combatFrames[key]]
        if key=="BOSS" then
            local arena=ArenaEnemyFrames or ArenaEnemyMatchFrames
            if accessible(arena) and arena:IsShown() then return nil,"OTHER_OWNER" end
        end
    elseif key=="QUEST" then
        f=visibleSource(ui.trackerFrames)
    elseif key=="PARTY" then
        if not IsInGroup() or IsInRaid() then return nil,"NEED_PARTY" end
        f=visibleSource(partyFrames)
    elseif key=="RAID" then
        if not IsInRaid() then return nil,"NEED_RAID" end
        f=visibleSource(raidFrames)
    elseif key=="CHAT" then f=ChatFrame1
    elseif key=="MAP" then
        f=MinimapCluster
        if not accessible(Minimap) or not contains(f,Minimap) then return nil,"NO_SOURCE" end
    else
        if not accessible(ActionButton1) then return nil,"NO_SOURCE" end
        for _,bar in ipairs({"MainActionBar","MainMenuBar"}) do
            if accessible(_G[bar]) and contains(_G[bar],ActionButton1) then f=_G[bar];break end
        end
    end
    if not accessible(f) or f:GetNumPoints()==0 then return nil,"NO_SOURCE" end
    if f:GetParent()~=UIParent then return nil,"OTHER_OWNER" end
    -- Do not freeze the width or height of layouts that grow with the roster or quest count.
    if (ui.combatFrames[key] or key=="QUEST" or key=="PARTY" or key=="RAID") and f:GetNumPoints()~=1 then return nil,"OTHER_OWNER" end
    return f
end

function ui.edgePoint(key,preset,frame,edges)
    if ui.combatFrames[key] then return ui.combatPoint(key,preset,frame,edges) end
    local config=presets[preset or "focus"]
    local pos=config[key]
    if not pos then return end
    if key~="QUEST" and key~="PARTY" and key~="RAID" then return unpack(pos) end
    local point,x,y=unpack(pos)
    local map=ui.edgeSource("MAP")
    if map and map:IsShown() then
        local ratio=map:GetEffectiveScale()/UIParent:GetEffectiveScale()
        local side,top
        if edges and edges.MAP and not (ui.edges and ui.edges.yielded.MAP) then
            side,top=config.MAP[1],-config.MAP[3]
        else
            local mx,my=map:GetCenter()
            if mx and my then
                side=mx*ratio<UIParent:GetWidth()/2 and "TOPLEFT" or "TOPRIGHT"
                top=UIParent:GetHeight()-(my+map:GetHeight()/2)*ratio
            end
        end
        if side==point and top and top<100 then y=math.min(y,-top-map:GetHeight()*ratio-12) end
    end
    local ratio=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local w,h=frame:GetWidth()*ratio,frame:GetHeight()*ratio
    -- Keep the left-mounted HUD clear of member click targets.
    if point=="TOPLEFT" and preset=="immersive" then
        local layout=ui.layoutFor(preset)
        for _,id in ipairs({"life","power","classBar","castBar"}) do
            local _,cx,offset,width,height=ui.geometry(id,layout,preset)
            local cy=UIParent:GetHeight()/2+offset
            if -y+h>cy-height/2 and -y<cy+height/2 then
                x=math.max(x,cx+width/2+12)
            end
        end
    end
    if h-y+12>UIParent:GetHeight() or w+math.abs(x)+12>UIParent:GetWidth() then return nil end
    return point,x,y
end

local function points(frame)
    local result={}
    for i=1,frame:GetNumPoints() do result[i]={frame:GetPoint(i)} end
    return result
end

local function unchanged(item)
    local f=item.frame
    if f:GetNumPoints()~=#item.applied then return false end
    for i,p in ipairs(item.applied) do
        local a,b,c,x,y=f:GetPoint(i)
        if a~=p[1] or b~=p[2] or c~=p[3] or x~=p[4] or y~=p[5] then return false end
    end
    return true
end

local function position(state,key,frame,preset)
    local item=state.held[key]
    local point,x,y
    if frame then
        point,x,y=ui.edgePoint(key,preset,frame,ui.db.edges)
        if not point then frame=nil end
    end
    if item then
        if not accessible(item.frame) or not unchanged(item) then
            state.held[key]=nil
            state.yielded[key]=true
            return
        end
        if item.frame==frame and item.preset==preset and item.x==x and item.y==y and item.scale==UIParent:GetEffectiveScale()/frame:GetEffectiveScale() then return end
        if item.frame~=frame then
            item.frame:ClearAllPoints()
            for _,p in ipairs(item.original) do item.frame:SetPoint(unpack(p,1,5)) end
            state.held[key]=nil
            item=nil
        end
    end
    if not frame or state.yielded[key] then return end
    if not item then
        local cx,cy=frame:GetCenter()
        item={frame=frame,original=points(frame),cx=cx,cy=cy}
    end
    item.x,item.y=x,y
    local scale=UIParent:GetEffectiveScale()/frame:GetEffectiveScale()
    local w,h=frame:GetWidth(),frame:GetHeight()
    x,y=x*scale,y*scale
    frame:ClearAllPoints()
    if #item.original==1 then
        frame:SetPoint(point,UIParent,point,x,y)
    else
        -- Two anchors can supply the frame's dimensions; keep those without writing its size.
        if point=="TOPRIGHT" then x=x-w elseif point=="BOTTOM" then x=x-w/2 end
        if point=="TOPRIGHT" or point=="TOPLEFT" then y=y-h end
        frame:SetPoint("BOTTOMLEFT",UIParent,point,x,y)
        frame:SetPoint("TOPRIGHT",UIParent,point,x+w,y+h)
    end
    item.applied,item.preset,item.scale=points(frame),preset,scale
    state.held[key]=item
end

function ui.edgePreview(key,source,preset,selected,edges)
    local state=ui.edges
    local item=state and state.held[key]
    local held=item and item.frame==source and unchanged(item)
    if selected and not (state and state.yielded[key]) and (not item or held) then
        local point,x,y=ui.edgePoint(key,preset,source,edges)
        if point then return point,x,y end
    end
    local cx,cy=source:GetCenter()
    if held then cx,cy=item.cx,item.cy end
    if cx and cy then
        local ratio=source:GetEffectiveScale()/UIParent:GetEffectiveScale()
        return "CENTER",cx*ratio-UIParent:GetWidth()/2,cy*ratio-UIParent:GetHeight()/2
    end
end

local function meter(state,frame,preset)
    if state.meter and state.meter~=frame then
        for _,line in ipairs(state.lines[state.meter]) do line:Hide() end
    end
    state.meter=frame
    if not frame then return end
    local lines=state.lines[frame]
    if not lines then
        lines={}
        for i,edge in ipairs({"TOP","BOTTOM"}) do
            local line=frame:CreateTexture(nil,"OVERLAY")
            line:SetPoint(edge.."LEFT",frame,edge.."LEFT",0,0)
            line:SetPoint(edge.."RIGHT",frame,edge.."RIGHT",0,0)
            line:SetHeight(2)
            lines[i]=line
        end
        local bg=frame:CreateTexture(nil,"BACKGROUND",nil,-8)
        bg:SetAllPoints(frame)
        lines[3]=bg
        state.lines[frame]=lines
    end
    local colors=ui.presets[preset].colors
    for i,line in ipairs(lines) do
        if i==3 then
            line:SetColorTexture(colors.bg[1],colors.bg[2],colors.bg[3],.65)
        else
            line:SetColorTexture(unpack(i==1 and colors.accent or colors.line))
        end
        line:Show()
    end
end

local function sync(state,event)
    if ui.core.Client:IsInCombat() then
        state:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    state:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local preset=ui.db.preset or "focus"
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_FOCUS_CHANGED" or event=="INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        local key=event=="PLAYER_TARGET_CHANGED" and "TARGET" or event=="PLAYER_FOCUS_CHANGED" and "FOCUS" or "BOSS"
        local old=state.held[key]
        position(state,key,ui.edgeSource(key),preset)
        if key=="TARGET" and old~=state.held[key] then ui.targetIndicator(true) end
        return
    end
    if event=="QUEST_LOG_UPDATE" or event=="QUEST_WATCH_UPDATE" then
        if ui.db.edges.QUEST then position(state,"QUEST",ui.edgeSource("QUEST"),preset) end
        if ui.db.edges.BOSS then position(state,"BOSS",ui.edgeSource("BOSS"),preset) end
        return
    end
    -- Raid-style parties may use the same native container. Release the previous
    -- owner before the other key takes its snapshot, in either direction.
    if state.held.PARTY or state.held.RAID then
        local old=IsInRaid and IsInRaid() and "PARTY" or "RAID"
        if state.held[old] then
            local previous=state.held[old].frame
            position(state,old,nil,preset)
            if state.yielded[old] and previous==CompactRaidFrameContainer then
                state.yielded[old=="PARTY" and "RAID" or "PARTY"]=true
            end
        end
    end
    local oldTarget=state.held.TARGET
    for _,key in ipairs(ui.edgeKeys) do
        local selected=state.enabled and ui.db.edges and ui.db.edges[key]
        if not selected then state.yielded[key]=nil end
        local frame=selected and ui.edgeSource(key) or nil
        if key=="STATS" then meter(state,frame,preset)
        else position(state,key,frame,preset) end
    end
    if event and oldTarget~=state.held.TARGET then
        local active=not ui.store.disabled and not ui.store.paused and (ui.db.mode=="focus" or ui.db.mode=="mixed")
        ui.targetIndicator(active)
    end
    if not event or event=="ADDON_LOADED" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ENTERING_WORLD" then
        ui.markPlate(state.enabled and ui.db.edges.PLATE and ui.plateAvailable())
    end
end

function ui.manageEdges(enabled)
    local state=ui.edges
    local prefs=ui.db.edges
    enabled=enabled and prefs and next(prefs)~=nil
    if not state then
        if not enabled then return end
        state=CreateFrame("Frame")
        state.held,state.yielded,state.lines={},{},{}
        state:SetScript("OnEvent",sync)
        ui.edges=state
    end
    state:UnregisterAllEvents()
    state.enabled=enabled
    if not enabled or not prefs.PLATE then ui.markPlate(false) end
    if enabled then
        state:RegisterEvent("PLAYER_ENTERING_WORLD")
        state:RegisterEvent("ADDON_LOADED")
        state:RegisterEvent("UI_SCALE_CHANGED")
        if prefs.TARGET then state:RegisterEvent("PLAYER_TARGET_CHANGED") end
        if prefs.FOCUS then state:RegisterEvent("PLAYER_FOCUS_CHANGED") end
        if prefs.BOSS then state:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end
        if prefs.PARTY or prefs.RAID then state:RegisterEvent("GROUP_ROSTER_UPDATE") end
        if prefs.QUEST or prefs.BOSS then
            state:RegisterEvent("QUEST_LOG_UPDATE")
            state:RegisterEvent("QUEST_WATCH_UPDATE")
        end
    end
    sync(state)
end
