local _,ui=...
if not ui.target then return end
local t=ui.text

local function label(f,x,y,width,align)
    local l=ui.hudLabel(f,align)
    l:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y)
    l:SetWidth(width)
    return l
end

local function button(f,text,width,x,y,fn)
    local b=ui.core.UITheme:CreateButton(f,width,text)
    b:SetPoint("TOPRIGHT",f,"TOPRIGHT",x,-y)
    b:SetScript("OnClick",fn)
    return b
end

local function paintSession(f)
    local ok,rows=pcall(ui.sessionRows,f.heal)
    if not ok then rows=nil end
    local first=rows and rows[1]
    f.empty:SetShown(not first)
    for i,bar in ipairs(f.rows) do
        local item=rows and rows[i]
        if item then
            bar:SetMinMaxValues(0,first.totalAmount)
            bar:SetValue(item.totalAmount)
            bar.who:SetText(item.name)
            if bar.amount.SetFormattedText then bar.amount:SetFormattedText("%d",item.totalAmount)
            else bar.amount:SetText(item.totalAmount) end
        end
        bar:SetShown(item~=nil)
    end
end

local function sessionPanel()
    local f=ui.hudPanel(UIParent)
    f:SetSize(290,178)
    f:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-22,28)
    f.title=label(f,12,12,166)
    f.title:SetText(t("HUD_STATS"))
    f.empty=label(f,8,85,274,"CENTER")
    f.empty:SetText(t("HUD_EMPTY"))
    f.switch=button(f,t("HUD_DAMAGE"),96,-6,5,function(self)
        f.heal=not f.heal
        self:SetText(t(f.heal and "HUD_HEAL" or "HUD_DAMAGE"))
        paintSession(f)
    end)
    f.rows={}
    for i,c in ipairs({{.64,.45,.17},{.26,.38,.68},{.1,.49,.41},{.49,.27,.55},{.58,.25,.19}}) do
        local bar=ui.horizontal(f,unpack(c))
        bar.trim:Hide()
        bar:SetPoint("TOPLEFT",f,"TOPLEFT",10,-42-(i-1)*26)
        bar:SetSize(270,22)
        bar.who=label(bar,5,3,148)
        bar.amount=label(bar,157,3,106,"RIGHT")
        f.rows[i]=bar
    end
    f:SetScript("OnUpdate",function(self,dt)
        self.timer=(self.timer or 0)+dt
        if self.timer>=.75 then self.timer=0;paintSession(self) end
    end)
    return f
end

function ui.canShowSession()
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    for _,id in ipairs(ui.externalMeters) do if loaded and loaded(id) then return false end end
    return ui.hasSession()
end

local function stats(state,show,preset)
    if show and ui.canShowSession() and not state.meter then
        local f=state.session or sessionPanel()
        state.session=f
        ui.tintPanel(f,preset)
        if ui.collectSession and not f.collecting then ui.collectSession(f,true);f.collecting=true end
        f:Show()
        paintSession(f)
    elseif state.session then
        local f=state.session
        if f.collecting then ui.collectSession(f,false);f.collecting=nil end
        f:Hide()
    end
end

-- Minimize only a plain watched-quest list. Preserve scenario, bonus and timed interactions.
local function reveal(f)
    if f.source and f.hidden then
        if not f.source:IsShown() then f.source:Show() end
        f.hidden=nil
    end
end

