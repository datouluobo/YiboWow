local _,ui=...
if not ui.target then return end

local ids={"life","power","classBar","castBar","targetBar"}
local names={life="EDIT_life",power="EDIT_power"}
local colors={life={.1,.87,.62},power={1,.7,.18},classBar={.55,.84,1},
    castBar={.1,.68,.73},targetBar={.25,.5,.63}}

local function draw(canvas)
    local panel,scale=canvas.panel,canvas.scaleFactor
    local layout=panel.layoutDraft
    for _,id in ipairs(ids) do
        local anchor,x,y,w,h=ui.geometry(id,layout,nil,{edges=ui.db.edges,draft=ui.db.mode,
            classBar=ui.db.classBar,referenceWidth=1280,referenceHeight=720})
        if anchor=="TOP" or anchor=="TOPLEFT" then y=y-canvas.origin end
        if anchor=="LEFT" or anchor=="TOPLEFT" then x=x-640 end
        local handle=canvas.handles[id]
        handle:ClearAllPoints()
        handle:SetPoint("CENTER",canvas,"TOP",x*scale,-(canvas.origin+y)*scale)
        handle:SetSize(math.max(14,w*scale),math.max(14,h*scale))
        handle:SetAlpha((panel.selection==id or (panel.group and id~="targetBar")) and 1 or .58)
    end
    local id=panel.selection
    local p=ui.position(id,layout)
    local offset=tostring(p.offset)
    if id=="castBar" then offset=offset.." → "..math.floor(select(3,ui.geometry(id,layout))+.5) end
    canvas.readout:SetText(ui.text(names[id] or id).."   "..(p.gap and "↔ "..p.gap.."   " or "")
        .."↓ "..offset.."   "..ui.text(p.gap and ui.isArc() and "size" or "WIDTH").." "..p.size)
end

local function move(handle)
    local canvas=handle.canvas
    local panel=canvas.panel
    local x,y=GetCursorPosition()
    local scale=canvas.scaleFactor*canvas:GetEffectiveScale()
    local dx=math.floor((x-handle.x)/scale+.5)
    local dy=math.floor((handle.y-y)/scale+.5)
    if dx==0 and dy==0 then return end
    handle.x,handle.y=handle.x+dx*scale,handle.y-dy*scale
    local id=handle.id
    if not panel.group and names[id] and dx~=0 then
        ui.adjust(id,"gap",id=="life" and (ui.isArc() or ui.db.preset=="balanced") and -dx or dx,panel.layoutDraft)
    end
    if dy~=0 then
        ui.adjust(panel.group and id~="targetBar" and "center" or id,"offset",dy,panel.layoutDraft)
    end
    draw(canvas)
end

local function start(handle,key)
    if key~="LeftButton" then return end
    local panel=handle.canvas.panel
    panel.selection=handle.id
    handle.x,handle.y=GetCursorPosition()
    handle:SetScript("OnUpdate",move)
    draw(handle.canvas)
end

local function stop(handle)
    handle:SetScript("OnUpdate",nil)
end

local function createCanvas(parent,panel)
    local canvas=CreateFrame("Frame",nil,parent)
    canvas.panel,canvas.handles=panel,{}
    local bg=canvas:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints(canvas)
    bg:SetColorTexture(.025,.055,.075,.96)
    local mid=canvas:CreateTexture(nil,"ARTWORK")
    mid:SetHeight(1)
    mid:SetColorTexture(.5,.7,.8,.25)
    canvas.mid=mid
    local theme=ui.core.UITheme
    canvas.readout=theme:CreateText(canvas,theme.Font.body,theme.Colors.text,"CENTER")
    canvas.readout:SetPoint("TOP",canvas,"BOTTOM",0,-6)
    for _,id in ipairs(ids) do
        local handle=CreateFrame("Frame",nil,canvas)
        canvas.handles[id]=handle
        handle.id,handle.canvas=id,canvas
        local arc
        if names[id] and ui.isArc() then
            local ok,bar=pcall(ui.arcTrack,handle,id=="life" and "Left" or "Right",100,0,0,colors[id])
            if ok then
                bar:ClearAllPoints()
                bar:SetAllPoints(handle)
                bar:SetMinMaxValues(0,100)
                bar:SetValue(id=="life" and 75 or 55)
                arc=bar
            end
        end
        if not arc then
            local fill=handle:CreateTexture(nil,"ARTWORK")
            fill:SetAllPoints(handle)
            fill:SetColorTexture(unpack(colors[id]))
        end
        handle:EnableMouse(true)
        handle:SetScript("OnMouseDown",start)
        handle:SetScript("OnMouseUp",stop)
        handle:SetScript("OnHide",stop)
    end
    return canvas
end

function ui.editLayout(parent,panel,width,y,label,button,redraw)
    local t=ui.text
    y=label(t("EDIT_NOTE"),y)
    local cache=ui.isArc() and "arcEditor" or "barEditor"
    local canvas=panel[cache] or createCanvas(parent,panel)
    panel[cache]=canvas
    panel.editor=canvas
    canvas.origin=ui.isArc() and 300 or 360
    canvas.scaleFactor=math.min(.45,width/(ui.isArc() and 700 or 1280))
    local height=(canvas.origin+380)*canvas.scaleFactor
    canvas:ClearAllPoints()
    canvas:SetPoint("TOPLEFT",parent,"TOPLEFT",6,-y)
    canvas:SetSize(width,height)
    canvas.mid:ClearAllPoints()
    canvas.mid:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,-canvas.origin*canvas.scaleFactor)
    canvas.mid:SetPoint("TOPRIGHT",canvas,"TOPRIGHT",0,-canvas.origin*canvas.scaleFactor)
    canvas:Show()
    draw(canvas)
    y=y+height+38
    local w=(width-12)/3
    button("− 5",0,y,w,function() ui.adjust(panel.selection,"size",-5,panel.layoutDraft);draw(canvas) end)
    button(t(panel.group and "MOVE_ONE" or "MOVE_GROUP"),w+6,y,w,function()
        panel.group=not panel.group
        if panel.selection=="targetBar" then panel.selection="life" end
        redraw()
    end)
    button("+ 5",2*w+12,y,w,function() ui.adjust(panel.selection,"size",5,panel.layoutDraft);draw(canvas) end)
    button(t("RESET_LAYOUT"),0,y+36,width,function() panel.layoutDraft={};draw(canvas) end)
    local function finish(save)
        if save then
            ui.db.layout=panel.layoutDraft
            ui.apply()
        end
        panel.layoutDraft,panel.stage=nil,"current"
        redraw()
    end
    local half=(width-6)/2
    button(t("DISCARD"),0,y+72,half,function() finish(false) end)
    button(t("APPLY"),half+6,y+72,half,function() finish(true) end)
    local function cycle(step)
        for i,id in ipairs(ids) do
            if id==panel.selection then
                panel.selection=ids[(i-1+step)%#ids+1]
                draw(canvas)
                return
            end
        end
    end
    button("‹",0,y-36,32,function() cycle(-1) end)
    button("›",width-32,y-36,32,function() cycle(1) end)
    return y+108
end
