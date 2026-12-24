local name,ui=...
if not ui.target then return end

function ui.choose(mode,life,power)
    local db=ui.db
    ui.store.setupSeen=true
    ui.store.disabled=mode=="off"
    if not ui.store.disabled or not db.mode then db.mode=mode end
    ui.store.paused=nil
    if mode=="mixed" then db.life,db.power=life,power end
    ui.apply()
end

function ui.panel(parent,host)
    local theme,db,t=ui.core.UITheme,ui.db,ui.text
    local panel=parent.focusUI
    if not panel then
        panel={buttons={},labels={}}
        parent.focusUI=panel
    end
    ui.refreshPanel=host.refreshPanel
    if panel.profile~=db or panel.setupRevision~=ui.setupRevision then
        panel.setupRevision=ui.setupRevision
        if ui.screen then ui.screen:Hide() end
        panel.profile,panel.stage,panel.draft,panel.layoutDraft=db,nil,nil,nil
    end
    local function redraw() host.refreshPanel() end
    local function finish(mode)
        if mode=="theme" then db.themePreset=panel.key end
        if mode=="focus" or mode=="mixed" then
            ui.usePreset(panel.key)
            db.edges=panel.edges
            for _,key in ipairs({"classBar","castBar","targetBar"}) do db[key]=panel[key] end
        end
        ui.choose(mode,panel.life,panel.power)
        panel.stage,panel.draft="current",nil
        redraw()
    end
    local width=parent:GetWidth()-12
    local used,lines=0,0
    for _,b in ipairs(panel.buttons) do b:Hide() end
    for _,l in ipairs(panel.labels) do l:Hide() end
    if panel.editor then panel.editor:Hide() end
    if panel.preview then panel.preview:Hide() end
    local function button(label,x,y,w,click)
        used=used+1
        local b=panel.buttons[used] or theme:CreateButton(parent,w,label)
        panel.buttons[used]=b
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",parent,"TOPLEFT",x+6,-y)
        b:SetWidth(w)
        b:SetText(label)
        b:SetState("default")
        b:SetScript("OnClick",click)
        if not b.previewHook then
            b:HookScript("OnEnter",function(control)
                if control.previewMode then control.previewMode() end
            end)
            b.previewHook=true
        end
        b.previewMode=nil
        b:Show()
    end
    local function label(text,y)
        lines=lines+1
        local l=panel.labels[lines] or theme:CreateText(parent,theme.Font.body,theme.Colors.text,"LEFT")
        panel.labels[lines]=l
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT",parent,"TOPLEFT",6,-y)
        l:SetWordWrap(true)
        l:SetWidth(width)
        l:SetText(text)
        l:Show()
        return y+math.max(22,l:GetStringHeight())+8
    end
    local stage=panel.stage or (db.mode and "current" or "choose")
    local y=label(t("NOTE"),0)
    ui.editingProfiles=stage=="profiles"
    if stage=="editor" then return ui.editLayout(parent,panel,width,y,label,button,redraw) end
    if stage=="profiles" then return ui.profilePanel(panel,width,y,label,button,redraw) end
    if stage=="layout" then
        local scope=panel.scope or "both"
        local w=(width-12)/3
        for i,id in ipairs({"both","life","power"}) do
            button((id==scope and "• " or "")..t("EDIT_"..id),(i-1)*(w+6),y,w,function()
                panel.scope=id
                redraw()
            end)
        end
        y=y+40
        for _,k in ipairs({"gap","offset","size"}) do
            local left,right=ui.position("life")[k],ui.position("power")[k]
            local value=scope=="both" and (left.." / "..right) or ui.position(scope)[k]
            y=label(t(k=="size" and not ui.isArc() and "WIDTH" or k).."   "..value,y)
            local half=(width-8)/2
            button("− 5",0,y,half,function() ui.adjust(scope,k,-5);redraw() end)
            button("+ 5",half+8,y,half,function() ui.adjust(scope,k,5);redraw() end)
            y=y+36
        end
        button(t("RESET"),0,y,width,function() ui.adjust(scope);redraw() end)
        button(t("MORE_LAYOUT"),0,y+34,width,function() panel.stage="rows";panel.row="center";redraw() end)
        button(t("BACK"),0,y+68,width,function() panel.stage="current";redraw() end)
        return y+102
    end
    if stage=="rows" then
        local half=(width-6)/2
        for i,id in ipairs({"center","classBar","castBar","targetBar"}) do
            button((panel.row==id and "• " or "")..t(id),(i-1)%2*(half+6),y,half,function() panel.row=id;redraw() end)
            if i%2==0 then y=y+36 end
        end
        local id=panel.row
        y=label(t(ui.isArc() and "SPACING" or "FLAT_NOTE"),y)
        for _,key in ipairs(id=="center" and {"offset"} or {"offset","size"}) do
            local value=id=="center" and "" or ui.position(id)[key]
            if id=="castBar" and key=="offset" then value=value.." → "..math.floor(select(3,ui.geometry(id))+.5) end
            y=label(t(key=="size" and "WIDTH" or key).."  "..value,y)
            button("− 5",0,y,half,function() ui.adjust(id,key,-5);redraw() end)
            button("+ 5",half+6,y,half,function() ui.adjust(id,key,5);redraw() end)
            y=y+36
        end
        button(t("RESET"),0,y,width,function() ui.adjust(id);redraw() end)
        button(t("BACK"),0,y+36,width,function() panel.stage="layout";redraw() end)
        return y+72
    end
    if stage=="scenes" then
        local function toggle(key,default)
            local on=db[key]
            if on==nil then on=default end
            button(t(key).."  "..t(on and "YES" or "NO"),0,y,width,function()
                db[key]=not on
                if key:find("^native") then
                    ui.nativeTheme(not ui.store.paused and db.nativeTheme==true)
                else
                    ui.scenes(not ui.store.paused,db.mode=="focus" or db.power)
                end
                redraw()
            end)
            y=y+36
        end
        if db.mode~="theme" then
            y=label(t("SCENE_NOTE"),y)
            toggle("autoScene",true)
            toggle("restHide",db.preset=="immersive")
            toggle("hoverWake",true)
            button(t("REVEAL"),0,y,width,ui.reveal)
            y=label(t("EDGE_NOTE"),y+40)
            toggle("chatScene",false)
            toggle("mapScene",false)
        end
        y=label(t("NATIVE_NOTE"),y)
        toggle("nativeTheme",false)
        if db.nativeTheme then
            toggle("nativeCharacter",true)
            toggle("nativeTrade",true)
            toggle("nativeCollection",true)
        end
        button(t("BACK"),0,y,width,function() panel.stage="current";redraw() end)
        return y+36
    end
    local function edgeOptions()
        y=label(t("EDGE_LAYOUT_NOTE"),y)
        local column=0
        local function option(key,status)
            local caption=t("EDGE_"..key).." · "..status
            local paired=theme:MeasureText(theme.Font.body,caption)+28<=(width-6)/2
            if not paired and column==1 then y,column=y+34,0 end
            local w=paired and (width-6)/2 or width
            button(caption,column*(w+6),y,w,function()
                panel.edges[key]=not panel.edges[key] or nil
                redraw()
            end)
            if not paired or column==1 then y,column=y+34,0 else column=1 end
        end
        for _,key in ipairs(ui.edgeKeys) do
            if key=="BUFF" then
                y=label(t("COMBAT_NOTE"),y+column*34+6)
                column=0
            end
            local frame,reason=ui.edgeSource(key)
            local builtin=key=="STATS" and not frame and panel.edges.complete and ui.canShowSession()
            local status=(frame or builtin) and (panel.edges[key] and "YES" or "NO") or reason
            if ui.edges and ui.edges.yielded[key] then status="OTHER_OWNER" end
            if frame and key~="STATS" and not ui.edgePoint(key,panel.key or db.preset,frame,panel.edges) then
                status="NO_SPACE"
            end
            if panel.edges[key] and status~="YES" then status=t("YES").." · "..t(status) else status=t(status) end
            local suffix=builtin and " · "..t("TITLE") or key=="STATS" and frame and (" · "..t(reason)) or ""
            option(key,status..suffix)
        end
        local supported,reason=ui.plateAvailable()
        local status=t(panel.edges.PLATE and "YES" or "NO")
        if not supported then status=status.." · "..t(reason) end
        option("PLATE",status)
        y=y+column*34
    end
    if stage=="edges" then
        edgeOptions()
        local half=(width-6)/2
        button(t("DISCARD"),0,y,half,function() panel.stage="current";redraw() end)
        button(t("APPLY"),half+6,y,half,function()
            db.edges=panel.edges
            ui.apply()
            panel.stage="current"
            redraw()
        end)
        return y+34
    end
    if stage=="current" then
        y=label(t("CURRENT",t(ui.store.disabled and "off" or ui.modeLabel(db))).." · "..ui.profileStatus(),y)
        button(t("CHANGE"),0,y,width,function() panel.stage="choose";redraw() end)
        y=y+38
        if ui.store.disabled then return y end
        if db.mode=="focus" or db.mode=="mixed" then
            button(t("LAYOUT"),0,y,width,function() panel.stage="layout";redraw() end)
            y=label(t("EXTRAS"),y+38)
            for _,id in ipairs({"targetBar","castBar","classBar"}) do
                button(t(id).."  "..t(db[id] and "YES" or "NO"),0,y,width,function()
                    db[id]=not db[id]
                    ui.apply()
                    redraw()
                end)
                y=y+34
            end
        end
        if db.mode=="focus" or (db.mode=="mixed" and db.power) then
            button(t("TRAVEL").."  "..t(db.travel~=false and "YES" or "NO"),0,y,width,function()
                db.travel=db.travel==false
                ui.apply()
                redraw()
            end)
            y=y+34
        end
        button(t("WINDOWS"),0,y,width,function() host.selectSettingsTarget("general") end)
        y=y+34
        if db.mode~="off" then
            button(t(ui.store.paused and "RESUME" or "PAUSE"),0,y,width,function()
                ui.store.paused=not ui.store.paused
                ui.apply()
                redraw()
            end)
            y=y+34
            y=label(t("OFF_NOTE"),y+8)
            button(t("off"),0,y,width,function() finish("off") end)
            y=y+34
        end
        button(t("PROFILES"),0,y,width,function()
            panel.stage,panel.selected,panel.filters="profiles",ui.active,{}
            redraw()
        end)
        button(t("SCENES"),0,y+36,width,function() panel.stage="scenes";redraw() end)
        if db.mode~="theme" then
            button(t("EDITOR"),0,y+72,width,function()
                panel.stage,panel.selection,panel.group="editor","life",false
                panel.layoutDraft=ui.copyProfile(db.layout or {})
                redraw()
            end)
            button(t("EDGE_LAYOUT"),0,y+108,width,function()
                panel.edges=ui.copyProfile(db.edges or {})
                panel.key=db.preset or "focus"
                panel.stage="edges"
                redraw()
            end)
            if db.edges and db.edges.complete then
                button(t("REVIEW"),0,y+144,width,function() ui.setup(nil,true) end)
                return y+180
            end
            return y+144
        end
        return y+72
    end
    if stage=="choose" then
        y=label(t("CHOOSE"),y)
        panel.key=db.preset or "focus"
        local left=math.min(215,width*.42)
        local right=math.min(350,width-left-12)
        local function showMode(mode)
            panel.key=mode=="theme" and db.themePreset or db.preset or "focus"
            panel.draft=mode
            panel.edges=ui.copyProfile(db.edges or {})
            panel.edges.complete,panel.edges.strip=nil,nil
            panel.life,panel.power=db.life~=false,db.power==true
            for _,key in ipairs({"classBar","castBar","targetBar"}) do
                panel[key]=db[key]==true or (db[key]==nil and mode=="focus" and (not db.mode or db.mode=="off" or db.mode=="theme"))
            end
            local view=ui.gallery(panel,parent,panel,false,right)
            if view then
                view:ClearAllPoints()
                view:SetPoint("TOPLEFT",parent,"TOPLEFT",left+18,-y)
                if mode=="off" then
                    for _,key in ipairs({"life","power","targetBar","castBar","classBar"}) do view[key]:Hide() end
                end
            end
        end
        for i,id in ipairs({"focus","mixed","theme","off"}) do
            button(t(id=="focus" and "FULL" or id),0,y+(i-1)*40,left,function()
                if id=="off" then finish(id);return end
                if id=="focus" then
                    ui.setup(function()
                        panel.stage="current"
                        redraw()
                    end)
                    return
                end
                showMode(id)
                panel.stage="preview"
                redraw()
            end)
            panel.buttons[used].previewMode=function() showMode(id) end
        end
        button(t("CUSTOM_FULL"),0,y+160,left,function()
            showMode("focus")
            panel.stage="preview"
            redraw()
        end)
        showMode("focus")
        return label(t("DEMO_NOTE"),y+math.max(200,right*9/16)+6)
    end
    y=label(t("PREVIEW").." · "..t("P_"..panel.key),y)
    local col=(width-12)/4
    for i,id in ipairs(ui.order) do
        button((panel.key==id and "• " or "")..t("P_"..id),(i-1)*(col+4),y,col,function()
            panel.key=id
            redraw()
        end)
    end
    y=label(t(panel.draft=="theme" and "THEME_NOTE" or "DESC_"..panel.key),y+38)
    local size=math.min(464,width)
    local view=ui.gallery(panel,parent,panel,false,size)
    if view then
        view:ClearAllPoints()
        view:SetPoint("TOP",parent,"TOP",0,-y)
        y=y+size*9/16+6
    else
        y=label(t("MASK_ERROR"),y)
    end
    button(t("FULLSCREEN"),0,y,width,function() ui.fullPreview(panel,redraw) end)
    y=label(t("DEMO_NOTE"),y+36)
    if panel.draft~="theme" then
        local keys=panel.draft=="mixed" and {"life","power","classBar","castBar","targetBar"} or {"classBar","castBar","targetBar"}
        for i,id in ipairs(keys) do
            local title=(id=="life" or id=="power") and "EDIT_"..id or id
            local half=(width-6)/2
            button(t(title).."  "..t(panel[id] and "YES" or "NO"),(i-1)%2*(half+6),y,half,function()
                panel[id]=not panel[id]
                redraw()
            end)
            if i%2==0 or i==#keys then y=y+34 end
        end
        edgeOptions()
    end
    local w=(width-8)/2
    button(t("BACK"),0,y,w,function() panel.stage="choose";redraw() end)
    button(t("APPLY"),w+8,y,w,function() finish(panel.draft) end)
    return y+34
end
