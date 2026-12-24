local name,ui=...
if not ui.target then return end
local ids={"life","power","targetBar","castBar","classBar"}

local function text(parent,key,anchor,x,y)
    local theme=ui.core.UITheme
    local label=theme:CreateText(parent,theme.Font.body,theme.Colors.text,"CENTER")
    label:SetPoint(anchor,parent,anchor,x,y)
    label:SetText(ui.text(key))
    return label
end

local function backdrop(parent)
    local tex=parent:CreateTexture(nil,"BACKGROUND")
    tex:SetAllPoints(parent)
    tex:SetTexture("Interface\\AddOns\\"..name.."\\Media\\Court.tga")
    local ratio=parent:GetWidth()/parent:GetHeight()
    local u,v=math.min(1,ratio*9/16)/2,math.min(1,16/9/ratio)/2
    tex:SetTexCoord(.5-u,.5+u,.5-v,.5+v)
end

local function create(parent,full,arc)
    local view=CreateFrame("Frame",nil,parent)
    view:EnableMouse(false)
    if full then
        view:SetAllPoints(parent)
    else
        view:SetSize(384,216)
    end
    backdrop(view)
    view:Hide()
    if arc then
        view.life=ui.arcTrack(view,"Left",112,-62,0,{.10,.87,.62})
        view.power=ui.arcTrack(view,"Right",112,62,0,{1,.7,.18})
    else
        view.life=ui.horizontal(view,.1,.68,.48)
        view.power=ui.horizontal(view,.22,.55,.92)
    end
    view.targetBar=ui.horizontal(view,.18,.44,.52)
    view.castBar=ui.horizontal(view,.09,.49,.54)
    view.classBar=ui.samplePower(view)
    for id,value in pairs({life=68,power=42,targetBar=82,castBar=65}) do
        local bar=view[id]
        bar:SetMinMaxValues(0,100)
        bar:SetValue(value)
        if full and bar.label then bar.label:SetText(ui.text("DEMO_"..id)) end
    end
    view.edges={}
    for _,key in ipairs(ui.edgeKeys) do
        local frame=CreateFrame("Frame",nil,view)
        local fill=frame:CreateTexture(nil,"BACKGROUND")
        fill:SetAllPoints(frame)
        fill:SetColorTexture(.02,.04,.06,.78)
        local trim=frame:CreateTexture(nil,"ARTWORK")
        trim:SetPoint("TOPLEFT",frame,"TOPLEFT",0,0)
        trim:SetPoint("TOPRIGHT",frame,"TOPRIGHT",0,0)
        trim:SetHeight(2)
        frame.trim,frame.fill=trim,fill
        if full then text(frame,"DEMO_"..key,"CENTER",0,0) end
        view.edges[key]=frame
    end
    view.plate={}
    for i=1,2 do
        local mark=view:CreateTexture(nil,"ARTWORK")
        mark:SetPoint("CENTER",view,"CENTER",(i==1 and -1 or 1)*(full and 64 or 18),full and 94 or 26)
        mark:SetSize(full and 3 or 2,full and 14 or 6)
        view.plate[i]=mark
    end
    local chip=CreateFrame("Frame",nil,view)
    chip:SetPoint("CENTER",view,"CENTER",0,0)
    chip:SetSize(full and 310 or 172,full and 112 or 54)
    chip.fill=chip:CreateTexture(nil,"BACKGROUND")
    chip.fill:SetAllPoints(chip)
    chip.label=text(chip,"TITLE","CENTER",0,0)
    view.chip=chip
    return view
end

