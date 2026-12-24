-- Run with Lua 5.1 from the workspace root. Real Core manifests and UI settings host.
local Boot=dofile("_NonRelease/CoreRetailR2/Harness.lua")
local packages=arg and arg[1]
local function setup(target, manifest, saved, outdated, late)
    local folder=packages and packages.."/"..manifest.."/YiboUI/" or "YiboUI/"
    local toc=packages and "YiboUI.toc" or "YiboUI_"..manifest..".toc"
    local env,core,event,flush=Boot(target,nil,nil,function(e) e.GetLocale=function() return late and "enUS" or "zhCN" end end,nil,
        packages and packages.."/"..target.."/YiboCore",packages and "YiboCore.toc")
    event("ADDON_LOADED"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD"); flush()
    assert(core:IsInitialized())
    env.UnitClass=function() return "Mage","MAGE" end
    if outdated=="characters" then core.Capabilities._items.characters=nil
    elseif outdated=="palette" then core.Capabilities._items["ui-theme"]=nil
    elseif outdated then core.API_VERSION=15 end
    env["YiboUI"..target.."DB"]=saved
    env.IsMounted=function() return false end
    env.UnitExists=function() return false end
    env.IsInGroup=function() return false end
    env.IsInRaid=function() return false end
    env.UnitOnTaxi=function() return false end
    env.IsResting=function() return false end
    env.UnitCastingInfo=function() end
    env.UnitChannelInfo=function() end
    local create=env.CreateFrame
    local secret=target=="Forever" and {} or 68
    env.UnitHealth=function() return secret end
    env.UnitHealthMax=function() return 100 end
    env.UnitPower=function() return 30 end
    env.UnitPowerMax=function() return 80 end
    env.CreateFrame=function(kind,...)
        local f=create(kind,...)
        function f:IsMouseOver() return self.hovered end
        function f:SetAlpha(alpha) self.opacity=alpha end
        function f:RegisterUnitEvent(event,unit) self:RegisterEvent(event) end
        function f:UnregisterAllEvents() self.events={} end
        if kind=="StatusBar" then
            function f:SetStatusBarTexture() end
            function f:SetStatusBarColor() end
            function f:SetOrientation(v) self.orientation=v end
            function f:GetStatusBarTexture() return self end
            function f:CreateMaskTexture() return self:CreateTexture() end
            function f:AddMaskTexture(mask) self.mask=mask end
            function f:SetValue(v) self.reading=v end
            function f:SetMinMaxValues(_,v) self.maximum=v end
            local texture=f.CreateTexture
            function f:CreateTexture(...)
                local t=texture(self,...)
                function t:AddMaskTexture() end
                return t
            end
        end
        return f
    end
    local ui={}
    for i=1,2 do
        for path in io.lines(folder..toc) do
            if path:match("%.lua$") then
                setfenv(assert(loadfile(folder..path:gsub("\\","/"))),env)("YiboUI",ui)
            end
        end
    end
    if late then core._private.initialized=false end
    event("ADDON_LOADED","YiboUI")
    if late then
        assert(not ui.ready and not env[ui.dbName])
        event("PLAYER_ENTERING_WORLD")
        core._private.initialized=true
        core.Events:FireIsolated("CORE_READY")
    end
    if saved and saved.target~=target then
        assert(not ui.ready and env[ui.dbName]==saved and saved.mode=="off")
        return
    end
    core.Events:FireIsolated("CORE_READY")
    if manifest~=target or outdated then
        assert(not ui.ready and not env["YiboUI"..manifest.."DB"])
        return
    end
    assert(ui.ready and core.Addons:IsAvailable("YiboUI"),table.concat(env.TEST_MESSAGES," / "))
    assert(core.Entry.businessEntries.YiboUI and ui.store==env[ui.dbName])
    assert(ui.text("focus")== (late and "Focus arcs" or "专注双弧"))
    assert(#core.Locale:GetMissingEnglish("YiboUI")==0)
    local count=0
    for _,p in ipairs(core:GetRegisteredSettingsPanels()) do if p.id=="YiboUI" then count=count+1 end end
    assert(count==1)
    event("PLAYER_ENTERING_WORLD");flush()
    if saved then
        assert(not core.AccountView.frame or not core.AccountView.frame:IsShown())
        return ui
    end
    assert(ui.wizard:IsShown() and not (core.AccountView.frame and core.AccountView.frame:IsShown()))
    ui.wizard.buttons.advanced.scripts.OnClick()
    local shell=assert(core.AccountView.frame)
    assert(shell:IsShown() and not ui.db.mode and not ui.hud)
    local panel
    for _,frame in ipairs(env.TEST_FRAMES) do
        if frame.focusUI then panel=frame.focusUI end
    end
    assert(panel,table.concat(env.TEST_MESSAGES," / "))
    local function click(i)
        local b=panel.buttons[i]
        assert(b and b:IsShown(),i.." "..tostring(panel.stage).." "..table.concat(env.TEST_MESSAGES," / "))
        b.scripts.OnClick(b)
    end
    env.UnitExists=function() return false end
    env.UnitCastingInfo=function() end
    env.UnitChannelInfo=function() end
    click(5)
    assert(panel.preview and not ui.db.mode)
    assert(panel.preview.classBar:IsShown() and panel.preview.targetBar:IsShown())
    click(5)
    local screen=ui.screen
    assert(screen and screen:IsShown() and not ui.db.mode)
    local nav=screen.controls.buttons
    nav[3].scripts.OnClick()
    assert(panel.key=="immersive" and not ui.db.preset and screen.preview.life:IsShown())
    nav[3].scripts.OnClick()
    assert(panel.key=="classic" and not ui.db.layout)
    nav[3].scripts.OnClick()
    assert(panel.key=="balanced")
    nav[2].scripts.OnClick()
    assert(not screen:IsShown() and panel.stage=="preview")
    click(5)
    event("PLAYER_REGEN_DISABLED")
    assert(not screen:IsShown() and not ui.db.mode)
    click(2)
    click(6)
    assert(not panel.preview.classBar:IsShown() and not ui.db.classBar)
    click(6)
    click(25)
    assert(ui.db.classBar and ui.db.castBar and ui.db.targetBar)
    assert(ui.db.mode=="focus" and ui.hud.life.reading==secret and ui.hud.power.reading==30)
    assert(select(2,core.UITheme:GetSelection())=="air")
    if target=="Mists" then
        assert(ui.hud.life.valueLabel:GetText()=="68%" and ui.hud.power.valueLabel:GetText()=="30")
    else
        assert((ui.hud.life.valueLabel:GetText() or "")=="")
        env.CurveConstants={ScaleTo100={}}
        env.UnitPowerType=function() return 0 end
        env.UnitHealthPercent=function() return secret end
        env.UnitPowerPercent=function(_,kind) assert(kind==0);return secret end
        local calls=0
        local function show(_,fmt,v)
            assert(fmt=="%d%%" and v==secret)
            calls=calls+1
        end
        ui.hud.life.valueLabel.SetFormattedText=show
        ui.hud.power.valueLabel.SetFormattedText=show
        ui.updateHealth(ui.hud.life)
        ui.updatePower(ui.hud.power)
        assert(calls==2)
        env.CurveConstants=nil
    end
    click(8)
    assert(ui.store.paused and not ui.hud:IsShown() and not next(ui.hud.events))
    click(8)
    assert(not ui.store.paused and ui.hud:IsShown())
    env.UnitExists=function(unit) return unit=="target" end
    env.UnitName=function() return "Test unit" end
    event("PLAYER_TARGET_CHANGED")
    assert(ui.targetBar:IsShown() and ui.targetBar.label:GetText()=="Test unit")
    env.UnitExists=function() return false end
    event("PLAYER_TARGET_CHANGED")
    assert(not ui.targetBar:IsShown())
    click(3)
    click(4)
    env.GetTime=function() return 1 end
    env.UnitCastingInfo=function() return "Test cast",nil,nil,500,3000 end
    env.UnitChannelInfo=function() return nil end
    if target=="Forever" then
        env.Enum=env.Enum or {}
        env.Enum.StatusBarTimerDirection={ElapsedTime=1,RemainingTime=0}
        env.UnitCastingDuration=function() return secret end
        env.UnitChannelDuration=function() end
        click(4)
        assert(not ui.castBar:IsShown())
        function ui.castBar:SetTimerDuration(duration,_,direction)
            self.duration,self.direction=duration,direction
        end
        event("UNIT_SPELLCAST_START","player")
        assert(ui.castBar.duration==secret and ui.castBar.direction==1)
    else
        click(4)
        assert(ui.castBar.reading==.5)
    end
    assert(ui.castBar:IsShown())
    env.UnitCastingInfo=function() end
    env.UnitCastingDuration=function() end
    env.UnitChannelInfo=function() return "Channel",nil,nil,500,3000 end
    env.UnitChannelDuration=function() return secret end
    event("UNIT_SPELLCAST_CHANNEL_START","player")
    assert(ui.castBar:IsShown() and ui.castBar.label:GetText()=="Channel")
    if target=="Forever" then assert(ui.castBar.direction==0) else assert(ui.castBar.reading==2) end
    env.UnitChannelInfo=function() end
    env.UnitChannelDuration=function() end
    event("UNIT_SPELLCAST_CHANNEL_STOP","player")
    assert(not ui.castBar:IsShown() and not ui.castBar.scripts.OnUpdate)
    click(4)
    click(2)
    assert(panel.stage=="layout")
    click(3)
    click(7)
    assert(ui.position("power").offset==5 and ui.position("life").offset==0)
    click(1)
    click(7)
    assert(ui.position("power").offset==10 and ui.position("life").offset==5)
    ui.adjust("both","size",100)
    assert(ui.position("power").size==320)
    assert(ui.castOffset()==190 and ui.position("castBar").offset==140)
    click(11)
    click(6)
    assert(ui.position("classBar").offset==83 and ui.position("power").offset==15)
    click(5)
    click(8)
    local class="MONK"
    env.UnitClass=function() return class,class end
    env.Enum=env.Enum or {}
    env.Enum.PowerType={Chi=12,ComboPoints=4,Energy=3,HolyPower=9,SoulShards=7}
    local primary,cap,current=3,5,3
    env.UnitPowerType=function() return primary end
    env.UnitPowerMax=function(_,id) return id and cap or 80 end
    env.UnitPower=function(_,id) if id then return current end return 30 end
    env.issecretvalue=function(v) return type(v)=="table" end
    ui.apply()
    local row=ui.classRow
    assert(row:IsShown() and row.cells[5].maximum==5 and row.cells[1].reading==3)
    current=secret
    event("UNIT_POWER_UPDATE","player")
    assert(row.cells[4].reading==secret)
    cap=4
    event("UNIT_MAXPOWER","player")
    assert(not row.cells[5]:IsShown())
    cap={}
    event("UNIT_MAXPOWER","player")
    assert(not row:IsShown())
    class,cap,current="DRUID",5,2
    env.GetComboPoints=function() return current end
    ui.apply()
    assert(row:IsShown() and row.cells[1].reading==2)
    current=0
    event("PLAYER_TARGET_CHANGED")
    assert(row.cells[1].reading==0)
    primary=0
    event("UPDATE_SHAPESHIFT_FORM")
    assert(not row:IsShown())
    class="PALADIN"
    ui.apply()
    assert(row:IsShown() and row.id==9)
    primary=9
    event("UNIT_DISPLAYPOWER","player")
    assert(not row:IsShown())
    primary=0
    env.UnitInVehicle=function() return true end
    event("UNIT_ENTERED_VEHICLE","player")
    assert(not row:IsShown())
    env.UnitInVehicle=function() return false end
    event("UNIT_EXITED_VEHICLE","player")
    assert(row:IsShown())
    if target=="Mists" then
        class="WARLOCK"
        env.C_SpecializationInfo={GetSpecialization=function() return 2 end}
        env.Enum.PowerType.DemonicFury=15
        cap=1000
        ui.apply()
        assert(row.count==1 and row.cells[1].maximum==1000 and not row.cells[2]:IsShown())
        cap=4
        env.C_SpecializationInfo.GetSpecialization=function() return 1 end
        event("PLAYER_SPECIALIZATION_CHANGED","player")
        assert(row.count==4 and row.id==7)
        env.C_SpecializationInfo=nil
    end
    class="DEATHKNIGHT"
    env.GetRuneType=function(i) return i%4+1 end
    env.GetRuneCooldown=function(i) return 0,8,i~=2 end
    ui.apply()
    assert(row:IsShown() and row.cells[6]:IsShown() and row.cells[2].scripts.OnUpdate)
    assert(row.cells[2].reading==1 and not row.cells[1].scripts.OnUpdate)
    ui.store.paused=true
    ui.apply()
    assert(not row:IsShown() and not next(row.events) and not row.cells[2].scripts.OnUpdate)
    ui.store.paused=nil
    class="WARRIOR"
    ui.apply()
    assert(not row:IsShown() and not next(row.events))
    local first=ui.hud
    env.IsMounted=function() return true end
    event("PLAYER_MOUNT_DISPLAY_CHANGED")
    assert(first.power.opacity==.35 and first.life.opacity==nil and ui.db.travel==nil)
    local combat=core.Client.IsInCombat
    core.Client.IsInCombat=function() return true end
    event("PLAYER_REGEN_DISABLED")
    assert(first.power.opacity==1 and first.life:IsShown())
    core.Client.IsInCombat=combat
    env.IsMounted=function() return false end
    event("PLAYER_REGEN_ENABLED")
    local state=ui.scene
    local function advance(dt) state.scripts.OnUpdate(state,dt) end
    advance(2.1)
    assert(not state.scripts.OnUpdate)
    click(12)
    click(11)
    assert(panel.stage=="scenes")
    click(2)
    env.IsResting=function() return true end
    event("PLAYER_UPDATE_RESTING")
    assert(first.power.opacity==0 and first.life:IsShown())
    first.power.hovered=true
    advance(.11)
    assert(first.power.opacity==1)
    first.power.hovered=false
    advance(1)
    assert(first.power.opacity==1)
    env.UnitExists=function() return true end
    event("PLAYER_TARGET_CHANGED")
    advance(2)
    assert(first.power.opacity==1)
    env.UnitCastingInfo=function() return "test" end
    env.UnitCastingDuration=function() return secret end
    event("UNIT_SPELLCAST_START","player")
    advance(2)
    assert(first.power.opacity==1)
    env.UnitCastingInfo=function() end
    env.UnitCastingDuration=function() end
    event("UNIT_SPELLCAST_STOP","player")
    assert(first.power.opacity==0)
    click(4)
    advance(9)
    assert(first.power.opacity==1)
    advance(1.1)
    assert(first.power.opacity==0)
    click(3)
    assert(not state.scripts.OnUpdate)
    click(1)
    assert(first.power.opacity==1 and not next(state.events))
    click(1)
    assert(first.power.opacity==0)
    core.Client.IsInCombat=function() return true end
    event("PLAYER_REGEN_DISABLED")
    assert(first.power.opacity==1)
    core.Client.IsInCombat=combat
    event("PLAYER_REGEN_ENABLED")
    advance(1)
    assert(first.power.opacity==1)
    advance(1.1)
    assert(first.power.opacity==0)
    env.IsResting=function() return false end
    event("PLAYER_UPDATE_RESTING")
    local function nativeFrame(alpha)
        local f=env.CreateFrame("Frame")
        f:SetAlpha(alpha)
        function f:GetAlpha() return self.opacity end
        function f:IsVisible() return self:IsShown() end
        function f:IsEventRegistered(e) return self.events[e] end
        f:Show()
        return f
    end
    local chat,map=nativeFrame(.87),nativeFrame(.94)
    env.ChatFrame1,env.Minimap=chat,map
    env.ChatFrame1EditBox=nativeFrame(1)
    env.ChatFrame1EditBox:Hide()
    function chat:AtBottom() return not self.history end
    chat:RegisterEvent("CHAT_MSG_WHISPER")
    env.IsMounted=function() return true end
    click(5)
    assert(chat.opacity==.35 and map.opacity==.94)
    click(6)
    local native=ui.nativeScene
    local function pulse(dt) native.scripts.OnUpdate(native,dt) end
    assert(chat.opacity==.35 and map.opacity==.35)
    event("CHAT_MSG_BN_WHISPER")
    assert(chat.opacity==.35)
    event("CHAT_MSG_WHISPER")
    assert(chat.opacity==.87 and map.opacity==.35)
    env.ChatFrame1EditBox:Show()
    pulse(7)
    assert(chat.opacity==.87)
    env.ChatFrame1EditBox:Hide()
    chat.history=true
    pulse(2)
    assert(chat.opacity==.87)
    chat.history=false
    map.hovered=true
    pulse(2)
    assert(chat.opacity==.35 and map.opacity==.94)
    map.hovered=false
    pulse(2)
    assert(map.opacity==.35)
    click(4)
    assert(chat.opacity==.87 and map.opacity==.94)
    pulse(11)
    assert(chat.opacity==.35 and map.opacity==.35)
    core.Client.IsInCombat=function() return true end
    event("PLAYER_REGEN_DISABLED")
    assert(chat.opacity==.87 and map.opacity==.94)
    core.Client.IsInCombat=combat
    event("PLAYER_REGEN_ENABLED")
    map:SetAlpha(.63)
    pulse(.2)
    click(6)
    assert(map.opacity==.63)
    click(5)
    assert(chat.opacity==.87 and not next(native.events) and not native.scripts.OnUpdate)
    env.IsMounted=function() return false end
    env.CharacterFrame=create("Frame")
    local newTexture=env.CharacterFrame.CreateTexture
    function env.CharacterFrame:CreateTexture(...)
        local tex=newTexture(self,...)
        function tex:SetColorTexture(r,g,b,a) self.red=r end
        return tex
    end
    click(7)
    assert(ui.native and ui.native.parts[env.CharacterFrame],table.concat(env.TEST_MESSAGES," / "))
    local border=ui.native.parts[env.CharacterFrame]
    assert(#border==5 and border[1]:IsShown())
    local red=border[5].red
    assert(core.UITheme:SelectPalette("ink"))
    assert(border[5].red==core.UITheme.Colors.accent[1] and red~=border[5].red)
    assert(core.UITheme:SelectPalette("follow") and border[5].red==red)
    env.MailFrame=create("Frame")
    event("ADDON_LOADED","Blizzard_Mail")
    assert(ui.native.parts[env.MailFrame] and border==ui.native.parts[env.CharacterFrame])
    core.Client.IsInCombat=function() return true end
    click(7)
    assert(border[1]:IsShown() and ui.native.events.PLAYER_REGEN_ENABLED)
    core.Client.IsInCombat=combat
    event("PLAYER_REGEN_ENABLED")
    assert(not border[1]:IsShown() and not next(ui.native.events))
    click(7)
    assert(border[1]:IsShown() and ui.native.parts[env.CharacterFrame]==border)
    click(9)
    assert(not ui.native.parts[env.MailFrame][1]:IsShown() and border[1]:IsShown())
    click(9)
    assert(ui.native.parts[env.MailFrame][1]:IsShown())
    click(11)
    click(12)
    assert(panel.stage=="editor" and panel.editor,table.concat(env.TEST_MESSAGES," / "))
    local canvas=panel.editor
    function canvas:GetEffectiveScale() return 1 end
    local x,y=100,200
    env.GetCursorPosition=function() return x,y end
    local function drag(id,dx,dy)
        local handle=canvas.handles[id]
        handle.scripts.OnMouseDown(handle,"LeftButton")
        x,y=x+dx*canvas.scaleFactor,y-dy*canvas.scaleFactor
        handle.scripts.OnUpdate(handle)
        handle.scripts.OnMouseUp(handle)
        assert(not handle.scripts.OnUpdate)
    end
    local before=ui.position("life").gap
    click(8)
    assert(panel.selection=="power")
    click(7)
    assert(panel.selection=="life")
    drag("life",-12,7)
    assert(panel.layoutDraft.life.gap==before+12 and ui.position("life").gap==before)
    click(2)
    drag("power",0,5)
    assert(panel.layoutDraft.power.offset==15 and ui.position("power").offset==10)
    click(5)
    assert(not panel.layoutDraft and ui.position("life").gap==before)
    click(12)
    drag("targetBar",0,12)
    click(3)
    assert(ui.position("targetBar").offset==40)
    click(6)
    assert(ui.position("targetBar").offset==52 and ui.position("targetBar").size==323)
    ui.choose("mixed",false,true)
    assert(not first.life:IsShown() and first.power:IsShown())
    env.UnitPower=function() return 17 end
    event("UNIT_POWER_UPDATE","player")
    assert(first.power.reading==17)
    env.UnitPowerMax=function() return 120 end
    env.UnitPower=function() return 22 end
    event("UNIT_DISPLAYPOWER","player")
    assert(first.power.maximum==120 and first.power.reading==22)
    assert(ui.position("power").offset==10 and ui.position("life").offset==5)
    local playerBar=first.power
    ui.choose("mixed",true,false)
    assert(first.life:IsShown() and not playerBar:IsShown() and not first.events.UNIT_POWER_UPDATE)
    ui.choose("mixed",true,true)
    assert(first.power==playerBar and playerBar:IsShown())
    ui.choose("theme")
    assert(border[5]:IsShown() and not next(state.events))
    assert(not first:IsShown() and not next(first.events))
    ui.choose("off")
    assert(not border[5]:IsShown())
    assert(select(2,core.UITheme:GetSelection())=="ink")
    ui.choose("focus")
    assert(first==ui.hud and first:IsShown())
    env.UnitClass=function() return "Mage","MAGE" end
    env.UnitGroupRolesAssigned=function() return "HEALER" end
    env.IsInInstance=function() return true,"raid" end
    ui.refreshPanel()
    click(10)
    click(4)
    click(9)
    click(12)
    assert(ui.active==2 and ui.hit==1)
    ui.adjust("power","offset",5)
    assert(ui.position("power").offset==15)
    core.Client.IsInCombat=function() return true end
    env.UnitGroupRolesAssigned=function() return "DAMAGER" end
    event("GROUP_ROSTER_UPDATE")
    assert(ui.pending and ui.active==2)
    core.Client.IsInCombat=combat
    event("PLAYER_REGEN_ENABLED")
    assert(ui.active==1 and ui.position("power").offset==10)
    env.UnitGroupRolesAssigned=function() return "HEALER" end
    event("GROUP_ROSTER_UPDATE")
    assert(ui.active==2)
    env.UnitGroupRolesAssigned=function() return "NONE" end
    event("GROUP_ROSTER_UPDATE")
    assert(ui.active==1)
    env.UnitGroupRolesAssigned=function() return "HEALER" end
    click(10)
    click(9)
    click(11)
    click(12)
    assert(ui.store.rules[1].when.zone=="raid" and ui.store.rules[1].when.role=="HEALER")
    assert(ui.active==1 and ui.hit==1)
    click(14)
    assert(ui.active==2 and ui.hit==1)
    click(10)
    click(12)
    assert(ui.active==1 and ui.hit==2)
    env.IsInInstance=function() return false,"none" end
    event("ZONE_CHANGED_NEW_AREA")
    assert(ui.active==1 and not ui.hit)
    env.GetActiveSpecGroup=function() return 2 end
    env.GetActiveTalentGroup=env.GetActiveSpecGroup
    env.C_SpecializationInfo=nil
    env.C_ClassTalents=nil
    click(10)
    click(3)
    click(7)
    click(12)
    assert(ui.active==2 and ui.hit==3)
    env.GetActiveSpecGroup=function() return 1 end
    env.GetActiveTalentGroup=env.GetActiveSpecGroup
    event("ACTIVE_TALENT_GROUP_CHANGED")
    assert(ui.active==1)
    local arcs=ui.hud
    local function preset(index,key,palette)
        click(1)
        click(5)
        click(index)
        assert(panel.key==key)
        click(25)
        assert(ui.db.preset==key and select(2,core.UITheme:GetSelection())==palette)
        assert(ui.hud:IsShown() and ui.hud.life.reading==secret)
    end
    local loaded={}
    env.C_AddOns={IsAddOnLoaded=function(name) return loaded[name] end}
    local function original(parent)
        local frame=env.CreateFrame("Frame",nil,parent or env.UIParent)
        frame:SetPoint("CENTER",env.UIParent,"CENTER",10,20)
        frame:SetSize(180,78)
        return frame
    end
    env.ChatFrame1=original()
    env.ChatFrame1:SetPoint("TOPLEFT",env.UIParent,"TOPLEFT",25,-40)
    env.MinimapCluster=original()
    env.Minimap=original(env.MinimapCluster)
    local action=original()
    env[target=="Forever" and "MainActionBar" or "MainMenuBar"]=action
    env.ActionButton1=original(action)
    local function point(f) return f:GetPoint(1) end
    local tracker,party,raid=original(),original(),original()
    local trackerID=target=="Mists" and "WatchFrame" or "ObjectiveTrackerFrame"
    env[trackerID],env.PartyFrame,env.CompactRaidFrameContainer=tracker,party,raid
    local unit=original(party)
    local function heal() end
    unit:SetScript("OnClick",heal)
    local group="solo"
    env.IsInGroup=function() return group~="solo" end
    env.IsInRaid=function() return group=="raid" end
    assert(ui.text("EDGE_BUFF")== (late and "Player buffs" or "玩家增益"))
    local native={}
    for key,id in pairs(ui.combatFrames) do
        native[key]=original()
        env[id]=native[key]
    end
    local plate=original()
    env.issecretvalue=function(v) return target=="Forever" and v==secret end
    local hostile=true
    env.UnitCanAttack=function() return hostile end
    env.C_NamePlate={GetNamePlateForUnit=function() return plate end}
    env.UnitExists=function() return true end
    if not ui.db.targetBar then click(3) end
    assert(ui.targetBar:IsShown())
    click(13)
    for i=1,15 do click(i) end
    assert(not ui.db.edges.CHAT and point(action)=="CENTER" and point(tracker)=="CENTER")
    click(17)
    assert(not ui.targetBar:IsShown() and ui.db.targetBar and not next(ui.targetBar.events))
    assert(point(native.BUFF)=="TOPRIGHT" and select(5,point(native.DEBUFF))<select(5,point(native.BUFF)))
    assert(select(4,point(native.TARGET))<0 and select(4,point(native.FOCUS))>0)
    assert(select(5,point(native.WARNING))>select(5,point(native.ERRORS)))
    assert(select(4,point(native.BOSS))<select(4,point(tracker)))
    local marker=ui.plateMarker
    assert(marker:IsShown() and select(2,marker:GetPoint(1))==plate and point(plate)=="CENTER")
    hostile=false
    event("PLAYER_TARGET_CHANGED")
    assert(not marker:IsShown())
    hostile=secret
    if target=="Forever" then
        event("PLAYER_TARGET_CHANGED")
        assert(not marker:IsShown())
    end
    hostile=true
    event("NAME_PLATE_UNIT_ADDED","nameplate1")
    assert(marker:IsShown())
    event("NAME_PLATE_UNIT_REMOVED","nameplate1")
    plate=nil
    marker.scripts.OnUpdate(marker,.01)
    assert(not marker:IsShown() and not marker.scripts.OnUpdate)
    plate=original()
    event("PLAYER_TARGET_CHANGED")
    assert(select(2,marker:GetPoint(1))==plate)
    function plate:IsForbidden() return true end
    event("PLAYER_TARGET_CHANGED")
    assert(not marker:IsShown())
    plate=original()
    event("PLAYER_TARGET_CHANGED")
    assert(marker:IsShown())
    loaded.Plater,loaded.ShadowedUnitFrames=true,true
    event("ADDON_LOADED","Plater")
    assert(not marker:IsShown() and not next(marker.events))
    assert(point(native.FOCUS)=="CENTER" and point(native.TARGET)=="CENTER" and ui.targetBar:IsShown())
    loaded.Plater,loaded.ShadowedUnitFrames=nil,nil
    event("PLAYER_ENTERING_WORLD")
    assert(marker:IsShown() and not ui.targetBar:IsShown())
    env.ArenaEnemyFrames=original()
    event("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    assert(point(native.BOSS)=="CENTER")
    env.ArenaEnemyFrames:Hide()
    event("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    assert(point(native.BOSS)=="TOPRIGHT")
    assert(point(tracker)=="TOPRIGHT" and point(party)=="CENTER" and point(raid)=="CENTER")
    group="party"
    event("GROUP_ROSTER_UPDATE")
    assert(ui.edges.held.PARTY.frame==party and point(party)=="TOPLEFT")
    assert(unit:GetParent()==party and unit:GetScript("OnClick")==heal and point(unit)=="CENTER")
    core.Client.IsInCombat=function() return true end
    group="raid"
    event("GROUP_ROSTER_UPDATE")
    assert(point(party)=="TOPLEFT" and point(raid)=="CENTER")
    core.Client.IsInCombat=combat
    event("PLAYER_REGEN_ENABLED")
    assert(point(party)=="CENTER" and point(raid)=="TOPLEFT")
    party:Hide()
    group="party"
    event("GROUP_ROSTER_UPDATE")
    assert(ui.edges.held.PARTY.frame==raid and not ui.edges.held.RAID)
    group="raid"
    event("GROUP_ROSTER_UPDATE")
    assert(ui.edges.held.RAID.frame==raid and not ui.edges.held.PARTY)
    group="solo"
    event("GROUP_ROSTER_UPDATE")
    assert(point(raid)=="CENTER" and not ui.edges.held.RAID)
    group="party"
    party:Show()
    env.CompactPartyFrame=original()
    event("GROUP_ROSTER_UPDATE")
    assert(point(env.CompactPartyFrame)=="TOPLEFT" and point(party)=="CENTER")
    loaded.Cell,loaded.Questie=true,true
    event("ADDON_LOADED","Cell")
    assert(point(env.CompactPartyFrame)=="CENTER" and point(tracker)=="CENTER")
    loaded.Cell,loaded.Questie=nil,nil
    env.CompactPartyFrame:Hide()
    event("GROUP_ROSTER_UPDATE")
    assert(point(party)=="TOPLEFT")
    tracker:Hide()
    event("QUEST_LOG_UPDATE")
    assert(point(tracker)=="CENTER" and not tracker:IsShown())
    tracker:Show()
    tracker:SetPoint("BOTTOMRIGHT",env.UIParent,"BOTTOMRIGHT",0,12)
    event("QUEST_LOG_UPDATE")
    assert(not ui.edges.held.QUEST and tracker:GetNumPoints()==2)
    tracker:ClearAllPoints()
    tracker:SetPoint("CENTER",env.UIParent,"CENTER",10,20)
    tracker:SetHeight(990)
    event("QUEST_WATCH_UPDATE")
    assert(point(tracker)=="CENTER")
    tracker:SetHeight(300)
    event("QUEST_LOG_UPDATE")
    assert(point(tracker)=="TOPRIGHT")
    assert(ui.db.edges.CHAT and ui.edges.held.CHAT and env.ChatFrame1:GetNumPoints()==2)
    assert(point(action)=="BOTTOM" and select(5,point(action))==38)
    assert(point(env.MinimapCluster)=="TOPLEFT" and not ui.edges.meter)
    local center=env.MinimapCluster.GetCenter
    function env.MinimapCluster:GetCenter() return 90,930 end
    local origin,x0,y0=ui.edgePreview("MAP",env.MinimapCluster,"focus",false)
    assert(origin=="CENTER" and x0==-300 and y0==-100)
    env.MinimapCluster.GetCenter=center
    assert(point(env.ActionButton1)=="CENTER")
    local stats=original()
    env[ui.meterWindows[1]]=stats
    event("ADDON_LOADED","Meter")
    local lines=ui.edges.lines[stats]
    assert(ui.edges.meter==stats and point(stats)=="CENTER" and lines[1]:IsShown())
    event("ADDON_LOADED","Other")
    assert(lines==ui.edges.lines[stats])
    core.Client.IsInCombat=function() return true end
    click(8)
    assert(point(action)=="BOTTOM" and ui.edges.events.PLAYER_REGEN_ENABLED)
    core.Client.IsInCombat=combat
    event("PLAYER_REGEN_ENABLED")
    assert(point(action)=="CENTER" and not lines[1]:IsShown())
    assert(point(env.ChatFrame1)=="CENTER" and env.ChatFrame1:GetPoint(2)=="TOPLEFT")
    click(8)
    assert(point(action)=="BOTTOM" and lines[1]:IsShown())
    loaded.Dominos=true
    event("ADDON_LOADED","Dominos")
    assert(point(action)=="CENTER" and not ui.edges.held.ACTIONS)
    loaded.Dominos=nil
    event("PLAYER_ENTERING_WORLD")
    assert(point(action)=="BOTTOM")
    click(1)
    click(5)
    click(1)
    click(5)
    assert(screen.preview.edges.MAP:GetPoint(1)=="TOPRIGHT" and point(env.MinimapCluster)=="TOPLEFT")
    assert(screen.preview.edges.STATS:IsShown())
    assert(screen.preview.edges.FOCUS:IsShown() and screen.preview.plate[1]:IsShown() and not screen.preview.targetBar:IsShown())
    assert(screen.preview.edges.PARTY:IsShown() and not screen.preview.edges.RAID:IsShown())
    assert(screen.preview.edges.QUEST:IsShown() and select(5,point(screen.preview.edges.QUEST))==-220)
    nav[2].scripts.OnClick()
    click(24)
    click(5)
    click(2)
    click(25)
    preset(1,"balanced","jade")
    assert(point(env.MinimapCluster)=="TOPRIGHT" and select(5,point(action))==52)
    assert(select(5,point(party))==-136 and select(5,point(tracker))==-220)
    assert(select(5,point(native.TARGET))==-26)
    assert(ui.hud~=arcs and not arcs:IsShown() and not next(arcs.events))
    local bars=ui.hud
    local anchor,x,y,w,h=ui.geometry("life")
    assert(anchor=="CENTER" and x==-158 and y==128 and w==228 and h==22)
    ui.adjust("life","gap",5)
    preset(3,"immersive","pandaria")
    assert(point(env.MinimapCluster)=="TOPLEFT" and select(5,point(action))==24)
    assert(select(5,point(party))==-206 and select(5,point(tracker))==-130)
    party:SetHeight(340)
    event("GROUP_ROSTER_UPDATE")
    assert(select(4,point(party))>270)
    party:SetHeight(78)
    event("GROUP_ROSTER_UPDATE")
    assert(select(4,point(party))==18)
    assert(select(5,point(native.TARGET))==-12)
    assert(ui.hud==bars and ui.geometry("life")=="LEFT")
    preset(4,"classic","heritage")
    assert(point(env.MinimapCluster)=="TOPRIGHT" and select(5,point(action))==8)
    assert(select(5,point(party))==-222 and select(5,point(tracker))==-244)
    assert(select(5,point(native.TARGET))==-38)
    assert(ui.geometry("life")=="TOPLEFT" and ui.geometry("targetBar")=="TOPLEFT")
    preset(1,"balanced","jade")
    assert(ui.position("life").gap==163)
    click(1)
    click(3)
    click(4)
    assert(panel.preview.chip:IsShown() and not panel.preview.life:IsShown())
    click(7)
    for _,f in pairs(native) do assert(point(f)=="CENTER") end
    assert(not marker:IsShown())
    assert(point(tracker)=="CENTER" and point(party)=="CENTER" and point(raid)=="CENTER")
    assert(ui.db.mode=="theme" and ui.db.preset=="balanced" and ui.db.themePreset=="classic")
    assert(ui.position("life").gap==163 and select(2,core.UITheme:GetSelection())=="heritage")
    preset(2,"focus","air")
    action:ClearAllPoints()
    action:SetPoint("RIGHT",env.UIParent,"RIGHT",-80,0)
    event("ADDON_LOADED","AnotherManager")
    assert(ui.edges.yielded.ACTIONS and point(action)=="RIGHT")
    ui.choose("off")
    assert(point(action)=="RIGHT" and not lines[3]:IsShown() and not next(ui.edges.events))
    ui.choose("focus")
    assert(ui.hud==arcs and not bars:IsShown() and ui.position("power").offset==10)
    -- Exercise the actual standalone flow without touching the user's addon list.
    local savedStore=ui.copyProfile(ui.store)
    local buttons=ui.wizard.buttons
    local function press(id)
        local b=buttons[id]
        assert(b and b:IsShown(),id)
        b.scripts.OnClick(b)
    end
    local disabled,reloads={},0
    env.UnitGUID=function() return "Player-test" end
    env.C_AddOns.GetAddOnEnableState=function(id,who)
        assert(who=="Player-test")
        return disabled[id] and 0 or 2
    end
    env.C_AddOns.DisableAddOn=function(id,who)
        assert(who=="Player-test")
        disabled[id]=true
    end
    env.C_AddOns.EnableAddOn=function(id) disabled[id]=nil end
    env.C_AddOns.SaveAddOns=function() end
    env.ReloadUI=function() reloads=reloads+1 end
    loaded.Questie,loaded.EllesmereUIActionBars=true,true
    loaded.EllesmereUIUnitFrames=true
    assert(#ui.conflicts()==3)
    for _,id in ipairs({"Prat-3.0","SexyMap","EllesmereUIDataBars","EllesmereUIResourceBars","Cell","Plater"}) do loaded[id]=true end
    ui.setup()
    press("review")
    assert(not buttons.apply or not buttons.apply:IsShown())
    press("continue")
    press("cancel")
    for _,id in ipairs({"Prat-3.0","SexyMap","EllesmereUIDataBars","EllesmereUIResourceBars","Cell","Plater"}) do loaded[id]=nil end
    ui.setup()
    press("classic")
    assert(ui.wizard.preview.edges.ACTIONS:IsShown())
    press("review")
    press("row1")
    press("confirm")
    assert(not next(disabled))
    press("back")
    press("cancel")
    assert(not next(disabled) and ui.db.preset=="focus")
    ui.setup()
    press("review")
    press("row1")
    press("confirm")
    local save=env.C_AddOns.SaveAddOns
    env.C_AddOns.SaveAddOns=function() error("failed") end
    press("apply")
    assert(not next(disabled) and reloads==0 and ui.wizard:IsShown())
    env.C_AddOns.SaveAddOns=save
    press("apply")
    assert(disabled.EllesmereUIActionBars and not disabled.Questie and reloads==1)
    assert(not ui.edges.held.QUEST and not ui.edges.held.TARGET)
    loaded.Questie,loaded.EllesmereUIActionBars,loaded.EllesmereUIUnitFrames=nil,nil,nil
    env.PlayerFrame=original()
    env.GetGameTime=function() return 9,5 end
    env.GetMinimapZoneText=function() return "Temple" end
    env.GetNetStats=function() return 0,0,42,55 end
    env.GetFramerate=function() return 60 end
    env.GetRealZoneText=env.GetMinimapZoneText
    env.GetMoney=function() return 345000 end
    env.ChatFrame1Tab=original()
    env.ChatFrame1Tab:SetText("Guild")
    env.C_QuestLog={
        GetNumQuestWatches=function() return 12 end,
        GetQuestIDForQuestWatchIndex=function(i) return i end,
        GetTitleForQuestID=function(i) return "Watch "..i end,
        GetQuestObjectives=function() return {{text="1 / 2"}} end,
    }
    env.IsInInstance=function() return false end
    env.C_UnitAuras={GetAuraDataByIndex=function() return {name="Debuff",applications=1} end}
    env.UnitClassification=function() return "elite" end
    for i=2,12 do env["ActionButton"..i]=original(action) end
    unit.unit="party1"
    env[ui.meterWindows[1]:sub(1,-2).."3"]=original()
    local third=env[ui.meterWindows[1]:sub(1,-2).."3"]
    for _,key in ipairs(ui.order) do
        ui.setup()
        press(key)
        press("review")
        press("apply")
        assert(ui.db.preset==key and ui.db.edges.complete and ui.edges.held.PLAYER)
        assert(ui.edges.lines[third][3]:IsShown() and lines[1]:IsShown())
        assert(ui.edges.surfaces[env.Minimap][1]:IsShown())
        local e=ui.edges
        local _,_,castY=ui.geometry("castBar")
        local _,_,classY=ui.geometry("classBar")
        assert(castY>classY and castY<env.UIParent:GetHeight()/2)
        event("UI_SCALE_CHANGED")
        assert(e.cards[native.TARGET].health.reading==secret)
        assert(e.cards[native.TARGET].aura:GetText()=="Debuff")
        assert(e.cards[native.FOCUS].name:GetText()=="Test unit")
        assert(e.cards[unit].unit=="party1" and unit:GetScript("OnClick")==heal)
        assert(e.mapFooter.time:GetText()=="09:05" and e.strip.text:GetText():find("34"))
        assert(e.tabs[env.ChatFrame1Tab].caption:GetText()=="Guild")
        assert(e.actionLayout and select(2,point(env.ActionButton12))==e.actionDock)
        local q=assert(e.questPanel)
        assert(q:IsShown() and q.lines[1]:GetText()=="Watch 1" and not tracker:IsShown())
        q:Fire("OnMouseWheel",-1)
        assert(q.lines[1]:GetText()=="1 / 2")
        q:Fire("OnMouseWheel",1)
        q.toggle:Fire("OnClick")
        assert(not q:IsShown() and tracker:IsShown())
        q.restore:Fire("OnClick")
        assert(q:IsShown() and not tracker:IsShown())
        env.IsInInstance=function() return true,"party" end
        event("QUEST_LOG_UPDATE")
        assert(not q:IsShown() and tracker:IsShown())
        env.IsInInstance=function() return false end
        event("QUEST_LOG_UPDATE")
        assert(q:IsShown() and not tracker:IsShown())
        assert(reloads==1)
    end
    env[ui.meterWindows[1]]=nil
    env[ui.meterWindows[1]:sub(1,-2).."3"]=nil
    if target=="Forever" then
        env.Enum.DamageMeterSessionType={Current=1}
        env.Enum.DamageMeterType={DamageDone=1,HealingDone=2}
        env.C_DamageMeter={GetCombatSessionFromType=function(_,kind)
            return {combatSources={{name="Player",totalAmount=kind*25}}}
        end}
    else
        env.bit={band=function() return 1 end}
        env.COMBATLOG_OBJECT_AFFILIATION_MINE=1
        env.CombatLogGetCurrentEventInfo=function() return 0,"SWING_DAMAGE",false,"guid","Player",1,0,nil,nil,0,0,25 end
    end
    event("PLAYER_ENTERING_WORLD")
    local meter=assert(ui.edges.session)
    if target=="Mists" then event("COMBAT_LOG_EVENT_UNFILTERED") end
    meter:Fire("OnUpdate",1)
    assert(meter.rows[1].reading==25 and meter.rows[1].who:GetText()=="Player")
    meter.switch:Fire("OnClick")
    if target=="Forever" then assert(meter.rows[1].reading==50) end
    loaded.Questie=true
    local originalID=core.Characters.GetCurrentID
    core.Characters.GetCurrentID=function() return "character-A" end
    assert(ui.needsReview())
    ui.setup(nil,true)
    press("apply")
    assert(not ui.needsReview())
    core.Characters.GetCurrentID=function() return "character-B" end
    assert(ui.needsReview())
    core.Characters.GetCurrentID=originalID
    loaded.Questie=nil
    ui.choose("off")
    assert(not ui.edges.surfaces[env.Minimap][1]:IsShown() and not ui.edges.lines[third][1]:IsShown())
    assert(point(env.PlayerFrame)=="CENTER")
    assert(not ui.edges.cards[native.TARGET]:IsShown() and not meter:IsShown())
    assert(tracker:IsShown() and point(env.ActionButton12)=="CENTER")
    assert(not ui.edges.tabs[env.ChatFrame1Tab]:IsShown())
    ui.store=savedStore
    return ui
end
for _,target in ipairs({"Mists","Forever"}) do
    setup(target,target=="Mists" and "Forever" or "Mists")
    setup(target,target,nil,true)
    setup(target,target,nil,"palette")
    setup(target,target,nil,"characters")
    local old=setup(target,target,{schema=1,target=target,mode="mixed",life=true,paused=true})
    assert(not old.db.classBar and not old.db.castBar and not old.db.targetBar)
    assert(old.store.schema==2 and old.store.paused and old.db.life and not old.hud)
    setup(target,target,{schema=1,target="Other",mode="off"})
    local upgrade=setup(target,target,{schema=1,target=target,mode="focus",preset="focus"})
    assert(upgrade.wizard:IsShown() and upgrade.db.preset=="focus")
    local off=setup(target,target,{schema=1,target=target,mode="off"})
    assert(not off.hud)
    setup(target,target,nil,nil,true)
    local ui=setup(target,target)
    local restored=setup(target,target,ui.store)
    assert(not restored.wizard)
    assert(restored.hud:IsShown() and restored.position("power").offset==10)
    print(target.." Focus integration PASS")
end
