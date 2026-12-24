local addon, ns = ...
if not ns.target or ns.frame then return end
local frame = CreateFrame("Frame")
ns.frame = frame
local db, started, pending, scan, ticker, visualStart, lastPaint
local locale = GetLocale()
local zh = locale == "zhCN" or locale == "zhTW"
local messages = {
    bar1={"模拟  生命 50 + 自疗 20 + 队友 15","Sample  HP 50 + self 20 + others 15"},
    bar2={"模拟  生命 60 + 自疗 15 + 队友 35  裁到满血","Sample  HP 60 + self 15 + others 35  capped"},
    bar3={"模拟  取消治疗  生命 19  护盾 25","Sample  cancelled  HP 19  shield 25"},
    bar4={"实时  左生命 / 右资源    /yuip stop","Live  Left HP / Right power    /yuip stop"},
    bars={"18 秒后自动切为实测。请对照弧条和横条，完成后 /yuip stop。","Live after 18 s. Compare arcs and bars. Finish with /yuip stop."},
    help={"弧条 /yuip bars  |  开始 /yuip start  |  演示 /yuip demo  |  现场记录 /yuip mark  |  状态 /yuip status  |  停止 /yuip stop",
        "Arcs /yuip bars  |  Begin /yuip start  |  Show /yuip demo  |  Capture /yuip mark  |  Status /yuip status  |  End /yuip stop"},
    active={"记录中。现在可以正常游戏，完成后输入 /yuip stop。","Recording. Play normally and finish with /yuip stop."},
    idle={"未在记录。使用 /yuip start。","Idle. Use /yuip start."},
    demo={"每 6 秒换一档。请将鼠标移出再移回屏幕右侧的青色区域。24 秒后自动隐藏。","Each sample lasts 6 s. Leave and re-enter the teal area on the right. Auto-hide after 24 s."},
    mark={"已记录当前界面。","Captured current state."},
    stop={"记录已停止。请 /reload 或正常退出以写入存档。","Stopped. Use /reload or quit normally to save."},
    wake={"唤醒区 · 移出再移入","Wake · leave and return"},
    legend={"生命 / 蓝色吸收 / 浅色预计治疗","Health / blue shield / pale incoming heal"},
    native={"生命值受限 · 仅试原生条","Restricted health · native bar only"},
    missing={"生命值不可用","Health unavailable"},
    live={"实测","Live"}, sample={"模拟","Sample"},
    stats={"%s  快照 %d  框体 %d  战斗 %d  唤醒 %d/%d  异常 %d",
        "%s  snapshots %d  frames %d  fights %d  hover %d/%d  errors %d"},
    combat={"请脱战后开始演示。","Start the demo out of combat."},
    errors={"有采集异常，已记入报告。","Capture errors recorded."},
    coverage={"已观察 + / 未遇到 -（本段）  演示%s  唤醒%s  目标%s  焦点%s  骑乘%s  商业%s  战斗%s  标记%d",
        "Seen + / not seen - (this run)  Demo%s  Hover%s  Target%s  Focus%s  Mount%s  Trade%s  Combat%s  Marks%d"},
    unavailable={"命令冲突，探针未启动。","Slash command conflict. Probe inactive."}
}
function ns.text(key) return messages[key][zh and 1 or 2] end
local function say(key,...)
    local msg = ns.text(key)
    if select("#",...)>0 then msg = string.format(msg,...) end
    print("|cff20e070[YiboUIProbe]|r "..msg)
