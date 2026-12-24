local name,ui=...
if not ui.target then return end

ui.air = {
    bg={.031,.076,.108,.97}, chrome={.057,.151,.198,1}, nav={.037,.098,.133,1},
    panel={.055,.132,.165,1}, toolbar={.071,.18,.219,1}, accent={.64,.95,1},
    selected={.055,.278,.319,1}, line={.34,.64,.73,.84}, lineSoft={.25,.51,.60,.55},
    row={.039,.098,.133,.98}, alternate={.062,.145,.183,.98},
}
local function palette(bg,chrome,accent)
    local function shade(f)
        local r,g,b=unpack(bg)
        return {r+f*accent[1],g+f*accent[2],b+f*accent[3],1}
    end
    return {bg=bg,chrome=chrome,nav=shade(.03),panel=shade(.07),toolbar=shade(.12),
        accent=accent,selected=shade(.24),line=shade(.45),lineSoft=shade(.22),
        row=shade(.035),alternate=shade(.065)}
end

ui.order={"balanced","focus","immersive","classic"}
ui.presets={
    focus={palette="air",colors=ui.air,life={gap=124.2,offset=0,size=240},power={gap=124.2,offset=0,size=240},
        classBar={offset=78,size=156},castBar={offset=140,size=232},targetBar={offset=40,size=318}},
    balanced={palette="jade",colors=palette({.05,.075,.085,.98},{.09,.16,.16,1},{.38,.9,.76}),
        life={gap=158,offset=128,size=228},power={gap=158,offset=128,size=228},
        classBar={offset=157,size=176},castBar={offset=185,size=264},targetBar={offset=48,size=312}},
    immersive={palette="pandaria",colors=palette({.056,.09,.078,.96},{.19,.105,.09,1},{.85,.76,.5}),
        life={gap=170,offset=-36,size=212},power={gap=170,offset=-10,size=212},
        classBar={offset=16,size=158},castBar={offset=46,size=236},targetBar={offset=70,size=260}},
    classic={palette="heritage",colors=palette({.088,.065,.048,.99},{.22,.145,.085,1},{1,.77,.42}),
        life={gap=176,offset=36,size=200},power={gap=176,offset=62,size=200},
        classBar={offset=88,size=164},castBar={offset=168,size=260},targetBar={offset=146,size=232}},
}

function ui.registerPalettes()
    for _,key in ipairs(ui.order) do
        local p=ui.presets[key]
        if not ui.core.UITheme:RegisterPalette(name,p.palette,1,p.colors,ui.text(p.palette)) then return false end
    end
    return true
end

function ui.modeLabel(db)
    return db.mode=="focus" and "P_"..(db.preset or "focus") or db.mode
end

function ui.isArc(key)
    return (key or ui.db.preset or "focus")=="focus"
end

function ui.layoutFor(key)
    local db=ui.db
    if key==(db.preset or "focus") then return db.layout or {} end
    return db.layouts and db.layouts[key] or {}
end

function ui.usePreset(key)
    local db=ui.db
    local old=db.preset or "focus"
    if old~=key then
        db.layouts=db.layouts or {}
        db.layouts[old]=db.layout
        db.layout=db.layouts[key]
        db.layouts[key]=nil
    end
    db.preset=key
end

function ui.position(id,layout,key)
    layout=layout or ui.db.layout
    return layout and layout[id] or ui.presets[key or ui.db.preset or "focus"][id]
end

function ui.castOffset(layout,key,settings)
    key=key or ui.db.preset or "focus"
    settings=settings or ui.db
    local y=ui.position("castBar",layout,key).offset
    if key=="classic" then return y end
    if settings.classBar then y=math.max(y,ui.position("classBar",layout,key).offset+24) end
    for _,id in ipairs({"life","power"}) do
        if (settings.draft or settings.mode)=="focus" or settings[id] then
            local pos=ui.position(id,layout,key)
            y=math.max(y,pos.offset+(key=="focus" and pos.size/2 or 10)+20)
        end
    end
    return y
end

-- Coordinates use positive downward offsets from the selected parent anchor.
function ui.geometry(id,layout,key,settings)
    key=key or ui.db.preset or "focus"
    local pos=ui.position(id,layout,key)
    local anchor,x,y,w,h="CENTER",0,pos.offset,pos.size,22
    if id=="targetBar" then
        anchor="TOP"
        if key=="classic" then anchor,x="TOPLEFT",436 end
    elseif key=="classic" and id~="castBar" then
        anchor,x,y="TOPLEFT",pos.gap or 176,100+y
    elseif key=="immersive" then
        anchor,x="LEFT",pos.gap or 170
    elseif pos.gap then
        x=id=="life" and -pos.gap or pos.gap
        if key=="focus" then w,h=w/4,w end
    end
    if id=="castBar" then y=ui.castOffset(layout,key,settings) end
    if id=="classBar" then
        h=10
        if key=="focus" then
            local a,b=ui.position("life",layout,key),ui.position("power",layout,key)
            w=math.max(40,math.min(w,2*math.min(a.gap-a.size/8,b.gap-b.size/8)-10))
        end
    end
    local context=settings or ui.db
    if context.edges and context.edges.complete then
        -- The reference uses 1920 x 1080. Keep offsets editable in UI units.
        local height=context.draft and context.referenceHeight or UIParent:GetHeight()
        local width=context.draft and context.referenceWidth or UIParent:GetWidth()
        local sx,sy=width/1920,height/1080
        local base=ui.presets[key][id]
        local delta=pos.offset-base.offset
        if id=="targetBar" then anchor,x,y="TOP",0,math.max(20,76*sy)+delta
        elseif id=="castBar" or id=="classBar" then
            anchor,x,y="CENTER",0,(id=="castBar" and 316 or 245)*sy+delta
            if id=="castBar" and context.classBar then
                local row=ui.position("classBar",layout,key)
                y=math.max(y,245*sy+row.offset-ui.presets[key].classBar.offset+24)
            end
        elseif key=="focus" then
            y=68*sy+delta
            local scale=math.min(1,sy*1.32)
            h,w=h*scale,w*scale
            x=x*scale
        else
            local dx=(pos.gap or base.gap)-base.gap
            if key=="balanced" then
                x=(id=="life" and -1 or 1)*(348*sx+dx)
                y=192*sy+delta
            elseif key=="immersive" then
                x,y=229*sx+dx,(id=="life" and 112 or 233)*sy+delta
            else
                x,y=198*sx+dx,(id=="life" and 366 or 487)*sy+delta
            end
        end
    end
    if anchor=="LEFT" or anchor=="TOPLEFT" then x=math.max(w/2+8,x) end
    return anchor,x,y,w,h
end

function ui.place(frame,id)
    local anchor,x,y,w,h=ui.geometry(id)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",UIParent,anchor,x,-y)
    frame:SetSize(w,h)
    if frame.trim then frame.trim:SetColorTexture(unpack(ui.presets[ui.db.preset or "focus"].colors.accent)) end
    return w
end
