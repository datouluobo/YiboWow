local name,ui=...
if not ui.target then return end
local t=ui.text
local function create()
    local w=CreateFrame("Frame",nil,UIParent)
    w:SetFrameStrata("FULLSCREEN")
    w:SetSize(860,610)
    w:SetPoint("CENTER",UIParent,"CENTER",0,0)
    w:EnableMouse(true)
    w:RegisterEvent("PLAYER_REGEN_DISABLED")
    w:SetScript("OnEvent",function(self) self:Hide() end)
    w.bg=w:CreateTexture(nil,"BACKGROUND")
    w.bg:SetAllPoints(w)
    w.buttons,w.labels={},{}
    return w
end

-- Apply only a reviewed, still current set of character-level changes.
local function disable(list)
    if #list==0 then return true end
    local api=C_AddOns
    local who=ui.setupCharacter()
    if not (who and api and api.DisableAddOn and api.EnableAddOn and api.GetAddOnEnableState
        and api.SaveAddOns and (ReloadUI or C_UI and C_UI.Reload)) then return false end
    local changed={}
    local ok=pcall(function()
        for _,row in ipairs(list) do
            if api.GetAddOnEnableState(row.id,who)>0 then
                api.DisableAddOn(row.id,who)
                changed[#changed+1]=row.id
                assert(api.GetAddOnEnableState(row.id,who)==0)
            end
        end
        api.SaveAddOns()
    end)
    if not ok then
        for _,id in ipairs(changed) do pcall(api.EnableAddOn,id,who) end
        pcall(api.SaveAddOns)
    end
    return ok
end

local function remember(rows,choice)
    local id=ui.core.Characters:GetCurrentID()
    if not id then return end
    local retained={}
    for _,row in ipairs(rows) do
        if not choice[row.id] then retained[row.id]=true end
    end
    ui.store.reviewed=ui.store.reviewed or {}
    ui.store.reviewed[id]=retained
end

function ui.needsReview()
    if ui.db.mode~="focus" or not (ui.db.edges and ui.db.edges.complete) then return false end
    local id=ui.core.Characters:GetCurrentID()
    if not id then return false end
    local kept=ui.store.reviewed and ui.store.reviewed[id] or {}
    for _,row in ipairs(ui.conflicts()) do
        if not kept[row.id] then return true end
    end
    return false
end

function ui.setup(done,reviewOnly)
    if ui.core.Client:IsInCombat() then ui.core:Print(t("WAIT_COMBAT"));return end
    local w=ui.wizard or create()
    ui.wizard=w
    if w.SetScale then w:SetScale(math.min(1,UIParent:GetWidth()/890,UIParent:GetHeight()/640)) end
    local db,theme=ui.db,ui.core.UITheme
    local draft={key=db.preset or "focus",draft="focus",edges={PLATE=true,complete=true},classBar=true,castBar=true,targetBar=true}
    for _,key in ipairs(ui.edgeKeys) do draft.edges[key]=true end
    local rows,choice,page,step={},{},1,1
    local function label(id,value,x,y,width)
        local l=w.labels[id] or theme:CreateText(w,theme.Font.body,theme.Colors.text,"LEFT")
        w.labels[id]=l
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT",w,"TOPLEFT",x,-y)
        l:SetWidth(width)
        l:SetText(value)
        l:Show()
    end
    local function button(id,value,x,y,width,fn)
        local b=w.buttons[id] or theme:CreateButton(w,width,value)
        w.buttons[id]=b
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",w,"TOPLEFT",x,-y)
        b:SetWidth(width)
        b:SetText(value)
        b:SetScript("OnClick",function()
            if ui.db~=db then w:Hide();ui.setup(done);return end
            if ui.core.Client:IsInCombat() then w:Hide();ui.core:Print(t("WAIT_COMBAT"));return end
            fn()
        end)
        b:Show()
    end
    local draw
    local function review()
        rows,page,step=ui.conflicts(),1,2
        draw()
    end
    local function selected()
        local list={}
        for _,row in ipairs(rows) do if choice[row.id] then list[#list+1]=row end end
        return list
    end
    local function apply()
        local live=ui.conflicts()
        if #live~=#rows then review();return end
        for i,row in ipairs(live) do if row.id~=rows[i].id then review();return end end
        local list=selected()
        if not disable(list) then label("error",t("FAIL_SETUP"),24,513,810);return end
        remember(rows,choice)
        w:Hide()
        if not reviewOnly then
            draft.edges.strip=true
            ui.usePreset(draft.key)
            db.layout,db.edges,db.nativeTheme=nil,draft.edges,true
            db.classBar,db.castBar,db.targetBar=true,true,true
            ui.setupRevision=(ui.setupRevision or 0)+1
            ui.choose("focus")
        end
        if done then done() elseif ui.refreshPanel then ui.refreshPanel() end
        if #list>0 then
            local ok=pcall(ReloadUI or C_UI.Reload)
            if not ok then ui.core:Print(t("MANUAL_RELOAD")) end
        end
    end
    draw=function()
        for _,b in pairs(w.buttons) do b:Hide() end
        for _,l in pairs(w.labels) do l:Hide() end
        if w.preview then w.preview:Hide() end
        local colors=ui.presets[draft.key].colors
        w.bg:SetColorTexture(unpack(colors.bg))
        label("title","Yibo UI   /   "..t(step==1 and "SETUP" or "REVIEW").."    "..ui.profileStatus(),24,19,812)
        w.labels.title:SetTextColor(unpack(colors.accent))
        button("cancel",t("LATER"),24,558,164,function() ui.store.setupSeen=true;w:Hide() end)
        if step==1 then
            for i,key in ipairs(ui.order) do
                button(key,(key==draft.key and ">  " or "")..t("P_"..key),24+(i-1)*205,52,197,function() draft.key=key;draw() end)
            end
            local v=ui.gallery(w,w,draft,false,628)
            if v then
                v:ClearAllPoints()
                v:SetPoint("TOP",w,"TOP",0,-94)
            else label("missing",t("MASK_ERROR"),24,100,810) end
            label("desc",t("DESC_"..draft.key),24,461,810)
            label("note",t("SETUP_NOTE"),24,490,810)
            label("reset",t("SETUP_RESET"),24,519,810)
            button("advanced",t("ADVANCED"),196,558,218,function()
                w:Hide()
                ui.core.AccountView:ShowSettings("addon-settings:"..name)
            end)
            button("preview",t("FULLSCREEN"),422,558,194,function() ui.fullPreview(draft,draw) end)
            button("review",t("REVIEW"),624,558,212,review)
        else
            local list=step==2 and rows or selected()
            label("note",t("P_"..draft.key).."   /   "..t(step==2 and "CONFLICT_NOTE" or "RELOAD_NOTE"),24,57,812)
            if #list==0 then label("empty",t("EMPTY"),24,125,800) end
            for n=1,8 do
                local row=list[(page-1)*8+n]
                if not row then break end
                local y=100+(n-1)*45
                local keys={}
                for _,key in ipairs(row.keys) do keys[#keys+1]=t("EDGE_"..key) end
                label("name"..n,row.id,24,y+5,278)
                label("keys"..n,#keys>3 and t("ALL_REGIONS") or table.concat(keys," / "),308,y+5,320)
                if step==2 then
                    button("keep"..n,(not choice[row.id] and "> " or "")..t("KEEP"),646,y,92,function()
                        choice[row.id]=nil;draw()
                    end)
                    button("row"..n,(choice[row.id] and "> " or "")..t("DISABLE_ADDON"),744,y,92,function()
                        choice[row.id]=true;draw()
                    end)
                else label("off"..n,t("DISABLE_ADDON"),646,y+5,180) end
            end
            local pages=math.max(1,math.ceil(#list/8))
            if page>1 then button("prev",t("PREVIOUS"),24,468,170,function() page=page-1;draw() end) end
            label("page",page.." / "..pages,402,475,100)
            if not reviewOnly or step==3 then
                button("back",t("BACK"),196,558,170,function() step,page=step-1,1;draw() end)
            end
            if page<pages then
                button("continue",t("NEXT"),536,558,300,function() page=page+1;draw() end)
            elseif step==2 and #selected()>0 then
                button("confirm",t("DISABLE_ADDON").." ("..#selected()..")  >",536,558,300,function() step,page=3,1;draw() end)
            else
                button("apply",t(step==2 and "APPLY" or "CONFIRM_RELOAD"),536,558,300,apply)
            end
        end
    end
    if reviewOnly then review() else draw() end
    w:Show()
end