end
local events = [[ADDON_LOADED PLAYER_ENTERING_WORLD PLAYER_LOGOUT PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED
PLAYER_TARGET_CHANGED PLAYER_FOCUS_CHANGED UPDATE_MOUSEOVER_UNIT PLAYER_ROLES_ASSIGNED
GROUP_ROSTER_UPDATE UPDATE_INSTANCE_INFO ZONE_CHANGED ZONE_CHANGED_NEW_AREA ZONE_CHANGED_INDOORS
PLAYER_MOUNT_DISPLAY_CHANGED PLAYER_UPDATE_RESTING PLAYER_DEAD PLAYER_ALIVE PLAYER_UNGHOST
UNIT_ENTERED_VEHICLE UNIT_EXITED_VEHICLE UPDATE_OVERRIDE_ACTIONBAR UPDATE_VEHICLE_ACTIONBAR
ACTIONBAR_PAGE_CHANGED UPDATE_EXTRA_ACTIONBAR PLAYER_TOTEM_UPDATE UNIT_PET UNIT_DISPLAYPOWER
UNIT_POWER_UPDATE UNIT_HEALTH UNIT_ABSORB_AMOUNT_CHANGED UNIT_HEAL_PREDICTION UNIT_HEAL_ABSORB_AMOUNT_CHANGED
UNIT_SPELLCAST_START UNIT_SPELLCAST_INTERRUPTED UNIT_SPELLCAST_CHANNEL_START
UNIT_AURA UNIT_THREAT_SITUATION_UPDATE NAME_PLATE_UNIT_ADDED NAME_PLATE_UNIT_REMOVED
ENCOUNTER_START ENCOUNTER_END INSTANCE_ENCOUNTER_ENGAGE_UNIT UPDATE_BATTLEFIELD_STATUS
CHAT_MSG_WHISPER CHAT_MSG_BN_WHISPER PARTY_INVITE_REQUEST READY_CHECK
MAIL_SHOW MAIL_CLOSED BANKFRAME_OPENED BANKFRAME_CLOSED GUILDBANKFRAME_OPENED GUILDBANKFRAME_CLOSED
MERCHANT_SHOW MERCHANT_CLOSED TRADE_SHOW TRADE_CLOSED AUCTION_HOUSE_SHOW AUCTION_HOUSE_CLOSED
TRADE_SKILL_SHOW TRADE_SKILL_CLOSE GOSSIP_SHOW GOSSIP_CLOSED QUEST_DETAIL QUEST_FINISHED
TAXIMAP_OPENED LOOT_OPENED LOOT_CLOSED PLAYER_EQUIPMENT_CHANGED
UI_SCALE_CHANGED DISPLAY_SIZE_CHANGED ADDON_ACTION_BLOCKED ADDON_ACTION_FORBIDDEN
CINEMATIC_START CINEMATIC_STOP PLAYER_CONTROL_LOST PLAYER_CONTROL_GAINED]]
local function count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end
function ns.elapsed() return math.floor((GetTime()-started)*100+.5)/100 end
local function run(key,fn,...)
    local ok, err = pcall(fn,...)
    if not ok then
        local s = ns.session
        s.errors[key] = tostring(err):sub(1,200)
        if not s.warned then s.warned=true; say("errors") end
        if key=="draw" then ns.display(nil); ns.closeBars() end
    end
end
local function capture(reason)
    run("sample",ns.snapshot,reason)
    run("frames",ns.scan,reason,true)
end
local function seen(value)
    return value and "+" or "-"
