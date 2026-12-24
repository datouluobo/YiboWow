local _,ui=...
if not ui.target then return end

ui.combatFrames={
    BUFF="BuffFrame",DEBUFF="DebuffFrame",TARGET="TargetFrame",FOCUS="FocusFrame",
    BOSS="BossTargetFrameContainer",ERRORS="UIErrorsFrame",WARNING="RaidWarningFrame",
}
local layouts={
    balanced={units=148,top=26,auras=22,boss=248,warn=152},
    focus={units=138,top=16,auras=16,boss=194,warn=136},
    immersive={units=160,top=12,auras=12,boss=172,warn=126},
    classic={units=144,top=38,auras=28,boss=266,warn=168},
}

local function dimensions(frame)
    local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    return frame:GetWidth()*scale,frame:GetHeight()*scale
end

function ui.combatPoint(key,preset,frame,edges)
    local config=layouts[preset or "focus"]
    local width,height=dimensions(frame)
    local screen=UIParent:GetWidth()
    local anchor,x,y="TOP",0,config.top
    if key=="TARGET" or key=="FOCUS" then
        x=math.max(config.units,width/2+10)*(key=="TARGET" and -1 or 1)
        if edges and edges.complete then
            if key=="TARGET" then x=0
            else
                x=math.max(240,width/2+110)
                y=y+94
            end
        end
        if key=="FOCUS" and not (edges and edges.TARGET and ui.edgeSource("TARGET")) then
            local bar=ui.position("targetBar",ui.layoutFor(preset),preset)
            if preset~="classic" then x=math.max(x,(bar.size+width)/2+12) end
        end
    elseif key=="BUFF" or key=="DEBUFF" then
        anchor,x,y="TOPRIGHT",-config.auras,config.auras
        if edges and edges.complete and (preset=="focus" or preset=="immersive") then
            local group=ui.edgeSource("RAID") or ui.edgeSource("PARTY")
            if group then x=x-dimensions(group)-18 end
        end
        local map=ui.edgeSource("MAP")
        if map and map:IsShown() then
            local side=edges and edges.MAP and ui.edgePoint("MAP",preset)
            if not side then
                local mx=map:GetCenter()
                if mx and mx*map:GetEffectiveScale()/UIParent:GetEffectiveScale()>screen/2 then side="TOPRIGHT" end
            end
            if side=="TOPRIGHT" then x=x-dimensions(map)-18 end
        end
        if width-x>screen/2-280 then y=y+110 end
        if key=="DEBUFF" then
            local buffs=ui.edgeSource("BUFF")
            if buffs and edges and edges.BUFF then
                local _,_,by=ui.combatPoint("BUFF",preset,buffs,edges)
                if by then y=math.max(y,-by+select(2,dimensions(buffs))+10) end
            else
                y=y+math.max(66,buffs and select(2,dimensions(buffs)) or 0)+10
            end
        end
    elseif key=="BOSS" then
        -- Reserve a separate inner column instead of covering quest buttons or timers.
        anchor,x,y="TOPRIGHT",-config.auras,config.boss
        local tracker=ui.edgeSource("QUEST")
        if tracker then x=x-math.max(36,dimensions(tracker)+32) end
        if width-x>screen/2-75 then return nil end
    else
        y=config.warn
        if key=="ERRORS" then
            local warning=ui.edgeSource("WARNING")
            y=y+math.max(42,warning and select(2,dimensions(warning)) or 0)+10
        end
    end
    local extent=anchor=="TOP" and width/2 or width
    if extent+math.abs(x)>(anchor=="TOP" and screen/2 or screen) or y+height>UIParent:GetHeight()-10 then return nil end
    return anchor,x,-y
end

local function targetPlate()
    if not UnitExists("target") then return end
    local hostile=UnitCanAttack("player","target")
    if (issecretvalue and issecretvalue(hostile)) or not hostile then return end
    local plate=C_NamePlate.GetNamePlateForUnit("target")
    if issecretvalue and issecretvalue(plate) then return end
    if plate and not (plate.IsForbidden and plate:IsForbidden()) and plate:IsShown() then return plate end
end

local function updateMarker(marker,event,unit)
    if event=="NAME_PLATE_UNIT_REMOVED" and unit then
        local removed=C_NamePlate.GetNamePlateForUnit(unit)
        if not (issecretvalue and issecretvalue(removed)) and removed and removed~=marker.current then return end
    end
    marker.current=nil
    marker:Hide()
    marker:ClearAllPoints()
    marker:SetScript("OnUpdate",nil)
    if event=="NAME_PLATE_UNIT_REMOVED" then
        -- The client can still return the old token during the removal callback.
        for _,line in ipairs(marker.lines) do line:Hide() end
        marker:SetPoint("CENTER",UIParent,"CENTER")
        marker:Show()
        marker:SetScript("OnUpdate",updateMarker)
        return
    end
    local plate=targetPlate()
    if not plate then return end
    marker.current=plate
    for _,line in ipairs(marker.lines) do line:Show() end
    marker:SetPoint("TOPLEFT",plate,"TOPLEFT",-4,0)
    marker:SetPoint("BOTTOMRIGHT",plate,"BOTTOMRIGHT",4,0)
    marker:Show()
end

function ui.markPlate(enabled)
    local marker=ui.plateMarker
    if marker then
        marker.current=nil
        marker:UnregisterAllEvents()
        marker:SetScript("OnUpdate",nil)
        marker:Hide()
        marker:ClearAllPoints()
    end
    if not enabled then return end
    if not marker then
        marker=CreateFrame("Frame",nil,UIParent)
        marker:EnableMouse(false)
        marker.lines={}
        for _,side in ipairs({"LEFT","RIGHT"}) do
            local line=marker:CreateTexture(nil,"ARTWORK")
            line:SetPoint(side,marker,side,0,0)
            line:SetSize(3,14)
            marker.lines[#marker.lines+1]=line
        end
        marker:SetScript("OnEvent",updateMarker)
        ui.plateMarker=marker
    end
    local colors=ui.presets[ui.db.preset or "focus"].colors
    for _,line in ipairs(marker.lines) do line:SetColorTexture(unpack(colors.accent)) end
    for _,event in ipairs({"PLAYER_TARGET_CHANGED","PLAYER_ENTERING_WORLD","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED"}) do marker:RegisterEvent(event) end
    marker:RegisterUnitEvent("UNIT_FACTION","target")
    updateMarker(marker)
end
