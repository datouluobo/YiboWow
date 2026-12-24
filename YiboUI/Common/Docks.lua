local _,ui=...
if not ui.target then return end

local function available(f)
    return f and f.GetNumPoints and not (f.IsForbidden and f:IsForbidden())
end

-- Keep game-owned buttons and their press, drag, range, proc and cooldown behavior.
-- Reflow only a whole row. Never guess the current page from action numbers.
local function arrange(state,host,preset)
    local layout=state.actionLayout
    if layout then
        local intact=true
        for _,slot in ipairs(layout.slots) do
            local b=slot.button
            if not available(b) or b:GetNumPoints()~=1 or select(2,b:GetPoint(1))~=layout.frame then intact=false end
        end
        if intact and host==layout.host and preset==layout.preset and layout.width==UIParent:GetWidth() then return end
        for _,slot in ipairs(layout.slots) do
            local b=slot.button
            if available(b) and b:GetNumPoints()==1 and select(2,b:GetPoint(1))==layout.frame then
                b:ClearAllPoints()
                for _,point in ipairs(slot.points) do b:SetPoint(unpack(point,1,5)) end
                b:SetSize(slot.w,slot.h)
            end
        end
        layout.frame:Hide()
        state.actionLayout=nil
        if not intact then state.actionMoved=true end
    end
    if not host then state.actionMoved=nil;return end
    if state.actionMoved then return end
    local slots={}
    for i=1,12 do
        local b=_G["ActionButton"..i]
        if not available(b) or b:GetNumPoints()==0 then return end
        local p=b:GetParent()
        while p and p~=host and p~=UIParent do p=p:GetParent() end
        if p~=host then return end
        local points={}
        for n=1,b:GetNumPoints() do points[n]={b:GetPoint(n)} end
        slots[i]={button=b,points=points,w=b:GetWidth(),h=b:GetHeight()}
    end
    local dock=state.actionDock or ui.hudPanel(host)
    state.actionDock=dock
    local size=math.max(24,math.min(48,math.floor((UIParent:GetWidth()*.41-16)/12)-4))
    local ratio=UIParent:GetEffectiveScale()/dock:GetEffectiveScale()
    dock:SetSize(((size+4)*12+12)*ratio,(size+16)*ratio)
    dock:ClearAllPoints()
    dock:SetPoint("CENTER",host,"CENTER",0,0)
    ui.tintPanel(dock,preset)
    dock:SetFrameLevel(math.max(0,host:GetFrameLevel()-1))
    dock:Show()
    for i,slot in ipairs(slots) do
        local b=slot.button
        local scale=UIParent:GetEffectiveScale()/b:GetEffectiveScale()
        b:ClearAllPoints()
        b:SetSize(size*scale,size*scale)
        b:SetPoint("CENTER",dock,"CENTER",(i-6.5)*(size+4)*scale,0)
    end
    state.actionLayout={frame=dock,slots=slots,preset=preset,host=host,width=UIParent:GetWidth()}
end

local function ribbon(state,live,tab,chat,preset)
    local f=state.tabs[tab]
    if not f then
        f=ui.hudPanel(tab)
        f:SetAllPoints(tab)
        f:SetFrameLevel(tab:GetFrameLevel()+2)
        f.caption=ui.hudLabel(f,"CENTER")
        f.caption:SetPoint("LEFT",f,"LEFT",4,0)
        f.caption:SetPoint("RIGHT",f,"RIGHT",-4,0)
        state.tabs[tab]=f
    end
    ui.tintPanel(f,preset)
    f.caption:SetText((tab:GetText()))
    f.chat=chat
    live[tab]=true
    f:Show()
end

local function tickTabs(state)
    for tab,f in pairs(state.tabs) do
        if f:IsShown() then
            local c=ui.presets[state.tabPreset].colors
            local active=f.chat:IsShown()
            f.rule:SetShown(active)
            f.caption:SetText((tab:GetText()))
            f.caption:SetTextColor(unpack(active and c.accent or ui.core.UITheme.Colors.text))
        end
    end
end