end
local function stats()
    local s = ns.session or db.runs[#db.runs]
    if not s then return say("idle") end
    say("stats",ns.target,#s.samples,count(s.frames),s.events.PLAYER_REGEN_DISABLED or 0,s.enters,s.leaves,count(s.errors))
    local e=s.events
    say("coverage",seen(s.phases[4]),seen(s.enters>0 and s.leaves>0),
        seen(s.seen.target),seen(s.seen.focus),seen(s.seen.mounted),
        seen(e.MERCHANT_SHOW or e.MAIL_SHOW or e.BANKFRAME_OPENED or e.AUCTION_HOUSE_SHOW or e.TRADE_SHOW),
        seen(e.PLAYER_REGEN_DISABLED),#s.marks)
end
local function mode(n)
    ns.display(n)
    if n then
        ns.session.phases[n] = ns.elapsed()
        ns.paint()
    end
end
local function demo()
    if InCombatLockdown() then say("combat"); return end
    ns.closeBars()
    visualStart, lastPaint = GetTime(),0
    run("draw",mode,1)
    say("demo")
end
local function tick(_,dt)
    local s = ns.session
    if ns.barsActive then run("draw",ns.updateBars) end
    local key = ns.barsActive and 5 or ns.mode or 0
    local meter = s.performance[key]
    if not meter then
        meter={frames=0,seconds=0,long=0,worst=0}
        s.performance[key]=meter
    end
    meter.frames=meter.frames+1
    meter.seconds=meter.seconds+dt
    meter.worst=math.max(meter.worst,dt)
    if dt>.05 then meter.long=meter.long+1 end
    if ns.mode and GetTime()-lastPaint>=.08 then
        lastPaint=GetTime()
        local step=1+math.floor((lastPaint-visualStart)/6)
        if step>4 then mode(nil); stats()
        elseif step~=ns.mode then run("draw",mode,step)
        else run("draw",ns.paint) end
    end
    ticker=ticker+dt
    if ticker<.5 then return end
    ticker=0
    if pending then run("sample",ns.snapshot,pending); pending=nil end
    scan=scan+1
    if scan%2==0 then
        run("frames",ns.scan,"poll",false)
        local flags={readMounted=ns.read(IsMounted),taxi=ns.read(UnitOnTaxi,"player"),flying=ns.read(IsFlying)}
        for k,v in pairs(flags) do
            if s.flags[k]~=v then pending=k; s.flags[k]=v end
        end
    end
end
local function begin()
    if ns.session then return end
    local v,b,_,i=GetBuildInfo()
    started,ticker,scan,pending=GetTime(),0,0,nil
    local s={version="0.3.0",target=ns.target,project=WOW_PROJECT_ID,client=v,build=b,interface=i,
        locale=locale,epoch=time(),samples={},frames={},restrictions={},seen={},peaks={},registered={},events={},timeline={},flags={},
        errors={},enters=0,leaves=0,performance={},phases={},marks={},blocked={}}
    ns.session=s
    if #db.runs>=20 then table.remove(db.runs,1) end
    db.runs[#db.runs+1]=s
    db.active=true
    for event in (events.." "..ns.events):gmatch("%S+") do
        local ok = not (C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(event))
        if ok then ok = pcall(frame.RegisterEvent,frame,event) end
        s.registered[event]=ok and frame:IsEventRegistered(event) or false
    end
    run("inventory",ns.inventory)
    capture("start")
    frame:SetScript("OnUpdate",tick)
    say("active")
end
local function finish(reason)
    ns.closeBars()
    local s=ns.session
    mode(nil)
    frame:SetScript("OnUpdate",nil)
    capture(reason)
    run("inventory",ns.inventory)
    s.finish,s.seconds=reason,ns.elapsed()
    frame:UnregisterAllEvents()
    ns.session=nil
end
local function command(input)
    local cmd=input:lower():match("^%s*(%S+)") or ""
    if cmd=="bars" then
        if InCombatLockdown() then say("combat"); return end
        begin()
        mode(nil)
        run("draw",ns.startBars)
        if ns.barsActive then say("bars") end
    elseif cmd=="start" then begin(); demo()
    elseif cmd=="status" then say(ns.session and "active" or "idle"); stats()
    elseif not ns.session then say("help")
    elseif cmd=="demo" then demo()
    elseif cmd=="mark" then
        capture("mark")
        local marks=ns.session.marks
        if #marks>=30 then table.remove(marks,1) end
        marks[#marks+1]=ns.session.samples[#ns.session.samples]
        say("mark")
    elseif cmd=="stop" then
        db.active=false
        finish("stop")
        stats()
        say("stop")
    else say("help") end
end
local frequent={UNIT_AURA=true,UNIT_HEALTH=true,UNIT_POWER_UPDATE=true,UPDATE_MOUSEOVER_UNIT=true,
    NAME_PLATE_UNIT_ADDED=true,NAME_PLATE_UNIT_REMOVED=true,UNIT_THREAT_SITUATION_UPDATE=true}
frame:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" and not db then
        if arg~=addon then return end
        if SLASH_YIBOUIPROBE1 or SlashCmdList.YIBOUIPROBE then say("unavailable");return end
        db=_G[ns.dbName] or {runs={}}
        _G[ns.dbName]=db
        SLASH_YIBOUIPROBE1="/yuip"
        SlashCmdList.YIBOUIPROBE=command
        if db.active then frame:RegisterEvent("PLAYER_LOGIN") end
        return
    end
    if event=="PLAYER_LOGIN" then frame:UnregisterEvent(event);begin();return end
    local s=ns.session
    if not s then return end
    if event=="PLAYER_LOGOUT" then finish("logout");return end
    if event=="ADDON_LOADED" then pending="load"; return end
    if event:sub(1,5)=="UNIT_" and arg~="player" and arg~="pet" and arg~="vehicle" and arg~="target" and arg~="focus" then return end
    s.events[event]=(s.events[event] or 0)+1
    if event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
        local who=arg==addon and "probe" or "other"
        s.blocked[who]=(s.blocked[who] or 0)+1
        if type(arg)=="string" and not (issecretvalue and issecretvalue(arg)) then
            s.blockSources=s.blockSources or {}
            s.blockSources[arg]=(s.blockSources[arg] or 0)+1
        end
    end
    if arg=="player" and (event=="UNIT_HEALTH" or event=="UNIT_ABSORB_AMOUNT_CHANGED" or event=="UNIT_HEAL_PREDICTION" or event=="UNIT_HEAL_ABSORB_AMOUNT_CHANGED") then
        ns.peak(s.peaks,event)
    end
    if frequent[event] then
        if event=="UNIT_POWER_UPDATE" and arg=="player" and ns.elapsed()-(s.powerSample or -3)>=3 then
            s.powerSample=ns.elapsed()
            pending=pending or event
        elseif s.events[event]==1 then pending=pending or event end
        return
    end
    if #s.timeline>=240 then table.remove(s.timeline,1) end
    s.timeline[#s.timeline+1]={ns.elapsed(),event}
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_FOCUS_CHANGED" or event=="PLAYER_TARGET_CHANGED" then
        capture(event)
    else pending=event end
end)
frame:RegisterEvent("ADDON_LOADED")