-- Show the intended regions even while another addon hides the original frames.
local function composition(v,panel,full)
    local p=ui.presets[panel.key].colors
    local sx,sy=full and UIParent:GetWidth()/1280 or v:GetWidth()/1280,full and UIParent:GetHeight()/720 or v:GetHeight()/720
    local left=panel.key=="immersive" or panel.key=="focus"
    local function card(key,anchor,x,y,w,h,count,horizontal)
        local f=v.edges[key]
        f:ClearAllPoints()
        f:SetPoint(anchor,v,anchor,x*sx,y*sy)
        f:SetSize(w*sx,h*sy)
        f.fill:SetColorTexture(p.bg[1],p.bg[2],p.bg[3],.84)
        f.trim:SetColorTexture(unpack(p.accent))
        f.trim:Show()
        f:Show()
        f.rows=f.rows or {}
        local gap=horizontal and (w-16)/count or (h-18)/count
        for n=1,count do
            local r=f.rows[n] or f:CreateTexture(nil,"ARTWORK")
            f.rows[n]=r
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT",f,"TOPLEFT",(8+(horizontal and (n-1)*gap or 0))*sx,-(horizontal and 7 or 12+(n-1)*gap)*sy)
            r:SetSize((horizontal and gap-4 or (w-16)*(1-n*.085))*sx,(horizontal and h-14 or gap*.53)*sy)
            local c=n%2==0 and p.line or p.accent
            r:SetColorTexture(c[1],c[2],c[3],full and .28 or .65)
            r:Show()
        end
    end
    for _,f in pairs(v.edges) do f:Hide() end
    card("MAP",left and "TOPLEFT" or "TOPRIGHT",left and 22 or -22,-20,146,146,1,false)
    card("PARTY",left and "TOPRIGHT" or "TOPLEFT",left and -22 or 22,-20,230,160,5,false)
    card("QUEST",left and "TOPLEFT" or "TOPRIGHT",left and 22 or -22,-200,222,148,4,false)
    card("CHAT","BOTTOMLEFT",24,34,280,120,4,false)
    card("STATS","BOTTOMRIGHT",-24,34,242,144,3,false)
    card("ACTIONS","BOTTOM",0,54,490,46,12,true)
    card("FOCUS","TOP",232,-108,148,58,1,false)
end

function ui.gallery(host,parent,panel,full,width)
    local arc=ui.isArc(panel.key)
    local cache=arc and "roundView" or "flatView"
    if host.preview then host.preview:Hide() end
    local v=host[cache]
    if not v then
        local ok,result=pcall(create,parent,full,arc)
        if not ok then return nil end
        v=result
        host[cache]=v
    end
    host.preview=v
    local scale=1
    if not full then
        scale=width/1280
        v:SetSize(width,720*scale)
    end
    panel.referenceHeight=full and UIParent:GetHeight() or 720
    panel.referenceWidth=full and UIParent:GetWidth() or 1280
    local complete=panel.edges.complete and panel.draft=="focus"
    local layout=complete and {} or ui.layoutFor(panel.key)
    local p=ui.presets[panel.key]
    for _,id in ipairs(ids) do
        local bar=v[id]
        local anchor,x,y,w,h=ui.geometry(id,layout,panel.key,panel)
        bar:ClearAllPoints()
        bar:SetPoint("CENTER",v,anchor,x*scale,-y*scale)
        bar:SetSize(w*scale,math.max(3,h*scale))
        if id=="classBar" then
            for i,cell in ipairs(bar.cells) do
                cell:ClearAllPoints()
                cell:SetPoint("CENTER",bar,"CENTER",(i-3)*w*scale/5,0)
                ui.shapePower(cell,complete and panel.key or nil,math.max(1,(w/5-3)*scale),math.max(3,h*scale))
            end
        end
        if id=="power" and not arc then
            if complete then bar:SetStatusBarColor(.83,.55,.15,.95)
            else bar:SetStatusBarColor(.22,.55,.92,.92) end
        end
        if bar.trim then bar.trim:SetColorTexture(unpack(p.colors.accent)) end
        bar:SetShown(panel.draft~="theme" and (panel[id] or (panel.draft=="focus" and (id=="life" or id=="power"))))
    end
    local layoutMode=panel.draft=="focus" or panel.draft=="mixed"
    local mark=layoutMode and panel.edges.PLATE and ui.plateAvailable()
    for _,line in ipairs(v.plate) do
        line:SetColorTexture(unpack(p.colors.accent))
        line:SetShown(mark==true)
    end
    for _,id in ipairs(ui.edgeKeys) do
        local sample=v.edges[id]
        sample:Hide()
        if sample.rows then for _,r in ipairs(sample.rows) do r:Hide() end end
        sample.fill:SetColorTexture(.02,.04,.06,.78)
        local source=ui.edgeSource(id)
        if not complete and source and source:IsShown() and not ui.core.Client:IsInCombat() then
            local ratio=source:GetEffectiveScale()/UIParent:GetEffectiveScale()
            local selected=panel.edges[id] and layoutMode
            local anchor,x,y=ui.edgePreview(id,source,panel.key,selected,panel.edges)
            if anchor then
                if id=="TARGET" and selected and anchor=="TOP" then v.targetBar:Hide() end
                local sx=full and 1 or width/UIParent:GetWidth()
                local sy=full and 1 or v:GetHeight()/UIParent:GetHeight()
                sample:ClearAllPoints()
                sample:SetPoint(anchor,v,anchor,x*sx,y*sy)
                sample:SetSize(math.max(1,source:GetWidth()*ratio*sx),math.max(1,source:GetHeight()*ratio*sy))
                sample.trim:SetColorTexture(unpack(p.colors.accent))
                sample.trim:SetShown(selected==true)
                sample:Show()
            end
        end
    end
    if complete then composition(v,panel,full) end
    v.chip.fill:SetColorTexture(unpack(p.colors.chrome))
    v.chip.label:SetTextColor(unpack(p.colors.accent))
    v.chip.label:SetText(ui.text(p.palette).."  ·  Yibo")
    v.chip:SetShown(panel.draft=="theme")
    v:Show()
    return v