-- Use the original transcript as the content viewport. This retains link handlers,
-- native scrollback, secure chat and user filters, including private channels.
local function chatDock(state,enabled,preset)
    local item=state.chatDock
    local frame=enabled and state.held.CHAT.frame
    if item and item.frame~=frame then
        if available(item.frame) and item.frame:GetWidth()==item.width and item.frame:GetHeight()==item.height then
            item.frame:SetSize(item.w,item.h)
        end
        item.panel:Hide()
        state.chatDock=nil
        item=nil
    end
    if not frame then return end
    if not item then
        local panel=state.chatBackdrop or ui.hudPanel(frame)
        state.chatBackdrop=panel
        panel:ClearAllPoints()
        panel:SetFrameLevel(math.max(0,frame:GetFrameLevel()-1))
        panel:SetPoint("TOPLEFT",frame,"TOPLEFT",-10,32)
        panel:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",10,-8)
        item={frame=frame,w=frame:GetWidth(),h=frame:GetHeight(),panel=panel}
        state.chatDock=item
    end
    if frame:GetNumPoints()==1 and (not item.width or frame:GetWidth()==item.width and frame:GetHeight()==item.height) then
        local scale=UIParent:GetEffectiveScale()/frame:GetEffectiveScale()
        frame:SetSize(math.max(224,math.min(440,UIParent:GetWidth()*.228))*scale,
            math.max(88,math.min(160,UIParent:GetHeight()*.145))*scale)
        item.width,item.height=frame:GetWidth(),frame:GetHeight()
    end
    ui.tintPanel(item.panel,preset)
    local c=ui.presets[preset].colors.bg
    item.panel.bg:SetColorTexture(c[1],c[2],c[3],preset=="immersive" and .68 or .87)
    item.panel:Show()
end

local function chatTabs(state,enabled,preset)
    local live={}
    state.tabs=state.tabs or {}
    state.tabPreset=preset
    if enabled then
        for i=1,NUM_CHAT_WINDOWS or 10 do
            local f,tab=_G["ChatFrame"..i],_G["ChatFrame"..i.."Tab"]
            if available(f) and available(tab) and tab.GetText and (i==1 or f.isDocked) then
                ribbon(state,live,tab,f,preset)
            end
        end
    end
    for tab,f in pairs(state.tabs) do if not live[tab] then f:Hide() end end
    if next(live) then
        tickTabs(state)
        if not state.tabWatcher then state.tabWatcher=CreateFrame("Frame") end
        state.tabWatcher:SetScript("OnUpdate",function(self,dt)
            self.wait=(self.wait or 0)+dt
            if self.wait>.35 then self.wait=0;tickTabs(state) end
        end)
    elseif state.tabWatcher then state.tabWatcher:SetScript("OnUpdate",nil) end
end

-- The aura icon, cancellation click and countdown stay on the same button.
local function auraSlots(state,live,host,preset,harmful)
    local function visit(f,depth)
        if not available(f) then return end
        local icon=f.Icon or f.icon
        if icon and type(icon)=="table" and icon.GetTexture and f:GetWidth()>=12 then
            local slot=state.auras[f]
            if not slot then
                slot=ui.hudPanel(f)
                slot:SetPoint("TOPLEFT",icon,"TOPLEFT",-2,2)
                slot:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",2,-2)
                slot:SetFrameLevel(math.max(0,f:GetFrameLevel()-1))
                state.auras[f]=slot
            end
            live[f]=true
            ui.tintPanel(slot,preset)
            if harmful then slot.rule:SetColorTexture(.95,.27,.16,1) end
            slot:Show()
        elseif depth<2 and f.GetChildren then
            for _,child in ipairs({f:GetChildren()}) do visit(child,depth+1) end
        end
    end
    visit(host,0)
end

function ui.docks(state,preset,full)
    local held=state.held
    arrange(state,full and held.ACTIONS and held.ACTIONS.frame or nil,preset)
    chatDock(state,full and held.CHAT,preset)
    chatTabs(state,full and held.CHAT,preset)
    ui.refreshAuras(state,preset,full)
end

function ui.refreshAuras(state,preset,full)
    local held=state.held
    state.auras=state.auras or {}
    local live={}
    if full then
        for _,key in ipairs({"BUFF","DEBUFF"}) do
            if held[key] then auraSlots(state,live,held[key].frame,preset,key=="DEBUFF") end
        end
    end
    for b,f in pairs(state.auras) do if not live[b] then f:Hide() end end
end
