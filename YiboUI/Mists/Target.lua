local _, Addon = ...
if type(WOW_PROJECT_MISTS_CLASSIC) ~= "number" or WOW_PROJECT_ID ~= WOW_PROJECT_MISTS_CLASSIC then return end
Addon.setupCharacter = function() return UnitGUID("player") end
Addon.target = "Mists"
Addon.dbName = "YiboUIMistsDB"

-- Only this target has verified numeric player readings in and out of combat.
function Addon.unitPercent(label,unit)
    local maximum,current=UnitHealthMax(unit),UnitHealth(unit)
    label:SetText(maximum>0 and string.format("%.0f%%",100*current/maximum) or "")
end
function Addon.updateHealth(bar)
    local maximum,current=UnitHealthMax("player"),UnitHealth("player")
    bar:SetMinMaxValues(0,maximum)
    bar:SetValue(current)
    bar.valueLabel:SetText(maximum>0 and string.format("%.0f%%",100*current/maximum) or "")
end

function Addon.updatePower(bar)
    local maximum,current=UnitPowerMax("player"),UnitPower("player")
    bar:SetMinMaxValues(0,maximum)
    bar:SetValue(current)
    bar.valueLabel:SetText(maximum>0 and tostring(current) or "")
end

local function progress(bar)
    local now=GetTime()
    if now>=bar.ends then
        bar:SetScript("OnUpdate",nil)
        bar:Hide()
        return
    end
    bar:SetValue(bar.channel and bar.ends-now or now-bar.starts)
    if bar.seconds then bar.seconds:SetText(Addon.text("HUD_SECONDS",bar.ends-now)) end
end

function Addon.cast(bar,unit)
    unit=unit or "player"
    bar:SetScript("OnUpdate",nil)
    local spell,_,_,startMS,endMS=UnitCastingInfo(unit)
    local channel=not spell
    if channel then spell,_,_,startMS,endMS=UnitChannelInfo(unit) end
    if not spell then return false end
    bar.starts,bar.ends,bar.channel=startMS/1000,endMS/1000,channel
    bar.label:SetText(spell)
    bar:SetMinMaxValues(0,bar.ends-bar.starts)
    if bar.ends<=GetTime() then return false end
    bar:SetScript("OnUpdate",progress)
    progress(bar)
    return true
end

Addon.talentEvents={"PLAYER_SPECIALIZATION_CHANGED","ACTIVE_TALENT_GROUP_CHANGED"}
function Addon.talents()
    local api=C_SpecializationInfo or {}
    local get=api.GetSpecialization or GetSpecialization
    local role=api.GetSpecializationRole or GetSpecializationRole
    local group=api.GetActiveSpecGroup or GetActiveSpecGroup
    local spec=get and get()
    return spec,group and group(),spec and role and role(spec)
end

function Addon.classSource(class,types)
    if class=="PRIEST" then return types.ShadowOrbs end
    if class=="WARLOCK" then
        local spec=Addon.talents()
        if spec==2 then return types.DemonicFury,true end
        if spec==3 then return types.BurningEmbers,true end
        if spec~=1 then return end
    end
    return types[Addon.powerKeys[class]]
end

function Addon.comboValue()
    if GetComboPoints then return GetComboPoints("player","target") end
    return UnitPower("player",Enum.PowerType.ComboPoints)
end

Addon.nativePanels={PlayerTalentFrame="nativeCharacter",SpellBookFrame="nativeCharacter",
    TradeSkillFrame="nativeTrade",AuctionFrame="nativeTrade"}

function Addon.isCasting()
    return UnitCastingInfo("player") or UnitChannelInfo("player")
end

Addon.externalMeters={"Details"}
Addon.meterWindows={"DetailsBaseFrame1"}

Addon.trackerFrames={"WatchFrame","ObjectiveTrackerFrame"}

function Addon.watchRows()
    if not (GetNumQuestWatches and GetQuestIndexForWatch and GetQuestLogTitle and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard) then
        return Addon.modernWatchRows()
    end
    local list={}
    for i=1,GetNumQuestWatches() do
        local index=GetQuestIndexForWatch(i)
        if index then
            local title,_,_,_,_,_,_,id=GetQuestLogTitle(index)
            if title then
                list[#list+1]={text=title,title=true,id=id}
                for n=1,GetNumQuestLeaderBoards(index) do
                    local text,_,done=GetQuestLogLeaderBoard(n,index)
                    if text then list[#list+1]={text=text,done=done} end
                end
            end
        end
    end
    return list
end

local totals={{},{}}
function Addon.hasSession()
    return CombatLogGetCurrentEventInfo and bit and COMBATLOG_OBJECT_AFFILIATION_MINE
end
function Addon.collectSession(frame,enabled)
    frame:UnregisterAllEvents()
    if not enabled then return end
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    frame:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_REGEN_DISABLED" then totals={{},{}};return end
        local _,kind,_,guid,name,flags,_,_,_,_,_,a,_,_,amount,over=CombatLogGetCurrentEventInfo()
        if not guid or not name or not flags or bit.band(flags,7)==0 then return end
        local heal=kind=="SPELL_HEAL" or kind=="SPELL_PERIODIC_HEAL"
        if kind=="SWING_DAMAGE" then amount=a
        elseif not heal and kind~="SPELL_DAMAGE" and kind~="RANGE_DAMAGE" and kind~="SPELL_PERIODIC_DAMAGE" then return end
        if type(amount)~="number" then return end
        local bucket=totals[heal and 2 or 1]
        local item=bucket[guid] or {name=name,totalAmount=0}
        bucket[guid]=item
        item.totalAmount=item.totalAmount+math.max(0,amount-(heal and over or 0))
    end)
end
function Addon.sessionRows(heal)
    local result={}
    for _,item in pairs(totals[heal and 2 or 1]) do result[#result+1]=item end
    table.sort(result,function(a,b) return a.totalAmount>b.totalAmount end)
    return result
end