local function questRows(f)
    local list=f.list
    local c=ui.presets[f.preset].colors
    local size=f.count
    f.index=math.max(1,math.min(f.index,math.max(1,#list-size+1)))
    for i,line in ipairs(f.lines) do
        local item=list[i+f.index-1]
        if item and i<=size then
            line:SetText(item.text)
            line:SetTextColor(unpack(item.title and c.accent or item.done and {.42,.86,.58} or {.89,.91,.94}))
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT",f,"TOPLEFT",item.title and 12 or 26,-44-(i-1)*22)
            line:Show()
        else line:Hide() end
    end
    f.countLabel:SetText(f.index.." - "..math.min(#list,f.index+size-1).." / "..#list)
    f.countLabel:SetShown(#list>size)
    f.up:SetShown(f.index>1)
    f.down:SetShown(f.index+size<=#list)
    f:SetHeight(50+math.min(size,#list)*22+(#list>size and 32 or 0))
end

local function questPanel()
    local f=ui.hudPanel(UIParent)
    f:SetWidth(284)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f.title=label(f,12,11,142)
    f.title:SetText(t("HUD_WATCH"))
    f.lines={}
    for i=1,12 do f.lines[i]=label(f,12,44,248) end
    f.index=1
    f.countLabel=ui.hudLabel(f)
    f.countLabel:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",12,9)
    local function step(delta)
        f.index=f.index+delta
        questRows(f)
    end
    f.up=button(f,"<",48,0,0,function() step(-f.count) end)
    f.down=button(f,">",48,0,0,function() step(f.count) end)
    for i,b in ipairs({f.up,f.down}) do
        b:ClearAllPoints()
        b:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",i==1 and -62 or -8,4)
    end
    f:SetScript("OnMouseWheel",function(_,delta) step(-delta) end)
    f.toggle=button(f,t("HUD_MORE"),116,-6,5,function()
        if ui.core.Client:IsInCombat() then return end
        if f.hidden then
            reveal(f)
            f.original=true
            f:Hide()
            f.restore:Show()
        else
            f.original=nil
            f.restore:Hide()
            ui.manageEdges(true)
        end
    end)
    f.restore=ui.core.UITheme:CreateButton(UIParent,146,t("HUD_RETURN"))
    f.restore:SetScript("OnClick",f.toggle:GetScript("OnClick"))
    f.restore:Hide()
    return f
end

local function quests(state,full,preset)
    local held=state.held.QUEST
    local f=state.questPanel
    local source=full and held and held.frame
    local list
    local special=(GetNumQuestTimers and (GetNumQuestTimers() or 0)>0) or
        (C_Scenario and C_Scenario.IsInScenario and C_Scenario.IsInScenario())
    if source and not special and not (IsInInstance and IsInInstance()) then
        local ok,items=pcall(ui.watchRows)
        if ok and items and #items>0 then list=items end
    end
    if f and (f.source~=source or not list) then
        reveal(f);f:Hide();f.restore:Hide()
        f.source=nil
    end
    if not list then return end
    f=f or questPanel()
    state.questPanel=f
    f.source,f.preset,f.list=source,preset,list
    f.restore:ClearAllPoints()
    f.restore:SetPoint("BOTTOM",source,"TOP",0,3)
    if f.original then f.restore:Show();return end
    ui.tintPanel(f,preset)
    f.count=math.max(3,math.min(12,math.floor((UIParent:GetHeight()+held.y-320)/22)))
    f:ClearAllPoints()
    f:SetPoint(held.point,UIParent,held.point,held.x,held.y)
    questRows(f)
    if source:IsShown() then
        local ok=pcall(source.Hide,source)
        if not ok or source:IsShown() then f:Hide();return end
        f.hidden=true
    end
    f:Show()
end

local function mapClock(f)
    local hour,minute=GetGameTime()
    f.time:SetText(string.format("%02d:%02d",hour,minute))
    f.zone:SetText((GetMinimapZoneText()))
end

local function mapFooter(state,show,preset)
    local f=state.mapFooter
    if not (show and GetGameTime and GetMinimapZoneText) then if f then f:Hide() end;return end
    if not f then
        f=ui.hudPanel(Minimap)
        f:SetPoint("TOPLEFT",Minimap,"BOTTOMLEFT",-4,-3)
        f:SetPoint("TOPRIGHT",Minimap,"BOTTOMRIGHT",4,-3)
        f:SetHeight(25)
        f.zone=label(f,5,5,math.max(45,Minimap:GetWidth()-61))
        f.time=ui.hudLabel(f,"RIGHT")
        f.time:SetPoint("RIGHT",f,"RIGHT",-5,0)
        f:SetScript("OnUpdate",function(self,dt)
            self.timer=(self.timer or 0)+dt
            if self.timer>=2 then self.timer=0;mapClock(self) end
        end)
        state.mapFooter=f
    end
    ui.tintPanel(f,preset)
    mapClock(f)
    f:Show()
end

function ui.dashboard(state,preset,full)
    stats(state,full and ui.db.edges.STATS,preset)
    quests(state,full,preset)
    mapFooter(state,full and state.held.MAP,preset)
end
