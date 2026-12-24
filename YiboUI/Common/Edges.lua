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
    PLAYER=units,BUFF=auras,DEBUFF=auras,TARGET=units,FOCUS=units,BOSS=units,
    PLATE={"Plater","ThreatPlates","TidyPlates_ThreatPlates","EllesmereUINameplates","Kui_Nameplates","NeatPlates"},
    ERRORS={"ErrorMonster"},WARNING={},
    QUEST={"Questie","EllesmereUIQuestTracker","KalielsTracker","!KalielsTracker"},
    PARTY=groupManagers,RAID=groupManagers,
    CHAT={"EllesmereUIChat","Prat-3.0","Chatter"},
    MAP={"EllesmereUIMinimap","SexyMap","BasicMinimap"},
    ACTIONS={"EllesmereUIActionBars","Bartender4","Dominos"},
}
local extraOwners={
    RESOURCE="EllesmereUIResourceBars",DATA="EllesmereUIDataBars",
    COOLDOWN="EllesmereUICooldownManager",SKIN="EllesmereUIBlizzardSkin",
}
function ui.retained(key)
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return ui.db.edges and ui.db.edges.complete and loaded and loaded(extraOwners[key])
end
local suites={"ElvUI","NDui"}
local function ownerList(key)
    local ids={}
    if managers[key] then
        for _,id in ipairs(suites) do ids[#ids+1]=id end
        for _,id in ipairs(managers[key]) do ids[#ids+1]=id end
    end
    return ids
end

local managerIDs={}
for key in pairs(managers) do managerIDs[key]=ownerList(key) end
local function owners(key) return managerIDs[key] or {} end

function ui.conflicts()
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    local rows,index={},{}
    local function add(id,key)
        if not loaded or not loaded(id) then return end
        if not index[id] then
            index[id]={id=id,keys={}}
            rows[#rows+1]=index[id]
        end
        table.insert(index[id].keys,key)
    end
    for _,key in ipairs(ui.edgeKeys) do
        for _,id in ipairs(owners(key)) do add(id,key) end
    end
    for _,id in ipairs(owners("PLATE")) do add(id,"PLATE") end
    for _,key in ipairs({"RESOURCE","DATA","COOLDOWN","SKIN"}) do add(extraOwners[key],key) end
    if ui.hasSession() then
        for _,id in ipairs(ui.externalMeters) do add(id,"METER") end
    end
    return rows
end

local function managed(key)
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not loaded then return true end
    for _,id in ipairs(owners(key)) do if loaded(id) then return true end end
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

local function windows()
    local result={}
    for _,id in ipairs(ui.meterWindows) do
        local prefix=id:sub(1,-2)
        for n=1,32 do
            local frame=_G[prefix..n]
            if accessible(frame) and frame.CreateTexture then
                result[#result+1]={frame=frame,id=id}
            end
        end
    end
    return result
end

function ui.edgeSource(key)
    if ui.core.Client:IsInCombat() then return nil,"EDGE_COMBAT" end
    if key=="STATS" then
        local first=windows()[1]
        if first then return first.frame,first.id end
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
        local q=ui.edges and ui.edges.questPanel
        f=q and q.hidden and q.source or visibleSource(ui.trackerFrames)
    elseif key=="PARTY" then
        if not IsInGroup() or IsInRaid() then return nil,"NEED_PARTY" end
        f=visibleSource(partyFrames)
    elseif key=="RAID" then
        if not IsInRaid() then return nil,"NEED_RAID" end
        f=visibleSource(raidFrames)
    elseif key=="PLAYER" then f=PlayerFrame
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
    if key=="PLAYER" then
        if preset=="classic" then
            local group=ui.edgeSource("PARTY") or ui.edgeSource("RAID")
            local y=group and group:GetHeight()*group:GetEffectiveScale()/UIParent:GetEffectiveScale()+46 or 20
            if y+frame:GetHeight()<UIParent:GetHeight()*.338-38 then return "TOPLEFT",24,-y end
        end
        local bottom=math.max(222,ChatFrame1 and ChatFrame1:GetHeight()+85 or 222)
        if preset=="focus" or preset=="immersive" then
            return "BOTTOMRIGHT",-24,math.max(222,bottom)
        end
        return "BOTTOMLEFT",24,bottom
    end
    local pos=config[key]
    if edges and edges.complete then
        local left=preset=="focus" or preset=="immersive"
        if key=="PARTY" or key=="RAID" then
            pos={left and "TOPRIGHT" or "TOPLEFT",left and -24 or 24,-36}
        elseif key=="QUEST" then
            pos={left and "TOPLEFT" or "TOPRIGHT",left and 24 or -24,-200}
        elseif key=="ACTIONS" then
            pos={"BOTTOM",0,math.max(38,UIParent:GetHeight()*.067)}
        end
    end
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
        if side==point and top and top<100 then y=math.min(y,-top-map:GetHeight()*ratio-(edges and edges.complete and 38 or 12)) end
    end
    local ratio=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local w,h=frame:GetWidth()*ratio,frame:GetHeight()*ratio
    if key=="QUEST" and edges and edges.complete and not (IsInInstance and IsInInstance()) then
        local ok,list=pcall(ui.watchRows)
        if ok and list and #list>0 then h=math.min(346,50+#list*22) end
    end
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
        if item.frame==frame and item.preset==preset and item.point==point and item.x==x and item.y==y and item.scale==UIParent:GetEffectiveScale()/frame:GetEffectiveScale() then return end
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
    item.point,item.x,item.y=point,x,y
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

local function meters(state,enabled,preset)
    local active={}
    state.meter=nil
    if enabled then
        for _,item in ipairs(windows()) do
            state.meter=state.meter or item.frame
            active[item.frame]=true
            meter(state,item.frame,preset)
        end
    end
    for frame,lines in pairs(state.lines) do
        if not active[frame] and accessible(frame) then
            for _,line in ipairs(lines) do line:Hide() end
        end
    end
end

local function sync(state,event)
    if ui.core.Client:IsInCombat() then
        if event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" then state.resizePending=true end
        state:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    state:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local preset=ui.db.preset or "focus"
    local resized=event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" or state.resizePending
    state.resizePending=nil
    if resized and ui.db.edges and ui.db.edges.complete then
        ui.apply()
        return
    end
    if event=="UNIT_AURA" then
        ui.refreshAuras(state,preset,state.enabled and ui.db.edges.complete)
        return
    end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_FOCUS_CHANGED" or event=="INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        local key=event=="PLAYER_TARGET_CHANGED" and "TARGET" or event=="PLAYER_FOCUS_CHANGED" and "FOCUS" or "BOSS"
        local old=state.held[key]
        position(state,key,ui.edgeSource(key),preset)
        ui.skinEdges(state,preset)
        if key=="TARGET" and old~=state.held[key] then ui.targetIndicator(true) end
        return
    end
    if event=="QUEST_LOG_UPDATE" or event=="QUEST_WATCH_UPDATE" then
        if ui.db.edges.QUEST then position(state,"QUEST",ui.edgeSource("QUEST"),preset) end
        if ui.db.edges.BOSS then position(state,"BOSS",ui.edgeSource("BOSS"),preset) end
        ui.skinEdges(state,preset)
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
    local player=state.enabled and ui.db.edges.complete and ui.db.edges.TARGET
    if not player then state.yielded.PLAYER=nil end
    position(state,"PLAYER",player and ui.edgeSource("PLAYER"),preset)
    local oldTarget=state.held.TARGET
    for _,key in ipairs(ui.edgeKeys) do
        local selected=state.enabled and ui.db.edges and ui.db.edges[key]
        if not selected then state.yielded[key]=nil end
        if key=="STATS" then meters(state,selected,preset)
        else position(state,key,selected and ui.edgeSource(key) or nil,preset) end
    end
    ui.skinEdges(state,preset)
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
    state:SetScript("OnUpdate",enabled and prefs.STATS and function(self,elapsed)
        self.timer=(self.timer or 0)+elapsed
        if self.timer<2 or ui.core.Client:IsInCombat() then return end
        self.timer=0
        meters(self,true,ui.db.preset or "focus")
    end or nil)
    if not enabled or not prefs.PLATE then ui.markPlate(false) end
    if enabled then
        state:RegisterEvent("PLAYER_ENTERING_WORLD")
        state:RegisterEvent("ADDON_LOADED")
        state:RegisterEvent("UI_SCALE_CHANGED")
        if prefs.complete then state:RegisterEvent("DISPLAY_SIZE_CHANGED") end
        if prefs.complete and (prefs.BUFF or prefs.DEBUFF) then state:RegisterUnitEvent("UNIT_AURA","player") end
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
