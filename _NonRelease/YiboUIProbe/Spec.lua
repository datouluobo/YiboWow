-- Offline Lua 5.1 only. Run from the repository root. No client TOC loads this file.
local path="_NonRelease/YiboUIProbe/"
local addon="YiboUIProbe"
local function loadProbe(target, project, saved, locale)
    local env=setmetatable({WOW_PROJECT_ID=project,WOW_PROJECT_MISTS_CLASSIC=19,WOW_PROJECT_CAMELOT=23,
        SlashCmdList={}, Enum={PowerType={Energy=3}}, now=0, cursor=0, text={}, nframes=0},{__index=_G})
    env._G=env
    if saved then env["YiboUIProbe"..target.."DB"]=saved end
    local function nop() end
    local methods={}
    for k in ("SetClipsChildren SetOrientation SetStatusBarTexture SetStatusBarColor SetMinMaxValues SetShown SetPoint ClearAllPoints SetAllPoints SetSize SetWidth SetColorTexture SetRotation SetTexture AddMaskTexture SetText SetThickness SetStartPoint SetEndPoint SetGradientAlpha"):gmatch("%S+") do methods[k]=nop end
    function methods:RegisterEvent(e) self.events[e]=true end
    function methods:IsEventRegistered(e) return self.events[e] end
    function methods:UnregisterAllEvents() self.events={} end
    function methods:UnregisterEvent(e) self.events[e]=nil end
    function methods:SetScript(k,fn) self[k]=fn end
    function methods:GetEffectiveScale() return 1 end
    function methods:IsVisible() return self.shown end
    function methods:GetName() return self.name end
    function methods:GetPoint() return "CENTER",nil,"CENTER",0,0 end
    function methods:GetWidth() return 100 end
    function methods:GetHeight() return 50 end
    function methods:GetObjectType() return "Frame" end
    function methods:GetCenter() return 500,500 end
    function methods:EnableMouse(on) assert(not on) end
    function methods:Show() self.shown=true end
    function methods:Hide() self.shown=false end
    function methods:SetAlpha(v) self.alpha=v end
    local function object() return setmetatable({events={}},{__index=methods}) end
    function methods:SetValue(v) self.value=v end
    function methods:SetPoint(point,anchor,edge) self.anchor=anchor;self.edge=edge end
    function methods:SetClipsChildren(enabled) self.clipped=enabled end
    function methods:SetShown(enabled) self.shown=enabled end
    function methods:GetStatusBarTexture() return self end
    function methods:AddMaskTexture() self.masked=true end
    methods.CreateTexture=object
    methods.CreateFontString=object
    methods.CreateLine=object
    methods.CreateMaskTexture=object
    env.UIParent=object()
    env.PlayerFrame=object()
    env.PlayerFrame.shown=true
    env.statusBars={}
    env.CreateFrame=function(kind,_,parent)
        env.nframes=env.nframes+1
        local f=object()
        f.parent=parent
        if kind=="StatusBar" then table.insert(env.statusBars,f) end
        return f
    end
    env.GetLocale=function() return locale or "zhCN" end
    env.print=function(msg) table.insert(env.text,msg) end
    env.DEFAULT_CHAT_FRAME={AddMessage=function(_,msg) env.print(msg) end}
    env.GetTime=function() return env.now end
    env.GetCursorPosition=function() return env.cursor,500 end
    env.time=os.time
    env.GetBuildInfo=function() return "test","1234","",target=="Mists" and 50504 or 16001 end
    env.UnitClass=function() return "test","MONK" end
    env.IsInInstance=function() return false,"none" end
    env.InCombatLockdown=function() return env.combat end
    env.UnitHealth=function() return 66 end
    env.UnitHealthMax=function() return 100 end
    env.UnitExists=function(id) return id=="player" end
    env.UnitPowerType=function() return 3,"ENERGY" end
    env.UnitPowerMax=function() return 100 end
    env.UnitPower=function() return 40 end
    env.UnitGetTotalAbsorbs=function() return 7 end
    env.C_EventUtils={IsEventValid=function(e) return e~="PLAYER_SPECIALIZATION_CHANGED" end}
    env.C_AddOns={GetAddOnMetadata=function(n,k) if n==addon and k=="X-Yibo-Target" then return target end end}
    local ns={}
    local toc=path..addon..(target=="" and "" or "_"..target)..".toc"
    local files={}
    for line in io.lines(toc) do
        local file=line:match("^([^#].-%.lua)")
        if file then files[#files+1]=file:gsub("\\","/") end
        if line:match("^## SavedVariables:") then assert(line:find(addon..target.."DB")) end
    end
    local function load()
        for _,f in ipairs(files) do setfenv(assert(loadfile(path..f)),env)(addon,ns) end
    end
    load()
    if ns.frame then
        load()
        assert(env.nframes==1)
        function env.fire(e,arg)
            if ns.frame.events[e] then ns.frame:OnEvent(e,arg) end
        end
        env.fire("ADDON_LOADED",addon)
        env.fire("PLAYER_LOGIN")
        function env.step(n)
            for i=1,n do env.now=env.now+.25;ns.frame:OnUpdate(.25) end
        end
        env.cmd=env.SlashCmdList.YIBOUIPROBE
    end
    return env,ns
end
for _,target in ipairs({"Mists","Forever"}) do
    local id=target=="Mists" and 19 or 23
    local dbName=addon..target.."DB"
    local bad=loadProbe(target,42-id)
    assert(not bad[dbName] and bad.nframes==0 and not bad.SLASH_YIBOUIPROBE1)
    local env,ns=loadProbe(target,id)
    assert(env.SLASH_YIBOUIPROBE1=="/yuip" and not env[dbName].active)
    if target=="Forever" then
        local secret = setmetatable({}, {__mul=function() error("restricted") end})
        env.issecretvalue=function(x) return x==secret end
        env.UnitHealth=function() return secret end
    else
        env.C_SpecializationInfo={GetSpecialization=function() return 2 end,GetActiveSpecGroup=function() return 1 end}
    end
    env.cmd("start")
    local s=ns.session
    env.step(8);env.cursor=500;env.step(8);env.cursor=0;env.step(85)
    assert(s.enters==1 and s.leaves==1 and s.graphics.mask and s.graphics.line and #s.phases==4)
    assert(not ns.mode and s.frames.PlayerFrame.opens==1 and s.toc==target)
    assert(s.registered.PLAYER_SPECIALIZATION_CHANGED==false)
    env.fire("UNIT_ABSORB_AMOUNT_CHANGED","player")
    env.fire("UNIT_HEALTH","player")
    assert(s.peaks.UNIT_ABSORB_AMOUNT_CHANGED==7 and (target=="Mists" and s.peaks.minHP==66 or target=="Forever" and s.peaks.minHP==nil))
    if target=="Forever" then
        assert(s.restrictions["rest.UnitHealth.restricted"] and s.restrictedHP and s.nativeAccepted and not s.numericHP and not s.samples[1].units.player.hp)
    else
        assert(s.numericHP and s.samples[1].profile.spec==2)
    end
    env.fire("ADDON_ACTION_BLOCKED","testAddon")
    assert(s.blockSources.testAddon==1)
    env.combat=true;env.fire("PLAYER_REGEN_DISABLED");env.cmd("demo")
    assert(not ns.mode and s.frames.PlayerFrame.combat)
    env.combat=false;env.fire("PLAYER_REGEN_ENABLED")
    env.PlayerFrame:Hide();env.step(5);env.PlayerFrame:Show();env.step(5)
    assert(s.frames.PlayerFrame.opens==2)
    for i=1,250 do env.fire("PLAYER_TARGET_CHANGED") end
    env.cmd("mark")
    env.cmd("status")
    assert(#s.marks==1 and #s.samples==120 and #s.timeline==240)
    assert(s.marks[1].powers.Energy[2]==40 and not next(s.errors))
    env.fire("PLAYER_LOGOUT")
    assert(s.finish=="logout" and env[dbName].active)
    local resumed,ns2=loadProbe(target,id,env[dbName],"enUS")
    assert(ns2.session and #env[dbName].runs==2)
    resumed.cmd("stop")
    assert(not env[dbName].active and not ns2.frame.OnUpdate and not next(ns2.frame.events))
    resumed.cmd("start");resumed.cmd("stop")
    assert(#env[dbName].runs==3 and not next(env[dbName].runs[3].errors))
    local own,other={},{}
    if target=="Forever" then
        assert(ns.predictionMode=="total")
        env.UnitGetIncomingHeals=function() return own end
        local total,zero=ns.predict()
        assert(total==own and zero==0)
        env.CreateUnitHealPredictionCalculator=function()
            return {GetIncomingHeals=function() return {},own,other end}
        end
        env.UnitGetDetailedHealPrediction=function(unit,source,calc)
            assert(unit=="player" and source=="player" and calc.GetIncomingHeals)
        end
        local chunk=assert(loadfile(path.."Forever/Target.lua"))
        setfenv(chunk,env)(addon,ns)
    end
    env.cmd("bars")
    local run=ns.session
    local b=env.statusBars
    env.step(1)
    assert(b[6].masked and b[7].masked and b[6].value==50 and b[7].value==25)
    assert(run.version=="0.3.0" and b[9].parent.clipped and b[9].parent.shown)
    assert(b[9].anchor==b[6] and b[10].anchor==b[9] and b[9].edge=="TOPLEFT")
    assert(b[8].masked and b[9].masked and b[10].masked)
    assert(b[9].value==20 and b[10].value==15 and not next(run.bars.setupFailed))
    env.step(24)
    assert(b[6].value==60 and b[7].value==75 and b[4].value==10 and b[5].value==50 and b[9].value==15 and b[10].value==35)
    env.step(24)
    assert(b[6].value==19 and b[7].value==100)
    assert(b[8].value==25 and b[9].value==0 and b[10].value==0)
    env.UnitGetIncomingHeals=function(_,source) return source and 8 or 20 end
    env.step(24)
    assert(b[6].value==env.UnitHealth() and b[7].value==40 and run.bars.accepted["rest.Left"])
    env.combat=true
    env.step(1)
    assert(run.bars.accepted["combat.prediction"] and b[8].value==7)
    if target=="Forever" then
        assert(b[9].value==own and b[10].value==other)
    else
        assert(b[9].value==8 and b[10].value==12)
    end
    assert(not next(run.bars.failed))
    env.UnitGetIncomingHeals=function(_,source) if not source then return 12 end end
    own,other=0,12
    env.step(1)
    assert(b[9].value==0 and b[10].value==12)
    local predict=ns.predict
    ns.predict=function() error("test unavailable") end
    env.step(1)
    assert(not b[9].parent.shown and b[6].shown and b[7].shown and run.bars.failed["combat.prediction"]==1)
    ns.predict=predict
    env.step(1)
    assert(b[9].parent.shown)
    env.combat=false
    env.cmd("bars")
    env.step(1)
    assert(#b==10 and run.bars.attempts==2 and b[9].value==20)
    assert(run.bars.accepted["combat.Right"] and run.bars.accepted["combat.incoming"])
    env.cmd("stop")
    assert(not ns.barsActive and not ns.frame.OnUpdate and not next(run.errors))
    print(target.." PASS: bars, phases, combat, stop")
    print(target.." PASS: target, TOC, samples, visuals, wake, limits, resume, stop")
end
local hint=loadProbe("",0)
assert(hint.nframes==0 and #hint.text==1 and not hint.SLASH_YIBOUIPROBE1)
print("Hint PASS")
