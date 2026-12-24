local _,ui=...
if not ui.target then return end

-- Keep the original click targets, cooldown animations and secure attributes.
local function surface(f,pad)
    local parts={}
    local function region(layer,a,b,x,y,x2,y2,w,h)
        local tex=f:CreateTexture(nil,layer,nil,layer=="BACKGROUND" and -8 or 1)
        tex:SetPoint(a,f,a,x,y)
        tex:SetPoint(b,f,b,x2,y2)
        if w then tex:SetWidth(w) end
        if h then tex:SetHeight(h) end
        parts[#parts+1]=tex
    end
    region("BACKGROUND","TOPLEFT","BOTTOMRIGHT",-pad,pad,pad,-pad)
    region("OVERLAY","TOPLEFT","TOPRIGHT",-pad,pad,pad,pad,nil,2)
    region("OVERLAY","BOTTOMLEFT","BOTTOMRIGHT",-pad,-pad,pad,-pad,nil,1)
    region("OVERLAY","TOPLEFT","BOTTOMLEFT",-pad,pad,-pad,-pad,1)
    region("OVERLAY","TOPRIGHT","BOTTOMRIGHT",pad,pad,pad,-pad,1)
    return parts
end

local function updateStrip(f)
    local _,_,home,world=GetNetStats()
    local list={}
    local api=C_Map
    local map=api and api.GetBestMapForUnit and api.GetBestMapForUnit("player")
    local pos=map and api.GetPlayerMapPosition and api.GetPlayerMapPosition(map,"player")
    if pos then
        local x,y=pos:GetXY()
        if ui.publicValue(x) and ui.publicValue(y) then list[#list+1]=string.format("%.1f, %.1f",100*x,100*y) end
    end
    if C_Container and C_Container.GetContainerNumFreeSlots and C_Container.GetContainerNumSlots then
        local free,size=0,0
        for i=0,NUM_BAG_SLOTS or 4 do
            free=free+(C_Container.GetContainerNumFreeSlots(i) or 0)
            size=size+(C_Container.GetContainerNumSlots(i) or 0)
        end
        if size>0 then list[#list+1]=ui.text("HUD_BAG",size-free,size) end
    end
    if GetInventoryItemDurability then
        local value,maximum=0,0
        for slot=1,18 do
            local current,total=GetInventoryItemDurability(slot)
            if current and total then value,maximum=value+current,maximum+total end
        end
        if maximum>0 then list[#list+1]=ui.text("HUD_ARMOR",value*100/maximum) end
    end
    if GetMoney then list[#list+1]=ui.text("HUD_MONEY",math.floor(GetMoney()/10000)) end
    list[#list+1]=ui.text("NETWORK",GetFramerate(),world or home or 0)
    f.text:SetText(table.concat(list,"    /    "))
end

local function strip(state,show,colors)
    local f=state.strip
    if not show or not (GetNetStats and GetFramerate and GetRealZoneText) then
        if f then f:Hide() end
        return
    end
    if not f then
        f=CreateFrame("Frame",nil,UIParent)
        f:EnableMouse(false)
        f:SetSize(math.min(620,UIParent:GetWidth()-30),23)
        f:SetPoint("BOTTOM",UIParent,"BOTTOM",0,6)
        local theme=ui.core.UITheme
        f.text=theme:CreateText(f,theme.Font.body,theme.Colors.text,"CENTER")
        f.text:SetPoint("CENTER",f,"CENTER",0,0)
        f:SetScript("OnUpdate",function(self,dt)
            self.delay=(self.delay or 0)+dt
            if self.delay>=2 then self.delay=0;updateStrip(self) end
        end)
        state.strip=f
    end
    f.text:SetTextColor(unpack(colors.accent))
    updateStrip(f)
    f:Show()
end

local function usable(f)
    return f and f.CreateTexture and not (f.IsForbidden and f:IsForbidden())
end

local function reshapeMap(state,map)
    local old=state.map
    if old and old~=map then
        if usable(old) and old:GetMaskTexture()==state.mask then old:SetMaskTexture(state.originalMask) end
        state.map=nil
    end
    if not map or state.map or not usable(map) or not (map.GetMaskTexture and map.SetMaskTexture) then return end
    local original=map:GetMaskTexture()
    if not original then return end
    state.originalMask=original
    map:SetMaskTexture("Interface\\Buttons\\WHITE8X8")
    state.map,state.mask=map,map:GetMaskTexture()
end

-- Only decorative regions are muted. Preserve their original value and respect later edits.
local function art(state,action,map)
    state.muted=state.muted or {}
    local wanted={}
    local function mute(tex)
        if not tex or not tex.GetAlpha or not tex.SetAlpha or (tex.IsForbidden and tex:IsForbidden()) then return end
        wanted[tex]=true
        if state.muted[tex] then return end
        local a=tex:GetAlpha()
        if (issecretvalue and issecretvalue(a)) or not a or a==0 then return end
        state.muted[tex]=a
        tex:SetAlpha(0)
    end
    if action then
        mute(action.EndCaps)
        mute(action.BorderArt)
        mute(action.BackgroundArt)
        mute(MainMenuBarLeftEndCap)
        mute(MainMenuBarRightEndCap)
        for n=1,4 do mute(_G["MainMenuBarTexture"..n]) end
        for n=1,12 do
            local btn=_G["ActionButton"..n]
            if btn and btn.GetNormalTexture then mute(btn:GetNormalTexture()) end
        end
    end
    if map and state.map then
        mute(MinimapBorder)
        mute(MinimapBorderTop)
        mute(MinimapCluster and MinimapCluster.BorderTop and MinimapCluster.BorderTop.Background)
    end
    for tex,a in pairs(state.muted) do
        if not wanted[tex] and not (tex.IsForbidden and tex:IsForbidden()) then
            local now=tex:GetAlpha()
            if not (issecretvalue and issecretvalue(now)) and now==0 then tex:SetAlpha(a) end
            state.muted[tex]=nil
        end
    end
end

local function unitBars(f,id)
    local content=f.PlayerFrameContent or f.TargetFrameContent
    local main=content and (content.PlayerFrameContentMain or content.TargetFrameContentMain)
    local health=main and main.HealthBarsContainer
    local power=main and main.ManaBarArea
    return f.healthbar or f.healthBar or (health and health.HealthBar) or _G[id.."FrameHealthBar"],
        f.manabar or f.manaBar or (power and power.ManaBar) or _G[id.."FrameManaBar"]
end

-- Flatten the fill, preserving native health, class, threat and power coloring.
local function material(state,active)
    state.materials=state.materials or {}
    for bar in pairs(active) do
        if not state.materials[bar] and bar.GetStatusBarTexture and bar.SetStatusBarTexture then
            local texture=bar:GetStatusBarTexture()
            local file=texture and texture.GetTexture and texture:GetTexture()
            if not (issecretvalue and issecretvalue(file)) and file and not (texture.GetAtlas and texture:GetAtlas()) then
                bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
                state.materials[bar]={original=file,applied=bar:GetStatusBarTexture():GetTexture()}
            end
        end
    end
    for bar,item in pairs(state.materials) do
        if not active[bar] and usable(bar) then
            local tex=bar:GetStatusBarTexture()
            local current=tex and tex:GetTexture()
            if not (issecretvalue and issecretvalue(current)) and current==item.applied then bar:SetStatusBarTexture(item.original) end
            state.materials[bar]=nil
        end
    end
end

function ui.skinEdges(state,preset)
    state.surfaces=state.surfaces or {}
    local colors=ui.presets[preset].colors
    local active={}
    local function paint(f,pad,opacity)
        if not usable(f) then return end
        active[f]=true
        local parts=state.surfaces[f] or surface(f,pad)
        state.surfaces[f]=parts
        for i,tex in ipairs(parts) do
            local c=i==1 and colors.bg or i==2 and colors.accent or colors.line
            tex:SetColorTexture(c[1],c[2],c[3],i==1 and opacity or .88)
            tex:Show()
        end
    end
    local prefs=ui.db.edges
    local full=state.enabled and prefs.complete
    local held=state.held
    strip(state,full and prefs.strip and held.ACTIONS and not ui.retained("DATA"),colors)
    reshapeMap(state,full and held.MAP and Minimap or nil)
    local bars={}
    art(state,full and held.ACTIONS and held.ACTIONS.frame,full and held.MAP)
    ui.docks(state,preset,full)
    if full then
        if held.ACTIONS then
            for n=1,12 do paint(_G["ActionButton"..n],1,.92) end
            if not state.actionLayout then paint(held.ACTIONS.frame,5,.85) end
            if state.strip and state.strip:IsShown() then paint(state.strip,1,.72) end
        end
        if held.MAP then paint(Minimap,4,.9) end
        for _,key in ipairs({"PLAYER","TARGET","FOCUS","PARTY","RAID","QUEST","BOSS"}) do
            if held[key] then paint(held[key].frame,4,key=="QUEST" and .73 or .8) end
        end
        for _,id in ipairs({"Player","Target","Focus"}) do
            if held[id:upper()] then
                local health,power=unitBars(held[id:upper()].frame,id)
                if usable(health) then paint(health,1,.88);bars[health]=true end
                if usable(power) then paint(power,1,.88);bars[power]=true end
            end
        end
    end
    ui.unitCards(state,preset,full)
    ui.dashboard(state,preset,full)
    material(state,bars)
    for f,parts in pairs(state.surfaces) do
        if not active[f] and usable(f) then
            for _,tex in ipairs(parts) do tex:Hide() end
        end
    end
end
