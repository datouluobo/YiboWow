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
        frame.trim=trim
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
    local layout=ui.layoutFor(panel.key)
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
                cell:SetSize(math.max(1,(w/5-3)*scale),math.max(3,h*scale))
            end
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
        local source=ui.edgeSource(id)
        if source and source:IsShown() and not ui.core.Client:IsInCombat() then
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