end

function ui.fullPreview(panel,redraw)
    if ui.core.Client:IsInCombat() then ui.core:Print(ui.text("WAIT_COMBAT"));return end
    local screen=ui.screen
    local theme=ui.core.UITheme
    if not screen then
        screen=CreateFrame("Frame",nil,UIParent)
        screen:SetAllPoints(UIParent)
        screen:SetFrameStrata("FULLSCREEN_DIALOG")
        screen:EnableMouse(true)
        screen:RegisterEvent("PLAYER_REGEN_DISABLED")
        screen:SetScript("OnEvent",function(self)
            if self:IsShown() then self:Hide();self.redraw() end
        end)
        screen.controls=CreateFrame("Frame",nil,screen)
        local controls=screen.controls
        controls:SetSize(510,64)
        controls:SetPoint("TOP",screen,"TOP",0,-92)
        local fill=controls:CreateTexture(nil,"BACKGROUND")
        fill:SetAllPoints(controls)
        fill:SetColorTexture(.02,.04,.06,.94)
        controls.caption=text(controls,"EXAMPLE","TOP",0,-4)
        controls.buttons={}
        for i=1,3 do
            local b=theme:CreateButton(controls,156,"")
            b:SetPoint("BOTTOMLEFT",controls,"BOTTOMLEFT",13+(i-1)*164,5)
            controls.buttons[i]=b
        end
        ui.screen=screen
    end
    screen.redraw=redraw
    local function show()
        local v=ui.gallery(screen,screen,panel,true)
        if not v then screen:Hide();ui.core:Print(ui.text("MASK_ERROR"));return end
        screen.controls:Raise()
        screen.controls.caption:SetText(ui.text("P_"..panel.key).." · "..ui.text("DEMO_NOTE"))
        screen:Show()
    end
    for i,b in ipairs(screen.controls.buttons) do
        b:SetText(ui.text(({"PREVIOUS","BACK","NEXT"})[i]))
        b:SetScript("OnClick",function()
            if i==2 then screen:Hide();redraw();return end
            for n,key in ipairs(ui.order) do
                if panel.key==key then panel.key=ui.order[(n+i-3)%4+1];break end
            end
            show()
        end)
    end
    show()
end
